extends RefCounted
## Familia DECORACIÓN — Sprint 03E: lámparas, alfombras, plantas, cuadro, espejo, cortinas.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## lampara_pie_001 — lámpara de pie con pantalla de tela.
static func lampara_pie_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var metal := Color("3a3f45")
	var tela := Color("d9c9a8")
	# Base circular + pie + pantalla cónica.
	g.disco(Vector3(0, 0.015, 0), Vector3.UP, 0.14, 0.03, 10 if lod == 0 else 8, metal)
	g.cilindro_eje(Vector3(0, 0.03, 0), Vector3.UP, 0.012, 1.30, 8, metal)
	# Pantalla: lathe cónico abierto abajo.
	var pantalla := [Vector2(0.001, 1.32), Vector2(0.16, 1.32), Vector2(0.14, 1.55), Vector2(0.19, 1.62), Vector2(0.001, 1.62)]
	g.lathe(Vector3(0, 0, 0), pantalla, 12 if lod == 0 else 10, tela)
	# Detalle interior (brillo cálido — solo LOD0).
	if lod == 0:
		g.disco(Vector3(0, 1.33, 0), Vector3.UP, 0.12, 0.01, 10, Color("f0d9a0"))
	return _spec(g, {
		"dimensiones_m": Vector3(0.40, 1.62, 0.40), "huella_xz": Vector2(0.40, 0.40),
		"categoria": "decoracion", "interacciones": ["iluminar", "encender"],
		"anclajes": {
			"luz": Transform3D(Basis(), Vector3(0, 1.40, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -0.45)),
		},
		"colisiones": [
			{"forma": "cilindro", "radio": 0.15, "alto": 1.62, "transform": Transform3D(Basis(), Vector3(0, 0.81, 0))},
		],
		"capacidad": 0, "soporte": "electricidad", "movilidad": "movil", "masa_kg": 6.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.5, 0, 0.5),
		"destruccion": {"material": "metal_tela", "combustible": true, "resistencia": "baja", "piezas": 3},
	})


## lampara_mesa_001 — lámpara de mesa pequeña.
static func lampara_mesa_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var metal := Color("6a5a44")
	var tela := Color("c9b8a0")
	g.disco(Vector3(0, 0.012, 0), Vector3.UP, 0.07, 0.025, 8 if lod == 0 else 6, metal)
	g.cilindro_eje(Vector3(0, 0.02, 0), Vector3.UP, 0.008, 0.28, 6, metal)
	var pantalla := [Vector2(0.001, 0.28), Vector2(0.09, 0.28), Vector2(0.08, 0.36), Vector2(0.11, 0.42), Vector2(0.001, 0.42)]
	g.lathe(Vector3(0, 0, 0), pantalla, 10 if lod == 0 else 8, tela)
	if lod == 0:
		g.disco(Vector3(0, 0.29, 0), Vector3.UP, 0.07, 0.008, 8, Color("f0d9a0"))
	return _spec(g, {
		"dimensiones_m": Vector3(0.24, 0.42, 0.24), "huella_xz": Vector2(0.24, 0.24),
		"categoria": "decoracion", "interacciones": ["iluminar", "encender"],
		"anclajes": {
			"luz": Transform3D(Basis(), Vector3(0, 0.35, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -0.3)),
		},
		"colisiones": [
			{"forma": "cilindro", "radio": 0.11, "alto": 0.42, "transform": Transform3D(Basis(), Vector3(0, 0.21, 0))},
		],
		"capacidad": 0, "soporte": "electricidad", "movilidad": "movil", "masa_kg": 1.5,
		"colocacion": "sobre_mueble", "espacio_libre": Vector3(0.3, 0, 0.3),
		"destruccion": {"material": "metal_tela", "combustible": true, "resistencia": "baja", "piezas": 3},
	})


