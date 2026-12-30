extends PanelContainer
## Panel del constructor de cierres 02E (fase B7, rediseñado en 02E.1-B).
## Glassmorphism oscuro, acento amarillo, miniaturas procedurales reales.
## Consume sus propios eventos; no intercepta el juego cuando está oculto.

const Estilo = preload("res://ui/estilo_comarca.gd")
const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Miniaturas = preload("res://ui/02e_cierres/miniaturas.gd")

var ctrl: Node = null
var _grid: GridContainer
var _botones := {}
var _familia: OptionButton
var _modo_trazado: OptionButton
var _modo_terreno: OptionButton
var _info: Label
var _guia: Label
var _titulo: Label
var _sel_box: VBoxContainer
var _sel_altura: SpinBox
var _sel_modo: OptionButton
var _sel_item: OptionButton
var _generando := false
var _texturas := {}
var _items: Array = []

const MODOS_TRAZADO := [
	["Línea (clic/arrastrar)", "linea"], ["Polilínea", "polilinea"], ["Rectángulo", "rectangulo"],
	["Perímetro", "perimetro"], ["Curva", "curva"], ["Cercar parcela", "cercar_parcela"],
	["Seleccionar", "seleccion"], ["Editar vértices", "editar"],
]
const MODOS_TERRENO := [
	["Terreno: automático", "auto"], ["Plano", "plano"], ["Pendiente", "pendiente"],
	["Escalonado", "escalonado"], ["Nivelación", "nivelacion"],
]
const GUIAS := {
	"linea": "Clic para iniciar · arrastra o segundo clic para confirmar · Esc cancela",
	"polilinea": "Clic añade puntos · Enter o doble clic termina · clic derecho retrocede",
	"rectangulo": "Clic en una esquina · mueve y clic en la opuesta",
	"perimetro": "Clic en los vértices · clic en el primero o Enter cierra el perímetro",
	"curva": "Clic en puntos de control · Enter suaviza y construye la curva",
	"cercar_parcela": "Clic sobre una parcela u obra para cercarla completa",
	"puerta": "Clic sobre un cierre para abrir la puerta · también puedes trazar un tramo",
	"porton": "Clic sobre un cierre para abrir el portón · también puedes trazar un tramo",
	"seleccion": "Clic en un cierre para seleccionarlo · Supr elimina · R gira",
	"editar": "Clic en vértice y arrastra · clic en tramo inserta punto · Supr borra vértice",
}


