extends RefCounted
class_name EvitacionLocal
## Sistema de evitación local de multitudes en O(n) mediante rejilla espacial.
## Resuelve: encuentros frente a frente (preferencia consistente por la derecha),
## adelantamientos, esquinas, grupos, colas en cruces/paraderos y peatones detenidos.
## Invariante: NUNCA empuja a un peatón hacia la calzada ni a través de muros.

const CELDA_M := 3.5
const RADIO_CORPORAL_DEF := 0.30
const DIST_PERSONAL_DEF := 0.92
const RADIO_PREDICCION_M := 2.6

var _rejilla: Dictionary = {} # Vector2i -> Array[int] (índices en lista de agentes)

# Métricas verificables del último paso
var separacion_minima_m: float = INF
var solapamientos_importantes: int = 0
var tiempo_calculo_ms: float = 0.0


## Reconstruye la rejilla espacial y calcula el vector de velocidad ajustada para cada agente.
## `agentes`: Array de Dictionary/Object con campos `id`, `posicion` (Vector3),
## `velocidad` (Vector3), `vel_deseada` (Vector3), `rapidez_max` (float), `estado` (String).
## Devuelve Array[Vector3] con la velocidad objetivo ajustada por agente.
func resolver_paso(agentes: Array, grafo: RefCounted = null) -> Array[Vector3]:
	var t0 := Time.get_ticks_usec()
	_rejilla.clear()
	separacion_minima_m = INF
	solapamientos_importantes = 0

	var n := agentes.size()
	var salidas: Array[Vector3] = []
	salidas.resize(n)

	# 1. Insertar todos los agentes activos en la rejilla espacial O(n).
	for i in n:
		var a: Dictionary = agentes[i]
		var p: Vector3 = a.posicion
		var c := _celda(p.x, p.z)
		if not _rejilla.has(c):
			_rejilla[c] = []
		(_rejilla[c] as Array).append(i)

	# 2. Calcular corrección local consultando solo vecindario 3x3.
	for i in n:
		var a: Dictionary = agentes[i]
		var vel_des: Vector3 = a.vel_deseada
		var estado_a: String = str(a.estado)
		if estado_a in ["SENTADO", "INACTIVO", "LLEGADO"] or vel_des.length_squared() < 0.0004:
			salidas[i] = vel_des
			continue

		var pa := Vector2(a.posicion.x, a.posicion.z)
		var va := Vector2(a.velocidad.x, a.velocidad.z)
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

					# Separación inmediata si están dentro de distancia personal.
					if dist < dist_pers and dist > 0.001:
						var peso := (dist_pers - dist) / dist_pers
						repulsa += (diff / dist) * peso * 1.4

					# Predicción de encuentro frontal o adelantamiento.
					var hacia_b := pb - pa
					var proy_adelante := hacia_b.dot(dir_des)
					if proy_adelante <= -0.15 or proy_adelante > RADIO_PREDICCION_M:
						continue
					var proy_lat := hacia_b.dot(der_a)
					if absf(proy_lat) > dist_pers * 1.15:
						continue

					var vb := Vector2(b.velocidad.x, b.velocidad.z)
					var dot_vel := dir_des.dot(vb.normalized()) if vb.length_squared() > 0.04 else 0.0
					var urgencia := clampf(1.0 - (proy_adelante / RADIO_PREDICCION_M), 0.15, 1.0)

					if dot_vel < -0.35:
						# Frente a frente: ambos ceden consistentemente hacia SU derecha (sin oscilar).
						empuje_lat += 0.95 * urgencia
						if proy_adelante < 1.1:
							factor_vel = minf(factor_vel, 0.72)
					elif vb.length() < rapidez_des * 0.85 or str(b.estado) in ["ESPERANDO_CRUCE", "ESPERANDO_PARADERO", "DETENIDO"]:
						# Adelantamiento de peatón lento o detenido.
						if str(b.estado) == "ESPERANDO_CRUCE" and proy_adelante < 1.4:
							# Respetar fila frente a paso de cebra.
							factor_vel = minf(factor_vel, 0.15)
						else:
							var lado_adel := -1.0 if proy_lat >= 0.0 else 1.0
							empuje_lat += lado_adel * 0.85 * urgencia
							if proy_adelante < 0.95 and absf(proy_lat) < min_sep:
								factor_vel = minf(factor_vel, 0.55)
					else:
						# Cruce lateral / esquina: prioridad estable por ID menor.
						if int(a.id) > int(b.id) and proy_adelante < 1.35:
							factor_vel = minf(factor_vel, 0.55)

		empuje_lat = clampf(empuje_lat, -1.25, 1.25)
		var v_cand := dir_des * (rapidez_des * factor_vel) + der_a * (empuje_lat * 0.65) + repulsa * 0.85
		if v_cand.length() > rapidez_des * 1.12:
			v_cand = v_cand.normalized() * (rapidez_des * 1.12)

		# Invariante crítico: la evitación local NUNCA puede empujar al peatón a la calzada ni a un muro.
		if grafo != null and not cruzando_a and v_cand.length_squared() > 0.01:
			var p_fut := pa + v_cand.normalized() * 0.55
			if grafo._punto_en_alguna_calzada(p_fut, 0.20) or grafo._punto_obstruido(p_fut, -1):
				# Anular desplazamiento lateral peligroso y reducir velocidad (ceder espacio).
				v_cand = dir_des * (rapidez_des * minf(factor_vel, 0.45))

		salidas[i] = Vector3(v_cand.x, 0.0, v_cand.y)

	tiempo_calculo_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return salidas


func obtener_metricas() -> Dictionary:
	return {
		"separacion_minima_m": 0.0 if is_inf(separacion_minima_m) else snappedf(separacion_minima_m, 0.01),
		"solapamientos_importantes": solapamientos_importantes,
		"tiempo_calculo_ms": snappedf(tiempo_calculo_ms, 0.001),
	}


static func _celda(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELDA_M), floori(z / CELDA_M))
