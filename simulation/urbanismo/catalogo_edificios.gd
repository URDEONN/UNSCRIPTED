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
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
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
	"P11": {
		"nombre": "Subestación Eléctrica",
		"tam": Vector2(12, 10),
		"pisos": 1,
		"capacidad": 0,
		"puestos": 2,
		"area": 120,
		"clase": "Servicio",
		"categoria": "servicio",
		"region": "Chile · Energía",
		"arquetipo": "subestacion",
		"garaje": false,
		"lado_garaje_var": false,
		"ala_garaje": 0.0,
		"techo": "abierto",
	},
}

const VIVIENDAS: Array[String] = ["R01", "R02", "R03", "R04", "R05", "R06", "R07", "R08", "R09", "R10", "R11", "R12"]
const COMERCIOS: Array[String] = ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08"]
const SERVICIOS: Array[String] = ["P01", "P02", "P03", "P04", "P05", "P06", "P07", "P08", "P09", "P10", "P11"]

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
## Si la tipología no dispone de garaje (ej. R07), devuelve 0.0.
static func x_garaje_local(tipo: String, variante: int) -> float:
	if not tiene_garaje(tipo):
		return 0.0
	var def: Dictionary = TIPOS.get(tipo, {})
	if not def.has("tam"):
		return 0.0
	var tam: Vector2 = def.tam
	var lado: int = lado_garaje(tipo, variante)
	var ala: float = float(def.get("ala_garaje", 3.0))
	if tipo in ["R01", "R02", "R05", "R06", "R10"]:
		return float(lado) * (tam.x * 0.5 + 1.55)
	return float(lado) * (tam.x * 0.5 - ala * 0.5)

## Transformación compartida 2D (lógica, navegación y simulación): frente local +Z, derecha +X.
static func local_a_mundo_2d(o: Dictionary, local_xz: Vector2) -> Vector2:
	return (o.p as Vector2) + local_xz.rotated(float(o.giro))

## Transformación compartida 3D (geometría, mallas, raycast): misma rotación y traslación.
static func local_a_mundo_3d(o: Dictionary, local_p: Vector3) -> Vector3:
	var xf := Transform3D(Basis(Vector3.UP, -float(o.giro)), Vector3(o.p.x, float(o.get("cota", 0.0)), o.p.y))
	return xf * local_p

## Distancia local Z del cerco frontal residencial desde el centro de la huella (frente +Z).
static func cerco_z_local(tipo: String) -> float:
	var def: Dictionary = TIPOS.get(tipo, {})
	if not def.has("tam"):
		return 0.0
	var z: float = float((def.tam as Vector2).y) * 0.5
	match tipo:
		"R01": return z + 2.55
		"R02": return z + 2.80
		"R03": return z + 3.20
		"R04": return z + 3.00
		"R05": return z + 3.10
		"R06": return z + 2.30
		"R07": return z + 2.50
		"R08": return z + 2.80
		"R09": return z + 3.00
		"R10": return z + 2.80
		"R11": return z + 3.00
		"R12": return z + 2.60
	return z

