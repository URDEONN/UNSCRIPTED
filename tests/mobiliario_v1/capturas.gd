extends SceneTree
## Capturas reales del catálogo de mobiliario V1 (Sprint 03E).
## Requiere modo gráfico real (Vulkan). Salida: captures/03e_mobiliario/
## Uso: godot --path . --script res://tests/mobiliario_v1/capturas.gd
##      godot --path . --script res://tests/mobiliario_v1/capturas.gd -- --solo-pilotos
##      godot --path . --script res://tests/mobiliario_v1/capturas.gd -- --solo-demos

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")
const HUMANO_ESCENA = "res://rendering/humanos_v1/humano_v1.tscn"

var _out := "res://captures/03e_mobiliario"
var _cam: Camera3D
var _mundo: Node3D
var _n := 0
var _catalogo = CATALOGO.new()


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capturas.gd requiere modo gráfico real.")
		quit(2)
		return
	_ejecutar.call_deferred()


func _esperar(n := 10) -> void:
	for i in n:
		await process_frame


func _escena_base() -> void:
	_mundo = Node3D.new()
	root.add_child(_mundo)
	var suelo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(200, 0.2, 200)
	suelo.mesh = bm
	suelo.position = Vector3(0, -0.1, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("a49a95")
	sm.roughness = 1.0
	suelo.material_override = sm
	suelo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mundo.add_child(suelo)
	# Rejilla de 1 m.
	for i in range(-10, 11):
		var l1 := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(20.0, 0.005, 0.02)
		l1.mesh = lb
		l1.position = Vector3(0, 0.005, i)
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("b8ac9c")
		lm.roughness = 1.0
		l1.material_override = lm
		l1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mundo.add_child(l1)
		var l2 := MeshInstance3D.new()
		l2.mesh = lb
		l2.rotation.y = PI * 0.5
		l2.position = Vector3(i, 0.005, 0)
		l2.material_override = lm
		l2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mundo.add_child(l2)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48, -150, 0)
	sol.light_energy = 1.23
	sol.light_color = Color("fff0df")
	sol.shadow_enabled = true
	_mundo.add_child(sol)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("c6bbb7")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ddd0c7")
	e.ambient_light_energy = 0.43
	env.environment = e
	_mundo.add_child(env)
	_cam = Camera3D.new()
	root.add_child(_cam)
	_cam.current = true


func _camara(foco: Vector3, offset: Vector3, fov := 40.0) -> void:
	_cam.position = foco + offset
	_cam.look_at(foco, Vector3.UP)
	_cam.fov = fov


func _foto(nombre: String) -> void:
	await _esperar(8)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(_out + "/" + nombre + ".png")
	var err := img.save_png(ruta)
	if err == OK:
		_n += 1
		print("CAPTURA ", nombre)
	else:
		push_error("No se pudo guardar " + ruta)


func _poner(id: StringName, pos: Vector3, rot_y := 0.0, variante := 0, lod := 0) -> Node3D:
	var n: Node3D = _catalogo.construir(id, variante, lod)
	n.position = pos
	n.rotation.y = rot_y
	_mundo.add_child(n)
	return n


func _humano(pos := Vector3.ZERO) -> Node3D:
	var escena: PackedScene = load(HUMANO_ESCENA)
	var h: Node3D = escena.instantiate()
	root.add_child(h)
	h.position = pos
	h.configurar({"id": 99, "semilla": 777, "arquetipo": "H01", "altura_m": 1.74})
	return h


