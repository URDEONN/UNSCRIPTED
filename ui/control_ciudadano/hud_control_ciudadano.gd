extends CanvasLayer
class_name HudControlCiudadano
## Interfaz de usuario para selección/ficha de ciudadanos, control directo, indicaciones contextuales
## `[E]` / `[F]` y controles isométricos de visibilidad interior (Sprint 03D — Secciones 5, 14 y 16).
## Estética coherente con UNSCRIPTED: gris grafito oscuro, transparencias moderadas, tipografía limpia,
## diseño compacto sin vibraciones ni superposición sobre la barra principal ni el panel peatonal.

var gestor_control: Node = null
var gestor_interiores: Node = null
var sistema_interaccion: Node = null

var _pildora_estado: PanelContainer = null
var _lbl_estado: Label = null

var _panel_ficha: PanelContainer = null
var _lbl_titulo_ficha: Label = null
var _lbl_cuerpo_ficha: Label = null
var _btn_controlar: Button = null
var _btn_seguir: Button = null
var _btn_perspectiva: Button = null
var _btn_inspeccionar_viv: Button = null

var _panel_prompt: PanelContainer = null
var _lbl_prompt: Label = null
var _mira_fp: ColorRect = null

var _panel_visibilidad: PanelContainer = null
var _lbl_vis_info: Label = null
var _btn_modo_vis: Button = null
var _btn_piso_0: Button = null
var _btn_piso_1: Button = null

var _acum_refresco: float = 0.0


func _ready() -> void:
	layer = 18
	_construir_ui()


func vincular(p_gestor_control: Node, p_gestor_interiores: Node, p_sistema_interaccion: Node) -> void:
	gestor_control = p_gestor_control
	gestor_interiores = p_gestor_interiores
	sistema_interaccion = p_sistema_interaccion

	if gestor_control != null:
		if gestor_control.has_signal("seleccion_cambiada"):
			gestor_control.connect("seleccion_cambiada", _al_cambiar_seleccion)
		if gestor_control.has_signal("estado_cambiado"):
			gestor_control.connect("estado_cambiado", _al_cambiar_estado)

	_refrescar_todo()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if gestor_interiores == null:
		return
	var ek := event as InputEventKey
	# Atajos discretos para inspección isométrica de interiores:
	# [I] alternar corte de techo/paredes en la vivienda cercana; [PageUp]/[PageDown] cambiar piso.
	if ek.keycode == KEY_I:
		_alternar_corte_isometrico_cercano()
		get_viewport().set_input_as_handled()
	elif ek.keycode == KEY_PAGEUP:
		gestor_interiores.call("seleccionar_piso_vista", 1)
		_refrescar_barra_visibilidad()
		get_viewport().set_input_as_handled()
	elif ek.keycode == KEY_PAGEDOWN:
		gestor_interiores.call("seleccionar_piso_vista", 0)
		_refrescar_barra_visibilidad()
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	_acum_refresco += dt
	if _acum_refresco >= 0.10:
		_acum_refresco = 0.0
		_refrescar_todo()


