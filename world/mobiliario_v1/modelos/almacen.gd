extends RefCounted
## Familia ALMACENAMIENTO — Sprint 03E: armarios, cómodas, estanterías, zapatero.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## armario_001 — armario ropero de 2 puertas con zócalo.
static func armario_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.20
	var d := 0.60
	var h := 2.00
	# Zócalo + cuerpo.
	C.caja(g, Vector3(0, 0.05, 0), Vector3(w - 0.02, 0.10, d - 0.02), p.oscuro, lod, 0.008)
	C.caja(g, Vector3(0, h * 0.5 + 0.05, 0), Vector3(w, h, d), p.medio, lod, 0.015)
	# Cornisas superior e inferior.
	C.caja(g, Vector3(0, h + 0.045, 0), Vector3(w + 0.04, 0.05, d + 0.04), p.oscuro, lod, 0.008)
	C.caja(g, Vector3(0, 0.14, 0), Vector3(w + 0.02, 0.05, d + 0.02), p.oscuro, lod, 0.008)
	# 2 puertas con panel central.
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 + 0.05, -d * 0.5 - 0.004), Vector3(w * 0.44, h - 0.16, 0.02), p.medio, p.claro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.04, h + 0.08, d + 0.04), "huella_xz": Vector2(w + 0.04, d + 0.04),
		"categoria": "almacen", "interacciones": ["abrir", "guardar", "colgar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.6)),
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.08, 0)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.08, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.08) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "movil", "masa_kg": 85.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.4, 0, 0.9),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## armario_002 — armario de 3 puertas con manijas verticales.
static func armario_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 1.50
	var d := 0.60
	var h := 2.00
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	C.caja(g, Vector3(0, h + 0.03, 0), Vector3(w + 0.03, 0.04, d + 0.03), p.metal, lod, 0.006)
	# 3 puertas.
	for i in 3:
		var px := -w * 0.33 + i * w * 0.33
		C.puerta_mueble(g, Vector3(px, h * 0.5, -d * 0.5 - 0.004), Vector3(w / 3.0 - 0.05, h - 0.10, 0.015), p.cuerpo, p.puerta, lod)
		# Manija vertical.
		g.cilindro_eje(Vector3(px - w / 6.0 + 0.03, h * 0.5 - 0.25, -d * 0.5 - 0.035), Vector3.UP, 0.010, 0.40, 6, p.metal)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.03, h + 0.04, d + 0.03), "huella_xz": Vector2(w + 0.03, d + 0.03),
		"categoria": "almacen", "interacciones": ["abrir", "guardar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.6)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.04, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.04) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 110.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.7, 0, 0.9),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 5},
	})


