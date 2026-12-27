extends RefCounted
## Semaforos chilenos UOCT / CONASET (D3). Firma comun:
## (semilla, lod, encendida, temperatura) -> {malla, emisiva, material_emisivo, meta}
## Convencion frontal: -Z. Mirando desde -Z hacia +Z, izquierda del conductor es +X
## y derecha es -X -> orden horizontal R-A-V: Rojo (+X), Amarillo (0), Verde (-X).
## Todas las cabezas tienen abrazaderas/horquillas metalicas rigidas sin brechas.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")

const CARCASA := Color("202428")
const PLACA := Color("16181c")
const BORDE_BLANCO := Color("e6e4de")
const ROJO := Color("e02822")
const AMARILLO := Color("f5b915")
const VERDE := Color("20c854")
const POSTE := Color("3b424a")
const ACERO := Color("6f7882")

static var _mat_opticas: StandardMaterial3D = null


static func _material_opticas() -> StandardMaterial3D:
	if _mat_opticas == null:
		_mat_opticas = StandardMaterial3D.new()
		_mat_opticas.vertex_color_use_as_albedo = true
		_mat_opticas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _mat_opticas


## Poste metalico con plinto de hormigon, placa base y pernos (LOD0).
static func _poste(g: G, h: float, s0: float, s1: float, lod: int) -> void:
	var col_p := Mat.col(POSTE, Mat.FAMILIA_METAL)
	var col_h := Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON)
	g.caja_lod(Vector3(0, 0.22, 0), Vector3(0.44, 0.44, 0.44), 0.025, col_h, lod)
	g.caja(Vector3(0, 0.47, 0), Vector3(0.32, 0.06, 0.32), col_p)
	if lod == 0:
		for i in 4:
			var ang := PI / 4.0 + TAU * float(i) / 4.0
			g.tornillo(Vector3(cos(ang) * 0.12, 0.50, sin(ang) * 0.12), Vector3.UP, 0.011, 0.032, Mat.metal())
	var anillos := []
	var n := 4 if lod == 0 else (3 if lod == 1 else 2)
	for i in n:
		var t := float(i) / float(n - 1)
		var s := lerpf(s0, s1, t)
		anillos.append(Comp.anillo_chaflan(Vector3(0, 0.46 + t * (h - 0.46), 0), s, s, s * 0.18))
	Comp.loft_anillos(g, anillos, col_p, true, true)
	# Remate superior del poste.
	g.caja(Vector3(0, h + 0.02, 0), Vector3(s1 * 2.1, 0.05, s1 * 2.1), Mat.col(CARCASA, Mat.FAMILIA_ESTRUCTURA))


## Lente circular + visera superior envolvente + aro oscuro.
static func _lente_circular(g: G, ge: G, pos: Vector3, dir: Vector3, r: float, color: Color,
		encendida: bool, lod: int) -> void:
	var n := dir.normalized()
	var up := Vector3.UP if absf(n.y) < 0.92 else Vector3.RIGHT
	var right := up.cross(n).normalized()
	var real_up := n.cross(right).normalized()
	var lados := 10 if lod == 0 else (7 if lod == 1 else 6)
	var aro := Mat.col(CARCASA, Mat.FAMILIA_ESTRUCTURA)
	# Aro perimetral.
	g.disco(pos, n, r * 1.18, 0.035, lados, aro)
	# Visera superior (capucha semicircular simplificada con 3 facetas).
	var largo_v := r * (1.85 if lod == 0 else 1.35)
	var b_v := Basis(right, real_up, n)
	g.caja_orientada(pos + n * (largo_v * 0.5) + real_up * (r * 1.05),
		Vector3(r * 1.85, 0.022, largo_v), b_v, aro)
	if lod == 0:
		for sx in [-1.0, 1.0]:
			g.caja_orientada(pos + n * (largo_v * 0.36) + right * (sx * r * 0.96) + real_up * (r * 0.45),
				Vector3(0.020, r * 1.25, largo_v * 0.72), b_v, aro)
	# Lente LED en malla emisiva (color real por vertice) o apagado.
	if encendida:
		ge.disco(pos + n * 0.020, n, r * 0.96, 0.016, lados, Color(color.r, color.g, color.b, 1.0))
	else:
		g.disco(pos + n * 0.020, n, r * 0.96, 0.016, lados, Mat.col(color.darkened(0.55), Mat.FAMILIA_ESTRUCTURA))


