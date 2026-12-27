extends RefCounted
## Barreras y proteccion vial chilena (D3, ref. MOP Manual de Carreteras Vol. 4/5/6).
## Usa extruir_perfil_x() y extruir_tira_x() con tapas cerradas y normales exteriores.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")

const GALVANIZADO := Color("a2abb2")
const HORMIGON := Color("aba59c")
const AMARILLO := Color("e0b422")
const BLANCO := Color("e8e6de")
const NARANJA := Color("db6620")


## defensa_metalica_cl_01 — defensa vial doble onda tipo W (310 mm alto x 84 mm prof.)
## con 3 postes perfil C/H anclados, bloques separadores (offset) y reflectantes.
static func defensa_metalica_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col_viga := Mat.col(GALVANIZADO, Mat.FAMILIA_METAL)
	var col_poste := Mat.col(Color("667078"), Mat.FAMILIA_METAL)
	var col_ref := Mat.col(AMARILLO, Mat.FAMILIA_ESTRUCTURA)
	var L := 4.0
	var yc := 0.56

	# Perfil real doble onda W-beam en (z, y): 310 mm alto, 84 mm profundidad.
	var perfil_w: Array
	if lod == 0:
		perfil_w = [
			Vector2(-0.042, yc - 0.155),
			Vector2(-0.010, yc - 0.125),
			Vector2(0.042, yc - 0.080),
			Vector2(-0.010, yc - 0.032),
			Vector2(-0.042, yc),
			Vector2(-0.010, yc + 0.032),
			Vector2(0.042, yc + 0.080),
			Vector2(-0.010, yc + 0.125),
			Vector2(-0.042, yc + 0.155),
		]
	elif lod == 1:
		perfil_w = [
			Vector2(-0.042, yc - 0.155),
			Vector2(0.042, yc - 0.080),
			Vector2(-0.042, yc),
			Vector2(0.042, yc + 0.080),
			Vector2(-0.042, yc + 0.155),
		]
	else:
		perfil_w = [
			Vector2(-0.042, yc - 0.155),
			Vector2(0.042, yc - 0.075),
			Vector2(0.042, yc + 0.075),
			Vector2(-0.042, yc + 0.155),
		]
	# Extruir lamina W-beam desplazada hacia el frente (-Z).
	var w_off := []
	for p: Vector2 in perfil_w:
		w_off.append(Vector2(p.x - 0.09, p.y))
	g.extruir_tira_x(w_off, -L * 0.5, L * 0.5, 0.016, col_viga)

	# 3 postes perfil C/H anclados al suelo en +Z + bloques separadores (offset).
	var xs := [-1.65, 0.0, 1.65] if lod <= 1 else [-1.65, 1.65]
	for xp: float in xs:
		# Poste vertical robusto (perfil I simplificado en LOD0).
		g.caja(Vector3(xp, 0.38, 0.10), Vector3(0.11, 0.76, 0.07), col_poste)
		if lod == 0:
			g.caja(Vector3(xp, 0.38, 0.065), Vector3(0.11, 0.76, 0.022), col_poste)
			g.caja(Vector3(xp, 0.38, 0.135), Vector3(0.11, 0.76, 0.022), col_poste)
		# Bloque separador offset uniendo poste y viga W (0 brecha).
		g.caja(Vector3(xp, yc, -0.005), Vector3(0.11, 0.28, 0.17), col_poste)
		# Reflectante vial discretamente montado en el valle frontal (-Z) de la viga.
		if lod <= 1:
			g.caja(Vector3(xp, yc, -0.145), Vector3(0.09, 0.05, 0.022), col_ref)

	# Placa de empalme central en LOD0.
	if lod == 0:
		g.caja(Vector3(0.0, yc, -0.046), Vector3(0.28, 0.26, 0.02), col_viga.darkened(0.08))

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": L, "fondo": 0.30, "altura": 0.76, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## barrera_hormigon_jerson_cl_01 — barrera New Jersey Tipo F MOP (ID conservado por contrato):
## 3.0 m de largo, 0.81 m de alto, base 0.61 m, pie vertical, doble talud, corona 0.17 m,
## ranura de drenaje y reflectantes discretos en corona.
static func barrera_hormigon_jerson_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col := Mat.col(HORMIGON, Mat.FAMILIA_HORMIGON)
	var col_osc := Mat.col(Color("7a746c"), Mat.FAMILIA_HORMIGON)
	var col_ref := Mat.col(AMARILLO, Mat.FAMILIA_ESTRUCTURA)
	var L := 3.0

	# Perfil real New Jersey Tipo F en (z, y), sentido CCW.
	var perfil_nj: Array = [
		Vector2(-0.305, 0.0),
		Vector2(0.305, 0.0),
		Vector2(0.305, 0.075),
		Vector2(0.185, 0.33),
		Vector2(0.085, 0.81),
		Vector2(-0.085, 0.81),
		Vector2(-0.185, 0.33),
		Vector2(-0.305, 0.075),
	]
	if lod == 2:
		# Simplificar doble talud a trapecio solido en LOD2 manteniendo base/corona.
		perfil_nj = [
			Vector2(-0.305, 0.0),
			Vector2(0.305, 0.0),
			Vector2(0.095, 0.81),
			Vector2(-0.095, 0.81),
		]

	if lod == 0:
		# Dos sub-tramos de 1.24 m + junta/ranura de drenaje central.
		g.extruir_perfil_x(perfil_nj, -L * 0.5, -0.22, col, true, col_osc)
		g.extruir_perfil_x(perfil_nj, 0.22, L * 0.5, col, true, col_osc)
		# Puente central sobre la ranura de drenaje (deja vano inferior visible de 0.14 m).
		var perfil_puente := [
			Vector2(-0.26, 0.14),
			Vector2(0.26, 0.14),
			Vector2(0.185, 0.33),
			Vector2(0.085, 0.81),
			Vector2(-0.085, 0.81),
			Vector2(-0.185, 0.33),
		]
		g.extruir_perfil_x(perfil_puente, -0.23, 0.23, col, true, col_osc)
		# Chaflanes de junta en los extremos.
		for sx: float in [-1.0, 1.0]:
			g.caja(Vector3(sx * (L * 0.5 - 0.03), 0.42, 0.0), Vector3(0.06, 0.72, 0.18), col_osc)
	else:
		g.extruir_perfil_x(perfil_nj, -L * 0.5, L * 0.5, col, true, col_osc)

	# 2 captafaros reflectantes discretos sobre corona.
	if lod <= 1:
		for rx: float in [-0.95, 0.95]:
			g.caja(Vector3(rx, 0.835, 0.0), Vector3(0.12, 0.05, 0.10), col_ref)

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": L, "fondo": 0.61, "altura": 0.86, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## delineador_vial_cl_01 — hito delineador flexible naranja con base negra y 2 bandas blancas.
static func delineador_vial_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col := Mat.col(NARANJA, Mat.FAMILIA_ESTRUCTURA)
	var col_base := Mat.col(Color("282c30"), Mat.FAMILIA_ESTRUCTURA)
	var col_bl := Mat.col(BLANCO, Mat.FAMILIA_ESTRUCTURA)
	var lados := 10 if lod == 0 else (7 if lod == 1 else 5)

	g.lathe(Vector3.ZERO, [
		Vector2(0.0, 0.0), Vector2(0.135, 0.0), Vector2(0.125, 0.035),
		Vector2(0.065, 0.05), Vector2(0.042, 0.065),
	], lados, col_base)
	g.lathe(Vector3(0.0, 0.05, 0.0), [
		Vector2(0.042, 0.0), Vector2(0.040, 0.62), Vector2(0.036, 0.72), Vector2(0.0, 0.73),
	], lados, col)
	for yy: float in [0.44, 0.60]:
		g.lathe(Vector3(0.0, yy, 0.0), [Vector2(0.0425, 0.0), Vector2(0.0425, 0.075)], lados, col_bl)
	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": 0.27, "fondo": 0.27, "altura": 0.78, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## poste_guia_vial_cl_01 — hito vial blanco MOP con base empotrada, franja negra inclinada y captafaro.
