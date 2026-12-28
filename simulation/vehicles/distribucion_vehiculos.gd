extends RefCounted
## Distribución vehicular configurable por categoría (12 categorías).
## Módulo independiente: no modifica la simulación activa hasta que Codex valide persistencia.

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")

const CATEGORIAS: Array[String] = [
	"particulares",
	"deportivos",
	"comerciales",
	"camiones",
	"buses",
	"taxis",
	"colectivos",
	"escolares",
	"ambulancias",
	"patrullas",
	"bomberos",
	"municipales",
]

const FRECUENCIAS_DEFECTO: Dictionary = {
	"particulares": 0.58,
	"deportivos": 0.015,
	"comerciales": 0.15,
	"camiones": 0.08,
	"buses": 0.045,
	"taxis": 0.04,
	"colectivos": 0.035,
	"escolares": 0.015,
	"ambulancias": 0.01,
	"patrullas": 0.015,
	"bomberos": 0.005,
	"municipales": 0.01,
}

static func _resolver_def(id_o_def: Variant) -> Dictionary:
	if id_o_def is Dictionary:
		return id_o_def
	return Cat.obtener(int(id_o_def))

## Devuelve la categoría de distribución (una de CATEGORIAS) para un vehículo.
static func categoria_de(id_o_def: Variant) -> String:
	var def: Dictionary = _resolver_def(id_o_def)
	var forma: String = str(def.get("forma", ""))
	var servicio: String = str(def.get("servicio", ""))
	var uso: String = str(def.get("uso", ""))
	var familia: String = str(def.get("familia", ""))
	var rareza: String = str(def.get("rareza_cat", ""))
	var pesado: bool = bool(def.get("pesado", false))

	if forma == "taxi" or servicio == "taxi":
		return "taxis"
	if forma == "colectivo" or servicio == "colectivo":
		return "colectivos"
	if forma == "escolar" or servicio == "escolar":
		return "escolares"
	if forma == "ambulancia" or servicio == "ambulancia":
		return "ambulancias"
	if forma == "patrulla" or servicio == "policia":
		return "patrullas"
	if forma == "bomberos" or servicio == "bomberos":
		return "bomberos"
	if uso == "municipal":
		return "municipales"
	if forma in ["bus", "articulado", "dos_pisos"] or servicio.begins_with("bus_"):
		return "buses"
	if pesado or forma in [
		"camion_caja", "camion_plat", "contenedor", "cisterna",
		"tolva", "hormigonera", "refrigerado", "forestal", "grua", "portavehiculos"
	]:
		return "camiones"
	if uso in ["comercial", "utilitario"]:
		return "comerciales"
	if familia == "deportivos" or rareza == "deportivos" or (rareza == "gama_alta" and forma == "coupe"):
		return "deportivos"
	return "particulares"

## Lista los IDs de catálogo pertenecientes a una categoría.
static func modelos_por_categoria(categoria: String) -> Array[int]:
	var ids: Array[int] = []
	for d: Dictionary in Cat.todos():
		if categoria_de(d) == categoria:
			ids.append(int(d.id))
	return ids

## Construye una tabla de frecuencias combinando FRECUENCIAS_DEFECTO con overrides no negativos.
static func crear_configuracion(overrides: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = FRECUENCIAS_DEFECTO.duplicate()
	for k: Variant in overrides.keys():
		var clave: String = str(k)
		if cfg.has(clave):
			cfg[clave] = maxf(0.0, float(overrides[k]))
	return cfg

## Selecciona un ID de vehículo de forma determinista según las frecuencias configuradas.
## Opcionalmente restringe la selección a `filtro_ids` si no está vacío.
static func elegir_modelo(
	rng: RandomNumberGenerator,
	frecuencias: Dictionary = {},
	filtro_ids: Array[int] = []
) -> int:
	var cfg: Dictionary = crear_configuracion(frecuencias)
	var filtro_set: Dictionary = {}
	for id: int in filtro_ids:
		filtro_set[id] = true
	var usar_filtro: bool = not filtro_ids.is_empty()

	var buckets: Dictionary = {}
	for d: Dictionary in Cat.todos():
		var id: int = int(d.id)
		if usar_filtro and not filtro_set.has(id):
			continue
		var cat: String = categoria_de(d)
		if not buckets.has(cat):
			buckets[cat] = []
		buckets[cat].append(id)

	var peso_total: float = 0.0
	var activas: Array[String] = []
	for cat: String in CATEGORIAS:
		var peso: float = float(cfg.get(cat, 0.0))
		if peso > 0.0 and buckets.has(cat) and not buckets[cat].is_empty():
			peso_total += peso
			activas.append(cat)

	if activas.is_empty() or peso_total <= 0.0:
		if usar_filtro:
			return filtro_ids[0]
		return 0

	var x: float = rng.randf() * peso_total
	var elegida: String = activas.back()
	for cat: String in activas:
		x -= float(cfg.get(cat, 0.0))
		if x <= 0.0:
			elegida = cat
			break

	var lista: Array = buckets[elegida]
	var total_m := 0.0
	for id_m: int in lista:
		total_m += maxf(0.01, float(Cat.obtener(id_m).get("peso_modelo", 1.0)))
	var xm: float = rng.randf() * total_m
	for id_m: int in lista:
		xm -= maxf(0.01, float(Cat.obtener(id_m).get("peso_modelo", 1.0)))
		if xm <= 0.0:
			return id_m
	return int(lista.back())

## Devuelve un resumen con conteo de modelos y peso normalizado por categoría.
static func resumen_distribucion(frecuencias: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = crear_configuracion(frecuencias)
	var total: float = 0.0
	for cat: String in CATEGORIAS:
		total += float(cfg.get(cat, 0.0))
	var res: Dictionary = {}
	for cat: String in CATEGORIAS:
		var peso: float = float(cfg.get(cat, 0.0))
		res[cat] = {
			"modelos": modelos_por_categoria(cat).size(),
			"peso": peso,
			"porcentaje": (peso / total * 100.0) if total > 0.0 else 0.0,
		}
	return res
