extends SceneTree
## Benchmark GRÁFICO REAL (Forward+, 1280x720, misma cámara) — Sprint 03A.1.
## Compara: Barrio sin peatones (0) vs 25, 50, 100, 250 y 500 Humanos V1 reales
## con tráfico real activo.

const BarrioEscena := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var escena: Node = BarrioEscena.instantiate()
	escena.set("_poblacion", 0)
	root.add_child(escena)
	# Esperar montaje completo del barrio y shaders.
	for _i in 30:
		await process_frame

	var integrador: Node = escena.get("integrador")
	var rural: Node = escena.get("rural")
	if integrador == null or rural == null:
		print("BENCH_03A1_ERROR integrador o rural nulo")
		quit(1)
		return

	# Fijar cámara idéntica para todos los escenarios.
	rural.camara.foco = Vector3(2.0, 0.0, 55.0)
	rural.camara.giro = -18.0
	rural.camara.size = 62.0
	rural.camara.objetivo = 62.0
	rural.camara.actualizar()

	print("==========================================================================")
	print("BENCHMARK GRAFICO REAL SPRINT 03A.1 (Barrio Real + Trafico + Humanos V1)")
	print("==========================================================================")
	print("Motor: Godot %s | Renderer: %s | GPU: %s" % [
		Engine.get_version_info().get("string", ""),
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
	])
	print("Resolucion ventana: %s | Camara orto size=62.0" % str(root.size))
	print("--------------------------------------------------------------------------")
	print("Escenario | Humanos | FPS med | Frame ms | p95 ms | p99 ms | DrawCalls | Prims(k) | Nodos | Paso ms | Mem MiB")

	var escenarios := [
		["A_SinPeatones", 0],
		["B_25Humanos", 25],
		["C_50Humanos", 50],
		["D_100Humanos", 100],
		["E_250Humanos", 250],
		["F_500Humanos", 500],
	]

	for esc: Array in escenarios:
		var nombre: String = esc[0]
		var cant: int = esc[1]
		var t_gen0 := Time.get_ticks_usec()
		integrador.gestor.establecer_poblacion(cant, true)
		var gen_ms := float(Time.get_ticks_usec() - t_gen0) / 1000.0
		# Calentamiento de 20 cuadros (incluyendo actualización de LODs).
		for _w in 20:
			await process_frame

		var tiempos: Array[float] = []
		var dc_acum := 0.0
		var prim_acum := 0.0
		var paso_acum := 0.0
		var muestras := 45
		for _m in muestras:
			var tf0 := Time.get_ticks_usec()
			await process_frame
			var tf_ms := float(Time.get_ticks_usec() - tf0) / 1000.0
			tiempos.append(tf_ms)
			dc_acum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prim_acum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			paso_acum += float(integrador.gestor.tiempo_paso_ms)

		var suma := 0.0
		for t: float in tiempos:
			suma += t
		var avg_ms := suma / float(muestras)
		var fps := 1000.0 / maxf(0.1, avg_ms)
		tiempos.sort()
		var p95 := tiempos[mini(muestras - 1, int(floor(float(muestras) * 0.95)))]
		var p99 := tiempos[mini(muestras - 1, int(floor(float(muestras) * 0.99)))]
		var dc := int(round(dc_acum / float(muestras)))
		var prim_k := (prim_acum / float(muestras)) / 1000.0
		var nodos := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var mem_mib := float(OS.get_static_memory_usage()) / 1048576.0
		var paso_avg := paso_acum / float(muestras)

		print("%-13s | %7d | %7.1f | %8.2f | %6.2f | %6.2f | %9d | %8.1f | %5d | %7.2f | %7.1f  (gen=%.1fms LOD=%s)" % [
			nombre, cant, fps, avg_ms, p95, p99, dc, prim_k, nodos, paso_avg, mem_mib, gen_ms, str(integrador.gestor.conteo_lods)
		])

	print("==========================================================================")
	escena.queue_free()
	await process_frame
	quit(0)
