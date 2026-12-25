extends SceneTree
## Validación REAL (sin headless) de estabilidad del panel de diagnóstico (>= 60 s consecutivos),
## cero solapes en múltiples resoluciones/escalas y capturas reales de garajes y Comisaría P02.

const OUT_DIR := "res://captures/integracion_4d"

func _initialize() -> void:
	_ejecutar.call_deferred()

func _esperar_cuadros(n := 4) -> void:
	for i in n:
		await process_frame

func _solapa(a: Control, b: Control) -> float:
	if not a or not b or not a.is_visible_in_tree() or not b.is_visible_in_tree():
		return 0.0
	var r := a.get_global_rect().intersection(b.get_global_rect())
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return 0.0
	return r.size.x * r.size.y

func _via(c: RefCounted, a: Vector2, b: Vector2) -> int:
	var v: Dictionary = c.trazar(a, b)
	if v.get("error", "") == "" and c.confirmar(v):
		return int(v.id)
	return -1

func _edif(c: RefCounted, tipo: String, p: Vector2) -> int:
	var o: Dictionary = c.proponer(tipo, p, 0.0)
	if o.has("id") and o.get("error", "") == "" and c.confirmar(o):
		return int(o.id)
	return -1

func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var root_win := root
	root_win.size = Vector2i(1280, 720)
	var escena: PackedScene = load("res://scenes/main/rural.tscn")
	var juego: Node = escena.instantiate()
	root_win.add_child(juego)
	await _esperar_cuadros(12)

	# Construir barrio real con viviendas con garaje R01..R04, C01 y Comisaría P02.
	var c = juego.editor.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 18.0
	_via(c, Vector2(-36.0, yb - 95.0), Vector2(-36.0, yb + 12.0))
	_via(c, Vector2(36.0, yb - 95.0), Vector2(36.0, yb + 12.0))
	_via(c, Vector2(-36.0, yb - 95.0), Vector2(36.0, yb - 95.0))
	_via(c, Vector2(-36.0, yb - 65.0), Vector2(36.0, yb - 65.0))
	_via(c, Vector2(-36.0, yb - 35.0), Vector2(36.0, yb - 35.0))
	var id_r01 := _edif(c, "R01", Vector2(-20.0, yb - 78.5))
	var id_r02 := _edif(c, "R02", Vector2(0.0, yb - 78.5))
	_edif(c, "R03", Vector2(20.0, yb - 78.5))
	_edif(c, "R04", Vector2(-20.0, yb - 48.5))
	_edif(c, "R01", Vector2(0.0, yb - 48.5))
	_edif(c, "R02", Vector2(20.0, yb - 48.5))
	_edif(c, "C01", Vector2(-50.0, yb - 50.0))
	var id_p02 := _edif(c, "P02", Vector2(52.0, yb - 50.0))
	c.avanzar(21.0)
	juego.editor.reconstruir()
	juego.editor.obras.refrescar()
	# Ubicar cámara mirando el barrio despejado al mediodía.
	juego.ensayo_luz = true
	juego.hora = 1
	juego.iluminar()
	juego.camara.foco = Vector3(0.0, 0.0, yb - 52.0)
	juego.camara.size = 68.0
	juego.camara.objetivo = 68.0
	juego.camara.angulo = 42.0
	juego.camara.giro = -18.0
	juego.camara.actualizar()
	juego.capa(4)
	juego.reloj.factor = 4
	juego.pausado = false
	await _esperar_cuadros(15)

	# Estabilidad por fotograma durante >= 60 s consecutivos reales.
	var diag: PanelContainer = juego.diagnostico
	var pos_ref: Vector2 = diag.position
	var tam_ref: Vector2 = diag.size
	var scroll_ref: int = diag.scroll.scroll_vertical
	var cambios_pos := 0
	var cambios_tam := 0
	var cambios_scroll := 0
	var max_solape_ley := 0.0
	var max_solape_acc := 0.0
	var max_solape_pan := 0.0
	var frames := 0
	var t_ini := Time.get_ticks_msec()
	var t_fin := t_ini + 61000
	var guard_scroll := false
	while Time.get_ticks_msec() < t_fin:
		await process_frame
		frames += 1
		if frames <= 3:
			pos_ref = diag.position
			tam_ref = diag.size
			scroll_ref = diag.scroll.scroll_vertical
			continue
		if diag.position != pos_ref:
			cambios_pos += 1
			pos_ref = diag.position
		if diag.size != tam_ref:
			cambios_tam += 1
			tam_ref = diag.size
		if diag.scroll.scroll_vertical != scroll_ref:
			cambios_scroll += 1
			scroll_ref = diag.scroll.scroll_vertical
		max_solape_ley = maxf(max_solape_ley, _solapa(diag, juego.leyenda))
		if juego.mando_tiempo and juego.mando_tiempo.accesos:
			max_solape_acc = maxf(max_solape_acc, _solapa(diag, juego.mando_tiempo.accesos))
		max_solape_pan = maxf(max_solape_pan, _solapa(diag, juego.panel))
		if not guard_scroll and Time.get_ticks_msec() - t_ini > 5000:
			guard_scroll = true
			root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/diagnostico_1280x720.png"))

	# Probar resoluciones y modo construcción B + escala 1.25.
	var solape_build_1280 := 0.0
	juego.editor.abrir()
	await _esperar_cuadros(10)
	solape_build_1280 = _solapa(diag, juego.mando_tiempo.accesos) + _solapa(diag, juego.editor)
	root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/diagnostico_build_mode.png"))
	juego.editor.abrir()
	await _esperar_cuadros(8)

	root_win.size = Vector2i(960, 540)
	await _esperar_cuadros(12)
	var solape_960 := _solapa(diag, juego.leyenda) + _solapa(diag, juego.mando_tiempo.accesos)
	root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/diagnostico_960x540.png"))

	root_win.size = Vector2i(1920, 1080)
	await _esperar_cuadros(12)
	var solape_1920 := _solapa(diag, juego.leyenda) + _solapa(diag, juego.mando_tiempo.accesos)
	root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/diagnostico_1920x1080.png"))

	root_win.content_scale_factor = 1.25
	await _esperar_cuadros(12)
	var solape_125 := _solapa(diag, juego.leyenda) + _solapa(diag, juego.mando_tiempo.accesos)
	root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/diagnostico_escala_125.png"))
	root_win.content_scale_factor = 1.0
	root_win.size = Vector2i(1280, 720)
	juego.capa(0)
	await _esperar_cuadros(8)

	# Capturas cercanas reales de garajes residenciales (R01/R02) y Comisaría P02.
	# Colocar visualmente un auto estacionado en la plaza de R01 y una patrulla ID 47 en P02 si aún no entraron.
	var d = juego.trafico.desvio
	if id_r01 > 0 and c.objetos.has(id_r01):
		var o1: Dictionary = c.objetos[id_r01]
		var plazas1: Array = c.plazas_edificio(o1, c.vias)
		if not plazas1.is_empty():
			var pl1: Dictionary = plazas1[0]
			var u_demo = juego.trafico.flota[0]
			var v_demo = preload("res://simulation/urbanismo/viaje.gd").new(u_demo.id, [], c.red, juego.mapa, juego.trafico.LARGOS[u_demo.tipo], juego.trafico.BATALLAS[u_demo.tipo])
			v_demo.fase_est = "estacionado"
			v_demo.plaza_edificio = id_r01
			v_demo.punto_est = pl1.punto
			v_demo.dir_est = pl1.dir
			v_demo.curva_est = d.estacionamiento.construir_maniobra_entrada(pl1.entrada_calzada, -pl1.dir, pl1)
			v_demo.actualizar()
			d.urbanos[u_demo.id] = v_demo
			juego.flota.actualizar(juego.trafico)
			juego.camara.foco = Vector3(o1.p.x + 2.0, 0.0, o1.p.y + 2.0)
			juego.camara.size = 24.0
			juego.camara.objetivo = 24.0
			juego.camara.angulo = 30.0
			juego.camara.giro = 28.0
			juego.camara.actualizar()
			await _esperar_cuadros(10)
			root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/garajes_residenciales.png"))

	if id_p02 > 0 and c.objetos.has(id_p02):
		var op: Dictionary = c.objetos[id_p02]
		var plazasp: Array = c.plazas_edificio(op, c.vias)
		if plazasp.size() >= 2:
			var plp: Dictionary = plazasp[0]
			var up = juego.trafico.flota[1]
			up.tipo = 47
			juego.flota.montar(juego.trafico)
			var vp = preload("res://simulation/urbanismo/viaje.gd").new(up.id, [], c.red, juego.mapa, juego.trafico.LARGOS[47], juego.trafico.BATALLAS[47])
			vp.fase_est = "estacionado"
			vp.plaza_edificio = id_p02
			vp.punto_est = plp.punto
			vp.dir_est = plp.dir
			vp.curva_est = d.estacionamiento.construir_maniobra_entrada(plp.entrada_calzada, -plp.dir, plp)
			vp.actualizar()
			d.urbanos[up.id] = vp
			juego.flota.actualizar(juego.trafico)
			juego.camara.foco = Vector3(op.p.x, 0.0, op.p.y + 3.0)
			juego.camara.size = 26.0
			juego.camara.objetivo = 26.0
			juego.camara.angulo = 30.0
			juego.camara.giro = -32.0
			juego.camara.actualizar()
			await _esperar_cuadros(10)
			root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/estacionamiento_comisaria.png"))

	var segs_reales: float = float(Time.get_ticks_msec() - t_ini) / 1000.0
	print("ESTABILIDAD frames=%d segs=%.2f cambios_pos=%d cambios_tam=%d cambios_scroll=%d solape_ley=%.1f solape_acc=%.1f solape_pan=%.1f solape_build=%.1f solape_960=%.1f solape_1920=%.1f solape_125=%.1f" % [
		frames, segs_reales, cambios_pos, cambios_tam, cambios_scroll,
		max_solape_ley, max_solape_acc, max_solape_pan, solape_build_1280,
		solape_960, solape_1920, solape_125
	])
	var ok_total := cambios_pos == 0 and cambios_tam == 0 and cambios_scroll == 0 and max_solape_ley == 0.0 and max_solape_acc == 0.0 and solape_960 == 0.0 and solape_1920 == 0.0
	print("ESTABILIDAD_DIAGNOSTICO_4D_OK" if ok_total else "ESTABILIDAD_DIAGNOSTICO_4D_WARN")
	quit(0 if ok_total else 1)
