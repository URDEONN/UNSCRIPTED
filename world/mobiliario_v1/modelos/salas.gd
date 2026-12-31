extends RefCounted
## Familia SOFÁS Y SILLONES — Sprint 03E. Piloto: sofa_01 en sillas.gd? No:
## sofa_01 vive aquí (salas). Las sillas/sillones de salón también.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## sofa_001 — sofá familiar de 3 plazas (piloto).
static func sofa_001(lod: int, v: int) -> Dictionary:
	return _sofa_base(lod, v, 1.95, 0.88, 0.86, 3, "tapizado")


## sofa_002 — sofá de 2 plazas compacto.
static func sofa_002(lod: int, v: int) -> Dictionary:
	return _sofa_base(lod, v, 1.55, 0.85, 0.84, 2, "tapizado")


## sofa_003 — sofá largo de 4 plazas.
static func sofa_003(lod: int, v: int) -> Dictionary:
	return _sofa_base(lod, v, 2.40, 0.90, 0.88, 4, "tapizado")


## sofa_004 — sofá cama (asiento que se extiende, con respaldo bajo).
static func sofa_004(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 1.90
	var d := 0.90
	var h := 0.82
	for pt in C.puntos_patas(w, d, 0.09):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.14, 0.05, p.pata, lod)
	var base_y := 0.14
	# Base + cojines de asiento más planos (preparados para extender).
	C.cojín(g, Vector3(0, base_y + 0.09, 0), Vector3(w - 0.05, 0.18, d - 0.05), C.osc(p.tela, 0.85), lod, 0.25)
	var n := 3
	var cw := (w - 0.14) / n
	var anclajes := {}
	for i in n:
		var cx := -w * 0.5 + 0.07 + cw * (i + 0.5)
		C.cojín(g, Vector3(cx, base_y + 0.21, -d * 0.10), Vector3(cw - 0.025, 0.11, d * 0.60), p.tela2, lod, 0.38)
		anclajes["asiento_%d" % (i + 1)] = Transform3D(Basis(), Vector3(cx, base_y + 0.27, -d * 0.10))
	# Respaldo bajo + apoyabrazos.
	var rb_z := d * 0.5 - 0.10
	C.respaldo_inclinado(g, Vector3(0, base_y + 0.34, rb_z), Vector3(w - 0.04, 0.40, 0.18), deg_to_rad(-10.0), p.tela, lod)
	for sx in [-1.0, 1.0]:
		var ax: float = sx * (w * 0.5 - 0.09)
		C.cojín(g, Vector3(ax, base_y + 0.24, 0), Vector3(0.18, 0.24, d - 0.04), p.tela, lod, 0.35)
		C.cojín(g, Vector3(ax, base_y + 0.46, d * 0.20), Vector3(0.18, 0.28, 0.20), p.tela, lod, 0.35)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "sillon_convertible"],
		"anclajes": anclajes.merged({"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55))}),
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, base_y + 0.18, d), "transform": Transform3D(Basis(), Vector3(0, (base_y + 0.18) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.38, 0.16), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-10.0)), Vector3(0, base_y + 0.40, rb_z + 0.02))},
		],
		"capacidad": 3, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 65.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 1.0),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 7},
	})


