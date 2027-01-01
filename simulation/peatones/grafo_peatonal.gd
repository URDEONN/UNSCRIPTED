extends RefCounted
class_name GrafoPeatonal
## Grafo peatonal híbrido:
## - Grafo urbano de veredas, curvas, esquinas, rotondas, cruces, accesos y paraderos.
## - Navegación local para rodear mobiliario/obstáculos puntuales en vereda sin invadir calzada.
## - Rejilla espacial para proyección O(1), bloqueos dinámicos AABB y actualizaciones regionales.
## - A* con montículo binario (PackedInt32Array / PackedFloat32Array).

const BarridoPeatonal := preload("res://simulation/peatones/barrido_peatonal.gd")
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")

const CELDA_ESPACIAL := 12.0
const MAX_PENDIENTE_PEATONAL := 0.38
const RADIO_PEATON := 0.32
const DIST_PROYECCION_MAX := 14.0
const DIST_ENLACE_VEREDA_MAX := 24.0
const MARGEN_CALZADA_PROHIBIDA := 0.25

## Nodos del grafo: id -> Dictionary {id, pos: Vector3, tipo: String, via_id: int, lado: float, edificio_id: int, meta: Dictionary}
var nodos: Array[Dictionary] = []
## Adyacencia: nodo_id -> Array[Dictionary] {destino, distancia, costo, tipo, habilitada, cruce_id, bloqueo_id, bloqueos_dyn: Array[StringName], pendiente, via_id}
var adyacencia: Array = []
## Rejilla espacial: Vector2i -> Array[int] (ids de nodos)
var rejilla_nodos: Dictionary = {}
## Rejilla espacial de aristas: Vector2i -> Array[Vector2i] (pares [origen_id, idx_arista])
var rejilla_aristas: Dictionary = {}

## Datos cacheados del mundo para consultas y validaciones locales
var vias_por_id: Dictionary = {}
var cruces_por_id: Dictionary = {}
var accesos_por_edificio: Dictionary = {}
var paraderos: Array[Dictionary] = []
var portones_por_id: Dictionary = {}
var obstaculos: Array[Dictionary] = []
var _solidos_por_celda: Dictionary = {}
var _parcelas_por_celda: Dictionary = {}
var _vias_por_celda: Dictionary = {}
var _limites_terreno := Rect2()
var bloqueos_dinamicos: Dictionary = {} # StringName -> AABB
var altura_fn: Callable = func(_x: float, _z: float) -> float: return 0.0

var total_aristas := 0


func limpiar() -> void:
	nodos.clear()
	adyacencia.clear()
	rejilla_nodos.clear()
	rejilla_aristas.clear()
	vias_por_id.clear()
	cruces_por_id.clear()
	accesos_por_edificio.clear()
	paraderos.clear()
	portones_por_id.clear()
	obstaculos.clear()
	_solidos_por_celda.clear()
	_parcelas_por_celda.clear()
	_vias_por_celda.clear()
	_limites_terreno = Rect2()
	total_aristas = 0


func construir(datos_mundo: Dictionary) -> void:
	limpiar()
	if datos_mundo.is_empty():
		return

	var fn: Variant = datos_mundo.get("altura_fn")
	if fn is Callable and (fn as Callable).is_valid():
		altura_fn = fn
	else:
		altura_fn = func(_x: float, _z: float) -> float: return 0.0

	_limites_terreno = datos_mundo.get("limites_terreno", Rect2())
	for v_v: Variant in datos_mundo.get("vias", []):
		if v_v is Dictionary:
			var v: Dictionary = v_v
			vias_por_id[int(v.get("id", -1))] = v
			var caja: Rect2 = v.get("caja", Rect2())
			_indexar_region(_vias_por_celda, caja.grow(4.0), v)

	for o_v: Variant in datos_mundo.get("obstaculos", []):
		if o_v is Dictionary:
			obstaculos.append(o_v)

	for p_v: Variant in datos_mundo.get("portones", []):
		if p_v is Dictionary:
			var p: Dictionary = p_v
			portones_por_id[StringName(p.get("id", &""))] = p

	for pa_v: Variant in datos_mundo.get("paraderos", []):
		if pa_v is Dictionary:
			paraderos.append(pa_v)

	_indexar_solidos()
	for dato: Dictionary in datos_mundo.get("parcelas", []):
		if bool(dato.get("publica", false)):
			continue
		var pos: Vector3 = dato.get("posicion", Vector3.ZERO)
		var tam: Vector2 = dato.get("tam", Vector2.ZERO)
		_indexar_huella(_parcelas_por_celda, {
			"centro": Vector2(pos.x, pos.z),
			"eje": Vector2.from_angle(float(dato.get("giro", 0.0))),
			"mitad": tam * 0.5,
		})

	# 1. Construir cadenas de veredas a ambos lados de cada vía compatible.
	var cadenas_via := {} # "via_id|lado_int" -> Array[Dictionary] {s, nodo_id, pos}
	_construir_veredas(datos_mundo, cadenas_via)

	# 2. Conectar esquinas en intersecciones sin invadir la calzada.
	_construir_esquinas(datos_mundo, cadenas_via)

	# 3. Conectar pasos peatonales (cebras y cruces autorizados).
	_construir_cruces(datos_mundo, cadenas_via)

	# 4. Conectar portones y accesos de edificios/viviendas (procedurales y personalizadas).
	_construir_accesos_edificios(datos_mundo)

	# 5. Conectar posiciones de espera de paraderos.
	_construir_paraderos()

	# 6. Reaplicar bloqueos dinámicos activos sobre las aristas recién creadas.
	for bid: StringName in bloqueos_dinamicos:
		_aplicar_bloqueo_a_aristas(bid, bloqueos_dinamicos[bid], true)


