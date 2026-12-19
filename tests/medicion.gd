extends SceneTree

const Captura = preload("res://core/persistence/captura.gd")
var opciones: Dictionary[String, String] = {}


func _initialize() -> void:
	for par in OS.get_cmdline_user_args():
		var datos := par.split("=", true, 1)
		if datos.size() == 2:
			opciones[datos[0]] = datos[1]
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Se necesita una ventana con renderizado")
		quit(1)
		return
	# En Windows los bordes pueden recortar el área cliente al tamaño del escritorio.
	var medida := Vector2i(int(opciones["ancho"]), int(opciones["alto"]))
	root.borderless = true
	root.size = medida
	root.move_to_center()
	await process_frame
	await process_frame
	if root.size != medida:
		push_error("Area de render distinta de la solicitada: %s" % root.size)
		quit(6)
		return
	var escena: PackedScene = load(opciones["escena"])
	if escena == null:
		quit(2)
		return
	var instancia := escena.instantiate()
	root.add_child(instancia)
	instancia.set_process_unhandled_input(false)
	current_scene = instancia
	await process_frame
	await process_frame
	if not _configurar():
		quit(3)
		return
	for i in int(opciones["calor"]):
		await RenderingServer.frame_post_draw
	var destino: String = opciones["destino"]
	if opciones["modo"] == "foto":
		var resultado := await Captura.guardar(root, destino)
		quit(0 if resultado == OK else 4)
	else:
		await _medir(destino)


func _configurar() -> bool:
	if current_scene.has_method("configurar_medicion"):
		return current_scene.call("configurar_medicion", opciones)
	var camara := root.get_camera_3d()
	if opciones.has("pos") or opciones.has("giro") or opciones.has("angulo") or opciones.has("zoom"):
		if camara == null:
			push_error("Se solicito una camara 3D y la escena no tiene una activa")
			return false
		var pivote := current_scene.get_node_or_null("Orbita") as Node3D
		if pivote == null:
			pivote = camara
		if opciones.has("pos"):
			var p := opciones["pos"].split_floats(",")
			pivote.global_position = Vector3(p[0], p[1], p[2])
		if opciones.has("giro") or opciones.has("angulo"):
			var giro := float(opciones.get("giro", str(pivote.rotation_degrees.y)))
			var angulo := float(opciones.get("angulo", str(-pivote.rotation_degrees.x)))
			if pivote.has_method("orientar"):
				pivote.call("orientar", giro, angulo)
			else:
				pivote.rotation_degrees = Vector3(-angulo, giro, 0)
		if opciones.has("zoom"):
			if camara.projection == Camera3D.PROJECTION_ORTHOGONAL:
				camara.size = float(opciones["zoom"])
			else:
				camara.fov = float(opciones["zoom"])
	if opciones.has("luz"):
		var sol := current_scene.get_node_or_null("Sol") as DirectionalLight3D
		if sol == null:
			push_error("No hay luz direccional Sol")
			return false
		sol.light_energy = float(opciones["luz"])
	if opciones.has("sin_ui"):
		for nodo in current_scene.find_children("*", "CanvasLayer", true, false):
			nodo.visible = false
	if opciones.has("fase"):
		current_scene.fase = float(opciones["fase"])
		current_scene._process(0.0)
		current_scene.set_process(false)
	return true


func _percentil(orden: Array[float], p: float) -> float:
	return orden[ceili(p * orden.size()) - 1]


func _medir(destino: String) -> void:
	var tiempos: Array[float] = []
	var total := 0.0
	var inicio := Time.get_ticks_usec()
	for i in int(opciones["muestras"]):
		await RenderingServer.frame_post_draw
		var ahora := Time.get_ticks_usec()
		var ms := (ahora - inicio) / 1000.0
		inicio = ahora
		tiempos.append(ms)
		total += ms
	var orden := tiempos.duplicate()
	orden.sort()
	var media := total / tiempos.size()
	var lentos := ceili(orden.size() * 0.01)
	var suma := 0.0
	for i in lentos:
		suma += orden[-1 - i]
	var datos := {
		"fps_1_low": 1000.0 * lentos / suma,
		"configuracion": current_scene.call("metricas") if current_scene.has_method("metricas") else {},
		"fecha": Time.get_datetime_string_from_system(),
		"motor": Engine.get_version_info()["string"],
		"escena": opciones["escena"],
		"modo": "independiente",
		"gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"vsync": DisplayServer.window_get_vsync_mode(),
		"ancho": root.size.x, "alto": root.size.y,
		"calentamiento": int(opciones["calor"]), "fotogramas": tiempos.size(),
		"fps_medio": 1000.0 / media, "fps_min_instantaneo": 1000.0 / orden.back(),
		"ms_medio": media, "ms_max": orden.back(),
		"ms_p50": _percentil(orden, 0.5), "ms_p95": _percentil(orden, 0.95),
		"ms_p99": _percentil(orden, 0.99),
		"nodos": get_node_count(),
		"objetos_frame": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"draw_calls_frame": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"memoria_estatica_bytes": OS.get_static_memory_usage(),
		"video_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"serie_ms": tiempos
	}
	var archivo := FileAccess.open(destino, FileAccess.WRITE)
	if archivo == null:
		quit(5)
		return
	archivo.store_string(JSON.stringify(datos, "  "))
	archivo.close()
	print("BENCHMARK_OK ", destino)
	quit()
