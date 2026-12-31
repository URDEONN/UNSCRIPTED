extends RefCounted
## Catálogo y resolución determinista de perfiles visuales de humanos V1.
## Misma semilla + mismo arquetipo => mismo perfil, siempre.
## Sin dependencias de simulación, UI ni render: solo datos.

# --- Paletas (colores sólidos, estilo pixel-art 3D) ---
const PIELES := [
	Color("f2c9a0"), Color("e8b48c"), Color("d19a6b"),
	Color("b07a4f"), Color("8a5a33"), Color("6b4226"),
]
const PELOS := {
	"negro": Color("2a2320"), "castano": Color("5a3a24"), "rubio": Color("caa46a"),
	"pelirrojo": Color("8a4526"), "gris": Color("9a9a98"), "blanco": Color("e8e6df"),
}
const CALZADOS_DEF := {
	"zapatilla_blanca": {"suela": Color("e8e6df"), "tela": Color("e8e6df"), "detalle": Color("b9b4a8")},
	"zapatilla_oscura": {"suela": Color("3a3a3a"), "tela": Color("3f4448"), "detalle": Color("22262a")},
	"bota_trabajo": {"suela": Color("3a3226"), "tela": Color("4a3a28"), "detalle": Color("2e2418")},
	"zapato_mayor": {"suela": Color("3a2e22"), "tela": Color("4a3a2c"), "detalle": Color("2a2018")},
	"zapato_beige": {"suela": Color("b49b7c"), "tela": Color("d8ba94"), "detalle": Color("b49b7c")},
}

# --- Arquetipos principales H01..H05 ---
const ARQUETIPOS := {
	"H01": {
		"nombre": "Estudiante", "altura_m": 1.74, "contextura": 1, "talla": 1,
		"piel": 1, "pelo": {"estilo": "corto_volumen", "color": "negro"},
		"atuendo": {"estilo": "poleron", "color": Color("6d2f3f"), "manga": "larga",
			"acento": Color("54303c"), "capucha": true, "bolsillo": true},
		"inferior": {"estilo": "pantalon", "color": Color("2e3440")},
		"calzado": "zapatilla_blanca",
		"barba": "ninguna",
		"accesorios": ["mochila_negra"],
		"postura": "juvenil",
	},
	"H02": {
		"nombre": "Mujer joven", "altura_m": 1.65, "contextura": 1, "talla": 1,
		"piel": 0, "pelo": {"estilo": "recogido", "color": "castano"},
		"atuendo": {"estilo": "chaqueta", "color": Color("303d62"), "manga": "larga",
			"acento": Color("d9d2c2"), "capucha": false, "bolsillo": false},
		"inferior": {"estilo": "pantalon", "color": Color("4c512c")},
		"calzado": "zapato_beige",
		"barba": "ninguna",
		"accesorios": ["bolso_beige"],
		"postura": "juvenil",
	},
	"H03": {
		"nombre": "Trabajador", "altura_m": 1.78, "contextura": 2, "talla": 2,
		"piel": 2, "pelo": {"estilo": "corto", "color": "negro"},
		"atuendo": {"estilo": "chaleco", "color": Color("ef691c"), "manga": "larga",
			"acento": Color("30334c"), "capucha": false, "bolsillo": false,
			"banda": Color("e8e6df")},
		"inferior": {"estilo": "pantalon", "color": Color("2e3440")},
		"calzado": "bota_trabajo",
		"barba": "corta",
		"accesorios": [],
		"postura": "firme",
	},
	"H04": {
		"nombre": "Adulta mayor", "altura_m": 1.58, "contextura": 1, "talla": 0,
		"piel": 1, "pelo": {"estilo": "recogido", "color": "gris"},
		"atuendo": {"estilo": "poleron", "color": Color("905d80"), "manga": "larga",
			"acento": Color("d9d2c2"), "capucha": false, "bolsillo": false},
		"inferior": {"estilo": "pantalon", "color": Color("3f2c35")},
		"calzado": "zapato_mayor",
		"barba": "ninguna",
		"accesorios": ["bolsa_compras"],
		"postura": "mayor",
	},
	"H05": {
		"nombre": "Joven alto", "altura_m": 1.85, "contextura": 1, "talla": 2,
		"piel": 0, "pelo": {"estilo": "voluminoso", "color": "negro"},
		"atuendo": {"estilo": "polera", "color": Color("344831"), "manga": "corta",
			"acento": Color("344831"), "capucha": false, "bolsillo": false},
		"inferior": {"estilo": "pantalon", "color": Color("bfa27c")},
		"calzado": "zapatilla_oscura",
		"barba": "ninguna",
		"accesorios": [],
		"postura": "juvenil",
	},
}

