extends SceneTree

const Rural := preload("res://scenes/main/rural.tscn")
const Mundo := preload("res://core/persistence/mundo.gd")

var _fallos := 0
var _casos := 0
var _rural: Node


func _initialize() -> void:
	call_deferred("_probar")


func _probar() -> void:
	_rural = Rural.instantiate()
	_rural.set("barrio", true)
	root.add_child(_rural)
	current_scene = _rural

	for _i in 600:
		await process_frame
		if _rural.get("integrador_ciudadano") != null:
			break
	if _rural.get("integrador_ciudadano") == null:
		_comprobar("MUNDO_REAL", false, "Rural crea el integrador ciudadano")
		_cerrar()
		return

	var integrador: Node = _rural.get("integrador_ciudadano")
	var gestor: Node = integrador.get("gestor")
	for _i in 600:
		await process_frame
		if gestor.get("ciudadanos").size() >= 10:
			break
	var ciudadanos: Array = gestor.get("ciudadanos")
	_comprobar("MUNDO_REAL", ciudadanos.size() >= 10, "hay ciudadanos reales en Rural")
	if ciudadanos.size() < 2:
		_cerrar()
		return

	_probar_control(integrador, gestor, ciudadanos)
	_probar_conocimiento_local(gestor, ciudadanos)
	await _probar_partida(gestor, integrador, ciudadanos)
	_cerrar()


func _probar_control(integrador: Node, gestor: Node, ciudadanos: Array) -> void:
	var ciudadano: Dictionary = ciudadanos[0]
	var id := int(ciudadano.id)
	var visual: Node3D = gestor.obtener_visual_ciudadano(id)
	var origen: Vector3 = ciudadano.posicion

	_comprobar("P26", gestor.solicitar_control_manual(id), "el controlador toma el mismo ID persistente")
	_comprobar("P26", gestor.esta_en_control_manual(id), "el estado suspende decisiones autónomas")
	_comprobar("P26", is_instance_valid(visual) and gestor.obtener_visual_ciudadano(id) == visual, "se conserva un visual por ciudadano")

	var nueva_posicion := origen + Vector3(0.0, 0.0, 0.25)
	gestor.actualizar_control_manual(id, nueva_posicion, Vector3.ZERO, Vector3.FORWARD, &"quieto")
	gestor.paso(1.0 / 30.0, null, [], null, 1.0 / 30.0)
	var estado_manual: Dictionary = gestor.obtener_ciudadano(id)
	_comprobar(
		"P26",
		estado_manual.estado == "CONTROL_MANUAL" and estado_manual.posicion.distance_to(nueva_posicion) < 0.001,
		"el paso del gestor no integra el movimiento durante la autoridad manual"
	)

	var liberado: bool = gestor.liberar_control_manual(id)
	var estado_libre: Dictionary = gestor.obtener_ciudadano(id)
	_comprobar("P26", liberado and not gestor.esta_en_control_manual(id), "la devolución reactiva autonomía")
	_comprobar(
		"P26",
		estado_libre.posicion.distance_to(nueva_posicion) < 0.001,
		"la devolución mantiene la ubicaci?n física actual sin restaurar la anterior"
	)
	_comprobar("P26", gestor.obtener_visual_ciudadano(id) == visual, "la liberaci?n conserva la instancia visual")
	_comprobar("P26", int(estado_libre.ruta_en_cola or not (estado_libre.ruta as PackedVector3Array).is_empty()), "se programa una ruta desde la posición actual")

	var nivel_alto := nueva_posicion + Vector3.UP * 3.0
	gestor.solicitar_control_manual(id)
	gestor.actualizar_control_manual(id, nivel_alto, Vector3.ZERO, Vector3.FORWARD, &"quieto")
	var atajo_vertical := PackedVector3Array([nivel_alto, nueva_posicion + Vector3.RIGHT * 2.0])
	gestor.liberar_control_manual(id, atajo_vertical)
	for i in 4:
		gestor.paso(1.0 / 30.0)
	_comprobar(
		"P26",
		estado_libre.estado == "ESPERANDO_SALIDA_INTERIOR" and estado_libre.posicion.is_equal_approx(nivel_alto),
		"la salida sin escalera conserva la cota y espera un enlace fisico"
	)
	gestor.solicitar_control_manual(id)
	gestor.actualizar_control_manual(id, nueva_posicion, Vector3.ZERO, Vector3.FORWARD, &"quieto")
	gestor.liberar_control_manual(id)


