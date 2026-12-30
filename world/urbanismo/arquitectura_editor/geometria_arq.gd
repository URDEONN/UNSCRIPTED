extends RefCounted
## Generador geométrico paramétrico de viviendas 02E-C (ArrayMesh, sin CSG).
##
## Construye:
## - Parcela, cimientos adaptados a pendientes y escalones de acceso.
## - Paredes con ingletes acotados, subdivisión real por aberturas y colisiones por tramos.
## - Puertas con apertura/cierre y ventanas con vidrio nocturno.
## - Suelos y losas con huecos de escalera / doble altura (división vertical + clip_polygons).
## - Escaleras (recta, en L, en U) con peldaños, descansos y barandas.
## - Techumbres (dos aguas, cuatro aguas, plano, una pendiente) con hastiales y aleros.
## - Superficies y elementos de patio con cierres perimetrales.
## - Modo edición (agrupado por planta) y modo finalizado (malla combinada + LOD exterior).

const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Cercos = preload("res://world/urbanismo/arquitectura_editor/cercos_arq.gd")

const UV_SOLIDO := Vector2(-2.0, 0.0)


class BufferMalla:
	var puntos := PackedVector3Array()
	var colores := PackedColorArray()
	var normales := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	func vacio() -> bool:
		return indices.is_empty()

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, n := Vector3.ZERO, uv0 := UV_SOLIDO, uv1 := UV_SOLIDO, uv2 := UV_SOLIDO) -> void:
		if not (a.is_finite() and b.is_finite() and c.is_finite()):
			return
		var cr := (c - a).cross(b - a)
		if cr.length_squared() < 1e-9:
			return
		var nn := n.normalized() if n.length_squared() > 1e-6 else cr.normalized()
		# En Godot 4 con cull_disabled, el winding frontal es horario desde fuera (cr.dot(nn) > 0).
		# Si el winding apunta en contra de la normal deseada, invertir b/c evita que el shader invierta NORMAL.
		var vb := b
		var vc := c
		var uvb := uv1
		var uvc := uv2
		if cr.dot(nn) < 0.0:
			vb = c
			vc = b
			uvb = uv2
			uvc = uv1
		var base := puntos.size()
		puntos.append(a)
		puntos.append(vb)
		puntos.append(vc)
		colores.append(col)
		colores.append(col)
		colores.append(col)
		normales.append(nn)
		normales.append(nn)
		normales.append(nn)
		uvs.append(uv0)
		uvs.append(uvb)
		uvs.append(uvc)
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n := Vector3.ZERO, uv_base := UV_SOLIDO, uv_es_ventana := false) -> void:
		if not (a.is_finite() and b.is_finite() and c.is_finite() and d.is_finite()):
			return
		var cr := (c - a).cross(b - a)
		if cr.length_squared() < 1e-9:
			return
		var nn := n.normalized() if n.length_squared() > 1e-6 else cr.normalized()
		var p1 := b
		var p2 := c
		var p3 := d
		if cr.dot(nn) < 0.0:
			p1 = d
			p3 = b
		var base := puntos.size()
		puntos.append(a)
		puntos.append(p1)
		puntos.append(p2)
		puntos.append(p3)
		for _k in 4:
			colores.append(col)
			normales.append(nn)
		if uv_es_ventana:
			# UV >= 0 con desplazamiento entero por ventana para luz nocturna independiente.
			uvs.append(uv_base + Vector2(0.02, 0.98))
			uvs.append(uv_base + Vector2(0.98, 0.98))
			uvs.append(uv_base + Vector2(0.98, 0.02))
			uvs.append(uv_base + Vector2(0.02, 0.02))
		elif uv_base == UV_SOLIDO:
			uvs.append_array(_uv_cara)
		else:
			uvs.append(uv_base)
			uvs.append(uv_base + Vector2(0.5, 0.0))
			uvs.append(uv_base + Vector2(0.5, 0.5))
			uvs.append(uv_base + Vector2(0.0, 0.5))
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base)
		indices.append(base + 2)
		indices.append(base + 3)

	# La topología de cada caja es fija. Escribir sus seis caras de una vez
	# evita seis productos cruzados, seis normalizaciones y seis comprobaciones
	# del mismo winding. Los índices conservan el orden de quad().
	static var _uv_cara := PackedVector2Array([UV_SOLIDO, Vector2(-1.5, 0.0), Vector2(-1.5, 0.5), Vector2(-2.0, 0.5)])

	func caja(centro: Vector3, tam: Vector3, col: Color, rot_y := 0.0) -> void:
		if not centro.is_finite() or not tam.is_finite() or not is_finite(rot_y) or tam[tam.min_axis_index()] <= 0.00001:
			return
		var bx := Basis(Vector3.UP, rot_y)
		var nx := bx.x
		var nz := bx.z
		var rx := nx * (tam.x * 0.5)
		var ry := Vector3.UP * (tam.y * 0.5)
		var rz := nz * (tam.z * 0.5)
		var a := centro - rx - ry - rz
		var b := centro + rx - ry - rz
		var c := centro + rx - ry + rz
		var d := centro - rx - ry + rz
		var e := centro - rx + ry - rz
		var f := centro + rx + ry - rz
		var g := centro + rx + ry + rz
		var h := centro - rx + ry + rz
		var base := puntos.size()
		puntos.append_array(PackedVector3Array([
			e,f,g,h, d,c,b,a, b,c,g,f, d,a,e,h, d,h,g,c, b,f,e,a
		]))
		var u := Vector3.UP
		normales.append_array(PackedVector3Array([
			u,u,u,u, -u,-u,-u,-u, nx,nx,nx,nx, -nx,-nx,-nx,-nx, nz,nz,nz,nz, -nz,-nz,-nz,-nz
		]))
		var tintas := PackedColorArray()
		tintas.resize(24)
		tintas.fill(col)
		colores.append_array(tintas)
		for cara in 6:
			uvs.append_array(_uv_cara)
			var i := base + cara * 4
			indices.append(i)
			indices.append(i + 1)
			indices.append(i + 2)
			indices.append(i)
			indices.append(i + 2)
			indices.append(i + 3)

	func prisma_orientado(a: Vector2, b: Vector2, y0: float, y1: float, grosor: float, col_ext: Color, col_int: Color, col_canto: Color) -> void:
		var ab := b - a
		var l := ab.length()
		if l < 1e-4 or y1 - y0 < 1e-4:
			return
		var dir := ab / l
		var n2 := Vector2(-dir.y, dir.x) * (grosor * 0.5)
		var n3 := Vector3(n2.x, 0.0, n2.y).normalized()
		var d3 := Vector3(dir.x, 0.0, dir.y)
		var p0 := Vector3(a.x + n2.x, y0, a.y + n2.y)
		var p1 := Vector3(b.x + n2.x, y0, b.y + n2.y)
		var p2 := Vector3(b.x + n2.x, y1, b.y + n2.y)
		var p3 := Vector3(a.x + n2.x, y1, a.y + n2.y)
		var q0 := Vector3(a.x - n2.x, y0, a.y - n2.y)
		var q1 := Vector3(b.x - n2.x, y0, b.y - n2.y)
		var q2 := Vector3(b.x - n2.x, y1, b.y - n2.y)
		var q3 := Vector3(a.x - n2.x, y1, a.y - n2.y)
		# Cara exterior (+n) y cara interior (-n)
		quad(p0, p1, p2, p3, col_ext, n3)
		quad(q1, q0, q3, q2, col_int, -n3)
		# Tapa superior e inferior
		quad(p3, p2, q2, q3, col_canto, Vector3.UP)
		quad(q0, q1, p1, p0, col_canto, Vector3.DOWN)
		# Cantos iniciales y finales
		quad(q0, p0, p3, q3, col_canto, -d3)
		quad(p1, q1, q2, p2, col_canto, d3)

	func a_malla() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if indices.is_empty():
			return mesh
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = puntos
		arrays[Mesh.ARRAY_COLOR] = colores
		arrays[Mesh.ARRAY_NORMAL] = normales
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


# --- Polígonos con huecos (división vertical + clip_polygons) ---

static func _recortar_huecos(poli_base: PackedVector2Array, huecos: Array) -> Array[PackedVector2Array]:
	var actual: Array[PackedVector2Array] = [Topo.asegurar_ccw(poli_base)]
	for h_var: Variant in huecos:
		if not (h_var is PackedVector2Array):
			continue
		var hueco: PackedVector2Array = h_var
		if hueco.size() < 3:
			continue
		hueco = Topo.asegurar_ccw(hueco)
		var h_box := Topo.aabb_poligono(hueco)
		var hx := h_box.position.x + h_box.size.x * 0.5
		var siguiente: Array[PackedVector2Array] = []
		for p: PackedVector2Array in actual:
			var p_box := Topo.aabb_poligono(p)
			if not p_box.intersects(h_box):
				siguiente.append(p)
				continue
			# Dividir `p` verticalmente por `hx` para que el hueco toque siempre un borde exterior.
			var pad := maxf(p_box.size.x, p_box.size.y) + 20.0
			var izq_rect := PackedVector2Array([
				Vector2(p_box.position.x - pad, p_box.position.y - pad),
				Vector2(hx, p_box.position.y - pad),
				Vector2(hx, p_box.end.y + pad),
				Vector2(p_box.position.x - pad, p_box.end.y + pad),
			])
			var der_rect := PackedVector2Array([
				Vector2(hx, p_box.position.y - pad),
				Vector2(p_box.end.x + pad, p_box.position.y - pad),
				Vector2(p_box.end.x + pad, p_box.end.y + pad),
				Vector2(hx, p_box.end.y + pad),
			])
			var mitades: Array[PackedVector2Array] = []
			for r_m: PackedVector2Array in [izq_rect, der_rect]:
				for inter_p: PackedVector2Array in Geometry2D.intersect_polygons(p, r_m):
					if Topo.area_poligono(inter_p) > 0.01:
						mitades.append(inter_p)
			for m_p: PackedVector2Array in mitades:
				var res_clip := Geometry2D.clip_polygons(m_p, hueco)
				for cp: PackedVector2Array in res_clip:
					if cp.size() >= 3 and Topo.area_poligono(cp) > 0.01:
						siguiente.append(cp)
		actual = siguiente
	return actual


static func agregar_losa_poligonal(buf: BufferMalla, poli_base: PackedVector2Array, y_sup: float, espesor: float, col: Color, huecos: Array = [], agregar_cantos := true, col_canto_override := Color(-1, -1, -1, -1), col_cielo_override := Color(-1, -1, -1, -1)) -> void:
	if poli_base.size() < 3:
		return
	var piezas := [Topo.asegurar_ccw(poli_base)] if huecos.is_empty() else _recortar_huecos(poli_base, huecos)
	var y_inf := y_sup - espesor
	var col_canto := col_canto_override if col_canto_override.r >= 0.0 else col.darkened(0.14)
	var col_cielo := col_cielo_override if col_cielo_override.r >= 0.0 else col_canto
	for p: PackedVector2Array in piezas:
		if p.size() < 3:
			continue
		var tris := Geometry2D.triangulate_polygon(p)
		if tris.is_empty():
			continue
		var i := 0
		while i + 2 < tris.size():
			var a := p[tris[i]]
			var b := p[tris[i + 1]]
			var c := p[tris[i + 2]]
			var va := Vector3(a.x, y_sup, a.y)
			var vb := Vector3(b.x, y_sup, b.y)
			var vc := Vector3(c.x, y_sup, c.y)
			# Asegurar devanado CCW visto desde +Y (normal geométrica hacia arriba)
			# para que cull_disabled en arquitectura.gdshader NO invierta NORMAL.
			if (vc - va).cross(vb - va).y >= 0.0:
				buf.tri(va, vc, vb, col, Vector3.UP)
			else:
				buf.tri(va, vb, vc, col, Vector3.UP)
			if espesor > 0.005:
				var ba := Vector3(a.x, y_inf, a.y)
				var bb := Vector3(b.x, y_inf, b.y)
				var bc := Vector3(c.x, y_inf, c.y)
				if (bb - ba).cross(bc - ba).y <= 0.0:
					buf.tri(ba, bb, bc, col_cielo, Vector3.DOWN)
				else:
					buf.tri(ba, bc, bb, col_cielo, Vector3.DOWN)
			i += 3
		if agregar_cantos and espesor > 0.005:
			var col_cortagotas := col_canto.darkened(0.16)
			for j in p.size():
				var pa := p[j]
				var pb := p[(j + 1) % p.size()]
				if pa.distance_squared_to(pb) < 1e-6:
					continue
				var d := (pb - pa).normalized()
				var n2 := Vector2(d.y, -d.x)
				var n3 := Vector3(n2.x, 0.0, n2.y)
				buf.quad(
					Vector3(pa.x, y_inf, pa.y),
					Vector3(pb.x, y_inf, pb.y),
					Vector3(pb.x, y_sup, pb.y),
					Vector3(pa.x, y_sup, pa.y),
					col_canto,
					n3
				)
				# Moldura / cortagotas discreto en frisos de entrepiso para dar volumen limpio.
				if col_canto_override.r >= 0.0 and espesor >= 0.16:
					var sal := n2 * 0.014
					buf.quad(
						Vector3(pa.x + sal.x, y_inf, pa.y + sal.y),
						Vector3(pb.x + sal.x, y_inf, pb.y + sal.y),
						Vector3(pb.x + sal.x, y_inf + 0.035, pb.y + sal.y),
						Vector3(pa.x + sal.x, y_inf + 0.035, pa.y + sal.y),
						col_cortagotas,
						n3
					)


# --- Radier de hormigón y cimientos adaptados al terreno real ---

## Construye una plataforma de hormigón con grosor visible, bordillo biselado y
## faldón lateral de contención que desciende hasta el terreno más bajo bajo la huella.
static func construir_radier(buf: BufferMalla, doc: Dictionary, altura_fn: Callable) -> void:
	var par: Dictionary = doc.get("parcela", {})
	var cota_base := float(par.get("cota_base", 0.0))
	var grosor := maxf(0.18, float(par.get("radier_grosor", 0.28)))
	var margen := maxf(0.25, float(par.get("radier_margen", 1.2)))
	var p0 := Datos.obtener_planta(doc, 0)
	var base_huellas: Array[PackedVector2Array] = []
	if not p0.is_empty():
		base_huellas = Topo.huella_real_planta(p0, false)
	if base_huellas.is_empty():
		var poli_p: PackedVector2Array = par.get("poligono", PackedVector2Array())
		if poli_p.size() < 3:
			return
		base_huellas.append(poli_p)

	var col_rad := Color(0.58, 0.57, 0.55, Materiales.TIPO_HORMIGON)
	var col_borde := Color(0.46, 0.45, 0.44, Materiales.TIPO_HORMIGON)
	var col_faldon := Color(0.38, 0.37, 0.36, Materiales.TIPO_HORMIGON)

	for bh: PackedVector2Array in base_huellas:
		var offs := Geometry2D.offset_polygon(bh, margen, Geometry2D.JOIN_MITER)
		var poli: PackedVector2Array = offs[0] if (not offs.is_empty() and offs[0].size() >= 3) else bh
		var min_y_local := -grosor - 0.55
		if altura_fn.is_valid():
			for v: Vector2 in poli:
				var wm := Datos.local_a_mundo_2d(doc, v)
				min_y_local = minf(min_y_local, float(altura_fn.call(wm.x, wm.y)) - cota_base - 0.85)
		var y_sup := -0.02
		var prof := maxf(grosor, y_sup - min_y_local)
		# Losa principal + faldón de contención perimetral hasta terreno firme.
		agregar_losa_poligonal(buf, poli, y_sup, prof, col_faldon, [], true)
		# Tapa superior de hormigón fino con bordillo de terminación.
		agregar_losa_poligonal(buf, poli, y_sup + 0.004, 0.04, col_rad, [], true)
		for j in poli.size():
			var pa := poli[j]
			var pb := poli[(j + 1) % poli.size()]
			buf.prisma_orientado(pa, pb, y_sup - grosor, y_sup + 0.015, 0.14, col_borde, col_borde, col_borde.darkened(0.12))


