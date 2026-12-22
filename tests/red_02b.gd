extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
var fallos := 0

func exigir(ok: bool,etiqueta: String) -> void:
	if not ok:
		push_error(etiqueta)
		fallos += 1

func _initialize() -> void:
	var mapa := Ciudad.Mapa.new(37127)
	for tipo: String in Ciudad.PERFILES:
		var c := Ciudad.new(mapa)
		exigir(c.confirmar(c.trazar(Vector2(0,3),Vector2(0,43),tipo)),"recta "+tipo)
		exigir(c.confirmar(c.trazar(Vector2(0,43),Vector2(30,73),tipo,Vector2(0,73))),"curva "+tipo)
		exigir(c.confirmar(c.trazar(Vector2(30,73),Vector2(58,99),tipo,Vector2(58,73))),"curvas "+tipo)
		exigir(c.red.errores.is_empty(),"invariantes")
	var c := Ciudad.new(mapa)
	exigir(c.confirmar(c.trazar(Vector2(0,3),Vector2(0,43))),"acceso")
	exigir(c.confirmar(c.trazar(Vector2(0,50.2),Vector2(0,90))),"aislada")
	exigir(c.confirmar(c.trazar(Vector2(0,43),Vector2(0,50.2))),"7.2 m")
	exigir(c.red.alcanzables.has(Vector2i(0,90)),"conexión corta navegable")
	var rev := c.revision
	exigir(not c.confirmar(c.trazar(Vector2.ZERO,Vector2.ZERO)),"longitud cero")
	exigir(not c.confirmar(c.trazar(Vector2(0,43),Vector2(0,50.2))) and c.revision==rev,"duplicado")
	exigir(c.confirmar(c.trazar(Vector2(-50,70),Vector2(50,70),"Tierra")),"X")
	exigir(c.confirmar(c.trazar(Vector2(20,70),Vector2(43,99))),"oblicua")
	for id: String in c.red.carriles:
		var carril: Dictionary = c.red.carriles[id]
		exigir(c.vias.has(carril.via) and carril.largo>0 and c.red.cruces.has(carril.fin),"propiedad")
		for otro: String in carril.salidas:
			exigir(c.red.conectores.has(id+">"+otro) and c.red.carriles[otro].inicio==carril.fin,"giro")
	c.revertir()
	c.revertir()
	exigir(c.vias[2].tramos.size()==1 and c.red.errores.is_empty(),"deshacer X")
	pendientes(mapa)
	trafico(mapa)
	if not fallos:
		print("RED_02B_OK")
	quit(int(fallos>0))

func pendientes(m: RefCounted) -> void:
	var mejor := INF
	var muestra := {}
	var c := Ciudad.new(m)
	for x in range(-215,200,8):
		for y in range(20,121,7):
			var a := Vector2(x,y)
			var b := a+Vector2(40.3,0)
			var v := c.trazar(a,b)
			if not v.error and absf(v.pendiente-.272)<mejor:
				mejor = absf(v.pendiente-.272)
				muestra = {inicio=a,max5=v.pendiente,media=v.media}
	print("PENDIENTE ",muestra)
	exigir(not muestra.is_empty() and muestra.max5>=muestra.media,"máxima y media")

func trafico(m: RefCounted) -> void:
	var c := Ciudad.new(m)
	var t := Transito.new(m)
	t.desvio = Transito.Desvio.new(c)
	var d := t.desvio
	exigir(c.confirmar(c.trazar(Vector2(0,3),Vector2(0,43))),"calle 40")
	var ampliada := false
	var superada := false
	var maximo := 0
	var esperado := -1
	for i in 2700:
		t.avanzar(1./30)
		if not ampliada and d.activo and d.urbanos[d.coche].distancia>16:
			esperado = d.coche
			var p := t.pose(t.flota[esperado]).origin
			c.demoler(1)
			c.revertir()
			exigir(c.vias.has(1) and c.historial.size()==1 and c.futuros.is_empty(),"demoler y deshacer ocupado")
			exigir(c.confirmar(c.trazar(Vector2(0,43),Vector2(0,83))),"prolongar a 80")
			exigir(t.pose(t.flota[esperado]).origin.distance_to(p)<.15,"sin salto")
			ampliada = true
		if d.urbanos.has(esperado) and d.urbanos[esperado].punto.y>65:
			superada = true
		maximo = maxi(maximo,d.urbanos.size())
	exigir(superada and d.recalculos>0 and d.completos>0,"recálculo y retorno")
	print("TRAFICO recta ",maximo," retornos ",d.completos," recalculos ",d.recalculos)
	c = Ciudad.new(m)
	Barrio.calles(c)
	t = Transito.new(m)
	t.desvio = Transito.Desvio.new(c)
	d = t.desvio
	var peor := 0.
	maximo = 0
	for i in 600:
		t.avanzar(1)
		maximo = maxi(maximo,d.urbanos.size())
		peor = maxf(peor,d.demora)
	exigir(peor<12,"espera máxima al regresar %.2f"%peor)
	print("TRAFICO barrio ",maximo," retornos ",d.completos," espera ",peor," planes_us ",d.plan_us)
	exigir(maximo>=5 and d.completos>0 and t.flota.size()==56,"concurrencia")
