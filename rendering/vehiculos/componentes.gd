extends RefCounted
## Biblioteca de componentes procedurales reutilizables V2 para vehículos de UNSCRIPTED.
## Bandas alfa sincronizadas con rendering/shaders/chapa.gdshader:
##   0.08 freno/posición | 0.20 intermitente/reflector/baliza | 0.29 faro delantero
##   0.40 reversa        | 0.50 cristal opaco (LOD1/2)       | 0.58 cromo/aleación/disco/escape
##   0.65 matrícula      | 0.70..0.89 pintura variable/fija  | 0.92 plástico/moldura/interior
##   0.97 caucho

const M = preload("res://rendering/vehiculos/malla_vehiculo.gd")

# Paleta de materiales por banda alfa
const CAUCHO := Color(0.11, 0.12, 0.14, 0.97)
const ARCO := Color(0.13, 0.14, 0.16, 0.92)
const PLASTICO := Color(0.16, 0.175, 0.195, 0.92)
const JUNTA := Color(0.19, 0.205, 0.225, 0.92)
const MOLDURA := Color(0.22, 0.235, 0.26, 0.92)
const INTERIOR := Color(0.16, 0.17, 0.19, 0.92)
const INTERIOR_ASIENTO := Color(0.20, 0.21, 0.23, 0.92)
const INTERIOR_TABLERO := Color(0.12, 0.13, 0.15, 0.92)

const CROMO := Color(0.76, 0.78, 0.80, 0.58)
const ALUMINIO := Color(0.70, 0.72, 0.74, 0.58)
const DISCO_FRENO := Color(0.45, 0.48, 0.52, 0.58)
const ALEACION_OSC := Color(0.32, 0.34, 0.38, 0.58)
const DORADO := Color(0.72, 0.58, 0.26, 0.58)
const CALIPER := Color(0.74, 0.16, 0.14, 0.92)

const VIDRIO := Color(0.16, 0.22, 0.28, 0.50)
const FRENO := Color(0.78, 0.08, 0.06, 0.08)
const POSICION_ROJA := Color(0.68, 0.10, 0.08, 0.08)
const FARO := Color(0.92, 0.90, 0.78, 0.29)
const REVERSA := Color(0.86, 0.88, 0.82, 0.40)
const AMBAR := Color(0.90, 0.54, 0.12, 0.20)
const REFLECTOR := Color(0.76, 0.12, 0.10, 0.20)
const ROJO_BALIZA := Color(0.88, 0.16, 0.14, 0.20)
const AZUL_BALIZA := Color(0.16, 0.42, 0.88, 0.20)

const PLACA := Color(0.88, 0.90, 0.88, 0.65)
const CREMA := Color(0.92, 0.91, 0.86, 0.92)
const AMARILLO_TAXI := Color(0.90, 0.70, 0.20, 0.92)
const MADERA := Color(0.54, 0.41, 0.26, 0.92)
const LONA := Color(0.42, 0.48, 0.52, 0.92)
const CAJA_MADERA := Color(0.64, 0.51, 0.33, 0.92)
const NARANJA_REF := Color(0.86, 0.46, 0.16, 0.20)
const FRANJA_AZUL_R34 := Color(0.10, 0.33, 0.72, 0.84)
const VERDE_CARAB := Color(0.16, 0.28, 0.21, 0.84)
const ROJO_BOMB := Color(0.66, 0.14, 0.12, 0.84)
const TEAL_SEG := Color(0.18, 0.48, 0.52, 0.92)


static func pintar(c: Color, alfa := 0.84) -> Color:
	return Color(c.r, c.g, c.b, alfa)


