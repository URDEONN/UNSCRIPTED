extends RefCounted
## Generación determinista de identidad visual, variantes y estado de conservación (V2).
## Cada atributo usa su propio flujo RandomNumberGenerator independiente:
## modificar llantas o cristales nunca altera la pintura ni la matrícula del vehículo.

const PALETAS := {
	"civil": [
		Color("ecebe4"), Color("d8dadb"), Color("aeb4b8"), Color("7f878f"),
		Color("4c525a"), Color("2c3036"), Color("9c2e2b"), Color("7a2c2e"),
		Color("b25934"), Color("c4974a"), Color("2a4769"), Color("386178"),
		Color("355748"), Color("586448"), Color("8d7a64"), Color("b8ad96"),
	],
	"deportivo": [
		Color("1f549e"), Color("a82926"), Color("d4a12e"), Color("e8e9e4"),
		Color("242930"), Color("c24c28"), Color("2d614e"), Color("c8ced4"),
		Color("7c2838"), Color("4a6278"),
	],
	"clasico": [
		Color("7a9488"), Color("5c7c87"), Color("c2b498"), Color("a84634"),
		Color("ddd4be"), Color("6c7856"), Color("9f8246"), Color("45586b"),
		Color("8b3c32"), Color("466052"),
	],
	"carga": [
		Color("ebeae3"), Color("cfd2d0"), Color("c4b79e"), Color("7d8b96"),
		Color("824236"), Color("3e5c78"), Color("a6522e"), Color("b8b2a2"),
	],
	"bus": [
		Color("b0322e"), Color("285680"), Color("326856"), Color("2f6069"),
		Color("c28228"), Color("425275"), Color("9e3836"),
	],
	"servicio": [
		Color("ecebe4"), Color("db8b26"), Color("cc922c"), Color("dda532"), Color("e4e3dc"),
	],
	"policia": [Color("264434"), Color("1f372b")],
	"bomberos": [Color("a82420"), Color("921f1c")],
	"ambulancia": [Color("f2f1eb")],
	"escolar": [Color("e2aa2a"), Color("d49a20")],
	"taxi": [Color("1a1d21")],
	"fija": [Color("e4e3dc")],
}

const R34_VARIANTES: Array[String] = ["plateado_franjas", "azul", "negro"]
const LETRAS_PATENTE := "BCDFGHJKLMNPQRSTVWXYZ"
const LLANTAS_CIVIL := ["acero", "tapacubos", "cinco_radios", "seis_radios", "multirradio"]
const LLANTAS_SPORT := ["seis_radios", "cinco_radios", "multirradio", "deportiva"]
const LLANTAS_4X4 := ["todoterreno", "cinco_radios", "acero", "comercial"]
const LLANTAS_COM := ["comercial", "acero", "tapacubos"]


static func _rng(semilla: int, tipo: int, clave: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(semilla, tipo * 97 + 13, absi(clave.hash())))
	return r


static func _generar_matricula(semilla: int, tipo: int) -> Dictionary:
	var r := _rng(semilla, tipo, "matricula")
	var letras := ""
	for _i in 4:
		letras += LETRAS_PATENTE[r.randi_range(0, LETRAS_PATENTE.length() - 1)]
	var num := r.randi_range(10, 99)
	var texto := "%s·%02d" % [letras, num]
	var seed_f := float(r.randi_range(1, 997)) / 997.0
	return {"texto": texto, "seed": seed_f}


static func _resolver_llanta(def: Dictionary, r_llanta: RandomNumberGenerator, overrides: Dictionary) -> String:
	if overrides.has("llanta") and overrides.llanta is String and overrides.llanta != "auto" and overrides.llanta != "":
		var req: String = str(overrides.llanta)
		if req == "aleacion":
			return "cinco_radios"
		if req == "industrial":
			return "pesado"
		return req
	var forma: String = str(def.forma)
	var id: int = int(def.id)
	if id == 14:
		return "seis_radios"
	if bool(def.pesado):
		return "pesado"
	if forma in ["pickup", "doble_cab", "seguridad"] or id in [28, 30, 57]:
		return LLANTAS_4X4[r_llanta.randi_range(0, LLANTAS_4X4.size() - 1)]
	if def.familia == "deportivos" or id in [8, 56, 58]:
		return LLANTAS_SPORT[r_llanta.randi_range(0, LLANTAS_SPORT.size() - 1)]
	if forma in ["van", "ambulancia", "escolar"] or def.uso == "comercial":
		return LLANTAS_COM[r_llanta.randi_range(0, LLANTAS_COM.size() - 1)]
	if def.familia == "clasicos" and id in [53, 54, 55]:
		return "acero" if r_llanta.randf() < 0.6 else "tapacubos"
	if str(def.llanta) == "acero":
		var opts := ["acero", "tapacubos", "cinco_radios"]
		return opts[r_llanta.randi_range(0, opts.size() - 1)]
	return LLANTAS_CIVIL[r_llanta.randi_range(0, LLANTAS_CIVIL.size() - 1)]


