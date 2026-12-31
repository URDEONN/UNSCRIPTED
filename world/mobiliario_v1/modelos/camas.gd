extends RefCounted
## Familia CAMAS — Sprint 03E. Piloto: cama_simple_01 (1 plaza chilena).

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## cama_simple_01 — cama de una plaza con cabecera, colchón, almohada y manta.
## Huella ~0.95x2.05, cabecera a ~0.95 m.
static func cama_simple_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.95
	var l := 2.05
	var h_cama := 0.42
	# Estructura: zócalo + cabecera + pie.
	var z_head := l * 0.5
	var z_foot := -l * 0.5
	# Patas / zócalo bajo el marco.
	var pts := C.puntos_patas(w, l, 0.08)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.10, 0.05, p.oscuro, lod)
	# Base del somier (marco).
	var marco_y := 0.10
	C.caja(g, Vector3(0, marco_y + 0.05, 0), Vector3(w - 0.04, 0.10, l - 0.04), p.medio, lod, 0.015)
	# Cabecera: panel con marco (alta, ~0.92 m).
	var cab_w := w - 0.02
	var cab_h := 0.74
	var cab_y := marco_y + 0.05 + cab_h * 0.5 + 0.04
	C.caja(g, Vector3(0, cab_y, z_head - 0.02), Vector3(cab_w, cab_h, 0.05), p.oscuro, lod, 0.015)
	# Panel central de la cabecera (diseño).
	C.caja(g, Vector3(0, cab_y, z_head - 0.048), Vector3(cab_w - 0.10, cab_h - 0.14, 0.018), p.claro, lod, 0.008)
	# Pie de cama bajo.
	C.caja(g, Vector3(0, marco_y + 0.05 + 0.18, z_foot + 0.03), Vector3(w - 0.10, 0.36, 0.05), p.oscuro, lod, 0.012)
	# Somier: manta de tela (parte visible bajo el colchón).
	var somier_y := marco_y + 0.115
	C.cojín(g, Vector3(0, somier_y + 0.02, 0), Vector3(w - 0.06, 0.04, l - 0.08), Color("6a6a62"), lod, 0.2)
	# Colchón: caja biselada grande.
	var mat_y := somier_y + 0.06
	var mat_tam := Vector3(w - 0.10, 0.20, l - 0.18)
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.10, -0.02), mat_tam, 0.05, Color("e8e4da"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.10, -0.02), mat_tam, Color("e8e4da"), lod)
	# Sábana: borde superior de tela clara.
	C.caja(g, Vector3(0, mat_y + 0.205, -0.02), Vector3(w - 0.14, 0.015, l - 0.24), Color("d8d2c4"), lod, 0.006)
	# Almohada: caja redondeada inclinada leve.
	var alm_c := Vector3(0, mat_y + 0.235, z_head - 0.30)
	var b_alm := Basis(Vector3.RIGHT, deg_to_rad(-6.0))
	g.caja_orientada(alm_c, Vector3(0.55, 0.11, 0.34), b_alm, Color("f0ece2"))
	# Manta: cubre la mitad inferior del colchón con color distinto.
	var mant_y := mat_y + 0.215
	var mant_l := l * 0.52
	var mant_c := Vector3(0, mant_y, z_foot + mant_l * 0.5 + 0.06)
	C.cojín(g, mant_c, Vector3(w - 0.11, 0.045, mant_l), Color("8a6a58"), lod, 0.25)
	# Doblez de la manta (borde superior más grueso).
	C.caja(g, Vector3(0, mant_y + 0.005, mant_c.z - mant_l * 0.5 + 0.01), Vector3(w - 0.12, 0.06, 0.05), C.cla(Color("8a6a58"), 0.1), lod, 0.015)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 0.93, l), "huella_xz": Vector2(w, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, mat_y + 0.22, -0.05)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h_cama + 0.05, l), "transform": Transform3D(Basis(), Vector3(0, (h_cama + 0.05) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.75, 0.06), "transform": Transform3D(Basis(), Vector3(0, 0.62, z_head - 0.02))},
		],
		"capacidad": 1, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 45.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## cama_doble_01 — cama matrimonial 1.4x2.0 con cabecera tapizada.