func _construir_veredas(datos_mundo: Dictionary, cadenas_via: Dictionary) -> void:
	var vias_lista: Array = datos_mundo.get("vias", [])
	for v_v: Variant in vias_lista:
		if not (v_v is Dictionary):
			continue
		var v: Dictionary = v_v
		var vid := int(v.get("id", -1))
		if vid <= 0:
			continue
		var curva: Curve2D = v.get("curva")
		if curva == null or curva.get_baked_length() < 0.5:
			continue
		var cfg: Dictionary = v.get("acera_cfg", {"lado": "ninguno", "ancho": 0.0})
		var lado_cfg := str(cfg.get("lado", "ninguno"))
		if lado_cfg == "ninguno":
			continue

		var lados: Array[float] = []
		if lado_cfg in ["ambos", "derecha"]:
			lados.append(1.0)
		if lado_cfg in ["ambos", "izquierda"]:
			lados.append(-1.0)

		var extras: Array[float] = []
		var cortes: Dictionary = v.get("cortes", {})
		for s_c: Variant in cortes.values():
			extras.append(float(s_c))
		for paso: Dictionary in datos_mundo.get("pasos_peatonales", []):
			if int(paso.get("via_id", -1)) == vid:
				extras.append(float(paso.get("s", 0.0)))

		var estaciones := Trazado.estaciones(curva, extras)
		var cerrada := bool(v.get("cerrada", false))
		var half_calz := float(v.get("calzada", 6.8)) * 0.5

		for lado: float in lados:
			var ancho_eff := Trazado.ancho_efectivo(v, cfg, lado)
			if ancho_eff < 0.25:
				continue
			var offset_lat := half_calz + ancho_eff * 0.5
			var cadena: Array[Dictionary] = []
			var prev_id := -1
			var prev_pos := Vector3.ZERO
			var tipo_nodo := "rotonda" if cerrada else "vereda"

			for idx_s in estaciones.size():
				var s: float = estaciones[idx_s]
				if cerrada and idx_s == estaciones.size() - 1:
					continue
				var m := Trazado.marco(curva, s)
				var p2 := m[0] + m[2] * lado * offset_lat
				# Excluir puntos que caen dentro de la calzada de OTRA vía en una intersección.
				if _punto_en_calzada_ajena(p2, vid, 0.15):
					prev_id = -1
					continue
				var p3 := Vector3(p2.x, _altura(p2.x, p2.y), p2.y)
				# Si el punto exacto está obstruido por mobiliario pequeño, desplazar lateralmente dentro de la vereda.
				var ajuste := _ajustar_punto_en_vereda(p3, m[2] * lado, ancho_eff)
				if not bool(ajuste.valido):
					continue
				p3 = ajuste.pos
				var nid := _agregar_nodo(p3, tipo_nodo, vid, lado, -1, {"s": s, "ancho_vereda": ancho_eff})
				cadena.append({"s": s, "nodo_id": nid, "pos": p3})

				if prev_id >= 0:
					_conectar_tramo_vereda(prev_id, nid, prev_pos, p3, vid, m[2] * lado, ancho_eff, not Trazado.recta(curva))
				prev_id = nid
				prev_pos = p3

			if cerrada and cadena.size() >= 3:
				var primero := cadena[0]
				var ultimo := cadena[cadena.size() - 1]
				var m0 := Trazado.marco(curva, float(primero.s))
				_conectar_tramo_vereda(int(ultimo.nodo_id), int(primero.nodo_id), ultimo.pos, primero.pos, vid, m0[2] * lado, ancho_eff, true)

			# Puente seguro para huecos internos en la vereda continua (p. ej. lado opuesto de una unión en T)
			# sin cruzar nunca ninguna calzada ni atravesar obstáculos.
			for ci in range(cadena.size() - 1):
				var na_c := int((cadena[ci] as Dictionary).nodo_id)
				var nb_c := int((cadena[ci + 1] as Dictionary).nodo_id)
				var ya_conectado := false
				for ar_c: Dictionary in adyacencia[na_c]:
					if int(ar_c.destino) == nb_c:
						ya_conectado = true
						break
				if ya_conectado:
					continue
				var pa_c: Vector3 = (cadena[ci] as Dictionary).pos
				var pb_c: Vector3 = (cadena[ci + 1] as Dictionary).pos
				var pa_c2 := Vector2(pa_c.x, pa_c.z)
				var pb_c2 := Vector2(pb_c.x, pb_c.z)
				var d_c := pa_c2.distance_to(pb_c2)
				if d_c <= 22.0 and _primer_obstaculo_en_segmento(pa_c2, pb_c2, -1).is_empty():
					var pend_c := absf(pb_c.y - pa_c.y) / maxf(0.1, d_c)
					if pend_c <= MAX_PENDIENTE_PEATONAL:
						if not _segmento_cruza_calzada(pa_c2, pb_c2, -1):
							_agregar_arista_bidireccional(na_c, nb_c, pa_c.distance_to(pb_c), "vereda", true, "", &"", pend_c, vid)
						else:
							# Intersección con calzada transversal (p. ej. ruta rural via 0):
							# crear cruce peatonal controlado por SeguridadVial/CoordinadorCruces.
							var cid_gap := "cruce_inter_%d_%d_%d" % [vid, int(signf(lado)), ci]
							if not cruces_por_id.has(cid_gap):
								var dir_gap := (pb_c2 - pa_c2).normalized()
								var dir_calz := Vector2(-dir_gap.y, dir_gap.x)
								cruces_por_id[cid_gap] = {
									"id": cid_gap,
									"via_id": vid,
									"centro": (pa_c + pb_c) * 0.5,
									"punto_a": pa_c,
									"punto_b": pb_c,
									"dir_calzada": dir_calz,
									"ancho_paso": 2.4,
									"calzada": maxf(6.8, d_c - 1.2),
									"tiene_cebra": false,
									"tiene_semaforo": false,
									"fase_verde_peatonal": true,
									"nodo_a_id": na_c,
									"nodo_b_id": nb_c,
								}
							_agregar_arista_bidireccional(na_c, nb_c, pa_c.distance_to(pb_c), "cruce", true, cid_gap, &"", pend_c, vid)

			cadenas_via["%d|%d" % [vid, int(signf(lado))]] = cadena


func _conectar_tramo_vereda(
	a_id: int,
	b_id: int,
	pa: Vector3,
	pb: Vector3,
	via_id: int,
	normal_ext: Vector2,
	ancho_vereda: float,
	es_curva: bool
) -> void:
	var dist_xz := Vector2(pb.x - pa.x, pb.z - pa.z).length()
	if dist_xz < 0.05:
		return
	var pendiente := absf(pb.y - pa.y) / dist_xz
	var tipo_arista := "curva" if es_curva else "vereda"

	if pendiente > MAX_PENDIENTE_PEATONAL:
		_agregar_arista_bidireccional(a_id, b_id, pa.distance_to(pb), tipo_arista, false, "", &"", pendiente, via_id)
		return

	var obs := _primer_obstaculo_en_segmento(Vector2(pa.x, pa.z), Vector2(pb.x, pb.z), -1)
	if obs.is_empty():
		_agregar_arista_bidireccional(a_id, b_id, pa.distance_to(pb), tipo_arista, true, "", &"", pendiente, via_id)
		return

	# Si es mobiliario puntual, intentar rodeo local suave sin invadir la calzada.
	var tipo_obs := str(obs.get("tipo", ""))
	if tipo_obs not in ["edificio", "pared", "cerco", "porton_cerrado"]:
		var desvio_ok := _intentar_rodeo_local(a_id, b_id, pa, pb, normal_ext, ancho_vereda, via_id, tipo_arista)
		if desvio_ok:
			return

	# Bloqueo sólido (edificio, cerco, muro, portón cerrado): registrar arista deshabilitada.
	var bid := StringName(obs.get("bloqueo_id", &""))
	_agregar_arista_bidireccional(a_id, b_id, pa.distance_to(pb), tipo_arista, false, "", bid, pendiente, via_id)


func _intentar_rodeo_local(
	a_id: int,
	b_id: int,
	pa: Vector3,
	pb: Vector3,
	normal_ext: Vector2,
	ancho_vereda: float,
	via_id: int,
	tipo_arista: String
) -> bool:
	var mid_2d := Vector2((pa.x + pb.x) * 0.5, (pa.z + pb.z) * 0.5)
	var pa_2d := Vector2(pa.x, pa.z)
	var pb_2d := Vector2(pb.x, pb.z)
	var max_lat := maxf(0.45, ancho_vereda * 0.65)
	for signo: float in [1.0, -1.0]:
		for paso: float in [0.55, 0.95, max_lat]:
			var cand_2d := mid_2d + normal_ext * signo * paso
			if _punto_en_alguna_calzada(cand_2d, 0.2):
				continue
			if _punto_obstruido(cand_2d, -1):
				continue
			if not _primer_obstaculo_en_segmento(pa_2d, cand_2d, -1).is_empty():
				continue
			if not _primer_obstaculo_en_segmento(cand_2d, pb_2d, -1).is_empty():
				continue
			var cand_3d := Vector3(cand_2d.x, _altura(cand_2d.x, cand_2d.y), cand_2d.y)
			var did := _agregar_nodo(cand_3d, "vereda", via_id, 0.0, -1, {"rodeo_local": true})
			var p1 := absf(cand_3d.y - pa.y) / maxf(0.05, pa_2d.distance_to(cand_2d))
			var p2 := absf(pb.y - cand_3d.y) / maxf(0.05, cand_2d.distance_to(pb_2d))
			if p1 <= MAX_PENDIENTE_PEATONAL and p2 <= MAX_PENDIENTE_PEATONAL:
				_agregar_arista_bidireccional(a_id, did, pa.distance_to(cand_3d), tipo_arista, true, "", &"", p1, via_id)
				_agregar_arista_bidireccional(did, b_id, cand_3d.distance_to(pb), tipo_arista, true, "", &"", p2, via_id)
				return true
	return false


