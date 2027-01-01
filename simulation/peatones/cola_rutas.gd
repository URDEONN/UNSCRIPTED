extends RefCounted
class_name ColaRutas
## Cola incremental de planificación de rutas con presupuesto por cuadro,
## prioridades, cancelación de solicitudes obsoletas y caché invalidada por revisión.

const PRIO_ALTA := 0
const PRIO_NORMAL := 1
const PRIO_BAJA := 2

var presupuesto_ms: float = 3.0
var cache_max_entradas: int = 512

var _cola: Array[Dictionary] = []
var _pendiente_por_agente: Dictionary = {} # agente_id (int) -> seq (int)
var _cache: Dictionary = {} # clave (String) -> Dictionary resultado
var _cache_revision: int = -1
var _seq_actual: int = 0

# Métricas verificables
var solicitudes_totales: int = 0
var solicitudes_resueltas: int = 0
var solicitudes_canceladas: int = 0
var rutas_obsoletas_descartadas: int = 0
var cache_hits: int = 0
var excedidos_presupuesto: int = 0
var cola_maxima: int = 0
var tiempo_ultimo_cuadro_ms: float = 0.0
var peor_cuadro_ms: float = 0.0
var procesadas_ultimo_cuadro: int = 0
var historial_cuadros_ms: PackedFloat32Array = PackedFloat32Array()


func limpiar() -> void:
	_cola.clear()
	_pendiente_por_agente.clear()
	_cache.clear()
	_cache_revision = -1


func reiniciar_metricas() -> void:
	solicitudes_totales = 0
	solicitudes_resueltas = 0
	solicitudes_canceladas = 0
	cache_hits = 0
	excedidos_presupuesto = 0
	cola_maxima = _cola.size()
	tiempo_ultimo_cuadro_ms = 0.0
	peor_cuadro_ms = 0.0
	procesadas_ultimo_cuadro = 0
	historial_cuadros_ms.clear()


func encolar(
	agente_id: int,
	origen: Vector3,
	destino: Vector3,
	callback: Callable,
	prioridad: int = PRIO_NORMAL,
	opciones: Dictionary = {}
) -> int:
	_seq_actual += 1
	solicitudes_totales += 1
	if _pendiente_por_agente.has(agente_id):
		solicitudes_canceladas += 1
	_pendiente_por_agente[agente_id] = _seq_actual
	_cola.append({
		"seq": _seq_actual,
		"agente_id": agente_id,
		"origen": origen,
		"destino": destino,
		"callback": callback,
		"prioridad": prioridad,
		"opciones": opciones,
	})
	if _cola.size() > cola_maxima:
		cola_maxima = _cola.size()
	return _seq_actual


func cancelar_agente(agente_id: int) -> void:
	if _pendiente_por_agente.has(agente_id):
		_pendiente_por_agente.erase(agente_id)
		solicitudes_canceladas += 1


func invalidar_revision(nueva_revision: int) -> int:
	if nueva_revision == _cache_revision:
		return 0
	_cache.clear()
	_cache_revision = nueva_revision
	var descartadas := _pendiente_por_agente.size()
	_pendiente_por_agente.clear()
	_cola.clear()
	rutas_obsoletas_descartadas += descartadas
	return descartadas


func pendientes() -> int:
	return _pendiente_por_agente.size()


