extends RefCounted
## Familia SILLAS — Sprint 03E.
## Cada función devuelve un "spec" de construcción:
##   {malla, piezas, colisiones, anclajes, dimensiones_m, ...}
## Coordenadas locales: origen en el centro de la base, Y arriba, frente -Z.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## silla_01 — silla de comedor de madera (piloto).
## Huella ~0.45x0.45, asiento a 0.45 m, respaldo hasta ~0.90 m.
static func silla_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var madera: Color = p.medio
	var madera_osc: Color = p.oscuro
	var g := GINFRA.new()
	var w := 0.44
	var d := 0.44
	var y_asiento := 0.45
	var seccion := 0.034
	# Patas torneadas en las 4 esquinas, levemente inclinadas hacia adentro
	# (se aproxima con posición; la inclinación real la dan los travesaños).
	var xs := [-w * 0.5 + 0.03, w * 0.5 - 0.03]
	var zs := [-d * 0.5 + 0.03, d * 0.5 - 0.03]
	for x in xs:
		for z in zs:
			C.pata_torneada(g, x, z, 0.0, y_asiento, madera, lod)
	# Asiento: tabla biselada con borde redondeado.
	var asiento_y := y_asiento + 0.018
	if lod == 0:
		g.caja_biselada(Vector3(0, asiento_y, 0), Vector3(w - 0.02, 0.036, d - 0.02), 0.014, madera)
	else:
		C.caja(g, Vector3(0, asiento_y, 0), Vector3(w - 0.02, 0.036, d - 0.02), madera, lod)
	# Viste: banda más oscura bajo el borde del asiento.
	C.caja(g, Vector3(0, asiento_y - 0.026, 0), Vector3(w - 0.05, 0.014, d - 0.05), osc_osc(madera_osc), lod, 0.004)
	# Respaldo: dos montantes + dos tablillas horizontales (diseño clásico).
	var rb_z := -d * 0.5 + 0.025
	var rb_incl := deg_to_rad(6.0)
	var rb_alto := 0.42
	var rb_base_y := y_asiento + 0.03
	for x in xs:
		# Montante inclinado: de (x, rb_base_y, rb_z+0.01) a (x*0.96, rb_base_y+rb_alto, rb_z-0.045)
		var a := Vector3(x, rb_base_y, rb_z + 0.005)
		var b := Vector3(x * 0.94, rb_base_y + rb_alto, rb_z - 0.05)
		g.prisma_entre(a, b, 0.034, 0.034, madera)
	# Tablillas horizontales del respaldo (3 listones con separación).
	for i in 3:
		var t := float(i) / 2.0
		var yy := rb_base_y + 0.05 + t * (rb_alto - 0.10)
		var zz := rb_z + 0.005 - t * 0.055
		var largo := (w - 0.10) * (1.0 - 0.06 * t)
		C.caja(g, Vector3(0, yy, zz), Vector3(largo, 0.052, 0.016), madera_osc if i == 1 else madera, lod, 0.006)
	# Travesaños: delantero, trasero y dos laterales (a ~0.18 m del suelo).
	var y_trav := 0.17
	var off := 0.028
	var pts := C.puntos_patas(w - 0.02, d - 0.02, 0.02)
	# Delantero (z-), trasero (z+), laterales (x±).
	C.travesaño(g, Vector3(pts[0].x, y_trav, pts[0].y), Vector3(pts[1].x, y_trav, pts[1].y), 0.022, madera_osc, lod)
	C.travesaño(g, Vector3(pts[2].x, y_trav, pts[2].y), Vector3(pts[3].x, y_trav, pts[3].y), 0.022, madera_osc, lod)
	C.travesaño(g, Vector3(pts[0].x, y_trav, pts[0].y), Vector3(pts[2].x, y_trav, pts[2].y), 0.022, madera_osc, lod)
	C.travesaño(g, Vector3(pts[1].x, y_trav, pts[1].y), Vector3(pts[3].x, y_trav, pts[3].y), 0.022, madera_osc, lod)
	# Media travesaño bajo el asiento (refuerzo frontal).
	C.travesaño(g, Vector3(-w * 0.32, y_asiento - 0.035, -d * 0.32), Vector3(w * 0.32, y_asiento - 0.035, -d * 0.32), 0.018, madera_osc, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 0.90, 0.48),
		"huella_xz": Vector2(w, 0.48),
		"categoria": "silla",
		"interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, asiento_y + 0.036, 0.01)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.35)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_asiento + 0.04, d), "transform": Transform3D(Basis(), Vector3(0, (y_asiento + 0.04) * 0.5 - 0.02, 0))},
			{"forma": "box", "tam": Vector3(w - 0.04, rb_alto * 0.55, 0.05), "transform": Transform3D(Basis(Vector3.RIGHT, rb_incl), Vector3(0, rb_base_y + rb_alto * 0.45, rb_z - 0.025))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil",
		"masa_kg": 4.5, "colocacion": "libre", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


static func osc_osc(c: Color) -> Color:
	return Color(c.r * 0.7, c.g * 0.7, c.b * 0.7, c.a)


## silla_02 — silla de cocina con respaldo vertical y asiento redondo.
static func silla_02(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var madera: Color = p.medio
	var g := GINFRA.new()
	var w := 0.42
	var d := 0.40
	var y_asiento := 0.46
	var xs := [-w * 0.5 + 0.025, w * 0.5 - 0.025]
	var zs := [-d * 0.5 + 0.025, d * 0.5 - 0.025]
	for x in xs:
		for z in zs:
			C.pata_torneada(g, x, z, 0.0, y_asiento, madera, lod)
	# Asiento redondo (lathe) — silueta de silla de comedor.
	var perfil := [Vector2(0.001, y_asiento + 0.032), Vector2(0.10, y_asiento + 0.032),
		Vector2(0.20, y_asiento + 0.030), Vector2(0.215, y_asiento + 0.018),
		Vector2(0.215, y_asiento - 0.002), Vector2(0.20, y_asiento - 0.006),
		Vector2(0.001, y_asiento - 0.006)]
	g.lathe(Vector3(0, 0, 0), perfil, 14 if lod == 0 else 10, madera)
	# Respaldo: panel curvo simple con dos montantes.
	var rb_z := -d * 0.5 + 0.02
	for x in xs:
		g.prisma_entre(Vector3(x, y_asiento, rb_z), Vector3(x * 0.95, y_asiento + 0.44, rb_z - 0.03), 0.032, 0.032, madera)
	# Panel del respaldo (caja orientada levemente).
	var centro_rb := Vector3(0, y_asiento + 0.26, rb_z - 0.02)
	var b := Basis(Vector3.RIGHT, deg_to_rad(-8.0))
	g.caja_orientada(centro_rb, Vector3(w - 0.10, 0.20, 0.018), b, C.cla(madera, 0.15))
	# Travesaños.
	var y_trav := 0.18
	C.travesaño(g, Vector3(xs[0], y_trav, zs[0]), Vector3(xs[1], y_trav, zs[0]), 0.020, osc_osc(madera), lod)
	C.travesaño(g, Vector3(xs[0], y_trav, zs[1]), Vector3(xs[1], y_trav, zs[1]), 0.020, osc_osc(madera), lod)
	C.travesaño(g, Vector3(xs[0], y_trav, zs[0]), Vector3(xs[0], y_trav, zs[1]), 0.020, osc_osc(madera), lod)
	C.travesaño(g, Vector3(xs[1], y_trav, zs[0]), Vector3(xs[1], y_trav, zs[1]), 0.020, osc_osc(madera), lod)
	return _spec(g, {
		"dimensiones_m": Vector3(0.44, 0.90, 0.42), "huella_xz": Vector2(0.44, 0.42),
		"categoria": "silla", "interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.034, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.35)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_asiento + 0.04, d), "transform": Transform3D(Basis(), Vector3(0, (y_asiento + 0.04) * 0.5 - 0.02, 0))},
			{"forma": "box", "tam": Vector3(w - 0.04, 0.24, 0.05), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0, y_asiento + 0.28, rb_z - 0.02))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 4.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## sillon_01 — sillón tapizado de un cuerpo (salón).
static func sillon_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 0.85
	var d := 0.80
	var h_total := 0.88
	# Patas cortas.
	var pts := C.puntos_patas(w, d, 0.07)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.12, 0.045, p.pata, lod)
	# Base tapizada.
	var base_y := 0.12
	C.cojín(g, Vector3(0, base_y + 0.10, 0), Vector3(w - 0.04, 0.20, d - 0.04), p.tela, lod, 0.3)
	# Asiento (cojín) separado, frente -Z.
	var asiento_z := -d * 0.18
	C.cojín(g, Vector3(0, base_y + 0.22, asiento_z), Vector3(w - 0.10, 0.13, d * 0.52), p.tela2, lod, 0.4)
	# Respaldo alto inclinado.
	var rb_z := d * 0.5 - 0.10
	var rb_c := Vector3(0, base_y + 0.46, rb_z)
	var rb_tam := Vector3(w - 0.04, h_total - base_y - 0.22, 0.20)
	C.respaldo_inclinado(g, rb_c, rb_tam, deg_to_rad(-10.0), p.tela, lod)
	# Almohadones decorativos (2 pequeños).
	for i in 2:
		var cx := -0.18 + i * 0.36
		var co := Vector3(cx, base_y + 0.42, rb_z - 0.10)
		var b := Basis(Vector3.RIGHT, deg_to_rad(-12.0))
		g.caja_orientada(co, Vector3(0.34, 0.34, 0.10), b, C.cla(p.tela2, 0.12) if i == 0 else C.cla(p.tela, 0.12))
	return _spec(g, {
		"dimensiones_m": Vector3(w, h_total, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, base_y + 0.285, asiento_z)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, base_y + 0.20, d), "transform": Transform3D(Basis(), Vector3(0, (base_y + 0.20) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.42, 0.16), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-10.0)), Vector3(0, base_y + 0.50, rb_z + 0.02))},
		],
		"capacidad": 1, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 35.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.8, 0, 0.8),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 4},
	})