func _construir_esquinas(datos_mundo: Dictionary, cadenas_via: Dictionary) -> void:
	var esquinas_por_nodo: Dictionary = datos_mundo.get("esquinas_por_nodo", {})
	for n_v: Variant in esquinas_por_nodo:
		var nodo: Vector2i = n_v
		var pares: Array = esquinas_por_nodo[n_v]
		for par: Dictionary in pares:
			var ca: Dictionary = par.get("a", {})
			var cb: Dictionary = par.get("b", {})
			var id_a := int(ca.get("id", -1))
			var id_b := int(cb.get("id", -1))
			if id_a <= 0 or id_b <= 0:
				continue
			if float(ca.get("ancho", 0.0)) < 0.2 or float(cb.get("ancho", 0.0)) < 0.2:
				continue
			var key_a := "%d|%d" % [id_a, int(signf(float(ca.get("lado", 1.0))))]
			var key_b := "%d|%d" % [id_b, int(signf(float(cb.get("lado", 1.0))))]
			var na := _nodo_mas_cercano_en_cadena(cadenas_via.get(key_a, []), float(ca.get("s", 0.0)))
			var nb := _nodo_mas_cercano_en_cadena(cadenas_via.get(key_b, []), float(cb.get("s", 0.0)))
			if na < 0 or nb < 0 or na == nb:
				continue
			var pa: Vector3 = nodos[na].pos
			var pb: Vector3 = nodos[nb].pos
			var pa_2d := Vector2(pa.x, pa.z)
			var pb_2d := Vector2(pb.x, pb.z)
			var dist := pa_2d.distance_to(pb_2d)
			if dist > 22.0:
				continue

			# Calcular punto de esquina exterior para rodear el vértice sin pisar la calzada.
			var c_nodo := Vector2(nodo.x, nodo.y)
			var medio := (pa_2d + pb_2d) * 0.5
			var dir_afuera := (medio - c_nodo).normalized() if medio.distance_to(c_nodo) > 0.1 else Vector2.RIGHT
			var p_esq_2d := medio
			if _segmento_cruza_calzada(pa_2d, pb_2d, -1):
				# Empujar el vértice de esquina hacia afuera del cruce para quedar sobre la vereda de esquina.
				var mejor_ok := false
				for empuje: float in [1.2, 2.2, 3.2, 4.2]:
					var cand := medio + dir_afuera * empuje
					if not _punto_en_alguna_calzada(cand, 0.15) and not _punto_obstruido(cand, -1):
						p_esq_2d = cand
						mejor_ok = true
						break
				if not mejor_ok:
					continue

			var p_esq := Vector3(p_esq_2d.x, _altura(p_esq_2d.x, p_esq_2d.y), p_esq_2d.y)
			if _segmento_cruza_calzada(pa_2d, p_esq_2d, -1) or _segmento_cruza_calzada(p_esq_2d, pb_2d, -1):
				continue
			var eid := _agregar_nodo(p_esq, "esquina", id_a, 0.0, -1, {"nodo_cruce": nodo})
			var pend_a := absf(p_esq.y - pa.y) / maxf(0.1, pa_2d.distance_to(p_esq_2d))
			var pend_b := absf(pb.y - p_esq.y) / maxf(0.1, p_esq_2d.distance_to(pb_2d))
			_agregar_arista_bidireccional(na, eid, pa.distance_to(p_esq), "esquina", pend_a <= MAX_PENDIENTE_PEATONAL, "", &"", pend_a, id_a)
			_agregar_arista_bidireccional(eid, nb, p_esq.distance_to(pb), "esquina", pend_b <= MAX_PENDIENTE_PEATONAL, "", &"", pend_b, id_b)

	_conectar_continuaciones_vereda(cadenas_via)


## Conecta extremos de veredas de vías distintas que se prolongan o encuentran en un
## mismo nodo sin cruzar ninguna calzada ni atravesar obstáculos (resuelve F05).
func _conectar_continuaciones_vereda(cadenas_via: Dictionary) -> void:
	var extremos: Array[Dictionary] = []
	for k: Variant in cadenas_via:
		var cad: Array = cadenas_via[k]
		if cad.is_empty():
			continue
		var n0 := int((cad[0] as Dictionary).nodo_id)
		extremos.append({"nid": n0, "via": int(nodos[n0].via_id), "pos": nodos[n0].pos})
		if cad.size() > 1:
			var n1 := int((cad[cad.size() - 1] as Dictionary).nodo_id)
			extremos.append({"nid": n1, "via": int(nodos[n1].via_id), "pos": nodos[n1].pos})

	var n_ext := extremos.size()
	for i in n_ext:
		var ea: Dictionary = extremos[i]
		var pa: Vector3 = ea.pos
		var pa2 := Vector2(pa.x, pa.z)
		for j in range(i + 1, n_ext):
			var eb: Dictionary = extremos[j]
			if int(ea.via) == int(eb.via):
				continue
			var pb: Vector3 = eb.pos
			var pb2 := Vector2(pb.x, pb.z)
			var dist := pa2.distance_to(pb2)
			if dist > 14.0:
				continue
			if dist > 0.05 and _segmento_cruza_calzada(pa2, pb2, -1):
				continue
			if dist > 0.05 and not _primer_obstaculo_en_segmento(pa2, pb2, -1).is_empty():
				continue
			var pend := absf(pb.y - pa.y) / maxf(0.1, dist)
			if pend > MAX_PENDIENTE_PEATONAL:
				continue
			_agregar_arista_bidireccional(int(ea.nid), int(eb.nid), maxf(0.05, pa.distance_to(pb)), "vereda", true, "", &"", pend, int(ea.via))


func _construir_cruces(datos_mundo: Dictionary, cadenas_via: Dictionary) -> void:
	var pasos: Array = datos_mundo.get("pasos_peatonales", [])
	for paso_v: Variant in pasos:
		if not (paso_v is Dictionary):
			continue
		var paso: Dictionary = paso_v
		var cid := str(paso.get("id", ""))
		var vid := int(paso.get("via_id", -1))
		var s_c := float(paso.get("s", 0.0))
		var pa: Vector3 = paso.get("punto_a", Vector3.ZERO)
		var pb: Vector3 = paso.get("punto_b", Vector3.ZERO)

		var na_cruce := _agregar_nodo(pa, "cruce_espera", vid, -1.0, -1, {"cruce_id": cid, "extremo": "a"})
		var nb_cruce := _agregar_nodo(pb, "cruce_espera", vid, 1.0, -1, {"cruce_id": cid, "extremo": "b"})

		var paso_reg := paso.duplicate()
		paso_reg["nodo_a_id"] = na_cruce
		paso_reg["nodo_b_id"] = nb_cruce
		cruces_por_id[cid] = paso_reg

		# Arista de cruce peatonal (única conexión autorizada entre veredas opuestas).
		var dist_cruce := pa.distance_to(pb)
		var pend := absf(pb.y - pa.y) / maxf(0.1, Vector2(pb.x - pa.x, pb.z - pa.z).length())
		_agregar_arista_bidireccional(na_cruce, nb_cruce, dist_cruce, "cruce", pend <= MAX_PENDIENTE_PEATONAL, cid, &"", pend, vid)

		# Conectar cada extremo de espera a la vereda de SU mismo lado (sin cruzar calzada).
		var n_izq := _nodo_mas_cercano_en_cadena(cadenas_via.get("%d|-1" % vid, []), s_c)
		if n_izq < 0:
			n_izq = _buscar_nodo_vereda_mismo_lado(pa, vid, -1.0, 10.0)
		if n_izq >= 0:
			_conectar_si_despejado(na_cruce, n_izq, "vereda", -1, false)

		var n_der := _nodo_mas_cercano_en_cadena(cadenas_via.get("%d|1" % vid, []), s_c)
		if n_der < 0:
			n_der = _buscar_nodo_vereda_mismo_lado(pb, vid, 1.0, 10.0)
		if n_der >= 0:
			_conectar_si_despejado(nb_cruce, n_der, "vereda", -1, false)


