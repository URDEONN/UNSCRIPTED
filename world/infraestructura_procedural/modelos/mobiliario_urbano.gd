extends RefCounted
## Mobiliario urbano chileno (D3). Firma comun:
## (semilla, lod, encendida, temperatura) -> {malla, agua?, emisiva, meta}
## Nota: se conserva el nombre de metodo `escaño_plazoleta_cl_01` por compatibilidad con catalogo.gd.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")


## banca_urbana_cl_01 — banca de plaza municipal chilena: 2 costados de fierro fundido
## con patas, apoyabrazos continuos, barra tirante inferior, 4 listones de asiento en X
## y 3 listones inclinados de respaldo en X (FAMILIA_MADERA).
static func banca_urbana_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col_mad := Mat.madera(false)
	var col_mad_osc := Mat.madera(true)
	var col_fierro := Mat.col(Color("282e34"), Mat.FAMILIA_ESTRUCTURA)
	var w := 1.72
	var x_sop := 0.72

	# Dos costados de fierro fundido conectados en X por barra tirante.
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * x_sop
		# Pata delantera y trasera con pie plano apoyado en Y=0.
		g.caja(Vector3(x, 0.015, -0.22), Vector3(0.08, 0.03, 0.11), col_fierro)
		g.caja(Vector3(x, 0.015, 0.22), Vector3(0.08, 0.03, 0.11), col_fierro)
		g.prisma_entre(Vector3(x, 0.02, -0.22), Vector3(x, 0.43, -0.18), 0.055, 0.05, col_fierro)
		g.prisma_entre(Vector3(x, 0.02, 0.22), Vector3(x, 0.43, 0.16), 0.055, 0.05, col_fierro)
		# Larguero horizontal del asiento.
		g.caja(Vector3(x, 0.43, -0.01), Vector3(0.055, 0.055, 0.44), col_fierro)
		# Montante inclinado del respaldo (conecta atras en +Z, mirando frente -Z).
		g.prisma_entre(Vector3(x, 0.43, 0.16), Vector3(x, 0.84, 0.28), 0.05, 0.05, col_fierro)
		# Apoyabrazos continuo conectado al frente y al respaldo.
		g.prisma_entre(Vector3(x, 0.43, -0.18), Vector3(x, 0.62, -0.17), 0.045, 0.045, col_fierro)
		g.prisma_entre(Vector3(x, 0.62, -0.18), Vector3(x, 0.63, 0.22), 0.055, 0.038, col_fierro)
		if lod == 0:
			# Riostra curva/diagonal ornamental entre patas.
			g.prisma_entre(Vector3(x, 0.18, -0.20), Vector3(x, 0.34, 0.18), 0.032, 0.032, col_fierro)

	# Barra tirante inferior de acero uniendo ambos costados.
	g.caja(Vector3(0.0, 0.22, 0.0), Vector3(x_sop * 2.0 + 0.04, 0.038, 0.038), col_fierro)

	# 4 listones LONGITUDINALES en X para el asiento (LOD2: 2).
	var n_as := 4 if lod == 0 else (3 if lod == 1 else 2)
	for k in n_as:
		var t := float(k) / float(maxi(1, n_as - 1))
		var zl := lerpf(-0.19, 0.13, t)
		var yl := 0.468 + (0.012 if k == 0 else 0.0) # leve borde frontal ergonomico
		var cm := col_mad if k % 2 == 0 else col_mad_osc
		g.caja_lod(Vector3(0.0, yl, zl), Vector3(w, 0.036, 0.088 if n_as >= 3 else 0.15), 0.007, cm, lod)

	# 3 listones LONGITUDINALES en X para el respaldo inclinado (LOD2: 2).
	var n_res := 3 if lod <= 1 else 2
	var b_res := Basis(Vector3.RIGHT, -0.28)
	for k in n_res:
		var t := float(k) / float(maxi(1, n_res - 1))
		var yr := lerpf(0.58, 0.80, t)
		var zr := lerpf(0.18, 0.245, t)
		var cm := col_mad if k % 2 == 0 else col_mad_osc
		g.caja_orientada(Vector3(0.0, yr, zr), Vector3(w, 0.082 if n_res >= 3 else 0.12, 0.034), b_res, cm)

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": w, "fondo": 0.62, "altura": 0.86, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## basurero_urbano_cl_01 — poste metalico anclado + tambor conectado con 2 abrazaderas + tapa.
static func basurero_urbano_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col_verde := Mat.col(Color("2f4f42"), Mat.FAMILIA_METAL)
	var col_osc := Mat.col(Color("22292d"), Mat.FAMILIA_ESTRUCTURA)
	var col_ac := Mat.metal()
	var lados := 12 if lod == 0 else (8 if lod == 1 else 6)

	# Poste lateral de montaje anclado a Y=0.
	g.caja(Vector3(0.0, 0.02, 0.28), Vector3(0.18, 0.04, 0.18), col_osc)
	g.cilindro_eje(Vector3(0.0, 0.02, 0.28), Vector3.UP, 0.036, 1.02, 8 if lod == 0 else 6, col_osc)
	# Dos abrazaderas uniendo poste y tambor (0 brecha).
	for ya: float in [0.34, 0.72]:
		g.caja(Vector3(0.0, ya, 0.18), Vector3(0.09, 0.055, 0.24), col_osc)

	# Tambor con fondo, cuerpo y aro de boca.
	g.lathe(Vector3(0.0, 0.20, 0.0), [
		Vector2(0.0, 0.0), Vector2(0.20, 0.0), Vector2(0.23, 0.10),
		Vector2(0.24, 0.56), Vector2(0.22, 0.62), Vector2(0.0, 0.62),
	], lados, col_verde)
	# Aro superior metalico y boca oscura.
	g.lathe(Vector3(0.0, 0.80, 0.0), [
		Vector2(0.23, 0.0), Vector2(0.25, 0.03), Vector2(0.18, 0.05),
	], lados, col_osc)
	# Tapa superior curva conectada al poste.
	g.caja(Vector3(0.0, 0.94, 0.14), Vector3(0.08, 0.18, 0.28), col_osc)
	g.disco(Vector3(0.0, 0.98, 0.0), Vector3.UP, 0.24, 0.035, lados, col_osc)
	if lod == 0:
		g.caja(Vector3(0.0, 0.52, -0.242), Vector3(0.18, 0.06, 0.016), col_ac)

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": 0.54, "fondo": 0.66, "altura": 1.04, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## basurero_reciclaje_cl_01 — estacion de 3 tachos (azul papel, amarillo plastico, verde vidrio)
## con bastidor continuo, bocas diferenciadas y tejadillo protector conectado.
static func basurero_reciclaje_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col_est := Mat.col(Color("343c44"), Mat.FAMILIA_METAL)
	var col_osc := Mat.col(Color("22272c"), Mat.FAMILIA_ESTRUCTURA)
	var colores := [Color("275b96"), Color("d4a422"), Color("2f7a48")]
	var w := 1.62
	var d := 0.62

	# Zocalo base continuo y 2 costados + tejadillo.
	g.caja(Vector3(0.0, 0.04, 0.0), Vector3(w, 0.08, d), col_osc)
	for sx: float in [-1.0, 1.0]:
		g.caja(Vector3(sx * (w * 0.5 - 0.035), 0.62, 0.0), Vector3(0.07, 1.16, d - 0.06), col_est)
	# Tejadillo inclinado conectado a los dos costados.
	var b_t := Basis(Vector3.RIGHT, 0.14)
	g.caja_orientada(Vector3(0.0, 1.20, 0.0), Vector3(w + 0.08, 0.06, d + 0.12), b_t, col_osc)

	# 3 contenedores de reciclaje diferenciados.
	for i in 3:
		var x := lerpf(-0.50, 0.50, float(i) / 2.0)
		var cc := Mat.col(colores[i], Mat.FAMILIA_ESTRUCTURA)
		g.caja_lod(Vector3(x, 0.50, 0.0), Vector3(0.44, 0.84, d - 0.10), 0.015, col_est, lod)
		# Frente de color identificativo y boca superior.
		g.caja(Vector3(x, 0.78, -(d - 0.10) * 0.5 - 0.012), Vector3(0.40, 0.24, 0.024), cc)
		if lod <= 1:
			g.caja(Vector3(x, 0.44, -(d - 0.10) * 0.5 - 0.010), Vector3(0.32, 0.08, 0.020), cc)
		if lod == 0:
			# Boca oscura diferenciada (ranura papel, circulo plastico/vidrio).
			if i == 0:
				g.caja(Vector3(x, 0.80, -(d - 0.10) * 0.5 - 0.026), Vector3(0.28, 0.06, 0.016), col_osc)
			else:
				g.disco(Vector3(x, 0.78, -(d - 0.10) * 0.5 - 0.026), Vector3.FORWARD, 0.075, 0.016, 8, col_osc)
		# Conexion trasera vertical con el techo.
		g.caja(Vector3(x, 1.04, 0.22), Vector3(0.08, 0.34, 0.08), col_est)

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": w + 0.08, "fondo": d + 0.12, "altura": 1.28, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## bolardo_acero_cl_01 — bolardo de acero con base empotrada, cuerpo biselado y doble banda reflectante.
static func bolardo_acero_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col := Mat.col(Color("454c54"), Mat.FAMILIA_METAL)
	var col_osc := Mat.col(Color("282e34"), Mat.FAMILIA_ESTRUCTURA)
	var col_am := Mat.col(Color("e0b422"), Mat.FAMILIA_ESTRUCTURA)
	var col_bl := Mat.col(Color("e8e6de"), Mat.FAMILIA_ESTRUCTURA)
	var lados := 12 if lod == 0 else (8 if lod == 1 else 6)

	g.lathe(Vector3.ZERO, [
		Vector2(0.0, 0.0), Vector2(0.145, 0.0), Vector2(0.145, 0.035),
		Vector2(0.095, 0.06), Vector2(0.090, 0.72), Vector2(0.078, 0.88),
		Vector2(0.048, 0.92), Vector2(0.0, 0.93),
	], lados, col)
	# Doble banda reflectante (amarilla y blanca).
	g.lathe(Vector3(0.0, 0.62, 0.0), [Vector2(0.094, 0.0), Vector2(0.094, 0.075)], lados, col_am)
	if lod <= 1:
		g.lathe(Vector3(0.0, 0.48, 0.0), [Vector2(0.096, 0.0), Vector2(0.096, 0.055)], lados, col_bl)
	g.disco(Vector3(0.0, 0.04, 0.0), Vector3.UP, 0.12, 0.02, lados, col_osc)
	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": 0.29, "fondo": 0.29, "altura": 0.93, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## jardinera_urbana_cl_01 — cajon de hormigon HUECO con borde moldurado, cama de tierra hundida
