extends RefCounted
## Familia MESAS — Sprint 03E. Piloto: mesa_comedor_01.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const C = preload("res://world/mobiliario_v1/componentes.gd")
const MAT = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


## mesa_comedor_01 — mesa de comedor 4 plazas (piloto).
## Tablero 1.40x0.80 a 0.74 m, compatible con silla_01 (espacio 0.6 m/lado).
static func mesa_comedor_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.40
	var d := 0.80
	var y_tope := 0.74
	# Patas torneadas en las esquinas.
	var pts := C.puntos_patas(w, d, 0.09)
	for pt in pts:
		C.pata_torneada(g, pt.x, pt.y, 0.0, y_tope - 0.04, p.medio, lod)
	# Estructura inferior: falda perimetral + travesaños.
	var falda_y := y_tope - 0.14
	var fw := w - 0.16
	var fd := d - 0.16
	# Faldones (4 lados, con vacíos en el medio para las piernas).
	C.caja(g, Vector3(0, falda_y, -fd * 0.5), Vector3(fw, 0.10, 0.03), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(0, falda_y, fd * 0.5), Vector3(fw, 0.10, 0.03), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(-fw * 0.5, falda_y, 0), Vector3(0.03, 0.10, fd - 0.06), p.oscuro, lod, 0.006)
	C.caja(g, Vector3(fw * 0.5, falda_y, 0), Vector3(0.03, 0.10, fd - 0.06), p.oscuro, lod, 0.006)
	# Travesaños cruzados bajos.
	C.travesaño(g, Vector3(-fw * 0.45, y_tope - 0.22, -fd * 0.45), Vector3(fw * 0.45, y_tope - 0.22, fd * 0.45), 0.05, p.oscuro, lod)
	C.travesaño(g, Vector3(fw * 0.45, y_tope - 0.22, -fd * 0.45), Vector3(-fw * 0.45, y_tope - 0.22, fd * 0.45), 0.05, p.oscuro, lod)
	# Tablero: losa biselada con veta sugerida (línea central más clara).
	var tablero_tam := Vector3(w, 0.045, d)
	if lod == 0:
		g.caja_biselada(Vector3(0, y_tope - 0.0225, 0), tablero_tam, 0.016, p.claro)
		C.caja(g, Vector3(0, y_tope - 0.001, 0), Vector3(w - 0.06, 0.004, 0.02), C.cla(p.claro, 0.12), lod, 0.001)
	else:
		C.caja(g, Vector3(0, y_tope - 0.0225, 0), tablero_tam, p.claro, lod, 0.008)
	# Protectores de esquina (fino, solo LOD0/1).
	if lod < 2:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				C.caja(g, Vector3(sx * (w * 0.5 - 0.03), y_tope - 0.028, sz * (d * 0.5 - 0.03)), Vector3(0.05, 0.05, 0.05), p.oscuro, lod, 0.01)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "mesa", "interacciones": ["comer", "trabajar", "apoyar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.5)),
			"asiento_norte": Transform3D(Basis(), Vector3(0, 0.45, -d * 0.5 - 0.30)),
			"asiento_sur": Transform3D(Basis(), Vector3(0, 0.45, d * 0.5 + 0.30)),
			"asiento_este": Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(w * 0.5 + 0.30, 0.45, 0)),
			"asiento_oeste": Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-w * 0.5 - 0.30, 0.45, 0)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(0.08, y_tope - 0.05, 0.08), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.09, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.09))},
			{"forma": "box", "tam": Vector3(0.08, y_tope - 0.05, 0.08), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.09, (y_tope - 0.05) * 0.5, -d * 0.5 + 0.09))},
			{"forma": "box", "tam": Vector3(0.08, y_tope - 0.05, 0.08), "transform": Transform3D(Basis(), Vector3(-w * 0.5 + 0.09, (y_tope - 0.05) * 0.5, d * 0.5 - 0.09))},
			{"forma": "box", "tam": Vector3(0.08, y_tope - 0.05, 0.08), "transform": Transform3D(Basis(), Vector3(w * 0.5 - 0.09, (y_tope - 0.05) * 0.5, d * 0.5 - 0.09))},
			{"forma": "box", "tam": Vector3(fw, 0.10, 0.04), "transform": Transform3D(Basis(), Vector3(0, falda_y, -fd * 0.5))},
			{"forma": "box", "tam": Vector3(fw, 0.10, 0.04), "transform": Transform3D(Basis(), Vector3(0, falda_y, fd * 0.5))},
		],
		"capacidad": 4, "soporte": "madera", "movilidad": "movil", "masa_kg": 30.0,
		"colocacion": "libre", "espacio_libre": Vector3(1.4, 0, 1.2),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 6},
	})


