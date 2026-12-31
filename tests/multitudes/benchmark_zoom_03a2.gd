extends SceneTree
## Benchmark gráfico real Sprint 03A.2 (Forward+ RTX 3050 Laptop, 1280x720).
## Mide:
## 1. Ciclos repetidos de zoom (20 ciclos cruzando todos los umbrales LOD) con
##    0, 50, 100 y 250 Humanos V1.1 de Codex + tráfico real activo.
## 2. Rendimiento sostenido (FPS medio, p95, p99, peor cuadro, draw calls,
##    primitivas/triángulos, nodos, cambios LOD/cuadro) con --completo.

const BarrioEscena := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")


func _initialize() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var completo := "--completo" in OS.get_cmdline_user_args()
	var inst: Node = BarrioEscena.instantiate()
	root.add_child(inst)
	for _i in 6:
		await process_frame

	var rural: Node = inst.rural
	var integ: Node = inst.integrador
	var cam: Camera3D = rural.camara as Camera3D

	print("BENCH_03A2_INICIO gpu=%s completo=%s" % [RenderingServer.get_video_adapter_name(), str(completo)])

	# 1. Prueba de 20 ciclos de zoom (F03): 0, 50, 100, 250 Humanos V1.1
	for n_hum: int in [0, 50, 100, 250]:
		integ.gestor.establecer_poblacion(n_hum, true)
		for _w in 8:
			await process_frame
		var tiempos: Array[float] = []
		var max_lod_f := 0
		var total_lod_cambios := 0
		for ciclo in 20:
			for sz: float in [16.0, 48.0, 96.0, 48.0]:
				cam.size = sz
				if "objetivo" in cam:
					cam.set("objetivo", sz)
				if cam.has_method("actualizar"):
					cam.call("actualizar")
				var t0 := Time.get_ticks_usec()
				await process_frame
				var ms := float(Time.get_ticks_usec() - t0) / 1000.0
				tiempos.append(ms)
				var cf := int(integ.gestor.cambios_lod_ultimo_cuadro)
				total_lod_cambios += cf
				if cf > max_lod_f:
					max_lod_f = cf
		tiempos.sort()
		var n := tiempos.size()
		var suma := 0.0
		for x: float in tiempos:
			suma += x
		var avg := suma / maxf(1.0, float(n))
		var p95 := tiempos[mini(n - 1, int(float(n) * 0.95))]
		var p99 := tiempos[mini(n - 1, int(float(n) * 0.99))]
		var peor := tiempos[n - 1]
		print("ZOOM_03A2 humanos=%d avg=%.2fms p95=%.2fms p99=%.2fms peor=%.2fms fps=%.1f max_lod_f=%d total_lod=%d" % [
			n_hum, avg, p95, p99, peor, 1000.0 / maxf(0.1, avg), max_lod_f, total_lod_cambios
		])

	# 2. Benchmark sostenido por densidad de población (cámara fija a size=45)
	if completo:
		cam.size = 45.0
		if "objetivo" in cam:
			cam.set("objetivo", 45.0)
		if cam.has_method("actualizar"):
			cam.call("actualizar")
		for n_hum: int in [0, 25, 50, 100, 250]:
			integ.gestor.establecer_poblacion(n_hum, true)
			for _w in 15:
				await process_frame
			var tiempos: Array[float] = []
			for _f in 90:
				var t0 := Time.get_ticks_usec()
				await process_frame
				tiempos.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			tiempos.sort()
			var n := tiempos.size()
			var suma := 0.0
			for x: float in tiempos:
				suma += x
			var avg := suma / maxf(1.0, float(n))
			var p95 := tiempos[mini(n - 1, int(float(n) * 0.95))]
			var p99 := tiempos[mini(n - 1, int(float(n) * 0.99))]
			var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			var nodos := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var m_g: Dictionary = integ.gestor.obtener_metricas()
			print("PERF_03A2 humanos=%d fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms draw_calls=%d prims=%d nodos=%d nav_ms=%.2f lods=%s" % [
				n_hum, 1000.0 / maxf(0.1, avg), avg, p95, p99, dc, prims, nodos, float(m_g.get("tiempo_paso_ms", 0.0)), str(m_g.get("lods", []))
			])

	inst.queue_free()
	await process_frame
	print("BENCH_03A2_FIN")
	quit(0)