static func cama_doble_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.40
	var l := 2.00
	var pts := C.puntos_patas(w, l, 0.10)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.12, 0.06, p.oscuro, lod)
	C.caja(g, Vector3(0, 0.17, 0), Vector3(w - 0.03, 0.10, l - 0.03), p.medio, lod, 0.015)
	# Cabecera tapizada alta.
	var z_head := l * 0.5
	C.respaldo_inclinado(g, Vector3(0, 0.62, z_head - 0.06), Vector3(w - 0.02, 0.85, 0.14), deg_to_rad(-6.0), p.tela, lod)
	# Colchón + sábana + 2 almohadas + manta central.
	var mat_y := 0.26
	var mat_tam := Vector3(w - 0.08, 0.22, l - 0.16)
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.11, -0.02), mat_tam, 0.05, Color("ece8de"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.11, -0.02), mat_tam, Color("ece8de"), lod)
	C.caja(g, Vector3(0, mat_y + 0.225, -0.02), Vector3(w - 0.12, 0.012, l - 0.22), Color("ddd6c8"), lod, 0.005)
	for sx in [-1.0, 1.0]:
		var alm_c := Vector3(sx * w * 0.25, mat_y + 0.26, z_head - 0.28)
		g.caja_orientada(alm_c, Vector3(0.50, 0.11, 0.32), Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Color("f2eee4"))
	# Manta dividida en dos paños con costura central.
	var mant_l := l * 0.50
	for sx in [-1.0, 1.0]:
		var mc := Vector3(sx * (w * 0.25 - 0.01), mat_y + 0.235, -l * 0.5 + mant_l * 0.5 + 0.05)
		C.cojín(g, mc, Vector3(w * 0.5 - 0.02, 0.05, mant_l), p.tela2, lod, 0.22)
	C.caja(g, Vector3(0, mat_y + 0.24, -0.45), Vector3(0.03, 0.055, mant_l), C.cla(p.tela, 0.15), lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.05, l), "huella_xz": Vector2(w, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir"],
		"anclajes": {
			"acostarse_izq": Transform3D(Basis(), Vector3(-w * 0.25, mat_y + 0.23, -0.05)),
			"acostarse_der": Transform3D(Basis(), Vector3(w * 0.25, mat_y + 0.23, -0.05)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.62, l), "transform": Transform3D(Basis(), Vector3(0, 0.31, 0))},
		],
		"capacidad": 2, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 70.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## cama_camarote_01 — litera: dos plazas superpuestas con escalera.