func _construir_accesos_edificios(datos_mundo: Dictionary) -> void:
	for ed_v: Variant in datos_mundo.get("edificios", []):
		if not (ed_v is Dictionary):
			continue
		var ed: Dictionary = ed_v
		var eid := int(ed.get("id", -1))
		var vid := int(ed.get("via_id", -1))
		var lista_pub: Array[Dictionary] = []

		for acc_v: Variant in ed.get("accesos", []):
			if not (acc_v is Dictionary):
				continue
			var acc: Dictionary = acc_v
			var acc_id := str(acc.get("id", "acceso_%d" % eid))
			var pos_u: Vector3 = acc.get("posicion", Vector3.ZERO)
			var pos_t: Vector3 = acc.get("posicion_terreno", pos_u)
			var tipo_acc := str(acc.get("tipo", "puerta"))
			var clasif := str(acc.get("clasificacion", "acceso_edificio"))
			var habilitado := bool(acc.get("habilitado", false))
			var motivo := str(acc.get("motivo_bloqueo", ""))

			var nid_acceso := -1
			if tipo_acc != "vehicular":
				nid_acceso = _agregar_nodo(pos_u, "acceso_edificio", vid, 0.0, eid, {
					"acceso_id": acc_id,
					"clasificacion": clasif,
				})
				if habilitado:
					# Enlazar umbral -> borde terreno -> vereda (respetando portones y cercos).
					var conectado := _enlazar_acceso_a_vereda(nid_acceso, pos_u, pos_t, eid, vid)
					if not bool(conectado.ok):
						habilitado = false
						motivo = str(conectado.motivo)
						clasif = "acceso_bloqueado"

			lista_pub.append({
				"id": acc_id,
				"edificio_id": eid,
				"posicion": pos_u,
				"tipo": tipo_acc,
				"clasificacion": clasif,
				"habilitado": habilitado,
				"motivo": motivo,
				"nodo_id": nid_acceso,
			})

		accesos_por_edificio[eid] = lista_pub


func _enlazar_acceso_a_vereda(
	nid_acceso: int,
	pos_u: Vector3,
	pos_t: Vector3,
	eid: int,
	via_id: int
) -> Dictionary:
	# 1. Determinar punto de conexión en vereda del mismo lado (sin cruzar calzada).
	var p_ref := pos_t if pos_t.distance_to(pos_u) > 0.2 else pos_u
	var candidato := _buscar_nodo_vereda_accesible(p_ref, via_id, eid)
	if candidato < 0:
		return {"ok": false, "motivo": "Sin vereda conectable sin atravesar calzada u obstáculos"}

	var pos_vereda: Vector3 = nodos[candidato].pos
	var p0_2d := Vector2(pos_u.x, pos_u.z)
	var pt_2d := Vector2(pos_t.x, pos_t.z)
	var pv_2d := Vector2(pos_vereda.x, pos_vereda.z)

	# 2. Verificar si existe un portón entre el acceso y la vereda.
	var porton := _buscar_porton_en_tramo(p0_2d, pv_2d)
	if not porton.is_empty():
		var p_centro: Vector3 = porton.get("centro", (pos_u + pos_vereda) * 0.5)
		var pid := StringName(porton.get("id", &""))
		var abierta := bool(porton.get("abierta", false))
		var nid_p := _agregar_nodo(p_centro, "porton", via_id, 0.0, eid, {"porton_id": pid})
		_agregar_arista_bidireccional(nid_acceso, nid_p, pos_u.distance_to(p_centro), "porton", abierta, "", pid, 0.0, via_id)
		_agregar_arista_bidireccional(nid_p, candidato, p_centro.distance_to(pos_vereda), "acceso", abierta, "", pid, 0.0, via_id)
		if not abierta:
			return {"ok": false, "motivo": "Portón cerrado (%s)" % str(pid)}
		return {"ok": true, "motivo": ""}

	# 3. Verificar que el enlace no atraviese paredes, cercos ni edificios (ignorando el propio umbral).
	if p0_2d.distance_to(pt_2d) > 0.35:
		var obs_1 := _primer_obstaculo_en_segmento(p0_2d, pt_2d, eid)
		var obs_2 := _primer_obstaculo_en_segmento(pt_2d, pv_2d, eid)
		if not obs_1.is_empty() or not obs_2.is_empty():
			var mot := str(obs_1.get("tipo", obs_2.get("tipo", "obstaculo")))
			return {"ok": false, "motivo": "Acceso bloqueado por %s" % mot}
		var nid_t := _agregar_nodo(pos_t, "acceso_terreno", via_id, 0.0, eid, {})
		var pend_1 := absf(pos_t.y - pos_u.y) / maxf(0.1, p0_2d.distance_to(pt_2d))
		var pend_2 := absf(pos_vereda.y - pos_t.y) / maxf(0.1, pt_2d.distance_to(pv_2d))
		if pend_1 > MAX_PENDIENTE_PEATONAL or pend_2 > MAX_PENDIENTE_PEATONAL:
			return {"ok": false, "motivo": "Pendiente excesiva en acceso"}
		_agregar_arista_bidireccional(nid_acceso, nid_t, pos_u.distance_to(pos_t), "acceso", true, "", &"", pend_1, via_id)
		_agregar_arista_bidireccional(nid_t, candidato, pos_t.distance_to(pos_vereda), "acceso", true, "", &"", pend_2, via_id)
		return {"ok": true, "motivo": ""}

	var obs_dir := _primer_obstaculo_en_segmento(p0_2d, pv_2d, eid)
	if not obs_dir.is_empty():
		return {"ok": false, "motivo": "Acceso bloqueado por %s" % str(obs_dir.get("tipo", "obstaculo"))}
	var pend := absf(pos_vereda.y - pos_u.y) / maxf(0.1, p0_2d.distance_to(pv_2d))
	if pend > MAX_PENDIENTE_PEATONAL:
		return {"ok": false, "motivo": "Pendiente excesiva en acceso"}
	_agregar_arista_bidireccional(nid_acceso, candidato, pos_u.distance_to(pos_vereda), "acceso", true, "", &"", pend, via_id)
	return {"ok": true, "motivo": ""}


func _construir_paraderos() -> void:
	for pa: Dictionary in paraderos:
		var vid := int(pa.get("via_id", -1))
		var pid := str(pa.get("id", "paradero"))
		var slots: Array = pa.get("posiciones_espera", [])
		var nodos_slot: Array[int] = []
		for si in slots.size():
			var sp: Vector3 = slots[si]
			var nid := _agregar_nodo(sp, "paradero_espera", vid, 0.0, -1, {"paradero_id": pid, "slot": si})
			nodos_slot.append(nid)
			var vereda_id := _buscar_nodo_vereda_accesible(sp, vid, -1)
			if vereda_id >= 0:
				_conectar_si_despejado(nid, vereda_id, "paradero", -1, false)
		for i in range(nodos_slot.size() - 1):
			_conectar_si_despejado(nodos_slot[i], nodos_slot[i + 1], "paradero", -1, false)
		pa["nodos_espera"] = nodos_slot


