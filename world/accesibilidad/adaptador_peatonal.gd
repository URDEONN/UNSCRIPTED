extends RefCounted
class_name AdaptadorPeatonal
## Traduce la representación real del mundo 02E.4 (Ciudad, Comarca, ConstructorCierres,
## Viviendas Personalizadas, Mobiliario, Demarcaciones y Tránsito) al esquema interno
## consumido por NavegacionPeatonal sin duplicar geometría urbana ni modificar sistemas
## compartidos.

const ComarcaPeatonal := preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
const Cruces = preload("res://world/urbanismo/vial_02e/cruces.gd")

const RADIO_OBSTACULO_MOBILIARIO := {
	"arbol_urbano": 0.45,
	"poste_electrico": 0.28,
	"farol": 0.24,
	"banca": 0.65,
	"basurero": 0.28,
	"bolardo": 0.18,
	"jardinera": 0.68,
	"fuente_agua": 1.65,
	"barrera_vial": 0.55,
	"letrero_calle": 0.24,
	"hidrante": 0.24,
	"kiosco": 1.6,
	"juegos_plaza": 1.8,
	"reloj_plaza": 0.6,
	"bandera": 0.25,
	"bicicletero": 0.65,
	"reja": 0.45,
}

const OFFSET_ID_PERSONALIZADA := 100000


## Extrae el esquema interno completo desde un árbol de escena real (p. ej. rural.tscn / Barrio.tscn).
func extraer(raiz_mundo: Node) -> Dictionary:
	if raiz_mundo == null:
		return esquema_vacio("raiz_mundo nula")
	var ciudad: Variant = _buscar_ciudad(raiz_mundo)
	var cierres: Variant = _buscar_propiedad(raiz_mundo, "constructor_cierres")
	var trafico: Variant = _buscar_propiedad(raiz_mundo, "trafico")
	var demarcaciones: Variant = null
	var ed: Variant = _buscar_propiedad(raiz_mundo, "editor")
	if ed != null and _tiene_propiedad(ed, "demarcaciones"):
		demarcaciones = ed.get("demarcaciones")
	var tiempo_sim := 0.0
	if _tiene_propiedad(raiz_mundo, "tiempo"):
		tiempo_sim = float(raiz_mundo.get("tiempo"))
	elif _tiene_propiedad(raiz_mundo, "reloj"):
		var rel: Variant = raiz_mundo.get("reloj")
		if rel != null and _tiene_propiedad(rel, "segundos"):
			tiempo_sim = float(rel.get("segundos"))
	if ciudad == null:
		return esquema_vacio("No se encontró instancia de Ciudad en raiz_mundo")
	return extraer_desde_ciudad(ciudad, cierres, trafico, demarcaciones, tiempo_sim)


## Extrae el esquema interno directamente desde una instancia de Ciudad y colaboradores opcionales.
func extraer_desde_ciudad(
	ciudad: RefCounted,
	constructor_cierres: Variant = null,
	trafico: Variant = null,
	demarcaciones: Variant = null,
	tiempo_sim: float = 0.0
) -> Dictionary:
	if ciudad == null:
		return esquema_vacio("ciudad nula")

	var altura_fn := Callable()
	if _tiene_propiedad(ciudad, "mapa") and ciudad.mapa != null:
		altura_fn = Callable(ciudad.mapa, "altura")
	else:
		altura_fn = func(_x: float, _z: float) -> float: return 0.0

	var datos := {
		"esquema_version": 1,
		"revision_mundo": int(ciudad.revision),
		"tiempo_sim": tiempo_sim,
		"altura_fn": altura_fn,
		"limites_terreno": Rect2(
			Vector2.ONE * (-ComarcaPeatonal.RADIO), Vector2.ONE * (ComarcaPeatonal.RADIO * 2)
		),
		"vias": [],
		"nodos_viales": {},
		"brazos_por_nodo": {},
		"esquinas_por_nodo": {},
		"pasos_peatonales": [],
		"semaforos": {},
		"edificios": [],
		"parcelas": [],
		"portones": [],
		"paraderos": [],
		"obstaculos": [],
		"vehiculos_activos": [],
		"limitaciones": [],
		"limites": AABB(Vector3(-256.0, -32.0, -256.0), Vector3(512.0, 128.0, 512.0)),
	}

	_extraer_vias_y_cruces(ciudad, datos, altura_fn, demarcaciones, tiempo_sim)
	_extraer_portones_y_cierres(ciudad, constructor_cierres, datos, altura_fn)
	_extraer_edificios_y_parcelas(ciudad, datos, altura_fn)
	_extraer_mobiliario_y_paraderos(ciudad, datos, altura_fn)
	_extraer_vehiculos(trafico, datos)

	if trafico == null:
		datos["limitaciones"].append("Sin instancia de Transito conectada: ocupación vehicular en cruces no disponible desde el mundo.")
	else:
		datos["limitaciones"].append("Transito 02E.4 no implementa cesión automática vehicular ante peatones; la seguridad se evalúa por lectura de poses y semáforos.")

	return datos


