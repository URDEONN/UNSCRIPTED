extends RefCounted
## Infraestructura electrica adicional (D3).
## Equipos modulares (cut-out, seccionador, pararrayos): se construyen como
## dispositivos electricos identificables montados en herraje metalico compacto
## sobre una base discreta de exhibicion (sin obelisco gigante de hormigon).

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")


## Base discreta de exhibicion + herraje L de montaje a poste/cruceta.
static func _soporte_modular(g: G, lod: int) -> Vector3:
	var base_exh := Mat.col(Color("343940"), Mat.FAMILIA_ESTRUCTURA)
	var galv := Mat.metal()
	var osc := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	# Placa de exhibicion baja (0.34 x 0.04 x 0.34 m) claramente diferenciada del equipo.
	g.caja_lod(Vector3(0, 0.02, 0), Vector3(0.34, 0.04, 0.34), 0.008, base_exh, lod)
	# Mastil corto de prueba galvanizado (solo 0.85 m, sin tapar el equipo).
	g.caja(Vector3(0, 0.44, 0.10), Vector3(0.055, 0.82, 0.055), galv)
	# Abrazadera L de montaje del equipo modular hacia -Z.
	g.caja(Vector3(0, 0.62, -0.02), Vector3(0.09, 0.07, 0.24), osc)
	return Vector3(0, 0.62, -0.14)


## gabinete_electrico_cl_01 — gabinete de calle de medicion y control con puerta frontal (-Z).
static func gabinete_electrico_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var col := Mat.col(Color("66747d"), Mat.FAMILIA_METAL)
	var col_osc := Mat.col(Color("455057"), Mat.FAMILIA_METAL)
	var W := 0.92
	var H := 1.38
	var D := 0.46
	# Plinto de hormigon asentado en Y=0.
	g.caja_lod(Vector3(0, 0.09, 0), Vector3(W + 0.18, 0.18, D + 0.18), 0.02, Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON), lod)
	# Cuerpo principal.
	g.caja_lod(Vector3(0, 0.18 + H * 0.5, 0), Vector3(W, H, D), 0.025, col, lod)
	# Puerta frontal (-Z) con marco, bisagras y manija.
	g.caja(Vector3(0, 0.18 + H * 0.5, -D * 0.5 - 0.015), Vector3(W - 0.10, H - 0.12, 0.03), col_osc)
	if lod <= 1:
		g.caja(Vector3(W * 0.30, 0.18 + H * 0.5, -D * 0.5 - 0.042), Vector3(0.045, 0.18, 0.03), Mat.metal())
		g.caja(Vector3(0, 0.18 + H * 0.80, -D * 0.5 - 0.034), Vector3(W * 0.48, 0.11, 0.012), Mat.col(Color("d6b235"), Mat.FAMILIA_ESTRUCTURA))
	if lod == 0:
		# Bisagras y rejillas laterales de ventilacion.
		for yy: float in [0.42, 0.90, 1.36]:
			g.caja(Vector3(-W * 0.44, yy, -D * 0.5 - 0.03), Vector3(0.035, 0.07, 0.025), Mat.metal())
		for sx: float in [-1.0, 1.0]:
			for k in 4:
				g.caja(Vector3(sx * (W * 0.5 + 0.008), 0.40 + k * 0.24, 0), Vector3(0.016, 0.032, D * 0.65), col_osc)
	# Techo impermeable sobresaliente.
	g.caja_lod(Vector3(0, 0.18 + H + 0.035, -0.02), Vector3(W + 0.08, 0.07, D + 0.12), 0.02, col_osc, lod)
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"ancho": W + 0.18, "fondo": D + 0.18, "altura": 0.18 + H + 0.07, "lod": lod,
			"anclajes": {"base": Vector3.ZERO, "puerta": Vector3(0, 0.85, -D * 0.5)}}}


