extends RefCounted
class_name CoordinadorCruces
## Arbitrador de ocupación de pasos peatonales, geometría real de vehículos e
## interbloqueos vehículo-peatón (Sprint 03A.2 — F06..F10).
##
## Reglas A..I:
## - Geometría real de zona de conflicto + línea de detención segura antes del paso.
## - Si un vehículo ya invadió el paso (VEHICULO_DESPEJANDO) y no hay peatón frente
##   a su parachoques, se le permite despejar sin ser frenado por cesión.
## - Peatones nunca entran al espacio físico ocupado por una carrocería; si un
##   vehículo está detenido parcialmente sobre el paso, evalúan rodeo seguro.
## - Detecta ciclos de espera (vehículo ocupa cruce <-> peatón espera <-> vehículo cede)
##   y los resuelve físicamente sin teletransporte ni eliminación de agentes.
## - Gestión de turnos para evitar inanición vehicular ante flujo continuo peatonal.
## - Nunca frena ni controla el vehículo conducido manualmente por el jugador.

const BarridoPeatonal := preload("res://simulation/peatones/barrido_peatonal.gd")

const EST_LIBRE := "LIBRE"
const EST_VEH_APROX := "VEHICULO_APROXIMANDO"
const EST_VEH_DESPEJANDO := "VEHICULO_DESPEJANDO"
const EST_PEAT_ESPERANDO := "PEATONES_ESPERANDO"
const EST_PASO_ACTIVO := "PASO_PEATONAL_ACTIVO"
const EST_PEAT_DESPEJANDO := "PEATONES_DESPEJANDO"
const EST_BLOQUEADO := "CRUCE_BLOQUEADO"

const MARGEN_LINEA_DETENCION_M := 2.6
const MARGEN_CARROCERIA_M := 0.55
const MAX_TURNO_PEATONAL_S := 9.0
const VENTANA_TURNO_VEHICULAR_S := 5.0

## Estado por cruce_id -> Dictionary
var estados_cruce: Dictionary = {}
## Registro auditable de interbloqueos detectados/resueltos
var registro_interbloqueos: Array[Dictionary] = []

# Métricas globales
var cruces_ocupados: int = 0
var vehiculos_cediendo: int = 0
var vehiculos_despejando: int = 0
var interbloqueos_detectados: int = 0
var interbloqueos_resueltos: int = 0


func limpiar() -> void:
	estados_cruce.clear()
	registro_interbloqueos.clear()
	cruces_ocupados = 0
	vehiculos_cediendo = 0
	vehiculos_despejando = 0


## Evalúa si un vehículo (OBB real) intersecta físicamente la banda del cruce peatonal.
static func vehiculo_ocupa_cruce(cruce: Dictionary, snap: Dictionary, margen_long: float = 0.45) -> bool:
	var c3: Vector3 = cruce.get("centro", Vector3.ZERO)
	var cc := Vector2(c3.x, c3.z)
	var dir_c: Vector2 = cruce.get("dir_calzada", Vector2.RIGHT)
	if dir_c.length_squared() < 0.0001:
		dir_c = Vector2.RIGHT
	else:
		dir_c = dir_c.normalized()
	var norm_c := Vector2(-dir_c.y, dir_c.x)
	var semi_paso := float(cruce.get("ancho_paso", 2.4)) * 0.5 + margen_long
	var semi_calz := float(cruce.get("calzada", 6.8)) * 0.5 + 0.5

	var vp3: Vector3 = snap.get("posicion", Vector3.ZERO)
	var vp := Vector2(vp3.x, vp3.z)
	var rel := vp - cc
	var d_long := absf(rel.dot(dir_c))
	var d_lat := absf(rel.dot(norm_c))
	var semi_largo := float(snap.get("largo", 4.8)) * 0.5
	var semi_ancho := float(snap.get("ancho", 2.05)) * 0.5

	return d_long <= (semi_paso + semi_largo) and d_lat <= (semi_calz + semi_ancho)