static func esquema_vacio(motivo := "") -> Dictionary:
	return {
		"esquema_version": 1,
		"revision_mundo": 0,
		"tiempo_sim": 0.0,
		"altura_fn": func(_x: float, _z: float) -> float: return 0.0,
		"vias": [],
		"nodos_viales": {},
		"brazos_por_nodo": {},
		"esquinas_por_nodo": {},
		"pasos_peatonales": [],
		"semaforos": {},
		"edificios": [],
		"parcelas": [],
		"portones": [],
		"paraderos": [],
		"obstaculos": [],
		"vehiculos_activos": [],
		"limitaciones": [motivo] if not motivo.is_empty() else [],
		"limites": AABB(Vector3(-256.0, -32.0, -256.0), Vector3(512.0, 128.0, 512.0)),
	}


func _extraer_vias_y_cruces(
	ciudad: RefCounted,
	datos: Dictionary,
	altura_fn: Callable,
	demarcaciones: Variant,
	tiempo_sim: float
) -> void:
	var vias_out: Array[Dictionary] = []
	for vid_v: Variant in ciudad.vias:
		var vid := int(vid_v)
		var v: Dictionary = ciudad.vias[vid_v]
		var cfg: Dictionary = Trazado.acera(v)
		var curva: Curve2D = v.curva
		var cerrada := Trazado.cerrada(curva)
		vias_out.append({
			"id": vid,
			"tipo": str(v.get("tipo", "Calle")),
			"perfil": str(v.get("perfil", "doble")),
			"inversa": bool(v.get("inversa", false)),
			"curva": curva,
			"cerrada": cerrada,
			"largo": float(v.get("largo", curva.get_baked_length())),
			"calzada": float(v.get("calzada", 6.8)),
			"ancho": float(v.get("ancho", 9.8)),
			"acera_cfg": cfg,
			"cortes": (v.get("cortes", {}) as Dictionary).duplicate(),
			"tramos": (v.get("tramos", []) as Array).duplicate(true),
			"radios_borde": v.get("radios_borde", Vector2(INF, INF)),
			"caja": v.get("caja", Rect2()),
			"estado": str(v.get("estado", "Abierta")),
		})
	datos["vias"] = vias_out
	datos["nodos_viales"] = (ciudad.nodos as Dictionary).duplicate(true)

	var ctrl_trafico := ControlTrafico.new()
	var cebras_reales := {}
	if demarcaciones != null and demarcaciones.has_method("cebras_info"):
		for c_info: Dictionary in demarcaciones.call("cebras_info"):
			var ck := "%s|%d" % [str(c_info.get("nodo", Vector2i.ZERO)), int(c_info.get("via", -1))]
			cebras_reales[ck] = true

	var pasos_out: Array[Dictionary] = []
	var semaforos_out := {}
	var brazos_por_nodo := {}
	var esquinas_por_nodo := {}
	var pos_cebras: Array[Dictionary] = []

	for n_v: Variant in ciudad.nodos:
		var nodo: Vector2i = n_v
		var brazos := Ciudad.brazos_cruce(ciudad.vias, ciudad.nodos, nodo)
		brazos_por_nodo[nodo] = brazos
		esquinas_por_nodo[nodo] = Cruces.planificar(brazos)

		var tiene_semaforo := false
		var estado_por_via := {}
		if ciudad.controles_cruce.has(nodo):
			var ctrl: Dictionary = ciudad.controles_cruce[nodo]
			if str(ctrl.get("tipo", "")) == "semaforo":
				tiene_semaforo = true
				estado_por_via = _evaluar_semaforo_por_via(ciudad, ctrl_trafico, nodo, tiempo_sim)
				semaforos_out[nodo] = {
					"nodo": nodo,
					"tipo": "semaforo",
					"fase_offset": float(ctrl.get("fase_offset", 0.0)),
					"estado_por_via": estado_por_via,
					"tiempo_sim": tiempo_sim,
				}

		if brazos.size() < 2:
			continue

		for brazo: Dictionary in brazos:
			var v: Dictionary = brazo.via
			var vid := int(v.id)
			if vid <= 0 or str(v.tipo) == "Tierra":
				continue
			var cfg: Dictionary = Trazado.acera(v)
			if str(cfg.get("lado", "ninguno")) == "ninguno":
				continue
			var largo_brazo := float(brazo.largo_brazo)
			var d_cebra := float(brazo.d_cebra_centro)
			var largo := float(v.largo)
			if largo_brazo < d_cebra + 1.5:
				continue
			var s_corte := float(brazo.s_corte)
			var signo_h := float(brazo.signo_hacia)
			var s_c := clampf(s_corte - signo_h * d_cebra, 0.8, maxf(0.8, largo - 0.8))
			var marco := Trazado.marco(v.curva, s_c)
			var p_c: Vector2 = marco[0]
			var t_c: Vector2 = marco[1]
			var n_der: Vector2 = marco[2]

			# Evitar duplicados demasiado cercanos en la misma vía.
			var duplicado := false
			for prev: Dictionary in pos_cebras:
				if int(prev.via) == vid and (prev.p as Vector2).distance_to(p_c) < 6.5:
					duplicado = true
					break
			if duplicado:
				continue

			var w_der := Trazado.ancho_efectivo(v, cfg, 1.0)
			var w_izq := Trazado.ancho_efectivo(v, cfg, -1.0)
			# Solo crear paso si ambos lados tienen vereda o borde peatonal accesible.
			if w_der <= 0.05 or w_izq <= 0.05:
				continue

			var half_calz := float(v.calzada) * 0.5
			var pa_2d := p_c - n_der * (half_calz + minf(w_izq * 0.5, 0.75))
			var pb_2d := p_c + n_der * (half_calz + minf(w_der * 0.5, 0.75))
			var ya := float(altura_fn.call(pa_2d.x, pa_2d.y))
			var yb := float(altura_fn.call(pb_2d.x, pb_2d.y))
			var yc := float(altura_fn.call(p_c.x, p_c.y))

			var ck := "%s|%d" % [str(nodo), vid]
			var es_cebra := cebras_reales.has(ck) or _tiene_senal_paso(ciudad, p_c, 14.0) or tiene_semaforo or brazos.size() >= 3
			var luz_veh := str(estado_por_via.get(vid, ""))
			# El peatón cruza perpendicular a la vía `vid`: es seguro si la luz vehicular de `vid` está en rojo.
			var verde_peatonal := (not tiene_semaforo) or (luz_veh == "rojo")

			var paso_id := "cruce_%d_%d_%d_%d" % [nodo.x, nodo.y, vid, int(signo_h)]
			pasos_out.append({
				"id": paso_id,
				"nodo": nodo,
				"via_id": vid,
				"signo_hacia": int(signo_h),
				"s": s_c,
				"punto_a": Vector3(pa_2d.x, ya, pa_2d.y),
				"punto_b": Vector3(pb_2d.x, yb, pb_2d.y),
				"centro": Vector3(p_c.x, yc, p_c.y),
				"dir_calzada": t_c,
				"normal_cruce": n_der,
				"calzada": float(v.calzada),
				"ancho_paso": 2.4,
				"tiene_semaforo": tiene_semaforo,
				"tiene_cebra": es_cebra,
				"luz_vehicular": luz_veh,
				"fase_verde_peatonal": verde_peatonal,
			})
			pos_cebras.append({"via": vid, "p": p_c})

	# Pasos peatonales explícitos por señal fuera de intersecciones (p. ej. zona escolar / paso midblock).
	for s_v: Variant in ciudad.senales.values():
		var s: Dictionary = s_v
		var ts := str(s.get("tipo", ""))
		if ts not in ["paso_peatonal", "zona_escolar"]:
			continue
		var p_s: Vector2 = s.get("p", Vector2.ZERO)
		var ya_cubierto := false
		for prev: Dictionary in pos_cebras:
			if (prev.p as Vector2).distance_to(p_s) < 9.0:
				ya_cubierto = true
				break
		if ya_cubierto:
			continue
		var vid := int(s.get("via", -1))
		if vid <= 0 or not ciudad.vias.has(vid):
			var c_ref: Dictionary = ciudad.cerca(p_s)
			vid = int(c_ref.get("id", -1))
		if vid <= 0 or not ciudad.vias.has(vid):
			continue
		var v: Dictionary = ciudad.vias[vid]
		var cfg := Trazado.acera(v)
		var w_der := Trazado.ancho_efectivo(v, cfg, 1.0)
		var w_izq := Trazado.ancho_efectivo(v, cfg, -1.0)
		if w_der <= 0.05 or w_izq <= 0.05:
			continue
		var s_off := (v.curva as Curve2D).get_closest_offset(p_s)
		var marco := Trazado.marco(v.curva, s_off)
		var p_c: Vector2 = marco[0]
		var n_der: Vector2 = marco[2]
		var half_calz := float(v.calzada) * 0.5
		var pa_2d := p_c - n_der * (half_calz + minf(w_izq * 0.5, 0.75))
		var pb_2d := p_c + n_der * (half_calz + minf(w_der * 0.5, 0.75))
		pasos_out.append({
			"id": "cruce_senal_%d" % int(s.get("id", pasos_out.size())),
			"nodo": Vector2i(p_c.round()),
			"via_id": vid,
			"signo_hacia": 0,
			"s": s_off,
			"punto_a": Vector3(pa_2d.x, float(altura_fn.call(pa_2d.x, pa_2d.y)), pa_2d.y),
			"punto_b": Vector3(pb_2d.x, float(altura_fn.call(pb_2d.x, pb_2d.y)), pb_2d.y),
			"centro": Vector3(p_c.x, float(altura_fn.call(p_c.x, p_c.y)), p_c.y),
			"dir_calzada": marco[1],
			"normal_cruce": n_der,
			"calzada": float(v.calzada),
			"ancho_paso": 2.4,
			"tiene_semaforo": false,
			"tiene_cebra": true,
			"luz_vehicular": "",
			"fase_verde_peatonal": true,
		})
		pos_cebras.append({"via": vid, "p": p_c})

	datos["brazos_por_nodo"] = brazos_por_nodo
	datos["esquinas_por_nodo"] = esquinas_por_nodo
	datos["pasos_peatonales"] = pasos_out
	datos["semaforos"] = semaforos_out