## Cabezal vehicular vertical de 3 opticas (300 mm) con placa contraste UOCT.
static func _cabeza_vertical(g: G, ge: G, centro: Vector3, dir: Vector3, ancho: float,
		colores: Array, encendida: bool, lod: int) -> Array:
	var n := dir.normalized()
	var up := Vector3.UP
	var right := up.cross(n).normalized()
	var b := Basis(right, up, n)
	var alto := colores.size() * ancho * 1.16 + 0.12
	var fondo := ancho * 0.62
	var carc := Mat.col(CARCASA, Mat.FAMILIA_ESTRUCTURA)
	var placa := Mat.col(PLACA, Mat.FAMILIA_ESTRUCTURA)
	var blanco := Mat.col(BORDE_BLANCO, Mat.FAMILIA_ESTRUCTURA)
	# Placa de contraste trasera con borde blanco fino (LOD0/1).
	if lod <= 1:
		g.caja_orientada(centro - n * (fondo * 0.36), Vector3(ancho + 0.18, alto + 0.18, 0.028), b, blanco)
		g.caja_orientada(centro - n * (fondo * 0.32), Vector3(ancho + 0.12, alto + 0.12, 0.032), b, placa)
	# Carcasa principal.
	g.caja_orientada(centro, Vector3(ancho, alto, fondo), b, carc)
	var luces := []
	for i in colores.size():
		var dy := alto * 0.5 - 0.06 - (float(i) + 0.5) * ancho * 1.16
		var pos_l := centro + up * dy + n * (fondo * 0.5 + 0.008)
		_lente_circular(g, ge, pos_l, n, ancho * 0.34, colores[i], encendida, lod)
		luces.append({"pos": pos_l, "dir": n, "color": colores[i]})
	return luces


## semaforo_vehicular_vertical_cl_01 — columna 4.8 m, brazo corto rigido y cabeza vertical UOCT.
static func semaforo_vehicular_vertical_cl_01(semilla := 1, lod := 0, encendida := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var col_p := Mat.col(POSTE, Mat.FAMILIA_METAL)
	var col_ab := Mat.col(ACERO, Mat.FAMILIA_METAL)
	_poste(g, 4.95, 0.105, 0.072, lod)

	# Brazo lateral corto hacia -X con abrazaderas rigidas y cabeza mirando -Z.
	var x_cab := -0.62
	var y_cab := 4.30
	g.caja(Vector3(x_cab * 0.5, 4.78, 0.0), Vector3(absf(x_cab) + 0.14, 0.09, 0.09), col_p)
	g.prisma_entre(Vector3(-0.04, 4.25, 0.0), Vector3(-0.46, 4.76, 0.0), 0.055, 0.055, col_p)
	g.caja(Vector3(0.0, 4.78, 0.0), Vector3(0.22, 0.16, 0.22), col_ab)
	# Soporte vertical bajando del brazo al techo de la cabeza.
	g.caja(Vector3(x_cab, 4.62, 0.0), Vector3(0.09, 0.38, 0.09), col_ab)
	# Abrazadera inferior de seguridad unida al poste.
	g.caja(Vector3(x_cab * 0.5, 3.92, 0.0), Vector3(absf(x_cab) + 0.08, 0.055, 0.055), col_ab)
	g.caja(Vector3(0.0, 3.92, 0.0), Vector3(0.21, 0.10, 0.21), col_ab)

	var cabeza := Vector3(x_cab, y_cab, 0.0)
	var luces := _cabeza_vertical(g, ge, cabeza, Vector3.FORWARD, 0.36, [ROJO, AMARILLO, VERDE], encendida, lod)
	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": _material_opticas(),
		"meta": {"altura": 5.05, "lod": lod, "luces": luces, "anclajes": {"base": Vector3.ZERO, "cabeza": cabeza}},
	}


