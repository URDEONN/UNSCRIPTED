extends SceneTree
## Benchmark real en Vulkan Forward+ (1920×1080) para Sprint 02E.1-C (Builder V2).
##
## Mide:
##  - Tiempos de operación (apertura, preview, recálculo de habitaciones, mover pared,
##    pintar suelo, generar techo compuesto, instanciar plano).
##  - Escenarios aislados: 1 vivienda en edición, 10, 50 y 100 viviendas finalizadas.
##  - Escenario real Barrio02B: base y con vivienda personalizada confirmada.
## Guarda JSON en `res://captures/02e_1_arquitectura/benchmark_02e_1_c.json`.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")

const CALENTAMIENTO := 30
const MUESTRAS := 90
const DIR_OUT := "res://captures/02e_1_arquitectura"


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
	print("BENCH_V2_ROW ", JSON.stringify(res))
	return res


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("El benchmark 02E.1-C requiere modo gráfico Vulkan Forward+.")
		quit(2)
		return
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR_OUT))

	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var t_open0 := Time.get_ticks_usec()
	var packed_lab: PackedScene = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn")
	var lab := packed_lab.instantiate()
	root.add_child(lab)
	var open_ms := float(Time.get_ticks_usec() - t_open0) / 1000.0
	lab.panel.visible = false
	var ctrl = lab.controlador
	var docs := Demos.construir_y_guardar_todas(ctrl, false)

	# --- Tiempos de operaciones interactivas ---
	var operaciones := {"apertura_constructor_ms": snappedf(open_ms, 0.01)}
	ctrl.cargar_documento(docs[1])
	var t0 := Time.get_ticks_usec()
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	Topo.recalcular_habitaciones(ctrl.doc, pl0)
	operaciones["recalculo_habitaciones_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	t0 = Time.get_ticks_usec()
	for _p in 10:
		ctrl._hover_local = Vector2(float(_p) * 0.4 - 2.0, 0.0)
		ctrl._actualizar_preview()
	operaciones["preview_update_avg_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 10000.0, 0.01)

	var p_id := str(pl0["paredes"][0]["id"]) if not pl0["paredes"].is_empty() else ""
	if p_id != "":
		t0 = Time.get_ticks_usec()
		ctrl.mover_pared(p_id, Vector2(0.5, 0.0), false)
		operaciones["mover_pared_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	var h_id := str(pl0["habitaciones"][0]["id"]) if not pl0["habitaciones"].is_empty() else ""
	if h_id != "":
		t0 = Time.get_ticks_usec()
		ctrl.pintar_suelo_habitacion(h_id, "ceramica")
		operaciones["pintar_suelo_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	t0 = Time.get_ticks_usec()
	ctrl.generar_techo_automatico("dos_aguas", "teja")
	operaciones["generar_techo_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	t0 = Time.get_ticks_usec()
	Planos.instanciar_copia(docs[3], Vector3(20, 0, 20), PI * 0.5)
	operaciones["instanciar_plano_ms"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)
	print("BENCH_V2_OPS ", JSON.stringify(operaciones))

	var resultados: Array[Dictionary] = []

	# 1 vivienda en edición
	t0 = Time.get_ticks_usec()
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
			d["id"] = "bench_v2_%d_%d" % [total, i]
			d["parcela"]["origen_mundo"] = Vector3(gx * 24.0, 0.0, gz * 26.0)
			d["parcela"]["cota_base"] = 0.0
			ctrl.instanciar_vivienda_finalizada(d, false)
		var gen_ms := float(Time.get_ticks_usec() - t_g) / 1000.0
		ctrl.desactivar()
		lab.enfocar(Vector3(0, 2, 0), 55.0 + float(cols) * 14.0, -0.55, -0.55)
		var rn := await _medir_escenario("%d_viviendas_finalizadas" % total)
		rn["gen_ms"] = snappedf(gen_ms, 0.01)
		resultados.append(rn)

	lab.queue_free()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	# --- Mundo real Barrio02B a 1920×1080 ---
	var packed_m: PackedScene = load("res://scenes/02e_arquitectura/ConstructorEnMundo.tscn")
	var mundo_inst := packed_m.instantiate()
	mundo_inst._persistir_cambios = false
	root.add_child(mundo_inst)
	for _k in 12:
		await RenderingServer.frame_post_draw
	if mundo_inst.barrio_escena.menu and mundo_inst.barrio_escena.menu.aviso:
		mundo_inst.barrio_escena.menu.aviso.hide()
	var pos_barrio := Vector3(70.0, mundo_inst.barrio_escena.mapa.altura(70.0, 11.0), 11.0)
	mundo_inst.barrio_escena.camara.foco = pos_barrio
	mundo_inst.barrio_escena.camara.size = 44.0
	mundo_inst.barrio_escena.camara.objetivo = 44.0
	mundo_inst.barrio_escena.camara.giro = -24.0
	mundo_inst.barrio_escena.camara.angulo = 42.0
	mundo_inst.barrio_escena.camara.actualizar()
	var rb_base := await _medir_escenario("barrio02b_real_base")
	resultados.append(rb_base)

	mundo_inst.call("abrir_constructor", pos_barrio)
	var mc = mundo_inst.get("controlador")
	var casa_m := Demos.construir_casa_04_cabana(mc, pos_barrio)
	mc.cargar_documento(casa_m)
	mc.confirmar_vivienda(false)
	mundo_inst.call("cerrar_constructor")
	var rb_casa := await _medir_escenario("barrio02b_con_vivienda_confirmada")
	resultados.append(rb_casa)
	mundo_inst.queue_free()

	var out_path := ProjectSettings.globalize_path(DIR_OUT.path_join("benchmark_02e_1_c.json"))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"renderer": RenderingServer.get_current_rendering_method(),
			"gpu": RenderingServer.get_video_adapter_name(),
			"godot": Engine.get_version_info().get("string", ""),
			"resolucion": "1920x1080",
			"operaciones_ms": operaciones,
			"resultados": resultados,
		}, "\t"))
		f.close()
	print("BENCH_V2_OK ", out_path)
	quit(0)
