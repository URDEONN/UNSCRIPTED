extends RefCounted
## Catálogo 02E-B: 27 elementos de cierres chilenos.
##
## Cada entrada describe un elemento colocable por el constructor:
##   id        entero estable (persistencia).
##   clave     identificador corto.
##   nombre    etiqueta de interfaz.
##   familia   pandereta | muro | reja | madera | vegetacion | acceso.
##   estilo    estilo base de cierres_modulares.gd (solo familias de cierre).
##   opciones  parámetros que se fusionan con los del trazado.
##   acceso    {"tipo","ancho","hoja"} para familias "acceso" (no dibuja tramo).
##   modo      modo de terreno sugerido (escalonado para panderetas).
##
## Las opciones "colores" usan las claves: hormigon, hormigon2, junta, muro,
## coping, metal, madera, madera2, ladrillo, zocalo, apoyo, seto, seto2, seto_base.

const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")

const FAMILIAS := ["pandereta", "muro", "reja", "madera", "vegetacion", "acceso"]
const NOMBRES_FAMILIA := {
	"pandereta": "Panderetas", "muro": "Muros", "reja": "Rejas",
	"madera": "Madera", "vegetacion": "Vegetación", "acceso": "Accesos",
}

const HORMIGON := Color(.60, .585, .53, .7)
const HORMIGON_CLARO := Color(.68, .665, .615, .7)
const LADRILLO_FISCAL := Color(.55, .27, .19, .2)
const LADRILLO_OLD := Color(.46, .30, .24, .25)
const ESTUCO := Color(.74, .70, .60, .25)
const HORM_LISO := Color(.56, .55, .50, .3)
const BLOQUE := Color(.63, .615, .575, .25)
const PINO := Color(.45, .33, .22, .1)
const PINO_OSCURO := Color(.30, .225, .155, .1)

static func items() -> Array:
	return [
		# --- PANDERETAS -------------------------------------------------------
		_p("pandereta_hormigon", "Pandereta prefabricada gris", "pandereta",
			Cierres.PANDERETA_PREFAB, {"modo": Cierres.TERRENO_ESCALONADO}),
		_p("pandereta_lisa", "Pandereta lisa", "pandereta",
			Cierres.PANDERETA_PREFAB, {"modo": Cierres.TERRENO_ESCALONADO,
				"ancho_placa": .36, "colores": {"junta": HORMIGON.darkened(.38), "hormigon2": HORMIGON}}),
		_p("pandereta_texturizada", "Pandereta texturizada", "pandereta",
			Cierres.PANDERETA_PREFAB, {"modo": Cierres.TERRENO_ESCALONADO,
				"desgaste": true, "ancho_placa": .27,
				"colores": {"hormigon": HORMIGON_CLARO, "hormigon2": HORMIGON.darkened(.08), "junta": HORMIGON.darkened(.34)}}),
		_p("pandereta_pintada", "Pandereta pintada", "pandereta",
			Cierres.PANDERETA_PREFAB, {"modo": Cierres.TERRENO_ESCALONADO,
				"colores": {"hormigon": Color(.82, .80, .74, .6), "hormigon2": Color(.76, .74, .68, .6),
					"junta": Color(.55, .53, .48, .6), "coping": Color(.62, .30, .24, .7)}}),
		_p("pandereta_envejecida", "Pandereta envejecida", "pandereta",
			Cierres.PANDERETA_PREFAB, {"modo": Cierres.TERRENO_ESCALONADO,
				"desgaste": true,
				"colores": {"hormigon": Color(.52, .50, .45, .75), "hormigon2": Color(.44, .42, .38, .75),
					"junta": Color(.32, .30, .27, .75), "coping": Color(.40, .38, .34, .7)}}),
		# --- MUROS -------------------------------------------------------------
		_m("muro_ladrillo_fiscal", "Ladrillo fiscal", "muro", Cierres.MURO_LADRILLO,
			{"altura": 1.80, "grosor": .26, "juntas": 2, "junta_step": .20,
				"colores": {"muro": LADRILLO_FISCAL, "coping": Color(.55, .42, .36, .5)}}),
		_m("muro_ladrillo_envejecido", "Ladrillo envejecido", "muro", Cierres.MURO_LADRILLO,
			{"altura": 1.70, "grosor": .28, "juntas": 1, "junta_step": .22,
				"colores": {"muro": LADRILLO_OLD, "coping": Color(.45, .42, .36, .5)}}),
		_m("muro_estucado", "Muro estucado", "muro", Cierres.MURO_LADRILLO,
			{"altura": 2.00, "grosor": .22, "juntas": 0,
				"colores": {"muro": ESTUCO, "coping": Color(.60, .56, .48, .5)}}),
		_m("muro_hormigon", "Hormigón liso", "muro", Cierres.MURO_LADRILLO,
			{"altura": 2.00, "grosor": .24, "juntas": 0,
				"colores": {"muro": HORM_LISO, "coping": Color(.48, .47, .43, .5)}}),
		_m("muro_bloques", "Bloques de cemento", "muro", Cierres.MURO_LADRILLO,
			{"altura": 1.90, "grosor": .24, "juntas": 2, "junta_step": .38,
				"colores": {"muro": BLOQUE, "coping": Color(.55, .54, .50, .5)}}),
		_m("muro_bajo_reja", "Muro bajo con reja", "muro", Cierres.MURO_BAJO_REJA, {}),
		# --- REJAS -------------------------------------------------------------
		_r("reja_vertical", "Reja metálica vertical", "reja", Cierres.REJA, {}),
		_r("reja_horizontal", "Reja horizontal moderna", "reja", Cierres.REJA_HORIZONTAL, {}),
		_r("reja_ornamental", "Reja ornamental", "reja", Cierres.REJA_ORNAMENTAL,
			{"altura": 1.30, "modo": Cierres.TERRENO_PENDIENTE}),
		_r("malla_soldada", "Malla soldada", "reja", Cierres.MALLA, {}),
		_r("malla_rural", "Malla metálica rural", "reja", Cierres.MALLA,
			{"colores": {"metal": Color(.30, .33, .28, .8), "zocalo": Color(.42, .40, .34, .6)}}),
		# --- MADERA ------------------------------------------------------------
		_d("cerco_rural", "Cerco rural", "madera", Cierres.RURAL, {}),
		_d("tablas_verticales", "Tablas verticales", "madera", Cierres.MADERA,
			{"tablero": .20, "tablero_grosor": .07,
				"colores": {"madera": PINO, "madera2": PINO_OSCURO}}),
		_d("listones_horizontales", "Listones horizontales", "madera", Cierres.LISTONES,
			{"colores": {"madera": PINO.lightened(.12), "madera2": PINO_OSCURO}}),
		_d("cerco_bajo_decorativo", "Cerco bajo decorativo", "madera", Cierres.CERCO_BAJO,
			{"colores": {"madera": PINO.lightened(.15), "madera2": PINO_OSCURO}}),
		# --- VEGETACIÓN --------------------------------------------------------
		_d("seto_bajo", "Seto bajo", "vegetacion", Cierres.SETO, {"altura": 0.60}),
		_d("seto_alto", "Seto alto", "vegetacion", Cierres.SETO,
			{"altura": 1.80, "colores": {"seto": Color("4a6338"), "seto2": Color("6d8a4c"),
				"seto_base": Color("3a4a2c", 1.0)}}),
		# --- ACCESOS -----------------------------------------------------------
		_a("puerta_metálica", "Puerta peatonal metálica", "acceso",
			{"tipo": "peatonal", "hoja": 1, "ancho": 1.0}),
		_a("puerta_madera", "Puerta peatonal de madera", "acceso",
			{"tipo": "peatonal_madera", "ancho": 1.0}),
		_a("porton_doble", "Portón de dos hojas", "acceso",
			{"tipo": "porton_doble", "ancho": 3.0}),
		_a("porton_corredera", "Portón corredero", "acceso",
			{"tipo": "porton_corredera", "ancho": 3.0}),
		_a("porton_madera", "Portón vehicular de madera", "acceso",
			{"tipo": "porton_madera", "ancho": 3.0}),
	]

