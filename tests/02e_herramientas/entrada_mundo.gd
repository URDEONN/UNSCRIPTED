extends SceneTree
## Prueba la escena jugable con eventos del viewport raíz, incluido el flujo GUI.
const Escena = preload("res://scenes/main/rural.tscn")
const Rural = preload("res://scenes/main/rural.gd")
const Gestor = preload("res://world/urbanismo/herramientas/gestor_herramientas_construccion.gd")
const Proyeccion = preload("res://world/urbanismo/herramientas/proyeccion_terreno.gd")
const Doble = preload("res://tests/02e_herramientas/doble.gd")

var _juego: Rural
var _fallos := 0
var _casos := 0
var _confirmaciones: Array[StringName] = []


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	root.size = Vector2i(1280, 720)
	_juego = Escena.instantiate() as Rural
	root.add_child(_juego)
	current_scene = _juego
	_juego.controlado = true
	_enfocar(Vector2(-73, 78), 78.0)
	await _cuadros()
	var editor := _juego.editor
	var gestor := _juego.gestor_herramientas
	var ciudad := editor.ciudad
	var originales := ciudad.vias.size()
	gestor.construccion_confirmada.connect(func(id: StringName, _datos: Dictionary) -> void: _confirmaciones.append(id))

	await _tecla(KEY_B)
	_comprobar(editor.is_visible_in_tree() and gestor.herramienta_activa() == Gestor.VIAL, "B abre la herramienta original")
	await _clic(_centro(editor.barra.get_child(1)))
	_comprobar(editor.modo == 1 and editor.tipo == "Calle", "La barra activa Calle por un clic GUI")
	var ancho := _boton(editor.subbarra, "2.0 m")
	var lado := _boton(editor.subbarra, "Izq.")
	if not _comprobar(ancho != null and lado != null, "La barra muestra ancho y lado"):
		quit(1)
		return
	await _clic(_centro(ancho))
	lado = _boton(editor.subbarra, "Izq.")
	await _clic(_centro(lado))
	_comprobar(editor.vereda_ancho_def == 2.0 and editor.vereda_lado_def == "izquierda" and not editor.inicio.is_finite(),
		"Los botones de ancho y lado no colocan puntos")
	var a := Vector2(-94, 55)
	var b := Vector2(-51, 109)
	var pantalla_a := _pantalla(_juego.mapa.lugar(a.x, a.y))
	var pantalla_b := _pantalla(_juego.mapa.lugar(b.x, b.y))
	var impacto := _juego.proyectar_cursor_construccion(pantalla_a)
	_comprobar(impacto.valido and (impacto.posicion as Vector3).distance_to(_juego.mapa.lugar(a.x, a.y)) < 0.02,
		"La proyección ortográfica recupera la coordenada del terreno")
	_comprobar(not _juego.proyectar_cursor_construccion(Vector2(-5, -5)).valido, "La proyección excluye el exterior del lienzo")
	var ajuste := _juego.preset
	_juego.preset = _juego.RES.size() - 1
	_juego.encuadrar()
	var cuadrada := _juego.proyectar_cursor_construccion(_pantalla(_juego.mapa.lugar(a.x, a.y)))
	_comprobar(cuadrada.valido and (cuadrada.posicion as Vector3).distance_to(impacto.posicion) < 0.02,
		"La proyección conserva el punto tras cambiar la resolución interna")
	_comprobar(not _juego.proyectar_cursor_construccion(Vector2(2, 360)).valido, "La proyección excluye las bandas laterales")
	_juego.preset = ajuste
	_juego.encuadrar()
	_probar_pendiente()

	await _clic(pantalla_a)
	_comprobar(editor.inicio.is_finite() and ciudad.vias.size() == originales, "Primer clic inicia una vía")
	await _tecla(KEY_ESCAPE)
	_comprobar(not editor.inicio.is_finite() and editor.modo == 1 and not _juego.menu.visible, "Escape cancela la vía antes de abrir el menú")
	await _clic(pantalla_a)
	await _mover(pantalla_b)
	_comprobar(editor.propuesta.get("error", "") == "" and editor.propuesta.has("curva"),
		"El mouse genera una previsualización válida: " + str(editor.propuesta.get("error", "")))
	await create_timer(0.16).timeout
	_comprobar(editor._preview_vereda_mesh.visible and editor._preview_vereda_mesh.mesh != null,
		"La previsualización exacta aparece al estabilizar el cursor")
	if "captura" in OS.get_cmdline_user_args():
		await _capturar("gestor")
	await _clic(pantalla_b)
	await _clic(pantalla_b, true)
	_comprobar(ciudad.vias.size() == originales + 1 and _confirmaciones.count(Gestor.VIAL) == 1,
		"Confirmación única incluso con doble clic: " + str(editor.resultado))
	var via_id := ciudad.siguiente - 1
	if ciudad.vias.has(via_id):
		var construida: Dictionary = ciudad.vias[via_id]
		_comprobar(construida.acera_cfg.ancho == 2.0 and construida.acera_cfg.lado == "izquierda",
			"La vía utiliza la configuración de la barra")
		if "captura" in OS.get_cmdline_user_args():
			_juego.menu.aviso.hide()
			await _capturar("gestor_construccion")
	await _tecla(KEY_Z, true)
	_comprobar(ciudad.vias.size() == originales, "Ctrl+Z deshace la vía")
	await _tecla(KEY_Y, true)
	_comprobar(ciudad.vias.size() == originales + 1, "Ctrl+Y rehace la vía")

	var cierres := Doble.new()
	var arquitectura := Doble.new()
	gestor.desregistrar(Gestor.CIERRES)
	gestor.desregistrar(Gestor.ARQUITECTURA)
	_comprobar(gestor.registrar(Gestor.CIERRES, cierres) and gestor.registrar(Gestor.ARQUITECTURA, arquitectura),
		"Se registran dos dobles independientes")
	_comprobar(gestor.activar(Gestor.CIERRES) and cierres.activo and cierres.contexto.entrada_gestionada,
		"Cambiar a cierres le entrega el contexto de mundo y entrada")
	var variables := ["mundo", "camara", "terreno", "interfaz", "gestor_herramientas", "proyectar_cursor",
		"altura_terreno", "proveedor_parcelas", "proveedor_accesos", "entrada_gestionada"]
	_comprobar(cierres.contexto.has_all(variables) and cierres.contexto.mundo == _juego.mundo
		and cierres.contexto.camara == _juego.camara, "Contexto completo con la vista 3D del mundo")
	_comprobar(not editor.inicio.is_finite(), "Cambiar de herramienta retira la operación original")
	_comprobar(not editor.subbarra.visible and not editor.panel.visible, "El panel de edición original se suspende")
	var pausa_previa := _juego.pausado
	await _clic(_centro(_juego.mando_tiempo.pausa))
	_comprobar(_juego.pausado != pausa_previa and cierres.clics == 0,
		"El panel del reloj consume sus propios clics también con un módulo externo activo")
	var decoracion := Control.new()
	_juego.interfaz.add_child(decoracion)
	decoracion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	decoracion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	await _clic(pantalla_a)
	await _clic(pantalla_a, true)
	await _clic(pantalla_b)
	decoracion.queue_free()
	_comprobar(cierres.clics == 2 and cierres.liberaciones == 2 and cierres.confirmaciones == 1
		and arquitectura.clics == 0 and _confirmaciones.count(Gestor.CIERRES) == 1,
		"Un Control transparente deja pasar los clics simples. El doble clic se filtra completo")
	await _clic(pantalla_a)
	await _tecla(KEY_ESCAPE)
	_comprobar(not cierres.pendiente and cierres.cancelaciones == 1 and not _juego.menu.visible, "Escape cancela la operación del doble")
	_comprobar(gestor.activar(Gestor.ARQUITECTURA) and not cierres.activo and cierres.desactivaciones == 1 and arquitectura.activo,
		"Arquitectura desactiva la herramienta anterior")
	await _clic(pantalla_a)
	_comprobar(cierres.clics == 3 and arquitectura.clics == 1, "La acción solo llega a arquitectura")
	var campo := LineEdit.new()
	campo.position = Vector2(24, 100)
	_juego.interfaz.add_child(campo)
	campo.grab_focus()
	await _tecla(KEY_B)
	_comprobar(arquitectura.activo and editor.visible, "Escribir con foco de texto no activa otros modos")
	campo.queue_free()
	await _cuadros()
	await _tecla(KEY_ESCAPE)
	await _tecla(KEY_ESCAPE)
	_comprobar(_juego.menu.visible and not arquitectura.activo and gestor.herramienta_activa().is_empty(), "El menú suspende las herramientas")
	await _tecla(KEY_ESCAPE)
	_comprobar(not _juego.menu.visible and arquitectura.activo, "Cerrar el menú recupera la herramienta")

	var inicial := _juego.camara.foco
	await _boton_raton(pantalla_a, MOUSE_BUTTON_MIDDLE, true)
	await _mover(pantalla_a + Vector2(32, 12), Vector2(32, 12), MOUSE_BUTTON_MASK_MIDDLE)
	await _boton_raton(_centro(editor.barra.get_child(1)), MOUSE_BUTTON_MIDDLE, false)
	_comprobar(inicial.distance_to(_juego.camara.foco) > 0.1 and not _juego.camara.arrastrando,
		"La cámara arrastra con una herramienta activa y libera sobre GUI")
	_probar_estado(gestor, cierres)

	gestor.desactivar()
	_comprobar(not arquitectura.activo and gestor.herramienta_activa().is_empty(), "Salir restaura entrada normal")
	await _clic(_centro(editor.barra.get_child(0)))
	var centro := (a + b) * 0.5
	await _clic(_pantalla(_juego.mapa.lugar(centro.x, centro.y)))
	_comprobar(editor.seleccion == via_id and editor.sel_entidad.get("clase") == "via", "Se vuelve a seleccionar una entidad del mundo")
	await _probar_conduccion(gestor, arquitectura)
	print("GESTOR_02E_RESULTADO casos=", _casos, " fallos=", _fallos)
	if _fallos == 0:
		print("GESTOR_02E_OK eventos GUI, proyección, aislamiento, historial y conducción")
	_juego.queue_free()
	await process_frame
	quit(int(_fallos > 0))


