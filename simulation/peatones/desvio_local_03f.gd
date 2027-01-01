extends RefCounted
## Búsqueda A* en una cuadrícula local orientada al objetivo. Cada arista
## pasa por las mismas comprobaciones de espacio, superficie y vehículos que
## la trayectoria final. Los puntos intermedios se ajustan a la cota real.

const CoordinadorCruces := preload("res://simulation/peatones/coordinador_cruces.gd")
const PASO_M := 0.75
const ALCANCE_M := 12.0
const MAX_LATERAL := 6
const MAX_ATRAS := 4
const MAX_DESPUES := 3
const MAX_EXPANSIONES := 120
const ALCANCE_CONEXION_FINAL_M := 2.25
const DIRECCIONES := [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1),
	Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(-1, 0),
]


## Devuelve origen y destino exactos, con los puntos de paso entre ambos.
## Un resultado vacío indica que el tramo no se resolvió dentro del presupuesto.
static func buscar(
	grafo: RefCounted,
	origen: Vector3,
	destino: Vector3,
	alto: float,
	radio: float,
	vehiculos: Array,
	preferencia_lateral: float = 1.0
) -> PackedVector3Array:
	if grafo == null or not origen.is_finite() or not destino.is_finite():
		return PackedVector3Array()

	var delta := Vector2(destino.x - origen.x, destino.z - origen.z)
	var distancia := delta.length()
	if distancia > ALCANCE_M or distancia <= 0.001:
		return PackedVector3Array()
	if _segmento_libre(grafo, origen, destino, alto, radio, vehiculos):
		return PackedVector3Array([origen, destino])

	var avance := delta / distancia
	var lateral := Vector2(-avance.y, avance.x)
	var preferencia := signf(preferencia_lateral)
	var limite_frente := ceili(distancia / PASO_M) + MAX_DESPUES
	var inicio := Vector2i.ZERO
	var frontera: Array[Vector2i] = [inicio]
	var origenes := {}
	var posiciones := {}
	var costos := {}
	var prioridades := {}
	var cerrados := {}
	posiciones[inicio] = origen
	costos[inicio] = 0.0
	prioridades[inicio] = distancia

	for _expansion in MAX_EXPANSIONES:
		if frontera.is_empty():
			break
		var indice := _indice_mejor(frontera, prioridades)
		var actual: Vector2i = frontera.pop_at(indice)
		var p_actual: Vector3 = posiciones[actual]
		cerrados[actual] = true

		if (
			_heuristica(actual, distancia) <= ALCANCE_CONEXION_FINAL_M
			and _segmento_libre(grafo, p_actual, destino, alto, radio, vehiculos)
		):
			var camino := _reconstruir(actual, destino, origenes, posiciones)
			return _simplificar(grafo, camino, alto, radio, vehiculos)

		for dir: Vector2i in DIRECCIONES:
			var siguiente := actual + dir
			if (
				siguiente.x < -MAX_ATRAS or siguiente.x > limite_frente
				or absi(siguiente.y) > MAX_LATERAL or cerrados.has(siguiente)
			):
				continue

			if not posiciones.has(siguiente):
				var offset := (avance * siguiente.x + lateral * siguiente.y) * PASO_M
				var x := origen.x + offset.x
				var z := origen.z + offset.y
				posiciones[siguiente] = Vector3(x, grafo._altura(x, z), z)
			var p_siguiente: Vector3 = posiciones[siguiente]
			var paso := p_actual.distance_to(p_siguiente)
			# La preferencia sólo desempata recorridos de coste parecido.
			var penalizacion := paso * 0.015 if siguiente.y * preferencia < 0.0 else 0.0
			var nuevo_costo := float(costos[actual]) + paso + penalizacion
			if nuevo_costo >= float(costos.get(siguiente, INF)):
				continue
			if not _segmento_libre(grafo, p_actual, p_siguiente, alto, radio, vehiculos):
				continue

			if not costos.has(siguiente):
				frontera.append(siguiente)
			costos[siguiente] = nuevo_costo
			prioridades[siguiente] = nuevo_costo + _heuristica(siguiente, distancia)
			origenes[siguiente] = actual

	return PackedVector3Array()


static func _indice_mejor(frontera: Array[Vector2i], prioridades: Dictionary) -> int:
	var mejor := 0
	var costo := float(prioridades[frontera[0]])
	for i in range(1, frontera.size()):
		var candidato := float(prioridades[frontera[i]])
		if candidato < costo:
			mejor = i
			costo = candidato
	return mejor


static func _heuristica(celda: Vector2i, distancia: float) -> float:
	return Vector2(float(celda.x) * PASO_M - distancia, float(celda.y) * PASO_M).length()


static func _reconstruir(
	celda: Vector2i,
	destino: Vector3,
	origenes: Dictionary,
	posiciones: Dictionary
) -> PackedVector3Array:
	var actual := celda
	var camino := PackedVector3Array([destino])
	while actual != Vector2i.ZERO:
		var p: Vector3 = posiciones[actual]
		if not p.is_equal_approx(camino[-1]):
			camino.append(p)
		actual = origenes[actual]
	camino.append(posiciones[Vector2i.ZERO])
	camino.reverse()
	return camino


static func _simplificar(
	grafo: RefCounted,
	camino: PackedVector3Array,
	alto: float,
	radio: float,
	vehiculos: Array
) -> PackedVector3Array:
	var resultado := PackedVector3Array([camino[0]])
	var desde := 0
	while desde < camino.size() - 1:
		var hasta := camino.size() - 1
		while hasta > desde + 1:
			if _segmento_libre(grafo, camino[desde], camino[hasta], alto, radio, vehiculos):
				break
			hasta -= 1
		resultado.append(camino[hasta])
		desde = hasta
	return resultado


static func _segmento_libre(
	grafo: RefCounted,
	a: Vector3,
	b: Vector3,
	alto: float,
	radio: float,
	vehiculos: Array
) -> bool:
	return grafo.transitable_desvio(a, b, alto, radio) and CoordinadorCruces.segmento_cruza_vehiculo(
		Vector2(a.x, a.z), Vector2(b.x, b.z), vehiculos, radio
	).is_empty()
