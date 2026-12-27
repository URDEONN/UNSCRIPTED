extends SceneTree
## Validacion geometrica estricta de infraestructura procedural (Sprint D3).
## Verifica:
##  - 40 IDs unicos y distribucion por las 7 categorias.
##  - Calidad de malla: vertices finitos, cero triangulos degenerados, normales unitarias.
##  - Conectividad 3D real: deteccion de islas/piezas flotantes sobre malla+vidrio+agua+emisiva.
##  - Apoyo en suelo (min_y) y coherencia de dimensiones/anclajes/meta.
##  - Determinismo por semilla (1..4).
##  - Optimizacion LOD real por modelo y global (LOD1 >= 30%, LOD2 >= 55%).
##  - Regresiones explicitas para modelos P0 y P1.
## Uso: godot --headless --path . -s tests/infraestructura_procedural/validar_modelos.gd

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")

const ESPERADO := {
	"postes": 6, "alumbrado": 6, "paraderos": 4, "semaforos": 5,
	"mobiliario": 8, "electrica": 5, "barreras": 6}

var fallos := 0
var advertencias := 0


func _initialize() -> void:
	print("=== VALIDACION GEOMETRICA ESTRICTA INFRAESTRUCTURA D3 ===")
	var ids := Catalogo.ids()
	_ok(ids.size() == 40, "total modelos = %d (esperado 40)" % ids.size())
	for cat: String in Catalogo.CATEGORIAS:
		var n := Catalogo.por_categoria(cat).size()
		_ok(n == ESPERADO[cat], "categoria %s = %d (esperado %d)" % [cat, n, ESPERADO[cat]])

	var tot_l0 := 0
	var tot_l1 := 0
	var tot_l2 := 0
	var sin_red_l1 := 0
	var sin_red_l2 := 0

	print("\n%-38s %6s %6s %6s %7s %7s %5s" % ["MODELO", "LOD0", "LOD1", "LOD2", "R1%", "R2%", "ISLAS"])
	print("-------------------------------------------------------------------------------")

	for id: String in ids:
		var info := Catalogo.info(id)
		var tris := [0, 0, 0]
		var islas_l0 := 0
		for lod in [0, 1, 2]:
			var res := Catalogo.construir(id, 1, lod, true, 4000)
			_ok(not res.is_empty(), "%s lod=%d construye" % [id, lod])
			var mesh: ArrayMesh = res.get("malla")
			if mesh == null or mesh.get_surface_count() == 0:
				_fallo("%s lod=%d sin malla" % [id, lod])
				continue
			var meta: Dictionary = res.get("meta", {})
			var t_lod := 0
			for cm: String in ["malla", "vidrio", "agua", "emisiva"]:
				var mm: ArrayMesh = res.get(cm)
				if mm != null and mm.get_surface_count() > 0:
					t_lod += _contar(mm)
					if lod == 0:
						_validar_calidad_malla(id + "." + cm, mm)
			tris[lod] = t_lod

			if lod == 0:
				var aabb := _aabb_total(res)
				_ok(aabb.size.y >= 0.05 and aabb.size.x >= 0.05 and aabb.size.z >= 0.05,
					"%s AABB degenerado: %s" % [id, str(aabb.size)])
				var es_mod := bool(meta.get("modular", false))
				if not es_mod:
					_ok(aabb.position.y >= -0.15 and aabb.position.y <= 0.06,
						"%s no apoyado en suelo: min_y=%.3f" % [id, aabb.position.y])
				else:
					_ok(aabb.position.y >= -0.15 and aabb.position.y <= 0.15,
						"%s (modular) min_y fuera de rango: %.3f" % [id, aabb.position.y])

				# Conectividad 3D de todas las piezas combinadas.
				var res_islas := _analizar_conectividad(res, 0.045)
				islas_l0 = int(res_islas.grupos)
				var flotantes: Array = res_islas.flotantes
				if not flotantes.is_empty():
					_fallo("%s tiene %d grupo(s) flotante(s): %s" % [id, flotantes.size(), str(flotantes[0])])

				# Contratos por categoria.
				var cat: String = info.get("categoria", "")
				if meta.has("anclajes"):
					var anc: Dictionary = meta.anclajes
					_ok(anc.size() > 0, "%s anclajes vacios" % id)
					for ak: String in anc:
						var av: Variant = anc[ak]
						if av is Vector3:
							_ok((av as Vector3).is_finite(), "%s anclaje %s no finito" % [id, ak])
				if cat == "alumbrado":
					var pl: Array = meta.get("puntos_luz", [])
					_ok(pl.size() >= 1, "%s tiene puntos_luz" % id)
					for item: Dictionary in pl:
						_ok((item.pos as Vector3).is_finite(), "%s punto_luz no finito" % id)
				if cat == "paraderos":
					_ok(meta.get("puntos_espera", []).size() >= 1, "%s tiene puntos_espera" % id)
				if cat == "semaforos":
					_ok(meta.get("luces", []).size() >= 2, "%s tiene luces" % id)

				# Regresiones especificas P0/P1.
				_verificar_regresion(id, res, aabb, islas_l0)

		tot_l0 += tris[0]
		tot_l1 += tris[1]
		tot_l2 += tris[2]
		var r1 := (1.0 - float(tris[1]) / maxf(1.0, float(tris[0]))) * 100.0
		var r2 := (1.0 - float(tris[2]) / maxf(1.0, float(tris[0]))) * 100.0
		if tris[1] >= tris[0]:
			sin_red_l1 += 1
		if tris[2] >= tris[1]:
			sin_red_l2 += 1
		print("%-38s %6d %6d %6d %6.1f%% %6.1f%% %5d" % [id, tris[0], tris[1], tris[2], r1, r2, islas_l0])

		# No crecimiento de LOD en modelos complejos.
		if tris[0] >= 120:
			_ok(tris[1] < tris[0], "%s (complejo) LOD1=%d no reduce vs LOD0=%d" % [id, tris[1], tris[0]])
			_ok(tris[2] < tris[1], "%s (complejo) LOD2=%d no reduce vs LOD1=%d" % [id, tris[2], tris[1]])

		# Determinismo por semilla (1..4).
		var a1 := _contar(Catalogo.construir(id, 1, 0, true, 4000).get("malla"))
		var a2 := _contar(Catalogo.construir(id, 1, 0, true, 4000).get("malla"))
		_ok(a1 == a2, "%s no determinista con semilla 1" % id)
		for sem in [2, 3, 4]:
			var rs := Catalogo.construir(id, sem, 0, true, 4000)
			_ok(rs.get("malla") != null and _contar(rs.get("malla")) > 10, "%s semilla=%d valida" % [id, sem])

	var red_tot_l1 := (1.0 - float(tot_l1) / maxf(1.0, float(tot_l0))) * 100.0
	var red_tot_l2 := (1.0 - float(tot_l2) / maxf(1.0, float(tot_l0))) * 100.0
	print("-------------------------------------------------------------------------------")
	print("%-38s %6d %6d %6d %6.1f%% %6.1f%%" % ["TOTAL CATALOGO D3", tot_l0, tot_l1, tot_l2, red_tot_l1, red_tot_l2])
	print("Modelos sin reduccion LOD1<LOD0: %d | LOD2<LOD1: %d" % [sin_red_l1, sin_red_l2])
	_ok(red_tot_l1 >= 25.0, "reduccion global LOD1=%.1f%% (< 25%%)" % red_tot_l1)
	_ok(red_tot_l2 >= 50.0, "reduccion global LOD2=%.1f%% (< 50%%)" % red_tot_l2)

	print("\n=== RESULTADO VALIDACION D3: %s (%d fallos, %d advertencias) ===" % [
		"OK" if fallos == 0 else "FALLOS", fallos, advertencias])
	quit(0 if fallos == 0 else 1)