func _construir_ui() -> void:
	var raiz := Control.new()
	raiz.name = "RaizHud03D"
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)

	# 1. Píldora superior central de estado de control
	_pildora_estado = PanelContainer.new()
	_pildora_estado.add_theme_stylebox_override("panel", _estilo_panel(Color(0.11, 0.12, 0.15, 0.88), Color(0.32, 0.72, 0.86, 0.55)))
	_pildora_estado.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pildora_estado.position = Vector2(-215.0, 58.0)
	_pildora_estado.custom_minimum_size = Vector2(430.0, 32.0)
	_pildora_estado.visible = false
	raiz.add_child(_pildora_estado)

	_lbl_estado = Label.new()
	_lbl_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_estado.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_estado.add_theme_font_size_override("font_size", 13)
	_lbl_estado.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	_pildora_estado.add_child(_lbl_estado)

	# 2. Ficha compacta del ciudadano (abajo a la izquierda, encima de barras inferiores)
	_panel_ficha = PanelContainer.new()
	_panel_ficha.add_theme_stylebox_override("panel", _estilo_panel(Color(0.10, 0.11, 0.13, 0.90), Color(0.28, 0.32, 0.38, 0.75)))
	_panel_ficha.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel_ficha.position = Vector2(16.0, -250.0)
	_panel_ficha.custom_minimum_size = Vector2(288.0, 198.0)
	_panel_ficha.visible = false
	raiz.add_child(_panel_ficha)

	var vb_ficha := VBoxContainer.new()
	vb_ficha.add_theme_constant_override("separation", 6)
	_panel_ficha.add_child(vb_ficha)

	_lbl_titulo_ficha = Label.new()
	_lbl_titulo_ficha.add_theme_font_size_override("font_size", 15)
	_lbl_titulo_ficha.add_theme_color_override("font_color", Color(0.38, 0.88, 0.96))
	vb_ficha.add_child(_lbl_titulo_ficha)

	_lbl_cuerpo_ficha = Label.new()
	_lbl_cuerpo_ficha.add_theme_font_size_override("font_size", 12)
	_lbl_cuerpo_ficha.add_theme_color_override("font_color", Color(0.87, 0.89, 0.92))
	_lbl_cuerpo_ficha.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb_ficha.add_child(_lbl_cuerpo_ficha)

	var hb_acc1 := HBoxContainer.new()
	hb_acc1.add_theme_constant_override("separation", 6)
	vb_ficha.add_child(hb_acc1)

	_btn_controlar = _crear_boton("Controlar [V]", _al_pulsar_controlar)
	hb_acc1.add_child(_btn_controlar)

	_btn_seguir = _crear_boton("Seguir", _al_pulsar_seguir)
	hb_acc1.add_child(_btn_seguir)

	var hb_acc2 := HBoxContainer.new()
	hb_acc2.add_theme_constant_override("separation", 6)
	vb_ficha.add_child(hb_acc2)

	_btn_perspectiva = _crear_boton("1ª / 3ª [C]", _al_pulsar_perspectiva)
	hb_acc2.add_child(_btn_perspectiva)

	_btn_inspeccionar_viv = _crear_boton("Ver interior", _al_pulsar_inspeccionar_vivienda)
	hb_acc2.add_child(_btn_inspeccionar_viv)

	# 3. Indicación contextual discreta `[E]` / `[F]` (centro inferior)
	_panel_prompt = PanelContainer.new()
	_panel_prompt.add_theme_stylebox_override("panel", _estilo_panel(Color(0.08, 0.09, 0.11, 0.88), Color(0.92, 0.78, 0.34, 0.68)))
	_panel_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel_prompt.position = Vector2(-145.0, -96.0)
	_panel_prompt.custom_minimum_size = Vector2(290.0, 34.0)
	_panel_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_prompt.visible = false
	raiz.add_child(_panel_prompt)

	_lbl_prompt = Label.new()
	_lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_prompt.add_theme_font_size_override("font_size", 14)
	_lbl_prompt.add_theme_color_override("font_color", Color(0.98, 0.94, 0.80))
	_panel_prompt.add_child(_lbl_prompt)

	# Mira mínima central exclusivamente para primera persona
	_mira_fp = ColorRect.new()
	_mira_fp.color = Color(0.96, 0.96, 0.98, 0.72)
	_mira_fp.set_anchors_preset(Control.PRESET_CENTER)
	_mira_fp.size = Vector2(4.0, 4.0)
	_mira_fp.position = Vector2(-2.0, -2.0)
	_mira_fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mira_fp.visible = false
	raiz.add_child(_mira_fp)

	# 4. Barra compacta de visibilidad isométrica de interiores (arriba a la derecha, bajo reloj)
	_panel_visibilidad = PanelContainer.new()
	_panel_visibilidad.add_theme_stylebox_override("panel", _estilo_panel(Color(0.10, 0.11, 0.13, 0.86), Color(0.28, 0.32, 0.38, 0.70)))
	_panel_visibilidad.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel_visibilidad.position = Vector2(-296.0, 62.0)
	_panel_visibilidad.custom_minimum_size = Vector2(280.0, 64.0)
	_panel_visibilidad.visible = false
	raiz.add_child(_panel_visibilidad)

	var vb_vis := VBoxContainer.new()
	vb_vis.add_theme_constant_override("separation", 4)
	_panel_visibilidad.add_child(vb_vis)

	_lbl_vis_info = Label.new()
	_lbl_vis_info.add_theme_font_size_override("font_size", 12)
	_lbl_vis_info.add_theme_color_override("font_color", Color(0.86, 0.89, 0.93))
	vb_vis.add_child(_lbl_vis_info)

	var hb_vis := HBoxContainer.new()
	hb_vis.add_theme_constant_override("separation", 5)
	vb_vis.add_child(hb_vis)

	_btn_modo_vis = _crear_boton("Techo [I]", _alternar_corte_isometrico_cercano)
	hb_vis.add_child(_btn_modo_vis)
	_btn_piso_0 = _crear_boton("Piso 1", func() -> void:
		if gestor_interiores != null:
			gestor_interiores.call("seleccionar_piso_vista", 0)
			_refrescar_barra_visibilidad()
	)
	hb_vis.add_child(_btn_piso_0)
	_btn_piso_1 = _crear_boton("Piso 2", func() -> void:
		if gestor_interiores != null:
			gestor_interiores.call("seleccionar_piso_vista", 1)
			_refrescar_barra_visibilidad()
	)
	hb_vis.add_child(_btn_piso_1)