## sofa_01 — sofá familiar de 3 plazas con cojines independientes (piloto).
static func sofa_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 1.95
	var d := 0.88
	var h_total := 0.86
	# Patas.
	var pts := C.puntos_patas(w, d, 0.09)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.14, 0.05, p.pata, lod)
	var base_y := 0.14
	# Base tapizada.
	C.cojín(g, Vector3(0, base_y + 0.09, 0), Vector3(w - 0.05, 0.18, d - 0.05), C.osc(p.tela, 0.85), lod, 0.28)
	# Cojines de asiento: 3 independientes con separación visible.
	var n := 3
	var cw := (w - 0.14) / n
	var asiento_z := -d * 0.15
	var asiento_y := base_y + 0.20
	var anclajes := {}
	for i in n:
		var cx := -w * 0.5 + 0.07 + cw * (i + 0.5)
		C.cojín(g, Vector3(cx, asiento_y + 0.065, asiento_z), Vector3(cw - 0.025, 0.13, d * 0.58), p.tela2, lod, 0.42)
		anclajes["asiento_%d" % (i + 1)] = Transform3D(Basis(), Vector3(cx, asiento_y + 0.135, asiento_z))
	# Respaldo: marco + 3 cojines.
	var rb_z := d * 0.5 - 0.11
	var rb_c := Vector3(0, base_y + 0.36, rb_z)
	var rb_tam := Vector3(w - 0.04, 0.50, 0.20)
	C.respaldo_inclinado(g, rb_c, rb_tam, deg_to_rad(-9.0), C.osc(p.tela, 0.9), lod)
	for i in n:
		var cx := -w * 0.5 + 0.07 + cw * (i + 0.5)
		var co := Vector3(cx, base_y + 0.40, rb_z - 0.105)
		var b := Basis(Vector3.RIGHT, deg_to_rad(-11.0))
		C.cojín(g, co, Vector3(cw - 0.04, 0.42, 0.13), p.tela2 if i != 1 else C.cla(p.tela2, 0.08), lod, 0.4)
	# Apoyabrazos.
	for sx in [-1.0, 1.0]:
		var ax: float = sx * (w * 0.5 - 0.09)
		C.cojín(g, Vector3(ax, base_y + 0.24, 0), Vector3(0.18, 0.26, d - 0.04), p.tela, lod, 0.35)
		C.cojín(g, Vector3(ax, base_y + 0.52, d * 0.22), Vector3(0.18, 0.34, 0.22), p.tela, lod, 0.35)
	# Faldón frontal.
	C.caja(g, Vector3(0, base_y + 0.02, -d * 0.5 + 0.03), Vector3(w - 0.10, 0.14, 0.03), C.osc(p.tela, 0.75), lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h_total, d), "huella_xz": Vector2(w, d),
		"categoria": "sofa", "interacciones": ["sentarse", "recostarse"],
		"anclajes": anclajes.merged({
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
		}),
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, base_y + 0.18, d), "transform": Transform3D(Basis(), Vector3(0, (base_y + 0.18) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.44, 0.18), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9.0)), Vector3(0, base_y + 0.50, rb_z + 0.02))},
			{"forma": "box", "tam": Vector3(0.18, 0.55, d), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.09, base_y + 0.30, 0))},
			{"forma": "box", "tam": Vector3(0.18, 0.55, d), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.09, base_y + 0.30, 0))},
		],
		"capacidad": 3, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 60.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.9),
		"destruccion": {"material": "tela_espuma_madera", "combustible": true, "resistencia": "media", "piezas": 8},
	})


