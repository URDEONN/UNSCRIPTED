extends SceneTree
## Escenarios sintéticos con el grafo y los barridos reales. Se valida la
## geometría de las rutas propuestas, independientemente de la locomoción.

const Grafo := preload("res://simulation/peatones/grafo_peatonal.gd")
const Desvio := preload("res://simulation/peatones/desvio_local_03f.gd")
const Cruces := preload("res://simulation/peatones/coordinador_cruces.gd")
const ALTURA := 1.74
const RADIO := 0.30
const ORIGEN := Vector3.ZERO
const META := Vector3(6.0, 0.0, 0.0)

var _fallos := 0
var _casos := 0


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var grafo := Grafo.new()
	var muro_bajo := _muro(Vector2(3.0, 0.0), Vector2(0.65, 0.9))
	grafo.construir({"obstaculos": [muro_bajo]})

	for lado: float in [-1.0, 1.0]:
		var rodeo := _buscar(grafo, ORIGEN, META, [], lado)
		var correcto := _ruta_valida(grafo, rodeo, ORIGEN, META) and _usa_lado(rodeo, lado)
		_comprobar("terreno abierto, lado %s" % lado, correcto)

	grafo.construir({"obstaculos": [muro_bajo, _muro(Vector2(3.0, 9.0), Vector2(0.65, 8.5))]})
	var alternativo := _buscar(grafo, ORIGEN, META)
	_comprobar(
		"lado preferido bloqueado",
		_ruta_valida(grafo, alternativo, ORIGEN, META) and _usa_lado(alternativo, -1.0)
	)

	grafo.construir({"obstaculos": [_muro(Vector2(3.0, 0.0), Vector2(0.07, 20.0))]})
	_comprobar("pandereta sin salida local", _buscar(grafo, ORIGEN, META).is_empty())

	grafo.construir({"obstaculos": [
		_muro(Vector2(2.5, 0.0), Vector2(0.10, 1.6)),
		_muro(Vector2(1.25, 1.5), Vector2(1.35, 0.1)),
		_muro(Vector2(1.25, -1.5), Vector2(1.35, 0.1)),
	]})
	var retroceso := _buscar(grafo, ORIGEN, META)
	var retrocedio := false
	for p: Vector3 in retroceso:
		retrocedio = retrocedio or p.x < -0.2
	_comprobar("salida trasera de callejón", _ruta_valida(grafo, retroceso, ORIGEN, META) and retrocedio)

	grafo.construir({"obstaculos": [_muro(Vector2(6.0, 0.0), Vector2(0.8, 0.8))]})
	_comprobar("destino cerrado", _buscar(grafo, ORIGEN, META).is_empty())

	var pendiente := func(x: float, _z: float) -> float: return clampf((x - 2.0) * 1.4, 0.0, 2.8)
	grafo.construir({"altura_fn": pendiente})
	_comprobar("pendiente intransitable", _buscar(grafo, ORIGEN, Vector3(6.0, 2.8, 0.0)).is_empty())

	var porton := {
		"id": &"porton_prueba",
		"a": Vector3(3.0, 0.0, -20.0),
		"b": Vector3(3.0, 0.0, 20.0),
		"ancho": 40.0,
		"alto": 2.1,
		"abierta": false,
	}
	grafo.construir({"portones": [porton]})
	_comprobar("porton cerrado bloquea el tramo", _buscar(grafo, ORIGEN, META).is_empty())
	grafo.establecer_estado_porton(&"porton_prueba", true)
	var abierto := _buscar(grafo, ORIGEN, META)
	_comprobar("porton abierto restablece el paso", abierto.size() == 2 and _ruta_valida(grafo, abierto, ORIGEN, META))
	grafo.establecer_estado_porton(&"porton_prueba", false)
	_comprobar("nuevo cierre invalida el paso", _buscar(grafo, ORIGEN, META).is_empty())

	var travesano := _muro(Vector2(3.0, 0.0), Vector2(0.12, 20.0))
	travesano.base = 1.55
	travesano.alto = 0.2
	grafo.construir({"obstaculos": [travesano]})
	var paso_bajo := Desvio.buscar(grafo, ORIGEN, META, 1.44, RADIO, [])
	_comprobar("altura de paso segun el cuerpo", _buscar(grafo, ORIGEN, META).is_empty() and paso_bajo.size() == 2)

	var parcela := {
		"id": 12,
		"posicion": Vector3(3.0, 0.0, 0.0),
		"giro": 0.0,
		"tam": Vector2(1.5, 20.0),
		"edificio_id": 8,
	}
	grafo.construir({"parcelas": [parcela]})
	_comprobar("parcela privada sin acceso", _buscar(grafo, ORIGEN, META).is_empty())

	var curva := Curve2D.new()
	curva.add_point(Vector2(3.0, -20.0))
	curva.add_point(Vector2(3.0, 20.0))
	grafo.construir({"vias": [{
		"id": 1,
		"curva": curva,
		"calzada": 1.8,
		"caja": Rect2(2.0, -20.0, 2.0, 40.0),
	}]})
	_comprobar("calzada sin paso habilitado", _buscar(grafo, ORIGEN, META).is_empty())

	grafo.construir({"obstaculos": []})
	var vehiculos := [{
		"id": 24,
		"posicion": Vector3(3.0, 0.0, 0.0),
		"direccion": Vector3.RIGHT,
		"velocidad": Vector3.ZERO,
		"largo": 3.5,
		"ancho": 1.7,
	}]
	var auto := _buscar(grafo, ORIGEN, META, vehiculos)
	_comprobar("vehículo detenido rodeado", auto.size() >= 3 and _ruta_valida(grafo, auto, ORIGEN, META, vehiculos))

	var abierta := _buscar(grafo, ORIGEN, META)
	_comprobar("tramo vuelve a quedar libre", abierta.size() == 2 and _ruta_valida(grafo, abierta, ORIGEN, META))
	_comprobar("presupuesto espacial", _buscar(grafo, ORIGEN, Vector3(13.0, 0.0, 0.0)).is_empty())

	print("DESVIO_03F_RESUMEN casos=%d fallos=%d" % [_casos, _fallos])
	quit(0 if _fallos == 0 else 1)


