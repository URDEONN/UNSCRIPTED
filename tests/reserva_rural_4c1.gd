extends SceneTree
## Pruebas Fase 4C.1: Reserva externa FIFO por sentido sin barrios.
## Matriz: semillas [37127, 555, 90210] x densidades [32, 48, 64, 88, 96, 200] durante 600s simulados.
## Verifica progreso sostenido, conservación de flota, reinserción segura y persistencia con reservas activas.

const Mapa = preload("res://world/generation/comarca.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Mundo = preload("res://core/persistence/mundo.gd")

var fallos: int = 0

func _exigir(ok: bool, msg: String) -> void:
	if not ok:
		fallos += 1
		push_error(msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var semillas := [37127, 555, 90210]
	var densidades := [32.0, 48.0, 64.0, 88.0, 96.0, 200.0]
	var pasos_600s := int(600.0 / Transito.PASO)
	var probado_persistencia := false

	for sem: int in semillas:
		for dens: float in densidades:
			var m := Mapa.new(sem, Mapa.TRAVESIA)
			var t := Transito.new(m, 28, 64.0, 59, dens)
			var total_inicial := t.flota.size()
			for _i in pasos_600s:
				t.avanzar(Transito.PASO)
			var met: Dictionary = t.metricas_reserva()
			var detenidos := 0
			for v in t.flota:
				if not v.en_reserva and v.velocidad < 0.1:
					detenidos += 1
			var rec_max := 0.0
			for v in t.flota:
				rec_max = maxf(rec_max, v.recorrido)
			_exigir(int(met.activos) + int(met.en_reserva) == total_inicial, "Conservación de flota rota sem=%d dens=%.0f" % [sem, dens])
			_exigir(int(met.total_reinserciones) > 0, "Sin reinserciones tras 600s sem=%d dens=%.0f" % [sem, dens])
			_exigir(int(met.activos) > 0, "Sin vehículos activos sem=%d dens=%.0f" % [sem, dens])
			_exigir(detenidos < int(met.activos), "Bloqueo total sem=%d dens=%.0f det=%d act=%d" % [sem, dens, detenidos, int(met.activos)])
			print("AFTER sem=%d dens=%.0f tot=%d act=%d res=%d det=%d reins=%d esp_max=%.1f rec_max=%.0f" % [
				sem, dens, total_inicial, int(met.activos), int(met.en_reserva), detenidos, int(met.total_reinserciones), float(met.espera_max), rec_max
			])

			# Verificar guardado/carga durante reservas activas (una vez)
			if not probado_persistencia and int(met.en_reserva) > 0:
				probado_persistencia = true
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
					"dimension": 512, "id": "abcdef0123456789abcdef0123456789", "nombre": "Reserva 4C1",
					"creado": 1, "fecha": 2, "pausa": false,
					"mundo": {"semilla": sem, "densidad": Vector3.ONE, "hora": 1, "viento": 0.5, "cantidad": total_inicial / 2, "kmh": 64.0, "tiempo": 600.0, "densidad_transito": dens},
					"camara": {"foco": Vector3.ZERO, "size": 30.0, "objetivo": 30.0, "nivel": 1, "angulo": 50.0, "giro": 0.0, "seguimiento": -1},
					"solar": {"segundos": 100.0, "factor": 1, "faros": 2},
					"talados": [], "reloj": 0.0, "resto": 0.0, "duracion": 600.0, "siguiente": 1,
					"objetos": [], "vehiculos": s_veh, "viajes": 0, "completos": 0, "distancia": 0.0, "cierres": [],
					"reserva_pos": t.reserva_pos.duplicate(), "reserva_neg": t.reserva_neg.duplicate(),
					"total_reinserciones": t.total_reinserciones,
					"max_espera_reserva": t.max_espera_reserva,
					"suma_espera_reserva": t.suma_espera_reserva,
				}
				var mundo := Mundo.new()
				var res := mundo.preparar(guardado)
				_exigir(not res.is_empty(), "mundo.preparar fallo con reservas activas: " + mundo.error)
				if not res.is_empty():
					var t2: Transito = res.trafico
					_exigir(t2.reserva_pos == t.reserva_pos, "reserva_pos restaurada exacta")
					_exigir(t2.reserva_neg == t.reserva_neg, "reserva_neg restaurada exacta")
					_exigir(t2.total_reinserciones == t.total_reinserciones, "total_reinserciones restaurado exacto")
					_exigir(t2.esta_en_reserva(t.reserva_pos[0] if not t.reserva_pos.is_empty() else t.reserva_neg[0]), "esta_en_reserva() true tras carga")
					print("PERSISTENCIA_RESERVA_OK pos=%d neg=%d" % [t2.reserva_pos.size(), t2.reserva_neg.size()])

	_exigir(probado_persistencia, "No se presentó ninguna reserva en la matriz para probar persistencia")
	if fallos == 0:
		print("RESERVA_RURAL_4C1_OK")
	quit(fallos)
