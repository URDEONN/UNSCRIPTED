extends Node3D
class_name CamaraPersonaje
## Cámara de tercera y primera persona para control directo de ciudadanos (Sprint 03D).
## - Transición suave desde/hacia la cámara ortográfica original (`Aerea`).
## - Tercera persona: distancia 3–5 m configurable con rueda, altura adaptada al arquetipo,
##   rotación libre, mirada libre con Alt, barrido anti-oclusión contra muros/techos
##   y acortamiento automático al entrar en habitaciones pequeñas.
## - Primera persona: ubicada a la altura de los ojos, ocultando localmente solo la malla
##   `cabeza` del ciudadano controlado sin afectar al resto de habitantes.

enum Modo {
	INACTIVA,
	TRANSICION_ENTRADA,
	TERCERA_PERSONA,
	PRIMERA_PERSONA,
	TRANSICION_SALIDA,
}

signal transicion_entrada_completada
signal transicion_salida_completada

@export var sensibilidad_raton: float = 0.0028
@export var distancia_deseada: float = 3.8
@export var distancia_min: float = 1.45
@export var distancia_max: float = 6.2
@export var duracion_transicion: float = 0.52

var camara: Camera3D = null
var modo: Modo = Modo.INACTIVA
var mirada_libre_activa: bool = false

var yaw: float = 0.0
var pitch: float = -0.22
var _yaw_movimiento_fijo: float = 0.0

var _pivote_suave: Vector3 = Vector3.ZERO
var _distancia_efectiva: float = 3.8
var _altura_personaje: float = 1.72
var _agachado: bool = false
var _visual_controlado: Node3D = null
var _cabeza_oculta: bool = false

var _t_trans: float = 0.0
var _trans_origen_xf: Transform3D = Transform3D.IDENTITY
var _trans_origen_fov: float = 52.0
var _camara_aerea: Camera3D = null


func _ready() -> void:
	camara = Camera3D.new()
	camara.name = "CamaraCiudadano3D"
	camara.projection = Camera3D.PROJECTION_PERSPECTIVE
	camara.fov = 62.0
	camara.near = 0.07
	camara.far = 950.0
	add_child(camara)


func iniciar_entrada(
	cam_origen: Camera3D,
	pos_personaje: Vector3,
	dir_personaje: Vector3,
	altura_m: float,
	visual_npc: Node3D,
	inmediato: bool = false
) -> void:
	_camara_aerea = cam_origen
	_altura_personaje = clampf(altura_m, 1.45, 2.05)
	_agachado = false
	_restaurar_cabeza()
	_visual_controlado = visual_npc

	# En Godot Camera3D mira hacia -Z; colocar cámara detrás del personaje (-dir_personaje).
	var dir_xz := Vector3(dir_personaje.x, 0.0, dir_personaje.z)
	if dir_xz.length_squared() < 0.001:
		dir_xz = Vector3(0.0, 0.0, 1.0)
	dir_xz = dir_xz.normalized()
	yaw = atan2(-dir_xz.x, -dir_xz.z)
	_yaw_movimiento_fijo = yaw
	pitch = -0.22
	_pivote_suave = pos_personaje + Vector3(0.0, _altura_seguimiento(), 0.0)
	_distancia_efectiva = distancia_deseada

	if cam_origen != null:
		_trans_origen_xf = cam_origen.global_transform
	else:
		_trans_origen_xf = _calcular_transform_tercera(_pivote_suave)
	_trans_origen_fov = 44.0

	camara.make_current()
	if inmediato or duracion_transicion <= 0.01:
		modo = Modo.TERCERA_PERSONA
		camara.fov = 62.0
		camara.global_transform = _calcular_transform_tercera(_pivote_suave)
		transicion_entrada_completada.emit()
	else:
		modo = Modo.TRANSICION_ENTRADA
		_t_trans = 0.0
		camara.fov = _trans_origen_fov
		camara.global_transform = _trans_origen_xf


func iniciar_salida(cam_destino: Camera3D, pos_personaje: Vector3, inmediato: bool = false) -> void:
	_restaurar_cabeza()
	_camara_aerea = cam_destino
	if _camara_aerea != null:
		if "foco" in _camara_aerea:
			_camara_aerea.set("foco", pos_personaje)
		if _camara_aerea.has_method("actualizar"):
			_camara_aerea.call("actualizar")

	if inmediato or _camara_aerea == null or duracion_transicion <= 0.01:
		_finalizar_salida()
		return

	_trans_origen_xf = camara.global_transform
	_trans_origen_fov = camara.fov
	_t_trans = 0.0
	modo = Modo.TRANSICION_SALIDA


func alternar_primera_tercera() -> Modo:
	if modo == Modo.TERCERA_PERSONA:
		establecer_perspectiva(true)
	elif modo == Modo.PRIMERA_PERSONA:
		establecer_perspectiva(false)
	return modo


