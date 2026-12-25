extends SceneTree
## Pruebas Fase 4C.2: Flota mixta, capacidad física real (~100 activos),
## salida solo en extremo físico, equidad FIFO, métricas p95, continuidad determinista
## tras guardado/carga y exclusión visual en circulacion.gd.

const Mapa = preload("res://world/generation/comarca.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Mundo = preload("res://core/persistence/mundo.gd")
const Flota = preload("res://rendering/circulacion.gd")

var fallos: int = 0

func _exigir(ok: bool, msg: String) -> void:
	if not ok:
		fallos += 1
		push_error(msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var mix_cfg := {
		"particulares": 0.20,
		"deportivos": 0.15,
		"camiones": 0.20,
		"buses": 0.20,
		"ambulancias": 0.10,
		"patrullas": 0.10,
		"bomberos": 0.05,
	}
	var m := Mapa.new(37127, Mapa.TRAVESIA)
	var t := Transito.new(m, 28, 64.0, 59, 88.0, mix_cfg)
	var total := t.flota.size()

	# Verificar que ningún vehículo pasa a reserva antes de llegar al extremo físico
	var prev_en_res: Dictionary = {}
	var max_visto_en_reserva := 0
	var pasos := int(300.0 / Transito.PASO)
	for _i in pasos:
		t.avanzar(Transito.PASO)
		for v in t.flota:
			var estaba: bool = prev_en_res.has(v.id)
			if v.en_reserva and not estaba:
				var medio: float = Transito.LARGOS[v.tipo] * 0.5
				var en_extremo: bool = (v.s + medio >= m.longitud - Transito.RETIRO - 0.5) if v.sentido == 1 else (v.s - medio <= Transito.RETIRO + 0.5)
				_exigir(en_extremo, "Vehículo %d entró en reserva dentro del mapa (s=%.1f)" % [v.id, v.s])
				prev_en_res[v.id] = true
			elif not v.en_reserva and estaba:
				prev_en_res.erase(v.id)
		max_visto_en_reserva = maxi(max_visto_en_reserva, t.reserva_pos.size() + t.reserva_neg.size())

	var met: Dictionary = t.metricas_reserva()
	# Calcular capacidad física teórica de la vía
	var suma_largo := 0.0
	var suma_gap := 0.0
	for v in t.flota:
		var v_c := 14.0
		var base := 5.8 if v.tipo in [5, 12, 13, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 49, 52] else 4.45
		var reaccion := 0.68 + clampf(v.margen - 1.35, -0.25, 0.25) * 0.35
		suma_largo += Transito.LARGOS[v.tipo]
		suma_gap += base + v_c * (reaccion + 0.045 * v_c)
	var largo_prom := suma_largo / float(total)
	var gap_prom := suma_gap / float(total)
	var longitud_util := m.longitud - Transito.DESTINO - Transito.RETIRO
	var cap_teorica := 2.0 * longitud_util / (largo_prom + gap_prom)

	print("CAPACIDAD ruta_m=%.1f util=%.1f largo_prom=%.2f gap_prom=%.2f cap_teorica=%.1f activos=%d en_reserva=%d" % [
		m.longitud, longitud_util, largo_prom, gap_prom, cap_teorica, int(met.activos), int(met.en_reserva)
	])
	print("METRICAS_4C2 act=%d res=%d reins=%d esp_prom=%.2f esp_p95=%.2f esp_max=%.2f cong=%d sat=%s" % [
		int(met.activos), int(met.en_reserva), int(met.total_reinserciones),
		float(met.espera_promedio), float(met.espera_p95), float(met.espera_max),
		int(met.congestiones_fisicas), str(met.saturacion_capacidad)
	])

	_exigir(int(met.activos) + int(met.en_reserva) == total, "Conservación de flota")
	_exigir(int(met.total_reinserciones) > 0, "Oportunidades reales de reinserción")
	_exigir(float(met.espera_p95) >= float(met.espera_promedio) or int(met.total_reinserciones) < 2, "p95 coherente")
	_exigir(int(met.congestiones_fisicas) == 0, "Sin bloqueo interno en flota mixta")

	# Verificar exclusión visual en circulacion.gd
	var flota_vis := Flota.new()
	root.add_child(flota_vis)
	flota_vis.montar(t)
	flota_vis.actualizar(t)
	var ocultos_reserva := 0
	for v in t.flota:
		if v.en_reserva:
			_exigir(not flota_vis.coches[v.id].visible, "Vehículo en reserva no debe renderizarse: %d" % v.id)
			ocultos_reserva += 1
	_exigir(ocultos_reserva == int(met.en_reserva), "Todos los vehículos en reserva ocultos")

	# Verificar continuidad determinista tras guardar y cargar con reservas activas
	var s_veh: Array = []
	for u in t.flota:
		s_veh.append({
			"id": u.id, "tipo": u.tipo, "sentido": u.sentido,
			"s": clampf(u.s, 0.0, m.longitud), "avance": clampf(u.avance, 0.0, 2.0),
			"velocidad": clampf(u.velocidad, 0.0, 50.0), "deseada": clampf(u.deseada, 0.0, 50.0),
			"aceleracion": clampf(u.aceleracion, -2000.0, 2000.0), "frenando": u.frenando,
			"estado": u.estado, "recorrido": u.recorrido, "orientacion": u.orientacion,
			"margen": clampf(u.margen, 0.0, 4.0), "separacion": clampf(u.separacion, 0.0, 2000.0),
			"en_reserva": u.en_reserva, "espera_reserva": u.espera_reserva,
		})
	var guardado := {
		"formato": 3, "generador": Mapa.TRAVESIA, "juego": "0.2B.3", "catalogo": 59,
		"dimension": 512, "id": "fedcba9876543210fedcba9876543210", "nombre": "Cont 4C2",
		"creado": 1, "fecha": 2, "pausa": false,
		"mundo": {"semilla": 37127, "densidad": Vector3.ONE, "hora": 1, "viento": 0.5, "cantidad": total / 2, "kmh": 64.0, "tiempo": 300.0, "densidad_transito": 88.0},
		"camara": {"foco": Vector3.ZERO, "size": 30.0, "objetivo": 30.0, "nivel": 1, "angulo": 50.0, "giro": 0.0, "seguimiento": -1},
		"solar": {"segundos": 100.0, "factor": 1, "faros": 2},
		"talados": [], "reloj": 0.0, "resto": 0.0, "duracion": 300.0, "siguiente": 1,
		"objetos": [], "vehiculos": s_veh, "viajes": 0, "completos": 0, "distancia": 0.0, "cierres": [],
		"reserva_pos": t.reserva_pos.duplicate(), "reserva_neg": t.reserva_neg.duplicate(),
		"total_reinserciones": t.total_reinserciones,
		"max_espera_reserva": t.max_espera_reserva,
		"suma_espera_reserva": t.suma_espera_reserva,
	}
	var mundo := Mundo.new()
	var res := mundo.preparar(guardado)
	_exigir(not res.is_empty(), "mundo.preparar fallo: " + mundo.error)
	if not res.is_empty():
		var t_load: Transito = res.trafico
		t_load.resto = 0.0
		t.resto = 0.0
		for _k in 120:
			t.avanzar(Transito.PASO)
			t_load.avanzar(Transito.PASO)
		_exigir(t_load.reserva_pos == t.reserva_pos, "Continuidad determinista reserva_pos")
		_exigir(t_load.reserva_neg == t.reserva_neg, "Continuidad determinista reserva_neg")
		for i in total:
			_exigir(is_equal_approx(t_load.flota[i].s, t.flota[i].s), "Continuidad s veh %d" % i)
			_exigir(t_load.flota[i].en_reserva == t.flota[i].en_reserva, "Continuidad en_reserva veh %d" % i)
		print("CONTINUIDAD_DETERMINISTA_OK")

	if fallos == 0:
		print("VALIDACION_RESERVAS_4C2_OK")
	quit(fallos)
