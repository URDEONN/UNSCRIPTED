extends RefCounted
## Alumbrado publico adicional chileno (D3). Firma comun:
## (semilla, lod, encendida, temperatura) -> {malla, vidrio, emisiva, material_emisivo, meta}
## Todos los globos, brazos y coronas estan fisicamente conectados sin piezas flotantes.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")


static func _poste(g: G, h: float, s0: float, s1: float, col: Color, col_mo: Color, lod: int) -> void:
	g.caja_lod(Vector3(0, 0.22, 0), Vector3(0.38, 0.44, 0.38), 0.025, Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON), lod)
	g.caja(Vector3(0, 0.46, 0), Vector3(0.30, 0.05, 0.30), Mat.hormigon(false))
	g.caja(Vector3(0, 0.50, 0), Vector3(0.28, 0.04, 0.28), col_mo)
	var anillos := []
	var n_niv := 4 if lod == 0 else (3 if lod == 1 else 2)
	for i in n_niv:
		var t := float(i) / float(n_niv - 1)
		var s := lerpf(s0, s1, t)
		anillos.append(Comp.anillo_chaflan(Vector3(0, 0.48 + t * (h - 0.48), 0), s, s, s * 0.18))
	Comp.loft_anillos(g, anillos, col, true, true)
	if lod == 0:
		for i in 4:
			var ang := PI / 4.0 + TAU * float(i) / 4.0
			g.tornillo(Vector3(cos(ang) * 0.11, 0.52, sin(ang) * 0.11), Vector3.UP, 0.011, 0.032, Mat.metal())


static func _cabeza_cobra(g: G, ge: G, centro: Vector3, dir_yaw: float, escala: float, lod: int,
		encendida: bool, col_carcasa: Color) -> Vector3:
	var osc := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	var b := Basis(Vector3.UP, dir_yaw) * Basis(Vector3.RIGHT, 0.14)
	g.caja_orientada(centro + Vector3(0, 0.02 * escala, 0),
		Vector3(0.30 * escala, 0.11 * escala, 0.54 * escala), b, col_carcasa)
	if lod == 0:
		for k in 4:
			var loc := Vector3(0, 0.08 * escala, (0.13 - k * 0.055) * escala)
			g.caja_orientada(centro + b * loc, Vector3(0.25 * escala, 0.02 * escala, 0.022 * escala), b, osc)
	var pos_led := centro + b * Vector3(0, -0.058 * escala, -0.02 * escala)
	if encendida:
		ge.caja_orientada(pos_led, Vector3(0.22 * escala, 0.016 * escala, 0.42 * escala), b, Color(1, 1, 1, 1))
	else:
		g.caja_orientada(pos_led, Vector3(0.22 * escala, 0.016 * escala, 0.42 * escala), b, Mat.col(Color("7d8690"), Mat.FAMILIA_METAL))
	return pos_led


## luminaria_doble_brazo_cl_01 — poste 9 m con dos brazos simetricos limpios (sin varillas sobrantes).
static func luminaria_doble_brazo_cl_01(semilla := 1, lod := 0, encendida := true, temperatura := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var col := Mat.metal(true)
	var col_mo := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	_poste(g, 8.95, 0.125, 0.085, col, col_mo, lod)
	g.caja(Vector3(0, 8.70, 0), Vector3(0.22, 0.18, 0.22), col_mo)

	var luces := []
	var pasos_b := 5 if lod == 0 else (3 if lod == 1 else 2)
	var lados_t := 8 if lod == 0 else (6 if lod == 1 else 5)
	for sx: float in [-1.0, 1.0]:
		var ruta := G.catmull([
			Vector3(sx * 0.04, 8.70, 0),
			Vector3(sx * 0.36, 9.04, 0),
			Vector3(sx * 0.96, 8.96, 0),
			Vector3(sx * 1.48, 8.68, 0),
		], pasos_b)
		g.tubo(ruta, 0.038, lados_t, col)
		# Carcasa termina exactamente abrazando el extremo del tubo (sin varillas que sobresalgan).
		var cabeza := Vector3(sx * 1.62, 8.66, 0.0)
		var yaw: float = -sx * PI * 0.5
		var pos_luz := _cabeza_cobra(g, ge, cabeza, yaw, 1.0, lod, encendida, col_mo)
		luces.append({"pos": pos_luz + Vector3(0, -0.05, 0), "dir": Vector3(sx * 0.35, -0.93, 0.0).normalized(), "energia": 2.6})
	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": Mat.material_led(encendida, temperatura),
		"meta": {"altura": 9.15, "lod": lod, "puntos_luz": luces, "anclajes": {"base": Vector3.ZERO}},
	}


