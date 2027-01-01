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

const ACCIONES := [&"quieto", &"caminar", &"correr", &"sentado", &"conducir", &"esperar", &"observar", &"panico", &"caido"]

var _perfil: Dictionary = {}
var _accion: StringName = &"quieto"
var _lod: int = 0
var _visual: Node3D = null          # hijo que recibe yaw/orientación
var _esq: Dictionary = {}          # {nodo, huesos, ...} cuando hay esqueleto
var _skel: Skeleton3D = null
var _fase: float = 0.0              # ciclo de marcha en vueltas
var _vel_paso: float = 0.0
var _carrera: float = 0.0
var _gradiente_suelo := Vector3.ZERO
var _posicion_paso := Vector3.ZERO
var _duracion_transicion: float = 0.0
var _origen_transicion: Array[Transform3D] = []
var _tiempo: float = 0.0
var _acum_anim: float = 0.0         # acumulador: animación a 30 Hz
var _velocidad: Vector3 = Vector3.ZERO
var _direccion: Vector3 = Vector3.FORWARD
var _yaw_actual: float = 0.0
var _giro_inicializado: bool = false
var _firma_config: String = ""
var _escala_tiempo: float = 1.0
var _stats := {"generado_ms": 0.0, "mallas": 0, "triangulos": 0}

# El benchmark habilita este acumulador para todas las instancias.
static var _medir_poses := false
static var _tiempo_poses_usec := 0
static var _cantidad_poses := 0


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
	_vel_paso = 0.0
	_carrera = 0.0
	_gradiente_suelo = Vector3.ZERO
	_posicion_paso = global_position if is_inside_tree() else position
	_duracion_transicion = 0.0
	_origen_transicion.clear()
	if datos.has("lod"):
		_lod = clampi(int(datos.get("lod", 0)), 0, 2)
	if reconstruir:
		_construir()


func establecer_movimiento(velocidad: Vector3, direccion: Vector3) -> void:
	_velocidad = velocidad
	if direccion.length_squared() > 0.0001:
		_direccion = direccion.normalized()


func establecer_accion(accion: StringName) -> void:
	var nueva := accion if ACCIONES.has(accion) else &"quieto"
	if _accion == nueva:
		return
	# Caminar, correr y detenerse comparten fase. Una pose especial, como
	# sentarse, nace de la pose visible actual aunque interrumpa otra transici?n.
	if _skel != null and _lod < 2 and not (ANIM.tiene_apoyo(_accion) and ANIM.tiene_apoyo(nueva)):
		_origen_transicion.clear()
		for idx in _skel.get_bone_count():
			_origen_transicion.append(_skel.get_bone_pose(idx))
		_duracion_transicion = 0.22
	_accion = nueva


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


func iniciar_perfil_poses() -> void:
	_tiempo_poses_usec = 0
	_cantidad_poses = 0
	_medir_poses = true


func terminar_perfil_poses() -> Dictionary:
	_medir_poses = false
	return {"tiempo_usec": _tiempo_poses_usec, "poses": _cantidad_poses}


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
	if dt_sim <= 0.0:
		return
	_actualizar_orientacion(dt_sim)
	# Mantener el coste por distancia. LOD intermedio reutiliza la misma
	# soluci?n sin actualizar tantas veces y LOD est?tico no escribe huesos.
	if _skel != null and _lod < 2 and is_visible_in_tree():
		_acum_anim = minf(_acum_anim + dt_sim, 0.25)
		var intervalo := (1.0 / 30.0) if _lod == 0 else (1.0 / 18.0)
		if _acum_anim >= intervalo:
			_actualizar_animacion(_acum_anim)
			_acum_anim = 0.0


func _actualizar_animacion(delta: float) -> void:
	var inicio := Time.get_ticks_usec() if _medir_poses else 0
	var vel := Vector2(_velocidad.x, _velocidad.z).length()
	var apoyado := ANIM.tiene_apoyo(_accion)
	var vel_objetivo := vel if apoyado else 0.0
	_vel_paso = move_toward(_vel_paso, vel_objetivo, delta * (9.0 if vel_objetivo > _vel_paso else 6.0))
	var carrera_objetivo := smoothstep(2.0, 2.9, _vel_paso)
	if _accion == &"correr":
		carrera_objetivo = smoothstep(1.55, 2.50, _vel_paso)
	_carrera = move_toward(_carrera, carrera_objetivo, delta * 4.0)
	var rig: Dictionary = _esq.esq
	var paso := ANIM.longitud_paso(_vel_paso, _carrera, float(rig.H))
	if apoyado:
		# Una orden brusca no adelanta varios pasos mientras a?n est?
		# entrando la pose de carrera. En r?gimen, ambas velocidades coinciden.
		var avance := minf(vel_objetivo, _vel_paso)
		_fase = fposmod(_fase + avance * delta / maxf(0.18, 2.0 * paso), 1.0)
	var pendiente := _estimar_pendiente(delta)
	_duracion_transicion = maxf(0.0, _duracion_transicion - delta)
	var mezcla := smoothstep(0.0, 0.22, 0.22 - _duracion_transicion)
	ANIM.aplicar(_skel, rig, _perfil, _accion, _fase, _tiempo, _vel_paso, _carrera,
		pendiente, _origen_transicion, mezcla)
	if _medir_poses:
		_tiempo_poses_usec += Time.get_ticks_usec() - inicio
		_cantidad_poses += 1


## Aproxima un plano tangente a partir del desplazamiento visual real. La
## autoridad externa conserva la cota del cuerpo. No se a?aden rayos por NPC.
func _estimar_pendiente(delta: float) -> float:
	var posicion := global_position if is_inside_tree() else position
	var desplazamiento := posicion - _posicion_paso
	_posicion_paso = posicion
	var horizontal := Vector3(desplazamiento.x, 0.0, desplazamiento.z)
	if horizontal.length_squared() > 0.000009:
		var gradiente := Vector3.ZERO
		if horizontal.length() <= maxf(0.65, delta * 6.0) and absf(desplazamiento.y) < 0.35:
			gradiente = horizontal.normalized() * clampf(desplazamiento.y / horizontal.length(), -0.55, 0.55)
		_gradiente_suelo = _gradiente_suelo.lerp(gradiente, minf(1.0, delta * 12.0))
	elif absf(desplazamiento.y) >= 0.35:
		_gradiente_suelo = Vector3.ZERO
	var base_visual := _visual.global_basis if is_inside_tree() else _visual.basis
	return base_visual.z.normalized().dot(_gradiente_suelo)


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
				_yaw_actual += clampf(dif * minf(1.0, delta * 10.0), -5.6 * delta, 5.6 * delta)
	if _visual != null and is_instance_valid(_visual):
		_visual.rotation.y = _yaw_actual


## En "caido"/"sentado" el contrato solo cambia la pose; el posicionamiento
## vertical (p. ej. asiento) corresponde al sistema externo o a una futura
## API de anclaje. Aquí solo se documenta el estado.