## sofa_esquinero_001 — sofá en L de 2+2 plazas.
static func sofa_esquinero_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 2.30
	var d := 2.30
	var h := 0.86
	# Base en L.
	C.cojín(g, Vector3(-0.30, 0.24, 0.30), Vector3(w * 0.75, 0.20, d * 0.75), C.osc(p.tela, 0.85), lod, 0.25)
	C.cojín(g, Vector3(0.60, 0.24, -0.30), Vector3(w * 0.40, 0.20, d * 0.75), C.osc(p.tela, 0.85), lod, 0.25)
	# Patas solo en las esquinas visibles.
	for pt in [Vector2(-w * 0.35, -d * 0.35), Vector2(w * 0.42, -d * 0.35), Vector2(-w * 0.35, d * 0.35), Vector2(w * 0.42, d * 0.35)]:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.14, 0.05, p.pata, lod)
	# Cojines de asiento en dos brazos.
	var anclajes := {}
	var idx := 1
	for i in 2:
		var cx := -w * 0.30 + i * 0.85
		C.cojín(g, Vector3(cx, 0.38, 0.10), Vector3(0.78, 0.12, 0.85), p.tela2, lod, 0.40)
		anclajes["asiento_%d" % idx] = Transform3D(Basis(), Vector3(cx, 0.45, 0.10))
		idx += 1
	for i in 2:
		var cz := -d * 0.30 + i * 0.85
		C.cojín(g, Vector3(-0.70, 0.38, cz), Vector3(0.85, 0.12, 0.78), p.tela2, lod, 0.40)
		anclajes["asiento_%d" % idx] = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.70, 0.45, cz))
		idx += 1
	# Respaldos en ambos brazos + esquina.
	C.respaldo_inclinado(g, Vector3(-0.30, 0.72, d * 0.42), Vector3(w * 0.75, 0.45, 0.16), deg_to_rad(-8.0), p.tela, lod)
	C.respaldo_inclinado(g, Vector3(-w * 0.42, 0.72, -0.30), Vector3(d * 0.75, 0.45, 0.16), deg_to_rad(8.0), p.tela, lod)
	# Apoyabrazos en las puntas.
	for pos in [Vector3(-w * 0.35, 0.55, 0.30), Vector3(0.60, 0.55, -0.30), Vector3(-w * 0.42, 0.55, -0.30), Vector3(0.42, 0.55, d * 0.42)]:
		C.cojín(g, pos, Vector3(0.18, 0.30, 0.40), p.tela, lod, 0.3)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": anclajes.merged({"acceso": Transform3D(Basis(), Vector3(-0.2, 0, -d * 0.5 - 0.55))}),
		"colisiones": [
			{"forma": "box", "tam": Vector3(w * 0.75, 0.35, d * 0.75), "transform": Transform3D(Basis(), Vector3(-0.30, 0.175, 0.30))},
			{"forma": "box", "tam": Vector3(w * 0.40, 0.35, d * 0.75), "transform": Transform3D(Basis(), Vector3(0.60, 0.175, -0.30))},
			{"forma": "box", "tam": Vector3(w * 0.75, 0.45, 0.16), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(-0.30, 0.72, d * 0.42))},
			{"forma": "box", "tam": Vector3(d * 0.75, 0.45, 0.16), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(8.0)), Vector3(-w * 0.42, 0.72, -0.30))},
		],
		"capacidad": 4, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 95.0,
		"colocacion": "esquina", "espacio_libre": Vector3(2.4, 0, 2.4),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 12},
	})


## sofa_esquinero_002 — sofá en L más compacto (1.8 plazas).
static func sofa_esquinero_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 1.90
	var d := 1.90
	var h := 0.86
	C.cojín(g, Vector3(-0.25, 0.24, 0.25), Vector3(w * 0.70, 0.20, d * 0.70), C.osc(p.tela, 0.85), lod, 0.25)
	C.cojín(g, Vector3(0.50, 0.24, -0.25), Vector3(w * 0.40, 0.20, d * 0.70), C.osc(p.tela, 0.85), lod, 0.25)
	for pt in [Vector2(-w * 0.33, -d * 0.33), Vector2(w * 0.38, -d * 0.33), Vector2(-w * 0.33, d * 0.33), Vector2(w * 0.38, d * 0.33)]:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.14, 0.05, p.pata, lod)
	var anclajes := {}
	for i in 2:
		var cx := -w * 0.25 + i * 0.75
		C.cojín(g, Vector3(cx, 0.38, 0.08), Vector3(0.70, 0.12, 0.75), p.tela2, lod, 0.40)
		anclajes["asiento_%d" % (i + 1)] = Transform3D(Basis(), Vector3(cx, 0.45, 0.08))
	for i in 2:
		var cz := -d * 0.25 + i * 0.75
		C.cojín(g, Vector3(-0.60, 0.38, cz), Vector3(0.75, 0.12, 0.70), p.tela2, lod, 0.40)
		anclajes["asiento_%d" % (i + 3)] = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.60, 0.45, cz))
	C.respaldo_inclinado(g, Vector3(-0.25, 0.72, d * 0.38), Vector3(w * 0.70, 0.45, 0.16), deg_to_rad(-8.0), p.tela, lod)
	C.respaldo_inclinado(g, Vector3(-w * 0.38, 0.72, -0.25), Vector3(d * 0.70, 0.45, 0.16), deg_to_rad(8.0), p.tela, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": anclajes.merged({"acceso": Transform3D(Basis(), Vector3(-0.15, 0, -d * 0.5 - 0.55))}),
		"colisiones": [
			{"forma": "box", "tam": Vector3(w * 0.70, 0.35, d * 0.70), "transform": Transform3D(Basis(), Vector3(-0.25, 0.175, 0.25))},
			{"forma": "box", "tam": Vector3(w * 0.40, 0.35, d * 0.70), "transform": Transform3D(Basis(), Vector3(0.50, 0.175, -0.25))},
		],
		"capacidad": 4, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 80.0,
		"colocacion": "esquina", "espacio_libre": Vector3(2.0, 0, 2.0),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 10},
	})