## silla_03 — silla tapizada de comedor (cojín de asiento).
static func silla_03(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 0.46
	var d := 0.46
	var y_asiento := 0.46
	for pt in C.puntos_patas(w, d, 0.07):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_asiento, 0.035, p.pata, lod)
	# Asiento tapizado.
	C.cojín(g, Vector3(0, y_asiento + 0.05, 0.01), Vector3(w - 0.04, 0.11, d - 0.04), p.tela2, lod, 0.4)
	# Respaldo tapizado inclinado + 2 montantes.
	var rb_z := -d * 0.5 + 0.03
	C.respaldo_inclinado(g, Vector3(0, y_asiento + 0.30, rb_z), Vector3(w - 0.06, 0.42, 0.10), deg_to_rad(-8.0), p.tela, lod)
	for x in [-w * 0.5 + 0.05, w * 0.5 - 0.05]:
		g.prisma_entre(Vector3(x, y_asiento, rb_z), Vector3(x * 0.92, y_asiento + 0.42, rb_z - 0.02), 0.03, 0.03, p.pata)
	# Travesaños bajos.
	for z in [-d * 0.5 + 0.05, d * 0.5 - 0.05]:
		C.travesaño(g, Vector3(-w * 0.5 + 0.05, 0.18, z), Vector3(w * 0.5 - 0.05, 0.18, z), 0.018, osc_osc(p.pata), lod)
	return _spec(g, {
		"dimensiones_m": Vector3(0.44, 0.98, 0.50), "huella_xz": Vector2(0.44, 0.50),
		"categoria": "silla", "interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.11, 0.01)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.35)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.60, d), "transform": Transform3D(Basis(), Vector3(0, 0.30, 0))},
			{"forma": "box", "tam": Vector3(w - 0.04, 0.45, 0.10), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0, y_asiento + 0.32, rb_z))},
		],
		"capacidad": 1, "soporte": "tapizado", "movilidad": "movil", "masa_kg": 6.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## silla_04 — silla de madera rústica con respaldo de listones.
