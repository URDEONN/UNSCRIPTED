extends RefCounted
## Familia BAÑO — Sprint 03E. Piloto: inodoro_01.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## inodoro_01 — inodoro de una pieza con estanque y descarga (piloto).
## Huella ~0.40x0.65, asiento a ~0.42 m.
static func inodoro_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_ceramica(v)
	var g := GINFRA.new()
	var ceramica: Color = p.blanco
	var ceramica_osc := C.osc(ceramica, 0.88)
	# Estanque: caja alta al fondo (+Z), desde el lomo del bowl hasta ~0.78 m.
	var tank_w := 0.38
	var tank_d := 0.16
	var tank_z := 0.22
	var tank_bot := 0.34
	var tank_top := 0.78
	var tank_h := tank_top - tank_bot
	var tank_cy := (tank_bot + tank_top) * 0.5
	if lod == 0:
		g.caja_biselada(Vector3(0, tank_cy, tank_z), Vector3(tank_w, tank_h, tank_d), 0.03, ceramica)
	else:
		C.caja(g, Vector3(0, tank_cy, tank_z), Vector3(tank_w, tank_h, tank_d), ceramica, lod)
	# Tapa del estanque + botón de descarga.
	C.caja(g, Vector3(0, tank_top + 0.015, tank_z), Vector3(tank_w - 0.02, 0.03, tank_d - 0.02), ceramica_osc, lod, 0.01)
	g.disco(Vector3(0, tank_top + 0.032, tank_z - 0.02), Vector3.UP, 0.025, 0.012, 10 if lod == 0 else 8, ceramica_osc)
	# Taza: perfil lathe que une pedestal con bowl.
	var bowl_perfil := [
		Vector2(0.001, 0.0), Vector2(0.16, 0.0), Vector2(0.17, 0.02),
		Vector2(0.14, 0.06), Vector2(0.115, 0.14), Vector2(0.11, 0.24),
		Vector2(0.13, 0.30), Vector2(0.16, 0.33), Vector2(0.175, 0.345),
		Vector2(0.165, 0.355), Vector2(0.14, 0.35), Vector2(0.12, 0.33),
		Vector2(0.10, 0.30), Vector2(0.09, 0.22), Vector2(0.095, 0.12),
		Vector2(0.10, 0.06), Vector2(0.12, 0.02), Vector2(0.14, 0.005),
		Vector2(0.001, 0.005),
	]
	# La taza va centrada ~z=-0.02 (adelante del tanque).
	var bowl_c := Vector3(0, 0.0, -0.02)
	# lathe gira alrededor de Y en (x,z) del centro: perfil (radio, altura).
	# Ajustamos el perfil para que el bowl quede en z=-0.02: lathe usa centro
	# como origen del eje; el radio se expande en XZ simétrico — la taza es
	# radialmente simétrica, correcto para inodoro.
	g.lathe(bowl_c, bowl_perfil, 14 if lod == 0 else 10, ceramica)
	# Asiento: aro apoyado sobre el rim del bowl (lathe bajo perfil de anillo).
	var asiento_perfil := [
		Vector2(0.09, 0.355), Vector2(0.15, 0.36), Vector2(0.175, 0.37),
		Vector2(0.18, 0.385), Vector2(0.17, 0.395), Vector2(0.12, 0.39),
		Vector2(0.10, 0.38), Vector2(0.09, 0.365),
	]
	g.lathe(bowl_c, asiento_perfil, 14 if lod == 0 else 10, ceramica)
	# Tapa levantada (posición abierta, apoyada contra el estanque).
	if lod < 2:
		var tapa_g := GINFRA.new()
		var tapa_perfil := [
			Vector2(0.10, 0.0), Vector2(0.17, 0.005), Vector2(0.175, 0.02),
			Vector2(0.16, 0.03), Vector2(0.10, 0.025), Vector2(0.001, 0.02),
		]
		tapa_g.lathe(Vector3(0, 0, 0), tapa_perfil, 12, ceramica)
		var piv := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-100.0)), Vector3(0, 0.385, tank_z - tank_d * 0.5))
		var pieza := {"nombre": "tapa_inodoro", "malla": tapa_g.malla(), "pivote": piv, "eje": "x"}
		return _spec(g, [pieza], _meta_common(lod))
	return _spec(g, [], _meta_common(lod))


