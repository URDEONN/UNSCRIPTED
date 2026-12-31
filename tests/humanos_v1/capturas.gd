extends SceneTree
## Capturas reales del piloto H01 y los cinco arquetipos (Sprint 03B).
## Requiere modo gráfico real (Vulkan). Salida: captures/03b_humanos_v1/
## Uso: godot --path . --script res://tests/humanos_v1/capturas.gd

const ESCENA := "res://rendering/humanos_v1/humano_v1.tscn"

var _out := "res://captures/03b_humanos_v1"
var _cam: Camera3D
var _n := 0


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
	var mundo := Node3D.new()
	root.add_child(mundo)
	var suelo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(250, 0.2, 250)
	suelo.mesh = bm
	suelo.position = Vector3(0, -0.1, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("a49a95")
	sm.roughness = 1.0
	suelo.material_override = sm
	mundo.add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48, -150, 0)
	sol.light_energy = 1.23
	sol.light_color = Color("fff0df")
	sol.shadow_enabled = true
	mundo.add_child(sol)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("c6bbb7")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ddd0c7")
	e.ambient_light_energy = 0.43
	env.environment = e
	mundo.add_child(env)
	_cam = Camera3D.new()
	root.add_child(_cam)
	_cam.current = true


func _humano(datos: Dictionary, pos := Vector3.ZERO) -> Node3D:
	var escena: PackedScene = load(ESCENA)
	var h: Node3D = escena.instantiate()
	root.add_child(h)
	h.position = pos
	h.configurar(datos)
	return h


func _camara(foco: Vector3, offset: Vector3, fov := 40.0) -> void:
	_cam.position = foco + offset
	_cam.look_at(foco, Vector3.UP)
	_cam.fov = fov


func _foto(nombre: String) -> void:
	await _esperar(12)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(_out + "/" + nombre + ".png")
	var err := img.save_png(ruta)
	if err == OK:
		_n += 1
		print("CAPTURA ", nombre, " ", img.get_width(), "x", img.get_height())
	else:
		push_error("No se pudo guardar " + ruta)


func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	_escena_base()

	# --- Piloto H01: vistas ortográficas del contrato visual ---
	var h01 := _humano({"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74})
	var foco := Vector3(0, 0.9, 0)
	_camara(foco, Vector3(0, 0.1, -3.4))
	await _foto("h01_frontal")
	_camara(foco, Vector3(3.4, 0.1, 0))
	await _foto("h01_lateral")
	_camara(foco, Vector3(0, 0.1, 3.4))
	await _foto("h01_posterior")
	_camara(foco, Vector3(2.4, 0.3, -2.4))
	await _foto("h01_tres_cuartos")
	_camara(Vector3(0, 0.85, 0), Vector3(3.2, 2.8, -3.2), 45.0)
	await _foto("h01_isometrica")
	for dist in [1.2, 1.8, 2.5, 3.2]:
		_camara(Vector3(0, 1.5, 0), Vector3(0.0, 0.0, dist), 35.0)
		await _foto("h01_dist_%s" % str(dist))
	# Misma altura horizontal pero por el frente (-Z) y con leve picado.
	_camara(Vector3(0, 1.5, 0), Vector3(0.0, 0.0, -2.5), 35.0)
	await _foto("h01_front_h")
	_camara(Vector3(0, 1.2, 0), Vector3(0.0, 0.0, 2.5), 35.0)
	await _foto("h01_back_h12")
	_camara(Vector3(0, 1.5, 0), Vector3(0.0, -0.35, 2.5), 35.0)
	await _foto("h01_back_h_down")

	# --- Caminar (fase media del ciclo) ---
	h01.establecer_accion(&"caminar")
	h01.establecer_movimiento(Vector3(0, 0, -1.3), Vector3(0, 0, -1))
	await _esperar(20)
	_camara(foco, Vector3(2.6, 0.2, -2.2))
	await _foto("h01_caminando")
	h01.establecer_accion(&"quieto")
	h01.establecer_movimiento(Vector3.ZERO, Vector3.ZERO)

	# --- LODs lado a lado ---
	var h1 := _humano({"id": 2, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74, "lod": 1}, Vector3(-1.0, 0, 0))
	var h2 := _humano({"id": 3, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74, "lod": 2}, Vector3(1.0, 0, 0))
	_camara(Vector3(0, 0.9, 0), Vector3(0.4, 0.3, -4.6), 40.0)
	await _foto("h01_lods")
	h1.queue_free()
	h2.queue_free()

	h01.queue_free()
	await process_frame

	# --- Los cinco arquetipos ---
	var xs := [2.04, 1.02, 0.0, -1.02, -2.04]
	var arqs := ["H01", "H02", "H03", "H04", "H05"]
	var grupo: Array = []
	for i in 5:
		var persona := _humano({"id": 10 + i, "semilla": 5000 + i * 137, "arquetipo": arqs[i]}, Vector3(xs[i], 0, 0))
		persona.rotation_degrees.y = -21.0
		grupo.append(persona)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 2.95
	_camara(Vector3(0, 0.94, 0), Vector3(0, 0.58, -5.0))
	await _foto("arquetipos_frontal")
	_camara(Vector3(0, 0.87, 0), Vector3(-1.15, 1.65, -5.0))
	await _foto("arquetipos_iso")
	for hh in grupo:
		hh.queue_free()
	await _esperar(4)
	print("CAPTURAS_FIN n=", _n)
	quit()
