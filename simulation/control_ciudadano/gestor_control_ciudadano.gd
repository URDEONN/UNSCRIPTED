extends Node
class_name GestorControlCiudadano
## Máquina de estados central para selección, control directo de ciudadanos, interacción contextual
## y transferencia hacia/desde conducción vehicular (Sprint 03D).
## Estados equivalentes requeridos:
##   OBSERVADOR, SELECCIONADO, TRANSICION_PERSONAJE, CONTROL_TERCERA_PERSONA,
##   CONTROL_PRIMERA_PERSONA, INTERACCION, CONDUCCION, RETORNO_OBSERVADOR.

enum Estado {
	OBSERVADOR,
	SELECCIONADO,
	TRANSICION_PERSONAJE,
	CONTROL_TERCERA_PERSONA,
	CONTROL_PRIMERA_PERSONA,
	INTERACCION,
	CONDUCCION,
	RETORNO_OBSERVADOR,
}

signal estado_cambiado(nuevo_estado: int, ciudadano_id: int)
signal seleccion_cambiada(ciudadano_id: int, ficha: Dictionary)

const AdaptadorPoblacionScript := preload("res://simulation/control_ciudadano/adaptador_poblacion_codex.gd")
const SelectorCiudadanoScript := preload("res://simulation/control_ciudadano/selector_ciudadano.gd")
const ControladorPersonajeScript := preload("res://simulation/control_ciudadano/controlador_personaje.gd")
const CamaraPersonajeScript := preload("res://simulation/control_ciudadano/camara_personaje.gd")
const PuenteConduccionScript := preload("res://simulation/control_ciudadano/puente_conduccion_npc.gd")

var rural: Node = null
var integrador_multitudes: Node = null
var gestor_interiores: Node = null
var sistema_interaccion: Node = null

var adaptador := AdaptadorPoblacionScript.new()
var selector: SelectorCiudadanoScript = null
var controlador: ControladorPersonajeScript = null
var camara_personaje: CamaraPersonajeScript = null
var puente_conduccion := PuenteConduccionScript.new()

var estado: Estado = Estado.OBSERVADOR
var ciudadano_seleccionado_id: int = -1
var ciudadano_controlado_id: int = -1
var siguiendo_seleccionado: bool = false

var _indice_vehiculo_activo: int = -1
var _perspectiva_previa_interaccion: bool = false
var _captura_raton_activa: bool = false
var _clic_presionado_pos: Vector2 = Vector2.ZERO
var _clic_candidato: bool = false
var _vehiculo_cercano_info: Dictionary = {"ok": false}


func _init() -> void:
	# Ejecutar antes de IntegradorMultitudes (priority 5) para publicar poses manuales frescas.
	process_priority = 2


func vincular(
	p_rural: Node,
	p_integrador_multitudes: Node,
	p_gestor_interiores: Node = null,
	p_sistema_interaccion: Node = null
) -> bool:
	if p_rural == null or p_integrador_multitudes == null:
		return false
	rural = p_rural
	integrador_multitudes = p_integrador_multitudes
	gestor_interiores = p_gestor_interiores
	sistema_interaccion = p_sistema_interaccion

	var gestor_mult: Node = p_integrador_multitudes.get("gestor") if "gestor" in p_integrador_multitudes else p_integrador_multitudes
	adaptador.vincular(gestor_mult)

	var mundo_vp: Node = rural.get("mundo") if "mundo" in rural else rural
	if mundo_vp == null:
		mundo_vp = rural
	if mundo_vp is SubViewport:
		var w3d_vp := (mundo_vp as SubViewport).find_world_3d()
		if w3d_vp != null:
			PhysicsServer3D.space_set_active(w3d_vp.space, true)

	if selector == null:
		selector = SelectorCiudadanoScript.new()
		selector.name = "SelectorCiudadano03D"
		mundo_vp.add_child(selector)

	if controlador == null:
		controlador = ControladorPersonajeScript.new()
		controlador.name = "ControladorPersonaje03D"
		mundo_vp.add_child(controlador)
	controlador.vincular_contexto(rural, gestor_interiores)

	if camara_personaje == null:
		camara_personaje = CamaraPersonajeScript.new()
		camara_personaje.name = "CamaraPersonaje03D"
		mundo_vp.add_child(camara_personaje)
		camara_personaje.transicion_entrada_completada.connect(_al_completar_entrada_camara)
		camara_personaje.transicion_salida_completada.connect(_al_completar_salida_camara)

	return true


