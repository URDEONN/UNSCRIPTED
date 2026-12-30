extends Node3D
## Demarcaciones viales procedurales sobre malla superpuesta (+0.042 m sin z-fighting).
## - Ejes blancos y flechas de Calle por estación. Ruta conserva sus marcas del terreno.
## - Pasos de cebra de ANCHO COMPLETO (de solera a solera) alineados con el eje real de cada brazo.
## - Líneas de detención únicamente en la mitad entrante y detrás del paso de cebra.
## - Marcas PARE/CEDA alineadas en la pista entrante.
## Nunca se pinta sobre caminos de tierra.

const Geo = preload("res://rendering/geometria.gd")
const Cruces = preload("res://world/urbanismo/vial_02e/cruces.gd")
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const BLANCO := Color(.775, .754, .682, 0.92)
const AMARILLO := Color(.78, .65, .26, 0.92)
const Y_OFF := 0.026

var _mat := ShaderMaterial.new()
var _revision_cache := -1
var _ciudad_id_cache := -1
var _cebras_info: Array[Dictionary] = []
var overrides_cebras: Dictionary = {} # "<nodo>|<via_id>|<signo_hacia>" -> "auto"|"forzar"|"desactivar"

func _init() -> void:
	_mat.shader = preload("res://rendering/shaders/demarcacion.gdshader")
	_mat.render_priority = 1

func cebras_info() -> Array[Dictionary]:
	return _cebras_info.duplicate()

func configurar_override(nodo: Vector2i, via_id: int, signo_hacia: int, modo: String) -> void:
	var key := "%s|%d|%d" % [str(nodo), via_id, signo_hacia]
	if modo == "auto":
		overrides_cebras.erase(key)
	else:
		overrides_cebras[key] = modo
	_revision_cache = -1

func ciclar_overrides_via(ciudad: Ciudad, via_id: int) -> String:
	if not ciudad or not ciudad.vias.has(via_id):
		return "auto"
	var orden := ["auto", "forzar", "desactivar"]
	var actual := "auto"
	var v: Dictionary = ciudad.vias[via_id]
	for n: Vector2i in v.cortes:
		for s: int in [-1, 1]:
			var k := "%s|%d|%d" % [str(n), via_id, s]
			if overrides_cebras.has(k):
				actual = str(overrides_cebras[k])
				break
	var siguiente: String = orden[(orden.find(actual) + 1) % orden.size()]
	for n: Vector2i in v.cortes:
		for s: int in [-1, 1]:
			configurar_override(n, via_id, s, siguiente)
	reconstruir(ciudad)
	return siguiente

func _obtener_override(ciudad: Ciudad, nodo: Vector2i, via_id: int, signo_hacia: int) -> String:
	var k := "%s|%d|%d" % [str(nodo), via_id, signo_hacia]
	if overrides_cebras.has(k):
		return str(overrides_cebras[k])
	var ext: Variant = ciudad.get("pasos_peatonales")
	if ext is Dictionary and (ext as Dictionary).has(nodo):
		var nd: Variant = (ext as Dictionary)[nodo]
		var bk := "%d_%d" % [via_id, signo_hacia]
		if nd is Dictionary and (nd as Dictionary).has(bk):
			return str((nd as Dictionary)[bk])
	return "auto"

func _hay_polo_peatonal(ciudad: Ciudad, centro: Vector2, radio := 32.0) -> bool:
	for o: Dictionary in ciudad.objetos.values():
		if o.clase != "obra":
			continue
		var tp := str(o.tipo)
		if tp in ["P05", "P06", "P07", "P08", "P01", "P04", "P09", "C01", "C02", "C03", "C05", "C08"]:
			if (o.p as Vector2).distance_to(centro) <= radio + maxf(float(o.tam.x), float(o.tam.y)) * 0.5:
				return true
	for m: Dictionary in ciudad.mobiliario.values():
		if str(m.get("tipo", "")) == "paradero" and (m.p as Vector2).distance_to(centro) <= radio:
			return true
	for s: Dictionary in ciudad.senales.values():
		if str(s.get("tipo", "")) in ["zona_escolar", "paso_peatonal"] and (s.p as Vector2).distance_to(centro) <= 18.0:
			return true
	return false

