extends CanvasLayer
## Interfaz contextual Builder V3 del constructor arquitectónico (Sprint 02E.2-C).
##
## Estética original de UNSCRIPTED: glassmorphism oscuro, gris sobrio, acento amarillo SOL,
## sin verde predominante, grilla de 2/3 columnas de miniaturas 3D reales con borde amarillo
## en la selección, búsqueda en tiempo real y controles de visibilidad (techo/muros/sup.).

const Estilo = preload("res://ui/estilo_comarca.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const CatalogoMini = preload("res://ui/02e_arquitectura/catalogo_miniaturas_arq.gd")

const Cercos = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const GRUPOS_CAT := [
	["CONSTRUIR", [["PARCELA", "Parcela"], ["PAREDES", "Paredes"], ["HABITACIONES", "Habitaciones"], ["CIMIENTOS", "Terreno/Cim."]]],
	["ABERTURAS", [["PUERTAS", "Puertas"], ["VENTANAS", "Ventanas"]]],
	["ACABADOS", [["SUELOS", "Suelos"], ["PINTURA", "Pintura"]]],
	["ESTRUCTURA", [["PISOS", "Pisos"], ["ESCALERAS", "Escaleras"], ["TECHOS", "Techos"]]],
	["EXTERIOR", [["EXTERIOR", "Patio y jardín"], ["CERCOS", "Cercos"]]],
	["PLANOS", [["PLANOS", "Planos"]]],
	["EDICIÓN", [["SELECCIONAR", "Seleccionar"], ["DEMOLICION", "Demoler"]]],
]

signal solicitud_cerrar()
signal solicitud_confirmar()
signal solicitud_guardar_plano(nombre: String)
signal solicitud_cargar_plano(ruta: String)
signal solicitud_vista_superior()
signal solicitud_centrar()
signal solicitud_cargar_demos()
signal solicitud_vista_realista(activa: bool)
signal solicitud_hora_preset(preset: String)

var controlador: Node = null
var mostrar_area_trabajo_virtual := true
var catalogo_mini := CatalogoMini.new()

var _panel_sup := PanelContainer.new()
var _panel_izq := PanelContainer.new()
var _panel_der := PanelContainer.new()
var _panel_inf := PanelContainer.new()
var _lbl_info := Label.new()
var _lbl_medida := Label.new()
var _lbl_piso := Label.new()
var _lbl_instruccion := Label.new()
var _buscador := LineEdit.new()
var _filtro_texto := ""
var _cont_opciones := VBoxContainer.new()
var _botones_cat: Dictionary = {}
var _btn_undo: Button = null
var _btn_redo: Button = null
var _btn_techo: Button = null
var _btn_muros: Button = null
var _btn_sup: Button = null
var _btn_solo_piso: Button = null
var _btn_grid: Button = null
var _btn_snap: Button = null
var _btn_realista: Button = null
var _btn_debug: Button = null
var _lista_planos: Array[Dictionary] = []
var _tema: Theme
var _ultima_sel_clave := ""
var _ultima_cat := ""
var _ultimo_contexto := ""
var _tarjetas_ref: Array[Dictionary] = []
var _poblar_token := 0


func _init() -> void:
	name = "InterfazArquitectura02E"
	layer = 18


func montar(ctrl: Node) -> void:
	controlador = ctrl
	_tema = Estilo.tema(true)
	if catalogo_mini.get_parent() == null:
		add_child(catalogo_mini)
	_construir_barra_superior()
	_construir_panel_categorias()
	_construir_panel_opciones()
	_construir_barra_inferior()
	_panel_sup.resized.connect(_ajustar_margenes)
	_ajustar_margenes.call_deferred()
	controlador.medida_cambiada.connect(_mostrar_medida)
	controlador.mensaje_estado.connect(func(msg: String, nivel: String) -> void: _mostrar_medida(msg, nivel != "error"))
	if controlador.has_signal("estado_cambiado"):
		controlador.connect("estado_cambiado", _refrescar)
	if controlador.has_signal("seleccion_cambiada"):
		controlador.connect("seleccion_cambiada", func(_d: Dictionary) -> void:
			_poblar_opciones()
			_refrescar()
		)
	if controlador.has_signal("cancelacion_solicitada"):
		controlador.connect("cancelacion_solicitada", func() -> void: solicitud_cerrar.emit())
	if "verificar_ui_cb" in controlador:
		controlador.verificar_ui_cb = Callable(self, "punto_sobre_ui")
	_poblar_opciones()
	_refrescar()


## Devuelve true si la posición de pantalla cae dentro de algún panel visible del editor.
func punto_sobre_ui(screen_pos: Vector2) -> bool:
	if not visible:
		return false
	for p: PanelContainer in [_panel_sup, _panel_izq, _panel_der, _panel_inf]:
		if p.visible and p.get_global_rect().has_point(screen_pos):
			return true
	return false


func _mostrar_medida(texto: String, valida: bool) -> void:
	_lbl_medida.text = texto
	_lbl_medida.add_theme_color_override("font_color", Estilo.SOL if valida else Estilo.PELIGRO)


func _ajustar_margenes() -> void:
	var top := _panel_sup.get_rect().end.y + 8.0
	_panel_izq.offset_top = top
	_panel_der.offset_top = top


func _construir_barra_superior() -> void:
	_panel_sup.theme = _tema
	_panel_sup.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_sup.add_theme_stylebox_override("panel", Estilo.panel(8, 5, 10))
	_panel_sup.anchor_left = 0.0
	_panel_sup.anchor_right = 1.0
	_panel_sup.offset_left = 10.0
	_panel_sup.offset_right = -10.0
	_panel_sup.offset_top = 8.0
	_panel_sup.offset_bottom = 50.0
	add_child(_panel_sup)

	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 4)
	h.add_theme_constant_override("v_separation", 3)
	_panel_sup.add_child(h)

	var titulo := Estilo.rotulo("CASA", 14)
	titulo.add_theme_color_override("font_color", Estilo.SOL)
	h.add_child(titulo)
	h.add_child(VSeparator.new())

	h.add_child(_boton_chico("−", func() -> void: controlador.fijar_nivel_activo(controlador.nivel_activo - 1), 24))
	_lbl_piso.custom_minimum_size = Vector2(52, 0)
	_lbl_piso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(_lbl_piso)
	h.add_child(_boton_chico("+", func() -> void: controlador.fijar_nivel_activo(controlador.nivel_activo + 1), 24))
	h.add_child(_boton_chico("+Piso", func() -> void: controlador.agregar_planta(false)))
	var btn_perim := _boton_chico("Perím.", func() -> void: controlador.agregar_planta_perimetro())
	btn_perim.tooltip_text = "Crear piso superior calcando solo el perímetro exterior (sin tabiques interiores)"
	h.add_child(btn_perim)
	h.add_child(_boton_chico("Copiar", func() -> void: controlador.agregar_planta(true)))
	h.add_child(VSeparator.new())

	_btn_techo = _boton_chico("Techo: Vis", func() -> void:
		var m := str(controlador.modo_techo)
		var sig := "semitransparente" if m == "visible" else ("oculto" if m == "semitransparente" else "visible")
		controlador.fijar_modo_techo(sig)
	)
	_btn_techo.tooltip_text = "Alternar techo: Visible / Semitransparente / Oculto"
	_btn_muros = _boton_chico("Muros: Comp", func() -> void:
		var m := str(controlador.modo_paredes)
		var sig := "recortadas" if m == "completas" else ("semitransparentes" if m == "recortadas" else "completas")
		controlador.fijar_modo_paredes(sig)
	)
	_btn_muros.tooltip_text = "Alternar paredes: Completas / Recortadas / Semitransparentes"
	_btn_sup = _boton_toggle("Sup.", func(_on: bool) -> void: solicitud_vista_superior.emit())
	_btn_sup.tooltip_text = "Vista superior ortográfica"
	_btn_solo_piso = _boton_toggle("1 Piso", func(on: bool) -> void: controlador.fijar_solo_planta_activa(on))
	_btn_solo_piso.tooltip_text = "Mostrar únicamente la planta activa"
	_btn_grid = _boton_toggle("Grid", func(on: bool) -> void: controlador.fijar_grid(on, -1.0, controlador.activar_grid))
	_btn_snap = _boton_toggle("Snap", func(on: bool) -> void: controlador.fijar_grid(controlador.mostrar_grid, -1.0, on))
	_btn_realista = _boton_toggle("Realista", func(on: bool) -> void:
		controlador.fijar_vista_realista(on)
		solicitud_vista_realista.emit(on)
	)
	_btn_debug = _boton_toggle("Dbg", func(on: bool) -> void: controlador.fijar_debug_geometria(on))

	h.add_child(_btn_techo)
	h.add_child(_btn_muros)
	h.add_child(_btn_sup)
	h.add_child(_btn_solo_piso)
	h.add_child(_btn_grid)
	h.add_child(_btn_snap)
	h.add_child(_btn_realista)
	h.add_child(_btn_debug)
	h.add_child(_boton_chico("Centrar", func() -> void: solicitud_centrar.emit()))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)

	_btn_undo = _boton_chico("↶", func() -> void: controlador.deshacer(), 26)
	_btn_undo.tooltip_text = "Deshacer (Ctrl+Z)"
	_btn_redo = _boton_chico("↷", func() -> void: controlador.rehacer(), 26)
	_btn_redo.tooltip_text = "Rehacer (Ctrl+Y)"
	var btn_confirmar := _boton_chico("Confirmar", func() -> void: solicitud_confirmar.emit())
	Estilo.principal(btn_confirmar)
	var btn_salir := _boton_chico("Salir", func() -> void: solicitud_cerrar.emit())
	var acciones := HBoxContainer.new()
	h.add_child(acciones)
	acciones.add_child(_btn_undo)
	acciones.add_child(_btn_redo)
	acciones.add_child(btn_confirmar)
	acciones.add_child(btn_salir)
	for nodo: Node in h.get_children():
		if nodo is Button:
			nodo.add_theme_font_size_override("font_size", 12)