func nombre_estado(e: int = -1) -> String:
	var val := estado if e < 0 else e
	match val:
		Estado.OBSERVADOR: return "OBSERVADOR"
		Estado.SELECCIONADO: return "SELECCIONADO"
		Estado.TRANSICION_PERSONAJE: return "TRANSICION_PERSONAJE"
		Estado.CONTROL_TERCERA_PERSONA: return "CONTROL_TERCERA_PERSONA"
		Estado.CONTROL_PRIMERA_PERSONA: return "CONTROL_PRIMERA_PERSONA"
		Estado.INTERACCION: return "INTERACCION"
		Estado.CONDUCCION: return "CONDUCCION"
		Estado.RETORNO_OBSERVADOR: return "RETORNO_OBSERVADOR"
		_: return "DESCONOCIDO"


func esta_controlando_a_pie() -> bool:
	return estado in [
		Estado.TRANSICION_PERSONAJE,
		Estado.CONTROL_TERCERA_PERSONA,
		Estado.CONTROL_PRIMERA_PERSONA,
		Estado.INTERACCION,
	]


func tiene_control_activo() -> bool:
	return ciudadano_controlado_id > 0 and estado != Estado.OBSERVADOR and estado != Estado.SELECCIONADO


func obtener_ficha_actual() -> Dictionary:
	var id_ref := ciudadano_controlado_id if ciudadano_controlado_id > 0 else ciudadano_seleccionado_id
	if id_ref <= 0:
		return {}
	return adaptador.obtener_ficha_ciudadano(id_ref)


func obtener_prompt_vehiculo() -> String:
	if estado in [Estado.CONTROL_TERCERA_PERSONA, Estado.CONTROL_PRIMERA_PERSONA] and bool(_vehiculo_cercano_info.get("ok", false)):
		return "[F] Conducir vehículo"
	return ""


func seleccionar_ciudadano(id: int) -> bool:
	if id <= 0:
		deseleccionar()
		return false
	var datos := adaptador.obtener_ciudadano(id)
	if datos.is_empty():
		return false
	ciudadano_seleccionado_id = id
	if estado == Estado.OBSERVADOR:
		_cambiar_estado(Estado.SELECCIONADO)
	seleccion_cambiada.emit(id, adaptador.obtener_ficha_ciudadano(id))
	return true


func deseleccionar() -> void:
	ciudadano_seleccionado_id = -1
	siguiendo_seleccionado = false
	if estado == Estado.SELECCIONADO:
		_cambiar_estado(Estado.OBSERVADOR)
	seleccion_cambiada.emit(-1, {})


func alternar_seguir_seleccionado() -> bool:
	if ciudadano_seleccionado_id <= 0:
		siguiendo_seleccionado = false
		return false
	siguiendo_seleccionado = not siguiendo_seleccionado
	return siguiendo_seleccionado


func iniciar_control(id: int = -1, inmediato: bool = false) -> bool:
	var objetivo_id := id if id > 0 else ciudadano_seleccionado_id
	if objetivo_id <= 0:
		# Si el usuario pulsa V sin selección previa, tomar el ciudadano más cercano al foco de cámara.
		var cam_a: Variant = rural.get("camara") if (rural != null and "camara" in rural) else null
		var foco: Vector3 = cam_a.foco if (cam_a != null and "foco" in cam_a) else Vector3.ZERO
		if selector != null:
			objetivo_id = selector.seleccionar_mas_cercano(foco, adaptador, 35.0)
	if objetivo_id <= 0:
		return false

	if ciudadano_controlado_id > 0 and ciudadano_controlado_id != objetivo_id:
		return transferir_control_a(objetivo_id, inmediato)
	if ciudadano_controlado_id == objetivo_id and tiene_control_activo():
		return true

	# No tomar control si el constructor o el editor arquitectónico están abiertos o ya se conduce desde observador.
	if _constructor_activo():
		return false
	if estado != Estado.CONDUCCION and puente_conduccion.esta_conduciendo(rural):
		return false

	var c := adaptador.obtener_ciudadano(objetivo_id)
	if c.is_empty():
		return false
	if not adaptador.solicitar_control_manual(objetivo_id):
		return false

	ciudadano_seleccionado_id = objetivo_id
	ciudadano_controlado_id = objetivo_id
	siguiendo_seleccionado = false

	var pos_ini: Vector3 = c.get("posicion", Vector3.ZERO)
	var dir_ini: Vector3 = c.get("direccion", Vector3(0.0, 0.0, 1.0))
	var altura_m := float(c.get("altura_m", 1.72))
	var vis := adaptador.obtener_visual_ciudadano(objetivo_id)

	_bloquear_entrada_isometrica_rural(true)
	controlador.establecer_activo(true, pos_ini, dir_ini, altura_m)

	var cam_aerea: Camera3D = rural.get("camara") if (rural != null and "camara" in rural) else null
	_cambiar_estado(Estado.CONTROL_TERCERA_PERSONA if inmediato else Estado.TRANSICION_PERSONAJE)
	camara_personaje.iniciar_entrada(cam_aerea, pos_ini, dir_ini, altura_m, vis, inmediato)
	_establecer_captura_raton(not DisplayServer.get_name().contains("headless") and not inmediato)

	seleccion_cambiada.emit(objetivo_id, adaptador.obtener_ficha_ciudadano(objetivo_id))
	return true