func _probar_pendiente() -> void:
	var altura := func(p: Vector2) -> float: return 0.3 * p.x - 0.2 * p.y
	var esperado := Vector3(3.2, altura.call(Vector2(3.2, 4.7)), 4.7)
	var direccion := Vector3(0.75, -0.4, 0.25).normalized()
	var impacto := Proyeccion.intersectar(esperado - direccion * 23.0, direccion, 100.0, altura, Rect2(-50, -50, 100, 100))
	_comprobar(impacto.valido and (impacto.posicion as Vector3).distance_to(esperado) < 0.0001
		and (impacto.normal as Vector3).dot(Vector3(-0.3, 1.0, 0.2).normalized()) > 0.9999, "Rayo oblicuo y normal sobre pendiente")
	var loma := func(p: Vector2) -> float: return maxf(0.0, 2.0 - absf(p.x - 3.0))
	var rasante := Proyeccion.intersectar(Vector3(-2, 1, 0.25), Vector3.RIGHT, 20, loma, Rect2(-1, -1, 12, 12))
	_comprobar(rasante.valido and is_equal_approx(float(rasante.posicion.x), 2.0), "El rayo rasante devuelve el primer impacto")


func _probar_estado(gestor: Gestor, cierres: Doble) -> void:
	var estado: Dictionary = JSON.parse_string(JSON.stringify(gestor.exportar_estado()))
	var nuevo := Gestor.new()
	nuevo.importar_estado(estado)
	var restaurado := Doble.new()
	nuevo.registrar(Gestor.CIERRES, restaurado)
	_comprobar(restaurado.historial == cierres.historial and estado.herramientas.vial_02e.acera.ancho == 2.0,
		"JSON conserva el estado versionado del módulo y del adaptador: %s (%d → %d)" % [estado, cierres.historial, restaurado.historial])
	nuevo.free()


