extends RefCounted
## Familia ESCRITORIOS — Sprint 03E.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## escritorio_001 — escritorio clásico con cajones (piloto de categoría).
static func escritorio_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.20
	var d := 0.60
	var y_tope := 0.74
	for pt in C.puntos_patas(w, d, 0.07):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.05, 0.04, p.oscuro, lod)
	# Estructura: laterales + travesaños + tablero.
	C.caja(g, Vector3(-w * 0.5 + 0.04, y_tope - 0.14, 0), Vector3(0.05, 0.18, d - 0.10), p.medio, lod, 0.008)
	C.caja(g, Vector3(w * 0.5 - 0.04, y_tope - 0.14, 0), Vector3(0.05, 0.18, d - 0.10), p.medio, lod, 0.008)
	C.caja(g, Vector3(0, y_tope - 0.24, -d * 0.5 + 0.06), Vector3(w - 0.14, 0.05, 0.04), p.medio, lod, 0.006)
	C.caja(g, Vector3(0, y_tope - 0.05, 0), Vector3(w, 0.04, d), p.claro, lod, 0.01)
	# Cajonera derecha: pedestal bajo el tablero con 3 cajones.
	var cx := w * 0.5 - 0.30
	C.caja(g, Vector3(cx, 0.38, -0.02), Vector3(0.44, 0.56, d - 0.12), p.medio, lod, 0.01)
	for i in 3:
		var cy := 0.55 - i * 0.17
		C.cajón(g, Vector3(cx, cy, -d * 0.5 + 0.04), 0.40, 0.13, 0.015, p.claro, p.oscuro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "escritorio", "interacciones": ["trabajar", "escribir", "almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.45, -d * 0.5 - 0.32)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.07, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.07))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.07, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.07))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.07, (y_tope - 0.05) * 0.5, d * 0.5 - 0.07))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.07, (y_tope - 0.05) * 0.5, d * 0.5 - 0.07))},
			{"forma": "box", "tam": Vector3(0.50, 0.60, d - 0.10), "transform": Transform3D(Basis(), Vector3(cx, y_tope - 0.32, -0.02))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 35.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.3, 0, 1.0),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## escritorio_002 — escritorio minimalista de patas metal.
static func escritorio_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 1.40
	var d := 0.65
	var y_tope := 0.75
	for pt in C.puntos_patas(w, d, 0.08):
		C.pata_tubo(g, pt.x, pt.y, 0.0, y_tope - 0.03, 0.015, p.metal, lod)
	# Travesaño perimetral.
	var fy := y_tope - 0.08
	C.caja(g, Vector3(0, fy, -d * 0.5 + 0.03), Vector3(w - 0.14, 0.04, 0.03), p.metal, lod, 0.006)
	C.caja(g, Vector3(0, fy, d * 0.5 - 0.03), Vector3(w - 0.14, 0.04, 0.03), p.metal, lod, 0.006)
	C.caja(g, Vector3(-w * 0.5 + 0.03, fy, 0), Vector3(0.03, 0.04, d - 0.10), p.metal, lod, 0.006)
	C.caja(g, Vector3(w * 0.5 - 0.03, fy, 0), Vector3(0.03, 0.04, d - 0.10), p.metal, lod, 0.006)
	# Tablero.
	C.caja(g, Vector3(0, y_tope - 0.02, 0), Vector3(w, 0.04, d), p.puerta, lod, 0.012)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "escritorio", "interacciones": ["trabajar", "escribir"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.45, -d * 0.5 - 0.32)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.03, 0.05), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.08, (y_tope - 0.03) * 0.5, -d * 0.5 + 0.08))},
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.03, 0.05), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.08, (y_tope - 0.03) * 0.5, -d * 0.5 + 0.08))},
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.03, 0.05), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.08, (y_tope - 0.03) * 0.5, d * 0.5 - 0.08))},
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.03, 0.05), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.08, (y_tope - 0.03) * 0.5, d * 0.5 - 0.08))},
		],
		"capacidad": 1, "soporte": "metal_mdf", "movilidad": "movil", "masa_kg": 28.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.4, 0, 1.0),
		"destruccion": {"material": "metal_mdf", "combustible": false, "resistencia": "media", "piezas": 4},
	})


