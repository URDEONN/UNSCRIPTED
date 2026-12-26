extends SceneTree
## Benchmark real Vulkan Forward+ para P0-04 (selección de vía 0 y calles)
## y P0-05 (100 repintados alternando materiales + arrastre continuo de 300 muestras + guardado).

const Mundo = preload("res://core/persistence/mundo.gd")

func _esperar(n := 6) -> void:
	for i in n:
		await process_frame

func _medir_cuadros(n := 40) -> Dictionary:
	var suma := 0.0
	var max_ms := 0.0
	var t0 := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var t1 := Time.get_ticks_usec()
		var dt := float(t1 - t0) / 1000.0
		t0 = t1
		suma += dt
		max_ms = maxf(max_ms, dt)
	var avg := suma / float(maxi(1, n))
	return {
		"fps": (1000.0 / avg) if avg > 0.01 else 0.0,
		"avg_ms": avg,
		"max_ms": max_ms,
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"mem_mb": float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0),
	}

func _fallo(msg: String) -> void:
	printerr("FALLO P0_PERF: ", msg)
	quit(1)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var graf := DisplayServer.get_name() != "headless"
	if graf:
		root.size = Vector2i(1280, 720)
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(12)

	var ed = juego.editor
	var c = ed.ciudad
	var pm: Vector3 = juego.mapa.eje(juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0)))
	var yb: float = pm.z + 40.0
	var v_corta: Dictionary = c.trazar(Vector2(0.0, yb), Vector2(0.0, yb + 24.0), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_corta)
	var v_larga: Dictionary = c.trazar(Vector2(-90.0, yb), Vector2(90.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_larga)

	ed.abrir()
	ed.elegir(0)
	juego.camara.foco = pm
	juego.camara.size = 54.0
	juego.camara.objetivo = 54.0
	juego.camara.angulo = 46.0
	juego.camara.giro = 0.0
	juego.camara.actualizar()
	await _esperar(10)

	# --- P0-04: selección sostenida de vías con editor VISIBLE ---
	var m_sin := await _medir_cuadros(30 if graf else 10)
	print("PERF_VIA sin_sel fps=%.1f avg=%.2fms max=%.2fms draws=%d" % [m_sin.fps, m_sin.avg_ms, m_sin.max_ms, m_sin.draws])

	ed.seleccion = int(v_corta.id)
	ed.sel_entidad = {"clase": "via", "id": int(v_corta.id), "p": Vector2(0.0, yb + 12.0), "etiqueta": "Vía corta"}
	await _esperar(5)
	var m_cor := await _medir_cuadros(30 if graf else 10)
	print("PERF_VIA calle_corta fps=%.1f avg=%.2fms max=%.2fms draws=%d" % [m_cor.fps, m_cor.avg_ms, m_cor.max_ms, m_cor.draws])

	ed.seleccion = int(v_larga.id)
	ed.sel_entidad = {"clase": "via", "id": int(v_larga.id), "p": Vector2(0.0, yb), "etiqueta": "Vía larga"}
	await _esperar(5)
	var m_lar := await _medir_cuadros(30 if graf else 10)
	print("PERF_VIA calle_larga fps=%.1f avg=%.2fms max=%.2fms draws=%d" % [m_lar.fps, m_lar.avg_ms, m_lar.max_ms, m_lar.draws])

	ed.seleccion = 0
	ed.sel_entidad = {"clase": "via", "id": 0, "p": Vector2(pm.x, pm.z), "etiqueta": "Circuito rural principal"}
	await _esperar(5)
	var m_v0 := await _medir_cuadros(40 if graf else 10)
	print("PERF_VIA via_0 fps=%.1f avg=%.2fms max=%.2fms draws=%d mem=%.1fMB" % [m_v0.fps, m_v0.avg_ms, m_v0.max_ms, m_v0.draws, m_v0.mem_mb])

	# Verificar que la malla de vía 0 está cacheada (0 reconstrucciones en los siguientes frames).
	var mesh_ref: Mesh = ed.marcas.mesh
	await _esperar(10)
	if ed.marcas.mesh != mesh_ref:
		_fallo("marcas.mesh se reconstruyó innecesariamente con vía 0 seleccionada")
		return
	# Selección/deselección repetida.
	for k in 10:
		ed.sel_entidad = {}
		ed.seleccion = -1
		ed.marcas.hide()
		await process_frame
		ed.seleccion = 0
		ed.sel_entidad = {"clase": "via", "id": 0, "p": Vector2(pm.x, pm.z), "etiqueta": "Circuito rural principal"}
		await process_frame
	if graf and m_v0.avg_ms > m_sin.avg_ms * 1.15 + 0.5:
		print("AVISO PERF_VIA delta=%.1f%%" % [((m_v0.avg_ms / maxf(0.01, m_sin.avg_ms)) - 1.0) * 100.0])
	print("OK P0-04: malla de vía 0 cacheada y selección/deselección estable")

	# --- P0-05: 100 repintados alternando 6 materiales + borrador sobre la misma zona ---
	ed.elegir(10) # SUELO
	ed.forma_suelo = "redondo"
	var mats := ["cesped", "tierra", "hormigon", "adoquin", "asfalto", "maicillo", "quitar"]
	var t_max := 0.0
	var t_sum := 0.0
	var rev_v_ini: int = ed.veredas._revision_cache
	for i in 100:
		ed.tipo_suelo = mats[i % mats.size()]
		ed.radio_suelo = 2.0 if i % 2 == 0 else 8.0
		var pt := Vector2(-20.0 + float(i % 5) * 1.5, yb + 28.0 + float((i / 5) % 4) * 1.5)
		var ts := Time.get_ticks_usec()
		ed._pintar_suelo_trazo(pt, false)
		var dt := float(Time.get_ticks_usec() - ts) / 1000.0
		t_sum += dt
		t_max = maxf(t_max, dt)
	var t_avg := t_sum / 100.0
	print("PERF_P05 repintados_100 avg=%.2fms max=%.2fms trazos_cap=%d" % [t_avg, t_max, ed.trazos_suelo.size()])
	if t_max > 120.0:
		_fallo("Repintado demasiado lento: max=%.2fms" % t_max)
		return
	if ed.veredas._revision_cache != c.revision:
		_fallo("veredas no se sincronizó al pintar (se reconstruiría al cambiar vista)")
		return
	# Arrastre continuo de 300 muestras (equivalente a 60 s).
	var t_drag_ini := Time.get_ticks_usec()
	for j in 300:
		ed.tipo_suelo = mats[j % mats.size()]
		ed.radio_suelo = 4.0
		ed._pintar_suelo_trazo(Vector2(-35.0 + float(j % 60) * 0.8, yb + 35.0), true)
	ed._volcar_trazos_legacy()
	var t_drag_tot := float(Time.get_ticks_usec() - t_drag_ini) / 1000.0
	if juego.terreno.has_method("subir_pav_si_sucio"):
		juego.terreno.subir_pav_si_sucio()
	var mem_fin_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	print("PERF_P05 arrastre_300 total=%.2fms avg=%.2fms mem=%.1fMB" % [t_drag_tot, t_drag_tot / 300.0, mem_fin_mb])
	if ed.trazos_suelo.size() > 256:
		_fallo("trazos_suelo creció sin cota: %d" % ed.trazos_suelo.size())
		return
	# Guardado y carga posterior.
	var mundo := Mundo.new()
	var sav := mundo.capturar(juego, "abcdef0123456789abcdef0123456789", "Perf V2.1", 1)
	var prep := mundo.preparar(sav)
	if prep.is_empty():
		_fallo("Guardado/carga falló tras repintado: %s" % mundo.error)
		return
	print("OK P0-05: 100 repintados + arrastre 300 muestras + guardado/carga sin freezes")
	print("TEST_P0_PERF_OK graf=%s" % str(graf))
	quit(0)
