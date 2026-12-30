extends CanvasLayer
## Interfaz contextual Builder V2 del constructor arquitectónico (Sprint 02E.1-C).
##
## Estética original de UNSCRIPTED: glassmorphism oscuro, gris sobrio, acento amarillo SOL,
## sin verde, dimensiones responsivas en 1280×720, 1600×900 y 1920×1080.

const Estilo = preload("res://ui/estilo_comarca.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")

const GRUPOS_CAT := [
	["CONSTRUIR", [["PAREDES", "Paredes"], ["HABITACIONES", "Habitaciones"], ["CIMIENTOS", "Cimientos"]]],
	["ABERTURAS", [["PUERTAS", "Puertas"], ["VENTANAS", "Ventanas"]]],
	["ACABADOS", [["SUELOS", "Suelos"], ["PINTURA", "Pintura"]]],
	["ESTRUCTURA", [["ESCALERAS", "Escaleras"], ["TECHOS", "Techos"]]],
	["EXTERIOR", [["EXTERIOR", "Patio y ext."]]],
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

var _panel_sup := PanelContainer.new()
var _panel_izq := PanelContainer.new()
var _panel_der := PanelContainer.new()
var _panel_inf := PanelContainer.new()
var _lbl_info := Label.new()
var _lbl_medida := Label.new()
var _lbl_piso := Label.new()
var _lbl_instruccion := Label.new()
var _cont_opciones := VBoxContainer.new()
var _botones_cat: Dictionary = {}
var _btn_undo: Button = null
var _btn_redo: Button = null
var _btn_techo: Button = null
var _btn_grid: Button = null
var _btn_snap: Button = null
var _btn_recorte: Button = null
var _btn_realista: Button = null
var _btn_debug: Button = null
var _lista_planos: Array[Dictionary] = []
var _tema: Theme
var _ultima_sel_clave := ""
var _ultima_cat := ""


func _init() -> void:
	name = "InterfazArquitectura02E"
	layer = 18


func montar(ctrl: Node) -> void:
	controlador = ctrl
	_tema = Estilo.tema(true)
	_construir_barra_superior()
	_construir_panel_categorias()
	_construir_panel_opciones()
	_construir_barra_inferior()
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


func _construir_barra_superior() -> void:
	_panel_sup.theme = _tema
	_panel_sup.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_sup.add_theme_stylebox_override("panel", Estilo.panel(10, 6, 10))
	_panel_sup.anchor_left = 0.0
	_panel_sup.anchor_right = 1.0
	_panel_sup.offset_left = 10.0
	_panel_sup.offset_right = -10.0
	_panel_sup.offset_top = 8.0
	_panel_sup.offset_bottom = 52.0
	add_child(_panel_sup)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	_panel_sup.add_child(h)

	var titulo := Estilo.rotulo("BUILDER V2", 17)
	titulo.add_theme_color_override("font_color", Estilo.SOL)
	h.add_child(titulo)
	h.add_child(VSeparator.new())

	h.add_child(_boton_chico("−", func() -> void: controlador.fijar_nivel_activo(controlador.nivel_activo - 1), 26))
	_lbl_piso.custom_minimum_size = Vector2(56, 0)
	_lbl_piso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(_lbl_piso)
	h.add_child(_boton_chico("+", func() -> void: controlador.fijar_nivel_activo(controlador.nivel_activo + 1), 26))
	h.add_child(_boton_chico("+Piso", func() -> void: controlador.agregar_planta(false)))
	h.add_child(_boton_chico("Copiar", func() -> void: controlador.agregar_planta(true)))
	h.add_child(VSeparator.new())

	_btn_techo = _boton_toggle("Techo", func(on: bool) -> void: controlador.fijar_mostrar_techo(on))
	_btn_recorte = _boton_toggle("Recorte", func(on: bool) -> void: controlador.fijar_modo_paredes("recortadas" if on else "completas"))
	_btn_grid = _boton_toggle("Grid", func(on: bool) -> void: controlador.fijar_grid(on, -1.0, controlador.activar_grid))
	_btn_snap = _boton_toggle("Snap", func(on: bool) -> void: controlador.fijar_grid(controlador.mostrar_grid, -1.0, on))
	_btn_realista = _boton_toggle("Realista", func(on: bool) -> void:
		controlador.fijar_vista_realista(on)
		solicitud_vista_realista.emit(on)
	)
	_btn_debug = _boton_toggle("Debug", func(on: bool) -> void: controlador.fijar_debug_geometria(on))
	h.add_child(_btn_techo)
	h.add_child(_btn_recorte)
	h.add_child(_btn_grid)
	h.add_child(_btn_snap)
	h.add_child(_btn_realista)
	h.add_child(_btn_debug)
	h.add_child(_boton_chico("Centrar", func() -> void: solicitud_centrar.emit()))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)

	_btn_undo = _boton_chico("↶", func() -> void: controlador.deshacer(), 30)
	_btn_undo.tooltip_text = "Deshacer (Ctrl+Z)"
	_btn_redo = _boton_chico("↷", func() -> void: controlador.rehacer(), 30)
	_btn_redo.tooltip_text = "Rehacer (Ctrl+Y)"
	var btn_confirmar := _boton_chico("Confirmar", func() -> void: solicitud_confirmar.emit())
	Estilo.principal(btn_confirmar)
	var btn_salir := _boton_chico("Salir", func() -> void: solicitud_cerrar.emit())
	h.add_child(_btn_undo)
	h.add_child(_btn_redo)
	h.add_child(btn_confirmar)
	h.add_child(btn_salir)