func establecer_perspectiva(primera_persona: bool) -> void:
	if primera_persona:
		modo = Modo.PRIMERA_PERSONA
		camara.fov = 70.0
		pitch = clampf(pitch, deg_to_rad(-78.0), deg_to_rad(78.0))
		_aplicar_visibilidad_cabeza(false)
	else:
		modo = Modo.TERCERA_PERSONA
		camara.fov = 62.0
		pitch = clampf(pitch, deg_to_rad(-68.0), deg_to_rad(58.0))
		_aplicar_visibilidad_cabeza(true)


func vincular_visual_controlado(visual_npc: Node3D) -> void:
	if _visual_controlado != visual_npc:
		_restaurar_cabeza()
		_visual_controlado = visual_npc
		if modo == Modo.PRIMERA_PERSONA:
			_aplicar_visibilidad_cabeza(false)


func procesar_movimiento_raton(relativo: Vector2, alt_presionado: bool) -> void:
	if modo != Modo.TERCERA_PERSONA and modo != Modo.PRIMERA_PERSONA:
		return
	if alt_presionado and not mirada_libre_activa:
		mirada_libre_activa = true
		_yaw_movimiento_fijo = yaw
	elif not alt_presionado and mirada_libre_activa:
		mirada_libre_activa = false

	yaw = wrapf(yaw - relativo.x * sensibilidad_raton, -PI, PI)
	if not mirada_libre_activa:
		_yaw_movimiento_fijo = yaw

	var lim_inf := deg_to_rad(-78.0) if modo == Modo.PRIMERA_PERSONA else deg_to_rad(-68.0)
	var lim_sup := deg_to_rad(78.0) if modo == Modo.PRIMERA_PERSONA else deg_to_rad(56.0)
	pitch = clampf(pitch - relativo.y * sensibilidad_raton, lim_inf, lim_sup)


func ajustar_zoom_rueda(paso: float) -> void:
	if modo == Modo.TERCERA_PERSONA:
		distancia_deseada = clampf(distancia_deseada + paso * 0.42, distancia_min, distancia_max)


func obtener_base_movimiento() -> Basis:
	var y_ref := _yaw_movimiento_fijo if (mirada_libre_activa and modo == Modo.TERCERA_PERSONA) else yaw
	return Basis(Vector3.UP, y_ref)


func obtener_direccion_mirada() -> Vector3:
	return (-camara.global_transform.basis.z).normalized() if camara != null else Vector3.FORWARD


func cabeza_esta_oculta() -> bool:
	return _cabeza_oculta


func desactivar_inmediato() -> void:
	_restaurar_cabeza()
	modo = Modo.INACTIVA
	if _camara_aerea != null and is_instance_valid(_camara_aerea):
		_camara_aerea.make_current()


func actualizar(dt: float, pos_personaje: Vector3, dir_personaje: Vector3, agachado: bool) -> void:
	if modo == Modo.INACTIVA or camara == null:
		return
	_agachado = agachado

	if modo == Modo.TRANSICION_ENTRADA:
		_t_trans = minf(1.0, _t_trans + dt / maxf(0.05, duracion_transicion))
		var s := _suavizar(_t_trans)
		_pivote_suave = pos_personaje + Vector3(0.0, _altura_seguimiento(), 0.0)
		var xf_meta := _calcular_transform_tercera(_pivote_suave)
		camara.global_position = _trans_origen_xf.origin.lerp(xf_meta.origin, s)
		var q_a := _trans_origen_xf.basis.orthonormalized().get_rotation_quaternion()
		var q_b := xf_meta.basis.orthonormalized().get_rotation_quaternion()
		camara.global_transform.basis = Basis(q_a.slerp(q_b, s))
		camara.fov = lerpf(_trans_origen_fov, 62.0, s)
		if _t_trans >= 1.0:
			modo = Modo.TERCERA_PERSONA
			transicion_entrada_completada.emit()
		return

	if modo == Modo.TRANSICION_SALIDA:
		_t_trans = minf(1.0, _t_trans + dt / maxf(0.05, duracion_transicion))
		var s2 := _suavizar(_t_trans)
		var xf_aerea := _camara_aerea.global_transform if (_camara_aerea != null and is_instance_valid(_camara_aerea)) else _trans_origen_xf
		camara.global_position = _trans_origen_xf.origin.lerp(xf_aerea.origin, s2)
		var qa2 := _trans_origen_xf.basis.orthonormalized().get_rotation_quaternion()
		var qb2 := xf_aerea.basis.orthonormalized().get_rotation_quaternion()
		camara.global_transform.basis = Basis(qa2.slerp(qb2, s2))
		camara.fov = lerpf(_trans_origen_fov, 44.0, s2)
		if _t_trans >= 1.0:
			_finalizar_salida()
		return

	if modo == Modo.PRIMERA_PERSONA:
		_aplicar_visibilidad_cabeza(false)
		var alt_ojos := _altura_personaje * 0.91 - (0.46 if _agachado else 0.0)
		# Respetar techo bajo para evitar que la cámara atraviese losas o dinteles.
		alt_ojos = _limitar_altura_bajo_techo(pos_personaje, alt_ojos)
		var rot_fp := Basis.from_euler(Vector3(pitch, yaw, 0.0))
		var adelante_xz := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var pos_ojos := pos_personaje + Vector3(0.0, alt_ojos, 0.0) + adelante_xz * 0.09
		camara.global_transform = Transform3D(rot_fp, pos_ojos)
		return

	# Modo TERCERA_PERSONA: seguimiento amortiguado + colisión suave contra muros/techos.
	var objetivo_pivote := pos_personaje + Vector3(0.0, _altura_seguimiento(), 0.0)
	var factor_seg := minf(1.0, dt * 14.0)
	_pivote_suave = _pivote_suave.lerp(objetivo_pivote, factor_seg)
	if _pivote_suave.distance_to(objetivo_pivote) > 2.5:
		_pivote_suave = objetivo_pivote

	var xf_tp := _calcular_transform_tercera(_pivote_suave, dt)
	camara.global_transform = xf_tp
	_mantener_personaje_orientado(dir_personaje)