## semaforo_vehicular_horizontal_cl_01 — brazo mensula horizontal continuo + 2 abrazaderas
## verticales rigidas (0 mm brecha) + cabeza horizontal R-A-V (+X rojo, 0 amarillo, -X verde).
static func semaforo_vehicular_horizontal_cl_01(semilla := 1, lod := 0, encendida := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var col_p := Mat.col(POSTE, Mat.FAMILIA_METAL)
	var col_ab := Mat.col(ACERO, Mat.FAMILIA_METAL)
	var carc := Mat.col(CARCASA, Mat.FAMILIA_ESTRUCTURA)
	var placa := Mat.col(PLACA, Mat.FAMILIA_ESTRUCTURA)
	var blanco := Mat.col(BORDE_BLANCO, Mat.FAMILIA_ESTRUCTURA)

	_poste(g, 5.55, 0.125, 0.082, lod)
	# Mensula horizontal en voladizo hacia -X (sobre calzada).
	var y_brazo := 5.18
	var largo_b := 3.10
	g.caja(Vector3(0.0, y_brazo, 0.0), Vector3(0.26, 0.24, 0.26), col_ab)
	g.caja(Vector3(-largo_b * 0.5, y_brazo, 0.0), Vector3(largo_b + 0.08, 0.13, 0.13), col_p)
	# Tirante diagonal superior/inferior conectado al fuste del poste.
	g.prisma_entre(Vector3(-0.04, y_brazo - 0.85, 0.0), Vector3(-1.35, y_brazo - 0.02, 0.0), 0.065, 0.065, col_p)

	# Cabeza horizontal centrada en x = -2.15, colgada con 2 abrazaderas rigidas.
	var x_cab := -2.15
	var y_cab := 4.72
	var largo_c := 1.24
	var alto_c := 0.38
	var fondo_c := 0.28
	var centro := Vector3(x_cab, y_cab, 0.0)
	for sx in [-0.36, 0.36]:
		var xc: float = x_cab + sx
		# Collar alrededor del brazo + vastago vertical bajando dentro de la carcasa.
		g.caja(Vector3(xc, y_brazo, 0.0), Vector3(0.09, 0.19, 0.19), col_ab)
		g.caja(Vector3(xc, (y_brazo + y_cab + alto_c * 0.5) * 0.5 - 0.02, 0.0),
			Vector3(0.065, (y_brazo - (y_cab + alto_c * 0.5)) + 0.08, 0.065), col_ab)

	# Placa de contraste + borde blanco + carcasa horizontal.
	if lod <= 1:
		g.caja(centro + Vector3(0.0, 0.0, 0.12), Vector3(largo_c + 0.18, alto_c + 0.18, 0.03), blanco)
		g.caja(centro + Vector3(0.0, 0.0, 0.10), Vector3(largo_c + 0.12, alto_c + 0.12, 0.035), placa)
	g.caja_lod(centro, Vector3(largo_c, alto_c, fondo_c), 0.02, carc, lod)

	# Orden R-A-V visto desde -Z hacia +Z: izq=+X (Rojo), centro=0 (Amarillo), der=-X (Verde).
	var cols := [ROJO, AMARILLO, VERDE]
	var xs_opt := [0.38, 0.0, -0.38]
	var luces := []
	for i in 3:
		var pos_l := centro + Vector3(xs_opt[i], 0.0, -fondo_c * 0.5 - 0.008)
		_lente_circular(g, ge, pos_l, Vector3.FORWARD, 0.125, cols[i], encendida, lod)
		luces.append({"pos": pos_l, "dir": Vector3.FORWARD, "color": cols[i]})

	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": _material_opticas(),
		"meta": {"altura": 5.60, "lod": lod, "luces": luces, "anclajes": {"base": Vector3.ZERO, "cabeza": centro}},
	}


