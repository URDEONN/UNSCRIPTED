extends RefCounted
class_name AdaptadorTraficoPeatonal
## Adaptador externo de lectura vehicular y cesión de paso en cruces reales 02E.4.
## - Lee posición, orientación, velocidad y dimensiones reales desde Transito y Desvio.
## - Reconoce también el vehículo conducido manualmente por el jugador (sin alterar su control).
## - Sincroniza fases semafóricas reales desde ControlTrafico.
## - Solicita frenado progresivo únicamente a vehículos controlados por IA ante peatones
##   esperando o cruzando en pasos peatonales, sin modificar transito.gd ni desvio.gd.

const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")

var _ctrl_trafico := ControlTrafico.new()
var _acum_semaforos: float = 0.0

# Métricas verificables
var vehiculos_leidos: int = 0
var vehiculo_jugador_detectado: bool = false
var cesiones_activas: int = 0
var cesiones_totales: int = 0
var cruces_ocupados: int = 0


## Actualiza las instantáneas vehiculares en NavegacionPeatonal, sincroniza semáforos
## y aplica cesión progresiva a vehículos IA cuando hay peatones cruzando/esperando.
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
		var desvio: Variant = trafico.desvio if "desvio" in trafico else null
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

			var rapidez := float(v.velocidad)
			if es_jugador and "conductor" in trafico and trafico.conductor != null and "velocidad" in trafico.conductor:
				rapidez = absf(float(trafico.conductor.velocidad))

			var tipo_v := int(v.tipo)
			var largo := float(largos[tipo_v]) if (tipo_v >= 0 and tipo_v < largos.size()) else 4.8
			var ancho := 2.05

			var snap := {
				"id": vid,
				"posicion": pos,
				"direccion": fwd,
				"velocidad": fwd * rapidez,
				"rapidez": rapidez,
				"largo": largo,
				"ancho": ancho,
				"es_jugador": es_jugador,
			}
			snapshots.append(snap)
			vehiculos_leidos += 1

			if not es_jugador:
				refs_ia.append({"veh": v, "snap": snap})

	nav.call("actualizar_vehiculos_activos", snapshots)

	# 3. Cesión de paso progresiva para vehículos IA ante peatones en cruces.
	_aplicar_cesion_ia(nav, refs_ia, agentes, dt)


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


func _aplicar_cesion_ia(nav: Node, refs_ia: Array[Dictionary], agentes: Array, dt: float) -> void:
	cesiones_activas = 0
	cruces_ocupados = 0
	if refs_ia.is_empty() or agentes.is_empty():
		return

	var grafo: RefCounted = nav.call("obtener_grafo")
	if grafo == null:
		return

	# Recolectar cruces donde hay peatones cruzando o esperando (en paso de cebra sin semáforo rojo).
	var cruces_con_peatones := {} # cruce_id -> {cruce, prioridad_cruzando: bool}
	for a: Dictionary in agentes:
		var est := str(a.get("estado", ""))
		var cid := str(a.get("cruce_actual_id", ""))
		if cid.is_empty() or not grafo.cruces_por_id.has(cid):
			continue
		if est == "CRUZANDO":
			cruces_con_peatones[cid] = {"cruce": grafo.cruces_por_id[cid], "cruzando": true}
		elif est == "ESPERANDO_CRUCE":
			var c_info: Dictionary = grafo.cruces_por_id[cid]
			# Solo pedir cesión por espera si es cebra y el peatón NO tiene semáforo en rojo.
			if bool(c_info.get("tiene_cebra", false)) and bool(c_info.get("fase_verde_peatonal", true)):
				if not cruces_con_peatones.has(cid):
					cruces_con_peatones[cid] = {"cruce": c_info, "cruzando": false}

	cruces_ocupados = cruces_con_peatones.size()
	if cruces_ocupados == 0:
		return

	for item: Dictionary in refs_ia:
		var veh: Variant = item.veh
		var snap: Dictionary = item.snap
		var vp3: Vector3 = snap.posicion
		var vp := Vector2(vp3.x, vp3.z)
		var vf3: Vector3 = snap.direccion
		var vf := Vector2(vf3.x, vf3.z)
		var vel := float(snap.rapidez)
		var freno := maxf(3.0, float(veh.freno)) if "freno" in veh else 6.0
		var semi_largo := float(snap.largo) * 0.5

		var debe_ceder := false
		var vel_objetivo := INF

		for cid: String in cruces_con_peatones:
			var reg: Dictionary = cruces_con_peatones[cid]
			var c: Dictionary = reg.cruce
			var c3: Vector3 = c.get("centro", Vector3.ZERO)
			var cc := Vector2(c3.x, c3.z)
			var rel := cc - vp
			var dist_adelante := rel.dot(vf)
			# Solo considerar vehículos que se aproximan por delante al cruce (entre 1.5 m y 20 m).
			if dist_adelante < 0.8 or dist_adelante > 22.0:
				continue
			var lat := absf(rel.cross(vf))
			var semi_calz := float(c.get("calzada", 6.8)) * 0.5 + 1.2
			if lat > semi_calz:
				continue

			var dist_linea := maxf(0.0, dist_adelante - semi_largo - 2.2)
			var dist_frenado := (vel * vel) / (2.0 * freno)
			# Si puede frenar de forma segura o ya hay peatón en la calzada, reducir suavemente hasta detenerse.
			if bool(reg.cruzando) or dist_linea >= dist_frenado * 0.75:
				debe_ceder = true
				var v_seg := sqrt(maxf(0.0, 2.0 * (freno * 0.75) * maxf(0.0, dist_linea - 0.6)))
				if dist_linea <= 1.2:
					v_seg = 0.0
				vel_objetivo = minf(vel_objetivo, v_seg)

		if debe_ceder:
			cesiones_activas += 1
			cesiones_totales += 1
			var nueva_v := move_toward(vel, vel_objetivo, freno * maxf(dt, 1.0 / 30.0))
			veh.limite_manual = minf(float(veh.limite_manual), nueva_v)
			if float(veh.velocidad) > nueva_v:
				veh.velocidad = nueva_v


func obtener_metricas() -> Dictionary:
	return {
		"vehiculos_leidos": vehiculos_leidos,
		"vehiculo_jugador_detectado": vehiculo_jugador_detectado,
		"cesiones_activas": cesiones_activas,
		"cesiones_totales": cesiones_totales,
		"cruces_ocupados": cruces_ocupados,
	}
