extends RefCounted
## poste_transformador_cl_01 — poste de hormigon 11.5 m con cruceta MT,
## 3 aisladores, transformador aereo ELEVADO (y=7.85..8.85 m) sujeto con
## collares y soportes al fuste, jumpers en catenaria a los aisladores,
## bajada BT por ducto y retenida anclada al suelo (norma CGE/Enel Chile, D3).

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")

const ALTURA := 11.5
const ANCHO_CRUCETA := 2.2
const Y_TRAFO_BASE := 7.85
const ALTO_TRAFO := 0.96


static func construir(semilla := 1, lod := 0, _encendida := true, _temperatura := 4000) -> Dictionary:
	var g := G.new()
	var info := Comp.fuste_poste(g, ALTURA, semilla, lod, false)
	var lado_sup: float = info.lado_sup
	var viejo := semilla % 2 == 0
	var cable_col := Mat.col(Mat.CABLE, Mat.FAMILIA_ESTRUCTURA)
	var acero := Mat.metal()
	var herraje := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)

	# --- Cruceta MT superior ---
	var y_cruceta := ALTURA - 0.60
	Comp.cruceta(g, Vector3(0, y_cruceta, 0), ANCHO_CRUCETA, lod, false)

	# 3 aisladores de pin montados sobre la cruceta.
	var xs_aislador := [-ANCHO_CRUCETA * 0.44, 0.0, ANCHO_CRUCETA * 0.44]
	var puntas_aislador := []
	for x: float in xs_aislador:
		var pos_a := Vector3(x, y_cruceta + 0.055, 0.0)
		var h_a := Comp.aislador(g, pos_a, 1.0, viejo, lod)
		puntas_aislador.append(pos_a + Vector3(0, h_a, 0))

	# --- Cruceta auxiliar porta-fusibles (cut-out) bajo cruceta principal ---
	var y_prot := y_cruceta - 0.95
	var r_prot := Comp.radio_fuste(info, y_prot)
	if lod <= 1:
		g.caja(Vector3(0, y_prot, 0), Vector3(1.55, 0.07, 0.07), acero)
		g.caja(Vector3(0, y_prot, 0), Vector3(r_prot * 2.2, 0.11, r_prot * 2.2), herraje)
		for sx: float in [-0.55, 0.0, 0.55]:
			g.cilindro_eje(Vector3(sx, y_prot + 0.04, -0.06), Vector3(0, 0.85, -0.5).normalized(), 0.024, 0.28, 6 if lod == 0 else 5, Mat.col(Color("a8552e"), Mat.FAMILIA_ESTRUCTURA))

	# --- Transformador elevado (y=7.85..8.81 m) montado al frente (-Z) ---
	var y_t_base := Y_TRAFO_BASE
	var r_trafo := Comp.radio_fuste(info, y_t_base + ALTO_TRAFO * 0.5)
	var ancho := 0.78
	var fondo_t := 0.58
	var z_trafo := -(r_trafo + fondo_t * 0.5 + 0.12)
	var tr := _transformador(g, Vector3(0, y_t_base, z_trafo), ancho, ALTO_TRAFO, fondo_t, r_trafo, lod, viejo)

	# --- Jumpers en catenaria desde aisladores MT -> bushings HV del transformador ---
	var bushings: Array = tr.get("bushings", [])
	for i in mini(3, bushings.size()):
		var b_top: Vector3 = bushings[i]
		var a_top: Vector3 = puntas_aislador[i]
		var sag := 0.14
		if lod == 0:
			g.tubo(G.catenaria(a_top, b_top, sag, 7), 0.015, 5, cable_col)
		elif lod == 1:
			g.prisma_entre(a_top, b_top, 0.022, 0.022, cable_col)

	# --- Ducto vertical de bajada BT (pegado al costado +X del poste) ---
	var r_mid := Comp.radio_fuste(info, 4.5)
	var x_ducto := r_mid + 0.03
	var p_top_d := Vector3(x_ducto, y_t_base + 0.25, -0.02)
	var p_bot_d := Vector3(Comp.radio_fuste(info, 0.35) + 0.03, 0.30, -0.02)
	# Conexion desde salida BT lateral del transformador al cabezal del ducto.
	var p_lv := Vector3(ancho * 0.5 + 0.02, y_t_base + 0.45, z_trafo)
	g.prisma_entre(p_lv, p_top_d, 0.04, 0.04, cable_col)
	if lod <= 1:
		g.prisma_entre(p_top_d, p_bot_d, 0.055, 0.055, herraje)
		# Abrazaderas del ducto al fuste.
		for yy: float in [1.6, 3.6, 5.6, 7.2]:
			var ry := Comp.radio_fuste(info, yy)
			g.caja(Vector3(ry + 0.02, yy, -0.02), Vector3(0.10, 0.05, ry * 2.1), acero)

	# --- Caja de medicion / proteccion BT a altura humana (1.5 m) ---
	var r_caja := Comp.radio_fuste(info, 1.55)
	g.caja_lod(Vector3(r_caja + 0.10, 1.55, -0.02), Vector3(0.18, 0.36, 0.26), 0.015, Mat.col(Color("667178"), Mat.FAMILIA_METAL), lod)
	# Placa de advertencia electrica.
	if lod == 0:
		g.caja(Vector3(0, 2.25, -Comp.radio_fuste(info, 2.25) - 0.012), Vector3(0.18, 0.24, 0.016), Mat.col(Color("c8a832"), Mat.FAMILIA_ESTRUCTURA))

	# --- Retenida trasera (+Z) anclada con collar y muerto de hormigon ---
	var y_ret := y_cruceta - 1.55
	Comp.retenida(g, y_ret, Comp.radio_fuste(info, y_ret), Vector3(0.0, 0.0, 2.2), lod)

	var anclajes := {
		"linea_entrada": Vector3(0, y_cruceta + 0.26, 0.0),
		"bajada_transformador": Vector3(0, y_t_base, z_trafo),
		"retenida": Vector3(0.0, 0.10, 2.2),
		"base": Vector3.ZERO}
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": ALTURA, "transformador": tr, "lod": lod, "anclajes": anclajes}}


