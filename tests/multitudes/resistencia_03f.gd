extends SceneTree
## Sesion headless sostenida con terreno, trafico y agentes reales.
const Barrio := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")
const Cruces := preload("res://simulation/peatones/coordinador_cruces.gd")
const DT_REAL := 0.04


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var barrio := Barrio.instantiate()
	root.add_child(barrio)
	for i in 80:
		await process_frame
	var integrador: IntegradorMultitudes = barrio.integrador
	var gestor: GestorMultitudes = integrador.gestor
	var rural: Node = barrio.rural
	rural.set_process(false)
	integrador.set_process(false)
	rural.pausado = false
	gestor.establecer_poblacion(50, true)
	var inicio: float = rural.tiempo
	var partida := int(gestor.destinos_alcanzados)
	var solapes := 0
	var agentes_invalidos := 0

	for cuadro in 1200:
		rural.reloj.factor = 1 if cuadro < 200 else (2 if cuadro < 400 else 5)
		rural.avanzar_cuadro(DT_REAL)
		integrador._process(DT_REAL)
		if cuadro % 20 != 0:
			continue
		var ids := {}
		var vehiculos := integrador.adaptador_trafico.obtener_vehiculos_snapshots()
		for c: Dictionary in gestor.ciudadanos:
			var p: Vector3 = c.posicion
			if ids.has(c.id) or not p.is_finite() or not (c.velocidad as Vector3).is_finite():
				agentes_invalidos += 1
			ids[c.id] = true
			for vehiculo: Dictionary in vehiculos:
				if Cruces.punto_en_vehiculo(Vector2(p.x, p.z), vehiculo, 0.0):
					solapes += 1
					break

	var transcurrido: float = rural.tiempo - inicio
	var destinos := gestor.destinos_alcanzados - partida
	var ok := (
		gestor.ciudadanos.size() == 50 and agentes_invalidos == 0 and destinos > 0
		and is_equal_approx(transcurrido, 184.0)
		and solapes == 0
	)
	print("P30_03F %s poblacion=%d sim_s=%.2f destinos=%d invalidos=%d solapes_muestreados=%d" % [
		"PASS" if ok else "FAIL", gestor.ciudadanos.size(), transcurrido, destinos, agentes_invalidos, solapes,
	])
	quit(0 if ok else 1)