func _refrescar_todo() -> void:
	if gestor_control == null:
		return

	var est_nom := str(gestor_control.call("nombre_estado"))
	var ficha: Dictionary = gestor_control.call("obtener_ficha_actual")
	var control_act := bool(gestor_control.call("tiene_control_activo"))
	var a_pie := bool(gestor_control.call("esta_controlando_a_pie"))

	_mira_fp.visible = (est_nom == "CONTROL_PRIMERA_PERSONA")

	# Píldora superior
	if ficha.is_empty() and not control_act:
		_pildora_estado.visible = false
		_panel_ficha.visible = false
	else:
		_pildora_estado.visible = true
		var cid := int(ficha.get("id", -1))
		if control_act:
			_lbl_estado.text = "Ciudadano #%d · %s  |  [V] Volver a observador" % [cid, _etiqueta_estado(est_nom)]
		else:
			_lbl_estado.text = "Ciudadano #%d seleccionado  |  [V] Controlar personaje" % cid

		_panel_ficha.visible = (est_nom != "CONDUCCION")
		_actualizar_texto_ficha(ficha, control_act, a_pie)

	# Prompt contextual `[E]` y/o `[F]`
	var partes_prompt: Array[String] = []
	if sistema_interaccion != null and sistema_interaccion.has_method("obtener_prompt_actual"):
		var pe := str(sistema_interaccion.call("obtener_prompt_actual"))
		if not pe.is_empty():
			partes_prompt.append(pe)
	var pf := str(gestor_control.call("obtener_prompt_vehiculo"))
	if not pf.is_empty():
		partes_prompt.append(pf)

	if partes_prompt.is_empty():
		_panel_prompt.visible = false
	else:
		_panel_prompt.visible = true
		_lbl_prompt.text = "   ·   ".join(partes_prompt)

	_refrescar_barra_visibilidad()


