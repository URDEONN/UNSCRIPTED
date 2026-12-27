extends RefCounted
## Paraderos adicionales chilenos (D3). Firma comun:
## (semilla, lod, encendida, temperatura) -> {malla, vidrio, emisiva, meta}
## Todos con paneles verticales correctos, listones longitudinales en X y soporte continuo.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")


## paradero_rural_cl_01 — refugio rural chileno: pilares de madera, cerramiento de tablas,
## techo a un agua en zinc acanalado y banca longitudinal en X.
static func paradero_rural_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var madera := Mat.madera(true)
	var madera_cl := Mat.madera(false)
	var zinc := Mat.zinc(false)
	var zinc_osc := Mat.zinc(true)
	var horm := Mat.hormigon(false)
	var azul := Mat.col(Color("244a75"), Mat.FAMILIA_ESTRUCTURA)

	var w := 2.60
	var d := 1.45
	var alt_losa := 0.12
	var z_t := 0.48
	var z_f := -0.44
	var h_t := 2.15
	var h_f := 2.42
	var x_p := 1.06

	# Radier de hormigon simple.
	g.caja(Vector3(0.0, alt_losa * 0.5, 0.0), Vector3(w, alt_losa, d), horm)

	# 4 postes de madera impregnada (traseros y frontales).
	for sx in [-1.0, 1.0]:
		var px: float = sx * x_p
		g.caja(Vector3(px, alt_losa + 0.04, z_t), Vector3(0.18, 0.08, 0.18), zinc_osc)
		g.caja(Vector3(px, (alt_losa + h_t) * 0.5, z_t), Vector3(0.12, h_t - alt_losa + 0.04, 0.12), madera)
		g.caja(Vector3(px, alt_losa + 0.04, z_f), Vector3(0.18, 0.08, 0.18), zinc_osc)
		g.caja(Vector3(px, (alt_losa + h_f) * 0.5, z_f), Vector3(0.12, h_f - alt_losa + 0.04, 0.12), madera)
		# Solera lateral de techo uniendo poste trasero y frontal.
		g.prisma_entre(Vector3(px, h_t - 0.04, z_t + 0.14), Vector3(px, h_f - 0.04, z_f - 0.14), 0.10, 0.10, madera)

	# Vigas longitudinales y costaneras de madera.
	g.caja(Vector3(0.0, h_t - 0.04, z_t), Vector3(w - 0.22, 0.10, 0.10), madera)
	g.caja(Vector3(0.0, h_f - 0.04, z_f), Vector3(w - 0.22, 0.10, 0.10), madera)
	if lod <= 1:
		for tz: float in [0.22, 0.78]:
			var zc := lerpf(z_t, z_f, tz)
			var yc := lerpf(h_t, h_f, tz)
			g.caja(Vector3(0.0, yc, zc), Vector3(w + 0.06, 0.06, 0.06), madera)

	# Pared trasera y medias paredes laterales en tablas horizontales de madera.
	var n_tablas := 7 if lod == 0 else (5 if lod == 1 else 3)
	var h_pared := 1.72
	for i in n_tablas:
		var yt := lerpf(0.32, 0.32 + h_pared - 0.16, float(i) / float(maxi(1, n_tablas - 1)))
		var ht := (h_pared / float(n_tablas)) - 0.018
		g.caja(Vector3(0.0, yt, z_t + 0.04), Vector3(x_p * 2.0 + 0.06, ht, 0.045), madera_cl if i % 2 == 0 else madera)
		for sx in [-1.0, 1.0]:
			g.caja(Vector3(sx * (x_p + 0.04), yt, (z_t + z_f) * 0.5), Vector3(0.045, ht, z_t - z_f + 0.06), madera_cl if i % 2 == 0 else madera)

	# Banca interior longitudinal en X apoyada en los postes laterales y consola central.
	var w_ban := x_p * 2.0 - 0.10
	g.caja(Vector3(0.0, 0.32, z_t - 0.20), Vector3(0.08, 0.40, 0.08), madera)
	g.caja(Vector3(0.0, 0.50, z_t - 0.20), Vector3(0.08, 0.06, 0.38), madera)
	for k in (2 if lod <= 1 else 1):
		var zl := lerpf(z_t - 0.30, z_t - 0.12, float(k) / float(maxi(1, (2 if lod <= 1 else 1) - 1)))
		g.caja(Vector3(0.0, 0.54, zl), Vector3(w_ban, 0.045, 0.15), madera_cl)

	# Cubierta a un agua en zinc acanalado (FAMILIA_ZINC) con aleros.
	var z_c0 := z_f - 0.28
	var z_c1 := z_t + 0.24
	var inc := atan2(h_f - h_t, z_t - z_f)
	var b_t := Basis(Vector3.RIGHT, -inc)
	var yc_mid := (h_f + h_t) * 0.5 + 0.08
	var zc_mid := (z_c0 + z_c1) * 0.5
	var d_cub := z_c1 - z_c0
	g.caja_orientada(Vector3(0.0, yc_mid, zc_mid), Vector3(w + 0.32, 0.05, d_cub), b_t, zinc)
	# Caballetes/costillas de zinc en LOD0.
	if lod == 0:
		for i in 9:
			var rx := lerpf(-w * 0.5 - 0.08, w * 0.5 + 0.08, float(i) / 8.0)
			g.caja_orientada(Vector3(rx, yc_mid + 0.032, zc_mid), Vector3(0.04, 0.025, d_cub), b_t, zinc_osc)

	# Letrero rural sobre viga frontal.
	g.caja(Vector3(0.0, h_f - 0.22, z_f - 0.07), Vector3(0.95, 0.26, 0.035), azul)
	g.caja(Vector3(0.0, h_f - 0.12, z_f - 0.09), Vector3(0.92, 0.05, 0.015), Mat.col(Color("e8e4da"), Mat.FAMILIA_ESTRUCTURA))

	var anclajes := {
		"espera_izquierda": Vector3(-0.75, alt_losa, z_f + 0.05),
		"espera_derecha": Vector3(0.75, alt_losa, z_f + 0.05),
		"acceso": Vector3(0.0, 0.0, -d * 0.5 - 0.25),
		"base": Vector3.ZERO,
	}
	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {
			"ancho": w + 0.32,
			"fondo": d_cub,
			"altura": h_f + 0.20,
			"lod": lod,
			"anclajes": anclajes,
			"puntos_espera": [anclajes.espera_izquierda, anclajes.espera_derecha],
			"accesos": [anclajes.acceso],
		},
	}