func _probar_conduccion(gestor: Gestor, arquitectura: Doble) -> void:
	var id := -1
	for indice in _juego.flota.coches.size():
		if _juego.flota.coches[indice].visible and not _juego.trafico.esta_en_reserva(indice):
			id = indice
			break
	if not _comprobar(id >= 0, "Hay un vehículo visible para validar conducción"):
		return
	var coche := _juego.flota.coches[id]
	_enfocar(Vector2(coche.position.x, coche.position.z), 30.0)
	await _cuadros()
	var pantalla := _pantalla(coche.to_global(coche.get_aabb().get_center()))
	await _clic(pantalla)
	_comprobar(_juego.editor.visible and _juego.seleccionado >= 0 and _juego.editor.sel_entidad.is_empty(),
		"Elegir inspecciona vehículos sin dejar una selección vial simultánea")
	await _tecla(KEY_B)
	_comprobar(not _juego.editor.visible and gestor.herramienta_activa().is_empty(), "Cerrar la barra desactiva la herramienta original")
	await _clic(pantalla)
	_comprobar(_juego.seleccionado >= 0, "El mundo selecciona vehículos tras cerrar construcción")
	gestor.activar(Gestor.ARQUITECTURA)
	await _tecla(KEY_F)
	_comprobar(_juego.trafico.conductor != null and not arquitectura.activo, "Entrar a conducción suspende construcción")
	await _tecla(KEY_F)
	_comprobar(_juego.trafico.conductor == null and arquitectura.activo and _juego.mundo.get_camera_3d() == _juego.camara,
		"Salir de conducción recupera la herramienta y la cámara")
	gestor.desactivar()