func transferir_control_a(nuevo_id: int, inmediato: bool = true) -> bool:
	if nuevo_id <= 0 or nuevo_id == ciudadano_controlado_id:
		return nuevo_id == ciudadano_controlado_id and ciudadano_controlado_id > 0
	if adaptation_target_missing(nuevo_id):
		return false

	# Si estaba sentado/acostado o conduciendo, salir limpiamente primero.
	if estado == Estado.INTERACCION and sistema_interaccion != null and sistema_interaccion.has_method("levantarse"):
		sistema_interaccion.call("levantarse", ciudadano_controlado_id, controlador)
	elif estado == Estado.CONDUCCION:
		_salir_de_vehiculo_a_pie()

	if ciudadano_controlado_id > 0:
		var pos_ant := controlador.global_position
		var salida_previa := _calcular_salida_interior(pos_ant)
		adaptador.liberar_control_manual(ciudadano_controlado_id, salida_previa)
		ciudadano_controlado_id = -1

	controlador.establecer_activo(false)
	camara_personaje.desactivar_inmediato()
	_bloquear_entrada_isometrica_rural(false)
	_cambiar_estado(Estado.SELECCIONADO)
	return iniciar_control(nuevo_id, inmediato)


func adaptation_target_missing(id: int) -> bool:
	return adaptador.obtener_ciudadano(id).is_empty()


func abandonar_control(inmediato: bool = false) -> bool:
	if ciudadano_controlado_id <= 0:
		return false

	if estado == Estado.INTERACCION and sistema_interaccion != null and sistema_interaccion.has_method("levantarse"):
		sistema_interaccion.call("levantarse", ciudadano_controlado_id, controlador)
	elif estado == Estado.CONDUCCION:
		_salir_de_vehiculo_a_pie()

	_establecer_captura_raton(false)
	var pos_final := controlador.global_position
	controlador.establecer_activo(false)

	var cam_aerea: Camera3D = rural.get("camara") if (rural != null and "camara" in rural) else null
	if inmediato:
		camara_personaje.iniciar_salida(cam_aerea, pos_final, true)
	else:
		_cambiar_estado(Estado.RETORNO_OBSERVADOR)
		camara_personaje.iniciar_salida(cam_aerea, pos_final, false)
	return true


func alternar_perspectiva() -> bool:
	if estado == Estado.CONTROL_TERCERA_PERSONA:
		camara_personaje.establecer_perspectiva(true)
		_cambiar_estado(Estado.CONTROL_PRIMERA_PERSONA)
		return true
	if estado == Estado.CONTROL_PRIMERA_PERSONA:
		camara_personaje.establecer_perspectiva(false)
		_cambiar_estado(Estado.CONTROL_TERCERA_PERSONA)
		return true
	return false