## paradero_urbano_simple_cl_01 — paradero compacto chileno (2.60 x 1.35 m) con dos columnas,
## marco trasero con vidrio vertical, banca longitudinal X y fascia azul/roja.
static func paradero_urbano_simple_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var gv := G.new()
	var col_ac := Mat.col(Color("3c434a"), Mat.FAMILIA_METAL)
	var col_al := Mat.col(Color("9aa3aa"), Mat.FAMILIA_METAL)
	var col_azul := Mat.col(Color("244a75"), Mat.FAMILIA_ESTRUCTURA)
	var col_rojo := Mat.col(Color("b62c28"), Mat.FAMILIA_ESTRUCTURA)
	var col_bl := Mat.col(Color("e6e4de"), Mat.FAMILIA_ESTRUCTURA)
	var col_mad := Mat.madera(false)
	var col_vid := Color(0.72, 0.82, 0.88, 1.0)

	var w := 2.60
	var d := 1.35
	var alt_losa := 0.12
	var z_t := 0.44
	var h := 2.48
	var x_p := 1.02

	# Losa base.
	g.caja_lod(Vector3(0.0, alt_losa * 0.5, 0.0), Vector3(w, alt_losa, d), 0.018, Mat.hormigon(false), lod)
	if lod <= 1:
		g.caja(Vector3(0.0, alt_losa + 0.006, -d * 0.5 + 0.14), Vector3(w - 0.10, 0.012, 0.20), Mat.col(Color("d1a528"), Mat.FAMILIA_HORMIGON))

	# Dos columnas traseras continuas + placas base.
	for sx in [-1.0, 1.0]:
		var px: float = sx * x_p
		if lod == 0:
			g.caja(Vector3(px, alt_losa + 0.025, z_t), Vector3(0.18, 0.05, 0.18), col_ac)
		g.caja(Vector3(px, (alt_losa + h) * 0.5, z_t), Vector3(0.10, h - alt_losa + 0.06, 0.10), col_ac)
		# Brazo en voladizo hacia adelante (-Z) con diagonal inferior.
		g.caja(Vector3(px, h - 0.03, z_t - 0.52), Vector3(0.08, 0.08, 1.18), col_ac)
		if lod <= 1:
			g.prisma_entre(Vector3(px, h - 0.48, z_t - 0.04), Vector3(px, h - 0.04, z_t - 0.58), 0.045, 0.045, col_ac)

	# Marco trasero y vidrio vertical translucido.
	for yy in [0.34, 2.20]:
		g.caja(Vector3(0.0, yy, z_t), Vector3(x_p * 2.0 + 0.08, 0.05, 0.06), col_al)
	gv.caja(Vector3(0.0, 1.27, z_t), Vector3(x_p * 2.0 - 0.10, 1.81, 0.018), col_vid)

	# Banca longitudinal en X con dos soportes anclados al piso/columnas.
	for sx in [-1.0, 1.0]:
		var bx: float = sx * 0.62
		g.caja(Vector3(bx, (alt_losa + 0.52) * 0.5, z_t - 0.24), Vector3(0.05, 0.52 - alt_losa + 0.02, 0.05), col_ac)
		g.caja(Vector3(bx, 0.50, z_t - 0.18), Vector3(0.05, 0.05, 0.36), col_ac)
		if lod <= 1:
			g.prisma_entre(Vector3(bx, 0.50, z_t - 0.06), Vector3(bx, 0.88, z_t - 0.02), 0.04, 0.04, col_ac)
	var n_l := 3 if lod == 0 else (2 if lod == 1 else 1)
	for k in n_l:
		var zl := (z_t - 0.21) if n_l == 1 else lerpf(z_t - 0.32, z_t - 0.10, float(k) / float(n_l - 1))
		g.caja(Vector3(0.0, 0.54, zl), Vector3(1.86, 0.04, 0.28 if n_l == 1 else 0.095), col_mad)
	if lod <= 1:
		g.caja(Vector3(0.0, 0.84, z_t - 0.06), Vector3(1.86, 0.12, 0.036), col_mad)

	# Cubierta inclinada en voladizo con fascia azul/roja.
	var z_c0 := -0.78
	var z_c1 := 0.62
	var inc := atan2(0.14, z_c1 - z_c0)
	var b_t := Basis(Vector3.RIGHT, -inc)
	var zc := (z_c0 + z_c1) * 0.5
	var dc := z_c1 - z_c0
	g.caja_orientada(Vector3(0.0, h + 0.08, z_c0 + 0.04), Vector3(w - 0.04, 0.09, 0.08), b_t, col_ac)
	g.caja_orientada(Vector3(0.0, h - 0.05, z_c1 - 0.04), Vector3(w - 0.04, 0.09, 0.08), b_t, col_ac)
	for sx in [-1.0, 1.0]:
		g.caja_orientada(Vector3(sx * (w * 0.5 - 0.06), h + 0.02, zc), Vector3(0.08, 0.09, dc), b_t, col_ac)
	gv.caja_orientada(Vector3(0.0, h + 0.04, zc), Vector3(w - 0.20, 0.025, dc - 0.16), b_t, col_vid)
	# Fascia frontal.
	g.caja_orientada(Vector3(0.0, h + 0.11, z_c0 - 0.015), Vector3(w - 0.02, 0.13, 0.035), b_t, col_azul)
	g.caja_orientada(Vector3(0.0, h + 0.06, z_c0 - 0.022), Vector3(w - 0.02, 0.04, 0.028), b_t, col_rojo)

	# Letrero bandera lateral derecho.
	var x_b := 1.18
	g.cilindro_eje(Vector3(x_b, alt_losa, -0.32), Vector3.UP, 0.028, 2.55, 6, col_al)
	g.caja(Vector3(x_b, 2.40, -0.32), Vector3(0.32, 0.48, 0.045), col_bl)
	g.caja(Vector3(x_b, 2.56, -0.32), Vector3(0.33, 0.16, 0.052), col_azul)

	var anclajes := {
		"espera_izquierda": Vector3(-0.65, alt_losa, -0.22),
		"espera_derecha": Vector3(0.65, alt_losa, -0.22),
		"acceso": Vector3(0.0, 0.0, -d * 0.5 - 0.25),
		"base": Vector3.ZERO,
	}
	return {
		"malla": g.malla(),
		"vidrio": gv.malla(),
		"emisiva": null,
		"meta": {
			"ancho": w,
			"fondo": dc,
			"altura": 2.70,
			"lod": lod,
			"anclajes": anclajes,
			"puntos_espera": [anclajes.espera_izquierda, anclajes.espera_derecha],
			"accesos": [anclajes.acceso],
		},
	}


