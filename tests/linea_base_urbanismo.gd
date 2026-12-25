extends SceneTree
## Fase 1: Línea base real (Vulkan Forward+) de rendimiento y captura «antes» de R01 (Cabaña del sur).

const OUT_DIR := "res://captures/urbanismo_ext"

func _initialize() -> void:
	_ejecutar.call_deferred()

func _esperar(n := 8) -> void:
	for i in n:
		await process_frame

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
	var fps_avg := float(frames_n) / maxf(0.001, total_s)
	var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var mem_mib := float(OS.get_static_memory_usage()) / 1048576.0
	var r := {
		"label": label,
		"fps": snappedf(fps_avg, 0.1),
		"p95_ms": snappedf(p95, 0.01),
		"draws": int(draw_calls),
		"nodes": int(nodes),
		"mem_mib": snappedf(mem_mib, 0.1),
	}
	print("BASELINE ", JSON.stringify(r))
	return r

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
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root_win.add_child(juego)
	await _esperar(15)

	# Construir barrio mínimo con R01 para capturar antes del rediseño.
	var c = juego.editor.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 18.0
	_via(c, Vector2(-36.0, yb - 95.0), Vector2(-36.0, yb + 12.0))
	_via(c, Vector2(36.0, yb - 95.0), Vector2(36.0, yb + 12.0))
	_via(c, Vector2(-36.0, yb - 95.0), Vector2(36.0, yb - 95.0))
	_via(c, Vector2(-36.0, yb - 65.0), Vector2(36.0, yb - 65.0))
	var id_r01 := _edif(c, "R01", Vector2(0.0, yb - 78.5))
	_edif(c, "R02", Vector2(20.0, yb - 78.5))
	_edif(c, "R03", Vector2(-20.0, yb - 78.5))
	c.avanzar(21.0)
	juego.editor.reconstruir()
	juego.editor.obras.refrescar()
	juego.ensayo_luz = true
	juego.hora = 1
	juego.iluminar()

	if id_r01 > 0 and c.objetos.has(id_r01):
		var o1: Dictionary = c.objetos[id_r01]
		juego.camara.foco = Vector3(o1.p.x, 0.0, o1.p.y + 1.5)
		juego.camara.size = 20.0
		juego.camara.objetivo = 20.0
		juego.camara.angulo = 32.0
		juego.camara.giro = 26.0
		juego.camara.actualizar()
		await _esperar(10)
		root_win.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/00_r01_antes.png"))

	# Cámara aérea de referencia para medir rendimiento antes de cambios.
	juego.camara.foco = Vector3(0.0, 0.0, yb - 55.0)
	juego.camara.size = 68.0
	juego.camara.objetivo = 68.0
	juego.camara.angulo = 45.0
	juego.camara.giro = -15.0
	juego.camara.actualizar()

	print("GPU ", RenderingServer.get_video_adapter_name(), " API ", RenderingServer.get_video_adapter_api_version())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var resultados := []
	# 1. Preset 2 (960x540), calidad 1, día, HUD básico
	juego.preset = 2
	juego.calidad = 1
	juego.encuadrar()
	juego.iluminar()
	resultados.append(await _medir("p2_960x540_c1_dia_hud_min", 90))

	# 2. Preset 2, calidad 1, día, HUD completo (Monitor + Diagnóstico + Build)
	juego.panel.show()
	juego.capa(4)
	juego.editor.abrir()
	resultados.append(await _medir("p2_960x540_c1_dia_hud_full_vidrio2", 90))

	# 3. Igual pero vidrio = 0 (aislar coste del blur de vidrio)
	juego.preferencias.vidrio = 0
	juego.preferencias.aplicar(juego)
	resultados.append(await _medir("p2_960x540_c1_dia_hud_full_vidrio0", 90))
	juego.preferencias.vidrio = 2
	juego.preferencias.aplicar(juego)
	juego.editor.abrir()
	juego.capa(0)
	juego.panel.hide()

	# 4. Preset 2, calidad 2 (SSAO + sombras sotobosque), día
	juego.calidad = 2
	juego.plantar()
	juego.iluminar()
	resultados.append(await _medir("p2_960x540_c2_dia", 90))

	# 5. Preset 2, calidad 2, noche (faros + SSAO)
	juego.hora = 3
	juego.iluminar()
	resultados.append(await _medir("p2_960x540_c2_noche_faros", 90))

	# 6. Preset 3 (1920x1080 interno), calidad 1, día
	juego.calidad = 1
	juego.hora = 1
	juego.preset = 3
	juego.plantar()
	juego.encuadrar()
	juego.iluminar()
	resultados.append(await _medir("p3_1920x1080_c1_dia", 60))

	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + "/baseline.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(resultados, "  "))
	f.close()
	print("LINEA_BASE_OK")
	quit(0)
