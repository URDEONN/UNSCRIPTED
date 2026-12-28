extends RefCounted
## Constructor geométrico procedural exclusivo de vehículos V2 (estilo pixel-art 3D estilizado).
## No modifica rendering/geometria.gd compartido.
## Convención: morro en -Z, apoyo de ruedas en Y = 0, lado derecho en +X.
## Winding CW saliente de Godot: normal = (c - a).cross(b - a).
## Produce:
##   - malla() -> ArrayMesh opaco de EXACTAMENTE 1 superficie (compatible con chapa.gdshader).
##   - malla_cristal() -> ArrayMesh translúcido opcional (LOD0) de 1 superficie (vidrio_vehiculo.gdshader).
## Bandas alfa para chapa.gdshader:
##   0.08 freno/posición | 0.20 intermitente/reflector/baliza | 0.29 faro delantero
##   0.40 reversa        | 0.50 cristal opaco (LOD1/2)       | 0.58 cromo/aleación/disco/escape
##   0.65 matrícula      | 0.70..0.89 pintura variable/fija  | 0.92 plástico/moldura/interior
##   0.97 caucho

# Superficie opaca principal
var _pts := PackedVector3Array()
var _nrm := PackedVector3Array()
var _col := PackedColorArray()
var _uv := PackedVector2Array()
var _idx := PackedInt32Array()

# Superficie de cristal translúcido opcional (solo LOD0)
var _g_pts := PackedVector3Array()
var _g_nrm := PackedVector3Array()
var _g_col := PackedColorArray()
var _g_uv := PackedVector2Array()
var _g_idx := PackedInt32Array()

# Estado UV actual para ruedas o matrículas
var _uv_fijo := Vector2(-2.0, 0.0)
var _usar_uv_fijo := false
var en_cristal_separado := false


func fijar_uv(uv: Vector2) -> void:
	_uv_fijo = uv
	_usar_uv_fijo = true


func limpiar_uv() -> void:
	_usar_uv_fijo = false


func inicio_vertices() -> int:
	return _pts.size()


func etiquetar_rueda(desde: int, centro: Vector3, delantera: bool) -> void:
	var tag := Vector2((6.0 if delantera else 4.0) + centro.y, centro.z)
	for i in range(desde, _pts.size()):
		_uv[i] = tag


func contar_triangulos() -> int:
	return _idx.size() / 3


func contar_triangulos_cristal() -> int:
	return _g_idx.size() / 3


func _agregar_tri_buf(a: Vector3, b: Vector3, c: Vector3, color: Color, hint: Vector3, a_cristal: bool, ua := Vector2(-2.0, 0.0), ub := Vector2(-2.0, 0.0), uc := Vector2(-2.0, 0.0)) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	if hint.length_squared() > 1e-6 and n.dot(hint) < 0.0:
		var tmp := b
		b = c
		c = tmp
		var tu := ub
		ub = uc
		uc = tu
		n = -n
	n = n.normalized()
	if _usar_uv_fijo:
		ua = _uv_fijo
		ub = _uv_fijo
		uc = _uv_fijo
	if a_cristal:
		var i := _g_pts.size()
		_g_pts.append(a); _g_pts.append(b); _g_pts.append(c)
		_g_nrm.append(n); _g_nrm.append(n); _g_nrm.append(n)
		_g_col.append(color); _g_col.append(color); _g_col.append(color)
		_g_uv.append(ua); _g_uv.append(ub); _g_uv.append(uc)
		_g_idx.append(i); _g_idx.append(i + 1); _g_idx.append(i + 2)
	else:
		var i := _pts.size()
		_pts.append(a); _pts.append(b); _pts.append(c)
		_nrm.append(n); _nrm.append(n); _nrm.append(n)
		_col.append(color); _col.append(color); _col.append(color)
		_uv.append(ua); _uv.append(ub); _uv.append(uc)
		_idx.append(i); _idx.append(i + 1); _idx.append(i + 2)


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, hint := Vector3.ZERO) -> void:
	_agregar_tri_buf(a, b, c, color, hint, false)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, hint := Vector3.ZERO) -> void:
	var c_hint := hint
	if c_hint.length_squared() < 1e-6:
		c_hint = (c - a).cross(b - a)
	_agregar_tri_buf(a, b, c, color, c_hint, false)
	_agregar_tri_buf(a, c, d, color, c_hint, false)


## Quad con UV explícito (p. ej. matrículas con UV en [2..3, 0..1]).
func quad_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, hint: Vector3, u0 := Vector2(2.0, 0.0), u1 := Vector2(3.0, 0.0), u2 := Vector2(3.0, 1.0), u3 := Vector2(2.0, 1.0)) -> void:
	_agregar_tri_buf(a, b, c, color, hint, false, u0, u1, u2)
	_agregar_tri_buf(a, c, d, color, hint, false, u0, u2, u3)


