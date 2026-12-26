extends RefCounted
## Recuperación inteligente y progresiva de bloqueos vehiculares (Fase 4C.3).
## Totalmente determinista (basada en pasos simulados), sin teletransportes,
## sin desapariciones ni liberación insegura de cruces.

const PASO := 1.0 / 30.0
const MAX_SALTOS := 24
const MAX_DURACIONES := 512

const CONFIG_DEFECTO := {
	"t_identificar": 15.0,
	"t_verificar": 30.0,
	"t_recalcular": 60.0,
	"t_dependencias": 120.0,
	"t_profunda": 300.0,
	"enfriamiento_etapa": 15.0,
	"max_intentos_etapa": 3,
	"progreso_minimo": 0.5,
	"ventana_movimiento_s": 8.0,
}

var cfg: Dictionary = CONFIG_DEFECTO.duplicate()
# Episodios activos: id_vehiculo -> {etapa, paso_inicio, ultimo_paso_accion, intentos_etapa, causa, clase, verificando_recorrido, nodo_x, nodo_y, tiene_nodo}
var episodios: Dictionary = {}
# Métricas observables para el panel de diagnóstico y pruebas
var bloqueos_detectados: int = 0
var bloqueos_irrecuperables: int = 0
var recuperaciones_intentadas: int = 0
var recuperaciones_exitosas: int = 0
var falsos_positivos: int = 0
var omitidos_congestion_legitima: int = 0
var omitidos_espera_justificada: int = 0
var causas: Dictionary = {}
var recuperaciones_por_etapa: Dictionary = {"1": 0, "2": 0, "3": 0, "4": 0, "5": 0}
var duraciones: Array[float] = []


func configurar(overrides: Dictionary = {}) -> Dictionary:
	for k: Variant in overrides.keys():
		var clave: String = str(k)
		if not cfg.has(clave):
			continue
		if clave == "max_intentos_etapa":
			cfg[clave] = maxi(1, int(overrides[k]))
		else:
			cfg[clave] = maxf(0.1, float(overrides[k]))
	return cfg.duplicate()


func _clave_causa(causa: String) -> void:
	causas[causa] = int(causas.get(causa, 0)) + 1


func _en_zona_activa(desvio: RefCounted, id: int) -> bool:
	for z: Vector2i in desvio.ocupantes:
		if int(desvio.ocupantes[z]) == id:
			return true
	return false


func _es_permiso_prematuro(desvio: RefCounted, v: RefCounted) -> bool:
	if v == null or v.detenido or not v.retenido:
		return false
	var tramo: Dictionary = v.tramos[v.indice]
	if not tramo.g.is_empty():
		return false
	var j: int = v.siguiente_giro()
	if j >= v.tramos.size():
		return false
	var dist_al_cruce: float = float(v.tramos[j].desde) - float(v.distancia)
	return dist_al_cruce > 0.35


func _nodo_relevante(desvio: RefCounted, id: int) -> Dictionary:
	if desvio.urbanos.has(id):
		var v: RefCounted = desvio.urbanos[id]
		if not v.detenido:
			var j: int = v.siguiente_giro()
			if j < v.tramos.size():
				var g: Dictionary = v.tramos[j].g
				if not g.is_empty():
					var n: Vector2i = g.nodo
					return {"ok": true, "nodo": n}
	return {"ok": false, "nodo": Vector2i.ZERO}


func _esta_moviendose(u: RefCounted, reloj: float, ventana: float, t_id: float) -> bool:
	if float(u.velocidad) >= 0.5:
		return true
	if reloj - float(u.ultimo_progreso) < ventana and float(u.espera) < t_id:
		return true
	return false