static func _construir_cimientos(buf: BufferMalla, doc: Dictionary, altura_fn: Callable) -> void:
	var par: Dictionary = doc.get("parcela", {})
	var cota_base := float(par.get("cota_base", 0.0))
	var alt_cim := maxf(0.12, float(par.get("altura_cimiento", 0.35)))
	var poli_par: PackedVector2Array = par.get("poligono", PackedVector2Array())
	if poli_par.size() < 3:
		return

	# Calcular la huella REAL de la vivienda (NUNCA convex_hull, evitando rellenar entrantes o patios).
	var min_y_local := -alt_cim
	var max_y_local := 0.0
	var huella: Array[PackedVector2Array] = []
	var p0 := Datos.obtener_planta(doc, 0)
	if not p0.is_empty():
		huella = Topo.huella_real_planta(p0, false)

	if not huella.is_empty():
		for poly_h: PackedVector2Array in huella:
			for v: Vector2 in poly_h:
				if altura_fn.is_valid():
					var wm := Datos.local_a_mundo_2d(doc, v)
					var ty := float(altura_fn.call(wm.x, wm.y)) - cota_base
					min_y_local = minf(min_y_local, ty - 0.65)
					max_y_local = maxf(max_y_local, ty)
	else:
		for v2: Vector2 in poli_par:
			if altura_fn.is_valid():
				var wm2 := Datos.local_a_mundo_2d(doc, v2)
				var ty2 := float(altura_fn.call(wm2.x, wm2.y)) - cota_base
				min_y_local = minf(min_y_local, ty2 - 0.65)
				max_y_local = maxf(max_y_local, ty2)

	# Radier de hormigón opcional con grosor visible y faldón de contención lateral.
	if bool(par.get("radier_activo", false)):
		construir_radier(buf, doc, altura_fn)

	# Plataforma de cimentación estrictamente bajo la huella real de las habitaciones.
	var col_cim := Materiales.COLOR_CIMIENTO
	var col_zoc := Materiales.COLOR_ZOCALO_BASE
	if not huella.is_empty():
		var prof := maxf(alt_cim, -min_y_local)
		for poly_h2: PackedVector2Array in huella:
			agregar_losa_poligonal(buf, poly_h2, -0.014, prof, col_zoc, [], true)
			# Moldura / botaguas discreto en la coronación del zócalo.
			for j in poly_h2.size():
				var za := poly_h2[j]
				var zb := poly_h2[(j + 1) % poly_h2.size()]
				buf.prisma_orientado(za, zb, -0.06, 0.02, 0.24, col_cim, col_cim, col_cim.darkened(0.1))
			# Pilares de refuerzo en desniveles fuertes (> 0.9 m).
			if -min_y_local > 0.9:
				for v3: Vector2 in poly_h2:
					var p_h := maxf(0.5, -min_y_local + 0.35)
					buf.caja(Vector3(v3.x, -p_h * 0.5, v3.y), Vector3(0.32, p_h, 0.32), col_cim)

	# El acceso de parcela marca la calle. Los escalones nacen en el vano.
	if not altura_fn.is_valid():
		return
	for ab: Dictionary in p0.get("aberturas", []):
		if ab.clase != "puerta" or ab.subtipo == "garaje":
			continue
		var info := Datos.buscar_pared(doc, ab.pared_id)
		if info.is_empty() or not info.pared.es_exterior:
			continue
		var m: Dictionary = info.pared
		var puerta: Vector2 = m.a.lerp(m.b, ab.pos_t)
		var normal: Vector2 = m.a.direction_to(m.b).orthogonal()
		for contorno: PackedVector2Array in huella:
			if Geometry2D.is_point_in_polygon(puerta + normal * 0.04, contorno):
				normal = -normal
				break
		var pie: Vector2 = puerta + normal * (m.grosor * 0.5 + 0.15)
		var mundo := Datos.local_a_mundo_2d(doc, pie)
		var desnivel := cota_base - float(altura_fn.call(mundo.x, mundo.y))
		if desnivel < 0.18:
			continue
		var cantidad := clampi(ceili(desnivel / 0.17), 1, 14)
		for i in cantidad:
			var centro := pie + normal * (0.31 * i)
			if not Geometry2D.is_point_in_polygon(centro, poli_par):
				break
			mundo = Datos.local_a_mundo_2d(doc, centro)
			var inferior := float(altura_fn.call(mundo.x,mundo.y)) - cota_base - 0.09
			var superior := -desnivel * float(i) / cantidad
			if inferior >= superior:
				break
			buf.caja(Vector3(centro.x, (superior+inferior)*0.5, centro.y),
				Vector3(ab.ancho + 0.30, superior-inferior, 0.32), col_cim, atan2(normal.x,normal.y))


# --- Paredes con aberturas reales, puertas y ventanas ---

static func _construir_pared(buf: BufferMalla, colisiones: Array, pared: Dictionary, aberturas_pared: Array, y_base: float, modo_paredes: String, win_idx_ref: Array, habitaciones: Array = []) -> void:
	if modo_paredes == "ocultas":
		return
	var a: Vector2 = pared["a"]
	var b: Vector2 = pared["b"]
	var long_p := a.distance_to(b)
	if long_p < 0.05:
		return
	var dir := (b - a) / long_p
	var n2 := Vector2(-dir.y, dir.x)
	var altura_real := float(pared.get("altura", 2.7))
	var altura_vis := 0.95 if modo_paredes == "recortadas" else altura_real
	var grosor := float(pared.get("grosor", 0.18))
	var col_ext: Color = pared.get("color_ext", Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO))
	var col_int: Color = pared.get("color_int", Color(0.90, 0.88, 0.84, Materiales.TIPO_PINTURA))
	var col_canto := col_ext.darkened(0.08)

	# Pequeña extensión en extremos (mitad del grosor) para cerrar esquinas en 90°/L/T sin huecos.
	var ext_a := a - dir * (grosor * 0.48)
	var ext_b := b + dir * (grosor * 0.48)

	# Una pared puede trazarse en ambos sentidos. Localizar el lado interior
	# sin cambiar a/b ni pos_t, que son referencias persistentes de los vanos.
	var signo := 1.0
	if bool(pared.get("es_exterior", true)):
		var muestra := a.lerp(b, 0.5) + n2 * 0.025
		for hab: Dictionary in habitaciones:
			if Topo.es_habitacion_interior(hab) and Geometry2D.is_point_in_polygon(muestra, hab["poligono"]):
				signo = -1.0
				col_ext = col_int
				col_int = pared["color_ext"]
				break
		if modo_paredes == "completas":
			var despl := n2 * signo * (0.5 * grosor + 0.016)
			var cornisa := col_canto.lightened(0.08)
			buf.prisma_orientado(ext_a + despl, ext_b + despl, y_base + altura_vis - 0.12, y_base + altura_vis, 0.06, cornisa, cornisa, col_canto)
	else:
		col_ext = col_int

	if aberturas_pared.is_empty():
		buf.prisma_orientado(ext_a, ext_b, y_base, y_base + altura_vis, grosor, col_ext, col_int, col_canto)
		colisiones.append({"a": a, "b": b, "y0": y_base, "y1": y_base + altura_real, "grosor": grosor})
		return

	# Ordenar aberturas a lo largo del muro.
	var ordenadas: Array = aberturas_pared.duplicate()
	ordenadas.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return float(x.get("pos_t", 0.5)) < float(y.get("pos_t", 0.5))
	)

	var cursor := -grosor * 0.48
	var fin := long_p + grosor * 0.48
	for ab: Dictionary in ordenadas:
		var centro_s := float(ab.get("pos_t", 0.5)) * long_p
		var w := float(ab.get("ancho", 0.9))
		var h := float(ab.get("alto", 1.1))
		var sill := 0.0 if str(ab.get("clase", "")) == "puerta" else float(ab.get("antepecho", 0.9))
		var s0 := clampf(centro_s - w * 0.5, 0.02, long_p - 0.02)
		var s1 := clampf(centro_s + w * 0.5, s0 + 0.05, long_p - 0.02)

		# Pilar macizo izquierdo.
		if s0 > cursor + 0.01:
			var pa := a + dir * cursor
			var pb := a + dir * s0
			buf.prisma_orientado(pa, pb, y_base, y_base + altura_vis, grosor, col_ext, col_int, col_canto)
			colisiones.append({"a": a + dir * maxf(0.0, cursor), "b": pb, "y0": y_base, "y1": y_base + altura_real, "grosor": grosor})

		# Antepecho (si es ventana).
		var sill_vis := minf(sill, altura_vis)
		if sill_vis > 0.02:
			buf.prisma_orientado(a + dir * s0, a + dir * s1, y_base, y_base + sill_vis, grosor, col_ext, col_int, col_canto)
			if sill > 0.05:
				colisiones.append({"a": a + dir * s0, "b": a + dir * s1, "y0": y_base, "y1": y_base + sill, "grosor": grosor})

		# Dintel (sobre la abertura).
		var top_ab := sill + h
		if altura_vis > top_ab + 0.02:
			buf.prisma_orientado(a + dir * s0, a + dir * s1, y_base + top_ab, y_base + altura_vis, grosor, col_ext, col_int, col_canto)
		if altura_real > top_ab + 0.02:
			colisiones.append({"a": a + dir * s0, "b": a + dir * s1, "y0": y_base + top_ab, "y1": y_base + altura_real, "grosor": grosor})

		# El vidrio y las hojas cerradas también ocupan el vano.
		if str(ab.get("clase", "")) == "ventana" or not bool(ab.get("abierta", false)):
			colisiones.append({"a": a + dir * s0, "b": a + dir * s1, "y0": y_base + sill, "y1": y_base + top_ab, "grosor": 0.08})

		# Detalle 3D de marco, hoja/vidrio (usando longitud real).
		if modo_paredes != "recortadas" or str(ab.get("clase", "")) == "puerta":
			var ab_copia: Dictionary = ab.duplicate()
			ab_copia["_signo_exterior"] = signo
			_construir_abertura_en_s(buf, ab_copia, a + dir * ((s0 + s1) * 0.5), dir, n2, y_base, grosor, minf(s1 - s0, w), minf(h, altura_vis - sill) if modo_paredes == "recortadas" else h, sill, int(win_idx_ref[0]))
			win_idx_ref[0] = int(win_idx_ref[0]) + 1

		cursor = s1

	# Pilar macizo derecho.
	if fin > cursor + 0.01:
		buf.prisma_orientado(a + dir * cursor, a + dir * fin, y_base, y_base + altura_vis, grosor, col_ext, col_int, col_canto)
		colisiones.append({"a": a + dir * cursor, "b": b, "y0": y_base, "y1": y_base + altura_real, "grosor": grosor})


static func _construir_abertura_en_s(buf: BufferMalla, ab: Dictionary, p_centro_2d: Vector2, dir: Vector2, n2: Vector2, y_base: float, grosor: float, ancho: float, alto: float, sill: float, win_idx: int) -> void:
	if alto < 0.08 or ancho < 0.12:
		return
	var clase := str(ab.get("clase", "ventana"))
	var subtipo := str(ab.get("subtipo", "mediana"))
	var col_marco: Color = ab.get("color_marco", Color(0.88, 0.86, 0.80, Materiales.TIPO_METAL))
	var col_hoja: Color = ab.get("color_hoja", Color(0.32, 0.21, 0.14, Materiales.TIPO_MADERA))
	if subtipo in ["metalica", "garaje"]:
		col_hoja = Color(0.31, 0.36, 0.38, Materiales.TIPO_METAL)
	var col_vidrio := Materiales.COLOR_VIDRIO
	var fuera := Vector3(n2.x, 0, n2.y) * float(ab.get("_signo_exterior", 1.0))
	var abierta := bool(ab.get("abierta", false))
	var invertir := bool(ab.get("invertir_lado", false))
	var rot_p := atan2(n2.x, n2.y)
	var p_base := Vector3(p_centro_2d.x, y_base + sill, p_centro_2d.y)
	var d3 := Vector3(dir.x, 0.0, dir.y)
	var n3 := Vector3(n2.x, 0.0, n2.y)
	var marco_g := grosor + 0.045
	var marco_e := 0.055

	# Jambas y dintel
	buf.caja(p_base - d3 * (ancho * 0.5 - marco_e * 0.5) + Vector3.UP * (alto * 0.5), Vector3(marco_e, alto, marco_g), col_marco, rot_p)
	buf.caja(p_base + d3 * (ancho * 0.5 - marco_e * 0.5) + Vector3.UP * (alto * 0.5), Vector3(marco_e, alto, marco_g), col_marco, rot_p)
	buf.caja(p_base + Vector3.UP * (alto - marco_e * 0.5), Vector3(ancho, marco_e, marco_g), col_marco, rot_p)

	if clase == "ventana":
		# Alféizar sobresaliente
		buf.caja(p_base + Vector3.UP * (marco_e * 0.5), Vector3(ancho + 0.09, marco_e * 1.15, marco_g + 0.08), col_marco.darkened(0.08), rot_p)
		var w_v := ancho - marco_e * 2.0
		var h_v := alto - marco_e * 2.0
		var uv_base := Vector2(float(win_idx % 16), float((win_idx / 16) % 16))
		var g0 := p_base - d3 * (w_v * 0.5) + Vector3.UP * marco_e
		var g1 := p_base + d3 * (w_v * 0.5) + Vector3.UP * marco_e
		var g2 := g1 + Vector3.UP * h_v
		var g3 := g0 + Vector3.UP * h_v
		buf.quad(g0 + n3 * 0.015, g1 + n3 * 0.015, g2 + n3 * 0.015, g3 + n3 * 0.015, col_vidrio, n3, uv_base, true)
		buf.quad(g1 - n3 * 0.015, g0 - n3 * 0.015, g3 - n3 * 0.015, g2 - n3 * 0.015, col_vidrio, -n3, uv_base, true)
		var centro := p_base + Vector3.UP * (alto * 0.5)
		var paneles := 3 if subtipo == "ventanal" else (2 if w_v > 0.95 else 1)
		for k in range(1, paneles):
			buf.caja(centro + d3 * w_v * (float(k) / paneles - 0.5), Vector3(0.042, h_v, 0.072), col_marco, rot_p)
		if subtipo in ["grande", "vertical", "bano"]:
			buf.caja(centro + Vector3.UP * (h_v * 0.24), Vector3(w_v, 0.042, 0.063), col_marco, rot_p)
		if subtipo == "protegida":
			var reja := centro + fuera * (marco_g * 0.5 + 0.012)
			var divisiones := maxi(2, ceili(ancho / 0.16))
			for k in range(1, divisiones):
				buf.caja(reja + d3 * ancho * (float(k) / divisiones - 0.5), Vector3(0.022, alto, 0.025), Materiales.COLOR_BARANDA, rot_p)
			for lado: float in [-1.0, 1.0]:
				buf.caja(reja + Vector3.UP * (lado * h_v * 0.32), Vector3(ancho, 0.032, 0.04), Materiales.COLOR_BARANDA, rot_p)
		# Botaguas con sombra sobre la carpintería.
		buf.caja(p_base + Vector3.UP * alto + fuera * (marco_g * 0.5), Vector3(ancho + 0.14, 0.052, 0.18), col_marco.darkened(0.12), rot_p)
	else:
		var w_p := ancho - marco_e * 2.0
		var h_p := alto - marco_e
		var es_vidrio := subtipo in ["vidrio", "corredera"]
		var es_doble := subtipo in ["doble", "corredera"]
		var es_garaje := subtipo == "garaje"
		if es_garaje:
			var lev := h_p - 0.15 if abierta else 0.0
			var c_gar := p_base + Vector3.UP * (h_p * 0.5 + lev * 0.5)
			buf.caja(c_gar, Vector3(w_p, maxf(0.15, h_p - lev), 0.065), col_hoja, rot_p)
			for k in range(1, 4):
				var py := y_base + float(k) * (h_p / 4.0)
				if py > y_base + lev + 0.1:
					buf.caja(Vector3(p_centro_2d.x, py, p_centro_2d.y), Vector3(w_p - 0.08, 0.032, 0.09), col_hoja.darkened(0.22), rot_p)
		elif es_doble:
			var hw := w_p * 0.5
			for side in [-1.0, 1.0]:
				var ang_off := 0.0
				var slide := 0.0
				if abierta:
					if subtipo == "corredera":
						slide = -hw + 0.06 if side > 0 else 0.0
					else:
						ang_off = side * (1.20 if not invertir else -1.20)
				var c_leaf: Vector3 = p_base + d3 * (float(side) * hw * 0.5 + slide) + Vector3.UP * (h_p * 0.5)
				if subtipo == "corredera":
					c_leaf += n3 * (0.032 * float(side))
				if absf(ang_off) > 0.01:
					var hinge: Vector3 = p_base + d3 * (float(side) * w_p * 0.5) + Vector3.UP * (h_p * 0.5)
					c_leaf = hinge + Basis(Vector3.UP, rot_p + ang_off) * Vector3(-float(side) * hw * 0.5, 0.0, 0.0)
				var mango := Basis(Vector3.UP, rot_p + ang_off) * Vector3(-float(side) * (hw * 0.5 - 0.085), -0.025, float(side) * 0.045)
				buf.caja(c_leaf + mango, Vector3(0.028, 0.26, 0.052), Materiales.COLOR_BARANDA, rot_p + ang_off)
				if es_vidrio:
					var uv_v := Vector2(float((win_idx + 3) % 16), float(((win_idx + 3) / 16) % 16))
					var bx := Basis(Vector3.UP, rot_p + ang_off)
					var gx := bx * Vector3((hw - 0.12) * 0.5, 0, 0)
					var gy := Vector3(0, maxf(0.1, (h_p - 0.16) * 0.5), 0)
					var gn := bx * Vector3.BACK
					buf.quad(c_leaf - gx - gy, c_leaf + gx - gy, c_leaf + gx + gy, c_leaf - gx + gy, col_vidrio, gn, uv_v, true)
					buf.quad(c_leaf + gx - gy, c_leaf - gx - gy, c_leaf - gx + gy, c_leaf + gx + gy, col_vidrio, -gn, uv_v, true)
					buf.caja(c_leaf - gx, Vector3(0.05, h_p, 0.05), col_marco, rot_p + ang_off)
					buf.caja(c_leaf + gx, Vector3(0.05, h_p, 0.05), col_marco, rot_p + ang_off)
					buf.caja(c_leaf + Vector3.UP * (h_p * 0.5 - 0.04), Vector3(hw - 0.02, 0.075, 0.05), col_marco, rot_p + ang_off)
					buf.caja(c_leaf - Vector3.UP * (h_p * 0.5 - 0.04), Vector3(hw - 0.02, 0.075, 0.05), col_marco, rot_p + ang_off)
				else:
					buf.caja(c_leaf, Vector3(hw - 0.02, h_p, 0.055), col_hoja, rot_p + ang_off)
		else:
			var side_h := -1.0 if not invertir else 1.0
			var ang_s := (1.30 if not invertir else -1.30) if abierta else 0.0
			var hinge_s := p_base + d3 * (side_h * w_p * 0.5) + Vector3.UP * (h_p * 0.5)
			var c_s := hinge_s + Basis(Vector3.UP, rot_p + ang_s) * Vector3(-side_h * w_p * 0.5, 0.0, 0.0)
			if es_vidrio:
				var uv_v2 := Vector2(float((win_idx + 5) % 16), float(((win_idx + 5) / 16) % 16))
				var bx2 := Basis(Vector3.UP, rot_p + ang_s)
				var gx2 := bx2 * Vector3((w_p - 0.12) * 0.5, 0, 0)
				var gy2 := Vector3(0, maxf(0.1, (h_p - 0.18) * 0.5), 0)
				var gn2 := bx2 * Vector3.BACK
				buf.quad(c_s - gx2 - gy2, c_s + gx2 - gy2, c_s + gx2 + gy2, c_s - gx2 + gy2, col_vidrio, gn2, uv_v2, true)
				buf.quad(c_s + gx2 - gy2, c_s - gx2 - gy2, c_s - gx2 + gy2, c_s + gx2 + gy2, col_vidrio, -gn2, uv_v2, true)
				buf.caja(c_s - gx2, Vector3(0.06, h_p, 0.05), col_marco, rot_p + ang_s)
				buf.caja(c_s + gx2, Vector3(0.06, h_p, 0.05), col_marco, rot_p + ang_s)
				buf.caja(c_s + Vector3.UP * (h_p * 0.5 - 0.045), Vector3(w_p, 0.09, 0.05), col_marco, rot_p + ang_s)
				buf.caja(c_s - Vector3.UP * (h_p * 0.5 - 0.045), Vector3(w_p, 0.09, 0.05), col_marco, rot_p + ang_s)
			else:
				buf.caja(c_s, Vector3(w_p, h_p, 0.055), col_hoja, rot_p + ang_s)
				if subtipo == "principal":
					for lado: float in [-1.0, 1.0]:
						buf.caja(c_s + Vector3.UP * lado * (h_p * 0.235), Vector3(w_p * 0.74, h_p * 0.34, 0.072), col_hoja.lightened(0.06), rot_p + ang_s)
				elif subtipo in ["moderna", "metalica"]:
					for k in range(1, 6):
						buf.caja(c_s + Vector3.UP * h_p * (float(k) / 6.0 - 0.5), Vector3(w_p * 0.98, 0.014, 0.061), col_hoja.darkened(0.42), rot_p + ang_s)
					if subtipo == "moderna":
						buf.caja(c_s + Basis(Vector3.UP, rot_p + ang_s) * Vector3(side_h * w_p * 0.29, 0, 0), Vector3(0.14, h_p * 0.91, 0.068), Materiales.COLOR_BARANDA, rot_p + ang_s)
			# Manillas en ambas caras de la hoja
			for lado_m: float in [-1.0, 1.0]:
				var man_pos := c_s + Basis(Vector3.UP, rot_p + ang_s) * Vector3(-side_h * (w_p * 0.35), -0.05, 0.048 * lado_m)
				buf.caja(man_pos, Vector3(0.09, 0.032, 0.042), Color(0.82, 0.73, 0.44, Materiales.TIPO_METAL), rot_p + ang_s)
		# Umbral bajo toda puerta (evita apariencia flotante)
		if not es_garaje:
			buf.caja(p_base + Vector3.UP * 0.015, Vector3(ancho, 0.03, grosor + 0.08), Materiales.COLOR_CIMIENTO, rot_p)