static func cama_camarote_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.95
	var l := 2.05
	var nivel := 1.05
	# Estructura: 4 postes + largueros.
	var xs := [-w * 0.5 + 0.04, w * 0.5 - 0.04]
	var zs := [-l * 0.5 + 0.04, l * 0.5 - 0.04]
	for x in xs:
		for z in zs:
			C.pata_cuadrada(g, x, z, 0.0, nivel + 0.42, 0.05, p.oscuro, lod)
	for y in [0.30, nivel + 0.30]:
		C.caja(g, Vector3(0, y, zs[0] - 0.02), Vector3(w - 0.06, 0.06, 0.04), p.medio, lod, 0.01)
		C.caja(g, Vector3(0, y, zs[1] + 0.02), Vector3(w - 0.06, 0.06, 0.04), p.medio, lod, 0.01)
		C.caja(g, Vector3(xs[0] - 0.02, y, 0), Vector3(0.04, 0.06, l - 0.06), p.medio, lod, 0.01)
		C.caja(g, Vector3(xs[1] + 0.02, y, 0), Vector3(0.04, 0.06, l - 0.06), p.medio, lod, 0.01)
	# Dos colchones (inferior y superior).
	for nivel_i in 2:
		var base_y: float = 0.30 if nivel_i == 0 else nivel + 0.30
		var mat_c := Vector3(0, base_y + 0.10, -0.02)
		var mat_tam := Vector3(w - 0.12, 0.18, l - 0.14)
		if lod == 0:
			g.caja_biselada(mat_c, mat_tam, 0.04, Color("e8e4da"))
		else:
			C.caja(g, mat_c, mat_tam, Color("e8e4da"), lod)
		C.caja(g, Vector3(0, base_y + 0.20, -0.02), Vector3(w - 0.16, 0.015, l - 0.20), Color("d8d2c4"), lod, 0.005)
		# Almohada pequeña por nivel.
		g.caja_orientada(Vector3(0, base_y + 0.235, l * 0.5 - 0.30), Vector3(0.42, 0.09, 0.28), Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Color("f0ece2"))
	# Barandas del nivel superior (3 lados, frente libre para subir).
	var rb_y := nivel + 0.42
	for z in [zs[0] - 0.01, zs[1] + 0.01]:
		C.caja(g, Vector3(0, rb_y + 0.14, z), Vector3(w - 0.04, 0.05, 0.03), p.medio, lod, 0.008)
		C.caja(g, Vector3(0, rb_y + 0.32, z), Vector3(w - 0.04, 0.05, 0.03), p.medio, lod, 0.008)
		C.caja(g, Vector3(0, rb_y + 0.23, z), Vector3(w - 0.04, 0.035, 0.02), p.oscuro, lod, 0.006)
	for x in xs:
		C.caja(g, Vector3(x + (0.02 if x < 0 else -0.02), rb_y + 0.23, 0), Vector3(0.03, 0.05, l - 0.04), p.medio, lod, 0.008)
	# Escalera inclinada al frente (-Z).
	var n_pel := 6
	for i in n_pel:
		var t := float(i) / float(n_pel - 1)
		var yy := 0.30 + t * (nivel + 0.30 - 0.30)
		var zz := -l * 0.5 - 0.04 - t * 0.48
		C.caja(g, Vector3(0, yy, zz), Vector3(0.40, 0.03, 0.16), p.medio, lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, nivel + 0.80, l + 0.65), "huella_xz": Vector2(w, l + 0.65),
		"categoria": "cama", "interacciones": ["acostarse", "dormir", "subir"],
		"anclajes": {
			"acostarse_inf": Transform3D(Basis(), Vector3(0, 0.55, -0.05)),
			"acostarse_sup": Transform3D(Basis(), Vector3(0, nivel + 0.55, -0.05)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.65)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.35, l), "transform": Transform3D(Basis(), Vector3(0, 0.175, 0))},
			{"forma": "box", "tam": Vector3(w, 0.35, l), "transform": Transform3D(Basis(), Vector3(0, nivel + 0.475, 0))},
			{"forma": "box", "tam": Vector3(0.4, nivel + 0.3, 0.6), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(35)), Vector3(0, (nivel + 0.3) * 0.5, -l * 0.5 - 0.30))},
		],
		"capacidad": 2, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 55.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.9),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 8},
	})


## cama_nido_01 — cama nido: cama baja + cajón sofa-cama.
static func cama_nido_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.0
	var l := 2.0
	# Estructura baja + cajón frontal con asiento convertible.
	var pts := C.puntos_patas(w, l, 0.09)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.16, 0.05, p.oscuro, lod)
	C.caja(g, Vector3(0, 0.21, 0.05), Vector3(w - 0.04, 0.10, l - 0.08), p.medio, lod, 0.015)
	# Cajón frontal (asiento extraíble).
	C.caja(g, Vector3(0, 0.58, -l * 0.5 + 0.28), Vector3(w - 0.12, 0.16, 0.55), C.cla(p.tela, -0.05), lod, 0.02)
	C.tirador_barra(g, Vector3(0, 0.36, -l * 0.5), Vector3.RIGHT, 0.14, p.oscuro, lod)
	# Colchón + almohada + manta (reutiliza silueta de simple). El colchón
	# termina antes del pie para dejar libre el cajón convertible.
	var mat_y := 0.30
	var mat_tam := Vector3(w - 0.08, 0.20, l - 0.65)
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.10, 0.28), mat_tam, 0.045, Color("e8e4da"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.10, 0.28), mat_tam, Color("e8e4da"), lod)
	g.caja_orientada(Vector3(0, mat_y + 0.23, l * 0.5 - 0.28), Vector3(0.50, 0.10, 0.32), Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Color("f0ece2"))
	C.cojín(g, Vector3(0, mat_y + 0.215, -0.05), Vector3(w - 0.12, 0.05, 0.70), p.tela2, lod, 0.22)
	# Cabecera baja.
	C.caja(g, Vector3(0, 0.58, l * 0.5 - 0.03), Vector3(w - 0.06, 0.52, 0.05), p.oscuro, lod, 0.015)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 0.85, l), "huella_xz": Vector2(w, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir", "sillon_convertible"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, mat_y + 0.21, 0.0)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.42, -l * 0.5 + 0.28)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.50)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.50, l), "transform": Transform3D(Basis(), Vector3(0, 0.25, 0))},
		],
		"capacidad": 2, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 60.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## cama_simple_002 — cama de una plaza con 2 cajones al pie (con almacenaje).