## Clasifica el estado de espera de un vehículo distinguiendo congestión legítima,
## espera justificada, reserva externa, aislamiento sin ruta y bloqueo lógico.
func clasificar(desvio: RefCounted, id: int) -> Dictionary:
	var flota: Array = desvio.flota
	if id < 0 or id >= flota.size():
		return {"clase": "espera_justificada", "causa": "id_invalido", "cabeza": -1, "cadena": [], "en_ciclo": false}
	var u: RefCounted = flota[id]
	if bool(u.en_reserva):
		return {"clase": "reserva_externa", "causa": "en_reserva", "cabeza": id, "cadena": [id], "en_ciclo": false}
	var v: RefCounted = desvio.urbanos.get(id, null)
	if v != null and str(v.fase_est) != "":
		return {"clase": "espera_justificada", "causa": "estacionado_o_maniobra", "cabeza": id, "cadena": [id], "en_ciclo": false}
	if str(u.motivo) in ["semáforo", "PARE", "paradero"]:
		return {"clase": "espera_justificada", "causa": str(u.motivo), "cabeza": id, "cadena": [id], "en_ciclo": false}
	if (v != null and bool(v.detenido)) or str(u.estado) == "sin ruta":
		return {"clase": "sin_ruta_aislado", "causa": "sin_ruta", "cabeza": id, "cadena": [id], "en_ciclo": false}

	var t_id: float = float(cfg.t_identificar)
	var ventana: float = float(cfg.ventana_movimiento_s)
	var reloj: float = float(desvio.pasos) * PASO

	# 1. Bloqueos lógicos directos del propio vehículo
	if v != null and not v.vigente(desvio.ciudad.red):
		return {"clase": "bloqueo_logico", "causa": "ruta_desactualizada", "cabeza": id, "cadena": [id], "en_ciclo": false}
	if v != null and _es_permiso_prematuro(desvio, v) and str(u.motivo) == "líder" and float(u.espera) >= t_id:
		return {"clase": "bloqueo_logico", "causa": "permiso_prematuro", "cabeza": id, "cadena": [id], "en_ciclo": false}
	if int(u.bloqueador) < 0 and float(u.espera) >= t_id:
		return {"clase": "bloqueo_logico", "causa": "sin_bloqueador", "cabeza": id, "cadena": [id], "en_ciclo": false}

	# 2. Verificar bloqueador fantasma o permiso huérfano en zona compartida
	var bloq_id: int = int(u.bloqueador)
	if bloq_id >= 0:
		if bloq_id >= flota.size():
			return {"clase": "bloqueo_logico", "causa": "bloqueador_fantasma", "cabeza": id, "cadena": [id, bloq_id], "en_ciclo": false}
		var b: RefCounted = flota[bloq_id]
		if bool(b.en_reserva):
			return {"clase": "bloqueo_logico", "causa": "bloqueador_en_reserva", "cabeza": id, "cadena": [id, bloq_id], "en_ciclo": false}
		if str(u.motivo) == "cruce" and _en_zona_activa(desvio, bloq_id):
			if not desvio.urbanos.has(bloq_id):
				return {"clase": "bloqueo_logico", "causa": "permiso_huerfano", "cabeza": id, "cadena": [id, bloq_id], "en_ciclo": false}
			var vb: RefCounted = desvio.urbanos[bloq_id]
			if bool(vb.detenido):
				return {"clase": "bloqueo_logico", "causa": "permiso_huerfano", "cabeza": id, "cadena": [id, bloq_id], "en_ciclo": false}
			var activo_en_zona := false
			for e: Dictionary in vb.zonas_ocupadas:
				if float(vb.distancia) < float(e.fin):
					activo_en_zona = true
					break
			if not activo_en_zona:
				return {"clase": "bloqueo_logico", "causa": "permiso_huerfano", "cabeza": id, "cadena": [id, bloq_id], "en_ciclo": false}

	# 3. Seguir cadena de dependencias hasta cabeza o ciclo
	var cadena: Array[int] = []
	var vistos := {}
	var actual: int = id
	var en_ciclo := false
	while actual >= 0 and actual < flota.size() and cadena.size() < MAX_SALTOS:
		if vistos.has(actual):
			en_ciclo = true
			break
		vistos[actual] = true
		cadena.append(actual)
		var ua: RefCounted = flota[actual]
		if bool(ua.en_reserva):
			return {"clase": "bloqueo_logico", "causa": "bloqueador_en_reserva", "cabeza": id, "cadena": cadena, "en_ciclo": false}
		var sig: int = int(ua.bloqueador)
		if sig < 0:
			break
		actual = sig

	if en_ciclo:
		var todos_detenidos := true
		var idx_inicio: int = cadena.find(actual)
		if idx_inicio < 0:
			idx_inicio = 0
		for ci in range(idx_inicio, cadena.size()):
			if float(flota[cadena[ci]].espera) < 3.0:
				todos_detenidos = false
				break
		if todos_detenidos:
			return {"clase": "bloqueo_logico", "causa": "ciclo_dependencia", "cabeza": id, "cadena": cadena, "en_ciclo": true}

	var cabeza_id: int = cadena.back() if not cadena.is_empty() else id
	var cabeza: RefCounted = flota[cabeza_id]
	var motivo: String = str(u.motivo)

	# 4. Distinguir flujo legítimo (congestión / espera justificada) de bloqueo real
	if motivo in ["cruce", "acceso", "incorporación"] and bloq_id >= 0 and bloq_id < flota.size():
		var directo: RefCounted = flota[bloq_id]
		if _esta_moviendose(directo, reloj, ventana, t_id) or float(directo.espera) < t_id:
			return {"clase": "espera_justificada", "causa": "ceda_flujo_activo", "cabeza": cabeza_id, "cadena": cadena, "en_ciclo": false}

	if _esta_moviendose(cabeza, reloj, ventana, t_id) or float(cabeza.espera) < t_id:
		if motivo in ["cruce", "acceso", "incorporación"]:
			return {"clase": "espera_justificada", "causa": "espera_cruce", "cabeza": cabeza_id, "cadena": cadena, "en_ciclo": false}
		return {"clase": "congestion_legitima", "causa": "cola_en_movimiento", "cabeza": cabeza_id, "cadena": cadena, "en_ciclo": false}

	if cabeza_id == id:
		return {"clase": "bloqueo_logico", "causa": "cabeza_bloqueada", "cabeza": id, "cadena": cadena, "en_ciclo": false}

	return {"clase": "espera_justificada", "causa": "cola_tras_bloqueo", "cabeza": cabeza_id, "cadena": cadena, "en_ciclo": false}


