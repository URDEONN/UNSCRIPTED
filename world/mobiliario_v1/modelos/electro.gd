extends RefCounted
## Familia ELECTRODOMÉSTICOS — Sprint 03E. Piloto: refrigerador_01.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## refrigerador_01 — refrigerador chileno de dos puertas (piloto).
## Carcasa ~0.70x0.70x1.75: freezer arriba, refrigerador abajo, tiradores,
## junta central, zócalo. Puerta principal como pieza móvil con bisagra.
static func refrigerador_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.70
	var d := 0.68
	var h := 1.72
	var y0 := 0.06
	# Zócalo.
	C.caja(g, Vector3(0, 0.035, 0), Vector3(w - 0.04, 0.07, d - 0.04), p.metal, lod, 0.01)
	# Carcasa principal.
	C.caja(g, Vector3(0, y0 + h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.02)
	# Lateral de congelador: marco superior.
	var y_freezer := y0 + h * 0.72
	C.caja(g, Vector3(0, y0 + h - 0.025, -d * 0.5 - 0.005), Vector3(w - 0.04, 0.05, 0.02), C.osc(p.cuerpo, 0.9), lod, 0.008)
	C.caja(g, Vector3(0, y0 + h - 0.025, d * 0.5 + 0.005), Vector3(w - 0.04, 0.05, 0.02), C.osc(p.cuerpo, 0.9), lod, 0.008)
	C.caja(g, Vector3(-w * 0.5 + 0.025, y0 + h - 0.025, 0), Vector3(0.05, 0.05, d - 0.04), C.osc(p.cuerpo, 0.9), lod, 0.008)
	C.caja(g, Vector3(w * 0.5 - 0.025, y0 + h - 0.025, 0), Vector3(0.05, 0.05, d - 0.04), C.osc(p.cuerpo, 0.9), lod, 0.008)
	# Junta central entre freezer y refrigerador.
	C.caja(g, Vector3(0, y_freezer, -d * 0.5 - 0.003), Vector3(w - 0.06, 0.012, 0.015), p.metal, lod, 0.003)
	# Manija del congelador (horizontal, bajo la junta).
	var hy := y_freezer - 0.045
	g.cilindro_eje(Vector3(-w * 0.5 + 0.10, hy, -d * 0.5 - 0.035), Vector3.RIGHT, 0.011, w - 0.20, 8 if lod == 0 else 6, p.metal)
	for sx in [-1.0, 1.0]:
		var px: float = sx * (w * 0.5 - 0.10)
		g.cilindro_eje(Vector3(px, hy, -d * 0.5 - 0.035), Vector3.UP, 0.008, 0.035, 6, p.metal)
	# Manija principal (vertical, lado izquierdo).
	var mh_y := y0 + h * 0.38
	g.cilindro_eje(Vector3(-w * 0.5 + 0.06, mh_y - 0.22, -d * 0.5 - 0.035), Vector3.UP, 0.012, 0.55, 8 if lod == 0 else 6, p.metal)
	g.cilindro_eje(Vector3(-w * 0.5 + 0.06, mh_y + 0.25, -d * 0.5 - 0.035), Vector3.UP, 0.008, 0.05, 6, p.metal)
	g.cilindro_eje(Vector3(-w * 0.5 + 0.06, mh_y - 0.26, -d * 0.5 - 0.035), Vector3.UP, 0.008, 0.05, 6, p.metal)
	# Manija freezer ya está; detalles: rejilla inferior + placa de marca.
	for i in 5:
		C.caja(g, Vector3(0, y0 + 0.12 + i * 0.018, -d * 0.5 - 0.004), Vector3(w - 0.20, 0.008, 0.01), C.osc(p.cuerpo, 0.8), lod, 0.002)
	C.caja(g, Vector3(w * 0.5 - 0.10, y0 + h * 0.55, -d * 0.5 - 0.006), Vector3(0.06, 0.20, 0.012), C.osc(p.metal, 0.9), lod, 0.003)
	# --- Puerta principal como pieza móvil (bisagra en borde derecho) ---
	# La puerta se modela en su posición cerrada; el pivote va en el borde
	# derecho (x = +w/2) y la malla se reexpresa respecto al pivote.
	var piezas := []
	if lod < 2:
		var pg := GINFRA.new()
		var puerta_w := w - 0.03
		var puerta_h := y_freezer - y0 - 0.03
		var pc := Vector3(-puerta_w * 0.5, y0 + puerta_h * 0.5, -d * 0.5 - 0.02)
		C.caja(pg, pc, Vector3(puerta_w, puerta_h, 0.045), p.puerta, lod, 0.015)
		# Manija de la puerta (vertical, lado izquierdo de la puerta).
		var dh_y := y0 + puerta_h * 0.5
		g.cilindro_eje(Vector3(-w * 0.5 + 0.10, dh_y - 0.24, -d * 0.5 - 0.055), Vector3.UP, 0.012, 0.52, 8, p.metal)
		g.cilindro_eje(Vector3(-w * 0.5 + 0.10, dh_y + 0.27, -d * 0.5 - 0.055), Vector3.UP, 0.008, 0.05, 6, p.metal)
		g.cilindro_eje(Vector3(-w * 0.5 + 0.10, dh_y - 0.28, -d * 0.5 - 0.055), Vector3.UP, 0.008, 0.05, 6, p.metal)
		# Junta de la puerta.
		C.caja(pg, Vector3(w * 0.5 - 0.045, y0 + puerta_h * 0.5, -d * 0.5 - 0.012), Vector3(0.012, puerta_h - 0.04, 0.02), C.osc(p.cuerpo, 0.75), lod, 0.003)
		var pivote := Transform3D(Basis(), Vector3(w * 0.5 - 0.015, y0 + puerta_h * 0.5, -d * 0.5 - 0.02))
		piezas.append({"nombre": "puerta_refrigerador", "malla": pg.malla(), "pivote": pivote, "eje": "y"})
	# Colisión: carcasa completa (la puerta abierta la gestiona el sistema).
	return _spec(g, piezas, {
		"dimensiones_m": Vector3(w, y0 + h, d), "huella_xz": Vector2(w, d),
		"categoria": "electrodomestico", "interacciones": ["abrir_puerta", "guardar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(-w * 0.5 - 0.55, 0, 0)),
			"bisagra": Transform3D(Basis(), Vector3(w * 0.5 - 0.015, y0 + (y_freezer - y0) * 0.5, -d * 0.5 - 0.02)),
			"apertura": Transform3D(Basis(), Vector3(-w * 0.5 - 0.55, 0, 0)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y0 + h, d), "transform": Transform3D(Basis(), Vector3(0, (y0 + h) * 0.5, 0))},
		],
		"capacidad": 300, "soporte": "electrico", "movilidad": "movil", "masa_kg": 75.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.0, 0, 0.8),
		"destruccion": {"material": "metal_lacado", "combustible": false, "resistencia": "alta", "piezas": 3},
	})


