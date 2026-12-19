extends SceneTree

var fallos: int = 0
var escena: Node3D


func _initialize() -> void:
	_probar.call_deferred()


func _verificar(condicion: bool, nombre: String) -> void:
	if not condicion:
		fallos += 1
		push_error("Prueba fallida: " + nombre)
	else:
		print("OK ", nombre)


func _tecla(codigo: Key, activa: bool) -> void:
	var evento := InputEventKey.new()
	evento.keycode = codigo
	evento.physical_keycode = codigo
	evento.pressed = activa
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _pulsar(codigo: Key) -> void:
	_tecla(codigo, true)
	_tecla(codigo, false)


func _rueda(boton: MouseButton) -> void:
	var evento := InputEventMouseButton.new()
	evento.button_index = boton
	evento.pressed = true
	root.push_input(evento)
	evento.pressed = false
	root.push_input(evento)


func _probar() -> void:
	var recurso: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	escena = recurso.instantiate()
	root.add_child(escena)
	current_scene = escena
	await process_frame
	var camara := root.get_camera_3d()
	_verificar(camara != null and camara.projection == Camera3D.PROJECTION_ORTHOGONAL, "camara")
	var orbita: Node3D = escena.get_node("Orbita")
	var movil: Node3D = escena.get_node("Movil")
	var origen := movil.position
	for tecla: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E]:
		var desde := orbita.transform
		_tecla(tecla, true)
		await process_frame
		await process_frame
		_tecla(tecla, false)
		var gira := tecla == KEY_Q or tecla == KEY_E
		_verificar(orbita.basis != desde.basis if gira else orbita.position != desde.origin, OS.get_keycode_string(tecla))
	_verificar(origen != movil.position, "movimiento automatico")
	var tam := camara.size
	_rueda(MOUSE_BUTTON_WHEEL_UP)
	_verificar(camara.size < tam, "acercar")
	_rueda(MOUSE_BUTTON_WHEEL_DOWN)
	_verificar(is_equal_approx(camara.size, tam), "alejar")
	_pulsar(KEY_SPACE)
	origen = movil.position
	await process_frame
	await process_frame
	_verificar(escena.pausado and origen == movil.position, "pausa")
	_pulsar(KEY_SPACE)
	await process_frame
	_verificar(not escena.pausado and origen != movil.position, "reanudar")
	_pulsar(KEY_F1)
	_verificar(not escena.interfaz.panel.visible and escena.interfaz.visible, "F1")
	_pulsar(KEY_F1)
	_pulsar(KEY_F2)
	_verificar(escena.interfaz.panel.visible and not escena.interfaz.visible, "F2")
	_pulsar(KEY_F2)
	if DisplayServer.get_name() != "headless":
		await create_timer(0.45).timeout
		_pulsar(KEY_F5)
		await RenderingServer.frame_post_draw
		await process_frame
	if fallos > 0:
		quit(2)
		return
	print("CONTROLES_OK")
	_pulsar(KEY_ESCAPE)
	await create_timer(1.0).timeout
	push_error("Escape no cerro el proceso")
	quit(3)
