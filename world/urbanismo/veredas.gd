extends Node3D
## Generador procedural de veredas 3D con soleras, franja verde opcional,
## muestreo adaptativo por curvatura, winding coherente en ambos costados,
## esquinas redondeadas en cruces, rebajes vehiculares y soporte de 4 materiales.
## No se genera automáticamente en caminos de tierra ni rutas rurales.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")

const MATERIALES_VALIDOS := ["hormigon", "adoquin", "baldosa", "tierra"]
const ALFA_MATERIAL := {"hormigon": 0.1, "adoquin": 0.2, "baldosa": 0.3, "tierra": 0.4}
const COLOR_MATERIAL := {
	"hormigon": Color(0.66, 0.64, 0.59, 0.1),
	"adoquin": Color(0.52, 0.48, 0.43, 0.2),
	"baldosa": Color(0.66, 0.63, 0.56, 0.3),
	"tierra": Color(0.58, 0.51, 0.38, 0.4),
}
const COLOR_SOLERA := Color(0.52, 0.50, 0.46, 0.5)
const COLOR_RAMPA := Color(0.63, 0.61, 0.55, 0.6)
const COLOR_VERDE := Color(0.40, 0.47, 0.26, 0.7)
const ALTO_SOLERA := 0.14
const ALTO_REBAJE := 0.035

var material := ShaderMaterial.new()
var _por_via := {}
var _revision_cache := -1
var _ciudad_id_cache := -1

func _init() -> void:
	material.shader = preload("res://rendering/shaders/vereda.gdshader")

func sincronizar_revision(rev: int) -> void:
	_revision_cache = rev

func limpiar() -> void:
	_revision_cache = -1
	_ciudad_id_cache = -1
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_por_via.clear()

static func color_material(nombre: String) -> Color:
	return COLOR_MATERIAL.get(nombre if nombre in MATERIALES_VALIDOS else "hormigon", COLOR_MATERIAL["hormigon"])

func _recolectar_rebajes(ciudad: Ciudad) -> Dictionary:
	var rebajes := {}
	for o: Dictionary in ciudad.objetos.values():
		if o.clase != "obra" or int(o.via) <= 0:
			continue
		var vid := int(o.via)
		if not rebajes.has(vid):
			rebajes[vid] = []
		var var_o: int = int(o.get("variante", int(o.id) % 6))
		if str(o.tipo) == "P10":
			for lx_p10: float in [-5.6, 5.6]:
				var ap_10: Vector2 = CatEdif.local_a_mundo_2d(o, Vector2(lx_p10, 6.92))
				var fp_10: Vector2 = ciudad.vias[vid].curva.get_closest_point(ap_10)
				rebajes[vid].append({p = fp_10, radio = 2.0})
		elif CatEdif.tiene_garaje(str(o.tipo)):
			rebajes[vid].append({p = o.salida, radio = 2.1})
			for pl: Dictionary in Ciudad.plazas_edificio(o, ciudad.vias):
				rebajes[vid].append({p = pl.entrada_calzada, radio = 2.2})
		else:
			var puertas_o: Array[Dictionary] = CatEdif.puertas_locales(str(o.tipo), var_o)
			if not puertas_o.is_empty():
				for pt_o: Dictionary in puertas_o:
					var ap_w: Vector2 = CatEdif.local_a_mundo_2d(o, pt_o.pos)
					var fp_w: Vector2 = ciudad.vias[vid].curva.get_closest_point(ap_w)
					rebajes[vid].append({p = fp_w, radio = 1.25})
			else:
				rebajes[vid].append({p = o.frente, radio = 1.25})
	return rebajes

