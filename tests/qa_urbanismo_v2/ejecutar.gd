extends SceneTree
## Runner de la suite QA Urbanismo V2 (Devin).
## Uso: godot --headless --path . --script res://tests/qa_urbanismo_v2/ejecutar.gd
## Imprime lineas QA_RESULT por prueba y un resumen final QA_SUITE_*.

const Base = preload("res://tests/qa_urbanismo_v2/base.gd")
const QA_EST = preload("res://tests/qa_urbanismo_v2/qa_estacionamiento.gd")
const QA_COL = preload("res://tests/qa_urbanismo_v2/qa_colisiones.gd")
const QA_SEM = preload("res://tests/qa_urbanismo_v2/qa_semaforos.gd")
const QA_CIU = preload("res://tests/qa_urbanismo_v2/qa_ciudad.gd")
const QA_TRA = preload("res://tests/qa_urbanismo_v2/qa_transporte.gd")
const QA_PER = preload("res://tests/qa_urbanismo_v2/qa_persistencia.gd")

const MODULOS: Array = [
	["estacionamiento", QA_EST],
	["ciudad", QA_CIU],
	["semaforos", QA_SEM],
	["transporte", QA_TRA],
	["colisiones", QA_COL],
	["persistencia", QA_PER],
]


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var ctx := Base.Contexto.new()
	ctx.semilla = Base.SEMILLA
	print("QA_SUITE inicio commit=%s semilla=%d" % [
		OS.get_environment("GIT_COMMIT") if OS.get_environment("GIT_COMMIT") != "" else "bdf361b", ctx.semilla])
	for par: Array in MODULOS:
		var nombre: String = par[0]
		var modulo = par[1].new()
		var t0 := Time.get_ticks_usec()
		print("QA_MODULO %s inicio" % nombre)
		modulo.correr(ctx)
		print("QA_MODULO %s fin %.1fs" % [nombre, (Time.get_ticks_usec() - t0) / 1e6])
	var conteo := {}
	var fallos := 0
	for r: Dictionary in ctx.resultados:
		var e: String = str(r.estado)
		conteo[e] = int(conteo.get(e, 0)) + 1
		if e == "FAIL":
			fallos += 1
	for e: String in ["PASS", "FAIL", "BLOQUEADO", "NO IMPLEMENTADO", "PENDIENTE VISUAL"]:
		if conteo.has(e):
			print("QA_RESUMEN %s=%d" % [e, int(conteo[e])])
	# Informe JSON en .local (ignorado por git).
	var dir := "res://.local/qa_urbanismo_v2"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open(dir + "/reporte.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({resultados = ctx.resultados, conteo = conteo,
			semilla = ctx.semilla, fecha = Time.get_datetime_string_from_system()}, "  "))
		f.close()
		print("QA_REPORTE %s" % (dir + "/reporte.json"))
	if fallos == 0:
		print("QA_SUITE_OK")
		quit(0)
	else:
		print("QA_SUITE_FALLOS %d" % fallos)
		quit(1)