func _construir_panel_categorias() -> void:
	_panel_izq.theme = _tema
	_panel_izq.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_izq.add_theme_stylebox_override("panel", Estilo.panel(8, 8, 12))
	_panel_izq.anchor_top = 0.0
	_panel_izq.anchor_bottom = 1.0
	_panel_izq.offset_left = 10.0
	_panel_izq.offset_right = 154.0
	_panel_izq.offset_top = 58.0
	_panel_izq.offset_bottom = -52.0
	add_child(_panel_izq)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_izq.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	scroll.add_child(v)

	for grupo: Array in GRUPOS_CAT:
		var lbl_g := Label.new()
		lbl_g.text = str(grupo[0])
		lbl_g.add_theme_font_size_override("font_size", 10)
		lbl_g.add_theme_color_override("font_color", Color(0.75, 0.74, 0.70, 0.75))
		v.add_child(lbl_g)
		for par: Array in grupo[1]:
			var clave: String = par[0]
			var nombre: String = par[1]
			var b := Button.new()
			b.text = nombre
			b.add_theme_font_size_override("font_size", 12)
			b.toggle_mode = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 28)
			b.pressed.connect(func() -> void:
				controlador.cancelar_operacion()
				controlador.categoria = clave
				if clave in ["EXTERIOR", "CERCOS", "PARCELA"] and controlador.nivel_activo != 0:
					controlador.fijar_nivel_activo(0)
				match clave:
					"PARCELA": controlador.subherramienta = "vertices"
					"HABITACIONES": controlador.subherramienta = "crear_rect"
					"SUELOS": controlador.subherramienta = "habitacion"
					"PAREDES": controlador.subherramienta = "recta"
					"TECHOS": controlador.subherramienta = "auto"
					"EXTERIOR": controlador.subherramienta = "elemento"
					"PINTURA": controlador.subherramienta = "exterior"
					_: controlador.subherramienta = ""
				controlador._actualizar_handles()
				_filtro_texto = ""
				_buscador.text = ""
				_poblar_opciones()
				_refrescar()
			)
			v.add_child(b)
			_botones_cat[clave] = b


