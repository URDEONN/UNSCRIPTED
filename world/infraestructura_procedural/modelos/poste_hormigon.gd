extends RefCounted
## poste_hormigon_cl_01 — poste de hormigon armado chileno de distribucion (D3).
## Fuste achaflanado sin z-fighting, zocalo con pernos (LOD0), juntas de
## hormigonado (LOD0/1) y cabeza lista para cruceta. Apoyo en Y=0, frente -Z.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")

const ALTURA := 10.0


static func construir(semilla := 1, lod := 0, _encendida := true, _temperatura := 4000) -> Dictionary:
	var g := G.new()
	var info := Comp.fuste_poste(g, ALTURA, semilla, lod, false)
	var lado_inf: float = info.lado_inf
	var lado_sup: float = info.lado_sup

	# Zocalo / dado de hormigon de proteccion basal (asentado en Y=0).
	var col := Mat.hormigon(false)
	var col_osc := Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON)
	var murete := 0.34
	g.caja_lod(Vector3(0, murete * 0.5, 0), Vector3(lado_inf * 3.1, murete, lado_inf * 3.1), 0.02, col_osc, lod)
	if lod <= 1:
		g.caja_lod(Vector3(0, murete + 0.035, 0), Vector3(lado_inf * 2.85, 0.07, lado_inf * 2.85), 0.015, col, lod)

	# Pernos de anclaje en el zocalo (solo LOD0).
	if lod == 0:
		var perno_col := Mat.metal()
		var r_base := lado_inf * 1.25
		for i in 4:
			var ang := PI / 4.0 + TAU * float(i) / 4.0
			var p := Vector3(cos(ang) * r_base, murete + 0.068, sin(ang) * r_base)
			g.tornillo(p, Vector3.UP, 0.014, 0.055, perno_col)

	# Juntas de hormigonado / anillos de referencia (LOD0 y LOD1).
	if lod <= 1:
		var col_junta := Mat.col(Color("8f887c"), Mat.FAMILIA_HORMIGON)
		var paso := 2.4 if lod == 0 else 4.0
		var y := 2.4
		while y < ALTURA - 1.2:
			var s := Comp.radio_fuste(info, y)
			g.caja(Vector3(0, y, 0), Vector3(s * 2.08, 0.035, s * 2.08), col_junta)
			y += paso

	# Remate superior y perforaciones de montaje de cruceta.
	g.caja(Vector3(0, ALTURA - 0.04, 0), Vector3(lado_sup * 1.15, 0.05, lado_sup * 1.15), Mat.col(Mat.CERAMICA_VIEJA, Mat.FAMILIA_ESTRUCTURA))
	if lod == 0:
		var osc := Mat.col(Color("4a443c"), Mat.FAMILIA_ESTRUCTURA)
		for sx in [-1.0, 1.0]:
			g.caja(Vector3(sx * (lado_sup * 0.72), ALTURA - 0.55, 0), Vector3(0.03, 0.06, lado_sup * 1.85), osc)

	var anclajes := {
		"cabeza_cruceta": Vector3(0, ALTURA - 0.55, 0),
		"conexion_baja": Vector3(0, 2.6, 0),
		"base": Vector3(0, 0, 0)}
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": ALTURA, "lado_sup": lado_sup, "lod": lod, "anclajes": anclajes}}
