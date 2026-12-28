extends RefCounted
## Recetas arquitectónicas residenciales deterministas (Sprint 02D-B).
##
## Cada vivienda obtiene una «receta» estable a partir de
## (tipo, variante, id_edificio). Sub-generadores independientes por dominio:
## cambiar el jardín no altera la techumbre y la pintura no mueve la puerta.
## Los colores se eligen por índice de paleta para que la malla pueda
## compartirse entre viviendas con la misma receta (clave de caché).
##
## Familias visuales (compatibles con los tipos R01..R12 existentes):
##   A vivienda social de un piso · B social pareada de dos pisos
##   C casa pareada de villa · D casa ampliada · E clase media
##   F rural zona central · G cabaña del sur · H consolidada

const FAMILIAS := {
	"R01": "G", "R02": "D", "R03": "D", "R04": "H", "R05": "F",
	"R06": "A", "R07": "B", "R08": "E", "R09": "E", "R10": "H",
	"R11": "E", "R12": "E",
}

# Paletas de muro: el alfa del Color elige el material del shader
# (0.9 estuco liso, 0.7 hormigón, 0.3 piedra, 0.2 ladrillo, 0.1 madera).
const MUROS := {
	"A": [
		Color(.78, .76, .68, .9), Color(.72, .80, .78, .9), Color(.80, .72, .62, .9),
		Color(.66, .62, .55, .7), Color(.72, .38, .30, .2), Color(.58, .66, .55, .9),
	],
	"B": [
		Color(.76, .74, .66, .9), Color(.68, .64, .57, .7), Color(.70, .36, .28, .2),
		Color(.80, .78, .72, .9), Color(.62, .68, .62, .9), Color(.74, .70, .60, .9),
	],
	"C": [
		Color(.74, .70, .60, .9), Color(.68, .36, .27, .2), Color(.78, .75, .68, .9),
		Color(.62, .55, .45, .1), Color(.72, .66, .56, .9),
	],
	"D": [
		Color(.70, .36, .27, .2), Color(.76, .72, .62, .9), Color(.58, .50, .40, .1),
		Color(.74, .68, .56, .9), Color(.64, .60, .52, .7), Color(.80, .76, .66, .9),
	],
	"E": [
		Color(.76, .72, .62, .9), Color(.70, .36, .27, .2), Color(.60, .52, .42, .1),
		Color(.74, .74, .70, .9), Color(.66, .68, .64, .7), Color(.72, .62, .48, .9),
	],
	"F": [
		Color(.60, .50, .38, .1), Color(.74, .70, .60, .9), Color(.64, .58, .46, .7),
		Color(.56, .50, .40, .1), Color(.70, .66, .56, .9),
	],
	"G": [
		Color(.52, .40, .28, .1), Color(.60, .46, .32, .1), Color(.66, .52, .36, .1),
		Color(.72, .68, .58, .9), Color(.48, .42, .34, .3),
	],
	"H": [
		Color(.74, .70, .60, .9), Color(.70, .64, .54, .7), Color(.72, .38, .28, .2),
		Color(.66, .58, .46, .1), Color(.78, .74, .66, .9), Color(.58, .56, .50, .7),
	],
}

# Segundo material (ampliaciones, cuerpos añadidos, medianeros).
const MUROS2 := {
	"D": [Color(.76, .72, .62, .9), Color(.60, .52, .42, .1), Color(.64, .60, .52, .7)],
	"H": [Color(.70, .36, .27, .2), Color(.60, .52, .42, .1), Color(.74, .74, .70, .9)],
	"E": [Color(.60, .52, .42, .1), Color(.74, .72, .62, .9)],
}