## escritorio_esquinero_001 — escritorio en L con torre.
static func escritorio_esquinero_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.50
	var d := 1.50
	var y_tope := 0.74
	# Dos tableros en L dentro de la huella w x d: fondo a lo largo de X,
	# retorno a lo largo de Z; el notch queda libre al frente-derecha.
	C.caja(g, Vector3(-0.15, y_tope - 0.02, -0.35), Vector3(w * 0.80, 0.04, d * 0.53), p.claro, lod, 0.012)
	C.caja(g, Vector3(w * 0.20, y_tope - 0.02, d * 0.20), Vector3(w * 0.60, 0.04, d * 0.60), p.claro, lod, 0.012)
	# Patas en las 4 esquinas exteriores + una en la unión de la L.
	for pt in [Vector2(-w * 0.48, -d * 0.48), Vector2(w * 0.28, -d * 0.48), Vector2(-w * 0.48, d * 0.48), Vector2(w * 0.48, d * 0.48), Vector2(w * 0.18, -d * 0.02)]:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.05, 0.045, p.oscuro, lod)
	# Torre con cajones en el rincón, desde el suelo hasta sobre el tablero.
	var tx := -w * 0.30
	var tz := -d * 0.30
	var torre_h := y_tope + 0.72
	C.caja(g, Vector3(tx, torre_h * 0.5, tz), Vector3(0.40, torre_h, 0.40), p.medio, lod, 0.012)
	for i in 2:
		C.cajón(g, Vector3(tx, 0.32 + i * 0.22, tz - 0.205), 0.34, 0.15, 0.015, p.claro, p.oscuro, lod)
	for i in 3:
		C.cajón(g, Vector3(tx, y_tope + 0.22 + i * 0.21, tz - 0.205), 0.34, 0.16, 0.015, p.claro, p.oscuro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(w, torre_h, d), "huella_xz": Vector2(w, d),
		"categoria": "escritorio", "interacciones": ["trabajar", "escribir", "almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(-w * 0.25, y_tope, -d * 0.25)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
			"asiento": Transform3D(Basis(), Vector3(-w * 0.25, 0.45, -d * 0.25 - 0.32)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(-w * 0.45, (y_tope - 0.05) * 0.5, -d * 0.45))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(w * 0.02, (y_tope - 0.05) * 0.5, -d * 0.45))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(-w * 0.45, (y_tope - 0.05) * 0.5, -d * 0.02))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(w * 0.45, (y_tope - 0.05) * 0.5, d * 0.05))},
			{"forma": "box", "tam": Vector3(0.40, torre_h, 0.40), "transform": Transform3D(Basis(), Vector3(tx, torre_h * 0.5, tz))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 60.0,
		"colocacion": "esquina", "espacio_libre": Vector3(1.5, 0, 1.5),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 8},
	})


