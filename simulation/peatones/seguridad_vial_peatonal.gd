extends RefCounted
class_name SeguridadVialPeatonal
## Evaluación de condiciones seguras para cruces peatonales.
## - Verifica semáforos disponibles (fase verde peatonal / rojo vehicular).
## - Reconoce pasos de cebra vs cruces sin demarcar.
## - Comprueba ocupación física y tiempo a colisión (TTC) de vehículos en la zona de cruce.
## - Permite cancelar un cruce no iniciado y completar un cruce ya iniciado de forma segura.

const MARGEN_LATERAL_CRUCE := 1.8
const MARGEN_TTC_SEGURO_S := 1.6
const VELOCIDAD_PEATON_REF := 1.35


## Evalúa si un peatón puede INICIAR un cruce dado el descriptor del paso y los vehículos activos.
## Devuelve:
## {
##   "seguro": bool,
##   "motivo": String,
##   "semaforo_ok": bool,
##   "zona_libre": bool,
##   "vehiculos_en_zona": int,
##   "tiempo_cruce_est_s": float
## }
static func evaluar_inicio_cruce(
	cruce: Dictionary,
	vehiculos_activos: Array,
	rapidez_peaton: float = VELOCIDAD_PEATON_REF
) -> Dictionary:
	var pa: Vector3 = cruce.get("punto_a", Vector3.ZERO)
	var pb: Vector3 = cruce.get("punto_b", Vector3.ZERO)
	var distancia := pa.distance_to(pb)
	var vel_p := maxf(0.5, rapidez_peaton)
	var tiempo_cruce := distancia / vel_p

	var tiene_semaforo := bool(cruce.get("tiene_semaforo", false))
	var fase_verde := bool(cruce.get("fase_verde_peatonal", true))
	if tiene_semaforo and not fase_verde:
		return {
			"seguro": false,
			"motivo": "semaforo_rojo_peatonal",
			"semaforo_ok": false,
			"zona_libre": true,
			"vehiculos_en_zona": 0,
			"tiempo_cruce_est_s": tiempo_cruce,
		}

	var ocupacion := evaluar_ocupacion_zona(cruce, vehiculos_activos, tiempo_cruce)
	var libre := not bool(ocupacion.ocupada)
	return {
		"seguro": libre,
		"motivo": "" if libre else str(ocupacion.motivo),
		"semaforo_ok": true,
		"zona_libre": libre,
		"vehiculos_en_zona": int(ocupacion.cantidad),
		"tiempo_cruce_est_s": tiempo_cruce,
	}


## Comprueba si hay vehículos ocupando físicamente el paso o aproximándose sin margen suficiente.
static func evaluar_ocupacion_zona(
	cruce: Dictionary,
	vehiculos_activos: Array,
	tiempo_cruce_s: float = 4.0
) -> Dictionary:
	var centro_3d: Vector3 = cruce.get("centro", Vector3.ZERO)
	var centro := Vector2(centro_3d.x, centro_3d.z)
	var dir_calz: Vector2 = cruce.get("dir_calzada", Vector2.RIGHT)
	if dir_calz.length_squared() < 0.0001:
		dir_calz = Vector2.RIGHT
	else:
		dir_calz = dir_calz.normalized()
	var normal_cruce := Vector2(-dir_calz.y, dir_calz.x)
	var semi_calz := float(cruce.get("calzada", 6.8)) * 0.5 + 0.6
	var semi_paso := float(cruce.get("ancho_paso", 2.4)) * 0.5 + MARGEN_LATERAL_CRUCE

	var bloqueantes := 0
	var motivo := ""
	for v_v: Variant in vehiculos_activos:
		if not (v_v is Dictionary):
			continue
		var v: Dictionary = v_v
		var vp_3d: Vector3 = v.get("posicion", Vector3.ZERO)
		var vp := Vector2(vp_3d.x, vp_3d.z)
		var rel := vp - centro
		var dist_lat := absf(rel.dot(normal_cruce))
		if dist_lat > semi_calz + float(v.get("ancho", 2.0)) * 0.5:
			continue
		var dist_long := rel.dot(dir_calz)
		var semi_largo := float(v.get("largo", 4.8)) * 0.5
		# 1. Vehículo físicamente dentro de la banda del cruce.
		if absf(dist_long) <= semi_paso + semi_largo:
			bloqueantes += 1
			motivo = "vehiculo_en_cruce"
			continue
		# 2. Vehículo aproximándose a la banda del cruce dentro de la ventana de seguridad.
		var vel_3d: Vector3 = v.get("velocidad", Vector3.ZERO)
		var vel_2d := Vector2(vel_3d.x, vel_3d.z)
		var rapidez := float(v.get("rapidez", vel_2d.length()))
		if rapidez < 0.25:
			continue
		var acercamiento := -rel.normalized().dot(vel_2d.normalized())
		if acercamiento <= 0.45:
			continue
		var dist_borde := maxf(0.0, absf(dist_long) - semi_paso - semi_largo)
		var ttc := dist_borde / maxf(0.1, rapidez)
		if ttc < tiempo_cruce_s + MARGEN_TTC_SEGURO_S:
			bloqueantes += 1
			if motivo.is_empty():
				motivo = "vehiculo_aproximandose"

	return {
		"ocupada": bloqueantes > 0,
		"cantidad": bloqueantes,
		"motivo": motivo,
	}


## Determina si un peatón puede cancelar un cruce solicitado.
## Solo se permite cancelar si todavía NO ha ingresado a la calzada.
static func puede_cancelar_cruce(estado_agente: String) -> bool:
	return estado_agente == "ESPERANDO_CRUCE" or estado_agente == "CAMINANDO"


## Determina si el peatón debe completar el cruce ya iniciado en lugar de detenerse en la calzada.
static func debe_completar_cruce(estado_agente: String) -> bool:
	return estado_agente == "CRUZANDO"
