extends RefCounted
## Constructor de mallas procedurales para infraestructura urbana (D3).
## Misma convencion que rendering/geometria.gd: coordenadas en metros,
## una superficie ArrayMesh con COLOR por vertice. El alfa del color
## selecciona la familia de material en arquitectura.gdshader
## (int(round(a*10))): 1 madera, 4 zinc, 6 vidrio, 7 hormigon, 8 metal, 9 estuco.
## Delante del modelo: -Z. Apoyo en Y=0.
## Todas las primitivas garantizan normales unitarias hacia afuera y winding coherente.

const FAMILIA_MADERA := 0.1
const FAMILIA_ZINC := 0.4
const FAMILIA_VIDRIO := 0.6
const FAMILIA_HORMIGON := 0.7
const FAMILIA_METAL := 0.8
const FAMILIA_ESTRUCTURA := 0.9

var puntos := PackedVector3Array()
var tonos := PackedColorArray()
var normales := PackedVector3Array()
var uv := PackedVector2Array()
var indices := PackedInt32Array()


func _vertice(p: Vector3, n: Vector3, c: Color) -> int:
	puntos.append(p)
	normales.append(n)
	tonos.append(c)
	uv.append(Vector2(-1.0, -1.0))
	return puntos.size() - 1


func _tri(a: int, b: int, c: int) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)