## escritorio_pc_001 — escritorio con torre PC integrada (CPU bajo el tablero).
static func escritorio_pc_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.30
	var d := 0.65
	var y_tope := 0.74
	for pt in C.puntos_patas(w, d, 0.08):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.05, 0.04, p.oscuro, lod)
	# Estructura + tablero.
	C.caja(g, Vector3(0, y_tope - 0.05, 0), Vector3(w, 0.04, d), p.claro, lod, 0.01)
	C.caja(g, Vector3(0, y_tope - 0.18, -d * 0.5 + 0.05), Vector3(w - 0.16, 0.05, 0.04), p.medio, lod, 0.006)
	C.caja(g, Vector3(0, y_tope - 0.12, d * 0.5 - 0.05), Vector3(w - 0.16, 0.05, 0.04), p.medio, lod, 0.006)
	# Torre PC bajo el lado derecho.
	var tc := Vector3(w * 0.5 - 0.22, 0.0, 0.05)
	var torre_h := y_tope - 0.15
	C.caja(g, Vector3(tc.x, torre_h * 0.5, tc.z), Vector3(0.20, torre_h, 0.48), Color("2a2d30"), lod, 0.012)
	# Ventana lateral con brillo.
	C.caja(g, Vector3(tc.x - 0.101, torre_h * 0.6, tc.z), Vector3(0.004, torre_h * 0.4, 0.30), Color("3a4a55"), lod, 0.002)
	# Bandeja para teclado (deslizable) — bloque simple bajo el centro.
	C.caja(g, Vector3(0, y_tope - 0.09, 0.02), Vector3(0.50, 0.025, 0.16), p.medio, lod, 0.006)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "escritorio", "interacciones": ["trabajar", "computar", "escribir"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.45, -d * 0.5 - 0.32)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.08, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.08))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.08, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.08))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.08, (y_tope - 0.05) * 0.5, d * 0.5 - 0.08))},
			{"forma": "box", "tam": Vector3(0.06, y_tope - 0.05, 0.06), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.08, (y_tope - 0.05) * 0.5, d * 0.5 - 0.08))},
			{"forma": "box", "tam": Vector3(0.20, torre_h, 0.48), "transform": Transform3D(Basis(), Vector3(tc.x, torre_h * 0.5, tc.z))},
		],
		"capacidad": 1, "soporte": "madera_electrico", "movilidad": "movil", "masa_kg": 40.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.4, 0, 1.0),
		"destruccion": {"material": "madera_plastico", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## escritorio_estudiante_001 — escritorio escolar con repisa y cajón.
static func escritorio_estudiante_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.00
	var d := 0.50
	var y_tope := 0.72
	for pt in C.puntos_patas(w, d, 0.06):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.05, 0.04, p.medio, lod)
	# Tablero + travesaño frontal + cajón derecho.
	C.caja(g, Vector3(0, y_tope - 0.02, 0), Vector3(w, 0.04, d), p.claro, lod, 0.01)
	C.caja(g, Vector3(-w * 0.28, y_tope - 0.10, 0), Vector3(0.40, 0.16, d - 0.08), p.medio, lod, 0.008)
	C.cajón(g, Vector3(-w * 0.28, y_tope - 0.12, -d * 0.5 + 0.02), 0.36, 0.12, 0.015, p.claro, p.oscuro, lod)
	# Repisa trasera para libros.
	C.caja(g, Vector3(0, y_tope + 0.14, d * 0.5 - 0.06), Vector3(w - 0.06, 0.025, 0.12), p.medio, lod, 0.006)
	for sx in [-1.0, 1.0]:
		C.caja(g, Vector3(sx * (w * 0.5 - 0.05), y_tope + 0.07, d * 0.5 - 0.06), Vector3(0.03, 0.14, 0.03), p.medio, lod, 0.005)
	# Libros (2-3 cajas de colores en la repisa).
	var libros := [Color("8a4a3a"), Color("3a5a7a"), Color("5a7a4a")]
	for i in 3:
		C.caja(g, Vector3(-0.15 + i * 0.09, y_tope + 0.19 + (i % 2) * 0.02, d * 0.5 - 0.06), Vector3(0.06, 0.10 + i * 0.015, 0.16), libros[i], lod, 0.004)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 1.00, 0.60), "huella_xz": Vector2(w, 0.60),
		"categoria": "escritorio", "interacciones": ["estudiar", "escribir"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.45)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.45, -d * 0.5 - 0.30)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.05, 0.05), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.06, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.06))},
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.05, 0.05), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.06, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.06))},
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.05, 0.05), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.06, (y_tope - 0.05) * 0.5, d * 0.5 - 0.06))},
			{"forma": "box", "tam": Vector3(0.05, y_tope - 0.05, 0.05), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.06, (y_tope - 0.05) * 0.5, d * 0.5 - 0.06))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 22.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.1, 0, 0.9),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 4},
	})


## escritorio_oficina_001 — escritorio de oficina con panel divisorio bajo.
static func escritorio_oficina_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 1.50
	var d := 0.70
	var y_tope := 0.74
	# Patas tipo panel (cajas anchas).
	C.caja(g, Vector3(-w * 0.5 + 0.05, y_tope * 0.5, 0), Vector3(0.06, y_tope, d - 0.08), p.metal, lod, 0.008)
	C.caja(g, Vector3(w * 0.5 - 0.05, y_tope * 0.5, 0), Vector3(0.06, y_tope, d - 0.08), p.metal, lod, 0.008)
	# Tablero + travesaños.
	C.caja(g, Vector3(0, y_tope - 0.02, 0), Vector3(w, 0.04, d), p.puerta, lod, 0.012)
	C.caja(g, Vector3(0, y_tope - 0.10, -d * 0.5 + 0.04), Vector3(w - 0.12, 0.05, 0.04), p.metal, lod, 0.006)
	C.caja(g, Vector3(0, y_tope - 0.10, d * 0.5 - 0.04), Vector3(w - 0.12, 0.05, 0.04), p.metal, lod, 0.006)
	# Panel divisorio trasero bajo (estilo oficina).
	C.caja(g, Vector3(0, y_tope + 0.22, d * 0.5 - 0.03), Vector3(w * 0.6, 0.44, 0.03), p.puerta, lod, 0.008)
	C.caja(g, Vector3(0, y_tope + 0.44, d * 0.5 - 0.03), Vector3(w * 0.6, 0.02, 0.05), p.metal, lod, 0.004)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope + 0.46, d), "huella_xz": Vector2(w, d),
		"categoria": "escritorio", "interacciones": ["trabajar", "escribir"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
			"asiento": Transform3D(Basis(), Vector3(0, 0.45, -d * 0.5 - 0.32)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.06, y_tope, 0.06), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.05, y_tope * 0.5, 0))},
			{"forma": "box", "tam": Vector3(0.06, y_tope, 0.06), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.05, y_tope * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w * 0.6, 0.44, 0.03), "transform": Transform3D(Basis(), Vector3(0, y_tope + 0.22, d * 0.5 - 0.03))},
		],
		"capacidad": 1, "soporte": "metal_mdf", "movilidad": "movil", "masa_kg": 42.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.5, 0, 1.0),
		"destruccion": {"material": "metal_mdf", "combustible": false, "resistencia": "media", "piezas": 4},
	})