## transformador_caja_cl_01 — transformador de pedestal (padmount) con aletas y bushings.
static func transformador_caja_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var tanque := Mat.col(Color("4c5c66"), Mat.FAMILIA_METAL)
	var tapa := Mat.col(Color("3a464e"), Mat.FAMILIA_METAL)
	g.caja_lod(Vector3(0, 0.09, 0), Vector3(1.9, 0.18, 1.5), 0.03, Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON), lod)
	var ancho := 1.22
	var alto := 1.15
	var fondo := 1.02
	var centro := Vector3(0, 0.18 + alto * 0.5, 0)
	g.caja_lod(centro, Vector3(ancho, alto, fondo), 0.035, tanque, lod)
	# Aletas radiadoras frontales y traseras (LOD0=5, LOD1=3, LOD2=0).
	var n_al := 5 if lod == 0 else (3 if lod == 1 else 0)
	if n_al > 0:
		for sz: float in [-1.0, 1.0]:
			for k in n_al:
				var x := -ancho * 0.38 + ancho * 0.76 * float(k) / float(n_al - 1)
				g.caja(Vector3(x, centro.y, sz * (fondo * 0.5 + 0.03)), Vector3(0.055, alto * 0.82, 0.06), tanque)
	# Placa frontal HV y manija de inspeccion (-Z).
	if lod <= 1:
		g.caja(Vector3(0, centro.y + 0.25, -fondo * 0.5 - 0.065), Vector3(0.26, 0.16, 0.015), Mat.col(Color("d6b235"), Mat.FAMILIA_ESTRUCTURA))
	g.caja_lod(centro + Vector3(0, alto * 0.5 + 0.035, 0), Vector3(ancho + 0.04, 0.07, fondo + 0.04), 0.018, tapa, lod)
	var bushings := []
	for i in 3:
		var bx := -ancho * 0.32 + ancho * 0.64 * float(i) / 2.0
		var bpos := centro + Vector3(bx, alto * 0.5 + 0.07, -fondo * 0.24)
		var hb := Comp.aislador(g, bpos, 0.68, semilla % 2 == 0, lod)
		bushings.append(bpos + Vector3(0, hb, 0))
	g.caja(Vector3(ancho * 0.5 + 0.02, centro.y - 0.1, 0), Vector3(0.04, alto * 0.6, 0.08), tapa)
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"ancho": 1.9, "fondo": 1.5, "altura": 0.18 + alto + 0.30, "lod": lod,
			"anclajes": {"base": Vector3.ZERO}, "bushings": bushings}}


## fusible_cutout_cl_01 — cortacircuito fusible (cañuela) modular de porcelana e hilo fusible.
static func fusible_cutout_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var piv := _soporte_modular(g, lod)
	var galv := Mat.metal()
	var porcelana := Mat.ceramica(semilla % 2 == 0)
	var tubo_col := Mat.col(Color("9d4e2a"), Mat.FAMILIA_ESTRUCTURA)

	# Cuerpo aislador en C inclinado de porcelana (2 campanas / discos).
	var p_ins_inf := piv + Vector3(0, -0.05, -0.06)
	var p_ins_sup := piv + Vector3(0, 0.18, -0.06)
	g.caja(Vector3(0, 0.62, -0.18), Vector3(0.08, 0.06, 0.12), galv)
	var lados := 10 if lod == 0 else (7 if lod == 1 else 5)
	var perfil := [
		Vector2(0.032, 0.0), Vector2(0.075, 0.04), Vector2(0.038, 0.08),
		Vector2(0.080, 0.14), Vector2(0.038, 0.19), Vector2(0.072, 0.24), Vector2(0.030, 0.28)]
	if lod == 2:
		perfil = [Vector2(0.035, 0.0), Vector2(0.078, 0.14), Vector2(0.035, 0.28)]
	g.lathe(p_ins_inf, perfil, lados, porcelana)

	# Contactos superior e inferior de bronce/acero que sostienen el tubo fusible.
	var p_bot := p_ins_inf + Vector3(0, 0.02, -0.18)
	var p_top := p_ins_sup + Vector3(0, 0.14, -0.22)
	g.prisma_entre(p_ins_inf + Vector3(0, 0.02, 0.0), p_bot, 0.032, 0.028, galv)
	g.prisma_entre(p_ins_sup + Vector3(0, 0.06, 0.0), p_top, 0.032, 0.028, galv)
	# Tubo fusible (cañuela) marron rojizo inclinado conectado entre ambos contactos.
	g.prisma_entre(p_bot, p_top, 0.048, 0.048, tubo_col)
	if lod <= 1:
		g.disco(p_top, (p_top - p_bot).normalized(), 0.042, 0.025, 8 if lod == 0 else 5, Mat.col(Color("c9a23b"), Mat.FAMILIA_METAL))
		g.disco(p_bot, (p_bot - p_top).normalized(), 0.038, 0.025, 8 if lod == 0 else 5, Mat.col(Color("c9a23b"), Mat.FAMILIA_METAL))
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": 1.05, "modular": true, "lod": lod, "anclajes": {
			"linea": p_top, "carga": p_bot, "montaje_poste": Vector3(0, 0.62, 0.07), "base": Vector3.ZERO}}}


