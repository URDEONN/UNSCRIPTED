extends CanvasLayer
## Interfaz modular del constructor arquitectónico 02E-C.
##
## Respeta la estética de UNSCRIPTED (glassmorphism oscuro, gris sobrio,
## acento amarillo `SOL`, sin verde, dimensiones estables y sin superponer
## la barra principal cuando está cerrada).

const Estilo = preload("res://ui/estilo_comarca.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")

const CATEGORIAS := [
	["PARCELA", "Parcela"],
	["CIMIENTOS", "Cimientos"],
	["PAREDES", "Paredes"],
	["HABITACIONES", "Habitaciones"],
	["SUELOS", "Suelos"],
	["PUERTAS", "Puertas"],
	["VENTANAS", "Ventanas"],
	["ESCALERAS", "Escaleras"],
	["TECHOS", "Techos"],
	["EXTERIOR", "Exterior"],
	["PINTURA", "Pintura"],
	["PLANOS", "Planos"],
	["DEMOLICION", "Demoler"],
]

signal solicitud_cerrar()
signal solicitud_guardar_plano(nombre: String)
signal solicitud_cargar_plano(ruta: String)
signal solicitud_vista_superior()
signal solicitud_cargar_demos()

var controlador: Node = null
var _panel_sup := PanelContainer.new()
var _panel_izq := PanelContainer.new()
var _panel_der := PanelContainer.new()
var _lbl_info := Label.new()
var _lbl_medida := Label.new()
var _lbl_piso := Label.new()
var _cont_opciones := VBoxContainer.new()
var _botones_cat: Dictionary = {}
var _btn_undo: Button = null
var _btn_redo: Button = null
var _btn_techo: Button = null
var _btn_grid: Button = null
var _btn_snap: Button = null
var _btn_recorte: Button = null
var _lista_planos: Array[Dictionary] = []
var _tema: Theme


func _init() -> void:
	name = "InterfazArquitectura02E"
	layer = 18


func montar(ctrl: Node) -> void:
	controlador = ctrl
	_tema = Estilo.tema(true)
	_construir_barra_superior()
	_construir_panel_categorias()
	_construir_panel_opciones()
	if controlador.has_signal("estado_cambiado"):
		controlador.connect("estado_cambiado", _refrescar)
	if controlador.has_signal("cancelacion_solicitada"):
		controlador.connect("cancelacion_solicitada", func() -> void: solicitud_cerrar.emit())
	_refrescar()


func _construir_barra_superior() -> void:
	_panel_sup.theme = _tema
	_panel_sup.add_theme_stylebox_override("panel", Estilo.panel(12, 8, 12))
	_panel_sup.anchor_left = 0.0
	_panel_sup.anchor_right = 1.0
	_panel_sup.offset_left = 12.0
	_panel_sup.offset_right = -12.0
	_panel_sup.offset_top = 10.0
	_panel_sup.offset_bottom = 58.0
	add_child(_panel_sup)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_panel_sup.add_child(h)

	var titulo := Estilo.rotulo("CONSTRUCTOR ARQUITECTÓNICO", 20)
	titulo.add_theme_color_override("font_color", Estilo.SOL)
	h.add_child(titulo)

	var sep := VSeparator.new()
	h.add_child(sep)

	var btn_bajar := _boton_chico("Piso -", func() -> void: controlador.fijar_nivel_activo(controlador.nivel_activo - 1))
	_lbl_piso.custom_minimum_size = Vector2(72, 0)
	_lbl_piso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn_subir := _boton_chico("Piso +", func() -> void: controlador.fijar_nivel_activo(controlador.nivel_activo + 1))
	var btn_nuevo_piso := _boton_chico("+ Planta", func() -> void: controlador.agregar_planta(false))
	var btn_copiar_piso := _boton_chico("Copiar piso", func() -> void: controlador.agregar_planta(true))
	h.add_child(btn_bajar)
	h.add_child(_lbl_piso)
	h.add_child(btn_subir)
	h.add_child(btn_nuevo_piso)
	h.add_child(btn_copiar_piso)

	h.add_child(VSeparator.new())

	_btn_techo = _boton_toggle("Techo", func(on: bool) -> void: controlador.fijar_mostrar_techo(on))
	_btn_recorte = _boton_toggle("Recortar muros", func(on: bool) -> void: controlador.fijar_modo_paredes("recortadas" if on else "completas"))
	_btn_grid = _boton_toggle("Grid", func(on: bool) -> void: controlador.fijar_grid(on, -1.0, controlador.activar_grid))
	_btn_snap = _boton_toggle("Ajuste", func(on: bool) -> void: controlador.fijar_grid(controlador.mostrar_grid, -1.0, on))
	var btn_sup := _boton_chico("Vista sup.", func() -> void: solicitud_vista_superior.emit())
	h.add_child(_btn_techo)
	h.add_child(_btn_recorte)
	h.add_child(_btn_grid)
	h.add_child(_btn_snap)
	h.add_child(btn_sup)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)

	_btn_undo = _boton_chico("Deshacer", func() -> void: controlador.deshacer())
	_btn_redo = _boton_chico("Rehacer", func() -> void: controlador.rehacer())
	var btn_cerrar := _boton_chico("Cerrar", func() -> void: solicitud_cerrar.emit())
	Estilo.principal(btn_cerrar)
	h.add_child(_btn_undo)
	h.add_child(_btn_redo)
	h.add_child(btn_cerrar)


