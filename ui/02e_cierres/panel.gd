extends PanelContainer
## Panel del constructor de cierres 02E (fase B7).
## Glassmorphism oscuro, acento amarillo, miniaturas procedurales reales.
## Consume sus propios eventos; no intercepta el juego cuando está oculto.

const Estilo = preload("res://ui/estilo_comarca.gd")
const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Miniaturas = preload("res://ui/02e_cierres/miniaturas.gd")
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")

var ctrl: Node = null
var _grid: GridContainer
var _botones := {}
var _familia: OptionButton
var _modo_trazado: OptionButton
var _modo_terreno: OptionButton
var _info: Label
var _titulo: Label
var _generando := false

const MODOS_TRAZADO := [
	["Línea (arrastrar)", "linea"], ["Polilínea", "polilinea"], ["Rectángulo", "rectangulo"],
	["Perímetro", "perimetro"], ["Curva", "curva"], ["Cercar parcela", "cercar_parcela"],
	["Seleccionar", "seleccion"],
]
const MODOS_TERRENO := [
	["Terreno: automático", "auto"], ["Plano", "plano"], ["Pendiente", "pendiente"],
	["Escalonado", "escalonado"], ["Nivelación", "nivelacion"],
]


func _init() -> void:
	name = "PanelCierres02E"
	theme = Estilo.tema(true)
	var estilo := Estilo.panel(14, 10)
	add_theme_stylebox_override("panel", estilo)
	custom_minimum_size = Vector2(340, 0)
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
	# Familia.
	_familia = OptionButton.new()
	_familia.add_item("Todas las familias")
	for f: String in Catalogo.FAMILIAS:
		_familia.add_item(Catalogo.NOMBRES_FAMILIA.get(f, f))
	_familia.item_selected.connect(func(_i: int) -> void: _reconstruir_catalogo())
	raiz.add_child(_familia)
	# Catálogo con miniaturas.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 210)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(_grid)
	raiz.add_child(scroll)
	# Opciones.
	var ops := HBoxContainer.new()
	ops.add_theme_constant_override("separation", 4)
	_modo_trazado = OptionButton.new()
	_modo_trazado.tooltip_text = "Modo de trazado"
	for m: Array in MODOS_TRAZADO:
		_modo_trazado.add_item(m[0])
	_modo_trazado.item_selected.connect(func(i: int) -> void:
		if ctrl and ctrl.has_method("fijar_modo_trazado"):
			ctrl.fijar_modo_trazado(MODOS_TRAZADO[i][1]))
	ops.add_child(_modo_trazado)
	_modo_terreno = OptionButton.new()
	_modo_terreno.tooltip_text = "Modo de adaptación al terreno"
	for m: Array in MODOS_TERRENO:
		_modo_terreno.add_item(m[0])
	_modo_terreno.item_selected.connect(func(i: int) -> void:
		if ctrl and ctrl.has_method("fijar_opcion"):
			ctrl.fijar_opcion("modo", MODOS_TERRENO[i][1] if MODOS_TERRENO[i][1] != "auto" else null))
	ops.add_child(_modo_terreno)
	raiz.add_child(ops)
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
	_info.text = "Elige un elemento y traza con el ratón."
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 13)
	_info.add_theme_color_override("font_color", Estilo.NIEBLA)
	_info.custom_minimum_size = Vector2(0, 44)
	raiz.add_child(_info)
	# Posición: lateral derecha, centrada verticalmente.
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_left = -360
	offset_right = -10
	offset_top = 60
	offset_bottom = -60


func vincular(c: Node) -> void:
	ctrl = c


func aplicar_catalogo(items: Array) -> void:
	_reconstruir_catalogo(items)


func _reconstruir_catalogo(items: Array = []) -> void:
	for c: Node in _grid.get_children():
		c.queue_free()
	_botones.clear()
	var todos := items if not items.is_empty() else Catalogo.items()
	var fam := _familia.selected - 1 if _familia else -1
	for it: Dictionary in todos:
		var familia := str(it.get("familia", ""))
		if fam >= 0 and Catalogo.FAMILIAS.find(familia) != fam:
			continue
		var clave := str(it.get("clave", ""))
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(96, 74)
		b.tooltip_text = str(it.get("nombre", clave))
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		var tex := TextureRect.new()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.custom_minimum_size = Vector2(90, 52)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	# Miniaturas asíncronas con la geometría real.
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
		if _botones.has(clave):
			var b: Button = _botones[clave]
			var tex := b.get_child(0).get_child(0) as TextureRect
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


func refrescar() -> void:
	if ctrl == null or not ctrl.has_method("info"):
		return
	var i: Dictionary = ctrl.info()
	var rep: Dictionary = i.get("reporte", {})
	var partes: Array[String] = []
	partes.append("%d cierres · %d puertas" % [int(i.get("cierres", 0)), int(i.get("puertas", 0))])
	if bool(i.get("trazando", false)) or int(i.get("puntos", 0)) > 0:
		partes.append("trazando… %d pts" % int(i.get("puntos", 0)))
	if not str(i.get("item", "")).is_empty():
		partes.append("elemento: " + str(i.item))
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