## refrigerador_002 — refrigerador americano (congelador lateral).
static func refrigerador_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.85
	var d := 0.75
	var h := 1.75
	var y0 := 0.08
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.05, 0.08, d - 0.05), p.metal, lod, 0.01)
	C.caja(g, Vector3(0, y0 + h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	# División vertical: congelador izquierda, refrigerador derecha.
	C.caja(g, Vector3(-w * 0.02, y0 + h * 0.5, -d * 0.5 - 0.004), Vector3(0.02, h - 0.06, 0.02), p.metal, lod, 0.004)
	# Manijas: congelador vertical izquierda, refrigerador vertical derecha.
	var mh := y0 + h * 0.5
	g.cilindro_eje(Vector3(-w * 0.5 + 0.07, mh - 0.30, -d * 0.5 - 0.04), Vector3.UP, 0.012, 0.75, 8 if lod == 0 else 6, p.metal)
	g.cilindro_eje(Vector3(w * 0.5 - 0.30, mh - 0.30, -d * 0.5 - 0.04), Vector3.UP, 0.012, 0.75, 8 if lod == 0 else 6, p.metal)
	# Detalles: dispensador de hielo en la puerta del congelador.
	if lod == 0:
		C.caja(g, Vector3(-w * 0.5 + 0.16, mh + 0.25, -d * 0.5 - 0.045), Vector3(0.10, 0.12, 0.03), p.metal, lod, 0.006)
		C.caja(g, Vector3(-w * 0.5 + 0.16, mh + 0.20, -d * 0.5 - 0.048), Vector3(0.07, 0.03, 0.005), Color("3a3f45"), lod, 0.002)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, y0 + h, d), "huella_xz": Vector2(w, d),
		"categoria": "electrodomestico", "interacciones": ["abrir_puerta", "guardar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(-w * 0.5 - 0.6, 0, 0)),
			"apertura": Transform3D(Basis(), Vector3(-w * 0.5 - 0.6, 0, 0)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y0 + h, d), "transform": Transform3D(Basis(), Vector3(0, (y0 + h) * 0.5, 0))},
		],
		"capacidad": 400, "soporte": "electrico", "movilidad": "movil", "masa_kg": 95.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.0, 0, 0.8),
		"destruccion": {"material": "metal_lacado", "combustible": false, "resistencia": "alta", "piezas": 3},
	})