func _init() -> void:
	name = "PanelCierres02E"
	theme = Estilo.tema(true)
	var estilo := Estilo.panel(14, 10)
	add_theme_stylebox_override("panel", estilo)
	custom_minimum_size = Vector2(356, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var raiz := VBoxContainer.new()
	raiz.add_theme_constant_override("separation", 6)
	add_child(raiz)
	# Encabezado.
	var cab := HBoxContainer.new()
	_titulo = Label.new()
	_titulo.text = "Cierres 02E"
	_titulo.add_theme_font_size_override("font_size", 18)
	_titulo.add_theme_color_override("font_color", Estilo.SOL)
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(_titulo)
	var btn_cerrar := Button.new()
	btn_cerrar.text = "✕"
	btn_cerrar.tooltip_text = "Cerrar constructor (Esc también cancela el trazado)"
	btn_cerrar.pressed.connect(func() -> void:
		if ctrl and ctrl.has_method("desactivar"):
			ctrl.desactivar())
	cab.add_child(btn_cerrar)
	raiz.add_child(cab)
	# Guía contextual de una línea.
	_guia = Label.new()
	_guia.text = "Elige un elemento y traza con el ratón."
	_guia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guia.add_theme_font_size_override("font_size", 12)
	_guia.add_theme_color_override("font_color", Estilo.SOL)
	_guia.custom_minimum_size = Vector2(0, 30)
	raiz.add_child(_guia)
	# Familia.
	_familia = OptionButton.new()
	_familia.add_item("Todas las familias")
	for f: String in Catalogo.FAMILIAS:
		_familia.add_item(Catalogo.NOMBRES_FAMILIA.get(f, f))
	_familia.item_selected.connect(func(_i: int) -> void: _reconstruir_catalogo())
	raiz.add_child(_familia)
	# Catálogo con miniaturas.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 230)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(_grid)
	raiz.add_child(scroll)
	# Opciones de trazado y terreno.
	var ops := HBoxContainer.new()
	ops.add_theme_constant_override("separation", 4)
	_modo_trazado = OptionButton.new()
	_modo_trazado.tooltip_text = "Modo de trazado"
	_modo_trazado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m: Array in MODOS_TRAZADO:
		_modo_trazado.add_item(m[0])
	_modo_trazado.item_selected.connect(func(i: int) -> void:
		if ctrl and ctrl.has_method("fijar_modo_trazado"):
			ctrl.fijar_modo_trazado(MODOS_TRAZADO[i][1]))
	ops.add_child(_modo_trazado)
	_modo_terreno = OptionButton.new()
	_modo_terreno.tooltip_text = "Modo de adaptación al terreno"
	_modo_terreno.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m: Array in MODOS_TERRENO:
		_modo_terreno.add_item(m[0])
	_modo_terreno.item_selected.connect(func(i: int) -> void:
		if ctrl and ctrl.has_method("fijar_opcion"):
			ctrl.fijar_opcion("modo", "" if MODOS_TERRENO[i][1] == "auto" else MODOS_TERRENO[i][1]))
	ops.add_child(_modo_terreno)
	raiz.add_child(ops)
	# Sección de edición del cierre seleccionado (oculta hasta seleccionar).
	_sel_box = VBoxContainer.new()
	_sel_box.visible = false
	_sel_box.add_theme_constant_override("separation", 4)
	var rotulo := Label.new()
	rotulo.text = "Cierre seleccionado"
	rotulo.add_theme_font_size_override("font_size", 13)
	rotulo.add_theme_color_override("font_color", Estilo.SOL)
	_sel_box.add_child(rotulo)
	var fila1 := HBoxContainer.new()
	fila1.add_theme_constant_override("separation", 4)
	var lb_alt := Label.new()
	lb_alt.text = "Altura"
	lb_alt.add_theme_font_size_override("font_size", 12)
	fila1.add_child(lb_alt)
	_sel_altura = SpinBox.new()
	_sel_altura.min_value = 0.4
	_sel_altura.max_value = 4.0
	_sel_altura.step = 0.05
	_sel_altura.custom_minimum_size = Vector2(86, 0)
	_sel_altura.value_changed.connect(func(v: float) -> void:
		if ctrl and ctrl.has_method("editar_seleccion"):
			ctrl.editar_seleccion({"altura": v}))
	fila1.add_child(_sel_altura)
	var lb_modo := Label.new()
	lb_modo.text = "Terreno"
	lb_modo.add_theme_font_size_override("font_size", 12)
	fila1.add_child(lb_modo)
	_sel_modo = OptionButton.new()
	_sel_modo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m: Array in MODOS_TERRENO:
		_sel_modo.add_item(m[0])
	_sel_modo.item_selected.connect(func(i: int) -> void:
		if ctrl and ctrl.has_method("editar_seleccion"):
			ctrl.editar_seleccion({"modo": "" if MODOS_TERRENO[i][1] == "auto" else MODOS_TERRENO[i][1]}))
	fila1.add_child(_sel_modo)
	_sel_box.add_child(fila1)
	var fila2 := HBoxContainer.new()
	fila2.add_theme_constant_override("separation", 4)
	var lb_it := Label.new()
	lb_it.text = "Estilo"
	lb_it.add_theme_font_size_override("font_size", 12)
	fila2.add_child(lb_it)
	_sel_item = OptionButton.new()
	_sel_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it: Dictionary in Catalogo.items():
		if Catalogo.es_cierre(it):
			_sel_item.add_item(str(it.get("nombre", it.get("clave", ""))))
			_sel_item.set_item_metadata(_sel_item.item_count - 1, str(it.get("clave", "")))
	_sel_item.item_selected.connect(func(i: int) -> void:
		if ctrl and ctrl.has_method("editar_seleccion"):
			ctrl.editar_seleccion({"item": str(_sel_item.get_item_metadata(i))}))
	fila2.add_child(_sel_item)
	_sel_box.add_child(fila2)
	raiz.add_child(_sel_box)
	# Acciones.
	var acc := HFlowContainer.new()
	acc.add_theme_constant_override("h_separation", 4)
	acc.add_theme_constant_override("v_separation", 4)
	for def: Array in [
		["↶ Deshacer", "deshacer"], ["↷ Rehacer", "rehacer"], ["⌫ Eliminar", "eliminar"],
		["⟲ Rotar", "rotar"], ["💾", "guardar"], ["📂", "cargar"],
	]:
		var b := Button.new()
		b.text = def[0]
		b.tooltip_text = {"deshacer": "Ctrl+Z", "rehacer": "Ctrl+Y / Ctrl+Shift+Z",
			"eliminar": "Suprimir", "rotar": "R (gira 15°)", "guardar": "Guardar en user://02e_cierres/",
			"cargar": "Cargar partida guardada"}.get(def[1], "")
		b.pressed.connect(_accion.bind(def[1]))
		acc.add_child(b)
	raiz.add_child(acc)
	# Información.
	_info = Label.new()
	_info.text = "0 cierres · 0 puertas"
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 13)
	_info.add_theme_color_override("font_color", Estilo.NIEBLA)
	_info.custom_minimum_size = Vector2(0, 44)
	raiz.add_child(_info)
	# Posición: lateral derecha, centrada verticalmente.
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_left = -372
	offset_right = -10
	offset_top = 60
	offset_bottom = -60