## sillon_002 — sillón orejero (con orejas altas).
static func sillon_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 0.95
	var d := 0.90
	var h := 1.00
	for pt in C.puntos_patas(w, d, 0.08):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.14, 0.05, p.pata, lod)
	var base_y := 0.14
	C.cojín(g, Vector3(0, base_y + 0.10, 0), Vector3(w - 0.04, 0.20, d - 0.04), C.osc(p.tela, 0.85), lod, 0.28)
	var asiento_z := -d * 0.15
	C.cojín(g, Vector3(0, base_y + 0.23, asiento_z), Vector3(w - 0.10, 0.13, d * 0.55), p.tela2, lod, 0.40)
	# Respaldo alto + orejas laterales.
	var rb_z := d * 0.5 - 0.10
	C.respaldo_inclinado(g, Vector3(0, base_y + 0.50, rb_z), Vector3(w - 0.04, 0.55, 0.20), deg_to_rad(-12.0), p.tela, lod)
	for sx in [-1.0, 1.0]:
		var ax: float = sx * (w * 0.5 - 0.07)
		# Oreja: respaldo lateral alto.
		C.respaldo_inclinado(g, Vector3(ax, base_y + 0.42, -d * 0.05), Vector3(0.16, 0.50, d * 0.85), deg_to_rad(-10.0), p.tela, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, base_y + 0.30, asiento_z)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, base_y + 0.20, d), "transform": Transform3D(Basis(), Vector3(0, (base_y + 0.20) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.50, 0.18), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(0, base_y + 0.55, rb_z + 0.02))},
		],
		"capacidad": 1, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 40.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.8, 0, 0.8),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## futon_001 — futón bajo con base y colchón delgado.
static func futon_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 1.10
	var d := 1.90
	var h := 0.45
	# Base baja + colchón.
	C.caja(g, Vector3(0, 0.10, 0), Vector3(w - 0.04, 0.20, d - 0.04), p.madera, lod, 0.012)
	C.cojín(g, Vector3(0, 0.26, 0), Vector3(w - 0.06, 0.16, d - 0.06), p.tela, lod, 0.3)
	C.cojín(g, Vector3(0, 0.35, -d * 0.35), Vector3(w - 0.08, 0.10, d * 0.30), p.tela2, lod, 0.4)
	# Almohadón.
	g.caja_orientada(Vector3(0, 0.42, -d * 0.42), Vector3(0.45, 0.12, 0.30), Basis(Vector3.RIGHT, deg_to_rad(-15.0)), Color("f0ece2"))
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "acostarse", "dormir"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, 0.34, 0)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.40, -d * 0.35)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, d), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, 0))},
		],
		"capacidad": 1, "soporte": "colchon_bajo", "movilidad": "movil", "masa_kg": 30.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.8, 0, 0.8),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 4},
	})


