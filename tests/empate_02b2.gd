extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Trafico = preload("res://simulation/vehicles/transito.gd")

func _initialize() -> void:
	var m := Ciudad.Mapa.new(37127)
	var c := Ciudad.new(m)
	if not c.confirmar(c.trazar(Vector2(0,3),Vector2(0,115))) or not c.confirmar(c.trazar(Vector2(-65,55),Vector2(65,55))):
		quit(1)
		return
	var n: Dictionary = c.red.cruces[Vector2i(0,55)]
	var salida: String = ""
	for id: String in n.salidas:
		if c.red.carriles[id].fin==Vector2i(0,115):
			salida = id
	var candidatos := []
	for id: String in n.entradas:
		if c.red.carriles[id].inicio.x!=0:
			candidatos.append([id,salida,c.red.carriles[salida].inverso])
	if candidatos.size()!=2:
		quit(1)
		return
	for orden: Array in [[0,1],[1,0]]:
		var t := Trafico.new(m)
		t.desvio = Trafico.Desvio.new(c)
		var d := t.desvio
		for id: int in orden:
			var v := d.nuevo(id,candidatos[id])
			v.distancia = v.tramos[0].hasta-v.largo*.5-.45
			v.actualizar()
			d.urbanos[id] = v
			t.flota[id].velocidad = 0.
		t.ordenar()
		t.avanzar(Trafico.PASO)
		if not d.urbanos[0].retenido or d.urbanos[1].retenido:
			push_error("Prioridad dependiente del orden de actualización "+str(orden))
			quit(1)
			return
	print("EMPATE_02B2_OK")
	quit()