func _construir_panel_opciones() -> void:
	_panel_der.theme = _tema
	_panel_der.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_der.add_theme_stylebox_override("panel", Estilo.panel(10, 8, 12))
	_panel_der.anchor_left = 1.0
	_panel_der.anchor_right = 1.0
	_panel_der.anchor_top = 0.0
	_panel_der.anchor_bottom = 1.0
	_panel_der.offset_left = -296.0
	_panel_der.offset_right = -10.0
	_panel_der.offset_top = 58.0
	_panel_der.offset_bottom = -52.0
	add_child(_panel_der)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_panel_der.add_child(v)

	_lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_info.add_theme_font_size_override("font_size", 11)
	_lbl_info.add_theme_color_override("font_color", Estilo.NIEBLA)
	v.add_child(_lbl_info)

	_lbl_medida.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_medida.add_theme_color_override("font_color", Estilo.SOL)
	_lbl_medida.add_theme_font_size_override("font_size", 11)
	v.add_child(_lbl_medida)

	_buscador.placeholder_text = "Buscar elemento o material..."
	_buscador.clear_button_enabled = true
	_buscador.custom_minimum_size = Vector2(0, 26)
	_buscador.text_changed.connect(func(txt: String) -> void:
		_filtro_texto = txt.strip_edges().to_lower()
		_poblar_opciones()
	)
	v.add_child(_buscador)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_cont_opciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cont_opciones.add_theme_constant_override("separation", 5)
	scroll.add_child(_cont_opciones)


func _construir_barra_inferior() -> void:
	_panel_inf.theme = _tema
	_panel_inf.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_inf.add_theme_stylebox_override("panel", Estilo.panel(12, 5, 10))
	_panel_inf.anchor_left = 0.5
	_panel_inf.anchor_right = 0.5
	_panel_inf.anchor_top = 1.0
	_panel_inf.anchor_bottom = 1.0
	_panel_inf.offset_left = -360.0
	_panel_inf.offset_right = 360.0
	_panel_inf.offset_top = -42.0
	_panel_inf.offset_bottom = -8.0
	add_child(_panel_inf)

	_lbl_instruccion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_instruccion.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_instruccion.add_theme_font_size_override("font_size", 12)
	_lbl_instruccion.add_theme_color_override("font_color", Estilo.PAPEL)
	_panel_inf.add_child(_lbl_instruccion)


func _crear_estilo_tarjeta(activa: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.15, 0.17, 0.96)
	sb.border_color = Estilo.SOL if activa else Color(0.32, 0.34, 0.38, 0.85)
	sb.set_border_width_all(2 if activa else 1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _crear_grilla_miniaturas(cols := 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_cont_opciones.add_child(g)
	return g


func _coincide_filtro(nombre: String) -> bool:
	return _filtro_texto.is_empty() or _filtro_texto in nombre.to_lower()


func _add_tarjeta_mini(grid: GridContainer, clave: String, cat_mini: String, subtipo: String, nombre: String, activa: bool, on_click: Callable, color_hint := Color(-1, -1, -1, -1)) -> void:
	if not _coincide_filtro(nombre):
		return
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", _crear_estilo_tarjeta(activa))
	pc.tooltip_text = nombre
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	pc.add_child(vb)

	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(96, 72)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex_cached := catalogo_mini.obtener_cached(clave)
	if tex_cached != null:
		tr.texture = tex_cached
	vb.add_child(tr)

	var lbl := Label.new()
	lbl.text = nombre
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.max_lines_visible = 2
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Estilo.SOL if activa else Estilo.PAPEL)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl)

	pc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pc.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			on_click.call()
			_poblar_opciones()
	)
	grid.add_child(pc)
	_tarjetas_ref.append({"panel": pc, "tr": tr, "clave": clave, "cat": cat_mini, "sub": subtipo, "col": color_hint})


func _cargar_miniaturas_pendientes(token: int) -> void:
	for item: Dictionary in _tarjetas_ref.duplicate():
		if token != _poblar_token:
			return
		var tr: TextureRect = item["tr"]
		if not is_instance_valid(tr) or tr.texture != null:
			continue
		var tex: Texture2D = await catalogo_mini.obtener_miniatura(self, str(item["clave"]), str(item["cat"]), str(item["sub"]), item["col"])
		if token != _poblar_token:
			return
		if is_instance_valid(tr):
			tr.texture = tex


