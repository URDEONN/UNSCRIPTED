extends SceneTree
## Generador de capturas gráficas reales del motor Godot (Sprint 03A.2)
## con Humanos V1.1 de Codex en el Barrio Real (50 y 100 habitantes, cruces,
## expansión urbana, panel diagnóstico y primeros planos) + galería HTML offline.

const BarrioEscena := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")
const DIR_SALIDA := "res://captures/03a2_multitudes"


func _initialize() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var dir_abs := ProjectSettings.globalize_path(DIR_SALIDA)
	DirAccess.make_dir_recursive_absolute(dir_abs)

	var inst: Node = BarrioEscena.instantiate()
	root.add_child(inst)
	for _i in 10:
		await process_frame

	var rural: Node = inst.rural
	var integ: Node = inst.integrador
	var panel: Node = inst.panel
	var cam: Variant = rural.camara

	var lista: Array[Dictionary] = []

	# 1. Barrio Real con 50 Humanos V1.1 sin diagnóstico
	integ.gestor.establecer_poblacion(50, true)
	for _f in 35:
		await process_frame
	cam.foco = Vector3(4.0, 0.0, 12.0)
	cam.size = 44.0
	cam.objetivo = 44.0
	cam.actualizar()
	await _capturar(dir_abs, "01_barrio_50_humanos_v11.png", "Barrio Real con 50 Humanos V1.1 de Codex (sin diagnóstico)", lista)

	# 2. Primer plano de Humanos V1.1 caminando por vereda real
	if not integ.gestor.ciudadanos.is_empty():
		var c0: Dictionary = integ.gestor.ciudadanos[0]
		cam.foco = c0.posicion
		cam.size = 11.5
		cam.objetivo = 11.5
		cam.actualizar()
	await _capturar(dir_abs, "02_humanos_v11_vereda_primer_plano.png", "Primer plano Humanos V1.1 en vereda real (Codex)", lista)

	# 3. Cruce vehicular con overlays de huellas y zonas de conflicto
	cam.foco = Vector3(2.0, 0.0, 52.0)
	cam.size = 28.0
	cam.objetivo = 28.0
	cam.actualizar()
	integ.mostrar_huellas_vehiculos = true
	integ.mostrar_zonas_conflicto = true
	await _capturar(dir_abs, "03_cruces_huellas_arbitraje.png", "Arbitraje de cruces: huellas vehiculares OBB y zonas de conflicto", lista)
	integ.mostrar_huellas_vehiculos = false
	integ.mostrar_zonas_conflicto = false

	# 4. Barrio Real con 100 Humanos V1.1 (multitud sin atascos en curva/veredas)
	integ.gestor.establecer_poblacion(100, true)
	for _f in 40:
		await process_frame
	cam.foco = Vector3(12.0, 0.0, 48.0)
	cam.size = 40.0
	cam.objetivo = 40.0
	cam.actualizar()
	await _capturar(dir_abs, "04_barrio_100_humanos_v11.png", "Barrio Real con 100 Humanos V1.1 circulando con evitación local", lista)

	# 5. Panel de diagnóstico avanzado 03A.2 desplegado + radios personales
	panel.alternar_panel(true)
	integ.mostrar_radios_personales = true
	await _capturar(dir_abs, "05_panel_diagnostico_03a2.png", "Panel técnico 03A.2 y radios personales de separación", lista)
	integ.mostrar_radios_personales = false
	panel.alternar_panel(false)

	# 6. Expansión dinámica de calle (>100m) + calle perpendicular con red peatonal activa
	var ciudad: Variant = rural.editor.ciudad
	var ve: Dictionary = ciudad.trazar(Vector2(4.0, 118.0), Vector2(4.0, 232.0), "Calle")
	if str(ve.get("error", "")) == "":
		ciudad.confirmar(ve)
	var vp: Dictionary = ciudad.trazar(Vector2(4.0, 175.0), Vector2(72.0, 175.0), "Calle")
	if str(vp.get("error", "")) == "":
		ciudad.confirmar(vp)
	if "obras" in rural.editor and rural.editor.obras != null:
		rural.editor.obras.refrescar()
	integ.reconstruir_completo()
	integ.establecer_diagnostico_visible(true)
	for _f in 25:
		await process_frame
	cam.foco = Vector3(16.0, 0.0, 168.0)
	cam.size = 72.0
	cam.objetivo = 72.0
	cam.actualizar()
	await _capturar(dir_abs, "06_expansion_urbana_dinamica.png", "Expansión dinámica de calles (>100m) con nueva red peatonal conectada", lista)
	integ.establecer_diagnostico_visible(false)

	_escribir_galeria_html(dir_abs, lista)
	inst.queue_free()
	await process_frame
	print("CAPTURAS_03A2_OK total=%d dir=%s" % [lista.size(), dir_abs])
	quit(0)


func _capturar(dir_abs: String, archivo: String, titulo: String, lista: Array[Dictionary]) -> void:
	for _i in 4:
		await process_frame
	var img := root.get_texture().get_image()
	var ruta := dir_abs.path_join(archivo)
	img.save_png(ruta)
	lista.append({"archivo": archivo, "titulo": titulo})
	print("CAPTURA_03A2 %s (%dx%d)" % [archivo, img.get_width(), img.get_height()])


func _escribir_galeria_html(dir_abs: String, lista: Array[Dictionary]) -> void:
	var html := "<!DOCTYPE html><html lang='es'><head><meta charset='utf-8'><title>UNSCRIPTED · Sprint 03A.2 Capturas Reales</title>"
	html += "<style>body{background:#121519;color:#e6ecf2;font-family:Segoe UI,sans-serif;margin:24px}"
	html += ".grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(460px,1fr));gap:18px}"
	html += ".card{background:#1b2026;border:1px solid #2e3640;border-radius:8px;overflow:hidden}"
	html += ".card img{width:100%;display:block}.card p{padding:10px 12px;margin:0;font-size:14px}</style></head><body>"
	html += "<h1>UNSCRIPTED — Sprint 03A.2 (Humanos V1.1 Codex + Multitudes + Cruces + Expansión)</h1><div class='grid'>"
	for it: Dictionary in lista:
		html += "<div class='card'><img src='%s' alt='%s'><p><b>%s</b> — %s</p></div>" % [it.archivo, it.titulo, it.archivo, it.titulo]
	html += "</div></body></html>"
	var f := FileAccess.open(dir_abs.path_join("galeria.html"), FileAccess.WRITE)
	if f != null:
		f.store_string(html)
		f.close()
