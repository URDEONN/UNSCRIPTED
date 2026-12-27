extends SceneTree
## Captura masiva D2: 2 vistas por modelo (40 x 2 = 80) + 1 vista por
## categoria + manifiesto JSON con metadatos. Uso (ventana real, no headless):
##   godot --path . --resolution 1280x720 --script res://tests/infraestructura_procedural/capturar_todos.gd

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")

var _vp: SubViewport = null
var _cam: Camera3D = null
var _luz: DirectionalLight3D = null
var _mundo: Node3D = null
var _manifest := {"modelos": {}}


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	_setup_viewport()
	await _capturar_modelos()
	await _capturar_categorias()
	_guardar_manifest()
	quit(0)


func _setup_viewport() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(960, 540)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_mundo = Node3D.new()
	_vp.add_child(_mundo)
	# Suelo neutro.
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(80, 80)
	suelo.mesh = plano
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6f7a72")
	mat.roughness = 0.95
	suelo.material_override = mat
	_mundo.add_child(suelo)
	# Luz direccional + ambiente.
	_luz = DirectionalLight3D.new()
	_luz.rotation_degrees = Vector3(-50, -30, 0)
	_luz.light_energy = 1.1
	_vp.add_child(_luz)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("87a8c8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8c8d8")
	e.ambient_light_energy = 0.6
	env.environment = e
	_vp.add_child(env)
	_cam = Camera3D.new()
	_cam.fov = 40
	_vp.add_child(_cam)
	_cam.current = true


func _limpiar() -> void:
	for h in _mundo.get_children():
		if h is MeshInstance3D and h.mesh is PlaneMesh:
			continue
		h.queue_free()


func _instanciar(id: String, lod := 0) -> Dictionary:
	_limpiar()
	var res := Catalogo.construir(id, 1, lod, true, 4000)
	var m := MeshInstance3D.new()
	m.mesh = res.malla
	m.material_override = Mat.material()
	_mundo.add_child(m)
	if res.get("emisiva") != null and res.emisiva.get_surface_count() > 0:
		var em := MeshInstance3D.new()
		em.mesh = res.emisiva
		em.material_override = res.get("material_emisivo")
		_mundo.add_child(em)
	return res


func _apuntar(centro: Vector3, distancia: float, yaw_deg: float, pitch_deg: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_cam.position = centro + dir * distancia
	_cam.look_at(centro)


func _guardar(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var dir := "res://captures/infraestructura/d2"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var ruta := "%s/%s.png" % [dir, nombre]
	var err := img.save_png(ruta)
	print("CAPTURA %s err=%d" % [ruta, err])


func _capturar_modelos() -> void:
	var ids := Catalogo.ids()
	for id in ids:
		var info := Catalogo.info(id)
		var res := _instanciar(id, 0)
		var meta: Dictionary = res.get("meta", {})
		var altura: float = meta.get("altura", 3.0)
		var huella: Vector2 = info.huella
		var dist := clampf(maxf(altura * 1.6, maxf(huella.x, huella.y) * 2.2), 4.0, 30.0)
		var centro := Vector3(0, altura * 0.5, 0)
		_manifest.modelos[id] = {"nombre": info.nombre, "categoria": info.categoria,
			"huella": [huella.x, huella.y], "altura": altura}
		# Vista frontal (-Z) levemente elevada.
		_apuntar(centro, dist, 0.0, 18.0)
		await _guardar("%s_frente" % id)
		# Vista trasera/angulo complementario.
		_apuntar(centro, dist * 1.05, 160.0, 22.0)
		await _guardar("%s_angulo" % id)


func _capturar_categorias() -> void:
	for cat in Catalogo.CATEGORIAS:
		var ids := Catalogo.por_categoria(cat)
		_limpiar()
		# Fila de modelos espaciados por huella.
		var x := 0.0
		var max_h := 1.0
		for id in ids:
			var info := Catalogo.info(id)
			var res := Catalogo.construir(id, 1, 1, true, 4000)
			var m := MeshInstance3D.new()
			m.mesh = res.malla
			m.material_override = Mat.material()
			m.position = Vector3(x, 0, 0)
			_mundo.add_child(m)
			if res.get("emisiva") != null and res.emisiva.get_surface_count() > 0:
				var em := MeshInstance3D.new()
				em.mesh = res.emisiva
				em.material_override = res.get("material_emisivo")
				em.position = Vector3(x, 0, 0)
				_mundo.add_child(em)
			max_h = maxf(max_h, res.get("meta", {}).get("altura", 3.0))
			x += maxf(info.huella.x, info.huella.y) + 2.0
		_apuntar(Vector3(x * 0.5 - 2.0, max_h * 0.45, 0), x * 0.55 + 8.0, 0.0, 20.0)
		await _guardar("categoria_%s" % cat)


func _guardar_manifest() -> void:
	var dir := "res://captures/infraestructura/d2"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open("%s/manifest.json" % dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(_manifest, "  "))
	f.close()
	print("MANIFIESTO %s/manifest.json" % dir)
