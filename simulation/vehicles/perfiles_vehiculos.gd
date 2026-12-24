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
	if cat in ["ambulancias", "patrullas", "bomberos", "municipales"]:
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

## Devuelve los perfiles de los 59 vehículos del catálogo.
static func todos_los_perfiles() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for d: Dictionary in Cat.todos():
		lista.append(obtener_perfil(d))
	return lista
