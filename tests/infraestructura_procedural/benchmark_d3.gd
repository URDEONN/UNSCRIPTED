extends SceneTree
## Benchmark real Vulkan Forward+ para infraestructura procedural D3.
## Desactiva VSync y Engine.max_fps temporalmente solo dentro de esta medicion.
## Mide n = 50, 100, 200, 500, 1000, 2000 en 960x540 y 1280x720 (+ sombras OFF + luces noche).
## Uso: godot --path . -s tests/infraestructura_procedural/benchmark_d3.gd

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")

const CANTIDADES := [50, 100, 200, 500, 1000, 2000]
const RESOLUCIONES := [Vector2i(960, 540), Vector2i(1280, 720)]
const WARMUP := 30
const MUESTRAS := 100
const OUT_JSON := "captures/infraestructura/d3/benchmark_d3.json"

var _escena := Node3D.new()
var _sol := DirectionalLight3D.new()
var _env := WorldEnvironment.new()
var _cam := Camera3D.new()
var _luces_noche: Array[OmniLight3D] = []
var _mallas_cache := {}
var _raiz_inst := Node3D.new()


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		print("ERROR: benchmark_d3.gd requiere Vulkan Forward+, no headless.")
		quit(2)
		return
	var vsync_prev := DisplayServer.window_get_vsync_mode()
	var fps_prev := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	root.add_child(_escena)
	_sol.rotation_degrees = Vector3(-48, -32, 0)
	_sol.shadow_enabled = true
	_sol.directional_shadow_max_distance = 160.0
	_escena.add_child(_sol)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("89a8c6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0dbe6")
	env.ambient_light_energy = 0.55
	_env.environment = env
	_escena.add_child(_env)

	var suelo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(500, 500)
	suelo.mesh = pm
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("5d6a54")
	ms.roughness = 0.96
	suelo.material_override = ms
	_escena.add_child(suelo)

	_escena.add_child(_raiz_inst)

	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 64.0
	_cam.far = 400.0
	_escena.add_child(_cam)
	_cam.look_at_from_position(Vector3(45, 58, 45), Vector3.ZERO, Vector3.UP)
	_cam.current = true

	# Pre-cachear las 40 mallas LOD0 para medir render real (no generacion).
	var ids := Catalogo.ids()
	for id: String in ids:
		_mallas_cache[id] = Catalogo.construir(id, 1, 0, true, 4000)

	# Crear pool de 16 OmniLight3D para prueba nocturna.
	for i in 16:
		var l := OmniLight3D.new()
		l.position = Vector3((i % 4 - 1.5) * 18.0, 6.0, (int(i / 4) - 1.5) * 18.0)
		l.light_color = Color("ffd090")
		l.light_energy = 2.6
		l.omni_range = 18.0
		l.visible = false
		_escena.add_child(l)
		_luces_noche.append(l)

	var resultados := {
		"gpu": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_video_adapter_api_version(),
		"godot": Engine.get_version_info().string,
		"warmup_frames": WARMUP,
		"muestras_frames": MUESTRAS,
		"resultados": [],
	}

	for res: Vector2i in RESOLUCIONES:
		DisplayServer.window_set_size(res)
		for n: int in CANTIDADES:
			_construir_multimesh(ids, n)
			var m := await _medir("%dx%d_n%d_dia_sombrasON" % [res.x, res.y, n], res, n, true, false)
			resultados.resultados.append(m)

	# Coste de sombras y coste de iluminacion nocturna en n=500, 1280x720.
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_construir_multimesh(ids, 500)
	resultados.resultados.append(await _medir("1280x720_n500_dia_sombrasOFF", Vector2i(1280, 720), 500, false, false))
	resultados.resultados.append(await _medir("1280x720_n500_noche_16luces", Vector2i(1280, 720), 500, true, true))

	DisplayServer.window_set_vsync_mode(vsync_prev)
	Engine.max_fps = fps_prev

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_JSON.get_base_dir()))
	var f := FileAccess.open(ProjectSettings.globalize_path("res://" + OUT_JSON), FileAccess.WRITE)
	f.store_string(JSON.stringify(resultados, "\t"))
	f.close()
	print("BENCHMARK_D3_OK: ", OUT_JSON)
	quit(0)