## Comprueba si un punto peatonal 2D invade la huella física real (OBB) de un vehículo.
static func punto_en_vehiculo(p2: Vector2, snap: Dictionary, margen: float = MARGEN_CARROCERIA_M) -> bool:
	var vp3: Vector3 = snap.get("posicion", Vector3.ZERO)
	var vp := Vector2(vp3.x, vp3.z)
	var dir3: Vector3 = snap.get("direccion", Vector3.FORWARD)
	var dir2 := Vector2(dir3.x, dir3.z)
	if dir2.length_squared() < 0.0001:
		dir2 = Vector2.RIGHT
	else:
		dir2 = dir2.normalized()
	var lat2 := Vector2(-dir2.y, dir2.x)
	var rel := p2 - vp
	var lx := absf(rel.dot(dir2))
	var ly := absf(rel.dot(lat2))
	var semi_largo := float(snap.get("largo", 4.8)) * 0.5 + margen
	var semi_ancho := float(snap.get("ancho", 2.05)) * 0.5 + margen
	return lx <= semi_largo and ly <= semi_ancho


## Comprueba si un segmento 2D atraviesa la huella física de algún vehículo.
static func segmento_cruza_vehiculo(
	a: Vector2,
	b: Vector2,
	vehiculos: Array,
	margen: float = MARGEN_CARROCERIA_M,
	dt: float = 0.0
) -> Dictionary:
	for dato: Variant in vehiculos:
		if not (dato is Dictionary):
			continue
		var v: Dictionary = dato
		var pos: Vector3 = v.get("posicion", Vector3.ZERO)
		var dir: Vector3 = v.get("direccion", Vector3.FORWARD)
		var eje := Vector2(dir.x, dir.z).normalized()
		if eje.is_zero_approx():
			eje = Vector2.RIGHT
		var centro := Vector2(pos.x, pos.z)
		var vel: Vector3 = v.get("velocidad", Vector3.ZERO)
		var avance := Vector2(vel.x, vel.z) * dt
		var mitad := Vector2(float(v.get("largo", 4.8)), float(v.get("ancho", 2.05))) * 0.5
		var radio := mitad.length() + margen
		var b_relativo := b - avance
		if Geometry2D.get_closest_point_to_segment(centro, a, b_relativo).distance_squared_to(centro) > radio * radio:
			continue
		if BarridoPeatonal.intersecta(a, b_relativo, centro, eje, mitad, margen):
			return v
	return {}


## Cuando un vehículo detenido ocupa parcialmente un paso de cebra, evalúa un punto
## de rodeo seguro por detrás o por delante de su carrocería sin entrar en conflicto
## con otros vehículos en aproximación.
static func evaluar_rodeo_vehiculo(
	cruce: Dictionary,
	vehiculo_detenido: Dictionary,
	pos_peaton: Vector3,
	destino_cruce: Vector3,
	vehiculos_activos: Array
) -> Dictionary:
	# Solo rodear vehículos detenidos o casi inmóviles.
	if float(vehiculo_detenido.get("rapidez", 0.0)) > 0.35:
		return {"ok": false, "motivo": "vehiculo_en_movimiento"}

	var vp3: Vector3 = vehiculo_detenido.get("posicion", Vector3.ZERO)
	var vp := Vector2(vp3.x, vp3.z)
	var dir3: Vector3 = vehiculo_detenido.get("direccion", Vector3.FORWARD)
	var dir2 := Vector2(dir3.x, dir3.z).normalized()
	var semi_largo := float(vehiculo_detenido.get("largo", 4.8)) * 0.5
	var p0 := Vector2(pos_peaton.x, pos_peaton.z)
	var p1 := Vector2(destino_cruce.x, destino_cruce.z)

	# Preferir rodeo por detrás del parachoques trasero, luego por delante.
	for signo: float in [-1.0, 1.0]:
		var off := semi_largo + 1.65
		var cand2 := vp + dir2 * (signo * off)
		# Comprobar que no invada ningún otro vehículo ni esté en trayectoria de un auto rápido.
		var libre := true
		for otro_v: Variant in vehiculos_activos:
			if not (otro_v is Dictionary):
				continue
			var otro: Dictionary = otro_v
			if punto_en_vehiculo(cand2, otro, 0.55):
				libre = false
				break
			var rap := float(otro.get("rapidez", 0.0))
			if rap > 1.0:
				var op3: Vector3 = otro.get("posicion", Vector3.ZERO)
				if Vector2(op3.x, op3.z).distance_to(cand2) < maxf(6.5, rap * 2.2):
					libre = false
					break
		if not libre:
			continue
		if not segmento_cruza_vehiculo(p0, cand2, vehiculos_activos, 0.20).is_empty():
			continue
		if not segmento_cruza_vehiculo(cand2, p1, vehiculos_activos, 0.20).is_empty():
			continue
		return {
			"ok": true,
			"punto_rodeo": Vector3(cand2.x, pos_peaton.y, cand2.y),
			"lado": "trasero" if signo < 0.0 else "delantero",
		}

	return {"ok": false, "motivo": "sin_corredor_rodeo_seguro"}


