extends "res://tests/toma_urbana.gd"
## Capturas comparables y tiempos entre cuadros del mapa integrado.
## -- capturas|benchmark antes|despues [pasada] [manual]

const Casos = preload("res://scenes/02e_vial/casos.gd")
const CARPETA := "res://captures/02e_vial"
const BARRIO := "main/Barrio02B"
const SALIDA := Vector2i(1920, 1080)
const CALENTAMIENTO := 120
const MUESTRAS := 360

var _revision: String
var _pasada: String
var _destino: String
var _errores := 0
var _delta_fijo := false
var _resultados: Array[Dictionary] = []


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0] not in ["capturas", "benchmark"] or args[1] not in ["antes", "despues"]:
		push_error("Usar -- capturas|benchmark antes|despues [pasada].")
		quit(2)
		return
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("Se requiere Forward+ gráfico.")
		quit(2)
		return
	_delta_fijo = "fijo" in args
	_revision = args[1]
	_pasada = args[2] if args.size() > 2 else "1"
	if not _pasada.is_valid_int() or int(_pasada) < 1:
		quit(2)
		return
	_destino = CARPETA.path_join(_revision)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_destino)) != OK:
		push_error("No se pudo crear " + _destino)
		quit(2)
		return
	if args[0] == "capturas":
		await _capturas(args.size() > 3 and args[3] == "manual")
	else:
		await _benchmark()
	quit(int(_errores > 0))


func _abrir(escena: String) -> void:
	await cargar(escena, SALIDA)
	j.preset = 3
	j.calidad = 2
	j.sombras = true
	j.encuadrar()
	j.iluminar()
	j.visibilidad(false)
	j.editor.hide()
	j.menu.aviso.hide()
	j.pausado = false
	j.paso_fijo = false
	j.ensayo_luz = false
	j.modo_faros = 2
	if escena == BARRIO:
		acabar()
		e.obras.refrescar()
	_hora(13.0)
	await _esperar(20)
	if Vector2i(j.mundo.size) != SALIDA or root.size != SALIDA:
		push_error("Resolución inesperada.")
		_errores += 1


func _hora(hora: float) -> void:
	j.hora_temporal = hora
	j.reloj.fijar_hora(int(hora))
	j._solar()
	j.actualizar_faros()


func _esperar(cuadros: int) -> void:
	for _cuadro in cuadros:
		await RenderingServer.frame_post_draw


func _aerea(punto: Vector2, zoom: float, giro: float, angulo: float) -> void:
	j.camara.make_current()
	enfocar(punto, zoom, giro, angulo)
	_ajustar_vista()


func _ajustar_vista() -> void:
	var cam: Camera3D = j.mundo.get_camera_3d()
	j.entorno.ajustar_camara(j.ambiente, j.mundo)
	e.mobiliario.actualizar_lod_d3(cam.global_position if cam != j.camara else j.camara.foco, 0.0 if cam != j.camara else j.camara.size)
	j.actualizar_faros()


func _perspectiva(origen: Vector3, mirada: Vector3) -> void:
	var cam := Camera3D.new()
	cam.near = 0.08
	cam.far = 650.0
	cam.fov = 53.0
	j.mundo.add_child(cam)
	cam.look_at_from_position(origen, mirada, Vector3.UP)
	cam.make_current()
	_ajustar_vista()


func _suelo(punto: Vector2, altura: float) -> Vector3:
	return j.mapa.lugar(punto.x, punto.y) + Vector3.UP * altura


func _conducir() -> bool:
	var objetivo: Vector3 = j.mapa.eje(j.mapa.longitud * 0.44)
	var id := -1
	var distancia := INF
	for vehiculo in j.trafico.flota:
		if j.trafico.esta_en_reserva(vehiculo.id) or not j.flota.coches[vehiculo.id].visible or j.trafico.es_pesado(vehiculo.tipo):
			continue
		var d: float = objetivo.distance_squared_to(j.flota.coches[vehiculo.id].position)
		if d < distancia:
			distancia = d
			id = vehiculo.id
	if id >= 0:
		j.seleccionado = id
		j._conducir()
		if j.trafico.conductor:
			return true
	push_error("Sin vehículo disponible para conducir.")
	_errores += 1
	return false


func _png(nombre: String) -> void:
	await _esperar(20)
	var imagen := root.get_texture().get_image()
	if imagen == null or imagen.get_size() != SALIDA or imagen.save_png(_destino.path_join(nombre + ".png")) != OK:
		push_error("Falló la captura " + nombre)
		_errores += 1
		return
	print("CAPTURA_VIAL ", _revision, " ", nombre, " ", imagen.get_size())