## Quad de vidrio: si en_cristal_separado es true (LOD0), va a la malla translúcida.
func quad_vidrio(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, hint: Vector3) -> void:
	var c_hint := hint
	if c_hint.length_squared() < 1e-6:
		c_hint = (c - a).cross(b - a)
	if en_cristal_separado:
		_agregar_tri_buf(a, b, c, color, c_hint, true)
		_agregar_tri_buf(a, c, d, color, c_hint, true)
	else:
		_agregar_tri_buf(a, b, c, color, c_hint, false)
		_agregar_tri_buf(a, c, d, color, c_hint, false)


func caja_xf(xf: Transform3D, tam: Vector3, color: Color) -> void:
	var h := tam * 0.5
	var p000 := xf * Vector3(-h.x, -h.y, -h.z)
	var p100 := xf * Vector3(h.x, -h.y, -h.z)
	var p110 := xf * Vector3(h.x, h.y, -h.z)
	var p010 := xf * Vector3(-h.x, h.y, -h.z)
	var p001 := xf * Vector3(-h.x, -h.y, h.z)
	var p101 := xf * Vector3(h.x, -h.y, h.z)
	var p111 := xf * Vector3(h.x, h.y, h.z)
	var p011 := xf * Vector3(-h.x, h.y, h.z)
	var bx := xf.basis
	quad(p000, p010, p110, p100, color, -bx.z)
	quad(p101, p111, p011, p001, color, bx.z)
	quad(p001, p011, p010, p000, color, -bx.x)
	quad(p100, p110, p111, p101, color, bx.x)
	quad(p010, p011, p111, p110, color, bx.y)
	quad(p001, p000, p100, p101, color, -bx.y)


func caja(centro: Vector3, tam: Vector3, color: Color) -> void:
	caja_xf(Transform3D(Basis.IDENTITY, centro), tam, color)


func caja_rot(centro: Vector3, tam: Vector3, rot_euler: Vector3, color: Color) -> void:
	caja_xf(Transform3D(Basis.from_euler(rot_euler), centro), tam, color)


func caja_ab(a: Vector3, b: Vector3, ancho_x: float, grosor_n: float, color: Color, up_hint := Vector3.UP) -> void:
	var dir := b - a
	var largo := dir.length()
	if largo < 1e-5:
		return
	var z_axis := dir / largo
	var x_axis := up_hint.cross(z_axis)
	if x_axis.length_squared() < 1e-5:
		x_axis = Vector3.RIGHT.cross(z_axis)
	x_axis = x_axis.normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	caja_xf(Transform3D(Basis(x_axis, y_axis, z_axis), (a + b) * 0.5), Vector3(ancho_x, grosor_n, largo), color)


## Prisma lateral extruido en X desde un cuadrilátero en (Z, Y).
func prisma_perfil_x(x0: float, x1: float, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	var xa := minf(x0, x1)
	var xb := maxf(x0, x1)
	var l0 := Vector3(xa, a.y, a.x)
	var l1 := Vector3(xa, b.y, b.x)
	var l2 := Vector3(xa, c.y, c.x)
	var l3 := Vector3(xa, d.y, d.x)
	var r0 := Vector3(xb, a.y, a.x)
	var r1 := Vector3(xb, b.y, b.x)
	var r2 := Vector3(xb, c.y, c.x)
	var r3 := Vector3(xb, d.y, d.x)
	var cen := (a + b + c + d) * 0.25
	quad(l0, l1, l2, l3, color, Vector3.LEFT)
	quad(r0, r1, r2, r3, color, Vector3.RIGHT)
	var segs := [[a, b, l0, l1, r1, r0], [b, c, l1, l2, r2, r1], [c, d, l2, l3, r3, r2], [d, a, l3, l0, r0, r3]]
	for s: Array in segs:
		var m: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) * 0.5 - cen
		quad(s[2], s[3], s[4], s[5], color, Vector3(0.0, m.y, m.x))