func _evaluar_semaforo_por_via(
	ciudad: RefCounted,
	ctrl_trafico: ControlTrafico,
	nodo: Vector2i,
	tiempo_sim: float
) -> Dictionary:
	var out := {}
	if not ciudad.red or not ciudad.red.cruces.has(nodo):
		return out
	var cr: Dictionary = ciudad.red.cruces[nodo]
	for cid: String in cr.get("entradas", []):
		if not ciudad.red.carriles.has(cid):
			continue
		var carril: Dictionary = ciudad.red.carriles[cid]
		var vid := int(carril.get("via", -1))
		var luz := ctrl_trafico.estado_luz(ciudad, nodo, cid, tiempo_sim)
		if vid >= 0 and not luz.is_empty():
			# Si algún carril de la vía está verde o amarillo, prevalece sobre rojo.
			var prev := str(out.get(vid, ""))
			if prev.is_empty() or (prev == "rojo" and luz != "rojo"):
				out[vid] = luz
	return out


func _tiene_senal_paso(ciudad: RefCounted, centro: Vector2, radio: float) -> bool:
	for s: Dictionary in ciudad.senales.values():
		var ts := str(s.get("tipo", ""))
		if ts in ["paso_peatonal", "zona_escolar"] and (s.p as Vector2).distance_to(centro) <= radio:
			return true
	return false


