extends RefCounted
## Componentes compartidos entre los generadores de infraestructura (D3):
## fuste de hormigon achaflanado sin z-fighting, crucetas con diagonales reales,
## aisladores escalables por LOD, pernos, abrazaderas y retenidas ancladas.

const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")


## Anillo rectangular con esquinas achaflanadas en el plano XZ a altura `centro.y`.
static func anillo_chaflan(centro: Vector3, hx: float, hz: float, chaflan: float) -> Array:
	var c := minf(chaflan, minf(hx, hz) * 0.9)
	var pts := [
		Vector3(-hx + c, 0, -hz), Vector3(hx - c, 0, -hz),
		Vector3(hx, 0, -hz + c), Vector3(hx, 0, hz - c),
		Vector3(hx - c, 0, hz), Vector3(-hx + c, 0, hz),
		Vector3(-hx, 0, hz - c), Vector3(-hx, 0, -hz + c)]
	var salida := []
	for p: Vector3 in pts:
		salida.append(centro + Vector3(p.x, 0.0, p.z))
	return salida


## Loft entre anillos de 8 puntos con normales exteriores coherentes y tapas opcionales.
static func loft_anillos(g: G, anillos: Array, color: Color, tapa_inf := true, tapa_sup := true) -> void:
	var colores := []
	colores.resize(maxi(0, anillos.size() - 1))
	for i in colores.size():
		colores[i] = color
	loft_anillos_colores(g, anillos, colores, tapa_inf, tapa_sup)


## Loft entre anillos de 8 puntos permitiendo color distinto por tramo (evita doble loft / z-fighting).
static func loft_anillos_colores(g: G, anillos: Array, colores_tramo: Array, tapa_inf := true, tapa_sup := true) -> void:
	var n := anillos.size()
	if n < 2:
		return
	var cg_tot := Vector3.ZERO
	var cnt := 0
	for a_it: Array in anillos:
		for p: Vector3 in a_it:
			cg_tot += p
			cnt += 1
	var centro_x := cg_tot.x / maxf(1.0, float(cnt))
	var centro_z := cg_tot.z / maxf(1.0, float(cnt))
	for i in n - 1:
		var a: Array = anillos[i]
		var b: Array = anillos[i + 1]
		var col: Color = colores_tramo[mini(i, colores_tramo.size() - 1)]
		for k in 8:
			var j := (k + 1) % 8
			var mid: Vector3 = (a[k] + a[j] + b[j] + b[k]) * 0.25
			var n_out := Vector3(mid.x - centro_x, 0.0, mid.z - centro_z)
			if n_out.length_squared() < 1e-10:
				n_out = Vector3.FORWARD
			g.cara_orientada(a[k], a[j], b[j], b[k], col, n_out)
	if tapa_inf:
		var primero: Array = anillos[0]
		var c0 := Vector3.ZERO
		for p: Vector3 in primero:
			c0 += p
		c0 /= float(primero.size())
		var col_i: Color = colores_tramo[0]
		for k in 8:
			var j := (k + 1) % 8
			g.tri_orientado(primero[k], c0, primero[j], col_i, Vector3.DOWN)
	if tapa_sup:
		var ultimo: Array = anillos[n - 1]
		var c1 := Vector3.ZERO
		for p: Vector3 in ultimo:
			c1 += p
		c1 /= float(ultimo.size())
		var col_s: Color = colores_tramo[colores_tramo.size() - 1]
		for k in 8:
			var j := (k + 1) % 8
			g.tri_orientado(ultimo[k], ultimo[j], c1, col_s, Vector3.UP)