## seccionador_cl_01 — seccionador monopolar de cuchilla modular sobre bastidor galvanizado.
static func seccionador_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var piv := _soporte_modular(g, lod)
	var galv := Mat.metal()
	var cobre := Mat.col(Color("b88b3a"), Mat.FAMILIA_METAL)
	var osc := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	# Bastidor horizontal que porta dos aisladores columna.
	g.caja(piv + Vector3(0, 0.02, -0.22), Vector3(0.11, 0.06, 0.48), osc)
	var lados := 8 if lod == 0 else (6 if lod == 1 else 5)
	var perfil := [Vector2(0.032, 0.0), Vector2(0.065, 0.06), Vector2(0.036, 0.11), Vector2(0.065, 0.17), Vector2(0.032, 0.22)]
	if lod == 2:
		perfil = [Vector2(0.035, 0.0), Vector2(0.062, 0.11), Vector2(0.035, 0.22)]
	var p1 := piv + Vector3(0, 0.05, -0.06)
	var p2 := piv + Vector3(0, 0.05, -0.38)
	g.lathe(p1, perfil, lados, Mat.col(Color("7b6e56"), Mat.FAMILIA_ESTRUCTURA))
	g.lathe(p2, perfil, lados, Mat.col(Color("7b6e56"), Mat.FAMILIA_ESTRUCTURA))
	var c1 := p1 + Vector3(0, 0.23, 0)
	var c2 := p2 + Vector3(0, 0.23, 0)
	g.caja(c1, Vector3(0.06, 0.04, 0.06), cobre)
	g.caja(c2, Vector3(0.06, 0.04, 0.06), cobre)
	# Cuchilla articulada semiabierta (identifica inmediatamente al seccionador).
	var punta_cuchilla := c1 + Vector3(0, 0.30, -0.24)
	g.prisma_entre(c1, punta_cuchilla, 0.030, 0.045, galv)
	if lod <= 1:
		g.disco(punta_cuchilla, Vector3.RIGHT, 0.038, 0.018, 8 if lod == 0 else 5, cobre)
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": 1.25, "modular": true, "lod": lod, "anclajes": {
			"linea": c2, "carga": c1, "montaje_poste": Vector3(0, 0.62, 0.07), "base": Vector3.ZERO}}}


## pararrayos_cl_01 — pararrayos / descargador de sobretension modular con aletas de polimero/porcelana.
static func pararrayos_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var piv := _soporte_modular(g, lod)
	var galv := Mat.metal()
	var base_p := piv + Vector3(0, 0.02, -0.14)
	g.caja(piv + Vector3(0, 0.02, -0.06), Vector3(0.08, 0.05, 0.18), galv)
	var lados := 10 if lod == 0 else (7 if lod == 1 else 5)
	var perfil: Array
	if lod == 0:
		perfil = [
			Vector2(0.045, 0.0), Vector2(0.048, 0.04), Vector2(0.095, 0.09), Vector2(0.045, 0.13),
			Vector2(0.098, 0.19), Vector2(0.045, 0.23), Vector2(0.095, 0.29), Vector2(0.045, 0.33),
			Vector2(0.092, 0.39), Vector2(0.045, 0.43), Vector2(0.088, 0.49), Vector2(0.042, 0.54),
			Vector2(0.0, 0.56)]
	elif lod == 1:
		perfil = [
			Vector2(0.048, 0.0), Vector2(0.095, 0.12), Vector2(0.048, 0.22),
			Vector2(0.092, 0.34), Vector2(0.048, 0.44), Vector2(0.042, 0.54), Vector2(0.0, 0.56)]
	else:
		perfil = [Vector2(0.055, 0.0), Vector2(0.088, 0.28), Vector2(0.048, 0.54), Vector2(0.0, 0.56)]
	g.lathe(base_p, perfil, lados, Mat.col(Color("cfc7ba"), Mat.FAMILIA_ESTRUCTURA))
	# Terminal superior metalico + cable de tierra corto conectado al soporte.
	var tope := base_p + Vector3(0, 0.56, 0)
	g.cilindro_eje(tope, Vector3.UP, 0.022, 0.08, 6, galv)
	if lod <= 1:
		g.prisma_entre(base_p + Vector3(0, 0.02, 0.03), piv + Vector3(0, -0.02, 0.10), 0.020, 0.020, Mat.col(Mat.CABLE, Mat.FAMILIA_ESTRUCTURA))
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": 1.28, "modular": true, "lod": lod, "anclajes": {
			"linea": tope + Vector3(0, 0.08, 0), "montaje_poste": Vector3(0, 0.62, 0.07), "base": Vector3.ZERO}}}