func _extraer_portones_y_cierres(
	ciudad: RefCounted,
	constructor_cierres: Variant,
	datos: Dictionary,
	altura_fn: Callable
) -> void:
	var obstaculos: Array = datos["obstaculos"]
	var portones: Array = datos["portones"]

	# 1. Cajas de cierres ya registradas en Ciudad.
	var cajas_ciudad: Array = ciudad.get("cajas_cierres") if _tiene_propiedad(ciudad, "cajas_cierres") else []
	var idx_c := 0
	for c_v: Variant in cajas_ciudad:
		if not (c_v is Dictionary):
			continue
		var c: Dictionary = c_v
		# Las puertas abiertas/cerradas se registran explícitamente abajo si hay constructor_cierres.
		if c.has("abierta") and constructor_cierres != null:
			continue
		var centro: Vector2 = c.get("centro", Vector2.ZERO)
		var eje: Vector2 = _normalizar_eje_2d(c.get("eje", c.get("dir", Vector2.RIGHT)))
		var mitad: Vector2 = c.get("mitad", (c.get("tam", Vector2(1.0, 0.2)) as Vector2) * 0.5)
		var base := float(c.get("base", float(altura_fn.call(centro.x, centro.y))))
		var alto := float(c.get("alto", 1.8))
		obstaculos.append({
			"id": "cierre_%d" % idx_c,
			"tipo": str(c.get("tipo", "cerco")),
			"centro": centro,
			"eje": eje,
			"mitad": mitad,
			"base": base,
			"alto": alto,
		})
		idx_c += 1

	# 2. Portones/puertas funcionales desde ConstructorCierres.
	if constructor_cierres != null and constructor_cierres.has_method("exportar_estado"):
		var estado: Dictionary = constructor_cierres.call("exportar_estado")
		var lista_puertas: Array = []
		for cierre: Variant in estado.get("cierres", []):
			if cierre is Dictionary and cierre.get("accesos") is Array:
				lista_puertas.append_array(cierre.get("accesos"))
		for acc: Variant in estado.get("accesos", []):
			if acc is Dictionary and acc not in lista_puertas:
				lista_puertas.append(acc)
		var idx_p := 0
		for p_dict: Dictionary in lista_puertas:
			var arr_a: Array = p_dict.get("a", [0.0, 0.0, 0.0])
			var arr_b: Array = p_dict.get("b", [1.0, 0.0, 0.0])
			var a := Vector3(float(arr_a[0]), float(arr_a[1]), float(arr_a[2]))
			var b := Vector3(float(arr_b[0]), float(arr_b[1]), float(arr_b[2]))
			var centro_3d := (a + b) * 0.5
			var d_2d := Vector2(b.x - a.x, b.z - a.z)
			var largo := maxf(float(p_dict.get("ancho", 1.0)), d_2d.length())
			var dir_2d := d_2d.normalized() if d_2d.length() > 0.01 else Vector2.RIGHT
			var normal_2d := Vector2(-dir_2d.y, dir_2d.x)
			var abierta := bool(p_dict.get("abierta", false))
			var alto_p := float(p_dict.get("alto", 1.9))
			var p_id := StringName("porton_%d" % idx_p)
			var lim_min := Vector3(minf(a.x, b.x) - 0.35, minf(a.y, b.y) - 0.2, minf(a.z, b.z) - 0.35)
			var lim_max := Vector3(maxf(a.x, b.x) + 0.35, maxf(a.y, b.y) + alto_p, maxf(a.z, b.z) + 0.35)
			portones.append({
				"id": p_id,
				"edificio_id": -1,
				"a": a,
				"b": b,
				"centro": centro_3d,
				"eje": dir_2d,
				"normal": normal_2d,
				"ancho": largo,
				"alto": alto_p,
				"tipo": str(p_dict.get("tipo", "peatonal")),
				"abierta": abierta,
				"limites": AABB(lim_min, lim_max - lim_min),
			})
			if not abierta:
				obstaculos.append({
					"id": str(p_id),
					"tipo": "porton_cerrado",
					"centro": Vector2(centro_3d.x, centro_3d.z),
					"eje": dir_2d,
					"mitad": Vector2(largo * 0.5, 0.14),
					"base": centro_3d.y,
					"alto": alto_p,
					"bloqueo_id": p_id,
				})
			idx_p += 1


