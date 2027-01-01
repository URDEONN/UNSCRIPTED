extends SceneTree
## Benchmark Vulkan en Barrio. Avanza la simulacion a 60 Hz fijos y mide
## tiempo de pared entre cuadros consecutivos, con la sincronizacion desactivada.

const BARRIO := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")
const POBLACIONES := [10, 50, 100, 250, 500, 1000]
const FACTORES := [1, 2, 5]
const PUNTO_CAMARA := Vector3(4.0, 0.0, 0.0)
const ZOOM_FIJO := 45.0
const ZOOMS := [16.0, 48.0, 96.0, 48.0]


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		_fallar("Se requiere una ejecucion grafica Vulkan.")
		return
	for _cuadro in 4:
		await process_frame
		if not is_equal_approx(root.get_process_delta_time(), 1.0 / 60.0):
			_fallar("Inicia Godot con --fixed-fps 60 para comparar el mismo intervalo simulado.")
			return
	var opciones := _leer_opciones(OS.get_cmdline_user_args())
	if opciones.is_empty():
		return
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var informe := {
		"etiqueta": opciones.etiqueta,
		"motor": Engine.get_version_info().string,
		"gpu": RenderingServer.get_video_adapter_name(),
		"api_gpu": RenderingServer.get_video_adapter_api_version(),
		"renderizador": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"resolucion": [root.size.x, root.size.y],
		"v_sync": DisplayServer.window_get_vsync_mode(),
		"frecuencia_simulacion_hz": 60,
		"velocidad": opciones.velocidad,
		"muestras": opciones.muestras,
		"calentamiento": opciones.calentamiento,
		"zoom_variable": opciones.zoom,
		"perfil_poses_solicitado": opciones.perfil_poses,
		"mediciones": [],
	}
	print("BENCH_03F_INICIO %s GPU=%s x%d" % [opciones.etiqueta, informe.gpu, opciones.velocidad])
	for poblacion: int in opciones.poblaciones:
		var resultado := await _medir(poblacion, opciones)
		informe.mediciones.append(resultado)
		print("BENCH_03F %s" % JSON.stringify(resultado))
		if not _guardar(opciones.salida, informe):
			return
	print("BENCH_03F_FIN %s" % opciones.salida)
	quit()


func _leer_opciones(argumentos: PackedStringArray) -> Dictionary:
	var opciones := {
		"poblaciones": POBLACIONES.duplicate(),
		"velocidad": 1,
		"muestras": 120,
		"calentamiento": 40,
		"etiqueta": "03f",
		"salida": "res://.local/03f/benchmark.json",
		"zoom": false,
		"perfil_poses": false,
	}
	for argumento: String in argumentos:
		if argumento == "--zoom":
			opciones.zoom = true
			continue
		if argumento == "--perfil-poses":
			opciones.perfil_poses = true
			continue
		var partes := argumento.trim_prefix("--").split("=", true, 1)
		if partes.size() != 2 or not opciones.has(partes[0]) or partes[0] in ["zoom", "perfil_poses"]:
			_fallar("Argumento desconocido %s." % argumento)
			return {}
		var clave := partes[0]
		var valor := partes[1]
		match clave:
			"poblaciones":
				var valores: Array[int] = []
				for entrada: String in valor.split(","):
					if not entrada.is_valid_int() or int(entrada) < 0 or int(entrada) > 1000:
						_fallar("Se requiere una poblacion entera de 0 a 1000.")
						return {}
					if not valores.has(int(entrada)):
						valores.append(int(entrada))
				opciones.poblaciones = valores
			"velocidad", "muestras", "calentamiento":
				if not valor.is_valid_int():
					_fallar("Valor entero requerido en %s." % argumento)
					return {}
				opciones[clave] = int(valor)
			_:
				opciones[clave] = valor
	if not FACTORES.has(opciones.velocidad) or opciones.muestras < 100 or opciones.calentamiento < 1:
		_fallar("Usa x1, x2 o x5, al menos 100 muestras y un calentamiento positivo.")
		return {}
	return opciones