func intentar_interaccion() -> Dictionary:
	if sistema_interaccion == null or ciudadano_controlado_id <= 0:
		return {"ok": false, "motivo": "sin_sistema"}
	if estado == Estado.INTERACCION:
		var ok_lev := bool(sistema_interaccion.call("levantarse", ciudadano_controlado_id, controlador))
		if ok_lev:
			controlador.establecer_activo(true, controlador.global_position, controlador.direccion_mirada, controlador.altura_personaje)
			camara_personaje.establecer_perspectiva(_perspectiva_previa_interaccion)
			_cambiar_estado(Estado.CONTROL_PRIMERA_PERSONA if _perspectiva_previa_interaccion else Estado.CONTROL_TERCERA_PERSONA)
			return {"ok": true, "accion": "levantarse"}
		return {"ok": false, "motivo": "no_pudo_levantarse"}

	if estado not in [Estado.CONTROL_TERCERA_PERSONA, Estado.CONTROL_PRIMERA_PERSONA]:
		return {"ok": false, "motivo": "estado_no_compatible"}

	var res: Dictionary = sistema_interaccion.call(
		"ejecutar_mejor_interaccion",
		ciudadano_controlado_id,
		controlador,
		camara_personaje.obtener_direccion_mirada()
	)
	if bool(res.get("ok", false)) and bool(res.get("ocupa_postura", false)):
		_perspectiva_previa_interaccion = (estado == Estado.CONTROL_PRIMERA_PERSONA)
		controlador.velocity = Vector3.ZERO
		controlador.velocidad_real = Vector3.ZERO
		var pos_anclaje: Vector3 = res.get("posicion", controlador.global_position)
		var dir_anclaje: Vector3 = res.get("direccion", controlador.direccion_mirada)
		var acc_postura: StringName = res.get("accion_visual", &"sentado")
		controlador.global_position = pos_anclaje
		controlador.direccion_mirada = dir_anclaje
		adaptador.actualizar_control_manual(ciudadano_controlado_id, pos_anclaje, Vector3.ZERO, dir_anclaje, acc_postura)
		_cambiar_estado(Estado.INTERACCION)
	return res


func intentar_conducir_o_salir() -> bool:
	if ciudadano_controlado_id <= 0:
		return false
	if estado == Estado.CONDUCCION:
		puente_conduccion.forzar_abandono_vehiculo(rural)
		return _salir_de_vehiculo_a_pie()

	if estado not in [Estado.CONTROL_TERCERA_PERSONA, Estado.CONTROL_PRIMERA_PERSONA]:
		return false

	var info := puente_conduccion.buscar_vehiculo_cercano(rural, controlador.global_position, 3.8)
	if not bool(info.get("ok", false)):
		return false

	var idx_veh := int(info.get("indice", -1))
	var vis := adaptador.obtener_visual_ciudadano(ciudadano_controlado_id)
	camara_personaje.establecer_perspectiva(false)
	_establecer_captura_raton(false)

	if not puente_conduccion.entrar_vehiculo(rural, idx_veh, vis, controlador):
		_bloquear_entrada_isometrica_rural(true)
		controlador.establecer_activo(true, controlador.global_position, controlador.direccion_mirada, controlador.altura_personaje)
		camara_personaje.camara.make_current()
		return false

	_indice_vehiculo_activo = idx_veh
	_cambiar_estado(Estado.CONDUCCION)
	return true


func _input(event: InputEvent) -> void:
	if rural == null:
		return

	# Capturar F antes de rural._unhandled_input cuando controlamos un ciudadano a pie.
	if event is InputEventKey and event.pressed and not event.echo:
		var ek := event as InputEventKey
		if ek.keycode == KEY_V:
			if estado in [Estado.OBSERVADOR, Estado.SELECCIONADO]:
				if iniciar_control(-1, false):
					get_viewport().set_input_as_handled()
			elif estado in [Estado.CONTROL_TERCERA_PERSONA, Estado.CONTROL_PRIMERA_PERSONA, Estado.INTERACCION]:
				if abandonar_control(false):
					get_viewport().set_input_as_handled()
			return

		if esta_controlando_a_pie():
			match ek.keycode:
				KEY_C:
					if alternar_perspectiva():
						get_viewport().set_input_as_handled()
				KEY_E:
					intentar_interaccion()
					get_viewport().set_input_as_handled()
				KEY_F:
					if intentar_conducir_o_salir():
						get_viewport().set_input_as_handled()
				KEY_B:
					# Evitar activar accidentalmente el constructor mientras se recorre/interactúa a pie.
					get_viewport().set_input_as_handled()
				KEY_ESCAPE:
					if estado == Estado.INTERACCION:
						intentar_interaccion()
						get_viewport().set_input_as_handled()
					elif _captura_raton_activa:
						_establecer_captura_raton(false)
						get_viewport().set_input_as_handled()
			return

	# Movimiento de ratón y rueda durante control a pie.
	if estado in [Estado.CONTROL_TERCERA_PERSONA, Estado.CONTROL_PRIMERA_PERSONA, Estado.INTERACCION]:
		if event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if _captura_raton_activa or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				camara_personaje.procesar_movimiento_raton(mm.relative, Input.is_key_pressed(KEY_ALT))
		elif event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				camara_personaje.ajustar_zoom_rueda(-1.0)
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				camara_personaje.ajustar_zoom_rueda(1.0)
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_LEFT and not _captura_raton_activa:
				# Si el clic no cae sobre un botón de UI, recuperar captura de cámara o seleccionar otro NPC.
				if get_viewport().gui_get_hovered_control() == null:
					_establecer_captura_raton(true)