static func _meta_common(lod: int) -> Dictionary:
	return {
		"dimensiones_m": Vector3(0.40, 0.82, 0.56), "huella_xz": Vector2(0.40, 0.56),
		"categoria": "bano", "interacciones": ["usar", "descargar", "limpiar"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, 0.40, -0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -0.65)),
			"interaccion": Transform3D(Basis(), Vector3(0, 0, -0.55)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.40, 0.40, 0.66), "transform": Transform3D(Basis(), Vector3(0, 0.20, 0.0))},
			{"forma": "box", "tam": Vector3(0.42, 0.42, 0.18), "transform": Transform3D(Basis(), Vector3(0, 0.42, 0.22))},
		],
		"capacidad": 1, "soporte": "ceramica", "movilidad": "fijo", "masa_kg": 35.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.7, 0, 0.7),
		"destruccion": {"material": "ceramica", "combustible": false, "resistencia": "alta", "piezas": 3},
	}


## inodoro_002 — inodoro con estanque alto separado.
static func inodoro_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_ceramica(v)
	var g := GINFRA.new()
	var ceramica: Color = p.blanco
	var ceramica_osc := C.osc(ceramica, 0.88)
	# Estanque alto (0.85 m).
	var tank_h := 0.40
	C.caja(g, Vector3(0, 0.85 - tank_h * 0.5 + 0.02, 0.24), Vector3(0.38, tank_h, 0.16), ceramica, lod, 0.02)
	C.caja(g, Vector3(0, 0.85 + 0.005, 0.24), Vector3(0.36, 0.02, 0.14), ceramica_osc, lod, 0.008)
	g.disco(Vector3(0, 0.87, 0.22), Vector3.UP, 0.022, 0.010, 8, ceramica_osc)
	# Taza (misma silueta que 01, más compacta).
	var bowl_c := Vector3(0, 0.0, -0.03)
	var bowl_perfil := [
		Vector2(0.001, 0.0), Vector2(0.15, 0.0), Vector2(0.16, 0.02),
		Vector2(0.13, 0.06), Vector2(0.11, 0.16), Vector2(0.115, 0.26),
		Vector2(0.14, 0.30), Vector2(0.165, 0.315), Vector2(0.155, 0.325),
		Vector2(0.13, 0.32), Vector2(0.11, 0.30), Vector2(0.10, 0.24),
		Vector2(0.095, 0.14), Vector2(0.10, 0.06), Vector2(0.11, 0.02),
		Vector2(0.001, 0.005),
	]
	g.lathe(bowl_c, bowl_perfil, 12 if lod == 0 else 8, ceramica)
	var asiento_perfil := [
		Vector2(0.085, 0.335), Vector2(0.145, 0.34), Vector2(0.17, 0.35),
		Vector2(0.175, 0.365), Vector2(0.16, 0.375), Vector2(0.11, 0.37),
		Vector2(0.09, 0.355), Vector2(0.085, 0.34),
	]
	g.lathe(bowl_c, asiento_perfil, 12 if lod == 0 else 8, ceramica)
	return _spec(g, [], {
		"dimensiones_m": Vector3(0.40, 0.88, 0.56), "huella_xz": Vector2(0.40, 0.56),
		"categoria": "bano", "interacciones": ["usar", "descargar"],
		"anclajes": {
			"asiento": Transform3D(Basis(), Vector3(0, 0.375, -0.03)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -0.65)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.40, 0.42, 0.66), "transform": Transform3D(Basis(), Vector3(0, 0.21, 0.0))},
			{"forma": "box", "tam": Vector3(0.38, 0.45, 0.18), "transform": Transform3D(Basis(), Vector3(0, 0.65, 0.24))},
		],
		"capacidad": 1, "soporte": "ceramica", "movilidad": "fijo", "masa_kg": 40.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.7, 0, 0.7),
		"destruccion": {"material": "ceramica", "combustible": false, "resistencia": "alta", "piezas": 3},
	})


