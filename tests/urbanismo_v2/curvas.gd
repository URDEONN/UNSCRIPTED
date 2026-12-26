extends SceneTree
## Una fila continua no debe quitarle indefinidamente el paso al bus interior.
const T = preload("res://simulation/vehicles/transito.gd")
var fallos := 0

func exigir(ok: bool, motivo: String) -> void:
	if not ok:
		fallos += 1
		push_error(motivo)

func _initialize() -> void:
	var m := T.Mapa.new(37127,T.Mapa.TRAVESIA)
	var t := T.new(m,2)
	for sentido in [1,-1]:
		var z := {}
		for zona: Dictionary in t.curvas.values():
			if zona.interior==sentido and (z.is_empty() or zona.radio<z.radio):
				z = zona
		exigir(not z.is_empty(),"Falta la curva de prueba")
		if z.is_empty():
			continue
		var entrada: float = z.desde if sentido==1 else z.hasta
		var salida: float = z.hasta if sentido==1 else z.desde
		var bus := t.flota[0 if sentido==1 else 2]
		var otro := t.flota[2 if sentido==1 else 0]
		var cola := t.flota[otro.id+1]
		t.flota[bus.id+1].s = 100.
		bus.tipo = 43
		bus.s = entrada-2.*sentido
		otro.s = salida-10.*sentido
		cola.s = salida+2.*sentido
		t.ordenar()
		var ceder := t._ceder_curvas()
		exigir(ceder.get(bus.id)==otro.id and not ceder.has(otro.id),"Respetar el vehículo ya dentro")
		exigir(ceder.get(cola.id)==bus.id,"Dejar un hueco al bus antes de entrar")
		otro.s = entrada-20.*sentido
		ceder = t._ceder_curvas()
		exigir(not ceder.has(bus.id) and ceder.has(cola.id),"Conceder el paso al despejarse")
		bus.s = salida+10.*sentido
		exigir(not t._ceder_curvas().has(cola.id),"Liberar el paso contrario")
		bus.s = entrada-2.*sentido
		bus.tipo = 0
		exigir(not t._ceder_curvas().has(cola.id),"No detener un cruce compatible")
		for i in range(z.desde-10,z.hasta+11):
			var p := t.centro_carril(i,sentido)
			var q := m.eje(i)
			var lateral := Vector2(p.x-q.x,p.z-q.z).length()
			exigir(lateral+T.Cat.obtener(44).w<=T.Mapa.CARRIL,"Ancho de pista en el centro del vehículo")
			exigir(p.distance_to(t.centro_carril(i-.01,sentido))<.03,"Discontinuidad de la trayectoria")
	if fallos==0:
		print("CURVAS_V2_OK")
	quit(int(fallos>0))
