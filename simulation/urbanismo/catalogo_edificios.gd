extends RefCounted
## Catálogo central de tipologías arquitectónicas (datos puros, sin nodos ni render).
## Conserva exactamente las huellas de los modelos heredados R01..R04, C01, P01 y P02
## para compatibilidad total con partidas guardadas de formatos 1–3.

const TIPOS := {
	"R01": {
		"nombre": "Cabaña sureña tradicional",
		"tam": Vector2(8, 7),
		"pisos": 1,
		"capacidad": 3,
		"puestos": 0,
		"area": 56,
		"clase": "Económica",
		"categoria": "vivienda",
		"region": "Chile · Sur",
		"arquetipo": "cabana_sur",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 3.0,
		"techo": "dos_aguas_zinc",
	},
	"R02": {
		"nombre": "Casa familiar tradicional",
		"tam": Vector2(11, 9),
		"pisos": 1,
		"capacidad": 4,
		"puestos": 0,
		"area": 99,
		"clase": "Media",
		"categoria": "vivienda",
		"region": "Chile · Centro",
		"arquetipo": "familiar_tradicional",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 3.4,
		"techo": "dos_aguas_teja",
	},
	"R03": {
		"nombre": "Casa sureña contemporánea",
		"tam": Vector2(14, 10),
		"pisos": 1,
		"capacidad": 5,
		"puestos": 0,
		"area": 140,
		"clase": "Media-alta",
		"categoria": "vivienda",
		"region": "Chile · Sur",
		"arquetipo": "surena_contemp",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 4.2,
		"techo": "alero_zinc",
	},
	"R04": {
		"nombre": "Casa mediterránea de dos pisos",
		"tam": Vector2(17, 11),
		"pisos": 2,
		"capacidad": 6,
		"puestos": 0,
		"area": 330,
		"clase": "Alta",
		"categoria": "vivienda",
		"region": "Chile · Central",
		"arquetipo": "mediterranea_2p",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 4.6,
		"techo": "terraza_plana",
	},
	"R05": {
		"nombre": "Vivienda rural con corredor",
		"tam": Vector2(13, 9),
		"pisos": 1,
		"capacidad": 4,
		"puestos": 0,
		"area": 117,
		"clase": "Media",
		"categoria": "vivienda",
		"region": "Chile · Rural",
		"arquetipo": "rural_corredor",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 3.2,
		"techo": "corredor_teja",
	},
	"R06": {
		"nombre": "Vivienda social de un piso",
		"tam": Vector2(7, 7),
		"pisos": 1,
		"capacidad": 3,
		"puestos": 0,
		"area": 49,
		"clase": "Económica",
		"categoria": "vivienda",
		"region": "Chile · Urbana",
		"arquetipo": "social_1p",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 2.8,
		"techo": "dos_aguas_bajo",
	},
	"R07": {
		"nombre": "Vivienda social pareada 2 pisos",
		"tam": Vector2(10, 8),
		"pisos": 2,
		"capacidad": 6,
		"puestos": 0,
		"area": 144,
		"clase": "Económica",
		"categoria": "vivienda",
		"region": "Chile · Urbana",
		"arquetipo": "social_pareada_2p",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 2.6,
		"techo": "pareada_cortafuego",
	},
	"R08": {
		"nombre": "Casa familiar contemporánea",
		"tam": Vector2(12, 9),
		"pisos": 2,
		"capacidad": 5,
		"puestos": 0,
		"area": 195,
		"clase": "Media",
		"categoria": "vivienda",
		"region": "Chile · Urbana",
		"arquetipo": "familiar_contemp",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 3.6,
		"techo": "un_agua",
	},
	"R09": {
		"nombre": "Vivienda media-alta garaje lateral",
		"tam": Vector2(15, 10),
		"pisos": 2,
		"capacidad": 6,
		"puestos": 0,
		"area": 265,
		"clase": "Media-alta",
		"categoria": "vivienda",
		"region": "Chile · Urbana",
		"arquetipo": "media_alta_lateral",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 4.2,
		"techo": "quebrado_teja",
	},
	"R10": {
		"nombre": "Casa de parcela amplia",
		"tam": Vector2(16, 10),
		"pisos": 1,
		"capacidad": 5,
		"puestos": 0,
		"area": 180,
		"clase": "Alta",
		"categoria": "vivienda",
		"region": "Chile · Parcela",
		"arquetipo": "parcela_en_l",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 3.8,
		"techo": "en_l_teja",
	},
	"R11": {
		"nombre": "Casa suburbana Craftsman",
		"tam": Vector2(13, 10),
		"pisos": 2,
		"capacidad": 5,
		"puestos": 0,
		"area": 225,
		"clase": "Media-alta",
		"categoria": "vivienda",
		"region": "Norteamérica",
		"arquetipo": "craftsman",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 3.8,
		"techo": "gable_craftsman",
	},
	"R12": {
		"nombre": "Casa suburbana Ranch",
		"tam": Vector2(16, 9),
		"pisos": 1,
		"capacidad": 5,
		"puestos": 0,
		"area": 156,
		"clase": "Media",
		"categoria": "vivienda",
		"region": "Norteamérica",
		"arquetipo": "ranch",
		"garaje": true,
		"lado_garaje_var": true,
		"ala_garaje": 4.8,
		"techo": "baja_pendiente",
	},
	"C01": {
		"nombre": "Almacén Junco",
		"tam": Vector2(10, 8),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 4,
		"area": 80,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Mixta",
		"arquetipo": "comercio_esquina",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "azotea",
	},
	"P01": {
		"nombre": "Municipalidad",
		"tam": Vector2(16, 11),
		"pisos": 2,
		"capacidad": 0,
		"puestos": 16,
		"area": 326,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Mixta",
		"arquetipo": "municipalidad",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "dos_aguas_civico",
	},
	"P02": {
		"nombre": "Comisaría",
		"tam": Vector2(15, 10),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 10,
		"area": 150,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Mixta",
		"arquetipo": "comisaria",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "azotea",
	},
	"C02": {
		"nombre": "Panadería y Café",
		"tam": Vector2(10, 8),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 6,
		"area": 80,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Chile · Barrio",
		"arquetipo": "panaderia_cafe",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "toldo",
	},
	"C03": {
		"nombre": "Supermercado Vecinal",
		"tam": Vector2(18, 12),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 18,
		"area": 216,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Mixta",
		"arquetipo": "supermercado",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "azotea_comercial",
	},
	"C04": {
		"nombre": "Estación de Servicio",
		"tam": Vector2(18, 14),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 10,
		"area": 252,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Vial",
		"arquetipo": "bencinera",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "marquesina",
	},
	"C05": {
		"nombre": "Farmacia y Galería",
		"tam": Vector2(14, 9),
		"pisos": 2,
		"capacidad": 0,
		"puestos": 12,
		"area": 220,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Chile · Centro",
		"arquetipo": "farmacia_galeria",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "azotea",
	},
	"C06": {
		"nombre": "Taller Mecánico",
		"tam": Vector2(14, 10),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 8,
		"area": 140,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Vial",
		"arquetipo": "taller_mecanico",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "galpon_zinc",
	},
	"C07": {
		"nombre": "Ferretería y Barraca",
		"tam": Vector2(16, 11),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 12,
		"area": 176,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Chile · Sur",
		"arquetipo": "ferreteria_barraca",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "cobertizo_madera",
	},
	"C08": {
		"nombre": "Mercado y Feria Techada",
		"tam": Vector2(18, 12),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 16,
		"area": 216,
		"clase": "Comercial",
		"categoria": "comercio",
		"region": "Chile · Tradicional",
		"arquetipo": "mercado_techado",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "pabellon_feria",
	},
	"P03": {
		"nombre": "Cuartel de Bomberos",
		"tam": Vector2(16, 11),
		"pisos": 2,
		"capacidad": 0,
		"puestos": 14,
		"area": 260,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Chile · Emergencia",
		"arquetipo": "bomberos",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "torre_cuartel",
	},
	"P04": {
		"nombre": "CESFAM / Posta",
		"tam": Vector2(18, 12),
		"pisos": 2,
		"capacidad": 0,
		"puestos": 22,
		"area": 340,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Chile · Salud",
		"arquetipo": "cesfam",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "azotea_salud",
	},
	"P05": {
		"nombre": "Escuela Básica",
		"tam": Vector2(20, 14),
		"pisos": 2,
		"capacidad": 0,
		"puestos": 26,
		"area": 420,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Chile · Educación",
		"arquetipo": "escuela",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "dos_aguas_teja",
	},
	"P06": {
		"nombre": "Plaza de Armas",
		"tam": Vector2(18, 18),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 4,
		"area": 324,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Chile · Cívico",
		"arquetipo": "plaza_armas",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "abierto",
	},
	"P07": {
		"nombre": "Multicancha Deportiva",
		"tam": Vector2(18, 12),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 6,
		"area": 216,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Chile · Deportes",
		"arquetipo": "multicancha",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "abierto",
	},
	"P08": {
		"nombre": "Biblioteca Cultural",
		"tam": Vector2(14, 10),
		"pisos": 2,
		"capacidad": 0,
		"puestos": 10,
		"area": 240,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Chile · Cultura",
		"arquetipo": "biblioteca",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "un_agua_madera",
	},
	"P09": {
		"nombre": "Iglesia Sureña",
		"tam": Vector2(12, 18),
		"pisos": 2,
		"capacidad": 0,
		"puestos": 4,
		"area": 216,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Chile · Sur",
		"arquetipo": "iglesia_sur",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "chapitel",
	},
	"P10": {
		"nombre": "Estacionamiento Público",
		"tam": Vector2(18, 14),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 6,
		"area": 252,
		"clase": "Pública",
		"categoria": "servicio",
		"region": "Mixta",
		"arquetipo": "estacionamiento",
		"garaje": true,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "abierto",
	},
}