## butaca_001 — butaca de madera con respaldo curvo.
static func butaca_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.60
	var h := 0.85
	for pt in C.puntos_patas(w, d, 0.06):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.42, 0.04, p.oscuro, lod)
	# Asiento + respaldo (curvo simple con 2 tablillas).
	C.caja(g, Vector3(0, 0.44, 0.02), Vector3(w - 0.08, 0.05, d - 0.10), p.claro, lod, 0.015)
	for i in 3:
		var t := float(i) / 2.0
		var yy := 0.55 + t * 0.30
		var zz := -d * 0.5 + 0.06 + t * 0.10
		C.caja(g, Vector3(0, yy, zz), Vector3(w - 0.12 - t * 0.08, 0.06, 0.025), p.medio, lod, 0.008)
	# Brazos.
	for sx in [-1.0, 1.0]:
		C.caja(g, Vector3(sx * (w * 0.5 - 0.05), 0.62, 0), Vector3(0.06, 0.06, d - 0.12), p.medio, lod, 0.008)
		C.caja(g, Vector3(sx * (w * 0.5 - 0.05), 0.48, 0), Vector3(0.06, 0.20, 0.05), p.oscuro, lod, 0.006)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, 0.47, 0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, d), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, 0))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 14.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.7, 0, 0.7),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## Constructor base de sofá de N plazas.
static func _sofa_base(lod: int, v: int, w: float, d: float, h: float, plazas: int, _tipo: String) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	for pt in C.puntos_patas(w, d, 0.09):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.14, 0.05, p.pata, lod)
	var base_y := 0.14
	C.cojín(g, Vector3(0, base_y + 0.09, 0), Vector3(w - 0.05, 0.18, d - 0.05), C.osc(p.tela, 0.85), lod, 0.28)
	var cw := (w - 0.14) / plazas
	var asiento_z := -d * 0.15
	var asiento_y := base_y + 0.20
	var anclajes := {}
	for i in plazas:
		var cx := -w * 0.5 + 0.07 + cw * (i + 0.5)
		C.cojín(g, Vector3(cx, asiento_y + 0.065, asiento_z), Vector3(cw - 0.025, 0.13, d * 0.58), p.tela2, lod, 0.42)
		anclajes["asiento_%d" % (i + 1)] = Transform3D(Basis(), Vector3(cx, asiento_y + 0.135, asiento_z))
	var rb_z := d * 0.5 - 0.11
	C.respaldo_inclinado(g, Vector3(0, base_y + 0.36, rb_z), Vector3(w - 0.04, 0.50, 0.20), deg_to_rad(-9.0), C.osc(p.tela, 0.9), lod)
	for i in plazas:
		var cx := -w * 0.5 + 0.07 + cw * (i + 0.5)
		var co := Vector3(cx, base_y + 0.40, rb_z - 0.105)
		var b := Basis(Vector3.RIGHT, deg_to_rad(-11.0))
		C.cojín(g, co, Vector3(cw - 0.04, 0.42, 0.13), p.tela2 if i != 1 else C.cla(p.tela2, 0.08), lod, 0.4)
	for sx in [-1.0, 1.0]:
		var ax: float = sx * (w * 0.5 - 0.09)
		C.cojín(g, Vector3(ax, base_y + 0.24, 0), Vector3(0.18, 0.26, d - 0.04), p.tela, lod, 0.35)
		C.cojín(g, Vector3(ax, base_y + 0.52, d * 0.22), Vector3(0.18, 0.34, 0.22), p.tela, lod, 0.35)
	C.caja(g, Vector3(0, base_y + 0.02, -d * 0.5 + 0.03), Vector3(w - 0.10, 0.14, 0.03), C.osc(p.tela, 0.75), lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": anclajes.merged({"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55))}),
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, base_y + 0.18, d), "transform": Transform3D(Basis(), Vector3(0, (base_y + 0.18) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.44, 0.18), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9.0)), Vector3(0, base_y + 0.50, rb_z + 0.02))},
			{"forma": "box", "tam": Vector3(0.18, 0.55, d), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.09, base_y + 0.30, 0))},
			{"forma": "box", "tam": Vector3(0.18, 0.55, d), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.09, base_y + 0.30, 0))},
		],
		"capacidad": plazas, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 25.0 * plazas + 10.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.9),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 8},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
