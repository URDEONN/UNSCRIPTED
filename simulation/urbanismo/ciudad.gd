extends RefCounted

const TrazadoVial = preload("res://world/urbanismo/vial_02e/trazado.gd")
## XZ en metros. El historial guarda altas, bajas y conversiones por trazado. Las aristas se derivan de las vías.
signal cambio(objeto: Dictionary, alta: bool)
signal etapa(obra: Dictionary)

const Mapa = preload("res://world/generation/comarca.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
# nombre, huella, pisos, capacidad residencial, puestos, región (espejo de CatalogoEdificios)
const MODELOS := {
	"R01":["Cabaña sureña tradicional",Vector2(8,7),1,3,0,"Chile · Sur"],
	"R02":["Casa familiar tradicional",Vector2(11,9),1,4,0,"Chile · Centro"],
	"R03":["Casa sureña contemporánea",Vector2(14,10),1,5,0,"Chile · Sur"],
	"R04":["Casa mediterránea de dos pisos",Vector2(17,11),2,6,0,"Chile · Central"],
	"R05":["Vivienda rural con corredor",Vector2(13,9),1,4,0,"Chile · Rural"],
	"R06":["Vivienda social de un piso",Vector2(7,7),1,3,0,"Chile · Urbana"],
	"R07":["Vivienda social pareada 2 pisos",Vector2(10,8),2,6,0,"Chile · Urbana"],
	"R08":["Casa familiar contemporánea",Vector2(12,9),2,5,0,"Chile · Urbana"],
	"R09":["Vivienda media-alta garaje lateral",Vector2(15,10),2,6,0,"Chile · Urbana"],
	"R10":["Casa de parcela amplia",Vector2(16,10),1,5,0,"Chile · Parcela"],
	"R11":["Casa suburbana Craftsman",Vector2(13,10),2,5,0,"Norteamérica"],
	"R12":["Casa suburbana Ranch",Vector2(16,9),1,5,0,"Norteamérica"],
	"C01":["Almacén Junco",Vector2(10,8),1,0,4,"Mixta"],
	"C02":["Panadería y Café",Vector2(10,8),1,0,6,"Chile · Barrio"],
	"C03":["Supermercado Vecinal",Vector2(18,12),1,0,18,"Mixta"],
	"C04":["Estación de Servicio",Vector2(18,14),1,0,10,"Vial"],
	"C05":["Farmacia y Galería",Vector2(14,9),2,0,12,"Chile · Centro"],
	"C06":["Taller Mecánico",Vector2(14,10),1,0,8,"Vial"],
	"C07":["Ferretería y Barraca",Vector2(16,11),1,0,12,"Chile · Sur"],
	"C08":["Mercado y Feria Techada",Vector2(18,12),1,0,16,"Chile · Tradicional"],
	"P01":["Municipalidad",Vector2(16,11),2,0,16,"Mixta"],
	"P02":["Comisaría",Vector2(15,10),1,0,10,"Mixta"],
	"P03":["Cuartel de Bomberos",Vector2(16,11),2,0,14,"Chile · Emergencia"],
	"P04":["CESFAM / Posta",Vector2(18,12),2,0,22,"Chile · Salud"],
	"P05":["Escuela Básica",Vector2(20,14),2,0,26,"Chile · Educación"],
	"P06":["Plaza de Armas",Vector2(18,18),1,0,4,"Chile · Cívico"],
	"P07":["Multicancha Deportiva",Vector2(18,12),1,0,6,"Chile · Deportes"],
	"P08":["Biblioteca Cultural",Vector2(14,10),2,0,10,"Chile · Cultura"],
	"P09":["Iglesia Sureña",Vector2(12,18),2,0,4,"Chile · Sur"],
	"P10":["Estacionamiento Público",Vector2(18,14),1,0,6,"Mixta"]
}
const AREAS := {
	"R01":56,"R02":99,"R03":140,"R04":330,"R05":117,"R06":49,"R07":144,"R08":195,"R09":265,"R10":180,"R11":225,"R12":156,
	"C01":80,"C02":80,"C03":216,"C04":252,"C05":220,"C06":140,"C07":176,"C08":216,
	"P01":326,"P02":150,"P03":260,"P04":340,"P05":420,"P06":324,"P07":216,"P08":240,"P09":216,"P10":252
}
const CLASES := {
	"R01":"Económica","R02":"Media","R03":"Media-alta","R04":"Alta","R05":"Media","R06":"Económica","R07":"Económica","R08":"Media","R09":"Media-alta","R10":"Alta","R11":"Media-alta","R12":"Media",
	"C01":"Comercial","C02":"Comercial","C03":"Comercial","C04":"Comercial","C05":"Comercial","C06":"Comercial","C07":"Comercial","C08":"Comercial",
	"P01":"Pública","P02":"Pública","P03":"Pública","P04":"Pública","P05":"Pública","P06":"Pública","P07":"Pública","P08":"Pública","P09":"Pública","P10":"Pública"
}
signal acceso_modificado(o: Dictionary)
signal acera_modificada(via: Dictionary)
signal detalle_modificado
var controles_cruce := {}
var senales := {}
var mobiliario := {}
var pavimentos := {}
var viviendas_personalizadas := {} # doc_id (String) -> Dictionary (RegistroUrbanoArq)
var terreno_mods: Array = []
var cajas_cierres: Array = []
const TIPOS_PAVIMENTO := ["asfalto","hormigon","adoquin","maicillo","tierra","cesped"]
const PASO_PAVIMENTO := 1.0
var siguiente_extra := 1
var revision := 0
var mapa: Mapa
var objetos := {}
var vias := {}
var nodos := {}
var red := preload("res://simulation/urbanismo/red.gd").new()
var ocupacion: Callable
var puede_convertir: Callable
var validar_union: Callable
var rechazo := ""
# Anchura total, velocidad de diseño y muestreo longitudinal de nivelación.
const PERFILES := {"Calle":[9.8,30,2.0],"Ruta":[11.4,64,2.6],"Tierra":[6.8,22,1.25]}
const ACERA := 1.5
const BERMA := 2.0
const OCUPADA := "No se puede invertir el sentido mientras haya vehículos circulando por esta vía."
var historial: Array = []
var futuros: Array = []
var siguiente := 1
var duracion := 20.0
var max_desnivel := 2.4
var max_pendiente := 0.32
var margen := 1.0
var reloj := 0.0
var avance_obras := 0.

func _init(m: Mapa) -> void:
	mapa = m
	var linea := Curve2D.new()
	for i in range(0,ceili(m.longitud),3):
		var p := m.eje(i)
		linea.add_point(Vector2(p.x,p.z))
	if m.lineal:
		var fin := m.eje(m.longitud)
		var ultimo := linea.point_count-1
		if linea.get_point_position(ultimo).distance_to(Vector2(fin.x,fin.z))<.05:
			linea.set_point_position(ultimo,Vector2(fin.x,fin.z))
		else:
			linea.add_point(Vector2(fin.x,fin.z))
	else:
		linea.add_point(linea.get_point_position(0))
	vias[0] = dict_via(linea,"Ruta",0,"clasica")
	_dividir(vias[0])
	red.reconstruir(vias,mapa)

## La ruta rural y las rutas de 02B conservan su huella. El signo se refiere
## al orden de los puntos. Los desplazamientos son positivos hacia la derecha
## de cada conductor, también cuando se invierte el trazado.
static func perfil_vial(tipo: String,perfil := "doble",inversa := false) -> Dictionary:
	if not PERFILES.has(tipo) or perfil not in ["doble","par","unica","clasica"]:
		return {}
	if (perfil=="clasica" and tipo!="Ruta") or (perfil=="unica" and tipo=="Ruta"):
		return {}
	var unico := perfil in ["unica","par"]
	if not unico and inversa:
		return {}
	var signo := -1 if inversa else 1
	var fraccion := .5 if perfil=="unica" else 1.
	var ancho: float = PERFILES["Tierra" if perfil=="clasica" else tipo][0]*fraccion
	var vereda := ACERA*fraccion if tipo=="Calle" else 0.
	var berma := BERMA if tipo=="Ruta" and perfil!="clasica" else 0.
	var calzada := ancho-2.*(vereda+berma)
	var centro := calzada*.25
	# Conservar el eje exacto de las rutas guardadas antes de esta versión.
	if perfil=="clasica" or (perfil=="doble" and tipo!="Ruta"):
		centro = 1.63
	var direcciones := [signo] if perfil=="unica" else ([signo,signo] if unico else [-1,1])
	var laterales := [0.] if perfil=="unica" else [centro,-centro if unico else centro]
	return {tipo=tipo,perfil=perfil,inversa=inversa,ancho=ancho,calzada=calzada,
		vereda=vereda,berma=berma,kmh=PERFILES[tipo][1],carriles=direcciones.size(),
		sentidos=direcciones,laterales=laterales,camiones=tipo=="Ruta"}

func dict_via(c: Curve2D,tipo: String,id: int,perfil := "doble",inversa := false) -> Dictionary:
	if c.point_count<2:
		return {error="Faltan puntos de la vía"}
	for i in c.point_count:
		var punto := c.get_point_position(i)
		if not punto.is_finite() or not c.get_point_in(i).is_finite() or not c.get_point_out(i).is_finite():
			return {error="Coordenadas inválidas"}
		if i and punto.distance_squared_to(c.get_point_position(i-1))<.000001:
			return {error="Puntos consecutivos coincidentes"}
	var puntos := c.get_baked_points()
	if puntos.size()<2 or not is_finite(c.get_baked_length()) or c.get_baked_length()<.05:
		return {error="Longitud insuficiente"}
	for i in range(1,puntos.size()):
		if puntos[i].is_equal_approx(puntos[i-1]):
			return {error="Intervalo sin longitud"}
	var caja := Rect2(puntos[0],Vector2.ZERO)
	for p in puntos:
		caja = caja.expand(p)
	var v := perfil_vial(tipo,perfil,inversa)
	if v.is_empty():
		return {error="Perfil incompatible con la superficie o el sentido"}
	var radios := Vector2(INF, INF) if id == 0 else TrazadoVial.radios_interiores(c)
	v.merge({id=id,clase="via",curva=c,largo=c.get_baked_length(),radios_borde=radios,caja=caja.grow(maxf(7.,v.calzada*.5+4.1)),
		control=Vector2.INF,media=0.,nivelacion=0.,conexiones=0,cortes={},pendiente=0.,
		error="",aviso="",revision=revision,tramos=[],estado="Abierta",
		acera_cfg=acera_defecto(tipo,perfil)})
	return v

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

## Borde de la calzada, borde exterior y altura en metros sobre una via existente.
func seccion_vial(id: int, estacion: float, lado: float) -> Dictionary:
	if not vias.has(id) or not is_finite(estacion) or not is_finite(lado):
		return {}
	return TrazadoVial.seccion(vias[id], clampf(estacion, 0.0, float(vias[id].largo)), lado, altura)


func trazar(a: Vector2,b: Vector2,tipo := "Calle",control := Vector2.INF,recuperando := false,perfil := "doble",inversa := false,cfg_acera := {},asas_guardadas: Array = []) -> Dictionary:
	if not PERFILES.has(tipo) or not a.is_finite() or not b.is_finite() or (control!=Vector2.INF and not control.is_finite()):
		return {error="Geometría inválida"}
	var largo := a.distance_to(b)
	if largo<.05:
		return {error="Los extremos coinciden"}
	for p: Vector2 in [a,b,control] if control.is_finite() else [a,b]:
		if p.abs().x>512. or p.abs().y>512.:
			return {error="Fuera del mapa"}
	if control.is_finite() and (control.distance_to(a)<.05 or control.distance_to(b)<.05):
		return {error="Separa el control de los extremos de la curva"}
	var c := Curve2D.new()
	c.bake_interval = .5
	c.add_point(a)
	c.add_point(b)
	if control.is_finite():
		var salida := (control - a) * (2.0 / 3.0)
		var entrada := (control - b) * (2.0 / 3.0)
		c.set_point_out(0, salida)
		c.set_point_in(1, entrada)
		if recuperando and asas_guardadas.size() == 2:
			c.set_point_out(0, asas_guardadas[0])
			c.set_point_in(1, asas_guardadas[1])
		elif not recuperando:
			var ajustada := c.duplicate() as Curve2D
			ajustada.set_point_out(0, _asa_continua(a, salida))
			ajustada.set_point_in(1, _asa_continua(b, entrada))
			if ajustada.get_point_out(0) != salida or ajustada.get_point_in(1) != entrada:
				var candidata := dict_via(ajustada, tipo, siguiente, perfil, inversa)
				if not candidata.get("error", "") and TrazadoVial.validar(candidata, cfg_acera).is_empty():
					c = ajustada
	var v := dict_via(c,tipo,siguiente,perfil,inversa)
	if v.error:
		return v
	v.control = control
	v.acera_cfg = TrazadoVial.acera(v, cfg_acera)
	for extremo: Vector2 in [a,b]:
		if cerca(extremo).d<=.35:
			v.conexiones += 1
	if largo<6. or (largo<9. and ((not recuperando and v.conexiones!=2) or control.is_finite())):
		v.error = "Entre 6 y 9 m une dos ejes con una recta" if largo>=6. else "Sin espacio para el giro (mínimo 6 m)"
	if v.error:
		return v
	v.media = absf(altura(b)-altura(a))/v.largo
	var vecinos := []
	for otro: Dictionary in objetos.values():
		if otro.clase!="via" and v.caja.grow(otro.tam.length()).has_point(otro.p):
			vecinos.append(otro)
	for i in ceili(v.largo)+1:
		var p := c.sample_baked(i)
		if maxf(absf(p.x),absf(p.y))>249:
			v.error = "Fuera del mapa"
		var q := c.sample_baked(i-5)
		v.nivelacion = maxf(v.nivelacion,absf(altura(p)-.5*(altura(c.sample_baked(i-4))+altura(c.sample_baked(i+4)))))
		v.pendiente = maxf(v.pendiente,absf(altura(q)-altura(p))/5)
		if not recuperando and v.pendiente>max_pendiente:
			v.error = "Pendiente excesiva · requiere otra estructura"
		for o: Dictionary in vecinos:
			if distancia(o,p)<v.ancho*.5+.25:
				v.error = "Parcela o edificio ocupado"
		if i>=3 and i<=v.largo-3:
			var ref := cerca(p)
			if ref.d<minf(4.,(vias[ref.id].ancho+v.ancho)*.5-.01) and absf(ref.t.dot((p-q).normalized()))>.86 and not (ref.id>0 and (ref.s<.05 or ref.s>vias[ref.id].largo-.05) and ref.d>2.8):
				v.error = "Calzada superpuesta"
	for extremo: Vector2 in [a,b]:
		var r := cerca(extremo)
		if not recuperando and r.d>.35 and r.d<minf(5.,(vias[r.id].ancho+v.ancho)*.5-.01):
			v.error = "Une el extremo al eje de la vía"
	if not v.error and not recuperando:
		v.error = TrazadoVial.validar(v)
		if not v.error:
			v.error = _validar_cortes(v)
	return v

func _asa_continua(extremo: Vector2, asa: Vector2) -> Vector2:
	var elegida := asa
	var coincidencias := 0
	const UMBRAL := 0.933 # 21° entre la continuación y el asa propuesta.
	for via: Dictionary in vias.values():
		var curva: Curve2D = via.curva
		if not (via.caja as Rect2).has_point(extremo) or TrazadoVial.cerrada(curva):
			continue
		var s := curva.get_closest_offset(extremo)
		if curva.sample_baked(s).distance_to(extremo) > 0.35:
			continue
		coincidencias += 1
		var inicio_via := s <= 0.35
		if not inicio_via and s < float(via.largo) - 0.35:
			continue
		var tangente := TrazadoVial.marco(curva, 0.0 if inicio_via else float(via.largo))[1]
		if inicio_via:
			tangente = -tangente
		if asa.normalized().dot(tangente) > UMBRAL:
			elegida = tangente * asa.length()
	return elegida if coincidencias == 1 else asa


func _validar_cortes(v: Dictionary) -> String:
	var estaciones := [0.,v.largo]
	for otra: Dictionary in vias.values():
		if not v.caja.intersects(otra.caja):
			continue
		for punto: Vector2 in _encuentros(v,otra):
			var s: float = v.curva.get_closest_offset(punto)
			var d: float = otra.curva.get_closest_offset(punto)
			for existente: float in estaciones:
				if absf(s-existente)>.6 and absf(s-existente)<3.:
					return "Cruces demasiado próximos · deja 3 m entre ejes"
			estaciones.append(s)
			var previos: Array = otra.cortes.values()
			if otra.id:
				previos.append_array([0.,otra.largo])
			for existente: float in previos:
				if absf(d-existente)>.6 and absf(d-existente)<3.:
					return "Ajusta al cruce existente o sepárate 3 m"
	return ""

func distancia(o: Dictionary,p: Vector2) -> float:
	var d: Vector2 = (p-o.p).rotated(-o.giro).abs()-o.tam*.5
	return maxf(d.x,d.y)

func proponer(tipo: String,p: Vector2,giro: float,ajuste := true,tam := Vector2(20,20)) -> Dictionary:
	var parcela := tipo=="Solar"
	if not p.is_finite() or not is_finite(giro) or (not parcela and not MODELOS.has(tipo)) or tam.x<4 or tam.y<4:
		return {error="Geometría inválida"}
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
	if ajuste and ref.d<=30:
		var n: Vector2 = ref.t.orthogonal()
		if n.dot(p-ref.p)<0:
			n = -n
		giro += objetos[dueno].giro if dueno else (-n).angle()-PI/2
		if not dueno:
			p = ref.p+n*(tam.y*.5+(maxf(5.6,vias[ref.id].ancho*.5+.7) if parcela else 9.5))
	var variante_o := siguiente % 6
	var o := {id=siguiente,clase="solar" if parcela else "obra",tipo=tipo,p=p,giro=giro,tam=tam,
		revision=revision,solar=dueno,via=ref.id,frente=ref.p,acceso=p+Vector2(0,tam.y*.5).rotated(giro),
		pol=PackedVector2Array(),error="",minimo=INF,maximo=-INF,tiempo=0.0,etapa=1,edificio=0,
		variante=variante_o,zona="Mixto"}
	var lx_g := CatEdif.x_garaje_local(tipo, variante_o) if not parcela else tam.x*.5-2.3
	o.entrada = o.acceso+Vector2(lx_g,0).rotated(giro)
	o.garaje = CatEdif.tiene_garaje(tipo) if not parcela else false
	o.salida = vias[ref.id].curva.get_closest_point(o.entrada)
	o.uso = "Mixto" if parcela else CLASES[tipo]
	o.superficie = tam.x*tam.y if parcela else AREAS[tipo]
	o.frente = vias[ref.id].curva.get_closest_point(o.acceso)
	if not parcela and dueno and objetos.has(dueno):
		var z_sol: String = str(objetos[dueno].get("zona","Mixto"))
		var es_viv := CatEdif.es_vivienda(tipo)
		if z_sol=="Residencial" and not es_viv:
			o.error = "Parcela reservada para vivienda"
		elif z_sol=="Comercial" and tipo!="C01":
			o.error = "Parcela reservada para comercio"
		elif z_sol=="Pública" and not tipo.begins_with("P"):
			o.error = "Parcela reservada para equipamiento público"
	if not parcela and (o.frente-o.acceso).dot(Vector2.DOWN.rotated(giro))<7.0:
		o.error = "Gira el acceso hacia la vía"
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
	o.pendiente = (o.maximo-o.minimo)/tam.length()
	if not parcela and absf(altura(o.frente)-o.cota)>o.acceso.distance_to(o.frente)*.24:
		o.error = "Altura incompatible con el acceso"
	if dueno and objetos[dueno].edificio:
		o.error = "Parcela reservada"
	if not parcela and o.maximo-o.minimo>max_desnivel:
		o.error = "Desnivel incompatible"
	if p.distance_to(ref.p)>tam.y*.5+16:
		o.error = "Sin acceso vial"
	for otro: Dictionary in objetos.values():
		if otro.clase=="via" or otro.id==dueno:
			continue
		if p.distance_to(otro.p)>tam.length()+otro.tam.length()+20:
			continue
		if not parcela and invade_acceso(o,otro):
			o.error = "Acceso bloqueado"
		if otro.clase=="obra" and otro.via>=0 and invade_acceso(otro,o):
			o.error = "Interfiere con otro acceso"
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

func invade_acceso(casa: Dictionary, otro: Dictionary) -> bool:
	var pasos := ceili(casa.acceso.distance_to(casa.frente))
	for i in pasos:
		var t := float(i)/pasos
		if distancia(otro,casa.acceso.lerp(casa.frente,t))<.8:
			return true
		if casa.garaje and distancia(otro,casa.entrada.lerp(casa.salida,t))<1.65:
			return true
	return false

## Devuelve las plazas físicas de estacionamiento asociadas a un edificio terminado.
## Todas quedan fuera de la huella del edificio y fuera de la calzada asfaltada.
static func plazas_edificio(o: Dictionary, vias: Dictionary = {}) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	if o.is_empty() or o.get("clase","")!="obra" or int(o.get("via",-1))<0:
		return r
	var tipo: String = str(o.get("tipo",""))
	var variante: int = int(o.get("variante",int(o.get("id",0))%6))
	var locales: Array[Dictionary] = CatEdif.plazas_locales(tipo, variante)
	if locales.is_empty():
		return r
	var p: Vector2 = o.p
	var giro: float = float(o.giro)
	var via_d: Dictionary = vias.get(int(o.via),{}) if not vias.is_empty() else {}
	var calzada_media: float = float(via_d.get("calzada",6.8))*.5
	var dir_frente: Vector2 = Vector2.DOWN.rotated(giro)
	var dir_est: Vector2 = -dir_frente
	for pl: Dictionary in locales:
		var punto: Vector2 = p + Vector2(float(pl.lx), float(pl.ly)).rotated(giro)
		var entrada_calzada: Vector2 = punto + dir_frente * 6.5
		if not via_d.is_empty() and via_d.has("curva"):
			var curva: Curve2D = via_d.curva
			entrada_calzada = curva.get_closest_point(punto)
			var dist_eje: float = punto.distance_to(entrada_calzada)
			var min_dist: float = calzada_media + 1.05
			if dist_eje < min_dist and dist_eje > 0.01:
				var hacia_casa: Vector2 = (punto - entrada_calzada).normalized()
				var ajuste: float = minf(min_dist - dist_eje, 1.4)
				punto = punto + hacia_casa * ajuste
		r.append({
			"edificio": int(o.id),
			"tipo": tipo,
			"punto": punto,
			"dir": dir_est,
			"entrada_calzada": entrada_calzada,
			"solo_policia": bool(pl.solo_policia),
			"largo_max": float(pl.largo_max),
		})
	return r

static func acera_defecto(tipo: String, perfil := "doble") -> Dictionary:
	if tipo=="Calle":
		return {lado="ambos",ancho=ACERA*.5 if perfil=="unica" else ACERA,franja_verde=false,material="hormigon"}
	return {lado="ninguno",ancho=0.,franja_verde=false,material="hormigon"}

func configurar_acera(via_id: int, cfg: Dictionary) -> bool:
	if not vias.has(via_id) or via_id <= 0:
		return false
	var via: Dictionary = vias[via_id]
	var anterior := TrazadoVial.acera(via)
	var nueva := TrazadoVial.acera(via, cfg)
	if TrazadoVial.validar(via, nueva):
		return false
	if nueva != anterior:
		_registrar({id = via_id, clase = "acera", cfg = nueva}, true,
			{id = via_id, clase = "acera", cfg = anterior})
	return true


func _aplicar_acera(operacion: Dictionary) -> void:
	var via: Dictionary = vias[operacion.id]
	via.acera_cfg = operacion.cfg.duplicate()
	revision += 1
	acera_modificada.emit(via)
	detalle_modificado.emit()


func configurar_cruce(nodo: Vector2i, cfg: Dictionary) -> bool:
	var tipo_c: String = str(cfg.get("tipo","ninguno"))
	if tipo_c not in ["ninguno","pare","ceda","semaforo"]:
		return false
	if tipo_c=="ninguno":
		controles_cruce.erase(nodo)
	else:
		controles_cruce[nodo] = {
			tipo=tipo_c,
			ciclo=clampf(float(cfg.get("ciclo",37.)),12.,90.),
			fase_offset=float(cfg.get("fase_offset",0.)),
			prioritaria_via=int(cfg.get("prioritaria_via",-1)),
		}
	revision += 1
	red.reconstruir(vias,mapa)
	detalle_modificado.emit()
	return true

func quitar_control_cruce(nodo: Vector2i) -> void:
	if controles_cruce.erase(nodo):
		revision += 1
		red.reconstruir(vias,mapa)
		detalle_modificado.emit()

const TIPOS_SENAL := [
	"pare","ceda","vel_max","dir_obligatoria","sentido_unico","no_entrar",
	"no_virar_izq","no_virar_der","no_estacionar","paso_peatonal",
	"zona_escolar","resalto","curva_peligrosa","nombre_calle","destino"
]

func colocar_senal(tipo_s: String, p: Vector2, giro_s := 0., via_id := -1, valor := 30, texto := "", signo := 1) -> Dictionary:
	if tipo_s not in TIPOS_SENAL or not p.is_finite():
		return {}
	if via_id<0:
		var c_ref := cerca(p)
		if c_ref.id>=0 and c_ref.d<=14.:
			via_id = int(c_ref.id)
	var id_s := siguiente_extra
	siguiente_extra += 1
	var s := {id=id_s,tipo=tipo_s,p=p,giro=giro_s,via=via_id,signo=signo,valor=valor,texto=texto}
	senales[id_s] = s
	revision += 1
	detalle_modificado.emit()
	return s

func quitar_senal(id_s: int) -> bool:
	if not senales.erase(id_s):
		return false
	revision += 1
	detalle_modificado.emit()
	return true

const TIPOS_MOBILIARIO := [
	"farol","poste_electrico","basurero","banca","paradero","bolardo",
	"jardinera","arbol_urbano","reja","hidrante","letrero_calle","barrera_vial",
	"fuente_agua","juegos_plaza","kiosco","reloj_plaza","bandera","bicicletero"
]

func pintar_pavimento(centro: Vector2, radio: float, tipo_p: String, forma := "redondo") -> int:
	if not centro.is_finite():
		return 0
	var quitar := tipo_p == "quitar"
	if not quitar and tipo_p not in TIPOS_PAVIMENTO:
		return 0
	var r := clampf(radio, 0.5, 20.0)
	var x0 := floori((centro.x - r) / PASO_PAVIMENTO)
	var x1 := floori((centro.x + r - 0.01) / PASO_PAVIMENTO)
	var z0 := floori((centro.y - r) / PASO_PAVIMENTO)
	var z1 := floori((centro.y + r - 0.01) / PASO_PAVIMENTO)
	var es_redondo := forma == "redondo"
	var cambiados := 0
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var wx := (float(cx) + 0.5) * PASO_PAVIMENTO
			var wz := (float(cz) + 0.5) * PASO_PAVIMENTO
			if maxf(absf(wx), absf(wz)) > 254.0:
				continue
			if es_redondo:
				if (Vector2(wx, wz) - centro).length() > r:
					continue
			else:
				if maxf(absf(wx - centro.x), absf(wz - centro.y)) > r:
					continue
			var k := Vector2i(cx, cz)
			if quitar:
				if pavimentos.erase(k):
					cambiados += 1
			else:
				if pavimentos.get(k, "") != tipo_p:
					pavimentos[k] = tipo_p
					cambiados += 1
	if cambiados > 0:
		revision += 1
		detalle_modificado.emit()
	return cambiados

static func derecha_2d(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x)

static func giro_hacia(dir: Vector2) -> float:
	return atan2(-dir.x, dir.y)

static func brazos_cruce(vias_dict: Dictionary, nodos_dict: Dictionary, nodo: Vector2i) -> Array[Dictionary]:
	var brazos: Array[Dictionary] = []
	var conexiones: Dictionary = nodos_dict.get(nodo, {})
	for vid_v: Variant in conexiones:
		var vid := int(vid_v)
		if not vias_dict.has(vid):
			continue
		var v: Dictionary = vias_dict[vid]
		var s_corte: float = float(conexiones[vid_v])
		var curva: Curve2D = v.curva
		var largo: float = float(v.largo)
		var est: Array[float] = [0.0, largo]
		for k: Vector2i in v.cortes:
			var sc := float(v.cortes[k])
			if not (sc in est):
				est.append(sc)
		est.sort()
		if s_corte > 2.5:
			var prev_s := 0.0
			for st: float in est:
				if st < s_corte - 0.1:
					prev_s = st
			var p0 := curva.sample_baked(maxf(0.0, s_corte - 1.2))
			var p1 := curva.sample_baked(s_corte)
			var dir := (p1 - p0).normalized()
			if dir.length_squared() < 0.01:
				dir = Vector2.RIGHT
			var entra: bool = true if str(v.perfil) == "doble" else (1 == (-1 if bool(v.inversa) else 1))
			brazos.append({
				via_id = vid,
				via = v,
				s_corte = s_corte,
				signo_hacia = 1,
				largo_brazo = s_corte - prev_s,
				dir_hacia = dir,
				derecha = derecha_2d(dir),
				entra = entra,
			})
		if s_corte < largo - 2.5:
			var next_s := largo
			for st: float in est:
				if st > s_corte + 0.1:
					next_s = st
					break
			var p0 := curva.sample_baked(minf(largo, s_corte + 1.2))
			var p1 := curva.sample_baked(s_corte)
			var dir := (p1 - p0).normalized()
			if dir.length_squared() < 0.01:
				dir = Vector2.LEFT
			var entra: bool = true if str(v.perfil) == "doble" else (-1 == (-1 if bool(v.inversa) else 1))
			brazos.append({
				via_id = vid,
				via = v,
				s_corte = s_corte,
				signo_hacia = -1,
				largo_brazo = next_s - s_corte,
				dir_hacia = dir,
				derecha = derecha_2d(dir),
				entra = entra,
			})
	for i in brazos.size():
		var a: Dictionary = brazos[i]
		var r_calz := 0.0
		for j in brazos.size():
			if i == j:
				continue
			var b: Dictionary = brazos[j]
			if int(b.via_id) == int(a.via_id):
				continue
			if absf((a.dir_hacia as Vector2).dot(b.dir_hacia as Vector2)) < 0.88:
				r_calz = maxf(r_calz, float(b.via.calzada) * 0.5)
		if r_calz <= 0.01:
			r_calz = 3.0
		var r_borde := r_calz + 0.55
		a.r_calzada_cruce = r_calz
		a.r_borde_cruce = r_borde
		a.d_cebra_centro = r_borde + 1.15
		a.d_detencion = r_borde + 3.05
		a.d_poste = r_borde + 2.95
	return brazos

func punto_libre_de_calzadas(p: Vector2, margen := 0.45, ignorar_via := -1) -> bool:
	for vid_v: Variant in vias:
		var vid := int(vid_v)
		if vid == ignorar_via:
			continue
		var v: Dictionary = vias[vid]
		var q: Vector2 = v.curva.get_closest_point(p)
		if p.distance_to(q) < float(v.calzada) * 0.5 + margen:
			return false
	return true

func validar_mobiliario(p: Vector2, tipo_m: String) -> String:
	if tipo_m not in TIPOS_MOBILIARIO or not p.is_finite():
		return "Tipo o posición inválida"
	var margen := 0.45
	if tipo_m == "paradero":
		margen = 0.95
	elif tipo_m in ["arbol_urbano", "jardinera"]:
		margen = 0.65
	elif tipo_m == "barrera_vial":
		margen = 0.10
	if tipo_m != "barrera_vial" and not punto_libre_de_calzadas(p, margen):
		return "No bloquear la calzada vehicular"
	if tipo_m != "letrero_calle":
		for k: Vector2i in nodos:
			if p.distance_to(Vector2(k.x, k.y)) < 6.0:
				return "No bloquear esquina ni cruce peatonal"
	for o: Dictionary in objetos.values():
		if o.clase!="obra":
			continue
		if distancia(o,p)<0.15:
			return "Sobre una construcción"
		if int(o.via)>=0 and p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.acceso,o.frente))<1.25:
			return "No bloquear acceso peatonal"
		if bool(o.get("garaje",false)) and int(o.via)>=0 and p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.entrada,o.salida))<1.75:
			return "No bloquear entrada vehicular"
	return ""