static func cama_simple_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.95
	var l := 2.05
	var z_head := l * 0.5
	var pts := C.puntos_patas(w, l, 0.08)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.10, 0.05, p.oscuro, lod)
	C.caja(g, Vector3(0, 0.17, 0), Vector3(w - 0.04, 0.10, l - 0.04), p.medio, lod, 0.015)
	# Cabecera con panel central.
	C.caja(g, Vector3(0, 0.64, z_head - 0.02), Vector3(w - 0.02, 0.58, 0.05), p.oscuro, lod, 0.015)
	C.caja(g, Vector3(0, 0.64, z_head - 0.048), Vector3(w - 0.12, 0.44, 0.018), p.claro, lod, 0.008)
	# Baulera: frente con 2 cajones (pie de cama).
	var z_foot := -l * 0.5 + 0.06
	C.caja(g, Vector3(0, 0.28, z_foot + 0.28), Vector3(w - 0.06, 0.28, 0.55), p.medio, lod, 0.015)
	for i in 2:
		var cy := 0.36 + i * 0.14
		C.cajón(g, Vector3(0, cy, z_foot - 0.005), w - 0.16, 0.11, 0.015, p.claro, p.oscuro, lod)
	# Colchón + sábana + almohada + manta.
	var mat_y := 0.30
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.10, -0.05), Vector3(w - 0.10, 0.20, l - 0.20), 0.05, Color("e8e4da"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.10, -0.05), Vector3(w - 0.10, 0.20, l - 0.20), Color("e8e4da"), lod)
	C.caja(g, Vector3(0, mat_y + 0.205, -0.05), Vector3(w - 0.14, 0.015, l - 0.26), Color("d8d2c4"), lod, 0.006)
	g.caja_orientada(Vector3(0, mat_y + 0.235, z_head - 0.30), Vector3(0.55, 0.11, 0.34), Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Color("f0ece2"))
	C.cojín(g, Vector3(0, mat_y + 0.215, -l * 0.5 + 0.52), Vector3(w - 0.12, 0.05, 0.95), p.tela2, lod, 0.25)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 0.95, l), "huella_xz": Vector2(w, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, mat_y + 0.21, -0.05)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.95, l), "transform": Transform3D(Basis(), Vector3(0, 0.475, 0))},
		],
		"capacidad": 1, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 55.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 8},
	})


## cama_simple_003 — cama de una plaza con velador integrado.
static func cama_simple_003(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.95
	var l := 2.05
	var z_head := l * 0.5
	var pts := C.puntos_patas(w + 0.35, l, 0.08)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.10, 0.05, p.oscuro, lod)
	# Mesa lateral integrada a la derecha (+X).
	var mx := w * 0.5 + 0.18
	C.caja(g, Vector3(mx, 0.52, z_head - 0.28), Vector3(0.34, 0.04, 0.40), p.claro, lod, 0.012)
	C.caja(g, Vector3(mx, 0.30, z_head - 0.28), Vector3(0.04, 0.44, 0.04), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(mx, 0.30, z_head - 0.44), Vector3(0.30, 0.44, 0.04), p.oscuro, lod, 0.006)
	# Tablero principal.
	C.caja(g, Vector3(-0.05, 0.17, 0), Vector3(w - 0.03, 0.10, l - 0.03), p.medio, lod, 0.015)
	C.caja(g, Vector3(0, 0.64, z_head - 0.02), Vector3(w - 0.02, 0.58, 0.05), p.oscuro, lod, 0.015)
	C.caja(g, Vector3(0, 0.64, z_head - 0.048), Vector3(w - 0.12, 0.44, 0.018), p.claro, lod, 0.008)
	var mat_y := 0.30
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.10, -0.02), Vector3(w - 0.10, 0.20, l - 0.20), 0.05, Color("e8e4da"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.10, -0.02), Vector3(w - 0.10, 0.20, l - 0.20), Color("e8e4da"), lod)
	g.caja_orientada(Vector3(0, mat_y + 0.235, z_head - 0.30), Vector3(0.55, 0.11, 0.34), Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Color("f0ece2"))
	C.cojín(g, Vector3(0, mat_y + 0.215, -l * 0.5 + 0.50), Vector3(w - 0.12, 0.05, 0.95), p.tela2, lod, 0.25)
	return _spec(g, {
		"dimensiones_m": Vector3(1.42, 0.95, l), "huella_xz": Vector2(1.42, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, mat_y + 0.21, -0.02)),
			"superficie": Transform3D(Basis(), Vector3(mx, 0.55, z_head - 0.28)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(1.30, 0.95, l), "transform": Transform3D(Basis(), Vector3(0.075, 0.475, 0))},
			{"forma": "box", "tam": Vector3(0.34, 0.55, 0.40), "transform": Transform3D(Basis(), Vector3(mx, 0.30, z_head - 0.28))},
		],
		"capacidad": 1, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 55.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 8},
	})