static func _transformador(g: G, base_centro: Vector3, ancho: float, alto: float, fondo: float,
		r_poste: float, lod: int, viejo: bool) -> Dictionary:
	var tanque := Mat.col(Color("5d6a72") if viejo else Color("4a5760"), Mat.FAMILIA_METAL)
	var tapa := Mat.col(Color("3c454d"), Mat.FAMILIA_METAL)
	var herraje := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	var acero := Mat.metal()
	var centro := base_centro + Vector3(0, alto * 0.5, 0)

	# Tanque principal.
	g.caja_lod(centro, Vector3(ancho, alto, fondo), 0.035, tanque, lod)

	# Bancos de aletas de refrigeracion laterales (izquierda y derecha).
	var n_aletas := 5 if lod == 0 else (3 if lod == 1 else 0)
	if n_aletas > 0:
		for sx: float in [-1.0, 1.0]:
			for k in n_aletas:
				var z_a := centro.z - fondo * 0.34 + fondo * 0.68 * float(k) / float(maxi(1, n_aletas - 1))
				g.caja(Vector3(sx * (ancho * 0.5 + 0.035), centro.y, z_a), Vector3(0.07, alto * 0.78, 0.022), tanque)
			g.caja(Vector3(sx * (ancho * 0.5 + 0.03), centro.y + alto * 0.36, centro.z), Vector3(0.06, 0.05, fondo * 0.72), tapa)

	# Tapa superior con borde sobresaliente.
	g.caja_lod(centro + Vector3(0, alto * 0.5 + 0.025, 0), Vector3(ancho + 0.04, 0.05, fondo + 0.04), 0.015, tapa, lod)

	# Conservador de aceite cilindrico lateral (solo LOD0).
	if lod == 0:
		g.cilindro_eje(centro + Vector3(-ancho * 0.24, alto * 0.5 + 0.05, fondo * 0.22), Vector3.UP, 0.07, 0.14, 8, tanque)
		# Placa de datos al frente (-Z).
		g.caja(centro + Vector3(0, 0.04, -fondo * 0.5 - 0.01), Vector3(0.20, 0.14, 0.012), Mat.col(Mat.PLACA_ACERO, Mat.FAMILIA_ESTRUCTURA))

	# Bushings de media tension (3 en la tapa).
	var bushings := []
	for i in 3:
		var bx := -ancho * 0.32 + ancho * 0.64 * float(i) / 2.0
		var bpos := centro + Vector3(bx, alto * 0.5 + 0.05, -fondo * 0.14)
		var hb := Comp.aislador(g, bpos, 0.65, viejo, lod)
		bushings.append(bpos + Vector3(0, hb, 0))

	# Soportes de montaje SOLIDOS: 2 collares abrazando el poste + escuadras al tanque.
	var z_cara_poste := -r_poste
	var z_cara_tanque := centro.z + fondo * 0.5
	var largo_br := absf(z_cara_tanque - z_cara_poste) + 0.08
	var z_mid_br := (z_cara_poste + z_cara_tanque) * 0.5
	for y_s: float in [base_centro.y + 0.16, base_centro.y + alto - 0.16]:
		# Collar de acero rodeando el poste.
		g.caja(Vector3(0, y_s, 0), Vector3(r_poste * 2.22, 0.08, r_poste * 2.22), acero)
		# Dos vigas / mensulas que unen el collar a la espalda del transformador.
		for sx: float in [-1.0, 1.0]:
			g.caja(Vector3(sx * 0.18, y_s, z_mid_br), Vector3(0.06, 0.08, largo_br), herraje)
	# Diagonales inferiores de carga bajo la base del transformador.
	if lod <= 1:
		for sx: float in [-1.0, 1.0]:
			g.prisma_entre(
				Vector3(sx * 0.12, base_centro.y - 0.42, -r_poste * 0.9),
				Vector3(sx * 0.24, base_centro.y + 0.04, centro.z + fondo * 0.15),
				0.045, 0.045, herraje)
	# Viga transversal bajo el tanque apoyada en los brazos.
	g.caja(Vector3(0, base_centro.y - 0.025, centro.z), Vector3(ancho * 0.92, 0.05, fondo * 0.92), herraje)

	return {"tam": Vector3(ancho, alto, fondo), "centro": centro, "bushings": bushings}
