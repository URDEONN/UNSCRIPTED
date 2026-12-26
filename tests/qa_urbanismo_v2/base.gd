extends RefCounted
## Base compartida de la suite QA Urbanismo V2.
## Escenarios deterministas (semilla fija) y monitor de colisiones por huella orientada (OBB en XZ).

const Mapa = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
const Estacionamiento = preload("res://simulation/urbanismo/estacionamiento.gd")
const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Mundo = preload("res://core/persistence/mundo.gd")
const Demanda = preload("res://simulation/urbanismo/demanda.gd")

const SEMILLA := 20260214
const PASO := Transito.PASO


class Contexto extends RefCounted:
	var resultados: Array[Dictionary] = []
	var semilla: int = 0
	var ahora_ms := 0

	func anotar(id: String, estado: String, escenario: String, esperado: String,
			observado: String, evidencia: String = "") -> void:
		resultados.append({
			"id": id, "estado": estado, "escenario": escenario,
			"esperado": esperado, "observado": observado,
			"evidencia": evidencia, "semilla": semilla})
		var linea := "QA_RESULT %s %s | %s | obs: %s" % [id, estado, escenario.left(90), observado.left(160)]
		if evidencia != "":
			linea += " | ev: " + evidencia.left(200)
		print(linea)


class MonitorChoques extends RefCounted:
	## Detecta solapes de huellas orientadas (OBB) entre vehiculos urbanos y rurales.
	var primer_conflicto: Dictionary = {}
	var total := 0
	var por_par: Dictionary = {}
	var muestra: Array = []
	var margen := 0.10 ## penetracion minima en metros para contar choque
	var _tick := 0

	func _anchos(v: Dictionary) -> Vector2:
		var d: Dictionary = Cat.obtener(int(v.tipo))
		return Vector2(float(d.largo), float(d.w) * 2.0)

	func registrar(t, mapa, tick: int) -> void:
		_tick = tick
		var items: Array[Dictionary] = []
		for v in t.flota:
			if v.en_reserva:
				continue
			var it := {"id": int(v.id), "tipo": int(v.tipo), "pos": Vector2.ZERO,
				"dir": Vector2.RIGHT, "fase": "", "largo": 4.5, "ancho": 1.9}
			if t.desvio != null and t.desvio.urbanos.has(v.id):
				var u = t.desvio.urbanos[v.id]
				if u.detenido:
					continue
				it.pos = u.punto
				it.dir = u.direccion
				it.largo = u.largo
				it.ancho = _anchos({"tipo": v.tipo}).y
				it.fase = "urbano" if u.fase_est == "" else u.fase_est
			else:
				var p3: Vector3 = mapa.carril(v.s, v.sentido)
				it.pos = Vector2(p3.x, p3.z)
				var d3: Vector3 = v.orientacion
				it.dir = Vector2(d3.x, d3.z)
				if it.dir.length() < 0.01:
					it.dir = Vector2.RIGHT
				it.dir = it.dir.normalized()
				it.largo = Transito.LARGOS[v.tipo]
				it.ancho = _anchos({"tipo": v.tipo}).y
				it.fase = "rural"
			items.append(it)
		# Broadphase por rejilla de 12 m.
		var rejilla := {}
		for i in items.size():
			var c: Vector2i = Vector2i((items[i].pos / 12.0).floor())
			if not rejilla.has(c):
				rejilla[c] = []
			rejilla[c].append(i)
		for i in items.size():
			var c0: Vector2i = Vector2i((items[i].pos / 12.0).floor())
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					var celda: Vector2i = c0 + Vector2i(dx, dy)
					if not rejilla.has(celda):
						continue
					for j in rejilla[celda]:
						if j <= i:
							continue
						var a: Dictionary = items[i]
						var b: Dictionary = items[j]
						var alcance: float = (a.largo + b.largo) * 0.5 + a.ancho + b.ancho
						if a.pos.distance_to(b.pos) > alcance + 2.0:
							continue
						var pen := _penetracion(a, b)
						if pen > margen:
							_registrar(a, b, pen, tick)

	func _registrar(a: Dictionary, b: Dictionary, pen: float, tick: int) -> void:
		total += 1
		var clave := "%d-%d" % [mini(int(a.id), int(b.id)), maxi(int(a.id), int(b.id))]
		por_par[clave] = int(por_par.get(clave, 0)) + 1
		if muestra.size() < 40:
			muestra.append({"tick": tick, "a": a.duplicate(), "b": b.duplicate(), "penetracion": pen})
		if primer_conflicto.is_empty():
			primer_conflicto = {"tick": tick, "a": a.duplicate(), "b": b.duplicate(), "penetracion": pen}

	func _penetracion(a: Dictionary, b: Dictionary) -> float:
		## SAT en XZ: ejes = direccion y perpendicular de cada caja. Devuelve solape minimo.
		var ejes: Array[Vector2] = [a.dir.normalized(), a.dir.orthogonal(),
			b.dir.normalized(), b.dir.orthogonal()]
		var d: Vector2 = b.pos - a.pos
		var minimo := INF
		for eje in ejes:
			if eje.length() < 0.01:
				continue
			var ra: float = float(a.largo) * 0.5 * absf(eje.dot(a.dir.normalized())) \
				+ float(a.ancho) * 0.5 * absf(eje.dot(a.dir.normalized().orthogonal()))
			var rb: float = float(b.largo) * 0.5 * absf(eje.dot(b.dir.normalized())) \
				+ float(b.ancho) * 0.5 * absf(eje.dot(b.dir.normalized().orthogonal()))
			var proy := absf(d.dot(eje.normalized()))
			var solape: float = ra + rb - proy
			if solape <= 0.0:
				return 0.0
			minimo = minf(minimo, solape)
		return minimo

	func resumen() -> String:
		if primer_conflicto.is_empty():
			return "sin conflictos"
		var a: Dictionary = primer_conflicto.a
		var b: Dictionary = primer_conflicto.b
		return "tick=%d par=%d/%d pen=%.2f a=(%s t%s %s %.1f,%.1f) b=(%s t%s %s %.1f,%.1f)" % [
			primer_conflicto.tick, a.id, b.id, primer_conflicto.penetracion,
			str(a.fase), str(a.tipo), str(a.pos), a.pos.x, a.pos.y,
			str(b.fase), str(b.tipo), str(b.pos), b.pos.x, b.pos.y]


