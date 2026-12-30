extends RefCounted
## Diferencia de superficies por celdas convexas. Los bordes del recorte
## conservan la posición, el relieve y las UV de los triángulos originales.
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
const Geo = preload("res://rendering/geometria.gd")
const CELDA := 8.0
const EPS := 0.00015
const BORDE := 0.08

var _celdas: Dictionary = {}
var _piezas: Array[Dictionary] = []


func calzadas(vias: Dictionary, limites: Array[Rect2] = []) -> void:
	for via: Dictionary in vias.values():
		if not toca_limites(via.caja, limites):
			continue
		var curva: Curve2D = via.curva
		var mitad := float(via.calzada) * 0.5 - BORDE
		var anterior := PackedVector2Array()
		var estaciones := Trazado.estaciones(curva)
		for estacion: float in estaciones:
			var marco := Trazado.marco(curva, estacion)
			var izquierda := marco[0] - marco[2] * mitad
			var derecha := marco[0] + marco[2] * mitad
			if anterior.size() == 2:
				var puntos := PackedVector2Array([anterior[0], anterior[1], izquierda, derecha])
				if toca_limites(_caja(puntos), limites):
					_agregar(Geometry2D.convex_hull(puntos), -3 - int(via.id))
			anterior = PackedVector2Array([izquierda, derecha])


static func toca_limites(caja: Rect2, limites: Array[Rect2]) -> bool:
	if limites.is_empty():
		return true
	for zona: Rect2 in limites:
		if caja.intersects(zona, true):
			return true
	return false


func recortar(origen: Geo, reservar: int = -2, via_propia := -1, limites: Array[Rect2] = []) -> Geo:
	var salida := Geo.new()
	for i in range(0, origen.indices.size(), 3):
		var ia := origen.indices[i]
		var ib := origen.indices[i + 1]
		var ic := origen.indices[i + 2]
		var a := origen.puntos[ia]
		var b := origen.puntos[ib]
		var c := origen.puntos[ic]
		var contorno := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
		var caja := _caja(contorno)
		if not toca_limites(caja, limites):
			continue
		var normal := (c - a).cross(b - a)
		if normal.length_squared() < 1e-11:
			continue
		var piezas: Array[PackedVector2Array] = [PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])]
		for vecino: int in _vecinos(caja):
			var entrada: Dictionary = _piezas[vecino]
			if via_propia >= 0 and (entrada.dueno == reservar or entrada.dueno == -3 - via_propia):
				continue
			if not caja.intersects(entrada.caja, true):
				continue
			var restantes: Array[PackedVector2Array] = []
			for pieza: PackedVector2Array in piezas:
				restantes.append_array(_diferencia(pieza, contorno, entrada.poligono, -EPS if int(entrada.dueno) <= -3 else EPS))
			piezas = restantes
			if piezas.is_empty():
				break
		for pieza: PackedVector2Array in piezas:
			for j in range(1, pieza.size() - 1):
				var pesos := [pieza[0], pieza[j], pieza[j + 1]]
				var va := _interpolar(a, b, c, pieza[0])
				var vb := _interpolar(a, b, c, pieza[j])
				var vc := _interpolar(a, b, c, pieza[j + 1])
				var n := (vc - va).cross(vb - va)
				if n.length_squared() < 1e-11:
					continue
				var indice := salida.puntos.size()
				salida.puntos.append_array(PackedVector3Array([va, vb, vc]))
				for w: Vector2 in pesos:
					salida.uv.append(origen.uv[ia] + (origen.uv[ib] - origen.uv[ia]) * w.x + (origen.uv[ic] - origen.uv[ia]) * w.y)
					salida.normales.append(origen.normales[ia])
					salida.tonos.append(origen.tonos[ia])
				salida.indices.append_array(PackedInt32Array([indice, indice + 1, indice + 2]))
		# La unión de lo ya ocupado y este triángulo es la misma que
		# la unión de lo ocupado y su diferencia recortada.
		if reservar >= -1 and normal.y > 0.00002 and not piezas.is_empty():
			_agregar(contorno, reservar)
	return salida


func _interpolar(a: Vector3, b: Vector3, c: Vector3, w: Vector2) -> Vector3:
	if w == Vector2.RIGHT:
		return b
	if w == Vector2.DOWN:
		return c
	return a + (b - a) * w.x + (c - a) * w.y


func _diferencia(poligono: PackedVector2Array, base: PackedVector2Array, corte: PackedVector2Array, margen: float) -> Array[PackedVector2Array]:
	# Trabajar en coordenadas baricéntricas permite recortar también caras verticales.
	var planos: Array[Vector3] = []
	for i in corte.size():
		var origen := corte[i]
		var eje := origen.direction_to(corte[(i + 1) % corte.size()])
		var distancia := Vector3(eje.cross(base[0] - origen), eje.cross(base[1] - origen), eje.cross(base[2] - origen)) - Vector3.ONE * margen
		if maxf(distancia.x, maxf(distancia.y, distancia.z)) < 0.0:
			return [poligono]
		if minf(distancia.x, minf(distancia.y, distancia.z)) < 0.0:
			planos.append(distancia)
	var interior := poligono
	var partes: Array[PackedVector2Array] = []
	for distancia: Vector3 in planos:
		var dentro := PackedVector2Array()
		var fuera := PackedVector2Array()
		var previo := interior[-1]
		var dp := _distancia(distancia, previo)
		for actual: Vector2 in interior:
			var da := _distancia(distancia, actual)
			if (dp >= 0.0) != (da >= 0.0):
				var cruce := previo.lerp(actual, dp / (dp - da))
				dentro.append(cruce)
				fuera.append(cruce)
			if da >= 0.0:
				dentro.append(actual)
			else:
				fuera.append(actual)
			previo = actual
			dp = da
		if dentro.size() < 3:
			# El resto está fuera. Evita partir triángulos que el corte no toca.
			return [poligono]
		if fuera.size() >= 3:
			partes.append(fuera)
		interior = dentro
	return partes


func _distancia(valores: Vector3, w: Vector2) -> float:
	return valores.x + (valores.y - valores.x) * w.x + (valores.z - valores.x) * w.y


func _agregar(poligono: PackedVector2Array, dueno: int) -> void:
	if poligono.size() > 2 and poligono[0].is_equal_approx(poligono[-1]):
		poligono.resize(poligono.size() - 1)
	if poligono.size() < 3:
		return
	if Geometry2D.is_polygon_clockwise(poligono):
		poligono.reverse()
	var caja := _caja(poligono)
	var id := _piezas.size()
	_piezas.append({poligono = poligono, caja = caja, dueno = dueno})
	var desde := Vector2i((caja.position / CELDA).floor())
	var hasta := Vector2i((caja.end / CELDA).floor())
	for z in range(desde.y, hasta.y + 1):
		for x in range(desde.x, hasta.x + 1):
			var k := Vector2i(x, z)
			if not _celdas.has(k):
				_celdas[k] = []
			_celdas[k].append(id)


func _vecinos(caja: Rect2) -> Dictionary:
	var vecinos := {}
	var desde := Vector2i((caja.position / CELDA).floor())
	var hasta := Vector2i((caja.end / CELDA).floor())
	for z in range(desde.y, hasta.y + 1):
		for x in range(desde.x, hasta.x + 1):
			for i: int in _celdas.get(Vector2i(x, z), []):
				vecinos[i] = true
	return vecinos


func _caja(poligono: PackedVector2Array) -> Rect2:
	var salida := Rect2(poligono[0], Vector2.ZERO)
	for p: Vector2 in poligono:
		salida = salida.expand(p)
	return salida