func _conectar_si_despejado(a_id: int, b_id: int, tipo: String, ignorar_eid: int, permitir_calzada: bool) -> bool:
	var pa: Vector3 = nodos[a_id].pos
	var pb: Vector3 = nodos[b_id].pos
	var p0 := Vector2(pa.x, pa.z)
	var p1 := Vector2(pb.x, pb.z)
	if not permitir_calzada and _segmento_cruza_calzada(p0, p1, -1):
		return false
	if not _primer_obstaculo_en_segmento(p0, p1, ignorar_eid).is_empty():
		return false
	var dist_xz := maxf(0.05, p0.distance_to(p1))
	var pend := absf(pb.y - pa.y) / dist_xz
	if pend > MAX_PENDIENTE_PEATONAL:
		return false
	_agregar_arista_bidireccional(a_id, b_id, pa.distance_to(pb), tipo, true, "", &"", pend, int(nodos[a_id].via_id))
	return true


## Proyecta un punto mundial al nodo peatonal transitable más cercano sin cruzar calzada ni muros.
func proyectar_punto(posicion: Vector3, radio_max: float = DIST_PROYECCION_MAX) -> Dictionary:
	if nodos.is_empty():
		return {"ok": false, "posicion": posicion, "nodo_id": -1, "motivo": "red_vacia"}
	var p_2d := Vector2(posicion.x, posicion.z)
	var celda_r := ceili(radio_max / CELDA_ESPACIAL)
	var c0 := _celda(p_2d)
	var mejor_id := -1
	var mejor_d := radio_max
	var mejor_fallback := -1
	var mejor_d_fb := radio_max

	for dz in range(-celda_r, celda_r + 1):
		for dx in range(-celda_r, celda_r + 1):
			var ids: Array = rejilla_nodos.get(Vector2i(c0.x + dx, c0.y + dz), [])
			for nid: int in ids:
				if (adyacencia[nid] as Array).is_empty():
					continue
				# Verificar que el nodo tenga al menos una arista habilitada.
				var tiene_activa := false
				for ar: Dictionary in adyacencia[nid]:
					if bool(ar.habilitada):
						tiene_activa = true
						break
				if not tiene_activa:
					continue
				var np: Vector3 = nodos[nid].pos
				var d := posicion.distance_to(np)
				if d >= mejor_d_fb:
					continue
				var np_2d := Vector2(np.x, np.z)
				var bloqueado_obs := d > 0.35 and not _primer_obstaculo_en_segmento(p_2d, np_2d, int(nodos[nid].edificio_id)).is_empty()
				if bloqueado_obs:
					continue
				if d < mejor_d and not _segmento_cruza_calzada(p_2d, np_2d, -1):
					mejor_d = d
					mejor_id = nid
				if d < mejor_d_fb:
					mejor_d_fb = d
					mejor_fallback = nid

	if mejor_id >= 0:
		return {"ok": true, "posicion": nodos[mejor_id].pos, "nodo_id": mejor_id, "motivo": ""}
	if mejor_fallback >= 0 and mejor_d_fb <= 3.5:
		return {"ok": true, "posicion": nodos[mejor_fallback].pos, "nodo_id": mejor_fallback, "motivo": ""}
	return {"ok": false, "posicion": posicion, "nodo_id": -1, "motivo": "fuera_de_red_peatonal"}


## A* con montículo binario sobre el grafo peatonal.
func calcular_ruta(origen: Vector3, destino: Vector3, opciones: Dictionary = {}) -> Dictionary:
	if nodos.is_empty():
		return {"ok": false, "puntos": PackedVector3Array(), "distancia_m": 0.0, "motivo": "red_vacia"}

	var proy_o := proyectar_punto(origen)
	if not bool(proy_o.ok):
		return {"ok": false, "puntos": PackedVector3Array(), "distancia_m": 0.0, "motivo": "origen_inaccesible:" + str(proy_o.motivo)}
	var proy_d := proyectar_punto(destino)
	if not bool(proy_d.ok):
		return {"ok": false, "puntos": PackedVector3Array(), "distancia_m": 0.0, "motivo": "destino_inaccesible:" + str(proy_d.motivo)}

	var inicio: int = int(proy_o.nodo_id)
	var meta: int = int(proy_d.nodo_id)
	if inicio == meta:
		var pts := PackedVector3Array([nodos[inicio].pos])
		return {"ok": true, "puntos": pts, "distancia_m": 0.0, "motivo": "", "cruces_en_ruta": []}

	var solo_cebra := bool(opciones.get("solo_cebra", false))
	var penalizar_cruce := float(opciones.get("penalizacion_cruce", 2.0))
	var tramo_evitado: PackedVector3Array = opciones.get("evitar_tramo", PackedVector3Array())
	var cruce_evitado := str(opciones.get("evitar_cruce", ""))
	var pos_meta: Vector3 = nodos[meta].pos

	var n_total := nodos.size()
	var g_score := PackedFloat32Array()
	g_score.resize(n_total)
	g_score.fill(INF)
	var padre := PackedInt32Array()
	padre.resize(n_total)
	padre.fill(-1)
	var cerrado := PackedByteArray()
	cerrado.resize(n_total)
	cerrado.fill(0)

	# Montículo binario paralelo (ids + f_scores).
	var heap_n := PackedInt32Array()
	var heap_f := PackedFloat32Array()
	g_score[inicio] = 0.0
	_heap_push(heap_n, heap_f, inicio, nodos[inicio].pos.distance_to(pos_meta))

	var encontrado := false
	while heap_n.size() > 0:
		var actual := _heap_pop(heap_n, heap_f)
		if actual == meta:
			encontrado = true
			break
		if cerrado[actual] == 1:
			continue
		cerrado[actual] = 1
		var g_act := g_score[actual]

		for ar: Dictionary in adyacencia[actual]:
			if not bool(ar.habilitada):
				continue
			var cid := str(ar.cruce_id)
			if not cruce_evitado.is_empty() and cid == cruce_evitado:
				continue
			if solo_cebra and not cid.is_empty():
				var c_info: Dictionary = cruces_por_id.get(cid, {})
				if not bool(c_info.get("tiene_cebra", false)):
					continue
			var vec := int(ar.destino)
			if tramo_evitado.size() == 2:
				var a: Vector3 = nodos[actual].pos
				var b: Vector3 = nodos[vec].pos
				if (
					(a.is_equal_approx(tramo_evitado[0]) and b.is_equal_approx(tramo_evitado[1]))
					or (a.is_equal_approx(tramo_evitado[1]) and b.is_equal_approx(tramo_evitado[0]))
				):
					continue
			if cerrado[vec] == 1:
				continue
			var extra := penalizar_cruce if not cid.is_empty() else 0.0
			var tentativo := g_act + float(ar.costo) + extra
			if tentativo < g_score[vec]:
				g_score[vec] = tentativo
				padre[vec] = actual
				var h := (nodos[vec].pos as Vector3).distance_to(pos_meta)
				_heap_push(heap_n, heap_f, vec, tentativo + h)

	if not encontrado:
		return {"ok": false, "puntos": PackedVector3Array(), "distancia_m": 0.0, "motivo": "sin_conexion_entre_origen_y_destino"}

	# Reconstruir secuencia de nodos y recopilar cruces atravesados.
	var secuencia: Array[int] = []
	var cur := meta
	while cur >= 0:
		secuencia.append(cur)
		cur = padre[cur]
	secuencia.reverse()

	var puntos := PackedVector3Array()
	var cruces_en_ruta: Array[Dictionary] = []
	var distancia := 0.0
	for i in secuencia.size():
		var nid := secuencia[i]
		var p: Vector3 = nodos[nid].pos
		if i > 0:
			var prev_nid := secuencia[i - 1]
			distancia += (nodos[prev_nid].pos as Vector3).distance_to(p)
			var cid := _obtener_cruce_entre(prev_nid, nid)
			if not cid.is_empty() and cruces_por_id.has(cid):
				cruces_en_ruta.append({
					"cruce_id": cid,
					"indice_entrada": i - 1,
					"indice_salida": i,
					"cruce": cruces_por_id[cid],
				})
		puntos.append(p)

	return {
		"ok": true,
		"puntos": puntos,
		"distancia_m": snappedf(distancia, 0.01),
		"motivo": "",
		"cruces_en_ruta": cruces_en_ruta,
	}