static func poste_guia_vial_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col_bl := Mat.col(BLANCO, Mat.FAMILIA_HORMIGON)
	var col_ng := Mat.col(Color("1c1f24"), Mat.FAMILIA_ESTRUCTURA)
	var col_am := Mat.col(AMARILLO, Mat.FAMILIA_ESTRUCTURA)
	var col_rj := Mat.col(Color("d63228"), Mat.FAMILIA_ESTRUCTURA)

	# Base empotrada y fuste trapezoidal/prismático de hito rutero.
	g.caja(Vector3(0.0, 0.05, 0.0), Vector3(0.20, 0.10, 0.16), Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON))
	g.caja_lod(Vector3(0.0, 0.56, 0.0), Vector3(0.14, 0.96, 0.095), 0.015, col_bl, lod)
	# Franja negra diagonal característica MOP en ambas caras (-Z y +Z).
	g.caja_orientada(Vector3(0.0, 0.76, 0.0), Vector3(0.15, 0.22, 0.102), Basis(Vector3.BACK, 0.32), col_ng)
	# Captafaro reflectante frontal (-Z) rojo y posterior (+Z) amarillo.
	g.caja(Vector3(0.0, 0.78, -0.054), Vector3(0.095, 0.12, 0.016), col_rj)
	g.caja(Vector3(0.0, 0.78, 0.054), Vector3(0.095, 0.12, 0.016), col_am)
	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": 0.20, "fondo": 0.16, "altura": 1.04, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## barrera_peatonal_cl_01 — valla peatonal modular chilena con 2 placas base, marco tubular continuo