func crear_preview_via(ciudad: Ciudad, v: Dictionary, cfg: Dictionary) -> ArrayMesh:
	var lado_cfg: String = str(cfg.get("lado", "ambos"))
	var ancho: float = float(cfg.get("ancho", Ciudad.ACERA))
	if lado_cfg == "ninguno" or ancho <= 0.05:
		return null
	var rebajes := _recolectar_rebajes(ciudad)
	var mat_nom: String = str(cfg.get("material", "hormigon"))
	return _construir_via(ciudad, v, lado_cfg, ancho, bool(cfg.get("franja_verde", false)), rebajes.get(int(v.id), []), mat_nom)

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	var cid := ciudad.get_instance_id()
	if _ciudad_id_cache == cid and _revision_cache == ciudad.revision:
		return
	_ciudad_id_cache = cid
	_revision_cache = ciudad.revision
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_por_via.clear()
	var rebajes := _recolectar_rebajes(ciudad)
	for vid_v: Variant in ciudad.vias:
		var vid := int(vid_v)
		if vid <= 0:
			continue
		var v: Dictionary = ciudad.vias[vid]
		var cfg: Dictionary = v.get("acera_cfg", Ciudad.acera_defecto(v.tipo, v.perfil))
		var lado_cfg: String = str(cfg.get("lado", "ninguno"))
		var ancho: float = float(cfg.get("ancho", 0.0))
		if lado_cfg == "ninguno" or ancho <= 0.05:
			continue
		var mat_nom: String = str(cfg.get("material", "hormigon"))
		var malla := _construir_via(ciudad, v, lado_cfg, ancho, bool(cfg.get("franja_verde", false)), rebajes.get(vid, []), mat_nom)
		if malla and malla.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = malla
			mi.material_override = material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_por_via[vid] = mi

	# Esquinas redondeadas conectadas entre veredas adyacentes en cruces.
	var g_esq := Geo.new()
	_construir_esquinas(g_esq, ciudad)
	if not g_esq.puntos.is_empty():
		var m_esq := g_esq.malla()
		if m_esq and m_esq.get_surface_count() > 0:
			var mi_esq := MeshInstance3D.new()
			mi_esq.mesh = m_esq
			mi_esq.material_override = material
			mi_esq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi_esq)

func _radios_corte(ciudad: Ciudad, v: Dictionary) -> Dictionary:
	var r := {}
	for k: Vector2i in v.cortes:
		var max_calz := 0.0
		var con: Dictionary = ciudad.nodos.get(k, {})
		for vid_v: Variant in con:
			var vid := int(vid_v)
			if vid == int(v.id) or not ciudad.vias.has(vid):
				continue
			max_calz = maxf(max_calz, float(ciudad.vias[vid].calzada))
		r[k] = (max_calz * 0.5 + 0.55) if max_calz > 0.01 else 3.95
	return r

func _factor_rebaje(p: Vector2, lista_rebajes: Array, s: float, largo: float, radios: Dictionary, cortes: Dictionary) -> float:
	if s < 3.6 or s > largo - 3.6:
		return 0.0
	for k: Vector2i in cortes:
		var r_b: float = float(radios.get(k, 3.95))
		if absf(s - float(cortes[k])) < r_b + 1.4:
			return 0.0
	for rb: Dictionary in lista_rebajes:
		if p.distance_to(rb.p) < float(rb.radio):
			return 0.25
	return 1.0

func _cara_orientada(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, normal_deseada: Vector3) -> void:
	# Garantizar siempre winding CCW consistente con normal_deseada (evita sombreado invertido entre lados +1 y -1).
	var n_calc := (c - a).cross(b - a)
	if n_calc.dot(normal_deseada) >= 0.0:
		g.cara(a, b, c, d, col, normal_deseada)
	else:
		g.cara(a, d, c, b, col, normal_deseada)