func _extraer_edificios_y_parcelas(ciudad: RefCounted, datos: Dictionary, altura_fn: Callable) -> void:
	var edificios: Array = datos["edificios"]
	var parcelas: Array = datos["parcelas"]
	var obstaculos: Array = datos["obstaculos"]
	var portones: Array = datos["portones"]

	# 1. Parcelas y obras procedurales.
	for o_v: Variant in ciudad.objetos.values():
		var o: Dictionary = o_v
		var clase := str(o.get("clase", ""))
		if clase == "solar":
			var pos_s: Vector2 = o.get("p", Vector2.ZERO)
			parcelas.append({
				"id": int(o.id),
				"posicion": Vector3(pos_s.x, float(altura_fn.call(pos_s.x, pos_s.y)), pos_s.y),
				"giro": float(o.get("giro", 0.0)),
				"tam": o.get("tam", Vector2(20.0, 20.0)),
				"via_id": int(o.get("via", -1)),
				"edificio_id": int(o.get("edificio", 0)),
				"acceso": o.get("acceso", pos_s),
				"frente": o.get("frente", pos_s),
			})
			continue
		if clase != "obra":
			continue

		var eid := int(o.id)
		var tipo := str(o.get("tipo", ""))
		var variante := int(o.get("variante", eid % 6))
		var pos_2d: Vector2 = o.get("p", Vector2.ZERO)
		var giro := float(o.get("giro", 0.0))
		var tam: Vector2 = o.get("tam", Vector2(10.0, 8.0))
		var vid := int(o.get("via", -1))
		var desc := CatEdif.descriptor(tipo, variante)
		var cat := "vivienda" if CatEdif.es_vivienda(tipo) else ("comercio" if tipo.begins_with("C") else "servicio")

		# Huella sólida del edificio (evitando bloquear zonas abiertas transitables).
		var huella_out: Array[Dictionary] = []
		var eje_x := Vector2.from_angle(giro)
		for hs: Dictionary in desc.get("huella_solida", []):
			var c_loc: Vector2 = hs.get("centro", Vector2.ZERO)
			var t_loc: Vector2 = hs.get("tam", tam)
			var c_w := CatEdif.local_a_mundo_2d(o, c_loc)
			var es_cerco := str(hs.get("id", "")) == "cerco_frente"
			if es_cerco:
				# Dividir cerco frontal alrededor de los vanos peatonales para no bloquear la puerta.
				var tramos_cerco := _dividir_cerco_frontal_por_puertas(o, hs, desc.get("puertas", []))
				for tc: Dictionary in tramos_cerco:
					huella_out.append(tc)
					obstaculos.append(tc)
			else:
				var caja := {
					"id": "edif_%d_%s" % [eid, str(hs.get("id", "cuerpo"))],
					"tipo": "edificio",
					"edificio_id": eid,
					"centro": c_w,
					"eje": eje_x,
					"mitad": t_loc * 0.5,
					"base": float(altura_fn.call(c_w.x, c_w.y)),
					"alto": float(hs.get("alto", 3.5)),
				}
				huella_out.append(caja)
				obstaculos.append(caja)

		# Accesos peatonales y vehiculares.
		var accesos_out: Array[Dictionary] = []
		var puertas: Array = desc.get("puertas", [])
		var accesos_p: Array = desc.get("accesos_peatonales", [])
		var tiene_via: bool = vid > 0 and (ciudad.vias as Dictionary).has(vid)
		var motivo_inacc := "" if tiene_via else "Sin vía peatonal asociada"

		for i in puertas.size():
			var pt: Dictionary = puertas[i]
			var p_loc: Vector2 = pt.get("pos", Vector2(0.0, tam.y * 0.5))
			var n_loc: Vector2 = pt.get("normal", Vector2(0.0, 1.0))
			var p_w := CatEdif.local_a_mundo_2d(o, p_loc)
			var n_w := n_loc.rotated(giro).normalized()
			# Punto umbral ligeramente frente a la puerta (0.55 m afuera de la fachada).
			var p_umbral := p_w + n_w * 0.55
			var p_terreno := p_umbral
			if i < accesos_p.size():
				var fin_loc: Vector2 = accesos_p[i].get("fin", p_loc)
				p_terreno = CatEdif.local_a_mundo_2d(o, fin_loc) + n_w * 0.35
			var y_u := float(altura_fn.call(p_umbral.x, p_umbral.y))
			var y_t := float(altura_fn.call(p_terreno.x, p_terreno.y))
			var acc_id := "edif_%d_%s" % [eid, str(pt.get("id", "puerta_%d" % i))]
			accesos_out.append({
				"id": acc_id,
				"edificio_id": eid,
				"posicion": Vector3(p_umbral.x, y_u, p_umbral.y),
				"posicion_terreno": Vector3(p_terreno.x, y_t, p_terreno.y),
				"normal": n_w,
				"tipo": "puerta",
				"clasificacion": "acceso_edificio",
				"habilitado": tiene_via,
				"motivo_bloqueo": motivo_inacc,
				"ancho": float(pt.get("ancho", 1.12)),
			})

		for av: Dictionary in desc.get("accesos_vehiculares", []):
			var av_w := CatEdif.local_a_mundo_2d(o, av.get("pos", Vector2.ZERO))
			var av_n := (av.get("normal", Vector2(0.0, 1.0)) as Vector2).rotated(giro).normalized()
			accesos_out.append({
				"id": "edif_%d_%s" % [eid, str(av.get("id", "veh"))],
				"edificio_id": eid,
				"posicion": Vector3(av_w.x, float(altura_fn.call(av_w.x, av_w.y)), av_w.y),
				"posicion_terreno": Vector3(av_w.x, float(altura_fn.call(av_w.x, av_w.y)), av_w.y),
				"normal": av_n,
				"tipo": "vehicular",
				"clasificacion": "acceso_vehicular",
				"habilitado": false, # Los peatones priorizan accesos peatonales.
				"motivo_bloqueo": "Acceso vehicular",
				"ancho": float(av.get("ancho", 3.0)),
			})

		if accesos_out.is_empty():
			# Edificio sin puertas declaradas: marcar como inaccesible y registrar motivo.
			var acc_2d: Vector2 = o.get("acceso", pos_2d)
			accesos_out.append({
				"id": "edif_%d_sin_puerta" % eid,
				"edificio_id": eid,
				"posicion": Vector3(acc_2d.x, float(altura_fn.call(acc_2d.x, acc_2d.y)), acc_2d.y),
				"posicion_terreno": Vector3(acc_2d.x, float(altura_fn.call(acc_2d.x, acc_2d.y)), acc_2d.y),
				"normal": Vector2.DOWN.rotated(giro),
				"tipo": "puerta",
				"clasificacion": "acceso_bloqueado",
				"habilitado": false,
				"motivo_bloqueo": "Edificio sin entrada peatonal definida",
				"ancho": 0.0,
			})

		edificios.append({
			"id": eid,
			"doc_id": "",
			"origen_tipo": "procedural",
			"tipo": tipo,
			"categoria": cat,
			"posicion": Vector3(pos_2d.x, float(altura_fn.call(pos_2d.x, pos_2d.y)), pos_2d.y),
			"giro": giro,
			"tam": tam,
			"via_id": vid,
			"etapa": int(o.get("etapa", 5)),
			"huella_solida": huella_out,
			"accesos": accesos_out,
		})

	# 2. Viviendas personalizadas 02E (`ciudad.viviendas_personalizadas`).
	var vivs_pers: Dictionary = ciudad.get("viviendas_personalizadas") if _tiene_propiedad(ciudad, "viviendas_personalizadas") else {}
	var keys_pers := vivs_pers.keys()
	keys_pers.sort()
	for k_idx in keys_pers.size():
		var doc_id := str(keys_pers[k_idx])
		var reg: Dictionary = vivs_pers[doc_id]
		var parcela_id := int(reg.get("parcela_mundo_id", -1))
		var eid := parcela_id if parcela_id > 0 else (OFFSET_ID_PERSONALIZADA + k_idx + 1)
		var pos_3d: Vector3 = reg.get("posicion", Vector3.ZERO)
		var giro := float(reg.get("giro", 0.0))
		var cota := float(reg.get("cota", pos_3d.y))

		var huella_out: Array[Dictionary] = []
		var c_idx := 0
		for caja_v: Variant in reg.get("cajas_colision", []):
			if not (caja_v is Dictionary):
				continue
			var caja: Dictionary = caja_v
			# Solo nivel 0 y elementos que intersectan la altura peatonal (0..2.1 m sobre suelo).
			if int(caja.get("nivel", 0)) > 0:
				continue
			if str(caja.get("tipo", "")) == "dintel":
				continue
			var obs := {
				"id": "pers_%d_c_%d" % [eid, c_idx],
				"tipo": str(caja.get("tipo", "pared")),
				"edificio_id": eid,
				"centro": caja.get("centro", Vector2.ZERO),
				"eje": _normalizar_eje_2d(caja.get("eje", Vector2.RIGHT)),
				"mitad": caja.get("mitad", Vector2(0.5, 0.1)),
				"base": float(caja.get("base", cota)),
				"alto": float(caja.get("alto", 2.5)),
			}
			huella_out.append(obs)
			obstaculos.append(obs)
			c_idx += 1

		var accesos_out: Array[Dictionary] = []
		var puertas_reg: Array = reg.get("puertas", [])
		var p_peat_2d: Variant = reg.get("acceso_peatonal", null)
		var p_terreno_3d := pos_3d
		if p_peat_2d is Vector2 and not (p_peat_2d as Vector2).is_equal_approx(Vector2.ZERO):
			var pt2: Vector2 = p_peat_2d
			p_terreno_3d = Vector3(pt2.x, float(altura_fn.call(pt2.x, pt2.y)), pt2.y)

		var hay_puerta_n0 := false
		for pi in puertas_reg.size():
			var pr: Dictionary = puertas_reg[pi]
			if int(pr.get("nivel", 0)) != 0:
				continue
			hay_puerta_n0 = true
			var subtipo := str(pr.get("subtipo", "principal"))
			var es_garaje := subtipo == "garaje"
			var abierta := bool(pr.get("abierta", true))
			var pos_p: Vector3 = pr.get("posicion", pos_3d)
			var acc_id := "pers_%d_%s" % [eid, str(pr.get("id", "p_%d" % pi))]
			var tipo_acc := "vehicular" if es_garaje else "puerta"
			var clasif := "acceso_vehicular" if es_garaje else ("acceso_edificio" if abierta else "acceso_bloqueado")
			accesos_out.append({
				"id": acc_id,
				"edificio_id": eid,
				"posicion": pos_p,
				"posicion_terreno": p_terreno_3d,
				"normal": Vector2.DOWN.rotated(giro),
				"tipo": tipo_acc,
				"clasificacion": clasif,
				"habilitado": (not es_garaje) and abierta,
				"motivo_bloqueo": "Acceso vehicular" if es_garaje else ("" if abierta else "Puerta cerrada"),
				"ancho": 0.95,
			})
			if not es_garaje:
				portones.append({
					"id": StringName(acc_id),
					"edificio_id": eid,
					"a": pos_p - Vector3(0.45, 0.0, 0.0),
					"b": pos_p + Vector3(0.45, 0.0, 0.0),
					"centro": pos_p,
					"eje": Vector2.from_angle(giro),
					"normal": Vector2.DOWN.rotated(giro),
					"ancho": 0.95,
					"alto": 2.1,
					"tipo": "puerta_vivienda",
					"abierta": abierta,
					"limites": AABB(pos_p - Vector3(0.5, 0.2, 0.5), Vector3(1.0, 2.3, 1.0)),
				})

		if not hay_puerta_n0 and p_peat_2d is Vector2 and not (p_peat_2d as Vector2).is_equal_approx(Vector2.ZERO):
			accesos_out.append({
				"id": "pers_%d_terreno" % eid,
				"edificio_id": eid,
				"posicion": p_terreno_3d,
				"posicion_terreno": p_terreno_3d,
				"normal": Vector2.DOWN.rotated(giro),
				"tipo": "acceso_terreno",
				"clasificacion": "acceso_terreno",
				"habilitado": true,
				"motivo_bloqueo": "",
				"ancho": 1.2,
			})
		elif accesos_out.is_empty():
			accesos_out.append({
				"id": "pers_%d_inaccesible" % eid,
				"edificio_id": eid,
				"posicion": pos_3d,
				"posicion_terreno": pos_3d,
				"normal": Vector2.DOWN.rotated(giro),
				"tipo": "puerta",
				"clasificacion": "acceso_bloqueado",
				"habilitado": false,
				"motivo_bloqueo": "Vivienda personalizada sin puerta en nivel 0 ni acceso peatonal definido",
				"ancho": 0.0,
			})

		var via_cerca := -1
		var c_ref: Dictionary = ciudad.cerca(Vector2(pos_3d.x, pos_3d.z))
		if float(c_ref.get("d", INF)) <= 35.0:
			via_cerca = int(c_ref.get("id", -1))

		edificios.append({
			"id": eid,
			"doc_id": doc_id,
			"origen_tipo": "personalizada",
			"tipo": "personalizada",
			"categoria": "vivienda",
			"posicion": pos_3d,
			"giro": giro,
			"tam": Vector2(14.0, 12.0),
			"via_id": via_cerca,
			"etapa": 5,
			"huella_solida": huella_out,
			"accesos": accesos_out,
		})