## y barrotes verticales soldados sin brechas.
static func barrera_peatonal_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col := Mat.col(Color("2b4f78"), Mat.FAMILIA_METAL)
	var col_osc := Mat.col(Color("22272c"), Mat.FAMILIA_ESTRUCTURA)
	var col_am := Mat.col(AMARILLO, Mat.FAMILIA_ESTRUCTURA)
	var L := 2.0
	var h := 1.02

	# 2 postes extremos con placas base.
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (L * 0.5 - 0.04)
		g.caja(Vector3(x, 0.018, 0.0), Vector3(0.18, 0.036, 0.18), col_osc)
		g.caja(Vector3(x, h * 0.5, 0.0), Vector3(0.058, h, 0.058), col)
	# Largueros horizontales superior e inferior.
	g.caja(Vector3(0.0, h - 0.03, 0.0), Vector3(L - 0.04, 0.055, 0.055), col)
	g.caja(Vector3(0.0, 0.18, 0.0), Vector3(L - 0.04, 0.045, 0.045), col)
	# Barrotes verticales soldados entre ambos largueros.
	var n_bar := 9 if lod == 0 else (5 if lod == 1 else 3)
	for i in n_bar:
		var bx := lerpf(-L * 0.5 + 0.20, L * 0.5 - 0.20, float(i) / float(maxi(1, n_bar - 1)))
		g.caja(Vector3(bx, (0.18 + h - 0.03) * 0.5, 0.0), Vector3(0.028, h - 0.19, 0.028), col)
	# Banda reflectante en el pasamanos superior.
	if lod <= 1:
		for rx: float in [-0.55, 0.55]:
			g.caja(Vector3(rx, h - 0.03, -0.030), Vector3(0.24, 0.035, 0.012), col_am)
	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": L, "fondo": 0.18, "altura": h, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## separador_carril_cl_01 — separador trapezoidal cerrado solido (ciclovias/bermas) via extruir_perfil_x().
static func separador_carril_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col := Mat.col(Color("d4d0c6"), Mat.FAMILIA_ESTRUCTURA)
	var col_osc := Mat.col(Color("9e9a92"), Mat.FAMILIA_ESTRUCTURA)
	var col_am := Mat.col(AMARILLO, Mat.FAMILIA_ESTRUCTURA)
	var L := 2.0
	var prof := [
		Vector2(-0.16, 0.0),
		Vector2(0.16, 0.0),
		Vector2(0.12, 0.16),
		Vector2(0.08, 0.28),
		Vector2(-0.08, 0.28),
		Vector2(-0.12, 0.16),
	]
	g.extruir_perfil_x(prof, -L * 0.5, L * 0.5, col, true, col_osc)
	if lod <= 1:
		for rx: float in [-0.62, 0.0, 0.62]:
			g.caja(Vector3(rx, 0.292, 0.0), Vector3(0.16, 0.028, 0.12), col_am)
	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": L, "fondo": 0.32, "altura": 0.31, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}
