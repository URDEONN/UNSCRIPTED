extends RefCounted
## XZ en metros. El historial guarda solo altas y bajas. Las aristas se derivan de las vías.
signal cambio(objeto: Dictionary, alta: bool)
signal etapa(obra: Dictionary)

const Mapa = preload("res://world/generation/comarca.gd")
# nombre, huella, pisos, capacidad residencial, puestos, región
const MODELOS := {
	"R01":["Cabaña del sur",Vector2(8,7),1,3,0,"Andina"],
	"R02":["Chalet de ladrillo",Vector2(11,9),1,4,0,"Rioplatense"],
	"R03":["Casa del alero",Vector2(14,10),1,5,0,"Pacífico"],
	"R04":["Casa en terrazas",Vector2(17,11),2,6,0,"Boreal"],
	"C01":["Almacén Junco",Vector2(10,8),1,0,4,"Mixta"],
	"P01":["Municipalidad",Vector2(16,11),2,0,16,"Mixta"]
}
var mapa: Mapa
var objetos := {}
var vias := {}
var nodos := {}
var historial: Array = []
var futuros: Array = []
var siguiente := 1
var duracion := 20.0
var max_desnivel := 2.4
var max_pendiente := 0.32
var margen := 1.0
var reloj := 0.0

func _init(m: Mapa) -> void:
	mapa = m
	var linea := Curve2D.new()
	for i in range(0,ceili(m.longitud),3):
		var p := m.eje(i)
		linea.add_point(Vector2(p.x,p.z))
	linea.add_point(linea.get_point_position(0))
	vias[0] = dict_via(linea,"Ruta",0)

func dict_via(c: Curve2D, tipo: String, id: int) -> Dictionary:
	var puntos := c.get_baked_points()
	var caja := Rect2(puntos[0],Vector2.ZERO)
	for p in puntos:
		caja = caja.expand(p)
	return {id=id,tipo=tipo,clase="via",curva=c,largo=c.get_baked_length(),caja=caja.grow(7),
		ancho=9.8 if tipo=="Calle" else 6.8,carriles=2,kmh=30 if tipo=="Calle" else 64,
		cortes={},pendiente=0.0,error=""}

func cerca(p: Vector2) -> Dictionary:
	var mejor := {d=INF,id=-1}
	for v: Dictionary in vias.values():
		if v.id and not v.caja.grow(30).has_point(p):
			continue
		var c: Curve2D = v.curva
		var s := c.get_closest_offset(p)
		var q := c.sample_baked(s)
		if p.distance_to(q)<mejor.d:
			var t := (c.sample_baked(s+.5)-c.sample_baked(s-.5)).normalized()
			mejor = {id=v.id,d=p.distance_to(q),p=q,s=s,t=t}
	return mejor

func altura(p: Vector2) -> float:
	return mapa.altura(p.x,p.y)

func trazar(a: Vector2,b: Vector2,tipo := "Calle",control := Vector2.INF) -> Dictionary:
	var c := Curve2D.new()
	c.bake_interval = .5
	c.add_point(a)
	c.add_point(b)
	if control!=Vector2.INF:
		c.set_point_out(0,(control-a)*2/3)
		c.set_point_in(1,(control-b)*2/3)
	var v := dict_via(c,tipo,siguiente)
	if a.distance_to(b)<9 or (control!=Vector2.INF and (a-control).angle_to(b-control) ** 2 < .7):
		v.error = "Geometría inválida o tramo menor de 9 m"
		return v
	for i in ceili(v.largo)+1:
		var p := c.sample_baked(i)
		if maxf(absf(p.x),absf(p.y))>249:
			v.error = "Fuera del mapa"
		var q := c.sample_baked(i-5)
		v.pendiente = maxf(v.pendiente,absf(altura(q)-altura(p))/5)
		if v.pendiente>max_pendiente:
			v.error = "Pendiente excesiva · requiere otra estructura"
		for o: Dictionary in objetos.values():
			if o.clase!="via" and distancia(o,p)<v.ancho*.5:
				v.error = "Parcela o edificio ocupado"
		if i>5 and i<v.largo-5:
			var ref := cerca(p)
			if ref.d<3.5 and absf(ref.t.dot((p-q).normalized()))>.86:
				v.error = "Calzada superpuesta"
	return v

