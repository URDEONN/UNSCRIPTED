extends SceneTree
## Integración determinista con el mapa y la ciudad de rural. Las velocidades son
## condiciones iniciales del motor (incluida la marcha atrás), sin tráfico aleatorio.
const Motor = preload("res://simulation/vehicles/conduccion.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Registro = preload("res://world/urbanismo/arquitectura_editor/registro_urbano_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Rural = preload("res://scenes/main/rural.gd")

var juego: Rural
var fallos := 0
var casos := 0


func _initialize() -> void:
	_probar.call_deferred()


func _exigir(ok: bool, detalle: String) -> void:
	casos += 1
	if not ok:
		fallos += 1
		push_error(detalle)


func _impacto(motor: Motor, origen: Vector2, normal: Vector2, kmh: int, angulo: float, etiqueta: String) -> void:
	var eje := normal.rotated(angulo)
	var sentido := -1.0 if is_equal_approx(angulo, PI) else 1.0
	var v := normal * (float(kmh) / 3.6)
	if is_equal_approx(angulo, 0.6):
		v = eje * (float(kmh) / 3.6)
	var t := Transform3D(Basis.looking_at(Vector3(eje.x, 0, eje.y)), Vector3.ZERO)
	motor.colocar(t)
	var inicio := origen - normal * (motor.coche.extension(normal) + 0.2)
	t.origin = Vector3(inicio.x, juego.mapa.altura(inicio.x, inicio.y), inicio.y)
	motor.colocar(t)
	motor.velocidad = v
	var golpe := false
	var error := -INF
	for i in 8:
		motor.avanzar(1.0 / 15.0)
		golpe = golpe or motor.impacto > 0.005
		error = maxf(error, (motor.coche.centro - origen).dot(normal) + motor.coche.extension(normal))
	_exigir(golpe and error <= -0.055 and sentido * motor.velocidad.dot(eje) < v.length(), "%s kmh=%d giro=%.2f impacto=%s invasión=%.3f" % [etiqueta, kmh, angulo, golpe, error])


func _probar() -> void:
	juego = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	current_scene = juego
	juego.set_process(false)
	juego.menu.intervalo = 0
	await process_frame
	var ciudad := juego.editor.ciudad
	var t := juego.flota.coches[0].transform
	var p := Vector2(t.origin.x, t.origin.z)
	var n := -Vector2(t.basis.z.x, t.basis.z.z).normalized()
	var giro := Vector2.DOWN.angle_to(n)
	var doc := Datos.crear_documento("Prueba", t.origin, giro, 26, 26, juego.mapa.altura(p.x, p.y), "impactos_02e3")
	var pl: Dictionary = doc.plantas[0]
	var vertices := [Vector2(-8, 0), Vector2(8, 0), Vector2(8, 9), Vector2(-8, 9)]
	for i in 4:
		pl.paredes.append(Datos.crear_pared(doc, vertices[i], vertices[(i + 1) % 4]))
	Topo.recalcular_todo(doc)
	var reg := Registro.sincronizar_en_ciudad(ciudad, doc)
	_exigir(reg.cajas_colision.size() == 4, "Habitación sin núcleo macizo")
	for modelo in [22, 26]:
		var motor := Motor.new(juego.mapa, 0, modelo, t, 0, Callable(), {}, ciudad)
		for kmh in [10, 30, 60, 100]:
			for angulo: float in [0.0, PI / 2.0, 0.6, PI]:
				_impacto(motor, p, n, kmh, angulo, "modelo %d" % modelo)
	var m := Motor.new(juego.mapa, 0, 22, t, 0, Callable(), {}, ciudad)
	var puerta := Datos.crear_abertura(doc, pl.paredes[0].id, "puerta", "garaje", 0.5)
	pl.aberturas.append(puerta)
	Registro.sincronizar_en_ciudad(ciudad, doc)
	_exigir(not m.puede_colocar(m.coche), "Garaje cerrado")
	puerta.abierta = true
	Registro.sincronizar_en_ciudad(ciudad, doc)
	_exigir(m.puede_colocar(m.coche), "Garaje abierto")
	m.avanzar(1.0 / 60.0)
	_exigir(m.coche.centro.distance_to(p) < 0.01, "Sin obstáculo residual al abrir portón")
	var camion := Motor.carroceria(0, 22, t)
	camion.altura = 3.0
	_exigir(not m.puede_colocar(camion), "Dintel impide atravesar con exceso de altura")
	doc.plantas.append(Datos.crear_planta(doc, 1))
	doc.plantas[1].paredes.append(Datos.crear_pared(doc, vertices[0], vertices[1]))
	Registro.sincronizar_en_ciudad(ciudad, doc)
	_exigir(m.puede_colocar(m.coche), "Acceso bajo planta alta")
	puerta.abierta = false
	Registro.sincronizar_en_ciudad(ciudad, doc)
	_impacto(m, p, n, 100, 0.0, "Portón con planta alta")
	Registro.eliminar_de_ciudad(ciudad, doc.id)
	_exigir(m.puede_colocar(Motor.carroceria(0, 22, t)), "Demolición libera acceso")
	m.velocidad = n * 10.0
	for i in 8:
		m.avanzar(1.0 / 15.0)
	_exigir((m.coche.centro - p).dot(n) > 1.0, "Paso real después de demoler")
	# Tramos sobre una pendiente de la comarca elegida por diferencia de cota.
	var centro := Vector2.ZERO
	var desnivel := 0.0
	for x in range(-100, 101, 10):
		var dy := absf(juego.mapa.altura(x - 8, 50) - juego.mapa.altura(x + 8, 50))
		if dy > desnivel:
			desnivel = dy
			centro = Vector2(x, 50)
	_exigir(desnivel > 0.4, "Pendiente real en el escenario de cercos")
	var parcela := Datos.crear_documento("Pendiente", Vector3(centro.x, 0, centro.y), 0, 24, 24, juego.mapa.altura(centro.x, centro.y) + 5.0)
	for estilo in [0, 1, 7, 8]:
		parcela.exterior.cercos = [{"id": "cerco", "a": vertices[0], "b": vertices[1], "estilo": estilo, "altura": 1.8}]
		var registro := Registro.sincronizar_en_ciudad(ciudad, parcela)
		_exigir(registro.cajas_colision.size() > 1, "Tramo subdividido por juntas")
		for caja: Dictionary in registro.cajas_colision:
			_exigir((caja.eje as Vector2).is_normalized() and caja.mitad.x > 0, "Módulo sin degenerar")
		_impacto(m, centro, Vector2.DOWN, 100, 0.0, "Cerco %d en pendiente" % estilo)
	Registro.eliminar_de_ciudad(ciudad, parcela.id)
	# Repetir sobre una esquina de la vivienda y dos apoyos exteriores.
	Registro.sincronizar_en_ciudad(ciudad, doc)
	_impacto(m, Datos.local_a_mundo_2d(doc, vertices[0]), n, 60, 0.0, "Esquina tras reconstruir")
	Registro.eliminar_de_ciudad(ciudad, doc.id)
	var jardin := Datos.crear_documento("Exterior", t.origin, giro, 26, 26, juego.mapa.altura(p.x, p.y))
	for tipo: String in ["arbol_nativo", "tendedero", "quincho"]:
		jardin.exterior.elementos = [Datos.crear_elemento_ext(jardin, tipo, Vector2.ZERO, 0.0)]
		var registro := Registro.sincronizar_en_ciudad(ciudad, jardin)
		var apoyo: Dictionary = registro.cajas_colision[0]
		_impacto(m, apoyo.centro, n, 60, 0.0, tipo)
	Registro.eliminar_de_ciudad(ciudad, jardin.id)
	juego.queue_free()
	await process_frame
	print("IMPACTOS_02E3 casos=", casos, " fallos=", fallos)
	quit(1 if fallos else 0)