func vincular(c: Node) -> void:
	ctrl = c
	if c and c.has_signal("estado_cambiado"):
		c.estado_cambiado.connect(refrescar)
	if c and c.has_signal("seleccion_cambiada"):
		c.seleccion_cambiada.connect(func(_d: Dictionary) -> void: refrescar())
	if c and c.has_signal("mensaje_estado"):
		c.mensaje_estado.connect(_mensaje)


## Botón de una tarjeta del catálogo (para pruebas de interacción).
func boton_de(clave: String) -> Button:
	return _botones.get(clave)


func _mensaje(texto: String, nivel: String) -> void:
	_info.text = texto


func aplicar_catalogo(items: Array) -> void:
	_items = items.duplicate()
	_reconstruir_catalogo()


func _reconstruir_catalogo() -> void:
	for c: Node in _grid.get_children():
		c.queue_free()
	_botones.clear()
	var todos: Array = _items if not _items.is_empty() else Catalogo.items()
	var fam := _familia.selected - 1 if _familia else -1
	for it: Dictionary in todos:
		var familia := str(it.get("familia", ""))
		if fam >= 0 and Catalogo.FAMILIAS.find(familia) != fam:
			continue
		var clave := str(it.get("clave", ""))
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(102, 78)
		b.tooltip_text = str(it.get("nombre", clave))
		b.set_meta("clave", clave)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		var tex := TextureRect.new()
		tex.name = "Mini"
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.custom_minimum_size = Vector2(96, 50)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _texturas.has(clave):
			tex.texture = _texturas[clave]
		v.add_child(tex)
		var lb := Label.new()
		lb.text = str(it.get("nombre", clave))
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_font_size_override("font_size", 11)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(lb)
		b.add_child(v)
		b.pressed.connect(_elegir.bind(clave, b))
		_grid.add_child(b)
		_botones[clave] = b
	# Miniaturas asíncronas con la geometría real (una sola generación).
	if not _generando:
		_generar_miniaturas(todos)


func _elegir(clave: String, boton: Button) -> void:
	for k: String in _botones:
		if _botones[k] != boton:
			_botones[k].set_pressed_no_signal(false)
	boton.set_pressed_no_signal(true)
	if ctrl and ctrl.has_method("elegir_item"):
		ctrl.elegir_item(clave)


func _generar_miniaturas(items: Array) -> void:
	_generando = true
	var texturas: Dictionary = await Miniaturas.generar(items)
	for clave: String in texturas:
		_texturas[clave] = texturas[clave]
		if _botones.has(clave):
			var b: Button = _botones[clave]
			var tex := b.get_node_or_null("VBoxContainer/Mini") as TextureRect
			if tex == null and b.get_child_count() > 0:
				var v0 := b.get_child(0)
				if v0 and v0.get_child_count() > 0:
					tex = v0.get_child(0) as TextureRect
			if tex:
				tex.texture = texturas[clave]
	_generando = false