func _dividir_cerco_frontal_por_puertas(o: Dictionary, hs: Dictionary, puertas: Array) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	var eid := int(o.id)
	var giro := float(o.get("giro", 0.0))
	var eje_x := Vector2.from_angle(giro)
	var centro_loc: Vector2 = hs.get("centro", Vector2.ZERO)
	var tam_loc: Vector2 = hs.get("tam", Vector2(4.0, 0.5))
	var x0 := centro_loc.x - tam_loc.x * 0.5
	var x1 := centro_loc.x + tam_loc.x * 0.5
	var z_c := centro_loc.y
	var cortes: Array[Vector2] = []
	for pt: Dictionary in puertas:
		var px := float((pt.get("pos", Vector2.ZERO) as Vector2).x)
		var pw := maxf(1.2, float(pt.get("ancho", 1.12)) + 0.3)
		var ca := maxf(x0, px - pw * 0.5)
		var cb := minf(x1, px + pw * 0.5)
		if cb > ca:
			cortes.append(Vector2(ca, cb))
	cortes.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor := x0
	var idx := 0
	for co: Vector2 in cortes:
		if co.x - cursor > 0.25:
			var c_loc := Vector2((cursor + co.x) * 0.5, z_c)
			resultado.append({
				"id": "edif_%d_cerco_%d" % [eid, idx],
				"tipo": "cerco",
				"edificio_id": eid,
				"centro": CatEdif.local_a_mundo_2d(o, c_loc),
				"eje": eje_x,
				"mitad": Vector2((co.x - cursor) * 0.5, tam_loc.y * 0.5),
				"base": 0.0,
				"alto": float(hs.get("alto", 1.7)),
			})
			idx += 1
		cursor = maxf(cursor, co.y)
	if x1 - cursor > 0.25:
		var c_loc := Vector2((cursor + x1) * 0.5, z_c)
		resultado.append({
			"id": "edif_%d_cerco_%d" % [eid, idx],
			"tipo": "cerco",
			"edificio_id": eid,
			"centro": CatEdif.local_a_mundo_2d(o, c_loc),
			"eje": eje_x,
			"mitad": Vector2((x1 - cursor) * 0.5, tam_loc.y * 0.5),
			"base": 0.0,
			"alto": float(hs.get("alto", 1.7)),
		})
	return resultado