## ─── Rueda completa V2 (9 estilos de llanta + 5 perfiles de neumático) ───
static func rueda(
	m: M,
	centro: Vector3,
	radio: float,
	signo: int,
	llanta := "acero",
	perfil_neum := "convencional",
	doble := false,
	delantera := false,
	lod := 0
) -> void:
	var desde := m.inicio_vertices()
	var s := float(signo)
	var ancho := 0.22
	var f_aro := 0.60
	var segs := 16 if lod == 0 else (10 if lod == 1 else 8)

	match perfil_neum:
		"bajo":
			ancho = 0.255
			f_aro = 0.70
		"alto":
			ancho = 0.235
			f_aro = 0.54
		"todoterreno":
			ancho = 0.265
			f_aro = 0.52
		"comercial":
			ancho = 0.245
			f_aro = 0.56
		_:
			ancho = 0.215
			f_aro = 0.60

	if llanta == "pesado" or llanta == "industrial":
		ancho = 0.265
		f_aro = 0.52
		if lod == 0:
			segs = 14

	var r_aro := radio * f_aro
	var r_aro_int := r_aro * 0.86
	var hx := ancho * 0.5
	var x_out := centro.x + s * hx
	var x_in := centro.x - s * hx
	var out_n := Vector3(s, 0.0, 0.0)

	# Banda de rodadura y flancos del neumático
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := Vector3(0.0, sin(a0), cos(a0))
		var d1 := Vector3(0.0, sin(a1), cos(a1))
		var rn := (d0 + d1).normalized()
		var p_in0 := Vector3(x_in, centro.y, centro.z) + d0 * radio
		var p_in1 := Vector3(x_in, centro.y, centro.z) + d1 * radio
		var p_out0 := Vector3(x_out, centro.y, centro.z) + d0 * radio
		var p_out1 := Vector3(x_out, centro.y, centro.z) + d1 * radio
		var ro0 := Vector3(x_out, centro.y, centro.z) + d0 * r_aro
		var ro1 := Vector3(x_out, centro.y, centro.z) + d1 * r_aro
		var ri0 := Vector3(x_in, centro.y, centro.z) + d0 * r_aro
		var ri1 := Vector3(x_in, centro.y, centro.z) + d1 * r_aro
		m.quad(p_in0, p_in1, p_out1, p_out0, CAUCHO, rn)
		m.quad(ro0, ro1, p_out1, p_out0, CAUCHO, out_n)
		m.quad(p_in0, p_in1, ri1, ri0, CAUCHO, -out_n)

		if lod == 0:
			# Garganta interior y labio metálico del aro
			var b_out0 := Vector3(x_out - s * 0.012, centro.y, centro.z) + d0 * r_aro_int
			var b_out1 := Vector3(x_out - s * 0.012, centro.y, centro.z) + d1 * r_aro_int
			var b_in0 := Vector3(x_in + s * 0.018, centro.y, centro.z) + d0 * r_aro_int
			var b_in1 := Vector3(x_in + s * 0.018, centro.y, centro.z) + d1 * r_aro_int
			m.quad(b_in0, b_in1, b_out1, b_out0, ARCO, -rn)
			var l_f0 := Vector3(x_out + s * 0.008, centro.y, centro.z) + d0 * r_aro
			var l_f1 := Vector3(x_out + s * 0.008, centro.y, centro.z) + d1 * r_aro
			var l_i0 := Vector3(x_out + s * 0.008, centro.y, centro.z) + d0 * r_aro_int
			var l_i1 := Vector3(x_out + s * 0.008, centro.y, centro.z) + d1 * r_aro_int
			var l_b0 := Vector3(x_out - s * 0.036, centro.y, centro.z) + d0 * r_aro_int
			var l_b1 := Vector3(x_out - s * 0.036, centro.y, centro.z) + d1 * r_aro_int
			var col_lip := _color_llanta(llanta)
			m.quad(l_i0, l_i1, l_f1, l_f0, col_lip, out_n)
			m.quad(l_b0, l_b1, l_i1, l_i0, col_lip, -rn)

	var col_aro := _color_llanta(llanta)
	if lod >= 1:
		# Cara simple con contraste de aro y buje
		m.disco_x(Vector3(x_out + s * 0.004, centro.y, centro.z), r_aro, 0.018, col_aro, s, segs)
		if lod == 1:
			m.disco_x(Vector3(x_out + s * 0.014, centro.y, centro.z), r_aro * 0.30, 0.014, JUNTA, s, 8)
	else:
		# Disco de freno y cáliper visibles tras los radios
		var x_disc := x_out - s * 0.088
		m.disco_x(Vector3(x_disc, centro.y, centro.z), r_aro * 0.78, 0.022, DISCO_FRENO, s, 10)
		m.disco_x(Vector3(x_out - s * 0.118, centro.y, centro.z), r_aro_int, 0.016, ARCO, s, 10)
		if llanta in ["seis_radios", "cinco_radios", "deportiva", "multirradio"]:
			m.caja(Vector3(x_out - s * 0.072, centro.y + r_aro * 0.35, centro.z - r_aro * 0.38), Vector3(0.042, r_aro * 0.42, r_aro * 0.32), CALIPER if llanta in ["seis_radios", "deportiva"] else MOLDURA)

		# Buje central
		var x_hub := x_out - s * 0.026
		m.disco_x(Vector3(x_hub + s * 0.014, centro.y, centro.z), r_aro * 0.28, 0.026, col_aro, s, 10)
		m.disco_x(Vector3(x_hub + s * 0.028, centro.y, centro.z), r_aro * 0.15, 0.014, JUNTA, s, 8)

		# Diseño específico de radios / agujeros para los 9 estilos
		match llanta:
			"acero":
				m.disco_x(Vector3(x_out - s * 0.020, centro.y, centro.z), r_aro_int * 0.98, 0.020, col_aro, s, 10)
				for k in 8:
					var ang := k * TAU / 8.0
					var p := Vector3(x_out - s * 0.008, centro.y + sin(ang) * r_aro_int * 0.68, centro.z + cos(ang) * r_aro_int * 0.68)
					m.disco_x(p, r_aro * 0.11, 0.010, ARCO, s, 6)
			"tapacubos":
				m.disco_x(Vector3(x_out + s * 0.006, centro.y, centro.z), r_aro * 0.94, 0.020, ALUMINIO, s, 12)
				for k in 6:
					var ang := k * TAU / 6.0
					var p := Vector3(x_out + s * 0.017, centro.y + sin(ang) * r_aro * 0.64, centro.z + cos(ang) * r_aro * 0.64)
					m.disco_x(p, r_aro * 0.12, 0.008, JUNTA, s, 6)
			"cinco_radios", "aleacion":
				_radios(m, centro, x_hub, x_out, s, 5, r_aro * 0.19, r_aro_int, col_aro, 0.036, 0.024)
			"seis_radios":
				_radios(m, centro, x_hub, x_out, s, 6, r_aro * 0.19, r_aro_int, col_aro, 0.042, 0.024)
			"multirradio":
				_radios(m, centro, x_hub, x_out, s, 10, r_aro * 0.18, r_aro_int, col_aro, 0.024, 0.020)
			"deportiva":
				_radios(m, centro, x_hub, x_out, s, 5, r_aro * 0.18, r_aro_int, col_aro, 0.040, 0.024, 0.22)
				_radios(m, centro, x_hub, x_out, s, 5, r_aro * 0.18, r_aro_int, col_aro, 0.030, 0.022, -0.22)
			"todoterreno":
				_radios(m, centro, x_hub, x_out, s, 6, r_aro * 0.22, r_aro_int, ALEACION_OSC, 0.048, 0.028)
			"comercial":
				m.disco_x(Vector3(x_out - s * 0.018, centro.y, centro.z), r_aro_int * 0.96, 0.022, col_aro, s, 10)
				for k in 6:
					var ang := k * TAU / 6.0
					var p := Vector3(x_out - s * 0.005, centro.y + sin(ang) * r_aro_int * 0.62, centro.z + cos(ang) * r_aro_int * 0.62)
					m.disco_x(p, r_aro * 0.14, 0.010, ARCO, s, 6)
			"pesado", "industrial":
				m.disco_x(Vector3(x_out - s * 0.032, centro.y, centro.z), r_aro_int * 0.96, 0.028, col_aro, s, 10)
				for k in 8:
					var ang := k * TAU / 8.0
					var p := Vector3(x_out - s * 0.014, centro.y + sin(ang) * r_aro_int * 0.64, centro.z + cos(ang) * r_aro_int * 0.64)
					m.disco_x(p, r_aro * 0.11, 0.012, ARCO, s, 6)
				m.disco_x(Vector3(x_out + s * 0.018, centro.y, centro.z), r_aro * 0.26, 0.055, JUNTA, s, 8)
			_:
				_radios(m, centro, x_hub, x_out, s, 5, r_aro * 0.19, r_aro_int, col_aro, 0.036, 0.024)

	# Rueda gemela interior en ejes traseros de pesados
	if doble:
		var p2 := centro - Vector3(s * (ancho * 1.12), 0.0, 0.0)
		var x2_in := p2.x - s * (ancho * 0.48)
		var x2_out := p2.x + s * (ancho * 0.42)
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			var d0 := Vector3(0.0, sin(a0), cos(a0)) * radio
			var d1 := Vector3(0.0, sin(a1), cos(a1)) * radio
			m.quad(Vector3(x2_in, p2.y, p2.z) + d0, Vector3(x2_in, p2.y, p2.z) + d1, Vector3(x2_out, p2.y, p2.z) + d1, Vector3(x2_out, p2.y, p2.z) + d0, CAUCHO, (d0 + d1).normalized())
		m.disco_x(Vector3(x2_in, p2.y, p2.z), radio * 0.96, 0.015, CAUCHO, -s, segs)

	m.etiquetar_rueda(desde, centro, delantera)