func _hay_senal_paso(ciudad: Ciudad, centro: Vector2, radio := 14.0) -> bool:
	for s: Dictionary in ciudad.senales.values():
		if str(s.get("tipo", "")) in ["zona_escolar", "paso_peatonal"] and (s.p as Vector2).distance_to(centro) <= radio:
			return true
	return false

func _tiene_vereda(v: Dictionary) -> bool:
	var cfg: Dictionary = v.get("acera_cfg", Ciudad.acera_defecto(v.tipo, v.perfil))
	return str(cfg.get("lado", "ninguno")) != "ninguno"

func _evaluar_cebra(ciudad: Ciudad, n: Vector2i, brazo: Dictionary, brazos: Array[Dictionary], tiene_ctrl: bool, cebras_en_cruce: int, pos_cebras: Array[Dictionary]) -> bool:
	var v: Dictionary = brazo.via
	var vid := int(v.id)
	var signo_h := int(brazo.signo_hacia)
	var ov := _obtener_override(ciudad, n, vid, signo_h)
	if ov == "desactivar":
		return false
	if ov == "forzar":
		return true
	var centro_n := Vector2(n.x, n.y)
	var hay_senal := _hay_senal_paso(ciudad, centro_n)
	# 1. Intersección real (>= 3 brazos) salvo señal explícita de paso peatonal / zona escolar.
	if brazos.size() < 3 and not hay_senal:
		return false
	# 2. Continuidad de veredas: el brazo actual y al menos otro brazo deben tener vereda activa.
	if not _tiene_vereda(v):
		return false
	var otros_con_vereda := 0
	for ob: Dictionary in brazos:
		if int(ob.via_id) == vid and int(ob.signo_hacia) == signo_h:
			continue
		if str(ob.via.tipo) != "Tierra" and _tiene_vereda(ob.via):
			otros_con_vereda += 1
	if otros_con_vereda == 0:
		return false
	# 3. Sin duplicados cercanos en la misma vía (< 9 m).
	var s_est := clampf(float(brazo.s_corte) - float(signo_h) * float(brazo.d_cebra_centro), 1.0, float(v.largo) - 1.0)
	var p_est := (v.curva as Curve2D).sample_baked(s_est)
	for prev: Dictionary in pos_cebras:
		if int(prev.via) == vid and (prev.p as Vector2).distance_to(p_est) < 9.0:
			return false
	# 4. Jerarquía vial + control + proximidad a polos peatonales (criterio CONASET).
	var polo := _hay_polo_peatonal(ciudad, centro_n, 32.0)
	if hay_senal:
		return true
	if tiene_ctrl:
		var ctrl: Dictionary = ciudad.controles_cruce[n]
		var tc := str(ctrl.get("tipo", ""))
		var prio_via := int(ctrl.get("prioritaria_via", -1))
		if tc == "semaforo":
			# En cruce T sin polo peatonal, limitar a 2 brazos para evitar saturación visual.
			if brazos.size() == 3 and not polo and cebras_en_cruce >= 2:
				return false
			return true
		if tc in ["pare", "ceda"]:
			if prio_via >= 0:
				if vid == prio_via and not polo:
					return false
				return true
			# Sin vía prioritaria explícita: priorizar brazos de calles en cruces >= 4 vías o con polo peatonal.
			if brazos.size() >= 4 and not polo and cebras_en_cruce >= 2:
				return false
			if brazos.size() == 3 and not polo:
				# En T con PARE/CEDA residencial, solo el brazo perpendicular (no el eje pasante duplicado).
				var es_pasante := false
				for ob: Dictionary in brazos:
					if int(ob.via_id) == vid and int(ob.signo_hacia) != signo_h:
						es_pasante = true
						break
				if es_pasante:
					return false
			return true
	# Cruce sin control: NO saturar calles residenciales; solo si hay polo peatonal cerca (máx. 2 brazos).
	if polo and cebras_en_cruce < 2:
		return true
	return false

