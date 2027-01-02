extends SceneTree
## Benchmark gráfico real de Interiores y Control Directo de Ciudadanos (Sprint 03D — Sección 18).
## Ejecutado con renderizado Vulkan Forward+ en ventana 1280x720 (sin VSync) sobre el Barrio Real
## con 50 ciudadanos Humanos V1.1 y tráfico activo.
## Mide:
##   - Coste con 1, 10, 25 y 50 viviendas activas simultáneamente.
##   - Tiempo de generación, tiempo de activación, memoria, nodos, draw calls, triángulos,
##     FPS medio, p95/p99 de tiempo de cuadro y peor cuadro al entrar físicamente a una vivienda.

const Barrio03DEscena := preload("res://scenes/laboratories/interiores/BarrioInteriores03D.tscn")
const CatalogoEdificios := preload("res://simulation/urbanismo/catalogo_edificios.gd")


func _initialize() -> void:
	call_deferred("_ejecutar")


func _avanzar(n: int) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _medir_ventana(cuadros: int) -> Dictionary:
	var tiempos_ms: Array[float] = []
	var t_prev := Time.get_ticks_usec()
	for _i in cuadros:
		await process_frame
		var t_now := Time.get_ticks_usec()
		tiempos_ms.append(float(t_now - t_prev) / 1000.0)
		t_prev = t_now

	tiempos_ms.sort()
	var suma := 0.0
	for v: float in tiempos_ms:
		suma += v
	var prom_ms := suma / float(maxi(1, tiempos_ms.size()))
	var fps_medio := 1000.0 / maxf(0.01, prom_ms)
	var idx_p95 := clampi(int(floor(float(tiempos_ms.size()) * 0.95)), 0, tiempos_ms.size() - 1)
	var idx_p99 := clampi(int(floor(float(tiempos_ms.size()) * 0.99)), 0, tiempos_ms.size() - 1)
	var peor_ms := tiempos_ms[tiempos_ms.size() - 1]

	return {
		"fps_medio": snappedf(fps_medio, 0.1),
		"frame_medio_ms": snappedf(prom_ms, 0.02),
		"p95_ms": snappedf(tiempos_ms[idx_p95], 0.02),
		"p99_ms": snappedf(tiempos_ms[idx_p99], 0.02),
		"peor_ms": snappedf(peor_ms, 0.02),
		"nodos_arbol": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objetos_visibles": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"primitivas": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"memoria_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.1),
	}