func _construir_panel_categorias() -> void:
	_panel_izq.theme = _tema
	_panel_izq.add_theme_stylebox_override("panel", Estilo.panel(8, 10, 12))
	_panel_izq.offset_left = 12.0
	_panel_izq.offset_top = 68.0
	_panel_izq.offset_right = 166.0
	_panel_izq.offset_bottom = 610.0
	add_child(_panel_izq)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_izq.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	scroll.add_child(v)

	for par: Array in CATEGORIAS:
		var clave: String = par[0]
		var nombre: String = par[1]
		var b := Button.new()
		b.text = nombre
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 32)
		b.pressed.connect(func() -> void:
			controlador.categoria = clave
			controlador.subherramienta = "recta"
			_poblar_opciones()
			_refrescar()
		)
		v.add_child(b)
		_botones_cat[clave] = b


func _construir_panel_opciones() -> void:
	_panel_der.theme = _tema
	_panel_der.add_theme_stylebox_override("panel", Estilo.panel(10, 10, 12))
	_panel_der.anchor_left = 1.0
	_panel_der.anchor_right = 1.0
	_panel_der.offset_left = -268.0
	_panel_der.offset_right = -12.0
	_panel_der.offset_top = 68.0
	_panel_der.offset_bottom = 610.0
	add_child(_panel_der)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel_der.add_child(v)

	_lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_info.add_theme_font_size_override("font_size", 13)
	_lbl_info.add_theme_color_override("font_color", Estilo.NIEBLA)
	v.add_child(_lbl_info)

	_lbl_medida.add_theme_color_override("font_color", Estilo.SOL)
	_lbl_medida.add_theme_font_size_override("font_size", 13)
	v.add_child(_lbl_medida)

	v.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_cont_opciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cont_opciones.add_theme_constant_override("separation", 6)
	scroll.add_child(_cont_opciones)
	_poblar_opciones()