# ------------------------------------------------------------------ escenarios

static func via(c, a: Vector2, b: Vector2, tipo: String = "Calle",
		perfil: String = "doble", control := Vector2.INF, inversa := false) -> int:
	var o: Dictionary = c.trazar(a, b, tipo, control, false, perfil, inversa)
	if o.error != "" or not c.confirmar(o):
		return -1
	return o.id


static func edif(c, tipo: String, p: Vector2, giro := 0.0) -> int:
	var o: Dictionary = c.proponer(tipo, p, giro)
	if o.error != "" or not c.confirmar(o):
		return -1
	return o.id


static func terminar(c, oid: int) -> void:
	## Fuerza la finalizacion de obra (equivale a c.avanzar(21)).
	c.avanzar(21.0)


static func barrio_3_manzanas(c, semilla := 0) -> Dictionary:
	## Replica tests/integracion_demanda_4d.gd::construir_barrio_3_manzanas:
	## 5 calles que cruzan la carretera rural, 3 manzanas, hasta 20 viviendas,
	## C01 y P02. Devuelve ids y y_base para situar cruces semaforizados.
	var mapa = c.mapa
	var s_izq: float = mapa.via.get_closest_offset(Vector3(-36.0, 0.0, 120.0))
	var p_izq: Vector3 = mapa.eje(s_izq)
	var s_der: float = mapa.via.get_closest_offset(Vector3(36.0, 0.0, 120.0))
	var p_der: Vector3 = mapa.eje(s_der)
	var y_base: float = maxf(p_izq.z, p_der.z) + 22.0
	var r := {}
	r["v_oeste"] = via(c, Vector2(-42.0, y_base - 110.0), Vector2(-42.0, y_base + 12.0))
	r["v_este"] = via(c, Vector2(42.0, y_base - 110.0), Vector2(42.0, y_base + 12.0))
	r["v_norte"] = via(c, Vector2(-42.0, y_base - 110.0), Vector2(42.0, y_base - 110.0))
	r["v_int1"] = via(c, Vector2(-42.0, y_base - 74.0), Vector2(42.0, y_base - 74.0))
	r["v_int2"] = via(c, Vector2(-42.0, y_base - 38.0), Vector2(42.0, y_base - 38.0))
	var tipos := ["R01", "R02", "R03", "R04"]
	var filas_y := [y_base - 110.0, y_base - 74.0, y_base - 38.0]
	var ids_viv: Array[int] = []
	var idx := 0
	for fy in filas_y:
		for fx in [-24.0, -8.0, 8.0, 24.0]:
			for lado in [-1.0, 1.0]:
				if ids_viv.size() >= 20:
					break
				var tipo: String = tipos[(idx + int(semilla)) % tipos.size()]
				var pos := Vector2(fx, fy + lado * 13.5)
				var eid := edif(c, tipo, pos)
				if eid > 0:
					ids_viv.append(eid)
					idx += 1
	var id_com := edif(c, "C01", Vector2(-56.0, y_base - 56.0))
	if id_com < 0:
		id_com = edif(c, "C01", Vector2(-56.0, y_base - 22.0))
	var id_pol := edif(c, "P02", Vector2(58.0, y_base - 56.0))
	if id_pol < 0:
		id_pol = edif(c, "P02", Vector2(58.0, y_base - 22.0))
	c.avanzar(21.0)
	r["viviendas"] = ids_viv
	r["comercio"] = id_com
	r["comisaria"] = id_pol
	r["y_base"] = y_base
	r["accesos"] = c.red.accesos.size()
	return r


