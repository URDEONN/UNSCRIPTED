extends Node3D
## Laboratorio visual de Humanos V1 (Sprint 03B).
## Escena: res://scenes/laboratories/humanos_v1/HumanosV1Lab.tscn
##
## Controles:
##   Arrastrar ratón      orbitar cámara
##   Rueda               zoom
##   Q / E               rotar
##   1 / 2 / 3           vista frontal / lateral / posterior
##   4                   vista isométrica 50° (equivalente al juego)
##   Rueda +/- o +/-     ... zoom por teclado (teclas +/-)
##   Teclas 1-8 acciones: quieto caminar correr esperar sentado conducir panico caido
##   F                   ciclar acción siguiente
##   L                   ciclar LOD 0/1/2
##   G                   regenerar con otra semilla
##   H                   comparar LOD lado a lado
##   C                   grupo de ciudadanos on/off
##   V                   alternar ortográfica/perspectiva
##   F12                 captura PNG

const ESCENA := "res://rendering/humanos_v1/humano_v1.tscn"
const PERFIL = preload("res://rendering/humanos_v1/perfil_humano.gd")

const ACCIONES: Array[StringName] = [
	&"quieto", &"caminar", &"correr", &"esperar", &"sentado", &"conducir", &"panico", &"caido",
]
const ARQUETIPOS := ["H01", "H02", "H03", "H04", "H05"]
const VISTAS := {
	"frontal": Vector3(0, 0.95, -3.2), "lateral": Vector3(3.2, 0.95, 0),
	"posterior": Vector3(0, 0.95, 3.2), "iso": Vector3(2.6, 2.4, 2.6),
	"primer_plano": Vector3(0.0, 1.5, -1.1),
}

var _humano: Node3D = null
var _comparacion: Array = []
var _grupo: Array = []
var _arquetipo := "H01"
var _semilla := 37127
var _accion_i := 0
var _lod := 0
var _yaw := 0.0
var _pitch := deg_to_rad(50.0)
var _dist := 3.4
var _ortografica := false
var _arrastrando := false
var _ultimo_pos := Vector2.ZERO

var _cam: Camera3D
var _etiqueta: Label
var _botones_accion: Array = []
var _grupo_activo := false


func _ready() -> void:
	_setup_escena()
	_setup_ui()
	_recrear_humano()
	var args := OS.get_cmdline_user_args()
	if args.has("--capturar"):
		var idx := args.find("--capturar")
		var out := args[idx + 1] if idx + 1 < args.size() else "captures/03b_humanos_v1/lab"
		_capturar_lab.call_deferred(out)


func _setup_escena() -> void:
	var suelo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(80, 0.2, 80)
	suelo.mesh = bm
	suelo.position = Vector3(0, -0.1, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("7d8a5e")
	sm.roughness = 1.0
	suelo.material_override = sm
	suelo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(suelo)
	# Marca de orientación en el suelo (frente = -Z).
	var marca := MeshInstance3D.new()
	var pb := PrismMesh.new()
	pb.size = Vector3(0.5, 0.02, 0.9)
	marca.mesh = pb
	marca.position = Vector3(0, 0.01, -1.6)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("d8d2c0")
	mm.roughness = 0.9
	marca.material_override = mm
	marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marca)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-52, -32, 0)
	sol.light_energy = 1.15
	sol.shadow_enabled = false
	add_child(sol)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("a8bdd8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("bcc6d4")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	_cam = Camera3D.new()
	_cam.far = 200.0
	add_child(_cam)
	_cam.current = true
	_aplicar_camara()


func _setup_ui() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	var panel := PanelContainer.new()
	panel.position = Vector2(10, 10)
	panel.custom_minimum_size = Vector2(230, 0)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)
	var titulo := Label.new()
	titulo.text = "HUMANOS V1 · laboratorio"
	titulo.add_theme_font_size_override("font_size", 16)
	vbox.add_child(titulo)
	_etiqueta = Label.new()
	_etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_etiqueta)
	# Fila arquetipos.
	var fila_arq := HBoxContainer.new()
	for a in ARQUETIPOS:
		var b := Button.new()
		b.text = a
		b.pressed.connect(_elegir_arquetipo.bind(a))
		fila_arq.add_child(b)
	vbox.add_child(fila_arq)
	# Fila acciones.
	var fila_acc := HBoxContainer.new()
	fila_acc.add_theme_constant_override("separation", 2)
	for i in ACCIONES.size():
		var b := Button.new()
		b.text = str(i + 1)
		b.tooltip_text = str(ACCIONES[i])
		b.pressed.connect(_elegir_accion.bind(i))
		fila_acc.add_child(b)
		_botones_accion.append(b)
	vbox.add_child(fila_acc)
	var fila2 := HBoxContainer.new()
	var bl := Button.new()
	bl.text = "Semilla (G)"
	bl.pressed.connect(_regenerar_semilla)
	fila2.add_child(bl)
	var bv := Button.new()
	bv.text = "Vista iso (4)"
	bv.pressed.connect(_vista_iso)
	fila2.add_child(bv)
	var bc := Button.new()
	bc.text = "Grupo (C)"
	bc.pressed.connect(_alternar_grupo)
	fila2.add_child(bc)
	var bh := Button.new()
	bh.text = "LOD x3 (L)"
	bh.pressed.connect(_alternar_lod)
	fila2.add_child(bh)
	vbox.add_child(fila2)
	capa.add_child(panel)