## cama_doble_002 — cama matrimonial con cabecera de listones verticales.
static func cama_doble_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.40
	var l := 2.00
	var z_head := l * 0.5
	for pt in C.puntos_patas(w, l, 0.10):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.12, 0.06, p.oscuro, lod)
	C.caja(g, Vector3(0, 0.17, 0), Vector3(w - 0.03, 0.10, l - 0.03), p.medio, lod, 0.015)
	# Cabecera de listones verticales (estilo nórdico, ~1.05 m).
	C.caja(g, Vector3(0, 0.66, z_head - 0.06), Vector3(w - 0.02, 0.78, 0.04), p.oscuro, lod, 0.01)
	for i in 7:
		var x := -w * 0.5 + 0.15 + i * (w - 0.30) / 6.0
		C.caja(g, Vector3(x, 0.68, z_head - 0.095), Vector3(0.07, 0.68, 0.025), p.claro, lod, 0.006)
	var mat_y := 0.30
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.11, -0.02), Vector3(w - 0.08, 0.22, l - 0.16), 0.05, Color("ece8de"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.11, -0.02), Vector3(w - 0.08, 0.22, l - 0.16), Color("ece8de"), lod)
	for sx in [-1.0, 1.0]:
		g.caja_orientada(Vector3(sx * w * 0.25, mat_y + 0.26, z_head - 0.28), Vector3(0.50, 0.11, 0.32), Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Color("f2eee4"))
	C.cojín(g, Vector3(0, mat_y + 0.235, -l * 0.5 + 0.45), Vector3(w - 0.14, 0.05, 0.85), p.tela2, lod, 0.25)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.05, l), "huella_xz": Vector2(w, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir"],
		"anclajes": {
			"acostarse_izq": Transform3D(Basis(), Vector3(-w * 0.25, mat_y + 0.23, -0.02)),
			"acostarse_der": Transform3D(Basis(), Vector3(w * 0.25, mat_y + 0.23, -0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 1.05, l), "transform": Transform3D(Basis(), Vector3(0, 0.525, 0))},
		],
		"capacidad": 2, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 75.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 10},
	})