## lampara_techo_001 — lámpara de techo colgante (anclaje en el techo).
static func lampara_techo_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var metal := Color("2a2d30")
	var vidrio := Color("e8d9b8")
	# Cable + tulipa.
	g.cilindro_eje(Vector3(0, -0.55, 0), Vector3.UP, 0.005, 0.55, 4, metal)
	var tulipa := [Vector2(0.001, -0.60), Vector2(0.22, -0.60), Vector2(0.19, -0.30), Vector2(0.13, -0.22), Vector2(0.001, -0.22)]
	g.lathe(Vector3(0, 0, 0), tulipa, 14 if lod == 0 else 10, vidrio)
	# Portalámparas.
	C.caja(g, Vector3(0, -0.005, 0), Vector3(0.08, 0.02, 0.08), metal, lod, 0.004)
	return _spec(g, {
		"dimensiones_m": Vector3(0.44, 0.60, 0.44), "huella_xz": Vector2(0.08, 0.08),
		"categoria": "decoracion", "interacciones": ["iluminar", "encender"],
		"anclajes": {
			"techo": Transform3D(Basis(), Vector3(0, 0, 0)),
			"luz": Transform3D(Basis(), Vector3(0, -0.40, 0)),
		},
		"colisiones": [],
		"capacidad": 0, "soporte": "electricidad", "movilidad": "fijo", "masa_kg": 1.2,
		"colocacion": "techo", "espacio_libre": Vector3(0.5, 0, 0.5),
		"destruccion": {"material": "metal_vidrio", "combustible": false, "resistencia": "baja", "piezas": 3},
	})


## alfombra_001 — alfombra rectangular con borde.
static func alfombra_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var w := 2.0
	var d := 1.4
	var c1 := Color("8a5a44")
	var c2 := Color("a87a58")
	var c3 := Color("6a4a38")
	# Base + franjas de patrón.
	C.caja(g, Vector3(0, 0.008, 0), Vector3(w, 0.016, d), c1, lod, 0.004)
	# Borde.
	C.caja(g, Vector3(0, 0.018, -d * 0.5 + 0.05), Vector3(w - 0.10, 0.008, 0.10), c2, lod, 0.002)
	C.caja(g, Vector3(0, 0.018, d * 0.5 - 0.05), Vector3(w - 0.10, 0.008, 0.10), c2, lod, 0.002)
	C.caja(g, Vector3(-w * 0.5 + 0.05, 0.018, 0), Vector3(0.10, 0.008, d - 0.10), c2, lod, 0.002)
	C.caja(g, Vector3(w * 0.5 - 0.05, 0.018, 0), Vector3(0.10, 0.008, d - 0.10), c2, lod, 0.002)
	# Rombo central.
	if lod < 2:
		var b := Basis(Vector3.UP, PI / 4.0)
		g.caja_orientada(Vector3(0, 0.020, 0), Vector3(0.9, 0.006, 0.9), b, c3)
		g.caja_orientada(Vector3(0, 0.024, 0), Vector3(0.5, 0.005, 0.5), b, c2)
	return _spec(g, {
		"dimensiones_m": Vector3(w, 0.03, d), "huella_xz": Vector2(w, d),
		"categoria": "decoracion", "interacciones": ["pisar", "decorar"],
		"anclajes": {},
		"colisiones": [],
		"capacidad": 0, "soporte": "tela", "movilidad": "movil", "masa_kg": 4.0,
		"colocacion": "libre", "espacio_libre": Vector3.ZERO,
		"destruccion": {"material": "tela", "combustible": true, "resistencia": "baja", "piezas": 1},
	})