func _poblar_opciones() -> void:
	_poblar_token += 1
	var my_token := _poblar_token
	_tarjetas_ref.clear()
	for ch: Node in _cont_opciones.get_children():
		ch.queue_free()
	if controlador == null:
		return

	_ultimo_contexto = _contexto()
	if bool(controlador.modo_vista_realista):
		_cont_opciones.add_child(Estilo.rotulo("VISTA REALISTA", 15))
		_add_etiqueta("Compara tu vivienda bajo distintas horas del día:")
		_add_accion("Día soleado", func() -> void: solicitud_hora_preset.emit("dia"))
		_add_accion("Atardecer", func() -> void: solicitud_hora_preset.emit("atardecer"))
		_add_accion("Noche (luces)", func() -> void: solicitud_hora_preset.emit("noche"))
		_cont_opciones.add_child(HSeparator.new())
		_add_accion("Volver a Edición", func() -> void:
			controlador.fijar_vista_realista(false)
			solicitud_vista_realista.emit(false)
			_poblar_opciones()
		)
		return

	var cat: String = str(controlador.categoria)
	var sel: Dictionary = controlador.seleccion
	_ultima_cat = cat
	_ultima_sel_clave = "%s:%s" % [str(sel.get("tipo", "")), str(sel.get("id", ""))]

	if not sel.is_empty() and cat in ["SELECCIONAR", "HABITACIONES", "PUERTAS", "VENTANAS", "PAREDES", "TECHOS"]:
		_poblar_inspector_seleccion(sel)
		_cont_opciones.add_child(HSeparator.new())

	_cont_opciones.add_child(Estilo.rotulo(cat, 15))
	var cols_grid := 2

	match cat:
		"PISOS":
			_add_accion("Nuevo piso vacío", func() -> void: controlador.agregar_planta(false))
			_add_accion("Calcar perímetro", func() -> void: controlador.agregar_planta_perimetro())
			_add_accion("Copiar planta completa", func() -> void: controlador.agregar_planta(true))
			if int(controlador.nivel_activo) > 0:
				_add_accion("Eliminar piso activo", func() -> void: controlador.eliminar_planta(controlador.nivel_activo))
			_add_etiqueta("Coloca la escalera desde el piso inferior. La losa superior se recorta al instante.")
		"CERCOS":
			_add_etiqueta("Traza tramos consecutivos. Para dejar un paso libre, termina el trazado y vuelve a empezar al otro lado.")
			var grid := _crear_grilla_miniaturas(2)
			for k: String in Cercos.ESTILOS:
				var estilo := int(Cercos.ESTILOS[k])
				_add_tarjeta_mini(grid, "cerco_" + k, "CERCOS", k, k.capitalize(), controlador.estilo_cerco == estilo and controlador.puerta_cerco == "", func() -> void:
					controlador.estilo_cerco = estilo
					controlador.puerta_cerco = ""
				)
			for acceso: String in ["peatonal", "vehicular"]:
				_add_tarjeta_mini(grid, "cerco_" + acceso, "CERCOS", acceso, "Puerta peatonal" if acceso == "peatonal" else "Portón vehicular", controlador.puerta_cerco == acceso, func() -> void:
					controlador.estilo_cerco = Cercos.REJA
					controlador.puerta_cerco = acceso
				)
			_add_etiqueta("Los portones se instalan cerrados. El ancho mínimo es 2,6 m para vehículos y 0,8 m para peatones.")
		"SELECCIONAR":
			_add_etiqueta("Haz clic en cualquier pared, puerta, ventana, habitación o techo para editarlo o arrastrar sus manejadores.")
		"CIMIENTOS":
			var c_base: float = float(controlador.doc.get("parcela", {}).get("cota_base", 0.0))
			_add_etiqueta("Preparación del terreno (no afecta calles ni vecinos):")
			var g_t := _crear_grilla_miniaturas(cols_grid)
			_add_tarjeta_mini(g_t, "ter_cim", "CIMIENTOS", "cimiento", "Cimientos adapt.", str(controlador.doc.get("parcela", {}).get("modo_nivelacion", "cimientos")) == "cimientos", func() -> void: controlador.preparar_terreno_vivienda("cimientos"))
			_add_tarjeta_mini(g_t, "ter_apl", "TERRENO", "aplanar", "Aplanar tierra", str(controlador.doc.get("parcela", {}).get("modo_nivelacion", "")) == "aplanar", func() -> void: controlador.preparar_terreno_vivienda("aplanar"))
			_add_tarjeta_mini(g_t, "ter_rad", "TERRENO", "radier", "Radier hormigón", bool(controlador.doc.get("parcela", {}).get("radier_activo", false)), func() -> void: controlador.preparar_terreno_vivienda("radier"))
			_add_tarjeta_mini(g_t, "ter_par", "TERRENO", "parcela", "Nivelar parcela", str(controlador.doc.get("parcela", {}).get("modo_nivelacion", "")) == "parcela", func() -> void: controlador.preparar_terreno_vivienda("parcela"))
			_add_accion("Previsualizar corte/relleno", func() -> void: controlador.previsualizar_nivelacion("radier"))
			_add_accion("Subir base +0.25 m", func() -> void: controlador.fijar_cota_base(c_base + 0.25))
			_add_accion("Bajar base -0.25 m", func() -> void: controlador.fijar_cota_base(c_base - 0.25))
			if mostrar_area_trabajo_virtual:
				_cont_opciones.add_child(HSeparator.new())
				_add_etiqueta("Área de trabajo virtual:")
				_add_accion("16 × 20 m", func() -> void: controlador.establecer_poligono_parcela(Topo.rect_poligono(Vector2.ZERO, 16, 20)))
				_add_accion("22 × 26 m", func() -> void: controlador.establecer_poligono_parcela(Topo.rect_poligono(Vector2.ZERO, 22, 26)))
				_add_accion("Editar vértices del área", func() -> void:
					controlador.categoria = "PARCELA"
					controlador.subherramienta = "vertices"
					controlador._actualizar_handles()
					_poblar_opciones()
					_refrescar()
				)
		"PARCELA":
			_add_etiqueta("Arrastra los vértices amarillos del área de trabajo.")
			_add_sub("Arrastrar vértices", "vertices")
			_add_sub("Redibujar polígono", "poligonal")
			_add_sub("Acceso peatonal", "acceso")
			_add_sub("Acceso vehicular", "acceso_vehicular")
			_add_accion("Volver a Paredes", func() -> void:
				controlador.categoria = "PAREDES"
				controlador.subherramienta = "recta"
				_poblar_opciones()
				_refrescar()
			)
		"PAREDES":
			if int(controlador.nivel_activo) > 0:
				_add_etiqueta("2° Piso y Entrepiso:")
				var r_p2 := HBoxContainer.new()
				var b_cal := _boton_chico("Calcar P1", func() -> void: controlador.calcar_perimetro_inferior())
				b_cal.tooltip_text = "Calca el contorno exterior del piso inferior"
				b_cal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var b_ali := _boton_chico("Alinear P1", func() -> void: controlador.alinear_muros_con_planta_inferior())
				b_ali.tooltip_text = "Ajusta muros del piso actual a esquinas y ejes del piso inferior"
				b_ali.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r_p2.add_child(b_cal)
				r_p2.add_child(b_ali)
				_cont_opciones.add_child(r_p2)
				var r_losa := HBoxContainer.new()
				var b_l22 := _boton_chico("Losa 0.22m", func() -> void: controlador.ajustar_espesor_losa(controlador.nivel_activo - 1, 0.22))
				b_l22.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var b_l32 := _boton_chico("Losa 0.32m", func() -> void: controlador.ajustar_espesor_losa(controlador.nivel_activo - 1, 0.32))
				b_l32.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r_losa.add_child(b_l22)
				r_losa.add_child(b_l32)
				_cont_opciones.add_child(r_losa)
				_cont_opciones.add_child(HSeparator.new())
			_add_sub("Recta (arrastre/clic)", "recta")
			_add_sub("Polilínea continua", "polilinea")
			_add_sub("Rectángulo (4 muros)", "rectangulo")
			_add_sub("Polígono cerrado", "poligono")
			var l_row := HBoxContainer.new()
			var lbl_l := Label.new()
			lbl_l.text = "Largo fijo (m):"
			lbl_l.add_theme_font_size_override("font_size", 11)
			l_row.add_child(lbl_l)
			var sp_l := SpinBox.new()
			sp_l.min_value = 0.0
			sp_l.max_value = 30.0
			sp_l.step = 0.25
			sp_l.value = float(controlador.longitud_objetivo)
			sp_l.value_changed.connect(func(val: float) -> void: controlador.longitud_objetivo = val)
			l_row.add_child(sp_l)
			_cont_opciones.add_child(l_row)
			var g_row := HBoxContainer.new()
			for g: float in [0.25, 0.50, 1.0]:
				var gb := _boton_chico("%.2f" % g, func() -> void: controlador.fijar_grid(controlador.mostrar_grid, g, true))
				gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g_row.add_child(gb)
			var bl := _boton_chico("Libre", func() -> void: controlador.fijar_grid(controlador.mostrar_grid, 0.01, false))
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_row.add_child(bl)
			_cont_opciones.add_child(g_row)
			_add_etiqueta("Material exterior:")
			var gm := _crear_grilla_miniaturas(cols_grid)
			for mk: String in Materiales.MATERIALES_MURO:
				var def: Dictionary = Materiales.MATERIALES_MURO[mk]
				_add_tarjeta_mini(gm, "muro_" + mk, "PAREDES", mk, str(def["nombre"]), str(controlador.mat_muro_ext) == mk, func() -> void:
					controlador.mat_muro_ext = mk
					controlador.color_muro_ext = def["color"]
				)
		"HABITACIONES":
			if int(controlador.nivel_activo) > 0:
				_add_accion("Calcar perímetro Piso 1", func() -> void: controlador.calcar_perimetro_inferior())
				_add_accion("Alinear muros con Piso 1", func() -> void: controlador.alinear_muros_con_planta_inferior())
				_cont_opciones.add_child(HSeparator.new())
			_add_sub("Crear rectangular", "crear_rect")
			_add_sub("Crear cuadrada", "crear_cuadrado")
			_add_sub("Crear poligonal", "poligono")
			_add_sub("Editar habitación", "editar")
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Categoría funcional (NPC):")
			for ck: String in Datos.CATEGORIAS_HABITACION:
				var cn: String = str(Datos.NOMBRES_CATEGORIA[ck])
				if not _coincide_filtro(cn):
					continue
				_add_accion(cn, func() -> void:
					controlador.categoria_hab_act = ck
					if str(controlador.seleccion.get("tipo", "")) == "habitacion":
						controlador.configurar_habitacion(str(controlador.seleccion["id"]), ck)
				)
		"SUELOS":
			_add_sub("Habitación completa", "habitacion")
			_add_sub("Pincel por área", "area")
			_add_sub("Rectángulo recortado", "rectangulo")
			_add_sub("Polígono recortado", "poligono")
			_add_sub("Restaurar defecto", "restaurar")
			_add_etiqueta("Acabado (sin superposición):")
			var gs := _crear_grilla_miniaturas(cols_grid)
			for sk: String in Materiales.MATERIALES_SUELO:
				var ds: Dictionary = Materiales.MATERIALES_SUELO[sk]
				_add_tarjeta_mini(gs, "suelo_" + sk, "SUELOS", sk, str(ds["nombre"]), str(controlador.mat_suelo_act) == sk, func() -> void: controlador.mat_suelo_act = sk)
		"PUERTAS":
			_add_accion("Invertir apertura (R)", func() -> void:
				controlador.invertir_puerta_act = not bool(controlador.invertir_puerta_act)
				if str(controlador.seleccion.get("tipo", "")) == "abertura":
					controlador.invertir_abertura(str(controlador.seleccion["id"]))
			)
			var gp := _crear_grilla_miniaturas(cols_grid)
			for pk: String in Datos.TIPOS_PUERTA:
				var dp: Dictionary = Datos.TIPOS_PUERTA[pk]
				_add_tarjeta_mini(gp, "puerta_" + pk, "PUERTAS", pk, str(dp["nombre"]), str(controlador.tipo_puerta_act) == pk, func() -> void: controlador.tipo_puerta_act = pk)
		"VENTANAS":
			var gv := _crear_grilla_miniaturas(cols_grid)
			for vk: String in Datos.TIPOS_VENTANA:
				var dv: Dictionary = Datos.TIPOS_VENTANA[vk]
				_add_tarjeta_mini(gv, "vent_" + vk, "VENTANAS", vk, str(dv["nombre"]), str(controlador.tipo_ventana_act) == vk, func() -> void: controlador.tipo_ventana_act = vk)
		"ESCALERAS":
			_add_etiqueta("Q / R para girar 45° en ambos sentidos")
			var ge := _crear_grilla_miniaturas(cols_grid)
			for ek: String in Datos.TIPOS_ESCALERA:
				var de: Dictionary = Datos.TIPOS_ESCALERA[ek]
				_add_tarjeta_mini(ge, "esc_" + ek, "ESCALERAS", ek, str(de["nombre"]), str(controlador.tipo_escalera_act) == ek, func() -> void: controlador.tipo_escalera_act = ek)
		"TECHOS":
			_add_sub("Automático por alas", "auto")
			_add_sub("Manual poligonal (sobre muros)", "manual")
			_add_accion("Vista superior ortográfica", func() -> void: solicitud_vista_superior.emit())
			_ajuste_techo("Pendiente (°)", "pendiente_techo_act", 2.0, 52.0, 1.0)
			_ajuste_techo("Alero (m)", "alero_techo_act", 0.0, 1.4, 0.05)
			_add_etiqueta("Q / R para cambiar la orientación")
			var btn_gen := _boton_chico("Generar cubierta ahora", func() -> void: controlador.generar_techo_automatico("", "", Color(-1, -1, -1, -1), -1.0, -1.0, controlador.rotacion_actual))
			Estilo.principal(btn_gen)
			_cont_opciones.add_child(btn_gen)
			if controlador.doc.get("plantas", []).size() >= 2:
				_add_accion("Cubrir garaje / alas 1° piso", func() -> void: controlador.cubrir_alas_inferiores_descubiertas())
			_add_etiqueta("Tipo de techo:")
			var gt := _crear_grilla_miniaturas(cols_grid)
			for tk: String in Datos.TIPOS_TECHO:
				var dt: Dictionary = Datos.TIPOS_TECHO[tk]
				_add_tarjeta_mini(gt, "techo_t_" + tk, "TECHOS", tk, str(dt["nombre"]), str(controlador.tipo_techo_act) == tk, func() -> void: controlador.tipo_techo_act = tk)
			_add_etiqueta("Material de cubierta:")
			var gtm := _crear_grilla_miniaturas(cols_grid)
			for tmk: String in Materiales.MATERIALES_TECHO:
				var dtm: Dictionary = Materiales.MATERIALES_TECHO[tmk]
				_add_tarjeta_mini(gtm, "techo_m_" + tmk, "TECHOS", tmk, str(dtm["nombre"]), str(controlador.mat_techo_act) == tmk, func() -> void:
					controlador.mat_techo_act = tmk
					controlador.color_techo_act = dtm["color"]
				)
		"EXTERIOR":
			_add_sub("Elemento de patio", "elemento")
			_add_sub("Superficie exterior", "superficie")
			_add_etiqueta("Elementos de patio:")
			var gex := _crear_grilla_miniaturas(cols_grid)
			for exk: String in Datos.TIPOS_ELEMENTO_EXT:
				var dex: Dictionary = Datos.TIPOS_ELEMENTO_EXT[exk]
				_add_tarjeta_mini(gex, "ext_e_" + exk, "EXTERIOR", exk, str(dex["nombre"]), str(controlador.tipo_ext_act) == exk and str(controlador.subherramienta) == "elemento", func() -> void:
					controlador.subherramienta = "elemento"
					controlador.tipo_ext_act = exk
				)
			_add_etiqueta("Superficies:")
			var gexs := _crear_grilla_miniaturas(cols_grid)
			for smk: String in Materiales.MATERIALES_EXTERIOR:
				var dsm: Dictionary = Materiales.MATERIALES_EXTERIOR[smk]
				_add_tarjeta_mini(gexs, "ext_s_" + smk, "EXTERIOR", smk, str(dsm["nombre"]), str(controlador.mat_ext_act) == smk and str(controlador.subherramienta) == "superficie", func() -> void:
					controlador.subherramienta = "superficie"
					controlador.mat_ext_act = smk
				)
		"PINTURA":
			_add_sub("Cara exterior", "exterior")
			_add_sub("Cara interior", "interior")
			_add_etiqueta("Paletas chilenas:")
			for palk: String in Materiales.PALETAS_CHILENAS:
				var dpalk: Dictionary = Materiales.PALETAS_CHILENAS[palk]
				_add_color_btn(str(dpalk["nombre"]), dpalk["color_ext"], func() -> void: controlador.aplicar_paleta(palk))
			_add_etiqueta("Revestimiento individual:")
			var gp2 := _crear_grilla_miniaturas(cols_grid)
			for mk2: String in Materiales.MATERIALES_MURO:
				var dm2: Dictionary = Materiales.MATERIALES_MURO[mk2]
				_add_tarjeta_mini(gp2, "pint_" + mk2, "PINTURA", mk2, str(dm2["nombre"]), str(controlador.mat_pintura_act) == mk2, func() -> void:
					controlador.mat_pintura_act = mk2
					controlador.color_pintura_act = dm2["color"]
				)
		"PLANOS":
			var le := LineEdit.new()
			le.placeholder_text = "Nombre del plano..."
			_cont_opciones.add_child(le)
			_add_accion("Guardar como plano", func() -> void:
				var nom := le.text.strip_edges()
				solicitud_guardar_plano.emit(nom if not nom.is_empty() else str(controlador.doc.get("nombre", "Plano")))
			)
			_add_accion("Cargar 5 viviendas demo", func() -> void: solicitud_cargar_demos.emit())
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Planos guardados (%d):" % _lista_planos.size())
			for pl_info: Dictionary in _lista_planos:
				var nom_p := str(pl_info.get("nombre", "Plano"))
				if not _coincide_filtro(nom_p):
					continue
				var fila := VBoxContainer.new()
				if pl_info.has("miniatura") and pl_info["miniatura"] is Texture2D:
					var tr := TextureRect.new()
					tr.texture = pl_info["miniatura"]
					tr.custom_minimum_size = Vector2(210, 108)
					tr.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
					tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					fila.add_child(tr)
				var b_pl := _boton_chico("%s (%.0f m²)" % [nom_p, float(pl_info.get("superficie_m2", 0.0))], func() -> void:
					solicitud_cargar_plano.emit(str(pl_info.get("ruta", "")))
				)
				fila.add_child(b_pl)
				_cont_opciones.add_child(fila)
		"DEMOLICION":
			_add_etiqueta("Haz clic sobre paredes, aberturas o techos para eliminarlos. Usa Ctrl+Z para deshacer.")
			_add_accion("Eliminar selección actual", func() -> void: controlador.eliminar_seleccion())

	if not _tarjetas_ref.is_empty():
		_cargar_miniaturas_pendientes.call_deferred(my_token)


