extends SceneTree
## Benchmark de rendimiento de navegación peatonal (Sprint 03A).
## Mide construcción de red, actualizaciones regionales, consultas A*, memoria
## y simulación de 25, 50, 100, 250 y 500 agentes lógicos sobre Barrio 02E.4.

const Comarca = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const AdaptadorPeatonal = preload("res://world/accesibilidad/adaptador_peatonal.gd")
const NavegacionPeatonal = preload("res://simulation/peatones/navegacion_peatonal.gd")
const AgentePeatonal = preload("res://simulation/peatones/agente_peatonal.gd")


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var mem_ini := OS.get_static_memory_usage()
	var mapa := Comarca.new(37127)
	var ciudad := Ciudad.new(mapa)
	Barrio.integrar(ciudad)
	var v2: Dictionary = ciudad.vias[2]
	var eje: Curve2D = v2.curva
	var p_c := eje.sample_baked(48.0)
	var dir := p_c.direction_to(eje.sample_baked(49.0))
	var lat := dir.orthogonal()
	ciudad.colocar_mobiliario("paradero", p_c + lat * (float(v2.calzada) * 0.5 + 1.8), ciudad.giro_hacia(-lat), 2, false)

	var adaptador := AdaptadorPeatonal.new()
	var t_ext0 := Time.get_ticks_usec()
	var datos := adaptador.extraer_desde_ciudad(ciudad)
	var ext_ms := float(Time.get_ticks_usec() - t_ext0) / 1000.0

	var nav := NavegacionPeatonal.new()
	nav.reconstruir(datos)
	var m_build := nav.obtener_metricas()

	# Medir actualización regional ligera (bloqueo dinámico AABB) y actualización regional completa.
	var t_bloq0 := Time.get_ticks_usec()
	nav.establecer_bloqueo(&"bench_bloq", AABB(Vector3(-5, -5, 52), Vector3(10, 12, 10)), true)
	var bloq_ms := float(Time.get_ticks_usec() - t_bloq0) / 1000.0
	nav.establecer_bloqueo(&"bench_bloq", AABB(Vector3(-5, -5, 52), Vector3(10, 12, 10)), false)

	var datos_dyn := datos.duplicate()
	datos_dyn["solo_estado_dinamico"] = true
	nav.actualizar_region(AABB(Vector3(-25, -10, 30), Vector3(50, 30, 50)), datos_dyn)
	var reg_dyn_ms := float(nav.obtener_metricas().tiempo_ultima_region_ms)

	nav.actualizar_region(AABB(Vector3(-25, -10, 30), Vector3(50, 30, 50)), datos)
	var reg_full_ms := float(nav.obtener_metricas().tiempo_ultima_region_ms)

	var grafo := nav.obtener_grafo()
	var pts: Array[Vector3] = []
	for nd: Dictionary in grafo.nodos:
		if str(nd.tipo) in ["vereda", "esquina", "acceso_edificio", "paradero_espera"]:
			pts.append(nd.pos)

	print("=========================================================")
	print("BENCHMARK PEATONAL SPRINT 03A (Barrio 02E.4)")
	print("=========================================================")
	print("Motor: Godot %s | OS: %s" % [Engine.get_version_info().get("string", ""), OS.get_name()])
	print("Grafo: nodos=%d aristas=%d cruces=%d edificios=%d paraderos=%d" % [
		int(m_build.nodos), int(m_build.aristas), int(m_build.cruces), int(m_build.edificios_registrados), int(m_build.paraderos)
	])
	print("Extracción adaptador: %.2f ms | Construcción grafo: %.2f ms" % [ext_ms, float(m_build.tiempo_reconstruccion_ms)])
	print("Bloqueo AABB dinámico: %.3f ms | Act. regional estado: %.3f ms | Act. regional completa: %.2f ms" % [bloq_ms, reg_dyn_ms, reg_full_ms])
	print("Memoria estática base: %.2f MiB | Tras grafo: %.2f MiB (Δ=%.2f MiB)" % [
		float(mem_ini) / 1048576.0,
		float(OS.get_static_memory_usage()) / 1048576.0,
		float(OS.get_static_memory_usage() - mem_ini) / 1048576.0,
	])
	print("---------------------------------------------------------")
	print("Agentes | Planif total (ms) | Consulta prom (ms) | Consulta max (ms) | 60 ticks paso (ms) | ms/tick | Rutas OK")

	for cantidad: int in [25, 50, 100, 250, 500]:
		nav.reiniciar_metricas_consultas()
		var rng := RandomNumberGenerator.new()
		rng.seed = 4000 + cantidad
		var agentes: Array[AgentePeatonal] = []
		var ok_c := 0
		var t_plan0 := Time.get_ticks_usec()
		for i in cantidad:
			var a := AgentePeatonal.new(i + 1, pts[rng.randi_range(0, pts.size() - 1)], 1.35)
			if a.asignar_destino(nav, pts[rng.randi_range(0, pts.size() - 1)]):
				ok_c += 1
			agentes.append(a)
		var plan_ms := float(Time.get_ticks_usec() - t_plan0) / 1000.0
		var mc := nav.obtener_metricas()

		var t_sim0 := Time.get_ticks_usec()
		for _tick in 60:
			for a: AgentePeatonal in agentes:
				a.paso(nav, 1.0 / 30.0)
		var sim_ms := float(Time.get_ticks_usec() - t_sim0) / 1000.0
		print("%7d | %17.2f | %18.3f | %17.3f | %18.2f | %7.3f | %d/%d" % [
			cantidad, plan_ms, float(mc.tiempo_consulta_prom_ms), float(mc.tiempo_consulta_max_ms), sim_ms, sim_ms / 60.0, ok_c, cantidad
		])

	print("=========================================================")
	nav.free()
	quit(0)