static func _radios(m: M, centro: Vector3, x_hub: float, x_out: float, s: float, n: int, r0: float, r1: float, col: Color, ancho: float, grosor: float, desfase := 0.0) -> void:
	for k in n:
		var ang := float(k) * TAU / float(n) + desfase
		var pa := Vector3(x_hub + s * 0.008, centro.y + sin(ang) * r0, centro.z + cos(ang) * r0)
		var pb := Vector3(x_out - s * 0.018, centro.y + sin(ang) * r1, centro.z + cos(ang) * r1)
		m.caja_ab(pa, pb, ancho, grosor, col, Vector3.RIGHT * s)


static func _color_llanta(llanta: String) -> Color:
	match llanta:
		"acero": return Color(0.50, 0.52, 0.54, 0.58)
		"deportiva": return Color(0.76, 0.72, 0.62, 0.58)
		"todoterreno": return ALEACION_OSC
		"comercial": return Color(0.58, 0.60, 0.62, 0.58)
		"pesado", "industrial": return Color(0.60, 0.62, 0.60, 0.58)
		_: return ALUMINIO


## ─── Matrícula chilena procedural con marco ───
static func matricula(m: M, p: Vector3, w_pl: float, h_pl: float, dir_z: float) -> void:
	var n := Vector3(0.0, 0.0, dir_z)
	m.caja(p, Vector3(w_pl + 0.036, h_pl + 0.026, 0.020), PLASTICO)
	var zp := p.z + dir_z * 0.012
	var hx := w_pl * 0.5
	var hy := h_pl * 0.5
	if dir_z > 0.0:
		m.quad_uv(Vector3(p.x - hx, p.y - hy, zp), Vector3(p.x - hx, p.y + hy, zp), Vector3(p.x + hx, p.y + hy, zp), Vector3(p.x + hx, p.y - hy, zp), PLACA, n, Vector2(2.0, 1.0), Vector2(2.0, 0.0), Vector2(3.0, 0.0), Vector2(3.0, 1.0))
	else:
		m.quad_uv(Vector3(p.x + hx, p.y - hy, zp), Vector3(p.x + hx, p.y + hy, zp), Vector3(p.x - hx, p.y + hy, zp), Vector3(p.x - hx, p.y - hy, zp), PLACA, n, Vector2(2.0, 1.0), Vector2(2.0, 0.0), Vector2(3.0, 0.0), Vector2(3.0, 1.0))