func _medir(poblacion: int, opciones: Dictionary) -> Dictionary:
	var barrio: Node = BARRIO.instantiate()
	barrio.set("_poblacion", 0)
	root.add_child(barrio)
	await process_frame
	var rural: Node = barrio.get("rural")
	var integrador: Node = barrio.get("integrador")
	if integrador == null or rural == null:
		barrio.queue_free()
		return {"poblacion_solicitada": poblacion, "estado": "barrio_no_disponible"}
	var gestor: Node = integrador.get("gestor")
	var camara: Camera3D = rural.get("camara")
	var reloj: RefCounted = rural.get("reloj")
	reloj.set("factor", opciones.velocidad)
	camara.set("foco", PUNTO_CAMARA)
	_fijar_zoom(camara, ZOOM_FIJO)
	gestor.call("reiniciar_poblacion", poblacion, false)
	for _cuadro in maxi(int(opciones.calentamiento), ceili(poblacion / 8.0) + 4):
		await process_frame

	var ciudadanos: Array = gestor.get("ciudadanos")
	var resultado := {
		"poblacion_solicitada": poblacion,
		"poblacion_efectiva": ciudadanos.size(),
		"semilla_mundo": rural.get("semilla"),
		"semilla_ciudadanos": gestor.get("semilla_base"),
		"trafico_configurado": rural.get("cantidad"),
		"trafico_activo_inicio": (integrador.get("adaptador_trafico") as RefCounted).get("vehiculos_leidos"),
		"camara_foco_xz": [PUNTO_CAMARA.x, PUNTO_CAMARA.z],
		"camara_angulo": camara.get("angulo"),
		"camara_giro": camara.get("giro"),
		"camara_zoom": ZOOMS if opciones.zoom else ZOOM_FIJO,
		"viewport_interno": [(rural.get("mundo") as SubViewport).size.x, (rural.get("mundo") as SubViewport).size.y],
		"calidad": rural.get("calidad"),
		"estado": "ok" if ciudadanos.size() == poblacion else "poblacion_incompleta",
	}
	if ciudadanos.size() == poblacion:
		resultado.merge(await _muestrear(integrador, rural, gestor, camara, opciones), true)
	barrio.queue_free()
	await process_frame
	return resultado


