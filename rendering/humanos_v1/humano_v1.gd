extends Node3D
## Humano V1 — punto de entrada estable: res://rendering/humanos_v1/humano_v1.tscn
##
## Contrato público (compartido con la simulación):
##   configurar(datos: Dictionary) -> void
##   establecer_movimiento(velocidad: Vector3, direccion: Vector3) -> void
##   establecer_accion(accion: StringName) -> void
##   establecer_lod(nivel: int) -> void
##   obtener_perfil() -> Dictionary
##
## Convenciones: Y arriba, frente local -Z, origen entre los pies,
## 1 unidad = 1 m. establecer_movimiento controla solo la representación
## visual (paso y orientación del modelo); el sistema externo posiciona el nodo.

const PERFIL = preload("res://rendering/humanos_v1/perfil_humano.gd")
const CONSTR = preload("res://rendering/humanos_v1/constructor_humano.gd")
const ANIM = preload("res://rendering/humanos_v1/animacion_humana.gd")

const ACCIONES := [&"quieto", &"caminar", &"correr", &"sentado", &"conducir", &"esperar", &"panico", &"caido"]

var _perfil: Dictionary = {}
var _accion: StringName = &"quieto"
var _lod: int = 0
var _visual: Node3D = null          # hijo que recibe yaw/orientación
var _esq: Dictionary = {}          # {nodo, huesos, ...} cuando hay esqueleto
var _skel: Skeleton3D = null
var _fase: float = 0.0              # ciclo de marcha en radianes
var _tiempo: float = 0.0
var _acum_anim: float = 0.0         # acumulador: animación a 30 Hz
var _velocidad: Vector3 = Vector3.ZERO
var _direccion: Vector3 = Vector3.FORWARD * -1.0
var _yaw_actual: float = 0.0
var _giro_inicializado: bool = false
var _firma_config: String = ""
var _escala_tiempo: float = 1.0
var _stats := {"generado_ms": 0.0, "mallas": 0, "triangulos": 0}


func _ready() -> void:
	# Permite instanciar sin configurar (p. ej. placeholder) sin romper.
	pass


## Configura el personaje. Acepta el contrato mínimo {id, semilla, arquetipo,
## altura_m} más campos opcionales del perfil. Reconstruye la malla si cambian
## semilla/arquetipo/LOD.
func configurar(datos: Dictionary) -> void:
	var nuevo := PERFIL.resolver(datos)
	var firma := str([datos, int(datos.get("lod", _lod))])
	var reconstruir := _visual == null or not is_instance_valid(_visual) or firma != _firma_config
	_perfil = nuevo
	_firma_config = firma
	_accion = &"quieto"
	_fase = 0.0
	if datos.has("lod"):
		_lod = clampi(int(datos.get("lod", 0)), 0, 2)
	if reconstruir:
		_construir()


func establecer_movimiento(velocidad: Vector3, direccion: Vector3) -> void:
	_velocidad = velocidad
	if direccion.length_squared() > 0.0001:
		_direccion = direccion.normalized()


func establecer_accion(accion: StringName) -> void:
	if _accion == accion:
		return
	_accion = accion if ACCIONES.has(accion) else &"quieto"
	# Reinicia el ciclo al cambiar a un estado con zancada para evitar saltos.
	if _accion == &"caminar" or _accion == &"correr" or _accion == &"panico":
		_fase = 0.0


func establecer_lod(nivel: int) -> void:
	var n := clampi(nivel, 0, 2)
	if n == _lod:
		return
	_lod = n
	if _visual != null and is_instance_valid(_visual) and not _esq.is_empty() and not _perfil.is_empty():
		var t0 := Time.get_ticks_usec()
		CONSTR.actualizar_lod(_esq, _perfil, _lod, _visual)
		_skel = _esq.get("skel") as Skeleton3D
		_recalcular_stats(float(Time.get_ticks_usec() - t0) / 1000.0)
		_visual.rotation.y = _yaw_actual
		if _skel != null and is_instance_valid(_skel) and _lod < 2:
			_actualizar_animacion(0.0)
	else:
		_construir()


func establecer_escala_tiempo(escala: float) -> void:
	_escala_tiempo = clampf(escala, 0.0, 10.0)


func obtener_perfil() -> Dictionary:
	return _perfil.duplicate(true)


## Estadísticas de generación/render del último build (para benchmarks).
func estadisticas() -> Dictionary:
	return _stats.duplicate()


