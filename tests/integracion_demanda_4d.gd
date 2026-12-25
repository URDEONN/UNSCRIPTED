extends SceneTree
## Validación integral Fase 4D + garajes residenciales + estacionamiento Comisaría P02.
## Headless: barrios de 3 manzanas paralelas (20 viviendas, 2 accesos), acceso único,
## fondo de saco, comercio C01, Comisaría P02, horarios, densidades, persistencia y p95.

const Mapa = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
const Estacionamiento = preload("res://simulation/urbanismo/estacionamiento.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")

var fallos := 0

func ok(cond: bool, msg: String) -> void:
	if cond:
		print("OK ", msg)
	else:
		fallos += 1
		push_error("FALLO: " + msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func via(c: Ciudad, a: Vector2, b: Vector2, tipo := "Calle", perfil := "doble") -> int:
	var v := c.trazar(a, b, tipo, Vector2.INF, false, perfil)
	if v.get("error", "") != "" or not c.confirmar(v):
		print("WARN via fallida ", a, " -> ", b, " ", v.get("error", "?"))
		return -1
	return int(v.id)

func edif(c: Ciudad, tipo: String, p: Vector2) -> int:
	var o := c.proponer(tipo, p, 0.0)
	if not o.has("id") or o.get("error", "") != "" or not c.confirmar(o):
		return -1
	return int(o.id)

## Barrio de 3 manzanas paralelas con 2 accesos a la carretera rural,
## calles interiores paralelas, hasta 20 viviendas, comercio C01 y Comisaría P02.
func construir_barrio_3_manzanas(mapa: Mapa, poblar := true) -> Dictionary:
	var c := Ciudad.new(mapa)
	# Determinar Y de la carretera rural en x=-36 y x=36 para cruzar limpiamente.
	var s_izq := mapa.via.get_closest_offset(Vector3(-36.0, 0.0, 120.0))
	var p_izq := mapa.eje(s_izq)
	var s_der := mapa.via.get_closest_offset(Vector3(36.0, 0.0, 120.0))
	var p_der := mapa.eje(s_der)
	var y_base: float = maxf(p_izq.z, p_der.z) + 22.0
	var v_oeste := via(c, Vector2(-42.0, y_base - 110.0), Vector2(-42.0, y_base + 12.0))
	var v_este := via(c, Vector2(42.0, y_base - 110.0), Vector2(42.0, y_base + 12.0))
	var v_norte := via(c, Vector2(-42.0, y_base - 110.0), Vector2(42.0, y_base - 110.0))
	var v_int1 := via(c, Vector2(-42.0, y_base - 74.0), Vector2(42.0, y_base - 74.0))
	var v_int2 := via(c, Vector2(-42.0, y_base - 38.0), Vector2(42.0, y_base - 38.0))
	var ids_viv: Array[int] = []
	var id_com := -1
	var id_pol := -1
	if poblar:
		var tipos := ["R01", "R02", "R03", "R04"]
		var filas_y := [y_base - 110.0, y_base - 74.0, y_base - 38.0]
		var idx := 0
		for fy in filas_y:
			for fx in [-24.0, -8.0, 8.0, 24.0]:
				for lado in [-1.0, 1.0]:
					if ids_viv.size() >= 20:
						break
					var tipo: String = tipos[idx % tipos.size()]
					var pos := Vector2(fx, fy + lado * 13.5)
					var eid := edif(c, tipo, pos)
					if eid > 0:
						ids_viv.append(eid)
						idx += 1
		# Intentar ubicar C01 y P02 en los costados exteriores.
		id_com = edif(c, "C01", Vector2(-56.0, y_base - 56.0))
		if id_com < 0:
			id_com = edif(c, "C01", Vector2(-56.0, y_base - 22.0))
		id_pol = edif(c, "P02", Vector2(58.0, y_base - 56.0))
		if id_pol < 0:
			id_pol = edif(c, "P02", Vector2(58.0, y_base - 22.0))
		c.avanzar(21.0)
	return {
		"ciudad": c,
		"v_oeste": v_oeste,
		"v_este": v_este,
		"v_norte": v_norte,
		"v_int1": v_int1,
		"v_int2": v_int2,
		"viviendas": ids_viv,
		"comercio": id_com,
		"comisaria": id_pol,
		"y_base": y_base,
	}

func simular_escenario(mapa: Mapa, c: Ciudad, densidad: float, hora_ini: float, segs: int) -> Dictionary:
	var t := Transito.new(mapa, 32, 64.0, Transito.CANTIDAD_TIPOS, densidad if mapa.lineal else -1.0)
	t.desvio = Desvio.new(c)
	var d: Desvio = t.desvio
	var pasos_totales := segs * 30
	var tick_us: Array[int] = []
	for i in pasos_totales:
		var t0 := Time.get_ticks_usec()
		t.avanzar(Transito.PASO, fposmod(hora_ini + float(i) / (30.0 * 3600.0), 24.0))
		if i % 30 == 0:
			tick_us.append(Time.get_ticks_usec() - t0)
	tick_us.sort()
	var p95_us: int = tick_us[mini(tick_us.size() - 1, int(floor(float(tick_us.size()) * 0.95)))] if not tick_us.is_empty() else 0
	var m: Dictionary = d.metricas_demanda_trafico()
	var mr: Dictionary = d.metricas_recuperacion()
	var mres: Dictionary = t.metricas_reserva()
	return {
		"dem": m.demanda,
		"por_via": m.trafico_por_via,
		"rutas_unicas": m.rutas_unicas,
		"rutas_repetidas": m.rutas_repetidas,
		"ambitos": m.viajes_por_ambito,
		"est": m.estacionamiento,
		"rec": mr,
		"res": mres,
		"viajes": d.viajes,
		"completos": d.completos,
		"p95_us": p95_us,
		"desvio": d,
		"transito": t,
	}

func _ejecutar() -> void:
	# 1. Comparación ANTES (sin edificios) vs DESPUÉS (barrio 3 manzanas poblado) en 600 s.
	var mapa_base := Mapa.new(777, Mapa.HISTORICO)
	var barrio_vacio := construir_barrio_3_manzanas(mapa_base, false)
	var r_vacio := simular_escenario(mapa_base, barrio_vacio.ciudad, 32.0, 12.0, 600)
	print("ANTES_SIN_DEMANDA vias=", r_vacio.por_via, " viajes=", r_vacio.viajes, " comp=", r_vacio.completos, " unicas=", r_vacio.rutas_unicas, " rep=", r_vacio.rutas_repetidas, " p95_us=", r_vacio.p95_us)

	var barrio := construir_barrio_3_manzanas(mapa_base, true)
	print("BARRIO_POBLADO viviendas=", barrio.viviendas.size(), " comercio=", barrio.comercio, " comisaria=", barrio.comisaria, " accesos=", barrio.ciudad.red.accesos.size())
	var r_12 := simular_escenario(mapa_base, barrio.ciudad, 32.0, 12.0, 600)
	print("DESPUES_12H vias=", r_12.por_via, " viajes=", r_12.viajes, " comp=", r_12.completos, " unicas=", r_12.rutas_unicas, " rep=", r_12.rutas_repetidas, " dem=", r_12.dem, " est=", r_12.est, " rec_bloq=", r_12.rec.bloqueos_detectados, " irrec=", r_12.rec.bloqueos_irrecuperables, " p95_us=", r_12.p95_us)
	ok(barrio.viviendas.size() >= 10, "barrio construido con suficientes viviendas (%d)" % barrio.viviendas.size())
	ok(int(r_12.dem.generados) > 0, "demanda genera solicitudes")
	ok(int(r_12.dem.atendidas) > 0, "demanda atiende viajes físicamente (%d)" % int(r_12.dem.atendidas))
	ok(int(r_12.por_via.get(barrio.v_int1, 0)) + int(r_12.por_via.get(barrio.v_int2, 0)) > 0, "calles interiores reciben tráfico efectivo")
	ok(int(r_12.est.total_ingresos) > 0, "vehículos estacionan en garajes (%d)" % int(r_12.est.total_ingresos))
	ok(int(r_12.rec.bloqueos_irrecuperables) == 0, "sin bloqueos irrecuperables en 600 s")

	# 2. Horarios (8, 18, 23) con 600 s (compacto con densidad 32)
	for h: float in [8.0, 18.0, 23.0]:
		var rh := simular_escenario(mapa_base, barrio.ciudad, 32.0, h, 300)
		print("HORA_%02d viajes=%d comp=%d atend=%d cob=%.1f%% int1=%d int2=%d est=%d p95_us=%d" % [
			int(h), rh.viajes, rh.completos, int(rh.dem.atendidas), float(rh.dem.pct_cobertura),
			int(rh.por_via.get(barrio.v_int1, 0)), int(rh.por_via.get(barrio.v_int2, 0)),
			int(rh.est.total_ingresos), rh.p95_us
		])
		ok(int(rh.rec.bloqueos_irrecuperables) == 0, "sin irrecuperables a hora %02d" % int(h))

	# 3. Densidades elevadas en modo Travesía (32, 64, 96)
	var mapa_trav := Mapa.new(37127, Mapa.TRAVESIA)
	var c_trav := Ciudad.new(mapa_trav)
	var s_m := mapa_trav.via.get_closest_offset(Vector3(0.0, 0.0, 0.0))
	var pm := mapa_trav.eje(s_m)
	via(c_trav, Vector2(pm.x - 25.0, pm.z - 65.0), Vector2(pm.x - 25.0, pm.z + 15.0))
	via(c_trav, Vector2(pm.x + 25.0, pm.z - 65.0), Vector2(pm.x + 25.0, pm.z + 15.0))
	via(c_trav, Vector2(pm.x - 25.0, pm.z - 65.0), Vector2(pm.x + 25.0, pm.z - 65.0))
	via(c_trav, Vector2(pm.x - 25.0, pm.z - 35.0), Vector2(pm.x + 25.0, pm.z - 35.0))
	edif(c_trav, "R01", Vector2(pm.x - 10.0, pm.z - 49.0))
	edif(c_trav, "R03", Vector2(pm.x + 10.0, pm.z - 49.0))
	edif(c_trav, "C01", Vector2(pm.x - 38.0, pm.z - 35.0))
	edif(c_trav, "P02", Vector2(pm.x + 40.0, pm.z - 35.0))
	c_trav.avanzar(21.0)
	for dens: float in [32.0, 64.0, 96.0]:
		var rt := simular_escenario(mapa_trav, c_trav, dens, 12.0, 300)
		print("TRAVESIA_D%d activos=%d res=%d comp=%d atend=%d blq=%d irrec=%d p95_us=%d" % [
			int(dens), int(rt.res.activos), int(rt.res.en_reserva), rt.completos,
			int(rt.dem.atendidas), int(rt.rec.bloqueos_detectados), int(rt.rec.bloqueos_irrecuperables), rt.p95_us
		])
		ok(int(rt.rec.bloqueos_irrecuperables) == 0, "travesía densidad %d sin bloqueos irrecuperables" % int(dens))

	# 4. Acceso único con calle ciega (fondo de saco)
	var mapa_saco := Mapa.new(777, Mapa.HISTORICO)
	var c_saco := Ciudad.new(mapa_saco)
	via(c_saco, Vector2(0.0, 20.0), Vector2(0.0, 180.0))
	via(c_saco, Vector2(0.0, 100.0), Vector2(85.0, 100.0))
	edif(c_saco, "R01", Vector2(40.0, 86.0))
	edif(c_saco, "R02", Vector2(65.0, 114.0))
	c_saco.avanzar(21.0)
	var rs := simular_escenario(mapa_saco, c_saco, 32.0, 12.0, 300)
	print("CALLE_CIEGA viajes=%d comp=%d atend=%d est=%d irrec=%d" % [
		rs.viajes, rs.completos, int(rs.dem.atendidas), int(rs.est.total_ingresos), int(rs.rec.bloqueos_irrecuperables)
	])
	ok(rs.completos > 0, "calle ciega permite entrada, retorno y salida")
	ok(int(rs.rec.bloqueos_irrecuperables) == 0, "calle ciega sin bloqueos irrecuperables")

	# 5. Estacionamiento exclusivo de policía en Comisaría P02 y garaje R01
	var est_pol := Estacionamiento.new()
	var c_pol := Ciudad.new(Mapa.new(777, Mapa.HISTORICO))
	via(c_pol, Vector2(0.0, 20.0), Vector2(0.0, 180.0))
	var id_r01 := edif(c_pol, "R01", Vector2(14.0, 55.0))
	var id_p02 := edif(c_pol, "P02", Vector2(-17.0, 65.0))
	c_pol.avanzar(21.0)
	var plazas_r01 := Ciudad.plazas_edificio(c_pol.objetos[id_r01], c_pol.vias)
	var plazas_p02 := Ciudad.plazas_edificio(c_pol.objetos[id_p02], c_pol.vias)
	ok(plazas_r01.size() == 1 and not bool(plazas_r01[0].solo_policia), "R01 tiene 1 plaza de garaje residencial")
	ok(plazas_p02.size() == 2 and bool(plazas_p02[0].solo_policia) and bool(plazas_p02[1].solo_policia), "P02 tiene 2 plazas exclusivas de policía")
	ok(c_pol.distancia(c_pol.objetos[id_r01], plazas_r01[0].punto) > 0.0, "plaza R01 fuera de la huella del edificio")
	ok(c_pol.distancia(c_pol.objetos[id_p02], plazas_p02[0].punto) > 0.0, "plaza P02 fuera de la huella de la comisaría")
	var res_no_pol := est_pol.reservar_plaza(c_pol, id_p02, 1, 0) # compacto no puede estacionar en Comisaría
	var res_pol1 := est_pol.reservar_plaza(c_pol, id_p02, 2, 47) # patrulla sí
	var res_pol2 := est_pol.reservar_plaza(c_pol, id_p02, 3, 47) # segunda patrulla sí
	var res_pol3 := est_pol.reservar_plaza(c_pol, id_p02, 4, 47) # llena
	ok(res_no_pol.is_empty(), "vehículo civil rechazado en estacionamiento policial P02")
	ok(not res_pol1.is_empty() and not res_pol2.is_empty(), "2 patrullas ID 47 pueden estacionar en P02")
	ok(res_pol3.is_empty(), "3ra patrulla rechazada por capacidad en P02")
	var res_casa := est_pol.reservar_plaza(c_pol, id_r01, 5, 1) # sedán en garaje R01
	var res_pesado := est_pol.reservar_plaza(c_pol, id_r01, 6, 5) # camión rechazado
	ok(not res_casa.is_empty(), "sedán puede estacionar en garaje R01")
	ok(res_pesado.is_empty(), "camión pesado rechazado en garaje R01")

	print("INTEGRACION_DEMANDA_4D_OK" if fallos == 0 else "INTEGRACION_DEMANDA_4D_FALLOS %d" % fallos)
	quit(1 if fallos > 0 else 0)