const VIVIENDAS: Array[String] = ["R01", "R02", "R03", "R04", "R05", "R06", "R07", "R08", "R09", "R10", "R11", "R12"]
const COMERCIOS: Array[String] = ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08"]
const SERVICIOS: Array[String] = ["P01", "P02", "P03", "P04", "P05", "P06", "P07", "P08", "P09", "P10"]

static func obtener(tipo: String) -> Dictionary:
	return TIPOS.get(tipo, {})

static func es_vivienda(tipo: String) -> bool:
	return str(TIPOS.get(tipo, {}).get("categoria", "")) == "vivienda"

static func tiene_garaje(tipo: String) -> bool:
	return bool(TIPOS.get(tipo, {}).get("garaje", false))

## Devuelve +1 (garaje derecho) o -1 (garaje izquierdo) de forma determinista.
static func lado_garaje(tipo: String, variante: int) -> int:
	var def: Dictionary = TIPOS.get(tipo, {})
	if not bool(def.get("lado_garaje_var", false)):
		return 1
	return 1 if (variante % 2 == 0) else -1

## Devuelve la posición local X del acceso/garaje lateral respecto del centro de la huella.
## Siempre queda al costado de la fachada principal, despejando la puerta de entrada.
static func x_garaje_local(tipo: String, variante: int) -> float:
	var def: Dictionary = TIPOS.get(tipo, {})
	if not def.has("tam"):
		return 0.0
	var tam: Vector2 = def.tam
	var lado: int = lado_garaje(tipo, variante)
	var ala: float = float(def.get("ala_garaje", 3.0))
	if tipo == "R01":
		return float(lado) * (tam.x * 0.5 + 0.95)
	if tipo == "R06":
		return float(lado) * (tam.x * 0.5 + 0.95)
	if tipo == "R07":
		return float(lado) * (tam.x * 0.5 - 1.45)
	if tipo in ["R02", "R05", "R10"]:
		return float(lado) * (tam.x * 0.5 + 0.8)
	return float(lado) * (tam.x * 0.5 - ala * 0.5)