## cocina_01 — cocina a gas de 4 hornillas con horno.
static func cocina_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.60
	var h := 0.85
	# Cuerpo + zócalo.
	C.caja(g, Vector3(0, 0.03, 0), Vector3(w - 0.03, 0.06, d - 0.03), p.metal, lod, 0.008)
	C.caja(g, Vector3(0, h * 0.5 + 0.03, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	# Encimera (top).
	C.caja(g, Vector3(0, h + 0.015, 0), Vector3(w + 0.02, 0.03, d + 0.02), C.cla(p.cuerpo, 0.1), lod, 0.008)
	# Hornillas: 4 quemadores circulares.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx: float = sx * w * 0.25
			var cz: float = sz * d * 0.25
			g.cilindro_eje(Vector3(cx, h + 0.032, cz), Vector3.UP, 0.075, 0.008, 10 if lod == 0 else 8, C.osc(p.metal, 0.7))
			g.cilindro_eje(Vector3(cx, h + 0.034, cz), Vector3.UP, 0.045, 0.006, 8, Color("2a2d30"))
	# Horno: marco + puerta + manija + ventana.
	var oven_h := 0.42
	var oven_y := h * 0.5 - 0.02
	C.caja(g, Vector3(0, oven_y, -d * 0.5 - 0.004), Vector3(w - 0.08, oven_h, 0.02), p.metal, lod, 0.006)
	C.caja(g, Vector3(0, oven_y, -d * 0.5 - 0.012), Vector3(w - 0.12, oven_h - 0.06, 0.012), Color("3a3f45"), lod, 0.004)
	C.caja(g, Vector3(0, oven_y + oven_h * 0.28, -d * 0.5 - 0.016), Vector3(w - 0.20, 0.12, 0.008), Color("565c62"), lod, 0.003)
	g.cilindro_eje(Vector3(0, oven_y + oven_h * 0.5 + 0.03, -d * 0.5 - 0.03), Vector3.RIGHT, 0.010, w - 0.16, 8, p.metal)
	# Perillas de control (3).
	for i in 3:
		var px: float = -w * 0.22 + i * w * 0.22
		g.disco(Vector3(px, h + 0.045, -d * 0.5 - 0.015), Vector3.BACK, 0.018, 0.012, 8, p.metal)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w + 0.02, h + 0.03, d + 0.02), "huella_xz": Vector2(w + 0.02, d + 0.02),
		"categoria": "electrodomestico", "interacciones": ["cocinar", "hornear"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.03, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w + 0.02, h + 0.03, d + 0.02), "transform": Transform3D(Basis(), Vector3(0, (h + 0.03) * 0.5, 0))},
		],
		"capacidad": 4, "soporte": "gas", "movilidad": "movil", "masa_kg": 55.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.8, 0, 0.7),
		"destruccion": {"material": "metal_email", "combustible": false, "resistencia": "alta", "piezas": 4},
	})


