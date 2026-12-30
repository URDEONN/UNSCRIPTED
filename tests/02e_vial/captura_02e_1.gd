extends "res://tests/02e_vial/captura_evidencia.gd"

const Evidencia := "res://captures/02e_1_vial"


func _ejecutar() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0] not in ["capturas", "benchmark"] or args[1] not in ["antes", "despues"]:
		quit(2)
		return
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		quit(2)
		return
	_revision = args[1]
	_pasada = args[2] if args.size() > 2 else "1"
	if not _pasada.is_valid_int() or int(_pasada) < 1:
		quit(2)
		return
	_destino = Evidencia.path_join(_revision)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_destino)) != OK:
		quit(2)
		return
	if args[0] == "benchmark":
		await _benchmark()
		var archivo := "benchmark_%s_%s.json" % [_revision, _pasada]
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(CARPETA.path_join(archivo)),
			ProjectSettings.globalize_path(_destino.path_join(archivo))) != OK:
			_errores += 1
	else:
		await _abrir("main/rural")
		if not Casos.encuentro(c):
			quit(1)
			return
		e.refrescar_capas_urbanas(true)
		_aerea(Casos.ENCUENTRO, 75, 0, 82)
		await _png("01_cruces_cercanos")
		_aerea(Casos.ENCUENTRO + Vector2(5, -4), 39, 24, 57)
		await _png("02_encuentro_oblicuo")
		await _abrir(BARRIO)
		_aerea(Vector2(1, 63), 117, -9, 61)
		await _png("03_barrio")
		e.abrir()
		e.elegir(1)
		e._trazado()
		await _png("04_miniaturas")
	quit(int(_errores != 0))
