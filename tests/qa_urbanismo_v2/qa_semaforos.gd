extends RefCounted
## QA07 — Semaforos: un vehiculo detenido ante rojo no debe bloquear la prioridad
## de otro acceso. Se miden cruces por fase, ingresos prohibidos, esperas
## injustificadas y cruces despejados.

const Base = preload("res://tests/qa_urbanismo_v2/base.gd")
const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")

func correr(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 31, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	var b := Base.barrio_3_manzanas(c, 2)
	# Semaforizar una interseccion real del barrio (brazo este x int1).
	var nodo := _buscar_nodo(c, Vector2(42, b.y_base - 74))
	if nodo.x == -9999:
		ctx.anotar("QA07", "BLOQUEADO", "cruce semaforizado", "nodo cercano a (42, yb-74)", "no encontrado")
		return
	c.configurar_cruce(nodo, {tipo = "semaforo", ciclo = 37.0, fase_offset = 0.0})
	var NODO := nodo
	var t = Base.transito_con_desvio(mapa, c, 12)
	var d = t.desvio
	var mon := Base.MonitorChoques.new()
	var ctl := ControlTrafico.new()
	var ticks := 12000
	var entradas := {verde = 0, amarillo = 0, rojo = 0}
	var prev_indice := {}
	var espera_verde_actual := {}
	var espera_verde_max := 0
	var verde_detenido_ticks := 0
	var rojo_dentro_ticks := 0
	var bloqueo_ticks := 0
	var primer_bloqueo := {}
	var ocupacion_max := 0
	var ocup_run := 0
	for i in ticks:
		t.avanzar(Base.PASO, fposmod(7.0 + float(i) * Base.PASO / 3600.0, 24.0))
		mon.registrar(t, mapa, i)
		var tiempo_sim: float = float(d.pasos) / 30.0
		var en_caja := 0
		for v in d.urbanos.values():
			if v.detenido or v.fase_est != "":
				continue
			var u = t.flota[v.coche]
			var j: int = v.siguiente_giro()
			var nodo_actual := Vector2i(-9999, -9999)
			var luz := ""
			var dentro := false
			if j < v.tramos.size() and not v.tramos[j].g.is_empty():
				var g: Dictionary = v.tramos[j].g
				nodo_actual = g.nodo
				if c.controles_cruce.has(nodo_actual):
					var c_prev: Dictionary = v.tramos[j - 1] if j > 0 else {}
					luz = ctl.estado_luz(c, nodo_actual,
						str(c_prev.get("id", "")), tiempo_sim)
					var parada: float = v.largo * 0.5 + 0.45
					var d_linea: float = v.tramos[j].desde - v.distancia - parada
					dentro = d_linea < 0.0
				if v.punto.distance_to(Vector2(nodo_actual)) < 7.0:
					en_caja += 1
				# Evento de entrada al conector: luz vigente en ese instante.
				var ant: int = int(prev_indice.get(v.coche, -1))
				if ant >= 0 and ant < j and v.indice == j and nodo_actual == NODO:
					entradas[luz if luz != "" else "?"] = int(entradas.get(luz if luz != "" else "?", 0)) + 1
				# Espera con verde: detenido sin motivo de cola ni cruce.
				if nodo_actual == NODO and luz == "verde" and u.velocidad < 0.15 \
						and u.motivo not in ["líder", "cruce", "incorporación"]:
					verde_detenido_ticks += 1
					var seq: int = int(espera_verde_actual.get(v.coche, 0)) + 1
					espera_verde_actual[v.coche] = seq
					espera_verde_max = maxi(espera_verde_max, seq)
				else:
					espera_verde_actual[v.coche] = 0
				# Rojo dentro del cruce: solo cuenta si acaba de entrar (evento).
				if nodo_actual == NODO and luz == "rojo" and dentro:
					rojo_dentro_ticks += 1
			# Deteccion del bloqueo reportado: vehiculo detenido ante rojo
			# dentro o junto a la caja del cruce mientras otro acceso en verde espera.
				if nodo_actual == NODO and luz == "rojo" and u.velocidad < 0.2 \
						and v.punto.distance_to(Vector2(nodo_actual)) < 7.5:
					for w in d.urbanos.values():
						if w == v or w.detenido or w.fase_est != "":
							continue
						var jw: int = w.siguiente_giro()
						if jw >= w.tramos.size() or w.tramos[jw].g.is_empty():
							continue
						if w.tramos[jw].g.nodo != NODO:
							continue
						var cw: Dictionary = w.tramos[jw - 1] if jw > 0 else {}
						var luz_w := ctl.estado_luz(c, NODO,
							str(cw.get("id", "")), tiempo_sim)
						if luz_w != "verde":
							continue
						var uw = t.flota[w.coche]
						var espera_w: float = w.espera + (5.0 if uw.velocidad < 0.15 else 0.0)
						if uw.bloqueador == v.coche or espera_w > 2.0 or uw.velocidad < 0.15:
							bloqueo_ticks += 1
							if primer_bloqueo.is_empty():
								primer_bloqueo = {tick = i, rojo = v.coche, verde = w.coche,
									p_rojo = v.punto, p_verde = w.punto, fase_v = str(w.fase_est),
									fase_r = str(v.fase_est)}
							break
			prev_indice[v.coche] = v.indice
		if en_caja > 0:
			ocup_run += 1
			ocupacion_max = maxi(ocupacion_max, en_caja)
		else:
			ocup_run = 0
	var entradas_rojo: int = int(entradas.get("rojo", 0))
	var estado := "PASS"
	var motivos_fallo: Array[String] = []
	if entradas_rojo > 0:
		motivos_fallo.append("%d entradas en rojo" % entradas_rojo)
	if bloqueo_ticks > 0:
		motivos_fallo.append("%d ticks de bloqueo prioridad" % bloqueo_ticks)
	if espera_verde_max > 900:
		motivos_fallo.append("espera verde max %d ticks" % espera_verde_max)
	if mon.total > 0:
		motivos_fallo.append("%d conflictos OBB" % mon.total)
	if not motivos_fallo.is_empty():
		estado = "FAIL"
	var obs := "entradas=%s entradas_rojo=%d verde_det_ticks=%d espera_verde_max=%d bloqueo_ticks=%d ocup_max=%d conflictos=%d" % [
		str(entradas), entradas_rojo, verde_detenido_ticks, espera_verde_max,
		bloqueo_ticks, ocupacion_max, mon.total]
	var ev := ""
	if not primer_bloqueo.is_empty():
		ev = "primer_bloqueo=%s" % str(primer_bloqueo)
	elif mon.total > 0:
		ev = mon.resumen()
	ctx.anotar("QA07", estado, "cruce semaforizado %s, %d veh, %d ticks, ciclo 37s" % [str(NODO), t.flota.size(), ticks],
		"Sin ingresos en rojo; vehiculo detenido ante rojo no bloquea acceso con verde; sin esperas injustificadas >30s; cruces despejados",
		obs, ev)


static func _buscar_nodo(c, objetivo: Vector2) -> Vector2i:
	var mejor := Vector2i(-9999, -9999)
	var mejor_d := 6.0
	for k: Vector2i in c.nodos:
		var d := Vector2(k).distance_to(objetivo)
		if d < mejor_d:
			mejor = k
			mejor_d = d
	return mejor
