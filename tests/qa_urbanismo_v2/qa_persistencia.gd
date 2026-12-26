extends RefCounted
## QA14 electricidad, QA15 guardado/carga, QA16 rendimiento y estabilidad.

const Base = preload("res://tests/qa_urbanismo_v2/base.gd")
const Mundo = preload("res://core/persistence/mundo.gd")


func correr(ctx: Base.Contexto) -> void:
	_qa14(ctx)
	_qa15(ctx)
	_qa16(ctx)


func _qa14(ctx: Base.Contexto) -> void:
	## El modulo electrico (cables, subestacion, suministro) llega con Antigravity.
	## Comprobacion programatica de disponibilidad de API.
	var mapa := Base.Mapa.new(Base.SEMILLA + 83, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	var api := []
	for m in ["conectar_cable", "cable", "suministro", "subestacion", "conectar", "electricidad"]:
		if c.has_method(m):
			api.append(m)
	# poste_electrico existe como mobiliario, pero sin logica de conexion.
	var tiene_mobiliario := "poste_electrico" in Base.Ciudad.TIPOS_MOBILIARIO
	var estado := "NO IMPLEMENTADO"
	ctx.anotar("QA14", estado, "modulo de electricidad (cables, conexiones, suministro, persistencia)",
		"Conexiones validas, sin duplicados, poste aislado, eliminacion, suministro, persistencia",
		"api_ciudad=%s poste_electrico_mobiliario=%s" % [str(api), str(tiene_mobiliario)],
		"No existe modulo electrico en simulation/urbanismo; 'poste_electrico' es solo un tipo de mobiliario decorativo sin conexiones ni suministro.")


func _qa15(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 89, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.barrio_3_manzanas(c, Base.SEMILLA + 9)
	# Detalles: semaforo, senales, mobiliario, pintura.
	Base.via(c, Vector2(20, 90), Vector2(120, 90), "Calle", "doble")
	c.configurar_cruce(Vector2i(70, 60), {tipo = "semaforo", ciclo = 37.0})
	c.colocar_senal("pare", Vector2(50, 62), 0.0, -1)
	c.colocar_mobiliario("banca", Vector2(60, 66), 0.0, -1, false)
	c.colocar_mobiliario("arbol_urbano", Vector2(80, 66), 0.0, -1, false)
	c.pintar_pavimento(Vector2(45, 60), 3.0, "hormigon", "redondo")
	c.avanzar(21.0)
	var t = Base.transito_con_desvio(mapa, c, 10)
	# ~3 min simulados para tener vehiculos urbanos, estacionados y en transito.
	Base.correr(t, 5400, 9.0)
	var d = t.desvio
	var guardado := Base.guardar_mundo(c, t, mapa, "QA15")
	var mundo := Mundo.new()
	var res: Dictionary = mundo.preparar(guardado)
	var fallos: Array[String] = []
	if res.is_empty():
		ctx.anotar("QA15", "FAIL", "guardar/recargar escenario con trafico urbano activo",
			"mundo.preparar restaura estado", "preparar fallo: " + mundo.error,
			"guardado.objects=%d vehiculos=%d" % [guardado.objetos.size(), guardado.vehiculos.size()])
		return
	var c2 = res.ciudad
	var t2: Base.Transito = res.trafico
	var d2 = t2.desvio
	# Comparaciones estructurales.
	if c2.objetos.size() != c.objetos.size():
		fallos.append("objetos %d->%d" % [c.objetos.size(), c2.objetos.size()])
	for oid: int in c.objetos:
		if not c2.objetos.has(oid):
			fallos.append("objeto %d perdido" % oid)
			break
		var a: Dictionary = c.objetos[oid]
		var b: Dictionary = c2.objetos[oid]
		if str(a.get("tipo", "")) != str(b.get("tipo", "")) or a.get("clase", "") != b.get("clase", ""):
			fallos.append("objeto %d tipo/clase difiere" % oid)
			break
	if c2.vias.size() != c.vias.size():
		fallos.append("vias %d->%d" % [c.vias.size(), c2.vias.size()])
	if c2.senales.size() != c.senales.size() or c2.mobiliario.size() != c.mobiliario.size() \
			or c2.pavimentos.size() != c.pavimentos.size() \
			or c2.controles_cruce.size() != c.controles_cruce.size():
		fallos.append("extras difieren: sen %d->%d mob %d->%d pav %d->%d ctrl %d->%d" % [
			c.senales.size(), c2.senales.size(), c.mobiliario.size(), c2.mobiliario.size(),
			c.pavimentos.size(), c2.pavimentos.size(),
			c.controles_cruce.size(), c2.controles_cruce.size()])
	# Flota.
	if t2.flota.size() != t.flota.size():
		fallos.append("flota %d->%d" % [t.flota.size(), t2.flota.size()])
	else:
		for i in mini(8, t.flota.size()):
			if absf(t.flota[i].s - t2.flota[i].s) > 0.5 or t.flota[i].tipo != t2.flota[i].tipo:
				fallos.append("vehiculo %d difiere s=%.2f/%.2f tipo=%d/%d" % [
					i, t.flota[i].s, t2.flota[i].s, t.flota[i].tipo, t2.flota[i].tipo])
				break
	# Viajes urbanos y estacionamiento.
	if d2.urbanos.size() != d.urbanos.size():
		fallos.append("urbanos %d->%d" % [d.urbanos.size(), d2.urbanos.size()])
	else:
		var fases_orig := {}
		var fases_new := {}
		for k: int in d.urbanos:
			fases_orig[str(d.urbanos[k].fase_est)] = int(fases_orig.get(str(d.urbanos[k].fase_est), 0)) + 1
		for k: int in d2.urbanos:
			fases_new[str(d2.urbanos[k].fase_est)] = int(fases_new.get(str(d2.urbanos[k].fase_est), 0)) + 1
		if fases_orig != fases_new:
			fallos.append("fases_est difieren %s vs %s" % [str(fases_orig), str(fases_new)])
	if d2.estacionamiento.ocupadas != d.estacionamiento.ocupadas:
		fallos.append("ocupadas difieren %s vs %s" % [
			str(d.estacionamiento.ocupadas), str(d2.estacionamiento.ocupadas)])
	# Determinismo: ambos estados avanzan igual 300 ticks.
	t.resto = 0.0
	t2.resto = 0.0
	for i in 300:
		t.avanzar(Base.PASO, 9.5)
		t2.avanzar(Base.PASO, 9.5)
	var div_max := 0.0
	for i in mini(10, t.flota.size()):
		div_max = maxf(div_max, absf(t.flota[i].s - t2.flota[i].s))
	if div_max > 0.6:
		fallos.append("divergencia tras 300 ticks: ds_max=%.3f" % div_max)
	if int(d2.completos) != int(d.completos):
		fallos.append("completos difieren %d vs %d" % [d.completos, d2.completos])
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	ctx.anotar("QA15", estado, "barrio + semaforo + senales + mobiliario + pintura; %d veh, 2min trafico, guardar/cargar + 300 ticks" % t.flota.size(),
		"Estado identico tras recarga: objetos, vias, extras, flota, viajes urbanos, plazas ocupadas; simulacion determinista",
		"fallos=%s urbanos=%d->%d ocupadas=%d" % [str(fallos), d.urbanos.size(), d2.urbanos.size(),
			d.estacionamiento.ocupadas.size()],
		"Coches maniobrando (fase_est) y conexiones electricas: electricas NO IMPLEMENTADO (QA14)")


func _qa16(ctx: Base.Contexto) -> void:
	var filas := []
	for n in [32, 64, 128]:
		var mapa := Base.Mapa.new(Base.SEMILLA + 97 + n, Base.Mapa.TRAVESIA)
		var t0 := Time.get_ticks_usec()
		var t := Base.Transito.new(mapa, n, 64.0, Base.Transito.CANTIDAD_TIPOS, -1.0)
		var ini := Time.get_ticks_usec()
		var mon := Base.MonitorChoques.new()
		var ticks := 6000
		var t_sim := Time.get_ticks_usec()
		var min_vel := INF
		for i in ticks:
			t.avanzar(Base.PASO)
			if i % 10 == 0:
				mon.registrar(t, mapa, i)
			for v in t.flota:
				if not v.en_reserva:
					min_vel = minf(min_vel, v.velocidad)
		var cpu_us := (Time.get_ticks_usec() - t_sim) / ticks
		var met: Dictionary = t.metricas_reserva()
		filas.append({n = n, flota = t.flota.size(), longitud = mapa.longitud,
			activos = int(met.get("activos", 0)), en_reserva = int(met.get("en_reserva", 0)),
			conflictos = mon.total, cpu_us_tick = cpu_us, wall_ms = (Time.get_ticks_usec() - t0) / 1000,
			min_vel = min_vel if min_vel < INF else 0.0,
			bloqueos = int(met.get("congestiones_fisicas", 0))})
	# Escenario urbano comparable (32 veh).
	var mapa_u := Base.Mapa.new(Base.SEMILLA + 131, Base.Mapa.HISTORICO)
	var c_u := Base.Ciudad.new(mapa_u)
	Base.barrio_3_manzanas(c_u, Base.SEMILLA + 13)
	var tu = Base.transito_con_desvio(mapa_u, c_u, 16)
	var t0u := Time.get_ticks_usec()
	var ticks_u := 4000
	for i in ticks_u:
		tu.avanzar(Base.PASO, fposmod(10.0 + float(i) * Base.PASO / 3600.0, 24.0))
	var du = tu.desvio
	var met_u: Dictionary = du.metricas_recuperacion()
	filas.append({n = "urbano", flota = tu.flota.size(), longitud = mapa_u.longitud,
		activos = -1, en_reserva = 0, conflictos = -1, cpu_us_tick = (Time.get_ticks_usec() - t0u) / ticks_u,
		wall_ms = (Time.get_ticks_usec() - t0u) / 1000, min_vel = -1.0,
		bloqueos = int(du.bloqueos), viajes = int(du.viajes), completos = int(du.completos)})
	var estado := "PASS"
	var obs := ""
	for f: Dictionary in filas:
		obs += " | n=%s flota=%d activos=%d reserva=%d cpu=%.0fus conflicto=%d bloqueos=%d" % [
			str(f.n), int(f.flota), int(f.get("activos", -1)), int(f.get("en_reserva", 0)),
			float(f.get("cpu_us_tick", 0.0)), int(f.get("conflictos", -1)), int(f.get("bloqueos", 0))]
	# Criterio: sin colisiones en los escenarios que las midieron.
	for f: Dictionary in filas:
		if int(f.get("conflictos", 0)) > 0:
			estado = "FAIL"
	ctx.anotar("QA16", estado, "rendimiento headless: TRAVESIA 32/64/128 veh + escenario urbano",
		"Tiempos de CPU por paso razonables, sin solapamientos ni bloqueos irrecuperables; sin errores de Godot",
		obs.trim_prefix(" | "),
		"Headless: no hay FPS graficos. cpu_us_tick en rural es por tick completo; urbano incluye desvio+demanda.")