## microondas_01 — microondas con puerta y panel de control.
static func microondas_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.50
	var d := 0.40
	var h := 0.30
	var y0 := 0.10  # normalmente sobre mesón; base de apoyo incluida
	# Cuerpo.
	C.caja(g, Vector3(0, y0 + h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	# Frente: ventana del horno + panel de control.
	var fw := w * 0.62
	var fh := h * 0.62
	C.caja(g, Vector3(-w * 0.5 + fw * 0.5 + 0.01, y0 + h * 0.5, -d * 0.5 - 0.004), Vector3(fw, fh, 0.015), Color("3a3f45"), lod, 0.004)
	C.caja(g, Vector3(-w * 0.5 + fw * 0.5 + 0.01, y0 + h * 0.5, -d * 0.5 - 0.012), Vector3(fw - 0.05, fh - 0.05, 0.008), Color("565c62"), lod, 0.003)
	# Panel de control (pantalla + botones).
	var px := w * 0.5 - (w - fw) * 0.5 - 0.03
	C.caja(g, Vector3(px, y0 + h * 0.5, -d * 0.5 - 0.004), Vector3(w - fw - 0.06, fh, 0.015), p.puerta, lod, 0.004)
	C.caja(g, Vector3(px, y0 + h * 0.5 + 0.02, -d * 0.5 - 0.012), Vector3(w - fw - 0.10, 0.04, 0.006), Color("2a2d30"), lod, 0.002)
	for i in 3:
		g.disco(Vector3(px - 0.06 + i * 0.06, y0 + h * 0.5 - 0.02, -d * 0.5 - 0.015), Vector3.BACK, 0.014, 0.010, 8, p.metal)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, y0 + h, d), "huella_xz": Vector2(w, d),
		"categoria": "electrodomestico", "interacciones": ["calentar", "abrir_puerta"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y0 + h, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y0 + h, d), "transform": Transform3D(Basis(), Vector3(0, (y0 + h) * 0.5, 0))},
		],
		"capacidad": 25, "soporte": "electrico", "movilidad": "movil", "masa_kg": 15.0,
		"colocacion": "sobre_mueble", "espacio_libre": Vector3(0.5, 0, 0.5),
		"destruccion": {"material": "metal_plastico", "combustible": false, "resistencia": "media", "piezas": 2},
	})


## lavadora_01 — lavadora de carga frontal con puerta circular.
static func lavadora_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.60
	var h := 0.85
	var y0 := 0.04
	C.caja(g, Vector3(0, 0.02, 0), Vector3(w - 0.03, 0.04, d - 0.03), p.metal, lod, 0.006)
	C.caja(g, Vector3(0, y0 + h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	# Frente: puerta de carga + panel.
	var door_r := 0.21
	var door_c := Vector3(0, y0 + h * 0.5, -d * 0.5)
	# Aro de la puerta.
	g.tubo(GINFRA.catmull([door_c + Vector3(-door_r, 0, 0), door_c + Vector3(0, -door_r, 0), door_c + Vector3(door_r, 0, 0), door_c + Vector3(0, door_r, 0), door_c + Vector3(-door_r, 0, 0)], 6), 0.025, 8 if lod == 0 else 6, p.metal)
	# Cristal de la puerta.
	g.disco(door_c + Vector3(0, 0, -0.01), Vector3.BACK, door_r - 0.03, 0.015, 14 if lod == 0 else 10, Color("3a4a55"))
	# Panel de control superior.
	C.caja(g, Vector3(w * 0.5 - 0.12, y0 + h - 0.06, -d * 0.5 - 0.006), Vector3(0.24, 0.10, 0.015), p.puerta, lod, 0.004)
	for i in 2:
		g.disco(Vector3(w * 0.5 - 0.18 + i * 0.12, y0 + h - 0.06, -d * 0.5 - 0.015), Vector3.BACK, 0.016, 0.012, 8, p.metal)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, y0 + h, d), "huella_xz": Vector2(w, d),
		"categoria": "electrodomestico", "interacciones": ["lavar", "centrifugar"],
		"anclajes": {
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
			"apertura": Transform3D(Basis(), Vector3(0, y0 + h * 0.5, -d * 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y0 + h, d), "transform": Transform3D(Basis(), Vector3(0, (y0 + h) * 0.5, 0))},
		],
		"capacidad": 8, "soporte": "electrico", "movilidad": "movil", "masa_kg": 65.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.8, 0, 0.7),
		"destruccion": {"material": "metal_plastico", "combustible": false, "resistencia": "alta", "piezas": 3},
	})