static func silla_04(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.44
	var d := 0.44
	var y_asiento := 0.45
	for pt in C.puntos_patas(w, d, 0.06):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_asiento, 0.045, p.oscuro, lod)
	# Asiento de tablas (2 listones).
	C.caja(g, Vector3(0, y_asiento + 0.015, 0), Vector3(w - 0.02, 0.03, d - 0.02), p.claro, lod, 0.01)
	for i in 2:
		C.caja(g, Vector3(0, y_asiento + 0.035, -0.10 + i * 0.20), Vector3(w - 0.06, 0.012, 0.09), p.medio, lod, 0.005)
	# Respaldo: 3 listones verticales + travesaño.
	var rb_z := -d * 0.5 + 0.04
	for i in 3:
		var x := -w * 0.35 + i * w * 0.35
		g.prisma_entre(Vector3(x, y_asiento, rb_z), Vector3(x, y_asiento + 0.42, rb_z - 0.03), 0.028, 0.028, p.medio)
	C.travesaño(g, Vector3(-w * 0.40, y_asiento + 0.28, rb_z - 0.015), Vector3(w * 0.40, y_asiento + 0.28, rb_z - 0.015), 0.022, p.oscuro, lod)
	C.travesaño(g, Vector3(-w * 0.40, y_asiento + 0.10, rb_z - 0.015), Vector3(w * 0.40, y_asiento + 0.10, rb_z - 0.015), 0.022, p.oscuro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(0.44, 0.88, 0.44), "huella_xz": Vector2(0.44, 0.44),
		"categoria": "silla", "interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.045, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.35)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_asiento + 0.05, d), "transform": Transform3D(Basis(), Vector3(0, (y_asiento + 0.05) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.04, 0.45, 0.06), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-6)), Vector3(0, y_asiento + 0.28, rb_z))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 4.5,
		"colocacion": "libre", "espacio_libre": Vector3(0.6, 0, 0.6),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## silla_oficina_001 — silla de oficina con respaldo de malla (marco negro).
static func silla_oficina_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var negro := Color("2a2d30")
	var gris := Color("5a6068")
	var w := 0.52
	var d := 0.52
	var y_asiento := 0.46
	# Base de 5 patas con ruedas (estrella + columna hasta el suelo).
	for i in 5:
		var ang := TAU * i / 5.0 + 0.3
		var dir := Vector3(cos(ang), 0, sin(ang))
		var b: Vector3 = dir * 0.20
		g.prisma_entre(Vector3(0, 0.07, 0), Vector3(b.x, 0.07, b.z), 0.022, 0.022, negro)
		# Rueda orientada tangencialmente: rueda de casquillo.
		var eje_rueda := Vector3.UP.cross(dir).normalized()
		var c_roda: Vector3 = dir * 0.235 + Vector3(0, 0.033, 0)
		g.disco(c_roda, eje_rueda, 0.034, 0.026, 8 if lod == 0 else 6, gris)
		g.cilindro_eje(c_roda - eje_rueda * 0.012, eje_rueda, 0.014, 0.024, 6, negro)
	# Columna de gas visible desde el suelo hasta el asiento.
	g.cilindro_eje(Vector3(0, 0.03, 0), Vector3.UP, 0.030, y_asiento - 0.03, 8, negro)
	g.cilindro_eje(Vector3(0, y_asiento - 0.10, 0), Vector3.UP, 0.024, 0.16, 8, gris)
	if lod == 0:
		g.caja_biselada(Vector3(0, y_asiento + 0.02, 0), Vector3(w - 0.06, 0.08, d - 0.06), 0.03, Color("3a3f45"))
	else:
		C.caja(g, Vector3(0, y_asiento + 0.02, 0), Vector3(w - 0.06, 0.08, d - 0.06), Color("3a3f45"), lod)
	# Respaldo: marco + malla (caja fina semitransparente visual).
	var rb_z := d * 0.5 - 0.06
	for sx in [-1.0, 1.0]:
		g.prisma_entre(Vector3(sx * (w * 0.5 - 0.08), y_asiento, rb_z), Vector3(sx * (w * 0.5 - 0.10), y_asiento + 0.50, rb_z - 0.02), 0.022, 0.022, negro)
	# Malla del respaldo.
	C.caja(g, Vector3(0, y_asiento + 0.32, rb_z - 0.015), Vector3(w - 0.20, 0.36, 0.015), Color("8a9094"), lod, 0.004)
	# Reposabrazos.
	for sx in [-1.0, 1.0]:
		var ax: float = sx * (w * 0.5 - 0.02)
		g.prisma_entre(Vector3(ax, y_asiento + 0.02, 0.05), Vector3(ax, y_asiento + 0.22, 0.05), 0.018, 0.018, negro)
		C.caja(g, Vector3(ax, y_asiento + 0.24, 0.05), Vector3(0.06, 0.03, 0.24), negro, lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.02, d + 0.05), "huella_xz": Vector2(w, d + 0.05),
		"categoria": "silla", "interacciones": ["sentarse", "trabajar"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.06, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "caja" , "tam": Vector3(w, 0.55, d + 0.05), "transform": Transform3D(Basis(), Vector3(0, 0.28, 0.02))},
			{"forma": "box", "tam": Vector3(w - 0.16, 0.55, 0.06), "transform": Transform3D(Basis(), Vector3(0, y_asiento + 0.30, rb_z - 0.02))},
		],
		"capacidad": 1, "soporte": "plastico_metal", "movilidad": "movil", "masa_kg": 9.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.7, 0, 0.7),
		"destruccion": {"material": "plastico_metal", "combustible": false, "resistencia": "media", "piezas": 4},
	})