func _accion(accion: String) -> void:
	if ctrl == null:
		return
	match accion:
		"deshacer":
			ctrl.deshacer()
		"rehacer":
			ctrl.rehacer()
		"eliminar":
			ctrl.eliminar_seleccion()
		"rotar":
			if ctrl.has_method("rotar_seleccion"):
				ctrl.rotar_seleccion(15.0)
		"guardar":
			var ruta: String = ctrl.guardar()
			_info.text = "Guardado en " + ruta if not ruta.is_empty() else "No se pudo guardar"
		"cargar":
			_info.text = "Cargado" if ctrl.cargar() else "No hay partida guardada"
	refrescar()


## Sincroniza los selectores con el estado real del controlador.
func sincronizar() -> void:
	if ctrl == null or not ctrl.has_method("info"):
		return
	var i: Dictionary = ctrl.info()
	var modo := str(i.get("modo", "linea"))
	for idx in MODOS_TRAZADO.size():
		if MODOS_TRAZADO[idx][1] == modo:
			_modo_trazado.select(idx)
			break
	var rep: Dictionary = i.get("reporte", {})
	var m_ter := str(rep.get("modo", ""))
	if m_ter.is_empty():
		m_ter = str(i.get("modo_terreno", ""))
	for idx in MODOS_TERRENO.size():
		if (MODOS_TERRENO[idx][1] == "auto" and m_ter.is_empty()) or MODOS_TERRENO[idx][1] == m_ter:
			_modo_terreno.select(idx)
			break


func _guia_texto(i: Dictionary) -> String:
	var modo := str(i.get("modo", "linea"))
	if Catalogo.es_acceso(Catalogo.por_clave(str(i.get("item", "")))):
		return GUIAS.get("puerta" if modo == "puerta" else "porton", GUIAS.linea)
	return GUIAS.get(modo, GUIAS.linea)


func refrescar() -> void:
	if ctrl == null or not ctrl.has_method("info"):
		return
	sincronizar()
	var i: Dictionary = ctrl.info()
	var rep: Dictionary = i.get("reporte", {})
	var partes: Array[String] = []
	partes.append("%d cierres · %d puertas" % [int(i.get("cierres", 0)), int(i.get("puertas", 0))])
	if bool(i.get("trazando", false)) or int(i.get("puntos", 0)) > 0:
		partes.append("trazando… %d pts" % int(i.get("puntos", 0)))
	if not str(i.get("item", "")).is_empty():
		var it := Catalogo.por_clave(str(i.item))
		partes.append("elemento: " + str(it.get("nombre", i.item)))
	if float(rep.get("largo", 0)) > 0:
		partes.append("%.1f m · %d módulos" % [float(rep.largo), int(rep.get("modulos", 0))])
	if float(rep.get("pendiente_max", 0)) > 0.02:
		partes.append("pendiente %.0f%%" % (float(rep.pendiente_max) * 100.0))
	var avisos: Array = rep.get("avisos", [])
	if not avisos.is_empty():
		partes.append("⚠ " + "; ".join(avisos))
	elif not str(i.get("aviso", "")).is_empty():
		partes.append(str(i.aviso))
	_info.text = " · ".join(partes)
	_guia.text = _guia_texto(i)
	# Sección de edición visible solo con un cierre seleccionado.
	var hay_sel := int(i.get("seleccion", 0)) > 0
	_sel_box.visible = hay_sel
	if hay_sel and ctrl._seleccion != null and is_instance_valid(ctrl._seleccion):
		var datos: Dictionary = ctrl._seleccion.get_meta("datos", {})
		var ops: Dictionary = datos.get("opciones", {})
		_sel_altura.set_value_no_signal(float(ops.get("altura", 1.8)) if ops.get("altura") != null else 1.8)
		var m2 := str(ops.get("modo", ""))
		for idx in MODOS_TERRENO.size():
			if (MODOS_TERRENO[idx][1] == "auto" and m2.is_empty()) or MODOS_TERRENO[idx][1] == m2:
				_sel_modo.select(idx)
				break
		var ik := str(datos.get("item", ""))
		for idx in _sel_item.item_count:
			if str(_sel_item.get_item_metadata(idx)) == ik:
				_sel_item.select(idx)
				break