func _mantener_personaje_orientado(_dir_personaje: Vector3) -> void:
	pass


func _altura_seguimiento() -> float:
	var base := clampf(_altura_personaje * 0.88, 1.35, 1.65)
	return base - (0.42 if _agachado else 0.0)


func _calcular_transform_tercera(pivote: Vector3, dt: float = 0.016) -> Transform3D:
	var rot := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var dir_atras := rot.z.normalized()
	var dist_max_segura := _medir_distancia_libre(pivote, dir_atras, rot.x.normalized(), distancia_deseada)

	if dist_max_segura < _distancia_efectiva:
		# Acercamiento inmediato para no atravesar paredes ni techos al cruzar puertas.
		_distancia_efectiva = lerpf(_distancia_efectiva, dist_max_segura, minf(1.0, dt * 26.0))
	else:
		# Recuperación progresiva después de salir del obstáculo.
		_distancia_efectiva = lerpf(_distancia_efectiva, dist_max_segura, minf(1.0, dt * 6.0))

	_distancia_efectiva = clampf(_distancia_efectiva, 0.55, distancia_max)
	var pos_cam := pivote + dir_atras * _distancia_efectiva
	return Transform3D(rot, pos_cam)


func _medir_distancia_libre(pivote: Vector3, dir_atras: Vector3, eje_lat: Vector3, dist_obj: float) -> float:
	var w3d := get_world_3d()
	if w3d == null:
		return dist_obj
	var space := w3d.direct_space_state
	var mejor := dist_obj
	var offsets := [Vector3.ZERO, eje_lat * 0.16, -eje_lat * 0.16, Vector3(0.0, 0.14, 0.0)]
	for off: Vector3 in offsets:
		var desde := pivote + off * 0.35
		var hasta := pivote + off + dir_atras * (dist_obj + 0.24)
		var q := PhysicsRayQueryParameters3D.create(desde, hasta, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var p_hit: Vector3 = hit.get("position", hasta)
			var d := maxf(0.55, desde.distance_to(p_hit) - 0.24)
			if d < mejor:
				mejor = d
	return mejor


func _limitar_altura_bajo_techo(pos_base: Vector3, alt_deseada: float) -> float:
	var w3d := get_world_3d()
	if w3d == null:
		return alt_deseada
	var q := PhysicsRayQueryParameters3D.create(
		pos_base + Vector3(0.0, 0.55, 0.0),
		pos_base + Vector3(0.0, alt_deseada + 0.18, 0.0),
		1
	)
	var hit := w3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return alt_deseada
	var y_techo := float((hit.get("position", pos_base) as Vector3).y)
	return clampf(y_techo - pos_base.y - 0.18, 0.65, alt_deseada)


func _aplicar_visibilidad_cabeza(visible_ahora: bool) -> void:
	if _visual_controlado == null or not is_instance_valid(_visual_controlado):
		_cabeza_oculta = false
		return
	var esq: Variant = _visual_controlado.get("_esq")
	if esq is Dictionary:
		var partes: Variant = (esq as Dictionary).get("mallas_parte", {})
		if partes is Dictionary and (partes as Dictionary).has("cabeza"):
			var mi_c: Variant = (partes as Dictionary)["cabeza"]
			if mi_c is Node3D and is_instance_valid(mi_c):
				(mi_c as Node3D).visible = visible_ahora
				_cabeza_oculta = not visible_ahora
				return
	_cabeza_oculta = false


func _restaurar_cabeza() -> void:
	_aplicar_visibilidad_cabeza(true)
	_cabeza_oculta = false


func _finalizar_salida() -> void:
	_restaurar_cabeza()
	modo = Modo.INACTIVA
	if _camara_aerea != null and is_instance_valid(_camara_aerea):
		_camara_aerea.make_current()
	transicion_salida_completada.emit()


static func _suavizar(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
