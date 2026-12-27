extends SceneTree
## Captura automatizada D3 en Vulkan Forward+ (5 vistas por modelo + LOD1/LOD2 + 7 categorias).
## Preserva captures/infraestructura/d2/ sin modificar.
## Orientacion frontal real: modelos miran a -Z, por lo que `frente` ubica la camara en -Z (yaw=180°).
## Uso: godot --path . -s tests/infraestructura_procedural/capturar_d3.gd

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")

const OUT_DIR := "captures/infraestructura/d3"
const SZ_MODELO := Vector2i(640, 480)
const SZ_CAT := Vector2i(1280, 720)

var _vp: SubViewport
var _cam: Camera3D
var _sol: DirectionalLight3D
var _raiz: Node3D


func _initialize() -> void:
	_setup.call_deferred()


func _setup() -> void:
	if DisplayServer.get_name() == "headless":
		print("ERROR: capturar_d3.gd requiere renderizado real (Vulkan), no headless.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))

	_vp = SubViewport.new()
	_vp.size = SZ_MODELO
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_2X
	root.add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("cfd8e2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dce4ec")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	_sol = DirectionalLight3D.new()
	_sol.rotation_degrees = Vector3(-42, -148, 0) # ilumina la cara frontal (-Z) con sombra suave
	_sol.light_energy = 1.25
	_sol.shadow_enabled = true
	_vp.add_child(_sol)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 32, 0)
	fill.light_color = Color("b6cce6")
	fill.light_energy = 0.45
	fill.shadow_enabled = false
	_vp.add_child(fill)

	# Suelo neutro para sombra de contacto.
	var suelo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	suelo.mesh = pm
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("8f979e")
	ms.roughness = 0.96
	suelo.material_override = ms
	_vp.add_child(suelo)

	_raiz = Node3D.new()
	_vp.add_child(_raiz)

	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 200.0
	_vp.add_child(_cam)
	_cam.current = true

	await _capturar_todo()


func _limpiar_raiz() -> void:
	for h in _raiz.get_children():
		_raiz.remove_child(h)
		h.queue_free()


func _instanciar_modelo(id: String, lod: int, pos := Vector3.ZERO) -> Dictionary:
	var res := Catalogo.construir(id, 1, lod, true, 3600)
	var nodo := Node3D.new()
	nodo.position = pos
	_raiz.add_child(nodo)
	var total_aabb := AABB()
	var init := false
	for cm: String in ["malla", "vidrio", "agua", "emisiva"]:
		var mm: ArrayMesh = res.get(cm)
		if mm == null or mm.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mm
		match cm:
			"malla":
				mi.material_override = Mat.material()
			"vidrio":
				mi.material_override = Mat.material_vidrio_translucido()
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"agua":
				mi.material_override = Mat.material_agua()
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"emisiva":
				mi.material_override = res.get("material_emisivo", Mat.material_led(true, 3600))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo.add_child(mi)
		var bb := mm.get_aabb()
		total_aabb = bb if not init else total_aabb.merge(bb)
		init = true
	return {"nodo": nodo, "aabb": total_aabb, "res": res}


func _encuadrar(aabb: AABB, yaw_deg: float, pitch_deg: float, orto := false, relleno := 0.78) -> void:
	var centro := aabb.get_center()
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)).normalized()
	var right := Vector3.UP.cross(dir).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var up := dir.cross(right).normalized()

	# Proyectar las 8 esquinas del AABB sobre (right, up, dir) para ajuste exacto 75-82%.
	var min_x := INF
	var max_x := -INF
	var min_y := INF
	var max_y := -INF
	var max_d := 0.0
	for ix in 2:
		for iy in 2:
			for iz in 2:
				var p := Vector3(
					aabb.position.x + aabb.size.x * ix,
					aabb.position.y + aabb.size.y * iy,
					aabb.position.z + aabb.size.z * iz
				) - centro
				min_x = minf(min_x, p.dot(right))
				max_x = maxf(max_x, p.dot(right))
				min_y = minf(min_y, p.dot(up))
				max_y = maxf(max_y, p.dot(up))
				max_d = maxf(max_d, absf(p.dot(dir)))
	var w_proj := maxf(0.25, max_x - min_x)
	var h_proj := maxf(0.25, max_y - min_y)
	var aspect := float(_vp.size.x) / float(_vp.size.y)

	if orto:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = maxf(h_proj / relleno, (w_proj / aspect) / relleno)
		_cam.position = centro + dir * maxf(10.0, aabb.size.length() * 2.5)
	else:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = 36.0
		var tv := tan(deg_to_rad(_cam.fov * 0.5))
		var th := tv * aspect
		var dist := maxf((h_proj * 0.5) / (tv * relleno), (w_proj * 0.5) / (th * relleno)) + max_d * 0.9
		_cam.position = centro + dir * maxf(0.8, dist)
	_cam.look_at(centro, Vector3.UP)


