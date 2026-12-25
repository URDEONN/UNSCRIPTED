extends SceneTree
## Matriz de validación 600 s por semilla (Fase 4C.3).
## Uso: godot --headless --path . --script res://tests/matriz_600s_4c3.gd -- --semilla=37127 [--etiqueta=BEFORE]
## Densidades: 32, 64, 88, 96 y 200 en TRAVESIA con red urbana (Barrio.calles + intersecciones + calle ciega).

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")

var fallos: int = 0

func _exigir(ok: bool, msg: String) -> void:
	if not ok:
		fallos += 1
		push_error(msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _construir_red_urbana(c: Ciudad) -> void:
	# Construir bucle urbano + intersección 4 vías + calle ciega conectado a la vía principal en cualquier semilla.
	var m: Ciudad.Mapa = c.mapa
	var s1: float = m.longitud * 0.35
	var s2: float = m.longitud * 0.62
	var p_a := m.eje(s1)
	var p_b := m.eje(s2)
	var d_a := (m.eje(s1 + 2.0) - p_a).normalized()
	var n_a := Vector2(-d_a.z, d_a.x).normalized()
	for lado: float in [1.0, -1.0]:
		var n := n_a * lado
		var a1: Vector2 = c.vias[0].curva.get_closest_point(Vector2(p_a.x, p_a.z) + n * 4.0)
		var a2: Vector2 = c.vias[0].curva.get_closest_point(Vector2(p_b.x, p_b.z) + n * 4.0)
		var mid1 := a1 + n * 50.0
		var mid2 := a2 + n * 50.0
		if absf(mid1.x) > 220.0 or absf(mid1.y) > 220.0 or absf(mid2.x) > 220.0 or absf(mid2.y) > 220.0:
			continue
		var v1 := c.trazar(a1, mid1, "Calle")
		if not c.confirmar(v1):
			continue
		var v2 := c.trazar(a2, mid2, "Calle")
		if not c.confirmar(v2):
			continue
		var v3 := c.trazar(mid1, mid2, "Calle")
		if not c.confirmar(v3):
			continue
		var centro_m := (mid1 + mid2) * 0.5
		var ram_out := centro_m + n * 35.0
		var ram_in := centro_m - n * 24.0
		if absf(ram_out.x) < 235.0 and absf(ram_out.y) < 235.0:
			c.confirmar(c.trazar(centro_m, ram_out, "Calle"))
		if absf(ram_in.x) < 235.0 and absf(ram_in.y) < 235.0:
			c.confirmar(c.trazar(centro_m, ram_in, "Calle"))
		return

func _ejecutar() -> void:
	var semilla := 37127
	var etiqueta := "RUN"
	var duracion_s := 600.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--semilla="):
			semilla = int(arg.substr(10))
		elif arg.begins_with("--etiqueta="):
			etiqueta = arg.substr(11)
		elif arg.begins_with("--duracion="):
			duracion_s = float(arg.substr(11))

	var densidades: Array[float] = [32.0, 64.0, 88.0, 96.0, 200.0]
	var pasos := int(duracion_s / Transito.PASO)

	for dens: float in densidades:
		var m := Ciudad.Mapa.new(semilla, Ciudad.Mapa.TRAVESIA)
		var c := Ciudad.new(m)
		_construir_red_urbana(c)
		var t := Transito.new(m, 28, 64.0, 59, dens)
		t.desvio = Desvio.new(c)
		var d: Desvio = t.desvio
		var total_ini := t.flota.size()
		var prev_pos: Array[Vector2] = []
		prev_pos.resize(total_ini)
		var prev_urb: Array[bool] = []
		prev_urb.resize(total_ini)
		for u in t.flota:
			prev_pos[u.id] = Vector2(u.s, 0.0)
			prev_urb[u.id] = false

		var tiempos_us: Array[int] = []
		tiempos_us.resize(pasos)
		var max_espera_obs := 0.0
		var saltos := 0

		for k in pasos:
			var t0 := Time.get_ticks_usec()
			t.avanzar(Transito.PASO)
			tiempos_us[k] = Time.get_ticks_usec() - t0
			if k % 30 == 0:
				for u in t.flota:
					if not u.en_reserva:
						max_espera_obs = maxf(max_espera_obs, u.espera)

		tiempos_us.sort()
		var p95_ms := float(tiempos_us[mini(tiempos_us.size() - 1, int(float(tiempos_us.size()) * 0.95))]) * 0.001
		var avg_us := 0.0
		for us: int in tiempos_us:
			avg_us += float(us)
		var avg_ms := (avg_us / maxf(1.0, float(tiempos_us.size()))) * 0.001

		var met_r: Dictionary = t.metricas_reserva()
		var detenidos_act := 0
		var det_30 := 0
		for u in t.flota:
			if not u.en_reserva:
				if u.velocidad < 0.1:
					detenidos_act += 1
				if u.espera >= 30.0:
					det_30 += 1

		var conservado := (int(met_r.activos) + int(met_r.en_reserva)) == total_ini
		_exigir(conservado, "Conservación rota %s sem=%d dens=%.0f" % [etiqueta, semilla, dens])
		_exigir(d.completos > 0 or d.viajes == 0 or dens >= 88.0, "Sin viajes completados %s sem=%d dens=%.0f" % [etiqueta, semilla, dens])

		var rec_info := ""
		if d.has_method("metricas_recuperacion"):
			var mr: Dictionary = d.metricas_recuperacion()
			rec_info = " det=%d rec_ok=%d rec_int=%d fp=%d om_cong=%d om_esp=%d irrec=%d" % [
				int(mr.bloqueos_detectados), int(mr.recuperaciones_exitosas),
				int(mr.recuperaciones_intentadas), int(mr.falsos_positivos),
				int(mr.omitidos_congestion_legitima), int(mr.omitidos_espera_justificada),
				int(mr.bloqueos_irrecuperables)
			]
		print("%s sem=%d dens=%.0f tot=%d act=%d res=%d vias=%d acc=%d urb=%d vj=%d cmp=%d d_act=%d d30=%d esp_max=%.1f bloq=%d rec=%d avg_ms=%.3f p95_ms=%.3f%s" % [
			etiqueta, semilla, dens, total_ini, int(met_r.activos), int(met_r.en_reserva),
			c.vias.size(), c.red.accesos.size(), d.urbanos.size(), d.viajes, d.completos,
			detenidos_act, det_30, max_espera_obs, d.bloqueos, d.recuperaciones, avg_ms, p95_ms, rec_info
		])

	if fallos == 0:
		print("MATRIZ_4C3_OK %s sem=%d" % [etiqueta, semilla])
	quit(fallos)
