extends RefCounted
## paradero_urbano_cl_01 — paradero urbano chileno contemporaneo (D3, ref. DTPM / RED Movilidad).
## Losa base con banda podotactil, 4 pilares continuos, vidrio trasero y lateral vertical
## translucido enmarcado (sin emision nocturna), banca longitudinal en X con 3 mensulas,
## cubierta de policarbonato con espesor, fascia roja/blanca, canaleta con bajada a losa
## y senal bandera lateral.
## Delante del objeto: -Z (hacia la calle). Origen en el suelo (Y=0).

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")

const ANCHO := 3.60
const FONDO := 1.65
const ALT_LOSA := 0.14
const ALTURA_TECHO := 2.52
const Z_TRAS := 0.58
const Z_FRENTE := -0.62


static func construir(semilla := 1, lod := 0, _encendida := true, _temperatura := 4000) -> Dictionary:
	var g := G.new()
	var gv := G.new() ## vidrio / policarbonato translucido sin emision nocturna
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 5

	var col_losa := Mat.hormigon(false)
	var col_tactil := Mat.col(Color("d1a528"), Mat.FAMILIA_HORMIGON)
	var col_acero := Mat.col(Color("3c434a"), Mat.FAMILIA_METAL)
	var col_alum := Mat.col(Color("9aa3aa"), Mat.FAMILIA_METAL)
	var col_fascia := Mat.col(Color("b62c28"), Mat.FAMILIA_ESTRUCTURA)
	var col_blanco := Mat.col(Color("e6e4de"), Mat.FAMILIA_ESTRUCTURA)
	var col_madera := Mat.madera(false)
	var col_vidrio := Color(0.72, 0.82, 0.88, 1.0)

	var x_izq := -1.56
	var x_der := 1.32
	var z_post_t := Z_TRAS
	var z_post_f := -0.44

	# --- Losa base + franja podotactil frontal (-Z) ---
	g.caja_lod(Vector3(0.0, ALT_LOSA * 0.5, 0.0), Vector3(ANCHO, ALT_LOSA, FONDO), 0.02, col_losa, lod)
	g.caja(Vector3(0.0, ALT_LOSA + 0.008, -FONDO * 0.5 + 0.17), Vector3(ANCHO - 0.12, 0.016, 0.24), col_tactil)
	if lod == 0:
		for i in 12:
			var tx := lerpf(-ANCHO * 0.5 + 0.22, ANCHO * 0.5 - 0.22, float(i) / 11.0)
			g.caja(Vector3(tx, ALT_LOSA + 0.018, -FONDO * 0.5 + 0.17), Vector3(0.10, 0.008, 0.10), col_tactil.lightened(0.08))

	# --- 4 pilares metalicos continuos (del suelo a la cubierta) ---
	var h_col := ALTURA_TECHO - ALT_LOSA
	var y_mid := ALT_LOSA + h_col * 0.5
	var pilares := [
		Vector2(x_izq, z_post_t),
		Vector2(x_der, z_post_t),
		Vector2(x_der, z_post_f),
		Vector2(x_izq, z_post_f),
	]
	for pi in pilares.size():
		var pp: Vector2 = pilares[pi]
		var es_tras := pi <= 1
		var r_p := 0.055 if es_tras else 0.048
		# En lado izquierdo dejamos el acceso frontal despejado: pilar trasero + costado corto.
		if pi == 3:
			continue
		g.caja(Vector3(pp.x, ALT_LOSA + 0.025, pp.y), Vector3(0.18, 0.05, 0.18), col_acero)
		g.caja(Vector3(pp.x, y_mid, pp.y), Vector3(r_p * 2.0, h_col + 0.04, r_p * 2.0), col_acero)
		if lod == 0:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					g.tornillo(Vector3(pp.x + sx * 0.065, ALT_LOSA + 0.05, pp.y + sz * 0.065), Vector3.UP, 0.009, 0.025, col_alum)

	# Montante intermedio trasero (divide el vidrio en 2 paños iguales).
	var x_mid_t := (x_izq + x_der) * 0.5
	g.caja(Vector3(x_mid_t, y_mid, z_post_t), Vector3(0.06, h_col + 0.02, 0.06), col_acero)

	# Largueros horizontales trasero y lateral derecho (marco de vidrio).
	var w_tras := x_der - x_izq
	var y_inf := 0.34
	var y_sup := 2.24
	for yy in [y_inf, y_sup]:
		g.caja(Vector3(x_mid_t, yy, z_post_t), Vector3(w_tras + 0.08, 0.055, 0.065), col_alum)
	# Marco superior e inferior del panel lateral derecho.
	var d_lat := z_post_t - z_post_f
	var z_lat_mid := (z_post_t + z_post_f) * 0.5
	for yy in [y_inf, y_sup]:
		g.caja(Vector3(x_der, yy, z_lat_mid), Vector3(0.065, 0.055, d_lat + 0.08), col_alum)

	# --- Vidrios VERTICALES translucidos (trasero y cortaviento lateral derecho) ---
	var h_vid := y_sup - y_inf
	var y_vid := (y_inf + y_sup) * 0.5
	# Dos paños traseros en plano Z constante.
	gv.caja(Vector3((x_izq + x_mid_t) * 0.5, y_vid, z_post_t), Vector3(w_tras * 0.5 - 0.06, h_vid - 0.04, 0.018), col_vidrio)
	gv.caja(Vector3((x_mid_t + x_der) * 0.5, y_vid, z_post_t), Vector3(w_tras * 0.5 - 0.06, h_vid - 0.04, 0.018), col_vidrio)
	# Paño lateral derecho VERTICAL en plano X constante (sin rotacion erronea).
	gv.caja(Vector3(x_der, y_vid, z_lat_mid), Vector3(0.018, h_vid - 0.04, d_lat - 0.06), col_vidrio)

	# Franja informativa en el vidrio trasero izquierdo.
	if lod <= 1:
		g.caja(Vector3(x_izq + 0.52, 1.38, z_post_t - 0.015), Vector3(0.62, 0.84, 0.03), col_blanco)
		g.caja(Vector3(x_izq + 0.52, 1.72, z_post_t - 0.032), Vector3(0.56, 0.14, 0.012), col_fascia)
		if lod == 0:
			for li in 3:
				g.caja(Vector3(x_izq + 0.52, 1.50 - li * 0.14, z_post_t - 0.032), Vector3(0.46, 0.04, 0.01), Mat.col(Color("3c4856"), Mat.FAMILIA_ESTRUCTURA))

	# --- Banca integrada con listones LONGITUDINALES en X y 3 mensulas conectadas ---
	var w_banca := w_tras - 0.34
	var x_banca := x_mid_t
	var z_as := z_post_t - 0.24
	var y_as := 0.56
	# 3 mensulas L de acero fijadas al suelo y a los montantes traseros.
	var xs_men := [x_banca - w_banca * 0.40, x_banca, x_banca + w_banca * 0.40]
	for xm: float in xs_men:
		# Pata vertical hasta el suelo.
		g.caja(Vector3(xm, (ALT_LOSA + y_as) * 0.5, z_as - 0.02), Vector3(0.055, y_as - ALT_LOSA + 0.02, 0.055), col_acero)
		# Larguero de asiento unido al montante/larguero trasero.
		g.caja(Vector3(xm, y_as - 0.03, (z_as - 0.18 + z_post_t) * 0.5), Vector3(0.055, 0.055, z_post_t - (z_as - 0.18) + 0.02), col_acero)
		# Apoyo inclinado del respaldo conectado al larguero del asiento y viga trasera.
		g.prisma_entre(Vector3(xm, y_as - 0.02, z_post_t - 0.08), Vector3(xm, 0.94, z_post_t - 0.02), 0.045, 0.045, col_acero)
	# 3 listones longitudinales del asiento (eje X largo, separados en Z).
	var n_list_as := 3 if lod <= 1 else 2
	for k in n_list_as:
		var z_l := lerpf(z_as - 0.15, z_as + 0.12, float(k) / float(maxi(1, n_list_as - 1)))
		g.caja_lod(Vector3(x_banca, y_as + 0.015, z_l), Vector3(w_banca, 0.042, 0.10), 0.008, col_madera, lod)
	# 2 listones longitudinales del respaldo (eje X largo, separados en Y).
	var n_list_resp := 2 if lod <= 1 else 1
	for k in n_list_resp:
		var y_r := lerpf(0.76, 0.94, float(k) / float(maxi(1, n_list_resp - 1)))
		var z_r := lerpf(z_post_t - 0.09, z_post_t - 0.05, float(k) / float(maxi(1, n_list_resp - 1)))
		g.caja(Vector3(x_banca, y_r, z_r), Vector3(w_banca, 0.10, 0.036), col_madera)

	# --- Cubierta con espesor real, fascia RED y canaleta + bajada ---
	var w_techo := w_tras + 0.50
	var z_t_tras := z_post_t + 0.24
	var z_t_fren := -0.78
	var d_techo := z_t_tras - z_t_fren
	var z_t_mid := (z_t_tras + z_t_fren) * 0.5
	var y_t_fren := ALTURA_TECHO + 0.08
	var y_t_tras := ALTURA_TECHO - 0.02
	# Vigas longitudinales y costaneras que conectan pilares a la cubierta.
	g.caja(Vector3(x_mid_t, ALTURA_TECHO - 0.02, z_post_t), Vector3(w_tras + 0.18, 0.09, 0.10), col_acero)
	for xv: float in [x_izq, x_mid_t, x_der]:
		g.prisma_entre(Vector3(xv, y_t_tras - 0.04, z_t_tras - 0.08), Vector3(xv, y_t_fren - 0.04, z_t_fren + 0.08), 0.075, 0.085, col_acero)

	# Paño inclinado de cubierta (estructura opaca perimetral + policarbonato central).
	var inc := atan2(y_t_fren - y_t_tras, d_techo)
	var b_techo := Basis(Vector3.RIGHT, -inc)
	var y_t_mid := (y_t_fren + y_t_tras) * 0.5
	# Marco frontal, trasero y laterales de la cubierta.
	g.caja_orientada(Vector3(x_mid_t, y_t_fren + 0.01, z_t_fren + 0.04), Vector3(w_techo, 0.11, 0.09), b_techo, col_acero)
	g.caja_orientada(Vector3(x_mid_t, y_t_tras + 0.01, z_t_tras - 0.04), Vector3(w_techo, 0.10, 0.09), b_techo, col_acero)
	for sx in [-1.0, 1.0]:
		g.caja_orientada(Vector3(x_mid_t + sx * (w_techo * 0.5 - 0.04), y_t_mid + 0.01, z_t_mid), Vector3(0.08, 0.10, d_techo), b_techo, col_acero)
	# Fascia roja estilo RED Movilidad con banda blanca en el borde frontal (-Z).
	g.caja_orientada(Vector3(x_mid_t, y_t_fren + 0.07, z_t_fren - 0.015), Vector3(w_techo + 0.02, 0.16, 0.04), b_techo, col_fascia)
	if lod <= 1:
		g.caja_orientada(Vector3(x_mid_t, y_t_fren + 0.01, z_t_fren - 0.022), Vector3(w_techo + 0.02, 0.045, 0.032), b_techo, col_blanco)
	# Placa de policarbonato translucido superior.
	gv.caja_orientada(Vector3(x_mid_t, y_t_mid + 0.045, z_t_mid), Vector3(w_techo - 0.14, 0.028, d_techo - 0.14), b_techo, col_vidrio)

	# Canaleta trasera y tubo de bajada conectado a la losa.
	if lod <= 1:
		g.caja(Vector3(x_mid_t, y_t_tras - 0.06, z_t_tras + 0.02), Vector3(w_techo - 0.04, 0.075, 0.09), col_acero)
		g.cilindro_eje(Vector3(x_izq - 0.06, ALT_LOSA - 0.01, z_post_t + 0.06), Vector3.UP, 0.028, y_t_tras - ALT_LOSA - 0.02, 6, col_alum)
		g.prisma_entre(Vector3(x_izq - 0.06, y_t_tras - 0.06, z_post_t + 0.06), Vector3(x_izq - 0.06, y_t_tras - 0.06, z_t_tras + 0.02), 0.055, 0.055, col_alum)

	# --- Senal bandera lateral identificativa (x = +1.58) anclada a la losa ---
	var x_ban := 1.60
	var z_ban := -0.32
	g.caja(Vector3(x_ban, ALT_LOSA + 0.02, z_ban), Vector3(0.14, 0.04, 0.14), col_acero)
	g.cilindro_eje(Vector3(x_ban, ALT_LOSA, z_ban), Vector3.UP, 0.032, 2.75, 8 if lod == 0 else (6 if lod == 1 else 5), col_alum)
	# Placa bandera con cabecera roja y cuadro blanco de recorridos.
	g.caja_lod(Vector3(x_ban, 2.58, z_ban), Vector3(0.38, 0.62, 0.05), 0.01, col_blanco, lod)
	g.caja(Vector3(x_ban, 2.79, z_ban), Vector3(0.39, 0.22, 0.058), col_fascia)
	if lod == 0:
		g.caja(Vector3(x_ban, 2.48, z_ban - 0.028), Vector3(0.28, 0.08, 0.01), Mat.col(Color("22538a"), Mat.FAMILIA_ESTRUCTURA))
		g.caja(Vector3(x_ban, 2.36, z_ban - 0.028), Vector3(0.28, 0.06, 0.01), col_acero)

	var anclajes := {
		"espera_izquierda": Vector3(-0.90, ALT_LOSA, -0.25),
		"espera_derecha": Vector3(0.55, ALT_LOSA, -0.25),
		"acceso_frontal": Vector3(-0.15, 0.0, -FONDO * 0.5 - 0.20),
		"acceso_trasero": Vector3(-0.15, 0.0, FONDO * 0.5 + 0.20),
	}

	return {
		"malla": g.malla(),
		"vidrio": gv.malla(),
		"emisiva": null,
		"meta": {
			"ancho": ANCHO,
			"fondo": FONDO,
			"altura": 2.90,
			"lod": lod,
			"anclajes": anclajes,
			"puntos_espera": [anclajes.espera_izquierda, anclajes.espera_derecha],
			"accesos": [anclajes.acceso_frontal, anclajes.acceso_trasero],
		},
	}