# --- Escaleras (recta, en L, en U) ---

static func _construir_escalera(buf: BufferMalla, doc: Dictionary, esc: Dictionary, y_base: float) -> void:
	var dh := Datos.altura_entre_plantas(doc, int(esc.get("nivel_origen", 0)))
	var n_pel := maxi(8, int(esc.get("peldanos", ceili(dh / 0.18))))
	var ch := dh / float(n_pel)
	var ancho := float(esc.get("ancho", 1.0))
	var largo := float(esc.get("largo", 3.2))
	var tipo := str(esc.get("tipo", "recta"))
	var ori: Vector2 = esc.get("origen", Vector2.ZERO)
	var rot := float(esc.get("rotacion", 0.0))
	var col_pel: Color = esc.get("color_peldano", Materiales.COLOR_ESCALERA_PEL)
	var col_est: Color = esc.get("color_estructura", Materiales.COLOR_ESCALERA_EST)
	var col_bar := Materiales.COLOR_BARANDA
	var bar_i := bool(esc.get("baranda_izq", true))
	var bar_d := bool(esc.get("baranda_der", true))

	if tipo == "recta":
		var huella := largo / float(n_pel)
		for i in n_pel:
			var lz := largo * 0.5 - huella * (float(i) + 0.5)
			var ly := y_base + ch * (float(i) + 0.5)
			var p2 := ori + Vector2(0.0, lz).rotated(rot)
			buf.caja(Vector3(p2.x, ly, p2.y), Vector3(ancho, ch, huella + 0.02), col_pel, -rot)
		# Zancas laterales
		var ang_z := atan2(dh, largo)
		for sx: float in [-ancho * 0.48, ancho * 0.48]:
			if (sx < 0 and bar_i) or (sx > 0 and bar_d):
				for b_i in [0, n_pel / 2, n_pel - 1]:
					var bz := largo * 0.5 - huella * (float(b_i) + 0.5)
					var by := y_base + ch * (float(b_i) + 1.0)
					var bp := ori + Vector2(sx, bz).rotated(rot)
					buf.caja(Vector3(bp.x, by + 0.45, bp.y), Vector3(0.05, 0.9, 0.05), col_bar, -rot)
				# Pasamanos por tramos
				var pz0 := largo * 0.5
				var pz1 := -largo * 0.5
				var p0_2 := ori + Vector2(sx, pz0).rotated(rot)
				var p1_2 := ori + Vector2(sx, pz1).rotated(rot)
				_barra_3d(buf, Vector3(p0_2.x, y_base + 0.92, p0_2.y), Vector3(p1_2.x, y_base + dh + 0.92, p1_2.y), 0.04, col_bar)
		var _unused := ang_z
	elif tipo == "en_l":
		var n1 := n_pel / 2
		var n2 := n_pel - n1
		var l_tot := maxf(largo, ancho * 2.2)
		var w_tot := ancho * 2.0 + 0.1
		var l_tramo1 := maxf(1.0, l_tot - ancho)
		var h1 := l_tramo1 / float(maxi(1, n1))
		for i in n1:
			var lz := l_tot * 0.5 - h1 * (float(i) + 0.5)
			var ly := y_base + ch * (float(i) + 0.5)
			var p2 := ori + Vector2(-ancho * 0.5 - 0.05, lz).rotated(rot)
			buf.caja(Vector3(p2.x, ly, p2.y), Vector3(ancho, ch, h1 + 0.02), col_pel, -rot)
		# Descanso
		var y_desc := y_base + ch * float(n1)
		var p_desc := ori + Vector2(-ancho * 0.5 - 0.05, -l_tot * 0.5 + ancho * 0.5).rotated(rot)
		buf.caja(Vector3(p_desc.x, y_desc - 0.08, p_desc.y), Vector3(ancho, 0.16, ancho), col_est, -rot)
		var h2 := (w_tot - ancho) / float(maxi(1, n2))
		for j in n2:
			var lx := -w_tot * 0.5 + ancho + h2 * (float(j) + 0.5)
			var ly2 := y_desc + ch * (float(j) + 0.5)
			var p2b := ori + Vector2(lx, -l_tot * 0.5 + ancho * 0.5).rotated(rot)
			buf.caja(Vector3(p2b.x, ly2, p2b.y), Vector3(h2 + 0.02, ch, ancho), col_pel, -rot)
		# Barandas exteriores
		var pa0 := ori + Vector2(-w_tot * 0.5 + 0.04, l_tot * 0.5).rotated(rot)
		var pa1 := ori + Vector2(-w_tot * 0.5 + 0.04, -l_tot * 0.5 + ancho * 0.5).rotated(rot)
		var pa2 := ori + Vector2(w_tot * 0.5, -l_tot * 0.5 + ancho * 0.04).rotated(rot)
		_barra_3d(buf, Vector3(pa0.x, y_base + 0.92, pa0.y), Vector3(pa1.x, y_desc + 0.92, pa1.y), 0.04, col_bar)
		_barra_3d(buf, Vector3(pa1.x, y_desc + 0.92, pa1.y), Vector3(pa2.x, y_base + dh + 0.92, pa2.y), 0.04, col_bar)
	else: # en_u
		var n1u := n_pel / 2
		var n2u := n_pel - n1u
		var l_totu := maxf(largo * 0.85, ancho * 2.2)
		var w_totu := ancho * 2.15
		var l_tramo := maxf(1.0, l_totu - ancho)
		var h1u := l_tramo / float(maxi(1, n1u))
		for i in n1u:
			var lz := l_totu * 0.5 - h1u * (float(i) + 0.5)
			var ly := y_base + ch * (float(i) + 0.5)
			var p2 := ori + Vector2(-ancho * 0.55, lz).rotated(rot)
			buf.caja(Vector3(p2.x, ly, p2.y), Vector3(ancho, ch, h1u + 0.02), col_pel, -rot)
		var y_du := y_base + ch * float(n1u)
		var p_du := ori + Vector2(0.0, -l_totu * 0.5 + ancho * 0.5).rotated(rot)
		buf.caja(Vector3(p_du.x, y_du - 0.08, p_du.y), Vector3(w_totu, 0.16, ancho), col_est, -rot)
		var h2u := l_tramo / float(maxi(1, n2u))
		for j in n2u:
			var lz2 := -l_totu * 0.5 + ancho + h2u * (float(j) + 0.5)
			var ly2 := y_du + ch * (float(j) + 0.5)
			var p2b := ori + Vector2(ancho * 0.55, lz2).rotated(rot)
			buf.caja(Vector3(p2b.x, ly2, p2b.y), Vector3(ancho, ch, h2u + 0.02), col_pel, -rot)
		var pu0 := ori + Vector2(-w_totu * 0.48, l_totu * 0.5).rotated(rot)
		var pu1 := ori + Vector2(-w_totu * 0.48, -l_totu * 0.5 + ancho).rotated(rot)
		var pu2 := ori + Vector2(w_totu * 0.48, -l_totu * 0.5 + ancho).rotated(rot)
		var pu3 := ori + Vector2(w_totu * 0.48, l_totu * 0.5).rotated(rot)
		_barra_3d(buf, Vector3(pu0.x, y_base + 0.92, pu0.y), Vector3(pu1.x, y_du + 0.92, pu1.y), 0.04, col_bar)
		_barra_3d(buf, Vector3(pu2.x, y_du + 0.92, pu2.y), Vector3(pu3.x, y_base + dh + 0.92, pu3.y), 0.04, col_bar)


static func _barra_3d(buf: BufferMalla, a: Vector3, b: Vector3, grosor: float, col: Color) -> void:
	var ab := b - a
	var l := ab.length()
	if l < 0.02:
		return
	var dir := ab / l
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 1e-4:
		side = Vector3.RIGHT
	side = side.normalized() * (grosor * 0.5)
	var up := side.cross(dir).normalized() * (grosor * 0.5)
	buf.quad(a - side + up, b - side + up, b + side + up, a + side + up, col, up.normalized())
	buf.quad(a + side - up, b + side - up, b - side - up, a - side - up, col, -up.normalized())
	buf.quad(a + side + up, b + side + up, b + side - up, a + side - up, col, side.normalized())
	buf.quad(a - side - up, b - side - up, b - side + up, a - side + up, col, -side.normalized())


# --- Techumbres (dos aguas, cuatro aguas, plano, una pendiente) ---

## Dibuja un faldón de cubierta con normal explícita y relieve 3D real:
## - Teja / teja asfáltica: hiladas escalonadas horizontales con labio de sombra.
## - Zinc: nervaduras longitudinales de emballetado desde cumbrera hasta alero.
static func _faldon_con_relieve(buf: BufferMalla, alero_a: Vector3, alero_b: Vector3, cumb_b: Vector3, cumb_a: Vector3, col: Color, mat_k: String) -> void:
	var n_f := (alero_b - alero_a).cross(cumb_a - alero_a).normalized()
	if n_f.y < 0.0:
		n_f = -n_f
	if n_f.length_squared() < 1e-4:
		n_f = Vector3.UP
	if cumb_a.distance_squared_to(cumb_b) < 1e-6:
		_faldon_tri_con_relieve(buf, alero_a, alero_b, cumb_a, col, mat_k)
		return
	buf.quad(alero_a, alero_b, cumb_b, cumb_a, col, n_f)

	var es_tri := cumb_a.distance_squared_to(cumb_b) < 1e-4
	var largo_pend := alero_a.lerp(alero_b, 0.5).distance_to(cumb_a.lerp(cumb_b, 0.5))
	var ancho_alero := alero_a.distance_to(alero_b)

	if mat_k in ["teja", "teja_asfaltica"] and largo_pend > 0.55:
		var paso_t := 0.46 if mat_k == "teja" else 0.54
		var n_hil := clampi(int(largo_pend / paso_t), 2, 10)
		var h_labio := 0.028 if mat_k == "teja" else 0.016
		var col_luz := col.lightened(0.06)
		var col_sombra := col.darkened(0.24)
		for k in range(1, n_hil):
			var t0 := float(k) / float(n_hil)
			var t1 := minf(0.98, t0 + 0.18 / float(n_hil) * float(n_hil) * 0.22)
			var p0a := alero_a.lerp(cumb_a, t0)
			var p0b := alero_b.lerp(cumb_b, t0)
			if p0a.distance_to(p0b) < 0.14:
				continue
			var p0a_up := p0a + n_f * h_labio
			var p0b_up := p0b + n_f * h_labio
			var p1a := alero_a.lerp(cumb_a, minf(0.99, t0 + 0.75 / float(n_hil))) + n_f * (h_labio * 0.35)
			var p1b := alero_b.lerp(cumb_b, minf(0.99, t0 + 0.75 / float(n_hil))) + n_f * (h_labio * 0.35)
			# Frente del escalón de teja (genera línea nítida de sombra) + lomo superior
			var dir_ab := (alero_a - cumb_a).normalized()
			buf.quad(p0a, p0b, p0b_up, p0a_up, col_sombra, dir_ab)
			if p1a.distance_to(p1b) >= 0.08:
				buf.quad(p0a_up, p0b_up, p1b, p1a, col_luz, n_f)
	elif mat_k in ["zinc", "zinc_pintado"] and ancho_alero > 0.65:
		var n_nerv := clampi(int(ancho_alero / 0.58), 2, 16)
		var col_nerv := col.lightened(0.11)
		for k in range(1, n_nerv):
			var u := float(k) / float(n_nerv)
			var pa := alero_a.lerp(alero_b, u) + n_f * 0.014
			var pb := (cumb_a if es_tri else cumb_a.lerp(cumb_b, u)) + n_f * 0.014
			if pa.distance_to(pb) > 0.25:
				_barra_3d(buf, pa, pb, 0.032, col_nerv)


static func _faldon_tri_con_relieve(buf: BufferMalla, alero_a: Vector3, alero_b: Vector3, cumb: Vector3, col: Color, mat_k: String) -> void:
	var n_f := (alero_b - alero_a).cross(cumb - alero_a).normalized()
	if n_f.y < 0.0:
		n_f = -n_f
	if n_f.length_squared() < 1e-4:
		n_f = Vector3.UP
	buf.tri(alero_a, alero_b, cumb, col, n_f)
	var largo_pend := alero_a.lerp(alero_b, 0.5).distance_to(cumb)
	var ancho_alero := alero_a.distance_to(alero_b)
	if mat_k in ["teja", "teja_asfaltica"] and largo_pend > 0.55:
		var n_hil := clampi(int(largo_pend / 0.50), 2, 8)
		var h_labio := 0.025 if mat_k == "teja" else 0.015
		var col_sombra := col.darkened(0.24)
		var dir_ab := (alero_a.lerp(alero_b, 0.5) - cumb).normalized()
		for k in range(1, n_hil):
			var t0 := float(k) / float(n_hil)
			var p0a := alero_a.lerp(cumb, t0)
			var p0b := alero_b.lerp(cumb, t0)
			if p0a.distance_to(p0b) < 0.16:
				continue
			buf.quad(p0a, p0b, p0b + n_f * h_labio, p0a + n_f * h_labio, col_sombra, dir_ab)
	elif mat_k in ["zinc", "zinc_pintado"] and ancho_alero > 0.70:
		var n_nerv := clampi(int(ancho_alero / 0.62), 2, 12)
		var col_nerv := col.lightened(0.10)
		for k in range(1, n_nerv):
			var u := float(k) / float(n_nerv)
			var pa := alero_a.lerp(alero_b, u) + n_f * 0.014
			var t_top := clampf(1.0 - absf(u - 0.5) * 1.9, 0.15, 0.96)
			var pb := pa.lerp(cumb + n_f * 0.014, t_top)
			if pa.distance_to(pb) > 0.25:
				_barra_3d(buf, pa, pb, 0.030, col_nerv)


