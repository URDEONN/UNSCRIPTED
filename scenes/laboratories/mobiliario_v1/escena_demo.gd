extends Node3D
## Escenas de demostración de Mobiliario V1 (Sprint 03E).
## Cada .tscn fija `ambiente` a dormitorio/living/cocina/bano/comedor.
## Habitaciones independientes para evaluar escala y calidad; no sustituyen
## la generación de interiores de Antigravity.
##
## Args: --capturar <dir> captura PNG y sale.

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")

@export var ambiente: StringName = &"dormitorio"

var _catalogo = CATALOGO.new()
var _cam: Camera3D


func _ready() -> void:
	_construir_habitacion()
	_construir_mobiliario()
	_setup_luz()
	_setup_camara()
	var args := OS.get_cmdline_user_args()
	if args.has("--capturar"):
		var idx := args.find("--capturar")
		var out: String = args[idx + 1] if idx + 1 < args.size() else "captures/03e_mobiliario/demos"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var ruta := "%s/%s.png" % [out, ambiente]
		img.save_png(ruta)
		print("CAPTURA ", ruta)
		get_tree().quit()


func _material(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _caja(pos: Vector3, tam: Vector3, color: Color, padre: Node3D = null, rough := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = _material(color, rough)
	mi.position = pos
	(padre if padre != null else self).add_child(mi)
	return mi


func _construir_habitacion() -> void:
	# Piso 4x4 m + zócalo + 2 paredes (esquina), altura 2.6 m.
	var piso_color := Color("b8a888")
	match ambiente:
		&"bano": piso_color = Color("a8b0b4")
		&"cocina": piso_color = Color("a89880")
	_caja(Vector3(0, -0.05, 0), Vector3(4.2, 0.1, 4.2), piso_color)
	# Paredes: fondo (-Z? no: +Z atrás) y lateral. Frente abierto para cámara.
	_caja(Vector3(0, 1.3, 2.0), Vector3(4.2, 2.6, 0.1), Color("d8d0c0"))
	_caja(Vector3(-2.0, 1.3, 0), Vector3(0.1, 2.6, 4.1), Color("d0c8b8"))
	# Zócalo.
	_caja(Vector3(0, 0.06, 1.94), Vector3(4.2, 0.12, 0.02), Color("8a7a62"))
	_caja(Vector3(-1.94, 0.06, 0), Vector3(0.02, 0.12, 4.1), Color("8a7a62"))


func _poner(id: StringName, pos: Vector3, rot_y := 0.0, variante := 0, lod := 0, escala := 1.0) -> Node3D:
	var n := _catalogo.construir(id, variante, lod)
	n.position = pos
	n.rotation.y = rot_y
	if escala != 1.0:
		n.scale = Vector3.ONE * escala
	add_child(n)
	return n


func _construir_mobiliario() -> void:
	match ambiente:
		&"dormitorio": _dormitorio()
		&"living": _living()
		&"cocina": _cocina()
		&"bano": _bano()
		&"comedor": _comedor()


func _dormitorio() -> void:
	# Cama contra pared derecha, cabecera a +Z.
	_poner(&"cama_doble_01", Vector3(0.55, 0, 0.55), PI, 0)
	_poner(&"velador_01", Vector3(-0.85, 0, 1.45), 0, 0)
	# Armario en pared fondo.
	_poner(&"armario_01", Vector3(-1.35, 0, 1.75), 0, 1)
	# Cómoda + espejo + planta.
	_poner(&"comoda_01", Vector3(1.55, 0, 1.70), 0, 2)
	_poner(&"espejo_01", Vector3(-1.75, 0, 0.4), PI * 0.5, 0)
	_poner(&"planta_interior_01", Vector3(1.75, 0.62, 0.55), 0, 0)
	_poner(&"lampara_pie_01", Vector3(-1.5, 0, -1.2), 0, 0)
	_poner(&"estanteria_01", Vector3(1.55, 0, -1.6), 0, 0)
	_poner(&"alfombra_01", Vector3(0.2, 0.0, -0.6), 0, 0)


func _living() -> void:
	# Sofá frente a TV, mesa de centro, alfombra.
	_poner(&"sofa_01", Vector3(0.3, 0, 1.55), PI, 1)
	_poner(&"mesa_centro_01", Vector3(0.3, 0, 0.55), 0, 0)
	_poner(&"televisor_01", Vector3(0.3, 0, -1.85), 0, 0)
	_poner(&"alfombra_02", Vector3(0.3, 0.005, 0.9), 0, 0)
	_poner(&"sillon_01", Vector3(-1.45, 0, 0.4), PI * 0.5 + 0.4, 2)
	_poner(&"lampara_pie_01", Vector3(-1.55, 0, -1.5), 0, 0)
	_poner(&"estanteria_02", Vector3(1.55, 0, -1.6), 0, 0)
	_poner(&"planta_interior_01", Vector3(1.6, 0, 1.5), 0, 0)
	_poner(&"cuadro_01", Vector3(-0.5, 1.5, 1.94), 0, 0)


func _cocina() -> void:
	# Mesón corrido en pared fondo + muebles aéreos.
	_poner(&"meson_cocina_01", Vector3(-0.5, 0, 1.6), 0, 0)
	_poner(&"lavaplatos_01", Vector3(-1.55, 0, 1.6), 0, 0)
	_poner(&"cocina_01", Vector3(1.0, 0, 1.65), 0, 0)
	_poner(&"refrigerador_01", Vector3(1.75, 0, 0.9), -PI * 0.5, 0)
	_poner(&"mueble_aereo_01", Vector3(-0.9, 0, 1.75), 0, 1)
	_poner(&"mueble_aereo_02", Vector3(0.2, 0, 1.78), 0, 0)
	_poner(&"despensa_01", Vector3(-1.75, 0, -0.5), PI * 0.5, 0)
	_poner(&"isla_cocina_01", Vector3(-0.3, 0, -0.3), 0, 1)
	_poner(&"silla_02", Vector3(-0.3, 0, -1.15), 0, 0)
	_poner(&"piso_bar_01", Vector3(1.3, 0, -0.9), -PI * 0.5, 0)


func _bano() -> void:
	# Inodoro + lavamanos + ducha + mueble + espejo.
	_poner(&"inodoro_01", Vector3(1.2, 0, 0.8), -PI * 0.5, 0)
	_poner(&"lavamanos_01", Vector3(1.6, 0, -0.4), -PI * 0.5, 0)
	_poner(&"ducha_01", Vector3(0.9, 0, -1.3), 0, 0)
	_poner(&"mueble_bano_01", Vector3(-0.2, 0, -1.75), 0, 0)
	_poner(&"espejo_01", Vector3(1.85, 0, -0.4), -PI * 0.5, 0)
	_poner(&"tina_01", Vector3(-1.2, 0, -1.2), PI * 0.25, 0)
	_poner(&"alfombra_02", Vector3(0.3, 0.005, 0.4), 0, 0)


func _comedor() -> void:
	# Mesa de comedor + 6 sillas.
	_poner(&"mesa_comedor_01", Vector3(0.2, 0, 0.4), 0, 0)
	for i in 6:
		var ang := TAU * i / 6.0
		var px := 0.2 + cos(ang) * 0.85
		var pz := 0.4 + sin(ang) * 0.85
		# Orientar sillas hacia el centro.
		var rot := atan2(0.2 - px, 0.4 - pz) + PI
		_poner(&"silla_01", Vector3(px, 0, pz), rot, i % 3)
	_poner(&"lampara_techo_01", Vector3(0.2, 2.55, 0.4), 0, 0)
	_poner(&"alfombra_01", Vector3(0.2, 0.005, 0.4), 0, 0)
	_poner(&"estanteria_01", Vector3(-1.6, 0, 1.7), 0, 0)
	_poner(&"planta_interior_02", Vector3(1.7, 2.3, 1.7), 0, 0)


func _setup_luz() -> void:
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, -30, 0)
	sol.light_energy = 1.1
	sol.shadow_enabled = false
	add_child(sol)
	var omni := OmniLight3D.new()
	omni.position = Vector3(0, 2.3, 0)
	omni.light_energy = 0.5
	omni.omni_range = 8.0
	add_child(omni)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("a8bdd8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ccd4dc")
	e.ambient_light_energy = 0.65
	env.environment = e
	add_child(env)


func _setup_camara() -> void:
	_cam = Camera3D.new()
	_cam.far = 100.0
	_cam.position = Vector3(3.4, 2.6, 4.2)
	add_child(_cam)
	_cam.current = true
	_cam.look_at(Vector3(0, 0.6, 0.4), Vector3.UP)