func colocar_mobiliario(tipo_m: String, p: Vector2, giro_m := 0., via_id := -1, validar := true) -> Dictionary:
	if validar and validar_mobiliario(p,tipo_m)!="":
		return {}
	if via_id<0:
		var c_ref := cerca(p)
		if c_ref.id>=0 and c_ref.d<=16.:
			via_id = int(c_ref.id)
	var id_m := siguiente_extra
	siguiente_extra += 1
	var m := {id=id_m,tipo=tipo_m,p=p,giro=giro_m,via=via_id}
	mobiliario[id_m] = m
	revision += 1
	detalle_modificado.emit()
	return m

func quitar_mobiliario(id_m: int) -> bool:
	if not mobiliario.erase(id_m):
		return false
	revision += 1
	detalle_modificado.emit()
	return true

func quitar_extra_cerca(p: Vector2, radio := 2.8) -> String:
	var best_s := -1
	var d_s := radio
	for sid_v: Variant in senales:
		var sid := int(sid_v)
		var d: float = p.distance_to(senales[sid].p)
		if d < d_s:
			d_s = d
			best_s = sid
	if best_s >= 0:
		var tipo_s := str(senales[best_s].tipo)
		senales.erase(best_s)
		revision += 1
		detalle_modificado.emit()
		return "Señal %s retirada" % tipo_s
	var best_m := -1
	var d_m := radio
	for mid_v: Variant in mobiliario:
		var mid := int(mid_v)
		var d: float = p.distance_to(mobiliario[mid].p)
		if d < d_m:
			d_m = d
			best_m = mid
	if best_m >= 0:
		var tipo_m := str(mobiliario[best_m].tipo)
		mobiliario.erase(best_m)
		revision += 1
		detalle_modificado.emit()
		return "Mobiliario %s retirado" % tipo_m
	var best_k := Vector2i.ZERO
	var d_k := 6.0
	var hallado := false
	for k: Vector2i in controles_cruce:
		var d: float = p.distance_to(Vector2(k.x, k.y))
		if d < d_k:
			d_k = d
			best_k = k
			hallado = true
	if hallado:
		var tipo_c := str(controles_cruce[best_k].tipo)
		controles_cruce.erase(best_k)
		revision += 1
		red.reconstruir(vias, mapa)
		detalle_modificado.emit()
		return "Control %s retirado del cruce" % tipo_c
	return ""