func _extraer_mobiliario_y_paraderos(ciudad: RefCounted, datos: Dictionary, altura_fn: Callable) -> void:
	var paraderos: Array = datos["paraderos"]
	var obstaculos: Array = datos["obstaculos"]

	for m_v: Variant in ciudad.mobiliario.values():
		var m: Dictionary = m_v
		var tipo := str(m.get("tipo", ""))
		var pos_2d: Vector2 = m.get("p", Vector2.ZERO)
		var giro := float(m.get("giro", 0.0))
		var mid := int(m.get("id", 0))
		var y := float(altura_fn.call(pos_2d.x, pos_2d.y))

		if tipo == "paradero":
			var frente := Vector2(-sin(giro), cos(giro)).normalized()
			var lateral := Vector2(-frente.y, frente.x)
			var slots: Array[Vector3] = []
			for off_x: float in [-0.9, 0.0, 0.9]:
				var sp_2d := pos_2d + frente * 0.85 + lateral * off_x
				slots.append(Vector3(sp_2d.x, float(altura_fn.call(sp_2d.x, sp_2d.y)), sp_2d.y))
			paraderos.append({
				"id": "paradero_%d" % mid,
				"mobiliario_id": mid,
				"posicion": Vector3(pos_2d.x, y, pos_2d.y),
				"giro": giro,
				"via_id": int(m.get("via", -1)),
				"frente": frente,
				"posiciones_espera": slots,
			})
			# El respaldo/estructura del paradero ocupa la parte posterior.
			var p_back := pos_2d - frente * 0.45
			obstaculos.append({
				"id": "paradero_est_%d" % mid,
				"tipo": "paradero_estructura",
				"centro": p_back,
				"eje": lateral,
				"mitad": Vector2(1.4, 0.35),
				"base": y,
				"alto": 2.4,
			})
		elif RADIO_OBSTACULO_MOBILIARIO.has(tipo):
			var r := float(RADIO_OBSTACULO_MOBILIARIO[tipo])
			obstaculos.append({
				"id": "mob_%d_%s" % [mid, tipo],
				"tipo": tipo,
				"centro": pos_2d,
				"eje": Vector2.from_angle(giro),
				"mitad": Vector2(r, r),
				"base": y,
				"alto": 2.2,
			})