func _unhandled_input(event: InputEvent) -> void:
	if rural == null or selector == null:
		return
	if estado not in [Estado.OBSERVADOR, Estado.SELECCIONADO]:
		return
	if _constructor_activo():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_clic_presionado_pos = mb.position
				_clic_candidato = true
			elif _clic_candidato:
				_clic_candidato = false
				if mb.position.distance_to(_clic_presionado_pos) <= 6.0:
					var cam_a: Camera3D = rural.get("camara") if "camara" in rural else null
					var cid := selector.seleccionar_por_pantalla(mb.position, rural, cam_a, adaptador)
					if cid > 0:
						seleccionar_ciudadano(cid)
						get_viewport().set_input_as_handled()


func _physics_process(dt: float) -> void:
	if controlador == null or camara_personaje == null:
		return
	if estado in [Estado.CONTROL_TERCERA_PERSONA, Estado.CONTROL_PRIMERA_PERSONA]:
		controlador.paso_fisico(dt, camara_personaje.obtener_base_movimiento())
		if ciudadano_controlado_id > 0:
			adaptador.actualizar_control_manual(
				ciudadano_controlado_id,
				controlador.global_position,
				controlador.velocidad_real,
				controlador.direccion_mirada,
				controlador.obtener_accion_visual()
			)
	elif estado == Estado.INTERACCION and ciudadano_controlado_id > 0:
		# Permitir levantarse también al pulsar Salto.
		if Input.is_key_pressed(KEY_SPACE):
			intentar_interaccion()