## Distribuye automáticamente alumbrado, basureros, bancas, hidrantes y letreros
## coherentes sobre las veredas de una vía sin bloquear accesos ni calzadas.
func equipar_via(via_id: int) -> int:
	if not vias.has(via_id) or via_id<=0:
		return 0
	var v: Dictionary = vias[via_id]
	if str(v.tipo) == "Tierra":
		return 0
	var cfg: Dictionary = v.get("acera_cfg", acera_defecto(v.tipo, v.perfil))
	var lado_cfg := str(cfg.get("lado", "ninguno"))
	if lado_cfg == "ninguno":
		return 0
	var lados: Array[float] = []
	if lado_cfg in ["ambos", "derecha"]:
		lados.append(1.0)
	if lado_cfg in ["ambos", "izquierda"]:
		lados.append(-1.0)
	var curva: Curve2D = v.curva
	var largo: float = v.largo
	var lat: float = float(v.calzada)*.5 + 0.65
	var puestos := 0
	var paso := 22.0
	var s := 9.0
	var par := 0
	while s < largo - 6.0:
		var cerca_corte := false
		for k: Vector2i in v.cortes:
			if absf(s - float(v.cortes[k])) < 7.5:
				cerca_corte = true
				break
		if cerca_corte:
			s += 4.5
			continue
		var pt := curva.sample_baked(s)
		var dir := (curva.sample_baked(minf(largo,s+0.5))-curva.sample_baked(maxf(0.,s-0.5))).normalized()
		var der := derecha_2d(dir)
		var lado: float = lados[par % lados.size()]
		var pos_f := pt + der * lado * lat
		var giro_calzada := giro_hacia(-der * lado)
		if not colocar_mobiliario("farol", pos_f, giro_calzada, via_id, true).is_empty():
			puestos += 1
		if par%2==0 and s+8.0 < largo - 6.0:
			var sc2 := s+8.0
			var libre2 := true
			for k: Vector2i in v.cortes:
				if absf(sc2 - float(v.cortes[k])) < 7.5:
					libre2 = false
					break
			if libre2:
				var pt2 := curva.sample_baked(sc2)
				var dir2 := (curva.sample_baked(minf(largo,sc2+0.5))-curva.sample_baked(maxf(0.,sc2-0.5))).normalized()
				var der2 := derecha_2d(dir2)
				var lado2: float = lados[0]
				if not colocar_mobiliario("basurero", pt2 + der2 * lado2 * lat, giro_hacia(-der2 * lado2), via_id, true).is_empty():
					puestos += 1
		if par%3==1 and s+5.0 < largo - 6.0:
			var sc3 := s+5.0
			var libre3 := true
			for k: Vector2i in v.cortes:
				if absf(sc3 - float(v.cortes[k])) < 7.5:
					libre3 = false
					break
			if libre3:
				var pt3 := curva.sample_baked(sc3)
				var dir3 := (curva.sample_baked(minf(largo,sc3+0.5))-curva.sample_baked(maxf(0.,sc3-0.5))).normalized()
				var der3 := derecha_2d(dir3)
				var lado3: float = lados[mini(1, lados.size()-1)] if lados.size() == 1 else -1.0
				if not colocar_mobiliario("banca", pt3 + der3 * lado3 * lat, giro_hacia(-der3 * lado3), via_id, true).is_empty():
					puestos += 1
		if par==1 and s+3.0 < largo - 6.0:
			var sc4 := s+3.0
			var libre4 := true
			for k: Vector2i in v.cortes:
				if absf(sc4 - float(v.cortes[k])) < 7.5:
					libre4 = false
					break
			if libre4:
				var pt4 := curva.sample_baked(sc4)
				var dir4 := (curva.sample_baked(minf(largo,sc4+0.5))-curva.sample_baked(maxf(0.,sc4-0.5))).normalized()
				var der4 := derecha_2d(dir4)
				var lado4: float = lados[0]
				if not colocar_mobiliario("hidrante", pt4 + der4 * lado4 * (lat-0.08), giro_hacia(-der4 * lado4), via_id, true).is_empty():
					puestos += 1
		s += paso
		par += 1
	return puestos