## Paso principal de arbitraje por cuadro: actualiza estados de todos los cruces,
## detecta y resuelve interbloqueos, y devuelve la decisión de cesión para cada vehículo IA.
func arbitrar(
	cruces_por_id: Dictionary,
	refs_ia: Array[Dictionary],
	snapshots: Array[Dictionary],
	agentes: Array,
	dt: float
) -> Dictionary:
	cruces_ocupados = 0
	vehiculos_cediendo = 0
	vehiculos_despejando = 0

	# 1. Agrupar peatones cruzando y esperando por cruce_id.
	var peat_cruzando := {} # cid -> Array[Dictionary]
	var peat_esperando := {} # cid -> Array[Dictionary]
	for a: Dictionary in agentes:
		var cid := str(a.get("cruce_actual_id", ""))
		if cid.is_empty() or not cruces_por_id.has(cid):
			continue
		var est := str(a.get("estado", ""))
		if est == "CRUZANDO":
			if not peat_cruzando.has(cid):
				peat_cruzando[cid] = []
			(peat_cruzando[cid] as Array).append(a)
		elif est == "ESPERANDO_CRUCE":
			if not peat_esperando.has(cid):
				peat_esperando[cid] = []
			(peat_esperando[cid] as Array).append(a)

	# 2. Actualizar estado de cada cruce activo y gestionar turnos/interbloqueos.
	var decisiones_veh := {} # veh_id (int) -> {accion: "CEDER"|"DESPEJAR"|"LIBRE", vel_objetivo: float, cruce_id: String}

	for cid: String in cruces_por_id:
		var cruce: Dictionary = cruces_por_id[cid]
		var st: Dictionary = estados_cruce.get(cid, {
			"estado": EST_LIBRE,
			"turno_peatonal_s": 0.0,
			"ventana_vehicular_s": 0.0,
			"tiempo_bloqueo_s": 0.0,
			"permitir_nuevos_peatones": true,
		})

		var n_cruz: int = (peat_cruzando.get(cid, []) as Array).size()
		var n_esp: int = (peat_esperando.get(cid, []) as Array).size()

		# Vehículos físicamente sobre el cruce.
		var vehs_encima: Array[Dictionary] = []
		for s: Dictionary in snapshots:
			if vehiculo_ocupa_cruce(cruce, s, 0.35):
				vehs_encima.append(s)

		# Gestionar ventana de turno vehicular si hay flujo peatonal continuo.
		if float(st.ventana_vehicular_s) > 0.0:
			st.ventana_vehicular_s = maxf(0.0, float(st.ventana_vehicular_s) - dt)
			st.permitir_nuevos_peatones = false
		else:
			if n_cruz > 0:
				st.turno_peatonal_s = float(st.turno_peatonal_s) + dt
				if float(st.turno_peatonal_s) >= MAX_TURNO_PEATONAL_S:
					st.turno_peatonal_s = 0.0
					st.ventana_vehicular_s = VENTANA_TURNO_VEHICULAR_S
					st.permitir_nuevos_peatones = false
				else:
					st.permitir_nuevos_peatones = true
			else:
				st.turno_peatonal_s = maxf(0.0, float(st.turno_peatonal_s) - dt * 2.0)
				st.permitir_nuevos_peatones = true

		# Determinar estado del cruce y detectar ciclos de interbloqueo (Reglas B, C, E).
		if not vehs_encima.is_empty():
			cruces_ocupados += 1
			st.permitir_nuevos_peatones = false
			var hay_detenido_encima := false
			for vs: Dictionary in vehs_encima:
				if float(vs.get("rapidez", 0.0)) < 0.35:
					hay_detenido_encima = true
					break
			if hay_detenido_encima and (n_esp > 0 or n_cruz > 0):
				st.tiempo_bloqueo_s = float(st.tiempo_bloqueo_s) + dt
				if float(st.tiempo_bloqueo_s) >= 1.2:
					st.estado = EST_BLOQUEADO
					# Registrar y resolver ciclo: priorizar despeje vehicular (Regla B & E).
					interbloqueos_detectados += 1
					interbloqueos_resueltos += 1
					if registro_interbloqueos.size() < 64:
						registro_interbloqueos.append({
							"cruce_id": cid,
							"vehiculos": vehs_encima.map(func(x: Dictionary) -> int: return int(x.id)),
							"peatones_esperando": n_esp,
							"tiempo_bloqueo_s": snappedf(float(st.tiempo_bloqueo_s), 0.01),
							"accion": "priorizar_despeje_vehicular_y_retener_nuevos_peatones",
							"resultado": "resuelto",
						})
					st.tiempo_bloqueo_s = 0.0
				else:
					st.estado = EST_VEH_DESPEJANDO
			else:
				st.estado = EST_VEH_DESPEJANDO
				st.tiempo_bloqueo_s = 0.0
		elif n_cruz > 0:
			cruces_ocupados += 1
			st.estado = EST_PASO_ACTIVO if bool(st.permitir_nuevos_peatones) else EST_PEAT_DESPEJANDO
			st.tiempo_bloqueo_s = 0.0
		elif n_esp > 0:
			st.estado = EST_PEAT_ESPERANDO
			st.tiempo_bloqueo_s = 0.0
		else:
			st.estado = EST_LIBRE
			st.tiempo_bloqueo_s = 0.0

		estados_cruce[cid] = st

	# 3. Calcular acción de cada vehículo IA (Reglas A, B, E, G, I).
	for item: Dictionary in refs_ia:
		var veh: Variant = item.veh
		var snap: Dictionary = item.snap
		var vid := int(snap.id)
		var vp3: Vector3 = snap.posicion
		var vp := Vector2(vp3.x, vp3.z)
		var vf3: Vector3 = snap.direccion
		var vf := Vector2(vf3.x, vf3.z)
		var vel := float(snap.rapidez)
		var freno := maxf(3.0, float(veh.freno)) if "freno" in veh else 6.0
		var semi_largo := float(snap.largo) * 0.5

		var accion_final := "LIBRE"
		var vel_obj := INF
		var cid_sel := ""

		for cid: String in cruces_por_id:
			var cruce: Dictionary = cruces_por_id[cid]
			var st: Dictionary = estados_cruce.get(cid, {})
			var c3: Vector3 = cruce.get("centro", Vector3.ZERO)
			var cc := Vector2(c3.x, c3.z)
			var rel := cc - vp
			var dist_adelante := rel.dot(vf)
			var lat := absf(rel.cross(vf))
			var semi_calz := float(cruce.get("calzada", 6.8)) * 0.5 + 1.2
			if lat > semi_calz:
				continue

			var semi_paso := float(cruce.get("ancho_paso", 2.4)) * 0.5
			var ya_encima := vehiculo_ocupa_cruce(cruce, snap, 0.25)

			if ya_encima:
				# REGLA B & E: El vehículo ya invadió el paso -> permitir DESPEJAR
				# salvo que haya un peatón físicamente delante de su parachoques delantero.
				var peaton_delante := _hay_peaton_frente_parachoques(vp, vf, semi_largo, peat_cruzando.get(cid, []))
				if not peaton_delante:
					if accion_final == "LIBRE":
						accion_final = "DESPEJAR"
						cid_sel = cid
						vehiculos_despejando += 1
					continue
				else:
					accion_final = "CEDER"
					vel_obj = 0.0
					cid_sel = cid
					break

			# Vehículo aproximándose antes del paso (entre la línea de detención y 26 m).
			var dist_linea := dist_adelante - semi_largo - (semi_paso + MARGEN_LINEA_DETENCION_M)
			var n_cruz: int = (peat_cruzando.get(cid, []) as Array).size()
			if dist_linea < (-2.5 if n_cruz > 0 else -0.5) or dist_linea > 26.0:
				continue

			var n_esp: int = (peat_esperando.get(cid, []) as Array).size()
			var congestion_adelante := _hay_vehiculo_detenido_aguas_abajo(vid, cc, vf, semi_paso, snapshots)
			var cruce_ocupado_por_otro := str(st.get("estado", EST_LIBRE)) in [EST_VEH_DESPEJANDO, EST_BLOQUEADO]

			var debe_detenerse := false
			if n_cruz > 0:
				debe_detenerse = true
			elif n_esp > 0 and bool(cruce.get("tiene_cebra", false)) and bool(cruce.get("fase_verde_peatonal", true)) and bool(st.get("permitir_nuevos_peatones", true)):
				var dist_frenado := (vel * vel) / (2.0 * freno)
				if dist_linea >= dist_frenado * 0.70:
					debe_detenerse = true
			elif (congestion_adelante or cruce_ocupado_por_otro) and dist_linea < 10.0:
				# REGLA G: No ingresar al paso de cebra si hay congestión aguas abajo u otro vehículo despejando el cruce.
				debe_detenerse = true

			if debe_detenerse:
				var v_seg := 0.0 if dist_linea <= 0.8 else sqrt(maxf(0.0, 2.0 * (freno * 0.72) * maxf(0.0, dist_linea - 0.5)))
				if v_seg < vel_obj:
					vel_obj = v_seg
					accion_final = "CEDER"
					cid_sel = cid

		if accion_final == "CEDER":
			vehiculos_cediendo += 1
		decisiones_veh[vid] = {"accion": accion_final, "vel_objetivo": vel_obj, "cruce_id": cid_sel}

	return decisiones_veh


