extends SceneTree
## Captura 4 vistas reales Vulkan Forward+ (NO headless) de las nuevas mejoras:
## 01: Vivienda de 2 pisos (entrepiso al ras sin huecos + garaje lateral con techo independiente + techo teja con relieve) y jardín completo (quincho, piscina, árboles, banca, farol, macetas, buzón).
## 02: Galería de los nuevos tipos de techumbre (mansarda, mariposa en V, frontón clásico con molduras y zinc emballetado).
## 03: Catálogo UI con miniaturas 3D isométricas de las nuevas decoraciones exteriores.
## 04: Juego normal (`rural.tscn`) con vehículo detenido frente a una vivienda personalizada de 2 pisos en ladera con cimiento y jardín.

const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")

const DIR_CAP := "res://captures/02e_2_arquitectura"


func _initialize() -> void:
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	_capturar.call_deferred()


func _guardar(nombre: String) -> void:
	for _i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR_CAP))
	img.save_png(DIR_CAP + "/" + nombre)
	print("CAPTURA_OK ", nombre, " ", img.get_size())


func _capturar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("No ejecutar capturas gráficas en headless")
		quit(1)
		return
	root.size = Vector2i(1440, 810)

	# Escena 1-3 en LaboratorioArquitectura
	var lab: Node = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	for _i in 4:
		await process_frame

	var ctrl: Node = lab.controlador
	var panel: Node = lab.panel
	ctrl.aplicar_paleta("suburbana")
	ctrl.nueva_parcela_rect(Vector3.ZERO, 26.0, 24.0, 0.0, "Casa 2 Pisos y Jardín")
	ctrl.preparar_terreno_vivienda("aplanar")
	# Piso 1: cuerpo principal + garaje lateral
	ctrl.crear_habitacion_rect(Vector2(-6.5, -3.5), Vector2(1.5, 3.5), "living", "madera", 0)
	ctrl.crear_habitacion_rect(Vector2(1.5, -3.5), Vector2(5.5, 1.5), "garaje", "hormigon", 0)
	# Puerta y ventanas P1
	for m0: Dictionary in Datos.obtener_planta(ctrl.doc, 0).get("paredes", []):
		var mid0 := ((m0["a"] as Vector2) + (m0["b"] as Vector2)) * 0.5
		if absf(mid0.y - 3.5) < 0.2 and mid0.x < 1.5:
			ctrl.agregar_abertura(str(m0["id"]), "puerta", "principal", 0.35)
			ctrl.agregar_abertura(str(m0["id"]), "ventana", "grande", 0.72)
		elif absf(mid0.y - 1.5) < 0.2 and mid0.x > 1.5:
			ctrl.agregar_abertura(str(m0["id"]), "puerta", "garaje", 0.5)
	# Piso 2 alineado exactamente sobre el cuerpo principal
	ctrl.agregar_planta(false)
	ctrl.crear_habitacion_rect(Vector2(-6.5, -3.5), Vector2(1.5, 3.5), "dormitorio", "piso_flotante", 1)
	for m1: Dictionary in Datos.obtener_planta(ctrl.doc, 1).get("paredes", []):
		var mid1 := ((m1["a"] as Vector2) + (m1["b"] as Vector2)) * 0.5
		if absf(mid1.y - 3.5) < 0.2:
			ctrl.agregar_abertura(str(m1["id"]), "ventana", "mediana", 0.30)
			ctrl.agregar_abertura(str(m1["id"]), "ventana", "mediana", 0.72)
	# Techo automático: frontón con teja en 2° piso + alerón independiente sobre el garaje en 1° piso
	ctrl.generar_techo_automatico("fronton", "teja")

	# Jardín chileno completo
	ctrl.agregar_elemento_exterior("piscina", Vector2(-3.2, 7.6), 0.0)
	ctrl.agregar_elemento_exterior("quincho", Vector2(7.6, 6.4), 0.0)
	ctrl.agregar_elemento_exterior("arbol_nativo", Vector2(-9.6, 5.8), 0.3)
	ctrl.agregar_elemento_exterior("arbol_frutal", Vector2(-9.2, -5.0), 0.8)
	ctrl.agregar_elemento_exterior("banca", Vector2(2.4, 6.2), -0.35)
	ctrl.agregar_elemento_exterior("farol_jardin", Vector2(0.4, 5.2), 0.0)
	ctrl.agregar_elemento_exterior("maceta", Vector2(-3.8, 4.3), 0.0)
	ctrl.agregar_elemento_exterior("arbusto", Vector2(5.2, 2.8), 0.0)
	ctrl.agregar_elemento_exterior("buzon", Vector2(-0.8, 10.6), 0.0)
	ctrl.agregar_elemento_exterior("tendedero", Vector2(7.8, -5.5), PI * 0.5)

	ctrl.fijar_vista_realista(true)
	panel.visible = false
	lab.enfocar(Vector3(-0.2, 2.2, 2.4), 24.5, -0.52, 0.48)
	await _guardar("13_casa_2pisos_entrepiso_jardin_completo.png")

	# Escena 2: Comparativa de mansarda, mariposa y zinc emballetado
	ctrl.limpiar_viviendas_finalizadas()
	ctrl.nueva_parcela_rect(Vector3(-9.5, 0.0, 0.0), 10.0, 12.0, 0.0, "Mansarda")
	ctrl.crear_habitacion_rect(Vector2(-3.5, -3.0), Vector2(3.5, 3.0), "living", "madera", 0)
	ctrl.generar_techo_automatico("mansarda", "teja")
	ctrl.confirmar_vivienda(false)

	ctrl.nueva_parcela_rect(Vector3(0.0, 0.0, 0.0), 10.0, 12.0, 0.0, "Mariposa")
	ctrl.crear_habitacion_rect(Vector2(-3.5, -3.0), Vector2(3.5, 3.0), "living", "hormigon", 0)
	ctrl.aplicar_paleta("moderna")
	ctrl.generar_techo_automatico("mariposa", "zinc")
	ctrl.confirmar_vivienda(false)

	ctrl.nueva_parcela_rect(Vector3(9.5, 0.0, 0.0), 10.0, 12.0, 0.0, "CuatroAguasZinc")
	ctrl.crear_habitacion_rect(Vector2(-3.5, -3.0), Vector2(3.5, 3.0), "living", "madera", 0)
	ctrl.aplicar_paleta("cabana_rural")
	ctrl.generar_techo_automatico("cuatro_aguas", "zinc")
	ctrl._raiz_vivienda.visible = true
	ctrl.fijar_vista_realista(true)
	panel.visible = false
	lab.enfocar(Vector3(0.0, 1.8, 0.0), 25.0, -0.54, 0.22)
	await _guardar("14_techos_mansarda_mariposa_zinc_relieve.png")

	# Escena 3: Catálogo UI con miniaturas 3D de las nuevas decoraciones exteriores
	ctrl.fijar_vista_realista(false)
	panel.visible = true
	ctrl.categoria = "EXTERIOR"
	ctrl.subherramienta = "elemento"
	panel._poblar_opciones()
	panel._refrescar()
	for _w in 28:
		await process_frame
	await _guardar("15_ui_miniaturas_decoraciones_exterior.png")

	lab.queue_free()
	for _i in 3:
		await process_frame

	# Escena 4: Juego normal (rural.tscn) conduciendo hasta chocar con casa creada de 2 pisos
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	current_scene = juego
	juego.set_process(false)
	for _i in 4:
		await process_frame
	if juego.menu and juego.menu.aviso:
		juego.menu.aviso.hide()
	var coche: MeshInstance3D = juego.flota.coches[0]
	var t: Transform3D = coche.transform
	var fwd3 := -t.basis.z
	var fwd := Vector2(fwd3.x, fwd3.z).normalized()
	var p_casa := Vector2(t.origin.x, t.origin.z) + fwd * 15.5
	var giro := -atan2(fwd.x, fwd.y)
	var ia: Node = juego.editor.integrador_arq
	ia.controlador.activar(ia._contexto_mundo())
	ia.controlador.nueva_parcela_rect(Vector3(p_casa.x, 0.0, p_casa.y), 20.0, 20.0, giro, "Casa en Ruta")
	ia.controlador.fijar_cota_base(float(ia.controlador.doc["parcela"]["cota_base"]) + 1.1, 1.1)
	ia.controlador.crear_habitacion_rect(Vector2(-5.5, -3.5), Vector2(5.5, 3.5), "living", "madera", 0)
	ia.controlador.agregar_planta_perimetro()
	ia.controlador.generar_techo_automatico("fronton", "teja")
	ia.controlador.agregar_elemento_exterior("quincho", Vector2(7.4, 0.0), 0.0)
	ia.controlador.agregar_elemento_exterior("arbol_nativo", Vector2(-7.5, -2.5), 0.0)
	ia.modo_actual = ia.Modo.CONSTRUYENDO
	ia.confirmar_y_salir()

	juego.seleccionado = 0
	juego._conducir()
	var ew := InputEventKey.new()
	ew.keycode = KEY_W
	ew.physical_keycode = KEY_W
	ew.pressed = true
	Input.parse_input_event(ew)
	Input.flush_buffered_events()
	for _f in 180:
		juego._process(1.0 / 60.0)
	var ew_up := InputEventKey.new()
	ew_up.keycode = KEY_W
	ew_up.physical_keycode = KEY_W
	ew_up.pressed = false
	Input.parse_input_event(ew_up)
	Input.flush_buffered_events()
	await _guardar("16_juego_normal_colision_vehiculo_casa_2pisos.png")

	juego.queue_free()
	await process_frame
	quit(0)