func separado(a: Dictionary,b: Dictionary,e: Vector2) -> bool:
	var radio := margen
	for o: Dictionary in [a,b]:
		radio += e.rotated(-o.giro).abs().dot(o.tam)*.5
	return absf(e.dot(a.p-b.p))>radio

## La propuesta comparte el eje, pero no las colecciones de cortes e intervalos
## modificables. Ni la previsualización ni el rechazo tocan el estado en juego.
func convertir(id: int,tipo: String,perfil: String,inversa := false) -> Dictionary:
	if id<=0 or not vias.has(id):
		return {error="Selecciona una vía construida"}
	var base: Dictionary = vias[id]
	var nueva := dict_via(base.curva,tipo,id,perfil,inversa)
	if nueva.error:
		return nueva
	for dato: String in ["control","media","nivelacion","conexiones","pendiente"]:
		nueva[dato] = base[dato]
	nueva.cortes = base.cortes.duplicate()
	nueva.tramos = base.tramos.duplicate()
	nueva.conversion = true
	if tipo == base.tipo:
		nueva.acera_cfg = TrazadoVial.acera(base)
	if tipo==base.tipo and perfil==base.perfil and inversa==base.inversa:
		nueva.error = "Esta vía ya tiene ese perfil"
	elif ocupacion.is_valid() and ocupacion.call(id):
		nueva.error = OCUPADA
	elif nueva.ancho>base.ancho:
		nueva.error = _validar_ampliacion(nueva)
	if not nueva.error:
		nueva.error = TrazadoVial.validar(nueva)
	if not nueva.error:
		nueva.error = _validar_red(nueva)
	return nueva