func _ajuste_techo(nombre: String, propiedad: String, minimo: float, maximo: float, paso: float) -> void:
	var fila := HBoxContainer.new()
	var rotulo := Estilo.rotulo(nombre, 12)
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(rotulo)
	var valor := SpinBox.new()
	valor.min_value = minimo
	valor.max_value = maximo
	valor.step = paso
	valor.value = float(controlador.get(propiedad))
	valor.value_changed.connect(func(v: float) -> void:
		controlador.set(propiedad, v)
		controlador._actualizar_preview()
	)
	fila.add_child(valor)
	_cont_opciones.add_child(fila)


func _poblar_inspector_seleccion(sel: Dictionary) -> void:
	var tipo := str(sel.get("tipo", ""))
	var sid := str(sel.get("id", ""))
	_cont_opciones.add_child(Estilo.rotulo("SELECCIÓN · " + tipo.to_upper(), 14))
	match tipo:
		"superficie_ext":
			_add_accion("Eliminar superficie",func() -> void: controlador.eliminar_elemento(tipo,sid))
		"cerco", "escalera":
			if tipo == "cerco":
				for tramo: Dictionary in controlador.doc.exterior.cercos:
					if tramo.id == sid and not str(tramo.get("puerta","")).is_empty():
						_add_accion("Abrir / cerrar acceso",func() -> void: controlador.alternar_porton(sid))
			_add_accion("Eliminar tramo" if tipo == "cerco" else "Eliminar escalera", func() -> void: controlador.eliminar_elemento(tipo, sid))
		"pared":
			var pi := Datos.buscar_pared(controlador.doc, sid)
			if not pi.is_empty():
				var m: Dictionary = pi["pared"]
				var l := (m["a"] as Vector2).distance_to(m["b"])
				_add_etiqueta("Largo: %.2f m · Grosor: %.2f m · Alt.: %.2f m" % [l, float(m["grosor"]), float(m["altura"])])
				_add_accion("Dividir pared en 2", func() -> void: controlador.dividir_pared(sid, 0.5))
				_add_accion("Grosor 0.12 m (tabique)", func() -> void: controlador.ajustar_propiedades_pared(sid, 0.12, -1.0))
				_add_accion("Grosor 0.22 m (estructural)", func() -> void: controlador.ajustar_propiedades_pared(sid, 0.22, -1.0))
				_add_accion("Eliminar pared", func() -> void: controlador.eliminar_elemento("pared", sid))
		"abertura":
			var ai := Datos.buscar_abertura(controlador.doc, sid)
			if not ai.is_empty():
				var ab: Dictionary = ai["abertura"]
				_add_etiqueta("%s (%s) · %.2f × %.2f m" % [str(ab["clase"]).capitalize(), str(ab["subtipo"]), float(ab["ancho"]), float(ab["alto"])])
				if str(ab["clase"]) == "puerta":
					_add_accion("Abrir / Cerrar puerta", func() -> void: controlador.alternar_puerta(sid))
					_add_accion("Invertir sentido apertura", func() -> void: controlador.invertir_abertura(sid))
				_add_accion("Eliminar abertura", func() -> void: controlador.eliminar_elemento("abertura", sid))
		"habitacion":
			var hi := Datos.buscar_habitacion(controlador.doc, sid)
			if not hi.is_empty():
				var h: Dictionary = hi["habitacion"]
				var dim := Topo.dimensiones_poligono(h["poligono"])
				_add_etiqueta("%s · %.1f m² (%.1f × %.1f m)" % [str(h["nombre"]), float(h["area"]), dim.x, dim.y])
				_add_accion("Dividir verticalmente", func() -> void: controlador.dividir_habitacion(sid, false))
				_add_accion("Dividir horizontalmente", func() -> void: controlador.dividir_habitacion(sid, true))
				_add_accion("Fusionar con contigua", func() -> void: controlador.fusionar_con_contigua(sid))
				_add_accion("Duplicar habitación", func() -> void: controlador.duplicar_habitacion(sid))
				_add_accion("Rotar 90°", func() -> void: controlador.rotar_habitacion_90(sid))
				_add_accion("Marcar patio interior", func() -> void: controlador.configurar_habitacion(sid, "patio_interior", "Patio interior"))
				_add_accion("Eliminar habitación", func() -> void: controlador.eliminar_habitacion(sid))
		"techo":
			for t: Dictionary in controlador.doc.get("techumbres", []):
				if str(t.get("id", "")) == sid:
					_add_etiqueta("%s · %.0f° · Alero %.2f m · %s" % [str(t["tipo"]), float(t["pendiente_deg"]), float(t["alero"]), str(t["material"])])
					var r1 := HBoxContainer.new()
					r1.add_child(_boton_chico("Pend −5°", func() -> void: controlador.editar_techo(sid, {"pendiente_deg": maxf(4.0, float(t["pendiente_deg"]) - 5.0)})))
					r1.add_child(_boton_chico("Pend +5°", func() -> void: controlador.editar_techo(sid, {"pendiente_deg": minf(50.0, float(t["pendiente_deg"]) + 5.0)})))
					_cont_opciones.add_child(r1)
					var r2 := HBoxContainer.new()
					r2.add_child(_boton_chico("Alero −", func() -> void: controlador.editar_techo(sid, {"alero": maxf(0.0, float(t["alero"]) - 0.10)})))
					r2.add_child(_boton_chico("Alero +", func() -> void: controlador.editar_techo(sid, {"alero": minf(1.2, float(t["alero"]) + 0.10)})))
					r2.add_child(_boton_chico("Rotar 90°", func() -> void: controlador.editar_techo(sid, {"orientacion": fposmod(float(t["orientacion"]) + PI * 0.5, TAU)})))
					_cont_opciones.add_child(r2)
					_add_accion("Duplicar techo", func() -> void: controlador.duplicar_techo(sid))
					_add_accion("Eliminar techo", func() -> void: controlador.eliminar_elemento("techo", sid))
					break
		"elemento_ext":
			for el_i: Dictionary in controlador.doc.get("exterior", {}).get("elementos", []):
				if str(el_i.get("id", "")) == sid:
					_add_etiqueta("%s · %.1f × %.1f m" % [str(el_i.get("nombre", el_i.get("tipo", "Elemento"))), float(el_i.get("ancho", 1.0)), float(el_i.get("largo", 1.0))])
					_add_etiqueta("Arrastra para mover la decoración")
					_add_accion("Rotar −45° (Q)", func() -> void: controlador.rotar_elemento_exterior(sid, -PI * 0.25))
					_add_accion("Rotar 45° (R)", func() -> void: controlador.rotar_elemento_exterior(sid, PI * 0.25))
					_add_accion("Rotar 90°", func() -> void: controlador.rotar_elemento_exterior(sid, PI * 0.5))
					_add_accion("Duplicar decoración", func() -> void: controlador.duplicar_elemento_exterior(sid))
					_add_accion("Eliminar decoración", func() -> void: controlador.eliminar_elemento("elemento_ext", sid))
					break


