extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
var fallos := 0

func verificar(valor: bool,nombre: String) -> void:
	if not valor:
		push_error(nombre)
		fallos += 1

func _initialize() -> void:
	var mapa := Ciudad.Mapa.new(37127)
	var c := Ciudad.new(mapa)
	var red := Ciudad.new(mapa)
	Barrio.calles(red)
	var prueba := Transito.new(mapa)
	prueba.desvio = Desvio.new(red)
	for i in 20:
		prueba.avanzar(30)
		var d := prueba.desvio
		verificar(d.demora<12,"interbloqueo al regresar")
	verificar(prueba.desvio.completos>=4,"retornos en 600 segundos")
	print("RETORNOS ",prueba.desvio.completos," distancia ",prueba.desvio.longitud_recorrida)
	var t := Transito.new(mapa)
	t.desvio = Desvio.new(c)
	t.avanzar(1.)
	var a := Vector2(0,3)
	var b := Vector2(4,118)
	verificar(not c.confirmar(c.trazar(a,Vector2(260,155))),"límite")
	c.max_pendiente = 0
	verificar(not c.confirmar(c.trazar(a,b)),"pendiente")
	c.max_pendiente = .32
	verificar(c.confirmar(c.trazar(a,b)),"recta")
	verificar(not c.confirmar(c.trazar(a,b)),"doble construcción")
	verificar(c.nodos[Vector2i(0,3)].size()==2,"T rural")
	var v := c.trazar(Vector2(-94,55),Vector2(111,55))
	verificar(c.confirmar(v) and v.tramos.size()==2 and c.vias[1].tramos.size()==2,"cruce de cuatro brazos")
	verificar(c.confirmar(c.trazar(Vector2(-94,55),Vector2(-51,111),"Ruta",Vector2(-109,109))),"curva y conexión por extremo")
	verificar(c.vias[3].largo>Vector2(-94,55).distance_to(Vector2(-51,111)),"longitud de arco")
	c.demoler(2)
	verificar(c.vias[1].tramos.size()==1 and c.vias[3].cortes.is_empty(),"reunificación")
	c.revertir()
	verificar(c.nodos.size()==3 and c.vias[1].tramos.size()==2,"restaurar conectividad")
	var cerca := true
	var anterior := Vector3.INF
	var id := -1
	var salto := 0.
	for i in 5400:
		t.avanzar(1./30)
		if t.desvio.activo:
			var p := t.pose(t.flota[t.desvio.coche]).origin
			if id==t.desvio.coche:
				salto = maxf(salto,p.distance_to(anterior))
			id = t.desvio.coche
			anterior = p
			cerca = cerca and c.cerca(Vector2(p.x,p.z)).d<3.5 and absf(p.y-mapa.altura(p.x,p.z))<.001
		else:
			id = -1
	print("DESVIO ",t.desvio.viajes," retornos ",t.desvio.completos," metros ",t.desvio.longitud_recorrida," salto ",salto," mínimo ",t.minima)
	verificar(cerca and salto<.7 and t.desvio.completos>0 and t.desvio.longitud_recorrida>120 and t.flota.size()==56 and t.minima>0,"ruta dinámica y retorno")
	var pos := Vector2(-42,40)
	var o := c.proponer("R02",pos,0.)
	verificar(c.confirmar(o),"casa sobre terreno irregular "+o.error)
	verificar(not c.confirmar(c.proponer("R01",pos,.2,false)),"solapamiento")
	verificar(not c.confirmar(c.proponer("R01",Vector2(28,55),0,false)),"asfalto ocupado")
	verificar(not c.confirmar(c.proponer("R01",Vector2(-255,255),0,false)),"fuera del mapa")
	verificar(not c.confirmar(c.proponer("R01",Vector2(35,40),PI,false)),"acceso invertido")
	verificar(c.confirmar(c.proponer("R01",Vector2(35,40),.23,false)),"rotación libre")
	t.desvio.cierres[2] = true
	for paso in 3600:
		if not t.desvio.ocupada(2):
			break
		t.avanzar(1./30)
	verificar(not t.desvio.ocupada(2),"vía liberada tras el cierre")
	c.demoler(2)
	verificar(o.via<0,"pérdida de acceso")
	c.revertir()
	verificar(o.via==2,"reconexión")
	for paso in 4:
		c.avanzar(5.01)
		verificar(o.etapa==paso+2,"avance real %d"%paso)
	c.demoler(o.id)
	c.revertir()
	verificar(c.objetos[o.id].etapa==5,"recuperar obra")
	var base := c.objetos.size()
	for i in 15:
		var x := c.proponer("R01",Vector2(-66,40),0)
		verificar(c.confirmar(x),"alta en historial")
		c.demoler(x.id)
	verificar(c.historial.size()==30,"límite de historial")
	for i in 30:
		c.revertir()
		verificar(c.objetos.size()==base+1-i%2,"sin duplicados al deshacer")
	for i in 30:
		c.revertir(true)
		verificar(c.objetos.size()==base+1-i%2,"sin duplicados al rehacer")
	c.revertir()
	c.demoler(o.id)
	verificar(c.futuros.is_empty(),"rama de historial")
	var firmas := []
	for i in 2:
		var d := Ciudad.new(mapa)
		Barrio.calles(d)
		Barrio.poblar(d)
		var firma := []
		var clases := {}
		var vacias := 0
		for obra: Dictionary in d.objetos.values():
			if obra.clase=="solar" and not obra.edificio:
				vacias += 1
			if obra.clase=="obra":
				firma.append([obra.id,obra.tipo,obra.p,obra.giro,obra.cota,obra.solar])
				clases[obra.tipo] = true
				verificar(obra.via>=0 and d.objetos[obra.solar].edificio==obra.id,"relación solar")
		verificar(firma.size()>=14 and clases.size()==7,"catálogo y barrio")
		firmas.append(firma)
		print("BARRIO ",firma.size()," solares ",vacias)
		verificar(vacias>=2,"solares vacantes")
		var usadas := 0
		for vial: int in d.vias:
			usadas += Barrio.ocupar(d,vial,["R01"])
		verificar(usadas>0,"desarrollo de solares vacantes")
	verificar(firmas[0]==firmas[1],"determinismo del barrio")
	print("RED_URBANA_OK" if fallos==0 else "FALLOS %d"%fallos)
	quit(int(fallos>0))
