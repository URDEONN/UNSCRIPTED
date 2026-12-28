extends SceneTree
## Demostración visual del sistema modular de cierres continuos (Sprint 02D-B).
## Muestra: tramo recto, esquina + perímetro cerrado, pendiente y cierre
## con portón vehicular + puerta peatonal. Requiere modo gráfico real.
## Uso: godot --path . --script res://tests/cierres_modulares_demo.gd

const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")

var _out := "res://captures/cierres_02d"
var _n := 0
var _cam: Camera3D
var _mundo: Node3D

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("cierres_modulares_demo.gd requiere modo grafico real.")
		quit(2)
		return
	_ejecutar.call_deferred()

func _esperar(n := 10) -> void:
	for i in n:
		await process_frame

func _v3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

func _escena_base() -> void:
	_mundo = Node3D.new()
	root.add_child(_mundo)
	# Suelo plano de prueba.
	var suelo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(160, 0.5, 160)
	suelo.mesh = bm
	suelo.position = Vector3(0, -0.25, -10)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("5d6b46")
	sm.roughness = 1.0
	suelo.material_override = sm
	_mundo.add_child(suelo)
	# Segunda franja de tierra para contraste.
	var terra := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(160, 0.06, 60)
	terra.mesh = bm2
	terra.position = Vector3(0, 0.0, -45)
	var sm2 := StandardMaterial3D.new()
	sm2.albedo_color = Color("6d5c42")
	terra.material_override = sm2
	_mundo.add_child(terra)
	# Sol + ambiente.
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-52, -35, 0)
	sol.light_energy = 1.15
	_mundo.add_child(sol)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("9db8d6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8c4d0")
	e.ambient_light_energy = 0.65
	env.environment = e
	_mundo.add_child(env)
	_cam = Camera3D.new()
	root.add_child(_cam)
	_cam.current = true

func _nodo(pts: Array, estilo: int, ops: Dictionary = {}, pos := Vector3.ZERO) -> MeshInstance3D:
	var arq := Arq.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Cierres.malla(pts, estilo, ops)
	mi.material_override = arq.material
	mi.position = pos
	_mundo.add_child(mi)
	return mi

func _camara(foco: Vector3, offset: Vector3) -> void:
	_cam.position = foco + offset
	_cam.look_at(foco, Vector3.UP)
	_cam.fov = 45.0

func _foto(nombre: String) -> void:
	await _esperar(12)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(_out + "/" + nombre)
	var err := img.save_png(ruta)
	if err == OK:
		_n += 1
		print("CAPTURA ", nombre, " ", img.get_width(), "x", img.get_height())
	else:
		push_error("No se pudo guardar " + ruta)

func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1280, 720)
	_escena_base()

	# --- 01: Tramo recto con tres estilos continuos ---
	_nodo([_v3(0, 0, 0), _v3(12.0, 0, 0)], Cierres.REJA, {"semilla": 11})
	_nodo([_v3(0, 0, 3.0), _v3(9.0, 0, 3.0)], Cierres.PANDERETA, {"semilla": 23})
	_nodo([_v3(0, 0, 6.0), _v3(10.4, 0, 6.0)], Cierres.MALLA, {"semilla": 37})
	_nodo([_v3(0, 0, 9.0), _v3(8.0, 0, 9.0)], Cierres.MADERA, {"semilla": 41})
	_camara(_v3(5.0, 0.8, 4.5), Vector3(0, 9.0, 15.0))
	await _foto("01_tramo_recto.png")

	# --- 02: Esquina + perímetro cerrado rural ---
	_nodo([_v3(20, 0, 0), _v3(20, 0, -7), _v3(13, 0, -7), _v3(13, 0, 0), _v3(20, 0, 0)],
		Cierres.RURAL, {"semilla": 53})
	_nodo([_v3(24, 0, -10), _v3(24, 0, -16), _v3(30, 0, -16), _v3(30, 0, -10), _v3(24, 0, -10)],
		Cierres.MURO_LADRILLO, {"semilla": 67})
	_camara(_v3(25.0, 0.8, -8.0), Vector3(0, 10.0, 14.0))
	await _foto("02_esquina_perimetro.png")

	# --- 03: Pendiente: polilínea ascendente y descendente ---
	_nodo([_v3(40, 0.0, 0), _v3(44, 0.5, 0), _v3(48, 1.0, 0), _v3(52, 1.5, 0)],
		Cierres.REJA, {"semilla": 71})
	_nodo([_v3(40, 1.5, 3.0), _v3(44, 1.0, 3.0), _v3(48, 0.5, 3.0), _v3(52, 0.0, 3.0)],
		Cierres.MURETE_REJA, {"semilla": 83})
	_camara(_v3(46.0, 0.8, 1.5), Vector3(0, 8.0, 14.0))
	await _foto("03_pendiente.png")

	# --- 04: Portón vehicular + puerta peatonal ---
	_nodo([_v3(62, 0, 0), _v3(76, 0, 0)], Cierres.MURETE_REJA, {
		"semilla": 97,
		"aberturas": [
			{"dist": 5.0, "ancho": 3.4, "tipo": "vehicular"},
			{"dist": 10.6, "ancho": 1.15, "tipo": "peatonal"},
		],
	})
	_nodo([_v3(62, 0, -3.5), _v3(76, 0, -3.5)], Cierres.REJA_HORIZONTAL, {"semilla": 101})
	_camara(_v3(69.0, 0.8, -1.8), Vector3(0, 8.5, 15.0))
	await _foto("04_porton_peatonal.png")

	print("ENTORNO engine=%s renderer=%s gpu=%s" % [
		Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name()])
	print("CIERRES_02D_DEMO_OK capturas=%d" % _n)
	quit(0 if _n >= 4 else 1)