func _registrar_duracion(pasos_actuales: int, paso_inicio: int) -> void:
	var dt_s: float = maxf(0.0, float(pasos_actuales - paso_inicio) * PASO)
	duraciones.append(dt_s)
	if duraciones.size() > MAX_DURACIONES:
		duraciones.pop_front()


func _etapa_objetivo(espera: float) -> int:
	if espera >= float(cfg.t_profunda):
		return 5
	if espera >= float(cfg.t_dependencias):
		return 4
	if espera >= float(cfg.t_recalcular):
		return 3
	if espera >= float(cfg.t_verificar):
		return 2
	if espera >= float(cfg.t_identificar):
		return 1
	return 0


func _aplicar_etapa(desvio: RefCounted, id: int, etapa: int, info: Dictionary, ep: Dictionary) -> bool:
	var u: RefCounted = desvio.flota[id]
	var v: RefCounted = desvio.urbanos.get(id, null)
	var cambio := false
	var accion := ""
	var causa: String = str(info.causa)

	# Guard contra falsos positivos: si la cabeza ya se está moviendo normalmente sin falla lógica, abortar.
	var es_falla_estructural: bool = causa in ["permiso_huerfano", "bloqueador_fantasma", "bloqueador_en_reserva", "ruta_desactualizada", "permiso_prematuro", "ciclo_dependencia"]
	if etapa >= 2 and not es_falla_estructural:
		var cab_id: int = int(info.cabeza)
		if cab_id >= 0 and cab_id < desvio.flota.size():
			var cab: RefCounted = desvio.flota[cab_id]
			if float(cab.velocidad) >= 0.8 and float(u.espera) < float(cfg.t_recalcular):
				falsos_positivos += 1
				return false

	match etapa:
		1:
			accion = "identificar_motivo"
			desvio._registrar(id, causa, accion, "observando")
			return true
		2:
			accion = "verificar_obstaculos_permisos"
			recuperaciones_intentadas += 1
			# A. Liberar cualquier zona ocupada por dueño fantasma / finalizado / fuera de zona
			for z: Vector2i in desvio.ocupantes.keys():
				if desvio.liberar_ocupante_seguro(z):
					cambio = true
			# B. Revocar permiso prematuro retenido detrás de un líder
			if v != null and desvio.revocar_permiso_prematuro(v):
				cambio = true
			# C. Si el bloqueador también es seguidor con permiso prematuro, sanearlo
			var b_id: int = int(u.bloqueador)
			if b_id >= 0 and desvio.urbanos.has(b_id):
				if desvio.revocar_permiso_prematuro(desvio.urbanos[b_id]):
					cambio = true
			# D. Limpiar bloqueador apuntando a vehículo en reserva o fuera de rango
			if b_id >= 0 and (b_id >= desvio.flota.size() or bool(desvio.flota[b_id].en_reserva)):
				u.bloqueador = -1
				u.motivo = ""
				cambio = true
			# E. Limpiar suspensiones expiradas o no comprometidas
			if desvio.suspendidos.has(id) and int(desvio.suspendidos[id]) <= desvio.pasos:
				desvio.suspendidos.erase(id)
				cambio = true
			if v != null and not v.vigente(desvio.ciudad.red):
				cambio = desvio.recalcular_ruta_segura(v, true, false) or cambio
			desvio._registrar(id, causa, accion, "saneado" if cambio else "sin_cambios")
		3:
			accion = "recalcular_ruta_conservando_destino"
			recuperaciones_intentadas += 1
			if v != null and not v.detenido:
				cambio = desvio.recalcular_ruta_segura(v, true, true)
			elif int(u.bloqueador) < 0:
				desvio._arbitrar()
				cambio = true
			desvio._registrar(id, causa, accion, "ruta_nueva" if cambio else "sin_alternativa")
		4:
			accion = "reconstruir_dependencias_locales"
			recuperaciones_intentadas += 1
			var info_n: Dictionary = _nodo_relevante(desvio, id)
			var nodo: Vector2i = info_n.nodo if bool(info_n.ok) else Vector2i(roundi(u.orientacion.x), roundi(u.orientacion.z))
			if bool(ep.tiene_nodo):
				nodo = Vector2i(int(ep.nodo_x), int(ep.nodo_y))
			if bool(info_n.ok) or bool(ep.tiene_nodo):
				var tocados: int = desvio.reconstruir_dependencias_locales(nodo)
				cambio = tocados > 0
			# Romper ciclo local sobre vehículos NO comprometidos físicamente dentro del cruce
			if bool(info.en_ciclo):
				for cid: int in info.cadena:
					if cid != id and desvio.urbanos.has(cid):
						var vc: RefCounted = desvio.urbanos[cid]
						if not vc.retenido and not vc.reservado and not vc.detenido:
							desvio.suspendidos[cid] = desvio.pasos + 300
							cambio = true
			desvio._registrar(id, causa, accion, "reconstruido" if cambio else "sin_cambios")
		5:
			accion = "recuperacion_profunda_localizada"
			recuperaciones_intentadas += 1
			if v != null and not v.detenido:
				cambio = desvio.recalcular_ruta_segura(v, false, true)
				if not cambio and bool(ep.tiene_nodo):
					var n5 := Vector2i(int(ep.nodo_x), int(ep.nodo_y))
					cambio = desvio.reconstruir_dependencias_locales(n5) > 0
			else:
				var info_n5: Dictionary = _nodo_relevante(desvio, id)
				if bool(info_n5.ok):
					cambio = desvio.reconstruir_dependencias_locales(info_n5.nodo) > 0
			if not cambio:
				bloqueos_irrecuperables += 1
				ep.irrecuperable = true
			desvio._registrar(id, causa, accion, "profunda_ok" if cambio else "irrecuperable")
	return cambio