## lavamanos_001 — lavamanos de pedestal con grifería.
static func lavamanos_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_ceramica(v)
	var g := GINFRA.new()
	var ceramica: Color = p.blanco
	# Pedestal: lathe perfil de columna.
	var ped := [Vector2(0.001, 0.0), Vector2(0.16, 0.0), Vector2(0.15, 0.04),
		Vector2(0.09, 0.10), Vector2(0.065, 0.16), Vector2(0.055, 0.30),
		Vector2(0.07, 0.45), Vector2(0.09, 0.58), Vector2(0.11, 0.68), Vector2(0.13, 0.70)]
	g.lathe(Vector3.ZERO, ped, 12 if lod == 0 else 8, ceramica)
	# Cubeta: caja biselada apoyada sobre el pedestal + agua.
	var cb := Vector3(0, 0.76, 0)
	if lod == 0:
		g.caja_biselada(cb + Vector3(0, 0.02, 0), Vector3(0.56, 0.14, 0.42), 0.05, ceramica)
	else:
		C.caja(g, cb + Vector3(0, 0.02, 0), Vector3(0.56, 0.14, 0.42), ceramica, lod)
	C.caja(g, cb + Vector3(0, 0.055, 0), Vector3(0.46, 0.02, 0.32), C.osc(ceramica, 0.92), lod, 0.01)
	C.caja(g, cb + Vector3(0, 0.075, 0), Vector3(0.40, 0.012, 0.26), p.agua, lod, 0.005)
	# Grifería: caño alto + palanca.
	g.cilindro_eje(Vector3(0, 0.86, 0.14), Vector3.UP, 0.018, 0.16, 8, p.metal)
	g.cilindro_eje(Vector3(0, 1.01, 0.14), Vector3.BACK, 0.016, 0.16, 8, p.metal)
	g.disco(Vector3(0, 1.02, 0.06), Vector3.BACK, 0.018, 0.02, 8, p.metal)
	g.cilindro_eje(Vector3(0.07, 0.90, 0.12), Vector3.UP, 0.012, 0.06, 6, p.metal)
	C.caja(g, Vector3(0.07, 0.965, 0.12), Vector3(0.05, 0.02, 0.03), p.metal, lod, 0.005)
	return _spec(g, [], {
		"dimensiones_m": Vector3(0.56, 1.05, 0.50), "huella_xz": Vector2(0.56, 0.50),
		"categoria": "bano", "interacciones": ["lavarse", "usar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, 0.86, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -0.55)),
		},
		"colisiones": [
			{"forma": "cilindro", "radio": 0.17, "alto": 0.55, "transform": Transform3D(Basis(), Vector3(0, 0.275, 0))},
			{"forma": "box", "tam": Vector3(0.56, 0.16, 0.42), "transform": Transform3D(Basis(), Vector3(0, 0.84, 0))},
		],
		"capacidad": 1, "soporte": "ceramica", "movilidad": "fijo", "masa_kg": 30.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.7, 0, 0.6),
		"destruccion": {"material": "ceramica", "combustible": false, "resistencia": "alta", "piezas": 3},
	})


## lavamanos_002 — vanitorio con mueble bajo y doble cubeta.
static func lavamanos_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 1.0
	var d := 0.50
	var h := 0.80
	# Mueble base con puertas.
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 - 0.03, -d * 0.5 - 0.004), Vector3(w * 0.44, h - 0.12, 0.015), p.cuerpo, p.puerta, lod)
	# Cubeta doble integrada en la cubierta.
	var top_y := h
	C.caja(g, Vector3(0, top_y + 0.01, 0), Vector3(w + 0.02, 0.03, d + 0.02), C.cla(p.puerta, 0.08), lod, 0.008)
	for sx in [-1.0, 1.0]:
		var cb := Vector3(sx * w * 0.25, top_y + 0.06, -0.02)
		if lod == 0:
			g.caja_biselada(cb, Vector3(0.38, 0.10, 0.32), 0.04, p.blanco if "blanco" in p else Color("e8e6df"))
		else:
			C.caja(g, cb, Vector3(0.38, 0.10, 0.32), Color("e8e6df"), lod)
		C.caja(g, cb + Vector3(0, 0.045, 0), Vector3(0.30, 0.015, 0.24), Color("7a9ab8"), lod, 0.006)
		# Grifería por cubeta.
		g.cilindro_eje(cb + Vector3(0, 0.09, 0.11), Vector3.UP, 0.014, 0.10, 8, p.metal)
		g.cilindro_eje(cb + Vector3(0, 0.185, 0.11), Vector3.BACK, 0.012, 0.11, 8, p.metal)
		g.disco(cb + Vector3(0, 0.19, 0.055), Vector3.BACK, 0.015, 0.015, 8, p.metal)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w + 0.02, 1.06, 0.56), "huella_xz": Vector2(w + 0.02, 0.56),
		"categoria": "bano", "interacciones": ["lavarse", "usar", "almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, top_y + 0.025, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w + 0.02, h + 0.12, d + 0.02), "transform": Transform3D(Basis(), Vector3(0, (h + 0.12) * 0.5, 0))},
		],
		"capacidad": 2, "soporte": "lacado_ceramica", "movilidad": "fijo", "masa_kg": 55.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.7),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 5},
	})


