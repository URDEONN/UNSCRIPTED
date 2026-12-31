extends RefCounted
## Familia MUEBLES DE COCINA — Sprint 03E.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## lavaplatos_001 — mueble bajo con cubeta y grifería.
static func lavaplatos_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.80
	var d := 0.60
	var h := 0.85
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	# Puertas + cajón.
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 - 0.05, -d * 0.5 - 0.004), Vector3(w * 0.42, h - 0.24, 0.015), p.cuerpo, p.puerta, lod)
	C.cajón(g, Vector3(0, h - 0.08, -d * 0.5 - 0.004), w - 0.14, 0.13, 0.015, p.puerta, p.metal, lod)
	# Cubeta de acero embutida en la cubierta.
	var cb := Vector3(0, h + 0.02, -0.02)
	C.caja(g, cb, Vector3(0.55, 0.16, 0.45), Color("9aa0a4"), lod, 0.02)
	C.caja(g, cb + Vector3(0, 0.075, 0), Vector3(0.48, 0.02, 0.38), Color("7a9ab8"), lod, 0.008)
	# Grifería alta.
	g.cilindro_eje(Vector3(0, h + 0.05, -0.02 + 0.18), Vector3.UP, 0.016, 0.22, 8, p.metal)
	g.cilindro_eje(Vector3(0, h + 0.26, -0.02 + 0.18), Vector3.FORWARD, 0.014, 0.20, 8, p.metal)
	g.disco(Vector3(0, h + 0.27, -0.02 - 0.005), Vector3.FORWARD, 0.016, 0.015, 8, p.metal)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.14, 0.64), "huella_xz": Vector2(w, 0.64),
		"categoria": "cocina", "interacciones": ["lavar", " preparar", "almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.03, -0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.6)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.12, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.12) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 65.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.7),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 5},
	})


## lavaplatos_002 — doble cubeta con escurridor.
static func lavaplatos_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 1.00
	var d := 0.60
	var h := 0.85
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 - 0.05, -d * 0.5 - 0.004), Vector3(w * 0.42, h - 0.24, 0.015), p.cuerpo, p.puerta, lod)
	# Doble cubeta.
	for sx in [-1.0, 1.0]:
		var cb := Vector3(sx * w * 0.25, h + 0.02, -0.02)
		C.caja(g, cb, Vector3(0.40, 0.16, 0.45), Color("9aa0a4"), lod, 0.015)
		C.caja(g, cb + Vector3(0, 0.075, 0), Vector3(0.34, 0.02, 0.38), Color("7a9ab8"), lod, 0.008)
	# Escurridor a un lado.
	C.caja(g, Vector3(w * 0.5 - 0.18, h + 0.01, -0.02), Vector3(0.24, 0.02, 0.40), p.metal, lod, 0.005)
	for i in 5:
		C.caja(g, Vector3(w * 0.5 - 0.18 - 0.09 + i * 0.045, h + 0.025, -0.02), Vector3(0.015, 0.008, 0.38), p.metal, lod, 0.002)
	# Grifería.
	g.cilindro_eje(Vector3(0, h + 0.05, -0.02 + 0.18), Vector3.UP, 0.016, 0.22, 8, p.metal)
	g.cilindro_eje(Vector3(0, h + 0.26, -0.02 + 0.18), Vector3.FORWARD, 0.014, 0.22, 8, p.metal)
	g.disco(Vector3(0, h + 0.27, -0.02 - 0.01), Vector3.FORWARD, 0.016, 0.015, 8, p.metal)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.14, 0.64), "huella_xz": Vector2(w, 0.64),
		"categoria": "cocina", "interacciones": ["lavar", "preparar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.03, -0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.6)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.12, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.12) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 80.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.1, 0, 0.7),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 5},
	})


## mueble_cocina_001 — mueble bajo de 2 puertas y entrepaño.
static func mueble_cocina_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.60
	var h := 0.85
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	C.caja(g, Vector3(0, h + 0.01, 0), Vector3(w + 0.02, 0.025, d + 0.02), C.cla(p.puerta, 0.08), lod, 0.008)
	# Dos puertas.
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 - 0.02, -d * 0.5 - 0.004), Vector3(w * 0.44, h - 0.10, 0.015), p.cuerpo, p.puerta, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.02, h + 0.02, d + 0.02), "huella_xz": Vector2(w + 0.02, d + 0.02),
		"categoria": "cocina", "interacciones": ["almacenar", "apoyar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.02, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.02, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.02) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 45.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.7, 0, 0.6),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 4},
	})


