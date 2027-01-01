extends RefCounted
class_name AdaptadorTraficoPeatonal
## Adaptador externo de lectura vehicular y arbitraje de cruces en 02E.4 (Sprint 03A.2).
## - Lee posición, orientación, velocidad y dimensiones reales desde Transito y Desvio.
## - Reconoce el vehículo conducido manualmente por el jugador sin alterar nunca su control.
## - Sincroniza fases semafóricas reales desde ControlTrafico.
## - Delega el arbitraje de ocupación, línea de detención, despeje e interbloqueos a
##   CoordinadorCruces (Reglas A..I) sin reescribir transito.gd ni desvio.gd.

const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")
const CoordinadorCruces = preload("res://simulation/peatones/coordinador_cruces.gd")

var _ctrl_trafico := ControlTrafico.new()
var coordinador := CoordinadorCruces.new()
var _acum_semaforos: float = 0.0
var _ultimos_snapshots: Array[Dictionary] = []

# Métricas verificables
var vehiculos_leidos: int = 0
var vehiculo_jugador_detectado: bool = false
var cesiones_activas: int = 0
var cesiones_totales: int = 0
var cruces_ocupados: int = 0


func obtener_vehiculos_snapshots() -> Array[Dictionary]:
	return _ultimos_snapshots


## Actualiza instantáneas vehiculares en NavegacionPeatonal, sincroniza semáforos
## y ejecuta arbitraje anti-interbloqueo para vehículos IA ante peatones en cruces.
func actualizar(
	nav: Node,
	ciudad: RefCounted,
	trafico: RefCounted,
	agentes: Array,
	tiempo_sim: float,
	dt: float
) -> void:
	if nav == null:
		return

	# 1. Sincronizar fases semafóricas reales cada 0.25 s.
	_acum_semaforos += dt
	if ciudad != null and _acum_semaforos >= 0.25:
		_acum_semaforos = 0.0
		_sincronizar_semaforos(nav, ciudad, tiempo_sim)

	# 2. Leer poses reales de todos los vehículos activos (IA + jugador).
	var snapshots: Array[Dictionary] = []
	var refs_ia: Array[Dictionary] = []
	vehiculos_leidos = 0
	vehiculo_jugador_detectado = false

	if trafico != null:
		var flota: Array = trafico.flota if "flota" in trafico else []
		var libres: Dictionary = trafico.libres if "libres" in trafico else {}
		var largos: Array = trafico.LARGOS if "LARGOS" in trafico else []

		for v: Variant in flota:
			if v == null or bool(v.en_reserva):
				continue
			var vid := int(v.id)
			var es_jugador := libres.has(vid)
			var pose := Transform3D.IDENTITY
			var tiene_pose := false

			if es_jugador:
				pose = libres[vid]
				tiene_pose = true
				vehiculo_jugador_detectado = true
			elif trafico.has_method("pose"):
				var p_v: Variant = trafico.call("pose", v)
				if p_v is Transform3D:
					pose = p_v
					tiene_pose = true

			if not tiene_pose:
				continue

			var pos := pose.origin
			var fwd := -pose.basis.z
			fwd.y = 0.0
			if fwd.length_squared() > 0.0001:
				fwd = fwd.normalized()
			else:
				fwd = Vector3.FORWARD

			var velocidad := fwd * float(v.velocidad)
			if es_jugador and "conductor" in trafico and trafico.conductor != null and "velocidad" in trafico.conductor:
				var valor: Variant = trafico.conductor.velocidad
				if valor is Vector2:
					velocidad = Vector3(valor.x, 0.0, valor.y)
				elif valor is Vector3:
					velocidad = Vector3(valor.x, 0.0, valor.z)
				elif valor is float or valor is int:
					velocidad = fwd * float(valor)
			var rapidez := velocidad.length()

			var tipo_v := int(v.tipo)
			var largo := float(largos[tipo_v]) if (tipo_v >= 0 and tipo_v < largos.size()) else 4.8
			var ancho := 2.45 if largo >= 8.5 else 2.05

			var snap := {
				"id": vid,
				"posicion": pos,
				"direccion": fwd,
				"velocidad": velocidad,
				"rapidez": rapidez,
				"largo": largo,
				"ancho": ancho,
				"es_jugador": es_jugador,
			}
			snapshots.append(snap)
			vehiculos_leidos += 1

			if not es_jugador:
				refs_ia.append({"veh": v, "snap": snap})

	_ultimos_snapshots = snapshots
	nav.call("actualizar_vehiculos_activos", snapshots)

	# 3. Arbitraje de cruces con geometría real, línea de detención y resolución de interbloqueos.
	_aplicar_arbitraje_ia(nav, refs_ia, snapshots, agentes, dt)