## ducha_001 — receptor de ducha con mampara fija y grifería.
static func ducha_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_ceramica(v)
	var g := GINFRA.new()
	var w := 0.90
	var d := 0.90
	# Receptor (base baja).
	C.caja(g, Vector3(0, 0.03, 0), Vector3(w, 0.06, d), C.osc(p.blanco, 0.95), lod, 0.015)
	C.caja(g, Vector3(0, 0.055, 0), Vector3(w - 0.06, 0.015, d - 0.06), Color("8a9aa4"), lod, 0.005)
	# Mampara: panel de vidrio en dos lados (frente y un lateral).
	var gm := 0.008
	var vidrio := Color("b8d0d8")
	if lod < 2:
		# Panel frontal.
		C.caja(g, Vector3(0, 1.05, -d * 0.5 + 0.01), Vector3(w - 0.04, 1.90, gm), vidrio, lod, 0.002)
		# Panel lateral derecho.
		C.caja(g, Vector3(w * 0.5 - 0.01, 1.05, 0), Vector3(gm, 1.90, d - 0.04), vidrio, lod, 0.002)
		# Perfiles metálicos.
		for sx in [-1.0, 1.0]:
			C.caja(g, Vector3(sx * (w * 0.5 - 0.02), 0.04, -d * 0.5 + 0.01), Vector3(0.03, 0.08, 0.03), p.metal, lod, 0.004)
			C.caja(g, Vector3(sx * (w * 0.5 - 0.02), 1.98, -d * 0.5 + 0.01), Vector3(0.03, 0.04, 0.03), p.metal, lod, 0.004)
		C.caja(g, Vector3(0, 1.99, -d * 0.5 + 0.01), Vector3(w - 0.02, 0.035, 0.035), p.metal, lod, 0.005)
		C.caja(g, Vector3(w * 0.5 - 0.01, 1.99, 0), Vector3(0.035, 0.035, d - 0.02), p.metal, lod, 0.005)
		C.caja(g, Vector3(0, 0.99, -d * 0.5 + 0.005), Vector3(w - 0.06, 0.025, 0.02), p.metal, lod, 0.004)
		# Grifería de ducha en la pared trasera.
		g.cilindro_eje(Vector3(-w * 0.5 + 0.15, 1.0, d * 0.5 - 0.03), Vector3.DOWN, 0.016, 0.18, 8, p.metal)
		g.cilindro_eje(Vector3(-w * 0.5 + 0.15, 1.15, d * 0.5 - 0.03), Vector3.FORWARD, 0.014, 0.12, 8, p.metal)
		g.disco(Vector3(-w * 0.5 + 0.15, 1.16, d * 0.5 - 0.09), Vector3.FORWARD, 0.016, 0.015, 8, p.metal)
	else:
		C.caja(g, Vector3(0, 1.05, -d * 0.5 + 0.01), Vector3(w - 0.04, 1.90, 0.02), Color("9ab0bc"), lod, 0.004)
		C.caja(g, Vector3(w * 0.5 - 0.01, 1.05, 0), Vector3(0.02, 1.90, d - 0.04), Color("9ab0bc"), lod, 0.004)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, 2.0, d), "huella_xz": Vector2(w, d),
		"categoria": "bano", "interacciones": ["ducharse"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, 0.07, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w - 0.02, 0.06, d - 0.02), "transform": Transform3D(Basis(), Vector3(0, 0.03, 0))},
			{"forma": "box", "tam": Vector3(w - 0.04, 1.90, 0.02), "transform": Transform3D(Basis(), Vector3(0, 1.05, -d * 0.5 + 0.01))},
			{"forma": "box", "tam": Vector3(0.02, 1.90, d - 0.04), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.01, 1.05, 0))},
		],
		"capacidad": 1, "soporte": "ceramica", "movilidad": "fijo", "masa_kg": 80.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.9),
		"destruccion": {"material": "vidrio_metal", "combustible": false, "resistencia": "alta", "piezas": 5},
	})