func _capturas(solo_manual: bool) -> void:
	await _abrir("main/rural")
	var id_manual := c.siguiente
	if not Casos.manual(c) or not Casos.probetas(c):
		push_error("No se pudieron montar los casos viales.")
		_errores += 1
		return
	if _revision == "antes":
		# El editor de 948da87 imponía franja verde al confirmar una calle manual.
		var cfg: Dictionary = c.vias[id_manual].acera_cfg.duplicate()
		cfg["franja_verde"] = true
		if not c.configurar_acera(id_manual, cfg):
			push_error("No se pudo reproducir la franja verde del editor original.")
			_errores += 1
			return
		e.refrescar_capas_urbanas(true)
	_aerea(Vector2(-86, 84), 100, 0, 76)
	await _png("01_manual")
	if solo_manual:
		return
	_aerea(Casos.LAZO, 67, 0, 76)
	await _png("03_lazo")
	_aerea(Casos.ESE, 104, 0, 76)
	await _png("04_ese")

	await _abrir(BARRIO)
	_aerea(Vector2(-86, 84), 100, 0, 76)
	await _png("02_predisenada")
	_aerea(Vector2(2, 55), 31, -12, 66)
	await _png("05_cruce")
	_perspectiva(_suelo(Vector2(127, 40), 4.0), _suelo(Vector2(106, 60), 2.0))
	await _png("06_pendiente")
	_aerea(Vector2(1, 63), 117, -9, 61)
	await _png("07_aerea")
	e.abrir()
	e.elegir(1)
	e._trazado()
	await _png("08_miniaturas")
	e.abrir()
	j.visibilidad(false)

	if _conducir():
		j.controlado = false
		Input.action_press("norte", 0.65)
		await create_timer(1.05).timeout
		Input.action_release("norte")
		j.controlado = true
		j.hud_conduccion.hide()
		await _png("09_conduccion")
		j._abandonar()
		j.menu.aviso.hide()
		j.visibilidad(false)

	_hora(22.0)
	for _paso in 180:
		j.simular(1.0 / 30.0)
	_perspectiva(_suelo(Vector2(-82, 61), 5.2), _suelo(Vector2(-20, 53), 3.4))
	await _png("10_noche")


func _benchmark() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _abrir(BARRIO)
	var cabecera := {
		"revision": _revision, "pasada": _pasada, "godot": Engine.get_version_info().string,
		"gpu": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"salida": [root.size.x, root.size.y], "interna": [j.mundo.size.x, j.mundo.size.y],
		"semilla": j.semilla, "calidad": j.calidad, "sombras": j.sombras,
		"limite_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"calentamiento": CALENTAMIENTO, "muestras_por_caso": MUESTRAS,
		"delta_fijo_s": 1.0 / 60.0 if _delta_fijo else null,
	}
	print("EQUIPO_VIAL ", JSON.stringify(cabecera))
	_aerea(Vector2(1, 63), 117, -9, 61)
	await _medir("barrio_aerea")
	_aerea(Vector2(2, 55), 31, -12, 66)
	await _medir("barrio_cruce")
	_hora(22.0)
	await _medir("barrio_noche")
	_hora(13.0)
	if _conducir():
		Input.action_press("norte", 0.65)
		await _medir("barrio_conduccion")
		Input.action_release("norte")
		j._abandonar()
	var archivo := FileAccess.open(_carpeta_benchmark().path_join("benchmark_%s_%s.json" % [_revision, _pasada]), FileAccess.WRITE)
	if not archivo:
		push_error("No se pudo guardar el benchmark.")
		_errores += 1
		return
	cabecera["casos"] = _resultados
	archivo.store_string(JSON.stringify(cabecera, "\t") + "\n")


func _carpeta_benchmark() -> String:
	return CARPETA


func _medir(caso: String) -> void:
	j.controlado = _delta_fijo
	for _i in CALENTAMIENTO:
		_paso_benchmark()
		await RenderingServer.frame_post_draw
	var ms := PackedFloat64Array()
	ms.resize(MUESTRAS)
	var total_ms := 0.0
	var llamadas := 0.0
	var primitivas := 0.0
	var reloj_inicio := j.reloj.segundos
	var volante: Vector3 = j.trafico.conductor.pose.origin if j.trafico.conductor else Vector3.ZERO
	var antes := Time.get_ticks_usec()
	for i in MUESTRAS:
		_paso_benchmark()
		await RenderingServer.frame_post_draw
		var ahora := Time.get_ticks_usec()
		ms[i] = (ahora - antes) * 0.001
		total_ms += ms[i]
		antes = ahora
		llamadas += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitivas += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	j.controlado = true
	var media := total_ms / MUESTRAS
	var orden := ms.duplicate()
	orden.sort()
	var peores := ceili(MUESTRAS * 0.01)
	var total_peores := 0.0
	for i in peores:
		total_peores += orden[MUESTRAS - 1 - i]
	var registro := {
		"caso": caso, "fps": 1000.0 / media, "fps_1pct_bajo": 1000.0 * peores / total_peores,
		"ms_media": media, "ms_p95": orden[ceili(MUESTRAS * 0.95) - 1], "ms_p99": orden[ceili(MUESTRAS * 0.99) - 1],
		"draws_media": llamadas / MUESTRAS, "primitivas_media": primitivas / MUESTRAS,
		"vram_motor_mib": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"ram_estatica_motor_mib": OS.get_static_memory_usage() / 1048576.0,
		"vehiculos_activos": j.trafico.vehiculos_activos().size(),
		"segundos_simulados": j.reloj.segundos - reloj_inicio, "factor": j.reloj.factor,
	}
	if j.trafico.conductor:
		var fin: Vector3 = j.trafico.conductor.pose.origin
		registro["vehiculo_id"] = j.seleccionado
		registro["origen_conduccion"] = [volante.x, volante.y, volante.z]
		registro["fin_conduccion"] = [fin.x, fin.y, fin.z]
	print("METRICA_VIAL ", JSON.stringify(registro))
	registro["frames_ms"] = ms
	_resultados.append(registro)


func _paso_benchmark() -> void:
	if _delta_fijo:
		j.controlado = false
		j._process(1.0 / 60.0)
		j.controlado = true
