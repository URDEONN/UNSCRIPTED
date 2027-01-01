extends SceneTree
## Captura de secuencias reales de marcha de los cinco modelos Humanos V1.
## Ejecucion grafica: godot --path . --script res://tests/humanos_v1/secuencia_03f.gd -- --salida .local/03f/animaciones

const HUMANO := preload("res://rendering/humanos_v1/humano_v1.tscn")
const ARQUETIPOS := ["H01", "H02", "H03", "H04", "H05"]
const ETAPAS := [
	{"nombre": "lenta", "accion": &"caminar", "velocidad": 0.65},
	{"nombre": "normal", "accion": &"caminar", "velocidad": 1.25},
	{"nombre": "rapida", "accion": &"caminar", "velocidad": 1.8},
	{"nombre": "carrera", "accion": &"correr", "velocidad": 3.4},
]
const VISTAS := [
	{"nombre": "frente", "offset": Vector3(0, 1.05, -5.8), "fov": 38.0},
	{"nombre": "espalda", "offset": Vector3(0, 1.05, 5.8), "fov": 38.0},
	{"nombre": "perfil_izquierdo", "offset": Vector3(-5.8, 1.05, 0), "fov": 38.0},
	{"nombre": "perfil_derecho", "offset": Vector3(5.8, 1.05, 0), "fov": 38.0},
	{"nombre": "isometrica", "offset": Vector3(4.2, 3.7, -4.2), "fov": 42.0},
]

var _camara: Camera3D
var _salida := ".local/03f/animaciones"
var _ciudadanos: Array[Node3D] = []
var _fallos := 0
var _grabar_secuencias := false


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("03F_CAPTURAS_REQUIERE_GRAFICOS")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	_grabar_secuencias = "--secuencias" in args
	var indice := args.find("--salida")
	if indice >= 0 and indice + 1 < args.size():
		_salida = args[indice + 1]
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var ruta := ProjectSettings.globalize_path(_salida)
	DirAccess.make_dir_recursive_absolute(ruta)
	var archivo_csv := ruta.path_join("movimiento.csv")
	if FileAccess.file_exists(archivo_csv):
		DirAccess.remove_absolute(archivo_csv)
	_preparar_escena()
	for i in ARQUETIPOS.size():
		var humano := HUMANO.instantiate() as Node3D
		root.add_child(humano)
		humano.position = Vector3((i - 2) * 1.35, 0, 0)
		humano.configurar({"id": 9100 + i, "semilla": 5081 + i * 173, "arquetipo": ARQUETIPOS[i], "lod": 0})
		_ciudadanos.append(humano)
	await process_frame

	for etapa: Dictionary in ETAPAS:
		for humano: Node3D in _ciudadanos:
			humano.establecer_accion(etapa["accion"])
			humano.establecer_movimiento(Vector3(0, 0, -float(etapa["velocidad"])), Vector3(0, 0, -1))
		for vista: Dictionary in VISTAS:
			_configurar_vista(vista)
			_distribuir_frente_a_camara()
			await _esperar(14)
			var nombre := "%s_%s" % [etapa["nombre"], vista["nombre"]]
			var archivo := ruta.path_join("%s.png" % nombre)
			var imagen := get_root().get_texture().get_image()
			if imagen == null or imagen.is_empty() or imagen.save_png(archivo) != OK:
				push_error("No se pudo guardar captura: " + archivo)
				_fallos += 1
			else:
				print("03F_CAPTURA_OK ", archivo)
			# Registrar las fases reales del ciclo, articulaciones y velocidades.
			_registrar_estado(ruta.path_join("movimiento.csv"), nombre)
		# Primer plano animado de cada arquetipo.
		for i in _ciudadanos.size():
			for j in _ciudadanos.size():
				_ciudadanos[j].position = Vector3.ZERO if j == i else Vector3(100 + j * 5, 0, 0)
			_configurar_vista({"nombre": "primer_plano", "offset": Vector3(0.0, 0.15, -3.8), "fov": 50.0}, _ciudadanos[i].global_position + Vector3(0, 0.9, 0))
			await _esperar(14)
			var archivo_cerca := ruta.path_join("%s_cerca_%s.png" % [etapa["nombre"], ARQUETIPOS[i]])
			var imagen_cerca := get_root().get_texture().get_image()
			if imagen_cerca.save_png(archivo_cerca) != OK:
				push_error("No se pudo guardar captura: " + archivo_cerca)
				_fallos += 1

	if _grabar_secuencias:
		await _grabar_marcha(ruta)
	print("03F_SECUENCIA_RESUMEN etapas=4 vistas=5 modelos=5 fallos=", _fallos)
	quit(1 if _fallos else 0)