func _elegir_arquetipo(a: String) -> void:
	_arquetipo = a
	_recrear_humano()


func _elegir_accion(i: int) -> void:
	_accion_i = i
	_aplicar_accion()


func _aplicar_accion() -> void:
	var acc: StringName = ACCIONES[_accion_i]
	if _humano != null:
		_humano.establecer_accion(acc)
	if _grupo_activo:
		for g in _grupo:
			g.establecer_accion(acc)


func _recrear_humano() -> void:
	if _humano != null and is_instance_valid(_humano):
		_humano.queue_free()
	if not _comparacion.is_empty():
		for h in _comparacion:
			if is_instance_valid(h):
				h.queue_free()
		_comparacion.clear()
	var escena: PackedScene = load(ESCENA)
	_humano = escena.instantiate()
	_humano.position = Vector3(0, 0, 0)
	add_child(_humano)
	_humano.configurar({"id": 1, "semilla": _semilla, "arquetipo": _arquetipo})
	_humano.establecer_lod(_lod)
	_aplicar_accion()
	_actualizar_etiqueta()


func _regenerar_semilla() -> void:
	_semilla = randi() % 999999 + 1
	_recrear_humano()


func _alternar_lod() -> void:
	_lod = (_lod + 1) % 3
	if _humano != null:
		_humano.establecer_lod(_lod)
	_actualizar_etiqueta()


func _vista_iso() -> void:
	_yaw = deg_to_rad(38.0)
	_pitch = deg_to_rad(50.0)
	_dist = 4.2
	_ortografica = false


func _alternar_grupo() -> void:
	_grupo_activo = not _grupo_activo
	for g in _grupo:
		if is_instance_valid(g):
			g.queue_free()
	_grupo.clear()
	if _grupo_activo:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		var escena: PackedScene = load(ESCENA)
		var arqs := ARQUETIPOS
		for i in 12:
			var h: Node3D = escena.instantiate()
			var fila := i / 4
			var col := i % 4
			h.position = Vector3(-3.0 + col * 2.0, 0, 1.8 + fila * 1.4)
			h.rotation.y = PI
			add_child(h)
			var datos := {"id": i, "semilla": rng.randi(), "arquetipo": arqs[i % 5], "lod": 1 if i > 5 else 0}
			h.configurar(datos)
			h.establecer_accion(ACCIONES[(_accion_i + i) % ACCIONES.size()])
			_grupo.append(h)
	_actualizar_etiqueta()


func _comparar_lods() -> void:
	if not _comparacion.is_empty():
		for h in _comparacion:
			if is_instance_valid(h):
				h.queue_free()
		_comparacion.clear()
		return
	var escena: PackedScene = load(ESCENA)
	var datos := {"id": 90, "semilla": _semilla, "arquetipo": _arquetipo}
	var xs := [-1.2, 0.0, 1.2]
	for lod in 3:
		var h: Node3D = escena.instantiate()
		h.position = Vector3(xs[lod], 0, 0)
		add_child(h)
		var d := datos.duplicate()
		d["lod"] = lod
		h.configurar(d)
		_comparacion.append(h)