static func _tapacan_borde(buf: BufferMalla, a: Vector3, b: Vector3, alto_faja: float, col_remate: Color) -> void:
	if a.distance_squared_to(b) < 1e-5:
		return
	var d := (b - a)
	var lat := Vector3(-d.z, 0.0, d.x)
	if lat.length_squared() < 1e-6:
		lat = Vector3.RIGHT
	lat = lat.normalized() * 0.038
	var dn := Vector3.DOWN * alto_faja
	var col_mold := col_remate.lightened(0.08)
	buf.quad(a, b, b + dn, a + dn, col_remate)
	buf.quad(a + lat, b + lat, b + lat + dn * 0.42, a + lat + dn * 0.42, col_mold)
	buf.quad(a, b, b + lat, a + lat, col_mold, Vector3.UP)


static func _caballete_3d(buf: BufferMalla, a: Vector3, b: Vector3, ancho: float, col_cumb: Color) -> void:
	if a.distance_to(b) < 0.05:
		return
	_barra_3d(buf, a + Vector3.UP * 0.025, b + Vector3.UP * 0.025, ancho, col_cumb)
	_barra_3d(buf, a + Vector3.UP * (0.025 + ancho * 0.36), b + Vector3.UP * (0.025 + ancho * 0.36), ancho * 0.52, col_cumb.lightened(0.08))


static func _canaleta_y_bajada(buf: BufferMalla, a: Vector3, b: Vector3, p_muro_bajada: Vector3, con_bajada := true) -> void:
	if a.distance_to(b) < 0.30:
		return
	var col_canal := Color(0.24, 0.26, 0.29, Materiales.TIPO_METAL)
	var col_sop := Color(0.18, 0.20, 0.22, Materiales.TIPO_METAL)
	var ga := a + Vector3.DOWN * 0.085
	var gb := b + Vector3.DOWN * 0.085
	_barra_3d(buf, ga, gb, 0.095, col_canal)
	# Soportes de canaleta
	var n_sop := clampi(int(a.distance_to(b) / 1.4), 2, 8)
	for i in range(n_sop + 1):
		var ps := ga.lerp(gb, float(i) / float(maxi(1, n_sop)))
		buf.caja(ps + Vector3.UP * 0.015, Vector3(0.05, 0.11, 0.05), col_sop)
	if con_bajada and ga.y > 0.35:
		var codo_sup := Vector3(ga.x, ga.y - 0.06, ga.z)
		var codo_muro := Vector3(p_muro_bajada.x, maxf(0.15, ga.y - 0.28), p_muro_bajada.z)
		var pie_muro := Vector3(p_muro_bajada.x, 0.02, p_muro_bajada.z)
		_barra_3d(buf, codo_sup, codo_muro, 0.072, col_canal)
		_barra_3d(buf, codo_muro, pie_muro, 0.072, col_canal)
		buf.caja(pie_muro + Vector3.UP * 0.05, Vector3(0.11, 0.10, 0.11), col_sop)


static func _canes_bajo_alero(buf: BufferMalla, alero_a: Vector3, alero_b: Vector3, muro_a: Vector3, muro_b: Vector3, col_can: Color) -> void:
	var largo := alero_a.distance_to(alero_b)
	if largo < 0.8 or alero_a.distance_to(muro_a) < 0.15:
		return
	var n_c := clampi(int(largo / 0.85), 2, 12)
	for i in range(n_c + 1):
		var u := float(i) / float(maxi(1, n_c))
		var pa := alero_a.lerp(alero_b, u) + Vector3.DOWN * 0.07
		var pm := muro_a.lerp(muro_b, u) + Vector3.DOWN * 0.09
		_barra_3d(buf, pm, pa, 0.065, col_can)


static func _sobre_borde(punto: Vector2, contorno: PackedVector2Array) -> bool:
	for i in contorno.size():
		if Geometry2D.get_closest_point_to_segment(punto, contorno[i-1], contorno[i]).distance_to(punto) < 0.001:
			return true
	return false


## V5. Para una planta cóncava, una cumbrera oblicua o un piso parcial
## recortamos cada plano en XZ antes de levantarlo. La caja sólo define
## la pendiente. La huella y las sustracciones determinan dónde hay cubierta.
static func _cubierta_recortada(buf: BufferMalla, contorno: PackedVector2Array, exclusiones: Array, origen: Vector2, giro: float, y: float, alero: float, altura: float, tipo: String, color: Color, fachada: Color) -> void:
	var bordes: Array[PackedVector2Array] = [contorno]
	if alero > 0.005 and tipo != "plano":
		bordes = Geometry2D.offset_polygon(contorno, alero, Geometry2D.JOIN_MITER)
	for borde: PackedVector2Array in bordes:
		var local := PackedVector2Array()
		for v: Vector2 in borde:
			local.append((v - origen).rotated(-giro))
		var caja := Topo.aabb_poligono(local)
		var medio := caja.get_center()
		var r := caja.size * 0.5
		if minf(r.x, r.y) < 0.02:
			continue
		# Cada zona es plana. Las aristas interiores se rematan una sola vez.
		var zonas: Array[PackedVector2Array] = []
		var a := caja.position
		var b := Vector2(caja.end.x, a.y)
		var c := caja.end
		var d := Vector2(a.x, c.y)
		if tipo in ["cuatro_aguas", "mansarda"]:
			var eje := Vector2(maxf(0, r.x - r.y), maxf(0, r.y - r.x))
			var u := medio - eje
			var v := medio + eje
			var der := v if r.x > r.y else u
			var izq := u if r.x > r.y else v
			zonas = [PackedVector2Array([a,b,der,u]), PackedVector2Array([b,c,v,der]), PackedVector2Array([c,d,izq,v]), PackedVector2Array([d,a,u,izq])]
		elif tipo in ["plano", "una_pendiente", "aleron_independiente"]:
			zonas = [PackedVector2Array([a,b,c,d])]
		else:
			var izq := a.lerp(d, 0.5)
			var der := b.lerp(c, 0.5)
			zonas = [PackedVector2Array([a,b,der,izq]), PackedVector2Array([izq,der,c,d])]
		var elevar := func(p: Vector2) -> Vector3:
			var q := (p - medio).abs()
			var t := 1.0 - q.y / r.y
			match tipo:
				"cuatro_aguas", "mansarda":
					t = minf(r.x - q.x, r.y - q.y) / minf(r.x, r.y)
				"mariposa":
					t = 1.0 - t
				"una_pendiente", "aleron_independiente":
					t = (p.y - a.y) / caja.size.y
				"plano":
					t = 0.0
			var mundo := origen + p.rotated(giro)
			return Vector3(mundo.x, y + 0.14 + altura * clampf(t, 0, 1), mundo.y)
		# Los hastiales se apoyan en el muro de origen, no en el voladizo.
		var apoyo := PackedVector2Array()
		for v: Vector2 in contorno:
			apoyo.append((v - origen).rotated(-giro))
		for zona in zonas:
			for pol: PackedVector2Array in Geometry2D.intersect_polygons(apoyo, zona):
				for k in pol.size():
					if not _sobre_borde(pol[k].lerp(pol[k-1], 0.5), apoyo):
						continue
					var va: Vector3 = elevar.call(pol[k-1])
					var vb: Vector3 = elevar.call(pol[k])
					var muestra := Vector2(va.x + vb.x, va.z + vb.z) * 0.5
					var excluido := false
					for hueco: PackedVector2Array in exclusiones:
						if Geometry2D.is_point_in_polygon(muestra, hueco):
							excluido = true
							break
					if not excluido:
						buf.quad(Vector3(va.x, y, va.z), Vector3(vb.x, y, vb.z), vb - Vector3.UP * 0.12, va - Vector3.UP * 0.12, fachada)
		var remates := {}
		for pieza: PackedVector2Array in _recortar_huecos(borde, exclusiones):
			var recorte := PackedVector2Array()
			for v: Vector2 in pieza:
				recorte.append((v - origen).rotated(-giro))
			for zona in zonas:
				for pol: PackedVector2Array in Geometry2D.intersect_polygons(recorte, zona):
					var tris := Geometry2D.triangulate_polygon(pol)
					var verts := PackedVector3Array()
					for p: Vector2 in pol:
						verts.append(elevar.call(p))
					var esp := Vector3.UP * 0.12
					for k in range(0, tris.size(), 3):
						var va := verts[tris[k]]
						var vb := verts[tris[k+1]]
						var vc := verts[tris[k+2]]
						var normal := (vc - va).cross(vb - va).normalized()
						if normal.y < 0:
							normal = -normal
						buf.tri(va, vb, vc, color, normal)
						buf.tri(va-esp, vb-esp, vc-esp, color.darkened(0.3), -normal)
					for k in pol.size():
						var j := (k + 1) % pol.size()
						var va := verts[k]
						var vb := verts[j]
						var punto := pol[k].lerp(pol[j], 0.5)
						var limite := _sobre_borde(punto, local)
						for hueco: PackedVector2Array in exclusiones:
							if _sobre_borde(origen + punto.rotated(giro), hueco):
								limite = true
								break
						if limite:
							_tapacan_borde(buf, va, vb, 0.12, color.darkened(0.28))
							if tipo == "plano":
								_barra_3d(buf, va, vb, 0.14, Materiales.COLOR_BARANDA)
						elif _sobre_borde(punto, zona):
							var llave := punto.snapped(Vector2.ONE * 0.001)
							if not remates.has(llave):
								_caballete_3d(buf, va, vb, 0.10, color.lightened(0.12))
								remates[llave] = true