## ─── Parrillas delanteras diferenciadas ───
static func parrilla(m: M, estilo: String, w: float, y: float, z_frente: float, color_base: Color, lod := 0) -> void:
	var z := z_frente - 0.014
	match estilo:
		"panal":
			m.caja(Vector3(0.0, y, z), Vector3(w * 0.96, 0.21, 0.045), PLASTICO)
			if lod <= 1:
				for ry: float in [-0.055, 0.0, 0.055]:
					m.caja(Vector3(0.0, y + ry, z - 0.024), Vector3(w * 0.88, 0.020, 0.014), MOLDURA)
				m.caja(Vector3(0.0, y + 0.01, z - 0.030), Vector3(0.11, 0.052, 0.016), CROMO)
		"vertical":
			m.caja(Vector3(0.0, y + 0.02, z), Vector3(w * 0.94, 0.28, 0.050), color_base)
			for i in range(-3, 4):
				m.caja(Vector3(i * (w * 0.115), y + 0.02, z - 0.026), Vector3(0.056, 0.21, 0.018), CAUCHO)
		"deportiva":
			m.caja(Vector3(0.0, y, z), Vector3(w * 0.82, 0.105, 0.040), PLASTICO)
			m.caja(Vector3(0.0, y, z - 0.024), Vector3(0.12, 0.048, 0.016), CROMO)
			# Toma inferior con intercooler
			m.caja(Vector3(0.0, 0.30, z - 0.010), Vector3(w * 0.96, 0.19, 0.045), PLASTICO)
			if lod == 0:
				for k in 3:
					m.caja(Vector3(0.0, 0.24 + k * 0.058, z - 0.035), Vector3(w * 0.86, 0.016, 0.014), ALUMINIO)
		"doble":
			for s: int in [-1, 1]:
				m.caja(Vector3(s * w * 0.22, y, z - 0.010), Vector3(w * 0.35, 0.20, 0.042), CROMO)
				m.caja(Vector3(s * w * 0.22, y, z - 0.024), Vector3(w * 0.29, 0.15, 0.022), PLASTICO)
				if lod == 0:
					for dx: float in [-0.07, 0.0, 0.07]:
						m.caja(Vector3(s * w * 0.22 + dx, y, z - 0.034), Vector3(0.014, 0.14, 0.012), JUNTA)
		"clasica":
			m.caja(Vector3(0.0, y, z), Vector3(w * 0.88, 0.15, 0.040), PLASTICO)
			m.caja(Vector3(0.0, y, z - 0.022), Vector3(w * 0.90, 0.032, 0.016), CROMO)
			m.caja(Vector3(0.0, y + 0.055, z - 0.022), Vector3(w * 0.86, 0.018, 0.014), CROMO)
			m.caja(Vector3(0.0, y, z - 0.028), Vector3(0.08, 0.06, 0.016), CROMO)
		"industrial":
			m.caja(Vector3(0.0, y, z), Vector3(w * 1.24, 0.36, 0.050), PLASTICO)
			for ry: float in [-0.10, 0.0, 0.10]:
				m.caja(Vector3(0.0, y + ry, z - 0.026), Vector3(w * 1.12, 0.032, 0.016), ALUMINIO)
		"bus":
			m.caja(Vector3(0.0, y, z), Vector3(w * 1.16, 0.26, 0.048), PLASTICO)
			for ry: float in [-0.06, 0.05]:
				m.caja(Vector3(0.0, y + ry, z - 0.026), Vector3(w * 0.98, 0.026, 0.014), CROMO)
		_:
			m.caja(Vector3(0.0, y, z), Vector3(w * 0.84, 0.16, 0.040), PLASTICO)
			m.caja(Vector3(0.0, y + 0.02, z - 0.022), Vector3(w * 0.72, 0.030, 0.016), CROMO)
			if lod == 0:
				m.caja(Vector3(0.0, y + 0.02, z - 0.030), Vector3(0.095, 0.050, 0.014), CROMO)


