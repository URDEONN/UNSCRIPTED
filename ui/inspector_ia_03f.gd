extends CanvasLayer
## Inspector de lectura del ciudadano por ID persistente.

const Estilo := preload("res://ui/estilo_comarca.gd")
const INTERVALO := 0.22
const MAX_SEGMENTOS := 100
const COLOR_RUTA := Color("ffbd59")
const COLOR_DESVIO := Color("67d7f4")
const COLOR_PERCEPCION := Color("c1b3ff")
const COLOR_BLOQUEO := Color("ff796b")

var _gestor: Node
var _juego: Node
var _id := -1
var _acumulado := 0.0
var _panel: PanelContainer
var _campo: LineEdit
var _resumen: Label
var _decision: Label
var _trazado: CheckButton
var _malla: ImmediateMesh
var _dibujo: MeshInstance3D


func _init() -> void:
	visible = false
	layer = 15


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.name = "FichaCiudadana"
	_panel.theme = Estilo.tema(true)
	_panel.mouse_force_pass_scroll_events = false
	_panel.add_theme_stylebox_override("panel", Estilo.panel(12, 10))
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -342.0
	_panel.offset_right = -14.0
	_panel.offset_top = 64.0
	get_viewport().size_changed.connect(_ajustar_altura)
	_ajustar_altura()
	if is_instance_valid(_juego) and _juego.get("mundo") is SubViewport:
		Estilo.cristal(_panel, _juego, 12, 10)

	var cuerpo := VBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 7)
	_panel.add_child(cuerpo)

	var cabecera := HBoxContainer.new()
	cuerpo.add_child(cabecera)
	var titulo := Estilo.rotulo("Inspector de IA", 22)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(titulo)
	var cerrar := Button.new()
	cerrar.text = "Cerrar"
	cerrar.tooltip_text = "Ctrl + Mayús + Insert"
	cerrar.pressed.connect(establecer_visible.bind(false))
	cabecera.add_child(cerrar)

	var seleccion := HBoxContainer.new()
	cuerpo.add_child(seleccion)
	_campo = LineEdit.new()
	_campo.placeholder_text = "ID ciudadano"
	_campo.tooltip_text = "Identificador persistente del ciudadano"
	_campo.max_length = 10
	_campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo.text_submitted.connect(_ir_a_id)
	seleccion.add_child(_campo)
	var buscar := Button.new()
	buscar.text = "Inspeccionar"
	buscar.pressed.connect(func() -> void: _ir_a_id(_campo.text))
	seleccion.add_child(buscar)

	var pestanas := TabContainer.new()
	pestanas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pestanas.add_theme_stylebox_override("panel", Estilo.caja(Color("1415179c"), 8, 7))
	cuerpo.add_child(pestanas)
	_resumen = _crear_pestana(pestanas, "Estado")
	_decision = _crear_pestana(pestanas, "Decisión")

	_trazado = CheckButton.new()
	_trazado.text = "Trazado y radios"
	_trazado.toggled.connect(func(_activo: bool) -> void: _refrescar())
	cuerpo.add_child(_trazado)

	establecer_visible(visible)


func vincular(gestor: Node, juego: Node = null) -> void:
	if _gestor != gestor:
		_eliminar_dibujo()
	_gestor = gestor
	_juego = juego
	if is_node_ready() and visible:
		_elegir_inicial()
		_refrescar()


func seleccionar(id: int) -> void:
	_id = id
	if _campo != null:
		_campo.text = str(id) if id > 0 else ""
	if visible and is_node_ready():
		_refrescar()


func establecer_visible(activo: bool) -> void:
	visible = activo
	set_process(activo)
	if not activo:
		if _dibujo != null:
			_dibujo.hide()
		return
	if is_node_ready():
		_elegir_inicial()
		_refrescar()


func alternar() -> void:
	establecer_visible(not visible)


func _process(dt: float) -> void:
	_acumulado += dt
	if _acumulado >= INTERVALO:
		_acumulado = 0.0
		_refrescar()


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	var es_insert := tecla.keycode == KEY_INSERT or tecla.physical_keycode == KEY_INSERT
	if es_insert and tecla.ctrl_pressed and tecla.shift_pressed and not tecla.alt_pressed:
		alternar()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	_eliminar_dibujo()


func _ajustar_altura() -> void:
	var alto := get_viewport().get_visible_rect().size.y
	_panel.offset_bottom = maxf(270.0, minf(476.0, alto - 16.0))


