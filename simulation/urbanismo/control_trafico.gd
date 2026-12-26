extends RefCounted
## Control lógico funcional de tráfico (30 Hz, determinista, sin nodos ni render):
## - Semáforos por fases compatibles (verde -> amarillo -> todo_rojo).
## - Detención completa ante PARE (1.2 s) y prioridad ante CEDA EL PASO.
## - Límites de velocidad por tramo (vel_max, zona_escolar 30 km/h).
## - Reducción de velocidad ante resaltos (lomos de toro, 15 km/h).
## - Prohibición de viraje (izquierda/derecha) consultada por red.gd.

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const TIEMPO_VERDE := 14.0
const TIEMPO_AMARILLO := 3.0
const TIEMPO_TODO_ROJO := 1.5
const ESPERA_PARE := 1.2
const VEL_ESCOLAR := 30.0 / 3.6
const VEL_RESALTO := 15.0 / 3.6

## Estado de detención PARE por vehículo: veh_id -> {nodo, acumulado}
var paradas_pare: Dictionary = {}
## Contadores verificables de cumplimiento normativo
var detenciones_pare := 0
var detenciones_rojo := 0
var pasos_verde := 0
var frenadas_resalto := 0
var limites_aplicados := 0

var _fases_cache: Dictionary = {}
var _revision_fases := -1

func _construir_fases(ciudad: Ciudad, nodo: Vector2i) -> Array:
	var red := ciudad.red
	if not red or not red.cruces.has(nodo):
		return []
	var cr: Dictionary = red.cruces[nodo]
	var entradas: Array = cr.entradas
	if entradas.is_empty():
		return []
	# La luz corresponde al brazo. La compatibilidad de cada par de
	# movimientos se comprueba después sobre los conectores concretos.
	var fases := []
	var ejes: Array[Vector2] = []
	for cid: String in entradas:
		var c: Dictionary = red.carriles[cid]
		var dir: Vector2 = (c.eje.sample_baked(c.largo)-c.eje.sample_baked(c.largo-1.)).normalized()
		var grupo := -1
		for i in ejes.size():
			if absf(dir.dot(ejes[i]))>.92:
				grupo = i
				break
		if grupo<0:
			grupo = fases.size()
			ejes.append(dir)
			fases.append([])
		fases[grupo].append(cid)
	return fases

func _fases_de(ciudad: Ciudad, nodo: Vector2i) -> Array:
	if _revision_fases != ciudad.revision:
		_revision_fases = ciudad.revision
		_fases_cache.clear()
	if not _fases_cache.has(nodo):
		_fases_cache[nodo] = _construir_fases(ciudad, nodo)
	return _fases_cache[nodo]

## Devuelve "verde", "amarillo", "rojo" o "" (si el cruce no tiene semáforo).
func estado_luz(ciudad: Ciudad, nodo: Vector2i, carril_id: String, tiempo_sim: float) -> String:
	if not ciudad or not ciudad.controles_cruce.has(nodo):
		return ""
	var ctrl: Dictionary = ciudad.controles_cruce[nodo]
	if str(ctrl.get("tipo", "")) != "semaforo":
		return ""
	var fases := _fases_de(ciudad, nodo)
	if fases.is_empty():
		return ""
	var n_fases := fases.size()
	var dur_fase := maxf(6.,float(ctrl.get("ciclo",37.))/n_fases)
	var verde := dur_fase-TIEMPO_AMARILLO-TIEMPO_TODO_ROJO
	var ciclo := dur_fase * float(n_fases)
	var t := fposmod(tiempo_sim + float(ctrl.get("fase_offset", 0.0)), ciclo)
	var idx_fase := int(floor(t / dur_fase)) % n_fases
	var en_fase := fposmod(t, dur_fase)
	if carril_id in fases[idx_fase]:
		if en_fase < verde:
			return "verde"
		elif en_fase < verde + TIEMPO_AMARILLO:
			return "amarillo"
		return "rojo"
	return "rojo"

## Devuelve "semaforo" | "pare" | "ceda" | "" para un acceso entrante dado.
func tipo_control(ciudad: Ciudad, nodo: Vector2i, carril_via: int) -> String:
	if not ciudad:
		return ""
	if ciudad.controles_cruce.has(nodo):
		var ctrl: Dictionary = ciudad.controles_cruce[nodo]
		var tc: String = str(ctrl.get("tipo", ""))
		var prio: int = int(ctrl.get("prioritaria_via", -1))
		if tc == "semaforo":
			return "semaforo"
		if prio >= 0 and carril_via == prio:
			return ""
		return tc
	# También verificar señales manuales PARE/CEDA cercanas al nodo.
	var p_n := Vector2(nodo.x, nodo.y)
	for s: Dictionary in ciudad.senales.values():
		var ts: String = str(s.get("tipo", ""))
		if ts in ["pare", "ceda"] and p_n.distance_to(s.p) < 11.0:
			if int(s.get("via", -1)) < 0 or int(s.via) == carril_via:
				return ts
	return ""