## Quad con normales planas. `a,b,c,d` en orden alrededor del perimetro.
## Convencion: (c-a).cross(b-a) apunta hacia afuera (coherente con rendering/geometria.gd).
func cara(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var i0 := _vertice(a, n, color)
	var i1 := _vertice(b, n, color)
	var i2 := _vertice(c, n, color)
	var i3 := _vertice(d, n, color)
	_tri(i0, i1, i2)
	_tri(i0, i2, i3)


## Quad orientado garantizando que su normal coincida con `normal_deseada`.
func cara_orientada(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, normal_deseada: Vector3) -> void:
	var nd := normal_deseada.normalized() if normal_deseada.length_squared() > 1e-12 else Vector3.UP
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	if n.dot(nd) >= 0.0:
		var i0 := _vertice(a, nd, color)
		var i1 := _vertice(b, nd, color)
		var i2 := _vertice(c, nd, color)
		var i3 := _vertice(d, nd, color)
		_tri(i0, i1, i2)
		_tri(i0, i2, i3)
	else:
		var i0 := _vertice(a, nd, color)
		var i1 := _vertice(d, nd, color)
		var i2 := _vertice(c, nd, color)
		var i3 := _vertice(b, nd, color)
		_tri(i0, i1, i2)
		_tri(i0, i2, i3)


## Triangulo orientado garantizando que su normal coincida con `normal_deseada`.
func tri_orientado(a: Vector3, b: Vector3, c: Vector3, color: Color, normal_deseada: Vector3) -> void:
	var nd := normal_deseada.normalized() if normal_deseada.length_squared() > 1e-12 else Vector3.UP
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	var i0 := _vertice(a, nd, color)
	if n.dot(nd) >= 0.0:
		var i1 := _vertice(b, nd, color)
		var i2 := _vertice(c, nd, color)
		_tri(i0, i1, i2)
	else:
		var i1 := _vertice(c, nd, color)
		var i2 := _vertice(b, nd, color)
		_tri(i0, i1, i2)


## Caja axis-aligned centrada en `centro` con las 6 normales hacia afuera.
func caja(centro: Vector3, tam: Vector3, color: Color) -> void:
	var hx := Vector3.RIGHT * tam.x * 0.5
	var hy := Vector3.UP * tam.y * 0.5
	var hz := Vector3.BACK * tam.z * 0.5
	# +Y / -Y
	cara_orientada(centro - hx + hy - hz, centro + hx + hy - hz, centro + hx + hy + hz, centro - hx + hy + hz, color, Vector3.UP)
	cara_orientada(centro - hx - hy + hz, centro + hx - hy + hz, centro + hx - hy - hz, centro - hx - hy - hz, color, Vector3.DOWN)
	# +X / -X
	cara_orientada(centro + hx - hy - hz, centro + hx + hy - hz, centro + hx + hy + hz, centro + hx - hy + hz, color, Vector3.RIGHT)
	cara_orientada(centro - hx - hy + hz, centro - hx + hy + hz, centro - hx + hy - hz, centro - hx - hy - hz, color, Vector3.LEFT)
	# +Z / -Z
	cara_orientada(centro - hx - hy + hz, centro - hx + hy + hz, centro + hx + hy + hz, centro + hx - hy + hz, color, Vector3.BACK)
	cara_orientada(centro + hx - hy - hz, centro + hx + hy - hz, centro - hx + hy - hz, centro - hx - hy - hz, color, Vector3.FORWARD)


## Caja orientada por cualquier Basis ortonormal con normales hacia afuera.
func caja_orientada(centro: Vector3, tam: Vector3, basis: Basis, color: Color) -> void:
	var bx := basis.x.normalized()
	var by := basis.y.normalized()
	var bz := basis.z.normalized()
	var hx := bx * tam.x * 0.5
	var hy := by * tam.y * 0.5
	var hz := bz * tam.z * 0.5
	cara_orientada(centro - hx + hy - hz, centro + hx + hy - hz, centro + hx + hy + hz, centro - hx + hy + hz, color, by)
	cara_orientada(centro - hx - hy + hz, centro + hx - hy + hz, centro + hx - hy - hz, centro - hx - hy - hz, color, -by)
	cara_orientada(centro + hx - hy - hz, centro + hx + hy - hz, centro + hx + hy + hz, centro + hx - hy + hz, color, bx)
	cara_orientada(centro - hx - hy + hz, centro - hx + hy + hz, centro - hx + hy - hz, centro - hx - hy - hz, color, -bx)
	cara_orientada(centro - hx - hy + hz, centro - hx + hy + hz, centro + hx + hy + hz, centro + hx - hy + hz, color, bz)
	cara_orientada(centro + hx - hy - hz, centro + hx + hy - hz, centro - hx + hy - hz, centro - hx - hy - hz, color, -bz)


## Caja con bisel en LOD0 y caja simple en LOD1/2 para reduccion real de triangulos.
func caja_lod(centro: Vector3, tam: Vector3, bisel: float, color: Color, lod: int) -> void:
	if lod == 0 and bisel > 0.002:
		caja_biselada(centro, tam, bisel, color)
	else:
		caja(centro, tam, color)


## Prisma rectangular solido alineado entre `a` y `b`, de seccion `ancho` x `alto`.
func prisma_entre(a: Vector3, b: Vector3, ancho: float, alto: float, color: Color) -> void:
	var d := b - a
	var largo := d.length()
	if largo < 1e-4:
		return
	var z_ax := d / largo
	var ref := Vector3.UP if absf(z_ax.y) < 0.92 else Vector3.RIGHT
	var x_ax := ref.cross(z_ax).normalized()
	var y_ax := z_ax.cross(x_ax).normalized()
	caja_orientada((a + b) * 0.5, Vector3(ancho, alto, largo), Basis(x_ax, y_ax, z_ax), color)


## Extruye un poligono cerrado 2D (Vector2(z, y)) a lo largo del eje X entre x0 y x1.
## Soporta perfiles no convexos (barrera New Jersey, Tipo F, etc.) con tapas trianguladas.
func extruir_perfil_x(perfil_zy: Array, x0: float, x1: float, color: Color,
		tapar := true, color_tapa := Color(-1.0, 0.0, 0.0, 0.0)) -> void:
	var n := perfil_zy.size()
	if n < 3 or absf(x1 - x0) < 1e-4:
		return
	var xa := minf(x0, x1)
	var xb := maxf(x0, x1)
	# Calcular area firmada para orientar normales laterales hacia afuera.
	var area2 := 0.0
	for i in n:
		var p: Vector2 = perfil_zy[i]
		var q: Vector2 = perfil_zy[(i + 1) % n]
		area2 += p.x * q.y - q.x * p.y
	var sgn := 1.0 if area2 >= 0.0 else -1.0
	# Lados extruidos.
	for i in n:
		var p: Vector2 = perfil_zy[i]
		var q: Vector2 = perfil_zy[(i + 1) % n]
		var dz := q.x - p.x
		var dy := q.y - p.y
		if dz * dz + dy * dy < 1e-10:
			continue
		# Para poligono CCW en (z, y), la normal exterior de (dz, dy) es (dy, -dz).
		var n_out := Vector3(0.0, -dz * sgn, dy * sgn).normalized()
		var a := Vector3(xa, p.y, p.x)
		var b := Vector3(xb, p.y, p.x)
		var c := Vector3(xb, q.y, q.x)
		var d := Vector3(xa, q.y, q.x)
		cara_orientada(a, b, c, d, color, n_out)
	if tapar:
		var ct := color if color_tapa.r < 0.0 else color_tapa
		var poly := PackedVector2Array()
		for p: Vector2 in perfil_zy:
			poly.append(p)
		var tris := Geometry2D.triangulate_polygon(poly)
		for ti in range(0, tris.size(), 3):
			var p0: Vector2 = poly[tris[ti]]
			var p1: Vector2 = poly[tris[ti + 1]]
			var p2: Vector2 = poly[tris[ti + 2]]
			tri_orientado(Vector3(xa, p0.y, p0.x), Vector3(xa, p1.y, p1.x), Vector3(xa, p2.y, p2.x), ct, Vector3.LEFT)
			tri_orientado(Vector3(xb, p0.y, p0.x), Vector3(xb, p1.y, p1.x), Vector3(xb, p2.y, p2.x), ct, Vector3.RIGHT)


## Extruye una lamina abierta 2D (Vector2(z, y)) con espesor real a lo largo de X (ideal para W-beam).
func extruir_tira_x(perfil_zy: Array, x0: float, x1: float, espesor: float, color: Color) -> void:
	var n := perfil_zy.size()
	if n < 2 or absf(x1 - x0) < 1e-4:
		return
	var poly := []
	var half := espesor * 0.5
	# Borde frontal (desplazado +normal en z,y).
	for i in n:
		var p_prev: Vector2 = perfil_zy[maxi(0, i - 1)]
		var p_next: Vector2 = perfil_zy[mini(n - 1, i + 1)]
		var t := (p_next - p_prev).normalized()
		var n2 := Vector2(-t.y, t.x)
		var cur: Vector2 = perfil_zy[i]
		poly.append(cur + n2 * half)
	# Borde posterior de vuelta.
	for i in range(n - 1, -1, -1):
		var p_prev: Vector2 = perfil_zy[maxi(0, i - 1)]
		var p_next: Vector2 = perfil_zy[mini(n - 1, i + 1)]
		var t := (p_next - p_prev).normalized()
		var n2 := Vector2(-t.y, t.x)
		var cur: Vector2 = perfil_zy[i]
		poly.append(cur - n2 * half)
	extruir_perfil_x(poly, x0, x1, color, true)


## Caja con aristas biseladas uniformes.
func caja_biselada(centro: Vector3, tam: Vector3, bisel: float, color: Color) -> void:
	var b := minf(bisel, minf(tam.x, minf(tam.y, tam.z)) * 0.45)
	var c := centro
	var e := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var h := [tam.x * 0.5, tam.y * 0.5, tam.z * 0.5]
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		for s in [-1.0, 1.0]:
			var n: Vector3 = e[a] * s
			var hu: float = h[u] - b
			var hv: float = h[v] - b
			var q := []
			for su in [-1.0, 1.0]:
				for sv in [-1.0, 1.0]:
					q.append(c + e[a] * (s * h[a]) + e[u] * (su * hu) + e[v] * (sv * hv))
			var orden := _orden_cara(q, n)
			cara_orientada(orden[0], orden[1], orden[2], orden[3], color, n)
	for par in [[0, 1], [0, 2], [1, 2]]:
		var a: int = par[0]
		var bb: int = par[1]
		var ax := 3 - a - bb
		for sa in [-1.0, 1.0]:
			for sb in [-1.0, 1.0]:
				var p_inf1: Vector3 = c + e[a] * (sa * h[a]) + e[bb] * (sb * (h[bb] - b)) + e[ax] * (-(h[ax] - b))
				var p_inf2: Vector3 = c + e[a] * (sa * h[a]) + e[bb] * (sb * (h[bb] - b)) + e[ax] * (h[ax] - b)
				var p_sup1: Vector3 = c + e[a] * (sa * (h[a] - b)) + e[bb] * (sb * h[bb]) + e[ax] * (-(h[ax] - b))
				var p_sup2: Vector3 = c + e[a] * (sa * (h[a] - b)) + e[bb] * (sb * h[bb]) + e[ax] * (h[ax] - b)
				cara_orientada(p_inf1, p_inf2, p_sup2, p_sup1, color, (e[a] * sa + e[bb] * sb).normalized())
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var t1 := c + Vector3(sx * (h[0] - b), sy * h[1], sz * (h[2] - b))
				var t2 := c + Vector3(sx * (h[0] - b), sy * (h[1] - b), sz * h[2])
				var t3 := c + Vector3(sx * h[0], sy * (h[1] - b), sz * (h[2] - b))
				tri_orientado(t1, t2, t3, color, Vector3(sx, sy, sz).normalized())


func _orden_cara(pts: Array, n: Vector3) -> Array:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	pts.sort_custom(func(p, q):
		var ap: Vector3 = p - c
		var aq: Vector3 = q - c
		return atan2(ap.dot(v), ap.dot(u)) < atan2(aq.dot(v), aq.dot(u)))
	return pts


## Superficie de revolucion alrededor del eje Y que pasa por `centro`.
## `perfil`: Array[Vector2] con (radio, altura_local). Normales siempre hacia afuera.
func lathe(centro: Vector3, perfil: Array, lados: int, color: Color, giro := 0.0) -> void:
	var filas := perfil.size()
	if filas < 2 or lados < 3:
		return
	var y_ini: float = (perfil[0] as Vector2).y
	var y_fin: float = (perfil[filas - 1] as Vector2).y
	var sgn := 1.0 if y_fin >= y_ini else -1.0
	var anillo_prev := []
	for fi in filas:
		var pr: Vector2 = perfil[fi]
		var pf: Vector2 = perfil[maxi(0, fi - 1)]
		var pn: Vector2 = perfil[mini(filas - 1, fi + 1)]
		var dp := pn - pf
		var anillo := []
		for li in lados:
			var ang := giro + TAU * float(li) / float(lados)
			var p := centro + Vector3(cos(ang) * pr.x, pr.y, sin(ang) * pr.x)
			var n2 := Vector2(dp.y * sgn, -dp.x * sgn)
			if n2.length_squared() < 1e-10:
				n2 = Vector2(1.0, 0.0)
			n2 = n2.normalized()
			var n := Vector3(cos(ang) * n2.x, n2.y, sin(ang) * n2.x).normalized()
			anillo.append(_vertice(p, n, color))
		if fi > 0:
			var pr_a: Vector2 = perfil[fi - 1]
			var pr_b: Vector2 = perfil[fi]
			if pr_a.x > 1e-5 or pr_b.x > 1e-5:
				for li in lados:
					var lj := (li + 1) % lados
					if pr_a.x > 1e-5 and pr_b.x > 1e-5:
						_tri(anillo_prev[li], anillo[li], anillo[lj])
						_tri(anillo_prev[li], anillo[lj], anillo_prev[lj])
					elif pr_a.x <= 1e-5:
						_tri(anillo_prev[li], anillo[li], anillo[lj])
					else:
						_tri(anillo_prev[li], anillo[li], anillo_prev[lj])
		anillo_prev = anillo


## Tapa plana circular en `centro` con normal `n`, radio `r`.
func tapa_circular(centro: Vector3, normal: Vector3, r: float, lados: int, color: Color) -> void:
	if r <= 1e-5 or lados < 3:
		return
	var n := normal.normalized()
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var t := n.cross(up).normalized()
	var b := n.cross(t).normalized()
	for i in lados:
		var a0 := TAU * float(i) / float(lados)
		var a1 := TAU * float(i + 1) / float(lados)
		var p0 := centro + t * cos(a0) * r + b * sin(a0) * r
		var p1 := centro + t * cos(a1) * r + b * sin(a1) * r
		tri_orientado(centro, p0, p1, color, n)


## Tubo de seccion circular a lo largo de una polilinea 3D con transporte paralelo.
func tubo(ruta: PackedVector3Array, radio: float, lados: int, color: Color,
		radios: Array = [], cerrado := false) -> void:
	var n := ruta.size()
	if n < 2 or lados < 3:
		return
	var tangentes := []
	for i in n:
		var a: Vector3 = ruta[maxi(0, i - 1)]
		var b: Vector3 = ruta[mini(n - 1, i + 1)]
		var t := b - a
		tangentes.append(t.normalized() if t.length_squared() > 1e-10 else Vector3.FORWARD)
	var up := Vector3.UP
	if absf((tangentes[0] as Vector3).dot(up)) > 0.93:
		up = Vector3.RIGHT
	var normales_t := []
	var n0 := (up - (tangentes[0] as Vector3) * up.dot(tangentes[0])).normalized()
	normales_t.append(n0)
	for i in range(1, n):
		var t1: Vector3 = tangentes[i]
		var nn: Vector3 = normales_t[i - 1]
		var r_v := nn - t1 * nn.dot(t1)
		normales_t.append(r_v.normalized() if r_v.length_squared() > 1e-10 else nn)
	var anillos := []
	for i in n:
		var ii := i % n
		var t: Vector3 = tangentes[ii]
		var nn: Vector3 = normales_t[ii]
		var bb := t.cross(nn).normalized()
		var r := float(radios[ii]) if not radios.is_empty() else radio
		var anillo := []
		for li in lados:
			var ang := TAU * float(li) / float(lados)
			var dir := nn * cos(ang) + bb * sin(ang)
			anillo.append(_vertice(ruta[ii] + dir * r, dir.normalized(), color))
		anillos.append(anillo)
	var segmentos := n if cerrado else n - 1
	for i in segmentos:
		var a0: Array = anillos[i]
		var a1: Array = anillos[(i + 1) % n]
		for li in lados:
			var lj := (li + 1) % lados
			_tri(a0[li], a1[li], a1[lj])
			_tri(a0[li], a1[lj], a0[lj])
	if not cerrado:
		for extremo in [0, n - 1]:
			var t: Vector3 = tangentes[extremo]
			var r := float(radios[extremo]) if not radios.is_empty() else radio
			tapa_circular(ruta[extremo], -t if extremo == 0 else t, r, lados, color)


## Disco/placa circular perpendicular a `eje` con grosor `grosor`.
func disco(centro: Vector3, eje: Vector3, radio: float, grosor: float, lados: int, color: Color) -> void:
	if radio <= 1e-5 or lados < 3:
		return
	var t := eje.normalized()
	var up := Vector3.UP if absf(t.y) < 0.93 else Vector3.RIGHT
	var u := up.cross(t).normalized()
	var v := t.cross(u).normalized()
	var media := grosor * 0.5
	for i in lados:
		var a0 := TAU * float(i) / float(lados)
		var a1 := TAU * float(i + 1) / float(lados)
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var n := (d0 + d1).normalized()
		cara_orientada(centro - t * media + d0 * radio, centro - t * media + d1 * radio,
			centro + t * media + d1 * radio, centro + t * media + d0 * radio, color, n)
	for s in [-1.0, 1.0]:
		tapa_circular(centro + t * (media * s), t * s, radio, lados, color)


## Tornillo/perno hexagonal con cabeza y arandela, eje a lo largo de `dir`.
func tornillo(centro: Vector3, dir: Vector3, radio: float, largo: float, color: Color) -> void:
	var t := dir.normalized()
	var up := Vector3.UP if absf(t.y) < 0.93 else Vector3.RIGHT
	var u := up.cross(t).normalized()
	var v := t.cross(u).normalized()
	var base := centro
	var tope := centro + t * largo
	var pasos := []
	for k in 6:
		var ang := TAU * float(k) / 6.0 + PI / 6.0
		pasos.append(u * cos(ang) * radio + v * sin(ang) * radio)
	for i in 6:
		var j := (i + 1) % 6
		var n_side: Vector3 = (pasos[i] + pasos[j]).normalized()
		cara_orientada(base + pasos[i], base + pasos[j], tope + pasos[j], tope + pasos[i], color, n_side)
		tri_orientado(tope, tope + pasos[i], tope + pasos[j], color, t)
		tri_orientado(base, base + pasos[j], base + pasos[i], color, -t)
	cilindro_eje(centro - t * (radio * 0.35), t, radio * 1.5, radio * 0.35, 6, color)


## Cilindro entre `a` y `a + eje*largo` con tapas y normales hacia afuera.
func cilindro_eje(a: Vector3, eje: Vector3, radio: float, largo: float, lados: int, color: Color) -> void:
	if radio <= 1e-5 or absf(largo) <= 1e-5 or lados < 3:
		return
	var t := eje.normalized()
	var up := Vector3.UP if absf(t.y) < 0.93 else Vector3.RIGHT
	var u := up.cross(t).normalized()
	var v := t.cross(u).normalized()
	var base := a
	var tope := a + t * largo
	for i in lados:
		var a0 := TAU * float(i) / float(lados)
		var a1 := TAU * float(i + 1) / float(lados)
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var n := (d0 + d1).normalized()
		var p00 := base + d0 * radio
		var p10 := base + d1 * radio
		var p11 := tope + d1 * radio
		var p01 := tope + d0 * radio
		cara_orientada(p00, p10, p11, p01, color, n)
	tapa_circular(base, -t if largo >= 0.0 else t, radio, lados, color)
	tapa_circular(tope, t if largo >= 0.0 else -t, radio, lados, color)


## Curva de Bezier cubica muestreada.
static func bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, pasos: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in pasos + 1:
		var t := float(i) / float(pasos)
		var u := 1.0 - t
		pts.append(u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3)
	return pts


## Catmull-Rom suavizada entre puntos de control.
static func catmull(pts: Array, pasos_por_tramo := 8) -> PackedVector3Array:
	var salida := PackedVector3Array()
	if pts.size() < 2:
		return salida
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(0, i - 1)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(pts.size() - 1, i + 2)]
		for j in pasos_por_tramo:
			var t := float(j) / float(pasos_por_tramo)
			var t2 := t * t
			var t3 := t2 * t
			salida.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	salida.append(pts[pts.size() - 1])
	return salida


## Catenaria entre dos puntos con flecha `sag`.
static func catenaria(a: Vector3, b: Vector3, sag: float, pasos := 10) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in pasos + 1:
		var t := float(i) / float(pasos)
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		pts.append(p)
	return pts


func malla() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if puntos.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = puntos
	arrays[Mesh.ARRAY_COLOR] = tonos
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func num_triangulos() -> int:
	return indices.size() / 3


func vaciar() -> void:
	puntos.clear()
	tonos.clear()
	normales.clear()
	uv.clear()
	indices.clear()