## ducha_002 — ducha abierta con brazo de manguera (tipo teléfono).
static func ducha_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_ceramica(v)
	var g := GINFRA.new()
	var w := 1.0
	var d := 1.0
	# Receptor + grifería de manguera en pared.
	C.caja(g, Vector3(0, 0.03, 0), Vector3(w, 0.06, d), C.osc(p.blanco, 0.95), lod, 0.015)
	C.caja(g, Vector3(0, 0.055, 0), Vector3(w - 0.06, 0.015, d - 0.06), Color("8a9aa4"), lod, 0.005)
	# Grifería alta con manguera curva.
	g.cilindro_eje(Vector3(0, 1.0, d * 0.5 - 0.06), Vector3.DOWN, 0.016, 0.20, 8, p.metal)
	g.cilindro_eje(Vector3(0, 1.20, d * 0.5 - 0.06), Vector3.FORWARD, 0.014, 0.14, 8, p.metal)
	# Manguera: tubo curvo hacia abajo.
	var ruta := GINFRA.catmull([
		Vector3(0, 1.18, d * 0.5 - 0.12),
		Vector3(0, 1.10, d * 0.5 - 0.28),
		Vector3(0, 0.90, d * 0.5 - 0.38),
		Vector3(0, 0.70, d * 0.5 - 0.34),
	], 8)
	g.tubo(ruta, 0.011, 6 if lod == 0 else 5, p.metal)
	# Ducha de mano al final de la manguera.
	g.disco(Vector3(0, 0.68, d * 0.5 - 0.33), Vector3.UP, 0.055, 0.02, 10 if lod == 0 else 8, p.metal)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, 1.25, d), "huella_xz": Vector2(w, d),
		"categoria": "bano", "interacciones": ["ducharse"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, 0.07, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w - 0.06, 0.06, d - 0.06), "transform": Transform3D(Basis(), Vector3(0, 0.03, 0))},
		],
		"capacidad": 1, "soporte": "ceramica", "movilidad": "fijo", "masa_kg": 40.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.0, 0, 1.0),
		"destruccion": {"material": "ceramica_metal", "combustible": false, "resistencia": "alta", "piezas": 3},
	})


