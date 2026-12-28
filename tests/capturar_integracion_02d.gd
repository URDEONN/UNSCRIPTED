extends "res://tests/toma_urbana.gd"
## Evidencia visual y comparativa del mundo real en Forward+.
## -- capturas | benchmark <revision> [pasada]

const CARPETA := "res://captures/integracion_02d"
const BARRIO := "main/Barrio02B"
const SALIDA := Vector2i(1280, 720)
const MUESTRAS := 360
const CALENTAMIENTO := 120

var _errores := 0
var _revision := ""
var _pasada := ""
var _resultados: Array[Dictionary] = []


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("La evidencia del Sprint 02D requiere Forward+ grafico.")
		quit(2)
		return
	var directorio := ProjectSettings.globalize_path(CARPETA)
	if DirAccess.make_dir_recursive_absolute(directorio) != OK:
		push_error("No se pudo crear " + directorio)
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var modo := args[0] if not args.is_empty() else "capturas"
	match modo:
		"capturas":
			await _capturas()
		"benchmark":
			_revision = args[1] if args.size() > 1 else "revision"
			_pasada = args[2] if args.size() > 2 else "1"
			await _benchmark()
		_:
			push_error("Modo desconocido " + modo)
			_errores += 1
	quit(int(_errores > 0))


func _abrir(escena: String, captura: bool) -> void:
	await cargar(escena, SALIDA)
	j.preset = 3 if captura else 2
	j.encuadrar()
	j.visibilidad(false)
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


func _hora(hora: float) -> void:
	j.hora_temporal = hora
	j.reloj.fijar_hora(int(hora))
	j._solar()
	j.actualizar_faros()


func _esperar(cuadros: int) -> void:
	for _cuadro in cuadros:
		await RenderingServer.frame_post_draw


func _vista_aerea(punto: Vector2, zoom: float, giro: float, angulo: float, altura := 0.0) -> void:
	j.camara.make_current()
	enfocar(punto, zoom, giro, angulo, altura)
	_ajustar_vista()


func _ajustar_vista() -> void:
	if j.entorno.has_method("ajustar_camara"):
		j.entorno.call("ajustar_camara", j.ambiente, j.mundo)
	var cam: Camera3D = j.mundo.get_camera_3d()
	e.mobiliario.actualizar_lod_d3(cam.global_position if cam != j.camara else j.camara.foco, 0.0 if cam != j.camara else j.camara.size)
	j.actualizar_faros()