# --- Catálogos de variedad procedural (objetivos del sprint) ---
const CONTEXTURAS := [
	{"id": 0, "nombre": "deliado", "torso": 0.82, "hombro": 0.86, "miembro": 0.80, "cadera": 0.84},
	{"id": 1, "nombre": "medio", "torso": 1.00, "hombro": 1.00, "miembro": 1.00, "cadera": 1.00},
	{"id": 2, "nombre": "robusto", "torso": 1.16, "hombro": 1.12, "miembro": 1.14, "cadera": 1.10},
	{"id": 3, "nombre": "musculoso", "torso": 1.22, "hombro": 1.24, "miembro": 1.22, "cadera": 1.02},
]
const ESTILOS_PELO := ["corto", "corto_volumen", "voluminoso", "recogido", "largo", "rapado", "despeinado", "afro"]
const ESTILOS_ATUENDO := ["poleron", "chaqueta", "chaleco", "polera", "polo", "overol"]
const MANGAS := ["corta", "larga"]
const INFERIORES := ["pantalon", "pantalon_claro", "pantalon_verde", "bermuda"]
const CALZADOS_IDS := ["zapatilla_blanca", "zapatilla_oscura", "bota_trabajo", "zapato_mayor"]
const BARBAS := ["ninguna", "corta", "larga"]
const ACCESORIOS := ["ninguno", "mochila_negra", "mochila_color", "bolso_beige", "bolsa_compras", "gorra", "gorro_trabajo", "bandana", "lentes"]
# Tallas: ajustes sutiles de proporción (cabeza/brazo/pierna).
const TALLAS := [
	{"nombre": "baja", "cabeza": 0.96, "brazos": 0.97, "piernas": 0.98},
	{"nombre": "media_baja", "cabeza": 0.98, "brazos": 0.99, "piernas": 0.99},
	{"nombre": "media", "cabeza": 1.00, "brazos": 1.00, "piernas": 1.00},
	{"nombre": "media_alta", "cabeza": 1.02, "brazos": 1.01, "piernas": 1.00},
	{"nombre": "alta", "cabeza": 1.04, "brazos": 1.02, "piernas": 1.01},
	{"nombre": "muy_alta", "cabeza": 1.06, "brazos": 1.03, "piernas": 1.02},
]


## Resuelve un perfil visual completo y determinista.
## datos: {"id","semilla","arquetipo","altura_m", ...opcionales}
static func resolver(datos: Dictionary) -> Dictionary:
	var semilla := int(datos.get("semilla", 1))
	var arq_id := str(datos.get("arquetipo", "H01"))
	var base: Dictionary = (ARQUETIPOS.get(arq_id, ARQUETIPOS["H01"]) as Dictionary).duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7919 + arq_id.hash()

	var perfil := {
		"id": int(datos.get("id", 0)),
		"semilla": semilla,
		"arquetipo": arq_id,
		"nombre": str(base.get("nombre", arq_id)),
		"altura_m": float(datos.get("altura_m", base.get("altura_m", 1.75))),
		"contextura": int(datos.get("contextura", base.get("contextura", 1))),
		"talla": int(datos.get("talla", base.get("talla", 2))),
		"postura": str(datos.get("postura", base.get("postura", "juvenil"))),
	}
	# Overrides opcionales del contrato.
	perfil["piel"] = int(datos.get("piel", base.get("piel", rng.randi_range(0, PIELES.size() - 1))))
	perfil["pelo"] = _resolver_pelo(datos, base, rng)
	perfil["atuendo"] = _resolver_atuendo(datos, base, rng)
	perfil["inferior"] = _resolver_inferior(datos, base, rng)
	perfil["calzado"] = str(datos.get("calzado", base.get("calzado", CALZADOS_IDS[rng.randi_range(0, CALZADOS_IDS.size() - 1)])))
	perfil["barba"] = str(datos.get("barba", base.get("barba", BARBAS[rng.randi_range(0, BARBAS.size() - 1)])))
	perfil["accesorios"] = datos.get("accesorios", base.get("accesorios", _elegir_accesorios(rng)))
	# Escala global derivada de la altura (referencia 1.75 m).
	perfil["escala"] = perfil["altura_m"] / 1.75
	return perfil


