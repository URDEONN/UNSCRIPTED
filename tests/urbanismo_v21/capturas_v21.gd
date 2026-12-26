extends SceneTree
## Evidencia gráfica y métricas comparativas para Urbanismo V2.1 (-- --fase=antes|despues).
## Semilla fija 37127, Vulkan Forward+, 1280x720.

const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")

var _fase := "antes"

func _esperar(n := 10) -> void:
	for i in n:
		await process_frame

func _medir_cuadros(n := 30) -> Dictionary:
	var suma_ms := 0.0
	var max_ms := 0.0
	var t_prev := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var t_now := Time.get_ticks_usec()
		var dt_ms := float(t_now - t_prev) / 1000.0
		t_prev = t_now
		suma_ms += dt_ms
		max_ms = maxf(max_ms, dt_ms)
	var avg_ms := suma_ms / float(maxi(1, n))
	var fps := (1000.0 / avg_ms) if avg_ms > 0.01 else 0.0
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objs := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var mem_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	return {"fps": fps, "avg_ms": avg_ms, "max_ms": max_ms, "draws": draws, "objs": objs, "prims": prims, "mem_mb": mem_mb}

func _foto(juego: Node, out_dir: String, nombre: String, foco: Vector3, size_cam: float, angulo := 38.0, giro := -18.0) -> void:
	juego.camara.foco = foco
	juego.camara.size = size_cam
	juego.camara.objetivo = size_cam
	juego.camara.angulo = angulo
	juego.camara.giro = giro
	juego.camara.actualizar()
	await _esperar(8)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(out_dir + "/" + nombre)
	img.save_png(ruta)
	print("CAPTURA ", _fase, " ", nombre, " ", img.get_width(), "x", img.get_height())