func actualizar_lista_planos(lista: Array[Dictionary]) -> void:
	_lista_planos = lista
	if controlador != null and str(controlador.categoria) == "PLANOS":
		_poblar_opciones()


func _contexto() -> String:
	return "%d/%d/%s" % [controlador.nivel_activo, controlador.doc.get("plantas", []).size(), controlador.modo_vista_realista]


func _refrescar() -> void:
	if controlador == null:
		return
	var r: Dictionary = controlador.obtener_resumen_ui()
	_lbl_piso.text = "Piso %d/%d" % [int(r["nivel_activo"]) + 1, int(r["n_plantas"])]
	_lbl_info.text = "Construido: %.1f m² · %d hab.\nÁrea: %.0f m² (%.1f×%.1f m)" % [
		float(r["area_construida"]), int(r["n_habitaciones"]),
		float(r["area_parcela"]), (r["dims_parcela"] as Vector2).x, (r["dims_parcela"] as Vector2).y
	]
	var med := str(r["medida"])
	var msg := str(r["mensaje"])
	_lbl_medida.text = med if not med.is_empty() else msg
	_lbl_medida.add_theme_color_override("font_color", Estilo.SOL if (bool(r["valido"]) and str(r.get("nivel_mensaje", "info")) != "error") else Estilo.PELIGRO)
	_lbl_instruccion.text = str(r.get("instruccion", ""))
	if _btn_undo != null:
		_btn_undo.disabled = not bool(r["puede_deshacer"])
	if _btn_redo != null:
		_btn_redo.disabled = not bool(r["puede_rehacer"])
	if _btn_techo != null:
		var mt := str(controlador.modo_techo)
		_btn_techo.text = "Techo: Vis" if mt == "visible" else ("Techo: Tr" if mt == "semitransparente" else "Techo: Ocu")
	if _btn_muros != null:
		var mm := str(controlador.modo_paredes)
		_btn_muros.text = "Muros: Comp" if mm == "completas" else ("Muros: Rec" if mm == "recortadas" else "Muros: Tr")
	if _btn_sup != null:
		_btn_sup.set_pressed_no_signal(bool(controlador.camara_superior_activa))
	if _btn_solo_piso != null:
		_btn_solo_piso.set_pressed_no_signal(bool(controlador.solo_planta_activa))
	if _btn_grid != null:
		_btn_grid.set_pressed_no_signal(bool(controlador.mostrar_grid))
	if _btn_snap != null:
		_btn_snap.set_pressed_no_signal(bool(controlador.activar_grid))
	if _btn_realista != null:
		_btn_realista.set_pressed_no_signal(bool(controlador.modo_vista_realista))
	if _btn_debug != null:
		_btn_debug.set_pressed_no_signal(bool(controlador.mostrar_debug_geometria))
	for ck: String in _botones_cat:
		(_botones_cat[ck] as Button).button_pressed = (ck == str(controlador.categoria))
	var sel_k := "%s:%s" % [str(controlador.seleccion.get("tipo", "")), str(controlador.seleccion.get("id", ""))]
	if sel_k != _ultima_sel_clave or str(controlador.categoria) != _ultima_cat or _contexto() != _ultimo_contexto:
		_poblar_opciones()