## alfombra_002 — alfombra redonda.
static func alfombra_002(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var r := 0.90
	var c1 := Color("5a6a72")
	var c2 := Color("8a9aa4")
	g.disco(Vector3(0, 0.008, 0), Vector3.UP, r, 0.016, 16 if lod == 0 else 12, c1)
	if lod < 2:
		g.disco(Vector3(0, 0.018, 0), Vector3.UP, r * 0.7, 0.008, 14 if lod == 0 else 10, c2)
		g.disco(Vector3(0, 0.022, 0), Vector3.UP, r * 0.4, 0.006, 12 if lod == 0 else 8, c1)
	return _spec(g, {
		"dimensiones_m": Vector3(r * 2, 0.03, r * 2), "huella_xz": Vector2(r * 2, r * 2),
		"categoria": "decoracion", "interacciones": ["pisar", "decorar"],
		"anclajes": {},
		"colisiones": [],
		"capacidad": 0, "soporte": "tela", "movilidad": "movil", "masa_kg": 3.0,
		"colocacion": "libre", "espacio_libre": Vector3.ZERO,
		"destruccion": {"material": "tela", "combustible": true, "resistencia": "baja", "piezas": 1},
	})


## planta_interior_001 — planta en maceta (suculenta/geometría low poly).
static func planta_interior_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var maceta := Color("a86a50")
	var hoja := Color("4a7a4f")
	var hoja2 := Color("5a8a5a")
	# Maceta: lathe perfil.
	var mac := [Vector2(0.001, 0.0), Vector2(0.10, 0.0), Vector2(0.12, 0.02),
		Vector2(0.13, 0.18), Vector2(0.14, 0.20), Vector2(0.13, 0.22),
		Vector2(0.11, 0.20), Vector2(0.10, 0.18), Vector2(0.001, 0.16)]
	g.lathe(Vector3.ZERO, mac, 12 if lod == 0 else 8, maceta)
	# Tierra.
	g.disco(Vector3(0, 0.18, 0), Vector3.UP, 0.10, 0.01, 10, Color("4a3828"))
	# Hojas: varias cajas orientadas radialmente (estilo low poly).
	var n_hojas := 7 if lod == 0 else 5
	for i in n_hojas:
		var ang := TAU * i / n_hojas
		var alto := 0.28 + (i % 3) * 0.06
		var dir := Vector3(cos(ang), 0, sin(ang))
		var centro := Vector3(0, 0.30 + alto * 0.5, 0) + dir * 0.04
		var b := Basis.looking_at(dir, Vector3.UP)
		var tam := Vector3(0.07, alto, 0.03)
		g.caja_orientada(centro, tam, b, hoja if i % 2 == 0 else hoja2)
	return _spec(g, {
		"dimensiones_m": Vector3(0.30, 0.65, 0.30), "huella_xz": Vector2(0.30, 0.30),
		"categoria": "decoracion", "interacciones": ["decorar", "regar"],
		"anclajes": {},
		"colisiones": [
			{"forma": "cilindro", "radio": 0.13, "alto": 0.22, "transform": Transform3D(Basis(), Vector3(0, 0.11, 0))},
		],
		"capacidad": 0, "soporte": "tierra", "movilidad": "movil", "masa_kg": 3.0,
		"colocacion": "sobre_mueble", "espacio_libre": Vector3.ZERO,
		"destruccion": {"material": "tierra_planta", "combustible": true, "resistencia": "baja", "piezas": 3},
	})


## planta_interior_002 — planta colgante (enrejado + hojas caídas).
static func planta_interior_002(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var hoja := Color("5a8a5a")
	var hoja2 := Color("6a9a6a")
	var maceta := Color("8a8a84")
	# Maceta colgante (lathe invertido).
	var mac := [Vector2(0.001, 0.0), Vector2(0.11, 0.0), Vector2(0.13, -0.12),
		Vector2(0.14, -0.16), Vector2(0.12, -0.18), Vector2(0.001, -0.14)]
	g.lathe(Vector3.ZERO, mac, 10 if lod == 0 else 8, maceta)
	# Cadenas hacia arriba hasta el punto de colgado (origen = techo).
	for sx in [-1.0, 1.0]:
		g.cilindro_eje(Vector3(sx * 0.08, -0.15, 0), Vector3.UP, 0.004, 0.15, 4, maceta)
	g.disco(Vector3(0, -0.005, 0), Vector3.UP, 0.02, 0.01, 6, maceta)
	# Hojas colgantes: cajas orientadas hacia abajo-afuera.
	var n := 6 if lod == 0 else 4
	for i in n:
		var ang := TAU * i / n
		var dir := Vector3(cos(ang), -0.4, sin(ang)).normalized()
		var centro := Vector3(0, -0.22, 0) + dir * 0.10
		var b := Basis.looking_at(dir, Vector3.UP)
		g.caja_orientada(centro, Vector3(0.06, 0.25, 0.025), b, hoja if i % 2 == 0 else hoja2)
	return _spec(g, {
		"dimensiones_m": Vector3(0.32, 0.42, 0.32), "huella_xz": Vector2(0.10, 0.10),
		"categoria": "decoracion", "interacciones": ["decorar", "colgar"],
		"anclajes": {
			"techo": Transform3D(Basis(), Vector3(0, 0, 0)),
		},
		"colisiones": [],
		"capacidad": 0, "soporte": "tierra", "movilidad": "fijo", "masa_kg": 2.0,
		"colocacion": "techo", "espacio_libre": Vector3.ZERO,
		"destruccion": {"material": "tierra_planta", "combustible": true, "resistencia": "baja", "piezas": 3},
	})


## cuadro_001 — cuadro con marco y lienzo.
static func cuadro_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var marco := Color("6a4a30")
	var lienzo := Color("7a8a9a")
	var w := 0.60
	var h := 0.45
	# Lienzo + marco.
	C.caja(g, Vector3(0, 0, 0), Vector3(w - 0.08, h - 0.08, 0.02), lienzo, lod, 0.004)
	var mw := 0.04
	C.caja(g, Vector3(0, h * 0.5 - mw * 0.5, 0), Vector3(w, mw, 0.03), marco, lod, 0.006)
	C.caja(g, Vector3(0, -h * 0.5 + mw * 0.5, 0), Vector3(w, mw, 0.03), marco, lod, 0.006)
	C.caja(g, Vector3(-w * 0.5 + mw * 0.5, 0, 0), Vector3(mw, h - mw * 2, 0.03), marco, lod, 0.006)
	C.caja(g, Vector3(w * 0.5 - mw * 0.5, 0, 0), Vector3(mw, h - mw * 2, 0.03), marco, lod, 0.006)
	# Detalle central (línea).
	C.caja(g, Vector3(0, 0, -0.012), Vector3(w * 0.5, 0.02, 0.005), C.cla(lienzo, 0.2), lod, 0.002)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, 0.05), "huella_xz": Vector2(0.05, 0.05),
		"categoria": "decoracion", "interacciones": ["decorar", "colgar"],
		"anclajes": {
			"techo": Transform3D(Basis(), Vector3(0, h * 0.5, 0)),
		},
		"colisiones": [],
		"capacidad": 0, "soporte": "madera", "movilidad": "fijo", "masa_kg": 1.5,
		"colocacion": "pared", "espacio_libre": Vector3.ZERO,
		"destruccion": {"material": "madera_tela", "combustible": true, "resistencia": "baja", "piezas": 2},
	})