## semaforo_peatonal_cl_01 — columna baja 2.95 m, cabeza bicamara con pictogramas
## procedurales (alto detenido rojo / paso caminando verde) y botonera en -Z.
static func semaforo_peatonal_cl_01(semilla := 1, lod := 0, encendida := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var col_p := Mat.col(POSTE, Mat.FAMILIA_METAL)
	var col_ab := Mat.col(ACERO, Mat.FAMILIA_METAL)
	var carc := Mat.col(CARCASA, Mat.FAMILIA_ESTRUCTURA)
	var am_bot := Mat.col(AMARILLO, Mat.FAMILIA_ESTRUCTURA)

	_poste(g, 2.95, 0.075, 0.062, lod)
	# Abrazadera superior/inferior conectando cabeza peatonal al frente (-Z) del poste.
	var centro := Vector3(0.0, 2.66, -0.18)
	for dy: float in [-0.22, 0.22]:
		g.caja(Vector3(0.0, centro.y + dy, -0.06), Vector3(0.15, 0.06, 0.18), col_ab)
	g.caja_lod(centro, Vector3(0.34, 0.72, 0.24), 0.02, carc, lod)

	# Viseras sobre cada compartimento peatonal.
	for sy: float in [0.17, -0.17]:
		var vy: float = centro.y + sy
		g.caja(Vector3(0.0, vy + 0.13, centro.z - 0.19), Vector3(0.28, 0.024, 0.16), carc)
		if lod == 0:
			for sx: float in [-0.13, 0.13]:
				g.caja(Vector3(sx, vy + 0.04, centro.z - 0.17), Vector3(0.02, 0.18, 0.12), carc)

	# Pictogramas procedurales reconocibles (sin texto, norma CONASET).
	var target: G = ge if encendida else g
	var c_rojo := Color(ROJO.r, ROJO.g, ROJO.b, 1.0) if encendida else Mat.col(ROJO.darkened(0.55), Mat.FAMILIA_ESTRUCTURA)
	var c_verde := Color(VERDE.r, VERDE.g, VERDE.b, 1.0) if encendida else Mat.col(VERDE.darkened(0.55), Mat.FAMILIA_ESTRUCTURA)
	var z_pic := centro.z - 0.128
	# Fondo negro empotrado.
	g.caja(Vector3(0.0, centro.y + 0.17, centro.z - 0.121), Vector3(0.24, 0.24, 0.012), Mat.col(Color("111214"), Mat.FAMILIA_ESTRUCTURA))
	g.caja(Vector3(0.0, centro.y - 0.17, centro.z - 0.121), Vector3(0.24, 0.24, 0.012), Mat.col(Color("111214"), Mat.FAMILIA_ESTRUCTURA))
	# Figura roja detenida (arriba).
	var yr := centro.y + 0.17
	target.caja(Vector3(0.0, yr + 0.078, z_pic), Vector3(0.044, 0.044, 0.012), c_rojo) # cabeza
	target.caja(Vector3(0.0, yr + 0.012, z_pic), Vector3(0.064, 0.078, 0.012), c_rojo) # torso
	for sx: float in [-0.048, 0.048]:
		target.caja(Vector3(sx, yr + 0.014, z_pic), Vector3(0.022, 0.072, 0.012), c_rojo) # brazos
	for sx: float in [-0.018, 0.018]:
		target.caja(Vector3(sx, yr - 0.062, z_pic), Vector3(0.024, 0.072, 0.012), c_rojo) # piernas

	# Figura verde caminando (abajo).
	var yv := centro.y - 0.17
	target.caja(Vector3(0.008, yv + 0.078, z_pic), Vector3(0.044, 0.044, 0.012), c_verde) # cabeza
	target.prisma_entre(Vector3(-0.008, yv - 0.018, z_pic), Vector3(0.014, yv + 0.052, z_pic), 0.056, 0.012, c_verde) # torso inclinado
	target.prisma_entre(Vector3(0.010, yv + 0.036, z_pic), Vector3(0.058, yv + 0.004, z_pic), 0.020, 0.012, c_verde) # brazo del
	target.prisma_entre(Vector3(-0.002, yv + 0.036, z_pic), Vector3(-0.054, yv + 0.012, z_pic), 0.020, 0.012, c_verde) # brazo tras
	target.prisma_entre(Vector3(-0.004, yv - 0.018, z_pic), Vector3(0.050, yv - 0.088, z_pic), 0.024, 0.012, c_verde) # pierna del
	target.prisma_entre(Vector3(-0.010, yv - 0.018, z_pic), Vector3(-0.052, yv - 0.088, z_pic), 0.024, 0.012, c_verde) # pierna tras

	# Botonera peatonal amarilla en el frente (-Z) a y = 1.15 m.
	g.caja(Vector3(0.0, 1.15, -0.105), Vector3(0.14, 0.24, 0.095), am_bot)
	g.disco(Vector3(0.0, 1.12, -0.156), Vector3.FORWARD, 0.028, 0.014, 8 if lod == 0 else 6, col_ab)

	var luces := [
		{"pos": Vector3(0.0, yr, z_pic), "dir": Vector3.FORWARD, "color": ROJO, "estado": "alto"},
		{"pos": Vector3(0.0, yv, z_pic), "dir": Vector3.FORWARD, "color": VERDE, "estado": "paso"},
	]
	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": _material_opticas(),
		"meta": {
			"altura": 3.06,
			"lod": lod,
			"luces": luces,
			"anclajes": {"base": Vector3.ZERO, "boton": Vector3(0.0, 1.12, -0.16), "cabeza": centro},
		},
	}