## Ejecutado cada 30 ticks (1 s simulado) desde desvio.paso().
func paso(desvio: RefCounted) -> void:
	var flota: Array = desvio.flota
	var t_id: float = float(cfg.t_identificar)
	var enfriamiento_pasos: int = maxi(30, int(round(float(cfg.enfriamiento_etapa) / PASO)))
	var max_intentos: int = int(cfg.max_intentos_etapa)
	var prog_min: float = float(cfg.progreso_minimo)

	# 1. Revisar cierre / progreso de episodios activos
	for id: Variant in episodios.keys():
		var uid: int = int(id)
		if uid < 0 or uid >= flota.size():
			episodios.erase(uid)
			continue
		var u: RefCounted = flota[uid]
		var ep: Dictionary = episodios[uid]
		if bool(u.en_reserva):
			episodios.erase(uid)
			continue
		if float(u.recorrido) - float(ep.verificando_recorrido) >= prog_min:
			var etapa_ok: int = int(ep.etapa)
			if etapa_ok >= 1:
				recuperaciones_exitosas += 1
				var k_et: String = str(etapa_ok)
				recuperaciones_por_etapa[k_et] = int(recuperaciones_por_etapa.get(k_et, 0)) + 1
				_registrar_duracion(desvio.pasos, int(ep.paso_inicio))
				if desvio.ultimos.has(uid):
					desvio.ultimos[uid].resultado = "avance verificado (etapa %d)" % etapa_ok
			episodios.erase(uid)

	# 2. Evaluar vehículos detenidos >= t_identificar
	for u: RefCounted in flota:
		if bool(u.en_reserva):
			continue
		var v_est: RefCounted = desvio.urbanos.get(int(u.id), null)
		if v_est != null and str(v_est.fase_est) != "":
			continue
		var espera: float = float(u.espera)
		if espera < t_id:
			continue
		var uid: int = int(u.id)
		var info: Dictionary = clasificar(desvio, uid)
		var clase: String = str(info.clase)

		if clase == "congestion_legitima":
			omitidos_congestion_legitima += 1
			continue
		if clase == "espera_justificada":
			omitidos_espera_justificada += 1
			# Excepción: un seguidor en calle urbana atrapado >= t_recalcular tras bloqueo puede
			# intentar Etapa 3 conservando destino (sin tocar permisos de la cabeza).
			var v_seg: RefCounted = desvio.urbanos.get(uid, null)
			if str(info.causa) == "cola_tras_bloqueo" and espera >= float(cfg.t_recalcular) and v_seg != null and not v_seg.detenido and not v_seg.retenido and not v_seg.reservado:
				if not episodios.has(uid):
					var nr_seg: Dictionary = _nodo_relevante(desvio, uid)
					episodios[uid] = {
						"etapa": 0,
						"paso_inicio": desvio.pasos,
						"ultimo_paso_accion": -enfriamiento_pasos,
						"intentos_etapa": 0,
						"causa": "cola_tras_bloqueo",
						"clase": "espera_justificada",
						"verificando_recorrido": float(u.recorrido),
						"tiene_nodo": bool(nr_seg.ok),
						"nodo_x": int(nr_seg.nodo.x),
						"nodo_y": int(nr_seg.nodo.y),
						"irrecuperable": false,
					}
				var ep_s: Dictionary = episodios[uid]
				if not bool(ep_s.irrecuperable) and int(ep_s.intentos_etapa) < max_intentos and desvio.pasos - int(ep_s.ultimo_paso_accion) >= enfriamiento_pasos:
					ep_s.etapa = 3
					ep_s.ultimo_paso_accion = desvio.pasos
					ep_s.intentos_etapa = int(ep_s.intentos_etapa) + 1
					_aplicar_etapa(desvio, uid, 3, info, ep_s)
			continue
		if clase != "bloqueo_logico":
			continue

		var causa: String = str(info.causa)
		if not episodios.has(uid):
			var nr: Dictionary = _nodo_relevante(desvio, uid)
			episodios[uid] = {
				"etapa": 0,
				"paso_inicio": desvio.pasos,
				"ultimo_paso_accion": -enfriamiento_pasos,
				"intentos_etapa": 0,
				"causa": causa,
				"clase": clase,
				"verificando_recorrido": float(u.recorrido),
				"tiene_nodo": bool(nr.ok),
				"nodo_x": int(nr.nodo.x),
				"nodo_y": int(nr.nodo.y),
				"irrecuperable": false,
			}
			bloqueos_detectados += 1
			_clave_causa(causa)

		var ep: Dictionary = episodios[uid]
		if bool(ep.irrecuperable):
			continue
		ep.causa = causa
		var objetivo: int = _etapa_objetivo(espera)
		var etapa_actual: int = int(ep.etapa)
		if objetivo <= etapa_actual:
			# Misma etapa: reintento acotado solo tras enfriamiento
			if etapa_actual < 2 or int(ep.intentos_etapa) >= max_intentos:
				continue
			if desvio.pasos - int(ep.ultimo_paso_accion) < enfriamiento_pasos:
				continue
			ep.intentos_etapa = int(ep.intentos_etapa) + 1
			ep.ultimo_paso_accion = desvio.pasos
			_aplicar_etapa(desvio, uid, etapa_actual, info, ep)
		else:
			# Avanzar a la siguiente etapa progresiva
			var siguiente: int = mini(objetivo, etapa_actual + 1)
			if siguiente >= 2 and etapa_actual >= 2 and desvio.pasos - int(ep.ultimo_paso_accion) < enfriamiento_pasos:
				continue
			ep.etapa = siguiente
			ep.intentos_etapa = 1
			ep.ultimo_paso_accion = desvio.pasos
			_aplicar_etapa(desvio, uid, siguiente, info, ep)