## paradero_bidireccional_cl_01 — refugio doble corredor 4.20 x 2.20 m: 3 columnas centrales,
## vidrio central vertical translucido, dos bancas espalda con espalda (listones X),
## cubierta simetrica con espesor y senal bandera doble.
static func paradero_bidireccional_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var gv := G.new()
	var col_ac := Mat.col(Color("3c434a"), Mat.FAMILIA_METAL)
	var col_al := Mat.col(Color("9aa3aa"), Mat.FAMILIA_METAL)
	var col_rojo := Mat.col(Color("b62c28"), Mat.FAMILIA_ESTRUCTURA)
	var col_bl := Mat.col(Color("e6e4de"), Mat.FAMILIA_ESTRUCTURA)
	var col_mad := Mat.madera(false)
	var col_tac := Mat.col(Color("d1a528"), Mat.FAMILIA_HORMIGON)
	var col_vid := Color(0.72, 0.82, 0.88, 1.0)

	var w := 4.20
	var d := 2.20
	var alt_losa := 0.14
	var h := 2.58
	var xs_col := [-1.72, 0.0, 1.72]

	# Losa doble con franjas podotactiles en ambos bordes (-Z y +Z).
	g.caja_lod(Vector3(0.0, alt_losa * 0.5, 0.0), Vector3(w, alt_losa, d), 0.02, Mat.hormigon(false), lod)
	if lod <= 1:
		for sz in [-1.0, 1.0]:
			g.caja(Vector3(0.0, alt_losa + 0.007, sz * (d * 0.5 - 0.16)), Vector3(w - 0.14, 0.014, 0.22), col_tac)

	# 3 columnas centrales conectadas a base y viga cumbrera.
	for xc: float in xs_col:
		if lod == 0:
			g.caja(Vector3(xc, alt_losa + 0.03, 0.0), Vector3(0.24, 0.06, 0.24), col_ac)
		g.caja(Vector3(xc, (alt_losa + h) * 0.5, 0.0), Vector3(0.12, h - alt_losa + 0.06, 0.12), col_ac)
		# Viga transversal en T hacia ambos corredores (-Z y +Z).
		g.caja(Vector3(xc, h - 0.03, 0.0), Vector3(0.09, 0.09, d - 0.10), col_ac)
		if lod == 0:
			for sz in [-1.0, 1.0]:
				g.prisma_entre(Vector3(xc, h - 0.42, sz * 0.04), Vector3(xc, h - 0.04, sz * 0.58), 0.045, 0.045, col_ac)

	# Viga cumbrera central.
	g.caja(Vector3(0.0, h - 0.02, 0.0), Vector3(w - 0.12, 0.11, 0.12), col_ac)

	# Paños centrales de vidrio VERTICAL translucido (entre las 3 columnas).
	for yy in [0.36, 2.28]:
		g.caja(Vector3(0.0, yy, 0.0), Vector3(xs_col[2] - xs_col[0] + 0.08, 0.055, 0.07), col_al)
	gv.caja(Vector3(-0.86, 1.32, 0.0), Vector3(1.58, 1.86, 0.02), col_vid)
	gv.caja(Vector3(0.86, 1.32, 0.0), Vector3(1.58, 1.86, 0.02), col_vid)

	# Dos bancas espalda con espalda (listones longitudinales en X).
	for sz in [-1.0, 1.0]:
		var z_as: float = sz * 0.34
		for xb: float in [-1.25, 0.0, 1.25]:
			g.caja(Vector3(xb, (alt_losa + 0.52) * 0.5, z_as), Vector3(0.05, 0.52 - alt_losa + 0.02, 0.05), col_ac)
			g.caja(Vector3(xb, 0.50, sz * 0.24), Vector3(0.05, 0.05, 0.48), col_ac)
			g.prisma_entre(Vector3(xb, 0.50, sz * 0.08), Vector3(xb, 0.90, sz * 0.04), 0.04, 0.04, col_ac)
		var n_as := 3 if lod == 0 else (2 if lod == 1 else 1)
		for k in n_as:
			var zl: float = sz * (0.33 if n_as == 1 else lerpf(0.20, 0.46, float(k) / float(n_as - 1)))
			g.caja(Vector3(0.0, 0.54, zl), Vector3(w - 0.92, 0.042, 0.30 if n_as == 1 else 0.095), col_mad)
		if lod <= 1:
			g.caja(Vector3(0.0, 0.84, sz * 0.09), Vector3(w - 0.92, 0.14, 0.036), col_mad)

	# Cubierta doble simetrica con espesor y fascias en ambos bordes.
	var w_t := w + 0.18
	var d_mit := d * 0.5 + 0.08
	var inc := atan2(0.14, d_mit)
	for sz: float in [-1.0, 1.0]:
		var b_t := Basis(Vector3.RIGHT, sz * inc)
		var z_mid: float = sz * d_mit * 0.5
		var y_mid := h + 0.08
		g.caja_orientada(Vector3(0.0, y_mid, z_mid), Vector3(w_t, 0.06, d_mit), b_t, col_ac)
		gv.caja_orientada(Vector3(0.0, y_mid + 0.04, z_mid), Vector3(w_t - 0.24, 0.024, d_mit - 0.18), b_t, col_vid)
		# Fascia roja/blanca mirando hacia cada corredor.
		g.caja(Vector3(0.0, h + 0.04, sz * (d_mit + 0.02)), Vector3(w_t, 0.16, 0.045), col_rojo)
		if lod <= 1:
			g.caja(Vector3(0.0, h - 0.02, sz * (d_mit + 0.028)), Vector3(w_t, 0.04, 0.032), col_bl)

	# Senal bandera doble en extremo +X.
	var x_ban := 1.98
	g.cilindro_eje(Vector3(x_ban, alt_losa, 0.0), Vector3.UP, 0.034, 2.86, 8 if lod == 0 else 6, col_al)
	g.caja(Vector3(x_ban, 2.70, 0.0), Vector3(0.42, 0.60, 0.06), col_bl)
	g.caja(Vector3(x_ban, 2.88, 0.0), Vector3(0.43, 0.22, 0.066), col_rojo)

	var anclajes := {
		"espera_izquierda": Vector3(-1.35, alt_losa, -0.78),
		"espera_derecha": Vector3(1.35, alt_losa, 0.78),
		"acceso_frontal": Vector3(0.0, 0.0, -d * 0.5 - 0.25),
		"acceso_trasero": Vector3(0.0, 0.0, d * 0.5 + 0.25),
		"base": Vector3.ZERO,
	}
	return {
		"malla": g.malla(),
		"vidrio": gv.malla(),
		"emisiva": null,
		"meta": {
			"ancho": w_t,
			"fondo": d_mit * 2.0,
			"altura": 3.00,
			"lod": lod,
			"anclajes": anclajes,
			"puntos_espera": [anclajes.espera_izquierda, anclajes.espera_derecha],
			"accesos": [anclajes.acceso_frontal, anclajes.acceso_trasero],
		},
	}
