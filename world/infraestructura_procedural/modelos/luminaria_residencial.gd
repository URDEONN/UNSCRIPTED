extends RefCounted
## luminaria_residencial_cl_01 — luminaria LED residencial chilena (D3).
## Pedestal con base bridada, poste ahusado continuo, brazo curvo en S sin brechas,
## cabezal LED moderno y difusor emisivo separado para conmutar dia/noche.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const Comp = preload("res://world/infraestructura_procedural/utilidades/componentes_infraestructura.gd")

const ALTURA_POSTE := 7.0


static func construir(semilla := 1, lod := 0, encendida := true, temperatura := 4000) -> Dictionary:
	var g := G.new()
	var ge := G.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 104729 + 7

	var col_h := Mat.hormigon(false)
	var col_hb := Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON)
	var col_m := Mat.metal(true)
	var col_mo := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)

	# Pedestal + placa base con pernos (solo LOD0).
	g.caja_lod(Vector3(0, 0.22, 0), Vector3(0.38, 0.44, 0.38), 0.025, col_hb, lod)
	g.caja(Vector3(0, 0.46, 0), Vector3(0.30, 0.05, 0.30), col_h)
	g.caja(Vector3(0, 0.50, 0), Vector3(0.28, 0.04, 0.28), col_mo)
	if lod == 0:
		for i in 4:
			var ang := PI / 4.0 + TAU * float(i) / 4.0
			g.tornillo(Vector3(cos(ang) * 0.11, 0.52, sin(ang) * 0.11), Vector3.UP, 0.011, 0.035, Mat.metal())

	# Poste metalico ahusado continuo desde el pedestal hasta y = ALTURA_POSTE.
	var anillos := []
	var niveles := [[0.115, 0.48], [0.105, 2.2], [0.090, 4.4], [0.075, ALTURA_POSTE]] if lod <= 1 else [[0.115, 0.48], [0.075, ALTURA_POSTE]]
	for nv: Array in niveles:
		var s: float = nv[0]
		anillos.append(Comp.anillo_chaflan(Vector3(0, nv[1], 0), s, s, s * 0.18))
	Comp.loft_anillos(g, anillos, col_m, true, true)
	# Tapa de registro.
	if lod == 0:
		g.caja(Vector3(0, 1.15, -0.108), Vector3(0.09, 0.22, 0.025), col_mo)

	# Brazo curvo en S embebido en el fuste y llegando al centro de la carcasa.
	var y_h := ALTURA_POSTE - 0.18
	var ruta := G.catmull([
		Vector3(0, y_h - 0.02, 0.04),
		Vector3(0, y_h + 0.18, -0.22),
		Vector3(0, y_h + 0.34, -0.78),
		Vector3(0, y_h + 0.22, -1.42),
		Vector3(0, y_h + 0.06, -1.86),
	], 5 if lod == 0 else (3 if lod == 1 else 2))
	var lados_t := 8 if lod == 0 else (6 if lod == 1 else 5)
	g.tubo(ruta, 0.038, lados_t, col_m)
	# Collarin de acople brazo-poste.
	g.caja(Vector3(0, y_h - 0.02, 0.0), Vector3(0.18, 0.14, 0.18), col_mo)

	# Cabeza LED moderna conectada directamente al extremo del tubo.
	var c := Vector3(0, y_h + 0.04, -2.02)
	var b_cab := Basis(Vector3.RIGHT, 0.14)
	g.caja_orientada(c + Vector3(0, 0.02, 0), Vector3(0.32, 0.10, 0.56), b_cab, col_mo)
	if lod == 0:
		for k in 4:
			var zf := 0.14 - k * 0.055
			g.caja_orientada(c + Vector3(0, 0.08, zf), Vector3(0.28, 0.022, 0.024), b_cab, col_m)
	# Difusor inferior.
	var pos_led := c + Vector3(0, -0.032, -0.02)
	if encendida:
		ge.caja_orientada(pos_led, Vector3(0.24, 0.018, 0.44), b_cab, Color(1, 1, 1, 1))
	else:
		g.caja_orientada(pos_led, Vector3(0.24, 0.018, 0.44), b_cab, Mat.col(Color("7d8690"), Mat.FAMILIA_METAL))

	return {
		"malla": g.malla(),
		"emisiva": ge.malla() if encendida else null,
		"material_emisivo": Mat.material_led(encendida, temperatura),
		"meta": {
			"altura": ALTURA_POSTE + 0.30,
			"alcance": Vector3(0, y_h - 0.30, -2.6),
			"lod": lod,
			"puntos_luz": [{"pos": pos_led + Vector3(0, -0.04, 0), "dir": Vector3(0, -0.82, -0.57).normalized(),
				"color": Color(1.0, 0.85, 0.65), "energia": 2.4}],
			"anclajes": {"base": Vector3.ZERO, "cabeza": c},
		},
	}
