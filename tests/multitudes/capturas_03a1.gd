extends SceneTree
## Generador de las 14 capturas gráficas reales del Sprint 03A.1 + Galería HTML offline.
## Salida: captures/03a1_multitudes/01..14 + galeria.html

const BarrioEscena := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")
const HumanoEscena := preload("res://rendering/humanos_v1/humano_v1.tscn")

const DIR_SALIDA := "captures/03a1_multitudes"
var capturas_hechas: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + DIR_SALIDA))

	# Parte 1: Capturas en el Barrio REAL completo (`rural.tscn` + `IntegradorMultitudes`).
	var escena: Node = BarrioEscena.instantiate()
	escena.set("_poblacion", 50)
	root.add_child(escena)
	for _i in 40:
		await process_frame

	var rural: Node = escena.get("rural")
	var integrador: Node = escena.get("integrador")
	var panel: Control = escena.get("panel")
	integrador.gestor.establecer_poblacion(50, true)
	for _i in 35:
		await process_frame

	# 01_barrio_panoramica.png
	_cam(rural, Vector3(4.0, 0.0, 56.0), -14.0, 88.0)
	await _capturar("01_barrio_panoramica.png", "Barrio Real 02E.4 — Vista panorámica con tráfico y 50 humanos")

	# 02_barrio_50_humanos.png
	_cam(rural, Vector3(2.0, 0.0, 55.0), -20.0, 52.0)
	await _capturar("02_barrio_50_humanos.png", "Barrio Real — 50 Humanos V1 caminando por veredas y cruces")

	# 13_barrio_sin_diagnostico.png (apariencia limpia del juego)
	_cam(rural, Vector3(-12.0, 0.0, 55.0), -16.0, 44.0)
	await _capturar("13_barrio_sin_diagnostico.png", "Barrio Real limpio sin overlays técnicos (estado inicial por defecto)")

	# 03_peatones_vereda.png (acercamiento a vereda con peatones)
	var pos_vereda: Vector3 = integrador.gestor.ciudadanos[0].posicion if not integrador.gestor.ciudadanos.is_empty() else Vector3(10, 0, 59)
	_cam(rural, pos_vereda, -28.0, 18.0)
	await _capturar("03_peatones_vereda.png", "Detalle de peatones caminando sobre vereda real")

	# 04_cruce_con_vehiculos.png (intersección principal con vehículos y peatones)
	_cam(rural, Vector3(1.0, 0.0, 55.0), -24.0, 26.0)
	await _capturar("04_cruce_con_vehiculos.png", "Intersección real con paso de cebra, vehículos activos y peatones")

	# 05_paradero_ocupado.png (paradero con peatones esperando)
	var paraderos: Array = integrador.navegacion.obtener_paraderos()
	var pos_par := Vector3(14.0, 0.0, 59.0)
	if not paraderos.is_empty():
		pos_par = paraderos[0].posicion
		var slots: Array = paraderos[0].get("posiciones_espera", [])
		for si in mini(slots.size(), mini(3, integrador.gestor.ciudadanos.size())):
			integrador.gestor.ciudadanos[si].posicion = slots[si]
			integrador.gestor.ciudadanos[si].estado = "SENTADO" if si == 1 else "ESPERANDO_PARADERO"
			integrador.gestor.ciudadanos[si].duracion_espera = 15.0
			integrador.gestor._sincronizar_visual(integrador.gestor.ciudadanos[si], Vector3.ZERO, 0.03)
	_cam(rural, pos_par, -22.0, 16.0)
	await _capturar("05_paradero_ocupado.png", "Paradero urbano real con posiciones de espera y persona sentada")

	# 06_acceso_vivienda.png (acceso a vivienda real con humano saliendo)
	var pos_viv := Vector3(-22.0, 0.0, 64.0)
	for eid: Variant in integrador.navegacion.obtener_grafo().accesos_por_edificio:
		var accs: Array = integrador.navegacion.obtener_accesos(int(eid))
		if not accs.is_empty() and bool(accs[0].habilitado):
			pos_viv = accs[0].posicion
			if integrador.gestor.ciudadanos.size() > 4:
				integrador.gestor.ciudadanos[4].posicion = pos_viv
				integrador.gestor._sincronizar_visual(integrador.gestor.ciudadanos[4], Vector3(0, 0, -1.2), 0.03)
			break
	_cam(rural, pos_viv, -18.0, 20.0)
	await _capturar("06_acceso_vivienda.png", "Acceso peatonal desde puerta de vivienda procedural real hacia la vereda")

	# 07_multitud.png (100 humanos en el barrio)
	integrador.gestor.establecer_poblacion(100, true)
	for _i in 25:
		await process_frame
	_cam(rural, Vector3(2.0, 0.0, 55.0), -18.0, 54.0)
	await _capturar("07_multitud.png", "Multitud de 100 Humanos V1 circulando simultáneamente por el barrio")

	# 08_conduccion_peatones.png (vista cercana de calle con vehículo y peatones en vereda)
	integrador.gestor.establecer_poblacion(50, true)
	for _i in 15:
		await process_frame
	_cam(rural, Vector3(16.0, 0.0, 55.0), -82.0, 24.0)
	await _capturar("08_conduccion_peatones.png", "Perspectiva de calzada con vehículos reales y peatones en vereda")

	# 12_panel_diagnostico.png (panel técnico desplegado + overlay de red)
	panel.alternar_panel(true)
	integrador.establecer_diagnostico_visible(true)
	_cam(rural, Vector3(2.0, 0.0, 55.0), -20.0, 50.0)
	await _capturar("12_panel_diagnostico.png", "Panel técnico desplegado [P] con overlay de red y rutas activas")
	panel.alternar_panel(false)
	integrador.establecer_diagnostico_visible(false)

	# 09_barrio_nocturno.png (ciclo nocturno real con alumbrado y humanos)
	if "reloj" in rural and rural.reloj != null:
		rural.reloj.segundos = 22.0 * 3600.0
	rural.set("hora", 4)
	rural.call("iluminar")
	_cam(rural, Vector3(4.0, 0.0, 56.0), -18.0, 56.0)
	await _capturar("09_barrio_nocturno.png", "Barrio Real en horario nocturno con alumbrado público y peatones")

	escena.queue_free()
	for _i in 6:
		await process_frame

	# Parte 2: Escena limpia de estudio para primeros planos de Humanos V1 (10, 11, 14).
	await _capturar_estudio_humanos()
	_escribir_galeria_html()
	print("CAPTURAS_03A1_OK total=%d" % capturas_hechas.size())
	quit(0)