func _probar_conocimiento_local(gestor: Node, ciudadanos: Array) -> void:
	var cercano: Dictionary = ciudadanos[0]
	var remoto: Dictionary = ciudadanos[1]
	var id_cercano := int(cercano.id)
	var clave := "barrera:integration-%d" % id_cercano
	var posicion: Vector3 = cercano.posicion + Vector3(0, 0, 2)
	gestor._inteligencia.recordar(cercano, clave, "ruta_fallida", posicion, 90.0)
	_comprobar("P29", cercano.recuerdos.has(clave), "un ciudadano registra el obstáculo que experimentó")
	_comprobar("P29", not remoto.recuerdos.has(clave), "el recuerdo no se propaga a otro ciudadano")


func _probar_partida(gestor: Node, integrador: Node, ciudadanos: Array) -> void:
	var ciudadano: Dictionary = ciudadanos[0]
	var id := int(ciudadano.id)
	ciudadano.necesidades.hambre = 0.73
	ciudadano.necesidades.energia = 0.31
	var clave := "acceso:integration-%d" % id
	var posicion: Vector3 = ciudadano.posicion + Vector3(1, 0, 0)
	gestor._inteligencia.recordar(ciudadano, clave, "bloqueo", posicion, gestor._tiempo_sim_local + 88.0)

	var contrato: RefCounted = Mundo.new()
	var datos: Dictionary = contrato.capturar(
		_rural, "0123456789abcdef0123456789abcdef", "Integración ciudadana 03F", 1
	)
	var contenido: Dictionary = datos.get("ciudadanos_03f", {})
	var fichas: Array = contenido.get("fichas", [])
	var ficha: Dictionary = {}
	for valor: Variant in fichas:
		if int(valor.get("id", -1)) == id:
			ficha = valor
			break
	_comprobar("P25", not ficha.is_empty(), "el guardado formal incluye la ficha ciudadana")
	var necesidades_guardadas: Dictionary = ficha.get("necesidades", {})
	_comprobar(
		"P25",
		is_equal_approx(float(necesidades_guardadas.get("hambre", -1)), 0.73)
			and is_equal_approx(float(necesidades_guardadas.get("energia", -1)), 0.31),
		"el guardado serializa necesidades individuales"
	)
	_comprobar("P25", ficha.get("recuerdos", {}).has(clave), "el guardado serializa la memoria individual")

	_comprobar("P25", contrato.cabecera(datos), "Mundo.cabecera acepta metadatos reales del guardado")
	var preparado: Dictionary = contrato.preparar(datos)
	_comprobar("P25", not preparado.is_empty(), "Mundo.preparar acepta el guardado íntegro, motivo=" + contrato.error)
	if preparado.is_empty():
		return

	_rural.restaurar(preparado)
	for _i in 600:
		await process_frame
		var encontrado: Dictionary = gestor.obtener_ciudadano(id)
		if not encontrado.is_empty() and _rural.get("estado_ciudadanos_03f_pendiente").is_empty():
			break
	ciudadano = gestor.obtener_ciudadano(id)
	_comprobar("P25", not ciudadano.is_empty(), "la restauración repone el mismo ID persistente")
	if ciudadano.is_empty():
		return
	_comprobar(
		"P25",
		is_equal_approx(float(ciudadano.necesidades.hambre), 0.73)
			and is_equal_approx(float(ciudadano.necesidades.energia), 0.31),
		"la restauración recupera hambre y energía"
	)
	_comprobar("P25", ciudadano.recuerdos.has(clave), "la restauración recupera la barrera recordada")
	_comprobar("P25", gestor.ciudadanos.size() == fichas.size(), "se restauró cada ficha una sola vez")


func _comprobar(prueba: String, condicion: bool, detalle: String) -> void:
	_casos += 1
	if not condicion:
		_fallos += 1
	print("INTEGRACION_03F %s %s :: %s" % [prueba, "PASS" if condicion else "FAIL", detalle])


func _cerrar() -> void:
	print("INTEGRACION_03F_RESUMEN casos=%d fallos=%d" % [_casos, _fallos])
	quit(1 if _fallos > 0 else 0)