## semaforo_carretel_cl_01 — semaforo historico electromecanico chileno de tambor giratorio,
## montado en horquilla en C metalica rigida (0 brecha) con caja de motor inferior.
static func semaforo_carretel_cl_01(semilla := 1, lod := 0, encendida := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var col_p := Mat.col(POSTE, Mat.FAMILIA_METAL)
	var ferro := Mat.col(Color("454844"), Mat.FAMILIA_METAL)
	var col_ab := Mat.col(ACERO, Mat.FAMILIA_METAL)
	var carc := Mat.col(CARCASA, Mat.FAMILIA_ESTRUCTURA)

	_poste(g, 4.90, 0.11, 0.075, lod)
	# Brazo horizontal hacia -X.
	var x_tam := -1.10
	var y_brazo := 4.70
	g.caja(Vector3(0.0, y_brazo, 0.0), Vector3(0.24, 0.20, 0.24), col_ab)
	g.caja(Vector3(x_tam * 0.5, y_brazo, 0.0), Vector3(absf(x_tam) + 0.14, 0.10, 0.10), col_p)
	g.prisma_entre(Vector3(-0.04, y_brazo - 0.55, 0.0), Vector3(-0.62, y_brazo - 0.02, 0.0), 0.05, 0.05, col_p)

	# Horquilla en C rigida sosteniendo el tambor octogonal (centro en (x_tam, 4.18, 0)).
	var c := Vector3(x_tam, 4.18, 0.0)
	# Vástago superior + travesaño de la horquilla.
	g.caja(Vector3(x_tam, 4.58, 0.0), Vector3(0.085, 0.28, 0.085), col_ab)
	g.caja(Vector3(x_tam, 4.50, 0.0), Vector3(0.70, 0.075, 0.075), ferro)
	# Dos brazos verticales laterales de la horquilla + caja de motor inferior.
	for sx: float in [-0.33, 0.33]:
		g.caja(Vector3(x_tam + sx, 4.18, 0.0), Vector3(0.065, 0.68, 0.075), ferro)
	g.caja(Vector3(x_tam, 3.84, 0.0), Vector3(0.70, 0.075, 0.085), ferro)
	g.caja_lod(Vector3(x_tam, 3.70, 0.0), Vector3(0.26, 0.22, 0.26), 0.015, carc, lod)
	# Eje central atravesando motor, tambor y tapa superior.
	g.cilindro_eje(Vector3(x_tam, 3.78, 0.0), Vector3.UP, 0.036, 0.78, 8 if lod == 0 else 6, col_ab)

	# Tambor octogonal giratorio (4 caras con lentes R / V / R / V).
	var r_tam := 0.25
	var h_tam := 0.50
	var lados := 8 if lod <= 1 else 6
	g.cilindro_eje(Vector3(x_tam, c.y - h_tam * 0.5, 0.0), Vector3.UP, r_tam, h_tam, lados, ferro)
	# Tapa moldeada superior/inferior del tambor.
	g.disco(Vector3(x_tam, c.y + h_tam * 0.5, 0.0), Vector3.UP, r_tam + 0.03, 0.04, lados, carc)
	g.disco(Vector3(x_tam, c.y - h_tam * 0.5, 0.0), Vector3.UP, r_tam + 0.03, 0.04, lados, carc)

	# Bandas y opticas en las 4 caras cardinales.
	var luces := []
	var dirs := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	var cols_car := [ROJO, VERDE, ROJO, VERDE]
	for i in 4:
		var dd: Vector3 = dirs[i]
		var pos_l := c + dd * (r_tam + 0.008)
		_lente_circular(g, ge, pos_l, dd, 0.105, cols_car[i], encendida, lod)
		if i < 2:
			luces.append({"pos": pos_l, "dir": dd, "color": cols_car[i], "estado": "alto" if i == 0 else "paso"})

	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": _material_opticas(),
		"meta": {
			"altura": 4.95,
			"lod": lod,
			"luces": luces,
			"carretel_pivote": c,
			"anclajes": {"base": Vector3.ZERO, "cabeza": c},
		},
	}