func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1280, 720)
	_escena_base()
	var args := OS.get_cmdline_user_args()
	var solo_pilotos := args.has("--solo-pilotos")
	var solo_demos := args.has("--solo-demos")
	var solo_catalogo := args.has("--solo-catalogo")

	# --- Pilotos: 6 vistas + escala con humano ---
	if not solo_demos and not solo_catalogo:
		var pilotos := [
			{"id": &"silla_01", "rot": 0.0},
			{"id": &"sofa_01", "rot": 0.0},
			{"id": &"cama_simple_01", "rot": 0.0},
			{"id": &"refrigerador_01", "rot": 0.0},
			{"id": &"inodoro_01", "rot": 0.0},
			{"id": &"mesa_comedor_01", "rot": 0.0},
		]
		for p in pilotos:
			var id: StringName = p.id
			var dim: Vector3 = _catalogo.descriptor(id).get("dimensiones_m", Vector3.ONE)
			var radio := maxf(dim.x, maxf(dim.y, dim.z))
			var foco := Vector3(0, dim.y * 0.5, 0)
			var dist := clampf(radio * 2.2, 1.2, 4.0)
			_pilar(id, foco, dist, solo_pilotos)
			# Escala junto a humano.
			if not solo_pilotos:
				var n := _poner(id, Vector3.ZERO)
				var h := _humano(Vector3(dim.x * 0.5 + 0.55, 0, 0))
				_camara(foco, Vector3(dist * 0.6, dist * 0.5, -dist * 0.9), 38.0)
				await _foto("piloto_" + str(id) + "_humano")
				h.queue_free()
				n.queue_free()
				await process_frame

	# --- Catálogo completo: vista iso por modelo ---
	if not solo_pilotos and not solo_demos:
		for id in _catalogo.listar():
			var n: Node3D = _catalogo.construir(id, 0, 0)
			_mundo.add_child(n)
			var dim: Vector3 = _catalogo.descriptor(id).get("dimensiones_m", Vector3.ONE)
			var radio := maxf(dim.x, maxf(dim.y, dim.z))
			var dist := clampf(radio * 2.0, 0.9, 3.2)
			_camara(Vector3(0, dim.y * 0.45, 0), Vector3(dist * 0.62, dist * 0.55, -dist * 0.62), 38.0)
			await _foto("modelo_" + str(id))
			n.queue_free()
			await process_frame
		# LOD2 vista lejana de muestra.
		for id in ["sofa_01", "cama_doble_01", "refrigerador_01", "silla_01"]:
			var n: Node3D = _catalogo.construir(id, 0, 2)
			_mundo.add_child(n)
			_camara(Vector3(0, 0.5, 0), Vector3(2.4, 1.8, -2.4), 35.0)
			await _foto("lod2_" + str(id))
			n.queue_free()
			await process_frame

	# --- Escenas demo ---
	if not solo_pilotos and not solo_catalogo:
		for escena in ["Demo_Dormitorio", "Demo_Living", "Demo_Cocina", "Demo_Bano", "Demo_Comedor"]:
			var ps: PackedScene = load("res://scenes/laboratories/mobiliario_v1/%s.tscn" % escena)
			var inst: Node3D = ps.instantiate()
			root.add_child(inst)
			await _esperar(10)
			var img := root.get_texture().get_image()
			var ruta := ProjectSettings.globalize_path(_out + "/demo_" + escena.trim_prefix("Demo_").to_lower() + ".png")
			if img.save_png(ruta) == OK:
				_n += 1
				print("CAPTURA demo_" + escena)
			inst.queue_free()
			_mundo.visible = false
			await _esperar(4)
			_mundo.visible = true

	print("CAPTURAS_FIN n=", _n)
	quit()


func _pilar(id: StringName, foco: Vector3, dist: float, solo: bool) -> void:
	# 6 vistas: frontal, lateral, posterior, superior, tres cuartos, iso.
	var vistas := [
		[Vector3(0, 0.05, -1), 0.0],
		[Vector3(1, 0.05, 0), PI * 0.5],
		[Vector3(0, 0.05, 1), PI],
		[Vector3(0.7, 0.75, -0.7), PI * 0.25],
		[Vector3(0.5, 0.5, -0.5), PI * 0.125],
	]
	var n := _poner(id, Vector3.ZERO)
	for i in vistas.size():
		var dir: Vector3 = vistas[i][0]
		var ang: float = vistas[i][1]
		n.rotation.y = ang
		_camara(foco, dir * dist * 2.4 + Vector3(0, dist * 0.4, 0), 38.0)
		await _foto("piloto_" + str(id) + "_v%d" % i)
	if solo:
		pass
	n.queue_free()
	await process_frame
