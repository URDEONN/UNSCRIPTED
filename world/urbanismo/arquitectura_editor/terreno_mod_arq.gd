extends RefCounted
class_name TerrenoModArq
## Motor independiente de terraformación y nivelación localizada del terreno (Sprint 02E.2-C).
##
## Trabaja sobre una capa dispersa de vértices indexada igual que `Comarca`
## (`N = 513`, `RADIO = 256`, `k = (z + 256) * 513 + (x + 256)`), conservando
## la semilla original del mapa y actualizando únicamente los sectores afectados.

const N := 513
const RADIO := 256

const HERRAMIENTAS := ["aplanar", "radier", "elevar", "rebajar", "suavizar", "igualar"]
const MODOS_SELECCION := ["circulo", "cuadrado", "rect", "poligono", "parcela", "huella", "huella_margen"]

var operaciones: Array[Dictionary] = []
var _undo_pila: Array[Array] = []
var _redo_pila: Array[Array] = []
var _siguiente_id := 1

# Mapa disperso k -> Vector4(h_obj, peso, excluir_veg, es_fijo)
var capa_vertices: Dictionary = {}
# Almacena las altitudes base originales de los vértices tocados cuando no hay `obras`.
var _alt_orig_local: Dictionary = {}
var ultimo_tiempo_ms := 0.0


func limpiar() -> void:
	operaciones.clear()
	_undo_pila.clear()
	_redo_pila.clear()
	capa_vertices.clear()
	_alt_orig_local.clear()
	_siguiente_id = 1


func _nuevo_id() -> String:
	var id := "tm_%d" % _siguiente_id
	_siguiente_id += 1
	return id


static func clave_vertice(x: int, z: int) -> int:
	return (z + RADIO) * N + (x + RADIO)


static func altura_mapa(mapa: Object, x: float, z: float) -> float:
	if mapa == null:
		return 0.0
	if mapa.has_method("altura"):
		return float(mapa.call("altura", x, z))
	return 0.0


static func expandir_poligono(poli: PackedVector2Array, margen: float) -> PackedVector2Array:
	if poli.size() < 3 or is_zero_approx(margen):
		return poli
	var offs := Geometry2D.offset_polygon(poli, margen, Geometry2D.JOIN_MITER)
	if not offs.is_empty() and offs[0].size() >= 3:
		return offs[0]
	var cen := Vector2.ZERO
	for p: Vector2 in poli:
		cen += p
	cen /= float(poli.size())
	var out := PackedVector2Array()
	for p: Vector2 in poli:
		var dir := (p - cen).normalized()
		out.append(p + dir * margen)
	return out


static func distancia_a_poligono_con_signo(pt: Vector2, poli: PackedVector2Array) -> float:
	if poli.size() < 3:
		return INF
	var d_min := INF
	for i in poli.size():
		var a := poli[i]
		var b := poli[(i + 1) % poli.size()]
		var q := Geometry2D.get_closest_point_to_segment(pt, a, b)
		d_min = minf(d_min, pt.distance_to(q))
	if Geometry2D.is_point_in_polygon(pt, poli):
		return -d_min
	return d_min


