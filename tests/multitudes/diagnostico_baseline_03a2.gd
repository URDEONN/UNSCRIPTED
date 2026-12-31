extends SceneTree
## Fase A — Reproducción y perfilado baseline de F01..F10 sobre 03A.1 + Humanos V1.1.
## Ejecutar con ventana gráfica Forward+ para medir tiempos reales de cuadro en zoom.

const BarrioEscena := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var escena: Node = BarrioEscena.instantiate()
	escena.set("_poblacion", 50)
	root.add_child(escena)
	for _i in 30:
		await process_frame

	var rural: Node = escena.get("rural")
	var integrador: Node = escena.get("integrador")
	integrador.gestor.establecer_poblacion(50, true)
	for _i in 20:
		await process_frame

	print("==========================================================================")
	print("FASE A — PERFILADO BASELINE (ANTES DE CORRECCIONES 03A.2)")
	print("==========================================================================")

	# 1. Perfilado F03: 20 ciclos de zoom (size 20 <-> 110) con 50 y 100 humanos.
	for cant: int in [50, 100]:
		integrador.gestor.establecer_poblacion(cant, true)
		for _w in 15:
			await process_frame
		var tiempos: Array[float] = []
		var peor := 0.0
		var sizes := [20.0, 55.0, 110.0, 55.0]
		for ciclo in 10:
			for sz: float in sizes:
				rural.camara.size = sz
				rural.camara.objetivo = sz
				rural.camara.actualizar()
				for _f in 4:
					var t0 := Time.get_ticks_usec()
					await process_frame
					var ms := float(Time.get_ticks_usec() - t0) / 1000.0
					tiempos.append(ms)
					peor = maxf(peor, ms)
		tiempos.sort()
		var p95 := tiempos[mini(tiempos.size() - 1, int(floor(float(tiempos.size()) * 0.95)))]
		var p99 := tiempos[mini(tiempos.size() - 1, int(floor(float(tiempos.size()) * 0.99)))]
		print("BASELINE_F03_ZOOM humanos=%d peor_cuadro=%.2fms p95=%.2fms p99=%.2fms" % [cant, peor, p95, p99])

	# 2. Reproducción F04: comparar distancia recorrida en x1 vs x5.
	integrador.gestor.establecer_poblacion(25, true)
	for _w in 15:
		await process_frame
	rural.reloj.factor = 1.0
	var d_ini_1 := _suma_distancias(integrador.gestor.ciudadanos)
	for _f in 30:
		await process_frame
	var d_x1 := _suma_distancias(integrador.gestor.ciudadanos) - d_ini_1
	rural.reloj.factor = 5.0
	var d_ini_5 := _suma_distancias(integrador.gestor.ciudadanos)
	for _f in 30:
		await process_frame
	var d_x5 := _suma_distancias(integrador.gestor.ciudadanos) - d_ini_5
	rural.reloj.factor = 1.0
	var ratio_x5 := d_x5 / maxf(0.001, d_x1)
	print("BASELINE_F04_TIEMPO dist_x1=%.2fm dist_x5=%.2fm ratio=%.2fx (esperado ~5.0x)" % [d_x1, d_x5, ratio_x5])

	# 3. Reproducción F01/F02: solapamientos y bloqueados con 100 humanos en el barrio.
	integrador.gestor.establecer_poblacion(100, true)
	var solap_tot := 0
	var bloq_max := 0
	for _f in 60:
		await process_frame
		var m: Dictionary = integrador.gestor.obtener_metricas()
		solap_tot += int((m.evitacion as Dictionary).get("solapamientos_importantes", 0))
		bloq_max = maxi(bloq_max, int(m.get("bloqueados", 0)))
	print("BASELINE_F01_F02_MULTITUD humanos=100 solapamientos_60f=%d bloqueados_max=%d" % [solap_tot, bloq_max])

	print("==========================================================================")
	escena.queue_free()
	await process_frame
	quit(0)


static func _suma_distancias(ciudadanos: Array) -> float:
	var s := 0.0
	for c: Dictionary in ciudadanos:
		s += float(c.get("distancia_recorrida", 0.0))
	return s