func distancia(o: Dictionary,p: Vector2) -> float:
	var d: Vector2 = (p-o.p).rotated(-o.giro).abs()-o.tam*.5
	return maxf(d.x,d.y)

func proponer(tipo: String,p: Vector2,giro: float,ajuste := true,tam := Vector2(20,20)) -> Dictionary:
	var parcela := tipo=="Solar"
	var ref := cerca(p)
	var dueno := 0
	if not parcela:
		tam = MODELOS[tipo][1]
		for o: Dictionary in objetos.values():
			if o.clase=="solar" and distancia(o,p)<=0:
				dueno = o.id
				if ajuste:
					p = o.p
				ref = cerca(p)
				break
	if ajuste:
		var n: Vector2 = ref.t.orthogonal()
		if n.dot(p-ref.p)<0:
			n = -n
		giro += (-n).angle()-PI/2
		if not dueno:
			p = ref.p+n*(tam.y*.5+(5.6 if parcela else 9.5))
	var o := {id=siguiente,clase="solar" if parcela else "obra",tipo=tipo,p=p,giro=giro,tam=tam,
		solar=dueno,via=ref.id,frente=ref.p,acceso=p+Vector2(0,tam.y*.5).rotated(giro),
		pol=PackedVector2Array(),error="",minimo=INF,maximo=-INF,tiempo=0.0,etapa=1,edificio=0}
	o.entrada = o.acceso+Vector2(tam.x*.5-2.3,0).rotated(giro)
	o.garaje = tipo in ["R02","R03","R04","P01"]
	o.salida = vias[ref.id].curva.get_closest_point(o.entrada)
	o.uso = "Disponible" if parcela else tipo.substr(0,1)
	for signo: Vector2 in [Vector2.ONE,Vector2(-1,1),-Vector2.ONE,Vector2(1,-1)]:
		var esquina: Vector2 = p+(signo*tam*.5).rotated(giro)
		o.pol.append(esquina)
		if maxf(absf(esquina.x),absf(esquina.y))>254:
			o.error = "Fuera del mapa"
		if dueno and distancia(objetos[dueno],esquina)>-.35:
			o.error = "Parcela insuficiente"
	for x in ceili(tam.x)+1:
		for z in ceili(tam.y)+1:
			var h := altura(p+(Vector2(x,z)-tam*.5).rotated(giro))
			o.minimo = minf(h,o.minimo)
			o.maximo = maxf(h,o.maximo)
	o.cota = (o.minimo+o.maximo)*.5
	if dueno and objetos[dueno].edificio:
		o.error = "Parcela reservada"
	if not parcela and o.maximo-o.minimo>max_desnivel:
		o.error = "Desnivel incompatible"
	if p.distance_to(ref.p)>tam.y*.5+16:
		o.error = "Sin acceso vial"
	for otro: Dictionary in objetos.values():
		if otro.clase=="via" or otro.id==dueno:
			continue
		var cruza := true
		for ang: float in [giro,otro.giro]:
			var eje := Vector2.RIGHT.rotated(ang)
			if separado(o,otro,eje) or separado(o,otro,eje.orthogonal()):
				cruza = false
		if cruza:
			o.error = "Edificio o parcela superpuesta"
	for v: Dictionary in vias.values():
		if not v.caja.grow(tam.length()).has_point(p):
			continue
		var s: float = v.curva.get_closest_offset(p)
		for i in range(-24,25):
			if distancia(o,v.curva.sample_baked(s+i))<v.ancho*.5+.25:
				o.error = "Carretera ocupada"
	return o