func metricas() -> Dictionary:
	var prom := 0.0
	var p95 := 0.0
	var maximo := 0.0
	if not duraciones.is_empty():
		var copia := duraciones.duplicate()
		copia.sort()
		var suma := 0.0
		for d: float in copia:
			suma += d
		prom = suma / float(copia.size())
		var idx := mini(copia.size() - 1, int(floor(float(copia.size()) * 0.95)))
		p95 = copia[idx]
		maximo = copia.back()
	return {
		"activos_bloqueados": episodios.size(),
		"bloqueos_detectados": bloqueos_detectados,
		"bloqueos_irrecuperables": bloqueos_irrecuperables,
		"recuperaciones_intentadas": recuperaciones_intentadas,
		"recuperaciones_exitosas": recuperaciones_exitosas,
		"falsos_positivos": falsos_positivos,
		"omitidos_congestion_legitima": omitidos_congestion_legitima,
		"omitidos_espera_justificada": omitidos_espera_justificada,
		"causas": causas.duplicate(),
		"recuperaciones_por_etapa": recuperaciones_por_etapa.duplicate(),
		"duracion_promedio_s": snappedf(prom, 0.01),
		"duracion_p95_s": snappedf(p95, 0.01),
		"duracion_max_s": snappedf(maximo, 0.01),
		"umbrales_s": {
			"identificar": float(cfg.t_identificar),
			"verificar": float(cfg.t_verificar),
			"recalcular": float(cfg.t_recalcular),
			"dependencias": float(cfg.t_dependencias),
			"profunda": float(cfg.t_profunda),
		},
		"episodios_activos": episodios.duplicate(true),
	}


