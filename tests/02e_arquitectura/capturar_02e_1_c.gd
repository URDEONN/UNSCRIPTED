extends SceneTree
## Capturas reales en Vulkan Forward+ para Sprint 02E.1-C (Builder V2).
## Genera evidencia gráfica en `res://captures/02e_1_arquitectura/` usando perfil
## aislado `user://02e_arquitectura_tests/` (nunca modifica los planos del usuario).

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")

const DIR_OUT := "res://captures/02e_1_arquitectura"


func _initialize() -> void:
	_ejecutar.call_deferred()


func _esperar(n := 6) -> void:
	for _i in n:
		await RenderingServer.frame_post_draw


func _guardar(nombre: String) -> void:
	await _esperar(8)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(DIR_OUT.path_join(nombre))
	var err := img.save_png(ruta)
	if err != OK:
		push_error("Error guardando captura " + ruta)
	else:
		print("CAPTURA_V2_OK ", nombre, " ", img.get_width(), "x", img.get_height())


func _construir_irregular_u(ctrl) -> void:
	ctrl.nueva_parcela_rect(Vector3.ZERO, 26.0, 26.0, 0.0, "Planta Irregular U+Ext")
	var poli_u := PackedVector2Array([
		Vector2(-7, 5), Vector2(-3, 5), Vector2(-3, 0), Vector2(3, 0),
		Vector2(3, 5), Vector2(7, 5), Vector2(7, -5), Vector2(-7, -5),
	])
	ctrl.agregar_poligono_paredes(poli_u, 0, true)
	ctrl.agregar_pared(Vector2(-7, 5), Vector2(-7, 8), 0)
	ctrl.agregar_pared(Vector2(-7, 8), Vector2(-3, 8), 0)
	ctrl.agregar_pared(Vector2(-3, 8), Vector2(-3, 5), 0)
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	for h: Dictionary in pl0["habitaciones"]:
		var c: Vector2 = h["centroide"]
		if c.y > 5.0:
			ctrl.configurar_habitacion(str(h["id"]), "dormitorio", "Extensión", "ceramica")
		else:
			ctrl.configurar_habitacion(str(h["id"]), "living", "Living U", "madera")


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Las capturas 02E.1-C requieren Vulkan Forward+ (sin --headless).")
		quit(2)
		return
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR_OUT))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)

	var packed_lab: PackedScene = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn")
	var lab := packed_lab.instantiate()
	root.add_child(lab)
	await _esperar(6)

	var ctrl = lab.controlador
	var panel = lab.panel

	# 01. Regresión suelo irregular U + extensión frontal (0 triángulos exteriores)
	_construir_irregular_u(ctrl)
	ctrl.fijar_modo_paredes("recortadas")
	ctrl.fijar_mostrar_techo(false)
	ctrl.fijar_debug_geometria(false)
	panel.visible = false
	lab.enfocar(Vector3(0.0, 0.5, 1.5), 21.0, -0.35, -1.02)
	await _guardar("01_suelo_irregular_u_ext.png")

	# 02. Capa técnica de depuración geométrica (contornos + triangulación)
	ctrl.fijar_debug_geometria(true)
	lab.enfocar(Vector3(0.0, 0.5, 1.5), 21.0, 0.0, -1.28)
	await _guardar("02_debug_triangulacion.png")
	ctrl.fijar_debug_geometria(false)

	# 03. Suelos tras 50 pintados + zona pintada recortada (0 superposición)
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	var h_main := ""
	for h: Dictionary in pl0["habitaciones"]:
		if Vector2(h["centroide"]).y <= 5.0:
			h_main = str(h["id"])
			break
	if h_main != "":
		var mats := ["madera", "ceramica", "baldosas", "piso_flotante", "hormigon"]
		for i in 50:
			ctrl.pintar_suelo_habitacion(h_main, mats[i % mats.size()])
	ctrl.pintar_suelo_area(PackedVector2Array([
		Vector2(-2.5, -4.5), Vector2(2.5, -4.5), Vector2(2.5, -1.0), Vector2(-2.5, -1.0),
	]), "ceramica")
	ctrl.categoria = "SUELOS"
	panel._poblar_opciones()
	panel._refrescar()
	panel.visible = true
	lab.enfocar(Vector3(0.0, 0.4, 0.8), 22.0, -0.20, -1.06)
	await _guardar("03_suelos_50_pintados.png")

	# 04. Habitaciones contiguas compartiendo pared + handles de edición
	ctrl.nueva_parcela_rect(Vector3.ZERO, 22.0, 22.0, 0.0, "Habitaciones V2")
	ctrl.crear_habitacion_rect(Vector2(-5.5, -3.5), Vector2(0.0, 3.0), "living", "madera", 0)
	ctrl.crear_habitacion_rect(Vector2(0.0, -3.5), Vector2(5.5, 3.0), "cocina", "ceramica", 0)
	ctrl.crear_habitacion_rect(Vector2(0.0, 3.0), Vector2(5.5, 6.0), "dormitorio", "piso_flotante", 0)
	var h_sel := str(Datos.obtener_planta(ctrl.doc, 0)["habitaciones"][0]["id"])
	ctrl.categoria = "HABITACIONES"
	ctrl.seleccion = {"tipo": "habitacion", "id": h_sel}
	ctrl.seleccion_cambiada.emit(ctrl.seleccion)
	ctrl._actualizar_resaltado_seleccion()
	ctrl._actualizar_handles()
	panel.visible = true
	lab.enfocar(Vector3(0.0, 0.5, 1.0), 21.0, -0.32, -0.92)
	await _guardar("04_habitaciones_edicion.png")

	# 05. Pared seleccionada con handles de extremos/desplazamiento + inspector contextual
	var pid := str(Datos.obtener_planta(ctrl.doc, 0)["paredes"][0]["id"])
	ctrl.categoria = "PAREDES"
	ctrl.seleccion = {"tipo": "pared", "id": pid}
	ctrl.seleccion_cambiada.emit(ctrl.seleccion)
	ctrl._actualizar_resaltado_seleccion()
	ctrl._actualizar_handles()
	lab.enfocar(Vector3(0.0, 1.0, 1.0), 19.0, -0.45, -0.78)
	await _guardar("05_paredes_handles.png")

	# 06. Puertas (normal + diagonal + puerta abierta con marco, manillas y umbral)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 20.0, 0.0, "Puertas V2")
	ctrl.agregar_rectangulo_paredes(Vector2(-4.5, -3.0), Vector2(4.5, 3.0), 0)
	var p_diag: Dictionary = ctrl.agregar_pared(Vector2(0.0, 3.0), Vector2(4.5, -3.0), 0)
	var p_front := ""
	for p: Dictionary in Datos.obtener_planta(ctrl.doc, 0)["paredes"]:
		if absf(Vector2(p["a"]).y - 3.0) < 0.1 and absf(Vector2(p["b"]).y - 3.0) < 0.1:
			p_front = str(p["id"])
			break
	if p_front != "":
		var r_p1: Dictionary = ctrl.agregar_abertura(p_front, "puerta", "principal", 0.35)
		if bool(r_p1["ok"]):
			ctrl.alternar_puerta(str(r_p1["id"]))
			ctrl.seleccion = {"tipo": "abertura", "id": str(r_p1["id"])}
			ctrl.seleccion_cambiada.emit(ctrl.seleccion)
			ctrl._actualizar_handles()
	if bool(p_diag.get("ok", false)) and not (p_diag.get("ids", []) as Array).is_empty():
		ctrl.agregar_abertura(str((p_diag["ids"] as Array)[0]), "puerta", "interior", 0.5)
	ctrl.fijar_modo_paredes("completas")
	ctrl.categoria = "PUERTAS"
	panel.visible = true
	lab.enfocar(Vector3(-0.5, 1.3, 2.5), 11.5, -0.35, -0.34)
	await _guardar("06_puertas_abierta_diagonal.png")

	# 07. Dos pisos + hueco real de escalera
	ctrl.nueva_parcela_rect(Vector3.ZERO, 22.0, 22.0, 0.0, "Dos Pisos V2")
	ctrl.crear_habitacion_rect(Vector2(-5.0, -4.0), Vector2(5.0, 4.0), "living", "madera", 0)
	ctrl.agregar_planta(true)
	ctrl.agregar_escalera("recta", Vector2(-1.5, 0.0), 0.0, 0, 1.0, 3.0)
	ctrl.fijar_nivel_activo(1)
	ctrl.fijar_mostrar_techo(false)
	ctrl.fijar_modo_paredes("recortadas")
	ctrl.seleccion = {}
	panel.visible = false
	lab.enfocar(Vector3(-0.5, 3.2, 0.0), 18.0, -0.42, -0.88)
	await _guardar("07_dos_pisos_escalera.png")

	# 08. Techo compuesto en L dividido en 2 alas (sin cubrir el patio exterior)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 22.0, 22.0, 0.0, "Alas L")
	ctrl.crear_habitacion_rect(Vector2(-6, -4), Vector2(6, 0), "living", "madera", 0)
	ctrl.crear_habitacion_rect(Vector2(-6, 0), Vector2(-1, 5), "dormitorio", "piso_flotante", 0)
	ctrl.generar_techo_automatico("dos_aguas", "teja", Color(-1, -1, -1, -1), 24.0, 0.45, 0.0, 0)
	ctrl.fijar_modo_paredes("completas")
	ctrl.fijar_mostrar_techo(true)
	lab.enfocar(Vector3(0.0, 1.6, 0.5), 22.0, -0.58, -0.62)
	await _guardar("08_techo_compuesto_alas_L.png")

	# 09-11. UI Builder V2 en 3 resoluciones: 1280×720, 1600×900, 1920×1080
	var casa_cab := Demos.construir_casa_04_cabana(ctrl, Vector3.ZERO)
	ctrl.cargar_documento(casa_cab)
	ctrl.categoria = "PAREDES"
	panel._poblar_opciones()
	panel._refrescar()
	panel.visible = true
	for res_info: Array in [
		[Vector2i(1280, 720), "09_ui_v2_1280x720.png"],
		[Vector2i(1600, 900), "10_ui_v2_1600x900.png"],
		[Vector2i(1920, 1080), "11_ui_v2_1920x1080.png"],
	]:
		var sz: Vector2i = res_info[0]
		DisplayServer.window_set_size(sz)
		root.size = sz
		lab.enfocar(Vector3(0.5, 1.4, 1.5), 24.0, -0.52, -0.42)
		await _guardar(str(res_info[1]))

	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)

	# 12-15. Comparativa exacta de la MISMA cabaña de madera/zinc:
	#        Edición vs Realista Día vs Atardecer vs Noche
	panel.visible = false
	ctrl.desactivar()
	lab.enfocar(Vector3(0.5, 1.4, 1.5), 21.5, -0.55, -0.34)
	lab._on_vista_realista(false)
	await _guardar("12_cabana_modo_edicion.png")

	lab._on_vista_realista(true)
	lab.fijar_hora_preset("dia")
	await _guardar("13_cabana_realista_dia.png")

	lab.fijar_hora_preset("atardecer")
	await _guardar("14_cabana_realista_atardecer.png")

	lab.fijar_hora_preset("noche")
	await _guardar("15_cabana_realista_noche.png")

	lab.queue_free()
	await _esperar(4)

	# 16-18. Mundo real Barrio02B: selector de parcela, cabaña confirmada (bosque despejado) y reapertura
	var packed_m: PackedScene = load("res://scenes/02e_arquitectura/ConstructorEnMundo.tscn")
	var mundo_inst := packed_m.instantiate()
	mundo_inst._persistir_cambios = false
	root.add_child(mundo_inst)
	await _esperar(10)
	if mundo_inst.barrio_escena.menu and mundo_inst.barrio_escena.menu.aviso:
		mundo_inst.barrio_escena.menu.aviso.hide()

	var pos_lib := Vector3(70.0, mundo_inst.barrio_escena.mapa.altura(70.0, 11.0), 11.0)
	mundo_inst.call("abrir_selector_parcela")
	mundo_inst.barrio_escena.camara.foco = pos_lib
	mundo_inst.barrio_escena.camara.size = 56.0
	mundo_inst.barrio_escena.camara.objetivo = 56.0
	mundo_inst.barrio_escena.camara.giro = -24.0
	mundo_inst.barrio_escena.camara.angulo = 46.0
	mundo_inst.barrio_escena.camara.actualizar()
	await _guardar("16_mundo_selector_parcelas.png")

	mundo_inst.call("abrir_constructor", pos_lib)
	var mc = mundo_inst.get("controlador")
	var cab_m := Demos.construir_casa_04_cabana(mc, pos_lib)
	mc.cargar_documento(cab_m)
	var id_cab := str(mc.doc["id"])
	mc.confirmar_vivienda(false)
	mundo_inst.call("cerrar_constructor")
	mundo_inst.barrio_escena.camara.foco = pos_lib
	mundo_inst.barrio_escena.camara.size = 34.0
	mundo_inst.barrio_escena.camara.objetivo = 34.0
	mundo_inst.barrio_escena.camara.giro = -34.0
	mundo_inst.barrio_escena.camara.angulo = 36.0
	mundo_inst.barrio_escena.camara.actualizar()
	await _guardar("17_mundo_cabana_confirmada.png")

	mundo_inst.call("editar_vivienda_existente", id_cab)
	mundo_inst.barrio_escena.camara.size = 42.0
	mundo_inst.barrio_escena.camara.objetivo = 42.0
	mundo_inst.barrio_escena.camara.actualizar()
	await _guardar("18_mundo_reapertura_edicion.png")

	mundo_inst.queue_free()
	print("CAPTURAS_02E_1_C_OK")
	quit(0)