const TECHOS := {
	# teja (.5), zinc/chapa (.4), losa/hormigón (.7), teja oscura (.5)
	"A": [Color(.50, .30, .24, .5), Color(.38, .40, .40, .4), Color(.45, .33, .28, .5), Color(.42, .42, .40, .4)],
	"B": [Color(.50, .30, .24, .5), Color(.42, .42, .40, .4), Color(.36, .38, .39, .4)],
	"C": [Color(.50, .30, .24, .5), Color(.44, .36, .30, .5), Color(.38, .40, .40, .4)],
	"D": [Color(.50, .30, .24, .5), Color(.44, .36, .30, .5), Color(.38, .40, .40, .4), Color(.46, .40, .32, .5)],
	"E": [Color(.50, .30, .24, .5), Color(.44, .36, .30, .5), Color(.40, .42, .43, .4), Color(.36, .38, .39, .4)],
	"F": [Color(.38, .40, .40, .4), Color(.50, .30, .24, .5), Color(.34, .36, .37, .4)],
	"G": [Color(.50, .30, .24, .5), Color(.42, .42, .40, .4), Color(.44, .36, .30, .5)],
	"H": [Color(.50, .30, .24, .5), Color(.44, .36, .30, .5), Color(.40, .42, .43, .4), Color(.46, .42, .36, .5)],
}

const MARCOS_VENTANA := [
	Color("e8e4da"), Color("d8d4c8"), Color("4a4f52"), Color("6b4a33"), Color("8a8f92"),
]
const VIDRIOS := [
	Color(.22, .29, .30, .6), Color(.26, .30, .30, .6), Color(.20, .27, .29, .6), Color(.24, .28, .26, .6),
]
const PUERTAS := [
	Color(.30, .22, .16, .1), Color(.40, .28, .18, .1), Color(.24, .26, .28, .8), Color(.48, .36, .22, .1),
]
const ZOCALOS := [Color(.48, .445, .39, .3), Color(.55, .50, .42, .7), Color(.42, .38, .32, .3), Color(.50, .34, .26, .2)]
const SENDEROS := [
	Color(.55, .535, .49, .85), # baldosa hormigón
	Color(.62, .53, .38, .8),  # gravilla
	Color(.45, .36, .26, .75), # tierra
	Color(.52, .50, .46, .85), # adoquín
]
const FAROL := Color("ffd9a0")

static func familia(tipo: String) -> String:
	return str(FAMILIAS.get(tipo, ""))

static func es_residencial(tipo: String) -> bool:
	return FAMILIAS.has(tipo)

## Semilla base estable: combina tipo, variante lógica y id de la vivienda.
static func _base(tipo: String, variante: int, id_edificio: int) -> int:
	var h := int(hash("%s|%d|%d" % [tipo, variante, id_edificio]))
	if h == 0:
		h = 0x2545F491
	return h