## cama_doble_003 — cama matrimonial con baulera de 3 cajones al pie.
static func cama_doble_003(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.40
	var l := 2.00
	var z_head := l * 0.5
	for pt in C.puntos_patas(w, l, 0.10):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.12, 0.06, p.oscuro, lod)
	C.caja(g, Vector3(0, 0.17, 0), Vector3(w - 0.03, 0.10, l - 0.03), p.medio, lod, 0.015)
	# Baulera: panel al pie con 3 cajones horizontales.
	var z_foot := -l * 0.5 + 0.04
	C.caja(g, Vector3(0, 0.55, z_foot + 0.16), Vector3(w - 0.04, 0.90, 0.32), p.medio, lod, 0.015)
	for i in 3:
		var cy := 0.30 + i * 0.22
		C.cajón(g, Vector3(0, cy, z_foot - 0.005), w - 0.14, 0.17, 0.015, p.claro, p.oscuro, lod)
	# Cabecera tapizada.
	C.respaldo_inclinado(g, Vector3(0, 0.62, z_head - 0.06), Vector3(w - 0.02, 0.80, 0.14), deg_to_rad(-6.0), p.tela, lod)
	var mat_y := 0.32
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.11, -0.05), Vector3(w - 0.08, 0.22, l - 0.22), 0.05, Color("ece8de"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.11, -0.05), Vector3(w - 0.08, 0.22, l - 0.22), Color("ece8de"), lod)
	for sx in [-1.0, 1.0]:
		g.caja_orientada(Vector3(sx * w * 0.25, mat_y + 0.26, z_head - 0.30), Vector3(0.50, 0.11, 0.32), Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Color("f2eee4"))
	C.cojín(g, Vector3(0, mat_y + 0.235, -l * 0.5 + 0.55), Vector3(w - 0.14, 0.05, 0.85), p.tela2, lod, 0.25)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.05, l), "huella_xz": Vector2(w, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir", "abrir_cajon"],
		"anclajes": {
			"acostarse_izq": Transform3D(Basis(), Vector3(-w * 0.25, mat_y + 0.23, -0.05)),
			"acostarse_der": Transform3D(Basis(), Vector3(w * 0.25, mat_y + 0.23, -0.05)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 1.05, l), "transform": Transform3D(Basis(), Vector3(0, 0.525, 0))},
		],
		"capacidad": 2, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 85.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 10},
	})


## cama_camarote_002 — litera con escalera lateral y baranda completa.
static func cama_camarote_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.95
	var l := 2.00
	var nivel := 1.10
	var xs := [-w * 0.5 + 0.04, w * 0.5 - 0.04]
	var zs := [-l * 0.5 + 0.04, l * 0.5 - 0.04]
	for x in xs:
		for z in zs:
			C.pata_cuadrada(g, x, z, 0.0, nivel + 0.40, 0.05, p.oscuro, lod)
	for y in [0.30, nivel + 0.30]:
		for z in zs:
			C.caja(g, Vector3(0, y, z), Vector3(w - 0.06, 0.06, 0.05), p.medio, lod, 0.01)
		for x in xs:
			C.caja(g, Vector3(x, y, 0), Vector3(0.05, 0.06, l - 0.06), p.medio, lod, 0.01)
	for nivel_i in 2:
		var base_y: float = 0.30 if nivel_i == 0 else nivel + 0.30
		var mat_c := Vector3(0, base_y + 0.09, -0.02)
		var mat_tam := Vector3(w - 0.12, 0.18, l - 0.14)
		if lod == 0:
			g.caja_biselada(mat_c, mat_tam, 0.04, Color("e8e4da"))
		else:
			C.caja(g, mat_c, mat_tam, Color("e8e4da"), lod)
		g.caja_orientada(Vector3(0, base_y + 0.21, l * 0.5 - 0.30), Vector3(0.42, 0.09, 0.28), Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Color("f0ece2"))
		if nivel_i == 1:
			# Baranda completa en el nivel superior.
			var rb_y := nivel + 0.46
			for z in zs:
				C.caja(g, Vector3(0, rb_y + 0.19, z), Vector3(w - 0.04, 0.04, 0.03), p.medio, lod, 0.008)
				for x in xs:
					C.caja(g, Vector3(x, rb_y + 0.10, z), Vector3(0.03, 0.20, 0.03), p.medio, lod, 0.006)
			for x in xs:
				C.caja(g, Vector3(x, rb_y + 0.19, 0), Vector3(0.03, 0.04, l - 0.04), p.medio, lod, 0.008)
				C.caja(g, Vector3(x, rb_y + 0.10, 0), Vector3(0.03, 0.20, 0.03), p.medio, lod, 0.006)
	# Escalera lateral (+X) con 6 peldaños.
	for i in 6:
		var t := float(i) / 5.0
		var yy := 0.30 + t * nivel
		var xx := w * 0.5 + 0.10 + t * 0.45
		C.caja(g, Vector3(xx, yy, l * 0.5 - 0.15), Vector3(0.42, 0.03, 0.16), p.medio, lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(1.70, 1.77, 1.97), "huella_xz": Vector2(1.70, 1.97),
		"categoria": "cama", "interacciones": ["acostarse", "dormir", "subir"],
		"anclajes": {
			"acostarse_inf": Transform3D(Basis(), Vector3(0, 0.55, -0.05)),
			"acostarse_sup": Transform3D(Basis(), Vector3(0, nivel + 0.55, -0.05)),
			"acceso": Transform3D(Basis(), Vector3(1.30, 0, l * 0.5 - 0.15)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.35, l), "transform": Transform3D(Basis(), Vector3(0, 0.175, 0))},
			{"forma": "box", "tam": Vector3(w, 0.35, l), "transform": Transform3D(Basis(), Vector3(0, nivel + 0.475, 0))},
			{"forma": "box", "tam": Vector3(0.45, nivel, 0.5), "transform": Transform3D(Basis(Vector3.BACK, deg_to_rad(-35)), Vector3(w * 0.5 + 0.25, nivel * 0.5, l * 0.5 - 0.15))},
		],
		"capacidad": 2, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 65.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 9},
	})