static func transito_con_desvio(mapa, ciudad, n_vehiculos: int,
		densidad := -1.0, kmh := 70.0):
	var t := Transito.new(mapa, n_vehiculos, kmh, Transito.CANTIDAD_TIPOS, densidad)
	t.desvio = Desvio.new(ciudad)
	return t


static func correr(t, ticks: int, hora_inicio := 10.0) -> int:
	## Avanza la simulacion `ticks` pasos. Devuelve ticks ejecutados.
	var ejecutados := 0
	for i in ticks:
		var hora := fposmod(hora_inicio + float(ejecutados) * PASO / 3600.0, 24.0)
		t.avanzar(PASO, hora)
		ejecutados += 1
	return ejecutados


# ------------------------------------------------------------- persistencia

static func _extraer(o, campos: Array) -> Dictionary:
	var r := {}
	for k: String in campos:
		r[k] = o[k]
	return r


static func _guardar_controles(c) -> Array:
	var r := []
	var ks: Array = c.controles_cruce.keys()
	ks.sort()
	for k: Vector2i in ks:
		var v: Dictionary = c.controles_cruce[k]
		r.append({x = k.x, y = k.y, tipo = str(v.get("tipo", "ninguno")),
			ciclo = float(v.get("ciclo", 37.)), fase_offset = float(v.get("fase_offset", 0.)),
			prioritaria_via = int(v.get("prioritaria_via", -1))})
	return r


static func _guardar_items(d: Dictionary) -> Array:
	var r := []
	var ks: Array = d.keys()
	ks.sort()
	for k in ks:
		r.append(d[k].duplicate())
	return r


static func _guardar_pavimentos(c) -> Array:
	var r := []
	var ks: Array = c.pavimentos.keys()
	ks.sort()
	for k: Vector2i in ks:
		r.append([k.x, k.y, str(c.pavimentos[k])])
	return r