## Verifica si un vehículo debe detenerse por semáforo o por señal PARE antes de ingresar al cruce.
## Devuelve Dictionary {detener: bool, motivo: String}.
func evaluar_cruce(ciudad: Ciudad, veh_id: int, nodo: Vector2i, carril_id: String, carril_via: int, dist_linea: float, velocidad: float, dt: float, tiempo_sim: float) -> Dictionary:
	var tc := tipo_control(ciudad, nodo, carril_via)
	if tc == "":
		paradas_pare.erase(veh_id)
		return {detener = false, motivo = ""}
	if tc == "semaforo":
		var luz := estado_luz(ciudad, nodo, carril_id, tiempo_sim)
		if luz == "rojo" or (luz == "amarillo" and dist_linea > 2.2):
			detenciones_rojo += 1
			return {detener = true, motivo = "semáforo"}
		if luz == "verde":
			pasos_verde += 1
		return {detener = false, motivo = ""}
	if tc == "pare":
		# Mantener el margen de la señal histórica, medido al parachoques.
		if dist_linea > 2.2:
			return {detener = true, motivo = "PARE"}
		var st: Dictionary = paradas_pare.get(veh_id, {nodo = nodo, acumulado = 0.0, contado = false})
		if st.nodo != nodo:
			st = {nodo = nodo, acumulado = 0.0, contado = false}
		if float(st.acumulado) >= ESPERA_PARE:
			return {detener = false, motivo = ""}
		if velocidad < 0.25:
			st.acumulado = float(st.acumulado) + dt
			if not bool(st.contado):
				st.contado = true
				detenciones_pare += 1
		paradas_pare[veh_id] = st
		return {detener = true, motivo = "PARE"}
	return {detener = false, motivo = ""}

func limpiar_pare(veh_id: int) -> void:
	paradas_pare.erase(veh_id)

## Devuelve el límite de velocidad efectivo (m/s) en el punto `p` considerando
## señales vel_max, zona_escolar y resaltos (lomos de toro).
func limite_velocidad(ciudad: Ciudad, p: Vector2, via_id: int, vel_base: float) -> float:
	if not ciudad or ciudad.senales.is_empty():
		return vel_base
	var lim := vel_base
	for s: Dictionary in ciudad.senales.values():
		var ts: String = str(s.get("tipo", ""))
		if ts == "resalto":
			if p.distance_to(s.p) < 7.0:
				lim = minf(lim, VEL_RESALTO)
				frenadas_resalto += 1
		elif ts == "zona_escolar":
			if p.distance_to(s.p) < 18.0:
				lim = minf(lim, VEL_ESCOLAR)
				limites_aplicados += 1
		elif ts == "vel_max":
			var sv: int = int(s.get("via", -1))
			if sv == via_id or p.distance_to(s.p) < 24.0:
				var kmh_s: float = clampf(float(s.get("valor", 40)), 15.0, 100.0)
				lim = minf(lim, kmh_s / 3.6)
				limites_aplicados += 1
	return lim

## Verifica si un giro entre dos carriles está prohibido por señalización no_virar_izq/der.
static func giro_prohibido(ciudad: Ciudad, a_dir: Vector2, b_dir: Vector2, nodo: Vector2i) -> bool:
	if not ciudad or ciudad.senales.is_empty():
		return false
	var cruz := a_dir.cross(b_dir)
	if absf(cruz) < 0.35:
		return false
	var es_izq := cruz < 0.0
	var p_n := Vector2(nodo.x, nodo.y)
	for s: Dictionary in ciudad.senales.values():
		var ts: String = str(s.get("tipo", ""))
		if p_n.distance_to(s.p) < 12.0:
			if es_izq and ts == "no_virar_izq":
				return true
			if (not es_izq) and ts == "no_virar_der":
				return true
	return false

func metricas() -> Dictionary:
	return {
		"detenciones_pare": detenciones_pare,
		"detenciones_rojo": detenciones_rojo,
		"pasos_verde": pasos_verde,
		"frenadas_resalto": frenadas_resalto,
		"limites_aplicados": limites_aplicados,
	}
