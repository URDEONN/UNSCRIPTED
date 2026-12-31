extends RefCounted
class_name AgentePeatonal
## Agente peatonal de diagnóstico ligero y sustituible (sin dependencia de modelos humanos).
## Implementa:
## - Seguimiento de rutas sobre la red peatonal.
## - Espera segura antes de ingresar a pasos peatonales (semáforo y ocupación vehicular).
## - Cancelación limpia de cruces todavía no iniciados.
## - Finalización obligatoria y segura de cruces ya iniciados.
## - Replanificación automática cuando cambia la revisión de la red.
## - Espera en posición válida de paradero.

const SeguridadVial = preload("res://simulation/peatones/seguridad_vial_peatonal.gd")

const ESTADO_INACTIVO := "INACTIVO"
const ESTADO_CAMINANDO := "CAMINANDO"
const ESTADO_ESPERANDO_CRUCE := "ESPERANDO_CRUCE"
const ESTADO_CRUZANDO := "CRUZANDO"
const ESTADO_ESPERANDO_PARADERO := "ESPERANDO_PARADERO"
const ESTADO_BLOQUEADO := "BLOQUEADO"
const ESTADO_LLEGADO := "LLEGADO"

var id: int = 0
var posicion: Vector3 = Vector3.ZERO
var velocidad: Vector3 = Vector3.ZERO
var rapidez_max: float = 1.35
var estado: String = ESTADO_INACTIVO
var motivo_estado: String = ""

var origen: Vector3 = Vector3.ZERO
var destino: Vector3 = Vector3.ZERO
var ruta: PackedVector3Array = PackedVector3Array()
var cruces_por_tramo: Dictionary = {} # indice_entrada (int) -> cruce_id (String)
var indice_tramo: int = 0
var revision_ruta: int = -1
var opciones_ruta: Dictionary = {}

var cruce_actual_id: String = ""
var tiempo_espera_cruce: float = 0.0
var tiempo_espera_paradero: float = 0.0
var duracion_espera_paradero: float = 0.0
var es_destino_paradero: bool = false
var distancia_recorrida: float = 0.0
var replanificaciones: int = 0


func _init(p_id: int = 0, p_posicion: Vector3 = Vector3.ZERO, p_rapidez: float = 1.35) -> void:
	id = p_id
	posicion = p_posicion
	rapidez_max = maxf(0.5, p_rapidez)


func asignar_destino(
	nav: Node,
	nuevo_destino: Vector3,
	opciones: Dictionary = {},
	espera_en_paradero_s: float = 0.0
) -> bool:
	origen = posicion
	destino = nuevo_destino
	opciones_ruta = opciones.duplicate()
	duracion_espera_paradero = espera_en_paradero_s
	es_destino_paradero = espera_en_paradero_s > 0.0
	tiempo_espera_paradero = 0.0
	return _recalcular(nav)


func cancelar_cruce_pendiente() -> bool:
	if not SeguridadVial.puede_cancelar_cruce(estado):
		return false
	if estado == ESTADO_ESPERANDO_CRUCE:
		estado = ESTADO_INACTIVO
		motivo_estado = "cruce_cancelado_antes_de_iniciar"
		cruce_actual_id = ""
		velocidad = Vector3.ZERO
		ruta = PackedVector3Array()
		cruces_por_tramo.clear()
		return true
	return false


func paso(nav: Node, dt: float) -> void:
	if nav == null or dt <= 0.0:
		return

	if estado == ESTADO_ESPERANDO_PARADERO:
		velocidad = Vector3.ZERO
		tiempo_espera_paradero += dt
		if tiempo_espera_paradero >= duracion_espera_paradero:
			estado = ESTADO_LLEGADO
			motivo_estado = "espera_paradero_completada"
		return

	if estado in [ESTADO_INACTIVO, ESTADO_LLEGADO]:
		velocidad = Vector3.ZERO
		return

	# Si la red cambió y NO estamos a mitad de una calzada, replanificar.
	var rev_actual: int = int(nav.call("obtener_revision"))
	if rev_actual != revision_ruta and not SeguridadVial.debe_completar_cruce(estado):
		replanificaciones += 1
		if not _recalcular(nav):
			return

	if estado == ESTADO_BLOQUEADO or ruta.size() < 2 or indice_tramo >= ruta.size() - 1:
		velocidad = Vector3.ZERO
		return

	# Verificar si el tramo actual inicia un cruce peatonal.
	if cruces_por_tramo.has(indice_tramo) and estado != ESTADO_CRUZANDO:
		var cid := str(cruces_por_tramo[indice_tramo])
		var ev: Dictionary = nav.call("evaluar_cruce", cid, rapidez_max)
		if not bool(ev.get("seguro", true)):
			estado = ESTADO_ESPERANDO_CRUCE
			cruce_actual_id = cid
			motivo_estado = str(ev.get("motivo", "esperando_cruce"))
			tiempo_espera_cruce += dt
			velocidad = Vector3.ZERO
			return
		# Condiciones seguras: iniciar cruce y comprometerse a completarlo.
		estado = ESTADO_CRUZANDO
		cruce_actual_id = cid
		motivo_estado = "cruzando_calzada"

	var objetivo: Vector3 = ruta[indice_tramo + 1]
	var delta := objetivo - posicion
	var dist := delta.length()
	var paso_dist := rapidez_max * dt

	if dist <= paso_dist + 0.02:
		posicion = objetivo
		distancia_recorrida += dist
		indice_tramo += 1
		if estado == ESTADO_CRUZANDO:
			# Cruce completado al llegar a la vereda opuesta.
			cruce_actual_id = ""
			estado = ESTADO_CAMINANDO
			motivo_estado = ""
		if indice_tramo >= ruta.size() - 1:
			velocidad = Vector3.ZERO
			if es_destino_paradero and duracion_espera_paradero > 0.0:
				estado = ESTADO_ESPERANDO_PARADERO
				motivo_estado = "esperando_en_paradero"
				tiempo_espera_paradero = 0.0
			else:
				estado = ESTADO_LLEGADO
				motivo_estado = ""
	else:
		var dir := delta / dist
		posicion += dir * paso_dist
		velocidad = dir * rapidez_max
		distancia_recorrida += paso_dist
		if estado != ESTADO_CRUZANDO:
			estado = ESTADO_CAMINANDO
			motivo_estado = ""


func _recalcular(nav: Node) -> bool:
	var res: Dictionary = nav.call("calcular_ruta", posicion, destino, opciones_ruta)
	revision_ruta = int(res.get("revision", 0))
	cruces_por_tramo.clear()
	if not bool(res.get("ok", false)):
		ruta = PackedVector3Array()
		indice_tramo = 0
		estado = ESTADO_BLOQUEADO
		motivo_estado = str(res.get("motivo", "ruta_fallida"))
		velocidad = Vector3.ZERO
		return false

	ruta = res.get("puntos", PackedVector3Array())
	indice_tramo = 0
	for c_info: Dictionary in res.get("cruces_en_ruta", []):
		cruces_por_tramo[int(c_info.get("indice_entrada", -1))] = str(c_info.get("cruce_id", ""))
	if ruta.size() <= 1:
		if es_destino_paradero and duracion_espera_paradero > 0.0:
			estado = ESTADO_ESPERANDO_PARADERO
			motivo_estado = "esperando_en_paradero"
		else:
			estado = ESTADO_LLEGADO
			motivo_estado = ""
	else:
		estado = ESTADO_CAMINANDO
		motivo_estado = ""
	return true