## mueble_cocina_002 — mueble bajo con 3 cajones y puerta.
static func mueble_cocina_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.60
	var h := 0.85
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	C.caja(g, Vector3(0, h + 0.01, 0), Vector3(w + 0.02, 0.025, d + 0.02), C.cla(p.puerta, 0.08), lod, 0.008)
	# 3 cajones arriba + puerta abajo.
	for i in 3:
		var cy := h - 0.10 - i * 0.18
		C.cajón(g, Vector3(0, cy, -d * 0.5 - 0.004), w - 0.10, 0.14, 0.015, p.puerta, p.metal, lod)
	C.puerta_mueble(g, Vector3(0, 0.45, -d * 0.5 - 0.004), Vector3(w - 0.10, 0.55, 0.015), p.cuerpo, p.puerta, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.02, h + 0.02, d + 0.02), "huella_xz": Vector2(w + 0.02, d + 0.02),
		"categoria": "cocina", "interacciones": ["almacenar", "apoyar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.02, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.02, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.02) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 48.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.7, 0, 0.6),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 6},
	})


## mueble_cocina_003 — mueble bajo con puerta y estante abierto.
static func mueble_cocina_003(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.35
	var h := 0.85
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	C.caja(g, Vector3(0, h + 0.01, 0), Vector3(w + 0.02, 0.025, d + 0.02), C.cla(p.puerta, 0.08), lod, 0.008)
	# Estante abierto (2 niveles) + puerta inferior.
	for i in 2:
		C.estante(g, Vector3(0, h - 0.15 - i * 0.25, 0), w - 0.08, d - 0.06, 0.02, p.medio, lod)
	C.puerta_mueble(g, Vector3(0, 0.30, -d * 0.5 - 0.004), Vector3(w - 0.08, 0.40, 0.015), p.cuerpo, p.puerta, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.02, h + 0.02, d + 0.02), "huella_xz": Vector2(w + 0.02, d + 0.02),
		"categoria": "cocina", "interacciones": ["almacenar", "apoyar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.02, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.02, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.02) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 35.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.7, 0, 0.5),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 4},
	})


## mueble_aereo_001 — mueble aéreo con 2 puertas y repisa.
static func mueble_aereo_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.80
	var d := 0.35
	var h := 0.70
	var y := 1.45
	C.caja(g, Vector3(0, y + h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, y + h * 0.5, -d * 0.5 - 0.004), Vector3(w * 0.42, h - 0.08, 0.015), p.cuerpo, p.puerta, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, d), "huella_xz": Vector2(w, d),
		"categoria": "cocina", "interacciones": ["almacenar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, y + h * 0.5, -d * 0.5 - 0.5)),
			"montaje_pared": Transform3D(Basis(), Vector3(0, y + h * 0.5, d * 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, d), "transform": Transform3D(Basis(), Vector3(0, y + h * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 30.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.5),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 3},
	})