## tina_001 — tina de baño independiente con grifería.
static func tina_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_ceramica(v)
	var g := GINFRA.new()
	var w := 1.70
	var d := 0.75
	var h := 0.58
	# Cuerpo de la tina (perfil lathe no sirve: es rectangular → cajas + borde).
	# Base + faldones laterales cerrados del vaso de la tina.
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.06, 0.08, d - 0.06), C.osc(p.blanco, 0.9), lod, 0.02)
	var bw := w - 0.04
	var bd := d - 0.04
	var rim_h := 0.10
	var pared_h := maxf(0.20, h - rim_h - 0.06)
	var pared_y := 0.07 + pared_h * 0.5
	C.caja(g, Vector3(0, pared_y, -bd * 0.5 + 0.025), Vector3(bw - 0.02, pared_h, 0.055), p.blanco, lod, 0.015)
	C.caja(g, Vector3(0, pared_y, bd * 0.5 - 0.025), Vector3(bw - 0.02, pared_h, 0.055), p.blanco, lod, 0.015)
	C.caja(g, Vector3(-bw * 0.5 + 0.025, pared_y, 0), Vector3(0.055, pared_h, bd - 0.06), p.blanco, lod, 0.015)
	C.caja(g, Vector3(bw * 0.5 - 0.025, pared_y, 0), Vector3(0.055, pared_h, bd - 0.06), p.blanco, lod, 0.015)
	# Borde perimetral superior (marco).
	var rim_y := h - rim_h * 0.5
	C.caja(g, Vector3(0, rim_y, -bd * 0.5), Vector3(bw, rim_h, 0.05), p.blanco, lod, 0.02)
	C.caja(g, Vector3(0, rim_y, bd * 0.5), Vector3(bw, rim_h, 0.05), p.blanco, lod, 0.02)
	C.caja(g, Vector3(-bw * 0.5, rim_y, 0), Vector3(0.05, rim_h, bd - 0.06), p.blanco, lod, 0.02)
	C.caja(g, Vector3(bw * 0.5, rim_y, 0), Vector3(0.05, rim_h, bd - 0.06), p.blanco, lod, 0.02)
	# Interior (fondo de la tina + agua).
	C.caja(g, Vector3(0, h - 0.14, 0), Vector3(w - 0.14, 0.03, d - 0.14), C.osc(p.blanco, 0.85), lod, 0.01)
	C.caja(g, Vector3(0, h - 0.115, 0), Vector3(w - 0.20, 0.015, d - 0.20), Color("7a9ab8"), lod, 0.006)
	# Grifería en el borde.
	g.cilindro_eje(Vector3(0, h + 0.02, bd * 0.5 - 0.06), Vector3.UP, 0.018, 0.14, 8, p.metal)
	g.cilindro_eje(Vector3(0, h + 0.15, bd * 0.5 - 0.06), Vector3.FORWARD, 0.015, 0.12, 8, p.metal)
	g.disco(Vector3(0, h + 0.16, bd * 0.5 - 0.12), Vector3.FORWARD, 0.017, 0.015, 8, p.metal)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w, h + 0.17, d), "huella_xz": Vector2(w, d),
		"categoria": "bano", "interacciones": ["bañarse", "usar"],
		"anclajes": {
			"acostarse": Transform3D(Basis(), Vector3(0, h - 0.10, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.55)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w - 0.06, h, d - 0.06), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, 0))},
		],
		"capacidad": 1, "soporte": "ceramica", "movilidad": "fijo", "masa_kg": 90.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(1.8, 0, 1.0),
		"destruccion": {"material": "ceramica", "combustible": false, "resistencia": "alta", "piezas": 4},
	})


## mueble_bano_001 — mueble bajo con puertas y repisa sobre el inodoro.
static func mueble_bano_001(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.90
	var d := 0.40
	var h := 0.80
	C.caja(g, Vector3(0, h * 0.5, 0), Vector3(w, h, d), p.cuerpo, lod, 0.015)
	C.caja(g, Vector3(0, 0.04, 0), Vector3(w - 0.04, 0.08, d - 0.04), p.metal, lod, 0.008)
	# Dos puertas.
	for sx in [-1.0, 1.0]:
		C.puerta_mueble(g, Vector3(sx * w * 0.26, h * 0.5 - 0.02, -d * 0.5 - 0.004), Vector3(w * 0.44, h - 0.12, 0.015), p.cuerpo, p.puerta, lod)
	# Repisa superior en voladizo.
	C.caja(g, Vector3(0, h + 0.015, 0.02), Vector3(w + 0.06, 0.03, d + 0.06), C.cla(p.puerta, 0.1), lod, 0.008)
	# Detalle: toalla colgante (caja fina vertical en el frente).
	C.caja(g, Vector3(0, h - 0.15, -d * 0.5 - 0.01), Vector3(0.30, 0.40, 0.015), C.cla(p.puerta, -0.08), lod, 0.006)
	return _spec(g, [], {
		"dimensiones_m": Vector3(w + 0.06, h + 0.03, d + 0.06), "huella_xz": Vector2(w + 0.06, d + 0.06),
		"categoria": "bano", "interacciones": ["almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.03, 0.02)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h, d), "transform": Transform3D(Basis(), Vector3(0, h * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "lacado", "movilidad": "fijo", "masa_kg": 40.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.9, 0, 0.6),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 4},
	})


static func _spec(g, piezas: Array, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": piezas, "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
