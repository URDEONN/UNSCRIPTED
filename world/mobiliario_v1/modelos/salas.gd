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


## sofa_esquinero_001 — sofá en L de 2+2 plazas (2.3 x 2.3 m).
static func sofa_esquinero_001(lod: int, v: int) -> Dictionary:
	return _sofa_esquinero(lod, v, 2.30, 2.30, 0.95, 2, 2)


## sofa_esquinero_002 — sofá en L compacto (1.9 x 1.9 m).
static func sofa_esquinero_002(lod: int, v: int) -> Dictionary:
	return _sofa_esquinero(lod, v, 1.90, 1.90, 0.82, 2, 2)


## Sofá en L genérico: brazo A a lo largo de X con respaldo en +Z,
## brazo B a lo largo de Z con respaldo en -X. `arm` = fondo de cada brazo.
static func _sofa_esquinero(lod: int, v: int, w: float, d: float, arm: float, na: int, nb: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var h := 0.84
	var base_y := 0.14
	var x_in := -w * 0.5 + arm   # borde interior del brazo B (en X)
	var z_in := d * 0.5 - arm    # borde interior del brazo A (en Z)
	# Base tapizada en L: dos cajas que se encuentran en el plano z = z_in
	# sin solaparse (la costura queda interior, invisible).
	C.cojín(g, Vector3(0, base_y + 0.10, (z_in + d * 0.5) * 0.5), Vector3(w - 0.04, 0.20, d * 0.5 - z_in), C.osc(p.tela, 0.85), lod, 0.25)
	C.cojín(g, Vector3((-w * 0.5 + x_in) * 0.5, base_y + 0.10, (-d * 0.5 + z_in) * 0.5), Vector3(x_in + w * 0.5 - 0.04, 0.20, z_in + d * 0.5), C.osc(p.tela, 0.85), lod, 0.25)
	# Patas en las 4 esquinas exteriores e interior.
	for pt in [Vector2(-w * 0.44, -d * 0.44), Vector2(w * 0.44, -d * 0.44), Vector2(-w * 0.44, d * 0.44), Vector2(w * 0.44, d * 0.44), Vector2(x_in - 0.06, z_in + 0.06)]:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, base_y, 0.05, p.pata, lod)
	var anclajes := {}
	var idx := 1
	# Cojines del brazo A (frente -Z), en la zona z > z_in.
	var z_asiento_a := (z_in + d * 0.5 - 0.12) * 0.5
	var prof_a := d * 0.5 - 0.12 - z_in
	var cw_a := (w - 0.24) / na
	for i in na:
		var cx := -w * 0.5 + 0.12 + cw_a * (i + 0.5)
		C.cojín(g, Vector3(cx, base_y + 0.22, z_asiento_a), Vector3(cw_a - 0.03, 0.13, prof_a), p.tela2, lod, 0.40)
		anclajes["asiento_%d" % idx] = Transform3D(Basis(), Vector3(cx, base_y + 0.29, z_asiento_a))
		idx += 1
	# Cojines del brazo B (frente +X), en la zona x < x_in y z < z_in - 0.05.
	var z_lim_b := z_in - 0.10
	var prof_b := (z_lim_b + d * 0.5) / nb
	var cw_b := (x_in + w * 0.5 - 0.16) / nb
	for i in nb:
		var cz := -d * 0.5 + 0.10 + prof_b * (i + 0.5)
		var cx_b := x_in - 0.06 - cw_b * 0.5
		C.cojín(g, Vector3(cx_b, base_y + 0.22, cz), Vector3(cw_b - 0.03, 0.13, prof_b - 0.03), p.tela2, lod, 0.40)
		anclajes["asiento_%d" % idx] = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(cx_b, base_y + 0.29, cz))
		idx += 1
	# Respaldo del brazo A: a lo largo de X en z = +d/2, inclinado hacia -Z.
	var rb_a_c := Vector3(0, base_y + 0.40, d * 0.5 - 0.10)
	g.caja_orientada(rb_a_c, Vector3(w - 0.10, 0.46, 0.16), Basis(Vector3.RIGHT, deg_to_rad(-8.0)), C.osc(p.tela, 0.9))
	# Respaldo del brazo B: a lo largo de Z en x = -w/2, inclinado hacia -X.
	var rb_b_c := Vector3(-w * 0.5 + 0.10, base_y + 0.40, 0)
	g.caja_orientada(rb_b_c, Vector3(0.16, 0.46, d - 0.10), Basis(Vector3.BACK, deg_to_rad(8.0)), C.osc(p.tela, 0.9))
	# Cojines de respaldo en ambos brazos.
	for i in na:
		var cx := -w * 0.5 + 0.12 + cw_a * (i + 0.5)
		C.cojín(g, Vector3(cx, base_y + 0.44, d * 0.5 - 0.20), Vector3(cw_a - 0.05, 0.40, 0.12), p.tela2 if i != 0 else C.cla(p.tela2, 0.08), lod, 0.38)
	for i in nb:
		var cz := -d * 0.5 + 0.10 + prof_b * (i + 0.5)
		var cx_b := x_in - 0.14
		g.caja_orientada(Vector3(cx_b, base_y + 0.44, cz), Vector3(0.12, 0.40, prof_b - 0.05), Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, deg_to_rad(-8.0)), p.tela2 if i != 0 else C.cla(p.tela2, 0.08))
	# Postes de esquina y apoyabrazos en las puntas exteriores.
	C.caja(g, Vector3(x_in - 0.10, base_y + 0.30, z_in + 0.10), Vector3(0.20, 0.52, 0.20), p.tela, lod, 0.04)
	C.cojín(g, Vector3(w * 0.5 - 0.10, base_y + 0.26, z_asiento_a), Vector3(0.20, 0.28, prof_a - 0.02), p.tela, lod, 0.30)
	C.cojín(g, Vector3((-w * 0.5 + x_in) * 0.5, base_y + 0.26, -d * 0.5 + 0.11), Vector3(x_in + w * 0.5 - 0.06, 0.28, 0.20), p.tela, lod, 0.30)
	# Faldones: frente del brazo A (arista en z = z_in) y frente del brazo B
	# (arista en x = x_in), solo sobre su tramo respectivo.
	C.caja(g, Vector3((x_in + w * 0.5) * 0.5, base_y + 0.03, z_in + 0.015), Vector3(w * 0.5 - x_in - 0.06, 0.13, 0.03), C.osc(p.tela, 0.75), lod, 0.008)
	C.caja(g, Vector3(x_in - 0.015, base_y + 0.03, (-d * 0.5 + z_in) * 0.5), Vector3(0.03, 0.13, z_in + d * 0.5 - 0.06), C.osc(p.tela, 0.75), lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": anclajes.merged({"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55))}),
		"colisiones": [
			{"forma": "box", "tam": Vector3(w - 0.04, 0.35, d * 0.5 - z_in + 0.04), "transform": Transform3D(Basis(), Vector3(0, 0.30, (z_in + d * 0.5) * 0.5))},
			{"forma": "box", "tam": Vector3(x_in + w * 0.5 - 0.04, 0.35, z_in + d * 0.5 + 0.04), "transform": Transform3D(Basis(), Vector3((-w * 0.5 + x_in) * 0.5, 0.30, 0))},
			{"forma": "box", "tam": Vector3(w - 0.10, 0.46, 0.16), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), rb_a_c)},
			{"forma": "box", "tam": Vector3(0.16, 0.46, d - 0.10), "transform": Transform3D(Basis(Vector3.BACK, deg_to_rad(8.0)), rb_b_c)},
		],
		"capacidad": na + nb, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 45.0 * (na + nb),
		"colocacion": "esquina", "espacio_libre": Vector3(w + 0.4, 0, d + 0.4),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 12},
	})