func _edif_forzado(c: RefCounted, tipo: String, p: Vector2, via_id: int, giro := 0.0, var_id := 0) -> int:
	var o: Dictionary = c.proponer(tipo, p, giro, false)
	o.variante = var_id
	o.error = ""
	o.etapa = 5
	o.cota = c.altura(p)
	var lx_g := CatEdif.x_garaje_local(tipo, var_id)
	o.entrada = o.acceso + Vector2(lx_g, 0.0).rotated(giro)
	o.garaje = CatEdif.tiene_garaje(tipo)
	o.via = via_id
	if via_id >= 0 and c.vias.has(via_id):
		o.frente = c.vias[via_id].curva.get_closest_point(o.acceso)
		o.salida = c.vias[via_id].curva.get_closest_point(o.entrada)
	else:
		o.frente = o.acceso
		o.salida = o.entrada
	if c.confirmar(o):
		return int(o.id)
	return -1

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fase="):
			_fase = arg.trim_prefix("--fase=")
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var out_dir := "res://captures/urbanismo_v21/" + _fase
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	root.size = Vector2i(1280, 720)
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(18)

	var c = juego.editor.ciudad
	var ed = juego.editor
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 40.0

	# Calles de prueba: recta larga, curva y transversal formando cruce.
	var v_larga: Dictionary = c.trazar(Vector2(-75.0, yb), Vector2(75.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_larga)
	var vid_larga := int(v_larga.id)
	var v_corta: Dictionary = c.trazar(Vector2(0.0, yb), Vector2(0.0, yb + 34.0), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_corta)
	var vid_corta := int(v_corta.id)
	var v_curva: Dictionary = c.trazar(Vector2(-60.0, yb + 36.0), Vector2(-12.0, yb + 54.0), "Calle", Vector2(-36.0, yb + 64.0), false, "doble")
	c.confirmar(v_curva)
	var vid_curva := int(v_curva.id)

	var tal: Array = juego.bosque.seleccionar(Vector2(-10.0, yb + 4.0), 95.0)
	if not tal.is_empty():
		c.talar(tal)

	# 1. P0-01: Simular desplazamiento continuo sobre calle con señal y resalto sin hacer clic.
	ed.abrir()
	ed.elegir(8) # TRAFICO
	ed.sub_trafico = 1
	ed.elegir(8)
	ed._elegir_extra("sig_vel_max_30")
	var hijos_ini: int = ed.grupo.get_child_count()
	var sen_ini: int = c.senales.size()
	for i in 30:
		ed.cursor = Vector2.INF
		ed.prever(Vector2(-50.0 + float(i) * 2.5, yb + 4.0))
	ed._elegir_extra("sig_resalto")
	for i in 30:
		ed.cursor = Vector2.INF
		ed.prever(Vector2(-50.0 + float(i) * 2.5, yb))
	await _esperar(6)
	var hijos_fin: int = ed.grupo.get_child_count()
	var sen_fin: int = c.senales.size()
	var draws_p01 := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("METRICA_P01 fase=%s hijos_ini=%d hijos_fin=%d delta=%d sen_ini=%d sen_fin=%d draws=%d" % [_fase, hijos_ini, hijos_fin, hijos_fin - hijos_ini, sen_ini, sen_fin, draws_p01])
	await _foto(juego, out_dir, "01_p01_senales_cursor.png", Vector3(-12.0, 1.0, yb + 2.0), 34.0, 36.0, -14.0)
	ed.cancelar()
	if not ed.visible:
		ed.abrir()

	# 2 y 3. P1-03: P10 en terreno plano/bajo y P10 en pendiente.
	_edif_forzado(c, "P10", Vector2(-38.0, yb - 16.5), vid_larga, 0.0, 0)
	_edif_forzado(c, "P10", Vector2(36.0, yb - 16.5), vid_larga, 0.0, 0)
	c.avanzar(21.0)
	ed.reconstruir()
	ed.obras.refrescar()
	if ed.has_method("_refrescar_caminos_obras"):
		ed._refrescar_caminos_obras()
	await _esperar(8)
	await _foto(juego, out_dir, "02_p03_p10_plano.png", Vector3(-38.0, 1.0, yb - 12.0), 26.0, 34.0, -18.0)
	await _foto(juego, out_dir, "03_p03_p10_pendiente.png", Vector3(36.0, 1.0, yb - 12.0), 26.0, 32.0, 22.0)

	# 4. P0-04: Rendimiento comparativo de selección de vías (sin selección, corta, larga, vía 0).
	if not ed.visible:
		ed.abrir()
	ed.elegir(0)
	ed.seleccion = -1
	ed.sel_entidad.clear()
	ed.marcas.hide()
	juego.camara.foco = Vector3(pm.x, pm.y, pm.z)
	juego.camara.size = 54.0
	juego.camara.objetivo = 54.0
	juego.camara.angulo = 46.0
	juego.camara.giro = 0.0
	juego.camara.actualizar()
	await _esperar(10)
	var m_sin := await _medir_cuadros(30)
	print("PERF_P04 fase=%s caso=sin_sel fps=%.1f avg_ms=%.2f max_ms=%.2f draws=%d prims=%d" % [_fase, m_sin.fps, m_sin.avg_ms, m_sin.max_ms, m_sin.draws, m_sin.prims])

	ed.seleccion = vid_corta
	ed.sel_entidad = {"clase": "via", "id": vid_corta, "p": Vector2(0.0, yb + 12.0), "etiqueta": "Vía #%d" % vid_corta}
	await _esperar(6)
	var m_corta := await _medir_cuadros(30)
	print("PERF_P04 fase=%s caso=calle_corta fps=%.1f avg_ms=%.2f max_ms=%.2f draws=%d prims=%d" % [_fase, m_corta.fps, m_corta.avg_ms, m_corta.max_ms, m_corta.draws, m_corta.prims])

	ed.seleccion = vid_larga
	ed.sel_entidad = {"clase": "via", "id": vid_larga, "p": Vector2(0.0, yb), "etiqueta": "Vía #%d" % vid_larga}
	await _esperar(6)
	var m_larga := await _medir_cuadros(30)
	print("PERF_P04 fase=%s caso=calle_larga fps=%.1f avg_ms=%.2f max_ms=%.2f draws=%d prims=%d" % [_fase, m_larga.fps, m_larga.avg_ms, m_larga.max_ms, m_larga.draws, m_larga.prims])

	ed.seleccion = 0
	ed.sel_entidad = {"clase": "via", "id": 0, "p": Vector2(pm.x, pm.z), "etiqueta": "Circuito rural principal"}
	await _esperar(6)
	var m_v0 := await _medir_cuadros(30)
	print("PERF_P04 fase=%s caso=via_0 fps=%.1f avg_ms=%.2f max_ms=%.2f draws=%d prims=%d" % [_fase, m_v0.fps, m_v0.avg_ms, m_v0.max_ms, m_v0.draws, m_v0.prims])
	await _foto(juego, out_dir, "04_p04_via0_sel.png", Vector3(pm.x, pm.y, pm.z), 54.0, 46.0, 0.0)

	ed.sel_entidad.clear()
	ed.seleccion = -1
	ed.marcas.hide()

	# 5. P1-09: Veredas en curva + cruce.
	await _foto(juego, out_dir, "05_p09_veredas_curva_y_cruce.png", Vector3(-18.0, 1.0, yb + 22.0), 38.0, 34.0, -28.0)

	# 6. P1-10: Pintura circular grande y pequeña + aro de selección.
	ed.elegir(10) # SUELO
	ed.forma_suelo = "redondo"
	ed.tipo_suelo = "hormigon"
	ed.radio_suelo = 6.0
	ed.dureza_suelo = 0.90
	ed._pintar_suelo_trazo(Vector2(-32.0, yb + 24.0))
	ed.tipo_suelo = "adoquin"
	ed.radio_suelo = 3.0
	ed._pintar_suelo_trazo(Vector2(-18.0, yb + 24.0))
	if juego.terreno.has_method("subir_pav_si_sucio"):
		juego.terreno.subir_pav_si_sucio()
	ed.cursor = Vector2.INF
	ed.prever(Vector2(-32.0, yb + 24.0))
	await _foto(juego, out_dir, "06_p10_circulos_pintura.png", Vector3(-26.0, 1.0, yb + 24.0), 26.0, 48.0, 0.0)

	# 7. P1-08: Preview de cable en modo Conectar cable.
	c.colocar_mobiliario("poste_electrico", Vector2(12.0, yb + 4.4), 0.0, vid_larga, false)
	c.colocar_mobiliario("poste_electrico", Vector2(30.0, yb + 4.4), 0.0, vid_larga, false)
	ed.refrescar_capas_urbanas(true)
	ed.elegir(9) # URBANO
	ed.sub_urbano = 0
	ed.elegir(9)
	ed._elegir_extra("mob_poste_electrico")
	ed.conectar_cable_activo = true
	if "_modo_cable" in ed:
		ed._modo_cable = "conectar"
		if ed.has_method("_limpiar_fantasma_extra"):
			ed._limpiar_fantasma_extra()
	var nids: Array = ed.red_electrica.nodos.keys()
	if not nids.is_empty():
		ed._nodo_cable_a = int(nids[0])
	ed.cursor = Vector2.INF
	ed.prever(Vector2(30.0, yb + 4.4))
	await _foto(juego, out_dir, "07_p08_cable_preview.png", Vector3(21.0, 2.0, yb + 4.4), 28.0, 32.0, -10.0)
	ed.conectar_cable_activo = false
	if "_modo_cable" in ed:
		ed._modo_cable = ""

	# 8. P1-09 UI de Veredas en calle seleccionada (subbarra visible + preview 3D en vivo).
	if not ed.visible:
		ed.abrir()
	ed.elegir(0)
	ed.seleccion = vid_larga
	ed.elegir(0)
	if ed.has_method("_abrir_editor_veredas"):
		ed._abrir_editor_veredas()
		ed.vereda_tmp_cfg = {"lado": "ambos", "ancho": 2.0, "material": "baldosa", "franja_verde": true}
		ed._actualizar_preview_vereda()
		ed._poblar_subbarra_vereda(true)
	await _foto(juego, out_dir, "08_p09_ui_veredas.png", Vector3(0.0, 1.0, yb + 4.0), 34.0, 36.0, -14.0)

	print("CAPTURAS_V21_OK fase=", _fase)
	quit(0)