## Aplica o retira un bloqueo dinámico AABB sobre las aristas afectadas en la rejilla espacial.
func establecer_bloqueo(id: StringName, limites: AABB, activo: bool) -> int:
	if activo:
		if bloqueos_dinamicos.has(id):
			_aplicar_bloqueo_a_aristas(id, bloqueos_dinamicos[id], false)
		bloqueos_dinamicos[id] = limites
		return _aplicar_bloqueo_a_aristas(id, limites, true)
	else:
		if not bloqueos_dinamicos.has(id):
			return 0
		var previo: AABB = bloqueos_dinamicos[id]
		bloqueos_dinamicos.erase(id)
		return _aplicar_bloqueo_a_aristas(id, previo, false)


func _aplicar_bloqueo_a_aristas(id: StringName, limites: AABB, activar: bool) -> int:
	var afectadas := 0
	var lim_expand := limites.grow(RADIO_PEATON)
	var min_c := _celda(Vector2(lim_expand.position.x, lim_expand.position.z))
	var max_c := _celda(Vector2(lim_expand.end.x, lim_expand.end.z))
	var visitadas := {}

	for cz in range(min_c.y, max_c.y + 1):
		for cx in range(min_c.x, max_c.x + 1):
			var pares: Array = rejilla_aristas.get(Vector2i(cx, cz), [])
			for par: Vector2i in pares:
				if visitadas.has(par):
					continue
				visitadas[par] = true
				var u := par.x
				var idx := par.y
				if u < 0 or u >= adyacencia.size():
					continue
				var lista: Array = adyacencia[u]
				if idx < 0 or idx >= lista.size():
					continue
				var ar: Dictionary = lista[idx]
				var v := int(ar.destino)
				if not _segmento_intersecta_aabb(nodos[u].pos, nodos[v].pos, lim_expand):
					continue
				var dyn: Array = ar.bloqueos_dyn
				if activar:
					if not (id in dyn):
						dyn.append(id)
					if bool(ar.habilitada):
						ar.habilitada = false
						afectadas += 1
				else:
					dyn.erase(id)
					if dyn.is_empty() and bool(ar.habilitada_base):
						ar.habilitada = true
						afectadas += 1
	return afectadas


## Permite abrir o cerrar un portón registrado por su ID sin reconstruir toda la red.
func establecer_estado_porton(porton_id: StringName, abierta: bool) -> int:
	if portones_por_id.has(porton_id):
		portones_por_id[porton_id]["abierta"] = abierta
	var afectadas := 0
	for u in adyacencia.size():
		for ar: Dictionary in adyacencia[u]:
			if ar.bloqueo_id == porton_id:
				ar.habilitada_base = abierta
				var nuevo := abierta and (ar.bloqueos_dyn as Array).is_empty()
				if bool(ar.habilitada) != nuevo:
					ar.habilitada = nuevo
					afectadas += 1
	# Actualizar estado en accesos_por_edificio.
	for eid: Variant in accesos_por_edificio:
		for acc: Dictionary in accesos_por_edificio[eid]:
			if StringName(acc.get("id", "")) == porton_id or str(acc.get("motivo", "")).contains(str(porton_id)):
				acc["habilitado"] = abierta
				acc["clasificacion"] = "acceso_edificio" if abierta else "acceso_bloqueado"
				acc["motivo"] = "" if abierta else "Portón cerrado (%s)" % str(porton_id)
	return afectadas


func _agregar_nodo(pos: Vector3, tipo: String, via_id: int, lado: float, edificio_id: int, meta: Dictionary) -> int:
	var id := nodos.size()
	nodos.append({
		"id": id,
		"pos": pos,
		"tipo": tipo,
		"via_id": via_id,
		"lado": lado,
		"edificio_id": edificio_id,
		"meta": meta,
	})
	adyacencia.append([])
	var c := _celda(Vector2(pos.x, pos.z))
	if not rejilla_nodos.has(c):
		rejilla_nodos[c] = []
	(rejilla_nodos[c] as Array).append(id)
	return id


func _agregar_arista_bidireccional(
	a: int,
	b: int,
	dist: float,
	tipo: String,
	habilitada: bool,
	cruce_id: String,
	bloqueo_id: StringName,
	pendiente: float,
	via_id: int
) -> void:
	var factor_pend := 1.0 + clampf(pendiente * 1.5, 0.0, 0.8)
	var costo := dist * factor_pend
	_agregar_arista_dirigida(a, b, dist, costo, tipo, habilitada, cruce_id, bloqueo_id, pendiente, via_id)
	_agregar_arista_dirigida(b, a, dist, costo, tipo, habilitada, cruce_id, bloqueo_id, pendiente, via_id)


func _agregar_arista_dirigida(
	u: int,
	v: int,
	dist: float,
	costo: float,
	tipo: String,
	habilitada: bool,
	cruce_id: String,
	bloqueo_id: StringName,
	pendiente: float,
	via_id: int
) -> void:
	var lista: Array = adyacencia[u]
	var idx := lista.size()
	lista.append({
		"destino": v,
		"distancia": dist,
		"costo": costo,
		"tipo": tipo,
		"habilitada": habilitada,
		"habilitada_base": habilitada,
		"cruce_id": cruce_id,
		"bloqueo_id": bloqueo_id,
		"bloqueos_dyn": [],
		"pendiente": pendiente,
		"via_id": via_id,
	})
	total_aristas += 1
	var pa: Vector3 = nodos[u].pos
	var pb: Vector3 = nodos[v].pos
	var c0 := _celda(Vector2(minf(pa.x, pb.x), minf(pa.z, pb.z)))
	var c1 := _celda(Vector2(maxf(pa.x, pb.x), maxf(pa.z, pb.z)))
	var ref := Vector2i(u, idx)
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c := Vector2i(cx, cz)
			if not rejilla_aristas.has(c):
				rejilla_aristas[c] = []
			(rejilla_aristas[c] as Array).append(ref)


func _obtener_cruce_entre(u: int, v: int) -> String:
	for ar: Dictionary in adyacencia[u]:
		if int(ar.destino) == v and not str(ar.cruce_id).is_empty():
			return str(ar.cruce_id)
	return ""


func _nodo_mas_cercano_en_cadena(cadena: Array, s_objetivo: float) -> int:
	if cadena.is_empty():
		return -1
	var mejor_id := -1
	var mejor_ds := INF
	for item: Dictionary in cadena:
		var ds := absf(float(item.s) - s_objetivo)
		if ds < mejor_ds:
			mejor_ds = ds
			mejor_id = int(item.nodo_id)
	return mejor_id


func _buscar_nodo_vereda_mismo_lado(pos: Vector3, via_id: int, lado: float, radio: float) -> int:
	var p2 := Vector2(pos.x, pos.z)
	var c0 := _celda(p2)
	var r := ceili(radio / CELDA_ESPACIAL)
	var mejor_id := -1
	var mejor_d := radio
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			for nid: int in rejilla_nodos.get(Vector2i(c0.x + dx, c0.y + dz), []):
				var nd: Dictionary = nodos[nid]
				if nd.tipo not in ["vereda", "rotonda", "esquina"]:
					continue
				if via_id > 0 and int(nd.via_id) == via_id and lado != 0.0 and signf(float(nd.lado)) != signf(lado):
					continue
				var d := pos.distance_to(nd.pos)
				if d < mejor_d and not _segmento_cruza_calzada(p2, Vector2(nd.pos.x, nd.pos.z), -1):
					mejor_d = d
					mejor_id = nid
	return mejor_id