## armario_003 — armario con puertas de vidrio (vitrina).
static func armario_003(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.00
	var d := 0.45
	var h := 1.80
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.oscuro, lod, 0.012)
	C.caja(g, Vector3(0, h + 0.03, 0), Vector3(w + 0.03, 0.04, d + 0.03), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.oscuro, lod, 0.006)
	# Puertas de vidrio con marco.
	for sx in [-1.0, 1.0]:
		var pc := Vector3(sx * w * 0.26, h * 0.55, -d * 0.5 - 0.004)
		var pt := Vector3(w * 0.42, h - 0.30, 0.015)
		# Marco.
		C.caja(g, pc + Vector3(0, pt.y * 0.5 - 0.02, 0), Vector3(pt.x, 0.04, 0.012), p.medio, lod, 0.004)
		C.caja(g, pc + Vector3(0, -pt.y * 0.5 + 0.02, 0), Vector3(pt.x, 0.04, 0.012), p.medio, lod, 0.004)
		C.caja(g, pc + Vector3(-pt.x * 0.5 + 0.02, 0, 0), Vector3(0.04, pt.y, 0.012), p.medio, lod, 0.004)
		C.caja(g, pc + Vector3(pt.x * 0.5 - 0.02, 0, 0), Vector3(0.04, pt.y, 0.012), p.medio, lod, 0.004)
		# Vidrio.
		C.caja(g, pc, Vector3(pt.x - 0.06, pt.y - 0.06, 0.008), Color("b8d0d8"), lod, 0.002)
		# Estantes internos visibles.
		for i in 3:
			C.estante(g, Vector3(pc.x, h * 0.30 + i * 0.35, -d * 0.5 + 0.12), pt.x - 0.10, d - 0.15, 0.015, p.medio, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h + 0.03, d + 0.02), "huella_xz": Vector2(w, d + 0.02),
		"categoria": "almacen", "interacciones": ["abrir", "exhibir", "guardar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.03, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.03) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "fijo", "masa_kg": 70.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.2, 0, 0.7),
		"destruccion": {"material": "madera_vidrio", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## comoda_001 — cómoda de 4 cajones con tiradores.
static func comoda_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.00
	var d := 0.48
	var h := 0.90
	# Patas + cuerpo.
	for pt in C.puntos_patas(w, d, 0.06):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.10, 0.04, p.oscuro, lod)
	C.caja(g, Vector3(0, h * 0.5 + 0.05, 0), Vector3(w, h, d), p.medio, lod, 0.015)
	C.caja(g, Vector3(0, h + 0.04, 0), Vector3(w + 0.03, 0.04, d + 0.03), p.oscuro, lod, 0.006)
	# 4 cajones (2 columnas x 2 filas) dentro del cuerpo.
	for c in 2:
		for f in 2:
			var cx := -w * 0.25 + c * w * 0.5
			var cy := 0.30 + (1 - f) * 0.36
			C.cajón(g, Vector3(cx, cy, -d * 0.5 - 0.004), w * 0.44, 0.34, 0.015, p.claro, p.oscuro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.03, h + 0.06, d + 0.03), "huella_xz": Vector2(w + 0.03, d + 0.03),
		"categoria": "almacen", "interacciones": ["abrir_cajon", "guardar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.06, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.06, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.06) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "movil", "masa_kg": 55.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.2, 0, 0.7),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 7},
	})


## comoda_002 — cómoda baja con puertas y estantes.
static func comoda_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.20
	var d := 0.45
	var h := 0.75
	for pt in C.puntos_patas(w, d, 0.07):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.10, 0.04, p.oscuro, lod)
	C.caja(g, Vector3(0, h * 0.5 + 0.05, 0), Vector3(w, h, d), p.medio, lod, 0.015)
	C.caja(g, Vector3(0, h + 0.035, 0), Vector3(w + 0.03, 0.035, d + 0.03), p.oscuro, lod, 0.006)
	# 2 puertas + 1 cajón superior, sin solapes.
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 + 0.05, -d * 0.5 - 0.004), Vector3(w * 0.44, h - 0.35, 0.015), p.medio, p.claro, lod)
	C.cajón(g, Vector3(0, h - 0.06, -d * 0.5 - 0.004), w - 0.10, 0.12, 0.015, p.claro, p.oscuro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.03, h + 0.05, d + 0.03), "huella_xz": Vector2(w + 0.03, d + 0.03),
		"categoria": "almacen", "interacciones": ["abrir", "guardar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.05, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.05, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.05) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "movil", "masa_kg": 45.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.4, 0, 0.6),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## estanteria_001 — estantería de 5 repisas con panel trasero.
static func estanteria_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.90
	var d := 0.35
	var h := 1.80
	# Panel trasero + laterales + repisas.
	C.caja(g, Vector3(0, h * 0.5, d * 0.5 - 0.015), Vector3(w, h, 0.03), p.medio, lod, 0.008)
	for sx in [-1.0, 1.0]:
		C.caja(g, Vector3(sx * (w * 0.5 - 0.02), h * 0.5, 0), Vector3(0.04, h, d), p.medio, lod, 0.006)
	C.caja(g, Vector3(0, 0.02, 0), Vector3(w, 0.04, d), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(0, h - 0.02, 0), Vector3(w, 0.04, d), p.oscuro, lod, 0.006)
	for i in 5:
		C.estante(g, Vector3(0, 0.10 + i * 0.33, 0), w - 0.06, d - 0.05, 0.025, p.claro, lod)
	# Libros de muestra en algunas repisas (LOD0/1).
	if lod < 2:
		var colores := [Color("8a4a3a"), Color("3a5a7a"), Color("5a7a4a"), Color("b5923c"), Color("6a5a72")]
		for i in 4:
			var y := 0.10 + i * 0.33 + 0.15
			var nb := 3 + i % 3
			for j in nb:
				var bx := -w * 0.4 + j * 0.08 + (i % 2) * 0.03
				C.caja(g, Vector3(bx, y, -d * 0.5 + 0.10), Vector3(0.05, 0.22 + (j % 2) * 0.05, 0.14), colores[(i + j) % colores.size()], lod, 0.003)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "almacen", "interacciones": ["guardar", "exhibir"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, 0.04), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, d * 0.5 - 0.015))},
			{"forma": "box", "tam": Vector3(0.04, h, d), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.02, h * 0.5, 0))},
			{"forma": "box", "tam": Vector3(0.04, h, d), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.02, h * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "fijo", "masa_kg": 40.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.1, 0, 0.6),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 8},
	})