func _actualizar_etiqueta() -> void:
	var acc := str(ACCIONES[_accion_i])
	var perfil := ""
	if _humano != null:
		var p: Dictionary = _humano.obtener_perfil()
		perfil = "%s · semilla %d · %.2f m" % [p.get("nombre", _arquetipo), _semilla, p.get("altura_m", 0.0)]
	var st := {"mallas": 0, "triangulos": 0, "generado_ms": 0.0}
	if _humano != null:
		st = _humano.estadisticas()
	_etiqueta.text = "%s\nacción: %s · LOD %d\nmallas: %d · tris: %d · gen: %.1f ms\ngrupo: %s" % [
		perfil, acc, _lod, st.mallas, st.triangulos, st.generado_ms, "sí" if _grupo_activo else "no"]


func _aplicar_camara() -> void:
	var foco := Vector3(0, 0.95, 0)
	if not _comparacion.is_empty():
		foco = Vector3(0, 0.95, 0)
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var pos := foco + dir * _dist
	if _ortografica:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = _dist * 0.9
	else:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = 42.0
	_cam.position = pos
	_cam.look_at(foco, Vector3.UP)


func _process(delta: float) -> void:
	var rotar := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	if rotar != 0:
		_yaw += rotar * delta * 1.4
	var mover := Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if mover.length_squared() > 0.001:
		var dir := mover.normalized().rotated(Vector3.UP, _yaw)
		_cam.position += dir * delta * _dist * 0.8
	_aplicar_camara()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(1.2, _dist / 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(14.0, _dist * 1.12)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_arrastrando = event.pressed
			_ultimo_pos = event.position
	elif event is InputEventMouseMotion and _arrastrando:
		_yaw -= (event.position.x - _ultimo_pos.x) * 0.008
		_pitch = clampf(_pitch - (event.position.y - _ultimo_pos.y) * 0.008, deg_to_rad(12), deg_to_rad(80))
		_ultimo_pos = event.position
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_vista_desde("frontal")
			KEY_2:
				_vista_desde("lateral")
			KEY_3:
				_vista_desde("posterior")
			KEY_4:
				_vista_iso()
			KEY_5:
				_vista_desde("primer_plano")
			KEY_F:
				_accion_i = (_accion_i + 1) % ACCIONES.size()
				_aplicar_accion()
				_actualizar_etiqueta()
			KEY_G:
				_regenerar_semilla()
			KEY_H:
				_comparar_lods()
			KEY_C:
				_alternar_grupo()
			KEY_V:
				_ortografica = not _ortografica
			KEY_EQUAL, KEY_KP_ADD:
				_dist = maxf(1.2, _dist / 1.12)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_dist = minf(14.0, _dist * 1.12)


func _vista_desde(nombre: String) -> void:
	var off: Vector3 = VISTAS[nombre]
	var foco := Vector3(0, 0.95, 0)
	var dir := (off - foco).normalized()
	_yaw = atan2(dir.x, dir.z)
	_pitch = asin(clampf(dir.y, -1.0, 1.0))
	_dist = off.distance_to(foco)
	_ortografica = false


func _capturar_lab(out_dir: String) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capturas requieren modo gráfico real.")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	get_tree().root.size = Vector2i(1600, 900)
	var nombres := ["lab_arquetipo_iso", "lab_caminando", "lab_lods", "lab_grupo"]
	for i in nombres.size():
		match i:
			0:
				_vista_iso()
				_recrear_humano()
			1:
				_humano.establecer_accion(&"caminar")
				_humano.establecer_movimiento(Vector3(0, 0, -1.2), Vector3(0, 0, -1))
				await _esperar(25)
			2:
				_humano.establecer_accion(&"quieto")
				_humano.establecer_movimiento(Vector3.ZERO, Vector3.ZERO)
				_comparar_lods()
				_dist = 4.6
				await _esperar(6)
			3:
				_comparar_lods()
				_alternar_grupo()
				_dist = 7.0
				_yaw = deg_to_rad(30.0)
				_pitch = deg_to_rad(50.0)
				await _esperar(6)
		var img := get_viewport().get_texture().get_image()
		var ruta := ProjectSettings.globalize_path(out_dir + "/" + nombres[i] + ".png")
		img.save_png(ruta)
		print("LAB_CAPTURA ", nombres[i])
	print("LAB_CAPTURAS_FIN")
	get_tree().quit()


func _esperar(n := 10) -> void:
	for i in n:
		await get_tree().process_frame