func _boton_chico(texto: String, cb: Callable, min_w := 0) -> Button:
	var b := Button.new()
	b.text = texto
	b.add_theme_font_size_override("font_size", 12)
	b.custom_minimum_size = Vector2(min_w, 26)
	b.pressed.connect(cb)
	return b


func _boton_toggle(texto: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 26)
	b.toggled.connect(cb)
	return b


func _add_sub(texto: String, clave: String) -> void:
	var b := _boton_chico(texto, func() -> void:
		controlador.cancelar_operacion()
		controlador.subherramienta = clave
		controlador._actualizar_handles()
		_poblar_opciones()
		_refrescar()
	)
	b.toggle_mode = true
	b.set_pressed_no_signal(controlador.subherramienta == clave)
	_cont_opciones.add_child(b)


func _add_accion(texto: String, cb: Callable) -> void:
	_cont_opciones.add_child(_boton_chico(texto, cb))


func _add_etiqueta(texto: String) -> void:
	var l := Label.new()
	l.text = texto
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Estilo.NIEBLA)
	_cont_opciones.add_child(l)


func _add_color_btn(texto: String, color: Color, cb: Callable) -> void:
	var h := HBoxContainer.new()
	var swatch := ColorRect.new()
	swatch.color = Color(color.r, color.g, color.b, 1.0)
	swatch.custom_minimum_size = Vector2(18, 18)
	h.add_child(swatch)
	var b := _boton_chico(texto, cb)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	_cont_opciones.add_child(h)