## cama_madera_001 — cama de madera maciza rústica (estilo chileno).
static func cama_madera_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.40
	var l := 2.00
	var z_head := l * 0.5
	# Cabecera alta de tablas horizontales.
	C.caja(g, Vector3(0, 0.85, z_head - 0.04), Vector3(w - 0.04, 0.90, 0.07), p.oscuro, lod, 0.015)
	for i in 4:
		var yy := 0.55 + i * 0.22
		C.caja(g, Vector3(0, yy, z_head - 0.085), Vector3(w - 0.16, 0.16, 0.03), p.claro, lod, 0.008)
	# Patas hasta el suelo en las 4 esquinas.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			C.pata_cuadrada(g, sx * (w * 0.5 - 0.09), sz * (l * 0.5 - 0.12), 0.0, 0.24, 0.07, p.oscuro, lod)
	# Barras laterales gruesas + pie.
	for sx in [-1.0, 1.0]:
		C.caja(g, Vector3(sx * (w * 0.5 - 0.05), 0.30, 0), Vector3(0.09, 0.14, l - 0.10), p.oscuro, lod, 0.01)
		C.caja(g, Vector3(sx * (w * 0.5 - 0.05), 0.30, -l * 0.5 + 0.05), Vector3(0.09, 0.50, 0.07), p.oscuro, lod, 0.01)
	# Base + somier + colchón.
	C.caja(g, Vector3(0, 0.20, 0), Vector3(w - 0.10, 0.08, l - 0.14), p.medio, lod, 0.012)
	C.caja(g, Vector3(0, 0.30, -0.02), Vector3(w - 0.12, 0.05, l - 0.16), Color("6a6a62"), lod, 0.01)
	var mat_y := 0.36
	if lod == 0:
		g.caja_biselada(Vector3(0, mat_y + 0.11, -0.02), Vector3(w - 0.14, 0.22, l - 0.20), 0.05, Color("e8e4da"))
	else:
		C.caja(g, Vector3(0, mat_y + 0.11, -0.02), Vector3(w - 0.14, 0.22, l - 0.20), Color("e8e4da"), lod)
	for sx in [-1.0, 1.0]:
		g.caja_orientada(Vector3(sx * w * 0.25, mat_y + 0.26, z_head - 0.28), Vector3(0.50, 0.11, 0.32), Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Color("f0ece2"))
	# Manta tejida.
	C.cojín(g, Vector3(0, mat_y + 0.235, -l * 0.5 + 0.50), Vector3(w - 0.16, 0.05, 0.85), p.tela2, lod, 0.28)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.30, l), "huella_xz": Vector2(w, l),
		"categoria": "cama", "interacciones": ["acostarse", "dormir"],
		"anclajes": {
			"acostarse_izq": Transform3D(Basis(), Vector3(-w * 0.25, mat_y + 0.23, -0.02)),
			"acostarse_der": Transform3D(Basis(), Vector3(w * 0.25, mat_y + 0.23, -0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -l * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 1.30, l), "transform": Transform3D(Basis(), Vector3(0, 0.65, 0))},
		],
		"capacidad": 2, "soporte": "colchon", "movilidad": "fijo", "masa_kg": 90.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_maciza", "combustible": true, "resistencia": "alta", "piezas": 8},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