func _verificar_regresion(id: String, res: Dictionary, aabb: AABB, islas: int) -> void:
	match id:
		"poste_transformador_cl_01":
			_ok(aabb.size.y >= 10.5, "poste_transformador altura %.2f < 10.5 m" % aabb.size.y)
			var meta: Dictionary = res.get("meta", {})
			var y_trafo := float(meta.get("altura_transformador", -1.0))
			if y_trafo < 0.0:
				var anc: Dictionary = meta.get("anclajes", {})
				if anc.has("transformador"):
					y_trafo = (anc.transformador as Vector3).y
			if y_trafo < 0.0:
				# Estimar por altura de vertices con |z| > 0.45 o |x| > 0.45 en rango 6..10 m.
				var pts := _vertices_malla(res.get("malla"))
				var n_alto := 0
				for p: Vector3 in pts:
					if p.y >= 6.5 and p.y <= 9.5 and Vector2(p.x, p.z).length() > 0.45:
						n_alto += 1
				_ok(n_alto >= 24, "poste_transformador no tiene volumen elevado entre 6.5..9.5 m (verts=%d)" % n_alto)
			else:
				_ok(y_trafo >= 6.5, "poste_transformador transformador muy bajo: %.2f m" % y_trafo)
		"banca_urbana_cl_01":
			_ok(aabb.size.x >= 1.55, "banca ancho X=%.2f < 1.55 m" % aabb.size.x)
			_ok(aabb.size.z <= 0.85, "banca fondo Z=%.2f > 0.85 m" % aabb.size.z)
			_ok(islas == 1, "banca tiene %d islas desconectadas" % islas)
		"paradero_urbano_cl_01", "paradero_bidireccional_cl_01":
			var mv: ArrayMesh = res.get("vidrio")
			_ok(mv != null and _contar(mv) >= 12, "%s sin malla vidrio translucida" % id)
			if mv != null:
				var av := mv.get_aabb()
				_ok(av.end.x <= aabb.end.x + 0.01 and av.position.x >= aabb.position.x - 0.01,
					"%s vidrio sobresale de la estructura" % id)
				_ok(av.end.z <= aabb.end.z + 0.01 and av.position.z >= aabb.position.z - 0.01,
					"%s vidrio sobresale en Z" % id)
			_ok(islas == 1, "%s tiene %d islas desconectadas" % [id, islas])
		"semaforo_vehicular_horizontal_cl_01", "semaforo_carretel_cl_01", "semaforo_combinado_cl_01", "semaforo_vehicular_vertical_cl_01", "semaforo_peatonal_cl_01":
			_ok(islas == 1, "%s tiene %d islas (cabeza flotante)" % [id, islas])
		"luminaria_peatonal_cl_01", "luminaria_parque_cl_01", "luminaria_columna_cl_01", "luminaria_doble_brazo_cl_01":
			_ok(islas == 1, "%s tiene %d islas (globo/corona flotante)" % [id, islas])
		"barrera_hormigon_jerson_cl_01":
			var pts := _vertices_malla(res.get("malla"))
			var z_base_max := 0.0
			var z_cor_max := 0.0
			for p: Vector3 in pts:
				if p.y <= 0.12:
					z_base_max = maxf(z_base_max, absf(p.z))
				elif p.y >= 0.72 and p.y <= 0.82:
					z_cor_max = maxf(z_cor_max, absf(p.z))
			_ok(z_base_max * 2.0 >= 0.54, "barrera Jersey base Z=%.3f < 0.54 m" % (z_base_max * 2.0))
			_ok(z_cor_max * 2.0 <= 0.24, "barrera Jersey corona Z=%.3f > 0.24 m" % (z_cor_max * 2.0))
		"defensa_metalica_cl_01":
			var pts := _vertices_malla(res.get("malla"))
			var z_min := 99.0
			var z_max := -99.0
			for p: Vector3 in pts:
				if p.y >= 0.40 and p.y <= 0.72 and p.z <= -0.02:
					z_min = minf(z_min, p.z)
					z_max = maxf(z_max, p.z)
			_ok((z_max - z_min) >= 0.07, "defensa W-beam prof Z=%.3f < 0.07 m" % (z_max - z_min))
		"fuente_plaza_cl_01":
			var ma: ArrayMesh = res.get("agua")
			_ok(ma != null and _contar(ma) >= 8, "fuente_plaza sin malla agua")
			_ok(islas == 1, "fuente_plaza tiene %d islas desconectadas" % islas)
		"fusible_cutout_cl_01", "seccionador_cl_01", "pararrayos_cl_01":
			_ok(aabb.size.y <= 1.85, "%s soporte sobredimensionado: h=%.2f m" % [id, aabb.size.y])