func _capturar_estudio_humanos() -> void:
	var est := Node3D.new()
	root.add_child(est)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.58, 0.70, 0.84)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.90, 0.94)
	env.ambient_light_energy = 0.65
	we.environment = env
	est.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	sol.light_energy = 1.2
	est.add_child(sol)

	var suelo := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(40, 40)
	suelo.mesh = pl
	var mat_s := StandardMaterial3D.new()
	mat_s.albedo_color = Color(0.48, 0.56, 0.39)
	suelo.material_override = mat_s
	est.add_child(suelo)

	var cam := Camera3D.new()
	cam.fov = 38.0
	est.add_child(cam)
	cam.make_current()

	# 14_cinco_arquetipos.png (de frente real: mirando hacia +Z hacia la cámara!)
	var arqs := ["H01", "H02", "H03", "H04", "H05"]
	var hs: Array[Node3D] = []
	for i in arqs.size():
		var h: Node3D = HumanoEscena.instantiate()
		est.add_child(h)
		h.configurar({"id": i + 1, "semilla": 37127 + i, "arquetipo": arqs[i]})
		h.position = Vector3((float(i) - 2.0) * 1.15, 0.0, 0.0)
		# Girar mirando hacia la cámara (+Z) usando establecer_movimiento con velocidad mínima.
		h.establecer_movimiento(Vector3(0, 0, 0.2), Vector3(0, 0, 1))
		for _f in 25:
			h._process(1.0 / 30.0)
		h.establecer_movimiento(Vector3.ZERO, Vector3(0, 0, 1))
		h.establecer_accion(&"quieto")
		hs.append(h)

	cam.position = Vector3(0.0, 1.15, 5.2)
	cam.look_at(Vector3(0.0, 0.92, 0.0), Vector3.UP)
	await _capturar("14_cinco_arquetipos.png", "Cinco arquetipos Humanos V1 (H01..H05) de frente tras correcciones 03A.1")

	# 10_humanos_primer_plano.png (primer plano de H01, H02 y H05 mostrando rostro, cuello, pelo y pies)
	cam.position = Vector3(-0.6, 1.12, 2.55)
	cam.look_at(Vector3(-0.55, 0.96, 0.0), Vector3.UP)
	await _capturar("10_humanos_primer_plano.png", "Primer plano de Humanos V1 (proporciones, cuello, cabello, rostro y ropa)")

	for h: Node3D in hs:
		h.queue_free()
	await process_frame

	# 11_comparacion_lod.png (LOD0, LOD1, LOD2 lado a lado de H01 mirando de frente)
	for lod_i in 3:
		var hl: Node3D = HumanoEscena.instantiate()
		est.add_child(hl)
		hl.configurar({"id": 100 + lod_i, "semilla": 37127, "arquetipo": "H01", "lod": lod_i})
		hl.position = Vector3((float(lod_i) - 1.0) * 1.1, 0.0, 0.0)
		hl.establecer_movimiento(Vector3(0, 0, 0.2), Vector3(0, 0, 1))
		for _f in 25:
			hl._process(1.0 / 30.0)
		hl.establecer_movimiento(Vector3.ZERO, Vector3(0, 0, 1))
		hl.establecer_accion(&"quieto")

	cam.position = Vector3(0.0, 1.05, 3.8)
	cam.look_at(Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _capturar("11_comparacion_lod.png", "Comparación LOD0 / LOD1 / LOD2 de frente (identidad visual preservada)")

	est.queue_free()


func _cam(rural: Node, foco: Vector3, giro: float, size: float) -> void:
	rural.camara.foco = foco
	rural.camara.giro = giro
	rural.camara.size = size
	rural.camara.objetivo = size
	rural.camara.actualizar()


func _capturar(archivo: String, titulo: String) -> void:
	for _i in 6:
		await process_frame
	var img := root.get_texture().get_image()
	var ruta_abs := ProjectSettings.globalize_path("res://" + DIR_SALIDA + "/" + archivo)
	if img != null:
		img.save_png(ruta_abs)
		capturas_hechas.append({"archivo": archivo, "titulo": titulo})
		print("CAPTURA_03A1 %s %dx%d" % [archivo, img.get_width(), img.get_height()])


func _escribir_galeria_html() -> void:
	var html := "<!DOCTYPE html><html lang='es'><head><meta charset='utf-8'><title>UNSCRIPTED · Galería Sprint 03A.1</title>"
	html += "<style>body{background:#15181c;color:#e4e8ec;font-family:Segoe UI,sans-serif;margin:24px}"
	html += "h1{margin:0 0 8px}p.sub{color:#9aa4ae;margin:0 0 20px}"
	html += ".grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(460px,1fr));gap:18px}"
	html += ".card{background:#1e2329;border:1px solid #2f3740;border-radius:8px;overflow:hidden}"
	html += ".card img{width:100%;display:block}.cap{padding:10px 14px;font-size:13px;color:#cfd6dd}</style></head><body>"
	html += "<h1>UNSCRIPTED — Sprint 03A.1 · Multitudes y Barrio Real</h1>"
	html += "<p class='sub'>Capturas reales del motor Godot 4.8 (Forward+ · 1280×720) — Galería offline local.</p><div class='grid'>"
	for item: Dictionary in capturas_hechas:
		html += "<div class='card'><img src='%s' alt='%s'><div class='cap'><strong>%s</strong> — %s</div></div>" % [
			item.archivo, item.titulo, item.archivo, item.titulo
		]
	html += "</div></body></html>"
	var f := FileAccess.open(ProjectSettings.globalize_path("res://" + DIR_SALIDA + "/galeria.html"), FileAccess.WRITE)
	if f != null:
		f.store_string(html)
		f.close()
