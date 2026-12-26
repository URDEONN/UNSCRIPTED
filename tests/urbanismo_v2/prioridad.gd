extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const T = preload("res://simulation/vehicles/transito.gd")

func _initialize() -> void:
	var c := Ciudad.new(Ciudad.Mapa.new(37127))
	c.confirmar(c.trazar(Vector2(0,3),Vector2(0,115)))
	c.confirmar(c.trazar(Vector2(-65,55),Vector2(65,55)))
	var nodo := Vector2i(0,55)
	c.configurar_cruce(nodo,{tipo="semaforo"})
	var t := T.new(c.mapa)
	t.desvio = T.Desvio.new(c)
	var d := t.desvio
	var ctrl := d.control_trafico
	var grupos := ctrl._fases_de(c,nodo)
	for i in 2:
		var entrada: String = grupos[1-i][0]
		var salida := ""
		for dest: String in c.red.carriles[entrada].salidas:
			if c.red.conectores[entrada+">"+dest].giro<.25:
				salida = dest
		if salida=="":
			quit(2)
			return
		var v := d.nuevo(i,[entrada,salida,c.red.carriles[salida].inverso])
		v.distancia = v.tramos[0].hasta-v.largo*.5-.45
		v.espera = 30. if i==0 else 0.
		v.actualizar()
		d.urbanos[i] = v
		t.flota[i].velocidad = 0.
	t.ordenar()
	t.avanzar(T.PASO)
	var verde: String = grupos[0][0]
	if d.urbanos[0].retenido or not d.urbanos[1].retenido or t.flota[0].motivo!="semáforo":
		push_error("El rojo conservó prioridad")
		quit(1)
		return
	if ctrl.estado_luz(c,nodo,verde,15.)!="amarillo" or ctrl.estado_luz(c,nodo,verde,17.5)!="rojo":
		quit(1)
		return
	print("PRIORIDAD_V2_OK")
	quit()