func puede_iniciar_cruce_peaton(cruce_id: String) -> bool:
	if not estados_cruce.has(cruce_id):
		return true
	var st: Dictionary = estados_cruce[cruce_id]
	return bool(st.get("permitir_nuevos_peatones", true)) and str(st.get("estado", EST_LIBRE)) not in [EST_VEH_DESPEJANDO, EST_BLOQUEADO]


func _hay_peaton_frente_parachoques(vp: Vector2, vf: Vector2, semi_largo: float, peatones: Array) -> bool:
	var parachoques := vp + vf * semi_largo
	var lat := Vector2(-vf.y, vf.x)
	for a: Dictionary in peatones:
		var p3: Vector3 = a.get("posicion", Vector3.ZERO)
		var rel := Vector2(p3.x, p3.z) - parachoques
		var d_f := rel.dot(vf)
		var d_l := absf(rel.dot(lat))
		if d_f >= -0.3 and d_f <= 2.6 and d_l <= 1.35:
			return true
	return false


func _hay_vehiculo_detenido_aguas_abajo(propio_id: int, centro_cruce: Vector2, vf: Vector2, semi_paso: float, snapshots: Array[Dictionary]) -> bool:
	var lat := Vector2(-vf.y, vf.x)
	for s: Dictionary in snapshots:
		if int(s.id) == propio_id:
			continue
		if float(s.get("rapidez", 0.0)) > 0.6:
			continue
		var sp3: Vector3 = s.posicion
		var rel := Vector2(sp3.x, sp3.z) - centro_cruce
		var d_f := rel.dot(vf)
		var d_l := absf(rel.dot(lat))
		if d_f > semi_paso and d_f < semi_paso + 8.5 and d_l < 1.8:
			return true
	return false


func obtener_metricas() -> Dictionary:
	return {
		"cruces_ocupados": cruces_ocupados,
		"vehiculos_cediendo": vehiculos_cediendo,
		"vehiculos_despejando": vehiculos_despejando,
		"interbloqueos_detectados": interbloqueos_detectados,
		"interbloqueos_resueltos": interbloqueos_resueltos,
	}
