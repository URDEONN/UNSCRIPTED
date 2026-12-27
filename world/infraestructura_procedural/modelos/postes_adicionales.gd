extends RefCounted
## Postes electricos adicionales (D3): madera urbana, cruceta doble hormigon,
## poste rural alto con estais anclados y compacto urbano con percha BT.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")


## poste_madera_cl_01 — poste de madera impregnada (pino) con cruceta, 3 aisladores y retenida anclada.
static func poste_madera_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 131 + 11
	var h := rng.randf_range(9.5, 10.6)
	var col := Mat.madera(false)
	var col_osc := Mat.madera(true)
	var s0 := rng.randf_range(0.15, 0.17)
	var s1 := rng.randf_range(0.095, 0.11)
	var anillos := []
	var colores := []
	anillos.append(Comp.anillo_chaflan(Vector3(0, 0.0, 0), s0, s0, s0 * 0.25))
	anillos.append(Comp.anillo_chaflan(Vector3(0, 1.4, 0), lerpf(s0, s1, 0.14), lerpf(s0, s1, 0.14), s0 * 0.24))
	colores.append(col_osc)
	var tramos := 3 if lod == 0 else (2 if lod == 1 else 1)
	for i in tramos:
		var t := lerpf(0.14, 1.0, float(i + 1) / float(tramos))
		var s := lerpf(s0, s1, t)
		anillos.append(Comp.anillo_chaflan(Vector3(0, t * h, 0), s, s, s * 0.25))
		colores.append(col)
	Comp.loft_anillos_colores(g, anillos, colores, true, true)
	# Base de hormigon sutil para empotramiento.
	g.caja(Vector3(0, 0.08, 0), Vector3(s0 * 2.5, 0.16, s0 * 2.5), Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON))
	# Cruceta superior.
	var yc := h - 0.65
	Comp.cruceta(g, Vector3(0, yc, 0), 2.0, lod, false)
	for x: float in [-0.92, 0.0, 0.92]:
		Comp.aislador(g, Vector3(x, yc + 0.055, 0.0), 0.9, false, lod)
	# Retenida trasera conectada a collar y muerto de hormigon.
	var y_ret := h - 1.9
	var r_ret := lerpf(s0, s1, y_ret / h)
	Comp.retenida(g, y_ret, r_ret, Vector3(0.0, 0.0, 1.85), lod)
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": h, "lod": lod, "anclajes": {"cruceta": Vector3(0, yc, 0), "base": Vector3.ZERO}}}


## poste_hormigon_cruceta_cl_01 — poste de hormigon 10.5 m con cruceta doble (6 conductores).
static func poste_hormigon_cruceta_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var h := 10.5
	var info := Comp.fuste_poste(g, h, semilla, lod, false)
	var yc := h - 0.65
	var z_offs := [-0.24, 0.24]
	var y_offs := [0.0, -0.58]
	for ni in 2:
		var yn: float = yc + y_offs[ni]
		var zn: float = z_offs[ni]
		Comp.cruceta(g, Vector3(0, yn, zn), 2.3, lod, false)
		for x: float in [-1.05, 0.0, 1.05]:
			Comp.aislador(g, Vector3(x, yn + 0.055, zn), 0.95, semilla % 2 == 0, lod)
	# Puentes verticales entre las dos crucetas en LOD0/1 (sin cabos sueltos al aire!).
	if lod <= 1:
		var cab := Mat.col(Mat.CABLE, Mat.FAMILIA_ESTRUCTURA)
		for x: float in [-1.05, 1.05]:
			var a := Vector3(x, yc + 0.24, z_offs[0])
			var b := Vector3(x, yc - 0.58 + 0.24, z_offs[1])
			g.tubo(G.catenaria(a, b, 0.12, 5), 0.014, 5 if lod == 0 else 4, cab)
	# Dado basal.
	g.caja(Vector3(0, 0.14, 0), Vector3(info.lado_inf * 2.8, 0.28, info.lado_inf * 2.8), Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON))
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": h, "lod": lod, "anclajes": {"cruceta": Vector3(0, yc, 0), "base": Vector3.ZERO}}}