func _process(dt: float) -> void:
	if rural == null:
		return

	# 1. Mientras controlamos un ciudadano a pie, rural.controlado está activo para bloquear
	# el paneo WASD de la cámara aérea, pero debemos mantener viva toda la simulación urbana.
	if estado in [
		Estado.TRANSICION_PERSONAJE,
		Estado.CONTROL_TERCERA_PERSONA,
		Estado.CONTROL_PRIMERA_PERSONA,
		Estado.INTERACCION,
		Estado.RETORNO_OBSERVADOR,
	]:
		_avanzar_simulacion_ciudad_en_control(dt)

	# 2. En conducción desde NPC, sincronizar identidad/posición y detectar salida (F / Esc).
	if estado == Estado.CONDUCCION and ciudadano_controlado_id > 0:
		if puente_conduccion.esta_conduciendo(rural):
			var xf_v := puente_conduccion.obtener_transform_vehiculo(rural, _indice_vehiculo_activo)
			adaptador.actualizar_control_manual(
				ciudadano_controlado_id,
				xf_v.origin,
				Vector3.ZERO,
				xf_v.basis.z,
				&"conducir"
			)
		else:
			_salir_de_vehiculo_a_pie()

	# 3. Actualizar cámara de personaje y detección de vehículo/interacción cercana.
	if camara_personaje != null and camara_personaje.modo != CamaraPersonajeScript.Modo.INACTIVA:
		var pos_c := controlador.global_position
		if ciudadano_controlado_id > 0 and not controlador.activo:
			var dc := adaptador.obtener_ciudadano(ciudadano_controlado_id)
			pos_c = dc.get("posicion", pos_c)
		camara_personaje.vincular_visual_controlado(adaptador.obtener_visual_ciudadano(ciudadano_controlado_id))
		camara_personaje.actualizar(dt, pos_c, controlador.direccion_mirada, controlador.agachado)

	if estado in [Estado.CONTROL_TERCERA_PERSONA, Estado.CONTROL_PRIMERA_PERSONA]:
		_vehiculo_cercano_info = puente_conduccion.buscar_vehiculo_cercano(rural, controlador.global_position, 3.8)
		if sistema_interaccion != null and sistema_interaccion.has_method("actualizar_foco"):
			sistema_interaccion.call("actualizar_foco", controlador.global_position, camara_personaje.obtener_direccion_mirada(), false)
	elif estado == Estado.INTERACCION:
		_vehiculo_cercano_info = {"ok": false}
		if sistema_interaccion != null and sistema_interaccion.has_method("actualizar_foco"):
			sistema_interaccion.call("actualizar_foco", controlador.global_position, controlador.direccion_mirada, true)
	else:
		_vehiculo_cercano_info = {"ok": false}
		if sistema_interaccion != null and sistema_interaccion.has_method("limpiar_foco"):
			sistema_interaccion.call("limpiar_foco")

	# 4. Informar a GestorInteriores el foco y modo de cámara actual (streaming + visibilidad isométrica).
	if gestor_interiores != null and gestor_interiores.has_method("actualizar_contexto_camara"):
		var es_iso := estado in [Estado.OBSERVADOR, Estado.SELECCIONADO, Estado.RETORNO_OBSERVADOR]
		var punto_foco := _obtener_punto_foco_actual(es_iso)
		gestor_interiores.call("actualizar_contexto_camara", punto_foco, es_iso, tiene_control_activo())

	# 5. Seguimiento isométrico opcional cuando el usuario pulsa "Seguir personaje" en la ficha.
	if siguiendo_seleccionado and estado == Estado.SELECCIONADO and ciudadano_seleccionado_id > 0:
		var cs := adaptador.obtener_ciudadano(ciudadano_seleccionado_id)
		if not cs.is_empty():
			var cam_a: Variant = rural.get("camara") if "camara" in rural else null
			if cam_a != null and "foco" in cam_a:
				cam_a.foco = (cam_a.foco as Vector3).lerp(cs.get("posicion", Vector3.ZERO), minf(1.0, dt * 6.5))
				if cam_a.has_method("actualizar"):
					cam_a.call("actualizar")
		else:
			deseleccionar()

	# 6. Actualizar marcador inferior discreto.
	if selector != null:
		var id_marc := ciudadano_controlado_id if ciudadano_controlado_id > 0 else ciudadano_seleccionado_id
		var mostrar_m := id_marc > 0 and estado in [
			Estado.SELECCIONADO,
			Estado.TRANSICION_PERSONAJE,
			Estado.CONTROL_TERCERA_PERSONA,
		]
		var pos_m := controlador.global_position
		if not controlador.activo and id_marc > 0:
			var cm := adaptador.obtener_ciudadano(id_marc)
			if cm.is_empty():
				mostrar_m = false
			else:
				pos_m = cm.get("posicion", Vector3.ZERO)
		selector.actualizar_marcador(pos_m, mostrar_m, ciudadano_controlado_id > 0, dt)


func _salir_de_vehiculo_a_pie() -> bool:
	if ciudadano_controlado_id <= 0 or rural == null:
		return false
	var mundo_vp: SubViewport = rural.get("mundo") if "mundo" in rural else null
	var w3d: World3D = mundo_vp.find_world_3d() if mundo_vp != null else null
	var pos_salida := puente_conduccion.calcular_posicion_salida_segura(rural, _indice_vehiculo_activo, w3d)
	var xf_v := puente_conduccion.obtener_transform_vehiculo(rural, _indice_vehiculo_activo)
	var dir_salida := Vector3(xf_v.basis.z.x, 0.0, xf_v.basis.z.z)
	if dir_salida.length_squared() < 0.001:
		dir_salida = Vector3.BACK
	dir_salida = dir_salida.normalized()

	var vis := adaptador.obtener_visual_ciudadano(ciudadano_controlado_id)
	if vis != null:
		vis.visible = true
		vis.position = pos_salida

	var dc := adaptador.obtener_ciudadano(ciudadano_controlado_id)
	var altura_m := float(dc.get("altura_m", 1.72))

	_indice_vehiculo_activo = -1
	_bloquear_entrada_isometrica_rural(true)
	controlador.establecer_activo(true, pos_salida, dir_salida, altura_m)
	adaptador.actualizar_control_manual(ciudadano_controlado_id, pos_salida, Vector3.ZERO, dir_salida, &"quieto")
	camara_personaje.iniciar_entrada(null, pos_salida, dir_salida, altura_m, vis, true)
	_cambiar_estado(Estado.CONTROL_TERCERA_PERSONA)
	return true


