extends RefCounted
## Parejas de bordes contiguos en el orden angular alrededor de un cruce.
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")


static func planificar(brazos: Array[Dictionary]) -> Array[Dictionary]:
	var orden: Array[Dictionary] = []
	for brazo: Dictionary in brazos:
		var b := brazo.duplicate()
		b.saliente = -(b.dir_hacia as Vector2)
		b.angulo = (b.saliente as Vector2).angle()
		orden.append(b)
	orden.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.angulo) < float(b.angulo))
	var resultado: Array[Dictionary] = []
	if orden.size() < 2:
		return resultado
	for i in orden.size():
		var a := orden[i]
		var b := orden[(i + 1) % orden.size()]
		var angulo := fposmod(float(b.angulo) - float(a.angulo), TAU)
		if a.via_id == b.via_id and absf(angulo - PI) < 0.17:
			continue
		var lado_a := -float(a.signo_hacia)
		var lado_b := float(b.signo_hacia)
		var ancho_a := Trazado.ancho_efectivo(a.via, Trazado.acera(a.via), lado_a)
		var ancho_b := Trazado.ancho_efectivo(b.via, Trazado.acera(b.via), lado_b)
		if ancho_a + ancho_b <= 0.0:
			continue
		var da: Vector2 = a.saliente
		var db: Vector2 = b.saliente
		var pa := Trazado.marco(a.via.curva, float(a.s_corte))[0]
		var pb := Trazado.marco(b.via.curva, float(b.s_corte))[0]
		var na := Vector2(-da.y, da.x)
		var nb := Vector2(db.y, -db.x)
		var ea := pa + na * (float(a.via.calzada) * 0.5 - 0.08)
		var eb := pb + nb * (float(b.via.calzada) * 0.5 - 0.08)
		var corte_a := 0.3
		var corte_b := 0.3
		if angulo < PI - 0.14:
			var inter: Variant = Geometry2D.line_intersects_line(ea, da, eb, db)
			# El ancho interior y exterior usan la misma boca. Limitar el inglete
			# deja un tramo positivo incluso entre cruces cercanos.
			var margen := clampf((maxf(ancho_a, ancho_b) + 0.45) / maxf(0.35, tan(angulo * 0.5)), 0.55, 5.0)
			if inter != null:
				corte_a = maxf(0.3, (inter - ea).dot(da) + margen)
				corte_b = maxf(0.3, (inter - eb).dot(db) + margen)
		var extremo_a := _corte(a, lado_a, ancho_a, corte_a)
		var extremo_b := _corte(b, lado_b, ancho_b, corte_b)
		resultado.append({a = extremo_a, b = extremo_b, angulo = angulo})
	return resultado


static func _corte(brazo: Dictionary, lado: float, ancho: float, distancia: float) -> Dictionary:
	var s := float(brazo.s_corte)
	var boca := clampf(s - float(brazo.signo_hacia) * minf(distancia, float(brazo.largo_brazo) * 0.48),
		0.0, float(brazo.via.largo))
	return {
		id = int(brazo.via_id), s = boca, lado = lado, ancho = ancho, hacia = float(brazo.signo_hacia),
		desde = minf(s, boca), hasta = maxf(s, boca),
	}


# Los recintos pequeños se cierran si el espacio entre calzadas no admite una isla útil.
static func recintos_residuales(vias: Dictionary, nodos: Dictionary) -> Array[Dictionary]:
	var grafo := {}
	var resultado: Array[Dictionary] = []
	for v: Dictionary in vias.values():
		if int(v.id) <= 0 or v.tipo != "Calle":
			continue
		var cortes: Array = v.cortes.keys()
		cortes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return float(v.cortes[a]) < float(v.cortes[b]))
		for i in cortes.size() - 1:
			var a: Vector2i = cortes[i]
			var b: Vector2i = cortes[i + 1]
			if not nodos.has(a) or not nodos.has(b) or float(v.cortes[b]) - float(v.cortes[a]) > 32.0:
				continue
			if not grafo.has(a):
				grafo[a] = {}
			if not grafo.has(b):
				grafo[b] = {}
			if grafo[a].has(b):
				var recinto := _recinto([a, b], [grafo[a][b], v])
				if not recinto.is_empty():
					resultado.append(recinto)
			else:
				grafo[a][b] = v
				grafo[b][a] = v
	var claves: Array = grafo.keys()
	claves.sort()
	var orden := {}
	for i in claves.size():
		orden[claves[i]] = i
	for a: Vector2i in claves:
		var vecinos: Array = grafo[a].keys()
		vecinos.sort()
		for i in vecinos.size():
			var b: Vector2i = vecinos[i]
			if int(orden[b]) <= int(orden[a]):
				continue
			for j in range(i + 1, vecinos.size()):
				var c: Vector2i = vecinos[j]
				if int(orden[c]) <= int(orden[a]) or not grafo[b].has(c):
					continue
				var ab: Dictionary = grafo[a][b]
				var bc: Dictionary = grafo[b][c]
				var ca: Dictionary = grafo[c][a]
				if ab.id == bc.id or bc.id == ca.id or ca.id == ab.id:
					continue
				var recinto := _recinto([a, b, c], [ab, bc, ca])
				if not recinto.is_empty():
					resultado.append(recinto)
	return resultado


static func _recinto(nodos: Array[Vector2i], vias: Array[Dictionary]) -> Dictionary:
	var contorno := PackedVector2Array()
	var tramos := {}
	var metros := 0.0
	var pavimentado := 0.0
	for i in nodos.size():
		var a := nodos[i]
		var b := nodos[(i + 1) % nodos.size()]
		var via := vias[i]
		var desde := float(via.cortes[a])
		var hasta := float(via.cortes[b])
		tramos[via.id] = Vector2(minf(desde, hasta), maxf(desde, hasta))
		var distancia := absf(hasta - desde)
		metros += distancia
		pavimentado += distancia * float(via.calzada) * 0.5
		_borde_recinto(contorno, via, a, b)
	var doble_area := 0.0
	for i in contorno.size():
		doble_area += (contorno[i] - contorno[0]).cross(contorno[(i + 1) % contorno.size()] - contorno[0])
	doble_area = absf(doble_area)
	if doble_area <= 2.0 or doble_area - pavimentado > metros * 1.6:
		return {}
	if Geometry2D.triangulate_polygon(contorno).is_empty():
		return {}
	return {nodo = nodos[0], vias = tramos.keys(), tramos = tramos, contorno = contorno}


static func _borde_recinto(contorno: PackedVector2Array, via: Dictionary, a: Vector2i, b: Vector2i) -> void:
	var desde := float(via.cortes[a])
	var hasta := float(via.cortes[b])
	var tramos := maxi(1, ceili(absf(hasta - desde) / 2.0))
	for i in tramos:
		var punto := Vector2(a) if i == 0 else Trazado.marco(via.curva, lerpf(desde, hasta, float(i) / tramos))[0]
		if contorno.is_empty() or not punto.is_equal_approx(contorno[-1]):
			contorno.append(punto)
