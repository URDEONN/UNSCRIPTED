extends SceneTree
## Captura ANTES (línea base deb06e2) en Vulkan Forward+ de los 5 pilotos (+ camión ID 5).

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

const OUT_DIR := "captures/vehiculos_v2/antes"
const SZ := Vector2i(768, 512)
const PILOTOS := [0, 5, 14, 21, 24, 26, 41]

var _vp: SubViewport
var _cam: Camera3D
var _raiz: Node3D
var _mat: ShaderMaterial

func _initialize() -> void:
	_setup.call_deferred()

func _setup() -> void:
	if DisplayServer.get_name() == "headless":
		print("ERROR: capturar_antes.gd requiere Vulkan real")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://rendering/shaders/chapa.gdshader")

	_vp = SubViewport.new()
	_vp.size = SZ
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_2X
	root.add_child(_vp)

	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("6b88ab")
	sm.sky_horizon_color = Color("d8d3c4")
	sm.ground_horizon_color = Color("c5bfb0")
	sm.ground_bottom_color = Color("626658")
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, -148, 0)
	sol.light_energy = 1.25
	sol.shadow_enabled = true
	_vp.add_child(sol)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 35, 0)
	fill.light_color = Color("b6cce6")
	fill.light_energy = 0.48
	_vp.add_child(fill)

	var suelo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	suelo.mesh = pm
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("6e7478")
	ms.roughness = 0.94
	suelo.material_override = ms
	_vp.add_child(suelo)

	_raiz = Node3D.new()
	_vp.add_child(_raiz)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.near = 0.1
	_cam.far = 200.0
	_vp.add_child(_cam)
	_cam.current = true

	var taller := Taller.new()
	var metricas := {}
	for pid: int in PILOTOS:
		for h in _raiz.get_children():
			h.free()
		var def := Cat.obtener(pid)
		var sem := 101
		var v := Var.resolver(def, sem)
		var mi := MeshInstance3D.new()
		mi.mesh = taller.modelo(pid, sem)
		mi.material_override = _mat
		if v.usar_tinte:
			mi.set_instance_shader_parameter("usar_tinte", 1.0)
			mi.set_instance_shader_parameter("tinte_chapa", v.pintura)
			mi.set_instance_shader_parameter("desgaste", 0.0)
		else:
			mi.set_instance_shader_parameter("usar_tinte", 0.0)
			mi.set_instance_shader_parameter("desgaste", 0.0)
		_raiz.add_child(mi)
		var aabb := mi.mesh.get_aabb()
		var arr := mi.mesh.surface_get_arrays(0)
		var tris: int = arr[Mesh.ARRAY_INDEX].size() / 3 if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size() / 3
		metricas[str(pid)] = {"id": pid, "nombre": def.nombre, "real": def.real, "triangulos": tris, "aabb_size": [aabb.size.x, aabb.size.y, aabb.size.z]}

		await _snap(aabb, 145.0, 18.0, "id%02d_frente34" % pid)
		await _snap(aabb, -35.0, 18.0, "id%02d_trasera34" % pid)
		await _snap(aabb, 0.0, 14.0, "id%02d_trasera" % pid)

	var f := FileAccess.open("res://" + OUT_DIR + "/metricas_antes.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(metricas, "\t"))
	f.close()
	print("CAPTURA_ANTES_OK")
	quit(0)

func _snap(aabb: AABB, yaw_deg: float, pitch_deg: float, nombre: String) -> void:
	var centro := aabb.get_center()
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)).normalized()
	var dist := maxf(4.2, aabb.size.length() * 1.18)
	_cam.look_at_from_position(centro + dir * dist, centro, Vector3.UP)
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + nombre + ".png"))