## silla_oficina_002 — silla de oficina ejecutiva (tapizada, base de madera oscura).
static func silla_oficina_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_tapizado(v)
	var g := GINFRA.new()
	var w := 0.56
	var d := 0.56
	var y_asiento := 0.48
	# Base de 4 patas curvadas (aprox con prisma_entre).
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * (w * 0.5 - 0.05)
			var z: float = sz * (d * 0.5 - 0.05)
			g.prisma_entre(Vector3(x, y_asiento, z), Vector3(sx * (w * 0.5 + 0.06), 0.005, sz * (d * 0.5 + 0.06)), 0.025, 0.025, p.pata)
	# Asiento tapizado grueso.
	C.cojín(g, Vector3(0, y_asiento + 0.05, 0), Vector3(w - 0.08, 0.12, d - 0.08), p.tela2, lod, 0.4)
	# Respaldo tapizado alto.
	var rb_z := d * 0.5 - 0.07
	C.respaldo_inclinado(g, Vector3(0, y_asiento + 0.35, rb_z), Vector3(w - 0.10, 0.60, 0.14), deg_to_rad(-8.0), p.tela, lod)
	# Reposabrazos acolchados.
	for sx in [-1.0, 1.0]:
		var ax: float = sx * (w * 0.5 - 0.02)
		C.caja(g, Vector3(ax, y_asiento + 0.24, -0.02), Vector3(0.07, 0.04, 0.42), p.pata, lod, 0.01)
		C.caja(g, Vector3(ax, y_asiento + 0.22, -0.02), Vector3(0.04, 0.10, 0.05), p.pata, lod, 0.006)
		C.caja(g, Vector3(ax, y_asiento + 0.27, 0.16), Vector3(0.07, 0.03, 0.14), p.tela2, lod, 0.015)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.12, 1.10, d + 0.10), "huella_xz": Vector2(w + 0.12, d + 0.10),
		"categoria": "silla", "interacciones": ["sentarse", "trabajar"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.11, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.45)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w + 0.12, 0.60, d + 0.10), "transform": Transform3D(Basis(), Vector3(0, 0.30, 0.02))},
			{"forma": "box", "tam": Vector3(w - 0.12, 0.62, 0.14), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8)), Vector3(0, y_asiento + 0.36, rb_z))},
		],
		"capacidad": 1, "soporte": "tapizado_madera", "movilidad": "movil", "masa_kg": 16.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.8, 0, 0.8),
		"destruccion": {"material": "tela_madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## silla_plastica_001 — silla plástica apilable (monobloc).
static func silla_plastica_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var color: Color = [Color("d8d2c4"), Color("7ab8d0"), Color("d0a05a"), Color("9ac86a")][v % 4]
	var w := 0.44
	var d := 0.42
	var y_asiento := 0.45
	# Asiento con leve voladizo frontal.
	C.caja(g, Vector3(0, y_asiento, 0.01), Vector3(w, 0.045, d), color, lod, 0.015)
	# Patas delanteras: desde el borde anterior del asiento hasta el suelo, leve abertura.
	for sx in [-1.0, 1.0]:
		var x: float = sx * (w * 0.5 - 0.045)
		g.prisma_entre(Vector3(x, y_asiento - 0.02, -d * 0.5 + 0.07), Vector3(sx * (w * 0.5 - 0.01), 0.015, -d * 0.5 + 0.01), 0.026, 0.026, color)
	# Traversa delantera entre patas.
	C.travesaño(g, Vector3(-(w * 0.5 - 0.045), 0.16, -d * 0.5 + 0.045), Vector3(w * 0.5 - 0.045, 0.16, -d * 0.5 + 0.045), 0.018, color, lod)
	# Patas traseras: suben formando el respaldo (monobloc).
	var rb_base_z := d * 0.5 - 0.02
	for sx in [-1.0, 1.0]:
		var x: float = sx * (w * 0.5 - 0.04)
		g.prisma_entre(Vector3(x, y_asiento - 0.02, rb_base_z - 0.06), Vector3(sx * (w * 0.5 - 0.045), y_asiento + 0.46, rb_base_z + 0.01), 0.028, 0.028, color)
	# Panel de respaldo inclinado uniendo ambos montantes.
	C.respaldo_inclinado(g, Vector3(0, y_asiento + 0.29, rb_base_z + 0.005), Vector3(w - 0.02, 0.40, 0.032), deg_to_rad(-9.0), color, lod)
	# Traversa trasera baja (refuerzo entre montantes).
	C.travesaño(g, Vector3(-(w * 0.5 - 0.075), y_asiento + 0.10, rb_base_z - 0.005), Vector3(w * 0.5 - 0.075, y_asiento + 0.10, rb_base_z - 0.005), 0.016, color, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.01, 0.94, d + 0.02), "huella_xz": Vector2(w + 0.01, d + 0.02),
		"categoria": "silla", "interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.025, 0.01)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.3)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_asiento + 0.03, d), "transform": Transform3D(Basis(), Vector3(0, (y_asiento + 0.03) * 0.5, 0.01))},
			{"forma": "box", "tam": Vector3(w - 0.02, 0.44, 0.05), "transform": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9)), Vector3(0, y_asiento + 0.30, rb_base_z + 0.005))},
		],
		"capacidad": 1, "soporte": "plastico", "movilidad": "movil", "masa_kg": 2.5,
		"colocacion": "libre", "espacio_libre": Vector3(0.5, 0, 0.5),
		"destruccion": {"material": "plastico", "combustible": true, "resistencia": "alta", "piezas": 1},
	})