## ─── Ópticas delanteras y traseras V2 (7 estilos) ───
static func opticas_delanteras(m: M, estilo: String, w: float, y: float, z_frente: float, lod := 0, intermitente_redondo := Vector2(.82, -.08)) -> void:
	var z := z_frente - 0.010
	for lado: int in [-1, 1]:
		var s := float(lado)
		match estilo:
			"redonda":
				var c := Vector3(s * w * 0.66, y, z)
				m.disco_z(c, 0.138, 0.038, CROMO, -1.0, 12 if lod == 0 else 8)
				m.disco_z(c + Vector3(0.0, 0.0, -0.018), 0.115, 0.026, FARO, -1.0, 12 if lod == 0 else 8)
				m.caja(Vector3(s * w * intermitente_redondo.x, y + intermitente_redondo.y, z + 0.005), Vector3(0.11, 0.065, 0.032), AMBAR)
			"doble":
				for dx: float in [-0.095, 0.095]:
					var c := Vector3(s * (w * 0.66 + dx), y, z)
					m.disco_z(c, 0.092, 0.032, PLASTICO, -1.0, 10 if lod == 0 else 6)
					m.disco_z(c + Vector3(0.0, 0.0, -0.014), 0.076, 0.024, FARO, -1.0, 10 if lod == 0 else 6)
				m.caja(Vector3(s * w * 0.86, y, z + 0.008), Vector3(0.07, 0.08, 0.032), AMBAR)
			"fina", "moderna":
				m.caja(Vector3(s * w * 0.64, y, z), Vector3(0.40, 0.105, 0.036), PLASTICO)
				m.caja(Vector3(s * w * 0.61, y + 0.006, z - 0.018), Vector3(0.30, 0.064, 0.018), FARO)
				if lod == 0:
					m.caja(Vector3(s * w * 0.61, y - 0.030, z - 0.022), Vector3(0.32, 0.016, 0.012), REVERSA)
				m.caja(Vector3(s * w * 0.83, y, z - 0.012), Vector3(0.08, 0.072, 0.024), AMBAR)
			"apilada":
				m.caja(Vector3(s * w * 0.66, y + 0.02, z), Vector3(0.28, 0.22, 0.036), PLASTICO)
				m.caja(Vector3(s * w * 0.65, y + 0.04, z - 0.018), Vector3(0.21, 0.12, 0.018), FARO)
				m.caja(Vector3(s * w * 0.65, y - 0.05, z - 0.016), Vector3(0.20, 0.05, 0.018), AMBAR)
			"clasica":
				m.caja(Vector3(s * w * 0.65, y, z), Vector3(0.34, 0.14, 0.038), CROMO)
				m.caja(Vector3(s * w * 0.63, y, z - 0.018), Vector3(0.25, 0.105, 0.018), FARO)
				m.caja(Vector3(s * w * 0.80, y, z - 0.012), Vector3(0.075, 0.105, 0.024), AMBAR)
			_: # "rect"
				m.caja(Vector3(s * w * 0.64, y, z), Vector3(0.38, 0.135, 0.038), PLASTICO)
				m.caja(Vector3(s * w * 0.61, y, z - 0.018), Vector3(0.26, 0.095, 0.018), FARO)
				m.caja(Vector3(s * w * 0.80, y, z - 0.012), Vector3(0.085, 0.095, 0.022), AMBAR)