static func _p(clave: String, nombre: String, familia: String, estilo: int, extra: Dictionary) -> Dictionary:
	var d := {"clave": clave, "nombre": nombre, "familia": familia, "estilo": estilo, "opciones": {}}
	d.opciones = extra.duplicate(true)
	return d

static func _m(clave: String, nombre: String, familia: String, estilo: int, opciones: Dictionary) -> Dictionary:
	return {"clave": clave, "nombre": nombre, "familia": familia, "estilo": estilo, "opciones": opciones}

static func _r(clave: String, nombre: String, familia: String, estilo: int, opciones: Dictionary) -> Dictionary:
	return {"clave": clave, "nombre": nombre, "familia": familia, "estilo": estilo,
		"opciones": opciones.merged({"modo": Cierres.TERRENO_PENDIENTE}, true)}

static func _d(clave: String, nombre: String, familia: String, estilo: int, opciones: Dictionary) -> Dictionary:
	return {"clave": clave, "nombre": nombre, "familia": familia, "estilo": estilo,
		"opciones": opciones.merged({"modo": Cierres.TERRENO_PENDIENTE}, true)}

static func _a(clave: String, nombre: String, familia: String, acceso: Dictionary) -> Dictionary:
	return {"clave": clave, "nombre": nombre, "familia": familia, "estilo": -1,
		"acceso": acceso, "opciones": {}}

static func por_id(id: int) -> Dictionary:
	var lista := items()
	if id >= 0 and id < lista.size():
		return lista[id]
	return {}

static func por_clave(clave: String) -> Dictionary:
	for it: Dictionary in items():
		if it.clave == clave:
			return it
	return {}

static func es_acceso(it: Dictionary) -> bool:
	return str(it.get("familia", "")) == "acceso"

static func es_cierre(it: Dictionary) -> bool:
	return int(it.get("estilo", -1)) >= 0