## Única fuente de verdad para posiciones locales de puertas reales (usada por arquitectura,
## cercos/portones peatonales, pasarelas en ui/urbanismo y limpieza de vegetación en obras).
static func puertas_locales(tipo: String, variante: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	var def: Dictionary = TIPOS.get(tipo, {})
	if def.is_empty():
		return r
	var tam: Vector2 = def.tam
	var z: float = tam.y * 0.5
	var sl: float = float(lado_garaje(tipo, variante))
	var ala: float = float(def.get("ala_garaje", 0.0))
	match tipo:
		"R01":
			r.append({"id": "principal", "pos": Vector2(-sl * 1.1, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R02":
			r.append({"id": "principal", "pos": Vector2(sl * 0.4, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R03":
			var x3 := -sl * ala * 0.5
			r.append({"id": "principal", "pos": Vector2(x3 - sl * 0.8, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R04":
			var x4 := -sl * ala * 0.5
			r.append({"id": "principal", "pos": Vector2(x4 - sl * 1.2, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R05":
			r.append({"id": "principal", "pos": Vector2(0.0, z - 1.1), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R06":
			r.append({"id": "principal", "pos": Vector2(-sl * 1.1, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R07":
			var px_r07 := tam.x * 0.26 - 0.65
			r.append({"id": "unidad_izq", "pos": Vector2(-px_r07, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
			r.append({"id": "unidad_der", "pos": Vector2(px_r07, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R08":
			var x8 := -sl * ala * 0.5
			r.append({"id": "principal", "pos": Vector2(x8 - sl * 1.1, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R09":
			var x9 := -sl * ala * 0.5
			r.append({"id": "principal", "pos": Vector2(x9 - sl * 1.4, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R10":
			r.append({"id": "principal", "pos": Vector2(-sl * 1.2, 0.8 + (tam.y - 2.6) * 0.5), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R11":
			var x11 := -sl * ala * 0.5
			r.append({"id": "principal", "pos": Vector2(x11, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"R12":
			var x12 := -sl * ala * 0.5
			r.append({"id": "principal", "pos": Vector2(x12 - sl * 2.6, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": true})
		"C02":
			r.append({"id": "principal", "pos": Vector2(0.0, z - 1.0), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": false})
		"C04":
			r.append({"id": "tienda", "pos": Vector2(0.0, -z + 5.4), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": false})
		"C07":
			r.append({"id": "principal", "pos": Vector2(-4.4, z - 0.6), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": false})
		"P04":
			r.append({"id": "principal", "pos": Vector2(0.0, z - 0.8), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": false})
		"P05":
			r.append({"id": "acceso_principal", "pos": Vector2(-7.0, 6.75), "normal": Vector2(0, 1), "ancho": 2.4, "alto": 2.4, "abrir_porton": true})
			r.append({"id": "acceso_patio", "pos": Vector2(1.5, 6.75), "normal": Vector2(0, 1), "ancho": 1.8, "alto": 2.2, "abrir_porton": true})
		"P06":
			r.append({"id": "acceso_sur", "pos": Vector2(0.0, 9.0), "normal": Vector2(0, 1), "ancho": 2.2, "alto": 2.4, "abrir_porton": false})
		"P07":
			r.append({"id": "porton_cancha", "pos": Vector2(0.0, 5.85), "normal": Vector2(0, 1), "ancho": 2.4, "alto": 2.4, "abrir_porton": true})
		"P08":
			r.append({"id": "principal", "pos": Vector2(0.0, z - 0.7), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": false})
		"P09":
			r.append({"id": "principal", "pos": Vector2(0.0, z - 2.1), "normal": Vector2(0, 1), "ancho": 1.25, "alto": 2.35, "abrir_porton": false})
		"P10":
			r.append({"id": "acceso_peatonal", "pos": Vector2(8.1, 7.0), "normal": Vector2(0, 1), "ancho": 1.4, "alto": 2.2, "abrir_porton": false})
		_:
			r.append({"id": "principal", "pos": Vector2(0.0, z), "normal": Vector2(0, 1), "ancho": 1.12, "alto": 2.18, "abrir_porton": false})
	return r

## Cajas de colisión del cerco frontal residencial, en coordenadas locales
## (frente +Z). Replica los rangos X que usa _cerco_frente en arquitectura.gd;
## los vanos peatonales quedan cerrados para vehículos (no hay paso vehicular
## por el frente: los accesos de garaje son laterales).
static func cerco_solido_local(tipo: String, variante: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	var def: Dictionary = TIPOS.get(tipo, {})
	if def.is_empty() or not es_vivienda(tipo):
		return r
	var tam: Vector2 = def.tam
	var w := tam.x
	var z := cerco_z_local(tipo)
	var sl := float(lado_garaje(tipo, variante))
	var xa := 0.0
	var xb := 0.0
	match tipo:
		"R01", "R02", "R06", "R07":
			xa = -w * .48
			xb = w * .48
		"R05", "R10":
			xa = -w * .5
			xb = w * .5
		"R04":
			var ala4 := 4.6
			if sl > 0:
				xa = -w * .48
				xb = w * .48 - ala4 - 0.15
			else:
				xa = -w * .48 + ala4 + 0.15
				xb = w * .48
		"R03", "R08", "R09", "R11", "R12":
			var ala: float = float({"R03": 4.2, "R08": 3.6, "R09": 4.2, "R11": 3.8, "R12": 4.8}[tipo])
			var x_c := -sl * ala * .5
			var semi := (w - ala) * .48
			xa = x_c - semi
			xb = x_c + semi
	if xb - xa < 0.5:
		return r
	r.append({"id": "cerco_frente", "centro": Vector2((xa + xb) * .5, z),
		"tam": Vector2(xb - xa, 0.5), "alto": 1.7, "etapa_minima": 5, "es_edificio": false})
	return r

static func accesos_peatonales_locales(tipo: String, variante: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	var def: Dictionary = TIPOS.get(tipo, {})
	if def.is_empty():
		return r
	var z_fin := cerco_z_local(tipo) if es_vivienda(tipo) else float((def.tam as Vector2).y) * 0.5
	for pt: Dictionary in puertas_locales(tipo, variante):
		var ini: Vector2 = pt.pos
		var fin := Vector2(ini.x, maxf(ini.y, z_fin))
		r.append({
			"id": "send_" + str(pt.id),
			"inicio": ini,
			"fin": fin,
			"ancho": 1.15 if es_vivienda(tipo) else float(pt.get("ancho", 1.4)),
		})
	return r

static func accesos_vehiculares_locales(tipo: String, variante: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	if not tiene_garaje(tipo):
		return r
	var def: Dictionary = TIPOS.get(tipo, {})
	if def.is_empty():
		return r
	var tam: Vector2 = def.tam
	var x_g := x_garaje_local(tipo, variante)
	if tipo == "P10":
		r.append({"id": "entrada", "pos": Vector2(-5.6, tam.y * 0.5), "normal": Vector2(0, 1), "ancho": 3.4})
		r.append({"id": "salida", "pos": Vector2(5.6, tam.y * 0.5), "normal": Vector2(0, 1), "ancho": 3.4})
		return r
	if tipo in ["P02", "C06", "P03", "P04"]:
		for pl: Dictionary in plazas_locales(tipo, variante):
			r.append({"id": "veh_" + str(r.size()), "pos": Vector2(float(pl.lx), tam.y * 0.5), "normal": Vector2(0, 1), "ancho": 3.0})
		return r
	r.append({"id": "garaje", "pos": Vector2(x_g, tam.y * 0.5), "normal": Vector2(0, 1), "ancho": 2.9})
	return r

## Contrato 1 — Descripción arquitectónica común compartida con Codex.
static func descriptor(tipo: String, variante: int = 0) -> Dictionary:
	var def: Dictionary = TIPOS.get(tipo, {})
	if def.is_empty():
		return {}
	var tam: Vector2 = def.tam
	var es_abierto := tipo in ["P06", "P07", "P10"]
	var pisos := int(def.get("pisos", 1))
	var alto_aprox := 3.1 * float(pisos)
	var limites := Rect2(-tam * 0.5, tam)
	var huella_solida: Array[Dictionary] = []
	var zonas_mobiliario: Array[Rect2] = []
	var zonas_transitables: Array[Rect2] = []
	var zonas_reservadas: Array[Rect2] = []
	var anclajes_decoracion: Array[Dictionary] = []
	var luminarias: Array[Dictionary] = []
	if tipo == "P05":
		huella_solida.append({"id": "ala_norte", "centro": Vector2(0.0, -4.2), "tam": Vector2(19.2, 5.2), "alto": 6.2})
		huella_solida.append({"id": "ala_oeste", "centro": Vector2(-7.0, 1.8), "tam": Vector2(5.4, 7.2), "alto": 3.4})
		zonas_transitables.append(Rect2(-4.0, -0.4, 13.4, 6.8))
		luminarias.append({"id": "esc_acceso", "pos": Vector3(-4.9, 3.35, 6.0), "dir": Vector3(-0.35, -0.88, 0.32).normalized(), "tipo": "farol_plaza", "alcance": 13.0, "angulo": 58.0, "energia": 3.4, "color": Color("ffc978")})
		luminarias.append({"id": "esc_patio_1", "pos": Vector3(0.5, 4.15, -0.6), "dir": Vector3(0.0, -0.86, 0.50).normalized(), "tipo": "farol_plaza", "alcance": 14.0, "angulo": 60.0, "energia": 3.6, "color": Color("ffd392")})
		luminarias.append({"id": "esc_patio_2", "pos": Vector3(6.5, 4.15, -0.6), "dir": Vector3(0.0, -0.86, 0.50).normalized(), "tipo": "farol_plaza", "alcance": 14.0, "angulo": 60.0, "energia": 3.6, "color": Color("ffd392")})
	elif tipo == "P06":
		huella_solida.append({"id": "fuente", "centro": Vector2(0.0, 0.0), "tam": Vector2(4.8, 4.8), "alto": 2.4})
		for sx_p: float in [-5.4, 5.4]:
			for sz_p: float in [-5.4, 5.4]:
				huella_solida.append({"id": "alcorque_%d_%d" % [int(sx_p), int(sz_p)], "centro": Vector2(sx_p, sz_p), "tam": Vector2(1.7, 1.7), "alto": 3.5})
				anclajes_decoracion.append({"tipo": "arbol_urbano", "pos": Vector2(sx_p, sz_p), "giro": 0.0})
		zonas_transitables.append(Rect2(-1.1, -9.0, 2.2, 18.0))
		zonas_transitables.append(Rect2(-9.0, -1.1, 18.0, 2.2))
		zonas_transitables.append(Rect2(-9.0, -9.0, 18.0, 1.7))
		zonas_transitables.append(Rect2(-9.0, 7.3, 18.0, 1.7))
		zonas_transitables.append(Rect2(-9.0, -7.3, 1.7, 14.6))
		zonas_transitables.append(Rect2(7.3, -7.3, 1.7, 14.6))
		zonas_mobiliario.append(Rect2(-7.2, -7.2, 5.6, 5.6))
		zonas_mobiliario.append(Rect2(1.6, -7.2, 5.6, 5.6))
		zonas_mobiliario.append(Rect2(-7.2, 1.6, 5.6, 5.6))
		zonas_mobiliario.append(Rect2(1.6, 1.6, 5.6, 5.6))
		zonas_reservadas.append(Rect2(-1.3, 7.4, 2.6, 1.6))
		zonas_reservadas.append(Rect2(-1.3, -9.0, 2.6, 1.6))
		zonas_reservadas.append(Rect2(7.4, -1.3, 1.6, 2.6))
		zonas_reservadas.append(Rect2(-9.0, -1.3, 1.6, 2.6))
		for ang_i in 4:
			var ang_b := PI * 0.25 + float(ang_i) * PI * 0.5
			anclajes_decoracion.append({"tipo": "banca", "pos": Vector2(cos(ang_b), sin(ang_b)) * 3.55, "giro": -ang_b - PI * 0.5})
		for sx_f: float in [-3.9, 3.9]:
			for sz_f: float in [-3.9, 3.9]:
				anclajes_decoracion.append({"tipo": "farol", "pos": Vector2(sx_f, sz_f), "giro": 0.0})
				luminarias.append({"id": "plaza_f_%d_%d" % [int(sx_f), int(sz_f)], "pos": Vector3(sx_f, 3.65, sz_f), "dir": Vector3(0.0, -1.0, 0.0), "tipo": "farol_plaza", "alcance": 14.0, "angulo": 68.0, "energia": 4.2, "color": Color("ffc674")})
	elif tipo == "P07":
		zonas_transitables.append(Rect2(-7.5, -4.8, 15.0, 9.0))
		for sx_t: float in [-8.4, 8.4]:
			for sz_t: float in [-5.4, 5.4]:
				var dir_t := (Vector3(0.0, 0.0, -0.3) - Vector3(sx_t, 6.7, sz_t)).normalized()
				luminarias.append({"id": "cancha_t_%d_%d" % [int(sx_t), int(sz_t)], "pos": Vector3(sx_t, 6.7, sz_t), "dir": dir_t, "tipo": "reflector", "alcance": 20.0, "angulo": 56.0, "energia": 4.8, "color": Color("dce8ff")})
	elif tipo == "P10":
		huella_solida.append({"id": "caseta", "centro": Vector2(-1.6, 4.6), "tam": Vector2(2.2, 2.6), "alto": 2.6})
		zonas_transitables.append(Rect2(-8.2, -1.6, 16.4, 5.2))
		zonas_transitables.append(Rect2(-7.3, 3.4, 3.4, 3.6))
		zonas_transitables.append(Rect2(3.9, 3.4, 3.4, 3.6))
		for lp: Vector3 in [Vector3(-8.4, 5.3, -6.3), Vector3(8.4, 5.3, -6.3), Vector3(-8.4, 5.3, 2.2), Vector3(8.4, 5.3, 2.2)]:
			var dir_p10 := (Vector3(0.0, 0.0, -1.0) - lp).normalized()
			luminarias.append({"id": "p10_f_%d_%d" % [int(lp.x), int(lp.z)], "pos": lp, "dir": dir_p10, "tipo": "reflector", "alcance": 17.5, "angulo": 60.0, "energia": 4.4, "color": Color("dce8ff")})
	elif tipo == "P11":
		huella_solida.append({"id": "patio_trafos", "centro": Vector2(0.0, -0.5), "tam": Vector2(11.4, 8.8), "alto": 6.4})
		for lp11: Vector3 in [Vector3(-4.8, 4.4, 3.6), Vector3(4.8, 4.4, 3.6)]:
			var dir_11 := (Vector3(0.0, 0.0, 0.0) - lp11).normalized()
			luminarias.append({"id": "p11_f_%d" % int(lp11.x), "pos": lp11, "dir": dir_11, "tipo": "reflector", "alcance": 14.0, "angulo": 58.0, "energia": 3.8, "color": Color("dce8ff")})
	elif es_abierto:
		zonas_transitables.append(limites)
	else:
		huella_solida.append({"id": "cuerpo_ppal", "centro": Vector2.ZERO, "tam": tam, "alto": alto_aprox})
		for fc: Dictionary in cerco_solido_local(tipo, variante):
			huella_solida.append(fc)
	return {
		"id": tipo,
		"version": 2,
		"tam_parcela": tam,
		"limites_parcela": limites,
		"es_abierto": es_abierto,
		"normal_fachada": Vector2(0, 1),
		"huella_solida": huella_solida,
		"puertas": puertas_locales(tipo, variante),
		"accesos_peatonales": accesos_peatonales_locales(tipo, variante),
		"accesos_vehiculares": accesos_vehiculares_locales(tipo, variante),
		"plazas": plazas_locales(tipo, variante),
		"ventanas": [],
		"zonas_mobiliario": zonas_mobiliario,
		"zonas_transitables": zonas_transitables,
		"zonas_reservadas": zonas_reservadas,
		"anclajes_decoracion": anclajes_decoracion,
		"luminarias": luminarias,
		"anclaje_electrico": Vector3(0.0, 6.2, 1.8) if tipo == "P11" else Vector3.ZERO,
	}

## Plazas locales de estacionamiento asociadas a un edificio (relativas a su centro y giro).
## Todas quedan al costado (viviendas) o en bahías laterales frontales (Comisaría P02),
## fuera de la huella principal y sin bloquear la entrada peatonal.
static func plazas_locales(tipo: String, variante: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	var def: Dictionary = TIPOS.get(tipo, {})
	if def.is_empty():
		return r
	if es_vivienda(tipo) and not tiene_garaje(tipo):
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
		for lx: float in [-7.0, -4.2, -1.4, 1.4, 4.2, 7.0]:
			r.append({
				"lx": lx,
				"ly": -4.2,
				"dir_local": Vector2(0.0, 1.0),
				"maniobra_local": Vector2(lx, 0.6),
				"ancho": 2.7,
				"solo_policia": false,
				"largo_max": 5.6,
			})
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