static func _resolver_pelo(datos: Dictionary, base: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if datos.has("pelo") and datos.pelo is Dictionary:
		var p: Dictionary = (datos.pelo as Dictionary).duplicate()
		p["estilo"] = str(p.get("estilo", "corto"))
		p["color"] = str(p.get("color", "negro"))
		return p
	var b: Dictionary = base.get("pelo", {})
	return {"estilo": str(b.get("estilo", ESTILOS_PELO[rng.randi_range(0, ESTILOS_PELO.size() - 1)])),
		"color": str(b.get("color", PELOS.keys()[rng.randi_range(0, PELOS.size() - 1)]))}


static func _resolver_atuendo(datos: Dictionary, base: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var colores_extra := [Color("7a4a5a"), Color("4a5a7a"), Color("6a5a3a"), Color("5a4a6a"),
		Color("3a5a5a"), Color("8a6a4a")]
	if datos.has("atuendo") and datos.atuendo is Dictionary:
		var a: Dictionary = (datos.atuendo as Dictionary).duplicate(true)
		a["estilo"] = str(a.get("estilo", "polera"))
		a["manga"] = str(a.get("manga", "corta"))
		return a
	var b: Dictionary = base.get("atuendo", {})
	var estilo := str(b.get("estilo", ESTILOS_ATUENDO[rng.randi_range(0, ESTILOS_ATUENDO.size() - 1)]))
	var manga := str(b.get("manga", MANGAS[rng.randi_range(0, MANGAS.size() - 1)]))
	# Combinaciones coherentes: chaleco/chaqueta => manga larga; polera/polo => corta.
	if estilo in ["chaleco", "chaqueta"]:
		manga = "larga"
	elif estilo in ["polera", "polo"]:
		manga = str(b.get("manga", "corta" if rng.randf() < 0.7 else "larga"))
	var color: Color = b.get("color", colores_extra[rng.randi_range(0, colores_extra.size() - 1)])
	var acento: Color = b.get("acento", color)
	if estilo == "chaleco":
		acento = b.get("acento", Color("d9d2c2"))
	elif estilo == "chaqueta":
		acento = b.get("acento", color.lightened(0.25))
	return {"estilo": estilo, "color": color, "manga": manga, "acento": acento,
		"capucha": bool(b.get("capucha", estilo == "poleron")),
		"bolsillo": bool(b.get("bolsillo", estilo == "poleron")),
		"banda": b.get("banda", Color.TRANSPARENT)}


static func _resolver_inferior(datos: Dictionary, base: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var colores := [Color("2e3440"), Color("3a3f4a"), Color("4a4438"), Color("2e4034"), Color("c9b98f")]
	if datos.has("inferior") and datos.inferior is Dictionary:
		var i: Dictionary = (datos.inferior as Dictionary).duplicate()
		i["estilo"] = str(i.get("estilo", "pantalon"))
		return i
	var b: Dictionary = base.get("inferior", {})
	return {"estilo": str(b.get("estilo", INFERIORES[rng.randi_range(0, INFERIORES.size() - 1)])),
		"color": b.get("color", colores[rng.randi_range(0, colores.size() - 1)])}


static func _elegir_accesorios(rng: RandomNumberGenerator) -> Array:
	var acc: Array = []
	var n := rng.randi_range(0, 2)
	for i in n:
		var a: String = ACCESORIOS[rng.randi_range(1, ACCESORIOS.size() - 1)]
		if not acc.has(a):
			acc.append(a)
	return acc


## Atajos de lectura del perfil.
static func color_piel(perfil: Dictionary) -> Color:
	return PIELES[clampi(int(perfil.get("piel", 0)), 0, PIELES.size() - 1)]


static func color_pelo(perfil: Dictionary) -> Color:
	var p: Dictionary = perfil.get("pelo", {})
	return PELOS.get(str(p.get("color", "negro")), PELOS["negro"])


static func color_calzado(perfil: Dictionary) -> Dictionary:
	return CALZADOS_DEF.get(str(perfil.get("calzado", "zapatilla_blanca")), CALZADOS_DEF["zapatilla_blanca"])


static func multiplicadores(perfil: Dictionary) -> Dictionary:
	var c: Dictionary = CONTEXTURAS[clampi(int(perfil.get("contextura", 1)), 0, CONTEXTURAS.size() - 1)]
	var t: Dictionary = TALLAS[clampi(int(perfil.get("talla", 2)), 0, TALLAS.size() - 1)]
	return {"torso": c.torso, "hombro": c.hombro, "miembro": c.miembro, "cadera": c.cadera,
		"cabeza": t.cabeza, "brazos": t.brazos, "piernas": t.piernas}


static func lista_arquetipos() -> Array:
	return ARQUETIPOS.keys()
