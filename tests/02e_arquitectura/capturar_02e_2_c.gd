extends SceneTree
## Capturas reales en Vulkan Forward+ para Sprint 02E.2-C (Builder V3).
## Genera evidencia visual en `res://captures/02e_2_arquitectura/` usando perfil
## aislado `user://02e_arquitectura_tests/`.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const RegUrbano = preload("res://world/urbanismo/arquitectura_editor/registro_urbano_arq.gd")

const DIR_OUT := "res://captures/02e_2_arquitectura"


func _initialize() -> void:
	_ejecutar.call_deferred()


func _esperar(n := 8) -> void:
	for _i in n:
		await RenderingServer.frame_post_draw


func _guardar(nombre: String) -> void:
	await _esperar(10)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(DIR_OUT.path_join(nombre))
	var err := img.save_png(ruta)
	if err != OK:
		push_error("Error guardando captura " + ruta)
	else:
		print("CAPTURA_V3_OK ", nombre, " ", img.get_width(), "x", img.get_height())


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Las capturas 02E.2-C requieren Vulkan Forward+ (sin --headless).")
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

	# 01. Pendiente 25% ANTES de nivelar (preview corte/relleno no destructiva)
	lab.configurar_pendiente(0.25)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 18.0, 20.0, 0.0, "Casa Pendiente 25%")
	ctrl.crear_habitacion_rect(Vector2(-4.5, -3.5), Vector2(4.5, 3.5), "living", "madera", 0)
	ctrl.previsualizar_nivelacion("radier")
	panel.visible = false
	lab.enfocar(Vector3(0.0, 0.8, 0.0), 22.0, -0.78, -0.34)
	await _guardar("01_pendiente_25_preview_corte_relleno.png")

	# 02. DESPUÉS de aplicar radier de hormigón con faldón de contención
	ctrl.preparar_terreno_vivienda("radier")
	ctrl.generar_techo_automatico("dos_aguas", "zinc")
	lab.enfocar(Vector3(0.0, 0.8, 0.0), 22.0, -0.78, -0.32)
	await _guardar("02_pendiente_25_radier_contencion.png")

	# 03. Aplanar tierra natural en pendiente 25%
	lab.configurar_pendiente(0.25)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 18.0, 20.0, 0.0, "Tierra Nivelada")
	ctrl.crear_habitacion_rect(Vector2(-4.5, -3.5), Vector2(4.5, 3.5), "living", "ceramica", 0)
	ctrl.preparar_terreno_vivienda("aplanar")
	ctrl.generar_techo_automatico("cuatro_aguas", "teja")
	lab.enfocar(Vector3(0.0, 0.8, 0.0), 23.0, -0.68, -0.36)
	await _guardar("03_pendiente_25_tierra_nivelada.png")

	# 04. Vista superior ortográfica + guías amarillas de techo visibles SOBRE muros
	lab.configurar_pendiente(0.0)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 24.0, 24.0, 0.0, "Techo V3 L")
	ctrl.crear_habitacion_rect(Vector2(-6, -4), Vector2(6, 0), "living", "madera", 0)
	ctrl.crear_habitacion_rect(Vector2(-6, 0), Vector2(-1, 5), "dormitorio", "piso_flotante", 0)
	ctrl.categoria = "TECHOS"
	ctrl.subherramienta = "manual"
	ctrl._poligono_temp = PackedVector2Array([Vector2(-6, -4), Vector2(6, -4), Vector2(6, 0), Vector2(-1, 0), Vector2(-1, 5)])
	ctrl._hover_local = Vector2(-6, 5)
	ctrl._actualizar_preview()
	lab.fijar_camara_superior(true)
	panel.visible = true
	panel._poblar_opciones()
	panel._refrescar()
	await _esperar(14) # Dar tiempo a las miniaturas 3D lazy
	await _guardar("04_vista_superior_guias_techo_amarillas.png")

	# 05. Techo construido semitransparente + handles + inspector numérico Roof V3
	lab.fijar_camara_superior(false)
	var rt: Dictionary = ctrl.generar_techo_automatico("dos_aguas", "teja")
	ctrl.fijar_modo_techo("semitransparente")
	ctrl.seleccion = {"tipo": "techo", "id": str(rt["id"])}
	ctrl.seleccion_cambiada.emit(ctrl.seleccion)
	ctrl._actualizar_handles()
	lab.enfocar(Vector3(0.0, 2.2, 0.5), 21.0, -0.55, -0.58)
	await _esperar(12)
	await _guardar("05_techo_semitransparente_edicion.png")

	# 06. Catálogo de miniaturas 3D: PUERTAS (grilla 2 columnas + borde amarillo)
	ctrl.fijar_modo_techo("visible")
	ctrl.seleccion = {}
	ctrl.categoria = "PUERTAS"
	panel._poblar_opciones()
	panel._refrescar()
	await _esperar(16)
	await _guardar("06_catalogo_miniaturas_puertas.png")

	# 07. Catálogo de miniaturas 3D: EXTERIOR
	ctrl.categoria = "EXTERIOR"
	panel._poblar_opciones()
	panel._refrescar()
	await _esperar(18)
	await _guardar("07_catalogo_miniaturas_exterior.png")

	# 08. Catálogo de miniaturas 3D: TERRENO / CIMIENTOS
	ctrl.categoria = "CIMIENTOS"
	panel._poblar_opciones()
	panel._refrescar()
	await _esperar(14)
	await _guardar("08_catalogo_miniaturas_terreno.png")

	lab.queue_free()
	await _esperar(4)

	# 09. Mundo real Barrio02B: CONSTRUIR -> CASAS con tarjetas "Casa propia" y "Mis planos"
	var packed_b: PackedScene = load("res://scenes/main/Barrio02B.tscn")
	var barrio := packed_b.instantiate()
	root.add_child(barrio)
	await _esperar(10)
	if barrio.menu and barrio.menu.aviso:
		barrio.menu.aviso.hide()
	barrio.editor.abrir()
	barrio.editor.elegir(3) # CASAS
	var pos_b := Vector3(70.0, barrio.mapa.altura(70.0, 11.0), 11.0)
	barrio.camara.foco = pos_b
	barrio.camara.size = 46.0
	barrio.camara.objetivo = 46.0
	barrio.camara.giro = -24.0
	barrio.camara.angulo = 44.0
	barrio.camara.actualizar()
	await _guardar("09_construir_casas_casa_propia_planos.png")

	# 10. Selector de parcela y modal de preparación de terreno en Barrio02B
	var ia = barrio.editor.integrador_arq
	ia.abrir_casa_personalizada()
	ia._pos_libre_elegida = pos_b
	ia._abrir_preparacion_terreno()
	await _guardar("10_mundo_preparar_terreno_modal.png")

	# 11. Cabaña confirmada sobre radier en Barrio02B (con colisiones reales registradas)
	ia._panel_prep.visible = false
	ia._nodo_preview_terra.visible = false
	ia.controlador.activar(ia._contexto_mundo())
	var d_cab := Demos.construir_casa_04_cabana(ia.controlador, pos_b)
	ia.controlador.cargar_documento(d_cab)
	ia.controlador.preparar_terreno_vivienda("radier")
	ia.confirmar_y_salir()
	barrio.camara.foco = pos_b
	barrio.camara.size = 34.0
	barrio.camara.objetivo = 34.0
	barrio.camara.giro = -34.0
	barrio.camara.angulo = 36.0
	barrio.camara.actualizar()
	await _guardar("11_mundo_cabana_radier_confirmada.png")

	# 12. Herramienta de terraformación en CONSTRUIR -> SUELO
	barrio.editor.abrir()
	barrio.editor.elegir(10) # SUELO
	await _guardar("12_construir_suelo_terraformar.png")

	barrio.queue_free()
	print("CAPTURAS_02E_2_C_OK")
	quit(0)
