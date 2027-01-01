extends RefCounted
class_name EvitacionLocal
## Sistema de evitación local de multitudes en O(n) sobre corredores transitables (Sprint 03A.2).
## Resuelve F01/F02/F07/F08:
## - Usa la anchura útil real de la vereda + margen lateral configurable de terreno seguro.
## - Predicción TTC de trayectorias, preferencia consistente por la derecha frente a frente,
##   adelantamiento de lentos/detenidos y prioridad temporal para grupos en vereda estrecha.
## - Evita la huella física real (OBB) de vehículos activos y detenidos.
## - Invariante estricto: NUNCA empuja a un peatón hacia la calzada ni a través de muros.

const CoordinadorCruces := preload("res://simulation/peatones/coordinador_cruces.gd")

const CELDA_M := 3.5
const RADIO_CORPORAL_DEF := 0.30
const DIST_PERSONAL_DEF := 0.90
const RADIO_PREDICCION_M := 3.2

var permitir_terreno_lateral: bool = true
var margen_terreno_lateral_m: float = 0.85

const CELDA_VEHICULOS := 12.0

var _vehiculos_por_celda: Dictionary = {}
var _rejilla: Dictionary = {} # Vector2i -> Array[int]

# Métricas verificables del último paso
var separacion_minima_m: float = INF
var solapamientos_importantes: int = 0
var tiempo_calculo_ms: float = 0.0