func _actualizar_texto_ficha(ficha: Dictionary, control_act: bool, a_pie: bool) -> void:
	if ficha.is_empty():
		return
	var cid := int(ficha.get("id", 0))
	var arq := str(ficha.get("arquetipo", "H01"))
	_lbl_titulo_ficha.text = "Ciudadano #%d · %s" % [cid, arq]

	var demo: Dictionary = ficha.get("datos_demo", {})
	var es_demo := bool(demo.get("activo", true))
	var nom := str(ficha.get("nombre", ""))
	if nom.is_empty():
		nom = "%s (demo)" % str(demo.get("nombre_demo", "Habitante"))
	var edad_val := int(ficha.get("edad", -1))
	var edad_txt := ("%d años" % edad_val) if edad_val > 0 else ("%d años (demo)" % int(demo.get("edad_demo", 30)))
	if not es_demo and edad_val > 0:
		edad_txt = "%d años" % edad_val

	var lineas := [
		"Nombre: %s" % nom,
		"Edad: %s" % edad_txt,
		"Vivienda: %s" % str(ficha.get("vivienda_texto", "Sin asignar")),
		"Actividad: %s" % str(ficha.get("estado", "CAMINANDO")),
		"Destino: %s" % str(ficha.get("destino_texto", "-")),
	]
	_lbl_cuerpo_ficha.text = "\n".join(lineas)

	_btn_controlar.text = "Abandonar [V]" if control_act else "Controlar [V]"
	_btn_seguir.disabled = control_act
	_btn_seguir.text = "Siguiendo" if bool(gestor_control.get("siguiendo_seleccionado")) else "Seguir"
	_btn_perspectiva.disabled = not a_pie
	_btn_inspeccionar_viv.disabled = (int(ficha.get("vivienda_id", -1)) <= 0) or control_act


func _refrescar_barra_visibilidad() -> void:
	if gestor_interiores == null or gestor_control == null:
		_panel_visibilidad.visible = false
		return
	var est_nom := str(gestor_control.call("nombre_estado"))
	var es_iso := est_nom in ["OBSERVADOR", "SELECCIONADO", "RETORNO_OBSERVADOR"]
	var eid_insp := int(gestor_interiores.get("edificio_inspeccionado_id"))
	var eid_ocup := int(gestor_interiores.get("edificio_ocupado_id"))
	var eid_vis := eid_insp if eid_insp > 0 else eid_ocup

	if not es_iso or eid_vis <= 0:
		_panel_visibilidad.visible = false
		return

	_panel_visibilidad.visible = true
	var viv: Node3D = gestor_interiores.call("obtener_interior_activo", eid_vis)
	var pisos := 1
	if viv != null:
		pisos = int((viv.get("distribucion") as Dictionary).get("pisos", 1))
	var piso_act := int(gestor_interiores.call("obtener_piso_efectivo", eid_vis))
	_lbl_vis_info.text = "Interior Vivienda #%d · Mostrando Piso %d/%d" % [eid_vis, piso_act + 1, pisos]
	_btn_piso_1.disabled = (pisos < 2)


func _alternar_corte_isometrico_cercano() -> void:
	if gestor_interiores == null or gestor_control == null:
		return
	var eid_insp := int(gestor_interiores.get("edificio_inspeccionado_id"))
	if eid_insp > 0:
		gestor_interiores.call("limpiar_inspeccion")
		_refrescar_barra_visibilidad()
		return

	# Buscar vivienda asociada al ciudadano seleccionado o la más cercana al foco de cámara
	var ficha: Dictionary = gestor_control.call("obtener_ficha_actual")
	var vid_ficha := int(ficha.get("vivienda_id", -1))
	if vid_ficha > 0 and bool(gestor_interiores.call("inspeccionar_edificio", vid_ficha)):
		_refrescar_barra_visibilidad()
		return

	var rural: Node = gestor_control.get("rural")
	if rural != null:
		var cam_a: Variant = rural.get("camara") if "camara" in rural else null
		var foco: Vector3 = cam_a.foco if (cam_a != null and "foco" in cam_a) else Vector3.ZERO
		var p2 := Vector2(foco.x, foco.z)
		var mejor_id := -1
		var mejor_d := 45.0

		if "editor" in rural and rural.editor != null and "ciudad" in rural.editor and "objetos" in rural.editor.ciudad:
			for o_v: Variant in (rural.editor.ciudad.objetos as Dictionary).values():
				if o_v is Dictionary and str((o_v as Dictionary).get("clase", "")) == "obra":
					var o: Dictionary = o_v
					var d := (o.get("p", Vector2.ZERO) as Vector2).distance_to(p2)
					if d < mejor_d:
						mejor_d = d
						mejor_id = int(o.get("id", -1))

		# Comprobar también si hay una vivienda personalizada del builder 02E más cercana al foco
		var adapt_c: Variant = gestor_interiores.get("adaptador_personalizadas")
		var mejor_doc_c := ""
		var mejor_dc := mejor_d
		if adapt_c != null and "registros" in adapt_c:
			for did: String in adapt_c.registros:
				var reg_c: Dictionary = adapt_c.registros[did]
				var nr_c: Node3D = reg_c.get("nodo_raiz")
				if nr_c != null and is_instance_valid(nr_c):
					var dc := Vector2(nr_c.global_position.x, nr_c.global_position.z).distance_to(p2)
					if dc < mejor_dc:
						mejor_dc = dc
						mejor_doc_c = did

		if not mejor_doc_c.is_empty():
			var reg_sel: Dictionary = adapt_c.registros[mejor_doc_c]
			var nuevo_corte := not bool(reg_sel.get("corte_activo", false))
			adapt_c.call("aplicar_corte_isometrico", mejor_doc_c, nuevo_corte, 0)
			return

		if mejor_id > 0:
			gestor_interiores.call("inspeccionar_edificio", mejor_id)
			_refrescar_barra_visibilidad()