## Extrusión en X de un polígono convexo/cerrado de N vértices en (Z, Y).
## Muy útil para carrocerías con biseles, capós inclinados, portones y parachoques esculpidos.
func extruir_perfil_x(x0: float, x1: float, pts: PackedVector2Array, color: Color, color_tapa_lat := Color(-1, 0, 0, 0)) -> void:
	var n := pts.size()
	if n < 3:
		return
	var xa := minf(x0, x1)
	var xb := maxf(x0, x1)
	var col_lat := color if color_tapa_lat.r < 0.0 else color_tapa_lat
	var cen := Vector2.ZERO
	for p: Vector2 in pts:
		cen += p
	cen /= float(n)
	var tris := Geometry2D.triangulate_polygon(pts)
	for ti in range(0, tris.size(), 3):
		var p0: Vector2 = pts[tris[ti]]
		var p1: Vector2 = pts[tris[ti + 1]]
		var p2: Vector2 = pts[tris[ti + 2]]
		_agregar_tri_buf(Vector3(xa, p0.y, p0.x), Vector3(xa, p1.y, p1.x), Vector3(xa, p2.y, p2.x), col_lat, Vector3.LEFT, false)
		_agregar_tri_buf(Vector3(xb, p0.y, p0.x), Vector3(xb, p2.y, p2.x), Vector3(xb, p1.y, p1.x), col_lat, Vector3.RIGHT, false)
	for i in n:
		var j := (i + 1) % n
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[j]
		var dir := p1 - p0
		var hint2 := Vector2(dir.y, -dir.x)
		var mid := (p0 + p1) * 0.5 - cen
		if hint2.dot(mid) < 0.0:
			hint2 = -hint2
		quad(
			Vector3(xa, p0.y, p0.x),
			Vector3(xa, p1.y, p1.x),
			Vector3(xb, p1.y, p1.x),
			Vector3(xb, p0.y, p0.x),
			color,
			Vector3(0.0, hint2.y, hint2.x)
		)


## Extruye un anillo de perfil octogonal entre dos secciones (con tapado superior opcional).
func loft_anillos(base: PackedVector3Array, tapa: PackedVector3Array, color: Color, tapar_arriba := true, color_tapa := Color(-1, 0, 0, 0)) -> void:
	var n := base.size()
	if n < 3 or tapa.size() != n:
		return
	var cen_b := Vector3.ZERO
	var cen_t := Vector3.ZERO
	for i in n:
		cen_b += base[i]
		cen_t += tapa[i]
	cen_b /= float(n)
	cen_t /= float(n)
	var cen := (cen_b + cen_t) * 0.5
	for i in n:
		var j := (i + 1) % n
		var mid := (base[i] + base[j] + tapa[i] + tapa[j]) * 0.25 - cen
		quad(base[i], base[j], tapa[j], tapa[i], color, Vector3(mid.x, mid.y, mid.z))
	if tapar_arriba:
		var ct := color if color_tapa.r < 0.0 else color_tapa
		for i in range(1, n - 1):
			tri(tapa[0], tapa[i], tapa[i + 1], ct, Vector3.UP)


## Anillo octogonal redondeado en XZ a altura Y.
static func anillo_xz(w: float, y: float, z0: float, z1: float, r: float) -> PackedVector3Array:
	r = minf(r, minf(w * 0.85, maxf(0.02, (z1 - z0) * 0.45)))
	return PackedVector3Array([
		Vector3(-w + r, y, z0), Vector3(w - r, y, z0), Vector3(w, y, z0 + r),
		Vector3(w, y, z1 - r), Vector3(w - r, y, z1), Vector3(-w + r, y, z1),
		Vector3(-w, y, z1 - r), Vector3(-w, y, z0 + r)
	])


## Pilar cónico ahusado que sigue exactamente la pendiente del vidrio en X, Y y Z.
func pilar_conico(
	b_out_f: Vector3, b_out_r: Vector3, b_in_f: Vector3, b_in_r: Vector3,
	t_out_f: Vector3, t_out_r: Vector3, t_in_f: Vector3, t_in_r: Vector3,
	lado: float,
	color: Color
) -> void:
	var n_out := Vector3(lado, 0.25, 0.0).normalized()
	var n_f := (b_out_f - t_out_f).cross(b_in_f - b_out_f)
	if n_f.length_squared() < 1e-6:
		n_f = Vector3.FORWARD
	var n_r := -n_f
	quad(b_out_f, t_out_f, t_out_r, b_out_r, color, n_out)
	quad(b_in_r, t_in_r, t_in_f, b_in_f, color, -n_out)
	quad(b_in_f, t_in_f, t_out_f, b_out_f, color, n_f)
	quad(b_out_r, t_out_r, t_in_r, b_in_r, color, n_r)


## Cinta / franja lateral con ligero relieve para evitar z-fighting.
func cinta_lateral(x: float, lado: float, z0: float, y0_b: float, y0_t: float, z1: float, y1_b: float, y1_t: float, color: Color, esp := 0.008) -> void:
	var ox := x + lado * esp
	quad(Vector3(ox, y0_b, z0), Vector3(ox, y0_t, z0), Vector3(ox, y1_t, z1), Vector3(ox, y1_b, z1), color, Vector3(lado, 0.0, 0.0))