func _enfocar(foco: Vector2, zoom: float) -> void:
	_juego.camara.foco = _juego.mapa.lugar(foco.x, foco.y)
	_juego.camara.size = zoom
	_juego.camara.objetivo = zoom
	_juego.camara.actualizar()


func _pantalla(posicion: Vector3) -> Vector2:
	var uv := _juego.camara.unproject_position(posicion) / Vector2(_juego.mundo.size)
	return _juego.lienzo.get_global_transform_with_canvas() * (uv * _juego.lienzo.size)


func _centro(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _boton(contenedor: Control, texto: String) -> Button:
	for item: Node in contenedor.get_children():
		if item is Button and item.text == texto:
			return item
	return null


func _tecla(codigo: Key, control := false) -> void:
	for presion: bool in [true, false]:
		var evento := InputEventKey.new()
		evento.keycode = codigo
		evento.pressed = presion
		evento.ctrl_pressed = control
		_enviar(evento)
	await _cuadros()


func _mover(posicion: Vector2, relativo := Vector2.ZERO, botones := 0) -> void:
	var evento := InputEventMouseMotion.new()
	evento.position = posicion
	evento.global_position = posicion
	evento.relative = relativo
	evento.button_mask = botones
	_enviar(evento)
	await process_frame


func _boton_raton(posicion: Vector2, boton: MouseButton, presion: bool, doble := false) -> void:
	var evento := InputEventMouseButton.new()
	evento.position = posicion
	evento.global_position = posicion
	evento.button_index = boton
	evento.pressed = presion
	evento.double_click = doble
	_enviar(evento)


func _clic(posicion: Vector2, doble := false) -> void:
	await _mover(posicion)
	_boton_raton(posicion, MOUSE_BUTTON_LEFT, true, doble)
	_boton_raton(posicion, MOUSE_BUTTON_LEFT, false)
	await _cuadros()


func _enviar(evento: InputEvent) -> void:
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _cuadros() -> void:
	for i in 3:
		await process_frame


func _capturar(nombre: String) -> void:
	if DisplayServer.get_name() == "headless":
		_comprobar(false, "Las capturas requieren render gráfico")
		return
	await RenderingServer.frame_post_draw
	var destino := "res://captures/02e_1_vial/despues"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destino))
	var imagen := root.get_texture().get_image()
	_comprobar(imagen != null and imagen.save_png(destino.path_join(nombre + ".png")) == OK, "Captura gráfica de la interacción")


func _comprobar(condicion: bool, mensaje: String) -> bool:
	_casos += 1
	if not condicion:
		push_error("GESTOR_02E_FALLO " + mensaje)
		_fallos += 1
	return condicion