static func opticas_traseras(m: M, estilo: String, w: float, y: float, z_cola: float, lod := 0) -> void:
	var z := z_cola + 0.010
	for lado: int in [-1, 1]:
		var s := float(lado)
		match estilo:
			"apilada":
				# Focos verticales integrados en pilar/esquina (hatch/SUV/van)
				m.caja(Vector3(s * w * 0.78, y + 0.10, z), Vector3(0.18, 0.44, 0.036), PLASTICO)
				m.caja(Vector3(s * w * 0.78, y + 0.18, z + 0.018), Vector3(0.13, 0.20, 0.018), FRENO)
				m.caja(Vector3(s * w * 0.78, y + 0.02, z + 0.018), Vector3(0.13, 0.085, 0.018), AMBAR)
				m.caja(Vector3(s * w * 0.78, y - 0.06, z + 0.018), Vector3(0.13, 0.068, 0.018), REVERSA)
			"redonda":
				m.disco_z(Vector3(s * w * 0.68, y, z), 0.115, 0.032, CROMO, 1.0, 10 if lod == 0 else 6)
				m.disco_z(Vector3(s * w * 0.68, y, z + 0.016), 0.092, 0.022, FRENO, 1.0, 10 if lod == 0 else 6)
				m.caja(Vector3(s * w * 0.52, y - 0.02, z + 0.012), Vector3(0.085, 0.055, 0.018), REVERSA)
			"fina", "moderna":
				m.caja(Vector3(s * w * 0.64, y, z), Vector3(0.46, 0.125, 0.034), PLASTICO)
				m.caja(Vector3(s * w * 0.67, y + 0.018, z + 0.018), Vector3(0.32, 0.062, 0.016), FRENO)
				m.caja(Vector3(s * w * 0.50, y - 0.028, z + 0.018), Vector3(0.14, 0.038, 0.016), REVERSA)
				m.caja(Vector3(s * w * 0.80, y - 0.028, z + 0.018), Vector3(0.11, 0.038, 0.016), AMBAR)
			"doble":
				m.caja(Vector3(s * w * 0.66, y, z), Vector3(0.42, 0.155, 0.034), PLASTICO)
				m.caja(Vector3(s * w * 0.72, y + 0.02, z + 0.018), Vector3(0.16, 0.095, 0.018), FRENO)
				m.caja(Vector3(s * w * 0.54, y + 0.02, z + 0.018), Vector3(0.14, 0.095, 0.018), POSICION_ROJA)
				m.caja(Vector3(s * w * 0.63, y - 0.048, z + 0.018), Vector3(0.28, 0.040, 0.016), REVERSA)
			"clasica":
				m.caja(Vector3(s * w * 0.68, y, z), Vector3(0.34, 0.145, 0.034), CROMO)
				m.caja(Vector3(s * w * 0.74, y, z + 0.018), Vector3(0.13, 0.105, 0.016), FRENO)
				m.caja(Vector3(s * w * 0.61, y, z + 0.018), Vector3(0.09, 0.105, 0.016), AMBAR)
				m.caja(Vector3(s * w * 0.54, y, z + 0.018), Vector3(0.07, 0.105, 0.016), REVERSA)
			_: # "rect"
				m.caja(Vector3(s * w * 0.65, y, z), Vector3(0.40, 0.155, 0.034), PLASTICO)
				m.caja(Vector3(s * w * 0.70, y + 0.024, z + 0.018), Vector3(0.24, 0.078, 0.016), FRENO)
				m.caja(Vector3(s * w * 0.52, y - 0.034, z + 0.018), Vector3(0.13, 0.052, 0.016), REVERSA)
				m.caja(Vector3(s * w * 0.72, y - 0.034, z + 0.018), Vector3(0.14, 0.052, 0.016), AMBAR)


## ─── Retrovisor ahusado con brazo delgado ───
static func retrovisor(m: M, x_base: float, y: float, z: float, lado: int, color_carcasa: Color, grande := false) -> void:
	var s := float(lado)
	if grande:
		# Retrovisor de camión / bus sobre brazo tubular doble
		m.cilindro(Vector3(x_base, y + 0.24, z), Vector3(x_base + s * 0.18, y + 0.24, z - 0.04), 0.016, 0.016, JUNTA, 6)
		m.cilindro(Vector3(x_base, y - 0.08, z), Vector3(x_base + s * 0.18, y - 0.08, z - 0.04), 0.016, 0.016, JUNTA, 6)
		m.caja(Vector3(x_base + s * 0.20, y + 0.08, z - 0.04), Vector3(0.08, 0.36, 0.16), PLASTICO)
	else:
		m.caja(Vector3(x_base + s * 0.045, y + 0.01, z), Vector3(0.10, 0.036, 0.055), PLASTICO)
		var x0 := minf(x_base + s * 0.07, x_base + s * 0.20)
		var x1 := maxf(x_base + s * 0.07, x_base + s * 0.20)
		m.prisma_perfil_x(x0, x1, Vector2(z - 0.06, y), Vector2(z + 0.055, y), Vector2(z + 0.045, y + 0.085), Vector2(z - 0.04, y + 0.072), color_carcasa)