func _elegir_inicial() -> void:
	if _id <= 0 and is_instance_valid(_gestor) and _gestor.has_method("obtener_ciudadano_por_indice"):
		var primero: Dictionary = _gestor.call("obtener_ciudadano_por_indice", 0)
		if primero.has("id"):
			seleccionar(int(primero.id))


func _ir_a_id(texto: String) -> void:
	var valor := texto.strip_edges()
	seleccionar(int(valor) if valor.is_valid_int() and int(valor) > 0 else -1)


func _crear_pestana(pestanas: TabContainer, titulo: String) -> Label:
	var pagina := ScrollContainer.new()
	pagina.name = titulo
	pagina.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pagina.mouse_force_pass_scroll_events = false
	pestanas.add_child(pagina)
	var etiqueta := Label.new()
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etiqueta.add_theme_constant_override("line_spacing", 5)
	pagina.add_child(etiqueta)
	return etiqueta


func _refrescar() -> void:
	var datos: Dictionary = {}
	if _id > 0 and is_instance_valid(_gestor) and _gestor.has_method("obtener_ciudadano"):
		datos = _gestor.call("obtener_ciudadano", _id)
	if datos.is_empty():
		_resumen.text = "Ciudadano #%d fuera de la población activa." % _id if _id > 0 else "Selecciona un ciudadano por su ID."
		_decision.text = ""
		_actualizar_dibujo(datos)
		return

	var ruta := _ruta(datos.get("ruta"))
	var alternativa := _ruta(datos.get("desvio_local"))
	var desvio_activo := int(datos.get("indice_desvio", 0)) > 0
	var destino: Vector3 = datos.get("destino", Vector3.ZERO)
	var causa: Variant = datos.get("motivo_decision", datos.get("motivo_estado", ""))
	var velocidad: Vector3 = datos.get("velocidad", Vector3.ZERO)
	var deseada: Vector3 = datos.get("vel_deseada", Vector3.ZERO)
	var perfil: Dictionary = datos.get("perfil_ia", {})
	var nombre: String = str(perfil.get("nombre", datos.get("nombre", "")))
	_resumen.text = "\n".join(PackedStringArray([
		"Ciudadano #%d %s" % [_id, nombre],
		"Estado · %s" % _texto(datos.get("estado", "")),
		"Objetivo · %s (%.1f, %.1f, %.1f)" % [_texto(datos.get("destino_tipo", "")), destino.x, destino.y, destino.z],
		"Motivo · %s" % _texto(causa),
		"Velocidad · %.2f / %.2f m/s" % [velocidad.length(), deseada.length()],
		"Ruta · tramo %d de %d" % [int(datos.get("indice_tramo", 0)), maxi(ruta.size() - 1, 0)],
		"Alternativa · %d puntos" % alternativa.size(),
		"Obstáculo · %s" % _texto(datos.get("obstaculo_detectado", "")),
		"Bloqueo · %.1f s · %d intentos" % [float(datos.get("tiempo_sin_progreso", 0.0)), int(datos.get("reintentos_atascado", 0))],
	]))
	_decision.text = "\n\n".join(PackedStringArray([
		"Acción LimboAI · %s" % _texto(datos.get("accion_limbo", "")),
		_seccion("Necesidades", datos.get("necesidades")),
		_seccion("Personalidad", perfil.get("personalidad", datos.get("personalidad", perfil))),
		_seccion("Puntuaciones", datos.get("utilidades")),
		_seccion("Recuerdos", datos.get("recuerdos")),
	]))
	_actualizar_dibujo(datos)