func procesar(nav: Node) -> int:
	procesadas_ultimo_cuadro = 0
	tiempo_ultimo_cuadro_ms = 0.0
	if nav == null or _cola.is_empty():
		return 0

	var rev: int = int(nav.call("obtener_revision"))
	if rev != _cache_revision:
		_cache.clear()
		_cache_revision = rev

	# Ordenar solo cuando hay prioridades mixtas (cola pequeña/media).
	if _cola.size() > 1:
		_cola.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var pa := int(a.prioridad)
			var pb := int(b.prioridad)
			if pa != pb:
				return pa < pb
			return int(a.seq) < int(b.seq)
		)

	var t_ini := Time.get_ticks_usec()
	var limite_usec := int(presupuesto_ms * 1000.0)
	var idx := 0

	while idx < _cola.size():
		var req: Dictionary = _cola[idx]
		idx += 1
		var aid := int(req.agente_id)
		# Saltar solicitudes reemplazadas o canceladas.
		if int(_pendiente_por_agente.get(aid, -1)) != int(req.seq):
			continue
		_pendiente_por_agente.erase(aid)

		var origen: Vector3 = req.origen
		var destino: Vector3 = req.destino
		var opciones: Dictionary = req.opciones
		var clave := _clave_cache(origen, destino, opciones, rev)
		var res: Dictionary
		if _cache.has(clave):
			cache_hits += 1
			res = (_cache[clave] as Dictionary).duplicate()
		else:
			res = nav.call("calcular_ruta", origen, destino, opciones)
			if bool(res.get("ok", false)):
				if _cache.size() >= cache_max_entradas:
					_cache.clear()
				_cache[clave] = res.duplicate()

		solicitudes_resueltas += 1
		procesadas_ultimo_cuadro += 1
		var cb: Callable = req.callback
		if cb.is_valid():
			cb.call(res)

		var transcurrido := Time.get_ticks_usec() - t_ini
		if transcurrido >= limite_usec:
			if procesadas_ultimo_cuadro == 1 and float(transcurrido) / 1000.0 > presupuesto_ms:
				excedidos_presupuesto += 1
			break

	if idx >= _cola.size():
		_cola.clear()
	elif idx > 0:
		_cola = _cola.slice(idx)

	tiempo_ultimo_cuadro_ms = float(Time.get_ticks_usec() - t_ini) / 1000.0
	if tiempo_ultimo_cuadro_ms > peor_cuadro_ms:
		peor_cuadro_ms = tiempo_ultimo_cuadro_ms
	historial_cuadros_ms.append(tiempo_ultimo_cuadro_ms)
	if historial_cuadros_ms.size() > 600:
		historial_cuadros_ms.remove_at(0)
	return procesadas_ultimo_cuadro


func obtener_metricas() -> Dictionary:
	var p95 := 0.0
	var p99 := 0.0
	if not historial_cuadros_ms.is_empty():
		var sorted := Array(historial_cuadros_ms)
		sorted.sort()
		p95 = float(sorted[mini(sorted.size() - 1, int(floor(float(sorted.size()) * 0.95)))])
		p99 = float(sorted[mini(sorted.size() - 1, int(floor(float(sorted.size()) * 0.99)))])
	return {
		"pendientes": _pendiente_por_agente.size(),
		"cola_interna": _cola.size(),
		"cola_maxima": cola_maxima,
		"solicitudes_totales": solicitudes_totales,
		"solicitudes_resueltas": solicitudes_resueltas,
		"solicitudes_canceladas": solicitudes_canceladas,
		"rutas_obsoletas_descartadas": rutas_obsoletas_descartadas,
		"cache_hits": cache_hits,
		"excedidos_presupuesto": excedidos_presupuesto,
		"tiempo_ultimo_cuadro_ms": snappedf(tiempo_ultimo_cuadro_ms, 0.001),
		"peor_cuadro_ms": snappedf(peor_cuadro_ms, 0.001),
		"p95_ms": snappedf(p95, 0.001),
		"p99_ms": snappedf(p99, 0.001),
		"procesadas_ultimo_cuadro": procesadas_ultimo_cuadro,
	}


static func _clave_cache(o: Vector3, d: Vector3, opciones: Dictionary, rev: int) -> String:
	return "%d|%d,%d|%d,%d|%d|%s|%s|%s" % [
		rev,
		int(round(o.x * 0.5)), int(round(o.z * 0.5)),
		int(round(d.x * 0.5)), int(round(d.z * 0.5)),
		1 if bool(opciones.get("solo_cebra", false)) else 0,
		str(opciones.get("penalizacion_cruce", 2.0)),
		str(opciones.get("evitar_cruce", "")),
		str(opciones.get("evitar_tramo", PackedVector3Array())),
	]