static func _rng(base: int, dominio: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = base ^ (int(dominio) * 0x9E3779B1 + 0x85EBCA77)
	return r

static func _elegir(r: RandomNumberGenerator, n: int, pesos := []) -> int:
	if pesos.is_empty():
		return r.randi_range(0, n - 1)
	var total := 0.0
	for p: float in pesos:
		total += p
	var tiro := r.randf() * total
	for i in n:
		tiro -= float(pesos[i])
		if tiro <= 0.0:
			return i
	return n - 1

## Resuelve la receta completa de una vivienda. Devuelve {} si el tipo no es residencial.
static func resolver(tipo: String, variante: int, id_edificio: int) -> Dictionary:
	var fam := familia(tipo)
	if fam.is_empty():
		return {}
	var base := _base(tipo, variante, id_edificio)
	var r_vol := _rng(base, 1)   # volumen / materiales
	var r_mat := _rng(base, 2)   # muros y segundo material
	var r_te := _rng(base, 3)    # techumbre
	var r_va := _rng(base, 4)    # vanos (ventanas y puerta)
	var r_ci := _rng(base, 5)    # cierres y portones
	var r_pa := _rng(base, 6)    # patio, jardín y accesorios
	var r_co := _rng(base, 7)    # conservación / época

	# --- Muros ---
	var muro_i := _elegir(r_mat, (MUROS[fam] as Array).size())
	var muro2_i := -1
	if MUROS2.has(fam) and r_mat.randf() < (0.55 if fam in ["D", "H"] else 0.3):
		muro2_i = _elegir(r_mat, (MUROS2[fam] as Array).size())
	# Conservación: tiñe ligeramente el muro (época y mantenimiento).
	var conservacion := r_co.randf()
	var muro: Color = (MUROS[fam] as Array)[muro_i]
	if conservacion > 0.72:
		muro = muro.darkened(0.10 + (conservacion - 0.72) * 0.35)
	elif conservacion < 0.18:
		muro = muro.lightened(0.05)

	# --- Techumbre ---
	var techo_i := _elegir(r_te, (TECHOS[fam] as Array).size())
	var techo_col: Color = (TECHOS[fam] as Array)[techo_i]
	# Forma: 0 dos aguas, 1 cuatro aguas, 2 un agua. No todas aplican a todos.
	var formas := [0, 0, 0, 1]
	if fam in ["A", "B"]:
		formas = [0, 0, 0, 0, 1]
	elif fam == "G":
		formas = [0, 0, 1, 1]
	elif fam == "F":
		formas = [0, 1, 1]
	var forma := int(formas[_elegir(r_te, formas.size())])
	var pendiente := r_te.randf_range(0.82, 1.32)

	# --- Ventanas ---
	# estilo: 0 marco blanco, 1 aluminio, 2 madera, 3 corredera, 4 dividida, 5 protegida
	var estilo_v := _elegir(r_va, 6, [3.0, 2.4, 1.6, 1.8, 1.2, (1.6 if fam in ["A", "B", "D"] else 0.4)])
	var division := _elegir(r_va, 4, [3.5, 2.0, 1.6, 0.7])
	var marco_i := _elegir(r_va, MARCOS_VENTANA.size(), [3.0, 2.4, 1.2, (1.4 if fam in ["F", "G"] else 0.4), 1.2])
	var vidrio_i := _elegir(r_va, VIDRIOS.size())
	var vidrio: Color = VIDRIOS[vidrio_i]
	if conservacion > 0.8:
		vidrio = vidrio.darkened(0.18)

	# --- Puerta ---
	# estilo: 0 madera, 1 metálica, 2 vidrio superior, 3 reforzada
	var estilo_p := _elegir(r_va, 4, [3.2, 1.2, 1.6, (1.0 if fam in ["A", "B"] else 0.3)])
	var puerta_i := _elegir(r_va, PUERTAS.size())
	if estilo_p == 1:
		puerta_i = 2

	# --- Cierres ---
	var cerco := _elegir(r_ci, 8, _pesos_cerco(fam))
	var porton := _elegir(r_ci, 3, [4.0, 1.6, (1.2 if fam in ["E", "H"] else 0.2)])

	# --- Sendero ---
	var sendero := _elegir(r_pa, SENDEROS.size(), _pesos_sendero(fam))

	# --- Jardín y patio ---
	var jardin_nivel := _elegir(r_pa, 5, _pesos_jardin(fam, conservacion))
	var ocupacion := _elegir(r_pa, 8, _pesos_ocupacion(fam))
	var accesorios := 0
	for bit in 12:
		if r_pa.randf() < _prob_acc(fam, bit, ocupacion, conservacion):
			accesorios |= 1 << bit
	var arbol := r_pa.randf() < _prob_arbol(fam, ocupacion)
	var arbustos := 1 + r_pa.randi_range(0, 2) if r_pa.randf() < 0.55 else 0

	# --- Ampliación (casa crecida) ---
	var ampliacion := false
	var prob_amp := 0.0
	match fam:
		"D": prob_amp = 0.62
		"H": prob_amp = 0.55
		"E": prob_amp = 0.22
		"G", "F": prob_amp = 0.08
		_: prob_amp = 0.04
	if tipo != "R07" and r_vol.randf() < prob_amp:
		ampliacion = true

	var rec := {
		"familia": fam,
		"muro_i": muro_i, "muro": muro,
		"muro2_i": muro2_i,
		"muro2": (MUROS2[fam] as Array)[muro2_i] if muro2_i >= 0 and MUROS2.has(fam) else muro,
		"zocalo": ZOCALOS[_elegir(r_mat, ZOCALOS.size())],
		"techo_i": techo_i, "techo_color": techo_col,
		"techo_forma": forma, "techo_pendiente": pendiente,
		"ventana_estilo": estilo_v, "ventana_div": division,
		"ventana_marco_i": marco_i, "ventana_vidrio_i": vidrio_i, "ventana_vidrio": vidrio,
		"puerta_estilo": estilo_p, "puerta_i": puerta_i,
		"cerco": cerco, "porton": porton,
		"sendero": sendero,
		"jardin_nivel": jardin_nivel,
		"ocupacion": ocupacion, "accesorios": accesorios,
		"arbol": arbol, "arbustos": arbustos,
		"ampliacion": ampliacion,
		"antena": r_vol.randf() < _prob_antena(fam),
		"luz_acceso": r_vol.randf() < _prob_luz(fam),
		"conservacion": conservacion,
	}
	rec["clave"] = _clave(rec)
	return rec

static func _pesos_cerco(fam: String) -> Array:
	# 0 reja vertical · 1 madera · 2 murete+reja · 3 seto · 4 reja horizontal
	# 5 malla · 6 cerco rural · 7 pandereta
	match fam:
		"A": return [3.0, 0.4, 0.8, 0.5, 1.6, 0.3, 0.2, 1.4]
		"B": return [3.2, 0.5, 1.0, 0.4, 1.4, 0.3, 0.2, 1.2]
		"C": return [1.6, 1.8, 1.6, 0.3, 1.0, 0.3, 0.2, 0.8]
		"D": return [1.8, 1.6, 1.8, 0.4, 1.0, 0.3, 0.3, 0.8]
		"E": return [2.4, 0.8, 2.0, 0.6, 1.2, 0.4, 0.1, 1.0]
		"F": return [0.6, 2.2, 0.4, 0.2, 0.4, 0.2, 3.2, 0.3]
		"G": return [0.4, 2.8, 0.2, 0.3, 0.3, 0.2, 2.4, 0.2]
		"H": return [1.6, 1.2, 2.2, 0.5, 1.0, 0.3, 0.2, 1.4]
	return [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]

static func _pesos_sendero(fam: String) -> Array:
	match fam:
		"A", "B": return [3.4, 1.6, 0.4, 0.6]
		"C", "D", "E", "H": return [3.0, 1.8, 0.5, 1.0]
		"F": return [1.2, 2.6, 1.8, 0.8]
		"G": return [1.4, 2.2, 1.4, 0.6]
	return [2.0, 2.0, 1.0, 1.0]

static func _pesos_jardin(fam: String, conservacion: float) -> Array:
	var ant := conservacion > 0.7
	match fam:
		"A": return [1.2, 1.6, (1.4 if not ant else 0.8), 0.5, (0.8 if ant else 0.3)]
		"B": return [1.0, 1.8, 1.6, 0.4, (0.7 if ant else 0.3)]
		"C", "D": return [0.8, 1.4, 2.0, 0.5, (0.7 if ant else 0.4)]
		"E", "H": return [0.4, 1.0, 2.2, 0.6, (0.9 if ant else 0.5)]
		"F", "G": return [0.8, 1.6, 1.8, 0.8, 0.6]
	return [1.0, 1.5, 1.5, 0.6, 0.5]

static func _pesos_ocupacion(fam: String) -> Array:
	# 0 minimalista · 1 familiar · 2 jardín · 3 nueva · 4 antigua
	# 5 ampliada · 6 mantenimiento limitado · 7 rural
	match fam:
		"A", "B": return [1.2, 2.2, 0.6, 0.8, 1.4, 0.4, 1.0, 0.2]
		"C", "D": return [0.8, 2.0, 1.0, 0.7, 1.1, 1.6, 0.6, 0.2]
		"E", "H": return [0.5, 2.2, 2.4, 0.9, 0.8, 0.8, 0.4, 0.1]
		"F", "G": return [0.6, 1.6, 1.6, 0.7, 0.9, 0.7, 0.5, 2.4]
	return [1.0, 1.8, 1.4, 0.8, 1.0, 1.0, 0.6, 0.6]

## Probabilidad por bit de accesorios: maceteros, plantas, mesa, tendedero,
## bicicleta, basurero, medidor, número, leñera, bodega, materiales,
## árbol pequeño.
static func _prob_acc(fam: String, bit: int, ocupacion: int, conservacion: float) -> float:
	var base := [
		0.55, 0.45, 0.40, 0.30, 0.22, 0.50, 0.55, 0.45, 0.0, 0.0, 0.0, 0.0,
	]
	# Ajustes por perfil de ocupación.
	match ocupacion:
		0: base = [0.15, 0.10, 0.0, 0.0, 0.0, 0.15, 0.3, 0.2, 0.0, 0.0, 0.0, 0.0]
		1: base = [0.45, 0.30, 0.35, 0.15, 0.15, 0.45, 0.55, 0.45, 0.0, 0.0, 0.0, 0.0]
		2: base = [0.75, 0.70, 0.15, 0.10, 0.10, 0.30, 0.55, 0.35, 0.0, 0.0, 0.0, 0.0]
		3: base = [0.60, 0.45, 0.45, 0.15, 0.20, 0.45, 0.60, 0.60, 0.0, 0.1, 0.0, 0.0]
		4: base = [0.35, 0.25, 0.25, 0.20, 0.12, 0.40, 0.45, 0.30, 0.15, 0.0, 0.15, 0.0]
		5: base = [0.45, 0.30, 0.30, 0.25, 0.20, 0.45, 0.55, 0.45, 0.45, 0.20, 0.20, 0.0]
		6: base = [0.25, 0.15, 0.10, 0.05, 0.05, 0.35, 0.40, 0.25, 0.10, 0.0, 0.30, 0.0]
		7: base = [0.35, 0.20, 0.30, 0.05, 0.30, 0.35, 0.45, 0.25, 0.55, 0.35, 0.15, 0.25]
	# Restricciones por familia.
	if fam in ["F", "G"]:
		base[3] = minf(base[3], 0.08)   # tendedero raro en rural
		base[4] = maxf(base[4], 0.25)   # bicicleta común
	if fam in ["A", "B"]:
		base[8] = minf(base[8], 0.25)   # leñera poco común en social urbana
		base[9] = minf(base[9], 0.15)
	if fam in ["E", "H"]:
		base[8] = maxf(base[8], 0.30)
		base[9] = maxf(base[9], 0.20)
	if conservacion > 0.75:
		base[0] = base[0] * 0.6
		base[1] = base[1] * 0.6
		base[2] = base[2] * 0.8
		base[3] = base[3] * 1.4
		base[11] = base[11] * 0.5
	return clampf(float(base[bit]), 0.0, 0.9)

static func _prob_arbol(fam: String, ocupacion: int) -> float:
	if ocupacion in [0, 4, 6]:
		return 0.08
	match fam:
		"E", "H": return 0.42
		"F", "G": return 0.30
		"C", "D": return 0.28
		_: return 0.16

static func _prob_antena(fam: String) -> float:
	match fam:
		"A", "B": return 0.30
		"E", "H", "C", "D": return 0.45
		"F", "G": return 0.10
	return 0.2

static func _prob_luz(fam: String) -> float:
	match fam:
		"E", "H": return 0.65
		"C", "D": return 0.45
		"A", "B": return 0.30
		"F", "G": return 0.22
	return 0.35

## Clave de caché: deriva de las opciones discretas de la receta, de modo que
## dos viviendas con la misma receta compartan la misma malla.
static func _clave(rec: Dictionary) -> int:
	var k := 0x2F6E2B1
	var partes := [
		int(rec.get("muro_i", 0)), int(rec.get("muro2_i", -1)) + 1,
		int(rec.get("zocalo", Color.BLACK).to_rgba32() & 0xFFFFFF),
		int(rec.get("techo_i", 0)), int(rec.get("techo_forma", 0)),
		roundi(float(rec.get("techo_pendiente", 1.0)) * 20.0),
		int(rec.get("ventana_estilo", 0)), int(rec.get("ventana_div", 0)),
		int(rec.get("ventana_marco_i", 0)), int(rec.get("puerta_estilo", 0)),
		int(rec.get("puerta_i", 0)), int(rec.get("cerco", 0)), int(rec.get("porton", 0)),
		int(rec.get("sendero", 0)), int(rec.get("jardin_nivel", 0)),
		int(rec.get("ocupacion", 0)), int(rec.get("accesorios", 0)),
		int(rec.get("arbol", false)), int(rec.get("arbustos", 0)),
		int(rec.get("ampliacion", false)), int(rec.get("antena", false)),
		int(rec.get("luz_acceso", false)),
	]
	for v: int in partes:
		k = (k * 131 + v) & 0x7FFFFFFF
	return k
