extends RefCounted
## Generador geométrico paramétrico de viviendas 02E-C (ArrayMesh, sin CSG).
##
## Construye:
## - Parcela, cimientos adaptados a pendientes y escalones de acceso.
## - Paredes con ingletes acotados, subdivisión real por aberturas y colisiones por tramos.
## - Puertas (6 tipos con apertura/cierre) y ventanas (6 tipos con vidrio nocturno real).
## - Suelos y losas con huecos de escalera / doble altura (división vertical + clip_polygons).
## - Escaleras (recta, en L, en U) con peldaños, descansos y barandas.
## - Techumbres (dos aguas, cuatro aguas, plano, una pendiente) con hastiales y aleros.
## - Superficies y elementos de patio (sin cierres perimetrales).
## - Modo edición (agrupado por planta) y modo finalizado (malla combinada + LOD exterior).

const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")

const UV_SOLIDO := Vector2(-2.0, 0.0)


class BufferMalla:
	var puntos := PackedVector3Array()
	var colores := PackedColorArray()
	var normales := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	func vacio() -> bool:
		return indices.is_empty()

	func _es_finito(v: Vector3) -> bool:
		return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, n := Vector3.ZERO, uv0 := UV_SOLIDO, uv1 := UV_SOLIDO, uv2 := UV_SOLIDO) -> void:
		if not (_es_finito(a) and _es_finito(b) and _es_finito(c)):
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
		if not (_es_finito(a) and _es_finito(b) and _es_finito(c) and _es_finito(d)):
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

	func caja(centro: Vector3, tam: Vector3, col: Color, rot_y := 0.0) -> void:
		var hx := tam.x * 0.5
		var hy := tam.y * 0.5
		var hz := tam.z * 0.5
		var bx := Basis(Vector3.UP, rot_y)
		var rx := bx * Vector3(hx, 0, 0)
		var ry := Vector3(0, hy, 0)
		var rz := bx * Vector3(0, 0, hz)
		var nx := bx * Vector3.RIGHT
		var nz := bx * Vector3.BACK
		# Arriba y abajo
		quad(centro - rx + ry - rz, centro + rx + ry - rz, centro + rx + ry + rz, centro - rx + ry + rz, col, Vector3.UP)
		quad(centro - rx - ry + rz, centro + rx - ry + rz, centro + rx - ry - rz, centro - rx - ry - rz, col, Vector3.DOWN)
		# +X y -X
		quad(centro + rx - ry - rz, centro + rx + ry - rz, centro + rx + ry + rz, centro + rx - ry + rz, col, nx)
		quad(centro - rx - ry + rz, centro - rx + ry + rz, centro - rx + ry - rz, centro - rx - ry - rz, col, -nx)
		# +Z y -Z
		quad(centro - rx - ry + rz, centro - rx + ry + rz, centro + rx + ry + rz, centro + rx - ry + rz, col, nz)
		quad(centro + rx - ry - rz, centro + rx + ry - rz, centro - rx + ry - rz, centro - rx - ry - rz, col, -nz)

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