## luminaria_peatonal_cl_01 — farol peatonal 3.8 m con cuello acampanado continuo unido al globo opalino.
static func luminaria_peatonal_cl_01(semilla := 1, lod := 0, encendida := true, temperatura := 2700) -> Dictionary:
	var g := G.new()
	var gv := G.new()
	var ge := G.new()
	var col := Mat.col(Color("2f3942"), Mat.FAMILIA_METAL)
	var col_osc := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	_poste(g, 3.30, 0.095, 0.062, col, col_osc, lod)

	# Cuello acampanado (lathe continuo desde el fuste hasta abrazar la base del globo).
	var lados := 12 if lod == 0 else (8 if lod == 1 else 6)
	g.lathe(Vector3(0, 3.24, 0), [
		Vector2(0.068, 0.0),
		Vector2(0.088, 0.06),
		Vector2(0.066, 0.14),
		Vector2(0.118, 0.24),
		Vector2(0.132, 0.28),
		Vector2(0.105, 0.29),
	], lados, col_osc)
	g.tapa_circular(Vector3(0, 3.52, 0), Vector3.UP, 0.115, lados, col_osc)

	# Globo opalino translucido embebido dentro del portaglobo (0 brecha).
	var cy := 3.48
	var perfil_g := [
		Vector2(0.105, 0.0),
		Vector2(0.175, 0.07),
		Vector2(0.205, 0.17),
		Vector2(0.180, 0.28),
		Vector2(0.105, 0.35),
		Vector2(0.0, 0.37),
	] if lod <= 1 else [
		Vector2(0.105, 0.0),
		Vector2(0.198, 0.16),
		Vector2(0.115, 0.33),
		Vector2(0.0, 0.36),
	]
	gv.lathe(Vector3(0, cy, 0), perfil_g, lados, Color(0.95, 0.94, 0.88, 1.0))

	# Nucleo LED interno emisivo conectado a la base del portaglobo.
	if encendida:
		ge.lathe(Vector3(0, cy + 0.02, 0), [
			Vector2(0.032, 0.0), Vector2(0.068, 0.08), Vector2(0.082, 0.16),
			Vector2(0.052, 0.24), Vector2(0.0, 0.26),
		], 8 if lod == 0 else 6, Color(1, 1, 1, 1))
	# Tapa / pinaculo superior conectado al globo.
	g.lathe(Vector3(0, cy + 0.33, 0), [
		Vector2(0.082, 0.0), Vector2(0.048, 0.035), Vector2(0.022, 0.07), Vector2(0.0, 0.11),
	], lados, col_osc)

	return {
		"malla": g.malla(),
		"vidrio": gv.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": Mat.material_led(encendida, temperatura),
		"meta": {
			"altura": cy + 0.44,
			"lod": lod,
			"puntos_luz": [{"pos": Vector3(0, cy + 0.16, 0), "dir": Vector3(0, -1, 0), "energia": 1.3}],
			"anclajes": {"base": Vector3.ZERO},
		},
	}


## luminaria_vial_alta_cl_01 — columna vial alta 11.5 m con brazo curvo robusto y cabeza LED.
static func luminaria_vial_alta_cl_01(semilla := 1, lod := 0, encendida := true, temperatura := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var col := Mat.metal(true)
	var osc := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	_poste(g, 11.2, 0.155, 0.095, col, osc, lod)
	# Nervaduras en la base (LOD0).
	if lod == 0:
		for i in 4:
			var ang := TAU * float(i) / 4.0
			var d := Vector3(cos(ang), 0, sin(ang))
			g.prisma_entre(d * 0.19 + Vector3(0, 0.50, 0), d * 0.13 + Vector3(0, 0.96, 0), 0.025, 0.07, osc)
	g.caja(Vector3(0, 10.95, 0), Vector3(0.24, 0.20, 0.24), osc)

	var ruta := G.catmull([
		Vector3(0, 10.95, 0.03),
		Vector3(0, 11.42, -0.35),
		Vector3(0, 11.48, -1.10),
		Vector3(0, 11.15, -1.78),
	], 6 if lod == 0 else (4 if lod == 1 else 2))
	g.tubo(ruta, 0.048, 8 if lod == 0 else (6 if lod == 1 else 5), col)
	var cabeza := Vector3(0, 11.12, -1.96)
	var pos_luz := _cabeza_cobra(g, ge, cabeza, 0.0, 1.30, lod, encendida, osc)
	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": Mat.material_led(encendida, temperatura),
		"meta": {
			"altura": 11.65,
			"lod": lod,
			"puntos_luz": [{"pos": pos_luz + Vector3(0, -0.06, 0), "dir": Vector3(0, -0.78, -0.62).normalized(), "energia": 3.4}],
			"anclajes": {"base": Vector3.ZERO},
		},
	}