## Plazas locales de estacionamiento asociadas a un edificio (relativas a su centro y giro).
## Todas quedan al costado (viviendas) o en bahías laterales frontales (Comisaría P02),
## fuera de la huella principal y sin bloquear la entrada peatonal.
static func plazas_locales(tipo: String, variante: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	var def: Dictionary = TIPOS.get(tipo, {})
	if def.is_empty():
		return r
	var tam: Vector2 = def.tam
	if tipo == "P02":
		for lx: float in [5.2, -5.2]:
			r.append({
				"lx": lx,
				"ly": tam.y * 0.5 + 2.35,
				"solo_policia": true,
				"largo_max": 5.6,
			})
		return r
	if tipo == "C03":
		for lx: float in [-5.5, 0.0, 5.5]:
			r.append({"lx": lx, "ly": tam.y * 0.5 + 2.4, "solo_policia": false, "largo_max": 5.8})
		return r
	if tipo == "C04":
		for lx: float in [-4.0, 4.0]:
			r.append({"lx": lx, "ly": tam.y * 0.5 + 2.2, "solo_policia": false, "largo_max": 6.0})
		return r
	if tipo == "C06":
		for lx: float in [-3.4, 3.4]:
			r.append({"lx": lx, "ly": tam.y * 0.5 + 2.4, "solo_policia": false, "largo_max": 6.0})
		return r
	if tipo == "C07":
		for lx: float in [-4.2, 4.2]:
			r.append({"lx": lx, "ly": tam.y * 0.5 + 2.4, "solo_policia": false, "largo_max": 6.5})
		return r
	if tipo == "P03":
		for lx: float in [-3.6, 3.6]:
			r.append({"lx": lx, "ly": tam.y * 0.5 + 2.5, "solo_policia": false, "largo_max": 8.0})
		return r
	if tipo == "P04":
		for lx: float in [-4.5, 4.5]:
			r.append({"lx": lx, "ly": tam.y * 0.5 + 2.5, "solo_policia": false, "largo_max": 6.5})
		return r
	if tipo == "P10":
		for lx: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
			r.append({"lx": lx, "ly": tam.y * 0.5 + 2.2, "solo_policia": false, "largo_max": 5.8})
		r.append({"lx": 0.0, "ly": 2.0, "solo_policia": false, "largo_max": 5.8})
		return r
	if not es_vivienda(tipo):
		return r
	var lado: int = lado_garaje(tipo, variante)
	var ala: float = float(def.get("ala_garaje", 3.0))
	# Las viviendas con carport/garaje lateral adosado o separado estacionan AL COSTADO,
	# manteniendo la fachada principal y el acceso peatonal totalmente despejados.
	if tipo in ["R01", "R02", "R05", "R06", "R10"]:
		var lx_lat: float = float(lado) * (tam.x * 0.5 + 1.55)
		r.append({
			"lx": lx_lat,
			"ly": 0.4,
			"solo_policia": false,
			"largo_max": 5.9,
		})
	else:
		var lx_int: float = float(lado) * (tam.x * 0.5 - ala * 0.5)
		r.append({
			"lx": lx_int,
			"ly": tam.y * 0.5 + 2.65,
			"solo_policia": false,
			"largo_max": 5.9,
		})
	return r

static func modelos_compat() -> Dictionary:
	var m := {}
	for k: String in TIPOS:
		var d: Dictionary = TIPOS[k]
		m[k] = [d.nombre, d.tam, d.pisos, d.capacidad, d.puestos, d.region]
	return m

static func areas_compat() -> Dictionary:
	var a := {}
	for k: String in TIPOS:
		a[k] = int(TIPOS[k].area)
	return a

static func clases_compat() -> Dictionary:
	var c := {}
	for k: String in TIPOS:
		c[k] = str(TIPOS[k].clase)
	return c