static func area_poligono(poli: PackedVector2Array) -> float:
	if poli.size() < 3:
		return 0.0
	var s := 0.0
	for i in poli.size():
		var a := poli[i]
		var b := poli[(i + 1) % poli.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5


static func aabb_poligono(poli: PackedVector2Array) -> Rect2:
	if poli.is_empty():
		return Rect2()
	var lo := poli[0]
	var hi := poli[0]
	for p: Vector2 in poli:
		lo.x = minf(lo.x, p.x)
		lo.y = minf(lo.y, p.y)
		hi.x = maxf(hi.x, p.x)
		hi.y = maxf(hi.y, p.y)
	return Rect2(lo, hi - lo)


static func crear_poligono_rect(centro: Vector2, ancho: float, fondo: float, giro := 0.0) -> PackedVector2Array:
	var hw := maxf(0.5, ancho * 0.5)
	var hd := maxf(0.5, fondo * 0.5)
	var pts := PackedVector2Array()
	for c: Vector2 in [Vector2(-hw, hd), Vector2(hw, hd), Vector2(hw, -hd), Vector2(-hw, -hd)]:
		pts.append(centro + c.rotated(giro))
	return pts


static func crear_poligono_circulo(centro: Vector2, radio: float, lados := 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r := maxf(0.5, radio)
	for i in lados:
		var a := TAU * float(i) / float(lados)
		pts.append(centro + Vector2(cos(a), sin(a)) * r)
	return pts


## Analiza desnivel, cotas, conflictos y puntos de corte/relleno SIN modificar el terreno.
static func analizar_zona(mapa: Object, ciudad: RefCounted, poli_mundo: PackedVector2Array, cota_ref := INF, ignorar_doc_id := "", margen := 0.0) -> Dictionary:
	var poli := expandir_poligono(poli_mundo, margen) if margen > 0.01 else poli_mundo
	if poli.size() < 3:
		return {"ok": false, "error": "Área inválida (< 3 vértices).", "conflictos": []}

	var box := aabb_poligono(poli)
	var c_min := INF
	var c_max := -INF
	var suma := 0.0
	var cuenta := 0
	var puntos_corte := PackedVector3Array()
	var puntos_relleno := PackedVector3Array()

	var x0 := maxi(-RADIO, floori(box.position.x) - 1)
	var x1 := mini(RADIO, ceili(box.end.x) + 1)
	var z0 := maxi(-RADIO, floori(box.position.y) - 1)
	var z1 := mini(RADIO, ceili(box.end.y) + 1)

	var muestras: Array[Vector3] = []
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var p2 := Vector2(float(x), float(z))
			if Geometry2D.is_point_in_polygon(p2, poli) or distancia_a_poligono_con_signo(p2, poli) <= 0.55:
				var h := altura_mapa(mapa, float(x), float(z))
				c_min = minf(c_min, h)
				c_max = maxf(c_max, h)
				suma += h
				cuenta += 1
				muestras.append(Vector3(float(x), h, float(z)))

	if cuenta == 0:
		var cen := box.get_center()
		var hc := altura_mapa(mapa, cen.x, cen.y)
		c_min = hc
		c_max = hc
		suma = hc
		cuenta = 1
		muestras.append(Vector3(cen.x, hc, cen.y))

	var c_media := suma / float(cuenta)
	var c_obj := c_media if not is_finite(cota_ref) else cota_ref
	for m: Vector3 in muestras:
		if m.y > c_obj + 0.06:
			puntos_corte.append(m)
		elif m.y < c_obj - 0.06:
			puntos_relleno.append(m)

	var desnivel := c_max - c_min
	var diag := maxf(1.0, box.size.length())
	var pend_pct := (desnivel / maxf(1.0, minf(box.size.x, box.size.y))) * 100.0
	if diag > 1.0 and minf(box.size.x, box.size.y) < 1.0:
		pend_pct = (desnivel / diag) * 100.0

	var conflictos: Array[String] = []
	if ciudad != null:
		# Detectar invasión sobre vías existentes.
		if "vias" in ciudad:
			for v: Dictionary in ciudad.vias.values():
				var vcaja: Rect2 = v.get("caja", Rect2())
				if not vcaja.grow(6.0).intersects(box):
					continue
				var curva: Curve2D = v.get("curva", null)
				if curva == null:
					continue
				var margen_via := float(v.get("calzada", 6.0)) * 0.5 + float(v.get("vereda", 1.5)) + 0.65
				var toco := false
				for i in poli.size():
					var pa := poli[i]
					var pb := poli[(i + 1) % poli.size()]
					for t in [0.0, 0.25, 0.5, 0.75]:
						var pt := pa.lerp(pb, float(t))
						if pt.distance_to(curva.get_closest_point(pt)) < margen_via:
							conflictos.append("La zona roza la vía #%d." % int(v.get("id", -1)))
							toco = true
							break
					if toco:
						break
		# Detectar proximidad con edificios vecinos.
		if "objetos" in ciudad:
			for o: Dictionary in ciudad.objetos.values():
				if str(o.get("clase", "")) != "obra":
					continue
				var op: Vector2 = o.get("p", Vector2.ZERO)
				if box.grow(1.5).has_point(op):
					var pol_o: PackedVector2Array = o.get("pol", PackedVector2Array())
					if not pol_o.is_empty() and not Geometry2D.intersect_polygons(poli, pol_o).is_empty():
						conflictos.append("Se solapa con edificación existente (%s)." % str(o.get("tipo", "obra")))
		if "viviendas_personalizadas" in ciudad:
			for vid: String in ciudad.viviendas_personalizadas:
				if vid == ignorar_doc_id:
					continue
				var vp: Dictionary = ciudad.viviendas_personalizadas[vid]
				var hv: PackedVector2Array = vp.get("huella", PackedVector2Array())
				if hv.size() >= 3 and not Geometry2D.intersect_polygons(poli, hv).is_empty():
					conflictos.append("Se solapa con vivienda personalizada '%s'." % str(vp.get("nombre", vid)))

	return {
		"ok": true,
		"poligono": poli,
		"cota_min": c_min,
		"cota_max": c_max,
		"cota_media": c_media,
		"cota_objetivo": c_obj,
		"desnivel": desnivel,
		"pendiente_pct": pend_pct,
		"area_m2": area_poligono(poli),
		"puntos_corte": puntos_corte,
		"puntos_relleno": puntos_relleno,
		"conflictos": conflictos,
	}


static func crear_operacion(herramienta: String, modo_sel: String, poli: PackedVector2Array, cota_obj := 0.0, margen := 0.0, talud := 2.8, intensidad := 0.35, excluir_veg := true, doc_id := "") -> Dictionary:
	return {
		"id": "",
		"herramienta": herramienta if herramienta in HERRAMIENTAS else "aplanar",
		"modo_seleccion": modo_sel if modo_sel in MODOS_SELECCION else "poligono",
		"poligono": poli,
		"cota_objetivo": cota_obj,
		"margen": maxf(0.0, margen),
		"talud": maxf(0.4, talud),
		"intensidad": clampf(intensidad, 0.02, 2.5),
		"excluir_veg": excluir_veg,
		"doc_id": doc_id,
	}


func _guardar_snapshot_undo() -> void:
	_undo_pila.append(operaciones.duplicate(true))
	if _undo_pila.size() > 30:
		_undo_pila.pop_front()
	_redo_pila.clear()


func aplicar_operacion(op_in: Dictionary, mapa: Object, terreno: Node3D, bosque: Node3D, obras: RefCounted, ciudad: RefCounted, registrar_undo := true) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var poli_base: PackedVector2Array = op_in.get("poligono", PackedVector2Array())
	if poli_base.size() < 3 or mapa == null:
		return {"ok": false, "error": "Operación de terreno sin polígono válido o mapa."}
	if registrar_undo:
		_guardar_snapshot_undo()
	var op := op_in.duplicate(true)
	if str(op.get("id", "")).is_empty():
		op["id"] = _nuevo_id()
	operaciones.append(op)
	var vertices_tocados := _aplicar_op_a_capa(op, mapa, ciudad, obras)
	_volcar_cambios(vertices_tocados, mapa, terreno, bosque, obras)
	if ciudad != null and "terreno_mods" in ciudad:
		ciudad.terreno_mods = exportar()
	ultimo_tiempo_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return {"ok": true, "id": op["id"], "vertices": vertices_tocados.size(), "tiempo_ms": snappedf(ultimo_tiempo_ms, 0.01)}


func quitar_operaciones_de_doc(doc_id: String, mapa: Object, terreno: Node3D, bosque: Node3D, obras: RefCounted, ciudad: RefCounted, registrar_undo := true) -> int:
	if doc_id.is_empty():
		return 0
	var quitar_ids: Array[String] = []
	for op: Dictionary in operaciones:
		if str(op.get("doc_id", "")) == doc_id:
			quitar_ids.append(str(op["id"]))
	if quitar_ids.is_empty():
		return 0
	if registrar_undo:
		_guardar_snapshot_undo()
	var nuevas: Array[Dictionary] = []
	for op: Dictionary in operaciones:
		if str(op.get("doc_id", "")) != doc_id:
			nuevas.append(op)
	operaciones = nuevas
	reconstruir_todas(mapa, terreno, bosque, obras, ciudad)
	return quitar_ids.size()


func deshacer(mapa: Object, terreno: Node3D, bosque: Node3D, obras: RefCounted, ciudad: RefCounted) -> bool:
	if _undo_pila.is_empty():
		return false
	_redo_pila.append(operaciones.duplicate(true))
	var prev: Array = _undo_pila.pop_back()
	operaciones.clear()
	for o: Variant in prev:
		if o is Dictionary:
			operaciones.append(o)
	reconstruir_todas(mapa, terreno, bosque, obras, ciudad)
	return true


func rehacer(mapa: Object, terreno: Node3D, bosque: Node3D, obras: RefCounted, ciudad: RefCounted) -> bool:
	if _redo_pila.is_empty():
		return false
	_undo_pila.append(operaciones.duplicate(true))
	var sig: Array = _redo_pila.pop_back()
	operaciones.clear()
	for o: Variant in sig:
		if o is Dictionary:
			operaciones.append(o)
	reconstruir_todas(mapa, terreno, bosque, obras, ciudad)
	return true


func reconstruir_todas(mapa: Object, terreno: Node3D, bosque: Node3D, obras: RefCounted, ciudad: RefCounted) -> void:
	var t0 := Time.get_ticks_usec()
	# Restaurar vértices previamente modificados antes de recalcular toda la pila.
	var afectados := capa_vertices.duplicate()
	for k: int in capa_vertices:
		afectados[k] = Vector4(0.0, 0.0, 0.0, 0.0)
	if obras == null and mapa != null and "altitudes" in mapa:
		for k_alt: int in _alt_orig_local:
			mapa.altitudes[k_alt] = float(_alt_orig_local[k_alt])
	capa_vertices.clear()
	_alt_orig_local.clear()

	for op: Dictionary in operaciones:
		var v_op := _aplicar_op_a_capa(op, mapa, ciudad, obras)
		for k2: int in v_op:
			afectados[k2] = v_op[k2]

	_volcar_cambios(afectados, mapa, terreno, bosque, obras)
	if ciudad != null and "terreno_mods" in ciudad:
		ciudad.terreno_mods = exportar()
	ultimo_tiempo_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func _taper_vias(ciudad: RefCounted, mapa: Object, k: int, p2: Vector2) -> float:
	var taper := 1.0
	if mapa != null and "distancias" in mapa and mapa.distancias.size() > k:
		taper = minf(taper, smoothstep(3.6, 5.6, float(mapa.distancias[k])))
	if ciudad != null and "vias" in ciudad:
		for v: Dictionary in ciudad.vias.values():
			var vcaja: Rect2 = v.get("caja", Rect2())
			if not vcaja.grow(6.0).has_point(p2):
				continue
			var curva: Curve2D = v.get("curva", null)
			if curva == null:
				continue
			var d_via := p2.distance_to(curva.get_closest_point(p2))
			var r_prot := float(v.get("calzada", 6.0)) * 0.5 + float(v.get("vereda", 1.5)) + 0.35
			taper = minf(taper, smoothstep(r_prot, r_prot + 2.2, d_via))
	return taper


func _altura_base_vertice(k: int, x: int, z: int, mapa: Object, obras: RefCounted) -> float:
	if capa_vertices.has(k):
		var cv: Vector4 = capa_vertices[k]
		if obras != null and "original" in obras and obras.original.size() > k:
			return lerpf(float(obras.original[k]), cv.x, clampf(cv.y, 0.0, 1.0))
		return lerpf(float(_alt_orig_local.get(k, mapa.altitudes[k])), cv.x, clampf(cv.y, 0.0, 1.0))
	if obras != null and "original" in obras and obras.original.size() > k:
		return float(obras.original[k])
	if mapa != null and "altitudes" in mapa and mapa.altitudes.size() > k:
		return float(mapa.altitudes[k])
	return altura_mapa(mapa, float(x), float(z))


func _aplicar_op_a_capa(op: Dictionary, mapa: Object, ciudad: RefCounted, obras: RefCounted) -> Dictionary:
	var poli_base: PackedVector2Array = op["poligono"]
	var margen := float(op.get("margen", 0.0))
	var poli := expandir_poligono(poli_base, margen) if margen > 0.01 else poli_base
	var talud := maxf(0.4, float(op.get("talud", 2.8)))
	var herr := str(op.get("herramienta", "aplanar"))
	var cota_obj := float(op.get("cota_objetivo", 0.0))
	var inten := float(op.get("intensidad", 0.35))
	var excl_veg := bool(op.get("excluir_veg", true))

	var box := aabb_poligono(poli).grow(talud + 1.0)
	var x0 := maxi(-RADIO, floori(box.position.x))
	var x1 := mini(RADIO, ceili(box.end.x))
	var z0 := maxi(-RADIO, floori(box.position.y))
	var z1 := mini(RADIO, ceili(box.end.y))

	var tocados := {}
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var p2 := Vector2(float(x), float(z))
			var sd := distancia_a_poligono_con_signo(p2, poli)
			if sd > talud:
				continue
			var k := clave_vertice(x, z)
			var taper := _taper_vias(ciudad, mapa, k, p2)
			if taper <= 0.001:
				continue
			if not _alt_orig_local.has(k) and mapa != null and "altitudes" in mapa and mapa.altitudes.size() > k:
				_alt_orig_local[k] = float(mapa.altitudes[k])

			var h_actual := _altura_base_vertice(k, x, z, mapa, obras)
			var h_orig := float(obras.original[k]) if (obras != null and "original" in obras and obras.original.size() > k) else float(_alt_orig_local.get(k, h_actual))
			var peso_esp := 1.0 if sd <= 0.0 else (1.0 - smoothstep(0.0, talud, sd))
			var peso_eff := peso_esp * taper
			var h_new := h_actual
			var ex_flag := 1.0 if (excl_veg and sd <= 0.45) else 0.0
			var es_fijo := 0.0

			match herr:
				"aplanar", "radier", "igualar":
					h_new = lerpf(h_actual, cota_obj, peso_eff)
					if sd <= 0.0 and taper > 0.999:
						h_new = cota_obj
						es_fijo = 1.0
				"elevar":
					h_new = clampf(h_actual + inten * peso_eff, -12.0, 28.0)
				"rebajar":
					h_new = clampf(h_actual - inten * peso_eff, -12.0, 28.0)
				"suavizar":
					var avg := 0.0
					var cnt := 0
					for dz in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							var nx := clampi(x + dx, -RADIO, RADIO)
							var nz := clampi(z + dz, -RADIO, RADIO)
							avg += _altura_base_vertice(clave_vertice(nx, nz), nx, nz, mapa, obras)
							cnt += 1
					avg /= float(maxi(1, cnt))
					h_new = lerpf(h_actual, avg, clampf(inten, 0.05, 1.0) * peso_eff)

			# Codificar en capa_vertices como altura objetivo efectiva con peso 1.0 (para preservar suavizados y apilado exacto)
			var prev_ex := float((capa_vertices.get(k, Vector4.ZERO) as Vector4).z)
			var delta_final := absf(h_new - h_orig)
			var entry := Vector4(h_new, 1.0 if (delta_final > 0.0005 or es_fijo > 0.5) else 0.0, maxf(prev_ex, ex_flag), es_fijo)
			capa_vertices[k] = entry
			tocados[k] = entry
	return tocados


func _volcar_cambios(vertices: Dictionary, mapa: Object, terreno: Node3D, bosque: Node3D, obras: RefCounted) -> void:
	if vertices.is_empty():
		return
	if obras != null and obras.has_method("aplicar_terraformacion_vertices"):
		obras.call("aplicar_terraformacion_vertices", vertices)
		return
	# Ruta directa para laboratorio aislado (sin `obras.gd`).
	var regiones := {}
	for k: int in vertices:
		var z := floori(float(k) / float(N)) - RADIO
		var x := (k % N) - RADIO
		var v: Vector4 = vertices[k]
		if mapa != null and "altitudes" in mapa and mapa.altitudes.size() > k:
			if v.y > 0.001:
				mapa.altitudes[k] = v.x
			elif _alt_orig_local.has(k):
				mapa.altitudes[k] = float(_alt_orig_local[k])
		if terreno != null and terreno.has_method("marcar"):
			terreno.call("marcar", x, z)
		if bosque != null and "exclusion" in bosque:
			if v.z > 0.5:
				bosque.exclusion[k] = true
			for dz in [-1, 1]:
				for dx in [-1, 1]:
					var r := Vector2i(clampi(x + dx, -RADIO, RADIO - 1), clampi(z + dz, -RADIO, RADIO - 1))
					regiones[Vector2i(floori(float(r.x) / 32.0) * 32, floori(float(r.y) / 32.0) * 32)] = true
	if terreno != null and terreno.has_method("refrescar") and mapa != null:
		terreno.call("refrescar", mapa)
	if bosque != null and bosque.has_method("restaurar_region"):
		for pos: Vector2i in regiones:
			bosque.call("restaurar_region", pos)


## Genera malla de previsualización no destructiva (corte en rojo, relleno en ámbar, borde amarillo).
static func construir_preview_nivelacion(analisis: Dictionary, cota_obj: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not bool(analisis.get("ok", false)):
		return mesh
	var poli: PackedVector2Array = analisis.get("poligono", PackedVector2Array())
	if poli.size() < 3:
		return mesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(poli)
	var col_plano := Color(1.0, 0.78, 0.20, 0.34)
	var i := 0
	while i + 2 < tris.size():
		var a := poli[tris[i]]
		var b := poli[tris[i + 1]]
		var c := poli[tris[i + 2]]
		st.set_color(col_plano)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(a.x, cota_obj + 0.05, a.y))
		st.add_vertex(Vector3(b.x, cota_obj + 0.05, b.y))
		st.add_vertex(Vector3(c.x, cota_obj + 0.05, c.y))
		i += 3
	# Indicadores pequeños de excavación (rojo) y relleno (azul-ámbar claro).
	var col_corte := Color(0.95, 0.28, 0.24, 0.78)
	var col_rell := Color(0.28, 0.68, 0.98, 0.72)
	for p: Vector3 in analisis.get("puntos_corte", PackedVector3Array()):
		_agregar_pilar_preview(st, p.x, p.z, cota_obj, p.y, col_corte)
	for p: Vector3 in analisis.get("puntos_relleno", PackedVector3Array()):
		_agregar_pilar_preview(st, p.x, p.z, p.y, cota_obj, col_rell)
	mesh = st.commit()
	return mesh


static func _agregar_pilar_preview(st: SurfaceTool, x: float, z: float, y0: float, y1: float, col: Color) -> void:
	if y1 - y0 < 0.06:
		return
	var r := 0.12
	var a := Vector3(x - r, y0, z - r)
	var b := Vector3(x + r, y0, z - r)
	var c := Vector3(x + r, y1, z - r)
	var d := Vector3(x - r, y1, z - r)
	st.set_color(col)
	st.set_normal(Vector3.BACK)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)


func exportar() -> Array:
	var out: Array = []
	for op: Dictionary in operaciones:
		var poli_arr: Array = []
		for p: Vector2 in op.get("poligono", PackedVector2Array()):
			poli_arr.append([p.x, p.y])
		out.append({
			"id": str(op.get("id", "")),
			"herramienta": str(op.get("herramienta", "aplanar")),
			"modo_seleccion": str(op.get("modo_seleccion", "poligono")),
			"poligono": poli_arr,
			"cota_objetivo": float(op.get("cota_objetivo", 0.0)),
			"margen": float(op.get("margen", 0.0)),
			"talud": float(op.get("talud", 2.8)),
			"intensidad": float(op.get("intensidad", 0.35)),
			"excluir_veg": bool(op.get("excluir_veg", true)),
			"doc_id": str(op.get("doc_id", "")),
		})
	return out


func importar(arr: Array) -> void:
	limpiar()
	var max_n := 0
	for item: Variant in arr:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var poli := PackedVector2Array()
		for pv: Variant in d.get("poligono", []):
			if pv is Array and (pv as Array).size() == 2:
				poli.append(Vector2(float(pv[0]), float(pv[1])))
		if poli.size() < 3:
			continue
		var id_s := str(d.get("id", _nuevo_id()))
		if id_s.begins_with("tm_"):
			max_n = maxi(max_n, int(id_s.substr(3)))
		operaciones.append({
			"id": id_s,
			"herramienta": str(d.get("herramienta", "aplanar")),
			"modo_seleccion": str(d.get("modo_seleccion", "poligono")),
			"poligono": poli,
			"cota_objetivo": float(d.get("cota_objetivo", 0.0)),
			"margen": float(d.get("margen", 0.0)),
			"talud": float(d.get("talud", 2.8)),
			"intensidad": float(d.get("intensidad", 0.35)),
			"excluir_veg": bool(d.get("excluir_veg", true)),
			"doc_id": str(d.get("doc_id", "")),
		})
	_siguiente_id = maxi(_siguiente_id, max_n + 1)
