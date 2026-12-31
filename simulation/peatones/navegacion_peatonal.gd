extends Node
class_name NavegacionPeatonal
## Servicio público de navegación peatonal y accesibilidad urbana (Sprint 03A).
## Instanciable como Node sin autoload global.
## Convenciones: coordenadas mundiales, Y hacia arriba, distancias en metros, IDs estables.

signal red_reconstruida(revision: int)
signal region_actualizada(limites: AABB, revision: int)
signal bloqueo_modificado(id: StringName, activo: bool, revision: int)

const Grafo = preload("res://simulation/peatones/grafo_peatonal.gd")
const SeguridadVial = preload("res://simulation/peatones/seguridad_vial_peatonal.gd")

var _grafo: Grafo = Grafo.new()
var _revision: int = 0
var _ultimo_datos_mundo: Dictionary = {}
var _vehiculos_activos: Array = []

# Métricas de rendimiento y diagnóstico
var _tiempo_reconstruccion_ms: float = 0.0
var _tiempo_ultima_region_ms: float = 0.0
var _total_reconstrucciones: int = 0
var _total_actualizaciones_regionales: int = 0
var _consultas_totales: int = 0
var _consultas_exitosas: int = 0
var _consultas_fallidas: int = 0
var _tiempo_consultas_acum_ms: float = 0.0
var _tiempo_consulta_max_ms: float = 0.0
var _motivos_fallo: Dictionary = {}


func obtener_revision() -> int:
	return _revision