func _validar_ampliacion(v: Dictionary) -> String:
	if v.pendiente>max_pendiente:
		return "La pendiente no permite ampliar la vía"
	var c: Curve2D = v.curva
	for o: Dictionary in objetos.values():
		if o.id==v.id:
			continue
		if o.clase!="via":
			if not v.caja.grow(o.tam.length()).has_point(o.p):
				continue
			for i in ceili(v.largo*2)+1:
				if distancia(o,c.sample_baked(i*.5))<v.ancho*.5+.25:
					return "La ampliación invade %s #%d"%["la parcela" if o.clase=="solar" else "el edificio",o.id]
		elif o.caja.intersects(v.caja) and _paralelas_solapadas(v,o):
			return "La ampliación invade la vía #%d"%o.id
	return ""

func _paralelas_solapadas(v: Dictionary,o: Dictionary) -> bool:
	var c: Curve2D = v.curva
	var otra: Curve2D = o.curva
	var espacio: float = (v.ancho+o.ancho)*.5
	for i in ceili(v.largo)+1:
		var p := c.sample_baked(i)
		var s := otra.get_closest_offset(p)
		var q := otra.sample_baked(s)
		if p.distance_to(q)>=espacio-.01 or s<.05 or s>o.largo-.05:
			continue
		var tangente := (c.sample_baked(i+.5)-c.sample_baked(i-.5)).normalized()
		var direccion := (otra.sample_baked(s+.5)-otra.sample_baked(s-.5)).normalized()
		if absf(tangente.dot(direccion))<.9:
			continue
		var cruce := false
		for n: Vector2i in v.cortes:
			if o.cortes.has(n) and absf(v.cortes[n]-i)<espacio:
				cruce = true
				break
		if not cruce:
			return true
	return false