func _sincronizar_semaforos(nav: Node, ciudad: RefCounted, tiempo_sim: float) -> void:
	var grafo: RefCounted = nav.call("obtener_grafo")
	if grafo == null or not ciudad.red:
		return
	for cid: String in grafo.cruces_por_id:
		var c: Dictionary = grafo.cruces_por_id[cid]
		if not bool(c.get("tiene_semaforo", false)):
			continue
		var nodo: Vector2i = c.get("nodo", Vector2i.ZERO)
		var vid := int(c.get("via_id", -1))
		if not ciudad.red.cruces.has(nodo):
			continue
		var cr: Dictionary = ciudad.red.cruces[nodo]
		var luz_via := ""
		for carril_id: String in cr.get("entradas", []):
			if not ciudad.red.carriles.has(carril_id):
				continue
			var carril: Dictionary = ciudad.red.carriles[carril_id]
			if int(carril.get("via", -1)) != vid:
				continue
			var l := _ctrl_trafico.estado_luz(ciudad, nodo, carril_id, tiempo_sim)
			if not l.is_empty():
				if luz_via.is_empty() or (luz_via == "rojo" and l != "rojo"):
					luz_via = l
		if not luz_via.is_empty():
			nav.call("actualizar_fase_cruce", cid, luz_via == "rojo", luz_via)


## Compatibilidad con tests de 03A.1 que invocan `_aplicar_cesion_ia` directamente.
func _aplicar_cesion_ia(nav: Node, refs_ia: Array[Dictionary], agentes: Array, dt: float) -> void:
	var snaps: Array[Dictionary] = []
	for it: Dictionary in refs_ia:
		if it.has("snap"):
			snaps.append(it.snap)
	_aplicar_arbitraje_ia(nav, refs_ia, snaps, agentes, dt)


func _aplicar_arbitraje_ia(
	nav: Node,
	refs_ia: Array[Dictionary],
	snapshots: Array[Dictionary],
	agentes: Array,
	dt: float
) -> void:
	cesiones_activas = 0
	cruces_ocupados = 0
	var grafo: RefCounted = nav.call("obtener_grafo")
	if grafo == null:
		return

	var decisiones := coordinador.arbitrar(grafo.cruces_por_id, refs_ia, snapshots, agentes, dt)
	cruces_ocupados = coordinador.cruces_ocupados

	for item: Dictionary in refs_ia:
		var veh: Variant = item.veh
		var snap: Dictionary = item.snap
		var vid := int(snap.id)
		var dec: Dictionary = decisiones.get(vid, {})
		var accion := str(dec.get("accion", "LIBRE"))

		if accion == "CEDER":
			var vel_act := float(snap.rapidez)
			var vel_obj := float(dec.get("vel_objetivo", 0.0))
			var freno := maxf(3.0, float(veh.freno)) if "freno" in veh else 6.0
			var nueva_v := move_toward(vel_act, vel_obj, freno * maxf(dt, 1.0 / 30.0))
			cesiones_activas += 1
			cesiones_totales += 1
			veh.limite_manual = minf(float(veh.limite_manual), nueva_v)
			if float(veh.velocidad) > nueva_v:
				veh.velocidad = nueva_v
		elif accion == "DESPEJAR":
			# Regla B & E: si el vehículo ya invadió el paso y no tiene peatón delante,
			# garantizar que no quede retenido por un limite_manual previo.
			if "limite_manual" in veh and float(veh.limite_manual) < 4.5:
				veh.limite_manual = INF


func obtener_metricas() -> Dictionary:
	var mc := coordinador.obtener_metricas()
	return {
		"vehiculos_leidos": vehiculos_leidos,
		"vehiculo_jugador_detectado": vehiculo_jugador_detectado,
		"cesiones_activas": cesiones_activas,
		"cesiones_totales": cesiones_totales,
		"cruces_ocupados": cruces_ocupados,
		"vehiculos_cediendo": int(mc.get("vehiculos_cediendo", 0)),
		"vehiculos_despejando": int(mc.get("vehiculos_despejando", 0)),
		"interbloqueos_detectados": int(mc.get("interbloqueos_detectados", 0)),
		"interbloqueos_resueltos": int(mc.get("interbloqueos_resueltos", 0)),
	}
