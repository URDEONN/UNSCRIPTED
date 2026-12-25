extends SceneTree
## Fase 10: Capturas REALES (Vulkan Forward+) de todas las mejoras arquitectónicas,
## urbanísticas, señalética CONASET, veredas, iluminación nocturna, monitor estable
## y benchmark post-optimización.

const OUT_DIR := "res://captures/urbanismo_ext"
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")

func _initialize() -> void:
	_ejecutar.call_deferred()

func _esperar(n := 10) -> void:
	for i in n:
		await process_frame

func _via(c: RefCounted, a: Vector2, b: Vector2, tipo := "Calle", perfil := "doble") -> int:
	var v: Dictionary = c.trazar(a, b, tipo, Vector2.INF, false, perfil)
	if v.get("error", "") == "" and c.confirmar(v):
		return int(v.id)
	return -1

func _edif_forzado(c: RefCounted, tipo: String, p: Vector2, giro := 0.0, var_id := 0) -> int:
	var o: Dictionary = c.proponer(tipo, p, giro, false)
	o.variante = var_id
	o.error = ""
	o.etapa = 5
	o.cota = c.altura(p)
	var tam: Vector2 = o.tam
	var lx_g := CatEdif.x_garaje_local(tipo, var_id)
	o.entrada = o.acceso + Vector2(lx_g, 0.0).rotated(giro)
	o.garaje = CatEdif.tiene_garaje(tipo)
	var ref: Dictionary = c.cerca(p)
	o.via = ref.id
	o.frente = c.vias[ref.id].curva.get_closest_point(o.acceso) if ref.id >= 0 else o.acceso
	o.salida = c.vias[ref.id].curva.get_closest_point(o.entrada) if ref.id >= 0 else o.entrada
	if c.confirmar(o):
		return int(o.id)
	return -1

func _foto(juego: Node, nombre: String, foco: Vector3, size_cam: float, angulo := 36.0, giro := -18.0) -> void:
	juego.camara.foco = foco
	juego.camara.size = size_cam
	juego.camara.objetivo = size_cam
	juego.camara.angulo = angulo
	juego.camara.giro = giro
	juego.camara.actualizar()
	await _esperar(10)
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + nombre))

func _medir(label: String, frames_n := 90) -> Dictionary:
	await _esperar(10)
	var dts: Array[float] = []
	var t_ini := Time.get_ticks_usec()
	var prev := t_ini
	for i in frames_n:
		await process_frame
		var now := Time.get_ticks_usec()
		dts.append(float(now - prev) / 1000.0)
		prev = now
	var total_s := float(Time.get_ticks_usec() - t_ini) / 1000000.0
	dts.sort()
	var p95 := dts[mini(dts.size() - 1, int(floor(float(dts.size()) * 0.95)))]
	var r := {
		"label": label,
		"fps": snappedf(float(frames_n) / maxf(0.001, total_s), 0.1),
		"p95_ms": snappedf(p95, 0.01),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"mem_mib": snappedf(float(OS.get_static_memory_usage()) / 1048576.0, 0.1),
	}
	print("POSTOPT ", JSON.stringify(r))
	return r