func _validar_red(v: Dictionary) -> String:
	var temporal := vias.duplicate()
	temporal[v.id] = v
	var futura := red.duplicar_base()
	futura.reconstruir(temporal,mapa)
	if not futura.errores.is_empty():
		return futura.errores.front()
	if puede_convertir.is_valid() and not puede_convertir.call(futura):
		return "Un vehículo perdería su salida. Cierra el acceso y espera a que salga."
	v.aviso = futura.avisos.get(v.id,"")
	for o: Dictionary in objetos.values():
		if o.clase=="obra" and futura.avisos.has(o.via) and not red.avisos.has(o.via):
			v.aviso = "El edificio #%d perderá acceso de retorno."%o.id
			break
	return ""

func confirmar(o: Dictionary) -> bool:
	if o.is_empty() or o.error!="" or o.revision!=revision:
		return false
	if o.get("conversion",false):
		# La flota puede haberse movido desde la propuesta.
		if ocupacion.is_valid() and ocupacion.call(o.id):
			o.error = OCUPADA
			return false
		o.error = _validar_red(o)
		if o.error:
			return false
		_registrar(o,true,vias[o.id])
		return true
	if o.clase=="via" and validar_union.is_valid():
		o.error = validar_union.call(o)
		if o.error:
			return false
	if o.id!=siguiente:
		return false
	siguiente += 1
	_registrar(o,true)
	return true

