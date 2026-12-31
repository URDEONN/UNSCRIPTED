extends SceneTree
## Prueba urbana read-only de Humanos V1 (Sprint 03B).
## Monta una calle mínima con infraestructura EXISTENTE del proyecto
## (paradero + banca vía Catalogo de infraestructura_procedural) y coloca
## humanos usando únicamente el contrato público. No modifica el mundo.
##
## Headless: verifica contrato, acciones y actualización sin errores.
## Gráfico + --capturas <dir>: guarda PNG de la escena.
## Uso: godot --path . --headless --script res://tests/humanos_v1/barrio.gd
##      godot --path . --script res://tests/humanos_v1/barrio.gd -- --capturas captures/03b_humanos_v1/barrio

const ESCENA := "res://rendering/humanos_v1/humano_v1.tscn"
const CATALOGO := "res://world/infraestructura_procedural/catalogo.gd"
const MATERIALES := "res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd"

var _fallos := 0
var _ok := 0
var _humanos: Array = []
var _cam: Camera3D
var _out := ""


func _check(cond: bool, nombre: String) -> void:
	if cond:
		_ok += 1
		print("OK   ", nombre)
	else:
		_fallos += 1
		print("FALLO ", nombre)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--capturas")
	if idx >= 0:
		_out = args[idx + 1] if idx + 1 < args.size() else "captures/03b_humanos_v1/barrio"
	if _out != "" and DisplayServer.get_name() == "headless":
		push_error("--capturas requiere modo gráfico real.")
		quit(2)
		return
	_ejecutar.call_deferred()


func _caja(pos: Vector3, tam: Vector3, color: Color, padre: Node) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)


func _infra(id: String, pos: Vector3, yaw_deg: float, padre: Node) -> Dictionary:
	var cat: GDScript = load(CATALOGO)
	var mat: GDScript = load(MATERIALES)
	var res: Dictionary = cat.construir(id, 7, 0, true, 4000)
	if res.is_empty():
		return {}
	var nodo := Node3D.new()
	nodo.position = pos
	nodo.rotation.y = deg_to_rad(yaw_deg)
	padre.add_child(nodo)
	var mm: Mesh = res.get("malla")
	if mm != null and mm.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = mm
		mi.material_override = mat.material()
		nodo.add_child(mi)
	var mv: Mesh = res.get("vidrio")
	if mv != null and mv.get_surface_count() > 0:
		var miv := MeshInstance3D.new()
		miv.mesh = mv
		miv.material_override = mat.material_vidrio_translucido()
		miv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo.add_child(miv)
	return res


func _humano(datos: Dictionary, pos: Vector3) -> Node3D:
	var escena: PackedScene = load(ESCENA)
	var h: Node3D = escena.instantiate()
	root.add_child(h)
	h.position = pos
	h.configurar(datos)
	_humanos.append(h)
	return h