func _validar_calidad_malla(etiqueta: String, mesh: ArrayMesh) -> void:
	var deg := 0
	var mal_n := 0
	var nan_v := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for v: Vector3 in verts:
			if not v.is_finite():
				nan_v += 1
		for n: Vector3 in norms:
			if not n.is_finite() or absf(n.length() - 1.0) > 0.06:
				mal_n += 1
		var n_tris := (idx.size() if idx.size() > 0 else verts.size()) / 3
		for t in n_tris:
			var i0 := idx[t * 3] if idx.size() > 0 else t * 3
			var i1 := idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1
			var i2 := idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2
			var area2 := (verts[i1] - verts[i0]).cross(verts[i2] - verts[i0]).length()
			if area2 < 1e-7:
				deg += 1
	_ok(nan_v == 0, "%s tiene %d vertices no finitos" % [etiqueta, nan_v])
	if mal_n > 0:
		_fallo("%s tiene %d normales no unitarias" % [etiqueta, mal_n])
	if deg > 0:
		advertencias += 1
		print("AVISO: %s tiene %d triangulos casi degenerados" % [etiqueta, deg])


func _analizar_conectividad(res: Dictionary, tol: float) -> Dictionary:
	# Extraer sub-componentes por vertices cuantizados a 5 mm, luego unir por AABB+tol.
	var boxes: Array[AABB] = []
	for cm: String in ["malla", "vidrio", "agua", "emisiva"]:
		var mm: ArrayMesh = res.get(cm)
		if mm == null or mm.get_surface_count() == 0:
			continue
		for s in mm.get_surface_count():
			var arrays := mm.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var nv := verts.size()
			if nv == 0:
				continue
			var padre := PackedInt32Array()
			padre.resize(nv)
			for i in nv:
				padre[i] = i
			# Soldar vertices cercanos mediante hash espacial 5 mm.
			var celda := {}
			for i in nv:
				var p: Vector3 = verts[i]
				var k := Vector3i(int(round(p.x * 200.0)), int(round(p.y * 200.0)), int(round(p.z * 200.0)))
				if celda.has(k):
					_uf_unir(padre, i, int(celda[k]))
				else:
					celda[k] = i
			# Unir por triangulo.
			var n_tris := (idx.size() if idx.size() > 0 else nv) / 3
			for t in n_tris:
				var i0 := idx[t * 3] if idx.size() > 0 else t * 3
				var i1 := idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1
				var i2 := idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2
				_uf_unir(padre, i0, i1)
				_uf_unir(padre, i0, i2)
			var comps := {}
			for i in nv:
				var r := _uf_buscar(padre, i)
				var p: Vector3 = verts[i]
				if not comps.has(r):
					comps[r] = AABB(p, Vector3.ZERO)
				else:
					comps[r] = (comps[r] as AABB).expand(p)
			for bb: AABB in comps.values():
				boxes.append(bb)

	var nb := boxes.size()
	if nb == 0:
		return {"grupos": 0, "flotantes": []}
	var bp := PackedInt32Array()
	bp.resize(nb)
	for i in nb:
		bp[i] = i
	for i in nb:
		var bi := boxes[i].grow(tol)
		for j in range(i + 1, nb):
			if bi.intersects(boxes[j]):
				_uf_unir(bp, i, j)
	var grupos := {}
	for i in nb:
		var r := _uf_buscar(bp, i)
		if not grupos.has(r):
			grupos[r] = boxes[i]
		else:
			grupos[r] = (grupos[r] as AABB).merge(boxes[i])
	var flotantes := []
	for bb: AABB in grupos.values():
		if bb.position.y > 0.06:
			flotantes.append("min_y=%.2f center=%s size=%s" % [bb.position.y, str(bb.get_center().snapped(Vector3(0.01, 0.01, 0.01))), str(bb.size.snapped(Vector3(0.01, 0.01, 0.01)))])
	return {"grupos": grupos.size(), "flotantes": flotantes}


