extends RefCounted
## Perfiles de compatibilidad física y operacional para los 59 vehículos del catálogo.
## Módulo independiente para ser integrado por Codex con red.gd / transito.gd.

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")

const VIAS_TODAS: Array[String] = ["residencial", "urbana", "arterial", "autopista", "rural"]

static func _resolver_def(id_o_def: Variant) -> Dictionary:
	if id_o_def is Dictionary:
		return id_o_def
	return Cat.obtener(int(id_o_def))

## Calcula el perfil completo de compatibilidad de un vehículo.
static func obtener_perfil(id_o_def: Variant) -> Dictionary:
	var def: Dictionary = _resolver_def(id_o_def)
	var cat: String = Dist.categoria_de(def)
	var largo: float = float(def.get("largo", 4.5))
	var batalla: float = float(def.get("batalla", 2.6))
	var w: float = float(def.get("w", 0.9))
	var techo: float = float(def.get("techo", 1.5))
	var pesado: bool = bool(def.get("pesado", false))
	var forma: String = str(def.get("forma", ""))

	var margen_ancho: float = 0.90 if pesado else 0.70
	var anchura_minima: float = snappedf(w * 2.0 + margen_ancho, 0.05)
	var radio_giro: float = snappedf(maxf(4.2, batalla * 2.05 + (0.80 if pesado else 0.0)), 0.05)
	var extralargo: bool = largo >= 10.5 or forma in ["articulado", "dos_pisos", "portavehiculos", "contenedor"]
	var capacidad_retorno: bool = not extralargo

	var vias_permitidas: Array[String] = []
	var id_num: int = int(def.get("id", -1))
	if id_num == 51:
		# Barredora urbana: solo vías urbanas / residenciales / arteriales.
		vias_permitidas = ["residencial", "urbana", "arterial"]
	elif id_num in [42, 43]:
		# Buses urbanos eléctricos / articulados: no corresponden a carretera rural estrecha.
		vias_permitidas = ["urbana", "arterial", "autopista"]
	elif cat in ["ambulancias", "patrullas", "bomberos", "municipales"]:
		vias_permitidas = VIAS_TODAS.duplicate()
	elif extralargo:
		vias_permitidas = ["arterial", "autopista", "rural"]
	elif pesado or cat in ["camiones", "buses"]:
		vias_permitidas = ["urbana", "arterial", "autopista", "rural"]
	else:
		vias_permitidas = VIAS_TODAS.duplicate()

	var restricciones: Dictionary = {
		"categoria": cat,
		"solo_rutas_bus": cat == "buses",
		"prioridad_emergencia": cat in ["ambulancias", "patrullas", "bomberos"],
		"acceso_restringido_residencial": not vias_permitidas.has("residencial"),
		"requiere_altura_libre": snappedf(techo + 0.40, 0.05),
		"velocidad_factor": float(def.get("max_vel_factor", 1.0)),
	}

	return {
		"id": int(def.get("id", 0)),
		"nombre": str(def.get("nombre", "")),
		"categoria": cat,
		"vias_permitidas": vias_permitidas,
		"anchura_minima": anchura_minima,
		"radio_giro": radio_giro,
		"largo": largo,
		"batalla": batalla,
		"capacidad_retorno": capacidad_retorno,
		"restricciones": restricciones,
	}

## Verifica si un vehículo es compatible con una vía dada su tipología y geometría.
static func es_compatible_con_via(
	id_o_def: Variant,
	tipo_via: String,
	ancho_via: float = 99.0,
	radio_curva: float = 99.0,
	altura_libre: float = 99.0
) -> bool:
	var perfil: Dictionary = obtener_perfil(id_o_def)
	var vias: Array = perfil.vias_permitidas
	if not vias.has(tipo_via):
		return false
	if ancho_via < float(perfil.anchura_minima):
		return false
	if radio_curva < float(perfil.radio_giro):
		return false
	var req_altura: float = float(perfil.restricciones.get("requiere_altura_libre", 0.0))
	if altura_libre < req_altura:
		return false
	return true

## Indica si el vehículo puede realizar maniobra de retorno en una calzada de ancho dado.
static func puede_retornar(id_o_def: Variant, ancho_calzada: float = 99.0) -> bool:
	var perfil: Dictionary = obtener_perfil(id_o_def)
	if not bool(perfil.capacidad_retorno):
		return false
	return ancho_calzada >= float(perfil.radio_giro) * 1.4

## Lista los IDs de catálogo compatibles geométrica y operacionalmente con una vía.
static func ids_compatibles_con_via(
	tipo_via: String,
	ancho_via: float = 99.0,
	radio_curva: float = 99.0,
	altura_libre: float = 99.0
) -> Array[int]:
	var ids: Array[int] = []
	for d: Dictionary in Cat.todos():
		if es_compatible_con_via(d, tipo_via, ancho_via, radio_curva, altura_libre):
			ids.append(int(d.id))
	return ids

## Indica si el vehículo es extralargo (restringido en calles residenciales y retornos).
static func es_extralargo(id_o_def: Variant) -> bool:
	return not bool(obtener_perfil(id_o_def).capacidad_retorno)

## Indica si el vehículo corresponde a transporte de buses.
static func requiere_ruta_bus(id_o_def: Variant) -> bool:
	return bool(obtener_perfil(id_o_def).restricciones.get("solo_rutas_bus", false))

## Indica si el vehículo tiene prioridad de emergencia.
static func es_emergencia(id_o_def: Variant) -> bool:
	return bool(obtener_perfil(id_o_def).restricciones.get("prioridad_emergencia", false))

## Propiedades físicas base del modelo para restauración y simulación.
static func propiedades_fisicas(id_o_def: Variant) -> Dictionary:
	var def: Dictionary = _resolver_def(id_o_def)
	return {
		"freno_base": float(def.get("freno_base", 3.4 if bool(def.get("pesado", false)) else 4.4)),
		"acel_base": float(def.get("acel_base", 1.18 if bool(def.get("pesado", false)) else 2.1)),
		"max_vel_factor": float(def.get("max_vel_factor", 0.79 if bool(def.get("pesado", false)) else 1.0)),
		"pesado": bool(def.get("pesado", false)),
		"largo": float(def.get("largo", 4.5)),
		"batalla": float(def.get("batalla", 2.6)),
		"ancho": snappedf(float(def.get("w", 0.9)) * 2.0, 0.01),
	}

## Selecciona un modelo determinista compatible geométrica y operacionalmente con la vía.
static func elegir_modelo_compatible(
	rng: RandomNumberGenerator,
	tipo_via: String,
	ancho_via: float = 99.0,
	radio_curva: float = 99.0,
	altura_libre: float = 99.0,
	frecuencias: Dictionary = {}
) -> int:
	var compatibles: Array[int] = ids_compatibles_con_via(tipo_via, ancho_via, radio_curva, altura_libre)
	if compatibles.is_empty():
		return 0
	return Dist.elegir_modelo(rng, frecuencias, compatibles)

## Devuelve los perfiles de los 59 vehículos del catálogo.
static func todos_los_perfiles() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for d: Dictionary in Cat.todos():
		lista.append(obtener_perfil(d))
	return lista