signal tala_modificada(puntos: Array)
var talados := {}

func talar(puntos: Array) -> bool:
	var nuevos := {}
	for p: Vector2 in puntos:
		if p.is_finite() and absf(p.x)<=256 and absf(p.y)<=256 and not talados.has(p):
			nuevos[p] = true
	if nuevos.is_empty():
		return false
	_registrar({id=-1,clase="tala",puntos=nuevos.keys()},true)
	return true

func demoler(id: int) -> void:
	if ocupacion.is_valid() and ocupacion.call(id):
		return
	if objetos.has(id) and not objetos[id].get("edificio",0):
		_registrar(objetos[id],false)

func _registrar(o: Dictionary,alta: bool,anterior := {}) -> void:
	futuros.clear()
	historial.append([o,alta] if anterior.is_empty() else [o,alta,anterior])
	if historial.size()>30:
		historial.pop_front()
	if o.clase == "acera":
		_aplicar_acera(o)
	elif anterior.is_empty():
		_aplicar(o,alta)
	else:
		_reemplazar(o)

func _reemplazar(v: Dictionary) -> void:
	var anterior: Dictionary = vias[v.id]
	revision += 1
	vias[v.id] = v
	objetos[v.id] = v
	red.reconstruir(vias,mapa)
	# Las contribuciones de terreno requieren retirar la capa anterior. Los
	# observadores reciben en ambas notificaciones una red ya consistente.
	cambio.emit(anterior,false)
	cambio.emit(v,true)
	for o: Dictionary in objetos.values():
		if o.clase=="obra" and o.via==v.id:
			acceso_modificado.emit(o)

func revertir(rehacer := false) -> void:
	rechazo = ""
	var origen := futuros if rehacer else historial
	var destino := historial if rehacer else futuros
	if not origen.is_empty():
		var paso: Array = origen.back()
		if paso[0].clase == "acera":
			origen.pop_back()
			destino.append(paso)
			_aplicar_acera(paso[0] if rehacer else paso[2])
			return
		var conversion := paso.size()==3
		if (conversion or bool(paso[1])!=rehacer) and ocupacion.is_valid() and ocupacion.call(paso[0].id):
			return
		var objeto: Dictionary = paso[2] if conversion and not rehacer else paso[0]
		if conversion and not _validar_red(objeto).is_empty():
			return
		if not conversion and objeto.clase=="via" and bool(paso[1])==rehacer and validar_union.is_valid():
			rechazo = validar_union.call(objeto)
			if rechazo:
				return
		origen.pop_back()
		destino.append(paso)
		if conversion:
			_reemplazar(objeto)
		else:
			_aplicar(objeto,paso[1] if rehacer else not paso[1])