func _perspectiva(pos: Vector3, mirada: Vector3, fov := 54.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.near = 0.08
	cam.far = 650.0
	cam.fov = fov
	j.mundo.add_child(cam)
	cam.look_at_from_position(pos, mirada, Vector3.UP)
	cam.make_current()
	_ajustar_vista()
	return cam


func _suelo(p: Vector2, altura: float) -> Vector3:
	return j.mapa.lugar(p.x, p.y) + Vector3.UP * altura


func _mas_cercano(punto: Vector3, solo_livianos := false) -> int:
	var id := -1
	var distancia := INF
	for v in j.trafico.flota:
		if j.trafico.esta_en_reserva(v.id) or not j.flota.coches[v.id].visible:
			continue
		if solo_livianos and j.trafico.es_pesado(v.tipo):
			continue
		var d: float = punto.distance_squared_to(j.flota.coches[v.id].position)
		if d < distancia:
			distancia = d
			id = v.id
	return id


func _conducir() -> bool:
	var id := _mas_cercano(j.mapa.eje(j.mapa.longitud * 0.44), true)
	if id < 0:
		push_error("Sin vehiculos activos para conducir.")
		_errores += 1
		return false
	j.seleccionado = id
	j._conducir()
	if not j.trafico.conductor:
		push_error("No inicio la conduccion.")
		_errores += 1
		return false
	return true


func _png(nombre: String) -> void:
	await _esperar(16)
	var img := root.get_texture().get_image()
	if img == null or img.get_size() != SALIDA:
		push_error("Captura ausente o de tamano inesperado " + nombre)
		_errores += 1
		return
	var err := img.save_png("%s/%s.png" % [CARPETA, nombre])
	if err != OK:
		push_error("No se pudo guardar %s (%d)." % [nombre, err])
		_errores += 1
	else:
		print("CAPTURA_02D ", nombre, " ", img.get_size())


func _capturas() -> void:
	await _abrir("main/rural", true)
	_vista_aerea(Vector2(-60.0, 2.0), 128.0, -21.0, 48.0)
	await _png("01_panorama_rural")

	await _abrir(BARRIO, true)
	_vista_aerea(Vector2(1.0, 63.0), 117.0, -9.0, 61.0)
	await _png("02_barrio_vista_aerea")
	var calle := _perspectiva(_suelo(Vector2(-42.0, 57.1), 2.3), _suelo(Vector2(16.0, 54.0), 2.1))
	await _png("03_calle_residencial")

	var casa_r02 := casa("R02")
	if not casa_r02.is_empty():
		var lote: Vector2 = casa_r02.p
		var frente: Vector2 = casa_r02.frente
		if lote.distance_squared_to(frente) < 1.0:
			frente = lote + Vector2(0.0, 10.0)
		var lado := lote.direction_to(frente).orthogonal()
		calle.look_at_from_position(_suelo(frente + lado * 5.4, 3.2), _suelo(lote, 1.6))
		await _png("04_viviendas_y_cercos")
	else:
		_errores += 1

	await _abrir("main/rural", true)
	j.cantidad = 80
	j.reiniciar()
	for _paso in 24:
		j.simular(1.0 / 30.0)
	var id := _mas_cercano(j.mapa.eje(j.mapa.longitud * 0.48))
	if id >= 0:
		var auto: Vector3 = j.flota.coches[id].position
		_vista_aerea(Vector2(auto.x, auto.z), 34.0, 17.0, 58.0)
		await _png("05_trafico")
	else:
		_errores += 1

	if _conducir():
		j.controlado = false
		Input.action_press("norte", 0.65)
		await create_timer(1.05).timeout
		Input.action_release("norte")
		j.controlado = true
		j.hud_conduccion.hide()
		await _png("06_conduccion_tercera_persona")
		j._abandonar()
		j.menu.aviso.hide()
		j.visibilidad(false)

	var cam_cielo := _perspectiva(_suelo(Vector2(-11.0, 28.0), 21.0), _suelo(Vector2(30.0, -105.0), 55.0), 62.0)
	if j.entorno.has_method("configurar_ensayo"):
		j.entorno.call("configurar_ensayo", {"cobertura": 0.74})
	_hora(13.0)
	await _png("07_cielo_y_nubes")
	cam_cielo.look_at_from_position(_suelo(Vector2(-27.0, 23.0), 18.0), _suelo(Vector2(-148.0, -18.0), 17.0))
	_hora(17.65)
	await _png("08_atardecer")

	await _abrir(BARRIO, true)
	for _paso in 180:
		j.simular(1.0 / 30.0)
	_hora(22.0)
	var integrada := _perspectiva(_suelo(Vector2(-82.0, 61.0), 5.2), _suelo(Vector2(-20.0, 53.0), 3.4))
	await _png("09_noche")
	_hora(16.5)
	integrada.look_at_from_position(_suelo(Vector2(3.0, 37.0), 5.8), _suelo(Vector2(-1.0, 62.0), 3.0))
	await _esperar_trafico_urbano(integrada)
	await _png("10_barrio_integrado")
	await _kombi()


func _esperar_trafico_urbano(cam: Camera3D) -> void:
	# Esperar un auto de la simulacion en el corredor residencial visible.
	for turno in 360:
		for coche in j.flota.coches:
			var p: Vector3 = coche.position
			if coche.visible and absf(p.z - 55.0) < 5.0 and p.x > -79.0 and p.x < 30.0 and cam.is_position_in_frustum(p):
				print("TRAFICO_URBANO_02D ", p, " tras ", turno * 0.2, " s simulados")
				return
		j.simular(0.2)
		if turno % 24 == 23:
			await RenderingServer.frame_post_draw
	push_warning("La calle quedo sin vehiculos en el encuadre integrado.")


func _kombi() -> void:
	if not j.flota.taller.has_method("malla_cristal"):
		return
	_hora(13.0)
	var punto := Vector2(-43.0, 55.0)
	var origen := _suelo(punto, 0.055)
	var kombi := MeshInstance3D.new()
	kombi.mesh = j.flota.taller.call("modelo", 54, 479, {}, 0)
	kombi.material_override = j.flota.material
	j.mundo.add_child(kombi)
	kombi.position = origen
	kombi.rotation_degrees.y = 90.0
	var vidrio := MeshInstance3D.new()
	vidrio.mesh = j.flota.taller.call("malla_cristal", 54, 479)
	vidrio.material_override = j.flota.get("material_vidrio")
	kombi.add_child(vidrio)
	_perspectiva(origen + Vector3(-8.0, 2.6, 0.0), origen + Vector3.UP * 0.98, 34.0)
	await _png("diagnostico_kombi_frontal")


func _benchmark() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _abrir("main/rural", false)
	var cabecera := {
		"revision": _revision, "pasada": _pasada, "godot": Engine.get_version_info().string,
		"gpu": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"salida": [root.size.x, root.size.y], "interna": [j.mundo.size.x, j.mundo.size.y],
		"semilla": j.semilla, "calidad": j.calidad, "sombras": j.sombras,
		"limite_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"calentamiento": CALENTAMIENTO, "muestras_por_caso": MUESTRAS,
	}
	print("EQUIPO_02D ", JSON.stringify(cabecera))
	_vista_aerea(Vector2(-55.0, 9.0), 86.0, -18.0, 52.0)
	await _medir("rural_dia_x1")
	if _conducir():
		Input.action_press("norte", 0.65)
		await _medir("conduccion_dia_x1")
		Input.action_release("norte")
		j._abandonar()
	await _abrir(BARRIO, false)
	_vista_aerea(Vector2(10.0, 55.0), 44.0, -18.0, 42.0)
	await _medir("barrio_dia_x1")
	_hora(22.0)
	await _medir("barrio_noche_x1")
	_hora(13.0)
	_vista_aerea(Vector2(1.0, 63.0), 117.0, -9.0, 61.0)
	await _medir("barrio_aerea_dia_x1")
	_vista_aerea(Vector2(-30.0, 18.0), 78.0, -18.0, 51.0)
	j.cantidad = 12
	j.reiniciar()
	await _medir("barrio_densidad_baja_x1")
	j.cantidad = 80
	j.reiniciar()
	await _medir("barrio_densidad_alta_x1")
	j.reloj.factor = 5
	await _medir("barrio_densidad_alta_x5")
	var archivo := FileAccess.open("%s/benchmark_%s_%s.json" % [CARPETA, _revision, _pasada], FileAccess.WRITE)
	if not archivo:
		push_error("No se pudo guardar el benchmark.")
		_errores += 1
		return
	cabecera["casos"] = _resultados
	archivo.store_string(JSON.stringify(cabecera, "	") + "
")


func _medir(caso: String) -> void:
	j.controlado = false
	await _esperar(CALENTAMIENTO)
	var ms := PackedFloat64Array()
	ms.resize(MUESTRAS)
	var total_ms := 0.0
	var llamadas := 0.0
	var primitivas := 0.0
	var reloj_inicio := j.reloj.segundos
	var tipo_conducido: Variant = j.trafico.flota[j.seleccionado].tipo if j.trafico.conductor else null
	var antes := Time.get_ticks_usec()
	for i in MUESTRAS:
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
	var cam: Camera3D = j.mundo.get_camera_3d()
	var en_frustum := 0
	for veh in j.flota.coches:
		if veh.visible and cam.is_position_in_frustum(veh.global_position):
			en_frustum += 1
	var lods: Variant = null
	if j.flota.has_method("contar_lods"):
		var conteo: Vector3i = j.flota.call("contar_lods")
		lods = [conteo.x, conteo.y, conteo.z]
	var registro := {
		"caso": caso, "fps": 1000.0 / media, "fps_1pct_bajo": 1000.0 * peores / total_peores,
		"ms_media": media, "ms_p95": orden[ceili(MUESTRAS * 0.95) - 1], "ms_p99": orden[ceili(MUESTRAS * 0.99) - 1],
		"draws_media": llamadas / MUESTRAS, "primitivas_media": primitivas / MUESTRAS,
		"vram_motor_mib": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"ram_estatica_motor_mib": OS.get_static_memory_usage() / 1048576.0,
		"vehiculos_flota": j.trafico.flota.size(), "vehiculos_activos": j.trafico.vehiculos_activos().size(),
		"vehiculos_centro_en_frustum": en_frustum, "lod_flota_visible": lods,
		"segundos_simulados": j.reloj.segundos - reloj_inicio, "factor": j.reloj.factor,
		"tipo_conducido": tipo_conducido,
	}
	print("METRICA_02D ", JSON.stringify(registro))
	registro["frames_ms"] = ms
	_resultados.append(registro)
