extends SceneTree
## Capturas reales en Vulkan Forward+ (1280×720) para el Sprint 02E-C.
## Genera las 16 evidencias requeridas en `res://captures/02e_arquitectura/`.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Miniaturas = preload("res://ui/02e_arquitectura/miniaturas_arq.gd")

const DIR_OUT := "res://captures/02e_arquitectura"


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
		print("CAPTURA_OK ", nombre, " ", img.get_width(), "x", img.get_height())


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Las capturas 02E-C requieren Vulkan Forward+ (sin --headless).")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR_OUT))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)

	var packed_lab: PackedScene = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn")
	var lab := packed_lab.instantiate()
	root.add_child(lab)
	await _esperar(6)

	var ctrl = lab.controlador
	var panel = lab.panel

	# 1. Parcela inicial con UI
	lab.enfocar(Vector3(0, 0.5, 0), 26.0, -0.58, -0.68)
	panel.visible = true
	await _guardar("01_parcela_inicial.png")

	# 2. Trazado de paredes
	ctrl.agregar_rectangulo_paredes(Vector2(-5, -4), Vector2(5, 4), 0)
	ctrl.agregar_pared(Vector2(0, -4), Vector2(0, 4), 0)
	ctrl.agregar_pared(Vector2(0, 0), Vector2(5, 0), 0)
	lab.enfocar(Vector3(0, 1.0, 0), 21.0, -0.62, -0.62)
	await _guardar("02_trazado_paredes.png")

	# 3. Habitaciones y materiales (muros recortados)
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	for h: Dictionary in pl0["habitaciones"]:
		var c: Vector2 = h["centroide"]
		if c.x < 0.0:
			ctrl.configurar_habitacion(str(h["id"]), "living", "Living", "madera")
		elif c.y > 0.0:
			ctrl.configurar_habitacion(str(h["id"]), "cocina", "Cocina", "ceramica")
		else:
			ctrl.configurar_habitacion(str(h["id"]), "dormitorio", "Dormitorio", "piso_flotante")
	ctrl.fijar_modo_paredes("recortadas")
	lab.enfocar(Vector3(0, 0.5, 0), 17.5, -0.30, -0.92)
	panel.visible = false
	await _guardar("03_habitaciones_materiales.png")

	# 4. Puertas y ventanas en vista cercana
	ctrl.fijar_modo_paredes("completas")
	Demos.construir_casa_02_familiar(ctrl, Vector3.ZERO)
	ctrl.desactivar()
	lab.enfocar(Vector3(-0.5, 1.6, 4.5), 14.5, -0.38, -0.26)
	await _guardar("04_puertas_ventanas.png")

	# 5. Segundo piso + hueco de escalera
	ctrl.activar(lab._contexto())
	ctrl.fijar_nivel_activo(1)
	ctrl.fijar_mostrar_techo(false)
	ctrl.fijar_modo_paredes("recortadas")
	lab.enfocar(Vector3(-1.0, 3.0, 0.0), 17.0, -0.42, -0.88)
	panel.visible = false
	await _guardar("05_segundo_piso_escalera.png")

	# 6. Techumbre cuatro aguas completa
	ctrl.fijar_modo_paredes("completas")
	ctrl.fijar_mostrar_techo(true)
	ctrl.desactivar()
	lab.enfocar(Vector3(0.0, 2.2, 1.0), 25.0, -0.58, -0.50)
	await _guardar("06_techumbre_cuatro_aguas.png")

	# 7. Las 5 viviendas demo (guardando también miniaturas reales PNG para planos)
	ctrl.activar(lab._contexto())
	var docs := Demos.construir_y_guardar_todas(ctrl, false)
	for d: Dictionary in docs:
		var img_m: Image = await Miniaturas.capturar_plano(lab, d, Vector2i(256, 160))
		Planos.guardar_plano(d, str(d["nombre"]), img_m)
	panel.actualizar_lista_planos(Planos.listar_planos())

	# Casa 01 Económica
	lab.configurar_pendiente(0.0)
	ctrl.cargar_documento(docs[0])
	ctrl.desactivar()
	lab.enfocar(Vector3(0.0, 1.4, 1.0), 19.5, -0.60, -0.42)
	await _guardar("08_casa_01_economica.png")

	# Casa 02 Familiar
	ctrl.cargar_documento(docs[1])
	ctrl.desactivar()
	lab.enfocar(Vector3(0.0, 2.2, 1.0), 25.5, -0.52, -0.38)
	await _guardar("09_casa_02_familiar.png")

	# Casa 03 Moderna
	ctrl.cargar_documento(docs[2])
	ctrl.desactivar()
	lab.enfocar(Vector3(0.0, 1.5, 0.5), 23.0, 0.62, -0.44)
	await _guardar("10_casa_03_moderna.png")

	# Casa 04 Cabaña rural + vista patio/exteriores
	ctrl.cargar_documento(docs[3])
	ctrl.desactivar()
	lab.enfocar(Vector3(0.5, 1.5, 2.0), 24.5, -0.55, -0.40)
	await _guardar("11_casa_04_cabana.png")
	lab.enfocar(Vector3(1.5, 0.8, 3.5), 24.0, 0.65, -0.62)
	await _guardar("07_patio_exteriores.png")

	# Casa 05 En pendiente real
	lab.configurar_pendiente(0.18)
	var d5: Dictionary = Datos.clonar_doc(docs[4])
	d5["parcela"]["cota_base"] = 1.05
	d5["parcela"]["origen_mundo"] = Vector3(0.0, 1.05, 0.0)
	ctrl.cargar_documento(d5)
	ctrl.desactivar()
	lab.enfocar(Vector3(0.0, 1.6, 2.0), 22.5, -0.78, -0.30)
	await _guardar("12_casa_05_pendiente.png")

	# 13. Vista aérea de las 5 viviendas juntas
	lab.configurar_pendiente(0.0)
	ctrl.limpiar_viviendas_finalizadas()
	var posiciones := [
		Vector3(-28, 0, -16),
		Vector3(0, 0, -16),
		Vector3(28, 0, -16),
		Vector3(-16, 0, 16),
		Vector3(16, 0, 16),
	]
	for i in docs.size():
		var di: Dictionary = Datos.clonar_doc(docs[i])
		di["parcela"]["origen_mundo"] = posiciones[i]
		di["parcela"]["cota_base"] = float(posiciones[i].y) + (0.65 if i == 4 else 0.0)
		di["parcela"]["origen_mundo"].y = di["parcela"]["cota_base"]
		if i == 0:
			ctrl.cargar_documento(di)
		else:
			ctrl.instanciar_vivienda_finalizada(di, true)
	ctrl.desactivar()
	lab.enfocar(Vector3(0, 1.0, 0), 68.0, -0.45, -0.72)
	await _guardar("13_cinco_viviendas_aerea.png")

	# 14. Interfaz con pestaña PLANOS y miniaturas reales
	ctrl.activar(lab._contexto())
	ctrl.categoria = "PLANOS"
	panel._poblar_opciones()
	panel._refrescar()
	panel.visible = true
	lab.enfocar(Vector3(-22, 1.0, -12), 45.0, -0.48, -0.58)
	await _guardar("14_interfaz_planos.png")

	# 15. Escenario nocturno con ventanas iluminadas
	panel.visible = false
	ctrl.desactivar()
	lab.fijar_noche(true)
	lab.enfocar(Vector3(0, 2.2, -16), 24.0, -0.52, -0.34)
	await _guardar("15_noche_ventanas.png")

	lab.queue_free()
	await _esperar(4)

	# 16. Constructor inyectado dentro de Barrio02B real (sobre solar vacante real)
	var packed_m: PackedScene = load("res://scenes/02e_arquitectura/ConstructorEnMundo.tscn")
	var mundo_inst := packed_m.instantiate()
	root.add_child(mundo_inst)
	await _esperar(10)
	if mundo_inst.barrio_escena.menu and mundo_inst.barrio_escena.menu.aviso:
		mundo_inst.barrio_escena.menu.aviso.hide()
	var pos_barrio := Vector3(72.0, mundo_inst.barrio_escena.mapa.altura(72.0, 92.0), 92.0)
	mundo_inst.call("abrir_constructor", pos_barrio)
	var mc = mundo_inst.get("controlador")
	var solares: Array[Dictionary] = mc.adaptador.listar_parcelas_mundo()
	var elegido: Dictionary = {}
	for sol: Dictionary in solares:
		var sid := int(sol.get("id", -1))
		var ocupado := false
		for o: Dictionary in mundo_inst.barrio_escena.editor.ciudad.objetos.values():
			if o.get("clase", "") == "obra" and int(o.get("solar", -2)) == sid:
				ocupado = true
				break
		if not ocupado:
			elegido = sol
			break
	if not elegido.is_empty():
		var ori_s: Vector3 = elegido["origen_mundo"]
		var giro_s := float(elegido["giro"])
		var casa_m := Demos.construir_casa_02_familiar(mc, ori_s)
		casa_m["parcela"]["giro"] = giro_s
		casa_m["parcela"]["parcela_mundo_id"] = int(elegido["id"])
		mc.cargar_documento(casa_m)
		pos_barrio = ori_s
		print("SOLAR_ELEGIDO id=", elegido["id"], " pos=", ori_s, " giro=", giro_s)
	else:
		var casa_m2 := Demos.construir_casa_02_familiar(mc, pos_barrio)
		mc.cargar_documento(casa_m2)
	mc.fijar_nivel_activo(1)
	mc.fijar_mostrar_techo(true)
	mundo_inst.barrio_escena.camara.foco = pos_barrio
	mundo_inst.barrio_escena.camara.size = 44.0
	mundo_inst.barrio_escena.camara.objetivo = 44.0
	mundo_inst.barrio_escena.camara.giro = -24.0
	mundo_inst.barrio_escena.camara.angulo = 42.0
	mundo_inst.barrio_escena.camara.actualizar()
	await _guardar("16_barrio_real_integrado.png")

	mundo_inst.queue_free()
	print("CAPTURAS_02E_C_OK")
	quit(0)