func guardar() -> Dictionary:
	var eps_serial := {}
	var claves: Array = episodios.keys()
	claves.sort()
	for k: Variant in claves:
		var ep: Dictionary = episodios[k]
		eps_serial[int(k)] = {
			"etapa": int(ep.etapa),
			"paso_inicio": int(ep.paso_inicio),
			"ultimo_paso_accion": int(ep.ultimo_paso_accion),
			"intentos_etapa": int(ep.intentos_etapa),
			"causa": str(ep.causa),
			"clase": str(ep.clase),
			"verificando_recorrido": float(ep.verificando_recorrido),
			"tiene_nodo": bool(ep.tiene_nodo),
			"nodo_x": int(ep.nodo_x),
			"nodo_y": int(ep.nodo_y),
			"irrecuperable": bool(ep.irrecuperable),
		}
	return {
		"cfg": cfg.duplicate(),
		"episodios": eps_serial,
		"bloqueos_detectados": bloqueos_detectados,
		"bloqueos_irrecuperables": bloqueos_irrecuperables,
		"recuperaciones_intentadas": recuperaciones_intentadas,
		"recuperaciones_exitosas": recuperaciones_exitosas,
		"falsos_positivos": falsos_positivos,
		"omitidos_congestion_legitima": omitidos_congestion_legitima,
		"omitidos_espera_justificada": omitidos_espera_justificada,
		"causas": causas.duplicate(),
		"recuperaciones_por_etapa": recuperaciones_por_etapa.duplicate(),
		"duraciones": duraciones.duplicate(),
	}