## Cilindro / cono truncado entre dos puntos arbitrarios.
func cilindro(a: Vector3, b: Vector3, r0: float, r1: float, color: Color, segs := 10, tapar := true) -> void:
	var eje := b - a
	if eje.length_squared() < 1e-8:
		return
	var dir := eje.normalized()
	var ref := Vector3.FORWARD if absf(dir.z) < 0.92 else Vector3.RIGHT
	var u := dir.cross(ref).normalized()
	var v := dir.cross(u).normalized()
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var n_hint := (d0 + d1).normalized()
		if r0 > 1e-4 and r1 > 1e-4:
			quad(a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1, color, n_hint)
		elif r0 > 1e-4:
			tri(a + d0 * r0, a + d1 * r0, b, color, n_hint)
		elif r1 > 1e-4:
			tri(a, b + d1 * r1, b + d0 * r1, color, n_hint)
		if tapar:
			if r0 > 1e-4:
				tri(a, a + d1 * r0, a + d0 * r0, color, -dir)
			if r1 > 1e-4:
				tri(b, b + d0 * r1, b + d1 * r1, color, dir)


## Tubo hueco alineado en Z (para escapes huecos y colas cromadas).
func tubo_z(centro: Vector3, r_ext: float, r_int: float, largo: float, color: Color, segs := 12, inc_y := 0.0) -> void:
	var hz := largo * 0.5
	var p_b := centro + Vector3(0.0, -inc_y, -hz)
	var p_f := centro + Vector3(0.0, inc_y, hz)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := Vector3(cos(a0), sin(a0), 0.0)
		var d1 := Vector3(cos(a1), sin(a1), 0.0)
		var n_r := (d0 + d1).normalized()
		quad(p_b + d0 * r_ext, p_b + d1 * r_ext, p_f + d1 * r_ext, p_f + d0 * r_ext, color, n_r)
		quad(p_b + d1 * r_int, p_b + d0 * r_int, p_f + d0 * r_int, p_f + d1 * r_int, color, -n_r)
		quad(p_f + d0 * r_int, p_f + d1 * r_int, p_f + d1 * r_ext, p_f + d0 * r_ext, color, Vector3.BACK)
		quad(p_b + d1 * r_int, p_b + d0 * r_int, p_b + d0 * r_ext, p_b + d1 * r_ext, color, Vector3.FORWARD)


## Disco sólido alineado en Z (para focos circulares y emblemas).
func disco_z(centro: Vector3, radio: float, grosor: float, color: Color, dir_z := 1.0, segs := 12) -> void:
	var hz := grosor * 0.5
	var cf := centro + Vector3(0.0, 0.0, dir_z * hz)
	var cb := centro - Vector3(0.0, 0.0, dir_z * hz)
	var out_n := Vector3(0.0, 0.0, dir_z)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var o0 := Vector3(cos(a0) * radio, sin(a0) * radio, 0.0)
		var o1 := Vector3(cos(a1) * radio, sin(a1) * radio, 0.0)
		tri(cf, cf + o0, cf + o1, color, out_n)
		tri(cb, cb + o1, cb + o0, color, -out_n)
		quad(cb + o0, cb + o1, cf + o1, cf + o0, color, (o0 + o1).normalized())


## Disco alineado en X (para llantas, cubos y discos de freno).
func disco_x(centro: Vector3, radio: float, grosor: float, color: Color, signo_x := 1.0, segs := 12) -> void:
	var hx := grosor * 0.5
	var cf := centro + Vector3(signo_x * hx, 0.0, 0.0)
	var cb := centro - Vector3(signo_x * hx, 0.0, 0.0)
	var out_n := Vector3(signo_x, 0.0, 0.0)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var o0 := Vector3(0.0, sin(a0) * radio, cos(a0) * radio)
		var o1 := Vector3(0.0, sin(a1) * radio, cos(a1) * radio)
		tri(cf, cf + o0, cf + o1, color, out_n)
		tri(cb, cb + o1, cb + o0, color, -out_n)
		quad(cb + o0, cb + o1, cf + o1, cf + o0, color, (o0 + o1).normalized())


