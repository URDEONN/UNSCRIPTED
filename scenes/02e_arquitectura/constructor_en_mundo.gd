extends Node
## Inyector en tiempo de ejecución del constructor arquitectónico Builder V2 (02E.1-C)
## sobre la escena real `res://scenes/main/Barrio02B.tscn`.
##
## NO modifica `rural.gd`, `bosque.gd`, `project.godot`, la barra principal ni archivos compartidos.
## Resuelve el enrutamiento de eventos mediante un nodo hijo posterior a `barrio_escena`
## para capturar clics/teclas de construcción ANTES de `rural.gd` y DESPUÉS de la UI.

const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const PanelArq = preload("res://ui/02e_arquitectura/panel_arquitectura.gd")
const Estilo = preload("res://ui/estilo_comarca.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Miniaturas = preload("res://ui/02e_arquitectura/miniaturas_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")

enum ModoMundo { CERRADO, SELECTOR_PARCELA, CONSTRUYENDO, COLOCANDO_PLANO }

var modo_actual: int = ModoMundo.CERRADO
var barrio_escena: Node = null
var controlador := Controlador.new()
var panel := PanelArq.new()

var _btn_abrir := Button.new()
var _capa_ui := CanvasLayer.new()
var _panel_selector := PanelContainer.new()
var _lbl_selector := Label.new()
var _btn_construir_aqui := Button.new()
var _btn_colocar_plano := Button.new()
var _btn_editar_existente := Button.new()
var _btn_cancelar_sel := Button.new()
var _panel_plano := PanelContainer.new()
var _lbl_plano := Label.new()
var _enrutador: Node = null
var _nodos_solares := MeshInstance3D.new()
var _mat_solares := StandardMaterial3D.new()
var _solar_elegido: Dictionary = {}
var _viv_elegida: Dictionary = {}
var _plano_en_colocacion: Dictionary = {}
var _arrastrando_cam := false
var _persistir_cambios := true


class EnrutadorEntrada extends Node:
	var propietario: Node = null
	func _unhandled_input(event: InputEvent) -> void:
		if propietario != null and propietario.call("procesar_entrada_mundo", event):
			get_viewport().set_input_as_handled()


func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main/Barrio02B.tscn")
	barrio_escena = packed.instantiate()
	add_child(barrio_escena)
	_montar_lanzador.call_deferred()


func _montar_lanzador() -> void:
	await get_tree().process_frame
	if not is_instance_valid(barrio_escena):
		return
	var vp: SubViewport = barrio_escena.mundo
	vp.add_child(controlador)
	_mat_solares.albedo_color = Color(1.0, 0.74, 0.22, 0.42)
	_mat_solares.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_solares.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_solares.cull_mode = BaseMaterial3D.CULL_DISABLED
	_nodos_solares.material_override = _mat_solares
	_nodos_solares.visible = false
	vp.add_child(_nodos_solares)

	# Configurar adaptador con entrada gestionada por EnrutadorEntrada.
	controlador.adaptador.configurar(_contexto_mundo())
	if _persistir_cambios:
		controlador.cargar_viviendas_mundo_guardadas()

	panel.mostrar_area_trabajo_virtual = false
	add_child(panel)
	panel.montar(controlador)
	panel.visible = false
	panel.visibility_changed.connect(func() -> void: _btn_abrir.visible = not panel.visible and modo_actual == ModoMundo.CERRADO)
	panel.solicitud_cerrar.connect(cerrar_constructor)
	panel.solicitud_confirmar.connect(confirmar_y_salir)
	panel.solicitud_guardar_plano.connect(func(nombre: String) -> void:
		var img: Image = await Miniaturas.capturar_plano(self, controlador.doc, Vector2i(256, 160))
		Planos.guardar_plano(controlador.doc, nombre, img)
		panel.actualizar_lista_planos(Planos.listar_planos())
	)
	panel.solicitud_cargar_plano.connect(func(ruta: String) -> void:
		var res := Planos.cargar_plano(ruta)
		if bool(res["ok"]):
			iniciar_colocacion_plano(res["documento"])
	)
	panel.solicitud_cargar_demos.connect(func() -> void:
		var ori_prev: Vector3 = controlador.doc["parcela"]["origen_mundo"]
		Demos.construir_y_guardar_todas(controlador, true)
		controlador.doc["parcela"]["origen_mundo"] = ori_prev
		controlador.reconstruir_todo()
		panel.actualizar_lista_planos(Planos.listar_planos())
	)
	panel.solicitud_vista_superior.connect(func() -> void:
		barrio_escena.camara.angulo = 84.0
		barrio_escena.camara.actualizar()
	)
	panel.solicitud_centrar.connect(func() -> void:
		if not controlador.doc.is_empty():
			barrio_escena.camara.foco = controlador.doc["parcela"]["origen_mundo"]
			barrio_escena.camara.size = 34.0
			barrio_escena.camara.objetivo = 34.0
			barrio_escena.camara.actualizar()
	)
	panel.solicitud_vista_realista.connect(func(on: bool) -> void:
		if barrio_escena.interfaz != null:
			barrio_escena.interfaz.visible = not on
	)
	panel.solicitud_hora_preset.connect(func(preset: String) -> void:
		if preset == "dia":
			barrio_escena.hora_temporal = 12.5
		elif preset == "atardecer":
			barrio_escena.hora_temporal = 18.2
		else:
			barrio_escena.hora_temporal = 22.0
		barrio_escena._solar()
		barrio_escena.actualizar_faros()
	)
	panel.actualizar_lista_planos(Planos.listar_planos())

	_construir_ui_mundo()

	# Añadir enrutador como ÚLTIMO hijo para interceptar eventos en _unhandled_input
	# ANTES que `barrio_escena` (`rural.gd`) pero DESPUÉS de toda la GUI.
	_enrutador = EnrutadorEntrada.new()
	_enrutador.name = "EnrutadorEntrada02E"
	_enrutador.propietario = self
	add_child(_enrutador)

	var args := OS.get_cmdline_user_args()
	if "abrir-constructor" in args:
		abrir_selector_parcela()


func _construir_ui_mundo() -> void:
	_capa_ui.layer = 19
	add_child(_capa_ui)
	var tema := Estilo.tema(true)

	_btn_abrir.text = "Builder V2"
	_btn_abrir.theme = tema
	Estilo.principal(_btn_abrir)
	_btn_abrir.offset_left = 14.0
	_btn_abrir.offset_top = 64.0
	_btn_abrir.offset_right = 136.0
	_btn_abrir.offset_bottom = 98.0
	_btn_abrir.pressed.connect(abrir_selector_parcela)
	_capa_ui.add_child(_btn_abrir)

	# Panel selector de parcela
	_panel_selector.theme = tema
	_panel_selector.add_theme_stylebox_override("panel", Estilo.panel(12, 10, 12))
	_panel_selector.anchor_left = 0.5
	_panel_selector.anchor_right = 0.5
	_panel_selector.offset_left = -270.0
	_panel_selector.offset_right = 270.0
	_panel_selector.offset_top = 64.0
	_panel_selector.offset_bottom = 160.0
	_panel_selector.visible = false
	_capa_ui.add_child(_panel_selector)
	var v_sel := VBoxContainer.new()
	v_sel.add_theme_constant_override("separation", 6)
	_panel_selector.add_child(v_sel)
	_lbl_selector.text = "Haz clic en una parcela libre o en una vivienda personalizada del barrio"
	_lbl_selector.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_selector.add_theme_font_size_override("font_size", 13)
	v_sel.add_child(_lbl_selector)
	var h_sel := HBoxContainer.new()
	h_sel.alignment = BoxContainer.ALIGNMENT_CENTER
	h_sel.add_theme_constant_override("separation", 8)
	v_sel.add_child(h_sel)
	_btn_construir_aqui.text = "Construir desde cero"
	Estilo.principal(_btn_construir_aqui)
	_btn_construir_aqui.disabled = true
	_btn_construir_aqui.pressed.connect(func() -> void:
		if not _solar_elegido.is_empty():
			abrir_constructor_en_parcela(_solar_elegido)
	)
	_btn_colocar_plano.text = "Colocar plano"
	_btn_colocar_plano.disabled = true
	_btn_colocar_plano.pressed.connect(func() -> void:
		var pls := Planos.listar_planos()
		if not pls.is_empty() and not _solar_elegido.is_empty():
			var r := Planos.cargar_plano(str(pls[0]["ruta"]))
			if bool(r["ok"]):
				abrir_constructor_en_parcela(_solar_elegido)
				iniciar_colocacion_plano(r["documento"])
	)
	_btn_editar_existente.text = "Editar vivienda"
	_btn_editar_existente.visible = false
	_btn_editar_existente.pressed.connect(func() -> void:
		if not _viv_elegida.is_empty():
			editar_vivienda_existente(str(_viv_elegida["id"]))
	)
	_btn_cancelar_sel.text = "Cancelar"
	_btn_cancelar_sel.pressed.connect(cerrar_constructor)
	h_sel.add_child(_btn_construir_aqui)
	h_sel.add_child(_btn_colocar_plano)
	h_sel.add_child(_btn_editar_existente)
	h_sel.add_child(_btn_cancelar_sel)

	# Panel de colocación de plano
	_panel_plano.theme = tema
	_panel_plano.add_theme_stylebox_override("panel", Estilo.panel(12, 8, 12))
	_panel_plano.anchor_left = 0.5
	_panel_plano.anchor_right = 0.5
	_panel_plano.anchor_top = 1.0
	_panel_plano.anchor_bottom = 1.0
	_panel_plano.offset_left = -260.0
	_panel_plano.offset_right = 260.0
	_panel_plano.offset_top = -98.0
	_panel_plano.offset_bottom = -52.0
	_panel_plano.visible = false
	_capa_ui.add_child(_panel_plano)
	var h_pl := HBoxContainer.new()
	h_pl.alignment = BoxContainer.ALIGNMENT_CENTER
	h_pl.add_theme_constant_override("separation", 8)
	_panel_plano.add_child(h_pl)
	_lbl_plano.text = "Plano listo · R rotar"
	h_pl.add_child(_lbl_plano)
	var b_rot := Button.new()
	b_rot.text = "Rotar 90°"
	b_rot.pressed.connect(rotar_plano_colocacion)
	var b_conf_p := Button.new()
	b_conf_p.text = "Confirmar colocación"
	Estilo.principal(b_conf_p)
	b_conf_p.pressed.connect(confirmar_y_salir)
	var b_canc_p := Button.new()
	b_canc_p.text = "Cancelar"
	b_canc_p.pressed.connect(func() -> void:
		_panel_plano.visible = false
		modo_actual = ModoMundo.CONSTRUYENDO
		panel.visible = true
	)
	h_pl.add_child(b_rot)
	h_pl.add_child(b_conf_p)
	h_pl.add_child(b_canc_p)


func _contexto_mundo() -> Dictionary:
	return {
		"mundo": barrio_escena.mundo,
		"camara": barrio_escena.camara,
		"terreno": barrio_escena.mapa,
		"interfaz": panel,
		"proveedor_parcelas": barrio_escena.editor.ciudad,
		"proveedor_accesos": barrio_escena.editor.ciudad,
		"lienzo": barrio_escena.lienzo,
		"material_referencia": barrio_escena.editor.fabrica.material,
		"bosque": barrio_escena.bosque,
		"entrada_gestionada": true,
	}


func _dibujar_solares_disponibles() -> void:
	var buf := Geo.BufferMalla.new()
	for sol: Dictionary in controlador.adaptador.listar_parcelas_mundo():
		var ori: Vector3 = sol["origen_mundo"]
		var tam: Vector2 = sol["tam"]
		var giro := float(sol["giro"])
		var col := Color(1.0, 0.78, 0.24, 0.45) if bool(sol["disponible"]) else Color(0.75, 0.35, 0.28, 0.28)
		var hw := tam.x * 0.5
		var hd := tam.y * 0.5
		var pts := PackedVector2Array()
		for c: Vector2 in [Vector2(-hw, hd), Vector2(hw, hd), Vector2(hw, -hd), Vector2(-hw, -hd)]:
			pts.append(Vector2(ori.x, ori.z) + c.rotated(giro))
		Geo.agregar_losa_poligonal(buf, pts, ori.y + 0.12, 0.0, col, [], false)
	_nodos_solares.mesh = buf.a_malla()
	_nodos_solares.visible = not buf.vacio()


func abrir_selector_parcela() -> void:
	if barrio_escena.menu and barrio_escena.menu.aviso:
		barrio_escena.menu.aviso.hide()
	controlador.adaptador.configurar(_contexto_mundo())
	_solar_elegido = {}
	_viv_elegida = {}
	_btn_construir_aqui.disabled = true
	_btn_colocar_plano.disabled = true
	_btn_editar_existente.visible = false
	_dibujar_solares_disponibles()
	_panel_selector.visible = true
	_panel_plano.visible = false
	panel.visible = false
	_btn_abrir.visible = false
	modo_actual = ModoMundo.SELECTOR_PARCELA
	# Enfocar cerca del barrio si la cámara está muy lejos.
	var cerca := controlador.adaptador.buscar_parcela_cercana(Vector2(barrio_escena.camara.foco.x, barrio_escena.camara.foco.z), 120.0, true)
	if not cerca.is_empty():
		var oc: Vector3 = cerca["origen_mundo"]
		_lbl_selector.text = "Parcela libre detectada cerca (%d×%d m). Haz clic en una parcela para elegir." % [roundi((cerca["tam"] as Vector2).x), roundi((cerca["tam"] as Vector2).y)]


func seleccionar_parcela_en_pos(screen_pos: Vector2) -> bool:
	var p3 := controlador.adaptador.proyectar_raton_a_plano(screen_pos, 0.0)
	if p3 == Vector3.INF:
		return false
	var xz := Vector2(p3.x, p3.z)
	# Primero comprobar si hizo clic sobre una vivienda personalizada ya confirmada.
	var viv := controlador.buscar_vivienda_finalizada_en(xz)
	if not viv.is_empty():
		_viv_elegida = viv
		_solar_elegido = {}
		_btn_construir_aqui.disabled = true
		_btn_colocar_plano.disabled = true
		_btn_editar_existente.visible = true
		_lbl_selector.text = "Vivienda personalizada: %s · Clic en Editar vivienda" % str(viv.get("nombre", "Casa"))
		return true
	# Luego buscar solar del barrio más cercano.
	var solar := controlador.adaptador.buscar_parcela_cercana(xz, 22.0, false)
	if not solar.is_empty():
		_solar_elegido = solar
		_viv_elegida = {}
		var disp := bool(solar.get("disponible", true))
		_btn_construir_aqui.disabled = false
		_btn_colocar_plano.disabled = false
		_btn_editar_existente.visible = false
		var tam: Vector2 = solar["tam"]
		_lbl_selector.text = "Parcela #%d · %.0f×%.0f m · %s" % [int(solar["id"]), tam.x, tam.y, "Disponible" if disp else "Ocupada (construir sobre área)"]
		return true
	# Si hizo clic en terreno libre, crear parcela virtual en esa ubicación.
	var cota: float = barrio_escena.mapa.altura(xz.x, xz.y)
	_solar_elegido = {"id": -1, "origen_mundo": Vector3(xz.x, cota, xz.y), "giro": 0.0, "tam": Vector2(16.0, 20.0), "disponible": true}
	_viv_elegida = {}
	_btn_construir_aqui.disabled = false
	_btn_colocar_plano.disabled = false
	_btn_editar_existente.visible = false
	_lbl_selector.text = "Área libre en (%.0f, %.0f) · 16×20 m" % [xz.x, xz.y]
	return true


func abrir_constructor(origen_opcional := Vector3.INF) -> void:
	if barrio_escena.menu and barrio_escena.menu.aviso:
		barrio_escena.menu.aviso.hide()
	var ctx := _contexto_mundo()
	controlador.activar(ctx)
	if origen_opcional != Vector3.INF:
		var cota: float = barrio_escena.mapa.altura(origen_opcional.x, origen_opcional.z)
		controlador.nueva_parcela_rect(Vector3(origen_opcional.x, cota, origen_opcional.z), 16.0, 20.0, 0.0, "Vivienda en barrio")
	else:
		var foco: Vector3 = barrio_escena.camara.foco
		var solar := controlador.adaptador.buscar_parcela_cercana(Vector2(foco.x, foco.z), 45.0, true)
		if not solar.is_empty():
			controlador.vincular_parcela_mundo(solar)
		else:
			controlador.nueva_parcela_rect(Vector3(foco.x, barrio_escena.mapa.altura(foco.x, foco.z), foco.z), 16.0, 20.0, 0.0, "Vivienda en barrio")
	_nodos_solares.visible = false
	_panel_selector.visible = false
	_panel_plano.visible = false
	panel.visible = true
	_btn_abrir.visible = false
	modo_actual = ModoMundo.CONSTRUYENDO


func abrir_constructor_en_parcela(solar: Dictionary) -> void:
	var ctx := _contexto_mundo()
	controlador.activar(ctx)
	controlador.vincular_parcela_mundo(solar)
	_nodos_solares.visible = false
	_panel_selector.visible = false
	_panel_plano.visible = false
	panel.visible = true
	_btn_abrir.visible = false
	modo_actual = ModoMundo.CONSTRUYENDO
	barrio_escena.camara.foco = solar["origen_mundo"]
	barrio_escena.camara.size = 32.0
	barrio_escena.camara.objetivo = 32.0
	barrio_escena.camara.actualizar()


func editar_vivienda_existente(doc_id: String) -> void:
	controlador.activar(_contexto_mundo())
	if controlador.abrir_vivienda_para_edicion(doc_id):
		_nodos_solares.visible = false
		_panel_selector.visible = false
		_panel_plano.visible = false
		panel.visible = true
		_btn_abrir.visible = false
		modo_actual = ModoMundo.CONSTRUYENDO


func iniciar_colocacion_plano(doc_plano: Dictionary) -> void:
	_plano_en_colocacion = Datos.clonar_doc(doc_plano)
	var ori: Vector3 = controlador.doc["parcela"]["origen_mundo"]
	var giro := float(controlador.doc["parcela"]["giro"])
	var copia := Planos.instanciar_copia(_plano_en_colocacion, ori, giro)
	if bool(copia["ok"]):
		controlador.cargar_documento(copia["documento"], true)
	panel.visible = false
	_panel_plano.visible = true
	modo_actual = ModoMundo.COLOCANDO_PLANO


func rotar_plano_colocacion() -> void:
	var giro := fposmod(float(controlador.doc["parcela"]["giro"]) + PI * 0.5, TAU)
	controlador.doc["parcela"]["giro"] = giro
	controlador.reconstruir_todo()


func confirmar_y_salir() -> void:
	var res := controlador.confirmar_vivienda(_persistir_cambios)
	if bool(res.get("ok", false)):
		cerrar_constructor()


func cerrar_constructor() -> void:
	controlador.desactivar()
	_nodos_solares.visible = false
	_panel_selector.visible = false
	_panel_plano.visible = false
	panel.visible = false
	_btn_abrir.visible = true
	_arrastrando_cam = false
	modo_actual = ModoMundo.CERRADO
	if barrio_escena.interfaz != null:
		barrio_escena.interfaz.visible = true


func procesar_entrada_mundo(event: InputEvent) -> bool:
	if modo_actual == ModoMundo.CERRADO:
		return false

	# Controles de cámara compartidos (zoom y paneo con botón central)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_arrastrando_cam = mb.pressed
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and not panel.punto_sobre_ui(mb.position):
			barrio_escena.camara.acercar(1)
			barrio_escena.camara.actualizar()
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and not panel.punto_sobre_ui(mb.position):
			barrio_escena.camara.acercar(-1)
			barrio_escena.camara.actualizar()
			return true
	elif event is InputEventMouseMotion and _arrastrando_cam:
		barrio_escena.camara.arrastrar((event as InputEventMouseMotion).relative, barrio_escena.lienzo.size.y)
		barrio_escena.camara.actualizar()
		return true

	if modo_actual == ModoMundo.SELECTOR_PARCELA:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			cerrar_constructor()
			return true
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _panel_selector.get_global_rect().has_point(event.position):
				return false
			return seleccionar_parcela_en_pos(event.position)
		return false

	if modo_actual == ModoMundo.COLOCANDO_PLANO:
		if event is InputEventKey and event.pressed:
			if event.keycode == KEY_R:
				rotar_plano_colocacion()
				return true
			if event.keycode == KEY_ESCAPE:
				_panel_plano.visible = false
				modo_actual = ModoMundo.CONSTRUYENDO
				panel.visible = true
				return true
			if event.keycode == KEY_ENTER:
				confirmar_y_salir()
				return true
		return false

	if modo_actual == ModoMundo.CONSTRUYENDO:
		if controlador.procesar_evento(event):
			return true
		# Consumir Escape en modo construcción para no abrir el menú de pausa de rural.gd.
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			cerrar_constructor()
			return true
	return false
