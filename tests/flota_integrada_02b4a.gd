extends SceneTree
## Pruebas completas de Sprint 02B.4A — Fase 4C:
## 59 vehículos, distribución estadística en 12 categorías, determinismo por semilla,
## compatibilidad dimensional, restauración en mundo.gd::preparar y formatos antiguos 1–3.

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Mundo = preload("res://core/persistence/mundo.gd")
const Mapa = preload("res://world/generation/comarca.gd")

var fallos: int = 0

func _exigir(ok: bool, msg: String) -> void:
	if not ok:
		fallos += 1
		push_error(msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	# 1. Cobertura de 59 modelos y nombres reales de Devin
	_exigir(Cat.todos().size() == 59, "Catálogo debe tener 59 modelos")
	_exigir(Cat.REALES.has(14) and Cat.REALES[14] == "Nissan Skyline GT-R R34", "Referencia real ID 14 intacta")
	_exigir(Cat.REALES.has(58) and Cat.REALES[58] == "BMW M3 E46", "Referencia real ID 58 intacta")

	# 2. Distribución estadística por categoría (12 categorías activas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 987654
	var conteo: Dictionary = {}
	var muestras: int = 6000
	for _i in muestras:
		var id: int = Dist.elegir_modelo(rng)
		var cat: String = Dist.categoria_de(id)
		conteo[cat] = int(conteo.get(cat, 0)) + 1
	for cat: String in Dist.CATEGORIAS:
		_exigir(int(conteo.get(cat, 0)) > 0, "Categoría sin apariciones en 6000 muestras: " + cat)

	# 3. Compatibilidad dimensional y filtrado de vías
	var res_ids: Array[int] = Perfiles.ids_compatibles_con_via("residencial", 3.2, 8.0, 3.5)
	_exigir(not res_ids.has(43), "Bus articulado no debe entrar en residencial")
	_exigir(not res_ids.has(44), "Bus dos pisos no debe entrar en residencial/altura 3.5m")
	_exigir(not res_ids.has(40), "Portavehículos no debe entrar en residencial")
	_exigir(res_ids.has(11) and res_ids.has(47), "Taxi y patrulla deben entrar en residencial")
	_exigir(Perfiles.es_extralargo(43) and Perfiles.requiere_ruta_bus(42) and Perfiles.es_emergencia(48), "Helpers de perfil correctos")

	# 4. Continuidad determinista por semilla en Transito
	var m1 := Mapa.new(37127, Mapa.HISTORICO)
	var t1 := Transito.new(m1, 30, 64.0, 59)
	var t2 := Transito.new(m1, 30, 64.0, 59)
	_exigir(t1.flota.size() == t2.flota.size(), "Mismo tamaño de flota con misma semilla")
	for i in t1.flota.size():
		_exigir(t1.flota[i].tipo == t2.flota[i].tipo, "Determinismo roto en vehículo %d" % i)

	# 5. Restauración sin regenerar flota + propiedades físicas según tipo guardado
	var lista_fake: Array = []
	for i in 12:
		var tipo_i: int = 32 if i == 0 else (48 if i == 1 else (0 if i == 5 else 1))
		lista_fake.append({
			"id": i,
			"tipo": tipo_i,
			"sentido": 1 if i < 6 else -1,
		})
	var t_rest: Transito = Transito.crear_para_restaurar(m1, lista_fake, 64.0, 59)
	_exigir(t_rest.flota.size() == 12, "Tamaño exacto restaurado")
	_exigir(t_rest.flota[0].tipo == 32 and is_equal_approx(t_rest.flota[0].freno, 3.4), "Camión pesado ID 32 conserva freno 3.4")
	_exigir(t_rest.flota[5].tipo == 0 and is_equal_approx(t_rest.flota[5].freno, 4.4), "Compacto ID 0 conserva freno 4.4")

	# 6. Compatibilidad de guardar/cargar completo con mundo.gd::preparar (incluyendo formato 3)
	var mundo := Mundo.new()
	var s_veh: Array = []
	for i in 12:
		var v: Transito.Vehiculo = t_rest.flota[i]
		s_veh.append({
			"id": i,
			"tipo": v.tipo,
			"sentido": v.sentido,
			"s": float(i) * 20.0,
			"avance": 0.0,
			"velocidad": 10.0,
			"deseada": 15.0,
			"aceleracion": 0.0,
			"frenando": false,
			"estado": "crucero",
			"recorrido": 10.0,
			"orientacion": Vector3.FORWARD,
			"margen": 1.3,
			"separacion": 15.0,
			"variante": 123,
		})
	var guardado := {
		"formato": 3,
		"generador": Mapa.HISTORICO,
		"juego": "0.2B.3",
		"catalogo": 59,
		"dimension": 512,
		"id": "0123456789abcdef0123456789abcdef",
		"nombre": "Prueba 02B4A",
		"creado": 1,
		"fecha": 2,
		"pausa": false,
		"mundo": {"semilla": 37127, "densidad": Vector3.ONE, "hora": 1, "viento": 0.5, "cantidad": 6, "kmh": 64.0, "tiempo": 10.0},
		"camara": {"foco": Vector3.ZERO, "size": 30.0, "objetivo": 30.0, "nivel": 1, "angulo": 50.0, "giro": 0.0, "seguimiento": -1},
		"solar": {"segundos": 100.0, "factor": 1, "faros": 2},
		"talados": [],
		"reloj": 0.0,
		"resto": 0.0,
		"duracion": 10.0,
		"siguiente": 1,
		"objetos": [],
		"vehiculos": s_veh,
		"viajes": 0,
		"completos": 0,
		"distancia": 0.0,
		"cierres": [],
	}
	var res: Dictionary = mundo.preparar(guardado)
	_exigir(not res.is_empty(), "mundo.preparar fallo: " + mundo.error)
	if not res.is_empty():
		var t_cargado: Transito = res.trafico
		_exigir(t_cargado.flota[0].tipo == 32 and is_equal_approx(t_cargado.flota[0].freno, 3.4), "mundo.preparar restaura ID 32 y freno 3.4")
		_exigir(t_cargado.flota[5].tipo == 0 and is_equal_approx(t_cargado.flota[5].freno, 4.4), "mundo.preparar restaura ID 0 y freno 4.4")

	# 7. Compatibilidad legacy catálogo 6
	var s_leg: Array = []
	for i in 12:
		var sentido_i := 1 if i < 6 else -1
		var idx_f := i if i < 6 else i - 6
		var tipo_l := (idx_f * 5 + (0 if sentido_i == 1 else 1)) % 6
		s_leg.append({
			"id": i, "tipo": tipo_l, "sentido": sentido_i,
			"s": float(i) * 20.0, "avance": 0.0, "velocidad": 10.0, "deseada": 15.0,
			"aceleracion": 0.0, "frenando": false, "estado": "crucero", "recorrido": 10.0,
			"orientacion": Vector3.FORWARD, "margen": 1.3, "separacion": 15.0,
		})
	var g_leg := guardado.duplicate(true)
	g_leg.formato = 1
	g_leg.juego = "0.2B"
	g_leg.catalogo = 6
	g_leg.vehiculos = s_leg
	var res_leg: Dictionary = mundo.preparar(g_leg)
	_exigir(not res_leg.is_empty(), "mundo.preparar legacy formato 1 fallo: " + mundo.error)

	if fallos == 0:
		print("FLOTA_INTEGRADA_02B4A_OK")
	quit(fallos)