## silla_plegable_001 — silla plegable de metal (asiento fino, respaldo en X).
static func silla_plegable_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var metal := Color("8a8f94")
	var w := 0.44
	var d := 0.42
	var y_asiento := 0.45
	# Asiento fino.
	C.caja(g, Vector3(0, y_asiento, 0), Vector3(w, 0.02, d), metal, lod, 0.006)
	# Patas en X (delanteras y traseras cruzadas).
	for sx in [-1.0, 1.0]:
		var x: float = sx * (w * 0.5 - 0.03)
		g.prisma_entre(Vector3(x, y_asiento - 0.01, -d * 0.5 + 0.02), Vector3(x, 0.0, d * 0.5 - 0.05), 0.016, 0.016, metal)
		g.prisma_entre(Vector3(x, y_asiento - 0.01, d * 0.5 - 0.02), Vector3(x, 0.0, -d * 0.5 + 0.05), 0.016, 0.016, metal)
	# Respaldo: 2 largueros + tablillas.
	var rb_z := d * 0.5 - 0.03
	for sx in [-1.0, 1.0]:
		g.prisma_entre(Vector3(sx * (w * 0.5 - 0.04), y_asiento + 0.02, rb_z), Vector3(sx * (w * 0.5 - 0.04), y_asiento + 0.48, rb_z - 0.01), 0.015, 0.015, metal)
	for i in 2:
		var yy := y_asiento + 0.15 + i * 0.16
		C.caja(g, Vector3(0, yy, rb_z - 0.005), Vector3(w - 0.06, 0.025, 0.015), metal, lod, 0.004)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 0.95, d), "huella_xz": Vector2(w, d),
		"categoria": "silla", "interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.015, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.3)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_asiento + 0.02, d), "transform": Transform3D(Basis(), Vector3(0, (y_asiento + 0.02) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w - 0.05, 0.5, 0.04), "transform": Transform3D(Basis(), Vector3(0, y_asiento + 0.25, rb_z - 0.01))},
		],
		"capacidad": 1, "soporte": "metal", "movilidad": "movil", "masa_kg": 3.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.5, 0, 0.5),
		"destruccion": {"material": "metal", "combustible": false, "resistencia": "alta", "piezas": 4},
	})