static func agregar_losa_poligonal(buf: BufferMalla, poli_base: PackedVector2Array, y_sup: float, espesor: float, col: Color, huecos: Array = [], agregar_cantos := true) -> void:
	if poli_base.size() < 3:
		return
	var piezas := [Topo.asegurar_ccw(poli_base)] if huecos.is_empty() else _recortar_huecos(poli_base, huecos)
	var y_inf := y_sup - espesor
	var col_canto := col.darkened(0.14)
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
					buf.tri(ba, bb, bc, col_canto, Vector3.DOWN)
				else:
					buf.tri(ba, bc, bb, col_canto, Vector3.DOWN)
			i += 3
		if agregar_cantos and espesor > 0.005:
			for j in p.size():
				var pa := p[j]
				var pb := p[(j + 1) % p.size()]
				var d := (pb - pa).normalized()
				var n2 := Vector2(d.y, -d.x)
				buf.quad(
					Vector3(pa.x, y_inf, pa.y),
					Vector3(pb.x, y_inf, pb.y),
					Vector3(pb.x, y_sup, pb.y),
					Vector3(pa.x, y_sup, pa.y),
					col_canto,
					Vector3(n2.x, 0.0, n2.y)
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

	# Escalones de acceso principal si la entrada queda elevada respecto al terreno.
	var hull := huella[0] if not huella.is_empty() else PackedVector2Array()
	if par.has("acceso_principal") and altura_fn.is_valid():
		var ap: Vector2 = par["acceso_principal"]
		var ap_w := Datos.local_a_mundo_2d(doc, ap)
		var ty_ap := float(altura_fn.call(ap_w.x, ap_w.y)) - cota_base
		var desnivel := -ty_ap
		if desnivel > 0.20:
			var n_esc := clampi(ceili(desnivel / 0.17), 2, 14)
			var paso_y := desnivel / float(n_esc)
			var paso_z := 0.32
			var f_idx := clampi(int(par.get("frente_indice", 0)), 0, poli_par.size() - 1)
			var fa := poli_par[f_idx]
			var fb := poli_par[(f_idx + 1) % poli_par.size()]
			var dir_f := (fb - fa).normalized()
			var fuera := Vector2(dir_f.y, -dir_f.x)
			if fuera.dot(ap - Topo.centroide_poligono(poli_par)) < 0.0:
				fuera = -fuera
			var rot_e := atan2(fuera.x, fuera.y)
			for s in n_esc:
				var cy := -paso_y * (float(s) + 0.5)
				var h_s := desnivel - float(s) * paso_y
				var centro_e := ap + fuera * (0.20 + float(s) * paso_z)
				buf.caja(Vector3(centro_e.x, cy - h_s * 0.5 + paso_y * 0.5, centro_e.y), Vector3(1.5, h_s, paso_z + 0.04), col_cim, rot_e)
		elif desnivel < -0.15 and hull.size() >= 3:
			# Pequeño zócalo de contención si la ladera sube detrás.
			var c_h := Topo.centroide_poligono(hull)
			var p_dim := Topo.dimensiones_poligono(hull)
			var wall_y := minf(1.2, max_y_local + 0.25)
			buf.caja(Vector3(c_h.x, wall_y * 0.5 - 0.15, c_h.y - p_dim.y * 0.5 - 0.18), Vector3(p_dim.x + 0.36, wall_y, 0.22), col_zoc)


# --- Paredes con aberturas reales, puertas y ventanas ---

static func _construir_pared(buf: BufferMalla, colisiones: Array, pared: Dictionary, aberturas_pared: Array, y_base: float, modo_paredes: String, win_idx_ref: Array) -> void:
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

		# Detalle 3D de marco, hoja/vidrio (usando longitud real).
		if modo_paredes != "recortadas" or str(ab.get("clase", "")) == "puerta":
			var ab_copia: Dictionary = ab.duplicate()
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
	var col_vidrio := Materiales.COLOR_VIDRIO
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
		if subtipo in ["grande", "ventanal", "corredera", "mediana"] and w_v > 0.95:
			buf.caja(p_base + Vector3.UP * (alto * 0.5), Vector3(0.04, h_v, 0.06), col_marco, rot_p)
	else:
		var w_p := ancho - marco_e * 2.0
		var h_p := alto - marco_e
		var es_vidrio := subtipo in ["vidrio", "corredera"]
		var es_doble := subtipo in ["doble", "corredera"]
		var es_garaje := subtipo == "garaje"
		if es_garaje:
			var lev := h_p * 0.70 if abierta else 0.0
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
						slide = -side * hw * 0.58
					else:
						ang_off = side * (1.20 if not invertir else -1.20)
				var c_leaf: Vector3 = p_base + d3 * (float(side) * hw * 0.5 + slide) + Vector3.UP * (h_p * 0.5)
				if absf(ang_off) > 0.01:
					var hinge: Vector3 = p_base + d3 * (float(side) * w_p * 0.5) + Vector3.UP * (h_p * 0.5)
					c_leaf = hinge + Basis(Vector3.UP, rot_p + ang_off) * Vector3(-float(side) * hw * 0.5, 0.0, 0.0)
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
				# Tablero en relieve para mejor lectura visual
				buf.caja(c_s + Basis(Vector3.UP, rot_p + ang_s) * Vector3(0.0, 0.38, 0.0), Vector3(maxf(0.18, w_p - 0.22), h_p * 0.32, 0.072), col_hoja.lightened(0.06), rot_p + ang_s)
				buf.caja(c_s + Basis(Vector3.UP, rot_p + ang_s) * Vector3(0.0, -0.34, 0.0), Vector3(maxf(0.18, w_p - 0.22), h_p * 0.32, 0.072), col_hoja.lightened(0.06), rot_p + ang_s)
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
	var col_remate := col.darkened(0.24)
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
	var local_pts := PackedVector2Array()
	for v: Vector2 in poli:
		var lv := (v - c).rotated(-ori)
		local_pts.append(lv)
		lo.x = minf(lo.x, lv.x)
		lo.y = minf(lo.y, lv.y)
		hi.x = maxf(hi.x, lv.x)
		hi.y = maxf(hi.y, lv.y)

	var box_c := (lo + hi) * 0.5
	var tam := hi - lo
	var hw := maxf(1.2, tam.x * 0.5)
	var hd := maxf(1.2, tam.y * 0.5)
	var to_p := func(lx: float, ly: float, lz: float) -> Vector3:
		var w2 := c + (box_c + Vector2(lx, lz)).rotated(ori)
		return Vector3(w2.x, y_alero + ly, w2.y)

	var h_cumbrera := float(techo.get("altura_manual", 0.0))
	if h_cumbrera <= 0.05:
		h_cumbrera = tan(deg_to_rad(pend)) * hd
	h_cumbrera = clampf(h_cumbrera, 0.25, 4.2)

	if tipo == "plano":
		# Losa plana + pretil perimetral limpio.
		agregar_losa_poligonal(buf, poli, y_alero + 0.22, 0.24, col, [], true)
		var alt_pretil := 0.34
		for i in poli.size():
			var pa := poli[i]
			var pb := poli[(i + 1) % poli.size()]
			buf.prisma_orientado(pa, pb, y_alero + 0.20, y_alero + 0.20 + alt_pretil, 0.20, col_hastial, col_hastial, col_remate)
		return

	if tipo == "una_pendiente":
		var h_p := maxf(0.45, h_cumbrera * 0.95)
		var e0: Vector3 = to_p.call(-hw - alero, 0.0, -hd - alero)
		var e1: Vector3 = to_p.call(hw + alero, 0.0, -hd - alero)
		var e2: Vector3 = to_p.call(hw + alero, h_p, hd + alero)
		var e3: Vector3 = to_p.call(-hw - alero, h_p, hd + alero)
		buf.quad(e0, e1, e2, e3, col)
		buf.quad(e0 + Vector3.DOWN * 0.14, e3 + Vector3.DOWN * 0.14, e2 + Vector3.DOWN * 0.14, e1 + Vector3.DOWN * 0.14, col_remate)
		# Tapacanes
		buf.quad(e0, e0 + Vector3.DOWN * 0.14, e1 + Vector3.DOWN * 0.14, e1, col_remate)
		buf.quad(e3, e2, e2 + Vector3.DOWN * 0.14, e3 + Vector3.DOWN * 0.14, col_remate)
		buf.quad(e0, e3, e3 + Vector3.DOWN * 0.14, e0 + Vector3.DOWN * 0.14, col_remate)
		buf.quad(e1, e1 + Vector3.DOWN * 0.14, e2 + Vector3.DOWN * 0.14, e2, col_remate)
		# Muros bajo cubierta (cerrar triángulo lateral y pared alta)
		var w0: Vector3 = to_p.call(-hw, 0.0, -hd)
		var w1: Vector3 = to_p.call(hw, 0.0, -hd)
		var w2: Vector3 = to_p.call(hw, h_p * (hd / (hd + alero)), hd)
		var w3: Vector3 = to_p.call(-hw, h_p * (hd / (hd + alero)), hd)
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
		var n_izq := (e3c - e0c).cross(r0c - e0c).normalized()
		if n_izq.y < 0.0: n_izq = -n_izq
		var n_der := (e1c - e2c).cross(r1c - e2c).normalized()
		if n_der.y < 0.0: n_der = -n_der
		var n_sur := (e2c - e3c).cross(r0c - e3c).normalized()
		if n_sur.y < 0.0: n_sur = -n_sur
		var n_norte := (e0c - e1c).cross(r1c - e1c).normalized()
		if n_norte.y < 0.0: n_norte = -n_norte
		buf.quad(e3c, e2c, r1c, r0c, col, n_sur)
		buf.quad(e1c, e0c, r0c, r1c, col, n_norte)
		buf.tri(e0c, e3c, r0c, col.darkened(0.04), n_izq)
		buf.tri(e2c, e1c, r1c, col.darkened(0.04), n_der)
		# Soffit inferior para evitar huecos vistos desde abajo.
		buf.quad(e0c + Vector3.DOWN * 0.12, e1c + Vector3.DOWN * 0.12, e2c + Vector3.DOWN * 0.12, e3c + Vector3.DOWN * 0.12, col_remate)
		# Tapacanes
		for par_e: Array in [[e0c, e1c], [e1c, e2c], [e2c, e3c], [e3c, e0c]]:
			buf.quad(par_e[0], par_e[1], par_e[1] + Vector3.DOWN * 0.12, par_e[0] + Vector3.DOWN * 0.12, col_remate)
		_barra_3d(buf, r0c, r1c, 0.14, col.lightened(0.10))
		return

	# Dos aguas (por defecto)
	var a0: Vector3 = to_p.call(-hw - alero, -0.04, -hd - alero)
	var a1: Vector3 = to_p.call(hw + alero, -0.04, -hd - alero)
	var a2: Vector3 = to_p.call(hw + alero, -0.04, hd + alero)
	var a3: Vector3 = to_p.call(-hw - alero, -0.04, hd + alero)
	var c0: Vector3 = to_p.call(-hw - alero, h_cumbrera, 0.0)
	var c1: Vector3 = to_p.call(hw + alero, h_cumbrera, 0.0)
	# Dos faldones + espesor de alero
	buf.quad(a3, a2, c1, c0, col)
	buf.quad(a1, a0, c0, c1, col)
	buf.quad(a0 + Vector3.DOWN * 0.12, a1 + Vector3.DOWN * 0.12, c1 + Vector3.DOWN * 0.12, c0 + Vector3.DOWN * 0.12, col_remate)
	buf.quad(a2 + Vector3.DOWN * 0.12, a3 + Vector3.DOWN * 0.12, c0 + Vector3.DOWN * 0.12, c1 + Vector3.DOWN * 0.12, col_remate)
	# Tapacanes
	buf.quad(a0, a1, a1 + Vector3.DOWN * 0.12, a0 + Vector3.DOWN * 0.12, col_remate)
	buf.quad(a2, a3, a3 + Vector3.DOWN * 0.12, a2 + Vector3.DOWN * 0.12, col_remate)
	# Canaletas y bajadas de agua discretas
	var col_canal := Color(0.26, 0.28, 0.30, Materiales.TIPO_METAL)
	_barra_3d(buf, a0 + Vector3.DOWN * 0.09, a1 + Vector3.DOWN * 0.09, 0.09, col_canal)
	_barra_3d(buf, a2 + Vector3.DOWN * 0.09, a3 + Vector3.DOWN * 0.09, 0.09, col_canal)
	if nivel_base == 0:
		for baj_p: Vector3 in [to_p.call(-hw, -0.09, -hd), to_p.call(hw, -0.09, hd)]:
			_barra_3d(buf, baj_p, Vector3(baj_p.x, 0.0, baj_p.z), 0.075, col_canal)
	# Hastiales (cierran completamente el triángulo sobre los muros extremos)
	var h0: Vector3 = to_p.call(-hw, 0.0, -hd)
	var h1: Vector3 = to_p.call(-hw, 0.0, hd)
	var hc0: Vector3 = to_p.call(-hw, h_cumbrera - 0.04, 0.0)
	buf.tri(h0, h1, hc0, col_hastial)
	var h2: Vector3 = to_p.call(hw, 0.0, hd)
	var h3: Vector3 = to_p.call(hw, 0.0, -hd)
	var hc1: Vector3 = to_p.call(hw, h_cumbrera - 0.04, 0.0)
	buf.tri(h2, h3, hc1, col_hastial)
	# Cumbrera
	_barra_3d(buf, c0, c1, 0.16, col.lightened(0.12))


# --- Patios y elementos exteriores (sin cierres perimetrales) ---

static func _construir_exterior(buf: BufferMalla, doc: Dictionary) -> void:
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
		agregar_losa_poligonal(buf, poli, y_off - 0.30, 0.08, col, [], true)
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

		match tipo:
			"sendero", "entrada_vehicular", "estacionamiento":
				buf.caja(Vector3(c.x, y_suelo + h * 0.5, c.y), Vector3(w, h, l), col, -rot)
			"terraza":
				buf.caja(Vector3(c.x, y_suelo + maxf(0.14, h) * 0.5 + 0.04, c.y), Vector3(w, maxf(0.14, h), l), col, -rot)
			"jardinera":
				var col_p := Materiales.color_exterior("adoquines")
				buf.caja(Vector3(c.x, y_suelo + h * 0.5, c.y), Vector3(w, h, l), col_p, -rot)
				buf.caja(Vector3(c.x, y_suelo + h + 0.03, c.y), Vector3(w + 0.08, 0.06, l + 0.08), col_p.lightened(0.1), -rot)
				buf.caja(Vector3(c.x, y_suelo + h + 0.02, c.y), Vector3(maxf(0.2, w - 0.16), 0.08, maxf(0.2, l - 0.16)), Materiales.color_exterior("tierra"), -rot)
				var n_arb := maxi(2, int(w / 0.62))
				for k in n_arb:
					var ox := -w * 0.36 + (w * 0.72) * (float(k) / float(maxi(1, n_arb - 1)))
					var ap := c + Vector2(ox, 0.0).rotated(rot)
					var alt_a := 0.32 + 0.10 * float(k % 2)
					buf.caja(Vector3(ap.x, y_suelo + h + alt_a * 0.5 + 0.04, ap.y), Vector3(0.36, alt_a, 0.36), Materiales.COLOR_VEGETACION, -rot + float(k) * 0.45)
					buf.caja(Vector3(ap.x, y_suelo + h + alt_a * 0.75 + 0.08, ap.y), Vector3(0.24, alt_a * 0.55, 0.24), Materiales.COLOR_VEGETACION.lightened(0.12), -rot + float(k) * 0.9)
			"cobertizo", "porche":
				var alt_p := maxf(2.2, h)
				var col_mad := Materiales.color_muro("madera")
				var col_basa := Materiales.COLOR_CIMIENTO
				var col_t := Materiales.color_techo("zinc")
				buf.caja(Vector3(c.x, y_suelo + 0.08, c.y), Vector3(w, 0.16, l), col, -rot)
				for sx: float in [-w * 0.45, w * 0.45]:
					for sz: float in [-l * 0.45, l * 0.45]:
						var pp := c + Vector2(sx, sz).rotated(rot)
						# Basa de hormigón + pilar de madera
						buf.caja(Vector3(pp.x, y_suelo + 0.22, pp.y), Vector3(0.24, 0.18, 0.24), col_basa, -rot)
						buf.caja(Vector3(pp.x, y_suelo + 0.16 + (alt_p - 0.16) * 0.5, pp.y), Vector3(0.14, alt_p - 0.16, 0.14), col_mad, -rot)
				# Vigas superiores de amarre
				for sz_v: float in [-l * 0.45, l * 0.45]:
					var pv := c + Vector2(0.0, sz_v).rotated(rot)
					buf.caja(Vector3(pv.x, y_suelo + alt_p - 0.04, pv.y), Vector3(w + 0.16, 0.16, 0.14), col_mad.darkened(0.12), -rot)
				for sx_v: float in [-w * 0.45, w * 0.45]:
					var pvx := c + Vector2(sx_v, 0.0).rotated(rot)
					buf.caja(Vector3(pvx.x, y_suelo + alt_p - 0.04, pvx.y), Vector3(0.14, 0.16, l + 0.16), col_mad.darkened(0.12), -rot)
				# Cubierta de zinc con alero
				buf.caja(Vector3(c.x, y_suelo + alt_p + 0.08, c.y), Vector3(w + 0.36, 0.11, l + 0.36), col_t, -rot)
				# Remate frontal
				var pf := c + Vector2(0.0, (l + 0.36) * 0.5).rotated(rot)
				buf.caja(Vector3(pf.x, y_suelo + alt_p + 0.05, pf.y), Vector3(w + 0.36, 0.14, 0.06), col_t.darkened(0.24), -rot)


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
		_construir_exterior(buf, doc)

	# Recolectar huecos de escaleras que llegan desde el piso inferior + doble altura.
	var huecos: Array = []
	if nivel > 0:
		var p_inf := Datos.obtener_planta(doc, nivel - 1)
		if not p_inf.is_empty():
			for esc: Dictionary in p_inf.get("escaleras", []):
				var h_poly: PackedVector2Array = esc.get("poligono_hueco", PackedVector2Array())
				if h_poly.size() >= 3:
					huecos.append(h_poly)
		var da: PackedVector2Array = pl.get("doble_altura", PackedVector2Array())
		if da.size() >= 3:
			huecos.append(da)

	# (A) Losa estructural única por habitación interior (excluye patios interiores).
	# (B) Acabados interiores NO solapados en `acabados_suelo` a cota uniforme y_base + 0.004.
	_construir_suelos_y_acabados(buf, pl, y_base, espesor_losa, huecos)

	# Agrupar aberturas por pared_id.
	var ab_por_pared: Dictionary = {}
	for ab: Dictionary in pl.get("aberturas", []):
		var pid := str(ab.get("pared_id", ""))
		if not ab_por_pared.has(pid):
			ab_por_pared[pid] = []
		ab_por_pared[pid].append(ab)

	for m: Dictionary in pl.get("paredes", []):
		var mid := str(m.get("id", ""))
		_construir_pared(buf, colisiones, m, ab_por_pared.get(mid, []), y_base, modo_paredes, win_idx_ref)

	# Escaleras que parten desde esta planta.
	for esc: Dictionary in pl.get("escaleras", []):
		_construir_escalera(buf, doc, esc, y_base)

	return {"mesh": buf.a_malla(), "colisiones": colisiones}


static func construir_techos_malla(doc: Dictionary) -> ArrayMesh:
	var buf := BufferMalla.new()
	for t: Dictionary in doc.get("techumbres", []):
		_construir_techo(buf, doc, t)
	return buf.a_malla()


static func construir_vivienda_combinada(doc: Dictionary, altura_fn := Callable(), incluir_techos := true) -> Dictionary:
	var buf := BufferMalla.new()
	var colisiones: Array = []
	var win_idx_ref := [0]
	_construir_cimientos(buf, doc, altura_fn)
	_construir_exterior(buf, doc)

	var plantas: Array = doc.get("plantas", [])
	for pl: Dictionary in plantas:
		var nivel := int(pl.get("nivel", 0))
		var y_base := Datos.y_piso(doc, nivel)
		var espesor_losa := float(pl.get("espesor_losa", 0.22))
		var huecos: Array = []
		if nivel > 0:
			var p_inf := Datos.obtener_planta(doc, nivel - 1)
			if not p_inf.is_empty():
				for esc: Dictionary in p_inf.get("escaleras", []):
					var hp: PackedVector2Array = esc.get("poligono_hueco", PackedVector2Array())
					if hp.size() >= 3:
						huecos.append(hp)
			var da: PackedVector2Array = pl.get("doble_altura", PackedVector2Array())
			if da.size() >= 3:
				huecos.append(da)
		_construir_suelos_y_acabados(buf, pl, y_base, espesor_losa, huecos)

		var ab_por_pared: Dictionary = {}
		for ab: Dictionary in pl.get("aberturas", []):
			var pid := str(ab.get("pared_id", ""))
			if not ab_por_pared.has(pid):
				ab_por_pared[pid] = []
			ab_por_pared[pid].append(ab)

		for m: Dictionary in pl.get("paredes", []):
			_construir_pared(buf, colisiones, m, ab_por_pared.get(str(m.get("id", "")), []), y_base, "completas", win_idx_ref)
		for esc: Dictionary in pl.get("escaleras", []):
			_construir_escalera(buf, doc, esc, y_base)

	if incluir_techos:
		for t: Dictionary in doc.get("techumbres", []):
			_construir_techo(buf, doc, t)

	return {"mesh": buf.a_malla(), "colisiones": colisiones}


## Construye (A) losa estructural y (B) capa uniforme NO solapada de acabados interiores.
static func _construir_suelos_y_acabados(buf: BufferMalla, pl: Dictionary, y_base: float, espesor_losa: float, huecos: Array) -> void:
	var huella := Topo.huella_real_planta(pl, false)
	# (A) Losa estructural única por huella real de la planta.
	var col_losa := Materiales.COLOR_CIMIENTO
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
static func construir_preview_techo_v3(doc: Dictionary, poli_local: PackedVector2Array, tipo: String, pendiente_deg: float, alero: float, orientacion: float, nivel_base: int, valido := true) -> Dictionary:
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
	for t: Dictionary in doc.get("techumbres", []):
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
static func sincronizar_colisiones(cuerpo: StaticBody3D, colisiones: Array) -> void:
	for ch: Node in cuerpo.get_children():
		ch.queue_free()
	for seg: Dictionary in colisiones:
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