func _extraer_vehiculos(trafico: Variant, datos: Dictionary) -> void:
	if trafico == null:
		return
	var vehs_out: Array = datos["vehiculos_activos"]
	var obstaculos: Array = datos["obstaculos"]
	var flota: Array = trafico.get("flota") if _tiene_propiedad(trafico, "flota") else []
	var desvio: Variant = trafico.get("desvio") if _tiene_propiedad(trafico, "desvio") else null
	var libres: Dictionary = trafico.get("libres") if _tiene_propiedad(trafico, "libres") else {}

	for v: Variant in flota:
		if v == null or bool(v.get("en_reserva")):
			continue
		var vid := int(v.get("id"))
		var rapidez := float(v.get("velocidad"))
		var pose := Transform3D.IDENTITY
		var tiene_pose := false
		if libres.has(vid):
			pose = libres[vid]
			tiene_pose = true
		elif trafico.has_method("pose"):
			var p_v: Variant = trafico.call("pose", v)
			if p_v is Transform3D:
				pose = p_v
				tiene_pose = true
		if not tiene_pose:
			continue

		var pos := pose.origin
		var fwd := -pose.basis.z
		var dir_2d := Vector2(fwd.x, fwd.z).normalized() if Vector2(fwd.x, fwd.z).length_squared() > 0.001 else Vector2.RIGHT
		var tipo_v := int(v.get("tipo"))
		var largo := 4.8
		if trafico.get("LARGOS") is Array and tipo_v >= 0 and tipo_v < (trafico.get("LARGOS") as Array).size():
			largo = float((trafico.get("LARGOS") as Array)[tipo_v])
		var ancho := 2.05

		vehs_out.append({
			"id": vid,
			"posicion": pos,
			"velocidad": fwd.normalized() * rapidez,
			"rapidez": rapidez,
			"largo": largo,
			"ancho": ancho,
		})
		# Vehículos inmovilizados o estacionados se registran también como obstáculos evitables.
		if rapidez < 0.08:
			obstaculos.append({
				"id": "veh_det_%d" % vid,
				"tipo": "vehiculo_estacionado",
				"centro": Vector2(pos.x, pos.z),
				"eje": dir_2d,
				"mitad": Vector2(largo * 0.5 + 0.15, ancho * 0.5 + 0.15),
				"base": pos.y,
				"alto": 1.8,
			})


static func _normalizar_eje_2d(v: Variant) -> Vector2:
	if v is Vector2:
		var v2: Vector2 = v
		return v2.normalized() if v2.length_squared() > 0.0001 else Vector2.RIGHT
	if v is Vector3:
		var v3: Vector3 = v
		var p := Vector2(v3.x, v3.z)
		return p.normalized() if p.length_squared() > 0.0001 else Vector2.RIGHT
	return Vector2.RIGHT


static func _buscar_ciudad(raiz: Node) -> Variant:
	var direct: Variant = _buscar_propiedad(raiz, "ciudad")
	if direct != null:
		return direct
	var ed: Variant = _buscar_propiedad(raiz, "editor")
	if ed != null and _tiene_propiedad(ed, "ciudad"):
		return ed.get("ciudad")
	for hijo: Node in raiz.get_children():
		var encontrada: Variant = _buscar_ciudad(hijo)
		if encontrada != null:
			return encontrada
	return null


static func _buscar_propiedad(nodo: Node, nombre: String) -> Variant:
	if _tiene_propiedad(nodo, nombre):
		var val: Variant = nodo.get(nombre)
		if val != null:
			return val
	return null


static func _tiene_propiedad(obj: Variant, nombre: String) -> bool:
	if obj == null or not (obj is Object):
		return false
	for prop: Dictionary in (obj as Object).get_property_list():
		if str(prop.get("name", "")) == nombre:
			return true
	return false