func cargar(data: Dictionary) -> bool:
	if data.has("cfg"):
		if not (data.cfg is Dictionary):
			return false
		configurar(data.cfg)
	episodios.clear()
	if data.has("episodios"):
		if not (data.episodios is Dictionary):
			return false
		for k: Variant in data.episodios.keys():
			var ep: Variant = data.episodios[k]
			if not (k is int and ep is Dictionary):
				return false
			episodios[int(k)] = {
				"etapa": int(ep.get("etapa", 0)),
				"paso_inicio": int(ep.get("paso_inicio", 0)),
				"ultimo_paso_accion": int(ep.get("ultimo_paso_accion", 0)),
				"intentos_etapa": int(ep.get("intentos_etapa", 0)),
				"causa": str(ep.get("causa", "")),
				"clase": str(ep.get("clase", "")),
				"verificando_recorrido": float(ep.get("verificando_recorrido", 0.0)),
				"tiene_nodo": bool(ep.get("tiene_nodo", false)),
				"nodo_x": int(ep.get("nodo_x", 0)),
				"nodo_y": int(ep.get("nodo_y", 0)),
				"irrecuperable": bool(ep.get("irrecuperable", false)),
			}
	bloqueos_detectados = int(data.get("bloqueos_detectados", 0))
	bloqueos_irrecuperables = int(data.get("bloqueos_irrecuperables", 0))
	recuperaciones_intentadas = int(data.get("recuperaciones_intentadas", 0))
	recuperaciones_exitosas = int(data.get("recuperaciones_exitosas", 0))
	falsos_positivos = int(data.get("falsos_positivos", 0))
	omitidos_congestion_legitima = int(data.get("omitidos_congestion_legitima", 0))
	omitidos_espera_justificada = int(data.get("omitidos_espera_justificada", 0))
	causas = data.get("causas", {}).duplicate() if data.get("causas", {}) is Dictionary else {}
	if data.get("recuperaciones_por_etapa", {}) is Dictionary:
		var rpe: Dictionary = data.recuperaciones_por_etapa
		for etapa_k: String in ["1", "2", "3", "4", "5"]:
			recuperaciones_por_etapa[etapa_k] = int(rpe.get(etapa_k, 0))
	duraciones.clear()
	if data.get("duraciones", []) is Array:
		for d_val: Variant in data.duraciones:
			if d_val is int or d_val is float:
				duraciones.append(float(d_val))
	return true