## mesa_comedor_02 — mesa redonda de 4 plazas (tablero lathe + pata central).
static func mesa_comedor_02(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var r := 0.55
	var y_tope := 0.74
	# Tablero redondo.
	var perfil := [Vector2(0.001, y_tope), Vector2(r - 0.03, y_tope),
		Vector2(r, y_tope - 0.02), Vector2(r, y_tope - 0.045), Vector2(r - 0.03, y_tope - 0.05),
		Vector2(0.001, y_tope - 0.05)]
	g.lathe(Vector3.ZERO, perfil, 18 if lod == 0 else 12, p.claro)
	# Faldón inferior.
	g.lathe(Vector3(0, 0, 0), [Vector2(0.001, y_tope - 0.10), Vector2(r - 0.06, y_tope - 0.10),
		Vector2(r - 0.04, y_tope - 0.14), Vector2(r - 0.04, y_tope - 0.20),
		Vector2(0.001, y_tope - 0.20)], 14 if lod == 0 else 10, p.oscuro)
	# Pata central torneada + pie de estrella.
	C.pata_torneada(g, 0, 0, 0.0, y_tope - 0.20, p.medio, lod)
	for i in 4:
		var ang := TAU * i / 4.0 + PI / 4.0
		var ex := cos(ang) * (r - 0.08)
		var ez := sin(ang) * (r - 0.08)
		C.pata_cuadrada(g, ex, ez, 0.0, 0.06, 0.035, p.oscuro, lod)
		C.travesaño(g, Vector3(0, 0.05, 0), Vector3(ex * 0.8, 0.05, ez * 0.8), 0.03, p.oscuro, lod)
	return _spec(g, {
		"dimensiones_m": Vector3(r * 2, y_tope, r * 2), "huella_xz": Vector2(r * 2, r * 2),
		"categoria": "mesa", "interacciones": ["comer", "trabajar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -r - 0.45)),
		},
		"colisiones": [
			{"forma": "cilindro", "radio": r * 0.9, "alto": y_tope - 0.20, "transform": Transform3D(Basis(), Vector3(0, (y_tope - 0.20) * 0.5, 0))},
			{"forma": "cilindro", "radio": r, "alto": 0.05, "transform": Transform3D(Basis(), Vector3(0, y_tope - 0.025, 0))},
		],
		"capacidad": 4, "soporte": "madera", "movilidad": "movil", "masa_kg": 28.0,
		"colocacion": "libre", "espacio_libre": Vector3(1.4, 0, 1.4),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 4},
	})


## mesa_centro_01 — mesa de centro baja de living (tablero + repisa).
static func mesa_centro_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.0
	var d := 0.55
	var y_tope := 0.42
	var pts := C.puntos_patas(w, d, 0.07)
	for pt in pts:
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.03, 0.04, p.medio, lod)
	# Tablero + repisa inferior.
	C.caja(g, Vector3(0, y_tope - 0.02, 0), Vector3(w, 0.04, d), p.claro, lod, 0.012)
	C.caja(g, Vector3(0, 0.18, 0), Vector3(w - 0.10, 0.025, d - 0.08), p.medio, lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "mesa", "interacciones": ["apoyar", "descansar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_tope, d), "transform": Transform3D(Basis(), Vector3(0, y_tope * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "movil", "masa_kg": 18.0,
		"colocacion": "libre", "espacio_libre": Vector3(0.5, 0, 0.5),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 4},
	})