## espejo_001 — espejo de pie con marco.
static func espejo_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var marco := Color("4a3828")
	var vidrio := Color("c8d8e0")
	var w := 0.55
	var h := 1.60
	# Marco + vidrio.
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, 0.04), marco, lod, 0.01)
	C.caja(g, Vector3(0, h * 0.5, -0.012), Vector3(w - 0.06, h - 0.06, 0.01), vidrio, lod, 0.002)
	# Patas.
	for sx in [-1.0, 1.0]:
		C.pata_cuadrada(g, sx * (w * 0.5 - 0.05), -0.02, 0.0, 0.15, 0.04, marco, lod)
		# Soporte trasero.
		g.prisma_entre(Vector3(sx * (w * 0.5 - 0.05), 0.15, -0.02), Vector3(sx * (w * 0.5 - 0.05), h * 0.6, 0.08), 0.03, 0.03, marco)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h, 0.20), "huella_xz": Vector2(w, 0.20),
		"categoria": "decoracion", "interacciones": ["reflejar", "decorar"],
		"anclajes": {},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, 0.05), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "vidrio", "movilidad": "movil", "masa_kg": 8.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.6, 0, 0.4),
		"destruccion": {"material": "vidrio_madera", "combustible": false, "resistencia": "media", "piezas": 3},
	})


## cortinas_001 — cortinas laterales con riel y tela plisada.
static func cortinas_001(lod: int, v: int) -> Dictionary:
	var g := GINFRA.new()
	var tela := Color("c9b8a0")
	var metal := Color("8a8a84")
	var w := 2.40
	var h := 2.60
	# Riel superior.
	C.caja(g, Vector3(0, h, 0), Vector3(w, 0.04, 0.08), metal, lod, 0.006)
	# Dos paños laterales con pliegues (cajas alternadas).
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.5
		var x1: float = sx * w * 0.18
		var n_pliegues := 6 if lod < 2 else 3
		for i in n_pliegues:
			var t := float(i) / float(n_pliegues)
			var px := lerpf(x0, x1, t)
			var pw := absf(x0 - x1) / n_pliegues + 0.02
			var ph := h * (0.92 + sin(t * PI) * 0.08)
			C.caja(g, Vector3(px, ph * 0.5, 0), Vector3(pw, ph, 0.025), C.cla(tela, (i % 2) * 0.08 - 0.04), lod, 0.004)
	# Cenefa decorativa inferior.
	for sx in [-1.0, 1.0]:
		C.caja(g, Vector3(sx * w * 0.34, 0.15, 0), Vector3(w * 0.32, 0.12, 0.03), C.cla(tela, -0.1), lod, 0.004)
	return _spec(g, {
		"dimensiones_m": Vector3(2.56, 2.62, 0.10), "huella_xz": Vector2(2.56, 0.10),
		"categoria": "decoracion", "interacciones": ["correr", "decorar"],
		"anclajes": {
			"techo": Transform3D(Basis(), Vector3(0, h, 0)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, 0.05), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "tela", "movilidad": "fijo", "masa_kg": 5.0,
		"colocacion": "ventana", "espacio_libre": Vector3.ZERO,
		"destruccion": {"material": "tela", "combustible": true, "resistencia": "baja", "piezas": 4},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