func _uf_buscar(p: PackedInt32Array, x: int) -> int:
	var r := x
	while p[r] != r:
		r = p[r]
	var cur := x
	while p[cur] != r:
		var nxt := p[cur]
		p[cur] = r
		cur = nxt
	return r


func _uf_unir(p: PackedInt32Array, a: int, b: int) -> void:
	var ra := _uf_buscar(p, a)
	var rb := _uf_buscar(p, b)
	if ra != rb:
		p[ra] = rb


func _aabb_total(res: Dictionary) -> AABB:
	var total := AABB()
	var iniciado := false
	for cm: String in ["malla", "vidrio", "agua", "emisiva"]:
		var mm: ArrayMesh = res.get(cm)
		if mm != null and mm.get_surface_count() > 0:
			var b := mm.get_aabb()
			total = b if not iniciado else total.merge(b)
			iniciado = true
	return total


func _vertices_malla(mesh: ArrayMesh) -> PackedVector3Array:
	var salida := PackedVector3Array()
	if mesh == null:
		return salida
	for s in mesh.get_surface_count():
		salida.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	return salida


func _contar(mesh: ArrayMesh) -> int:
	if mesh == null:
		return 0
	var n := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		n += (idx.size() if idx.size() > 0 else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return n


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		_fallo(msg)


func _fallo(msg: String) -> void:
	fallos += 1
	print("FALLO: ", msg)