## ─── Manillas, moldura lateral corta entre ejes (sin pisar ruedas) y limpiaparabrisas ───
static func detalles_laterales(m: M, p: Dictionary, color_bajo: Color, puertas := 4, con_antena := false, lod := 0) -> void:
	var w: float = p.w
	var y_c: float = p.y_cintura
	var z_del: float = p.z_del
	var z_tras: float = p.z_tras
	var r_arco: float = p.r_arco
	var z_mold_0 := z_del + r_arco + 0.04
	var z_mold_1 := z_tras - r_arco - 0.04
	var hay_moldura := z_mold_1 > z_mold_0 + 0.25

	for lado: int in [-1, 1]:
		var s := float(lado)
		var xd := s * (w + 0.005)
		if hay_moldura:
			# Faldón inferior entre pasos de rueda (nunca cruza las ruedas)
			m.caja(Vector3(s * (w - 0.01), p.y_suelo + 0.03, (z_mold_0 + z_mold_1) * 0.5), Vector3(0.05, 0.06, z_mold_1 - z_mold_0), PLASTICO)
			if lod <= 1:
				m.caja(Vector3(xd, lerpf(p.y_suelo, y_c, 0.44), (z_mold_0 + z_mold_1) * 0.5), Vector3(0.022, 0.046, (z_mold_1 - z_mold_0) * 0.96), MOLDURA)
		if lod == 0:
			# Líneas sutiles de puerta (solo dentro del vano entre ruedas)
			var z_puerta_f: float = maxf(z_mold_0 + 0.04, float(p.z_cab_f) + 0.05)
			if z_puerta_f < z_mold_1 - 0.08:
				m.caja(Vector3(xd, lerpf(p.y_suelo + 0.14, y_c - 0.04, 0.5), z_puerta_f), Vector3(0.010, y_c - p.y_suelo - 0.22, 0.012), JUNTA)
			if puertas >= 4:
				var zb: float = clampf((float(p.z_rf_f) + float(p.z_rf_r)) * 0.5 + 0.04, z_mold_0 + 0.15, z_mold_1 - 0.15)
				m.caja(Vector3(xd, lerpf(p.y_suelo + 0.14, y_c - 0.04, 0.5), zb), Vector3(0.010, y_c - p.y_suelo - 0.22, 0.012), JUNTA)
		# Manillas de puerta (confinadas entre pasos de rueda)
		var zm1: float = clampf(float(p.z_rf_f) + 0.45, z_mold_0 + 0.18, z_mold_1 - 0.18)
		m.caja(Vector3(xd + s * 0.008, y_c - 0.13, zm1), Vector3(0.024, 0.034, 0.12), JUNTA)
		if puertas >= 4:
			var zm2: float = clampf(float(p.z_rf_r) - 0.10, zm1 + 0.45, z_mold_1 - 0.12)
			if zm2 > zm1 + 0.42 and zm2 <= z_mold_1 - 0.08:
				m.caja(Vector3(xd + s * 0.008, y_c - 0.13, zm2), Vector3(0.024, 0.034, 0.12), JUNTA)
		# Retrovisor
		retrovisor(m, s * (w - 0.01), p.anclajes.retrovisor_y, p.anclajes.retrovisor_z, lado, color_bajo, false)
		# Intermitente lateral
		if lod == 0 and p.z_del + r_arco + 0.12 < p.z_cab_f:
			m.caja(Vector3(xd + s * 0.004, y_c - 0.22, p.z_del + r_arco + 0.08), Vector3(0.014, 0.028, 0.068), AMBAR)

	# Limpiaparabrisas delanteros
	if lod == 0:
		for sx: float in [-0.26, 0.20]:
			m.caja_ab(
				Vector3(sx * w - 0.18, y_c + 0.018, p.z_cab_f + 0.02),
				Vector3(sx * w + 0.22, y_c + 0.028, p.z_cab_f + 0.06),
				0.020, 0.016, CAUCHO
			)
	# Antena
	if con_antena:
		var pa: Vector3 = p.anclajes.antena
		m.cilindro(pa, pa + Vector3(0.0, 0.26, 0.12), 0.016, 0.008, JUNTA, 5)


## ─── Limpialuneta trasero (hatchback, SUV, wagon, minivan) ───
static func limpialuneta(m: M, p: Dictionary) -> void:
	var z_piv: float = p.z_cab_r - 0.02
	var y_piv: float = p.y_cintura + 0.04
	m.caja(Vector3(0.0, y_piv, z_piv + 0.012), Vector3(0.055, 0.040, 0.030), PLASTICO)
	m.caja_ab(Vector3(0.0, y_piv, z_piv + 0.022), Vector3(0.32, y_piv + 0.06, z_piv - 0.02), 0.020, 0.016, CAUCHO)