## escritorio_003 — escritorio simple de 1.20 m con cajones derechos.
static func escritorio_003(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.20
	var d := 0.60
	var y_tope := 0.74
	for pt in C.puntos_patas(w, d, 0.08):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.18, 0.05, p.oscuro, lod)
	# Tablero + zócalo frontal.
	C.caja(g, Vector3(0, y_tope - 0.015, 0), Vector3(w, 0.03, d), p.claro, lod, 0.012)
	# Panel lateral izquierdo + cajones derechos.
	C.caja(g, Vector3(-w * 0.5 + 0.05, y_tope * 0.5 - 0.05, 0), Vector3(0.04, y_tope - 0.20, d - 0.08), p.medio, lod, 0.008)
	for i in 3:
		C.cajón(g, Vector3(w * 0.5 - 0.20, y_tope - 0.22 - i * 0.15, -d * 0.5 - 0.004), 0.34, 0.11, 0.015, p.claro, p.oscuro, lod)
	# Cableera trasera.
	C.caja(g, Vector3(0, y_tope - 0.10, d * 0.5 - 0.04), Vector3(w - 0.20, 0.05, 0.04), p.oscuro, lod, 0.006)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "escritorio", "interacciones": ["trabajar", "apoyar", "sentarse"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"asiento": Transform3D(Basis(), Vector3(0.30, 0, -d * 0.5 - 0.45)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w - 0.20, y_tope - 0.18, d - 0.08), "transform": Transform3D(Basis(), Vector3(0, (y_tope - 0.18) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(w, 0.03, d), "transform": Transform3D(Basis(), Vector3(0, y_tope - 0.015, 0))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 35.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.3, 0, 0.8),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 7},
	})


## escritorio_pc_002 — escritorio con torre bajo el tablero (CPU dedicada).
static func escritorio_pc_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 1.40
	var d := 0.70
	var y_tope := 0.74
	# Patas + travesaños.
	for pt in C.puntos_patas(w, d, 0.08):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.20, 0.05, p.oscuro, lod)
	for sx in [-1.0, 1.0]:
		C.travesaño(g, Vector3(sx * (w * 0.5 - 0.08), 0.25, -d * 0.5 + 0.08), Vector3(sx * (w * 0.5 - 0.08), 0.25, d * 0.5 - 0.08), 0.04, p.oscuro, lod)
	# Tablero.
	C.caja(g, Vector3(0, y_tope - 0.015, 0), Vector3(w, 0.03, d), p.puerta, lod, 0.012)
	# Torre bajo el tablero (lado derecho).
	var tx := w * 0.5 - 0.20
	C.caja(g, Vector3(tx, 0.35, d * 0.5 - 0.18), Vector3(0.18, 0.50, 0.42), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(tx, 0.58, d * 0.5 - 0.18), Vector3(0.16, 0.02, 0.38), p.metal, lod, 0.005)
	for i in 2:
		C.caja(g, Vector3(tx, 0.30 + i * 0.12, d * 0.5 - 0.395), Vector3(0.12, 0.08, 0.01), p.metal, lod, 0.003)
	# Bandeja de cables inferior.
	C.caja(g, Vector3(0, 0.08, 0), Vector3(w - 0.30, 0.05, d - 0.20), p.cuerpo, lod, 0.01)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "escritorio", "interacciones": ["trabajar", "apoyar", "sentarse"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"asiento": Transform3D(Basis(), Vector3(-0.30, 0, -d * 0.5 - 0.45)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w - 0.20, 0.50, d - 0.16), "transform": Transform3D(Basis(), Vector3(-0.05, 0.40, 0))},
			{"forma": "box", "tam": Vector3(0.18, 0.52, 0.42), "transform": Transform3D(Basis(), Vector3(tx, 0.35, d * 0.5 - 0.18))},
			{"forma": "box", "tam": Vector3(w, 0.03, d), "transform": Transform3D(Basis(), Vector3(0, y_tope - 0.015, 0))},
		],
		"capacidad": 1, "soporte": "lacado", "movilidad": "movil", "masa_kg": 45.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.5, 0, 0.8),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 7},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