## luminaria_parque_cl_01 — farol ornamental colonial chileno: columna verde oscuro,
## collar central con 4 brazos curvos soldados, 4 globos opalinos + 1 central superior.
static func luminaria_parque_cl_01(semilla := 1, lod := 0, encendida := true, temperatura := 2400) -> Dictionary:
	var g := G.new()
	var gv := G.new()
	var ge := G.new()
	var col := Mat.col(Color("263a31"), Mat.FAMILIA_ESTRUCTURA)
	var osc := Mat.col(Color("1c2823"), Mat.FAMILIA_ESTRUCTURA)
	var lados := 10 if lod == 0 else (8 if lod == 1 else 6)

	# Pedestal octogonal ornamental.
	g.lathe(Vector3(0, 0.0, 0), [
		Vector2(0.26, 0.0), Vector2(0.26, 0.14), Vector2(0.20, 0.22),
		Vector2(0.18, 0.62), Vector2(0.13, 0.72), Vector2(0.105, 0.78),
	], lados, osc)
	# Columna estriada/ahusada hasta y = 3.55.
	g.lathe(Vector3(0, 0.76, 0), [
		Vector2(0.105, 0.0), Vector2(0.088, 1.35), Vector2(0.112, 1.44),
		Vector2(0.080, 1.54), Vector2(0.066, 2.75), Vector2(0.125, 2.86), Vector2(0.095, 2.94),
	], lados, col)

	# Collar central a y = 3.56 de donde nacen los 4 brazos curvos.
	var y_hub := 3.56
	g.cilindro_eje(Vector3(0, y_hub - 0.08, 0), Vector3.UP, 0.115, 0.20, lados, osc)

	var luces := []
	var pasos_b := 6 if lod == 0 else (4 if lod == 1 else 2)
	var lados_b := 6 if lod == 0 else 5
	for i in 4:
		var ang := TAU * float(i) / 4.0 + PI / 4.0
		var d := Vector3(cos(ang), 0.0, sin(ang))
		# Brazo en voluta conectado fisicamente al collar y subiendo a portaglobo.
		var ruta := G.catmull([
			d * 0.08 + Vector3(0, y_hub, 0),
			d * 0.26 + Vector3(0, y_hub - 0.14, 0),
			d * 0.44 + Vector3(0, y_hub - 0.02, 0),
			d * 0.46 + Vector3(0, y_hub + 0.16, 0),
		], pasos_b)
		g.tubo(ruta, 0.026, lados_b, col)
		var base_gl := d * 0.46 + Vector3(0, y_hub + 0.14, 0)
		# Portaglobo acampanado conectado al extremo del brazo.
		g.lathe(base_gl, [
			Vector2(0.032, -0.02), Vector2(0.085, 0.04), Vector2(0.070, 0.06),
		], 8 if lod == 0 else 6, osc)
		# Globo opalino en malla vidrio.
		var perfil_g := [
			Vector2(0.075, 0.04), Vector2(0.140, 0.11), Vector2(0.155, 0.19),
			Vector2(0.125, 0.27), Vector2(0.0, 0.31),
		] if lod <= 1 else [
			Vector2(0.075, 0.04), Vector2(0.150, 0.18), Vector2(0.0, 0.30),
		]
		gv.lathe(base_gl, perfil_g, 8 if lod == 0 else 6, Color(0.95, 0.94, 0.88, 1.0))
		if encendida:
			ge.lathe(base_gl + Vector3(0, 0.06, 0), [
				Vector2(0.028, 0.0), Vector2(0.062, 0.08), Vector2(0.0, 0.16),
			], 6, Color(1, 1, 1, 1))
		luces.append({"pos": base_gl + Vector3(0, 0.16, 0), "dir": Vector3(0, -1, 0), "energia": 0.9})

	# Mastil central + globo coronario superior (silueta clasica plaza chilena).
	g.cilindro_eje(Vector3(0, y_hub + 0.08, 0), Vector3.UP, 0.048, 0.42, 8 if lod == 0 else 6, osc)
	var base_top := Vector3(0, y_hub + 0.46, 0)
	g.lathe(base_top, [Vector2(0.055, -0.02), Vector2(0.105, 0.04), Vector2(0.085, 0.06)], 8 if lod == 0 else 6, osc)
	gv.lathe(base_top, [
		Vector2(0.085, 0.04), Vector2(0.165, 0.13), Vector2(0.180, 0.22),
		Vector2(0.140, 0.31), Vector2(0.0, 0.35),
	], 8 if lod == 0 else 6, Color(0.95, 0.94, 0.88, 1.0))
	if encendida:
		ge.lathe(base_top + Vector3(0, 0.06, 0), [
			Vector2(0.032, 0.0), Vector2(0.072, 0.10), Vector2(0.0, 0.20),
		], 6, Color(1, 1, 1, 1))
	g.lathe(base_top + Vector3(0, 0.33, 0), [Vector2(0.055, 0.0), Vector2(0.02, 0.06), Vector2(0.0, 0.09)], 6, osc)
	luces.append({"pos": base_top + Vector3(0, 0.20, 0), "dir": Vector3(0, -1, 0), "energia": 1.1})

	return {
		"malla": g.malla(),
		"vidrio": gv.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": Mat.material_led(encendida, temperatura),
		"meta": {"altura": base_top.y + 0.42, "lod": lod, "puntos_luz": luces, "anclajes": {"base": Vector3.ZERO}},
	}