static func _construir_techo(buf: BufferMalla, doc: Dictionary, techo: Dictionary) -> void:
	var nivel_base := int(techo.get("nivel_base", 0))
	var pl := Datos.obtener_planta(doc, nivel_base)
	if pl.is_empty():
		return
	var poli: PackedVector2Array = techo.get("poligono", PackedVector2Array())
	if poli.size() < 3:
		poli = Topo.envolvente_planta(pl)
	if poli.size() < 3:
		return

	var y_alero := Datos.y_piso(doc, nivel_base) + float(pl.get("altura_muro", 2.7))
	var tipo := str(techo.get("tipo", "dos_aguas"))
	var mat_k := str(techo.get("material", "teja"))
	var col_base: Color = techo.get("color", Materiales.color_techo(mat_k))
	var col := Materiales.aplicar_alfa_techo(mat_k, col_base)
	var col_remate := col.darkened(0.26)
	var col_cumb := col.lightened(0.12)
	var col_canes := Materiales.color_muro("madera").darkened(0.15)
	var col_hastial := Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO)
	if not pl.get("paredes", []).is_empty():
		col_hastial = pl["paredes"][0].get("color_ext", col_hastial)

	var pend := clampf(float(techo.get("pendiente_deg", 24.0)), 2.0, 52.0)
	var alero := clampf(float(techo.get("alero", 0.45)), 0.0, 1.4)
	var ori := float(techo.get("orientacion", 0.0))

	# Trabajar en coordenadas rotadas según `orientacion` para orientar la cumbrera.
	var c := Topo.centroide_poligono(poli)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v: Vector2 in poli:
		var lv := (v - c).rotated(-ori)
		lo.x = minf(lo.x, lv.x)
		lo.y = minf(lo.y, lv.y)
		hi.x = maxf(hi.x, lv.x)
		hi.y = maxf(hi.y, lv.y)

	var box_c := (lo + hi) * 0.5
	var tam := hi - lo
	var hw := maxf(1.0, tam.x * 0.5)
	var hd := maxf(1.0, tam.y * 0.5)
	var to_p := func(lx: float, ly: float, lz: float) -> Vector3:
		var w2 := c + (box_c + Vector2(lx, lz)).rotated(ori)
		return Vector3(w2.x, y_alero + ly, w2.y)

	var h_cumbrera := float(techo.get("altura_manual", 0.0))
	if h_cumbrera <= 0.05:
		var desarrollo := hd + alero
		if tipo in ["una_pendiente", "aleron_independiente"]:
			desarrollo *= 2.0
		elif tipo == "cuatro_aguas":
			desarrollo = minf(hw, hd) + alero
		h_cumbrera = tan(deg_to_rad(pend)) * desarrollo
	h_cumbrera = clampf(h_cumbrera, 0.25, 4.2)

	var superior := Datos.obtener_planta(doc, nivel_base + 1)
	var exclusiones := Topo.huella_exterior_con_grosor(superior)
	var irregular := absf(tam.x * tam.y - Topo.area_poligono(poli)) > 0.005
	if not exclusiones.is_empty() or (irregular and tipo != "plano"):
		if not superior.is_empty():
			y_alero = Datos.y_piso(doc, nivel_base + 1) - 0.01
		# Se evita el voladizo en encuentros con el piso superior.
		if tipo == "aleron_independiente":
			h_cumbrera = minf(h_cumbrera, 0.68)
		_cubierta_recortada(buf, poli, exclusiones, c, ori, y_alero, alero if exclusiones.is_empty() else 0.0, h_cumbrera, tipo, col, col_hastial)
		return

	if tipo == "plano":
		# Losa plana + pretil perimetral con albardilla metálica y gárgola/bajada de agua.
		agregar_losa_poligonal(buf, poli, y_alero + 0.22, 0.24, col, [], true, col_hastial.darkened(0.06))
		var alt_pretil := 0.36
		var col_albardilla := Color(0.32, 0.34, 0.37, Materiales.TIPO_METAL)
		for i in poli.size():
			var pa := poli[i]
			var pb := poli[(i + 1) % poli.size()]
			buf.prisma_orientado(pa, pb, y_alero + 0.20, y_alero + 0.20 + alt_pretil, 0.20, col_hastial, col_hastial, col_remate)
			buf.prisma_orientado(pa, pb, y_alero + 0.20 + alt_pretil, y_alero + 0.25 + alt_pretil, 0.25, col_albardilla, col_albardilla, col_albardilla)
		var p_baj_pl := Vector3(poli[0].x, y_alero + 0.12, poli[0].y)
		_barra_3d(buf, p_baj_pl, Vector3(p_baj_pl.x, 0.02, p_baj_pl.z), 0.072, col_albardilla)
		return

	if tipo == "una_pendiente" or tipo == "aleron_independiente":
		var es_aleron := (tipo == "aleron_independiente")
		var pend_eff := minf(pend, 18.0) if es_aleron else pend
		var h_p := clampf(tan(deg_to_rad(pend_eff)) * (hd * 2.0), 0.38, 3.2) if es_aleron else maxf(0.45, h_cumbrera * 0.95)
		var al_sup := 0.08 if es_aleron else alero
		var e0: Vector3 = to_p.call(-hw - alero, -0.04, -hd - alero)
		var e1: Vector3 = to_p.call(hw + alero, -0.04, -hd - alero)
		var e2: Vector3 = to_p.call(hw + alero, h_p, hd + al_sup)
		var e3: Vector3 = to_p.call(-hw - alero, h_p, hd + al_sup)
		_faldon_con_relieve(buf, e0, e1, e2, e3, col, mat_k)
		buf.quad(e0 + Vector3.DOWN * 0.13, e3 + Vector3.DOWN * 0.13, e2 + Vector3.DOWN * 0.13, e1 + Vector3.DOWN * 0.13, col_remate)
		_tapacan_borde(buf, e0, e1, 0.14, col_remate)
		_tapacan_borde(buf, e2, e3, 0.14, col_remate)
		_tapacan_borde(buf, e3, e0, 0.14, col_remate)
		_tapacan_borde(buf, e1, e2, 0.14, col_remate)
		_canes_bajo_alero(buf, e0, e1, to_p.call(-hw, 0.0, -hd), to_p.call(hw, 0.0, -hd), col_canes)
		_canaleta_y_bajada(buf, e0, e1, to_p.call(-hw - 0.06, 0.0, -hd - 0.06), true)
		if es_aleron:
			# Babeta/flashing metálico superior de encuentro con muro principal.
			_caballete_3d(buf, e3, e2, 0.12, Color(0.30, 0.32, 0.35, Materiales.TIPO_METAL))
		# Muros bajo cubierta (cierran triángulos laterales y frente alto)
		var h_muro_sup := h_p * (hd / maxf(0.2, hd + al_sup))
		var w0: Vector3 = to_p.call(-hw, 0.0, -hd)
		var w1: Vector3 = to_p.call(hw, 0.0, -hd)
		var w2: Vector3 = to_p.call(hw, h_muro_sup, hd)
		var w3: Vector3 = to_p.call(-hw, h_muro_sup, hd)
		buf.quad(w3, w2, to_p.call(hw, 0.0, hd), to_p.call(-hw, 0.0, hd), col_hastial)
		buf.tri(w0, to_p.call(-hw, 0.0, hd), w3, col_hastial)
		buf.tri(w1, w2, to_p.call(hw, 0.0, hd), col_hastial)
		return

	if tipo == "cuatro_aguas":
		var rx := maxf(0.0, hw - hd)
		var e0c: Vector3 = to_p.call(-hw - alero, -0.04, -hd - alero)
		var e1c: Vector3 = to_p.call(hw + alero, -0.04, -hd - alero)
		var e2c: Vector3 = to_p.call(hw + alero, -0.04, hd + alero)
		var e3c: Vector3 = to_p.call(-hw - alero, -0.04, hd + alero)
		var r0c: Vector3 = to_p.call(-rx, h_cumbrera, 0.0)
		var r1c: Vector3 = to_p.call(rx, h_cumbrera, 0.0)
		_faldon_con_relieve(buf, e3c, e2c, r1c, r0c, col, mat_k)
		_faldon_con_relieve(buf, e1c, e0c, r0c, r1c, col, mat_k)
		_faldon_tri_con_relieve(buf, e0c, e3c, r0c, col.darkened(0.04), mat_k)
		_faldon_tri_con_relieve(buf, e2c, e1c, r1c, col.darkened(0.04), mat_k)
		# Soffit inferior + tapacanes moldurados + canes
		buf.quad(e0c + Vector3.DOWN * 0.12, e1c + Vector3.DOWN * 0.12, e2c + Vector3.DOWN * 0.12, e3c + Vector3.DOWN * 0.12, col_remate)
		for par_e: Array in [[e0c, e1c], [e1c, e2c], [e2c, e3c], [e3c, e0c]]:
			_tapacan_borde(buf, par_e[0], par_e[1], 0.13, col_remate)
		_canes_bajo_alero(buf, e0c, e1c, to_p.call(-hw, 0.0, -hd), to_p.call(hw, 0.0, -hd), col_canes)
		_canes_bajo_alero(buf, e2c, e3c, to_p.call(hw, 0.0, hd), to_p.call(-hw, 0.0, hd), col_canes)
		# Cumbrera y 4 limatesas tridimensionales
		_caballete_3d(buf, r0c, r1c, 0.16, col_cumb)
		for lim: Array in [[e0c, r0c], [e3c, r0c], [e1c, r1c], [e2c, r1c]]:
			_caballete_3d(buf, lim[0], lim[1], 0.12, col_cumb)
		_canaleta_y_bajada(buf, e0c, e1c, to_p.call(-hw - 0.06, 0.0, -hd - 0.06), true)
		_canaleta_y_bajada(buf, e2c, e3c, to_p.call(hw + 0.06, 0.0, hd + 0.06), true)
		return

	if tipo == "mansarda":
		# Mansarda de doble pendiente: faldón perimetral empinado + cornisa intermedia + coronación a 4 aguas.
		var h_quiebre := clampf(h_cumbrera * 0.66, 0.55, 2.3)
		var h_top := maxf(h_quiebre + 0.34, h_cumbrera * 1.02)
		var inset_x := minf(hw * 0.42, maxf(0.45, h_quiebre * 0.52))
		var inset_z := minf(hd * 0.42, maxf(0.45, h_quiebre * 0.52))
		var hw_m := maxf(0.45, hw - inset_x)
		var hd_m := maxf(0.45, hd - inset_z)
		var e0m: Vector3 = to_p.call(-hw - alero, -0.04, -hd - alero)
		var e1m: Vector3 = to_p.call(hw + alero, -0.04, -hd - alero)
		var e2m: Vector3 = to_p.call(hw + alero, -0.04, hd + alero)
		var e3m: Vector3 = to_p.call(-hw - alero, -0.04, hd + alero)
		var m0: Vector3 = to_p.call(-hw_m, h_quiebre, -hd_m)
		var m1: Vector3 = to_p.call(hw_m, h_quiebre, -hd_m)
		var m2: Vector3 = to_p.call(hw_m, h_quiebre, hd_m)
		var m3: Vector3 = to_p.call(-hw_m, h_quiebre, hd_m)
		_faldon_con_relieve(buf, e0m, e1m, m1, m0, col, mat_k)
		_faldon_con_relieve(buf, e1m, e2m, m2, m1, col.darkened(0.03), mat_k)
		_faldon_con_relieve(buf, e2m, e3m, m3, m2, col, mat_k)
		_faldon_con_relieve(buf, e3m, e0m, m0, m3, col.darkened(0.03), mat_k)
		# Cornisa / moldura intermedia y aristas de quiebre
		for pm_e: Array in [[m0, m1], [m1, m2], [m2, m3], [m3, m0]]:
			_caballete_3d(buf, pm_e[0], pm_e[1], 0.13, col_remate.lightened(0.14))
		for ar_m: Array in [[e0m, m0], [e1m, m1], [e2m, m2], [e3m, m3]]:
			_caballete_3d(buf, ar_m[0], ar_m[1], 0.11, col_cumb)
		# Coronación superior suave
		var rx_m := maxf(0.0, hw_m - hd_m)
		var r0m: Vector3 = to_p.call(-rx_m, h_top, 0.0)
		var r1m: Vector3 = to_p.call(rx_m, h_top, 0.0)
		_faldon_con_relieve(buf, m3, m2, r1m, r0m, col.lightened(0.04), mat_k)
		_faldon_con_relieve(buf, m1, m0, r0m, r1m, col.lightened(0.04), mat_k)
		_faldon_tri_con_relieve(buf, m0, m3, r0m, col, mat_k)
		_faldon_tri_con_relieve(buf, m2, m1, r1m, col, mat_k)
		_caballete_3d(buf, r0m, r1m, 0.15, col_cumb)
		buf.quad(e0m + Vector3.DOWN * 0.12, e1m + Vector3.DOWN * 0.12, e2m + Vector3.DOWN * 0.12, e3m + Vector3.DOWN * 0.12, col_remate)
		for par_m: Array in [[e0m, e1m], [e1m, e2m], [e2m, e3m], [e3m, e0m]]:
			_tapacan_borde(buf, par_m[0], par_m[1], 0.13, col_remate)
		_canaleta_y_bajada(buf, e0m, e1m, to_p.call(-hw - 0.06, 0.0, -hd - 0.06), true)
		_canaleta_y_bajada(buf, e2m, e3m, to_p.call(hw + 0.06, 0.0, hd + 0.06), true)
		return

	if tipo == "mariposa":
		# Techo mariposa (V invertida contemporánea): bordes exteriores altos y lima hoya central con canalón.
		var h_ala := clampf(h_cumbrera * 0.72, 0.42, 2.4)
		var h_valle := 0.14
		var b0: Vector3 = to_p.call(-hw - alero, h_ala, -hd - alero)
		var b1: Vector3 = to_p.call(hw + alero, h_ala, -hd - alero)
		var b2: Vector3 = to_p.call(hw + alero, h_ala, hd + alero)
		var b3: Vector3 = to_p.call(-hw - alero, h_ala, hd + alero)
		var v0: Vector3 = to_p.call(-hw - alero, h_valle, 0.0)
		var v1: Vector3 = to_p.call(hw + alero, h_valle, 0.0)
		_faldon_con_relieve(buf, v0, v1, b1, b0, col, mat_k)
		_faldon_con_relieve(buf, v1, v0, b3, b2, col, mat_k)
		# Soffits inferiores de ambas alas
		buf.quad(b0 + Vector3.DOWN * 0.12, b1 + Vector3.DOWN * 0.12, v1 + Vector3.DOWN * 0.12, v0 + Vector3.DOWN * 0.12, col_remate)
		buf.quad(b2 + Vector3.DOWN * 0.12, b3 + Vector3.DOWN * 0.12, v0 + Vector3.DOWN * 0.12, v1 + Vector3.DOWN * 0.12, col_remate)
		_tapacan_borde(buf, b0, b1, 0.14, col_remate)
		_tapacan_borde(buf, b2, b3, 0.14, col_remate)
		_tapacan_borde(buf, b0, v0, 0.13, col_remate)
		_tapacan_borde(buf, v0, b3, 0.13, col_remate)
		_tapacan_borde(buf, v1, b1, 0.13, col_remate)
		_tapacan_borde(buf, b2, v1, 0.13, col_remate)
		# Canalón colector central en V + bajada posterior
		var col_can_v := Color(0.24, 0.26, 0.29, Materiales.TIPO_METAL)
		_barra_3d(buf, v0 + Vector3.UP * 0.02, v1 + Vector3.UP * 0.02, 0.18, col_can_v)
		var p_baj_v: Vector3 = to_p.call(-hw - 0.06, 0.0, 0.0)
		_barra_3d(buf, Vector3(p_baj_v.x, y_alero + h_valle, p_baj_v.z), Vector3(p_baj_v.x, 0.02, p_baj_v.z), 0.075, col_can_v)
		# Muros bajo cubierta en ambos laterales (perfil en V) y muros altos frontales/traseros
		var h_muro_ext := h_ala * (hd / maxf(0.2, hd + alero))
		buf.quad(to_p.call(-hw, h_muro_ext, -hd), to_p.call(hw, h_muro_ext, -hd), to_p.call(hw, 0.0, -hd), to_p.call(-hw, 0.0, -hd), col_hastial)
		buf.quad(to_p.call(hw, h_muro_ext, hd), to_p.call(-hw, h_muro_ext, hd), to_p.call(-hw, 0.0, hd), to_p.call(hw, 0.0, hd), col_hastial)
		for sx_m: float in [-hw, hw]:
			buf.quad(to_p.call(sx_m, 0.0, -hd), to_p.call(sx_m, 0.0, 0.0), to_p.call(sx_m, h_valle, 0.0), to_p.call(sx_m, h_muro_ext, -hd), col_hastial)
			buf.quad(to_p.call(sx_m, 0.0, 0.0), to_p.call(sx_m, 0.0, hd), to_p.call(sx_m, h_muro_ext, hd), to_p.call(sx_m, h_valle, 0.0), col_hastial)
		return

	# Dos aguas y Hastial / Frontón clásico (`fronton`)
	var es_fronton := (tipo == "fronton")
	var al_x := (alero * 1.15) if es_fronton else (alero * 0.65)
	var a0: Vector3 = to_p.call(-hw - al_x, -0.04, -hd - alero)
	var a1: Vector3 = to_p.call(hw + al_x, -0.04, -hd - alero)
	var a2: Vector3 = to_p.call(hw + al_x, -0.04, hd + alero)
	var a3: Vector3 = to_p.call(-hw - al_x, -0.04, hd + alero)
	var c0: Vector3 = to_p.call(-hw - al_x, h_cumbrera, 0.0)
	var c1: Vector3 = to_p.call(hw + al_x, h_cumbrera, 0.0)

	_faldon_con_relieve(buf, a3, a2, c1, c0, col, mat_k)
	_faldon_con_relieve(buf, a1, a0, c0, c1, col, mat_k)
	# Soffit inferior bajo ambos faldones
	buf.quad(a0 + Vector3.DOWN * 0.12, a1 + Vector3.DOWN * 0.12, c1 + Vector3.DOWN * 0.12, c0 + Vector3.DOWN * 0.12, col_remate)
	buf.quad(a2 + Vector3.DOWN * 0.12, a3 + Vector3.DOWN * 0.12, c0 + Vector3.DOWN * 0.12, c1 + Vector3.DOWN * 0.12, col_remate)
	# Tapacanes horizontales de alero + tapacanes inclinados de hastial (bargeboards)
	_tapacan_borde(buf, a0, a1, 0.13, col_remate)
	_tapacan_borde(buf, a2, a3, 0.13, col_remate)
	_tapacan_borde(buf, a0, c0, 0.14, col_remate)
	_tapacan_borde(buf, c0, a3, 0.14, col_remate)
	_tapacan_borde(buf, c1, a1, 0.14, col_remate)
	_tapacan_borde(buf, a2, c1, 0.14, col_remate)
	_canes_bajo_alero(buf, a0, a1, to_p.call(-hw, 0.0, -hd), to_p.call(hw, 0.0, -hd), col_canes)
	_canes_bajo_alero(buf, a2, a3, to_p.call(hw, 0.0, hd), to_p.call(-hw, 0.0, hd), col_canes)
	# Canaletas y bajadas de agua hasta la cota base (y = 0)
	_canaleta_y_bajada(buf, a0, a1, to_p.call(-hw - 0.06, 0.0, -hd - 0.06), true)
	_canaleta_y_bajada(buf, a2, a3, to_p.call(hw + 0.06, 0.0, hd + 0.06), true)
	# Hastiales cerrados sobre los muros extremos
	var h0: Vector3 = to_p.call(-hw, 0.0, -hd)
	var h1: Vector3 = to_p.call(-hw, 0.0, hd)
	var hc0: Vector3 = to_p.call(-hw, h_cumbrera - 0.03, 0.0)
	buf.tri(h0, h1, hc0, col_hastial)
	var h2: Vector3 = to_p.call(hw, 0.0, hd)
	var h3: Vector3 = to_p.call(hw, 0.0, -hd)
	var hc1: Vector3 = to_p.call(hw, h_cumbrera - 0.03, 0.0)
	buf.tri(h2, h3, hc1, col_hastial)
	if es_fronton:
		# Molduras clásicas de frontón: cornisa horizontal de base, cornisas inclinadas dobles y celosía de ventilación.
		var col_corn := col_hastial.lightened(0.14)
		var col_cel := Color(0.24, 0.25, 0.28, Materiales.TIPO_METAL)
		for sx_f: float in [-hw, hw]:
			var sgn := -1.0 if sx_f < 0.0 else 1.0
			var x_ext := sx_f + sgn * 0.08
			var fb0: Vector3 = to_p.call(x_ext, 0.0, -hd - alero * 0.55)
			var fb1: Vector3 = to_p.call(x_ext, 0.0, hd + alero * 0.55)
			var ftop: Vector3 = to_p.call(x_ext, h_cumbrera - 0.02, 0.0)
			_barra_3d(buf, fb0, fb1, 0.14, col_corn)
			_barra_3d(buf, fb0, ftop, 0.13, col_corn)
			_barra_3d(buf, fb1, ftop, 0.13, col_corn)
			# Celosía / rosetón de ventilación en el tímpano
			var p_vent: Vector3 = to_p.call(sx_f + sgn * 0.05, h_cumbrera * 0.44, 0.0)
			buf.caja(p_vent, Vector3(0.10, 0.42, 0.42), col_corn, -ori)
			buf.caja(p_vent + (to_p.call(sgn * 0.03, 0.0, 0.0) - to_p.call(0.0, 0.0, 0.0)), Vector3(0.08, 0.30, 0.30), col_cel, -ori)
	# Cumbrera 3D
	_caballete_3d(buf, c0, c1, 0.17 if es_fronton else 0.15, col_cumb)


# --- Patios y elementos exteriores (sin cierres perimetrales) ---

## Dos anillos desfasados y polos producen una copa facetada con luz por cara.
static func _follaje(buf: BufferMalla, centro: Vector3, tam: Vector3, col: Color, giro: float) -> void:
	var r := tam * 0.5
	var abajo := centro - Vector3.UP * r.y
	var arriba := centro + Vector3.UP * r.y
	var inf := PackedVector3Array()
	var sup := PackedVector3Array()
	for i in 6:
		var ang := giro + TAU * float(i) / 6.0
		var factor := 0.88 + 0.11 * sin(ang * 4.0)
		inf.append(centro + Vector3(cos(ang) * factor, -0.38, sin(ang) * factor) * r)
		sup.append(centro + Vector3(cos(ang+0.4) * 0.85, 0.42 + 0.1 * factor, sin(ang+0.4) * 0.85) * r)
	for i in 6:
		buf.tri(abajo, inf[i], inf[i-1], col.darkened(0.13))
		buf.tri(inf[i-1], inf[i], sup[i-1], col)
		buf.tri(sup[i-1], inf[i], sup[i], col.lightened(0.025))
		buf.tri(sup[i-1], sup[i], arriba, col.lightened(0.06))


