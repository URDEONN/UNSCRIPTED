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
