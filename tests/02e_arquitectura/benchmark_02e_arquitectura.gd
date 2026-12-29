extends SceneTree
## Benchmark real en Vulkan Forward+ del constructor arquitectónico 02E-C.
## Mide: 1 vivienda en edición, 10, 50 y 100 viviendas finalizadas (con LOD).

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")

const CALENTAMIENTO := 30
const MUESTRAS := 90


func _initialize() -> void:
	_ejecutar.call_deferred()


func _medir_escenario(nombre: String) -> Dictionary:
	for _i in CALENTAMIENTO:
		await RenderingServer.frame_post_draw
	var times: Array[float] = []
	var prev_us := Time.get_ticks_usec()
	for _j in MUESTRAS:
		await RenderingServer.frame_post_draw
		var now_us := Time.get_ticks_usec()
		times.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
	times.sort()
	var sum_ms := 0.0
	for t: float in times:
		sum_ms += t
	var avg_ms := sum_ms / float(maxf(1.0, float(times.size())))
	var p99_idx := mini(times.size() - 1, int(floor(float(times.size()) * 0.99)))
	var p99_ms := times[p99_idx]
	var fps := 1000.0 / maxf(0.01, avg_ms)
	var low1 := 1000.0 / maxf(0.01, p99_ms)
	var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var res := {
		"escenario": nombre,
		"fps": snappedf(fps, 0.1),
		"low_1pct": snappedf(low1, 0.1),
		"ms_avg": snappedf(avg_ms, 0.01),
		"draw_calls": int(dc),
		"primitivas": int(prims),
		"mem_static_mb": snappedf(mem_mb, 0.1),
	}
	print("BENCH_ROW ", JSON.stringify(res))
	return res


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("El benchmark requiere modo gráfico Vulkan Forward+.")
		quit(2)
		return
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var packed_lab: PackedScene = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn")
	var lab := packed_lab.instantiate()
	root.add_child(lab)
	lab.panel.visible = false
	var ctrl = lab.controlador
	var docs := Demos.construir_y_guardar_todas(ctrl, false)

	var resultados: Array[Dictionary] = []

	# 1 vivienda en edición
	var t0 := Time.get_ticks_usec()
	ctrl.cargar_documento(docs[1])
	var gen_1_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	lab.enfocar(Vector3(0, 2, 0), 28.0, -0.55, -0.45)
	var r1 := await _medir_escenario("1_vivienda_edicion")
	r1["gen_ms"] = snappedf(gen_1_ms, 0.01)
	resultados.append(r1)

	# 10, 50 y 100 viviendas finalizadas
	for total: int in [10, 50, 100]:
		ctrl.limpiar_viviendas_finalizadas()
		var t_g := Time.get_ticks_usec()
		var cols := ceili(sqrt(float(total)))
		for i in total:
			var gx := float(i % cols) - float(cols) * 0.5
			var gz := float(i / cols) - float(cols) * 0.5
			var d: Dictionary = Datos.clonar_doc(docs[i % docs.size()])
			d["id"] = "bench_%d_%d" % [total, i]
			d["parcela"]["origen_mundo"] = Vector3(gx * 24.0, 0.0, gz * 26.0)
			d["parcela"]["cota_base"] = 0.0
			ctrl.instanciar_vivienda_finalizada(d, false)
		var gen_ms := float(Time.get_ticks_usec() - t_g) / 1000.0
		ctrl.desactivar()
		lab.enfocar(Vector3(0, 2, 0), 55.0 + float(cols) * 14.0, -0.55, -0.55)
		var rn := await _medir_escenario("%d_viviendas_finalizadas" % total)
		rn["gen_ms"] = snappedf(gen_ms, 0.01)
		resultados.append(rn)

	var out_path := ProjectSettings.globalize_path("res://captures/02e_arquitectura/benchmark_02e_c.json")
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"renderer": RenderingServer.get_current_rendering_method(),
			"gpu": RenderingServer.get_video_adapter_name(),
			"godot": Engine.get_version_info().get("string", ""),
			"resolucion": "1280x720",
			"resultados": resultados,
		}, "\t"))
		f.close()
	print("BENCH_OK ", out_path)
	lab.queue_free()
	quit(0)