func sincronizar_revision(rev: int) -> void:
	_revision_cache = rev

func limpiar() -> void:
	_revision_cache = -1
	_ciudad_id_cache = -1
	overrides_cebras.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_cebras_info.clear()

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	var cid := ciudad.get_instance_id()
	if _ciudad_id_cache == cid and _revision_cache == ciudad.revision:
		return
	_ciudad_id_cache = cid
	_revision_cache = ciudad.revision
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_cebras_info.clear()
	var g := Geo.new()
	var interiores := {}
	for recinto: Dictionary in Cruces.recintos_residuales(ciudad.vias, ciudad.nodos):
		for id: int in recinto.tramos:
			if not interiores.has(id):
				interiores[id] = []
			interiores[id].append(recinto.tramos[id])
	for vid_v: Variant in ciudad.vias:
		var vid := int(vid_v)
		if vid <= 0:
			continue
		var v: Dictionary = ciudad.vias[vid]
		if str(v.tipo) == "Tierra":
			continue
		_pintar_via(g, ciudad, v, interiores.get(vid, []))

	# Pasos de cebra contextuales (CONASET) y líneas de detención preservadas en todos los brazos entrantes.
	var pos_cebras: Array[Dictionary] = []
	for n: Vector2i in ciudad.nodos:
		var brazos := Ciudad.brazos_cruce(ciudad.vias, ciudad.nodos, n)
		if brazos.size() < 2:
			continue
		var tiene_ctrl := ciudad.controles_cruce.has(n)
		var cebras_en_cruce := 0
		for brazo: Dictionary in brazos:
			var v: Dictionary = brazo.via
			if int(v.id) <= 0 or str(v.tipo) == "Tierra":
				continue
			var largo_brazo: float = float(brazo.largo_brazo)
			var d_cebra: float = float(brazo.d_cebra_centro)
			var d_det: float = float(brazo.d_detencion)
			var curva: Curve2D = v.curva
			var largo: float = float(v.largo)
			var s_corte: float = float(brazo.s_corte)
			var signo_h: float = float(brazo.signo_hacia)
			var half_w: float = float(v.calzada) * 0.5 - 0.28
			var pintar_cebra := false
			if largo_brazo >= d_cebra * 2.0 + 4.5 and not _pintura_interna(interiores.get(int(v.id), []), s_corte - signo_h * d_cebra):
				pintar_cebra = _evaluar_cebra(ciudad, n, brazo, brazos, tiene_ctrl, cebras_en_cruce, pos_cebras)

			if pintar_cebra:
				var s_c := clampf(s_corte - signo_h * d_cebra, 1.0, largo - 1.0)
				var p_c := curva.sample_baked(s_c)
				var t_c := (curva.sample_baked(clampf(s_c + signo_h * 0.6, 0.0, largo)) - curva.sample_baked(clampf(s_c - signo_h * 0.6, 0.0, largo))).normalized()
				if t_c.length_squared() < 0.01:
					t_c = brazo.dir_hacia
				var n_lat := Ciudad.derecha_2d(t_c)
				var n_franjas: int = maxi(4, int(round((half_w * 2.0) / 0.82)))
				var extremo_a := p_c - n_lat * (half_w - 0.20)
				var extremo_b := p_c + n_lat * (half_w - 0.20)
				pintar_cebra = _banda_libre(ciudad, v, extremo_a - t_c * 1.12, extremo_b - t_c * 1.12, 0.38)
				pintar_cebra = pintar_cebra and _banda_libre(ciudad, v, extremo_a, extremo_b, 0.38)
				pintar_cebra = pintar_cebra and _banda_libre(ciudad, v, extremo_a + t_c * 1.12, extremo_b + t_c * 1.12, 0.38)
				if pintar_cebra:
					for k in n_franjas:
						var pc := extremo_a.lerp(extremo_b, float(k) / float(n_franjas - 1))
						_banda(g, ciudad, pc - t_c * 1.12, pc + t_c * 1.12, 0.38, BLANCO)
					cebras_en_cruce += 1
					pos_cebras.append({via = int(v.id), p = p_c})
					_cebras_info.append({nodo = n, via = int(v.id),
						ancho_franjas = extremo_a.distance_to(extremo_b), calzada = float(v.calzada)})

			# Línea de detención preservada en la pista entrante (detrás del paso de cebra o junto a la esquina si no hay cebra).
			var d_det_eff: float = d_det if pintar_cebra else (float(brazo.r_borde_cruce) + 1.35)
			if bool(brazo.entra) and largo_brazo >= d_det_eff + 0.8:
				var s_d := clampf(s_corte - signo_h * d_det_eff, 0.8, largo - 0.8)
				if _pintura_interna(interiores.get(int(v.id), []), s_d):
					continue
				var p_d := curva.sample_baked(s_d)
				var t_d := (curva.sample_baked(clampf(s_d + signo_h * 0.6, 0.0, largo)) - curva.sample_baked(clampf(s_d - signo_h * 0.6, 0.0, largo))).normalized()
				if t_d.length_squared() < 0.01:
					t_d = brazo.dir_hacia
				var n_d := Ciudad.derecha_2d(t_d)
				var lat_ini := 0.14 if str(v.perfil) == "doble" else -(float(v.calzada) * 0.5 - 0.18)
				var lat_fin := float(v.calzada) * 0.5 - 0.18
				var a := p_d + n_d * lat_ini
				var b := p_d + n_d * lat_fin
				if not _banda_libre(ciudad, v, a, b, 0.36):
					continue
				_banda(g, ciudad, a, b, 0.36, BLANCO)

				if tiene_ctrl:
					var tc := str(ciudad.controles_cruce[n].get("tipo", ""))
					if tc in ["pare", "ceda"]:
						var s_m := clampf(s_corte - signo_h * (d_det_eff + 1.35), 0.8, largo - 0.8)
						var p_m := curva.sample_baked(s_m)
						var lat_centro := float(v.calzada) * 0.25 if str(v.perfil) == "doble" else 0.0
						var pc_m := p_m + n_d * lat_centro
						var hw_m := 0.85 if tc == "pare" else 0.68
						if _banda_libre(ciudad, v, pc_m - n_d * hw_m, pc_m + n_d * hw_m, 0.28):
							_banda(g, ciudad, pc_m - n_d * hw_m, pc_m + n_d * hw_m, 0.28, BLANCO if tc == "pare" else AMARILLO)

	if not g.puntos.is_empty():
		var malla := g.malla()
		if malla and malla.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = malla
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