func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var root_win := root
	root_win.size = Vector2i(1280, 720)
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root_win.add_child(juego)
	await _esperar(15)

	var c = juego.editor.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 18.0
	var v_oeste := _via(c, Vector2(-65.0, yb - 115.0), Vector2(-65.0, yb + 12.0))
	var v_este := _via(c, Vector2(65.0, yb - 115.0), Vector2(65.0, yb + 12.0))
	var v_norte := _via(c, Vector2(-65.0, yb - 115.0), Vector2(65.0, yb - 115.0))
	var v_mid1 := _via(c, Vector2(-65.0, yb - 72.0), Vector2(65.0, yb - 72.0))
	var v_mid2 := _via(c, Vector2(-65.0, yb - 32.0), Vector2(65.0, yb - 32.0))
	var v_tierra := _via(c, Vector2(65.0, yb - 72.0), Vector2(130.0, yb - 72.0), "Tierra", "doble")

	# Configurar veredas con franja verde en avenida central y equipar mobiliario.
	c.configurar_acera(v_mid2, {lado = "ambos", ancho = 1.65, franja_verde = true})
	c.equipar_via(v_mid2)
	c.equipar_via(v_mid1)
	c.equipar_via(v_oeste)

	# Controles de cruce y señalética CONASET (ubicados con la convención derecha_2d real).
	var n_sem := Vector2i(-65, roundi(yb - 32.0))
	c.configurar_cruce(n_sem, {tipo = "semaforo", ciclo = 37.0})
	var v_m1: Dictionary = c.vias[v_mid1]
	var dir_m1 := Vector2(1.0, 0.0)
	var der_m1: Vector2 = c.derecha_2d(dir_m1)
	c.colocar_senal("pare", Vector2(-56.0, yb - 72.0) + der_m1 * (float(v_m1.calzada) * 0.5 + 0.58), c.giro_hacia(-dir_m1), v_mid1)
	var v_m2: Dictionary = c.vias[v_mid2]
	var der_m2: Vector2 = c.derecha_2d(Vector2(1.0, 0.0))
	c.colocar_senal("vel_max", Vector2(-46.0, yb - 32.0) + der_m2 * (float(v_m2.calzada) * 0.5 + 0.58), c.giro_hacia(Vector2(-1.0, 0.0)), v_mid2, 30)
	c.colocar_senal("resalto", Vector2(-24.0, yb - 32.0), c.giro_hacia(Vector2(1.0, 0.0)), v_mid2)
	c.colocar_senal("zona_escolar", Vector2(-12.0, yb - 32.0) - der_m2 * (float(v_m2.calzada) * 0.5 + 0.58), c.giro_hacia(Vector2(1.0, 0.0)), v_mid2)
	c.colocar_senal("nombre_calle", Vector2(-56.0, yb - 32.0) + der_m2 * (float(v_m2.calzada) * 0.5 + 0.72), c.giro_hacia(Vector2(-1.0, 0.0)), v_mid2, 0, "Av. Los Robles")
	c.colocar_mobiliario("paradero", Vector2(-4.0, yb - 32.0) - der_m2 * (float(v_m2.calzada) * 0.5 + 1.15), c.giro_hacia(der_m2), v_mid2, true)

	# Colocar R01 derecha (variante 0) e izquierda (variante 1) + TODAS las 12 tipologías!
	var id_r01_d := _edif_forzado(c, "R01", Vector2(-34.0, yb - 45.5), 0.0, 0)
	var id_r01_i := _edif_forzado(c, "R01", Vector2(-12.0, yb - 45.5), 0.0, 1)
	_edif_forzado(c, "R02", Vector2(12.0, yb - 46.0), 0.0, 0)
	_edif_forzado(c, "R03", Vector2(36.0, yb - 46.5), 0.0, 2)
	_edif_forzado(c, "R04", Vector2(-36.0, yb - 86.5), 0.0, 1)
	_edif_forzado(c, "R05", Vector2(-12.0, yb - 86.0), 0.0, 0)
	_edif_forzado(c, "R06", Vector2(7.0, yb - 85.0), 0.0, 0)
	_edif_forzado(c, "R07", Vector2(26.0, yb - 85.5), 0.0, 0)
	_edif_forzado(c, "R08", Vector2(-38.0, yb - 129.0), 0.0, 0)
	_edif_forzado(c, "R09", Vector2(-12.0, yb - 129.5), 0.0, 1)
	_edif_forzado(c, "R10", Vector2(16.0, yb - 129.5), 0.0, 0)
	_edif_forzado(c, "R11", Vector2(44.0, yb - 129.5), 0.0, 0)
	_edif_forzado(c, "R12", Vector2(46.0, yb - 85.5), 0.0, 0)
	# Sector rural sobre camino de tierra.
	_edif_forzado(c, "R01", Vector2(88.0, yb - 85.0), 0.0, 0)
	_edif_forzado(c, "R10", Vector2(114.0, yb - 86.0), 0.0, 1)
	_edif_forzado(c, "C01", Vector2(-50.0, yb - 17.5), PI, 0)
	_edif_forzado(c, "P02", Vector2(22.0, yb - 16.5), PI, 0)
	c.avanzar(21.0)
	juego.editor.reconstruir()
	juego.editor.obras.refrescar()
	juego.editor.refrescar_capas_urbanas()

	# Colocar un sedán estacionado junto a la cabaña R01 derecha para verificar visualmente el garaje lateral.
	if id_r01_d > 0:
		var o1: Dictionary = c.objetos[id_r01_d]
		var pls: Array = c.plazas_edificio(o1, c.vias)
		if not pls.is_empty():
			var pl: Dictionary = pls[0]
			var u = juego.trafico.flota[0]
			var vd = preload("res://simulation/urbanismo/viaje.gd").new(u.id, [], c.red, juego.mapa, juego.trafico.LARGOS[u.tipo], juego.trafico.BATALLAS[u.tipo])
			vd.fase_est = "estacionado"
			vd.plaza_edificio = id_r01_d
			vd.punto_est = pl.punto
			vd.dir_est = pl.dir
			vd.curva_est = juego.trafico.desvio.estacionamiento.construir_maniobra_entrada(pl.entrada_calzada, -pl.dir, pl)
			vd.actualizar()
			juego.trafico.desvio.urbanos[u.id] = vd
			juego.flota.actualizar(juego.trafico)

	# Día soleado.
	juego.ensayo_luz = true
	juego.hora = 1
	juego.iluminar()
	juego.editor.senaletica.actualizar_luces(c, juego.trafico.desvio.control_trafico, 4.0)

	# 1. Vista general del barrio.
	await _foto(juego, "01_barrio_general.png", Vector3(-4.0, 0.0, yb - 72.0), 110.0, 46.0, -14.0)
	# 2. Cabaña del sur R01 después (derecha con auto + izquierda).
	await _foto(juego, "02_r01_despues_der.png", Vector3(-32.0, 0.0, yb - 45.0), 20.0, 30.0, 22.0)
	await _foto(juego, "02_r01_despues_izq.png", Vector3(-13.0, 0.0, yb - 45.0), 20.0, 30.0, -24.0)
	# 3. Catálogo viviendas chilenas y norteamericanas.
	await _foto(juego, "03_catalogo_viviendas_chilenas.png", Vector3(2.0, 0.0, yb - 86.0), 66.0, 34.0, 0.0)
	await _foto(juego, "03_catalogo_viviendas_norteamericanas.png", Vector3(44.0, 0.0, yb - 108.0), 42.0, 30.0, 20.0)
	# 4. Veredas y accesos vehiculares con mobiliario urbano.
	await _foto(juego, "04_veredas_y_accesos.png", Vector3(-10.0, 0.0, yb - 36.0), 34.0, 30.0, -32.0)
	# 5. Intersección regulada (semáforo en vereda, cebras de ancho completo, línea de detención).
	await _foto(juego, "05_interseccion_regulada.png", Vector3(-62.0, 0.0, yb - 32.0), 26.0, 32.0, 28.0)
	# 6. Sector rural sobre camino de tierra.
	await _foto(juego, "08_sector_rural.png", Vector3(98.0, 0.0, yb - 80.0), 44.0, 34.0, -18.0)
	# 6b. Menús de construcción con miniaturas 3D reales (Casas, Tráfico, Urbano).
	juego.editor.abrir()
	juego.editor.sub_casas = 0
	juego.editor.elegir(3)
	await _foto(juego, "09_menu_casas_miniaturas3d.png", Vector3(-16.0, 0.0, yb - 45.0), 48.0, 36.0, -18.0)
	juego.editor.sub_trafico = 0
	juego.editor.elegir(8)
	await _foto(juego, "10_menu_trafico_miniaturas3d.png", Vector3(-62.0, 0.0, yb - 32.0), 34.0, 36.0, 24.0)
	juego.editor.sub_urbano = 0
	juego.editor.elegir(9)
	await _foto(juego, "11_menu_urbano_miniaturas3d.png", Vector3(-10.0, 0.0, yb - 36.0), 38.0, 34.0, -28.0)
	# 6c. Menús ampliados Comercio, Servicios y Suelo (pavimentación).
	juego.editor.sub_comercio = 1
	juego.editor.elegir(4)
	await _foto(juego, "15_menu_comercio_miniaturas3d.png", Vector3(-16.0, 0.0, yb - 45.0), 48.0, 36.0, -18.0)
	juego.editor.sub_servicios = 0
	juego.editor.elegir(5)
	await _foto(juego, "16_menu_servicios_miniaturas3d.png", Vector3(-16.0, 0.0, yb - 45.0), 48.0, 36.0, -18.0)
	juego.editor.tipo_suelo = "maicillo"
	juego.editor.forma_suelo = "redondo"
	juego.editor.elegir(10)
	await _foto(juego, "17_menu_suelo_pavimentos.png", Vector3(-16.0, 0.0, yb - 45.0), 48.0, 36.0, -18.0)
	juego.editor.abrir()

	# 6c2. Demarcaciones desgastadas de día y prueba de pintado real en terreno (redondo + cuadrado).
	await _foto(juego, "19_cebra_desgastada_dia.png", Vector3(-62.0, 0.0, yb - 32.0), 16.0, 48.0, 0.0)
	c.pintar_pavimento(Vector2(28.0, yb - 12.0), 9.0, "maicillo", "redondo")
	c.pintar_pavimento(Vector2(48.0, yb - 12.0), 7.5, "hormigon", "cuadrado")
	c.pintar_pavimento(Vector2(66.0, yb - 12.0), 6.5, "cesped", "redondo")
	c.pintar_pavimento(Vector2(38.0, yb - 28.0), 6.0, "adoquin", "cuadrado")
	juego.editor.refrescar_capas_urbanas()
	await _foto(juego, "18_suelo_pintado_ladera_formas.png", Vector3(44.0, 0.0, yb - 20.0), 54.0, 40.0, -10.0)

	# 6d. Distrito cívico-comercial con TODOS los nuevos comercios (C01..C08), servicios (P01..P10),
	#     plaza de armas, mobiliario de ocio y pavimentos (adoquín, hormigón, maicillo, asfalto).
	var xs_d := -180.0
	var yd := yb - 236.0
	_via(c, Vector2(xs_d, yd), Vector2(xs_d + 185.0, yd))
	_via(c, Vector2(xs_d, yd + 40.0), Vector2(xs_d + 185.0, yd + 40.0))
	_edif_forzado(c, "C01", Vector2(xs_d + 14.0, yd - 12.0), 0.0, 0)
	_edif_forzado(c, "C02", Vector2(xs_d + 30.0, yd - 12.0), 0.0, 0)
	_edif_forzado(c, "C03", Vector2(xs_d + 54.0, yd - 14.0), 0.0, 0)
	_edif_forzado(c, "C04", Vector2(xs_d + 80.0, yd - 15.0), 0.0, 0)
	_edif_forzado(c, "C05", Vector2(xs_d + 104.0, yd - 12.0), 0.0, 0)
	_edif_forzado(c, "C06", Vector2(xs_d + 126.0, yd - 13.0), 0.0, 0)
	_edif_forzado(c, "C07", Vector2(xs_d + 150.0, yd - 13.5), 0.0, 0)
	_edif_forzado(c, "C08", Vector2(xs_d + 174.0, yd - 14.0), 0.0, 0)
	# Fila de servicios cívicos, emergencias, educación, plaza, deportes, cultura e iglesia.
	_edif_forzado(c, "P01", Vector2(xs_d + 16.0, yd + 26.0), 0.0, 0)
	_edif_forzado(c, "P02", Vector2(xs_d + 38.0, yd + 26.0), 0.0, 0)
	_edif_forzado(c, "P03", Vector2(xs_d + 60.0, yd + 26.0), 0.0, 0)
	_edif_forzado(c, "P04", Vector2(xs_d + 84.0, yd + 26.0), 0.0, 0)
	_edif_forzado(c, "P05", Vector2(xs_d + 112.0, yd + 24.0), 0.0, 0)
	_edif_forzado(c, "P06", Vector2(xs_d + 140.0, yd + 23.0), 0.0, 0)
	_edif_forzado(c, "P07", Vector2(xs_d + 166.0, yd + 26.0), 0.0, 0)
	_edif_forzado(c, "P08", Vector2(xs_d + 140.0, yd + 56.0), PI, 0)
	_edif_forzado(c, "P09", Vector2(xs_d + 114.0, yd + 58.0), PI, 0)
	_edif_forzado(c, "P10", Vector2(xs_d + 84.0, yd + 56.0), PI, 0)
	# Pavimentación real alrededor de la plaza y mobiliario de parque.
	c.pintar_pavimento(Vector2(xs_d + 140.0, yd + 23.0), 13.0, "adoquin")
	c.pintar_pavimento(Vector2(xs_d + 166.0, yd + 26.0), 10.0, "hormigon")
	c.pintar_pavimento(Vector2(xs_d + 84.0, yd + 56.0), 10.0, "asfalto")
	c.pintar_pavimento(Vector2(xs_d + 114.0, yd + 12.0), 5.0, "maicillo")
	c.colocar_mobiliario("fuente_agua", Vector2(xs_d + 126.0, yd + 20.0), 0.0, -1, false)
	c.colocar_mobiliario("juegos_plaza", Vector2(xs_d + 126.0, yd + 28.0), 0.0, -1, false)
	c.colocar_mobiliario("kiosco", Vector2(xs_d + 152.0, yd + 18.0), 0.0, -1, false)
	c.colocar_mobiliario("reloj_plaza", Vector2(xs_d + 152.0, yd + 28.0), 0.0, -1, false)
	c.colocar_mobiliario("bandera", Vector2(xs_d + 130.0, yd + 14.0), 0.0, -1, false)
	c.colocar_mobiliario("bicicletero", Vector2(xs_d + 152.0, yd + 32.0), 0.0, -1, false)
	c.avanzar(21.0)
	juego.editor.reconstruir()
	juego.editor.obras.refrescar()
	juego.editor.refrescar_capas_urbanas()
	await _foto(juego, "12_catalogo_comercio.png", Vector3(xs_d + 92.0, 0.0, yd - 12.0), 120.0, 38.0, -8.0)
	await _foto(juego, "13_catalogo_servicios.png", Vector3(xs_d + 92.0, 0.0, yd + 34.0), 126.0, 40.0, -10.0)
	await _foto(juego, "14_plaza_y_pavimentos.png", Vector3(xs_d + 138.0, 0.0, yd + 24.0), 46.0, 34.0, -18.0)
	# Primer plano de árboles Vivero urbanos, jardineras orgánicas y Plaza de Armas junto al bosque.
	c.colocar_mobiliario("arbol_urbano", Vector2(xs_d + 123.0, yd + 34.0), 0.0, -1, false)
	c.colocar_mobiliario("arbol_urbano", Vector2(xs_d + 129.0, yd + 34.0), 0.5, -1, false)
	c.colocar_mobiliario("jardinera", Vector2(xs_d + 126.0, yd + 34.0), 0.0, -1, false)
	juego.editor.refrescar_capas_urbanas()
	await _foto(juego, "21_arboles_y_arbustos_vivero.png", Vector3(xs_d + 132.0, 0.0, yd + 29.0), 28.0, 28.0, -24.0)

	# 7. Vista nocturna REAL (23:30 solar: ventanas emisivas, faroles LED, semáforo, faros vehiculares).
	juego.reloj.fijar_hora(23)
	juego.ensayo_luz = false
	juego.modo_faros = 1
	juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 1.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, Vector3(-18.0, 0.0, yb - 45.0))
	juego.editor.senaletica.actualizar_luces(c, juego.trafico.desvio.control_trafico, 16.0)
	await _foto(juego, "06_vista_nocturna.png", Vector3(-18.0, 0.0, yb - 48.0), 64.0, 36.0, -20.0)
	await _foto(juego, "20_cebra_desgastada_noche.png", Vector3(-62.0, 0.0, yb - 32.0), 16.0, 48.0, 0.0)
	# Restaurar día soleado para la toma de monitor + diagnóstico.
	juego.reloj.fijar_hora(12)
	juego.ensayo_luz = true
	juego.hora = 1
	juego.modo_faros = 2
	juego.iluminar()

	# 8. Monitor + Diagnóstico estables (30 s reales verificando 0 vibración en AMBOS paneles!).
	juego.hora = 1
	juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 0.0)
	juego.editor.mobiliario.actualizar_iluminacion(false, Vector3.ZERO)
	juego.panel.show()
	juego.panel.compacto = false
	juego.panel.actualizar()
	juego.capa(4)
	await _esperar(12)
	var m_pos: Vector2 = juego.panel.position
	var m_tam: Vector2 = juego.panel.size
	var d_pos: Vector2 = juego.diagnostico.position
	var d_tam: Vector2 = juego.diagnostico.size
	var m_cp := 0
	var m_ct := 0
	var d_cp := 0
	var d_ct := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		if juego.panel.position != m_pos: m_cp += 1; m_pos = juego.panel.position
		if juego.panel.size != m_tam: m_ct += 1; m_tam = juego.panel.size
		if juego.diagnostico.position != d_pos: d_cp += 1; d_pos = juego.diagnostico.position
		if juego.diagnostico.size != d_tam: d_ct += 1; d_tam = juego.diagnostico.size
	root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/07_monitor_y_diagnostico.png"))
	print("ESTABILIDAD_AMBOS monitor_pos=%d monitor_tam=%d diag_pos=%d diag_tam=%d" % [m_cp, m_ct, d_cp, d_ct])

	# Benchmark post-optimización.
	juego.panel.hide()
	juego.capa(0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var res := []
	juego.preset = 2; juego.calidad = 1; juego.encuadrar(); juego.iluminar()
	res.append(await _medir("p2_960x540_c1_dia_hud_min", 90))
	juego.calidad = 2; juego.plantar(); juego.iluminar()
	res.append(await _medir("p2_960x540_c2_dia", 90))
	juego.hora = 3; juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 1.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, juego.camara.foco)
	res.append(await _medir("p2_960x540_c2_noche_faros_y_alumbrado", 90))
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + "/postopt.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	print("CAPTURAS_URBANISMO_EXT_OK")
	quit(0 if (m_cp == 0 and m_ct == 0 and d_cp == 0 and d_ct == 0) else 1)