func _buscar_nodo_vereda_accesible(pos: Vector3, via_pref: int, ignorar_eid: int) -> int:
	var p2 := Vector2(pos.x, pos.z)
	var c0 := _celda(p2)
	var r := ceili(DIST_ENLACE_VEREDA_MAX / CELDA_ESPACIAL)
	var mejor_id := -1
	var mejor_score := INF

	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			for nid: int in rejilla_nodos.get(Vector2i(c0.x + dx, c0.y + dz), []):
				var nd: Dictionary = nodos[nid]
				if nd.tipo not in ["vereda", "rotonda", "esquina", "cruce_espera"]:
					continue
				var np: Vector3 = nd.pos
				var d := pos.distance_to(np)
				if d > DIST_ENLACE_VEREDA_MAX:
					continue
				var np2 := Vector2(np.x, np.z)
				if _segmento_cruza_calzada(p2, np2, -1):
					continue
				var bonus := 0.0 if (via_pref > 0 and int(nd.via_id) == via_pref) else 2.5
				var score := d + bonus
				if score < mejor_score:
					mejor_score = score
					mejor_id = nid
	return mejor_id


func _ajustar_punto_en_vereda(pos: Vector3, normal_ext: Vector2, ancho_vereda: float) -> Dictionary:
	var p2 := Vector2(pos.x, pos.z)
	if not _punto_obstruido(p2, -1):
		return {"valido": true, "pos": pos}
	var max_lat := maxf(0.35, ancho_vereda * 0.45)
	for s: float in [1.0, -1.0]:
		for step: float in [0.35, max_lat]:
			var cand := p2 + normal_ext * s * step
			if not _punto_en_alguna_calzada(cand, 0.15) and not _punto_obstruido(cand, -1):
				return {"valido": true, "pos": Vector3(cand.x, _altura(cand.x, cand.y), cand.y)}
	return {"valido": false, "pos": pos}


func _punto_en_calzada_ajena(p: Vector2, ignorar_via: int, margen: float) -> bool:
	for v: Dictionary in _vias_por_celda.get(_celda(p), []):
		if int(v.get("id", -1)) == ignorar_via:
			continue
		var caja: Rect2 = v.get("caja", Rect2())
		if not caja.grow(4.0).has_point(p):
			continue
		var curva: Curve2D = v.curva
		var q := curva.get_closest_point(p)
		if p.distance_to(q) < float(v.calzada) * 0.5 + margen:
			return true
	return false


func _punto_en_alguna_calzada(p: Vector2, margen: float) -> bool:
	return _punto_en_calzada_ajena(p, -999, margen)


func _segmento_cruza_calzada(a: Vector2, b: Vector2, ignorar_via: int) -> bool:
	var dist := a.distance_to(b)
	if dist < 0.25:
		return false
	var pasos := maxi(2, ceili(dist / 1.1))
	for i in range(1, pasos):
		var t := float(i) / float(pasos)
		var p := a.lerp(b, t)
		if _punto_en_calzada_ajena(p, ignorar_via, -MARGEN_CALZADA_PROHIBIDA):
			return true
	return false


func _indexar_solidos() -> void:
	for obs: Dictionary in obstaculos:
		# Las poses vehiculares vienen del adaptador cada cuadro.
		if str(obs.get("tipo", "")) in ["vehiculo_estacionado", "porton_cerrado"]:
			continue
		_indexar_huella(_solidos_por_celda, obs)
	for id: StringName in portones_por_id:
		var porton: Dictionary = portones_por_id[id]
		var a: Vector3 = porton.get("a", Vector3.ZERO)
		var b: Vector3 = porton.get("b", Vector3.ZERO)
		var eje := Vector2(b.x - a.x, b.z - a.z)
		if eje.length_squared() < 0.0001:
			continue
		_indexar_huella(_solidos_por_celda, {
			"id": id,
			"tipo": "porton_cerrado",
			"centro": Vector2(a.x + b.x, a.z + b.z) * 0.5,
			"eje": eje.normalized(),
			"mitad": Vector2(float(porton.get("ancho", eje.length())) * 0.5, 0.14),
			"base": minf(a.y, b.y),
			"alto": float(porton.get("alto", 1.8)),
		})


func _indexar_huella(indice: Dictionary, obs: Dictionary) -> void:
	var centro: Vector2 = obs.get("centro", Vector2.ZERO)
	var mitad: Vector2 = obs.get("mitad", Vector2.ONE)
	var eje: Vector2 = obs.get("eje", Vector2.RIGHT)
	var extension := eje.abs() * mitad.x + Vector2(eje.y, eje.x).abs() * mitad.y
	_indexar_region(indice, Rect2(centro - extension, extension * 2.0), obs)


func _indexar_region(indice: Dictionary, region: Rect2, obs: Dictionary) -> void:
	var desde := _celda(region.position)
	var hasta := _celda(region.end)
	for z in range(desde.y, hasta.y + 1):
		for x in range(desde.x, hasta.x + 1):
			var clave := Vector2i(x, z)
			if not indice.has(clave):
				indice[clave] = []
			(indice[clave] as Array).append(obs)


func percibir_entorno(pos: Vector3, radio: float) -> Dictionary:
	var p := Vector2(pos.x, pos.z)
	var margen := Vector2.ONE * radio
	var desde := _celda(p - margen)
	var hasta := _celda(p + margen)
	var observados := {}
	var vias := {}
	for z in range(desde.y, hasta.y + 1):
		for x in range(desde.x, hasta.x + 1):
			var celda := Vector2i(x, z)
			for obs: Dictionary in _solidos_por_celda.get(celda, []):
				if observados.size() >= 12:
					break
				var centro: Vector2 = obs.centro
				var mitad: Vector2 = obs.mitad
				if p.distance_to(centro) > radio + mitad.length():
					continue
				var id := str(obs.get("id", "solido"))
				var abierto := bool(portones_por_id.get(StringName(id), {}).get("abierta", false))
				observados[id] = {"tipo": obs.get("tipo", "solido"), "posicion": centro, "abierto": abierto}
			for via: Dictionary in _vias_por_celda.get(celda, []):
				if vias.size() >= 8:
					break
				var curva: Curve2D = via.curva
				if curva.get_closest_point(p).distance_to(p) <= radio + float(via.get("calzada", 0.0)) * 0.5:
					vias[int(via.id)] = str(via.get("tipo", "calle"))
	var sobre_calzada := _punto_en_alguna_calzada(p, 0.0)
	var terreno := "calzada" if sobre_calzada else "terreno"
	for idx: int in rejilla_nodos.get(_celda(p), []):
		var n: Dictionary = nodos[idx]
		if str(n.tipo) == "vereda" and pos.distance_squared_to(n.pos) < 4.0 and not sobre_calzada:
			terreno = "vereda"
			break
	var inclinacion := Vector2(
		_altura(pos.x + 0.5, pos.z) - _altura(pos.x - 0.5, pos.z),
		_altura(pos.x, pos.z + 0.5) - _altura(pos.x, pos.z - 0.5)
	).length()
	return {"obstaculos": observados, "vias": vias, "superficie": terreno, "pendiente": inclinacion}


func transitable_desvio(origen: Vector3, destino: Vector3, alto: float, radio: float) -> bool:
	var a := Vector2(origen.x, origen.z)
	var b := Vector2(destino.x, destino.z)
	var radio_xz := Vector2.ONE * radio
	var limite := _limites_terreno.grow(-radio)
	if _limites_terreno.has_area() and not (limite.has_point(a) and limite.has_point(b)):
		return false
	var desde := _celda(a.min(b) - radio_xz)
	var hasta := _celda(a.max(b) + radio_xz)
	for z in range(desde.y, hasta.y + 1):
		for x in range(desde.x, hasta.x + 1):
			for parcela: Dictionary in _parcelas_por_celda.get(Vector2i(x, z), []):
				if BarridoPeatonal.intersecta(a, b, parcela.centro, parcela.eje, parcela.mitad, radio):
					return false
	var muestras := maxi(1, ceili(a.distance_to(b) / 0.35))
	var anterior := Vector3(a.x, _altura(a.x, a.y), a.y)
	if _punto_en_alguna_calzada(a, radio * 0.5):
		return false
	for i in range(1, muestras + 1):
		var xz := a.lerp(b, float(i) / float(muestras))
		if _punto_en_alguna_calzada(xz, radio * 0.5):
			return false
		var actual := Vector3(xz.x, _altura(xz.x, xz.y), xz.y)
		var medida := Vector2(anterior.x, anterior.z).distance_to(xz)
		if absf(actual.y - anterior.y) > medida * MAX_PENDIENTE_PEATONAL + 0.01:
			return false
		if not detectar_solido_en_paso(anterior, actual, alto, radio).is_empty():
			return false
		anterior = actual
	return true