func _construir_multimesh(ids: Array, total: int) -> void:
	for h in _raiz_inst.get_children():
		_raiz_inst.remove_child(h)
		h.queue_free()
	var por_id := {}
	var cols := int(ceil(sqrt(float(total))))
	for i in total:
		var id: String = ids[i % ids.size()]
		if not por_id.has(id):
			por_id[id] = []
		var r := int(i / cols)
		var c := i % cols
		var p := Vector3((c - cols * 0.5) * 4.5, 0.0, (r - cols * 0.5) * 4.5)
		por_id[id].append(Transform3D(Basis(Vector3.UP, float(i % 4) * PI * 0.5), p))

	for id: String in por_id:
		var xfs: Array = por_id[id]
		var data: Dictionary = _mallas_cache[id]
		for cm: String in ["malla", "vidrio", "agua", "emisiva"]:
			var mm_mesh: ArrayMesh = data.get(cm)
			if mm_mesh == null or mm_mesh.get_surface_count() == 0:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mm_mesh
			mm.instance_count = xfs.size()
			for j in xfs.size():
				mm.set_instance_transform(j, xfs[j])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			match cm:
				"malla":
					mmi.material_override = Mat.material()
				"vidrio":
					mmi.material_override = Mat.material_vidrio_translucido()
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				"agua":
					mmi.material_override = Mat.material_agua()
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				"emisiva":
					mmi.material_override = data.get("material_emisivo", Mat.material_led(true, 3600))
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_raiz_inst.add_child(mmi)


func _medir(etiqueta: String, res: Vector2i, n: int, sombras: bool, noche: bool) -> Dictionary:
	_sol.shadow_enabled = sombras
	_sol.light_energy = 0.25 if noche else 1.25
	_env.environment.background_color = Color("101622") if noche else Color("89a8c6")
	_env.environment.ambient_light_energy = 0.24 if noche else 0.55
	for l: OmniLight3D in _luces_noche:
		l.visible = noche

	for _w in WARMUP:
		await process_frame

	var times: Array[float] = []
	times.resize(MUESTRAS)
	var t_prev := Time.get_ticks_usec()
	for i in MUESTRAS:
		await process_frame
		var t_now := Time.get_ticks_usec()
		times[i] = float(t_now - t_prev) / 1000.0
		t_prev = t_now

	times.sort()
	var sum := 0.0
	for dt: float in times:
		sum += dt
	var avg_ms := sum / float(MUESTRAS)
	var p95_ms := times[int(MUESTRAS * 0.95)]
	var p99_ms := times[int(MUESTRAS * 0.99)]
	var low1_cnt := maxi(1, int(MUESTRAS * 0.01))
	var low1_sum := 0.0
	for k in low1_cnt:
		low1_sum += times[MUESTRAS - 1 - k]
	var low1_fps := 1000.0 / maxf(0.001, low1_sum / float(low1_cnt))
	var avg_fps := 1000.0 / maxf(0.001, avg_ms)
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)

	print("BENCH %-30s | FPS=%6.1f | 1%%low=%6.1f | avg=%5.2fms | p95=%5.2f | p99=%5.2f | draws=%4d | tris=%7d | mem=%.1fMB" % [
		etiqueta, avg_fps, low1_fps, avg_ms, p95_ms, p99_ms, draws, prims, mem_mb])
	return {
		"etiqueta": etiqueta,
		"resolucion": "%dx%d" % [res.x, res.y],
		"instancias": n,
		"sombras": sombras,
		"noche": noche,
		"fps_avg": snappedf(avg_fps, 0.1),
		"fps_1pct_low": snappedf(low1_fps, 0.1),
		"frame_ms_avg": snappedf(avg_ms, 0.01),
		"frame_ms_p95": snappedf(p95_ms, 0.01),
		"frame_ms_p99": snappedf(p99_ms, 0.01),
		"draw_calls": draws,
		"triangulos": prims,
		"mem_static_mb": snappedf(mem_mb, 0.1),
	}