func _grabar_marcha(ruta: String) -> void:
	var camaras := VISTAS.duplicate()
	camaras.append({"nombre": "cerca", "offset": Vector3(-2.5, 0.15, -2.2), "fov": 38.0})
	for humano: Node3D in _ciudadanos:
		humano.establecer_accion(&"caminar")
		humano.establecer_movimiento(Vector3(0, 0, -1.25), Vector3(0, 0, -1))
	for vista: Dictionary in camaras:
		_configurar_vista(vista)
		_distribuir_frente_a_camara()
		if vista.nombre == "cerca":
			for i in _ciudadanos.size():
				_ciudadanos[i].position = Vector3.ZERO if i == 2 else Vector3(100 + i * 5, 0, 0)
		var carpeta := ruta.path_join("secuencias").path_join(vista.nombre)
		DirAccess.make_dir_recursive_absolute(carpeta)
		await _esperar(24)
		for cuadro in 20:
			for tick in 4:
				var avance := Vector3(0.0, 0.0, -1.25 / 60.0)
				for humano: Node3D in _ciudadanos:
					humano.position += avance
				_camara.position += avance
				await process_frame
			await RenderingServer.frame_post_draw
			var imagen := root.get_texture().get_image()
			if imagen.is_empty() or imagen.save_png(carpeta.path_join("%03d.png" % cuadro)) != OK:
				_fallos += 1
				push_error("No se pudo guardar cuadro %s/%d" % [vista.nombre, cuadro])
		print("03F_SECUENCIA_OK %s cuadros=20 fps=15" % vista.nombre)


func _preparar_escena() -> void:
	var mundo := WorldEnvironment.new()
	var entorno := Environment.new()
	entorno.background_mode = Environment.BG_COLOR
	entorno.background_color = Color("a8bdd8")
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color("c8d0db")
	entorno.ambient_light_energy = 0.8
	mundo.environment = entorno
	root.add_child(mundo)
	var suelo := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(30, 0.2, 30)
	suelo.mesh = caja
	suelo.position.y = -0.1
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("aaa49d")
	material.roughness = 1.0
	suelo.material_override = material
	root.add_child(suelo)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-45, -35, 0)
	luz.light_energy = 1.3
	root.add_child(luz)
	_camara = Camera3D.new()
	_camara.current = true
	_camara.far = 60.0
	root.add_child(_camara)


func _configurar_vista(vista: Dictionary, foco := Vector3(0, 0.9, 0)) -> void:
	_camara.position = foco + vista["offset"]
	_camara.look_at(foco, Vector3.UP)
	_camara.fov = vista["fov"]


func _distribuir_frente_a_camara() -> void:
	var derecha := _camara.global_basis.x
	derecha.y = 0.0
	derecha = derecha.normalized()
	for i in _ciudadanos.size():
		_ciudadanos[i].position = derecha * (i - 2) * 1.35


func _esperar(cuadros: int) -> void:
	for _i in cuadros:
		await process_frame


func _registrar_estado(archivo: String, etapa: String) -> void:
	var existe := FileAccess.file_exists(archivo)
	var csv := FileAccess.open(archivo, FileAccess.READ_WRITE if existe else FileAccess.WRITE)
	if csv == null:
		push_error("No se pudo abrir CSV de movimiento")
		_fallos += 1
		return
	if existe:
		csv.seek_end()
	else:
		csv.store_line("muestra,arquetipo,velocidad_m_s,indice_rodilla_izq,indice_rodilla_der,pie_izq_y,pie_der_y")
	for i in _ciudadanos.size():
		var humano: Node3D = _ciudadanos[i]
		var esqueleto := humano.get_node_or_null("Visual/Armature/Skeleton3D") as Skeleton3D
		if esqueleto == null:
			var esqueletos := humano.find_children("*", "Skeleton3D", true, false)
			if not esqueletos.is_empty():
				esqueleto = esqueletos[0]
		if esqueleto == null:
			push_error("Skeleton3D ausente en " + ARQUETIPOS[i])
			_fallos += 1
			continue
		var huesos := {}
		for nombre in [&"pantorrilla_izq", &"pantorrilla_der", &"pie_izq", &"pie_der"]:
			var indice := esqueleto.find_bone(String(nombre))
			if indice < 0:
				push_error("Hueso ausente: " + str(nombre) + " en " + ARQUETIPOS[i])
				_fallos += 1
				continue
			huesos[nombre] = indice
		var velocidad: Vector3 = humano.get("_velocidad")
		var flex_izq := esqueleto.get_bone_pose_rotation(huesos[&"pantorrilla_izq"]).get_euler().x
		var flex_der := esqueleto.get_bone_pose_rotation(huesos[&"pantorrilla_der"]).get_euler().x
		var pie_izq := esqueleto.get_bone_global_pose(huesos[&"pie_izq"]).origin.y
		var pie_der := esqueleto.get_bone_global_pose(huesos[&"pie_der"]).origin.y
		csv.store_line("%s,%s,%.3f,%.5f,%.5f,%.5f,%.5f" % [etapa, ARQUETIPOS[i], Vector2(velocidad.x, velocidad.z).length(), flex_izq, flex_der, pie_izq, pie_der])
	csv.close()