static func guardar_mundo(c, t, mapa, nombre := "QA Urbanismo V2") -> Dictionary:
	## Replica Mundo.capturar para un escenario de prueba (ciudad + transito + desvio).
	var d = t.desvio
	var PERFIL: Array = Mundo.PERFIL
	var TERRENO: Array = Mundo.TERRENO
	var MOVIL: Array = Mundo.MOVIL
	var s := {
		formato = 4, generador = mapa.generador, juego = "0.2B.4", catalogo = t.catalogo,
		dimension = 512, id = "0123456789abcdef0123456789abcdef", nombre = nombre,
		creado = 1, fecha = 2, pausa = false,
		mundo = {semilla = mapa.semilla, densidad = Vector3.ONE, hora = 1, viento = 0.5,
			cantidad = t.flota.size() / 2, kmh = 70.0, tiempo = 300.0, densidad_transito = 64.0},
		camara = {foco = Vector3.ZERO, size = 30.0, objetivo = 30.0, nivel = 1,
			angulo = 50.0, giro = 0.0, seguimiento = -1},
		solar = {segundos = 100.0, factor = 1, faros = 2},
		talados = c.talados.keys(), reloj = c.reloj, resto = t.resto,
		duracion = c.duracion, siguiente = c.siguiente,
		objetos = [], vehiculos = [],
		viajes = d.viajes, completos = d.completos, distancia = d.longitud_recorrida,
		cierres = d.cierres.keys(),
		reserva_pos = t.reserva_pos.duplicate(), reserva_neg = t.reserva_neg.duplicate(),
		total_reinserciones = t.total_reinserciones,
		max_espera_reserva = t.max_espera_reserva,
		suma_espera_reserva = t.suma_espera_reserva,
		pasos_desvio = d.pasos, recuperacion = d.guardar_recuperacion(),
		demanda = (d.demanda.exportar() if d.demanda != null else {}),
		estacionamiento = d.estacionamiento.guardar(),
		uso_carriles = d.uso_carriles.duplicate(),
		controles_cruce = _guardar_controles(c),
		senales = _guardar_items(c.senales),
		mobiliario = _guardar_items(c.mobiliario),
		pavimentos = _guardar_pavimentos(c),
		pavimentos_paso = Ciudad.PASO_PAVIMENTO,
	}
	for o: Dictionary in c.objetos.values():
		if o.clase == "via":
			var vo := {id = o.id, tipo = o.tipo,
				a = o.curva.get_point_position(0), b = o.curva.get_point_position(1),
				control = (o.control if o.control.is_finite() else null),
				pendiente = o.pendiente, media = o.media,
				vial = _extraer(o, PERFIL)}
			if o.has("acera_cfg"):
				vo.acera_cfg = o.acera_cfg.duplicate()
			s.objetos.append(vo)
		else:
			var lo: Dictionary = _extraer(o, TERRENO)
			if o.has("variante"):
				lo.variante = int(o.variante)
			if o.has("zona"):
				lo.zona = str(o.zona)
			s.objetos.append(lo)
	for u in t.flota:
		var v: Dictionary = _extraer(u, MOVIL)
		v.variante = u.variante
		if u.en_reserva:
			v.en_reserva = true
			v.espera_reserva = u.espera_reserva
		if u.espera > 0.0:
			v.espera = u.espera
		if d.urbanos.has(u.id):
			var viaje = d.urbanos[u.id]
			if viaje.detenido:
				v.aislado = {p = viaje.punto, dir = viaje.direccion,
					carril = viaje.tramos[0].id}
			else:
				v.urbano = _extraer(viaje, ["ids", "distancia", "espera"])
				if viaje.solicitud_id >= 0 or viaje.fase_est != "" or not viaje.hitos.is_empty():
					v.urbano.solicitud_id = viaje.solicitud_id
					v.urbano.ambito = viaje.ambito
					v.urbano.motivo = viaje.motivo
					v.urbano.hitos = viaje.hitos.duplicate(true)
					v.urbano.hitos_cumplidos = viaje.hitos_cumplidos
					if viaje.fase_est != "":
						v.urbano.fase_est = viaje.fase_est
						v.urbano.plaza_edificio = viaje.plaza_edificio
						v.urbano.plaza_idx = viaje.plaza_idx
						v.urbano.estancia_restante = viaje.estancia_restante
						v.urbano.punto_est = viaje.punto_est
						v.urbano.dir_est = viaje.dir_est
						v.urbano.dist_reincorporacion = viaje.dist_reincorporacion
						v.urbano.dist_est = viaje.dist_est
		s.vehiculos.append(v)
	return s
