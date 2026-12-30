extends SceneTree
## Guardado binario temporal, restauración del mundo completo y recuento tras queue_free.
const Mundo = preload("res://core/persistence/mundo.gd")
const Rural = preload("res://scenes/main/rural.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
var juego: Rural
var fallos := 0


func _initialize() -> void:
	_probar.call_deferred()


func _exigir(ok: bool, detalle: String) -> void:
	if not ok:
		fallos += 1
		push_error(detalle)


func _medir() -> Dictionary:
	var ciudad := juego.editor.ciudad
	var c: Node = juego.editor.integrador_arq.controlador
	_exigir(c._ciudad_ref == ciudad and juego.trafico.desvio.ciudad == ciudad, "Referencias a ciudad desactualizadas")
	_exigir(ciudad.viviendas_personalizadas.size() == 10 and c._nodos_finalizados.size() == 10 and c.viviendas_guardadas.size() == 10, "Cantidad de casas")
	var tri := 0
	var formas := 0
	var cajas := 0
	for id: String in ciudad.viviendas_personalizadas:
		var casa: Node3D = c._nodos_finalizados[id]
		var reg: Dictionary = ciudad.viviendas_personalizadas[id]
		var doc := Datos.desde_json_dict(reg.doc_json)
		_exigir(casa.transform.is_equal_approx(Datos.transform_mundo(doc)), "Transformación " + id)
		cajas += reg.cajas_colision.size()
		formas += casa.get_node("Colision").get_child_count()
		for hijo: Node in casa.get_children():
			if hijo is MeshInstance3D:
				var mesh: ArrayMesh = hijo.mesh
				for s in mesh.get_surface_count():
					tri += int(mesh.surface_get_array_index_len(s) / 3.0)
	return {"tri": tri, "formas": formas, "cajas": cajas, "nodos_arq": c.find_children("*", "", true, false).size()}


func _tecla(tecla: Key, activa: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = tecla
	e.physical_keycode = tecla
	e.pressed = activa
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _probar_coche() -> void:
	_exigir(juego.trafico.libres.has(0), "Falta vehículo aparcado en el barrio")
	juego.seleccionado = 0
	_tecla(KEY_F, true)
	_tecla(KEY_F, false)
	var motor := juego.trafico.conductor
	_exigir(motor != null and juego.mundo.get_camera_3d() == juego.perseguidora, "F y cámara de conducción en barrio")
	if motor == null:
		return
	var inicio := motor.pose.origin
	_tecla(KEY_W, true)
	for i in 120:
		juego._process(1.0 / 60.0)
	_tecla(KEY_W, false)
	print("CONDUCCION_BARRIO ", inicio, " -> ", motor.pose.origin)
	_exigir(motor.pose.origin.x - inicio.x > 3.0 and absf(motor.pose.origin.z - 55.0) < 2.0, "Avance por calle de demostración")
	_tecla(KEY_F, true)
	_tecla(KEY_F, false)
	_exigir(juego.trafico.conductor == null and juego.mundo.get_camera_3d() == juego.camara, "F devuelve la cámara")


func _probar() -> void:
	var barrio := preload("res://scenes/02e_arquitectura/Barrio02E3.tscn").instantiate()
	root.add_child(barrio)
	current_scene = barrio
	juego = barrio.barrio_escena
	juego.set_process(false)
	juego.menu.intervalo = 0
	await process_frame
	await process_frame
	var inicio := _medir()
	var casas := juego.editor.ciudad.viviendas_personalizadas.duplicate(true)
	var mundo := Mundo.new()
	var nombre := "user://02e3_ciclos_%d.tmp" % OS.get_process_id()
	for ciclo in range(1, 11):
		var f := FileAccess.open(nombre, FileAccess.WRITE_READ)
		if f == null:
			_exigir(false, "No se puede abrir el archivo temporal")
			break
		f.store_var(mundo.capturar(juego, "0123456789abcdef0123456789abcdef", "Barrio", 1700000000))
		f.seek(0)
		var prep := mundo.preparar(f.get_var())
		f.close()
		if prep.is_empty():
			_exigir(false, mundo.error)
			break
		var anterior: WeakRef = weakref(juego.editor.ciudad)
		var mapa_anterior: WeakRef = weakref(juego.mapa)
		juego.restaurar(prep)
		await process_frame
		await process_frame
		_exigir(anterior.get_ref() == null, "Ciudad anterior retenida")
		_exigir(mapa_anterior.get_ref() == null, "Mapa anterior retenido")
		var actual := _medir()
		print("CICLO ", ciclo, " ", actual, " nodos=", get_node_count(), " objetos=", Performance.get_monitor(Performance.OBJECT_COUNT), " bytes=", OS.get_static_memory_usage())
		_exigir(actual == inicio, "Variación respecto a " + str(inicio))
		for id: String in casas:
			var reg: Dictionary = juego.editor.ciudad.viviendas_personalizadas[id]
			_exigir(reg.doc_json == casas[id].doc_json, "Documento alterado " + id)
			_exigir(reg.cajas_colision == casas[id].cajas_colision, "Cajas alteradas " + id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(nombre))
	_probar_coche()
	barrio.queue_free()
	await process_frame
	print("CICLOS_02E3 fallos=", fallos)
	quit(1 if fallos else 0)