func _construir_via(ciudad: Ciudad, v: Dictionary, lado_cfg: String, ancho: float, franja_verde: bool, lista_rebajes: Array, mat_nom := "hormigon") -> ArrayMesh:
	var g := Geo.new()
	var curva: Curve2D = v.curva
	var largo: float = float(v.largo)
	var radios := _radios_corte(ciudad, v)
	var col_base := color_material(mat_nom)
	# Muestreo adaptativo por curvatura (0.48 m en curvas, hasta 1.9 m en rectas).
	var est: Array[float] = [0.0, largo]
	var s_cur := 0.0
	var dir_prev := (curva.sample_baked(minf(largo, 0.6)) - curva.sample_baked(0.0)).normalized()
	while s_cur < largo - 0.1:
		var s_t := minf(largo, s_cur + 1.4)
		var d_t := (curva.sample_baked(minf(largo, s_t + 0.5)) - curva.sample_baked(maxf(0.0, s_t - 0.5))).normalized()
		var curva_fuerte := absf(dir_prev.angle_to(d_t)) > 0.045
		var paso := 0.48 if curva_fuerte else 1.8
		var s_sig := minf(largo, s_cur + paso)
		if s_sig - s_cur < 0.08:
			break
		est.append(s_sig)
		dir_prev = d_t
		s_cur = s_sig
	for k: Vector2i in v.cortes:
		var sc := float(v.cortes[k])
		var rb := float(radios.get(k, 3.95))
		for st: float in [sc - rb, sc + rb]:
			if st > 0.05 and st < largo - 0.05:
				est.append(st)
	# Añadir estaciones cerca de cada rebaje vehicular para transiciones nítidas.
	for rb_it: Dictionary in lista_rebajes:
		var s_rb := curva.get_closest_offset(rb_it.p as Vector2)
		var r_rb := float(rb_it.get("radio", 2.0))
		for d_off: float in [-r_rb - 0.5, -r_rb, r_rb, r_rb + 0.5]:
			var s_e := clampf(s_rb + d_off, 0.05, largo - 0.05)
			est.append(s_e)
	est.sort()
	var estaciones: Array[float] = []
	for st: float in est:
		if estaciones.is_empty() or st - estaciones.back() > 0.04:
			estaciones.append(st)

	var lados: Array[float] = []
	if lado_cfg in ["ambos", "derecha"]:
		lados.append(1.0)
	if lado_cfg in ["ambos", "izquierda"]:
		lados.append(-1.0)
	var b_calzada: float = float(v.calzada) * 0.5
	var ancho_verde := 0.55 if franja_verde and ancho >= 1.1 else 0.0
	var ancho_piso := maxf(0.55, ancho - ancho_verde)

	for lado: float in lados:
		var puntos_in: Array[Vector3] = []
		var puntos_v_end: Array[Vector3] = []
		var puntos_out: Array[Vector3] = []
		var puntos_suelo: Array[Vector3] = []
		var puntos_faldon: Array[Vector3] = []
		var normales_n: Array[Vector3] = []
		var factores: Array[float] = []
		var valido: Array[bool] = []
		for s: float in estaciones:
			var c_pt := curva.sample_baked(s)
			var dir := (curva.sample_baked(minf(largo, s + 0.5)) - curva.sample_baked(maxf(0.0, s - 0.5))).normalized()
			if dir.length_squared() < 0.01:
				dir = Vector2.RIGHT
			var n := Ciudad.derecha_2d(dir) * lado
			var p_in := c_pt + n * (b_calzada + 0.02)
			var p_ve := p_in + n * ancho_verde
			var p_out := p_ve + n * ancho_piso
			var h_in := ciudad.altura(p_in)
			var h_ve := ciudad.altura(p_ve)
			var h_out := ciudad.altura(p_out)
			var f := _factor_rebaje(p_in, lista_rebajes, s, largo, radios, v.cortes)
			var bloqueado := false
			for k: Vector2i in v.cortes:
				var rb := float(radios.get(k, 3.95))
				if absf(s - float(v.cortes[k])) < rb - 0.05:
					bloqueado = true
					break
			if not bloqueado:
				if not ciudad.punto_libre_de_calzadas(p_in, 0.04, int(v.id)) or not ciudad.punto_libre_de_calzadas(p_out, 0.04, int(v.id)):
					bloqueado = true
			var dy := lerpf(ALTO_REBAJE, ALTO_SOLERA, f)
			puntos_in.append(Vector3(p_in.x, h_in + dy, p_in.y))
			puntos_v_end.append(Vector3(p_ve.x, h_ve + dy, p_ve.y))
			puntos_out.append(Vector3(p_out.x, h_out + dy, p_out.y))
			puntos_suelo.append(Vector3(p_in.x, h_in - 0.02, p_in.y))
			puntos_faldon.append(Vector3(p_out.x, h_out - 0.22, p_out.y))
			normales_n.append(Vector3(n.x, 0.0, n.y))
			factores.append(f)
			valido.append(not bloqueado)

		for i in estaciones.size() - 1:
			if not valido[i] or not valido[i + 1]:
				continue
			var f_med := (factores[i] + factores[i + 1]) * 0.5
			var es_rebaje := f_med < 0.5
			var col_sol := COLOR_RAMPA if es_rebaje else COLOR_SOLERA
			var col_piso := COLOR_RAMPA if es_rebaje else col_base
			var n_avg := (normales_n[i] + normales_n[i + 1]).normalized()
			# Cara vertical de la solera hacia la calzada (-n_avg).
			_cara_orientada(g, puntos_suelo[i], puntos_in[i], puntos_in[i + 1], puntos_suelo[i + 1], col_sol, -n_avg)
			# Superficie transitable con normal superior calculada según pendiente real.
			if ancho_verde > 0.05:
				var n_top_v := (puntos_v_end[i] - puntos_in[i]).cross(puntos_in[i + 1] - puntos_in[i]).normalized()
				if n_top_v.y < 0.0: n_top_v = -n_top_v
				_cara_orientada(g, puntos_in[i], puntos_v_end[i], puntos_v_end[i + 1], puntos_in[i + 1], COLOR_VERDE, n_top_v)
				var n_top_p := (puntos_out[i] - puntos_v_end[i]).cross(puntos_v_end[i + 1] - puntos_v_end[i]).normalized()
				if n_top_p.y < 0.0: n_top_p = -n_top_p
				_cara_orientada(g, puntos_v_end[i], puntos_out[i], puntos_out[i + 1], puntos_v_end[i + 1], col_piso, n_top_p)
			else:
				var n_top := (puntos_out[i] - puntos_in[i]).cross(puntos_in[i + 1] - puntos_in[i]).normalized()
				if n_top.y < 0.0: n_top = -n_top
				_cara_orientada(g, puntos_in[i], puntos_out[i], puntos_out[i + 1], puntos_out[i + 1], col_piso, n_top)
			# Faldón exterior asentado al terreno (+n_avg).
			_cara_orientada(g, puntos_out[i], puntos_faldon[i], puntos_faldon[i + 1], puntos_out[i + 1], COLOR_SOLERA, n_avg)
	if g.puntos.is_empty():
		return null
	return g.malla()