## mesa_lateral_01 — mesilla de noche / lateral con cajón.
static func mesa_lateral_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.45
	var d := 0.40
	var y_tope := 0.55
	for pt in C.puntos_patas(w, d, 0.05):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.05, 0.035, p.oscuro, lod)
	# Caja con cajón.
	C.caja(g, Vector3(0, y_tope - 0.08, 0), Vector3(w - 0.02, 0.14, d - 0.02), p.medio, lod, 0.01)
	C.cajón(g, Vector3(0, y_tope - 0.10, -d * 0.5 - 0.005), w - 0.08, 0.10, 0.015, p.claro, p.oscuro, lod)
	# Tablero.
	C.caja(g, Vector3(0, y_tope - 0.018, 0), Vector3(w, 0.035, d), p.claro, lod, 0.01)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "mesa", "interacciones": ["apoyar", "almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.35)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_tope, d), "transform": Transform3D(Basis(), Vector3(0, y_tope * 0.5, 0))},
		],
		"capacidad": 1, "soporte": "madera", "movilidad": "movil", "masa_kg": 12.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.4, 0, 0.4),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 3},
	})


## velador_01 — velador con cajón y puerta.
static func velador_01(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_lacado(v)
	var g := GINFRA.new()
	var w := 0.40
	var d := 0.35
	var h := 0.62
	# Cuerpo lacado con zócalo.
	C.caja(g, Vector3(0, h * 0.5 + 0.02, 0), Vector3(w - 0.03, h - 0.04, d - 0.03), p.cuerpo, lod, 0.012)
	C.caja(g, Vector3(0, 0.045, 0), Vector3(w - 0.06, 0.09, d - 0.06), p.metal, lod, 0.008)
	# Cajón superior + puerta inferior.
	C.cajón(g, Vector3(0, h - 0.10, -d * 0.5 - 0.008), w - 0.10, 0.11, 0.014, p.puerta, p.metal, lod)
	C.puerta_mueble(g, Vector3(0, h * 0.5 + 0.02, -d * 0.5 - 0.004), Vector3(w - 0.09, h - 0.38, 0.016), p.cuerpo, p.puerta, lod)
	# Tablero superior en voladizo.
	C.caja(g, Vector3(0, h + 0.012, 0), Vector3(w + 0.04, 0.025, d + 0.04), p.puerta, lod, 0.01)
	return _spec(g, {
		"dimensiones_m": Vector3(w + 0.04, h + 0.03, d + 0.04), "huella_xz": Vector2(w + 0.04, d + 0.04),
		"categoria": "mesa", "interacciones": ["apoyar", "almacenar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h + 0.025, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.35)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, h + 0.03, d), "transform": Transform3D(Basis(), Vector3(0, (h + 0.03) * 0.5, 0))},
		],
		"capacidad": 1, "soporte": "madera_lacado", "movilidad": "movil", "masa_kg": 15.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.4, 0, 0.4),
		"destruccion": {"material": "madera_lacado", "combustible": false, "resistencia": "media", "piezas": 3},
	})