## sofa_005 — sofá de 3 plazas con chaise longue (asiento extendido abierto).
## Huella 2.62 x 1.58: 3 asientos a lo largo de X, respaldo solo en el tramo
## de asientos; la chaise (extremo +X) prolonga el asiento hacia -Z sin respaldo.
static func sofa_005(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 2.60
	var d := 1.55
	var h := 0.86
	var base_y := 0.14
	var x_chaise := 0.55   # borde entre asientos y chaise
	# Patas en las esquinas de la huella en L + esquina interior.
	for pt in [Vector2(-w * 0.5 + 0.06, -d * 0.5 + 0.30), Vector2(-w * 0.5 + 0.06, d * 0.5 - 0.06),
			Vector2(w * 0.5 - 0.06, d * 0.5 - 0.06), Vector2(w * 0.5 - 0.06, -d * 0.5 + 0.06),
			Vector2(x_chaise - 0.04, -d * 0.5 + 0.30)]:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, base_y, 0.05, p.pata, lod)
	# Base tapizada: cuerpo principal + chaise (solape interior mínimo).
	var z_frente := -0.32
	var z_fondo := d * 0.5 - 0.02
	var cx_main := (-w * 0.5 + x_chaise) * 0.5
	var w_main := x_chaise + w * 0.5
	C.cojín(g, Vector3(cx_main, base_y + 0.10, (z_frente + z_fondo) * 0.5), Vector3(w_main - 0.04, 0.20, z_fondo - z_frente), C.osc(p.tela, 0.85), lod, 0.25)
	var cx_ch := (x_chaise + w * 0.5) * 0.5
	var w_ch := w * 0.5 - x_chaise
	C.cojín(g, Vector3(cx_ch, base_y + 0.10, 0.0), Vector3(w_ch - 0.02, 0.20, d - 0.10), C.osc(p.tela, 0.85), lod, 0.25)
	# Cojines de asiento: 3 en el cuerpo principal.
	var n := 3
	var cw := (w_main - 0.16) / n
	var z_asiento := -0.02
	var asiento_y := base_y + 0.22
	var anclajes := {}
	for i in n:
		var cx := -w * 0.5 + 0.09 + cw * (i + 0.5)
		C.cojín(g, Vector3(cx, asiento_y, z_asiento), Vector3(cw - 0.03, 0.13, 0.58), p.tela2, lod, 0.42)
		anclajes["asiento_%d" % (i + 1)] = Transform3D(Basis(), Vector3(cx, asiento_y + 0.07, z_asiento))
	# Chaise: cojín largo profundo (sin respaldo detrás).
	var z_chaise_c := (z_frente - 0.10 + 0.30) * 0.5
	C.cojín(g, Vector3(cx_ch, asiento_y, z_chaise_c), Vector3(w_ch - 0.06, 0.13, 0.30 - z_frente + 0.10), p.tela2, lod, 0.42)
	anclajes["acostarse"] = Transform3D(Basis(), Vector3(cx_ch, asiento_y + 0.07, z_chaise_c))
	# Respaldo solo sobre el tramo de asientos (termina en x_chaise).
	var rb_z := d * 0.5 - 0.11
	var rb_c := Vector3((-w * 0.5 + x_chaise) * 0.5 - 0.02, base_y + 0.38, rb_z)
	var rb_tam := Vector3(w_main - 0.08, 0.50, 0.20)
	C.respaldo_inclinado(g, rb_c, rb_tam, deg_to_rad(-9.0), C.osc(p.tela, 0.9), lod)
	for i in n:
		var cx := -w * 0.5 + 0.09 + cw * (i + 0.5)
		C.cojín(g, Vector3(cx, base_y + 0.42, rb_z - 0.105), Vector3(cw - 0.05, 0.42, 0.13), p.tela2 if i != 1 else C.cla(p.tela2, 0.08), lod, 0.4)
	# Apoyabrazos: izquierdo en el cuerpo, derecho en el extremo de la chaise.
	var ax_l := -w * 0.5 + 0.10
	var ax_r := w * 0.5 - 0.10
	C.cojín(g, Vector3(ax_l, base_y + 0.26, 0.20), Vector3(0.20, 0.28, 1.00), p.tela, lod, 0.35)
	C.cojín(g, Vector3(ax_r, base_y + 0.26, 0.0), Vector3(0.20, 0.28, d - 0.30), p.tela, lod, 0.35)
	for sx in [ax_l, ax_r]:
		C.caja(g, Vector3(sx, base_y + 0.55, 0.0), Vector3(0.22, 0.16, 0.24), p.tela, lod, 0.05)
	# Faldón frontal sobre el cuerpo principal (la chaise queda abierta).
	C.caja(g, Vector3(cx_main, base_y + 0.03, z_frente + 0.015), Vector3(w_main - 0.10, 0.13, 0.03), C.osc(p.tela, 0.75), lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.04, h, d + 0.04), "huella_xz": Vector2(w + 0.04, d + 0.04),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse", "acostarse"],
		"anclajes": anclajes.merged({"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55))}),
		"colisiones": [
			{"forma": "box", "tam": Vector3(w_main - 0.02, 0.35, z_fondo - z_frente + 0.04), "transform": Transform3D(Basis(), Vector3(cx_main, 0.30, (z_frente + z_fondo) * 0.5))},
			{"forma": "box", "tam": Vector3(w_ch - 0.02, 0.35, d - 0.06), "transform": Transform3D(Basis(), Vector3(cx_ch, 0.30, 0.0))},
			{"forma": "box", "tam": Vector3(w_main - 0.10, 0.46, 0.18), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9.0)), rb_c)},
			{"forma": "box", "tam": Vector3(0.22, 0.60, 1.00), "transform": Transform3D(Basis(), Vector3(ax_l, base_y + 0.30, 0.20))},
			{"forma": "box", "tam": Vector3(0.22, 0.60, d - 0.30), "transform": Transform3D(Basis(), Vector3(ax_r, base_y + 0.30, 0.0))},
		],
		"capacidad": 4, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 85.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.4, 0, 1.4),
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
	C.respaldo_inclinado(g, Vector3(0, base_y + 0.54, rb_z), Vector3(w - 0.04, 0.58, 0.20), deg_to_rad(-12.0), p.tela, lod)
	for sx in [-1.0, 1.0]:
		var ax: float = sx * (w * 0.5 - 0.07)
		# Oreja: respaldo lateral alto.
		C.respaldo_inclinado(g, Vector3(ax, base_y + 0.50, -d * 0.05), Vector3(0.16, 0.58, d * 0.85), deg_to_rad(-10.0), p.tela, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(0.97, h, 0.98), "huella_xz": Vector2(0.97, 0.98),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, base_y + 0.30, asiento_z)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, base_y + 0.20, d), "transform": Transform3D(Basis(), Vector3(0, (base_y + 0.20) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.50, 0.18), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(0, base_y + 0.60, rb_z + 0.02))},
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
	# Base baja + colchón.
	C.caja(g, Vector3(0, 0.10, 0), Vector3(w - 0.04, 0.20, d - 0.04), p.madera, lod, 0.012)
	C.cojín(g, Vector3(0, 0.26, 0), Vector3(w - 0.06, 0.16, d - 0.06), p.tela, lod, 0.3)
	C.cojín(g, Vector3(0, 0.35, -d * 0.35), Vector3(w - 0.08, 0.10, d * 0.30), p.tela2, lod, 0.4)
	# Almohadón.
	g.caja_orientada(Vector3(0, 0.42, -d * 0.42), Vector3(0.45, 0.12, 0.30), Basis(Vector3.RIGHT, deg_to_rad(-15.0)), Color("f0ece2"))
	return _spec(g, {
		"dimensiones_m": Vector3(w, 0.56, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "acostarse", "dormir"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, 0.34, 0)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.40, -d * 0.35)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.56, d), "transform": Transform3D(Basis(), Vector3(0, 0.28, 0))},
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
		"dimensiones_m": Vector3(w, 0.90, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, 0.47, 0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.90, d), "transform": Transform3D(Basis(), Vector3(0, 0.45, 0))},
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