func _tiene_lado(v: Dictionary, lado: float) -> bool:
	if int(v.id) <= 0:
		return false
	var cfg: Dictionary = v.get("acera_cfg", Ciudad.acera_defecto(v.tipo, v.perfil))
	var lc := str(cfg.get("lado", "ninguno"))
	if lc == "ambos":
		return true
	return (lc == "derecha" and lado > 0.0) or (lc == "izquierda" and lado < 0.0)

func _construir_esquinas(g: Geo, ciudad: Ciudad) -> void:
	const SEG_ARCO := 6
	for n: Vector2i in ciudad.nodos:
		var brazos := Ciudad.brazos_cruce(ciudad.vias, ciudad.nodos, n)
		if brazos.size() < 2:
			continue
		var validos: Array[Dictionary] = []
		for b: Dictionary in brazos:
			if int(b.via_id) > 0 and str(b.via.tipo) != "Tierra":
				b.ang = (-(b.dir_hacia as Vector2)).angle()
				validos.append(b)
		if validos.size() < 2:
			continue
		validos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.ang) < float(b.ang))
		for i in validos.size():
			var a: Dictionary = validos[i]
			var b: Dictionary = validos[(i + 1) % validos.size()]
			var da: Vector2 = -(a.dir_hacia as Vector2)
			var db: Vector2 = -(b.dir_hacia as Vector2)
			var diff := fposmod(float(b.ang) - float(a.ang), TAU)
			if diff < deg_to_rad(55.0) or diff > deg_to_rad(135.0):
				continue
			var va: Dictionary = a.via
			var vb: Dictionary = b.via
			var side_a_in := -1.0 if float(a.signo_hacia) > 0.0 else 1.0
			var side_b_in := 1.0 if float(b.signo_hacia) > 0.0 else -1.0
			if not _tiene_lado(va, side_a_in) or not _tiene_lado(vb, side_b_in):
				continue
			var cfg_a: Dictionary = va.get("acera_cfg", Ciudad.acera_defecto(va.tipo, va.perfil))
			var cfg_b: Dictionary = vb.get("acera_cfg", Ciudad.acera_defecto(vb.tipo, vb.perfil))
			var wa := float(cfg_a.get("ancho", 1.5))
			var wb := float(cfg_b.get("ancho", 1.5))
			var col_esq := color_material(str(cfg_a.get("material", "hormigon")))
			var sa := clampf(float(a.s_corte) - float(a.signo_hacia) * float(a.r_borde_cruce), 0.1, float(va.largo) - 0.1)
			var sb := clampf(float(b.s_corte) - float(b.signo_hacia) * float(b.r_borde_cruce), 0.1, float(vb.largo) - 0.1)
			var na_out := Ciudad.derecha_2d(da)
			var nb_out := -Ciudad.derecha_2d(db)
			var pa_in: Vector2 = va.curva.sample_baked(sa) + na_out * (float(va.calzada) * 0.5 + 0.02)
			var pb_in: Vector2 = vb.curva.sample_baked(sb) + nb_out * (float(vb.calzada) * 0.5 + 0.02)
			var pa_out := pa_in + na_out * wa
			var pb_out := pb_in + nb_out * wb
			var p_pivot := (pa_out + pb_out) * 0.5
			if not (ciudad.punto_libre_de_calzadas(pa_in, 0.04, int(va.id)) and ciudad.punto_libre_de_calzadas(pb_in, 0.04, int(vb.id))):
				continue
			# Arco suave de esquina conectando pa_in -> pb_in alrededor de p_pivot.
			var v_piv := Vector3(p_pivot.x, ciudad.altura(p_pivot) + ALTO_REBAJE, p_pivot.y)
			for si in SEG_ARCO:
				var t0 := float(si) / float(SEG_ARCO)
				var t1 := float(si + 1) / float(SEG_ARCO)
				var p0_arc := pa_in.lerp(pb_in, t0)
				var p1_arc := pa_in.lerp(pb_in, t1)
				# Curvar suavemente hacia el interior del vértice (sin ángulo recto abrupto).
				var bulge0 := sin(t0 * PI) * 0.35 * minf(wa, wb)
				var bulge1 := sin(t1 * PI) * 0.35 * minf(wa, wb)
				var n_arc := (p_pivot - (pa_in + pb_in) * 0.5).normalized()
				p0_arc -= n_arc * bulge0
				p1_arc -= n_arc * bulge1
				var va0 := Vector3(p0_arc.x, ciudad.altura(p0_arc) + ALTO_REBAJE, p0_arc.y)
				var va1 := Vector3(p1_arc.x, ciudad.altura(p1_arc) + ALTO_REBAJE, p1_arc.y)
				var vs0 := Vector3(p0_arc.x, ciudad.altura(p0_arc) - 0.02, p0_arc.y)
				var vs1 := Vector3(p1_arc.x, ciudad.altura(p1_arc) - 0.02, p1_arc.y)
				_cara_orientada(g, v_piv, va0, va1, va1, col_esq, Vector3.UP)
				_cara_orientada(g, vs0, va0, va1, vs1, COLOR_SOLERA, Vector3(-n_arc.x, 0.0, -n_arc.y))