func reconstruir(datos_mundo: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	_ultimo_datos_mundo = datos_mundo
	_vehiculos_activos = datos_mundo.get("vehiculos_activos", [])
	_grafo.construir(datos_mundo)
	_revision += 1
	_total_reconstrucciones += 1
	_tiempo_reconstruccion_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	red_reconstruida.emit(_revision)


func actualizar_region(limites: AABB, datos_mundo: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	if not datos_mundo.is_empty():
		_ultimo_datos_mundo = datos_mundo
		_vehiculos_activos = datos_mundo.get("vehiculos_activos", [])
		# Actualización ligera si solo cambiaron estados de semáforos o portones en la región.
		if bool(datos_mundo.get("solo_estado_dinamico", false)):
			_sincronizar_estados_en_region(limites, datos_mundo)
		else:
			_grafo.construir(datos_mundo)
	else:
		# Re-evaluar bloqueos dinámicos dentro de los límites sin rehacer todo el grafo.
		for bid: StringName in _grafo.bloqueos_dinamicos:
			var b_box: AABB = _grafo.bloqueos_dinamicos[bid]
			if b_box.intersects(limites):
				_grafo.establecer_bloqueo(bid, b_box, true)

	_revision += 1
	_total_actualizaciones_regionales += 1
	_tiempo_ultima_region_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	region_actualizada.emit(limites, _revision)


func calcular_ruta(origen: Vector3, destino: Vector3, opciones: Dictionary = {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var res := _grafo.calcular_ruta(origen, destino, opciones)
	var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0

	_consultas_totales += 1
	_tiempo_consultas_acum_ms += dt_ms
	_tiempo_consulta_max_ms = maxf(_tiempo_consulta_max_ms, dt_ms)

	var ok := bool(res.get("ok", false))
	var motivo := str(res.get("motivo", ""))
	if ok:
		_consultas_exitosas += 1
	else:
		_consultas_fallidas += 1
		var clave_m := motivo if not motivo.is_empty() else "desconocido"
		_motivos_fallo[clave_m] = int(_motivos_fallo.get(clave_m, 0)) + 1

	return {
		"ok": ok,
		"puntos": res.get("puntos", PackedVector3Array()),
		"distancia_m": float(res.get("distancia_m", 0.0)),
		"motivo": motivo,
		"revision": _revision,
		"tiempo_ms": snappedf(dt_ms, 0.001),
		"cruces_en_ruta": res.get("cruces_en_ruta", []),
	}


func proyectar_punto(posicion: Vector3) -> Dictionary:
	var r := _grafo.proyectar_punto(posicion)
	return {
		"ok": bool(r.get("ok", false)),
		"posicion": r.get("posicion", posicion),
		"motivo": str(r.get("motivo", "")),
	}


func obtener_accesos(edificio_id: int) -> Array[Dictionary]:
	var salida: Array[Dictionary] = []
	var lista: Array = _grafo.accesos_por_edificio.get(edificio_id, [])
	for acc: Dictionary in lista:
		salida.append({
			"id": str(acc.get("id", "")),
			"edificio_id": int(acc.get("edificio_id", edificio_id)),
			"posicion": acc.get("posicion", Vector3.ZERO),
			"tipo": str(acc.get("tipo", "puerta")),
			"clasificacion": str(acc.get("clasificacion", "acceso_edificio")),
			"habilitado": bool(acc.get("habilitado", false)),
			"motivo": str(acc.get("motivo", "")),
		})
	return salida


func establecer_bloqueo(id: StringName, limites: AABB, activo: bool) -> void:
	var afectadas := _grafo.establecer_bloqueo(id, limites, activo)
	if afectadas > 0 or activo or _grafo.bloqueos_dinamicos.has(id):
		_revision += 1
		bloqueo_modificado.emit(id, activo, _revision)


func obtener_metricas() -> Dictionary:
	var prom_ms := _tiempo_consultas_acum_ms / float(maxi(1, _consultas_totales))
	var aristas_bloqueadas := 0
	for lista: Array in _grafo.adyacencia:
		for ar: Dictionary in lista:
			if not bool(ar.habilitada):
				aristas_bloqueadas += 1
	var total_accesos := 0
	var accesos_habilitados := 0
	for lista_a: Array in _grafo.accesos_por_edificio.values():
		for acc: Dictionary in lista_a:
			total_accesos += 1
			if bool(acc.get("habilitado", false)):
				accesos_habilitados += 1
	return {
		"revision": _revision,
		"nodos": _grafo.nodos.size(),
		"aristas": _grafo.total_aristas,
		"aristas_bloqueadas": aristas_bloqueadas,
		"cruces": _grafo.cruces_por_id.size(),
		"edificios_registrados": _grafo.accesos_por_edificio.size(),
		"accesos_totales": total_accesos,
		"accesos_habilitados": accesos_habilitados,
		"paraderos": _grafo.paraderos.size(),
		"bloqueos_activos": _grafo.bloqueos_dinamicos.size(),
		"reconstrucciones": _total_reconstrucciones,
		"actualizaciones_regionales": _total_actualizaciones_regionales,
		"tiempo_reconstruccion_ms": snappedf(_tiempo_reconstruccion_ms, 0.01),
		"tiempo_ultima_region_ms": snappedf(_tiempo_ultima_region_ms, 0.01),
		"consultas_totales": _consultas_totales,
		"consultas_exitosas": _consultas_exitosas,
		"consultas_fallidas": _consultas_fallidas,
		"tiempo_consulta_prom_ms": snappedf(prom_ms, 0.001),
		"tiempo_consulta_max_ms": snappedf(_tiempo_consulta_max_ms, 0.001),
		"motivos_fallo": _motivos_fallo.duplicate(),
		"memoria_estatica_bytes": OS.get_static_memory_usage(),
	}


# ---------------------------------------------------------------------------
# Extensiones de diagnóstico, portones, semáforos y paraderos (sin romper contrato).
# ---------------------------------------------------------------------------

func establecer_estado_porton(porton_id: StringName, abierta: bool) -> void:
	var afectadas := _grafo.establecer_estado_porton(porton_id, abierta)
	if afectadas > 0:
		_revision += 1
		bloqueo_modificado.emit(porton_id, not abierta, _revision)


func actualizar_vehiculos_activos(vehiculos: Array) -> void:
	_vehiculos_activos = vehiculos


func actualizar_fase_cruce(cruce_id: String, fase_verde_peatonal: bool, luz_vehicular: String = "") -> void:
	if _grafo.cruces_por_id.has(cruce_id):
		var c: Dictionary = _grafo.cruces_por_id[cruce_id]
		c["fase_verde_peatonal"] = fase_verde_peatonal
		if not luz_vehicular.is_empty():
			c["luz_vehicular"] = luz_vehicular


func evaluar_cruce(cruce_id: String, rapidez_peaton: float = 1.35) -> Dictionary:
	if not _grafo.cruces_por_id.has(cruce_id):
		return {"seguro": true, "motivo": "", "semaforo_ok": true, "zona_libre": true, "vehiculos_en_zona": 0}
	return SeguridadVial.evaluar_inicio_cruce(_grafo.cruces_por_id[cruce_id], _vehiculos_activos, rapidez_peaton)


func obtener_paraderos() -> Array[Dictionary]:
	return _grafo.paraderos.duplicate(true)


func obtener_posiciones_paradero(paradero_id: String = "") -> Array[Vector3]:
	var out: Array[Vector3] = []
	for pa: Dictionary in _grafo.paraderos:
		if paradero_id.is_empty() or str(pa.get("id", "")) == paradero_id:
			for sp: Vector3 in pa.get("posiciones_espera", []):
				out.append(sp)
	return out


func obtener_grafo() -> Grafo:
	return _grafo


func reiniciar_metricas_consultas() -> void:
	_consultas_totales = 0
	_consultas_exitosas = 0
	_consultas_fallidas = 0
	_tiempo_consultas_acum_ms = 0.0
	_tiempo_consulta_max_ms = 0.0
	_motivos_fallo.clear()


func _sincronizar_estados_en_region(limites: AABB, datos_mundo: Dictionary) -> void:
	for paso: Dictionary in datos_mundo.get("pasos_peatonales", []):
		var cid := str(paso.get("id", ""))
		var centro: Vector3 = paso.get("centro", Vector3.ZERO)
		if _grafo.cruces_por_id.has(cid) and limites.has_point(centro):
			_grafo.cruces_por_id[cid]["fase_verde_peatonal"] = bool(paso.get("fase_verde_peatonal", true))
			_grafo.cruces_por_id[cid]["luz_vehicular"] = str(paso.get("luz_vehicular", ""))
	for porton: Dictionary in datos_mundo.get("portones", []):
		var pid := StringName(porton.get("id", &""))
		var p_centro: Vector3 = porton.get("centro", Vector3.ZERO)
		if _grafo.portones_por_id.has(pid) and limites.has_point(p_centro):
			_grafo.establecer_estado_porton(pid, bool(porton.get("abierta", false)))
