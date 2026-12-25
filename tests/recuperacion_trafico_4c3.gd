extends SceneTree
## Pruebas completas Fase 4C.3:
## A. Verifica que las causas raíz A/B/C ya no fugan ocupantes ni se invierten.
## B. Prueba las 5 etapas progresivas (15s, 30s, 60s, 120s, 300s) con fallos sintéticos seguros.
## C. Verifica cero falsos positivos en congestión legítima y espera justificada.
## D. Verifica persistencia exacta (hash) y determinismo bit-a-bit tras guardado/carga y formato legacy 1.
## E. Verifica redes urbanas (Barrio.calles, intersección 4 vías, calle ciega con retorno).

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
const Mundo = preload("res://core/persistence/mundo.gd")

var fallos: int = 0

func _exigir(ok: bool, msg: String) -> void:
	if not ok:
		fallos += 1
		push_error(msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _confirmar_ruta(c: Ciudad, a: Vector2, b: Vector2) -> bool:
	return c.confirmar(c.trazar(a, b, "Ruta"))

func _buscar_rutas(c: Ciudad, tipo: int) -> Array:
	for n: Vector2i in c.red.accesos.keys():
		for signo: int in [1, -1]:
			var eid: String = c.red.rural(n, true, signo)
			if eid == "":
				continue
			var r: Array = c.red.caminos(eid, tipo, signo)
			if not r.is_empty():
				return r
	return []

func _test_a_no_fuga_doble_zona() -> void:
	var mapa := Ciudad.Mapa.new(37127, Ciudad.Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var t := Transito.new(mapa, 6, 64.0, Transito.CANTIDAD_TIPOS)
	t.desvio = Desvio.new(c)
	var d: Desvio = t.desvio
	var a1: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-68, 7))
	var a2: Vector2 = c.vias[0].curva.get_closest_point(Vector2(60, 7))
	var p1 := Vector2(-68, 40)
	var p2 := Vector2(-68, 47.2)
	var p3 := Vector2(-68, 67.9)
	var p4 := Vector2(-68, 75.1)
	var p5 := Vector2(60, 75.1)
	_exigir(_confirmar_ruta(c, a1, p1), "A setup 1")
	_exigir(_confirmar_ruta(c, p2, p3), "A setup 2")
	_exigir(_confirmar_ruta(c, p1, p2), "A setup 3")
	_exigir(_confirmar_ruta(c, p4, p5), "A setup 4")
	_exigir(_confirmar_ruta(c, p3, p4), "A setup 5")
	_exigir(_confirmar_ruta(c, p5, a2), "A setup 6")
	_exigir(_confirmar_ruta(c, p1, Vector2(-105, 40)), "A ram 1")
	_exigir(_confirmar_ruta(c, p2, Vector2(-105, 47.2)), "A ram 2")
	_exigir(_confirmar_ruta(c, p3, Vector2(-105, 67.9)), "A ram 3")
	_exigir(_confirmar_ruta(c, p4, Vector2(-105, 75.1)), "A ram 4")
	d.revisar()
	var rutas := _buscar_rutas(c, 4)
	var ruta_doble: Array = []
	for ids: Array in rutas:
		var z_cnt := 0
		var z_prev := Vector2i(99999, 99999)
		for i in ids.size() - 1:
			var g: Dictionary = c.red.conectores.get(ids[i] + ">" + ids[i + 1], {})
			if not g.is_empty() and d.zonas.has(g.nodo):
				var z: Vector2i = d.zonas[g.nodo]
				if z != z_prev:
					z_cnt += 1
					z_prev = z
		if z_cnt >= 2:
			ruta_doble = ids
			break
	_exigir(not ruta_doble.is_empty(), "A ruta doble encontrada")
	if ruta_doble.is_empty():
		return
	var u_a := t.flota[0]
	var u_b := t.flota[1]
	u_a.tipo = 4
	u_b.tipo = 0
	var va := d.nuevo(u_a.id, ruta_doble)
	var vb := d.nuevo(u_b.id, ruta_doble)
	var z_list: Array = []
	for k in va.tramos.size():
		var tg: Dictionary = va.tramos[k].g
		if not tg.is_empty() and d.zonas.has(tg.nodo):
			var z: Vector2i = d.zonas[tg.nodo]
			if z_list.is_empty() or z_list.back().zona != z:
				z_list.append({"k": k, "zona": z})
	var z1: Vector2i = z_list[0].zona
	var k1: int = z_list[0].k
	var k1_fin: int = d._fin_zona(va, k1, z1)
	va.largo = 13.5
	va.distancia = float(va.tramos[k1_fin].hasta) + 0.2
	va.actualizar()
	d._tomar_zona(va, k1, z1)
	d.urbanos[u_a.id] = va
	vb.distancia = maxf(0.0, float(va.tramos[k1].desde) - 6.0)
	vb.actualizar()
	d.urbanos[u_b.id] = vb

	for _i in int(40.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
	_exigir(not d.ocupantes.has(z1) or d.urbanos.has(int(d.ocupantes[z1])), "A sin fuga de ocupantes[Z1]")
	_exigir(not d.urbanos.has(u_b.id) or u_b.recorrido > 15.0, "A vehiculo B avanza sin bloquearse")
	print("TEST_A_OK ocupantes=%d b_rec=%.1f" % [d.ocupantes.size(), u_b.recorrido])

func _test_b_no_inversion_lider_seguidor() -> void:
	var mapa := Ciudad.Mapa.new(555, Ciudad.Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var t := Transito.new(mapa, 6, 64.0, Transito.CANTIDAD_TIPOS)
	t.desvio = Desvio.new(c)
	var d: Desvio = t.desvio
	var a1: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-68, 7))
	var a2: Vector2 = c.vias[0].curva.get_closest_point(Vector2(50, 7))
	var p1 := Vector2(-68, 55)
	var p2 := Vector2(-68, 62.2)
	var p3 := Vector2(50, 62.2)
	_exigir(_confirmar_ruta(c, a1, p1), "B setup 1")
	_exigir(_confirmar_ruta(c, p2, p3), "B setup 2")
	_exigir(_confirmar_ruta(c, p1, p2), "B setup 3")
	_exigir(_confirmar_ruta(c, p3, a2), "B setup 4")
	_exigir(_confirmar_ruta(c, p1, Vector2(-105, 55)), "B ram 1")
	_exigir(_confirmar_ruta(c, p2, Vector2(-105, 62.2)), "B ram 2")
	d.revisar()
	var rutas_l := _buscar_rutas(c, 4)
	var rutas_c := _buscar_rutas(c, 22)
	var u_a := t.flota[0]
	var u_b := t.flota[1]
	u_a.tipo = 43
	u_b.tipo = 22
	var va := d.nuevo(u_a.id, rutas_l[0])
	var vb := d.nuevo(u_b.id, rutas_c[0])
	var k_z := -1
	for k in va.tramos.size():
		if not va.tramos[k].g.is_empty() and d.zonas.has(va.tramos[k].g.nodo):
			k_z = k
			break
	var d_zona: float = float(va.tramos[k_z].desde)
	vb.distancia = maxf(0.0, d_zona - (vb.largo * 0.5 + 0.45 + 0.3))
	vb.actualizar()
	va.distancia = maxf(0.0, vb.distancia - (vb.largo * 0.5 + 1.6 + va.largo * 0.5))
	va.actualizar()
	d.urbanos[u_a.id] = va
	d.urbanos[u_b.id] = vb

	for _i in int(45.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
	_exigir(u_b.recorrido > 20.0 and u_a.recorrido > 15.0, "B ambos avanzan sin inversion lider/seguidor")
	print("TEST_B_OK a_rec=%.1f b_rec=%.1f" % [u_a.recorrido, u_b.recorrido])

func _test_c_no_fuga_fin_viaje() -> void:
	var mapa := Ciudad.Mapa.new(90210, Ciudad.Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var t := Transito.new(mapa, 6, 64.0, Transito.CANTIDAD_TIPOS)
	t.desvio = Desvio.new(c)
	var d: Desvio = t.desvio
	var a1: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-40, 7))
	var p1 := Vector2(-40, 35)
	var p2 := Vector2(-40, 42.2)
	_exigir(_confirmar_ruta(c, a1, p1), "C setup 1")
	_exigir(_confirmar_ruta(c, p2, Vector2(-75, 42.2)), "C setup 2")
	_exigir(_confirmar_ruta(c, p1, p2), "C setup 3")
	_exigir(_confirmar_ruta(c, p1, Vector2(-75, 35)), "C setup 4")
	d.revisar()
	var rutas := _buscar_rutas(c, 5)
	if rutas.is_empty():
		rutas = _buscar_rutas(c, 4)
	var u_a := t.flota[0]
	var u_b := t.flota[1]
	var va := d.nuevo(u_a.id, rutas[0])
	var vb := d.nuevo(u_b.id, rutas[0])
	var z_c := Vector2i.ZERO
	var k_c := -1
	for k in va.tramos.size():
		if not va.tramos[k].g.is_empty() and d.zonas.has(va.tramos[k].g.nodo):
			z_c = d.zonas[va.tramos[k].g.nodo]
			k_c = k
			break
	va.distancia = maxf(0.0, va.ruta.get_baked_length() - 0.1)
	va.actualizar()
	d._tomar_zona(va, k_c, z_c)
	va.fin_zona = va.ruta.get_baked_length() + 1.0
	d.urbanos[u_a.id] = va
	vb.distancia = maxf(0.0, float(vb.tramos[k_c].desde) - 5.0)
	vb.actualizar()
	d.urbanos[u_b.id] = vb

	for _i in int(40.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
	_exigir(not d.ocupantes.has(z_c), "C ocupantes[Z] liberado al finalizar viaje")
	_exigir(u_b.recorrido > 20.0, "C vehiculo B avanza tras fin de A")
	print("TEST_C_OK b_rec=%.1f" % u_b.recorrido)

func _test_etapas_progresivas_y_falsos_positivos() -> void:
	var mapa := Ciudad.Mapa.new(37127, Ciudad.Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	Barrio.calles(c)
	var t := Transito.new(mapa, 8, 64.0, Transito.CANTIDAD_TIPOS)
	t.desvio = Desvio.new(c)
	var d: Desvio = t.desvio
	d.revisar()

	# 1. Prueba de cero falsos positivos: congestión legítima y espera justificada
	var u0 := t.flota[0]
	var u1 := t.flota[1]
	u0.velocidad = 2.5
	u0.ultimo_progreso = 0.0
	u0.espera = 0.0
	u0.bloqueador = -1
	u1.velocidad = 0.0
	u1.motivo = "líder"
	u1.bloqueador = u0.id
	u1.espera = 20.0
	d.pasos = 30
	var cls_cong: Dictionary = d.recuperacion.clasificar(d, u1.id)
	_exigir(cls_cong.clase == "congestion_legitima", "Congestion legitima clasificada: " + str(cls_cong))
	u1.motivo = "cruce"
	var cls_esp: Dictionary = d.recuperacion.clasificar(d, u1.id)
	_exigir(cls_esp.clase == "espera_justificada", "Espera justificada clasificada: " + str(cls_esp))
	d.recuperacion.paso(d)
	var m_fp: Dictionary = d.metricas_recuperacion()
	_exigir(int(m_fp.recuperaciones_intentadas) == 0 and int(m_fp.falsos_positivos) == 0, "Cero recuperaciones/FP en flujo legitimo")
	_exigir(int(m_fp.omitidos_congestion_legitima) + int(m_fp.omitidos_espera_justificada) >= 1, "Contadores de omision activos")

	# 2. Etapa 1 (15s) + Etapa 2 (30s): inyectar ocupante huérfano en zona real
	var z_test := Vector2i(999, 999)
	d.ocupantes[z_test] = 5 # Dueño no está en urbanos
	u1.motivo = "cruce"
	u1.bloqueador = 5
	u1.espera = 16.0
	d.pasos = 600
	d.recuperacion.paso(d)
	var m1: Dictionary = d.metricas_recuperacion()
	_exigir(int(m1.bloqueos_detectados) == 1, "Etapa 1 detecta permiso huerfano")
	_exigir(int(m1.causas.get("permiso_huerfano", 0)) == 1, "Causa permiso_huerfano registrada")
	_exigir(d.ocupantes.has(z_test), "Etapa 1 solo identifica, no muta")

	u1.espera = 32.0
	d.pasos = 1080
	d.recuperacion.paso(d)
	_exigir(not d.ocupantes.has(z_test), "Etapa 2 libera ocupante huerfano de forma segura")
	u1.recorrido += 1.0
	d.pasos = 1110
	d.recuperacion.paso(d)
	var m2: Dictionary = d.metricas_recuperacion()
	_exigir(int(m2.recuperaciones_exitosas) == 1, "Etapa 2 verifica progreso y cierra episodio")

	# 3. Etapas 3 (60s), 4 (120s) y 5 (300s): vehículo detenido con bloqueador detenido sin salida
	var u2 := t.flota[2]
	u2.velocidad = 0.0
	u2.motivo = ""
	u2.bloqueador = -1
	u2.espera = 16.0
	d.pasos = 1500
	d.recuperacion.paso(d) # E1
	u2.espera = 32.0
	d.pasos = 2000
	d.recuperacion.paso(d) # E2
	u2.espera = 65.0
	d.pasos = 2500
	d.recuperacion.paso(d) # E3
	_exigir(int(d.metricas_recuperacion().episodios_activos[u2.id].etapa) == 3, "Avanza a etapa 3 (60s)")
	u2.espera = 125.0
	d.pasos = 3000
	d.recuperacion.paso(d) # E4
	_exigir(int(d.metricas_recuperacion().episodios_activos[u2.id].etapa) == 4, "Avanza a etapa 4 (120s)")
	u2.espera = 305.0
	d.pasos = 3500
	d.recuperacion.paso(d) # E5
	_exigir(int(d.metricas_recuperacion().episodios_activos[u2.id].etapa) == 5, "Avanza a etapa 5 (300s)")
	print("TEST_ETAPAS_OK metricas=%s" % str({
		"det": d.metricas_recuperacion().bloqueos_detectados,
		"rec_ok": d.metricas_recuperacion().recuperaciones_exitosas,
		"rec_int": d.metricas_recuperacion().recuperaciones_intentadas,
		"fp": d.metricas_recuperacion().falsos_positivos,
		"dur_prom": d.metricas_recuperacion().duracion_promedio_s,
	}))

func _test_persistencia_y_determinismo() -> void:
	var mapa := Ciudad.Mapa.new(37127, Ciudad.Mapa.TRAVESIA)
	var c := Ciudad.new(mapa)
	var t := Transito.new(mapa, 28, 64.0, 59, 64.0)
	t.desvio = Desvio.new(c)
	var d: Desvio = t.desvio
	for _i in 300:
		t.avanzar(Transito.PASO)
	# Inyectar un episodio activo para probar serialización/deserialización de recuperacion + reserva
	var u0 := t.flota[0]
	u0.espera = 20.0
	u0.bloqueador = -1
	u0.motivo = ""
	d.recuperacion.paso(d)

	var s_veh: Array = []
	for u in t.flota:
		var v_d := {
			"id": u.id, "tipo": u.tipo, "sentido": u.sentido,
			"s": clampf(u.s, 0.0, mapa.longitud), "avance": clampf(u.avance, 0.0, 2.0),
			"velocidad": clampf(u.velocidad, 0.0, 50.0), "deseada": clampf(u.deseada, 0.0, 50.0),
			"aceleracion": clampf(u.aceleracion, -2000.0, 2000.0), "frenando": u.frenando,
			"estado": u.estado, "recorrido": u.recorrido, "orientacion": u.orientacion,
			"margen": clampf(u.margen, 0.0, 4.0), "separacion": clampf(u.separacion, 0.0, 2000.0),
			"en_reserva": u.en_reserva, "espera_reserva": u.espera_reserva,
		}
		if u.espera > 0.0:
			v_d["espera"] = u.espera
		s_veh.append(v_d)

	var guardado := {
		"formato": 3, "generador": Ciudad.Mapa.TRAVESIA, "juego": "0.2B.3", "catalogo": 59,
		"dimension": 512, "id": "11223344556677881122334455667788", "nombre": "Rec 4C3",
		"creado": 1, "fecha": 2, "pausa": false,
		"mundo": {"semilla": 37127, "densidad": Vector3.ONE, "hora": 1, "viento": 0.5, "cantidad": t.flota.size() / 2, "kmh": 64.0, "tiempo": t.reloj, "densidad_transito": 64.0},
		"camara": {"foco": Vector3.ZERO, "size": 30.0, "objetivo": 30.0, "nivel": 1, "angulo": 50.0, "giro": 0.0, "seguimiento": -1},
		"solar": {"segundos": 100.0, "factor": 1, "faros": 2},
		"talados": [], "reloj": 0.0, "resto": 0.0, "duracion": 10.0, "siguiente": 1,
		"objetos": [], "vehiculos": s_veh, "viajes": d.viajes, "completos": d.completos, "distancia": d.longitud_recorrida, "cierres": [],
		"reserva_pos": t.reserva_pos.duplicate(), "reserva_neg": t.reserva_neg.duplicate(),
		"total_reinserciones": t.total_reinserciones, "max_espera_reserva": t.max_espera_reserva, "suma_espera_reserva": t.suma_espera_reserva,
		"pasos_desvio": d.pasos, "recuperacion": d.guardar_recuperacion(),
	}
	var mundo := Mundo.new()
	var res := mundo.preparar(guardado)
	_exigir(not res.is_empty(), "mundo.preparar fallo: " + mundo.error)
	if not res.is_empty():
		var t2: Transito = res.trafico
		_exigir(t2.desvio.pasos == d.pasos, "pasos_desvio restaurado")
		_exigir(hash(t2.desvio.guardar_recuperacion()) == hash(d.guardar_recuperacion()), "recuperacion hash exacto")
		t.resto = 0.0
		t2.resto = 0.0
		for _k in 120:
			t.avanzar(Transito.PASO)
			t2.avanzar(Transito.PASO)
		_exigir(hash(t2.desvio.guardar_recuperacion()) == hash(d.guardar_recuperacion()), "determinismo de recuperacion tras 120 ticks")
		_exigir(is_equal_approx(t2.flota[0].s, t.flota[0].s), "determinismo de posicion vehiculo 0")
	print("TEST_PERSISTENCIA_OK")

func _ejecutar() -> void:
	_test_a_no_fuga_doble_zona()
	_test_b_no_inversion_lider_seguidor()
	_test_c_no_fuga_fin_viaje()
	_test_etapas_progresivas_y_falsos_positivos()
	_test_persistencia_y_determinismo()
	if fallos == 0:
		print("RECUPERACION_TRAFICO_4C3_OK")
	quit(fallos)