## velador_02 — velador metálico moderno con repisa.
static func velador_02(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 0.38
	var d := 0.32
	var h := 0.55
	var pts := C.puntos_patas(w, d, 0.04)
	for pt in pts:
		C.pata_tubo(g, pt.x, pt.y, 0.0, h - 0.03, 0.012, p.oscuro, lod)
	C.caja(g, Vector3(0, h - 0.03, 0), Vector3(w, 0.025, d), p.claro, lod, 0.008)
	C.caja(g, Vector3(0, h - 0.09, 0), Vector3(w - 0.05, 0.025, d - 0.05), p.medio, lod, 0.006)
	return _spec(g, {
		"dimensiones_m": Vector3(w, h - 0.005, d), "huella_xz": Vector2(w, d),
		"categoria": "mesa", "interacciones": ["apoyar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, h, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.3)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, 0.04, d), "transform": Transform3D(Basis(), Vector3(0, h - 0.02, 0))},
		],
		"capacidad": 0, "soporte": "metal_madera", "movilidad": "movil", "masa_kg": 6.0,
		"colocacion": "contra_pared", "espacio_libre": Vector3(0.35, 0, 0.35),
		"destruccion": {"material": "metal", "combustible": false, "resistencia": "alta", "piezas": 2},
	})


## mesa_comedor_003 — mesa redonda de 4 puestos.
static func mesa_comedor_003(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var r := 0.55
	var y_tope := 0.74
	# Pedestal central + base.
	g.cilindro_eje(Vector3(0, 0.0, 0), Vector3.UP, 0.30, 0.04, 14 if lod == 0 else 10, p.oscuro)
	g.cilindro_eje(Vector3(0, 0.04, 0), Vector3.UP, 0.05, y_tope - 0.10, 10, p.medio)
	g.disco(Vector3(0, y_tope - 0.075, 0), Vector3.UP, 0.16, 0.04, 12 if lod == 0 else 8, p.oscuro)
	# Tablero circular con borde.
	var perfil := [Vector2(0.001, y_tope - 0.035), Vector2(r - 0.05, y_tope - 0.035),
		Vector2(r, y_tope - 0.01), Vector2(r, y_tope + 0.005),
		Vector2(r - 0.05, y_tope + 0.02), Vector2(0.001, y_tope + 0.02)]
	g.lathe(Vector3(0, 0, 0), perfil, 20 if lod == 0 else 14, p.claro)
	return _spec(g, {
		"dimensiones_m": Vector3(r * 2, y_tope + 0.02, r * 2), "huella_xz": Vector2(r * 2, r * 2),
		"categoria": "mesa", "interacciones": ["comer", "apoyar", "sentarse"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope + 0.02, 0)),
			"asiento_1": Transform3D(Basis(), Vector3(0, 0, -r - 0.30)),
			"asiento_2": Transform3D(Basis(), Vector3(0, 0, r + 0.30)),
			"asiento_3": Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(r + 0.30, 0, 0)),
			"asiento_4": Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-r - 0.30, 0, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -r - 0.55)),
		},
		"colisiones": [
			{"forma": "caja", "tam": Vector3(r * 1.9, 0.06, r * 1.9), "transform": Transform3D(Basis(), Vector3(0, y_tope - 0.005, 0))},
			{"forma": "caja", "tam": Vector3(0.10, y_tope - 0.10, 0.10), "transform": Transform3D(Basis(), Vector3(0, (y_tope - 0.10) * 0.5, 0))},
		],
		"capacidad": 4, "soporte": "madera", "movilidad": "movil", "masa_kg": 30.0,
		"colocacion": "libre", "espacio_libre": Vector3(1.7, 0, 1.7),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 4},
	})


## mesa_centro_002 — mesa de centro baja con estante inferior.
static func mesa_centro_002(lod: int, v: int) -> Dictionary:
	var p := MAT.paleta_madera(v)
	var g := GINFRA.new()
	var w := 1.00
	var d := 0.55
	var y_tope := 0.42
	for pt in C.puntos_patas(w, d, 0.08):
		C.pata_cuadrada(g, pt.x, pt.y, 0.0, y_tope - 0.06, 0.05, p.oscuro, lod)
	# Estante inferior.
	C.estante(g, Vector3(0, 0.16, 0), w - 0.16, d - 0.16, 0.025, p.medio, lod)
	# Tablero fino + canto.
	C.caja(g, Vector3(0, y_tope - 0.02, 0), Vector3(w, 0.04, d), p.claro, lod, 0.012)
	# Zócalo decorativo bajo el tablero.
	C.caja(g, Vector3(0, y_tope - 0.07, 0), Vector3(w - 0.10, 0.05, d - 0.10), C.osc(p.medio, 0.9), lod, 0.008)
	return _spec(g, {
		"dimensiones_m": Vector3(w, y_tope, d), "huella_xz": Vector2(w, d),
		"categoria": "mesa", "interacciones": ["apoyar", "guardar"],
		"anclajes": {
			"superficie": Transform3D(Basis(), Vector3(0, y_tope, 0)),
			"acceso": Transform3D(Basis(), Vector3(0, 0, -d * 0.5 - 0.4)),
		},
		"colisiones": [
			{"forma": "box", "tam": Vector3(w, y_tope, d), "transform": Transform3D(Basis(), Vector3(0, y_tope * 0.5, 0))},
		],
		"capacidad": 0, "soporte": "madera", "movilidad": "movil", "masa_kg": 14.0,
		"colocacion": "libre", "espacio_libre": Vector3(1.1, 0, 0.7),
		"destruccion": {"material": "madera", "combustible": true, "resistencia": "media", "piezas": 6},
	})


static func _spec(g, extra: Dictionary) -> Dictionary:
	var spec := {"malla": g.malla(), "piezas": [], "colisiones": [], "anclajes": {}, "dimensiones_m": Vector3.ONE, "huella_xz": Vector2.ONE}
	spec.merge(extra, true)
	return spec