## Fuste de poste de hormigon armado: un solo loft sin z-fighting en la base,
## reduccion real de tramos por LOD (LOD0=5, LOD1=3, LOD2=2).
static func fuste_poste(g: G, altura: float, semilla: int, lod: int, usado: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7919 + 13
	var col := Mat.hormigon(not usado)
	var col_base := Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON)
	var lado_inf := rng.randf_range(0.16, 0.20) # semilado (~0.32-0.40 m total en base)
	var lado_sup := rng.randf_range(0.09, 0.115) # semilado (~0.18-0.23 m total en cabeza)
	var chaf_inf := lado_inf * 0.16
	var chaf_sup := lado_sup * 0.14

	var anillos := []
	var colores := []
	# Base (zona de humedad coloreada directamente en el mismo loft).
	anillos.append(anillo_chaflan(Vector3(0, 0.0, 0), lado_inf * 1.18, lado_inf * 1.18, chaf_inf * 1.2))
	anillos.append(anillo_chaflan(Vector3(0, 0.42, 0), lado_inf, lado_inf, chaf_inf))
	colores.append(col_base)

	var tramos := 5 if lod == 0 else (3 if lod == 1 else 2)
	var y0 := 0.42
	var y1 := altura - 0.55
	for i in tramos:
		var t := float(i + 1) / float(tramos)
		var f := t * t * (3.0 - 2.0 * t)
		var s := lerpf(lado_inf, lado_sup, f)
		var y := lerpf(y0, y1, t)
		anillos.append(anillo_chaflan(Vector3(0, y, 0), s, s, maxf(0.012, s * 0.14)))
		colores.append(col)

	if lod <= 1:
		anillos.append(anillo_chaflan(Vector3(0, altura - 0.25, 0), lado_sup * 0.96, lado_sup * 0.96, chaf_sup))
		colores.append(col)
	anillos.append(anillo_chaflan(Vector3(0, altura, 0), lado_sup * 0.62, lado_sup * 0.62, chaf_sup * 0.7))
	colores.append(col)

	loft_anillos_colores(g, anillos, colores, true, true)
	return {"altura": altura, "lado_sup": lado_sup, "lado_inf": lado_inf}


## Radio aproximado del fuste del poste a altura `y`.
static func radio_fuste(info: Dictionary, y: float) -> float:
	var h := float(info.get("altura", 10.0))
	var li := float(info.get("lado_inf", 0.30))
	var ls := float(info.get("lado_sup", 0.16))
	var t := clampf((y - 0.42) / maxf(0.5, h - 0.97), 0.0, 1.0)
	return lerpf(li, ls, t * t * (3.0 - 2.0 * t))


## Cruceta de acero galvanizado con diagonales de arriostramiento conectadas AL fuste del poste.
static func cruceta(g: G, centro: Vector3, ancho: float, lod: int, acero_pintado := false) -> void:
	var col := Mat.metal(acero_pintado)
	var oscuro := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_METAL)
	var s := ancho * 0.5
	# Perfil L principal (viga horizontal + ala superior en LOD0/1).
	g.caja(centro, Vector3(ancho, 0.09, 0.08), col)
	if lod <= 1:
		g.caja(centro + Vector3(0, 0.055, 0), Vector3(ancho * 0.985, 0.032, 0.065), oscuro)
	# Soportes de extremo para aisladores.
	for sx in [-1.0, 1.0]:
		g.caja(centro + Vector3(sx * (s - 0.04), 0.06, 0), Vector3(0.06, 0.05, 0.08), oscuro)
	# Diagonales de arriostramiento: SIEMPRE conectadas desde la viga hacia el fuste central!
	if lod <= 1:
		for sx in [-1.0, 1.0]:
			var a := centro + Vector3(sx * (s * 0.62), -0.04, 0)
			var b := centro + Vector3(sx * 0.08, -0.44, 0)
			g.prisma_entre(a, b, 0.032, 0.028, col)
		# Placa/abrazadera inferior donde confluyen las diagonales en el poste.
		g.caja(centro + Vector3(0, -0.44, 0), Vector3(0.26, 0.08, 0.24), oscuro)
	# Abrazadera central al poste.
	g.caja(centro, Vector3(0.28, 0.13, 0.26), oscuro)