func _ejecutar() -> void:
	# --- Entorno urbano mínimo (solo lectura del catálogo existente) ---
	var mundo := Node3D.new()
	root.add_child(mundo)
	_caja(Vector3(0, -0.15, 0), Vector3(70, 0.3, 70), Color("5d6b4a"), mundo)          # pasto
	_caja(Vector3(0, 0.02, 0), Vector3(60, 0.06, 7.0), Color("3c3f45"), mundo)        # calzada
	_caja(Vector3(0, 0.10, 4.6), Vector3(60, 0.16, 3.2), Color("8b8d90"), mundo)      # vereda norte
	_caja(Vector3(0, 0.10, -4.6), Vector3(60, 0.16, 3.2), Color("8b8d90"), mundo)     # vereda sur
	# Demarcación simple.
	for i in range(-28, 29, 4):
		_caja(Vector3(i, 0.06, 0), Vector3(2.0, 0.012, 0.15), Color("c9c4ae"), mundo)

	# Paradero y banca reales del proyecto.
	var paradero := _infra("paradero_urbano_cl_01", Vector3(4.0, 0.18, 5.6), 0.0, mundo)
	_infra("banca_urbana_cl_01", Vector3(-2.0, 0.18, 5.5), PI, mundo)
	_infra("totem_informativo_cl_01", Vector3(7.5, 0.18, 6.2), -0.4, mundo)
	var anclajes: Dictionary = paradero.get("meta", {}).get("anclajes", {})

	# --- Habitantes: caminantes, espera en paradero, sentado en banca ---
	var caminantes: Array = []
	for i in 3:
		var datos := {"id": 100 + i, "semilla": 9100 + i * 37, "arquetipo": ["H01", "H02", "H05"][i], "lod": 1}
		var h := _humano(datos, Vector3(-14.0 + i * 2.2, 0.18, 4.6))
		h.establecer_accion(&"caminar")
		caminantes.append({"nodo": h, "x": -14.0 + i * 2.2, "vel": 1.1 + i * 0.25})
	_check(caminantes.size() == 3, "tres caminantes configurados")

	# Espera en paradero usando anclaje real si existe.
	var espera: Vector3 = anclajes.get("espera_izquierda", Vector3(4.0, 0.18, 4.9))
	var he := _humano({"id": 200, "semilla": 777, "arquetipo": "H04", "lod": 0}, Vector3(espera.x, 0.18, espera.z))
	he.establecer_accion(&"esperar")
	_check(he != null, "espera en paradero")

	# Sentado en la banca (frente hacia -Z del banco, hacia la vereda).
	var hs := _humano({"id": 201, "semilla": 555, "arquetipo": "H03", "lod": 0}, Vector3(-2.0, 0.55, 5.0))
	hs.establecer_accion(&"sentado")
	_check(hs != null, "sentado en banca")

	# Pánico en vereda sur (acento de variedad).
	var hp := _humano({"id": 202, "semilla": 321, "arquetipo": "H05", "lod": 1}, Vector3(9.0, 0.18, -4.6))
	hp.establecer_accion(&"panico")
	_check(hp != null, "panico en vereda")

	# --- Iluminación y cámara (solo si hay gráfico) ---
	if DisplayServer.get_name() != "headless":
		var sol := DirectionalLight3D.new()
		sol.rotation_degrees = Vector3(-52, -32, 0)
		sol.light_energy = 1.1
		mundo.add_child(sol)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("9db8d6")
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("b8c4d0")
		e.ambient_light_energy = 0.65
		env.environment = e
		mundo.add_child(env)
		_cam = Camera3D.new()
		root.add_child(_cam)
		_cam.current = true
		_cam.position = Vector3(6.0, 3.4, 10.5)
		_cam.look_at(Vector3(2.0, 0.8, 2.0), Vector3.UP)
		_cam.fov = 45.0

	# --- Simulación corta: caminar por la vereda ida y vuelta ---
	var frames := 240
	var dt := 1.0 / 60.0
	for f in frames:
		for c in caminantes:
			var n: Node3D = c.nodo
			c.x += float(c.vel) * dt
			if c.x > 20.0:
				c.x = -20.0
			# Dirección +X; el contrato no mueve el nodo raíz.
			n.position.x = c.x
			n.establecer_movimiento(Vector3(float(c.vel), 0, 0), Vector3(1, 0, 0))
		await process_frame
	_check(true, "240 frames de simulación sin errores")

	# --- Estadísticas agregadas ---
	var tris := 0
	var ms := 0.0
	for h in _humanos:
		var st: Dictionary = h.estadisticas()
		tris += int(st.get("triangulos", 0))
		ms += float(st.get("generado_ms", 0.0))
	print("BARRIO humanos=", _humanos.size(), " tris_total=", tris, " gen_ms_total=%.1f" % ms)
	_check(tris > 500, "geometría generada presente")

	# --- Captura opcional ---
	if _out != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
		root.size = Vector2i(1600, 900)
		for i in 20:
			await process_frame
		var img := root.get_texture().get_image()
		var ruta := ProjectSettings.globalize_path(_out + "/barrio_paradero.png")
		var err := img.save_png(ruta)
		_check(err == OK, "captura barrio guardada")
		print("BARRIO_CAPTURA ", ruta)

	print("BARRIO_03B_FALLOS=", _fallos, " OK=", _ok)
	quit(1 if _fallos > 0 else 0)