func _aplicar(o: Dictionary,alta: bool) -> void:
	revision += 1
	if o.clase=="tala":
		for p: Vector2 in o.puntos:
			if alta:
				talados[p] = true
			else:
				talados.erase(p)
		tala_modificada.emit(o.puntos)
		return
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
			o.accesos_previos = {}
			for solar: Dictionary in objetos.values():
				if solar.get("via",-1)==o.id:
					o.accesos_previos[solar.id] = [solar.frente,solar.salida]
			vias.erase(o.id)
			for clave: Vector2i in o.cortes:
				var brazos: Dictionary = nodos[clave]
				brazos.erase(o.id)
				if brazos.size()==1:
					vias[brazos.keys()[0]].cortes.erase(clave)
					nodos.erase(clave)
					controles_cruce.erase(clave)
			o.cortes.clear()
			for sid_v: Variant in senales.keys():
				if int(senales[sid_v].get("via",-1))==o.id:
					senales.erase(sid_v)
			for mid_v: Variant in mobiliario.keys():
				if int(mobiliario[mid_v].get("via",-1))==o.id:
					mobiliario.erase(mid_v)
		for v: Dictionary in vias.values():
			if v.caja.intersects(o.caja):
				_dividir(v)
		red.reconstruir(vias,mapa)
		for vecino: Dictionary in objetos.values():
			if alta and o.get("accesos_previos",{}).has(vecino.id):
				vecino.via = o.id
				vecino.frente = o.accesos_previos[vecino.id][0]
				vecino.salida = o.accesos_previos[vecino.id][1]
				acceso_modificado.emit(vecino)
				continue
			if vecino.clase=="via" or (vecino.via>=0 and vecino.via!=o.id):
				continue
			var r := cerca(vecino.p)
			var frente: Vector2 = vias[r.id].curva.get_closest_point(vecino.acceso)
			var orientado: bool = vecino.clase=="solar" or (frente-vecino.acceso).dot(Vector2.DOWN.rotated(vecino.giro))>=7
			vecino.via = r.id if r.d<=vecino.tam.y*.5+16 and orientado else -1
			vecino.frente = frente if vecino.via>=0 else vecino.acceso
			vecino.salida = vias[r.id].curva.get_closest_point(vecino.entrada) if vecino.via>=0 else vecino.entrada
			acceso_modificado.emit(vecino)
	elif o.get("solar",0):
		objetos[o.solar].edificio = o.id if alta else 0
	cambio.emit(o,alta)

func _dividir(v: Dictionary) -> void:
	var estaciones := {0.0:Vector2i(v.curva.sample_baked(0).round())}
	estaciones[v.largo] = Vector2i(v.curva.sample_baked(v.largo).round())
	for k: Vector2i in v.cortes:
		estaciones[v.cortes[k]] = k
	var limites := estaciones.keys()
	limites.sort()
	v.tramos.clear()
	for i in limites.size()-1:
		var a: float = limites[i]
		var b: float = limites[i+1]
		if b-a<.05:
			continue
		var inicio: Vector2 = v.curva.sample_baked(a)
		var fin: Vector2 = v.curva.sample_baked(b)
		v.tramos.append({id="%d/%s/%s"%[v.id,estaciones[a],estaciones[b]],via=v.id,
			inicio=estaciones[a],fin=estaciones[b],desde=a,hasta=b,largo=b-a,
			cotas=Vector2(altura(inicio),altura(fin))})

func red_previa(v: Dictionary) -> Dictionary:
	var candidatas := vias.duplicate()
	var uniones := nodos.duplicate(true)
	var via := v.duplicate()
	via.cortes = v.cortes.duplicate()
	candidatas[v.id] = via
	if v.get("conversion", false):
		return {vias = candidatas, nodos = uniones}
	for otra: Dictionary in vias.values():
		if otra.id == via.id or not (via.caja as Rect2).intersects(otra.caja):
			continue
		var puntos := _encuentros(via, otra)
		if puntos.is_empty():
			continue
		var vecina := otra.duplicate()
		vecina.cortes = otra.cortes.duplicate()
		candidatas[otra.id] = vecina
		for p: Vector2 in puntos:
			_registrar_cruce(via, vecina, p, uniones)
	return {vias = candidatas, nodos = uniones}


func _conectar(a: Dictionary, b: Dictionary) -> void:
	for q: Vector2 in _encuentros(a, b):
		_registrar_cruce(a, b, q, nodos)


func _registrar_cruce(a: Dictionary, b: Dictionary, q: Vector2, uniones: Dictionary) -> void:
	var nodo := Vector2i(q.round())
	for curva: Curve2D in [a.curva, b.curva]:
		for extremo: Vector2 in [curva.sample_baked(0), curva.sample_baked(curva.get_baked_length())]:
			if extremo.distance_to(q) < 0.6:
				nodo = Vector2i(extremo.round())
	if not uniones.has(nodo):
		uniones[nodo] = {}
	for via: Dictionary in [a, b]:
		var s: float = via.curva.get_closest_offset(q)
		var corte: float = 0.0 if s < 0.6 else (via.largo if s > via.largo - 0.6 else s)
		uniones[nodo][via.id] = corte
		via.cortes[nodo] = corte


func _encuentros(a: Dictionary,b: Dictionary) -> PackedVector2Array:
	var puntos := PackedVector2Array()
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
		# Refinar también el punto de cruce de dos curvas entre muestras.
		for j in 5:
			q = cb.get_closest_point(ca.get_closest_point(q))
		puntos.append(q)
	return puntos

func registrar_vivienda_personalizada(reg: Dictionary) -> void:
	var doc_id := str(reg.get("id", ""))
	if doc_id.is_empty():
		return
	viviendas_personalizadas[doc_id] = reg
	revision += 1

func quitar_vivienda_personalizada(doc_id: String) -> bool:
	if not viviendas_personalizadas.has(doc_id):
		return false
	viviendas_personalizadas.erase(doc_id)
	revision += 1
	return true

func consultar_viviendas_personalizadas() -> Array:
	return viviendas_personalizadas.values()

func avanzar(dt: float) -> void:
	reloj += dt
	while reloj>=1./30:
		reloj -= 1./30
		for o: Dictionary in objetos.values():
			if o.clase=="obra" and o.etapa<5:
				o.tiempo += 1./30
				avance_obras += 1./30
				actualizar(o)

func actualizar(o: Dictionary) -> void:
	o.tiempo = minf(o.tiempo,duracion)
	var nivel := mini(5,1+floori(4*o.tiempo/duracion+1e-6))
	if nivel!=o.etapa:
		o.etapa = nivel
		avance_obras += 1
		etapa.emit(o)

func seleccionar(p: Vector2) -> int:
	var id := -1
	for o: Dictionary in objetos.values():
		if o.clase!="via" and distancia(o,p)<=0:
			if o.clase=="obra":
				return o.id
			id = o.id
	var r := cerca(p)
	return r.id if id<0 and r.d<vias[r.id].ancho*.5 else id