## taburete_001 — taburete de madera (asiento redondo, 4 patas).
static func taburete_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var r := 0.17
	var y_asiento := 0.55
	for pt in [Vector2(-r + 0.03, -r + 0.03), Vector2(r - 0.03, -r + 0.03), Vector2(-r + 0.03, r - 0.03), Vector2(r - 0.03, r - 0.03)]:
		C.pata_torneada(g, pt.x, pt.y, 0.0, y_asiento - 0.03, p.oscuro, lod)
	# Asiento cilíndrico con borde redondeado.
	var perfil := [Vector2(0.001, y_asiento - 0.02), Vector2(r - 0.02, y_asiento - 0.02),
		Vector2(r, y_asiento - 0.005), Vector2(r, y_asiento + 0.005),
		Vector2(r - 0.02, y_asiento + 0.02), Vector2(0.001, y_asiento + 0.02)]
	g.lathe(Vector3(0, 0, 0), perfil, 14 if lod == 0 else 10, p.claro)
	# Anillo de refuerzo bajo el asiento: cuadrado que une las 4 patas.
	var rr := r - 0.03
	var y_anillo := y_asiento - 0.10
	var esquinas := [Vector2(-rr, -rr), Vector2(rr, -rr), Vector2(rr, rr), Vector2(-rr, rr)]
	for i in 4:
		var a2: Vector2 = esquinas[i]
		var b2: Vector2 = esquinas[(i + 1) % 4]
		C.travesaño(g, Vector3(a2.x, y_anillo, a2.y), Vector3(b2.x, y_anillo, b2.y), 0.018, p.oscuro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(0.36, y_asiento + 0.03, 0.36), "huella_xz": Vector2(0.36, 0.36),
		"categoria": "silla", "interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.02, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -r - 0.3)),
		},
		"colisiones": [
			{"forma": "caja", "tam": Vector3(r * 2, 0.10, r * 2), "transform": Transform3D(Basis(), Vector3(0, y_asiento - 0.04, 0))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 3.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.45, 0, 0.45),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## piso_bar_001 — taburete alto de bar (pata tubular, reposapiés).
static func piso_bar_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var metal := Color("3a3f45")
	var asiento := Color("5a4a38")
	var w := 0.40
	var d := 0.38
	var y_asiento := 0.75
	# Base de 4 patas + anillo reposapiés cuadrado que une las patas.
	var pts: Array = C.puntos_patas(w, d, 0.06)
	for pt in pts:
		C.pata_tubo(g, pt.x, pt.y, 0.0, y_asiento - 0.04, 0.018, metal, lod)
	var y_anillo := 0.26
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 4]
		C.travesaño(g, Vector3(a.x, y_anillo, a.y), Vector3(b.x, y_anillo, b.y), 0.014, metal, lod)
	# Asiento con borde.
	C.caja(g, Vector3(0, y_asiento, 0), Vector3(w, 0.04, d), asiento, lod, 0.015)
	C.caja(g, Vector3(0, y_asiento + 0.02, 0), Vector3(w - 0.06, 0.012, d - 0.06), C.cla(asiento, 0.1), lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_asiento + 0.03, d), "huella_xz": Vector2(w, d),
		"categoria": "silla", "interacciones": ["sentarse"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, y_asiento + 0.03, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.3)),
		},
		"colisiones": [
			{"forma": "caja", "tam": Vector3(w, y_asiento + 0.03, d), "transform": Transform3D(Basis(), Vector3(0, (y_asiento + 0.03) * 0.5, 0))},
		],
		"capacidad": 1, "soporte": "madera_metal", "movilidad": "movil", "masa_kg": 4.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.5, 0, 0.5),
		"destruccion": {"material": "madera_metal", "combustible": false, "resistencia": "media", "piezas": 5},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