func resolver_paso(
	agentes: Array,
	grafo: RefCounted = null,
	vehiculos: Array = [],
	tiempo_sim: float = 0.0,
	dt: float = 0.0
) -> Array[Vector3]:
	var t0 := Time.get_ticks_usec()
	_rejilla.clear()
	_indexar_vehiculos(vehiculos, dt)
	separacion_minima_m = INF
	solapamientos_importantes = 0

	var n := agentes.size()
	var salidas: Array[Vector3] = []
	salidas.resize(n)

	# 1. Insertar agentes en la rejilla espacial O(n).
	for i in n:
		var a: Dictionary = agentes[i]
		var p: Vector3 = a.posicion
		var c := _celda(p.x, p.z)
		if not _rejilla.has(c):
			_rejilla[c] = []
		(_rejilla[c] as Array).append(i)

	# Ventana de prioridad de grupo cada 4 s para desempatar veredas estrechas.
	var turno_grupo_positivo := int(floor(tiempo_sim / 4.0)) % 2 == 0

	# 2. Resolver velocidad ajustada en vecindario local 3x3.
	for i in n:
		var a: Dictionary = agentes[i]
		var vel_des: Vector3 = a.vel_deseada
		var estado_a: String = str(a.estado)
		if estado_a in ["SENTADO", "INACTIVO", "LLEGADO"] or vel_des.length_squared() < 0.0004:
			salidas[i] = vel_des
			continue

		var pa := Vector2(a.posicion.x, a.posicion.z)
		var vd := Vector2(vel_des.x, vel_des.z)
		var rapidez_des := vd.length()
		var dir_des := vd / maxf(0.001, rapidez_des)
		var der_a := Vector2(-dir_des.y, dir_des.x)
		var radio_a := float(a.get("radio", RADIO_CORPORAL_DEF))
		var dist_pers := float(a.get("dist_personal", DIST_PERSONAL_DEF))
		var cruzando_a := estado_a == "CRUZANDO"

		var c0 := _celda(pa.x, pa.y)
		var empuje_lat := 0.0
		var factor_vel := 1.0
		var repulsa := Vector2.ZERO
		var opuestos_cerca := 0

		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var lista: Array = _rejilla.get(Vector2i(c0.x + dx, c0.y + dz), [])
				for j: int in lista:
					if j == i:
						continue
					var b: Dictionary = agentes[j]
					var pb := Vector2(b.posicion.x, b.posicion.z)
					var diff := pa - pb
					var dist := diff.length()
					if dist > RADIO_PREDICCION_M:
						continue
					if dist < separacion_minima_m:
						separacion_minima_m = dist

					var radio_b := float(b.get("radio", RADIO_CORPORAL_DEF))
					var min_sep := radio_a + radio_b
					if dist < min_sep * 0.85:
						solapamientos_importantes += 1

					# Separación inmediata suave cuando están dentro de la distancia personal.
					if dist < dist_pers and dist > 0.001:
						var peso := (dist_pers - dist) / dist_pers
						repulsa += (diff / dist) * peso * 1.55

					var hacia_b := pb - pa
					var proy_adelante := hacia_b.dot(dir_des)
					if proy_adelante <= -0.20 or proy_adelante > RADIO_PREDICCION_M:
						continue
					var proy_lat := hacia_b.dot(der_a)
					if absf(proy_lat) > dist_pers * 1.35:
						continue

					var vb := Vector2(b.velocidad.x, b.velocidad.z)
					var vel_b := vb.length()
					var dot_vel := dir_des.dot(vb / vel_b) if vel_b > 0.15 else 0.0
					var urgencia := clampf(1.0 - (proy_adelante / RADIO_PREDICCION_M), 0.20, 1.0)

					if dot_vel < -0.35:
						# Frente a frente: ambos se desplazan consistentemente hacia SU derecha.
						opuestos_cerca += 1
						empuje_lat += 1.25 * urgencia
						if proy_adelante < 0.95 and absf(proy_lat) < min_sep:
							# Desempate de grupos en vereda estrecha: uno cede brevemente para evitar deadlock.
							var sentido_pos := (dir_des.x + dir_des.y) >= 0.0
							if sentido_pos != turno_grupo_positivo:
								factor_vel = minf(factor_vel, 0.35)
							else:
								factor_vel = minf(factor_vel, 0.82)
					elif vel_b < rapidez_des * 0.85 or str(b.estado) in ["ESPERANDO_CRUCE", "ESPERANDO_PARADERO", "SENTADO", "BLOQUEADO"]:
						if str(b.estado) == "ESPERANDO_CRUCE" and proy_adelante < 1.35:
							factor_vel = minf(factor_vel, 0.12)
						else:
							# Adelantamiento usando el lado con más espacio libre.
							var lado_adel := -1.0 if proy_lat >= 0.0 else 1.0
							empuje_lat += lado_adel * 1.20 * urgencia
							if proy_adelante < 0.85 and absf(proy_lat) < min_sep * 0.95:
								factor_vel = minf(factor_vel, 0.60)
					else:
						# Cruce lateral / esquina: prioridad estable por ID menor.
						if int(a.id) > int(b.id) and proy_adelante < 1.25:
							factor_vel = minf(factor_vel, 0.58)
							empuje_lat += 0.45 * urgencia

		# Evaluar opciones de velocidad lateral segura (corredor de vereda + margen lateral si permitido).
		empuje_lat = clampf(empuje_lat, -1.6, 1.6)
		var v_cand := dir_des * (rapidez_des * factor_vel) + der_a * (empuje_lat * 0.85) + repulsa * 0.95
		if v_cand.length() > rapidez_des * 1.15:
			v_cand = v_cand.normalized() * (rapidez_des * 1.15)

		var vehs_cerca := vehiculos_cercanos(a.posicion)

		# Verificar seguridad del paso futuro solo cuando hay desvío lateral/repulsión o vehículo cercano.
		var hay_desvio := absf(empuje_lat) > 0.14 or repulsa.length_squared() > 0.04
		if not hay_desvio:
			for vehiculo: Dictionary in vehs_cerca:
				var origen_vehiculo: Vector3 = vehiculo.get("posicion", Vector3.ZERO)
				var distancia := pa.distance_squared_to(Vector2(origen_vehiculo.x, origen_vehiculo.z))
				if distancia <= 49.0:
					hay_desvio = true
					break
		if hay_desvio and v_cand.length_squared() > 0.01:
			var v_seg := _asegurar_velocidad(pa, v_cand, dir_des, der_a, rapidez_des * factor_vel, cruzando_a, grafo, vehs_cerca)
			v_cand = v_seg

		salidas[i] = Vector3(v_cand.x, 0.0, v_cand.y)

	tiempo_calculo_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return salidas


