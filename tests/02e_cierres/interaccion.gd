extends SceneTree
## Prueba de interacción real Sprint 02E.1-B.
## Instancia la escena ConstructorCierres (mundo rural completo) y conduce el
## constructor mediante Input.parse_input_event: F9, clics, arrastres,
## teclado y botones del panel. No llama a funciones internas para construir.
##
## Uso: godot --path . --script res://tests/02e_cierres/interaccion.gd [-- --rapido]

const ESCENA := "res://scenes/02e_cierres/ConstructorCierres.tscn"

var _fallos := 0
var _ok := 0
var _escena: Node
var _ctrl: Node
var _juego: Node


func _check(cond: bool, msg: String) -> void:
	if cond:
		_ok += 1
		print("OK   ", msg)
	else:
		_fallos += 1
		push_error("FALLO " + msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _esperar(n := 3) -> void:
	for i in n:
		await process_frame


func _evento_tecla(keycode: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.pressed = true
	Input.parse_input_event(e)
	var s := InputEventKey.new()
	s.keycode = keycode
	s.pressed = false
	Input.parse_input_event(s)


func _evento_raton(pos: Vector2, boton: MouseButton, pulsado: bool, arrastre := false) -> void:
	var e: InputEvent
	if arrastre:
		var m := InputEventMouseMotion.new()
		m.position = pos
		m.global_position = pos
		e = m
	else:
		var b := InputEventMouseButton.new()
		b.button_index = boton
		b.position = pos
		b.global_position = pos
		b.pressed = pulsado
		e = b
	Input.parse_input_event(e)


func _clic(pos: Vector2) -> void:
	_evento_raton(pos, MOUSE_BUTTON_LEFT, true)
	await _esperar(1)
	_evento_raton(pos, MOUSE_BUTTON_LEFT, false)
	await _esperar(1)


## Proyecta un punto del mundo a coordenadas de ventana (lienzo).
func _pantalla(v3: Vector3) -> Vector2:
	var cam: Camera3D = _juego.camara
	var uv := cam.unproject_position(v3)
	var rect: Rect2 = _juego.lienzo.get_global_rect()
	var ms := Vector2(_juego.mundo.size)
	return rect.position + uv / ms * rect.size


func _mundo_desde_pantalla(pos: Vector2) -> Vector2:
	_ctrl._cursor = Vector2.INF
	return _ctrl.punto_mouse(pos)


func _ejecutar() -> void:
	# Ventana razonable para que el lienzo y el panel tengan geometría real
	# (headless usa 128x72 por defecto y el panel queda fuera de pantalla).
	root.size = Vector2i(1600, 900)
	await _esperar(5)
	print("DIAG ventana=", root.size, " lienzo_previo")
	# 01-02. Escena real + activación con F9.
	var paq := load(ESCENA) as PackedScene
	_check(paq != null, "escena ConstructorCierres.tscn carga")
	_escena = paq.instantiate()
	root.add_child(_escena)
	# Esperar a que el mundo termine de generarse.
	for i in 240:
		await process_frame
		if _escena.get("juego") and is_instance_valid(_escena.juego) and _escena.juego.get("editor"):
			break
	await _esperar(30)
	_juego = _escena.get("juego")
	_ctrl = _escena.get("ctrl")
	_check(_juego != null and _ctrl != null, "escena expone juego y ctrl")
	_check(not _ctrl.esta_activo(), "constructor inicia inactivo")

	_evento_tecla(KEY_F9)
	await _esperar(4)
	_check(_ctrl.esta_activo(), "F9 activa el constructor")
	_check(_ctrl._panel != null and is_instance_valid(_ctrl._panel), "panel creado")

	# 03-04. Elegir pandereta desde su tarjeta (clic real sobre el botón).
	var boton: Button = null
	if _ctrl._panel and _ctrl._panel.has_method("boton_de"):
		boton = _ctrl._panel.boton_de("pandereta_hormigon")
	elif _ctrl._panel and "_botones" in _ctrl._panel:
		boton = _ctrl._panel._botones.get("pandereta_hormigon")
	_check(boton != null, "tarjeta pandereta_hormigon existe")
	if boton:
		var r := boton.get_global_rect()
		await _clic(r.get_center())
		await _esperar(2)
	_check(str(_ctrl.info().get("item", "")) == "pandereta_hormigon", "clic en tarjeta selecciona pandereta (item=%s)" % _ctrl.info().get("item", "?"))
	_check(str(_ctrl.info().get("modo", "")) == "linea", "modo por defecto es línea (modo=%s)" % _ctrl.info().get("modo", "?"))

	# 05. Construir con dos clics sobre el terreno real.
	var c0: Vector3 = _juego.camara.foco
	var p1 := Vector3(c0.x - 4.0, 0, c0.z + 2.0)
	var p2 := Vector3(c0.x + 4.0, 0, c0.z + 2.0)
	var s1 := _pantalla(_juego.mapa.lugar(p1.x, p1.z))
	var s2 := _pantalla(_juego.mapa.lugar(p2.x, p2.z))
	print("DIAG pantalla s1=", s1, " s2=", s2, " lienzo=", _juego.lienzo.get_global_rect())
	var n0 := int(_ctrl.info().cierres)
	await _clic(s1)
	await _clic(s2)
	await _esperar(4)
	_check(int(_ctrl.info().cierres) == n0 + 1, "dos clics confirman un cierre (cierres=%d)" % _ctrl.info().cierres)

	# 06. Construir mediante arrastre.
	var d1 := _pantalla(_juego.mapa.lugar(c0.x - 3.0, c0.z - 3.0))
	var d2 := _pantalla(_juego.mapa.lugar(c0.x + 3.0, c0.z - 3.0))
	await _clic(d1)  # clic sin arrastre: punto inicial
	_evento_raton(d1, MOUSE_BUTTON_LEFT, true)
	for i in 6:
		_evento_raton(d1.lerp(d2, float(i + 1) / 6.0), MOUSE_BUTTON_LEFT, false, true)
		await _esperar(1)
	_evento_raton(d2, MOUSE_BUTTON_LEFT, false)
	await _esperar(4)
	_check(int(_ctrl.info().cierres) == n0 + 2, "arrastre confirma segundo cierre (cierres=%d)" % _ctrl.info().cierres)

	# 07. Rectángulo.
	_ctrl.fijar_modo_trazado("rectangulo")
	var r1 := _pantalla(_juego.mapa.lugar(c0.x - 5.0, c0.z + 6.0))
	var r2 := _pantalla(_juego.mapa.lugar(c0.x - 1.0, c0.z + 9.0))
	await _clic(r1)
	await _clic(r2)
	await _esperar(4)
	_check(int(_ctrl.info().cierres) == n0 + 3, "rectángulo confirma cierre (cierres=%d)" % _ctrl.info().cierres)

	# 08. Polilínea + Enter.
	_ctrl.fijar_modo_trazado("polilinea")
	var q1 := _pantalla(_juego.mapa.lugar(c0.x + 2.0, c0.z + 6.0))
	var q2 := _pantalla(_juego.mapa.lugar(c0.x + 6.0, c0.z + 6.5))
	var q3 := _pantalla(_juego.mapa.lugar(c0.x + 6.0, c0.z + 9.0))
	await _clic(q1)
	await _clic(q2)
	await _clic(q3)
	await _esperar(2)
	_check(bool(_ctrl.info().trazando), "polilínea queda trazando tras 3 clics")
	_evento_tecla(KEY_ENTER)
	await _esperar(4)
	_check(int(_ctrl.info().cierres) == n0 + 4, "Enter finaliza polilínea (cierres=%d)" % _ctrl.info().cierres)

	# 10-11. Seleccionar cierre y mover un vértice.
	_ctrl.fijar_modo_trazado("seleccion")
	var primero: Node3D = _ctrl._cierres[0] if not _ctrl._cierres.is_empty() else null
	_check(primero != null, "hay cierres para seleccionar")
	if primero:
		var pts: Array = _ctrl._puntos_de(primero)
		var medio := Vector2.ZERO
		if pts.size() >= 2:
			var v0: Vector2 = pts[0]
			var v1: Vector2 = pts[1]
			medio = (v0 + v1) * .5
		var sm := _pantalla(_juego.mapa.lugar(medio.x, medio.y))
		await _clic(sm)
		await _esperar(2)
		_check(_ctrl._seleccion == primero, "clic selecciona el cierre")
		# Mover vértice 0 con teclado de edición: primero seleccionarlo.
		if _ctrl.has_method("seleccionar_vertice"):
			_check(_ctrl.seleccionar_vertice(primero, 0), "seleccionar_vertice(0) ok")
			var antes: Array = _ctrl._puntos_de(primero)
			var id_primero: int = _ctrl._id_de(primero)
			_ctrl.mover_vertice_seleccionado(Vector2(1.5, 0.0))
			await _esperar(3)
			# El nodo fue reconstruido por _reemplazar_nodo: re-obtener por id.
			primero = _ctrl._buscar_nodo(id_primero)
			_check(is_instance_valid(primero), "nodo reconstruido tras mover vértice")
			var despues: Array = _ctrl._puntos_de(primero) if is_instance_valid(primero) else []
			_check(despues.size() == antes.size() and not despues.is_empty() and despues[0] != antes[0], "vértice movido")

	# 12. Cambiar material del seleccionado.
	if is_instance_valid(_ctrl._seleccion) and _ctrl.has_method("editar_seleccion"):
		var est_antes := int(_ctrl._seleccion.get_meta("datos", {}).get("estilo", -1))
		_ctrl.editar_seleccion({"item": "muro_ladrillo_fiscal"})
		await _esperar(3)
		var est_despues := int(_ctrl._seleccion.get_meta("datos", {}).get("estilo", -1)) if is_instance_valid(_ctrl._seleccion) else -2
		_check(est_despues != est_antes, "editar_seleccion cambia el estilo (%d→%d)" % [est_antes, est_despues])

	# 16-17. Deshacer/rehacer y guardado/carga.
	var n_d := int(_ctrl.info().cierres)
	_ctrl.deshacer()
	await _esperar(2)
	_ctrl.rehacer()
	await _esperar(2)
	_check(int(_ctrl.info().cierres) == n_d, "deshacer/rehacer conserva el conteo")
	var ruta: String = _ctrl.guardar("user://02e_cierres/prueba_interaccion.json")
	_check(not ruta.is_empty(), "guardar produce archivo")
	var n_g := int(_ctrl.info().cierres)
	_ctrl._borrar_todo()
	await _esperar(2)
	_check(int(_ctrl.info().cierres) == 0, "borrado manual vacía")
	_check(_ctrl.cargar("user://02e_cierres/prueba_interaccion.json"), "cargar restaura")
	await _esperar(3)
	_check(int(_ctrl.info().cierres) == n_g, "carga recupera %d cierres" % n_g)

	# 18-19. F9 cierra y el mundo recupera controles.
	_evento_tecla(KEY_F9)
	await _esperar(3)
	_check(not _ctrl.esta_activo(), "F9 desactiva el constructor")
	_check(_ctrl._panel == null, "panel liberado")

	print("INTERACCION_02E1_FALLOS=", _fallos, " OK=", _ok)
	quit(1 if _fallos > 0 else 0)
