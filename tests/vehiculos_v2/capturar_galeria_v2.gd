extends SceneTree
## Captura visual y validación geométrica de los 59 modelos V2 en Vulkan Forward+.
## Genera:
##   - 59 modelos: frente34, trasera34, trasera, lod1, lod2
##   - Variantes representativas de los 5 pilotos + R34 (3 liveries)
##   - Hojas de contacto por familia (opcional en Python)
##   - captures/vehiculos_v2/datos_vehiculos.json

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

const OUT_DIR := "captures/vehiculos_v2/catalogo"
const SZ := Vector2i(640, 420)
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
		print("ERROR: capturar_galeria_v2.gd requiere Vulkan real")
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
	pm.size = Vector2(90, 90)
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
	var registros := []
	var fallos := 0

	for id in Cat.CANTIDAD_TIPOS:
		var def := Cat.obtener(id)
		var sem := 101 + id * 7
		var ov := {"livery": "plateado_franjas"} if id == 14 else {}
		var v := Var.resolver(def, sem, ov)
		var m0 := taller.modelo(id, sem, ov, 0)
		var g0 := taller.malla_cristal(id, sem, ov)
		var m1 := taller.modelo(id, sem, ov, 1)
		var m2 := taller.modelo(id, sem, ov, 2)
		var t0 := _tris(m0)
		var t1 := _tris(m1)
		var t2 := _tris(m2)
		var tg := _tris(g0) if g0 != null else 0
		var aabb := m0.get_aabb()
		var ok_surf := m0.get_surface_count() == 1
		var ok_y := absf(aabb.position.y) < 0.06
		var ok_len := aabb.size.z >= float(def.largo) - 0.35 and aabb.size.z <= float(def.largo) + 0.95
		if not (ok_surf and ok_y and ok_len):
			fallos += 1
			push_warning("WARN id=%d surf=%d y=%.3f len=%.2f/%.2f" % [id, m0.get_surface_count(), aabb.position.y, aabb.size.z, def.largo])

		_mostrar(m0, g0, v)
		await _snap(aabb, 145.0, 18.0, "id%02d_frente34" % id)
		await _snap(aabb, -35.0, 18.0, "id%02d_trasera34" % id)
		await _snap(aabb, 0.0, 14.0, "id%02d_trasera" % id)

		_mostrar(m1, null, v)
		await _snap(m1.get_aabb(), 145.0, 18.0, "id%02d_lod1" % id)
		_mostrar(m2, null, v)
		await _snap(m2.get_aabb(), 145.0, 18.0, "id%02d_lod2" % id)

		var variantes_imgs := []
		if id == 14:
			for liv: String in ["plateado_franjas", "azul", "negro"]:
				var ovl := {"livery": liv}
				var vl := Var.resolver(def, sem, ovl)
				_mostrar(taller.modelo(id, sem, ovl, 0), taller.malla_cristal(id, sem, ovl), vl)
				var fn := "id14_var_%s.png" % liv
				await _snap(aabb, 145.0, 18.0, fn.trim_suffix(".png"))
				variantes_imgs.append({"etiqueta": liv, "img": fn})
		elif id in PILOTOS:
			for vi in 3:
				var sv := 200 + vi * 73 + id * 19
				var ovv := {"condicion": vi}
				var vv := Var.resolver(def, sv, ovv)
				_mostrar(taller.modelo(id, sv, ovv, 0), taller.malla_cristal(id, sv, ovv), vv)
				var fn := "id%02d_var_%d.png" % [id, vi]
				await _snap(aabb, 145.0, 18.0, fn.trim_suffix(".png"))
				variantes_imgs.append({"etiqueta": "%s · %s · %s" % [Var.etiqueta_condicion(vi), vv.llanta, vv.matricula_texto], "img": fn})

		registros.append({
			"id": id,
			"nombre": def.nombre,
			"real": def.real,
			"familia": def.familia,
			"categoria": Dist.categoria_de(def),
			"trafico": bool(def.trafico),
			"pesado": bool(def.pesado),
			"largo": float(def.largo),
			"ancho": float(def.w) * 2.0,
			"techo": float(def.techo),
			"batalla": float(def.batalla),
			"ejes": int(def.ejes),
			"llanta_var": str(v.llanta),
			"matricula": str(v.matricula_texto),
			"anio": int(v.anio),
			"tris_lod0": t0,
			"tris_cristal": tg,
			"tris_lod1": t1,
			"tris_lod2": t2,
			"y_min": snappedf(aabb.position.y, 0.001),
			"es_piloto": id in PILOTOS,
			"variantes": variantes_imgs,
		})

	var f := FileAccess.open("res://captures/vehiculos_v2/datos_vehiculos.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"total": registros.size(), "fallos_geom": fallos, "modelos": registros}, "\t"))
	f.close()
	print("CAPTURA_GALERIA_V2_OK total=%d fallos_geom=%d" % [registros.size(), fallos])
	quit(0)

func _tris(m: ArrayMesh) -> int:
	if m == null or m.get_surface_count() == 0:
		return 0
	var arr := m.surface_get_arrays(0)
	if arr[Mesh.ARRAY_INDEX]:
		return arr[Mesh.ARRAY_INDEX].size() / 3
	return arr[Mesh.ARRAY_VERTEX].size() / 3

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
	for _i in 2:
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + nombre + ".png"))