func separado(a: Dictionary,b: Dictionary,e: Vector2) -> bool:
	var radio := margen
	for o: Dictionary in [a,b]:
		radio += e.rotated(-o.giro).abs().dot(o.tam)*.5
	return absf(e.dot(a.p-b.p))>radio

func confirmar(o: Dictionary) -> bool:
	if o.is_empty() or o.error!="" or o.id!=siguiente:
		return false
	siguiente += 1
	_registrar(o,true)
	return true

func demoler(id: int) -> void:
	if objetos.has(id) and not objetos[id].get("edificio",0):
		_registrar(objetos[id],false)

func _registrar(o: Dictionary,alta: bool) -> void:
	futuros.clear()
	historial.append([o,alta])
	if historial.size()>30:
		historial.pop_front()
	_aplicar(o,alta)

func revertir(rehacer := false) -> void:
	var origen := futuros if rehacer else historial
	var destino := historial if rehacer else futuros
	if not origen.is_empty():
		var paso: Array = origen.pop_back()
		destino.append(paso)
		_aplicar(paso[0],paso[1] if rehacer else not paso[1])

func _aplicar(o: Dictionary,alta: bool) -> void:
	if alta:
		objetos[o.id] = o
	else:
		objetos.erase(o.id)
	if o.clase=="via":
		if alta:
			vias[o.id] = o
			for otra: Dictionary in vias.values():
				if otra!=o and o.caja.intersects(otra.caja):
					_conectar(o,otra)
		else:
			vias.erase(o.id)
			for clave: Vector2i in o.cortes:
				var brazos: Dictionary = nodos[clave]
				brazos.erase(o.id)
				if brazos.size()==1:
					vias[brazos.keys()[0]].cortes.erase(clave)
					nodos.erase(clave)
			o.cortes.clear()
		for vecino: Dictionary in objetos.values():
			if vecino.clase!="via":
				var r := cerca(vecino.p)
				vecino.via = r.id if r.d<=vecino.tam.y*.5+16 else -1
				vecino.frente = r.p
				vecino.salida = vias[r.id].curva.get_closest_point(vecino.entrada)
	elif o.get("solar",0):
		objetos[o.solar].edificio = o.id if alta else 0
	cambio.emit(o,alta)

func _conectar(a: Dictionary,b: Dictionary) -> void:
	# Cada corte divide el recorrido en intervalos sin perder la identidad de la vía.
	var ca: Curve2D = a.curva
	var cb: Curve2D = b.curva
	var antes := INF
	for i in ceili(a.largo*2)+1:
		var s := minf(i*.5,a.largo)
		var p := ca.sample_baked(s)
		if not b.caja.has_point(p):
			continue
		var q := cb.get_closest_point(p)
		if p.distance_to(q)>.35 or absf(s-antes)<4:
			continue
		antes = s
		var k := Vector2i(q.round())
		if not nodos.has(k):
			nodos[k] = {}
		for v: Dictionary in [a,b]:
			var d: float = v.curva.get_closest_offset(q)
			var corte: float = 0 if d<.6 else (v.largo if d>v.largo-.6 else d)
			nodos[k][v.id] = corte
			v.cortes[k] = corte

func avanzar(dt: float) -> void:
	reloj += dt
	while reloj>=1./30:
		reloj -= 1./30
		for o: Dictionary in objetos.values():
			if o.clase=="obra" and o.etapa<5:
				o.tiempo += 1./30
				actualizar(o)

func actualizar(o: Dictionary) -> void:
	var nivel := mini(5,1+floori(4*o.tiempo/duracion))
	if nivel!=o.etapa:
		o.etapa = nivel
		etapa.emit(o)

func seleccionar(p: Vector2) -> int:
	var id := 0
	for o: Dictionary in objetos.values():
		if o.clase!="via" and distancia(o,p)<=0:
			if o.clase=="obra":
				return o.id
			id = o.id
	var r := cerca(p)
	return r.id if not id and r.d<4 else id