## Paso de rueda ABIERTO con liner interior oscuro y opción de moldura ensanchada (flare).
func arco_rueda_abierto(
	lado: float,
	z_centro: float,
	y_eje: float,
	y_suelo: float,
	y_cintura_f: float,
	y_cintura_r: float,
	x_ext: float,
	x_well: float,
	r_arco: float,
	color_chapa: Color,
	color_liner: Color,
	segs := 8,
	resaltar_moldura := false,
	color_moldura := Color(-1, 0, 0, 0)
) -> void:
	var n_out := Vector3(lado, 0.0, 0.0)
	var z_min := z_centro - r_arco
	var z_max := z_centro + r_arco
	var pts := PackedVector2Array()
	for i in segs + 1:
		var ang := PI * float(i) / float(segs)
		var pz := z_centro - cos(ang) * r_arco
		var py := maxf(y_suelo, y_eje + sin(ang) * r_arco)
		pts.append(Vector2(pz, py))

	var col_m := color_liner if color_moldura.r < 0.0 else color_moldura
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0: Vector2 = pts[i]
		var a1: Vector2 = pts[i + 1]
		var yh0 := lerpf(y_cintura_f, y_cintura_r, t0)
		var yh1 := lerpf(y_cintura_f, y_cintura_r, t1)
		var p0_lo := Vector3(x_ext, a0.y, a0.x)
		var p1_lo := Vector3(x_ext, a1.y, a1.x)
		var p0_hi := Vector3(x_ext, yh0, a0.x)
		var p1_hi := Vector3(x_ext, yh1, a1.x)
		quad(p0_lo, p0_hi, p1_hi, p1_lo, color_chapa, n_out)

		# Liner interior curvado
		var w0 := Vector3(x_well, a0.y, a0.x)
		var w1 := Vector3(x_well, a1.y, a1.x)
		var rad_in := Vector3(0.0, -(a0.y - y_eje), -(a0.x - z_centro)).normalized()
		quad(p0_lo, p1_lo, w1, w0, color_liner, rad_in)

		# Moldura plástica / fender flare opcional
		if resaltar_moldura:
			var dr := 0.055
			var ang0 := PI * t0
			var ang1 := PI * t1
			var m0_out := Vector3(x_ext + lado * 0.042, maxf(y_suelo, y_eje + sin(ang0) * (r_arco + dr)), z_centro - cos(ang0) * (r_arco + dr))
			var m1_out := Vector3(x_ext + lado * 0.042, maxf(y_suelo, y_eje + sin(ang1) * (r_arco + dr)), z_centro - cos(ang1) * (r_arco + dr))
			var m0_lo := Vector3(x_ext + lado * 0.042, a0.y, a0.x)
			var m1_lo := Vector3(x_ext + lado * 0.042, a1.y, a1.x)
			var m0_hi := Vector3(x_ext, m0_out.y, m0_out.z)
			var m1_hi := Vector3(x_ext, m1_out.y, m1_out.z)
			quad(m0_lo, m0_out, m1_out, m1_lo, col_m, n_out)
			quad(m0_out, m0_hi, m1_hi, m1_out, col_m, Vector3(lado * 0.25, sin(ang0), -cos(ang0)).normalized())
			quad(p0_lo, m0_lo, m1_lo, p1_lo, col_m, rad_in)

	# Fondo y tapas del paso de rueda (acotados bajo la línea de capó/cintura para nunca perforar la chapa)
	var y_top := minf(minf(y_cintura_f, y_cintura_r) - 0.08, y_eje + r_arco + 0.02)
	y_top = maxf(y_suelo + 0.12, y_top)
	var y_cap := minf(y_top, y_eje + r_arco * 0.25)
	quad(Vector3(x_well, y_suelo, z_min), Vector3(x_well, y_top, z_min), Vector3(x_well, y_top, z_max), Vector3(x_well, y_suelo, z_max), color_liner, n_out)
	quad(Vector3(x_ext, y_suelo, z_min), Vector3(x_ext, y_cap, z_min), Vector3(x_well, y_cap, z_min), Vector3(x_well, y_suelo, z_min), color_liner, Vector3.BACK)
	quad(Vector3(x_well, y_suelo, z_max), Vector3(x_well, y_cap, z_max), Vector3(x_ext, y_cap, z_max), Vector3(x_ext, y_suelo, z_max), color_liner, Vector3.FORWARD)


func malla() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pts
	arrays[Mesh.ARRAY_NORMAL] = _nrm
	arrays[Mesh.ARRAY_COLOR] = _col
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	if _pts.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func malla_cristal() -> ArrayMesh:
	if _g_pts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _g_pts
	arrays[Mesh.ARRAY_NORMAL] = _g_nrm
	arrays[Mesh.ARRAY_COLOR] = _g_col
	arrays[Mesh.ARRAY_TEX_UV] = _g_uv
	arrays[Mesh.ARRAY_INDEX] = _g_idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