## poste_madera_rural_cl_01 — poste rural de madera 12 m con cruceta doble y 2 estais anclados.
static func poste_madera_rural_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var h := 12.0
	var col := Mat.madera(false)
	var col_osc := Mat.madera(true)
	var s0 := 0.19
	var s1 := 0.105
	var anillos := []
	var colores := []
	anillos.append(Comp.anillo_chaflan(Vector3(0, 0.0, 0), s0, s0, s0 * 0.26))
	anillos.append(Comp.anillo_chaflan(Vector3(0, 1.6, 0), lerpf(s0, s1, 0.13), lerpf(s0, s1, 0.13), s0 * 0.25))
	colores.append(col_osc)
	var tramos := 4 if lod == 0 else (2 if lod == 1 else 1)
	for i in tramos:
		var t := lerpf(0.13, 1.0, float(i + 1) / float(tramos))
		var s := lerpf(s0, s1, t)
		anillos.append(Comp.anillo_chaflan(Vector3(0, t * h, 0), s, s, s * 0.25))
		colores.append(col)
	Comp.loft_anillos_colores(g, anillos, colores, true, true)
	# Base de piedra/hormigon.
	g.caja(Vector3(0, 0.10, 0), Vector3(s0 * 2.5, 0.20, s0 * 2.5), Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON))
	# Cruceta doble.
	var yc := h - 0.78
	for ni in 2:
		var yn := yc - float(ni) * 0.62
		var zn := -0.18 + float(ni) * 0.36
		Comp.cruceta(g, Vector3(0, yn, zn), 2.4, lod, false)
		for x: float in [-1.10, 0.0, 1.10]:
			Comp.aislador(g, Vector3(x, yn + 0.055, zn), 1.0, false, lod)
	# Dos retenidas laterales simetricas firmemente ancladas al collar y a muertos de hormigon.
	var y_ret := h - 2.0
	var r_ret := lerpf(s0, s1, y_ret / h)
	for sx: float in [-1.0, 1.0]:
		Comp.retenida(g, y_ret, r_ret, Vector3(sx * 2.1, 0.0, 0.6), lod)
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": h, "lod": lod, "anclajes": {"cruceta": Vector3(0, yc, 0), "base": Vector3.ZERO}}}


## poste_hormigon_compacto_cl_01 — poste corto urbano 8 m con cruceta compacta y percha BT lateral.
static func poste_hormigon_compacto_cl_01(semilla := 1, lod := 0, _e := true, _t := 4000) -> Dictionary:
	var g := G.new()
	var h := 8.0
	var info := Comp.fuste_poste(g, h, semilla, lod, false)
	var acero := Mat.metal()
	var osc := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	# Cruceta compacta superior con 3 aisladores.
	var yc := h - 0.50
	Comp.cruceta(g, Vector3(0, yc, 0), 1.45, lod, true)
	for x: float in [-0.62, 0.0, 0.62]:
		Comp.aislador(g, Vector3(x, yc + 0.055, 0.0), 0.85, semilla % 2 == 0, lod)
	# Percha porta-aisladores BT (rack vertical de 3 carretes) empernada hacia -Z.
	var yb := h - 1.55
	var rb := Comp.radio_fuste(info, yb)
	g.caja(Vector3(0, yb, 0), Vector3(rb * 2.2, 0.08, rb * 2.2), osc)
	g.caja(Vector3(0, yb, -rb - 0.08), Vector3(0.06, 0.58, 0.14), acero)
	for k in 3:
		var yk := yb - 0.20 + float(k) * 0.20
		g.disco(Vector3(0, yk, -rb - 0.18), Vector3.UP, 0.05, 0.065, 8 if lod == 0 else 6, Mat.ceramica(semilla % 2 == 0))
	# Dado basal.
	g.caja(Vector3(0, 0.12, 0), Vector3(info.lado_inf * 2.8, 0.24, info.lado_inf * 2.8), Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON))
	return {"malla": g.malla(), "emisiva": null,
		"meta": {"altura": h, "lod": lod, "anclajes": {"brazo": Vector3(0, yb, -rb - 0.18), "cruceta": Vector3(0, yc, 0), "base": Vector3.ZERO}}}