## estanteria_002 — estantería modular de cubos (2x3).
static func estanteria_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.90
	var d := 0.35
	var h := 1.80
	# Estructura de cubos: montantes + travesaños horizontales.
	var cols := 3
	var rows := 3
	var cw := (w - 0.03) / cols
	var ch := h / rows
	for c in cols + 1:
		var x := -w * 0.5 + 0.015 + c * cw
		C.caja(g, Vector3(x, h * 0.5, 0), Vector3(0.03, h, d), p.medio, lod, 0.005)
	for r in rows + 1:
		var y := r * ch
		if r == 0:
			y = 0.015
		elif r == rows:
			y = h - 0.015
		C.caja(g, Vector3(0, y, -d * 0.5 + 0.015), Vector3(w, 0.03, 0.03), p.medio, lod, 0.005)
		C.caja(g, Vector3(0, y, d * 0.5 - 0.015), Vector3(w, 0.03, 0.03), p.medio, lod, 0.005)
		C.caja(g, Vector3(-w * 0.5 + 0.015, y, 0), Vector3(0.03, 0.03, d), p.medio, lod, 0.005)
		C.caja(g, Vector3(w * 0.5 - 0.015, y, 0), Vector3(0.03, 0.03, d), p.medio, lod, 0.005)
	# Fondo (panel trasero fino).
	C.caja(g, Vector3(0, h * 0.5, d * 0.5 - 0.02), Vector3(w - 0.06, h - 0.06, 0.02), p.oscuro, lod, 0.004)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "almacen", "interacciones": ["guardar", "exhibir"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, 0.04), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, d * 0.5 - 0.02))},
			{"forma": "box", "tam": Vector3(0.04, h, d), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.02, h * 0.5, 0))},
			{"forma": "box", "tam": Vector3(0.04, h, d), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.02, h * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "fijo", "masa_kg": 35.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.1, 0, 0.6),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 10},
	})


## zapatero_001 — zapatero bajo con repisas inclinadas.
static func zapatero_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.80
	var d := 0.35
	var h := 0.90
	# Cuerpo + zócalo.
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.medio, lod, 0.012)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.03, 0.08, d - 0.03), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(0, h + 0.02, 0), Vector3(w + 0.02, 0.04, d + 0.02), p.oscuro, lod, 0.006)
	# Repisas inclinadas para zapatos (3 niveles, frente abierto).
	for i in 3:
		var y := 0.18 + i * 0.28
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(20.0))
		g.caja_orientada(Vector3(0, y, -d * 0.5 + 0.08), Vector3(w - 0.10, 0.02, d * 0.7), tilt, p.claro)
	# Zapatos de muestra (cajas pequeñas) en la repisa inferior.
	if lod < 2:
		var colores := [Color("3a3f45"), Color("5a4a3a"), Color("2e3440"), Color("6a5a44")]
		for i in 4:
			C.caja(g, Vector3(-0.30 + i * 0.18, 0.20, -d * 0.5 + 0.10), Vector3(0.09, 0.07, 0.22), colores[i], lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.02, h + 0.04, d + 0.02), "huella_xz": Vector2(w + 0.02, d + 0.02),
		"categoria": "almacen", "interacciones": ["guardar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.04, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.04) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "movil", "masa_kg": 30.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.5),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 5},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
