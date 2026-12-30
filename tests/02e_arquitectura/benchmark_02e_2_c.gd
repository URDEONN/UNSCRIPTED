extends SceneTree
## Benchmark real en Vulkan Forward+ (1920×1080) para Sprint 02E.2-C (Builder V3).
## Mide FPS, 1% low, ms promedio, draw calls, memoria y tiempos de:
##   - Nivelación de terreno
##   - Confirmación de vivienda + registro urbano + colisiones
##   - Generación de miniaturas 3D (8 categorías)
##   - Reconstrucción de techo compuesto
##   - Conducción junto a viviendas personalizadas en Barrio02B real

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const CatalogoMini = preload("res://ui/02e_arquitectura/catalogo_miniaturas_arq.gd")
const RegUrbano = preload("res://world/urbanismo/arquitectura_editor/registro_urbano_arq.gd")

const CALENTAMIENTO := 30
const MUESTRAS := 90
const DIR_OUT := "res://captures/02e_2_arquitectura"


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
	print("BENCH_V3_ROW ", JSON.stringify(res))
	return res


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("El benchmark 02E.2-C requiere modo gráfico Vulkan Forward+.")
		quit(2)
		return
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR_OUT))

	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var packed_lab: PackedScene = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn")
	var lab := packed_lab.instantiate()
	root.add_child(lab)
	lab.panel.visible = false
	lab.configurar_pendiente(0.20)
	var ctrl = lab.controlador
	var docs := Demos.construir_y_guardar_todas(ctrl, false)

	var ops := {}
	ctrl.cargar_documento(docs[1])
	var t0 := Time.get_ticks_usec()
	ctrl.preparar_terreno_vivienda("radier")
	ops["nivelacion_radier_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	t0 = Time.get_ticks_usec()
	ctrl.generar_techo_automatico("dos_aguas", "teja")
	ops["reconstruccion_techo_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	t0 = Time.get_ticks_usec()
	ctrl.confirmar_vivienda(false)
	ops["confirmacion_vivienda_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	var cm := CatalogoMini.new()
	root.add_child(cm)
	t0 = Time.get_ticks_usec()
	for pair: Array in [
		["bp", "PUERTAS", "principal"], ["bv", "VENTANAS", "mediana"],
		["be", "ESCALERAS", "en_l"], ["bt", "TECHOS", "dos_aguas"],
		["bm", "PAREDES", "ladrillo"], ["bs", "SUELOS", "ceramica"],
		["bx", "EXTERIOR", "porche"], ["br", "TERRENO", "radier"],
	]:
		await cm.obtener_miniatura(lab, str(pair[0]), str(pair[1]), str(pair[2]))
	ops["generacion_8_miniaturas_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)
	cm.queue_free()
	print("BENCH_V3_OPS ", JSON.stringify(ops))

	var resultados: Array[Dictionary] = []
	lab.enfocar(Vector3(0, 2, 0), 28.0, -0.55, -0.45)
	resultados.append(await _medir_escenario("lab_radier_pendiente_20pct"))
	lab.queue_free()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	# Barrio02B real con casa personalizada + radier + colisiones
	var packed_b: PackedScene = load("res://scenes/main/Barrio02B.tscn")
	var barrio := packed_b.instantiate()
	root.add_child(barrio)
	for _k in 12:
		await RenderingServer.frame_post_draw
	if barrio.menu and barrio.menu.aviso:
		barrio.menu.aviso.hide()
	var pos_b := Vector3(70.0, barrio.mapa.altura(70.0, 11.0), 11.0)
	barrio.camara.foco = pos_b
	barrio.camara.size = 44.0
	barrio.camara.objetivo = 44.0
	barrio.camara.giro = -24.0
	barrio.camara.angulo = 42.0
	barrio.camara.actualizar()
	resultados.append(await _medir_escenario("barrio02b_v3_base"))

	var ia = barrio.editor.integrador_arq
	ia.controlador.activar(ia._contexto_mundo())
	var d_cab := Demos.construir_casa_04_cabana(ia.controlador, pos_b)
	ia.controlador.cargar_documento(d_cab)
	ia.controlador.preparar_terreno_vivienda("radier")
	ia.confirmar_y_salir()
	resultados.append(await _medir_escenario("barrio02b_v3_casa_radier_colisiones"))

	barrio.queue_free()

	var out_path := ProjectSettings.globalize_path(DIR_OUT.path_join("benchmark_02e_2_c.json"))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"renderer": RenderingServer.get_current_rendering_method(),
			"gpu": RenderingServer.get_video_adapter_name(),
			"godot": Engine.get_version_info().get("string", ""),
			"resolucion": "1920x1080",
			"operaciones_ms": ops,
			"resultados": resultados,
		}, "\t"))
		f.close()
	print("BENCH_V3_OK ", out_path)
	quit(0)