func _actualizar_dibujo(datos: Dictionary) -> void:
	if not visible or not _trazado.button_pressed or datos.is_empty() or not (_gestor is Node3D):
		if _dibujo != null:
			_dibujo.hide()
		return
	if not is_instance_valid(_dibujo):
		_malla = ImmediateMesh.new()
		_dibujo = MeshInstance3D.new()
		_dibujo.name = "InspectorIATrazado"
		_dibujo.mesh = _malla
		_dibujo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material_linea := StandardMaterial3D.new()
		material_linea.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material_linea.vertex_color_use_as_albedo = true
		_dibujo.material_override = material_linea
		_gestor.add_child(_dibujo)
		_dibujo.top_level = true
	_dibujo.show()
	_malla.clear_surfaces()
	var pos: Vector3 = datos.get("posicion", Vector3.ZERO)
	var ruta := _ruta(datos.get("ruta"))
	var indice_desvio := int(datos.get("indice_desvio", 0))
	var desvio := _ruta(datos.get("desvio_local")) if indice_desvio > 0 else PackedVector3Array()
	var seg := clampi(int(datos.get("indice_tramo", 0)), 0, maxi(0, ruta.size() - 1))
	var seg_desvio := maxi(0, indice_desvio - 1)
	var radio := float(datos.get("dist_personal", 0.0))
	var percepcion := float(datos.get("radio_percepcion", 0.0))
	if seg + 1 >= ruta.size() and seg_desvio + 1 >= desvio.size() and radio <= 0.0 and percepcion <= 0.0:
		return
	_malla.surface_begin(Mesh.PRIMITIVE_LINES)
	_dibujar_ruta(ruta, seg, COLOR_RUTA)
	_dibujar_ruta(desvio, seg_desvio, COLOR_DESVIO)
	_dibujar_radio(pos, radio, COLOR_RUTA)
	_dibujar_radio(pos, percepcion, COLOR_PERCEPCION)
	if not str(datos.get("obstaculo_detectado", "")).is_empty() and seg + 1 < ruta.size():
		var punto := ruta[seg + 1]
		_linea(punto - Vector3(0.25, 0, 0.25), punto + Vector3(0.25, 0, 0.25), COLOR_BLOQUEO)
		_linea(punto - Vector3(-0.25, 0, 0.25), punto + Vector3(-0.25, 0, 0.25), COLOR_BLOQUEO)
	_malla.surface_end()


func _dibujar_ruta(ruta: PackedVector3Array, inicio: int, color: Color) -> void:
	for i in range(inicio, mini(ruta.size() - 1, inicio + MAX_SEGMENTOS)):
		_linea(ruta[i], ruta[i + 1], color)


func _dibujar_radio(pos: Vector3, radio: float, color: Color) -> void:
	if radio <= 0.0:
		return
	for i in 24:
		var a := Vector2.from_angle(float(i) * TAU / 24.0) * radio
		var b := Vector2.from_angle(float(i + 1) * TAU / 24.0) * radio
		_linea(pos + Vector3(a.x, 0.0, a.y), pos + Vector3(b.x, 0.0, b.y), color)


func _linea(a: Vector3, b: Vector3, color: Color) -> void:
	_malla.surface_set_color(color)
	_malla.surface_add_vertex(a + Vector3.UP * 0.15)
	_malla.surface_set_color(color)
	_malla.surface_add_vertex(b + Vector3.UP * 0.15)


func _eliminar_dibujo() -> void:
	if is_instance_valid(_dibujo):
		_dibujo.queue_free()
	_dibujo = null
	_malla = null


static func _ruta(valor: Variant) -> PackedVector3Array:
	return valor if valor is PackedVector3Array else PackedVector3Array()


static func _texto(valor: Variant) -> String:
	var cadena := str(valor).strip_edges() if valor != null else ""
	return cadena.replace("_", " ") if not cadena.is_empty() else "—"


static func _seccion(titulo: String, valor: Variant) -> String:
	var items := PackedStringArray()
	if valor is Dictionary:
		for clave: Variant in valor:
			if items.size() == 12:
				break
			var dato: Variant = valor[clave]
			var texto := "%.2f" % dato if dato is float else _texto(dato)
			items.append("%s · %s" % [_texto(clave), texto.left(130)])
	elif valor is Array:
		for i in range(maxi(0, valor.size() - 8), valor.size()):
			items.append(_texto(valor[i]).left(130))
	return titulo + (" · —" if items.is_empty() else "\n" + "\n".join(items))


static func _formatear_dato(valor: Variant) -> String:
	if valor is float:
		return "%.2f" % valor
	if valor is Dictionary and valor.has("motivo"):
		var motivo := _texto(valor.motivo)
		return "%.2f ? %s" % [float(valor.puntaje), motivo] if valor.has("puntaje") else motivo
	if valor is Dictionary and valor.get("pos") is Vector3:
		var punto: Vector3 = valor.pos
		return "%s (%.1f, %.1f) ?%d" % [_texto(valor.get("tipo")), punto.x, punto.z, int(valor.get("veces", 1))]
	return _texto(valor)