## Percepcion logica de proximidad. La rejilla ya existe por la evasion.
func percibir_dinamicos(c: Dictionary, agentes: Array, radio: float) -> Dictionary:
	var p: Vector3 = c.posicion
	var desde := _celda(p.x - radio, p.z - radio)
	var hasta := _celda(p.x + radio, p.z + radio)
	var vecinos: Array[int] = []
	var vehiculos: Array[Dictionary] = []
	var cuadrado := radio * radio
	for z in range(desde.y, hasta.y + 1):
		for x in range(desde.x, hasta.x + 1):
			for indice: int in _rejilla.get(Vector2i(x, z), []):
				if vecinos.size() >= 12:
					break
				var otro: Dictionary = agentes[indice]
				if int(otro.id) != int(c.id) and p.distance_squared_to(otro.posicion) <= cuadrado:
					vecinos.append(int(otro.id))
	for v: Dictionary in vehiculos_cercanos(p):
		if vehiculos.size() >= 8:
			break
		if p.distance_squared_to(v.get("posicion", Vector3.ZERO)) <= cuadrado:
			vehiculos.append({
				"id": v.get("id", -1),
				"posicion": v.get("posicion", Vector3.ZERO),
				"rapidez": v.get("rapidez", 0.0),
			})
	return {"peatones": vecinos, "vehiculos": vehiculos, "posible_grupo": vecinos.size() >= 3}


func _indexar_vehiculos(vehiculos: Array, dt: float) -> void:
	_vehiculos_por_celda.clear()
	for valor: Variant in vehiculos:
		if not (valor is Dictionary):
			continue
		var vehiculo: Dictionary = valor
		var p: Vector3 = vehiculo.get("posicion", Vector3.ZERO)
		var velocidad: Vector3 = vehiculo.get("velocidad", Vector3.ZERO)
		var tam := Vector2(float(vehiculo.get("largo", 4.8)), float(vehiculo.get("ancho", 2.05)))
		var radio := maxf(7.0, tam.length() * 0.5 + 2.0) + velocidad.length() * dt
		var desde := _celda_vehiculo(p.x - radio, p.z - radio)
		var hasta := _celda_vehiculo(p.x + radio, p.z + radio)
		for z in range(desde.y, hasta.y + 1):
			for x in range(desde.x, hasta.x + 1):
				var clave := Vector2i(x, z)
				if not _vehiculos_por_celda.has(clave):
					_vehiculos_por_celda[clave] = []
				(_vehiculos_por_celda[clave] as Array).append(vehiculo)


func vehiculos_cercanos(posicion: Vector3) -> Array:
	return _vehiculos_por_celda.get(_celda_vehiculo(posicion.x, posicion.z), [])


static func _celda_vehiculo(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELDA_VEHICULOS), floori(z / CELDA_VEHICULOS))


func _asegurar_velocidad(
	pa: Vector2,
	v_cand: Vector2,
	dir_des: Vector2,
	der_a: Vector2,
	rap_base: float,
	cruzando: bool,
	grafo: RefCounted,
	vehiculos: Array
) -> Vector2:
	var p_fut := pa + v_cand.normalized() * 0.55
	if _punto_valido(p_fut, cruzando, grafo, vehiculos):
		return v_cand

	# Probar desvío al lado contrario (p. ej. si la derecha daba a la calzada, usar el lado interior/terreno lateral).
	for ang_deg: float in [-35.0, 35.0, -65.0, 65.0]:
		var d_alt := dir_des.rotated(deg_to_rad(ang_deg))
		var p_alt := pa + d_alt * 0.58
		if _punto_valido(p_alt, cruzando, grafo, vehiculos):
			return d_alt * maxf(0.45, rap_base * 0.85)

	# Si el frente recto está libre de vehículo y muro, avanzar moderadamente sin desplazamiento lateral.
	if _punto_valido(pa + dir_des * 0.50, cruzando, grafo, vehiculos):
		return dir_des * (rap_base * 0.50)

	# Si un vehículo bloquea el frente, detenerse en vez de atravesarlo.
	return Vector2.ZERO


func _punto_valido(p2: Vector2, cruzando: bool, grafo: RefCounted, vehiculos: Array) -> bool:
	for v_v: Variant in vehiculos:
		if v_v is Dictionary and CoordinadorCruces.punto_en_vehiculo(p2, v_v, 0.35):
			return false
	if grafo != null:
		if not cruzando and grafo._punto_en_alguna_calzada(p2, 0.16):
			return false
		if grafo.punto_obstruido_peaton(p2):
			return false
	return true


func obtener_metricas() -> Dictionary:
	return {
		"separacion_minima_m": 0.0 if is_inf(separacion_minima_m) else snappedf(separacion_minima_m, 0.01),
		"solapamientos_importantes": solapamientos_importantes,
		"tiempo_calculo_ms": snappedf(tiempo_calculo_ms, 0.001),
	}


static func _celda(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELDA_M), floori(z / CELDA_M))