func _save(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR.path_join(nombre)))


func _capturar_todo() -> void:
	var ids := Catalogo.ids()
	var datos := {}
	var manifest := {"version": "D3", "generado": Time.get_datetime_string_from_system(), "modelos": {}}

	# 1) 5 vistas + LOD1 + LOD2 para cada uno de los 40 modelos.
	_vp.size = SZ_MODELO
	var vistas := [
		["frente", 180.0, 8.0, false],
		["posterior", 0.0, 8.0, false],
		["lateral", 90.0, 8.0, false],
		["isometrica", 145.0, 24.0, false],
		["juego", 145.0, 50.0, true],
	]
	for id: String in ids:
		_limpiar_raiz()
		var inst := _instanciar_modelo(id, 0)
		var aabb: AABB = inst.aabb
		var info := Catalogo.info(id)
		for v: Array in vistas:
			_encuadrar(aabb, float(v[1]), float(v[2]), bool(v[3]), 0.78)
			await process_frame
			await _save("%s_%s.png" % [id, str(v[0])])

		# LOD1 y LOD2 en vista isometrica.
		for lod in [1, 2]:
			_limpiar_raiz()
			var il := _instanciar_modelo(id, lod)
			_encuadrar(il.aabb, 145.0, 24.0, false, 0.78)
			await process_frame
			await _save("%s_lod%d.png" % [id, lod])

		var t0 := Catalogo.triangulos(id, 0)
		var t1 := Catalogo.triangulos(id, 1)
		var t2 := Catalogo.triangulos(id, 2)
		datos[id] = {
			"id": id,
			"nombre": info.nombre,
			"categoria": info.categoria,
			"descripcion": info.descripcion,
			"dimensiones": [snappedf(aabb.size.x, 0.01), snappedf(aabb.size.y, 0.01), snappedf(aabb.size.z, 0.01)],
			"triangulos": [t0, t1, t2],
			"estado": "reparado_d3",
		}
		manifest.modelos[id] = datos[id]
		print("CAPTURA_OK: ", id, " tris=", t0, "/", t1, "/", t2)

	# 2) 7 hojas de alineacion por categoria (1280x720).
	_vp.size = SZ_CAT
	for cat: String in Catalogo.CATEGORIAS:
		_limpiar_raiz()
		var cat_ids := Catalogo.por_categoria(cat)
		var cursor_x := 0.0
		var aabb_all := AABB()
		var first := true
		var instancias_cat: Array[Dictionary] = []
		for cid: String in cat_ids:
			var inst := _instanciar_modelo(cid, 0)
			instancias_cat.append(inst)
		var gap := 1.2 if cat in ["postes", "alumbrado", "semaforos", "paraderos"] else 0.8
		for inst: Dictionary in instancias_cat:
			var b: AABB = inst.aabb
			var dx := cursor_x - b.position.x
			var n3: Node3D = inst.nodo
			n3.position = Vector3(dx, 0.0, 0.0)
			var bm := AABB(b.position + n3.position, b.size)
			aabb_all = bm if first else aabb_all.merge(bm)
			first = false
			cursor_x += maxf(1.0, b.size.x) + gap
		_encuadrar(aabb_all, 162.0, 14.0, false, 0.86)
		await process_frame
		await _save("categoria_%s.png" % cat)
		print("CAT_OK: ", cat, " (", cat_ids.size(), " modelos)")

	# Guardar JSONs de metadatos.
	var fd := FileAccess.open(ProjectSettings.globalize_path("res://" + OUT_DIR.path_join("datos_modelos.json")), FileAccess.WRITE)
	fd.store_string(JSON.stringify(datos, "\t"))
	fd.close()
	var fm := FileAccess.open(ProjectSettings.globalize_path("res://" + OUT_DIR.path_join("manifest.json")), FileAccess.WRITE)
	fm.store_string(JSON.stringify(manifest, "\t"))
	fm.close()

	print("CAPTURA_D3_COMPLETA: 40 modelos x 7 vistas + 7 categorias")
	quit(0)