func _al_pulsar_controlar() -> void:
	if gestor_control == null:
		return
	if bool(gestor_control.call("tiene_control_activo")):
		gestor_control.call("abandonar_control", false)
	else:
		gestor_control.call("iniciar_control", -1, false)


func _al_pulsar_seguir() -> void:
	if gestor_control != null:
		gestor_control.call("alternar_seguir_seleccionado")
		_refrescar_todo()


func _al_pulsar_perspectiva() -> void:
	if gestor_control != null:
		gestor_control.call("alternar_perspectiva")
		_refrescar_todo()


func _al_pulsar_inspeccionar_vivienda() -> void:
	if gestor_control == null or gestor_interiores == null:
		return
	var ficha: Dictionary = gestor_control.call("obtener_ficha_actual")
	var vid := int(ficha.get("vivienda_id", -1))
	if vid > 0:
		gestor_interiores.call("inspeccionar_edificio", vid)
		var viv: Node3D = gestor_interiores.call("obtener_interior_activo", vid)
		var rural: Node = gestor_control.get("rural")
		if viv != null and rural != null and "camara" in rural and rural.camara != null:
			rural.camara.set("foco", viv.global_position)
			if "size" in rural.camara:
				rural.camara.set("size", 24.0)
			if "objetivo" in rural.camara:
				rural.camara.set("objetivo", 24.0)
			if rural.camara.has_method("actualizar"):
				rural.camara.call("actualizar")
		_refrescar_barra_visibilidad()


func _al_cambiar_seleccion(_id: int, _ficha: Dictionary) -> void:
	_refrescar_todo()


func _al_cambiar_estado(_est: int, _id: int) -> void:
	_refrescar_todo()


static func _etiqueta_estado(est: String) -> String:
	match est:
		"TRANSICION_PERSONAJE": return "Descendiendo a personaje..."
		"CONTROL_TERCERA_PERSONA": return "3ª Persona (WASD · Shift · E · F · C)"
		"CONTROL_PRIMERA_PERSONA": return "1ª Persona (WASD · Shift · E · F · C)"
		"INTERACCION": return "En interacción ([E] / Espacio para levantarse)"
		"CONDUCCION": return "Conduciendo vehículo ([F] para salir)"
		"RETORNO_OBSERVADOR": return "Volviendo a cámara isométrica..."
		_: return est


static func _estilo_panel(fondo: Color, borde: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fondo
	sb.border_color = borde
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	return sb


static func _crear_boton(texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	var sb_n := _estilo_panel(Color(0.18, 0.21, 0.26, 0.95), Color(0.36, 0.42, 0.50, 0.85))
	sb_n.content_margin_left = 8.0
	sb_n.content_margin_right = 8.0
	sb_n.content_margin_top = 4.0
	sb_n.content_margin_bottom = 4.0
	var sb_h := _estilo_panel(Color(0.25, 0.34, 0.44, 0.98), Color(0.45, 0.82, 0.94, 0.95))
	sb_h.content_margin_left = 8.0
	sb_h.content_margin_right = 8.0
	sb_h.content_margin_top = 4.0
	sb_h.content_margin_bottom = 4.0
	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	b.pressed.connect(accion)
	return b
