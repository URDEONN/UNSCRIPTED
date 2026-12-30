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
	juego.queue_free()
	await process_frame
	print("IMPACTOS_02E3 casos=", casos, " fallos=", fallos)
	quit(1 if fallos else 0)
