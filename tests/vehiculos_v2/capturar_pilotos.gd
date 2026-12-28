extends SceneTree
## Captura visual en Vulkan Forward+ de los 5 pilotos V2 (frente 3/4, trasera 3/4, trasera, lateral, LOD0/1/2).

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

const OUT_DIR := "captures/vehiculos_v2/pilotos"
const SZ := Vector2i(768, 512)
const PILOTOS := [0, 5, 14, 21, 24, 26, 41]

var _vp: SubViewport
var _cam: Camera3D
var _raiz: Node3D
var _mat: ShaderMaterial
var _mat_vid: ShaderMaterial

func _initialize() -> void:
	_setup.call_deferred()

func _setup() -> void:
	if DisplayServer.get_name() == "headless":
		print("ERROR: capturar_pilotos.gd requiere Vulkan real")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://rendering/shaders/chapa.gdshader")
	_mat_vid = ShaderMaterial.new()
	_mat_vid.shader = preload("res://rendering/shaders/vidrio_vehiculo.gdshader")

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
	fill.shadow_enabled = false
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
		var def := Cat.obtener(pid)
		var sem := 101
		var ov := {"livery": "plateado_franjas"} if pid == 14 else {}
		var v := Var.resolver(def, sem, ov)
		var t_lods := []
		for lod in 3:
			var mesh := taller.modelo(pid, sem, ov, lod)
			var arr := mesh.surface_get_arrays(0)
			var tris: int = arr[Mesh.ARRAY_INDEX].size() / 3 if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size() / 3
			t_lods.append(tris)
			if lod == 0:
				var aabb := mesh.get_aabb()
				var crist := taller.malla_cristal(pid, sem, ov)
				var g_tris := 0
				if crist != null and crist.get_surface_count() > 0:
					var ga := crist.surface_get_arrays(0)
					g_tris = ga[Mesh.ARRAY_INDEX].size() / 3 if ga[Mesh.ARRAY_INDEX] else ga[Mesh.ARRAY_VERTEX].size() / 3
				print("PILOTO id=%02d (%s) surfs=%d y_min=%.3f len=%.2f/%.2f tris_lod=[%d,%d,%d] glass=%d mat=%s" % [
					pid, def.nombre, mesh.get_surface_count(), aabb.position.y, aabb.size.z, def.largo,
					tris, 0, 0, g_tris, v.matricula_texto
				])
				_mostrar(mesh, crist, v)
				await _snap(aabb, 145.0, 18.0, "id%02d_frente34" % pid)
				await _snap(aabb, -35.0, 18.0, "id%02d_trasera34" % pid)
				await _snap(aabb, 0.0, 14.0, "id%02d_trasera" % pid)
				await _snap(aabb, 90.0, 10.0, "id%02d_lateral" % pid)
			else:
				_mostrar(mesh, null, v)
				await _snap(mesh.get_aabb(), 145.0, 18.0, "id%02d_lod%d" % [pid, lod])
		print("PILOTO_LODS id=%02d: LOD0=%d LOD1=%d LOD2=%d" % [pid, t_lods[0], t_lods[1], t_lods[2]])
		metricas[str(pid)] = {"id": pid, "nombre": def.nombre, "real": def.real, "lods": t_lods, "matricula": v.matricula_texto}

	var f := FileAccess.open("res://" + OUT_DIR + "/metricas_pilotos.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(metricas, "\t"))
	f.close()
	print("CAPTURA_PILOTOS_OK")
	quit(0)

func _mostrar(mesh: ArrayMesh, crist: ArrayMesh, v: Dictionary) -> void:
	for h in _raiz.get_children():
		h.free()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.set_instance_shader_parameter("usar_tinte", 1.0 if v.usar_tinte else 0.0)
	mi.set_instance_shader_parameter("tinte_chapa", v.pintura)
	mi.set_instance_shader_parameter("desgaste", 0.0)
	mi.set_instance_shader_parameter("acabado", v.acabado)
	mi.set_instance_shader_parameter("polarizado", v.polarizado)
	mi.set_instance_shader_parameter("matricula_seed", v.matricula_seed)
	_raiz.add_child(mi)
	if crist != null:
		var gm := MeshInstance3D.new()
		gm.mesh = crist
		gm.material_override = _mat_vid
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gm.set_instance_shader_parameter("polarizado", v.polarizado)
		mi.add_child(gm)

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