func _muestrear(integrador: Node, rural: Node, gestor: Node, camara: Camera3D, opciones: Dictionary) -> Dictionary:
	var numero := int(opciones.muestras)
	var tiempos := PackedFloat64Array()
	tiempos.resize(numero)
	var cola: RefCounted = gestor.get("cola_rutas")
	var nav: Node = integrador.get("navegacion")
	var metricas_inicio: Dictionary = gestor.call("obtener_metricas")
	var rutas_inicio := int(cola.get("solicitudes_resueltas"))
	var recuperaciones_inicio := int(gestor.get("recuperaciones_atasco_totales"))
	var replanes_inicio := int(gestor.get("replanificaciones_totales"))
	var sim_inicio := float(rural.get("tiempo"))
	var cuadros_inicio := Engine.get_frames_drawn()
	nav.call("reiniciar_metricas_consultas")
	var integrador_ms := 0.0
	var paso_ms := 0.0
	var cola_ms := 0.0
	var lod_ms := 0.0
	var llamadas := 0.0
	var primitivas := 0.0
	var inteligencia_ms := 0.0
	var recuperacion_ms := 0.0
	var tiene_ia := "tiempo_inteligencia_ms" in gestor
	var tiene_recuperacion := "tiempo_recuperacion_ms" in gestor
	var visual: Node
	if opciones.perfil_poses:
		var visuales: Dictionary = gestor.get("_nodos_humano")
		if not visuales.is_empty():
			visual = visuales.values()[0]
	var mide_poses := visual != null and visual.has_method("iniciar_perfil_poses")
	if mide_poses:
		visual.call("iniciar_perfil_poses")
	var inicio := Time.get_ticks_usec()
	for indice in numero:
		if opciones.zoom and indice % 15 == 0:
			_fijar_zoom(camara, ZOOMS[floori(indice / 15.0) % ZOOMS.size()])
		var antes := Time.get_ticks_usec()
		await process_frame
		tiempos[indice] = float(Time.get_ticks_usec() - antes) / 1000.0
		integrador_ms += float(integrador.get("tiempo_ultimo_cuadro_ms"))
		paso_ms += float(gestor.get("tiempo_paso_ms"))
		cola_ms += float(cola.get("tiempo_ultimo_cuadro_ms"))
		lod_ms += float(gestor.get("tiempo_anim_lod_ms"))
		llamadas += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitivas += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if tiene_ia:
			inteligencia_ms += float(gestor.get("tiempo_inteligencia_ms"))
		if tiene_recuperacion:
			recuperacion_ms += float(gestor.get("tiempo_recuperacion_ms"))

	var transcurrido := float(Time.get_ticks_usec() - inicio) / 1000000.0
	var sim_transcurrido := float(rural.get("tiempo")) - sim_inicio
	var metricas_fin: Dictionary = gestor.call("obtener_metricas")
	var poses: Dictionary = visual.call("terminar_perfil_poses") if mide_poses else {}
	var metricas_nav: Dictionary = nav.call("obtener_metricas")
	var media := 0.0
	for tiempo: float in tiempos:
		media += tiempo
	media /= numero
	tiempos.sort()
	var cantidad_lentas := maxi(1, ceili(numero * 0.01))
	var suma_lentas := 0.0
	for indice in range(numero - cantidad_lentas, numero):
		suma_lentas += tiempos[indice]
	var rutas_resueltas := int(cola.get("solicitudes_resueltas")) - rutas_inicio
	var replanes := int(gestor.get("replanificaciones_totales")) - replanes_inicio
	var destinos: Variant = null
	if metricas_fin.has("destinos_alcanzados"):
		destinos = int(metricas_fin.destinos_alcanzados) - int(metricas_inicio.get("destinos_alcanzados", 0))
	return {
		"fps_promedio": 1000.0 / media,
		"fps_1pct_low": 1000.0 * cantidad_lentas / suma_lentas,
		"frame_ms_promedio": media,
		"frame_ms_p95": _percentil(tiempos, 0.95),
		"frame_ms_p99": _percentil(tiempos, 0.99),
		"frame_ms_max": tiempos[-1],
		"cuadros_renderizados": Engine.get_frames_drawn() - cuadros_inicio,
		"tiempo_real_s": transcurrido,
		"tiempo_simulado_s": sim_transcurrido,
		"integrador_ms_por_cuadro": integrador_ms / numero,
		"paso_peatonal_ms_ultimo_subpaso": paso_ms / numero,
		"cola_rutas_ms_ultimo_subpaso": cola_ms / numero,
		"consulta_ruta_ms_promedio": metricas_nav.get("tiempo_consulta_prom_ms"),
		"consultas_ruta": metricas_nav.get("consultas_totales"),
		"cola_lod_ms_ultimo_subpaso": lod_ms / numero,
		"inteligencia_ms_promedio": inteligencia_ms / numero if tiene_ia else null,
		"animacion_ms_promedio": float(poses.tiempo_usec) / 1000.0 / numero if mide_poses else null,
		"poses_actualizadas": poses.get("poses"),
		"recuperacion_ms_promedio": recuperacion_ms / numero if tiene_recuperacion else null,
		"memoria_estatica_bytes": OS.get_static_memory_usage(),
		"memoria_video_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"llamadas_dibujo_promedio": llamadas / numero,
		"primitivas_promedio": primitivas / numero,
		"nodos": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"bloqueados_fin": metricas_fin.get("bloqueados"),
		"bloqueados_sin_causa_fin": metricas_fin.get("bloqueados_sin_causa"),
		"recuperaciones_activadas": int(gestor.get("recuperaciones_atasco_totales")) - recuperaciones_inicio,
		"tiempo_recuperacion_prom_s": metricas_fin.get("tiempo_recuperacion_prom_s"),
		"rutas_resueltas_por_s_real": rutas_resueltas / maxf(0.001, transcurrido),
		"replanes_por_s_simulado": replanes / maxf(0.001, sim_transcurrido),
		"destinos_alcanzados": destinos,
		"trafico_activo_fin": (integrador.get("adaptador_trafico") as RefCounted).get("vehiculos_leidos"),
	}


func _guardar(salida: String, informe: Dictionary) -> bool:
	var ruta := ProjectSettings.globalize_path(salida)
	var preparacion := DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
	if preparacion != OK:
		_fallar("No se pudo crear el directorio %s." % ruta.get_base_dir())
		return false
	var archivo := FileAccess.open(ruta, FileAccess.WRITE)
	if archivo == null:
		_fallar("No se pudo escribir %s." % ruta)
		return false
	archivo.store_string(JSON.stringify(informe, "\t") + "\n")
	return true


func _fallar(mensaje: String) -> void:
	push_error("BENCH_03F_ERROR " + mensaje)
	quit(2)


static func _fijar_zoom(camara: Camera3D, distancia: float) -> void:
	camara.size = distancia
	camara.set("objetivo", distancia)
	camara.call("actualizar")


static func _percentil(tiempos: PackedFloat64Array, fraccion: float) -> float:
	return tiempos[ceili(tiempos.size() * fraccion) - 1]