func _radio_corte(ciudad: Ciudad, v: Dictionary, k: Vector2i) -> float:
	var max_calz := 6.0
	var con: Dictionary = ciudad.nodos.get(k, {})
	for vid_v: Variant in con:
		var vid := int(vid_v)
		if vid == int(v.id) or not ciudad.vias.has(vid):
			continue
		max_calz = maxf(max_calz, float(ciudad.vias[vid].calzada))
	return maxf(6.5, max_calz * 0.5 + 4.6)

func _pintar_via(g: Geo, ciudad: Ciudad, v: Dictionary, interiores: Array) -> void:
	if str(v.tipo) != "Calle":
		return
	var largo: float = float(v.largo)
	var exclusiones: Array[Vector2] = []
	exclusiones.assign(interiores)
	for k: Vector2i in v.cortes:
		var sc := float(v.cortes[k])
		var radio := _radio_corte(ciudad, v, k)
		exclusiones.append(Vector2(sc - radio, sc + radio))
	if str(v.perfil) != "unica":
		var s := 3.5
		while s + 2.8 <= largo - 3.5:
			if _intervalo_libre(ciudad, v, s, s + 2.8, exclusiones):
				_eje_curvo(g, ciudad, v.curva, s, s + 2.8)
			s += 6.2
	if str(v.perfil) in ["unica", "par"]:
		var s := largo * 0.5 - floorf(maxf(0.0, (largo - 10.0) * 0.5) / 32.0) * 32.0
		while s < largo - 4.0:
			if s > 4.0 and _intervalo_libre(ciudad, v, s - 1.5, s + 1.5, exclusiones):
				_flecha(g, ciudad, v, s)
			s += 32.0