func _al_completar_entrada_camara() -> void:
	if estado == Estado.TRANSICION_PERSONAJE:
		_cambiar_estado(Estado.CONTROL_TERCERA_PERSONA)


func _al_completar_salida_camara() -> void:
	if ciudadano_controlado_id > 0:
		var c_act := adaptador.obtener_ciudadano(ciudadano_controlado_id)
		var pos_alc: Vector3 = c_act.get("posicion", controlador.global_position)
		var salida_previa := _calcular_salida_interior(pos_alc)
		adaptador.liberar_control_manual(ciudadano_controlado_id, salida_previa)
	var ultimo_id := ciudadano_controlado_id
	ciudadano_controlado_id = -1
	_bloquear_entrada_isometrica_rural(false)
	if ultimo_id > 0 and not adaptador.obtener_ciudadano(ultimo_id).is_empty():
		ciudadano_seleccionado_id = ultimo_id
		_cambiar_estado(Estado.SELECCIONADO)
		seleccion_cambiada.emit(ultimo_id, adaptador.obtener_ficha_ciudadano(ultimo_id))
	else:
		ciudadano_seleccionado_id = -1
		_cambiar_estado(Estado.OBSERVADOR)
		seleccion_cambiada.emit(-1, {})


func _calcular_salida_interior(posicion: Vector3) -> PackedVector3Array:
	if gestor_interiores != null and gestor_interiores.has_method("calcular_ruta_salida_edificio"):
		var r: Variant = gestor_interiores.call("calcular_ruta_salida_edificio", posicion)
		if r is PackedVector3Array:
			return r as PackedVector3Array
	return PackedVector3Array()


func _avanzar_simulacion_ciudad_en_control(dt: float) -> void:
	if rural == null:
		return
	var menu_ui: Variant = rural.get("menu") if "menu" in rural else null
	if menu_ui != null and menu_ui.has_method("reloj"):
		menu_ui.call("reloj", dt)
	var pausado := bool(rural.get("pausado")) if "pausado" in rural else false
	if not pausado and rural.has_method("avanzar_cuadro"):
		rural.call("avanzar_cuadro", dt)


func _bloquear_entrada_isometrica_rural(bloquear: bool) -> void:
	if rural == null:
		return
	rural.set("controlado", bloquear)
	var gh: Variant = rural.get("gestor_herramientas") if "gestor_herramientas" in rural else null
	if gh != null and gh.has_method("suspender"):
		gh.call("suspender", &"control_npc_03d", bloquear)


func _constructor_activo() -> bool:
	if rural == null:
		return false
	var ed: Variant = rural.get("editor") if "editor" in rural else null
	if ed != null and "activo" in ed and bool(ed.activo):
		return true
	var iarq: Variant = rural.get("integrador_arq") if "integrador_arq" in rural else null
	if iarq != null and iarq.has_method("esta_activo") and bool(iarq.call("esta_activo")):
		return true
	return false


func _obtener_punto_foco_actual(es_isometrica: bool) -> Vector3:
	if not es_isometrica and controlador != null and controlador.activo:
		return controlador.global_position
	if estado == Estado.CONDUCCION and _indice_vehiculo_activo >= 0:
		return puente_conduccion.obtener_transform_vehiculo(rural, _indice_vehiculo_activo).origin
	var cam_a: Variant = rural.get("camara") if (rural != null and "camara" in rural) else null
	if cam_a != null and "foco" in cam_a:
		return cam_a.foco as Vector3
	return Vector3.ZERO


func _establecer_captura_raton(capturar: bool) -> void:
	if DisplayServer.get_name().contains("headless"):
		_captura_raton_activa = false
		return
	_captura_raton_activa = capturar
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capturar else Input.MOUSE_MODE_VISIBLE


func _cambiar_estado(nuevo: Estado) -> void:
	if estado == nuevo:
		return
	estado = nuevo
	var id_ev := ciudadano_controlado_id if ciudadano_controlado_id > 0 else ciudadano_seleccionado_id
	estado_cambiado.emit(int(estado), id_ev)