func _construir() -> void:
	var t0 := Time.get_ticks_msec()
	if _visual != null and is_instance_valid(_visual):
		_visual.queue_free()
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_esq = {}
	_skel = null
	_stats = {"generado_ms": 0.0, "mallas": 0, "triangulos": 0}
	if not _perfil.is_empty():
		_esq = CONSTR.construir(_perfil, _lod, _visual)
		_skel = _esq.get("skel") as Skeleton3D
		_recalcular_stats(float(Time.get_ticks_msec() - t0))
	if _visual != null and is_instance_valid(_visual):
		_visual.rotation.y = _yaw_actual
	if _skel != null and is_instance_valid(_skel) and _lod < 2:
		_actualizar_animacion(0.0)


func _recalcular_stats(gen_ms: float) -> void:
	_stats = {"generado_ms": gen_ms, "mallas": 0, "triangulos": 0}
	var lod2: MeshInstance3D = _esq.get("lod2")
	if _lod >= 2 and lod2 != null and is_instance_valid(lod2) and lod2.mesh != null:
		_stats["mallas"] = 1
		_stats["triangulos"] = _contar_tris(lod2.mesh)
	elif _skel != null and is_instance_valid(_skel):
		var n := 0
		var mallas_p: Dictionary = _esq.get("mallas_parte", {})
		for mi_v: Variant in mallas_p.values():
			var m := mi_v as MeshInstance3D
			if m != null and is_instance_valid(m) and m.mesh != null:
				n += 1
				_stats["triangulos"] += _contar_tris(m.mesh)
		_stats["mallas"] = n


func _contar_tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var arrays := m.surface_get_arrays(s)
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx != null:
			t += idx.size() / 3
		else:
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			t += v.size() / 3
	return t


func _process(delta: float) -> void:
	var dt_sim := delta * _escala_tiempo
	_tiempo += dt_sim
	# LOD2 es malla estática fusionada (esqueleto oculto): no animar huesos.
	# El resto se actualiza a ~30 Hz escalado al tiempo de simulación.
	if _skel != null and is_instance_valid(_skel) and _lod < 2 and dt_sim > 0.0:
		_acum_anim = minf(_acum_anim + dt_sim, 0.25)
		if _acum_anim >= 1.0 / 30.0:
			_actualizar_animacion(_acum_anim)
			_acum_anim = 0.0
	if dt_sim > 0.0:
		_actualizar_orientacion(dt_sim)


func _actualizar_animacion(delta: float) -> void:
	var vel := Vector2(_velocidad.x, _velocidad.z).length()
	# Avance de fase sincronizado con la velocidad real (m/s -> rad/s).
	var zancada: float = ANIM.ZANCADA.get(_accion, 0.72)
	match _accion:
		&"caminar":
			_fase += vel * delta / zancada * PI
		&"correr":
			_fase += vel * delta / zancada * PI
		&"panico":
			_fase += delta * 7.0
	if _fase > TAU * 4.0:
		_fase = fmod(_fase, TAU)
	# En "sentado"/"conducir"/"caido" el cuerpo raíz se reposa; las acciones
	# especiales de suelo se asumen manejadas por la pose de huesos.
	ANIM.aplicar(_skel, _esq.get("huesos", {}), _perfil, _accion, _fase, _tiempo, vel)


func _actualizar_orientacion(delta: float) -> void:
	var vel := Vector2(_velocidad.x, _velocidad.z).length()
	if vel > 0.05:
		# Convertir la dirección mundial al espacio del nodo raíz (no del hijo _visual,
		# que ya acumula _yaw_actual y causaría oscilación/deriva angular).
		var dir_local := global_transform.basis.inverse() * _direccion
		dir_local.y = 0.0
		if dir_local.length_squared() > 0.0001:
			var deseado := atan2(-dir_local.x, -dir_local.z)
			if not _giro_inicializado:
				_yaw_actual = deseado
				_giro_inicializado = true
			else:
				# Interpolación angular más corta.
				var dif := wrapf(deseado - _yaw_actual, -PI, PI)
				_yaw_actual += dif * minf(1.0, delta * 10.0)
	if _visual != null and is_instance_valid(_visual):
		_visual.rotation.y = _yaw_actual


## En "caido"/"sentado" el contrato solo cambia la pose; el posicionamiento
## vertical (p. ej. asiento) corresponde al sistema externo o a una futura
## API de anclaje. Aquí solo se documenta el estado.