## visible y arbustos con tallos/hojas conectados a la tierra.
static func jardinera_urbana_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 17 + 9
	var col_h := Mat.hormigon(false)
	var col_h_cl := Mat.hormigon(true)
	var col_tierra := Mat.col(Color("3b2f22"), Mat.FAMILIA_ESTRUCTURA)
	var col_tallo := Mat.madera(true)
	var w := 1.36
	var d := 0.66
	var h := 0.56
	var esp := 0.09

	# Base solida + 4 paredes gruesas formando cajon HUECO real.
	g.caja(Vector3(0.0, 0.06, 0.0), Vector3(w, 0.12, d), col_h)
	for sz: float in [-1.0, 1.0]:
		g.caja(Vector3(0.0, h * 0.5, sz * (d * 0.5 - esp * 0.5)), Vector3(w, h, esp), col_h)
		# Labio superior biselado.
		g.caja_lod(Vector3(0.0, h + 0.025, sz * (d * 0.5 - esp * 0.5)), Vector3(w + 0.06, 0.05, esp + 0.04), 0.01, col_h_cl, lod)
	for sx: float in [-1.0, 1.0]:
		g.caja(Vector3(sx * (w * 0.5 - esp * 0.5), h * 0.5, 0.0), Vector3(esp, h, d - esp * 2.0 + 0.02), col_h)
		g.caja_lod(Vector3(sx * (w * 0.5 - esp * 0.5), h + 0.025, 0.0), Vector3(esp + 0.04, 0.05, d - esp * 2.0 + 0.02), 0.01, col_h_cl, lod)

	# Cama de tierra hundida 8 cm bajo el borde.
	var y_tierra := h - 0.08
	g.caja(Vector3(0.0, (0.10 + y_tierra) * 0.5, 0.0), Vector3(w - esp * 2.0 + 0.02, y_tierra - 0.10, d - esp * 2.0 + 0.02), col_tierra)

	# Arbustos procedurales con tronquitos anclados a la tierra.
	var n_arb := 4 if lod == 0 else (3 if lod == 1 else 2)
	var lados := 8 if lod == 0 else 6
	for i in n_arb:
		var px := lerpf(-0.42, 0.42, float(i) / float(maxi(1, n_arb - 1))) + rng.randf_range(-0.04, 0.04)
		var pz := rng.randf_range(-0.08, 0.08)
		var alt := rng.randf_range(0.30, 0.46)
		var r_copa := rng.randf_range(0.15, 0.22)
		var verde := Color("3b5c34").lerp(Color("5d7a3c"), rng.randf())
		g.cilindro_eje(Vector3(px, y_tierra - 0.04, pz), Vector3.UP, 0.032, 0.18, 5, col_tallo)
		g.lathe(Vector3(px, y_tierra + 0.08, pz), [
			Vector2(0.0, 0.0),
			Vector2(r_copa * 0.85, 0.05),
			Vector2(r_copa, alt * 0.48),
			Vector2(r_copa * 0.65, alt * 0.85),
			Vector2(0.0, alt),
		], lados, Mat.col(verde, Mat.FAMILIA_ESTRUCTURA))

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": w + 0.06, "fondo": d + 0.06, "altura": h + 0.50, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## fuente_plaza_cl_01 — fuente municipal chilena: basamento octogonal escalonado,
## pila octogonal hueca con muro/borde, agua realista (agua.gdshader), pedestal central
## moldurado, taza superior hueca con agua y remate surtidor.
static func fuente_plaza_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var ga := G.new() ## superficie de agua dedicada con agua.gdshader
	var col_p := Mat.col(Color("aba598"), Mat.FAMILIA_HORMIGON)
	var col_osc := Mat.col(Color("746f64"), Mat.FAMILIA_HORMIGON)
	var col_fnd := Mat.col(Color("455256"), Mat.FAMILIA_HORMIGON)
	var lados := 12 if lod == 0 else (8 if lod == 1 else 8)

	# Basamento octogonal + pila inferior hueca (perfil lathe continuo).
	g.lathe(Vector3.ZERO, [
		Vector2(0.0, 0.0),
		Vector2(1.16, 0.0),
		Vector2(1.16, 0.08),
		Vector2(1.06, 0.14),
		Vector2(1.06, 0.48),
		Vector2(1.14, 0.53),
		Vector2(1.14, 0.60),
		Vector2(0.96, 0.60),
		Vector2(0.92, 0.53),
		Vector2(0.88, 0.16),
		Vector2(0.0, 0.16),
	], lados, col_p)
	# Disco interior oscuro bajo el agua.
	g.tapa_circular(Vector3(0.0, 0.165, 0.0), Vector3.UP, 0.87, lados, col_fnd)

	# Superficie de agua inferior (malla `agua`).
	ga.tapa_circular(Vector3(0.0, 0.47, 0.0), Vector3.UP, 0.94, lados, Color.WHITE)

	# Pedestal central moldurado.
	g.lathe(Vector3(0.0, 0.15, 0.0), [
		Vector2(0.28, 0.0),
		Vector2(0.26, 0.18),
		Vector2(0.18, 0.30),
		Vector2(0.15, 0.62),
		Vector2(0.22, 0.78),
		Vector2(0.16, 0.86),
	], lados, col_osc)

	# Taza superior hueca con labio moldurado.
	g.lathe(Vector3(0.0, 0.98, 0.0), [
		Vector2(0.14, 0.0),
		Vector2(0.36, 0.06),
		Vector2(0.56, 0.18),
		Vector2(0.60, 0.25),
		Vector2(0.52, 0.26),
		Vector2(0.46, 0.17),
		Vector2(0.14, 0.10),
		Vector2(0.0, 0.10),
	], lados, col_p)
	ga.tapa_circular(Vector3(0.0, 1.20, 0.0), Vector3.UP, 0.51, lados, Color.WHITE)

	# Surtidor / remate central (embebido en la taza).
	g.lathe(Vector3(0.0, 1.07, 0.0), [
		Vector2(0.11, 0.0), Vector2(0.09, 0.18), Vector2(0.13, 0.24),
		Vector2(0.06, 0.34), Vector2(0.035, 0.44), Vector2(0.0, 0.46),
	], 8 if lod <= 1 else 6, col_osc)
	if lod == 0:
		# Chorro central sutil de agua en malla `agua`.
		ga.cilindro_eje(Vector3(0.0, 1.50, 0.0), Vector3.UP, 0.025, 0.26, 6, Color.WHITE)

	return {
		"malla": g.malla(),
		"agua": ga.malla(),
		"emisiva": null,
		"meta": {"ancho": 2.32, "fondo": 2.32, "altura": 1.76, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## totem_informativo_cl_01 — totem municipal chileno con zocalo, marco metalico,
## plano grafico procedural legible en -Z (titulo, mapa, leyenda y flechas) y techo.
static func totem_informativo_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col_h := Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON)
	var col_m := Mat.col(Color("2e353d"), Mat.FAMILIA_METAL)
	var col_azul := Mat.col(Color("1e4f82"), Mat.FAMILIA_ESTRUCTURA)
	var col_bl := Mat.col(Color("eceae2"), Mat.FAMILIA_ESTRUCTURA)
	var col_verde := Mat.col(Color("4e7f48"), Mat.FAMILIA_ESTRUCTURA)
	var col_calle := Mat.col(Color("787e84"), Mat.FAMILIA_ESTRUCTURA)
	var col_rio := Mat.col(Color("3c78a8"), Mat.FAMILIA_ESTRUCTURA)
	var col_rojo := Mat.col(Color("c93028"), Mat.FAMILIA_ESTRUCTURA)
	var col_am := Mat.col(Color("e0b422"), Mat.FAMILIA_ESTRUCTURA)

	# Zocalo de hormigon y cuerpo del totem.
	g.caja_lod(Vector3(0.0, 0.14, 0.0), Vector3(0.96, 0.28, 0.34), 0.02, col_h, lod)
	# Dos montantes laterales y panel central.
	for sx: float in [-0.40, 0.40]:
		g.caja(Vector3(sx, 1.24, 0.0), Vector3(0.09, 1.96, 0.18), col_m)
	g.caja(Vector3(0.0, 1.24, 0.0), Vector3(0.74, 1.90, 0.13), col_m)
	# Remate/techo protector superior conectado a los montantes.
	g.caja_lod(Vector3(0.0, 2.24, -0.02), Vector3(1.04, 0.08, 0.38), 0.015, col_m, lod)

	# Composicion grafica procedural en frente (-Z).
	var zf := -0.070
	# Fondo blanco general del cartel.
	g.caja(Vector3(0.0, 1.32, zf), Vector3(0.68, 1.62, 0.016), col_bl)
	# Cabecera azul municipal + linea amarilla.
	g.caja(Vector3(0.0, 1.98, zf - 0.008), Vector3(0.68, 0.30, 0.014), col_azul)
	g.caja(Vector3(0.0, 1.82, zf - 0.010), Vector3(0.68, 0.038, 0.014), col_am)
	# Titulo simulado (dos bloques claros en cabecera).
	g.caja(Vector3(-0.08, 2.02, zf - 0.016), Vector3(0.40, 0.055, 0.008), col_bl)
	g.caja(Vector3(-0.14, 1.92, zf - 0.016), Vector3(0.28, 0.036, 0.008), col_bl)

	# Mapa esquematico de la ciudad en la seccion media.
	g.caja(Vector3(0.0, 1.40, zf - 0.008), Vector3(0.58, 0.68, 0.010), Mat.col(Color("d9d6ca"), Mat.FAMILIA_ESTRUCTURA))
	if lod <= 1:
		# Plaza central verde + rio diagonal/inferior + calles en grilla.
		g.caja(Vector3(-0.05, 1.42, zf - 0.014), Vector3(0.18, 0.16, 0.008), col_verde)
		g.caja(Vector3(0.0, 1.16, zf - 0.014), Vector3(0.56, 0.08, 0.008), col_rio)
		for cx: float in [-0.18, 0.04, 0.18]:
			g.caja(Vector3(cx, 1.44, zf - 0.015), Vector3(0.026, 0.56, 0.008), col_calle)
		for cy: float in [1.30, 1.54]:
			g.caja(Vector3(0.0, cy, zf - 0.015), Vector3(0.56, 0.026, 0.008), col_calle)
		# Marcador "Usted esta aqui".
		g.disco(Vector3(-0.05, 1.42, zf - 0.022), Vector3.FORWARD, 0.036, 0.012, 8, col_rojo)

	# Leyenda inferior (3 lineas + iconos direccionales).
	if lod == 0:
		for i in 3:
			var ly := 0.92 - float(i) * 0.11
			var ic_col := col_azul if i == 0 else (col_verde if i == 1 else col_am)
			g.caja(Vector3(-0.22, ly, zf - 0.012), Vector3(0.06, 0.06, 0.008), ic_col)
			g.caja(Vector3(0.04, ly, zf - 0.012), Vector3(0.38, 0.036, 0.008), col_m)
	else:
		g.caja(Vector3(0.0, 0.80, zf - 0.012), Vector3(0.52, 0.18, 0.008), col_calle)

	# Cara posterior sobria con placa tecnica.
	g.caja(Vector3(0.0, 1.48, 0.072), Vector3(0.64, 1.24, 0.014), col_azul)
	g.caja(Vector3(0.0, 1.15, 0.080), Vector3(0.42, 0.24, 0.010), col_bl)

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": 1.04, "fondo": 0.38, "altura": 2.28, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}


## escaño_plazoleta_cl_01 — escaño largo contemporaneo de hormigon + listones longitudinales X de madera.
static func escaño_plazoleta_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col_h := Mat.hormigon(true)
	var col_h_osc := Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON)
	var col_mad := Mat.madera(false)
	var col_mad_osc := Mat.madera(true)
	var w := 2.60

	# Tres bases/caballetes de hormigon arquitectonico.
	for xb: float in [-1.06, 0.0, 1.06]:
		g.caja_lod(Vector3(xb, 0.21, 0.0), Vector3(0.24, 0.42, 0.56), 0.025, col_h_osc, lod)
	# Viga longitudinal de hormigon apoyada sobre los 3 caballetes.
	g.caja_lod(Vector3(0.0, 0.41, 0.0), Vector3(w, 0.09, 0.54), 0.018, col_h, lod)

	# 4 listones longitudinales en X de madera sobre el hormigon.
	var n_as := 4 if lod == 0 else (3 if lod == 1 else 2)
	for k in n_as:
		var zl := lerpf(-0.20, 0.20, float(k) / float(maxi(1, n_as - 1)))
		g.caja(Vector3(0.0, 0.475, zl), Vector3(w - 0.08, 0.044, 0.095 if n_as >= 3 else 0.16),
			col_mad if k % 2 == 0 else col_mad_osc)

	# Respaldo bajo metalico + 1 liston de madera en el tercio central/completo.
	if lod <= 1:
		for xb: float in [-1.06, 0.0, 1.06]:
			g.prisma_entre(Vector3(xb, 0.44, 0.20), Vector3(xb, 0.72, 0.27), 0.045, 0.045, Mat.col(Color("2e353d"), Mat.FAMILIA_ESTRUCTURA))
		g.caja_orientada(Vector3(0.0, 0.70, 0.25), Vector3(w - 0.12, 0.11, 0.04), Basis(Vector3.RIGHT, -0.24), col_mad)

	return {
		"malla": g.malla(),
		"emisiva": null,
		"meta": {"ancho": w, "fondo": 0.64, "altura": 0.78, "lod": lod, "anclajes": {"base": Vector3.ZERO}},
	}