## semaforo_combinado_cl_01 — vehicular vertical en mensula (-Z) + peatonal lateral a 90° (+X).
static func semaforo_combinado_cl_01(semilla := 1, lod := 0, encendida := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var col_p := Mat.col(POSTE, Mat.FAMILIA_METAL)
	var col_ab := Mat.col(ACERO, Mat.FAMILIA_METAL)
	var carc := Mat.col(CARCASA, Mat.FAMILIA_ESTRUCTURA)

	_poste(g, 5.25, 0.115, 0.075, lod)
	# Brazo vehicular hacia -X.
	var y_b := 4.95
	var x_v := -1.35
	g.caja(Vector3(0.0, y_b, 0.0), Vector3(0.25, 0.20, 0.25), col_ab)
	g.caja(Vector3(x_v * 0.5, y_b, 0.0), Vector3(absf(x_v) + 0.14, 0.10, 0.10), col_p)
	g.prisma_entre(Vector3(-0.04, y_b - 0.65, 0.0), Vector3(-0.82, y_b - 0.02, 0.0), 0.055, 0.055, col_p)
	g.caja(Vector3(x_v, 4.78, 0.0), Vector3(0.08, 0.34, 0.08), col_ab)

	var cv := Vector3(x_v, 4.30, 0.0)
	var luces := _cabeza_vertical(g, ge, cv, Vector3.FORWARD, 0.34, [ROJO, AMARILLO, VERDE], encendida, lod)

	# Cabeza peatonal lateral en el mismo poste a y = 2.65 m girada 90° (+X).
	var cp := Vector3(0.20, 2.65, 0.0)
	for dy: float in [-0.20, 0.20]:
		g.caja(Vector3(0.08, cp.y + dy, 0.0), Vector3(0.22, 0.06, 0.16), col_ab)
	var lp := _cabeza_vertical(g, ge, cp, Vector3.RIGHT, 0.26, [ROJO, VERDE], encendida, lod)
	for item: Dictionary in lp:
		luces.append(item)

	# Botonera peatonal en -Z del poste.
	g.caja(Vector3(0.0, 1.15, -0.115), Vector3(0.13, 0.22, 0.09), Mat.col(AMARILLO, Mat.FAMILIA_ESTRUCTURA))
	g.disco(Vector3(0.0, 1.12, -0.164), Vector3.FORWARD, 0.026, 0.014, 6, col_ab)

	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": _material_opticas(),
		"meta": {"altura": 5.30, "lod": lod, "luces": luces, "anclajes": {"base": Vector3.ZERO, "cabeza": cv}},
	}