## ─── Escape hueco cromado ───
static func escape(m: M, pos: Vector3, doble := false, radio_t := 0.052, lod := 0) -> void:
	var segs := 10 if lod == 0 else 6
	if doble:
		for sx: float in [-1.0, 1.0]:
			m.tubo_z(Vector3(sx * absf(pos.x), pos.y, pos.z), radio_t, radio_t * 0.72, 0.16, CROMO, segs)
	else:
		m.tubo_z(pos, radio_t, radio_t * 0.72, 0.16, CROMO, segs)


## ─── Alerón trasero ───
static func aleron(m: M, estilo: String, w: float, y: float, z: float, color_ala: Color) -> void:
	match estilo:
		"lip":
			m.caja(Vector3(0.0, y + 0.055, z), Vector3(w * 1.56, 0.052, 0.16), color_ala)
		"alto":
			for sx: int in [-1, 1]:
				m.caja_ab(Vector3(sx * w * 0.56, y + 0.02, z - 0.06), Vector3(sx * w * 0.56, y + 0.28, z + 0.02), 0.045, 0.09, JUNTA, Vector3.RIGHT)
				m.caja(Vector3(sx * w * 0.80, y + 0.28, z + 0.02), Vector3(0.032, 0.16, 0.26), color_ala)
			m.caja_rot(Vector3(0.0, y + 0.30, z + 0.02), Vector3(w * 1.62, 0.044, 0.22), Vector3(0.08, 0.0, 0.0), color_ala)
		"aro":
			for sx: int in [-1, 1]:
				m.cilindro(Vector3(sx * w * 0.72, y + 0.02, z), Vector3(sx * w * 0.62, y + 0.38, z + 0.03), 0.055, 0.048, color_ala, 8)
			m.caja(Vector3(0.0, y + 0.39, z + 0.04), Vector3(w * 1.32, 0.058, 0.24), color_ala)
		"rally":
			for sx: int in [-1, 1]:
				m.caja(Vector3(sx * w * 0.70, y + 0.18, z), Vector3(0.055, 0.34, 0.22), color_ala)
			m.caja(Vector3(0.0, y + 0.34, z + 0.01), Vector3(w * 1.50, 0.052, 0.24), color_ala)
			m.caja(Vector3(0.0, y + 0.18, z + 0.02), Vector3(w * 1.40, 0.036, 0.18), color_ala)


## ─── Barras de techo / portaequipaje ───
static func barras_techo(m: M, w: float, y_techo: float, z_centro: float, largo: float) -> void:
	for sx: int in [-1, 1]:
		var x := sx * w * 0.64
		m.caja(Vector3(x, y_techo + 0.065, z_centro), Vector3(0.052, 0.040, largo), JUNTA)
		for dz: float in [-largo * 0.42, largo * 0.42]:
			m.caja(Vector3(x, y_techo + 0.028, z_centro + dz), Vector3(0.060, 0.058, 0.095), PLASTICO)
	for dz: float in [-largo * 0.26, largo * 0.26]:
		m.caja(Vector3(0.0, y_techo + 0.088, z_centro + dz), Vector3(w * 1.30, 0.024, 0.046), MOLDURA)


## ─── Baliza de emergencia o servicio ───
static func baliza(m: M, y: float, z: float, w: float, tipo: String) -> void:
	m.caja(Vector3(0.0, y + 0.032, z), Vector3(w * 1.06, 0.052, 0.22), JUNTA)
	if tipo == "baliza_rb":
		m.caja(Vector3(-w * 0.33, y + 0.095, z), Vector3(w * 0.42, 0.095, 0.20), ROJO_BALIZA)
		m.caja(Vector3(w * 0.33, y + 0.095, z), Vector3(w * 0.42, 0.095, 0.20), AZUL_BALIZA)
		m.caja(Vector3(0.0, y + 0.095, z), Vector3(w * 0.20, 0.095, 0.20), CREMA)
	else:
		m.caja(Vector3(0.0, y + 0.095, z), Vector3(w * 0.90, 0.095, 0.20), AMBAR)


## ─── Rueda de repuesto montada en portón trasero ───
static func rueda_repuesto(m: M, y: float, z: float, radio: float) -> void:
	var c := Vector3(0.0, y, z)
	m.disco_z(c, radio * 0.86, 0.22, CAUCHO, 1.0, 12)
	m.disco_z(c + Vector3(0.0, 0.0, 0.115), radio * 0.48, 0.024, ALUMINIO, 1.0, 10)
	m.disco_z(c + Vector3(0.0, 0.0, 0.128), radio * 0.20, 0.016, JUNTA, 1.0, 8)