static func _es_accesorio_compatible(def: Dictionary, a: String) -> bool:
	var forma: String = str(def.forma)
	var es_comercial: bool = bool(def.pesado) or forma in ["van", "ambulancia", "escolar", "camion_caja", "camion_plat"]
	if a in ["scoop", "faldones", "aleron_dep"] and es_comercial:
		return false
	if a == "barras" and forma in ["coupe", "sedan", "taxi", "colectivo", "patrulla", "pickup", "doble_cab"]:
		return false
	if a == "antivuelco" and not forma in ["pickup", "doble_cab", "seguridad"]:
		return false
	return true


static func resolver(def: Dictionary, semilla: int, overrides := {}) -> Dictionary:
	# Flujos RNG estrictamente independientes por atributo.
	var r_color := _rng(semilla, def.id, "pintura")
	var r_cond := _rng(semilla, def.id, "condicion")
	var r_acc := _rng(semilla, def.id, "accesorios")
	var r_llanta := _rng(semilla, def.id, "llanta")
	var r_carga := _rng(semilla, def.id, "carga")
	var r_anio := _rng(semilla, def.id, "anio")
	var r_antena := _rng(semilla, def.id, "antena")
	var r_cristal := _rng(semilla, def.id, "cristal")
	var r_carr := _rng(semilla, def.id, "carroceria")
	var r_livery := _rng(semilla, def.id, "livery")

	var pal_key: String = str(def.paleta)
	var opciones_color: Array = PALETAS.get(pal_key, PALETAS.civil)
	var pintura: Color = opciones_color[r_color.randi_range(0, opciones_color.size() - 1)]
	var institucional := pal_key in ["policia", "bomberos", "ambulancia", "escolar", "taxi", "fija"]
	if institucional:
		pintura = def.color_base

	# Livery / variante visual especial para Nissan Skyline R34 (ID 14).
	var livery := ""
	if int(def.id) == 14:
		if overrides.has("livery") and str(overrides.livery) in R34_VARIANTES:
			livery = str(overrides.livery)
		else:
			var roll_l := r_livery.randf()
			livery = "plateado_franjas" if roll_l < 0.45 else ("azul" if roll_l < 0.78 else "negro")
		match livery:
			"plateado_franjas":
				pintura = Color("c8ced4")
			"azul":
				pintura = Color("1f549e")
			"negro":
				pintura = Color("22272e")

	if overrides.has("color") and overrides.color is Color:
		pintura = overrides.color

	# Condición: 0 Nuevo, 1 Usado, 2 Descuidado, 3 Desgastado.
	var cond := 0
	var rol := r_cond.randf()
	if def.familia in ["emergencias", "transporte"]:
		cond = 0 if rol < 0.78 else 1
	elif def.familia == "clasicos":
		cond = 0 if rol < 0.25 else (1 if rol < 0.58 else (2 if rol < 0.84 else 3))
	elif def.familia == "deportivos":
		cond = 0 if rol < 0.68 else 1
	else:
		cond = 0 if rol < 0.42 else (1 if rol < 0.78 else (2 if rol < 0.94 else 3))
	if overrides.has("condicion"):
		cond = clampi(int(overrides.condicion), 0, 3)

	var desgaste: float = [0.0, 0.16, 0.36, 0.64][cond]
	var acabado: float = 0.62 if def.familia == "deportivos" or int(def.id) in [8, 56, 58] else (0.34 if not bool(def.pesado) else 0.18)
	if int(def.id) == 14:
		acabado = 0.68
	if cond >= 2:
		acabado *= 0.65

	var llanta := _resolver_llanta(def, r_llanta, overrides)

	var acc: Array[String] = []
	for a: String in def.accesorios:
		if not _es_accesorio_compatible(def, a):
			continue
		var poner := true
		if a in ["barras", "antivuelco", "faldones", "scoop", "snorkel", "repuesto"] and not overrides.get("forzar_acc", false):
			poner = r_acc.randf() < 0.75
		if overrides.has("accesorios_modo"):
			var modo: int = int(overrides.accesorios_modo)
			if modo == 1:
				poner = a in ["baliza_rb", "baliza_ambar", "letrero"]
			elif modo == 2:
				poner = true
		if poner:
			acc.append(a)

	# Accesorios opcionales adicionales por compatibilidad real en Chile.
	var forma: String = str(def.forma)
	var modo_acc: int = int(overrides.get("accesorios_modo", 0))
	if modo_acc != 1:
		if forma in ["pickup", "doble_cab"] and not "caja_herr" in acc and (modo_acc == 2 or r_acc.randf() < 0.35):
			acc.append("caja_herr")
		if forma in ["pickup", "doble_cab", "suv"] and not "estribos" in acc and (modo_acc == 2 or r_acc.randf() < 0.48):
			acc.append("estribos")
		if forma in ["hatch", "wagon", "suv"] and not "barras" in acc and (modo_acc == 2 or (def.id in [2, 6, 7, 31] and r_acc.randf() < 0.30)):
			acc.append("barras")
		if forma == "pickup" or forma == "doble_cab":
			if not "antivuelco" in acc and (modo_acc == 2 or r_acc.randf() < 0.45):
				acc.append("antivuelco")
	acc.sort()

	var anio: int = r_anio.randi_range(int(def.anio_min), int(def.anio_max))
	var gen: int = 0 if anio < 2001 else (1 if anio < 2013 else 2)
	var var_carr: int = r_carr.randi_range(0, 2)
	var antena: bool = forma in ["sedan", "hatch", "wagon", "suv", "coupe", "pickup", "doble_cab", "taxi", "colectivo"] and r_antena.randf() < 0.72 and cond < 3
	var cristal_oscuro: bool = not bool(def.pesado) and def.familia != "emergencias" and r_cristal.randf() < 0.30
	var polarizado: float = (0.72 if cristal_oscuro else 0.08)
	if overrides.has("polarizado"):
		polarizado = clampf(float(overrides.polarizado), 0.0, 1.0)
		cristal_oscuro = polarizado > 0.45

	var mat_info := _generar_matricula(semilla, def.id)
	var usar_tinte: bool = (not institucional) and (int(def.id) != 14 or overrides.has("color"))

	return {
		"id": int(def.id),
		"semilla": semilla,
		"pintura": pintura,
		"usar_tinte": usar_tinte,
		"condicion": cond,
		"desgaste": desgaste,
		"acabado": acabado,
		"llanta": llanta,
		"accesorios": acc,
		"variante_carga": r_carga.randi_range(0, 3),
		"anio": anio,
		"generacion": gen,
		"variante_carroceria": var_carr,
		"livery": livery,
		"antena": antena,
		"cristal_oscuro": cristal_oscuro,
		"polarizado": polarizado,
		"matricula_texto": mat_info.texto,
		"matricula_seed": mat_info.seed,
	}


## Clave geométrica de caché: incluye TODOS los factores que alteran vértices/topología,
## excluye parámetros por instancia (pintura, desgaste, acabado, polarizado, matricula_seed).
static func clave_cache(def: Dictionary, v: Dictionary, lod := 0) -> String:
	return "%d|l%d|%s|g%d|c%d|%s|k%d|a%d|%s" % [
		int(def.id),
		clampi(lod, 0, 2),
		str(v.llanta),
		int(v.get("generacion", 1)),
		int(v.get("variante_carroceria", 0)),
		",".join(v.accesorios),
		int(v.variante_carga),
		int(v.antena),
		str(v.get("livery", "")),
	]


static func etiqueta_condicion(cond: int) -> String:
	return ["Nuevo", "Usado", "Descuidado", "Desgastado"][clampi(cond, 0, 3)]