func _pintura_interna(intervalos: Array, estacion: float) -> bool:
	for intervalo: Vector2 in intervalos:
		if estacion > intervalo.x and estacion < intervalo.y:
			return true
	return false


func _intervalo_libre(ciudad: Ciudad, via: Dictionary, a: float, b: float, exclusiones: Array[Vector2]) -> bool:
	for ex: Vector2 in exclusiones:
		if b > ex.x and a < ex.y:
			return false
	var ancho := 0.14 if str(via.perfil) == "doble" else float(via.calzada)
	return _banda_libre(ciudad, via, via.curva.sample_baked(a, true), via.curva.sample_baked(b, true), ancho * 0.95)


func _banda_libre(ciudad: Ciudad, via: Dictionary, a: Vector2, b: Vector2, ancho: float) -> bool:
	var n := a.direction_to(b).orthogonal() * ancho * 0.5
	var curva: Curve2D = via.curva
	var pasos := maxi(1, ceili(a.distance_to(b) / 0.55))
	for i in pasos + 1:
		var p := a.lerp(b, float(i) / pasos)
		for q: Vector2 in [p - n, p, p + n]:
			if not ciudad.punto_libre_de_calzadas(q, 0.16, int(via.id)):
				return false
			if curva.get_closest_point(q).distance_to(q) > float(via.calzada) * 0.5 - 0.08:
				return false
	return true


func _eje_curvo(g: Geo, ciudad: Ciudad, curva: Curve2D, desde: float, hasta: float) -> void:
	var anterior: Array[Vector3] = []
	var tramos := 1 if Trazado.recta(curva) else maxi(2, ceili((hasta - desde) / 0.54))
	for i in tramos + 1:
		var marco := Trazado.marco(curva, lerpf(desde, hasta, float(i) / tramos))
		var perfil: Array[Vector3] = []
		for lado: float in [0.07, -0.07]:
			var p := marco[0] + marco[2] * lado
			perfil.append(_punto_marca(ciudad, p))
		if not anterior.is_empty():
			g.cara(anterior[0], anterior[1], perfil[1], perfil[0], BLANCO, Vector3.UP)
		anterior = perfil


func _flecha(g: Geo, ciudad: Ciudad, via: Dictionary, s: float) -> void:
	var marco := Trazado.marco(via.curva, s)
	var direccion := marco[1] * (-1.0 if via.inversa else 1.0)
	for lateral: float in via.laterales:
		var centro := marco[0] + marco[2] * lateral
		_banda(g, ciudad, centro - direccion * 1.22, centro + direccion * 0.6, 0.19, BLANCO)
		var base := centro + direccion * 0.17
		var ancho := direccion.orthogonal() * 0.48
		var i := g.puntos.size()
		for p: Vector2 in [base - ancho, base + ancho, centro + direccion * 1.24]:
			g.puntos.append(_punto_marca(ciudad, p))
			g.normales.append(Vector3.UP)
			g.tonos.append(BLANCO)
			g.uv.append(Vector2.ZERO)
		g.indices.append_array(PackedInt32Array([i, i + 1, i + 2]))


func _punto_marca(ciudad: Ciudad, p: Vector2) -> Vector3:
	return Vector3(p.x, ciudad.altura(p) + Y_OFF, p.y)


func _banda(g: Geo, ciudad: Ciudad, a: Vector2, b: Vector2, ancho: float, col: Color) -> void:
	var dir := (b - a)
	if dir.length_squared() < 0.001:
		return
	var n := dir.normalized().orthogonal() * (ancho * 0.5)
	var p0 := a - n
	var p1 := a + n
	var p2 := b + n
	var p3 := b - n
	g.cara(
		Vector3(p0.x, ciudad.altura(p0) + Y_OFF, p0.y),
		Vector3(p1.x, ciudad.altura(p1) + Y_OFF, p1.y),
		Vector3(p2.x, ciudad.altura(p2) + Y_OFF, p2.y),
		Vector3(p3.x, ciudad.altura(p3) + Y_OFF, p3.y),
		col, Vector3.UP
	)