## mueble_aereo_002 — mueble aéreo con puertas y estantes internos visibles.
static func mueble_aereo_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.32
	var h := 0.90
	var y := 1.40
	C.caja(g, Vector3(0, y + h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	# Estantes internos (visibles desde el frente abierto arriba).
	for i in 3:
		C.estante(g, Vector3(0, y + 0.15 + i * 0.28, 0), w - 0.08, d - 0.06, 0.02, p.medio, lod)
	# Franja superior abierta (sin puerta).
	C.caja(g, Vector3(0, y + h + 0.015, 0), Vector3(w + 0.02, 0.03, d + 0.02), p.puerta, lod, 0.008)
	# Puerta inferior.
	C.puerta_mueble(g, Vector3(0, y + 0.35, -d * 0.5 - 0.004), Vector3(w - 0.06, 0.50, 0.015), p.cuerpo, p.puerta, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h + 0.03, d), "huella_xz": Vector2(w, d),
		"categoria": "cocina", "interacciones": ["almacenar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, y + h * 0.5, -d * 0.5 - 0.5)),
			"montaje_pared": Transform3D(Basis(), Vector3(0, y + h * 0.5, d * 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, d), "transform": Transform3D(Basis(), Vector3(0, y + h * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 28.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.7, 0, 0.5),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 3},
	})


## isla_cocina_001 — isla con tablero, cajones y repisa.
static func isla_cocina_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.60
	var d := 0.80
	var y_tope := 0.88
	# Patas + estructura.
	for pt in C.puntos_patas(w, d, 0.12):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.08, 0.06, p.oscuro, lod)
	# Cuerpo con cajones en ambos lados.
	C.caja(g, Vector3(0, y_tope - 0.30, 0), Vector3(w - 0.08, 0.50, d - 0.08), p.medio, lod, 0.015)
	# Cajones en ambas caras: frente (-Z) y fondo (+Z).
	for i in 2:
		var cy := y_tope - 0.15 - i * 0.20
		for sx in [-1.0, 1.0]:
			C.cajón(g, Vector3(sx * (w * 0.5 - 0.20), cy, -d * 0.5 + 0.03), 0.36, 0.14, 0.015, p.claro, p.oscuro, lod)
			C.cajón(g, Vector3(sx * (w * 0.5 - 0.20), cy, d * 0.5 - 0.03), 0.36, 0.14, 0.015, p.claro, p.oscuro, lod, 1.0)
	# Tablero grueso.
	C.caja(g, Vector3(0, y_tope - 0.025, 0), Vector3(w, 0.05, d), p.claro, lod, 0.015)
	# Repisa trasera baja.
	C.caja(g, Vector3(0, y_tope + 0.30, d * 0.5 - 0.10), Vector3(w * 0.7, 0.025, 0.18), p.medio, lod, 0.006)
	for sx in [-1.0, 1.0]:
		C.caja(g, Vector3(sx * w * 0.32, y_tope + 0.15, d * 0.5 - 0.10), Vector3(0.03, 0.30, 0.03), p.medio, lod, 0.005)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope + 0.33, d), "huella_xz": Vector2(w, d),
		"categoria": "cocina", "interacciones": ["preparar", "comer", "almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.6)),
			"acceso_2": Transform3D(Basis(), Vector3(0, 0, d * 0.5 + 0.6)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w - 0.06, 0.55, d - 0.06), "transform": Transform3D(Basis(), Vector3(0, y_tope - 0.32, 0))},
			{"forma": "box", "tam": Vector3(w, 0.06, d), "transform": Transform3D(Basis(), Vector3(0, y_tope - 0.03, 0))},
		],
		"capacidad": 2, "soporte": "madera", "movilidad": "movil", "masa_kg": 85.0,
		"colocacion": "libre", "espacio_libre": Vector3(1.8, 0, 1.4),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 10},
	})


## despensa_001 — alacena alta con 2 puertas y repisas.
static func despensa_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.90
	var d := 0.40
	var h := 2.00
	var y := 0.0
	# Patas cortas para que la alacena respire sobre el suelo.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			C.caja(g, Vector3(sx * (w * 0.5 - 0.05), 0.06, sz * (d * 0.5 - 0.05)), Vector3(0.06, 0.12, 0.06), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(0, y + h * 0.5 + 0.06, 0), Vector3(w, h - 0.10, d), p.cuerpo, lod, 0.015)
	# 2 puertas superiores + repisas abiertas inferiores.
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, y + h * 0.72, -d * 0.5 - 0.004), Vector3(w * 0.42, h * 0.50, 0.015), p.cuerpo, p.puerta, lod)
	for i in 3:
		C.estante(g, Vector3(0, y + 0.20 + i * 0.25, 0), w - 0.08, d - 0.06, 0.02, p.medio, lod)
	# Franja inferior con puerta.
	C.puerta_mueble(g, Vector3(0, y + 0.15, -d * 0.5 - 0.004), Vector3(w - 0.10, 0.30, 0.015), p.cuerpo, p.puerta, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h + 0.02, d), "huella_xz": Vector2(w, d),
		"categoria": "cocina", "interacciones": ["almacenar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + y, d), "transform": Transform3D(Basis(), Vector3(0, (h + y) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 75.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.0, 0, 0.6),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 5},
	})


## meson_cocina_001 — mesón corrido con zócalo y cubiertas.
static func meson_cocina_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 1.80
	var d := 0.60
	var h := 0.85
	# Cuerpo + zócalo + cubiertas en voladizo.
	C.caja(g, Vector3(0, h * 0.5, 0.03), Vector3(w, h, d - 0.06), p.cuerpo, lod, 0.012)
	C.caja(g, Vector3(0, 0.05, 0.03), Vector3(w - 0.04, 0.10, d - 0.10), p.metal, lod, 0.008)
	C.caja(g, Vector3(0, h + 0.015, 0), Vector3(w + 0.04, 0.03, d + 0.02), C.cla(p.puerta, 0.08), lod, 0.008)
	# Puertas dobles.
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 - 0.02, -d * 0.5 + 0.03 - 0.004), Vector3(w * 0.42, h - 0.12, 0.015), p.cuerpo, p.puerta, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.04, h + 0.03, d + 0.02), "huella_xz": Vector2(w + 0.04, d + 0.02),
		"categoria": "cocina", "interacciones": ["preparar", "almacenar", "apoyar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.03, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.6)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.03, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.03) * 0.5, 0.01))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 90.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.9, 0, 0.7),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 4},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