## luminaria_columna_cl_01 — columna contemporanea 4.1 m con 4 puntales embebidos
## entre el collarin y el sombrero superior, difusor vertical de vidrio y nucleo LED.
static func luminaria_columna_cl_01(semilla := 1, lod := 0, encendida := true, temperatura := 4000) -> Dictionary:
	var g := G.new()
	var gv := G.new()
	var ge := G.new()
	var col := Mat.col(Color("414952"), Mat.FAMILIA_METAL)
	var osc := Mat.col(Color("2b3036"), Mat.FAMILIA_ESTRUCTURA)

	# Pedestal + columna cuadrada ahusada.
	g.caja_lod(Vector3(0, 0.22, 0), Vector3(0.36, 0.44, 0.36), 0.025, Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON), lod)
	var anillos := []
	var nv := 3 if lod <= 1 else 2
	for i in nv:
		var t := float(i) / float(nv - 1)
		var s := lerpf(0.13, 0.095, t)
		anillos.append(Comp.anillo_chaflan(Vector3(0, 0.42 + t * 2.98, 0), s, s, 0.015))
	Comp.loft_anillos(g, anillos, col, true, true)

	# Placa collarin inferior de la jaula optica (y = 3.40).
	var y_inf := 3.40
	var y_sup := 4.02
	g.caja_lod(Vector3(0, y_inf, 0), Vector3(0.34, 0.07, 0.34), 0.012, osc, lod)
	# Sombrero superior (y = 4.02).
	g.caja_lod(Vector3(0, y_sup + 0.05, 0), Vector3(0.40, 0.10, 0.40), 0.015, osc, lod)
	# 4 puntales de esquina embebidos FISICAMENTE en collarin y sombrero (0 brecha).
	var h_punt := y_sup - y_inf + 0.06
	var y_punt := (y_inf + y_sup) * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			g.caja(Vector3(sx * 0.14, y_punt, sz * 0.14), Vector3(0.036, h_punt, 0.036), col)

	# Difusor vertical de vidrio y nucleo emisivo central.
	gv.caja(Vector3(0, y_punt, 0), Vector3(0.22, y_sup - y_inf - 0.04, 0.22), Color(0.90, 0.94, 0.98, 1.0))
	if encendida:
		ge.caja(Vector3(0, y_punt, 0), Vector3(0.12, y_sup - y_inf - 0.10, 0.12), Color(1, 1, 1, 1))

	return {
		"malla": g.malla(),
		"vidrio": gv.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": Mat.material_led(encendida, temperatura),
		"meta": {
			"altura": y_sup + 0.10,
			"lod": lod,
			"puntos_luz": [{"pos": Vector3(0, y_punt, 0), "dir": Vector3(0, -1, 0), "energia": 1.8}],
			"anclajes": {"base": Vector3.ZERO},
		},
	}