func _construir_panel_categorias() -> void:
	_panel_izq.theme = _tema
	_panel_izq.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_izq.add_theme_stylebox_override("panel", Estilo.panel(8, 8, 12))
	_panel_izq.anchor_top = 0.0
	_panel_izq.anchor_bottom = 1.0
	_panel_izq.offset_left = 10.0
	_panel_izq.offset_right = 158.0
	_panel_izq.offset_top = 60.0
	_panel_izq.offset_bottom = -54.0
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
			b.toggle_mode = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 29)
			b.pressed.connect(func() -> void:
				controlador.categoria = clave
				match clave:
					"HABITACIONES": controlador.subherramienta = "crear_rect"
					"SUELOS": controlador.subherramienta = "habitacion"
					"PAREDES": controlador.subherramienta = "recta"
					"TECHOS": controlador.subherramienta = "auto"
					"EXTERIOR": controlador.subherramienta = "elemento"
					"PINTURA": controlador.subherramienta = "exterior"
					_: controlador.subherramienta = ""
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
	_panel_der.offset_left = -272.0
	_panel_der.offset_right = -10.0
	_panel_der.offset_top = 60.0
	_panel_der.offset_bottom = -54.0
	add_child(_panel_der)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel_der.add_child(v)

	_lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_info.add_theme_font_size_override("font_size", 12)
	_lbl_info.add_theme_color_override("font_color", Estilo.NIEBLA)
	v.add_child(_lbl_info)

	_lbl_medida.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_medida.add_theme_color_override("font_color", Estilo.SOL)
	_lbl_medida.add_theme_font_size_override("font_size", 12)
	v.add_child(_lbl_medida)

	v.add_child(HSeparator.new())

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
	_panel_inf.offset_left = -330.0
	_panel_inf.offset_right = 330.0
	_panel_inf.offset_top = -44.0
	_panel_inf.offset_bottom = -8.0
	add_child(_panel_inf)

	_lbl_instruccion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_instruccion.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_instruccion.add_theme_font_size_override("font_size", 12)
	_lbl_instruccion.add_theme_color_override("font_color", Estilo.PAPEL)
	_panel_inf.add_child(_lbl_instruccion)


func _poblar_opciones() -> void:
	for ch: Node in _cont_opciones.get_children():
		ch.queue_free()
	if controlador == null:
		return

	# Si está en Vista Realista, mostrar selector de ambiente (Día / Atardecer / Noche)
	if bool(controlador.modo_vista_realista):
		_cont_opciones.add_child(Estilo.rotulo("VISTA REALISTA", 16))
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

	# Inspector contextual cuando hay un elemento seleccionado
	if not sel.is_empty() and cat in ["SELECCIONAR", "HABITACIONES", "PUERTAS", "VENTANAS", "PAREDES"]:
		_poblar_inspector_seleccion(sel)
		_cont_opciones.add_child(HSeparator.new())

	_cont_opciones.add_child(Estilo.rotulo(cat, 16))

	match cat:
		"SELECCIONAR":
			_add_etiqueta("Haz clic en cualquier pared, puerta, ventana o habitación para editar sus propiedades o arrastrar sus manejadores.")
		"CIMIENTOS":
			var c_base: float = float(controlador.doc.get("parcela", {}).get("cota_base", 0.0))
			_add_accion("Subir base +0.25 m", func() -> void: controlador.fijar_cota_base(c_base + 0.25))
			_add_accion("Bajar base -0.25 m", func() -> void: controlador.fijar_cota_base(c_base - 0.25))
			_add_accion("Cimiento alto (0.80 m)", func() -> void: controlador.fijar_cota_base(c_base, 0.80))
			_add_accion("Cimiento estándar (0.35 m)", func() -> void: controlador.fijar_cota_base(c_base, 0.35))
			if mostrar_area_trabajo_virtual:
				_cont_opciones.add_child(HSeparator.new())
				_add_etiqueta("Área de trabajo virtual (modo aislado):")
				_add_accion("16 × 20 m", func() -> void: controlador.nueva_parcela_rect(controlador.doc["parcela"]["origen_mundo"], 16.0, 20.0))
				_add_accion("22 × 26 m", func() -> void: controlador.nueva_parcela_rect(controlador.doc["parcela"]["origen_mundo"], 22.0, 26.0))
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
			_add_sub("Recta (arrastre/clic)", "recta")
			_add_sub("Polilínea continua", "polilinea")
			_add_sub("Rectángulo (4 muros)", "rectangulo")
			_add_sub("Polígono cerrado", "poligono")
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Cuadrícula:")
			var g_row := HBoxContainer.new()
			for g: float in [0.25, 0.50, 1.0]:
				var gb := _boton_chico("%.2f" % g, func() -> void: controlador.fijar_grid(controlador.mostrar_grid, g, true))
				gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g_row.add_child(gb)
			var bl := _boton_chico("Libre", func() -> void: controlador.fijar_grid(controlador.mostrar_grid, 0.01, false))
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_row.add_child(bl)
			_cont_opciones.add_child(g_row)
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Material exterior:")
			for mk: String in Materiales.MATERIALES_MURO:
				var def: Dictionary = Materiales.MATERIALES_MURO[mk]
				_add_color_btn(str(def["nombre"]), def["color"], func() -> void:
					controlador.mat_muro_ext = mk
					controlador.color_muro_ext = def["color"]
				)
		"HABITACIONES":
			_add_sub("Crear rectangular", "crear_rect")
			_add_sub("Crear cuadrada", "crear_cuadrado")
			_add_sub("Crear poligonal", "poligono")
			_add_sub("Editar habitación", "editar")
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Categoría funcional (NPC):")
			for ck: String in Datos.CATEGORIAS_HABITACION:
				var cn: String = str(Datos.NOMBRES_CATEGORIA[ck])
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
			_cont_opciones.add_child(HSeparator.new())
			_add_etiqueta("Acabado (sin superposición):")
			for sk: String in Materiales.MATERIALES_SUELO:
				var ds: Dictionary = Materiales.MATERIALES_SUELO[sk]
				_add_color_btn(str(ds["nombre"]), ds["color"], func() -> void: controlador.mat_suelo_act = sk)
		"PUERTAS":
			_add_accion("Invertir apertura (R)", func() -> void:
				controlador.invertir_puerta_act = not bool(controlador.invertir_puerta_act)
				if str(controlador.seleccion.get("tipo", "")) == "abertura":
					controlador.invertir_abertura(str(controlador.seleccion["id"]))
			)
			for pk: String in Datos.TIPOS_PUERTA:
				var dp: Dictionary = Datos.TIPOS_PUERTA[pk]
				_add_accion(str(dp["nombre"]), func() -> void: controlador.tipo_puerta_act = pk)
		"VENTANAS":
			for vk: String in Datos.TIPOS_VENTANA:
				var dv: Dictionary = Datos.TIPOS_VENTANA[vk]
				_add_accion(str(dv["nombre"]), func() -> void: controlador.tipo_ventana_act = vk)
		"ESCALERAS":
			_add_etiqueta("Pulsa R para rotar 45°:")
			for ek: String in Datos.TIPOS_ESCALERA:
				var de: Dictionary = Datos.TIPOS_ESCALERA[ek]
				_add_accion(str(de["nombre"]), func() -> void: controlador.tipo_escalera_act = ek)
		"TECHOS":
			_add_sub("Automático por alas", "auto")
			_add_sub("Manual poligonal", "manual")
			for tk: String in Datos.TIPOS_TECHO:
				var dt: Dictionary = Datos.TIPOS_TECHO[tk]
				_add_accion(str(dt["nombre"]), func() -> void: controlador.tipo_techo_act = tk)
			for tmk: String in Materiales.MATERIALES_TECHO:
				var dtm: Dictionary = Materiales.MATERIALES_TECHO[tmk]
				_add_color_btn(str(dtm["nombre"]), dtm["color"], func() -> void:
					controlador.mat_techo_act = tmk
					controlador.color_techo_act = dtm["color"]
				)
			var btn_gen := _boton_chico("Generar cubierta ahora", func() -> void: controlador.generar_techo_automatico())
			Estilo.principal(btn_gen)
			_cont_opciones.add_child(btn_gen)
		"EXTERIOR":
			_add_sub("Elemento de patio", "elemento")
			_add_sub("Superficie exterior", "superficie")
			for exk: String in Datos.TIPOS_ELEMENTO_EXT:
				var dex: Dictionary = Datos.TIPOS_ELEMENTO_EXT[exk]
				_add_accion(str(dex["nombre"]), func() -> void:
					controlador.subherramienta = "elemento"
					controlador.tipo_ext_act = exk
				)
			_add_etiqueta("Superficies:")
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
			_add_etiqueta("Revestimiento individual:")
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
					tr.custom_minimum_size = Vector2(210, 108)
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


func _poblar_inspector_seleccion(sel: Dictionary) -> void:
	var tipo := str(sel.get("tipo", ""))
	var sid := str(sel.get("id", ""))
	_cont_opciones.add_child(Estilo.rotulo("SELECCIÓN · " + tipo.to_upper(), 14))
	match tipo:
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


func actualizar_lista_planos(lista: Array[Dictionary]) -> void:
	_lista_planos = lista
	if controlador != null and str(controlador.categoria) == "PLANOS":
		_poblar_opciones()


func _refrescar() -> void:
	if controlador == null:
		return
	var r: Dictionary = controlador.obtener_resumen_ui()
	_lbl_piso.text = "Piso %d/%d" % [int(r["nivel_activo"]) + 1, int(r["n_plantas"])]
	_lbl_info.text = "Construido: %.1f m² · %d hab.\nÁrea trabajo: %.0f m² (%.1f×%.1f m)" % [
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
		_btn_techo.button_pressed = bool(controlador.mostrar_techo)
	if _btn_grid != null:
		_btn_grid.button_pressed = bool(controlador.mostrar_grid)
	if _btn_snap != null:
		_btn_snap.button_pressed = bool(controlador.activar_grid)
	if _btn_recorte != null:
		_btn_recorte.button_pressed = str(controlador.modo_paredes) == "recortadas"
	if _btn_realista != null:
		_btn_realista.button_pressed = bool(controlador.modo_vista_realista)
	if _btn_debug != null:
		_btn_debug.button_pressed = bool(controlador.mostrar_debug_geometria)
	for ck: String in _botones_cat:
		(_botones_cat[ck] as Button).button_pressed = (ck == str(controlador.categoria))
	var sel_k := "%s:%s" % [str(controlador.seleccion.get("tipo", "")), str(controlador.seleccion.get("id", ""))]
	if sel_k != _ultima_sel_clave or str(controlador.categoria) != _ultima_cat:
		_poblar_opciones()


func _boton_chico(texto: String, cb: Callable, min_w := 0) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(min_w, 28)
	b.pressed.connect(cb)
	return b


func _boton_toggle(texto: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 28)
	b.toggled.connect(cb)
	return b


func _add_sub(texto: String, clave: String) -> void:
	var b := _boton_chico(texto, func() -> void:
		controlador.subherramienta = clave
		_refrescar()
	)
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
