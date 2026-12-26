extends RefCounted
## Generación determinista de variantes y estado de conservación.
## Patrón inspirado en VGVariation / VGDamagePlan (SimpleGodot3DVehicleGen, MIT):
## cada atributo extrae su propio flujo hash(semilla, tipo, clave) para que
## cambiar la condición nunca altere la pintura ni la identidad del vehículo.

const PALETAS := {
	"civil": [
		Color("e4e3dc"),Color("c4c8cb"),Color("92989e"),Color("525860"),
		Color("31353a"),Color("b9aa8d"),Color("8e3430"),Color("9c5236"),
		Color("b58a48"),Color("324d69"),Color("3f6473"),Color("3b5848"),
		Color("5d6548"),Color("84543c")
	],
	"deportivo": [
		Color("2e527a"),Color("9c2e2a"),Color("c99934"),Color("e6e5de"),
		Color("3a3e44"),Color("a84928"),Color("2f5d4b"),Color("5b6f85"),
		Color("7c2c38"),Color("b9bcc0")
	],
	"clasico": [
		Color("7a9488"),Color("5c7c87"),Color("b9aa8d"),Color("a84836"),
		Color("d8cfb8"),Color("6f7a58"),Color("9c8148"),Color("45586b"),
		Color("c2b89e"),Color("7a4938")
	],
	"carga": [
		Color("e6e5df"),Color("cfd2d0"),Color("c4b79e"),Color("839099"),
		Color("7f4438"),Color("4a6278"),Color("9e5430"),Color("c7c0b0")
	],
	"bus": [
		Color("a63632"),Color("2d5a82"),Color("356b58"),Color("2f6069"),
		Color("b07a32"),Color("465375")
	],
	"servicio": [
		Color("e8e7e1"),Color("d98c2e"),Color("c88f2d"),Color("d9a336"),Color("e2e1da")
	],
	"policia": [Color("2d4838"),Color("263a2e")],
	"bomberos": [Color("a32824"),Color("8f2420")],
	"ambulancia": [Color("f0efe9")],
	"escolar": [Color("dfa82f"),Color("d49a24")],
	"taxi": [Color("1d2024")],
	"fija": [Color("e4e3dc")],
}

static func _rng(semilla: int, tipo: int, clave: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(semilla, tipo*97+13, absi(clave.hash())))
	return r

static func resolver(def: Dictionary, semilla: int, overrides := {}) -> Dictionary:
	var r_color := _rng(semilla, def.id, "pintura")
	var r_cond := _rng(semilla, def.id, "condicion")
	var r_acc := _rng(semilla, def.id, "accesorios")
	var r_llanta := _rng(semilla, def.id, "llanta")
	var r_carga := _rng(semilla, def.id, "carga")

	var pal_key: String = def.paleta
	var opciones_color: Array = PALETAS.get(pal_key, PALETAS.civil)
	var pintura: Color = opciones_color[r_color.randi_range(0, opciones_color.size()-1)]
	if pal_key in ["policia","bomberos","ambulancia","escolar","taxi","fija"]:
		pintura = def.color_base
	if overrides.has("color") and overrides.color is Color:
		pintura = overrides.color

	# Condición: 0 Nuevo, 1 Usado, 2 Descuidado, 3 Desgastado.
	var cond := 0
	var rol := r_cond.randf()
	if def.familia in ["emergencias","transporte"]:
		cond = 0 if rol<0.75 else 1
	elif def.familia=="clasicos":
		cond = 0 if rol<0.25 else (1 if rol<0.60 else (2 if rol<0.85 else 3))
	elif def.familia=="deportivos":
		cond = 0 if rol<0.65 else 1
	else:
		cond = 0 if rol<0.40 else (1 if rol<0.78 else (2 if rol<0.94 else 3))
	if overrides.has("condicion"):
		cond = clampi(int(overrides.condicion), 0, 3)

	var desgaste: float = [0.0, 0.16, 0.36, 0.62][cond]
	var llanta: String = def.llanta
	if not def.pesado and llanta in ["acero","aleacion"] and r_llanta.randf()<0.35:
		llanta = "aleacion" if llanta=="acero" else "acero"
	if overrides.has("llanta") and overrides.llanta is String and overrides.llanta!="auto":
		llanta = overrides.llanta

	var acc: Array = []
	for a: String in def.accesorios:
		var poner := true
		if a in ["barras","antivuelco","faldones","scoop"] and not overrides.get("forzar_acc", false):
			poner = r_acc.randf()<0.78
		if overrides.has("accesorios_modo"):
			var modo: int = int(overrides.accesorios_modo) # 0 auto, 1 sin, 2 todos
			if modo==1:
				poner = a in ["baliza_rb","baliza_ambar","letrero"]
			elif modo==2:
				poner = true
		if poner:
			acc.append(a)

	return {
		"id": def.id,
		"semilla": semilla,
		"pintura": pintura,
		"usar_tinte": pal_key not in ["taxi","ambulancia","fija"],
		"condicion": cond,
		"desgaste": desgaste,
		"llanta": llanta,
		"accesorios": acc,
		"variante_carga": r_carga.randi_range(0, 3),
		"anio": r_color.randi_range(int(def.anio_min), int(def.anio_max)),
		"antena": def.forma in ["sedan","hatch","wagon","suv","coupe","pickup","doble_cab","taxi","colectivo"] and r_acc.randf()<0.75 and cond<3,
		"cristal_oscuro": not def.pesado and def.familia!="emergencias" and r_acc.randf()<0.25,
	}

static func clave_cache(def: Dictionary, v: Dictionary) -> String:
	return "%d|%s|%s|%d|%d"%[
		def.id, v.llanta, ",".join(v.accesorios), v.variante_carga, int(v.antena)
	]

static func etiqueta_condicion(cond: int) -> String:
	return ["Nuevo","Usado","Descuidado","Desgastado"][clampi(cond,0,3)]