static func _construir_elemento_exterior_malla(buf: BufferMalla, tipo: String, c: Vector2, y_suelo: float, rot: float, w: float, l: float, h: float, col: Color, colisiones: Array = []) -> void:
	match tipo:
		"sendero", "entrada_vehicular", "estacionamiento":
			buf.caja(Vector3(c.x, y_suelo + h * 0.5, c.y), Vector3(w, h, l), col, -rot)
			if tipo == "estacionamiento":
				var col_lin := Color(0.95, 0.80, 0.22, Materiales.TIPO_PINTURA)
				for sx_l: float in [-w * 0.44, w * 0.44]:
					var pl_e := c + Vector2(sx_l, 0.0).rotated(rot)
					buf.caja(Vector3(pl_e.x, y_suelo + h + 0.012, pl_e.y), Vector3(0.09, 0.02, l * 0.88), col_lin, -rot)
		"terraza":
			var alt_t := maxf(0.14, h)
			buf.caja(Vector3(c.x, y_suelo + alt_t * 0.5, c.y), Vector3(w, alt_t, l), col.darkened(0.16), -rot)
			var tablas := clampi(roundi(l / 0.22), 2, 28)
			for i in tablas:
				var tabla := c + Vector2(0, l * ((float(i) + 0.5) / tablas - 0.5)).rotated(rot)
				buf.caja(Vector3(tabla.x, y_suelo + alt_t + 0.018, tabla.y), Vector3(w + 0.035, 0.04, l / tablas - 0.009), col.darkened(0.04 * (i % 3)), -rot)
			colisiones.append({"centro": Vector3(c.x, y_suelo + alt_t * 0.5 + 0.04, c.y), "tam": Vector3(w, alt_t, l), "rot_y": -rot})
		"jardinera":
			var col_p := Materiales.color_exterior("adoquines")
			buf.caja(Vector3(c.x, y_suelo + h * 0.5, c.y), Vector3(w, h, l), col_p, -rot)
			buf.caja(Vector3(c.x, y_suelo + h + 0.03, c.y), Vector3(w + 0.08, 0.06, l + 0.08), col_p.lightened(0.1), -rot)
			buf.caja(Vector3(c.x, y_suelo + h + 0.032, c.y), Vector3(maxf(0.2, w - 0.16), 0.08, maxf(0.2, l - 0.16)), Materiales.color_exterior("tierra"), -rot)
			var n_arb := maxi(2, int(w / 0.62))
			for k in n_arb:
				var ox := -w * 0.36 + (w * 0.72) * (float(k) / float(maxi(1, n_arb - 1)))
				var ap := c + Vector2(ox, 0.0).rotated(rot)
				var alt_a := 0.32 + 0.10 * float(k % 2)
				_follaje(buf, Vector3(ap.x, y_suelo + h + alt_a * 0.5 + 0.04, ap.y), Vector3(0.36, alt_a, 0.36), Materiales.COLOR_VEGETACION, -rot + float(k) * 0.45)
				_follaje(buf, Vector3(ap.x, y_suelo + h + alt_a * 0.75 + 0.08, ap.y), Vector3(0.24, alt_a * 0.55, 0.24), Materiales.COLOR_VEGETACION.lightened(0.12), -rot + float(k) * 0.9)
			colisiones.append({"centro": Vector3(c.x, y_suelo + h * 0.5, c.y), "tam": Vector3(w + 0.06, h + 0.25, l + 0.06), "rot_y": -rot})
		"cobertizo", "porche":
			var alt_p := maxf(2.2, h)
			var col_mad := Materiales.color_muro("madera")
			var col_basa := Materiales.COLOR_CIMIENTO
			var col_t := Materiales.color_techo("zinc")
			buf.caja(Vector3(c.x, y_suelo + 0.08, c.y), Vector3(w, 0.16, l), col, -rot)
			for sx: float in [-w * 0.45, w * 0.45]:
				for sz: float in [-l * 0.45, l * 0.45]:
					var pp := c + Vector2(sx, sz).rotated(rot)
					buf.caja(Vector3(pp.x, y_suelo + 0.22, pp.y), Vector3(0.24, 0.18, 0.24), col_basa, -rot)
					buf.caja(Vector3(pp.x, y_suelo + 0.16 + (alt_p - 0.16) * 0.5, pp.y), Vector3(0.14, alt_p - 0.16, 0.14), col_mad, -rot)
					colisiones.append({"centro": Vector3(pp.x, y_suelo + alt_p * 0.5, pp.y), "tam": Vector3(0.24, alt_p, 0.24), "rot_y": -rot})
			for sz_v: float in [-l * 0.45, l * 0.45]:
				var pv := c + Vector2(0.0, sz_v).rotated(rot)
				buf.caja(Vector3(pv.x, y_suelo + alt_p - 0.04, pv.y), Vector3(w + 0.16, 0.16, 0.14), col_mad.darkened(0.12), -rot)
			for sx_v: float in [-w * 0.45, w * 0.45]:
				var pvx := c + Vector2(sx_v, 0.0).rotated(rot)
				buf.caja(Vector3(pvx.x, y_suelo + alt_p - 0.04, pvx.y), Vector3(0.14, 0.16, l + 0.16), col_mad.darkened(0.12), -rot)
			buf.caja(Vector3(c.x, y_suelo + alt_p + 0.08, c.y), Vector3(w + 0.36, 0.11, l + 0.36), col_t, -rot)
			var pf := c + Vector2(0.0, (l + 0.36) * 0.5).rotated(rot)
			buf.caja(Vector3(pf.x, y_suelo + alt_p + 0.05, pf.y), Vector3(w + 0.36, 0.14, 0.06), col_t.darkened(0.24), -rot)
		"quincho":
			var alt_q := maxf(2.4, h)
			var col_mad_q := Materiales.color_muro("madera")
			var col_lad_q := Materiales.color_muro("ladrillo")
			var col_met_q := Color(0.22, 0.24, 0.27, Materiales.TIPO_METAL)
			var col_zinc_q := Materiales.color_techo("zinc")
			# Radier de piedra/cerámica + 4 pilares de madera + cubierta inclinada
			buf.caja(Vector3(c.x, y_suelo + 0.09, c.y), Vector3(w, 0.18, l), Materiales.color_exterior("ceramica_ext"), -rot)
			for sx_q: float in [-w * 0.44, w * 0.44]:
				for sz_q: float in [-l * 0.42, l * 0.42]:
					var pq := c + Vector2(sx_q, sz_q).rotated(rot)
					buf.caja(Vector3(pq.x, y_suelo + 0.18 + (alt_q - 0.22) * 0.5, pq.y), Vector3(0.15, alt_q - 0.22, 0.15), col_mad_q, -rot)
					colisiones.append({"centro": Vector3(pq.x, y_suelo + alt_q * 0.5, pq.y), "tam": Vector3(0.22, alt_q, 0.22), "rot_y": -rot})
			buf.caja(Vector3(c.x, y_suelo + alt_q + 0.04, c.y), Vector3(w + 0.34, 0.12, l + 0.34), col_zinc_q, -rot)
			# Parrilla de ladrillo + cámara de brasas + campana y chimenea + mesón lateral
			var p_parr := c + Vector2(-w * 0.20, -l * 0.24).rotated(rot)
			buf.caja(Vector3(p_parr.x, y_suelo + 0.54, p_parr.y), Vector3(w * 0.44, 0.76, 0.74), col_lad_q, -rot)
			var respaldo := p_parr + Vector2(0, -0.28).rotated(rot)
			buf.caja(Vector3(respaldo.x, y_suelo + 1.12, respaldo.y), Vector3(w * 0.44, 0.54, 0.14), col_lad_q.darkened(0.08), -rot)
			buf.caja(Vector3(p_parr.x, y_suelo + 0.94, p_parr.y), Vector3(w * 0.36, 0.05, 0.58), col_met_q, -rot)
			buf.caja(Vector3(p_parr.x, y_suelo + 1.66, p_parr.y), Vector3(w * 0.42, 0.48, 0.68), col_met_q, -rot)
			for i in 9:
				var barra := p_parr + Vector2((i - 4) * w * 0.04, 0).rotated(rot)
				buf.caja(Vector3(barra.x, y_suelo + 0.98, barra.y), Vector3(0.025, 0.035, 0.56), col_met_q.lightened(0.28), -rot)
			buf.caja(Vector3(p_parr.x, y_suelo + (alt_q + 2.72) * 0.5, p_parr.y), Vector3(0.30, alt_q - 0.98, 0.30), col_met_q, -rot)
			buf.caja(Vector3(p_parr.x, y_suelo + alt_q + 0.88, p_parr.y), Vector3(0.42, 0.07, 0.42), col_met_q.lightened(0.1), -rot)
			var p_meson := c + Vector2(w * 0.24, -l * 0.24).rotated(rot)
			buf.caja(Vector3(p_meson.x, y_suelo + 0.52, p_meson.y), Vector3(w * 0.36, 0.72, 0.66), col_lad_q.lightened(0.06), -rot)
			buf.caja(Vector3(p_meson.x, y_suelo + 0.91, p_meson.y), Vector3(w * 0.38, 0.07, 0.72), Materiales.COLOR_CIMIENTO.lightened(0.16), -rot)
			var cava := c + Vector2(0, -l * 0.24).rotated(rot)
			colisiones.append({"centro": Vector3(cava.x, y_suelo + 1.0, cava.y), "tam": Vector3(w * 0.85, 1.9, 0.78), "rot_y": -rot})
		"piscina":
			var col_borde := Color(0.84, 0.81, 0.74, Materiales.TIPO_PIEDRA)
			var col_vaso := Color(0.12, 0.44, 0.62, Materiales.TIPO_PINTURA)
			var col_agua := Color(0.18, 0.62, 0.78, Materiales.TIPO_VIDRIO)
			var col_inox := Color(0.76, 0.79, 0.82, Materiales.TIPO_METAL)
			var esp_b := 0.28
			var alt_b := maxf(0.22, h)
			# Vaso interior y lámina de agua
			buf.caja(Vector3(c.x, y_suelo + 0.05, c.y), Vector3(maxf(0.8, w - esp_b * 1.4), 0.10, maxf(0.8, l - esp_b * 1.4)), col_vaso, -rot)
			var eje := Basis(Vector3.UP, -rot)
			var cx := eje * Vector3.RIGHT * (w * 0.5 - esp_b + 0.01)
			var cz := eje * Vector3.BACK * (l * 0.5 - esp_b + 0.01)
			var agua := Vector3(c.x, y_suelo + alt_b - 0.048, c.y)
			buf.quad(agua - cx - cz, agua + cx - cz, agua + cx + cz, agua - cx + cz, col_agua, Vector3.UP, Vector2(-6,0))
			# 4 bordes perimetrales atérmicos
			for sz_p: float in [-(l - esp_b) * 0.5, (l - esp_b) * 0.5]:
				var pbz := c + Vector2(0.0, sz_p).rotated(rot)
				buf.caja(Vector3(pbz.x, y_suelo + alt_b * 0.5, pbz.y), Vector3(w, alt_b, esp_b), col_borde, -rot)
			for sx_p: float in [-(w - esp_b) * 0.5, (w - esp_b) * 0.5]:
				var pbx := c + Vector2(sx_p, 0.0).rotated(rot)
				buf.caja(Vector3(pbx.x, y_suelo + alt_b * 0.5, pbx.y), Vector3(esp_b, alt_b, maxf(0.4, l - esp_b * 2.0)), col_borde, -rot)
			# Escalerilla cromada en esquina
			var base := agua + eje * Vector3(w * 0.32, 0, l * 0.5 - esp_b * 0.5)
			for dx: float in [-0.22, 0.22]:
				var origen := base + eje * Vector3.RIGHT * dx
				var inicio := origen + Vector3.UP * 0.56
				var fin := inicio + eje * Vector3.FORWARD * 0.38
				_barra_3d(buf, origen, inicio, 0.045, col_inox)
				_barra_3d(buf, inicio, fin, 0.045, col_inox)
				_barra_3d(buf, fin, fin + Vector3.DOWN * 0.64, 0.045, col_inox)
			buf.caja(base + eje * Vector3(0, 0.10, -0.38), Vector3(0.48, 0.035, 0.12), col_inox, -rot)
			colisiones.append({"centro": Vector3(c.x, y_suelo + 0.5, c.y), "tam": Vector3(w, 1.0, l), "rot_y": -rot})
		"arbol_nativo", "arbol_frutal":
			var es_frutal := (tipo == "arbol_frutal")
			var alt_a := maxf(2.2, h)
			var col_tronco := Color(0.36, 0.25, 0.16, Materiales.TIPO_MADERA)
			var col_hoja := Color(0.22, 0.42, 0.18, Materiales.TIPO_PINTURA) if not es_frutal else Color(0.25, 0.48, 0.20, Materiales.TIPO_PINTURA)
			# Alcorque de piedra + tronco + ramas
			buf.caja(Vector3(c.x, y_suelo + 0.07, c.y), Vector3(0.84, 0.14, 0.84), Materiales.COLOR_ZOCALO_BASE, -rot)
			buf.caja(Vector3(c.x, y_suelo + 0.09, c.y), Vector3(0.64, 0.13, 0.64), Materiales.color_exterior("tierra"), -rot)
			var h_tr := alt_a * 0.44
			buf.caja(Vector3(c.x, y_suelo + h_tr * 0.5 + 0.08, c.y), Vector3(0.24 if not es_frutal else 0.18, h_tr, 0.24 if not es_frutal else 0.18), col_tronco, -rot)
			for i in 4:
				var extremo := c + Vector2.from_angle(rot + i * 2.4) * w * 0.22
				_barra_3d(buf, Vector3(c.x, y_suelo + h_tr * 0.65, c.y), Vector3(extremo.x, y_suelo + alt_a * 0.55, extremo.y), 0.095, col_tronco)
			# Copa multicapa orgánica
			var r_copa := maxf(0.85, w * 0.46)
			var capas := [
				[Vector3(0.0, alt_a * 0.58, 0.0), Vector3(r_copa * 1.55, alt_a * 0.30, r_copa * 1.48), col_hoja, 0.15],
				[Vector3(0.18 * r_copa, alt_a * 0.72, -0.14 * r_copa), Vector3(r_copa * 1.28, alt_a * 0.28, r_copa * 1.22), col_hoja.lightened(0.08), 0.62],
				[Vector3(-0.16 * r_copa, alt_a * 0.68, 0.18 * r_copa), Vector3(r_copa * 1.18, alt_a * 0.25, r_copa * 1.16), col_hoja.darkened(0.07), 1.05],
				[Vector3(0.0, alt_a * 0.86, 0.0), Vector3(r_copa * 0.88, alt_a * 0.22, r_copa * 0.88), col_hoja.lightened(0.14), 0.38],
			]
			for cp_i: Array in capas:
				var off_c: Vector3 = cp_i[0]
				var p_cp := c + Vector2(off_c.x, off_c.z).rotated(rot)
				_follaje(buf, Vector3(p_cp.x, y_suelo + off_c.y, p_cp.y), cp_i[1], cp_i[2], -rot + float(cp_i[3]))
			if es_frutal:
				var col_fruta := Color(0.95, 0.68, 0.14, Materiales.TIPO_PINTURA)
				for fi in 8:
					var ang_f := rot + TAU * float(fi) / 8.0
					var pf_a := c + Vector2.from_angle(ang_f) * (r_copa * 0.64)
					var yf_a := y_suelo + alt_a * (0.55 + 0.14 * float(fi % 2))
					buf.caja(Vector3(pf_a.x, yf_a, pf_a.y), Vector3(0.11, 0.11, 0.11), col_fruta, -ang_f)
			colisiones.append({"centro": Vector3(c.x, y_suelo + h_tr * 0.5, c.y), "tam": Vector3(0.45, alt_a * 0.7, 0.45), "rot_y": -rot})
		"arbusto":
			var col_arb := Color(0.24, 0.44, 0.19, Materiales.TIPO_PINTURA)
			var col_flor := Color(0.90, 0.36, 0.34, Materiales.TIPO_PINTURA)
			var n_bl := maxi(2, int(w / 0.55))
			for bi in n_bl:
				var ox_b := -w * 0.32 + (w * 0.64) * (float(bi) / float(maxi(1, n_bl - 1)))
				var pb_a := c + Vector2(ox_b, 0.0).rotated(rot)
				var hb_a := h * (0.82 + 0.18 * float((bi + 1) % 2))
				_follaje(buf, Vector3(pb_a.x, y_suelo + hb_a * 0.48, pb_a.y), Vector3(0.68, hb_a * 0.86, l * 0.88), col_arb, -rot + float(bi) * 0.35)
				_follaje(buf, Vector3(pb_a.x, y_suelo + hb_a * 0.78, pb_a.y), Vector3(0.46, hb_a * 0.42, l * 0.62), col_arb.lightened(0.10), -rot + float(bi) * 0.75)
				buf.caja(Vector3(pb_a.x, y_suelo + hb_a * 0.96, pb_a.y), Vector3(0.12, 0.10, 0.12), col_flor, -rot)
			colisiones.append({"centro": Vector3(c.x, y_suelo + h * 0.5, c.y), "tam": Vector3(w, h, l), "rot_y": -rot})
		"maceta":
			var col_greda := Color(0.68, 0.36, 0.22, Materiales.TIPO_ESTUCO)
			var h_mac := h * 0.52
			buf.caja(Vector3(c.x, y_suelo + h_mac * 0.28, c.y), Vector3(w * 0.70, h_mac * 0.56, l * 0.70), col_greda.darkened(0.08), -rot)
			buf.caja(Vector3(c.x, y_suelo + h_mac * 0.72, c.y), Vector3(w * 0.88, h_mac * 0.44, l * 0.88), col_greda, -rot)
			buf.caja(Vector3(c.x, y_suelo + h_mac, c.y), Vector3(w, 0.08, l), col_greda.lightened(0.08), -rot)
			buf.caja(Vector3(c.x, y_suelo + h_mac + 0.03, c.y), Vector3(w * 0.80, 0.05, l * 0.80), Materiales.color_exterior("tierra"), -rot)
			_follaje(buf, Vector3(c.x, y_suelo + h_mac + h * 0.24, c.y), Vector3(w * 0.74, h * 0.42, l * 0.74), Materiales.COLOR_VEGETACION, -rot + 0.35)
			_follaje(buf, Vector3(c.x, y_suelo + h_mac + h * 0.42, c.y), Vector3(w * 0.48, h * 0.28, l * 0.48), Materiales.COLOR_VEGETACION.lightened(0.14), -rot + 0.8)
			colisiones.append({"centro": Vector3(c.x, y_suelo + h * 0.5, c.y), "tam": Vector3(w, h, l), "rot_y": -rot})
		"banca":
			var col_fierro := Color(0.18, 0.20, 0.22, Materiales.TIPO_METAL)
			var col_liston := Color(0.54, 0.36, 0.21, Materiales.TIPO_MADERA)
			for sx_b: float in [-w * 0.42, w * 0.42]:
				for sz_b: float in [-l * 0.36, l * 0.36]:
					var p_pata := c + Vector2(sx_b, sz_b).rotated(rot)
					buf.caja(Vector3(p_pata.x, y_suelo + 0.23, p_pata.y), Vector3(0.06, 0.46, 0.06), col_fierro, -rot)
				var p_ap := c + Vector2(sx_b, 0.0).rotated(rot)
				buf.caja(Vector3(p_ap.x, y_suelo + 0.60, p_ap.y), Vector3(0.06, 0.05, l * 0.82), col_fierro, -rot)
				var p_resp_s := c + Vector2(sx_b, -l * 0.36).rotated(rot)
				buf.caja(Vector3(p_resp_s.x, y_suelo + 0.66, p_resp_s.y), Vector3(0.06, 0.42, 0.06), col_fierro, -rot)
			for li in 3:
				var oz_l := -l * 0.24 + float(li) * (l * 0.24)
				var p_as := c + Vector2(0.0, oz_l).rotated(rot)
				buf.caja(Vector3(p_as.x, y_suelo + 0.46, p_as.y), Vector3(w, 0.045, l * 0.20), col_liston, -rot)
				var p_re := c + Vector2(0.0, -l * 0.34).rotated(rot)
				buf.caja(Vector3(p_re.x, y_suelo + 0.58 + float(li) * 0.13, p_re.y), Vector3(w, 0.09, 0.04), col_liston, -rot)
			colisiones.append({"centro": Vector3(c.x, y_suelo + h * 0.5, c.y), "tam": Vector3(w, h, l), "rot_y": -rot})
		"farol_jardin":
			var col_poste := Color(0.20, 0.22, 0.25, Materiales.TIPO_METAL)
			var col_luz_f := Color(1.0, 0.88, 0.58, Materiales.TIPO_VIDRIO)
			buf.caja(Vector3(c.x, y_suelo + 0.12, c.y), Vector3(w * 0.72, 0.24, l * 0.72), Materiales.COLOR_ZOCALO_BASE, -rot)
			buf.caja(Vector3(c.x, y_suelo + 0.24 + (h - 0.64) * 0.5, c.y), Vector3(0.09, maxf(0.8, h - 0.64), 0.09), col_poste, -rot)
			buf.caja(Vector3(c.x, y_suelo + h - 0.38, c.y), Vector3(0.32, 0.05, 0.32), col_poste, -rot)
			# Banda UV reservada al farol, independiente del horario de habitaciones.
			var cy_l := y_suelo + h - 0.21
			var centro := Vector3(c.x, cy_l, c.y)
			var eje := Basis(Vector3.UP, -rot)
			for i in 4:
				var normal := eje * Vector3.BACK
				var lado := eje * Vector3.RIGHT * 0.13
				var frente := centro + normal * 0.13
				var up := Vector3.UP * 0.15
				buf.quad(frente-lado-up, frente+lado-up, frente+lado+up, frente-lado+up, col_luz_f, normal, Vector2(-4,0))
				buf.caja(frente+lado, Vector3(0.024,0.31,0.024), col_poste, -rot)
				eje = eje.rotated(Vector3.UP, PI * 0.5)
			buf.caja(Vector3(c.x, y_suelo + h - 0.03, c.y), Vector3(0.38, 0.07, 0.38), col_poste, -rot)
			colisiones.append({"centro": Vector3(c.x, y_suelo + h * 0.5, c.y), "tam": Vector3(0.36, h, 0.36), "rot_y": -rot})
		"buzon":
			var col_post_b := Color(0.24, 0.26, 0.29, Materiales.TIPO_METAL)
			var col_caja_b := Color(0.22, 0.32, 0.44, Materiales.TIPO_METAL)
			var col_band := Color(0.86, 0.22, 0.18, Materiales.TIPO_PINTURA)
			buf.caja(Vector3(c.x, y_suelo + 0.05, c.y), Vector3(0.28, 0.10, 0.28), Materiales.COLOR_CIMIENTO, -rot)
			buf.caja(Vector3(c.x, y_suelo + (h - 0.30) * 0.5, c.y), Vector3(0.08, maxf(0.5, h - 0.30), 0.08), col_post_b, -rot)
			buf.caja(Vector3(c.x, y_suelo + h - 0.16, c.y), Vector3(w * 0.86, 0.26, l * 0.92), col_caja_b, -rot)
			buf.caja(Vector3(c.x, y_suelo + h - 0.01, c.y), Vector3(w * 0.92, 0.06, l * 0.98), col_caja_b.lightened(0.10), -rot)
			var p_ran := c + Vector2(0.0, l * 0.47).rotated(rot)
			buf.caja(Vector3(p_ran.x, y_suelo + h - 0.11, p_ran.y), Vector3(w * 0.56, 0.04, 0.03), Color(0.86, 0.87, 0.89, Materiales.TIPO_METAL), -rot)
			var p_flg := c + Vector2(w * 0.46, 0.06).rotated(rot)
			buf.caja(Vector3(p_flg.x, y_suelo + h - 0.06, p_flg.y), Vector3(0.03, 0.18, 0.10), col_band, -rot)
			colisiones.append({"centro": Vector3(c.x, y_suelo + h * 0.5, c.y), "tam": Vector3(w, h, l), "rot_y": -rot})
		"tendedero":
			var col_galv := Color(0.62, 0.65, 0.68, Materiales.TIPO_METAL)
			var col_cuerda := Color(0.85, 0.86, 0.88, Materiales.TIPO_PINTURA)
			var hw_td := maxf(0.5, w * 0.46)
			var hl_td := maxf(0.35, l * 0.44)
			var p_izq := c + Vector2(-hw_td, 0.0).rotated(rot)
			var p_der := c + Vector2(hw_td, 0.0).rotated(rot)
			for p_td: Vector2 in [p_izq, p_der]:
				buf.caja(Vector3(p_td.x, y_suelo + 0.05, p_td.y), Vector3(0.24, 0.10, 0.24), Materiales.COLOR_CIMIENTO, -rot)
				buf.caja(Vector3(p_td.x, y_suelo + h * 0.5, p_td.y), Vector3(0.07, h, 0.07), col_galv, -rot)
				buf.caja(Vector3(p_td.x, y_suelo + h - 0.04, p_td.y), Vector3(0.08, 0.07, l * 0.96), col_galv, -rot)
				colisiones.append({"centro": Vector3(p_td.x, y_suelo + h * 0.5, p_td.y), "tam": Vector3(0.22, h, 0.22), "rot_y": -rot})
			for ci in 4:
				var oz_c := -hl_td + (hl_td * 2.0) * (float(ci) / 3.0)
				var a_c := c + Vector2(-hw_td, oz_c).rotated(rot)
				var b_c := c + Vector2(hw_td, oz_c).rotated(rot)
				_barra_3d(buf, Vector3(a_c.x, y_suelo + h - 0.05, a_c.y), Vector3(b_c.x, y_suelo + h - 0.05, b_c.y), 0.018, col_cuerda)


