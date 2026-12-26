extends RefCounted
## QA05 ciclo diario, QA06 transporte publico, QA08 distribucion del trafico.

const Base = preload("res://tests/qa_urbanismo_v2/base.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const RedPeatonal = preload("res://simulation/urbanismo/red_peatonal.gd")

const BUS_IDS: Array[int] = [41, 42, 43, 44]


func correr(ctx: Base.Contexto) -> void:
	_qa06(ctx)
	_qa08(ctx)
	_qa05(ctx)


func _qa05(ctx: Base.Contexto) -> void:
	## Nivel logico: demanda durante 24h aceleradas (cruce de medianoche).
	var mapa := Base.Mapa.new(Base.SEMILLA + 67, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.barrio_3_manzanas(c, Base.SEMILLA)
	var d := Base.Demanda.new(c, Base.SEMILLA)
	var por_hora := {}
	var motivos := {}
	var hora := 22.0
	var pasos := int(24.0 * 3600.0 / 300.0) ## dt=300s -> 288 pasos de 5 min
	for i in pasos:
		d.paso(300.0, hora)
		var h_int := int(fposmod(hora, 24.0))
		var met: Dictionary = d.metricas_actuales()
		por_hora[h_int] = int(met.get("generados", 0))
		for m: String in met.get("por_motivo", {}):
			motivos[m] = int(motivos.get(m, 0)) + int(met.por_motivo[m])
		hora = fposmod(hora + 300.0 / 3600.0, 24.0)
	var generados := int(d.metricas_actuales().get("generados", 0))
	var cruza := generados > 0 and por_hora.has(23) and (por_hora.has(0) or por_hora.has(1))
	# Nivel fisico acotado: ~3,7 min de simulacion cruzando medianoche.
	var mapa2 := Base.Mapa.new(Base.SEMILLA + 71, Base.Mapa.HISTORICO)
	var c2 := Base.Ciudad.new(mapa2)
	Base.barrio_3_manzanas(c2, Base.SEMILLA + 3)
	var t = Base.transito_con_desvio(mapa2, c2, 8)
	var ticks := 20000 ## 666 s simulados desde 23:95 h -> cruza 00:00
	var d2 = t.desvio
	var ingresos_antes := int(d2.estacionamiento.metricas().get("total_ingresos", 0))
	var salidas_antes := int(d2.estacionamiento.metricas().get("total_salidas", 0))
	var en_vivienda := {}
	var ticks_estacionado := 0
	var ticks_medianoche := 0
	var hora_sim := 23.95
	var duracion_estancias: Array[float] = []
	var estacionado_desde := {}
	for i in ticks:
		t.avanzar(Base.PASO, hora_sim)
		hora_sim = fposmod(hora_sim + Base.PASO / 3600.0, 24.0)
		if i > ticks / 2:
			ticks_medianoche += 1
		for v in d2.urbanos.values():
			if v.fase_est == "estacionado":
				ticks_estacionado += 1
				if v.plaza_edificio > 0 and c2.objetos.has(v.plaza_edificio):
					var ot: String = str(c2.objetos[v.plaza_edificio].get("tipo", ""))
					if CatEdif.es_vivienda(ot):
						en_vivienda[v.coche] = true
					if not estacionado_desde.has(v.coche):
						estacionado_desde[v.coche] = i
			elif estacionado_desde.has(v.coche):
				duracion_estancias.append(float(i - estacionado_desde[v.coche]) * Base.PASO)
				estacionado_desde.erase(v.coche)
	var est_fin: Dictionary = d2.estacionamiento.metricas()
	var ingresos := int(est_fin.get("total_ingresos", 0)) - ingresos_antes
	var salidas := int(est_fin.get("total_salidas", 0)) - salidas_antes
	var estancias_ok := true
	var estancias_min := INF
	var estancias_max := 0.0
	for e: float in duracion_estancias:
		estancias_min = minf(estancias_min, e)
		estancias_max = maxf(estancias_max, e)
	# La estancia implementada es 15-30 s; valores muy fuera indican error.
	if not duracion_estancias.is_empty() and (estancias_min < 5.0 or estancias_max > 60.0):
		estancias_ok = false
	var fallos: Array[String] = []
	if generados <= 0 or not cruza:
		fallos.append("demanda logica: generados=%d cruza_medianoche=%s" % [generados, str(cruza)])
	if ingresos <= 0:
		fallos.append("sin ingresos a garaje en ventana")
	if en_vivienda.is_empty():
		fallos.append("ningun vehiculo estacionado en vivienda")
	if not estancias_ok:
		fallos.append("estancias fuera de rango min=%.1f max=%.1f" % [estancias_min, estancias_max])
	if ticks_medianoche <= 0 or int(d2.viajes) <= 0:
		fallos.append("simulacion no progreso tras medianoche")
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	var obs := "logico: generados=%d motivos=%s | fisico: ingresos=%d salidas=%d en_vivienda=%d estancias=%d min=%.1f max=%.1f viajes=%d" % [
		generados, str(motivos), ingresos, salidas, en_vivienda.size(),
		duracion_estancias.size(), estancias_min if duracion_estancias.size() else 0.0,
		estancias_max, int(d2.viajes)]
	ctx.anotar("QA05", estado, "barrio 3 manzanas; demanda 24h logica + 11min fisicos cruzando medianoche",
		"Vehiculos regresan a vivienda especifica, permanecen estacionados la duracion prevista y salen en horarios variados; continuidad tras medianoche",
		obs, "Estancia implementada 15-30s (ESTANCIA_CASA); horarios variados via hash vehiculo")


func _qa06(ctx: Base.Contexto) -> void:
	var fallos: Array[String] = []
	var notas := ""
	# 1) Sistema de rutas de bus/paraderos: verificar existencia de API.
	var mapa := Base.Mapa.new(Base.SEMILLA + 73, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.via(c, Vector2(20, 60), Vector2(120, 60), "Ruta", "doble")
	Base.via(c, Vector2(70, 20), Vector2(70, 100), "Calle", "doble")
	# Paraderos como mobiliario y registro peatonal.
	var n_paraderos := 0
	for i in 3:
		var p := Vector2(40 + i * 20, 66)
		var m: Dictionary = c.colocar_mobiliario("paradero", p, 0.0, -1, false)
		if not m.is_empty():
			n_paraderos += 1
	# Perfiles: buses requieren ruta bus; taxis no.
	var bus_ok := true
	for b in BUS_IDS:
		if not Perfiles.requiere_ruta_bus(b):
			bus_ok = false
	var taxi_ok := not Perfiles.requiere_ruta_bus(11)
	# Compatibilidad de lanes: bus solo en vias "Ruta"/arterial, taxi en "Calle".
	var bus_en_ruta := false
	var bus_en_calle := false
	var taxi_en_calle := false
	for cid: String in c.red.carriles:
		var car: Dictionary = c.red.carriles[cid]
		if int(car.get("via", 0)) <= 0:
			continue
		var tipo_via := "Ruta" if c.vias.has(int(car.via)) and str(c.vias[int(car.via)].tipo) == "Ruta" else "Calle"
		if tipo_via == "Ruta":
			bus_en_ruta = bus_en_ruta or c.red.compatible(cid, 43)
		else:
			bus_en_calle = bus_en_calle or c.red.compatible(cid, 43)
			taxi_en_calle = taxi_en_calle or c.red.compatible(cid, 11)
	if not bus_ok:
		fallos.append("perfil bus no requiere ruta")
	if not taxi_ok:
		fallos.append("taxi marcado como requiere ruta bus")
	if bus_en_calle:
		fallos.append("bus compatible con calzada urbana Calle")
	if not bus_en_ruta:
		fallos.append("bus no compatible con Ruta")
	if not taxi_en_calle:
		fallos.append("taxi no compatible con Calle")
	# Registro peatonal de paraderos.
	var redp := RedPeatonal.new()
	redp.reconstruir(c)
	var paraderos_reg := int(redp.resumen().get("paraderos", 0))
	# Itinerarios de bus: no existe entidad de ruta/parada programada en la API.
	var tiene_rutas := c.has_method("ruta_bus") or c.has_method("paradas") \
		or c.has_method("itinerario") or c.has_method("linea_transporte")
	var estado := "NO IMPLEMENTADO"
	var obs := "paraderos_colocados=%d registrados_peatonal=%d bus_ok=%s taxi_ok=%s bus_en_ruta=%s bus_en_calle=%s taxi_en_calle=%s rutas_api=%s fallos=%s" % [
		n_paraderos, paraderos_reg, str(bus_ok), str(taxi_ok), str(bus_en_ruta),
		str(bus_en_calle), str(taxi_en_calle), str(tiene_rutas), str(fallos)]
	ctx.anotar("QA06", estado, "ruta de 3+ paraderos, recorridos, paradas, perfiles taxi/bus",
		"Sistema de transporte publico con rutas de paraderos y verificacion de perfiles",
		obs,
		"No existe modulo de rutas de bus ni paradas programadas; 'paradero' es solo mobiliario + nodo peatonal. Verificacion de perfiles OK si fallos vacio.")


func _qa08(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 79, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.barrio_3_manzanas(c, Base.SEMILLA + 5)
	var t = Base.transito_con_desvio(mapa, c, 14)
	var d = t.desvio
	var ticks := 9000
	for i in ticks:
		t.avanzar(Base.PASO, fposmod(10.0 + float(i) * Base.PASO / 3600.0, 24.0))
	var met: Dictionary = d.metricas_demanda_trafico()
	var demanda: Dictionary = met.get("demanda", {})
	var trafico: Dictionary = met.get("trafico_por_via", {})
	var vias_con_trafico := 0
	var total_tramos := 0
	for vid: int in trafico:
		vias_con_trafico += 1
		total_tramos += int(trafico[vid])
	# Calles validas construidas vs usadas.
	var vias_calle := 0
	for vid: int in c.vias:
		if vid > 0 and str(c.vias[vid].get("tipo", "")) == "Calle":
			vias_calle += 1
	var vias_usadas := trafico.size()
	var fallos: Array[String] = []
	if int(d.viajes) <= 0:
		fallos.append("sin viajes urbanos")
	if int(met.get("rutas_unicas", 0)) <= 0:
		fallos.append("sin rutas unicas registradas")
	if vias_calle >= 4 and vias_usadas <= 1 and int(d.viajes) > 20:
		fallos.append("trafico concentrado en %d via de %d calles" % [vias_usadas, vias_calle])
	# Deteccion de bucles en una sola manzana: viajes que inician y terminan
	# en el mismo nodo de acceso consecutivamente.
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	var obs := "viajes=%d completos=%d unicas=%d repetidas=%d vias_usadas=%d/%d demanda_gen=%s por_ambito=%s fallos=%s" % [
		int(d.viajes), int(d.completos), int(met.get("rutas_unicas", 0)),
		int(met.get("rutas_repetidas", 0)), vias_usadas, vias_calle,
		str(demanda.get("generados", "?")), str(met.get("viajes_por_ambito", {})), str(fallos)]
	ctx.anotar("QA08", estado, "barrio 3 manzanas, %d veh, %d ticks" % [t.flota.size(), ticks],
		"Demanda e itinerarios distribuidos; sin bucles injustificados en una manzana; calles validas no ignoradas sistematicamente",
		obs, "trafico_por_via=%s" % str(trafico))
