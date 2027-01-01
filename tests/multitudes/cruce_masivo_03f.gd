extends SceneTree
## IntegraciÃ³n real: 50 ciudadanos de BarrioMultitudes comparten un cruce y destino.
## PASS exige 50 cruces fÃ­sicos; otros conteos se informan como parcial/fallo, nunca se redondean.

const Barrio := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")
const Cruces := preload("res://simulation/peatones/coordinador_cruces.gd")
const DT := 1.0 / 30.0
const LIMITE_CUADROS := 1800 # 60 s simulados; la campaÃ±a puede detenerse antes.

var _barrio: Node
var _integrador: IntegradorMultitudes
var _gestor: GestorMultitudes


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	_barrio = Barrio.instantiate()
	root.add_child(_barrio)
	for _i in 120:
		await process_frame
	if _barrio.integrador == null:
		print("P16_REAL FAIL integrador ausente")
		quit(1)
		return
	_integrador = _barrio.integrador
	_gestor = _integrador.gestor
	var rural: Node = _barrio.rural
	rural.set_process(false)
	_integrador.set_process(false)
	rural.pausado = false
	_gestor.usar_humanos_v1 = false
	_gestor.establecer_poblacion(50, true)
	var cruces: Dictionary = _integrador.navegacion._grafo.cruces_por_id
	if cruces.is_empty() or _gestor.ciudadanos.size() != 50:
		print("P16_REAL BLOCKED cruces=%d ciudadanos=%d" % [cruces.size(), _gestor.ciudadanos.size()])
		quit(1)
		return

	var grafo: GrafoPeatonal = _integrador.navegacion._grafo
	var cid := _buscar_cruce_viable(grafo, cruces)
	if cid.is_empty():
		print("P16_REAL BLOCKED el grafo no devuelve un cruce por sus extremos")
		quit(1)
		return
	var cruce: Dictionary = cruces[cid]
	var a: Vector3 = cruce.get("punto_a", Vector3.ZERO)
	var b: Vector3 = cruce.get("punto_b", Vector3.ZERO)
	var centro: Vector3 = cruce.get("centro", (a + b) * 0.5)
	var afuera := (a - centro).normalized()
	var tangente: Vector2 = cruce.get("dir_calzada", Vector2(-afuera.z, afuera.x))
	var paralelo := Vector3(tangente.x, 0.0, tangente.y).normalized()
	var iniciales: Dictionary = {}
	var asignados := 0
	for i in _gestor.ciudadanos.size():
		var c: Dictionary = _gestor.ciudadanos[i]
		# Cola determinista sobre la aproximaciÃ³n de la vereda al mismo extremo.
		var offset := float(i) * 0.68
		var origen := a + afuera * 0.48 + paralelo * offset
		origen.y = _integrador.navegacion._grafo._altura(origen.x, origen.z)
		c.posicion = origen
		c.velocidad = Vector3.ZERO
		iniciales[int(c.id)] = origen
		if _gestor.asignar_destino_explicito(int(c.id), b, "p16_cruce_masivo"):
			asignados += 1

	var rutas_validas := {}
	var entradas := {}
	var cambios_de_lado := {}

	var inicio_destinos := _gestor.destinos_alcanzados
	var completados: Dictionary = {}
	var solapes_peaton := 0
	var solapes_vehiculo := 0
	var cuadros := 0
	for cuadro in LIMITE_CUADROS:
		cuadros = cuadro + 1
		rural.avanzar_cuadro(DT)
		_integrador._process(DT)
		for c: Dictionary in _gestor.ciudadanos:
			if cid in (c.cruces_por_tramo as Dictionary).values():
				rutas_validas[int(c.id)] = true
			if str(c.estado) == "CRUZANDO" and str(c.cruce_actual_id) == cid:
				entradas[int(c.id)] = true
		if cuadro % 10 == 0:
			for c: Dictionary in _gestor.ciudadanos:
				var origen: Vector3 = iniciales.get(int(c.id), c.posicion)
				var lado_inicial := (Vector2(origen.x, origen.z) - Vector2(centro.x, centro.z)).dot(Vector2(a.x - centro.x, a.z - centro.z).normalized())
				var lado_actual := (Vector2(c.posicion.x, c.posicion.z) - Vector2(centro.x, centro.z)).dot(Vector2(a.x - centro.x, a.z - centro.z).normalized())
				if lado_inicial > 0.2 and lado_actual < -0.2 and Vector2(c.posicion.x, c.posicion.z).distance_to(Vector2(b.x, b.z)) < 3.0:
					cambios_de_lado[int(c.id)] = true
					if entradas.has(int(c.id)):
						completados[int(c.id)] = true
			var vehiculos: Array = _integrador.adaptador_trafico.obtener_vehiculos_snapshots()
			for c: Dictionary in _gestor.ciudadanos:
				for v: Dictionary in _gestor.ciudadanos:
					if int(v.id) > int(c.id) and Vector2(c.posicion.x - v.posicion.x, c.posicion.z - v.posicion.z).length() < 0.42:
						solapes_peaton += 1
				for vehiculo: Dictionary in vehiculos:
					if Cruces.punto_en_vehiculo(Vector2(c.posicion.x, c.posicion.z), vehiculo, 0.0):
						solapes_vehiculo += 1
		if completados.size() == 50:
			break

	var alcanzados := _gestor.destinos_alcanzados - inicio_destinos
	var aprobado := asignados == 50 and rutas_validas.size() == 50 and completados.size() == 50 and solapes_peaton == 0 and solapes_vehiculo == 0
	print("P16_REAL %s cruce=%s asignados=%d rutas_mismo_cruce=%d entradas=%d cruce_fisico=%d cambios_de_lado=%d destinos=%d solapes_peaton=%d solapes_vehiculo=%d cuadros=%d" % [
		"PASS" if aprobado else "FAIL", cid, asignados, rutas_validas.size(), entradas.size(), completados.size(), cambios_de_lado.size(), alcanzados, solapes_peaton, solapes_vehiculo, cuadros,
	])
	quit(0 if aprobado else 1)



func _buscar_cruce_viable(grafo: GrafoPeatonal, cruces: Dictionary) -> String:
	for id: String in cruces:
		var cruce: Dictionary = cruces[id]
		var ruta := grafo.calcular_ruta(cruce.punto_a, cruce.punto_b)
		for paso: Dictionary in ruta.get("cruces_en_ruta", []):
			if str(paso.cruce_id) == id:
				return id
	return ""