## televisor_01 — TV de pantalla plana con patas.
static func televisor_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.22
	var h := 0.70
	var d := 0.06
	var y_pant := 0.78
	# Patas en V (2 patas trapezoidales).
	for sx in [-1.0, 1.0]:
		var px: float = sx * w * 0.38
		g.prisma_entre(Vector3(px, 0, 0), Vector3(px * 0.82, y_pant - h * 0.5 - 0.02, -0.02), 0.04, 0.03, p.metal)
		C.caja(g, Vector3(px * 0.82, 0.02, -0.02), Vector3(0.10, 0.03, 0.14), p.metal, lod, 0.006)
	# Barra central.
	C.caja(g, Vector3(0, y_pant - h * 0.5 - 0.05, -0.02), Vector3(w * 0.5, 0.04, 0.03), p.metal, lod, 0.006)
	# Pantalla: marco + panel.
	var marco_c := Vector3(0, y_pant, 0)
	C.caja(g, marco_c, Vector3(w, h, d), Color("1a1d20"), lod, 0.012)
	C.caja(g, marco_c + Vector3(0, 0, -0.032), Vector3(w - 0.04, h - 0.04, 0.006), Color("0e2a3a"), lod, 0.002)
	# Brillo sutil en la pantalla (solo LOD0/1, no emisivo para no gastar).
	if lod == 0:
		C.caja(g, marco_c + Vector3(-w * 0.2, h * 0.15, -0.035), Vector3(w * 0.35, h * 0.10, 0.003), Color("3a6a8a"), lod, 0.001)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, y_pant + h * 0.5, 0.20), "huella_xz": Vector2(w, 0.20),
		"categoria": "electrodomestico", "interacciones": ["ver", "encender"],
		"anclajes": {
			"pantalla": Transform3D(Basis(), Vector3(0, y_pant, -d * 0.5)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -0.6)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, 0.08), "transform": Transform3D(Basis(), Vector3(0, y_pant, 0))},
			{"forma": "box", "tam": Vector3(0.08, y_pant - h * 0.5, 0.10), "transform": Transform3D(Basis(), Vector3(-w * 0.32, (y_pant - h * 0.5) * 0.5, 0))},
			{"forma": "box", "tam": Vector3(0.08, y_pant - h * 0.5, 0.10), "transform": Transform3D(Basis(), Vector3(w * 0.32, (y_pant - h * 0.5) * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "electrico", "movilidad": "movil", "masa_kg": 18.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.5, 0, 0.8),
		"destruccion": {"material": "plastico_metal", "combustible": false, "resistencia": "media", "piezas": 3},
	})


