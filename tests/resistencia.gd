extends SceneTree

const Rural = preload("res://scenes/main/rural.gd")


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var escena: Rural = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(escena)
	current_scene = escena
	escena.set_process_unhandled_input(false)
	escena.controlado = true
	process_frame.connect(func() -> void: escena.simular(escena.get_process_delta_time()))
	await create_timer(3.).timeout
	var inicio := Time.get_ticks_msec()
	var siguiente := 0
	var archivo := FileAccess.open("res://captures/sprint_01/benchmarks/continua.csv",FileAccess.WRITE)
	var anterior := -1.0
	var vueltas := false
	archivo.store_line("segundos,nodos,bytes,video,distancia_minima,recorrido_minimo,fps")
	while siguiente<=300:
		await process_frame
		var segundos := (Time.get_ticks_msec()-inicio)*.001
		if segundos<siguiente:
			continue
		var menor := INF
		for v in escena.trafico.flota:
			menor = minf(menor,v.recorrido)
		if menor<=anterior:
			push_error("Se detuvo el tráfico")
			quit(2)
			return
		anterior = menor
		vueltas = menor>escena.mapa.longitud*2.
		var linea := "%.2f,%d,%d,%d,%.3f,%.3f,%d" % [segundos,get_node_count(),OS.get_static_memory_usage(),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),escena.trafico.minima,menor,Engine.get_frames_per_second()]
		print(linea)
		archivo.store_line(linea)
		archivo.flush()
		siguiente += 30
	archivo.close()
	print("RESISTENCIA_OK" if vueltas else "Recorrido insuficiente")
	quit(0 if escena.trafico.minima>1.0 and vueltas else 1)