func _poblar_opciones() -> void:
	for ch: Node in _cont_opciones.get_children():
		ch.queue_free()
	if controlador == null:
		return
	var cat: String = str(controlador.categoria)
	_cont_opciones.add_child(Estilo.rotulo(cat, 17))

	match cat:
		"PARCELA":
			_add_sub("Poligonal", "poligonal")
			_add_sub("Acceso peatonal", "acceso")
			_add_sub("Acceso vehicular", "acceso_vehicular")
			_add_accion("Ampliar 16×20 m", func() -> void: controlador.nueva_parcela_rect(controlador.doc["parcela"]["origen_mundo"], 16.0, 20.0))
			_add_accion("Parcela grande 22×26 m", func() -> void: controlador.nueva_parcela_rect(controlador.doc["parcela"]["origen_mundo"], 22.0, 26.0))
		"CIMIENTOS":
			var c_base: float = float(controlador.doc.get("parcela", {}).get("cota_base", 0.0))
			_add_accion("Subir base +0.25 m", func() -> void: controlador.fijar_cota_base(c_base + 0.25))
			_add_accion("Bajar base -0.25 m", func() -> void: controlador.fijar_cota_base(c_base - 0.25))
			_add_accion("Cimiento alto (0.8 m)", func() -> void: controlador.fijar_cota_base(c_base, 0.80))
			_add_accion("Cimiento estándar (0.35 m)", func() -> void: controlador.fijar_cota_base(c_base, 0.35))
		"PAREDES":
			_add_sub("Recta", "recta")
			_add_sub("Polilínea", "polilinea")
			_add_sub("Rectángulo", "rectangulo")
			_add_sub("Polígono cerrado", "poligono")
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Cuadrícula:")
			for g: float in [0.25, 0.50, 1.0]:
				_add_accion("%.2f m" % g, func() -> void: controlador.fijar_grid(controlador.mostrar_grid, g, true))
			_add_accion("Libre", func() -> void: controlador.fijar_grid(controlador.mostrar_grid, 0.01, false))
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Material exterior:")
			for mk: String in Materiales.MATERIALES_MURO:
				var def: Dictionary = Materiales.MATERIALES_MURO[mk]
				_add_color_btn(str(def["nombre"]), def["color"], func() -> void:
					controlador.mat_muro_ext = mk
					controlador.color_muro_ext = def["color"]
				)
		"HABITACIONES":
			_add_etiqueta("Asignar categoría al clic:")
			for ck: String in Datos.CATEGORIAS_HABITACION:
				var cn: String = str(Datos.NOMBRES_CATEGORIA[ck])
				_add_accion(cn, func() -> void: controlador.categoria_hab_act = ck)
		"SUELOS":
			_add_sub("Rellenar habitación", "relleno")
			_add_sub("Dibujar polígono", "poligono")
			_add_etiqueta("Material suelo:")
			for sk: String in Materiales.MATERIALES_SUELO:
				var ds: Dictionary = Materiales.MATERIALES_SUELO[sk]
				_add_color_btn(str(ds["nombre"]), ds["color"], func() -> void: controlador.mat_suelo_act = sk)
		"PUERTAS":
			_add_etiqueta("Tipo de puerta:")
			for pk: String in Datos.TIPOS_PUERTA:
				var dp: Dictionary = Datos.TIPOS_PUERTA[pk]
				_add_accion(str(dp["nombre"]), func() -> void: controlador.tipo_puerta_act = pk)
		"VENTANAS":
			_add_etiqueta("Tipo de ventana:")
			for vk: String in Datos.TIPOS_VENTANA:
				var dv: Dictionary = Datos.TIPOS_VENTANA[vk]
				_add_accion(str(dv["nombre"]), func() -> void: controlador.tipo_ventana_act = vk)
		"ESCALERAS":
			_add_etiqueta("Tipo de escalera (R rota):")
			for ek: String in Datos.TIPOS_ESCALERA:
				var de: Dictionary = Datos.TIPOS_ESCALERA[ek]
				_add_accion(str(de["nombre"]), func() -> void: controlador.tipo_escalera_act = ek)
		"TECHOS":
			_add_sub("Automático", "auto")
			_add_sub("Manual poligonal", "manual")
			_add_etiqueta("Tipo cubierta:")
			for tk: String in Datos.TIPOS_TECHO:
				var dt: Dictionary = Datos.TIPOS_TECHO[tk]
				_add_accion(str(dt["nombre"]), func() -> void: controlador.tipo_techo_act = tk)
			_add_etiqueta("Material cubierta:")
			for tmk: String in Materiales.MATERIALES_TECHO:
				var dtm: Dictionary = Materiales.MATERIALES_TECHO[tmk]
				_add_color_btn(str(dtm["nombre"]), dtm["color"], func() -> void:
					controlador.mat_techo_act = tmk
					controlador.color_techo_act = dtm["color"]
				)
			_add_accion("Generar techo ahora", func() -> void: controlador.generar_techo_automatico())
		"EXTERIOR":
			_add_sub("Elemento", "elemento")
			_add_sub("Superficie patio", "superficie")
			_add_etiqueta("Elementos de patio:")
			for exk: String in Datos.TIPOS_ELEMENTO_EXT:
				var dex: Dictionary = Datos.TIPOS_ELEMENTO_EXT[exk]
				_add_accion(str(dex["nombre"]), func() -> void:
					controlador.subherramienta = "elemento"
					controlador.tipo_ext_act = exk
				)
			_add_etiqueta("Superficie exterior:")
			for smk: String in Materiales.MATERIALES_EXTERIOR:
				var dsm: Dictionary = Materiales.MATERIALES_EXTERIOR[smk]
				_add_color_btn(str(dsm["nombre"]), dsm["color"], func() -> void:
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
			_add_etiqueta("Acabado individual:")
			for mk2: String in Materiales.MATERIALES_MURO:
				var dm2: Dictionary = Materiales.MATERIALES_MURO[mk2]
				_add_color_btn(str(dm2["nombre"]), dm2["color"], func() -> void:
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
				var fila := VBoxContainer.new()
				if pl_info.has("miniatura") and pl_info["miniatura"] is Texture2D:
					var tr := TextureRect.new()
					tr.texture = pl_info["miniatura"]
					tr.custom_minimum_size = Vector2(200, 110)
					tr.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
					tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					fila.add_child(tr)
				var b_pl := _boton_chico("%s (%.0f m²)" % [pl_info.get("nombre", "Plano"), float(pl_info.get("superficie_m2", 0.0))], func() -> void:
					solicitud_cargar_plano.emit(str(pl_info.get("ruta", "")))
				)
				fila.add_child(b_pl)
				_cont_opciones.add_child(fila)
		"DEMOLICION":
			_add_etiqueta("Haz clic sobre paredes o aberturas para eliminarlas. Usa Ctrl+Z para deshacer.")
			_add_accion("Eliminar selección actual", func() -> void: controlador.eliminar_seleccion())


func actualizar_lista_planos(lista: Array[Dictionary]) -> void:
	_lista_planos = lista
	if controlador != null and str(controlador.categoria) == "PLANOS":
		_poblar_opciones()


func _refrescar() -> void:
	if controlador == null:
		return
	var r: Dictionary = controlador.obtener_resumen_ui()
	_lbl_piso.text = "Piso %d/%d" % [int(r["nivel_activo"]) + 1, int(r["n_plantas"])]
	_lbl_info.text = "Parcela: %.1f m² (%.1f×%.1f m)\nConstruido: %.1f m² · %d hab." % [
		float(r["area_parcela"]), (r["dims_parcela"] as Vector2).x, (r["dims_parcela"] as Vector2).y,
		float(r["area_construida"]), int(r["n_habitaciones"])
	]
	var med := str(r["medida"])
	var msg := str(r["mensaje"])
	_lbl_medida.text = med if not med.is_empty() else msg
	_lbl_medida.add_theme_color_override("font_color", Estilo.SOL if bool(r["valido"]) else Estilo.PELIGRO)
	if _btn_undo != null:
		_btn_undo.disabled = not bool(r["puede_deshacer"])
	if _btn_redo != null:
		_btn_redo.disabled = not bool(r["puede_rehacer"])
	if _btn_techo != null:
		_btn_techo.button_pressed = bool(controlador.mostrar_techo)
	if _btn_grid != null:
		_btn_grid.button_pressed = bool(controlador.mostrar_grid)
	if _btn_snap != null:
		_btn_snap.button_pressed = bool(controlador.activar_grid)
	if _btn_recorte != null:
		_btn_recorte.button_pressed = str(controlador.modo_paredes) == "recortadas"
	for ck: String in _botones_cat:
		(_botones_cat[ck] as Button).button_pressed = (ck == str(controlador.categoria))


func _boton_chico(texto: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0, 30)
	b.pressed.connect(cb)
	return b


func _boton_toggle(texto: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 30)
	b.toggled.connect(cb)
	return b


func _add_sub(texto: String, clave: String) -> void:
	var b := _boton_chico(texto, func() -> void: controlador.subherramienta = clave)
	_cont_opciones.add_child(b)


func _add_accion(texto: String, cb: Callable) -> void:
	_cont_opciones.add_child(_boton_chico(texto, cb))


func _add_etiqueta(texto: String) -> void:
	var l := Label.new()
	l.text = texto
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 12)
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