## Franjas cortas con altura por vértice para que la calzada de acceso no
## atraviese una ladera. Las líneas se proyectan sobre el mismo relieve.
static func _pavimento(buf: BufferMalla, doc: Dictionary, altura_fn: Callable, c: Vector2, rot: float, w: float, l: float, h: float, color: Color, marcas: bool) -> void:
	var nx := clampi(ceili(w / 0.8), 1, 48)
	var nz := clampi(ceili(l / 0.8), 1, 48)
	var anterior := PackedVector3Array()
	for j in nz + 1:
		var fila := PackedVector3Array()
		for i in nx + 1:
			var p := c + Vector2(w*(float(i)/nx-0.5), l*(float(j)/nz-0.5)).rotated(rot)
			var m := Datos.local_a_mundo_2d(doc,p)
			var y := float(altura_fn.call(m.x,m.y)) - float(doc.parcela.cota_base) + h
			fila.append(Vector3(p.x,y,p.y))
		if j > 0:
			for i in nx:
				buf.quad(anterior[i], anterior[i+1], fila[i+1], fila[i], color)
			if marcas:
				for fract: float in [0.06,0.94]:
					var k := floori(fract*nx)
					var p1 := anterior[k].lerp(anterior[k+1],fract*nx-k)
					var p2 := fila[k].lerp(fila[k+1],fract*nx-k)
					var dx := Vector3(cos(rot),0,sin(rot))*0.045
					p1.y += 0.012
					p2.y += 0.012
					buf.quad(p1-dx,p1+dx,p2+dx,p2-dx,Color(0.95,0.80,0.22,Materiales.TIPO_PINTURA))
		var fondo := Vector3.DOWN * (h+0.10)
		if j==0 or j==nz:
			for i in nx:
				buf.quad(fila[i],fila[i+1],fila[i+1]+fondo,fila[i]+fondo,color.darkened(0.12))
		if j>0:
			for i: int in [0,nx]:
				buf.quad(anterior[i],fila[i],fila[i]+fondo,anterior[i]+fondo,color.darkened(0.12))
		anterior = fila


## Subdivide por la arista más larga. Las dos caras vecinas muestrean
## el mismo punto medio y se conserva el borde de un patio cóncavo.
static func superficie_terreno(buf: BufferMalla, doc: Dictionary, altura_fn: Callable, poli: PackedVector2Array, offset: float, col: Color) -> void:
	if not altura_fn.is_valid():
		agregar_losa_poligonal(buf, poli, offset - 0.32, 0.08, col)
		return
	var pendientes: Array[Vector2] = []
	for idx: int in Geometry2D.triangulate_polygon(poli):
		pendientes.append(poli[idx])
	var alturas := {}
	var paso := maxf(1.25, Topo.aabb_poligono(poli).size.length()/36.0)
	while pendientes.size() >= 3:
		var a: Vector2 = pendientes.pop_back()
		var b: Vector2 = pendientes.pop_back()
		var c: Vector2 = pendientes.pop_back()
		var largos := Vector3(a.distance_squared_to(b),b.distance_squared_to(c),c.distance_squared_to(a))
		var k := largos.max_axis_index()
		if largos[k] > paso*paso:
			var v := [a,b,c,a,b]
			var mitad: Vector2 = v[k].lerp(v[k+1],0.5)
			pendientes.append_array([v[k],mitad,v[k+2],mitad,v[k+1],v[k+2]])
			continue
		for pt: Vector2 in [a,b,c]:
			if not alturas.has(pt):
				var m := Datos.local_a_mundo_2d(doc,pt)
				var y := float(altura_fn.call(m.x,m.y)) - float(doc.parcela.cota_base)
				alturas[pt] = Vector3(pt.x,y+offset,pt.y)
		var n: Vector3 = (alturas[c]-alturas[a]).cross(alturas[b]-alturas[a])
		buf.tri(alturas[a],alturas[b],alturas[c],col,n if n.y>=0 else -n)


static func _construir_exterior(buf: BufferMalla, doc: Dictionary, colisiones: Array = [], altura_fn := Callable()) -> void:
	var ext: Dictionary = doc.get("exterior", {})
	var idx_capa := 0
	for sup: Dictionary in ext.get("superficies", []):
		var poli: PackedVector2Array = sup.get("poligono", PackedVector2Array())
		if poli.size() < 3:
			continue
		var mat_k := str(sup.get("material", "hormigon"))
		var col_base: Color = sup.get("color", Materiales.color_exterior(mat_k))
		var col := Materiales.color_exterior(mat_k, Color(col_base.r, col_base.g, col_base.b))
		var y_off := float(sup.get("cota_offset", 0.02)) + float(idx_capa) * 0.004
		superficie_terreno(buf, doc, altura_fn, poli, y_off, col)
		idx_capa += 1

	var y_suelo := -0.32
	for el: Dictionary in ext.get("elementos", []):
		var tipo := str(el.get("tipo", "terraza"))
		var c: Vector2 = el.get("centro", Vector2.ZERO)
		var rot := float(el.get("rotacion", 0.0))
		var w := float(el.get("ancho", 2.0))
		var l := float(el.get("largo", 3.0))
		var h := float(el.get("alto", 0.15))
		var mat_k := str(el.get("material", "madera"))
		var col_ov: Color = el.get("color", Color(-1, -1, -1, -1))
		var col := Materiales.color_exterior(mat_k, col_ov)
		if altura_fn.is_valid():
			if tipo in ["sendero","entrada_vehicular","estacionamiento"]:
				_pavimento(buf,doc,altura_fn,c,rot,w,l,h,col,tipo=="estacionamiento")
				continue
			var mundo := Datos.local_a_mundo_2d(doc, c)
			y_suelo = float(altura_fn.call(mundo.x, mundo.y)) - float(doc.parcela.cota_base)
		_construir_elemento_exterior_malla(buf, tipo, c, y_suelo, rot, w, l, h, col, colisiones)


# --- API principal de construcción de nodos 3D ---

static func construir_planta_malla(doc: Dictionary, nivel: int, modo_paredes := "completas", altura_fn := Callable()) -> Dictionary:
	var pl := Datos.obtener_planta(doc, nivel)
	if pl.is_empty():
		return {"mesh": ArrayMesh.new(), "colisiones": []}

	var buf := BufferMalla.new()
	var colisiones: Array = []
	var y_base := Datos.y_piso(doc, nivel)
	var espesor_losa := float(pl.get("espesor_losa", 0.22))
	var win_idx_ref := [nivel * 17]

	# Cimientos en planta 0.
	if nivel == 0:
		_construir_cimientos(buf, doc, altura_fn)
		_construir_exterior(buf, doc, colisiones, altura_fn)
		Cercos.agregar(buf, colisiones, doc, altura_fn)

	# Recolectar huecos de escaleras que llegan desde el piso inferior + doble altura.
	var huecos: Array = []
	var p_inf: Dictionary = {}
	if nivel > 0:
		p_inf = Datos.obtener_planta(doc, nivel - 1)
		if not p_inf.is_empty():
			for esc: Dictionary in p_inf.get("escaleras", []):
				var h_poly: PackedVector2Array = esc.get("poligono_hueco", PackedVector2Array())
				if h_poly.size() >= 3:
					huecos.append(h_poly)
		var da: PackedVector2Array = pl.get("doble_altura", PackedVector2Array())
		if da.size() >= 3:
			huecos.append(da)

	# (A) Losa estructural / entrepiso al ras exterior de muros (sin huecos entre pisos).
	# (B) Acabados interiores NO solapados en `acabados_suelo` a cota uniforme y_base + 0.004.
	_construir_suelos_y_acabados(buf, pl, y_base, espesor_losa, huecos, p_inf, colisiones)

	# Agrupar aberturas por pared_id.
	var ab_por_pared: Dictionary = {}
	for ab: Dictionary in pl.get("aberturas", []):
		var pid := str(ab.get("pared_id", ""))
		if not ab_por_pared.has(pid):
			ab_por_pared[pid] = []
		ab_por_pared[pid].append(ab)

	for m: Dictionary in pl.get("paredes", []):
		var mid := str(m.get("id", ""))
		_construir_pared(buf, colisiones, m, ab_por_pared.get(mid, []), y_base, modo_paredes, win_idx_ref, pl.get("habitaciones", []))

	# Escaleras que parten desde esta planta.
	for esc: Dictionary in pl.get("escaleras", []):
		_construir_escalera(buf, doc, esc, y_base)

	return {"mesh": buf.a_malla(), "colisiones": colisiones}


## Los datos conservan alas editables. Fusionar en la malla las contiguas
## automáticas de igual acabado evita dos aleros atravesando la unión.
static func _alas_visibles(doc: Dictionary) -> Array:
	var alas: Array = doc.get("techumbres", []).duplicate()
	var i := 0
	while i < alas.size():
		var t: Dictionary = alas[i]
		if not t.get("automatico", false) or t.tipo == "aleron_independiente":
			i += 1
			continue
		var j := i + 1
		while j < alas.size():
			var u: Dictionary = alas[j]
			j += 1
			if not u.get("automatico", false) or t.nivel_base != u.nivel_base or t.tipo != u.tipo:
				continue
			if t.material != u.material or t.color != u.color or t.alero != u.alero or t.pendiente_deg != u.pendiente_deg:
				continue
			if t.get("orientacion_base", t.orientacion) != u.get("orientacion_base", u.orientacion):
				continue
			var union := Geometry2D.merge_polygons(t.poligono,u.poligono)
			# Dos contornos pueden representar un patio. No rellenarlo.
			if union.size() != 1:
				continue
			t = t.duplicate()
			t.poligono = union[0]
			alas[i] = t
			alas.remove_at(j-1)
			j = i+1
		i += 1
	return alas


static func construir_techos_malla(doc: Dictionary) -> ArrayMesh:
	var buf := BufferMalla.new()
	for t: Dictionary in _alas_visibles(doc):
		_construir_techo(buf, doc, t)
	return buf.a_malla()