## Comprueba la huella barrida contra la geometr?a registrada en el mundo.
func detectar_solido_en_paso(origen: Vector3, destino: Vector3, alto: float, radio: float) -> String:
	var a := Vector2(origen.x, origen.z)
	var b := Vector2(destino.x, destino.z)
	var extension := Vector2.ONE * radio
	var desde := _celda(a.min(b) - extension)
	var hasta := _celda(a.max(b) + extension)
	var pies := minf(origen.y, destino.y)
	var cabeza := maxf(origen.y, destino.y) + alto
	for z in range(desde.y, hasta.y + 1):
		for x in range(desde.x, hasta.x + 1):
			for obs: Dictionary in _solidos_por_celda.get(Vector2i(x, z), []):
				var base := float(obs.get("base", 0.0))
				if base >= cabeza or base + float(obs.get("alto", 2.0)) <= pies:
					continue
				if str(obs.get("tipo", "")) == "porton_cerrado":
					var porton: Dictionary = portones_por_id.get(StringName(obs.id), {})
					if bool(porton.get("abierta", false)):
						continue
				if BarridoPeatonal.intersecta(a, b, obs.centro, obs.eje, obs.mitad, radio, true):
					return str(obs.get("id", obs.get("tipo", "solido")))
	for id: StringName in bloqueos_dinamicos:
		var box: AABB = bloqueos_dinamicos[id]
		if box.position.y >= cabeza or box.end.y <= pies:
			continue
		var centro := box.get_center()
		var mitad := Vector2(box.size.x, box.size.z) * 0.5
		if BarridoPeatonal.intersecta(a, b, Vector2(centro.x, centro.z), Vector2.RIGHT, mitad, radio, true):
			return str(id)
	return ""


func punto_obstruido_peaton(p: Vector2) -> bool:
	var posicion := Vector3(p.x, _altura(p.x, p.y), p.y)
	return not detectar_solido_en_paso(posicion, posicion, 1.70, RADIO_PEATON).is_empty()


func _punto_obstruido(p: Vector2, ignorar_eid: int) -> bool:
	for obs: Dictionary in obstaculos:
		if ignorar_eid >= 0 and int(obs.get("edificio_id", -1)) == ignorar_eid and str(obs.get("tipo", "")) == "edificio":
			continue
		if _punto_en_obb(p, obs, RADIO_PEATON):
			return true
	return false


func _primer_obstaculo_en_segmento(a: Vector2, b: Vector2, ignorar_eid: int) -> Dictionary:
	var dist := a.distance_to(b)
	if dist < 0.05:
		return {}
	var pasos := maxi(2, ceili(dist / 0.45))
	for obs: Dictionary in obstaculos:
		if ignorar_eid >= 0 and int(obs.get("edificio_id", -1)) == ignorar_eid and str(obs.get("tipo", "")) == "edificio":
			continue
		var c: Vector2 = obs.get("centro", Vector2.ZERO)
		var m: Vector2 = obs.get("mitad", Vector2.ONE)
		var r_bound := m.length() + RADIO_PEATON + 0.2
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c) > r_bound * r_bound:
			continue
		for i in range(1, pasos):
			var p := a.lerp(b, float(i) / float(pasos))
			if _punto_en_obb(p, obs, RADIO_PEATON * 0.75):
				return obs
	return {}


func _buscar_porton_en_tramo(a: Vector2, b: Vector2) -> Dictionary:
	for pid: StringName in portones_por_id:
		var p: Dictionary = portones_por_id[pid]
		var pa3: Vector3 = p.get("a", Vector3.ZERO)
		var pb3: Vector3 = p.get("b", Vector3.ZERO)
		var pa := Vector2(pa3.x, pa3.z)
		var pb := Vector2(pb3.x, pb3.z)
		if Geometry2D.segment_intersects_segment(a, b, pa, pb) != null:
			return p
		var c3: Vector3 = p.get("centro", Vector3.ZERO)
		var c2 := Vector2(c3.x, c3.z)
		if Geometry2D.get_closest_point_to_segment(c2, a, b).distance_to(c2) <= maxf(0.85, float(p.get("ancho", 1.0)) * 0.55):
			return p
	return {}


static func _punto_en_obb(p: Vector2, obs: Dictionary, margen: float) -> bool:
	var c: Vector2 = obs.get("centro", Vector2.ZERO)
	var eje: Vector2 = obs.get("eje", Vector2.RIGHT)
	var normal := Vector2(-eje.y, eje.x)
	var mitad: Vector2 = obs.get("mitad", Vector2(0.3, 0.3))
	var rel := p - c
	var lx := absf(rel.dot(eje))
	var ly := absf(rel.dot(normal))
	return lx <= mitad.x + margen and ly <= mitad.y + margen


static func _segmento_intersecta_aabb(a: Vector3, b: Vector3, box: AABB) -> bool:
	if box.has_point(a) or box.has_point(b):
		return true
	var dir := b - a
	var tmin := 0.0
	var tmax := 1.0
	for axis in 3:
		var o := a[axis]
		var d := dir[axis]
		var bmin := box.position[axis]
		var bmax := box.end[axis]
		if absf(d) < 0.00001:
			if o < bmin or o > bmax:
				return false
		else:
			var t1 := (bmin - o) / d
			var t2 := (bmax - o) / d
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return false
	return true


func _altura(x: float, z: float) -> float:
	if altura_fn.is_valid():
		return float(altura_fn.call(x, z))
	return 0.0


static func _celda(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELDA_ESPACIAL), floori(p.y / CELDA_ESPACIAL))


static func _heap_push(heap_n: PackedInt32Array, heap_f: PackedFloat32Array, nodo: int, f: float) -> void:
	var i := heap_n.size()
	heap_n.append(nodo)
	heap_f.append(f)
	while i > 0:
		var p := (i - 1) >> 1
		if heap_f[p] <= heap_f[i]:
			break
		var tn := heap_n[p]
		var tf := heap_f[p]
		heap_n[p] = heap_n[i]
		heap_f[p] = heap_f[i]
		heap_n[i] = tn
		heap_f[i] = tf
		i = p


static func _heap_pop(heap_n: PackedInt32Array, heap_f: PackedFloat32Array) -> int:
	var res := heap_n[0]
	var last := heap_n.size() - 1
	if last == 0:
		heap_n.resize(0)
		heap_f.resize(0)
		return res
	heap_n[0] = heap_n[last]
	heap_f[0] = heap_f[last]
	heap_n.resize(last)
	heap_f.resize(last)
	var i := 0
	while true:
		var l := (i << 1) + 1
		var r := l + 1
		var menor := i
		if l < last and heap_f[l] < heap_f[menor]:
			menor = l
		if r < last and heap_f[r] < heap_f[menor]:
			menor = r
		if menor == i:
			break
		var tn := heap_n[i]
		var tf := heap_f[i]
		heap_n[i] = heap_n[menor]
		heap_f[i] = heap_f[menor]
		heap_n[menor] = tn
		heap_f[menor] = tf
		i = menor
	return res
