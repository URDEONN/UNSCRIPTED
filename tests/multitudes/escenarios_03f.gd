extends SceneTree
## Escenarios reproducibles 03F sobre grafo local y evitadores reales.
## Los casos geométricos son fixtures sintéticos; no se presentan como barrio integrado.

const Grafo := preload("res://simulation/peatones/grafo_peatonal.gd")
const Gestor := preload("res://simulation/peatones/gestor_multitudes.gd")
const Desvio := preload("res://simulation/peatones/desvio_local_03f.gd")
const Cruces := preload("res://simulation/peatones/coordinador_cruces.gd")

var casos := 0
var fallos := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	# Fixtures con geometría controlada, evaluados por el algoritmo de desvío de producción.
	var grafo := Grafo.new()
	grafo.construir({"obstaculos": []})
	var vehiculo := [{"id": 4, "posicion": Vector3(3, 0, 0), "direccion": Vector3.RIGHT,
		"velocidad": Vector3.ZERO, "largo": 4.5, "ancho": 2.0}]
	var rodeo_auto: PackedVector3Array = Desvio.buscar(grafo, Vector3.ZERO, Vector3(6, 0, 0), 1.74, 0.30, vehiculo)
	_comprobar("P04_fixture_auto_vereda", _ruta_desvio_valida(grafo, rodeo_auto, vehiculo))
	_comprobar("P05_fixture_trayectoria_vehiculo_en_conflicto",
		not Cruces.segmento_cruza_vehiculo(Vector2(0, 0), Vector2(6, 0), vehiculo, 0.30).is_empty())

	var pandereta := {"id": "pandereta_12", "tipo": "pandereta", "centro": Vector2(3, 0),
		"eje": Vector2.RIGHT, "mitad": Vector2(0.12, 20), "base": 0.0, "alto": 2.1}
	grafo.construir({"obstaculos": [pandereta]})
	var sin_paso: PackedVector3Array = Desvio.buscar(grafo, Vector3.ZERO, Vector3(6, 0, 0), 1.74, 0.30, [])
	_comprobar("P12_fixture_pandereta_sin_conexion", sin_paso.is_empty())

	var edificio := {"id": "casa_p07", "tipo": "vivienda", "centro": Vector2(3, 0),
		"eje": Vector2.RIGHT, "mitad": Vector2(0.8, 20), "base": 0.0, "alto": 4.0}
	grafo.construir({"obstaculos": [edificio]})
	_comprobar("P07_fixture_edificacion_interrumpe_ruta", Desvio.buscar(grafo, Vector3.ZERO, Vector3(6, 0, 0), 1.74, 0.30, []).is_empty())
	var destino_cerrado := {"id": "casa_p13", "tipo": "vivienda", "centro": Vector2(6, 0),
		"eje": Vector2.RIGHT, "mitad": Vector2(1.2, 1.2), "base": 0.0, "alto": 4.0}
	grafo.construir({"obstaculos": [destino_cerrado]})
	_comprobar("P13_fixture_destino_completamente_inaccesible",
		Desvio.buscar(grafo, Vector3.ZERO, Vector3(6, 0, 0), 1.74, 0.30, []).is_empty())

	# Acceso dinámico probado en el grafo de producción mediante el planificador local.
	# La fixture no inventa aristas de calle; este caso mide solo la geometría del portón.
	var grafo_porton := Grafo.new()
	var porton := {"id": &"p10_porton", "a": Vector3(3, 0, -20), "b": Vector3(3, 0, 20),
		"ancho": 40.0, "alto": 2.1, "abierta": false}
	grafo_porton.construir({"portones": [porton]})
	var cerrada: PackedVector3Array = Desvio.buscar(grafo_porton, Vector3.ZERO, Vector3(6, 0, 0), 1.74, 0.30, [])
	grafo_porton.establecer_estado_porton(&"p10_porton", true)
	var abierta: PackedVector3Array = Desvio.buscar(grafo_porton, Vector3.ZERO, Vector3(6, 0, 0), 1.74, 0.30, [])
	grafo_porton.establecer_estado_porton(&"p10_porton", false)
	var vuelta: PackedVector3Array = Desvio.buscar(grafo_porton, Vector3.ZERO, Vector3(6, 0, 0), 1.74, 0.30, [])
	_comprobar("P10_fixture_porton_bloquea_y_abre", cerrada.is_empty() and abierta.size() == 2)
	_comprobar("P14_fixture_paso_reaparece_y_se_cierra", vuelta.is_empty())

	# 50 agentes agrupados: GestorMultitudes real y su EvitacionLocal real. Las posiciones
	# son datos de fixture y no ciudadanos instanciados en un barrio del juego.
	var gestor := Gestor.new()
	gestor.usar_humanos_v1 = false
	root.add_child(gestor)
	var agentes: Array[Dictionary] = []
	for i in 50:
		var grupo := i / 25
		var fila := i % 25
		agentes.append({"id": i + 1, "posicion": Vector3(0.0 if grupo == 0 else 4.0, 0, float(fila) * 0.52),
			"velocidad": Vector3.RIGHT if grupo == 0 else Vector3.LEFT,
			"vel_deseada": Vector3.RIGHT if grupo == 0 else Vector3.LEFT,
			"estado": "CAMINANDO", "radio": 0.30, "dist_personal": 0.9})
	var salidas: Array[Vector3] = gestor.evitacion.resolver_paso(agentes, null, [], 0.0, 1.0 / 30.0)
	var finitas := salidas.size() == 50
	for v: Vector3 in salidas:
		finitas = finitas and is_finite(v.x) and is_finite(v.y) and is_finite(v.z)
	_comprobar("P16_fixture_50_agentes_salida_finita", finitas)
	_comprobar("P16_fixture_50_agentes_registra_metrica", gestor.evitacion.separacion_minima_m < INF)
	print("ESCENARIOS_03F_TIPO geometria_sintetica_y_lote_evitacion; sin_integracion_barrio")
	print("ESCENARIOS_03F_RESUMEN casos=%d fallos=%d" % [casos, fallos])
	gestor.queue_free()
	quit(1 if fallos else 0)


func _ruta_desvio_valida(grafo: GrafoPeatonal, ruta: PackedVector3Array, vehiculos: Array) -> bool:
	if ruta.size() < 3 or ruta[0] != Vector3.ZERO or ruta[-1] != Vector3(6, 0, 0):
		return false
	for i in range(1, ruta.size()):
		if not grafo.transitable_desvio(ruta[i - 1], ruta[i], 1.74, 0.30):
			return false
		if not Cruces.segmento_cruza_vehiculo(Vector2(ruta[i - 1].x, ruta[i - 1].z), Vector2(ruta[i].x, ruta[i].z), vehiculos, 0.30).is_empty():
			return false
	return true


func _comprobar(nombre: String, ok: bool) -> void:
	casos += 1
	if not ok:
		fallos += 1
	print("ESCENARIOS_03F %s %s" % ["PASS" if ok else "FAIL", nombre])
