extends RefCounted
## Geometría computacional y topología del constructor arquitectónico 02E-C.
##
## Incluye:
## - Validación de parcelas (área, perímetro, autointersección, invasión).
## - Cuadrícula y ajuste (0.25, 0.50, 1.0, libre; restricción angular; snap).
## - Subdivisión automática y deduplicación de paredes (cruces en T, X, solapes).
## - Detección planar half-edge de habitaciones (rectangulares, L, irregulares, contiguas).
## - Validación de aberturas, grafo de conectividad y cálculo de huecos de escalera.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")

const TOL_VERTICE := 0.04
const TOL_COLINEAL := 0.03
const MIN_LONG_PARED := 0.25
const MARGEN_ABERTURA := 0.22


# --- Polígonos y parcelas ---

static func area_con_signo(poli: PackedVector2Array) -> float:
	var n := poli.size()
	if n < 3:
		return 0.0
	var s := 0.0
	for i in n:
		var a := poli[i]
		var b := poli[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


static func area_poligono(poli: PackedVector2Array) -> float:
	return absf(area_con_signo(poli))


static func perimetro_poligono(poli: PackedVector2Array) -> float:
	var n := poli.size()
	if n < 2:
		return 0.0
	var p := 0.0
	for i in n:
		p += poli[i].distance_to(poli[(i + 1) % n])
	return p


static func dimensiones_poligono(poli: PackedVector2Array) -> Vector2:
	if poli.is_empty():
		return Vector2.ZERO
	var lo := poli[0]
	var hi := poli[0]
	for v: Vector2 in poli:
		lo.x = minf(lo.x, v.x)
		lo.y = minf(lo.y, v.y)
		hi.x = maxf(hi.x, v.x)
		hi.y = maxf(hi.y, v.y)
	return hi - lo


static func aabb_poligono(poli: PackedVector2Array) -> Rect2:
	if poli.is_empty():
		return Rect2()
	var lo := poli[0]
	var hi := poli[0]
	for v: Vector2 in poli:
		lo.x = minf(lo.x, v.x)
		lo.y = minf(lo.y, v.y)
		hi.x = maxf(hi.x, v.x)
		hi.y = maxf(hi.y, v.y)
	return Rect2(lo, hi - lo)


static func asegurar_ccw(poli: PackedVector2Array) -> PackedVector2Array:
	if poli.size() < 3:
		return poli.duplicate()
	if area_con_signo(poli) > 0.0:
		var inv := PackedVector2Array()
		for i in range(poli.size() - 1, -1, -1):
			inv.append(poli[i])
		return inv
	return poli.duplicate()


static func centroide_poligono(poli: PackedVector2Array) -> Vector2:
	var n := poli.size()
	if n == 0:
		return Vector2.ZERO
	if n < 3:
		var s := Vector2.ZERO
		for v: Vector2 in poli:
			s += v
		return s / float(n)
	var a := area_con_signo(poli)
	if absf(a) < 1e-6:
		var s2 := Vector2.ZERO
		for v: Vector2 in poli:
			s2 += v
		return s2 / float(n)
	var cx := 0.0
	var cy := 0.0
	for i in n:
		var p0 := poli[i]
		var p1 := poli[(i + 1) % n]
		var c := p0.x * p1.y - p1.x * p0.y
		cx += (p0.x + p1.x) * c
		cy += (p0.y + p1.y) * c
	return Vector2(cx, cy) / (6.0 * a)


static func punto_transitable_seguro(poli: PackedVector2Array) -> Vector2:
	var c := centroide_poligono(poli)
	if Geometry2D.is_point_in_polygon(c, poli):
		return c
	# Para formas en L o cóncavas, buscar el baricentro del triángulo más grande.
	var tris := Geometry2D.triangulate_polygon(poli)
	var mejor_area := -1.0
	var mejor_p := c
	var i := 0
	while i + 2 < tris.size():
		var p0 := poli[tris[i]]
		var p1 := poli[tris[i + 1]]
		var p2 := poli[tris[i + 2]]
		var ar := absf((p1 - p0).cross(p2 - p0)) * 0.5
		if ar > mejor_area:
			mejor_area = ar
			mejor_p = (p0 + p1 + p2) / 3.0
		i += 3
	return mejor_p


static func tiene_autointerseccion(poli: PackedVector2Array) -> bool:
	var n := poli.size()
	if n < 4:
		return false
	for i in n:
		var a1 := poli[i]
		var a2 := poli[(i + 1) % n]
		for j in range(i + 1, n):
			if j == i or j == (i + 1) % n or (j + 1) % n == i:
				continue
			var b1 := poli[j]
			var b2 := poli[(j + 1) % n]
			var hit: Variant = Geometry2D.segment_intersects_segment(a1, a2, b1, b2)
			if hit != null:
				return true
	return false


static func validar_parcela(poli: PackedVector2Array, otros_poligonos_mundo: Array = [], doc_transform: Dictionary = {}) -> Dictionary:
	var errores: Array[String] = []
	if poli.size() < 3:
		errores.append("La parcela necesita al menos 3 vértices")
		return {"ok": false, "errores": errores, "area": 0.0, "perimetro": 0.0}
	var area := area_poligono(poli)
	if area < 12.0:
		errores.append("Superficie demasiado pequeña (mínimo 12 m²)")
	if tiene_autointerseccion(poli):
		errores.append("El polígono de la parcela se autointersecta")
	if not otros_poligonos_mundo.is_empty() and not doc_transform.is_empty():
		var poli_m := PackedVector2Array()
		for v: Vector2 in poli:
			poli_m.append(Datos.local_a_mundo_2d(doc_transform, v))
		for otro: Variant in otros_poligonos_mundo:
			if otro is PackedVector2Array and (otro as PackedVector2Array).size() >= 3:
				var inter := Geometry2D.intersect_polygons(poli_m, otro)
				for ip: PackedVector2Array in inter:
					if area_poligono(ip) > 0.25:
						errores.append("Superposición con otra parcela o construcción")
						break
	return {
		"ok": errores.is_empty(),
		"errores": errores,
		"area": area,
		"perimetro": perimetro_poligono(poli),
		"dimensiones": dimensiones_poligono(poli),
	}


static func punto_en_parcela(doc: Dictionary, p: Vector2, tolerancia := 0.05) -> bool:
	var poli: PackedVector2Array = doc.get("parcela", {}).get("poligono", PackedVector2Array())
	if poli.size() < 3:
		return true
	if Geometry2D.is_point_in_polygon(p, poli):
		return true
	for i in poli.size():
		var a := poli[i]
		var b := poli[(i + 1) % poli.size()]
		var cp := Geometry2D.get_closest_point_to_segment(p, a, b)
		if cp.distance_to(p) <= tolerancia:
			return true
	return false


## También detecta cruces de entrantes en parcelas cóncavas con ambos extremos dentro.
static func segmento_en_parcela(doc: Dictionary, a: Vector2, b: Vector2) -> bool:
	if not punto_en_parcela(doc, a) or not punto_en_parcela(doc, b):
		return false
	var poli: PackedVector2Array = doc.parcela.poligono
	for trozo: PackedVector2Array in Geometry2D.clip_polyline_with_polygon(PackedVector2Array([a, b]), poli):
		for i in range(1, trozo.size()):
			if not punto_en_parcela(doc, trozo[i - 1].lerp(trozo[i], 0.5)):
				return false
	return true


static func contorno_en_parcela(doc: Dictionary, puntos: PackedVector2Array, cerrado := true) -> bool:
	for i in range(puntos.size() if cerrado else puntos.size() - 1):
		if not segmento_en_parcela(doc, puntos[i], puntos[(i + 1) % puntos.size()]):
			return false
	return true


# --- Cuadrícula y ajuste (snap) ---

static func aplicar_ajuste(p: Vector2, paso_grid: float, activar_grid: bool, planta: Dictionary, radio_snap := 0.32, ancla := Vector2.INF, restringir_angulo := false, paso_angular_deg := 45.0, planta_inferior: Dictionary = {}) -> Dictionary:
	var res := p
	var tipo_snap := "libre"

	# 1. Snap a extremos existentes de paredes de la planta activa (máxima prioridad).
	if not planta.is_empty() and radio_snap > 0.0:
		var mejor_d := radio_snap
		var mejor_pt := Vector2.INF
		for m: Dictionary in planta.get("paredes", []):
			for cand: Vector2 in [m["a"], m["b"]]:
				var d := cand.distance_to(p)
				if d < mejor_d:
					mejor_d = d
					mejor_pt = cand
		if mejor_pt != Vector2.INF:
			return {"punto": mejor_pt, "snap": "extremo"}

	# 1b. Snap magnético a esquinas de la planta inferior (evita muros desalineados en 2° piso).
	if not planta_inferior.is_empty() and radio_snap > 0.0:
		var mejor_di := radio_snap * 1.15
		var mejor_pti := Vector2.INF
		for mi: Dictionary in planta_inferior.get("paredes", []):
			for cand_i: Vector2 in [mi["a"], mi["b"]]:
				var di := cand_i.distance_to(p)
				if di < mejor_di:
					mejor_di = di
					mejor_pti = cand_i
		if mejor_pti != Vector2.INF:
			return {"punto": mejor_pti, "snap": "esquina_inferior"}

	# 2. Snap a líneas/segmentos existentes de la planta activa.
	if not planta.is_empty() and radio_snap > 0.0:
		var mejor_d2 := radio_snap * 0.8
		var mejor_seg := Vector2.INF
		for m: Dictionary in planta.get("paredes", []):
			var cp := Geometry2D.get_closest_point_to_segment(p, m["a"], m["b"])
			var d := cp.distance_to(p)
			if d < mejor_d2:
				mejor_d2 = d
				mejor_seg = cp
		if mejor_seg != Vector2.INF:
			return {"punto": mejor_seg, "snap": "linea"}

	# 2b. Snap colineal a ejes de paredes de la planta inferior.
	if not planta_inferior.is_empty() and radio_snap > 0.0:
		var mejor_di2 := radio_snap * 0.88
		var mejor_segi := Vector2.INF
		for mi: Dictionary in planta_inferior.get("paredes", []):
			var cpi := Geometry2D.get_closest_point_to_segment(p, mi["a"], mi["b"])
			var di2 := cpi.distance_to(p)
			if di2 < mejor_di2:
				mejor_di2 = di2
				mejor_segi = cpi
		if mejor_segi != Vector2.INF:
			return {"punto": mejor_segi, "snap": "muro_inferior"}

	# 3. Cuadrícula métrica.
	if activar_grid and paso_grid > 0.001:
		res = Vector2(snappedf(res.x, paso_grid), snappedf(res.y, paso_grid))
		tipo_snap = "grid"

	# 4. Restricción angular respecto al punto ancla (Shift).
	if restringir_angulo and ancla != Vector2.INF:
		var delta := res - ancla
		var dist := delta.length()
		if dist > 0.01:
			var step_rad := deg_to_rad(maxf(1.0, paso_angular_deg))
			var ang := snappedf(delta.angle(), step_rad)
			res = ancla + Vector2.from_angle(ang) * dist
			tipo_snap = "angulo"

	return {"punto": res, "snap": tipo_snap}


# --- Subdivisión y deduplicación de paredes ---

static func _param_en_segmento(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-8:
		return 0.0
	return clampf((p - a).dot(ab) / l2, 0.0, 1.0)


static func _soldar(p: Vector2, referencia: PackedVector2Array) -> Vector2:
	for r: Vector2 in referencia:
		if r.distance_to(p) <= TOL_VERTICE:
			return r
	return p


static func _mismo_segmento(a1: Vector2, b1: Vector2, a2: Vector2, b2: Vector2) -> bool:
	return (a1.distance_to(a2) <= TOL_VERTICE and b1.distance_to(b2) <= TOL_VERTICE) or (a1.distance_to(b2) <= TOL_VERTICE and b1.distance_to(a2) <= TOL_VERTICE)


static func _puntos_colineales_sobre_seg(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var ab := b - a
	var l := ab.length()
	if l < 1e-5:
		return out
	var dir := ab / l
	var d_c := absf((c - a).cross(dir))
	var d_d := absf((d - a).cross(dir))
	if d_c <= TOL_COLINEAL and d_d <= TOL_COLINEAL:
		var tc := (c - a).dot(dir)
		var td := (d - a).dot(dir)
		if tc > TOL_VERTICE and tc < l - TOL_VERTICE:
			out.append(c)
		if td > TOL_VERTICE and td < l - TOL_VERTICE:
			out.append(d)
	return out


## Inserta un segmento de pared en la planta resolviendo uniones en T, cruces en X,
## subdivisión con preservación de aberturas y deduplicación de segmentos compartidos.
static func insertar_pared(doc: Dictionary, planta: Dictionary, a_in: Vector2, b_in: Vector2, altura := 2.7, grosor := 0.18, mat_ext := "estuco", color_ext := Color(0.76, 0.72, 0.64, 0.9), mat_int := "pintura_lisa", color_int := Color(0.90, 0.88, 0.84, 0.0)) -> Dictionary:
	var paredes: Array = planta.get("paredes", [])
	var ref_pts := PackedVector2Array()
	for m: Dictionary in paredes:
		ref_pts.append(m["a"])
		ref_pts.append(m["b"])
	var a := _soldar(a_in, ref_pts)
	var b := _soldar(b_in, ref_pts)
	if a.distance_to(b) < MIN_LONG_PARED:
		return {"ok": false, "error": "La pared es demasiado corta", "ids": []}

	# Recolectar puntos de corte para el nuevo segmento y para paredes existentes.
	var cortes_nuevo: Array[float] = [0.0, 1.0]
	var cortes_existentes: Dictionary = {} # pared_id -> Array[float]
	var aberturas: Array = planta.get("aberturas", [])

	for m: Dictionary in paredes:
		var ma: Vector2 = m["a"]
		var mb: Vector2 = m["b"]
		var mid := str(m["id"])
		var ts_m: Array[float] = [0.0, 1.0]

		# 1. Extremos existentes tocando interior del nuevo segmento.
		for ep: Vector2 in [ma, mb]:
			var cp_n := Geometry2D.get_closest_point_to_segment(ep, a, b)
			if cp_n.distance_to(ep) <= TOL_COLINEAL:
				var tn := _param_en_segmento(cp_n, a, b)
				if tn > 0.01 and tn < 0.99:
					cortes_nuevo.append(tn)

		# 2. Extremos nuevos tocando interior de la pared existente (unión en T).
		for ep_n: Vector2 in [a, b]:
			var cp_m := Geometry2D.get_closest_point_to_segment(ep_n, ma, mb)
			if cp_m.distance_to(ep_n) <= TOL_COLINEAL:
				var tm := _param_en_segmento(cp_m, ma, mb)
				if tm > 0.01 and tm < 0.99:
					ts_m.append(tm)

		# 3. Cruce en X.
		var inter: Variant = Geometry2D.segment_intersects_segment(a, b, ma, mb)
		if inter is Vector2:
			var iv: Vector2 = inter
			var tn2 := _param_en_segmento(iv, a, b)
			var tm2 := _param_en_segmento(iv, ma, mb)
			if tn2 > 0.01 and tn2 < 0.99:
				cortes_nuevo.append(tn2)
			if tm2 > 0.01 and tm2 < 0.99:
				ts_m.append(tm2)

		# 4. Solapes colineales.
		for p_col: Vector2 in _puntos_colineales_sobre_seg(ma, mb, a, b):
			var tm3 := _param_en_segmento(p_col, ma, mb)
			if tm3 > 0.01 and tm3 < 0.99:
				ts_m.append(tm3)
		for p_col2: Vector2 in _puntos_colineales_sobre_seg(a, b, ma, mb):
			var tn3 := _param_en_segmento(p_col2, a, b)
			if tn3 > 0.01 and tn3 < 0.99:
				cortes_nuevo.append(tn3)

		if ts_m.size() > 2:
			cortes_existentes[mid] = _dedup_floats(ts_m)

	# Aplicar cortes sobre paredes existentes preservando sus aberturas.
	if not cortes_existentes.is_empty():
		var nuevas_paredes: Array = []
		for m: Dictionary in paredes:
			var mid := str(m["id"])
			if not cortes_existentes.has(mid):
				nuevas_paredes.append(m)
				continue
			var ts: Array[float] = cortes_existentes[mid]
			var ma: Vector2 = m["a"]
			var mb: Vector2 = m["b"]
			var sub_ids: Array[String] = []
			var sub_rangos: Array[Vector2] = []
			for i in range(ts.size() - 1):
				var t0 := ts[i]
				var t1 := ts[i + 1]
				var pa := ma.lerp(mb, t0)
				var pb := ma.lerp(mb, t1)
				if pa.distance_to(pb) < MIN_LONG_PARED * 0.5:
					continue
				var sub: Dictionary = m.duplicate(true)
				sub["id"] = mid if i == 0 else Datos.nuevo_id(doc, "m")
				sub["a"] = pa
				sub["b"] = pb
				nuevas_paredes.append(sub)
				sub_ids.append(str(sub["id"]))
				sub_rangos.append(Vector2(t0, t1))
			# Remapear aberturas de la pared dividida al sub-segmento correspondiente.
			var keep_ab: Array = []
			for ab: Dictionary in aberturas:
				if str(ab.get("pared_id", "")) != mid:
					keep_ab.append(ab)
					continue
				var old_t := float(ab.get("pos_t", 0.5))
				var asignada := false
				for si in sub_ids.size():
					var r := sub_rangos[si]
					if old_t >= r.x - 0.001 and old_t <= r.y + 0.001 and (r.y - r.x) > 0.01:
						var sub_len := ma.lerp(mb, r.x).distance_to(ma.lerp(mb, r.y))
						if sub_len >= float(ab.get("ancho", 0.6)) + 0.08:
							ab["pared_id"] = sub_ids[si]
							ab["pos_t"] = clampf((old_t - r.x) / (r.y - r.x), 0.05, 0.95)
							keep_ab.append(ab)
							asignada = true
							break
				if not asignada:
					# No se pudo encajar en ningún sub-tramo; se omite para evitar geometría corrupta.
					pass
			aberturas = keep_ab
		planta["paredes"] = nuevas_paredes
		planta["aberturas"] = aberturas
		paredes = planta["paredes"]

	# Insertar los sub-tramos del nuevo segmento evitando duplicados.
	var ts_n := _dedup_floats(cortes_nuevo)
	var ids_creados: Array[String] = []
	for i in range(ts_n.size() - 1):
		var pa := _soldar(a.lerp(b, ts_n[i]), ref_pts)
		var pb := _soldar(a.lerp(b, ts_n[i + 1]), ref_pts)
		if pa.distance_to(pb) < MIN_LONG_PARED:
			continue
		var duplicado := false
		for m: Dictionary in paredes:
			if _mismo_segmento(pa, pb, m["a"], m["b"]):
				duplicado = true
				ids_creados.append(str(m["id"]))
				break
		if duplicado:
			continue
		var nueva := Datos.crear_pared(doc, pa, pb, altura, grosor, true, mat_ext, color_ext, mat_int, color_int)
		paredes.append(nueva)
		ref_pts.append(pa)
		ref_pts.append(pb)
		ids_creados.append(str(nueva["id"]))

	return {"ok": not ids_creados.is_empty(), "ids": ids_creados}


static func _dedup_floats(arr: Array[float]) -> Array[float]:
	arr.sort()
	var out: Array[float] = []
	for v: float in arr:
		if out.is_empty() or absf(v - out[out.size() - 1]) > 0.015:
			out.append(v)
	return out


## Mueve un vértice compartido por varias paredes manteniendo todas las conexiones.
static func mover_vertice(planta: Dictionary, origen: Vector2, destino: Vector2) -> int:
	var movidas := 0
	for m: Dictionary in planta.get("paredes", []):
		var cambio := false
		if (m["a"] as Vector2).distance_to(origen) <= TOL_VERTICE:
			m["a"] = destino
			cambio = true
		if (m["b"] as Vector2).distance_to(origen) <= TOL_VERTICE:
			m["b"] = destino
			cambio = true
		if cambio:
			movidas += 1
	return movidas


## Divide manualmente una pared existente en `t` (0.1..0.9) remapeando sus aberturas.
static func dividir_pared(doc: Dictionary, planta: Dictionary, pared_id: String, t: float) -> Array[String]:
	var tc := clampf(t, 0.1, 0.9)
	var paredes: Array = planta.get("paredes", [])
	for i in paredes.size():
		var m: Dictionary = paredes[i]
		if str(m["id"]) != pared_id:
			continue
		var a: Vector2 = m["a"]
		var b: Vector2 = m["b"]
		var mid := a.lerp(b, tc)
		if a.distance_to(mid) < MIN_LONG_PARED or mid.distance_to(b) < MIN_LONG_PARED:
			return []
		var m2: Dictionary = m.duplicate(true)
		m2["id"] = Datos.nuevo_id(doc, "m")
		m["b"] = mid
		m2["a"] = mid
		paredes.append(m2)
		var id1 := str(m["id"])
		var id2 := str(m2["id"])
		for ab: Dictionary in planta.get("aberturas", []):
			if str(ab.get("pared_id", "")) == pared_id:
				var ot := float(ab.get("pos_t", 0.5))
				if ot <= tc:
					ab["pared_id"] = id1
					ab["pos_t"] = clampf(ot / tc, 0.05, 0.95)
				else:
					ab["pared_id"] = id2
					ab["pos_t"] = clampf((ot - tc) / (1.0 - tc), 0.05, 0.95)
		return [id1, id2]
	return []


# --- Detección topológica de habitaciones (grafo planar half-edge) ---

static func _clave_v(v: Vector2) -> String:
	return "%d_%d" % [roundi(v.x * 25.0), roundi(v.y * 25.0)]


static func recalcular_habitaciones(doc: Dictionary, planta: Dictionary) -> void:
	var paredes: Array = planta.get("paredes", [])
	var habitaciones_prev: Array = planta.get("habitaciones", [])

	if paredes.size() < 3:
		planta["habitaciones"] = []
		for m: Dictionary in paredes:
			if not bool(m.get("es_exterior_manual", false)):
				m["es_exterior"] = true
		return

	# Construir grafo de vértices y aristas (sin modificar paredes reales).
	var nodos_pos: Dictionary = {} # key -> Vector2
	var adj: Dictionary = {} # key -> Array[Dictionary{to, pared_id}]
	var aristas: Array[Dictionary] = []

	for m: Dictionary in paredes:
		var ka := _clave_v(m["a"])
		var kb := _clave_v(m["b"])
		if ka == kb:
			continue
		if not nodos_pos.has(ka):
			nodos_pos[ka] = m["a"]
			adj[ka] = []
		if not nodos_pos.has(kb):
			nodos_pos[kb] = m["b"]
			adj[kb] = []
		var pid := str(m["id"])
		aristas.append({"u": ka, "v": kb, "pared_id": pid})
		adj[ka].append({"to": kb, "pared_id": pid})
		adj[kb].append({"to": ka, "pared_id": pid})

	# Podar iterativamente ramas colgantes (grado <= 1) sobre copia de adyacencia.
	var vivos: Dictionary = {}
	for k: String in adj:
		vivos[k] = true
	var cambio := true
	while cambio:
		cambio = false
		for k: String in vivos.keys():
			var deg := 0
			for nb: Dictionary in adj[k]:
				if vivos.has(nb["to"]):
					deg += 1
			if deg <= 1:
				vivos.erase(k)
				cambio = true

	var he_dir: Dictionary = {} # "u->v" -> Dictionary{u, v, pared_id, ang}
	var salientes: Dictionary = {} # u -> Array[String(he_key)]
	for ar: Dictionary in aristas:
		var u: String = ar["u"]
		var v: String = ar["v"]
		if not vivos.has(u) or not vivos.has(v):
			continue
		var pu: Vector2 = nodos_pos[u]
		var pv: Vector2 = nodos_pos[v]
		var k1 := "%s>%s" % [u, v]
		var k2 := "%s>%s" % [v, u]
		if not he_dir.has(k1):
			he_dir[k1] = {"u": u, "v": v, "pared_id": ar["pared_id"], "ang": (pv - pu).angle()}
			if not salientes.has(u):
				salientes[u] = []
			salientes[u].append(k1)
		if not he_dir.has(k2):
			he_dir[k2] = {"u": v, "v": u, "pared_id": ar["pared_id"], "ang": (pu - pv).angle()}
			if not salientes.has(v):
				salientes[v] = []
			salientes[v].append(k2)

	# Ordenar half-edges salientes por ángulo ascendente.
	for u: String in salientes:
		var lst: Array = salientes[u]
		lst.sort_custom(func(a: String, b: String) -> bool:
			return float(he_dir[a]["ang"]) < float(he_dir[b]["ang"])
		)

	# Recorrer caras mínimas interiores.
	var visitado: Dictionary = {}
	var caras_crudas: Array[Dictionary] = []

	for he_start: String in he_dir:
		if visitado.has(he_start):
			continue
		var ciclo_pts := PackedVector2Array()
		var ciclo_paredes: Array[String] = []
		var actual := he_start
		var valido := true
		var pasos := 0
		var max_pasos := he_dir.size() + 4
		while pasos < max_pasos:
			pasos += 1
			visitado[actual] = true
			var info: Dictionary = he_dir[actual]
			var u: String = info["u"]
			var v: String = info["v"]
			ciclo_pts.append(nodos_pos[u])
			ciclo_paredes.append(str(info["pared_id"]))
			var rev := "%s>%s" % [v, u]
			var outs: Array = salientes.get(v, [])
			if outs.is_empty():
				valido = false
				break
			var idx := outs.find(rev)
			if idx < 0:
				valido = false
				break
			# Girar al siguiente half-edge en sentido horario (cara mínima en pantalla Y-down).
			var next_idx := (idx - 1 + outs.size()) % outs.size()
			actual = outs[next_idx]
			if actual == he_start:
				break
		if valido and ciclo_pts.size() >= 3 and actual == he_start:
			# Filtrar ciclos con vértices repetidos (artefactos de vértices de corte / figuras en 8).
			var vistos_v := {}
			var simple := true
			for vp: Vector2 in ciclo_pts:
				var kv := _clave_v(vp)
				if vistos_v.has(kv):
					simple = false
					break
				vistos_v[kv] = true
			if not simple:
				continue
			var s_area := area_con_signo(ciclo_pts)
			# Descartar la cara exterior (en este ordenamiento, las caras interiores tienen s_area > 0).
			if s_area > 0.35:
				caras_crudas.append({
					"poligono": ciclo_pts,
					"area": s_area,
					"pared_ids": _dedup_strings(ciclo_paredes),
				})

	# Contar cuántas habitaciones comparten cada pared para detectar muros exteriores.
	var conteo_pared: Dictionary = {}
	for c: Dictionary in caras_crudas:
		for pid: String in c["pared_ids"]:
			conteo_pared[pid] = int(conteo_pared.get(pid, 0)) + 1

	for m: Dictionary in paredes:
		if not bool(m.get("es_exterior_manual", false)):
			m["es_exterior"] = int(conteo_pared.get(str(m["id"]), 0)) < 2

	# Preservar identidad, categoría y material de habitaciones previas por máxima superposición.
	var usadas: Dictionary = {}
	var nuevas_habs: Array = []
	for c: Dictionary in caras_crudas:
		var poli: PackedVector2Array = c["poligono"]
		var mejor_prev: Dictionary = {}
		var mejor_overlap := 0.25
		for prev: Dictionary in habitaciones_prev:
			var pid_prev := str(prev.get("id", ""))
			if usadas.has(pid_prev):
				continue
			var p_prev: PackedVector2Array = prev.get("poligono", PackedVector2Array())
			if p_prev.size() < 3:
				continue
			var inter := Geometry2D.intersect_polygons(poli, p_prev)
			var ov := 0.0
			for ip: PackedVector2Array in inter:
				ov += area_poligono(ip)
			if ov > mejor_overlap:
				mejor_overlap = ov
				mejor_prev = prev

		var hab_id := ""
		var cat := "otro"
		var nombre := "Habitación"
		var mat_suelo := "hormigon"
		var color_suelo := Color(0.60, 0.58, 0.54, 0.7)
		if not mejor_prev.is_empty():
			hab_id = str(mejor_prev["id"])
			usadas[hab_id] = true
			cat = str(mejor_prev.get("categoria", "otro"))
			nombre = str(mejor_prev.get("nombre", Datos.NOMBRES_CATEGORIA.get(cat, "Habitación")))
			mat_suelo = str(mejor_prev.get("material_suelo", "hormigon"))
			color_suelo = mejor_prev.get("color_suelo", color_suelo)
		else:
			hab_id = Datos.nuevo_id(doc, "h")
			nombre = "Habitación %d" % (nuevas_habs.size() + 1)

		var pt_t := punto_transitable_seguro(poli)
		nuevas_habs.append({
			"id": hab_id,
			"nivel": int(planta.get("nivel", 0)),
			"categoria": cat,
			"nombre": nombre,
			"poligono": poli,
			"area": float(c["area"]),
			"perimetro": perimetro_poligono(poli),
			"centroide": centroide_poligono(poli),
			"punto_transitable": pt_t,
			"pared_ids": c["pared_ids"],
			"material_suelo": mat_suelo,
			"color_suelo": color_suelo,
			"accesos": [],
			"vecinos": [],
		})

	planta["habitaciones"] = nuevas_habs
	_sincronizar_acabados_con_habitaciones(doc, planta)
	_actualizar_conectividad_planta(planta)


## Devuelve true si la habitación es interior (excluye patios interiores marcados).
static func es_habitacion_interior(h: Dictionary) -> bool:
	return str(h.get("categoria", "otro")) != "patio_interior"


## Devuelve la unión exacta de las habitaciones interiores reales de una planta
## (NUNCA usa convex_hull, evitando rellenar entrantes L/U/T/H o patios).
static func huella_real_planta(planta: Dictionary, incluir_patios := false) -> Array[PackedVector2Array]:
	var poligonos: Array[PackedVector2Array] = []
	for h: Dictionary in planta.get("habitaciones", []):
		if not incluir_patios and not es_habitacion_interior(h):
			continue
		var p: PackedVector2Array = h.get("poligono", PackedVector2Array())
		if p.size() >= 3 and area_poligono(p) > 0.15:
			poligonos.append(asegurar_ccw(p))
	if poligonos.is_empty():
		return []
	var unidos := _unir_poligonos(poligonos)
	return unidos


## Devuelve la huella expandida hasta la cara exterior real de los muros (`+grosor * 0.5`),
## y opcionalmente incluye franjas estructurales bajo muros aún no cerrados (evita paredes
## flotantes en 2° piso mientras se dibuja y elimina cualquier ranura entre pisos).
static func huella_exterior_con_grosor(planta: Dictionary, incluir_muros_sueltos := false) -> Array[PackedVector2Array]:
	if planta.is_empty():
		return []
	var paredes: Array = planta.get("paredes", [])
	var medio_g := 0.09
	if not paredes.is_empty():
		var suma_g := 0.0
		for m_g: Dictionary in paredes:
			suma_g += maxf(0.10, float(m_g.get("grosor", 0.18)))
		medio_g = (suma_g / float(paredes.size())) * 0.5
	var candidatos: Array[PackedVector2Array] = []
	for base_p: PackedVector2Array in huella_real_planta(planta, false):
		var exp_arr := Geometry2D.offset_polygon(base_p, medio_g, Geometry2D.JOIN_MITER)
		var agrego := false
		for ep: PackedVector2Array in exp_arr:
			if ep.size() >= 3 and not Geometry2D.is_polygon_clockwise(ep) and area_poligono(ep) > 0.15:
				candidatos.append(asegurar_ccw(ep))
				agrego = true
		if not agrego:
			candidatos.append(asegurar_ccw(base_p))
	if incluir_muros_sueltos:
		for m: Dictionary in paredes:
			var a: Vector2 = m["a"]
			var b: Vector2 = m["b"]
			var l := a.distance_to(b)
			if l < 0.08:
				continue
			var dir := (b - a) / l
			var hg := maxf(0.10, float(m.get("grosor", 0.18)) * 0.52)
			var n2 := Vector2(-dir.y, dir.x) * hg
			var ext := dir * hg
			var tira := PackedVector2Array([
				a - ext - n2,
				b + ext - n2,
				b + ext + n2,
				a - ext + n2,
			])
			candidatos.append(asegurar_ccw(tira))
	return _unir_poligonos(candidatos)


## Detecta sectores/alas de `planta_inf` (p. ej. garaje lateral o ampliación en 1° piso)
## que no están cubiertos por `planta_sup`, para techarlos automáticamente por separado.
static func alas_descubiertas_planta_inferior(planta_inf: Dictionary, planta_sup: Dictionary) -> Array[PackedVector2Array]:
	var resultado: Array[PackedVector2Array] = []
	if planta_inf.is_empty():
		return resultado
	var alas_inf := descomponer_en_alas(planta_inf)
	var cubierta_sup := huella_exterior_con_grosor(planta_sup, false)
	if cubierta_sup.is_empty():
		return alas_inf
	for ala: PackedVector2Array in alas_inf:
		var trozos: Array[PackedVector2Array] = [asegurar_ccw(ala)]
		for sup_p: PackedVector2Array in cubierta_sup:
			var siguientes: Array[PackedVector2Array] = []
			for tr: PackedVector2Array in trozos:
				var clips := Geometry2D.clip_polygons(tr, sup_p)
				for cp: PackedVector2Array in clips:
					if cp.size() >= 3 and not Geometry2D.is_polygon_clockwise(cp) and area_poligono(cp) >= 2.4:
						siguientes.append(asegurar_ccw(cp))
			trozos = siguientes
		for tr_ok: PackedVector2Array in trozos:
			var box := aabb_poligono(tr_ok)
			if box.size.x >= 1.25 and box.size.y >= 1.25 and area_poligono(tr_ok) >= 2.5:
				resultado.append(tr_ok)
	return resultado


static func _unir_poligonos(lista: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	if lista.is_empty():
		return []
	var acc: Array[PackedVector2Array] = []
	for p_in: PackedVector2Array in lista:
		var actual := asegurar_ccw(p_in)
		var fusionado := true
		while fusionado:
			fusionado = false
			var restantes: Array[PackedVector2Array] = []
			for otro: PackedVector2Array in acc:
				var merged := Geometry2D.merge_polygons(actual, otro)
				if merged.size() == 1:
					actual = asegurar_ccw(merged[0])
					fusionado = true
				else:
					restantes.append(otro)
			acc = restantes
		acc.append(actual)
	return acc


## Sincroniza la partición de acabados interiores (`pl["acabados_suelo"]`) con las
## habitaciones actuales garantizando: 0 superficies fuera de habitaciones y 0 solapes.
static func _sincronizar_acabados_con_habitaciones(doc: Dictionary, planta: Dictionary) -> void:
	if not planta.has("acabados_suelo"):
		planta["acabados_suelo"] = []
	# Migración transparente de suelos legacy (02E-C) la primera vez.
	var legacy: Array = planta.get("suelos", [])
	if not legacy.is_empty() and (planta["acabados_suelo"] as Array).is_empty():
		for ls: Dictionary in legacy:
			var lp: PackedVector2Array = ls.get("poligono", PackedVector2Array())
			if lp.size() >= 3:
				pintar_acabado_suelo(doc, planta, lp, str(ls.get("material", "hormigon")), ls.get("color", Color(0.60, 0.58, 0.54, 0.7)), false)
		planta["suelos"] = []

	var validos := huella_real_planta(planta, false)
	if validos.is_empty():
		planta["acabados_suelo"] = []
		return

	# Recortar todos los acabados existentes estrictamente dentro de las habitaciones actuales.
	var recortados: Array = []
	for ac: Dictionary in planta["acabados_suelo"]:
		var p_ac: PackedVector2Array = ac.get("poligono", PackedVector2Array())
		if p_ac.size() < 3:
			continue
		for hv: PackedVector2Array in validos:
			var inter := Geometry2D.intersect_polygons(p_ac, hv)
			for ip: PackedVector2Array in inter:
				if ip.size() >= 3 and area_poligono(ip) >= 0.02:
					var copia_ac := ac.duplicate()
					copia_ac["poligono"] = asegurar_ccw(ip)
					recortados.append(copia_ac)

	# Eliminar solapes internos y asegurar cobertura para habitaciones recién creadas.
	var final_ac: Array = []
	for item: Dictionary in recortados:
		var p_it: PackedVector2Array = item["poligono"]
		var resto := [p_it]
		for prev: Dictionary in final_ac:
			var sig_r: Array = []
			for rp: PackedVector2Array in resto:
				for cp: PackedVector2Array in Geometry2D.clip_polygons(rp, prev["poligono"]):
					if cp.size() >= 3 and area_poligono(cp) >= 0.02:
						sig_r.append(asegurar_ccw(cp))
			resto = sig_r
			if resto.is_empty():
				break
		for rp2: PackedVector2Array in resto:
			final_ac.append(Datos.crear_acabado_suelo(doc, rp2, str(item["material"]), item["color"], str(item.get("habitacion_id", ""))))

	# Rellenar zonas interiores descubiertas con el material por defecto de su habitación.
	for h: Dictionary in planta.get("habitaciones", []):
		if not es_habitacion_interior(h):
			continue
		var ph: PackedVector2Array = h.get("poligono", PackedVector2Array())
		if ph.size() < 3:
			continue
		var sin_cubrir := [asegurar_ccw(ph)]
		for ex: Dictionary in final_ac:
			var next_u: Array = []
			for sp: PackedVector2Array in sin_cubrir:
				for cp2: PackedVector2Array in Geometry2D.clip_polygons(sp, ex["poligono"]):
					if cp2.size() >= 3 and area_poligono(cp2) >= 0.02:
						next_u.append(asegurar_ccw(cp2))
			sin_cubrir = next_u
			if sin_cubrir.is_empty():
				break
		for rem: PackedVector2Array in sin_cubrir:
			final_ac.append(Datos.crear_acabado_suelo(doc, rem, str(h.get("material_suelo", "hormigon")), h.get("color_suelo", Color(0.60, 0.58, 0.54, 0.7)), str(h.get("id", ""))))

	planta["acabados_suelo"] = _compactar_acabados_suelo(doc, final_ac)


## Pinta un área de acabado de suelo recortándola al interior válido y restándola
## de los acabados previos para garantizar CERO superposición y CERO acumulación.
static func pintar_acabado_suelo(doc: Dictionary, planta: Dictionary, poli_area: PackedVector2Array, material: String, color: Color, validar_interior := true) -> int:
	if poli_area.size() < 3:
		return 0
	if not planta.has("acabados_suelo"):
		planta["acabados_suelo"] = []

	var piezas_nuevas: Array[PackedVector2Array] = []
	if validar_interior:
		var validos := huella_real_planta(planta, false)
		for hv: PackedVector2Array in validos:
			for ip: PackedVector2Array in Geometry2D.intersect_polygons(asegurar_ccw(poli_area), hv):
				if ip.size() >= 3 and area_poligono(ip) >= 0.02:
					piezas_nuevas.append(asegurar_ccw(ip))
		if piezas_nuevas.is_empty():
			return 0
	else:
		piezas_nuevas.append(asegurar_ccw(poli_area))

	# Restar las nuevas piezas de todos los acabados existentes.
	var sobrevivientes: Array = []
	for ex: Dictionary in planta["acabados_suelo"]:
		var restos: Array = [asegurar_ccw(ex["poligono"])]
		for pn: PackedVector2Array in piezas_nuevas:
			var sig: Array = []
			for r: PackedVector2Array in restos:
				for cp: PackedVector2Array in Geometry2D.clip_polygons(r, pn):
					if cp.size() >= 3 and area_poligono(cp) >= 0.02:
						sig.append(asegurar_ccw(cp))
			restos = sig
			if restos.is_empty():
				break
		for r2: PackedVector2Array in restos:
			sobrevivientes.append({
				"id": str(ex.get("id", Datos.nuevo_id(doc, "af"))),
				"poligono": r2,
				"material": str(ex.get("material", "hormigon")),
				"color": ex.get("color", Color(0.60, 0.58, 0.54, 0.7)),
				"habitacion_id": str(ex.get("habitacion_id", "")),
			})

	for pn2: PackedVector2Array in piezas_nuevas:
		sobrevivientes.append(Datos.crear_acabado_suelo(doc, pn2, material, color, ""))

	planta["acabados_suelo"] = _compactar_acabados_suelo(doc, sobrevivientes)
	return piezas_nuevas.size()


## Fusiona parches adyacentes con el mismo material para evitar fragmentación tras
## decenas de operaciones de pintura.
static func _compactar_acabados_suelo(doc: Dictionary, lista: Array) -> Array:
	var por_mat: Dictionary = {}
	for ac: Dictionary in lista:
		var mat := str(ac.get("material", "hormigon"))
		var col: Color = ac.get("color", Color(0.60, 0.58, 0.54, 0.7))
		var clave := "%s|%.2f,%.2f,%.2f" % [mat, col.r, col.g, col.b]
		if not por_mat.has(clave):
			por_mat[clave] = {"material": mat, "color": col, "hid": str(ac.get("habitacion_id", "")), "polis": []}
		var p: PackedVector2Array = ac.get("poligono", PackedVector2Array())
		if p.size() >= 3 and area_poligono(p) >= 0.02:
			(por_mat[clave]["polis"] as Array).append(asegurar_ccw(p))

	var out: Array = []
	for clave: String in por_mat:
		var grp: Dictionary = por_mat[clave]
		var arr_p: Array[PackedVector2Array] = []
		for pv: PackedVector2Array in grp["polis"]:
			arr_p.append(pv)
		var unidos := _unir_poligonos(arr_p)
		for up: PackedVector2Array in unidos:
			out.append(Datos.crear_acabado_suelo(doc, up, str(grp["material"]), grp["color"], str(grp["hid"])))
	return out


## Descompone una planta en alas rectangulares limpias (L, T, U o compuestas)
## usando las habitaciones reales, evitando cubrir patios o espacios exteriores.
static func descomponer_en_alas(planta: Dictionary) -> Array[PackedVector2Array]:
	var habs: Array = planta.get("habitaciones", [])
	var rects: Array[Rect2] = []
	for h: Dictionary in habs:
		if not es_habitacion_interior(h):
			continue
		var p: PackedVector2Array = h.get("poligono", PackedVector2Array())
		if p.size() < 3:
			continue
		var box := aabb_poligono(p)
		if box.size.x >= 0.5 and box.size.y >= 0.5:
			# Si la habitación en sí es muy cóncava (ej. en L), usar su polígono real directo.
			var ratio := area_poligono(p) / maxf(0.01, box.size.x * box.size.y)
			if ratio < 0.99999:
				var res_directo: Array[PackedVector2Array] = []
				for h2: Dictionary in habs:
					if es_habitacion_interior(h2):
						res_directo.append(asegurar_ccw(h2["poligono"]))
				return res_directo
			rects.append(box)

	if rects.is_empty():
		if not habs.is_empty():
			return []
		var env := envolvente_planta(planta)
		var contornos: Array[PackedVector2Array] = []
		if env.size() >= 3:
			contornos.append(env)
		return contornos

	# Agrupar rectángulos que forman una banda rectangular mayor sin huecos (merge greedy).
	var cambiado := true
	while cambiado:
		cambiado = false
		var n := rects.size()
		for i in n:
			for j in range(i + 1, n):
				var a := rects[i]
				var b := rects[j]
				var comparte_y := absf(a.position.y - b.position.y) < 0.15 and absf(a.end.y - b.end.y) < 0.15 and (absf(a.end.x - b.position.x) < 0.25 or absf(b.end.x - a.position.x) < 0.25 or a.intersects(b))
				var comparte_x := absf(a.position.x - b.position.x) < 0.15 and absf(a.end.x - b.end.x) < 0.15 and (absf(a.end.y - b.position.y) < 0.25 or absf(b.end.y - a.position.y) < 0.25 or a.intersects(b))
				if comparte_y or comparte_x:
					rects[i] = a.merge(b)
					rects.remove_at(j)
					cambiado = true
					break
			if cambiado:
				break

	var out: Array[PackedVector2Array] = []
	for r: Rect2 in rects:
		out.append(asegurar_ccw(PackedVector2Array([
			r.position,
			Vector2(r.end.x, r.position.y),
			r.end,
			Vector2(r.position.x, r.end.y),
		])))
	return out


static func _dedup_strings(arr: Array[String]) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for s: String in arr:
		if not seen.has(s):
			seen[s] = true
			out.append(s)
	return out


static func _actualizar_conectividad_planta(planta: Dictionary) -> void:
	var habs: Array = planta.get("habitaciones", [])
	var hab_por_pared: Dictionary = {} # pared_id -> Array[hab_id]
	var hab_por_id: Dictionary = {}
	for h: Dictionary in habs:
		var hid := str(h["id"])
		hab_por_id[hid] = h
		h["accesos"] = []
		h["vecinos"] = []
		for pid: String in h.get("pared_ids", []):
			if not hab_por_pared.has(pid):
				hab_por_pared[pid] = []
			hab_por_pared[pid].append(hid)

	for ab: Dictionary in planta.get("aberturas", []):
		if str(ab.get("clase", "")) != "puerta":
			continue
		var pid := str(ab.get("pared_id", ""))
		var aid := str(ab.get("id", ""))
		var conectadas: Array = hab_por_pared.get(pid, [])
		if conectadas.size() >= 2:
			var h0: Dictionary = hab_por_id[conectadas[0]]
			var h1: Dictionary = hab_por_id[conectadas[1]]
			h0["accesos"].append({"abertura_id": aid, "hacia": conectadas[1], "exterior": false})
			h1["accesos"].append({"abertura_id": aid, "hacia": conectadas[0], "exterior": false})
			if not (conectadas[1] in h0["vecinos"]):
				h0["vecinos"].append(conectadas[1])
			if not (conectadas[0] in h1["vecinos"]):
				h1["vecinos"].append(conectadas[0])
		elif conectadas.size() == 1:
			var hx: Dictionary = hab_por_id[conectadas[0]]
			hx["accesos"].append({"abertura_id": aid, "hacia": "exterior", "exterior": true})


# --- Validación de aberturas ---

static func validar_abertura(planta: Dictionary, pared: Dictionary, pos_t: float, ancho: float, alto: float, antepecho: float, ignorar_id := "") -> Dictionary:
	var a: Vector2 = pared["a"]
	var b: Vector2 = pared["b"]
	var long_p := a.distance_to(b)
	var alt_p := float(pared.get("altura", 2.7))
	if ancho + MARGEN_ABERTURA * 2.0 > long_p:
		return {"ok": false, "error": "La abertura no cabe en esta pared (%.2f m disponibles)" % long_p}
	if antepecho + alto > alt_p - 0.08:
		return {"ok": false, "error": "La altura de la abertura excede la pared (%.2f m)" % alt_p}
	if antepecho < 0.0:
		return {"ok": false, "error": "Antepecho inválido"}

	var centro := pos_t * long_p
	var half := ancho * 0.5
	var s0 := centro - half
	var s1 := centro + half
	if s0 < MARGEN_ABERTURA or s1 > long_p - MARGEN_ABERTURA:
		return {"ok": false, "error": "Demasiado cerca de una esquina"}

	var pid := str(pared["id"])
	for ab: Dictionary in planta.get("aberturas", []):
		if str(ab.get("id", "")) == ignorar_id or str(ab.get("pared_id", "")) != pid:
			continue
		var oc := float(ab.get("pos_t", 0.5)) * long_p
		var oh := float(ab.get("ancho", 0.8)) * 0.5
		if s0 < oc + oh + 0.06 and s1 > oc - oh - 0.06:
			return {"ok": false, "error": "Se superpone con otra abertura"}

	return {"ok": true, "error": "", "centro_s": centro}


# --- Escaleras y apoyos entre plantas ---

static func recalcular_escalera(doc: Dictionary, esc: Dictionary) -> void:
	var dh := Datos.altura_entre_plantas(doc, int(esc.get("nivel_origen", 0)))
	var n_pel := maxi(8, ceili(dh / 0.18))
	var contrahuella := dh / float(n_pel)
	var ancho := float(esc.get("ancho", 1.0))
	var largo := float(esc.get("largo", 3.2))
	var tipo := str(esc.get("tipo", "recta"))
	var ori: Vector2 = esc.get("origen", Vector2.ZERO)
	var rot := float(esc.get("rotacion", 0.0))

	var hw := ancho * 0.5
	var hl := largo * 0.5
	var local_hole := PackedVector2Array()
	var entrada_l := Vector2.ZERO
	var salida_l := Vector2.ZERO

	if tipo == "recta":
		var huella := clampf(largo / float(n_pel), 0.22, 0.34)
		esc["huella"] = huella
		local_hole = PackedVector2Array([
			Vector2(-hw, -hl), Vector2(hw, -hl), Vector2(hw, hl), Vector2(-hw, hl)
		])
		entrada_l = Vector2(0.0, hl + 0.25)
		salida_l = Vector2(0.0, -hl - 0.25)
	elif tipo == "en_l":
		var w_tot := ancho * 2.0 + 0.1
		var l_tot := maxf(largo, ancho * 2.2)
		esc["huella"] = 0.25
		local_hole = PackedVector2Array([
			Vector2(-w_tot * 0.5, -l_tot * 0.5),
			Vector2(w_tot * 0.5, -l_tot * 0.5),
			Vector2(w_tot * 0.5, l_tot * 0.5),
			Vector2(-w_tot * 0.5, l_tot * 0.5),
		])
		entrada_l = Vector2(-ancho * 0.5, l_tot * 0.5 + 0.25)
		salida_l = Vector2(w_tot * 0.5 + 0.25, -l_tot * 0.5 + ancho * 0.5)
	else: # en_u
		var w_tot_u := ancho * 2.15
		var l_tot_u := maxf(largo * 0.85, ancho * 2.2)
		esc["huella"] = 0.25
		local_hole = PackedVector2Array([
			Vector2(-w_tot_u * 0.5, -l_tot_u * 0.5),
			Vector2(w_tot_u * 0.5, -l_tot_u * 0.5),
			Vector2(w_tot_u * 0.5, l_tot_u * 0.5),
			Vector2(-w_tot_u * 0.5, l_tot_u * 0.5),
		])
		entrada_l = Vector2(-ancho * 0.55, l_tot_u * 0.5 + 0.25)
		salida_l = Vector2(ancho * 0.55, l_tot_u * 0.5 + 0.25)

	var hole := PackedVector2Array()
	for v: Vector2 in local_hole:
		hole.append(ori + v.rotated(rot))
	esc["peldanos"] = n_pel
	esc["contrahuella"] = contrahuella
	esc["poligono_hueco"] = hole
	esc["entrada_local"] = ori + entrada_l.rotated(rot)
	esc["salida_local"] = ori + salida_l.rotated(rot)


static func envolvente_planta(planta: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for m: Dictionary in planta.get("paredes", []):
		pts.append(m["a"])
		pts.append(m["b"])
	for s: Dictionary in planta.get("suelos", []):
		for v: Vector2 in s.get("poligono", PackedVector2Array()):
			pts.append(v)
	if pts.size() < 3:
		return PackedVector2Array()
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() >= 2 and hull[0].distance_to(hull[hull.size() - 1]) < 0.01:
		hull.remove_at(hull.size() - 1)
	return asegurar_ccw(hull)


static func comprobar_apoyos_planta(doc: Dictionary, nivel: int) -> Dictionary:
	if nivel <= 0:
		return {"ok": true, "porcentaje_apoyo": 100.0}
	var p_sup := Datos.obtener_planta(doc, nivel)
	var p_inf := Datos.obtener_planta(doc, nivel - 1)
	if p_sup.is_empty() or p_inf.is_empty():
		return {"ok": false, "porcentaje_apoyo": 0.0}
	var hull_sup := envolvente_planta(p_sup)
	var hull_inf := envolvente_planta(p_inf)
	if hull_sup.size() < 3 or hull_inf.size() < 3:
		return {"ok": true, "porcentaje_apoyo": 0.0}
	var a_sup := area_poligono(hull_sup)
	if a_sup < 0.1:
		return {"ok": true, "porcentaje_apoyo": 100.0}
	var inter := Geometry2D.intersect_polygons(hull_sup, hull_inf)
	var a_ov := 0.0
	for ip: PackedVector2Array in inter:
		a_ov += area_poligono(ip)
	var pct := clampf((a_ov / a_sup) * 100.0, 0.0, 100.0)
	return {"ok": pct >= 60.0, "porcentaje_apoyo": pct}


static func recalcular_todo(doc: Dictionary) -> void:
	for pl: Dictionary in doc.get("plantas", []):
		recalcular_habitaciones(doc, pl)
		for esc: Dictionary in pl.get("escaleras", []):
			recalcular_escalera(doc, esc)
	_actualizar_puntos_cierre(doc)


static func _actualizar_puntos_cierre(doc: Dictionary) -> void:
	var par: Dictionary = doc.get("parcela", {})
	var poli: PackedVector2Array = par.get("poligono", PackedVector2Array())
	var pts: Array = []
	for i in poli.size():
		pts.append({
			"id": "cierre_v_%d" % i,
			"tipo": "vertice_parcela",
			"local_xz": poli[i],
			"mundo_xz": Datos.local_a_mundo_2d(doc, poli[i]),
		})
	if par.has("acceso_principal"):
		var ap: Vector2 = par["acceso_principal"]
		pts.append({
			"id": "cierre_peatonal",
			"tipo": "acceso_peatonal",
			"local_xz": ap,
			"mundo_xz": Datos.local_a_mundo_2d(doc, ap),
		})
	if bool(par.get("tiene_acceso_vehicular", false)) and par.has("acceso_vehicular"):
		var av: Vector2 = par["acceso_vehicular"]
		pts.append({
			"id": "cierre_vehicular",
			"tipo": "acceso_vehicular",
			"local_xz": av,
			"mundo_xz": Datos.local_a_mundo_2d(doc, av),
		})
	doc["exterior"]["puntos_conexion_cierres"] = pts


static func rect_poligono(centro: Vector2, ancho: float, fondo: float, rotacion := 0.0) -> PackedVector2Array:
	var hw := ancho * 0.5
	var hd := fondo * 0.5
	var pts := [
		Vector2(-hw, hd), Vector2(hw, hd), Vector2(hw, -hd), Vector2(-hw, -hd)
	]
	var out := PackedVector2Array()
	for v: Vector2 in pts:
		out.append(centro + v.rotated(rotacion))
	return out