func _buscar(
	grafo: GrafoPeatonal,
	origen: Vector3,
	destino: Vector3,
	vehiculos: Array = [],
	lado: float = 1.0
) -> PackedVector3Array:
	return Desvio.buscar(grafo, origen, destino, ALTURA, RADIO, vehiculos, lado)


func _ruta_valida(
	grafo: GrafoPeatonal,
	ruta: PackedVector3Array,
	origen: Vector3,
	destino: Vector3,
	vehiculos: Array = []
) -> bool:
	if ruta.size() < 2 or ruta[0] != origen or ruta[-1] != destino:
		return false
	for i in range(1, ruta.size()):
		var a := ruta[i - 1]
		var b := ruta[i]
		if not grafo.transitable_desvio(a, b, ALTURA, RADIO):
			return false
		if not Cruces.segmento_cruza_vehiculo(Vector2(a.x, a.z), Vector2(b.x, b.z), vehiculos, RADIO).is_empty():
			return false
	return true


func _usa_lado(ruta: PackedVector3Array, lado: float) -> bool:
	for p: Vector3 in ruta:
		if p.z * lado > 1.0:
			return true
	return false


func _muro(centro: Vector2, mitad: Vector2) -> Dictionary:
	return {
		"id": "muro_%s" % centro,
		"tipo": "pandereta",
		"centro": centro,
		"eje": Vector2.RIGHT,
		"mitad": mitad,
		"base": 0.0,
		"alto": 2.1,
	}


func _comprobar(caso: String, resultado: bool) -> void:
	_casos += 1
	if not resultado:
		_fallos += 1
	print("DESVIO_03F %s %s" % ["OK" if resultado else "FALLO", caso])