func _ejecutar() -> void:
	print("=== BENCHMARK GRAFICO REAL SPRINT 03D (INTERIORES + CONTROL NPC) ===")
	print("Motor: %s | GPU: %s" % [Engine.get_version_info().get("string", "4.8"), RenderingServer.get_video_adapter_name()])

	var barrio := Barrio03DEscena.instantiate()
	barrio.set("poblacion_inicial", 50)
	barrio.set("spawn_inmediato", true)
	root.add_child(barrio)
	await _avanzar(28)

	var rural: Node = barrio.get("rural")
	var gestor_int: Node = barrio.get("gestor_interiores")
	var gestor_ctrl: Node = barrio.get("gestor_control")
	var ciudad: Variant = rural.editor.ciudad

	# Desactivar descarga automática temporalmente para medir exactamente 1, 10, 25 y 50 viviendas activas
	gestor_int.set("radio_descarga_m", 99999.0)
	gestor_int.set("max_activos_simultaneos", 60)

	# Asegurar al menos 50 viviendas compatibles en el escenario de estrés
	var ids_compatibles: Array[int] = []
	var dur_b := float(ciudad.get("duracion")) if "duracion" in ciudad else 1.0
	for o_v: Variant in (ciudad.objetos as Dictionary).values():
		if o_v is Dictionary:
			var o: Dictionary = o_v
			if str(o.get("clase", "")) == "obra" and CatalogoEdificios.es_vivienda(str(o.get("tipo", ""))):
				if float(o.get("tiempo", dur_b)) >= dur_b - 0.01:
					ids_compatibles.append(int(o["id"]))

	var plantilla_obra: Dictionary = {}
	if not ids_compatibles.is_empty() and (ciudad.objetos as Dictionary).has(ids_compatibles[0]):
		plantilla_obra = ((ciudad.objetos as Dictionary)[ids_compatibles[0]] as Dictionary).duplicate(true)

	var tipos_ciclo := ["R06", "R02", "R08", "R04", "R01", "R11"]
	var extra_idx := 0
	while ids_compatibles.size() < 50:
		var fila := extra_idx / 10
		var col := extra_idx % 10
		var p_extra := Vector2(-120.0 + float(col) * 24.0, -140.0 - float(fila) * 24.0)
		var t_extra: String = tipos_ciclo[extra_idx % tipos_ciclo.size()]
		var def_e := CatalogoEdificios.obtener(t_extra)
		var nuevo_id := 8000 + extra_idx
		var cota_e := float(rural.mapa.altura(p_extra.x, p_extra.y))
		var nueva_obra := plantilla_obra.duplicate(true)
		nueva_obra["id"] = nuevo_id
		nueva_obra["clase"] = "obra"
		nueva_obra["tipo"] = t_extra
		nueva_obra["p"] = p_extra
		nueva_obra["tam"] = def_e.get("tam", Vector2(10.0, 8.0))
		nueva_obra["giro"] = 0.0
		nueva_obra["cota"] = cota_e
		nueva_obra["tiempo"] = dur_b
		nueva_obra["etapa"] = 3
		nueva_obra["variante"] = extra_idx % 6
		(ciudad.objetos as Dictionary)[nuevo_id] = nueva_obra
		ids_compatibles.append(nuevo_id)
		extra_idx += 1

	# Medición base: Streaming normal bajo demanda (0 interiores lejanos cargados)
	gestor_int.call("limpiar_todo")
	await _avanzar(15)
	var m_base := await _medir_ventana(75)
	print("ESCENARIO 0 (Base Barrio + 50 Humanos, 0 interiores activos) -> %s" % JSON.stringify(m_base))

	var objetivos := [1, 10, 25, 50]
	for cant: int in objetivos:
		gestor_int.call("limpiar_todo")
		await _avanzar(8)

		var t_gen_acum := 0.0
		var t_act_acum := 0.0
		for i in cant:
			var eid := ids_compatibles[i]
			var tg0 := Time.get_ticks_usec()
			gestor_int.call("obtener_distribucion", eid)
			t_gen_acum += float(Time.get_ticks_usec() - tg0) / 1000.0

			var ta0 := Time.get_ticks_usec()
			gestor_int.call("activar_edificio_inmediato", eid)
			t_act_acum += float(Time.get_ticks_usec() - ta0) / 1000.0

		await _avanzar(12)
		var med := await _medir_ventana(75)
		var met_int: Dictionary = gestor_int.call("obtener_metricas")
		med["viviendas_activas"] = cant
		med["gen_total_ms"] = snappedf(t_gen_acum, 0.02)
		med["gen_por_casa_ms"] = snappedf(t_gen_acum / float(cant), 0.03)
		med["act_total_ms"] = snappedf(t_act_acum, 0.02)
		med["act_por_casa_ms"] = snappedf(t_act_acum / float(cant), 0.03)
		med["nodos_interiores"] = int(met_int.get("nodos_interiores", 0))
		print("ESCENARIO %d VIVIENDAS -> %s" % [cant, JSON.stringify(med)])

	# Medición de entrada física real en 3ª persona con streaming bajo demanda activo
	gestor_int.call("limpiar_todo")
	gestor_int.set("radio_descarga_m", 38.0)
	gestor_int.set("max_activos_simultaneos", 6)
	await _avanzar(10)

	var eid_entrada := ids_compatibles[0]
	var viv_e: Node3D = gestor_int.call("activar_edificio_inmediato", eid_entrada)
	var d_pt_e: Dictionary = viv_e.get("puertas_por_id")
	for pid_e: String in d_pt_e:
		(d_pt_e[pid_e] as Node3D).call("establecer_abierta", true, true)

	var adapt_pob: RefCounted = gestor_ctrl.get("adaptador")
	var cid_b := int(((adapt_pob.call("listar_ciudadanos") as Array)[0] as Dictionary)["id"])
	gestor_ctrl.call("iniciar_control", cid_b, true)
	var ctrl_p: CharacterBody3D = gestor_ctrl.get("controlador")
	var dist_e: Dictionary = viv_e.get("distribucion")
	var pp_e: Vector2 = dist_e.get("puerta_principal_pos", Vector2(0.0, 3.5))
	var p_out := viv_e.global_transform * Vector3(pp_e.x, 0.08, pp_e.y + 1.5)
	var p_in := viv_e.global_transform * Vector3(pp_e.x, 0.08, pp_e.y - 1.5)
	ctrl_p.call("establecer_activo", true, p_out, (p_in - p_out).normalized(), 1.72)
	ctrl_p.call("establecer_entrada_prueba", (p_in - p_out).normalized(), false, false, false)

	var m_entrada := await _medir_ventana(75)
	ctrl_p.call("limpiar_entrada_prueba")
	print("ESCENARIO ENTRADA 3A PERSONA (Streaming activo + 50 Humanos) -> %s" % JSON.stringify(m_entrada))

	gestor_ctrl.call("abandonar_control", true)
	await _avanzar(4)
	barrio.queue_free()
	await _avanzar(4)
	print("BENCHMARK_03D_COMPLETADO")
	quit(0)
