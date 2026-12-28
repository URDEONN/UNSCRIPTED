extends SceneTree
## Benchmark real de flotas V2 (Vulkan Forward+, sin VSync) en 960x540 y 1280x720.
## Compara LOD dinámico vs forzar LOD0 en semilla fija 37127.

const Comarca = preload("res://world/generation/comarca.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Flota = preload("res://rendering/circulacion.gd")

const WARMUP := 25
const MUESTRAS := 80
const RES := [Vector2i(960, 540), Vector2i(1280, 720)]
const FLOTAS := [14, 28, 56] # por carril -> 28, 56, 112 vehículos totales

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("ERROR: benchmark requiere Vulkan real")
		quit(2)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var gpu := RenderingServer.get_video_adapter_name()
	var ver: String = str(Engine.get_version_info().string)
	print("BENCH_ENV gpu=%s godot=%s" % [gpu, ver])

	var resultados := []
	for res: Vector2i in RES:
		root.size = res
		for por_carril: int in FLOTAS:
			for forzar: bool in [false, true]:
				var esc := Node3D.new()
				root.add_child(esc)
				var env := WorldEnvironment.new()
				env.environment = Environment.new()
				env.environment.background_mode = Environment.BG_COLOR
				env.environment.background_color = Color("6b88ab")
				env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				env.environment.ambient_light_color = Color("d8dde4")
				env.environment.ambient_light_energy = 0.65
				esc.add_child(env)
				var sol := DirectionalLight3D.new()
				sol.rotation_degrees = Vector3(-42, -35, 0)
				sol.shadow_enabled = true
				esc.add_child(sol)
				var cam := Camera3D.new()
				cam.fov = 55.0
				esc.add_child(cam)
				cam.make_current()

				var mapa := Comarca.new(37127, Comarca.HISTORICO)
				var tr := Transito.new(mapa, por_carril, 64.0, Transito.CANTIDAD_TIPOS)
				var fl := Flota.new()
				fl.forzar_lod0 = forzar
				esc.add_child(fl)
				fl.montar(tr)

				# Cámara cercana en tercera persona detrás del vehículo 0
				var c0 := fl.coches[0].transform
				cam.look_at_from_position(c0.origin + c0.basis.z * 6.5 + Vector3.UP * 2.5, c0.origin + Vector3.UP * 0.9, Vector3.UP)

				for _w in WARMUP:
					tr.avanzar(1.0 / 60.0)
					fl.actualizar(tr)
					await process_frame

				var times: Array[float] = []
				var draws := 0.0
				var tris := 0.0
				for _m in MUESTRAS:
					var t0 := Time.get_ticks_usec()
					tr.avanzar(1.0 / 60.0)
					fl.actualizar(tr)
					await RenderingServer.frame_post_draw
					var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
					times.append(dt_ms)
					draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)

				times.sort()
				var suma := 0.0
				for x in times:
					suma += x
				var avg_ms := suma / float(times.size())
				var p95_ms := times[int(float(times.size() - 1) * 0.95)]
				var fps := 1000.0 / maxf(0.01, avg_ms)
				var low1 := 1000.0 / maxf(0.01, p95_ms)
				var lods := fl.contar_lods()
				var row := {
					"res": "%dx%d" % [res.x, res.y],
					"flota": tr.flota.size(),
					"modo": "solo_LOD0" if forzar else "LOD_dinamico",
					"fps": snappedf(fps, 0.1),
					"low1": snappedf(low1, 0.1),
					"ms_avg": snappedf(avg_ms, 0.01),
					"ms_p95": snappedf(p95_ms, 0.01),
					"draws": int(round(draws / MUESTRAS)),
					"tris": int(round(tris / MUESTRAS)),
					"lods": [lods.x, lods.y, lods.z],
				}
				resultados.append(row)
				print("BENCH %s n=%d %s fps=%.1f low1=%.1f ms=%.2f p95=%.2f draws=%d tris=%d lods=%s" % [
					row.res, row.flota, row.modo, row.fps, row.low1, row.ms_avg, row.ms_p95, row.draws, row.tris, str(row.lods)
				])
				esc.free()

	var f := FileAccess.open("res://captures/vehiculos_v2/benchmark_v2.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"gpu": gpu, "godot": ver, "resultados": resultados}, "\t"))
	f.close()
	print("BENCH_V2_OK")
	quit(0)