## Aislador de pin/campana para cruceta con reduccion real de segmentos por LOD.
static func aislador(g: G, pos: Vector3, escala := 1.0, viejo := false, lod := 0) -> float:
	var col := Mat.ceramica(viejo)
	var lados := 8 if lod == 0 else (6 if lod == 1 else 5)
	var perfil: Array
	if lod == 0:
		perfil = [
			Vector2(0.026 * escala, 0.0),
			Vector2(0.034 * escala, 0.02 * escala),
			Vector2(0.058 * escala, 0.06 * escala),
			Vector2(0.042 * escala, 0.08 * escala),
			Vector2(0.060 * escala, 0.14 * escala),
			Vector2(0.038 * escala, 0.19 * escala),
			Vector2(0.0, 0.215 * escala)]
	elif lod == 1:
		perfil = [
			Vector2(0.030 * escala, 0.0),
			Vector2(0.056 * escala, 0.07 * escala),
			Vector2(0.052 * escala, 0.15 * escala),
			Vector2(0.0, 0.21 * escala)]
	else:
		perfil = [
			Vector2(0.036 * escala, 0.0),
			Vector2(0.052 * escala, 0.12 * escala),
			Vector2(0.0, 0.20 * escala)]
	g.lathe(pos, perfil, lados, col)
	if lod == 0:
		g.cilindro_eje(pos + Vector3(0, 0.195 * escala, 0), Vector3.UP, 0.009 * escala, 0.045 * escala, 5, Mat.metal())
	return 0.215 * escala


## Retenida (cable estai) conectada fisicamente a un collar en el poste y a un muerto de hormigon en el suelo.
static func retenida(g: G, y_collar: float, r_poste: float, destino_suelo: Vector3, lod: int) -> void:
	var acero := Mat.metal()
	var osc := Mat.col(Mat.ACERO_OSCURO, Mat.FAMILIA_ESTRUCTURA)
	var cable_col := Mat.col(Mat.CABLE, Mat.FAMILIA_ESTRUCTURA)
	var dir_h := Vector3(destino_suelo.x, 0.0, destino_suelo.z)
	if dir_h.length_squared() < 1e-4:
		dir_h = Vector3.RIGHT
	dir_h = dir_h.normalized()
	# Collar metalico abrazando el fuste del poste.
	g.caja(Vector3(0, y_collar, 0), Vector3(r_poste * 2.15, 0.08, r_poste * 2.15), osc)
	var inicio := dir_h * (r_poste * 1.05) + Vector3(0, y_collar, 0)
	var fin := Vector3(destino_suelo.x, 0.10, destino_suelo.z)
	# Muerto / dado de anclaje de hormigon asentado en Y=0.
	g.caja_lod(Vector3(destino_suelo.x, 0.09, destino_suelo.z), Vector3(0.30, 0.18, 0.30), 0.02, Mat.col(Mat.HORMIGON_BASE, Mat.FAMILIA_HORMIGON), lod)
	g.prisma_entre(Vector3(destino_suelo.x, 0.14, destino_suelo.z), fin + (inicio - fin).normalized() * 0.22, 0.028, 0.028, acero)
	# Cable tensado recto/minima flecha entre collar y anclaje.
	if lod == 0:
		g.tubo(G.catenaria(inicio, fin, 0.04, 6), 0.013, 5, cable_col)
		# Aislador tensor (nuez de porcelana) a ~1/3 desde el poste.
		var p_nuez := inicio.lerp(fin, 0.28)
		var dir_c := (fin - inicio).normalized()
		g.cilindro_eje(p_nuez - dir_c * 0.07, dir_c, 0.036, 0.14, 6, Mat.ceramica(true))
	elif lod == 1:
		g.prisma_entre(inicio, fin, 0.024, 0.024, cable_col)


static func perno(g: G, pos: Vector3, dir: Vector3, largo := 0.05, radio := 0.014) -> void:
	g.tornillo(pos, dir, radio, largo, Mat.metal())


static func abrazadera(g: G, pos: Vector3, ancho_fuste: float, color: Color) -> void:
	g.caja(pos, Vector3(ancho_fuste * 1.9, 0.06, ancho_fuste * 1.9), color)
	for sx in [-1.0, 1.0]:
		g.caja(pos + Vector3(sx * ancho_fuste * 0.72, 0.02, 0), Vector3(0.03, 0.10, ancho_fuste * 1.15), color)