## televisor_002 — TV pequeña con mueble inferior.
static func televisor_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.90
	var d := 0.35
	var h_mueble := 0.45
	# Mueble base con puertas.
	C.caja(g, Vector3(0, h_mueble * 0.5, 0), Vector3(w, h_mueble, d), p.medio, lod, 0.015)
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h_mueble * 0.5, -d * 0.5 - 0.004), Vector3(w * 0.44, h_mueble - 0.10, 0.015), p.medio, p.claro, lod)
	# TV encima.
	var tv_w := 0.80
	var tv_h := 0.46
	var tv_y := h_mueble + 0.25
	C.caja(g, Vector3(0, tv_y, 0.02), Vector3(tv_w, tv_h, 0.05), Color("1a1d20"), lod, 0.01)
	C.caja(g, Vector3(0, tv_y, -0.008), Vector3(tv_w - 0.04, tv_h - 0.04, 0.006), Color("0e2a3a"), lod, 0.002)
	# Patas del mueble.
	for pt in C.puntos_patas(w, d, 0.04):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, 0.08, 0.03, p.oscuro, lod)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, tv_y + tv_h * 0.5, d), "huella_xz": Vector2(w, d),
		"categoria": "electrodomestico", "interacciones": ["ver", "encender", "almacenar"],
		"anclajes": {
			"pantalla": Transform3D(Basis(), Vector3(0, tv_y, -0.01)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.6)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h_mueble, d), "transform": Transform3D(Basis(), Vector3(0, h_mueble * 0.5, 0))},
			{"forma": "box", "tam": Vector3(tv_w, tv_h, 0.06), "transform": Transform3D(Basis(), Vector3(0, tv_y, 0.02))},
		],
		"capacidad": 0, "soporte": "madera_electrico", "movilidad": "movil", "masa_kg": 32.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.4, 0, 0.8),
		"destruccion": {"material": "madera_plastico", "combustible": true, "resistencia": "media", "piezas": 5},
	})


## Helpers internos para no depender de C en formas que no existen.
## cocina_002 — cocina eléctrica de 4 hornillas con horno inferior.
static func cocina_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.60
	var d := 0.60
	var h := 0.90
	# Cuerpo + zócalo + encimera.
	C.caja(g, Vector3(0, 0.03, 0), Vector3(w - 0.03, 0.06, d - 0.03), p.metal, lod, 0.008)
	C.caja(g, Vector3(0, h * 0.5 + 0.03, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, h + 0.015, 0), Vector3(w + 0.02, 0.03, d + 0.02), C.cla(p.cuerpo, 0.08), lod, 0.008)
	# Hornillas eléctricas: 4 discos con anillo.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx: float = sx * w * 0.25
			var cz: float = sz * d * 0.25
			g.disco(Vector3(cx, h + 0.032, cz), Vector3.UP, 0.085, 0.006, 12 if lod == 0 else 8, Color("2a2d30"))
			g.disco(Vector3(cx, h + 0.035, cz), Vector3.UP, 0.055, 0.005, 10 if lod == 0 else 8, Color("565c62"))
	# Horno: puerta amplia + manija + ventana amplia.
	var oven_h := 0.48
	var oven_y := h * 0.5 - 0.02
	C.caja(g, Vector3(0, oven_y, -d * 0.5 - 0.004), Vector3(w - 0.08, oven_h, 0.02), p.metal, lod, 0.006)
	C.caja(g, Vector3(0, oven_y, -d * 0.5 - 0.012), Vector3(w - 0.14, oven_h - 0.05, 0.012), Color("2e3134"), lod, 0.004)
	C.caja(g, Vector3(0, oven_y + oven_h * 0.25, -d * 0.5 - 0.017), Vector3(w - 0.24, 0.18, 0.008), Color("6a7078"), lod, 0.003)
	g.cilindro_eje(Vector3(0, oven_y + oven_h * 0.5 + 0.035, -d * 0.5 - 0.035), Vector3.RIGHT, 0.011, w - 0.14, 8, p.metal)
	# Perillas de control (4).
	for i in 4:
		var px: float = -w * 0.30 + i * w * 0.20
		g.disco(Vector3(px, h + 0.05, -d * 0.5 - 0.015), Vector3.BACK, 0.020, 0.014, 8, p.metal)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w + 0.02, h + 0.03, d + 0.02), "huella_xz": Vector2(w + 0.02, d + 0.02),
		"categoria": "electrodomestico", "interacciones": ["cocinar", "hornear"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.03, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w + 0.02, h + 0.03, d + 0.02), "transform": Transform3D(Basis(), Vector3(0, (h + 0.03) * 0.5, 0))},
		],
		"capacidad": 4, "soporte": "electrico", "movilidad": "movil", "masa_kg": 60.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.8, 0, 0.7),
		"destruccion": {"material": "metal_email", "combustible": false, "resistencia": "alta", "piezas": 4},
	})


static func _spec(g, piezas: Array, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": piezas, "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