static func construir_vivienda_combinada(doc: Dictionary, altura_fn := Callable(), incluir_techos := true) -> Dictionary:
	var buf := BufferMalla.new()
	var colisiones: Array = []
	var win_idx_ref := [0]
	_construir_cimientos(buf, doc, altura_fn)
	_construir_exterior(buf, doc, colisiones, altura_fn)
	Cercos.agregar(buf, colisiones, doc, altura_fn)

	var plantas: Array = doc.get("plantas", [])
	for pl: Dictionary in plantas:
		var nivel := int(pl.get("nivel", 0))
		var y_base := Datos.y_piso(doc, nivel)
		var espesor_losa := float(pl.get("espesor_losa", 0.22))
		var huecos: Array = []
		var p_inf_c: Dictionary = {}
		if nivel > 0:
			p_inf_c = Datos.obtener_planta(doc, nivel - 1)
			if not p_inf_c.is_empty():
				for esc: Dictionary in p_inf_c.get("escaleras", []):
					var hp: PackedVector2Array = esc.get("poligono_hueco", PackedVector2Array())
					if hp.size() >= 3:
						huecos.append(hp)
			var da: PackedVector2Array = pl.get("doble_altura", PackedVector2Array())
			if da.size() >= 3:
				huecos.append(da)
		_construir_suelos_y_acabados(buf, pl, y_base, espesor_losa, huecos, p_inf_c, colisiones)

		var ab_por_pared: Dictionary = {}
		for ab: Dictionary in pl.get("aberturas", []):
			var pid := str(ab.get("pared_id", ""))
			if not ab_por_pared.has(pid):
				ab_por_pared[pid] = []
			ab_por_pared[pid].append(ab)

		for m: Dictionary in pl.get("paredes", []):
			_construir_pared(buf, colisiones, m, ab_por_pared.get(str(m.get("id", "")), []), y_base, "completas", win_idx_ref, pl.get("habitaciones", []))
		for esc: Dictionary in pl.get("escaleras", []):
			var inicio_escalera := buf.indices.size()
			_construir_escalera(buf, doc, esc, y_base)
			_colision_de_caras(buf, inicio_escalera, colisiones)

	if incluir_techos:
		for t: Dictionary in _alas_visibles(doc):
			_construir_techo(buf, doc, t)

	return {"mesh": buf.a_malla(), "colisiones": colisiones}


## Construye (A) losa estructural / entrepiso al ras exterior de los muros (cerrando cielo de
## la planta inferior y apoyando muros sueltos en 2° piso sin huecos ni paredes flotantes) y
## (B) capa uniforme NO solapada de acabados interiores.
static func _construir_suelos_y_acabados(buf: BufferMalla, pl: Dictionary, y_base: float, espesor_losa: float, huecos: Array, pl_inf: Dictionary = {}, colisiones: Array = []) -> void:
	var nivel := int(pl.get("nivel", 0))
	var col_losa := Materiales.COLOR_CIMIENTO
	if nivel > 0:
		# Entrepiso continuo: unión de cubierta de planta inferior + huella exterior de planta actual + tiras bajo muros nuevos.
		var poligonos_entrepiso: Array[PackedVector2Array] = []
		for pi_p: PackedVector2Array in Topo.huella_exterior_con_grosor(pl_inf, false):
			poligonos_entrepiso.append(pi_p)
		for ps_p: PackedVector2Array in Topo.huella_exterior_con_grosor(pl, true):
			poligonos_entrepiso.append(ps_p)
		var union_entrepiso := Topo._unir_poligonos(poligonos_entrepiso)
		# Friso exterior del mismo tono de fachada para continuidad vertical sin ranuras oscuras,
		# y cielo raso claro hacia el interior de la planta inferior.
		var col_fachada := Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO)
		if not pl.get("paredes", []).is_empty():
			col_fachada = pl["paredes"][0].get("color_ext", col_fachada)
		elif not pl_inf.get("paredes", []).is_empty():
			col_fachada = pl_inf["paredes"][0].get("color_ext", col_fachada)
		var col_friso := col_fachada.darkened(0.06)
		var col_cielo := Color(0.91, 0.90, 0.86, Materiales.TIPO_PINTURA)
		var esp_real := maxf(0.18, espesor_losa)
		for poly_e: PackedVector2Array in union_entrepiso:
			var inicio_losa := buf.indices.size()
			agregar_losa_poligonal(buf, poly_e, y_base - 0.006, esp_real, col_losa, huecos, true, col_friso, col_cielo)
			for i_f in poly_e.size():
				var pa_f := poly_e[i_f]
				var pb_f := poly_e[(i_f + 1) % poly_e.size()]
				if pa_f.distance_squared_to(pb_f) < 1e-6:
					continue
				var df := (pb_f - pa_f).normalized()
				var nf := Vector3(df.y, 0.0, -df.x)
				buf.quad(
					Vector3(pa_f.x, y_base - 0.008, pa_f.y),
					Vector3(pb_f.x, y_base - 0.008, pb_f.y),
					Vector3(pb_f.x, y_base + 0.002, pb_f.y),
					Vector3(pa_f.x, y_base + 0.002, pa_f.y),
					col_friso,
					nf
				)
			_colision_de_caras(buf, inicio_losa, colisiones)
	else:
		var huella := Topo.huella_real_planta(pl, false)
		for poly_l: PackedVector2Array in huella:
			agregar_losa_poligonal(buf, poly_l, y_base - 0.008, espesor_losa, col_losa, huecos, true)

	# (B) Acabados interiores a cota estrictamente uniforme (cero superposición, cero offsets acumulativos).
	var acabados: Array = pl.get("acabados_suelo", [])
	if not acabados.is_empty():
		for ac: Dictionary in acabados:
			var pa: PackedVector2Array = ac.get("poligono", PackedVector2Array())
			if pa.size() < 3:
				continue
			var mat_a := str(ac.get("material", "hormigon"))
			var col_a: Color = Materiales.aplicar_alfa_suelo(mat_a, ac.get("color", Materiales.color_suelo(mat_a)))
			agregar_losa_poligonal(buf, pa, y_base + 0.004, 0.0, col_a, huecos, false)
	else:
		# Respaldo determinista si aún no se invocó sincronización.
		for h: Dictionary in pl.get("habitaciones", []):
			if not Topo.es_habitacion_interior(h):
				continue
			var ph: PackedVector2Array = h.get("poligono", PackedVector2Array())
			if ph.size() < 3:
				continue
			var mat_h := str(h.get("material_suelo", "hormigon"))
			var col_h: Color = Materiales.aplicar_alfa_suelo(mat_h, h.get("color_suelo", Materiales.color_suelo(mat_h)))
			agregar_losa_poligonal(buf, ph, y_base + 0.004, 0.0, col_h, huecos, false)


## Construye la malla sólida y las guías sobre la coronación de muros para Techumbres V3.
## `guias` se renderiza con `no_depth_test = true` para que nunca quede tapada por paredes.
static func construir_preview_techo_v3(doc: Dictionary, poli_local: PackedVector2Array, tipo: String, pendiente_deg: float, alero: float, orientacion: float, nivel_base: int, valido := true, solido := true) -> Dictionary:
	var buf_s := BufferMalla.new()
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var pl := Datos.obtener_planta(doc, nivel_base)
	var y_top := Datos.y_piso(doc, nivel_base) + float(pl.get("altura_muro", 2.7)) + 0.05
	var col_ln := Color(1.0, 0.84, 0.22, 1.0) if valido else Color(1.0, 0.28, 0.24, 1.0)
	var col_v := Color(1.0, 0.96, 0.82, 1.0) if valido else Color(1.0, 0.35, 0.30, 1.0)

	for i in poli_local.size():
		var a := poli_local[i]
		if i + 1 < poli_local.size():
			var b := poli_local[i + 1]
			pts.append(Vector3(a.x, y_top, a.y))
			pts.append(Vector3(b.x, y_top, b.y))
			cols.append(col_ln)
			cols.append(col_ln)
		# Marcador rombo en cada vértice sobre la pared
		var r := 0.22
		for e: Array in [
			[Vector3(a.x - r, y_top, a.y), Vector3(a.x, y_top, a.y - r)],
			[Vector3(a.x, y_top, a.y - r), Vector3(a.x + r, y_top, a.y)],
			[Vector3(a.x + r, y_top, a.y), Vector3(a.x, y_top, a.y + r)],
			[Vector3(a.x, y_top, a.y + r), Vector3(a.x - r, y_top, a.y)],
		]:
			pts.append(e[0])
			pts.append(e[1])
			cols.append(col_v)
			cols.append(col_v)

	if poli_local.size() >= 3:
		var t_tmp := {
			"nivel_base": nivel_base,
			"tipo": tipo,
			"poligono": poli_local,
			"automatico": false,
			"material": "teja",
			"color": Color(1.0, 0.82, 0.26, Materiales.TIPO_TEJA) if valido else Color(0.95, 0.30, 0.26, Materiales.TIPO_TEJA),
			"pendiente_deg": pendiente_deg,
			"alero": alero,
			"orientacion": orientacion,
		}
		if solido:
			_construir_techo(buf_s, doc, t_tmp)
		# Cerrar visualmente el contorno superior
		var a0 := poli_local[poli_local.size() - 1]
		var b0 := poli_local[0]
		pts.append(Vector3(a0.x, y_top, a0.y))
		pts.append(Vector3(b0.x, y_top, b0.y))
		cols.append(col_ln)
		cols.append(col_ln)
		# Flecha de dirección de cumbrera
		var c := Topo.centroide_poligono(poli_local)
		var d_c := Vector2(cos(orientacion), sin(orientacion)) * 1.8
		pts.append(Vector3(c.x - d_c.x, y_top + 0.35, c.y - d_c.y))
		pts.append(Vector3(c.x + d_c.x, y_top + 0.35, c.y + d_c.y))
		cols.append(Color.WHITE)
		cols.append(Color.WHITE)

	var mesh_g := ArrayMesh.new()
	if not pts.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pts
		arr[Mesh.ARRAY_COLOR] = cols
		mesh_g.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return {"solido": buf_s.a_malla(), "guias": mesh_g}


## Capa de visualización técnica: contornos de habitaciones, vértices y aristas de triangulación.
static func construir_debug_geometria(doc: Dictionary, nivel: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var pl := Datos.obtener_planta(doc, nivel)
	if pl.is_empty():
		return mesh
	var y_d := Datos.y_piso(doc, nivel) + 0.06
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for h: Dictionary in pl.get("habitaciones", []):
		var p: PackedVector2Array = h.get("poligono", PackedVector2Array())
		if p.size() < 3:
			continue
		var col_b := Color(0.25, 0.95, 1.0, 0.95) if Topo.es_habitacion_interior(h) else Color(1.0, 0.55, 0.2, 0.95)
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			pts.append(Vector3(a.x, y_d, a.y))
			pts.append(Vector3(b.x, y_d, b.y))
			cols.append(col_b)
			cols.append(col_b)
		var tris := Geometry2D.triangulate_polygon(p)
		var j := 0
		var col_t := Color(1.0, 0.85, 0.22, 0.55)
		while j + 2 < tris.size():
			var t0 := p[tris[j]]
			var t1 := p[tris[j + 1]]
			var t2 := p[tris[j + 2]]
			for e: Array in [[t0, t1], [t1, t2], [t2, t0]]:
				pts.append(Vector3((e[0] as Vector2).x, y_d - 0.01, (e[0] as Vector2).y))
				pts.append(Vector3((e[1] as Vector2).x, y_d - 0.01, (e[1] as Vector2).y))
				cols.append(col_t)
				cols.append(col_t)
			j += 3
	if pts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


## LOD1 exterior simplificado (oculta interiores para gran cantidad de viviendas lejanas).
static func construir_lod_exterior(doc: Dictionary) -> ArrayMesh:
	var buf := BufferMalla.new()
	for pl: Dictionary in doc.get("plantas", []):
		var nivel := int(pl.get("nivel", 0))
		var huella := Topo.huella_real_planta(pl, false)
		if huella.is_empty():
			continue
		var y_base := Datos.y_piso(doc, nivel)
		var alt := float(pl.get("altura_muro", 2.7))
		var col_ext := Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO)
		if not pl.get("paredes", []).is_empty():
			col_ext = pl["paredes"][0].get("color_ext", col_ext)
		for hull: PackedVector2Array in huella:
			for i in hull.size():
				var a := hull[i]
				var b := hull[(i + 1) % hull.size()]
				var d := (b - a).normalized()
				var n2 := Vector2(d.y, -d.x)
				buf.quad(Vector3(a.x, y_base, a.y), Vector3(b.x, y_base, b.y), Vector3(b.x, y_base + alt, b.y), Vector3(a.x, y_base + alt, a.y), col_ext, Vector3(n2.x, 0, n2.y))
	for t: Dictionary in _alas_visibles(doc):
		_construir_techo(buf, doc, t)
	return buf.a_malla()


static func construir_borde_parcela(doc: Dictionary) -> ArrayMesh:
	var par: Dictionary = doc.get("parcela", {})
	var poli: PackedVector2Array = par.get("poligono", PackedVector2Array())
	var buf := BufferMalla.new()
	if poli.size() < 3:
		return buf.a_malla()
	var col := Color(1.0, 0.72, 0.18, 1.0)
	for i in poli.size():
		var a := poli[i]
		var b := poli[(i + 1) % poli.size()]
		var c_seg := col if i != int(par.get("frente_indice", 0)) else Color(1.0, 0.88, 0.38, 1.0)
		_barra_3d(buf, Vector3(a.x, 0.08, a.y), Vector3(b.x, 0.08, b.y), 0.14, c_seg)
	return buf.a_malla()


static func construir_grid_mesh(doc: Dictionary, paso := 1.0, y_nivel := 0.03) -> ArrayMesh:
	var par: Dictionary = doc.get("parcela", {})
	var poli: PackedVector2Array = par.get("poligono", PackedVector2Array())
	var mesh := ArrayMesh.new()
	if poli.size() < 3 or paso <= 0.05:
		return mesh
	var box := Topo.aabb_poligono(poli)
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var x0 := floorf(box.position.x / paso) * paso
	var z0 := floorf(box.position.y / paso) * paso
	var x1 := box.end.x
	var z1 := box.end.y
	var c_minor := Color(0.95, 0.88, 0.68, 0.22)
	var c_major := Color(1.0, 0.76, 0.25, 0.44)
	var x := x0
	var count := 0
	while x <= x1 + 0.001 and count < 180:
		var col := c_major if absf(fposmod(absf(x), 1.0)) < 0.01 else c_minor
		pts.append(Vector3(x, y_nivel, box.position.y))
		pts.append(Vector3(x, y_nivel, z1))
		cols.append(col)
		cols.append(col)
		x += paso
		count += 1
	var z := z0
	count = 0
	while z <= z1 + 0.001 and count < 180:
		var colz := c_major if absf(fposmod(absf(z), 1.0)) < 0.01 else c_minor
		pts.append(Vector3(box.position.x, y_nivel, z))
		pts.append(Vector3(x1, y_nivel, z))
		cols.append(colz)
		cols.append(colz)
		z += paso
		count += 1
	if pts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


## Crea un CollisionShape3D / StaticBody3D simplificado por tramos sólidos (respetando vanos).
static func _colision_de_caras(buf: BufferMalla, inicio: int, colisiones: Array) -> void:
	# Reutiliza los triángulos ya recortados para respetar vacíos y patios.
	var caras := PackedVector3Array()
	caras.resize(buf.indices.size() - inicio)
	for i in caras.size():
		caras[i] = buf.puntos[buf.indices[inicio + i]]
	if not caras.is_empty():
		colisiones.append({"caras": caras})


static func sincronizar_colisiones(cuerpo: StaticBody3D, colisiones: Array) -> void:
	for ch: Node in cuerpo.get_children():
		# Separar la forma de inmediato. Al editar varias veces en un cuadro
		# no se deben recorrer ni mantener activas formas ya descartadas.
		cuerpo.remove_child(ch)
		ch.queue_free()
	for seg: Dictionary in colisiones:
		if seg.has("caras"):
			var malla := ConcavePolygonShape3D.new()
			malla.set_faces(seg.caras)
			malla.backface_collision = true
			var forma := CollisionShape3D.new()
			forma.shape = malla
			cuerpo.add_child(forma)
			continue
		if seg.has("centro"):
			var tam_c: Vector3 = seg["tam"]
			if tam_c.x < 0.05 or tam_c.y < 0.05 or tam_c.z < 0.05:
				continue
			var cs_c := CollisionShape3D.new()
			var box_c := BoxShape3D.new()
			box_c.size = tam_c
			cs_c.shape = box_c
			var cen_c: Vector3 = seg["centro"]
			var rot_c := float(seg.get("rot_y", 0.0))
			cs_c.transform = Transform3D(Basis(Vector3.UP, rot_c), cen_c)
			cuerpo.add_child(cs_c)
			continue
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var y0: float = seg["y0"]
		var y1: float = seg["y1"]
		var g: float = seg["grosor"]
		var l := a.distance_to(b)
		var h := y1 - y0
		if l < 0.05 or h < 0.05:
			continue
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(l, h, maxf(0.08, g))
		cs.shape = box
		var mid := (a + b) * 0.5
		var ang := (b - a).angle()
		cs.transform = Transform3D(Basis(Vector3.UP, -ang), Vector3(mid.x, (y0 + y1) * 0.5, mid.y))
		cuerpo.add_child(cs)


## Verifica matemáticamente que una malla generada solo tiene vértices finitos y triángulos válidos.
static func verificar_malla_valida(mesh: ArrayMesh) -> Dictionary:
	var n_verts := 0
	var n_tris := 0
	var invalidos := 0
	var degenerados := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		n_verts += verts.size()
		for v: Vector3 in verts:
			if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)):
				invalidos += 1
		var i := 0
		while i + 2 < idx.size():
			n_tris += 1
			var a := verts[idx[i]]
			var b := verts[idx[i + 1]]
			var c := verts[idx[i + 2]]
			if (b - a).cross(c - a).length_squared() < 1e-9:
				degenerados += 1
			i += 3
	return {
		"ok": invalidos == 0 and degenerados == 0,
		"vertices": n_verts,
		"triangulos": n_tris,
		"invalidos": invalidos,
		"degenerados": degenerados,
	}
