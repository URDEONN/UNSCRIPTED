extends Node3D
## Generador procedural de veredas 3D con soleras, franja verde opcional,
## muestreo adaptativo por curvatura, winding coherente en ambos costados,
## esquinas redondeadas en cruces, rebajes vehiculares y soporte de 4 materiales.
## No se genera automáticamente en caminos de tierra ni rutas rurales.

const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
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
const ANCHO_SOLERA := 0.12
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
		var vid := int(o.get("via", -1))
		if o.clase != "obra" or vid <= 0 or not ciudad.vias.has(vid):
			continue
		if not rebajes.has(vid):
			rebajes[vid] = []
		var curva: Curve2D = ciudad.vias[vid].curva
		var variante := int(o.get("variante", int(o.id) % 6))
		var tipo := str(o.tipo)
		if tipo == "P10":
			for x: float in [-5.6, 5.6]:
				_agregar_rebaje(rebajes[vid], curva, CatEdif.local_a_mundo_2d(o, Vector2(x, 6.92)), 1.85)
		elif CatEdif.tiene_garaje(tipo):
			_agregar_rebaje(rebajes[vid], curva, o.entrada, 1.65, o.salida)
			for plaza: Dictionary in Ciudad.plazas_edificio(o, ciudad.vias):
				_agregar_rebaje(rebajes[vid], curva, plaza.punto, 1.65, plaza.entrada_calzada)
		var puertas := CatEdif.puertas_locales(tipo, variante)
		for puerta: Dictionary in puertas:
			_agregar_rebaje(rebajes[vid], curva, CatEdif.local_a_mundo_2d(o, puerta.pos), 0.64)
		if puertas.is_empty() and tipo != "P10" and not CatEdif.tiene_garaje(tipo):
			_agregar_rebaje(rebajes[vid], curva, o.acceso, 0.64, o.frente)
	return rebajes


func _agregar_rebaje(salida: Array, curva: Curve2D, acceso: Vector2, radio: float, eje := Vector2.INF) -> void:
	var s := curva.get_closest_offset(eje if eje.is_finite() else acceso)
	var marco := Trazado.marco(curva, s)
	var lado := signf((acceso - marco[0]).dot(marco[2]))
	if lado != 0.0:
		salida.append({s = s, lado = lado, radio = radio})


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

func _factor_rebaje(lado: float, rebajes: Array, s: float, largo: float, radios: Dictionary, cortes: Dictionary) -> float:
	var f := smoothstep(0.0, 0.9, minf(s, largo - s))
	for k: Vector2i in cortes:
		var radio := float(radios.get(k, 3.95))
		f = minf(f, smoothstep(radio, radio + 0.9, absf(s - float(cortes[k]))))
	for rebaje: Dictionary in rebajes:
		if lado == float(rebaje.lado):
			f = minf(f, smoothstep(float(rebaje.radio), float(rebaje.radio) + 0.65, absf(s - float(rebaje.s))))
	return f


func _cara_orientada(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, normal: Vector3, metros: Array[Vector2] = []) -> void:
	var i := g.puntos.size()
	if (c - a).cross(b - a).dot(normal) >= 0.0:
		g.cara(a, b, c, d, col, normal)
	else:
		g.cara(a, d, c, b, col, normal)
		if not metros.is_empty():
			metros = [metros[0], metros[3], metros[2], metros[1]]
	for j in metros.size():
		g.uv[i + j] = metros[j]


func _piso(g: Geo, interior: Array[Vector3], exterior: Array[Vector3], i: int, col: Color, ancho: float, s: float, t: float) -> void:
	var a := interior[i]
	var b := exterior[i]
	var c := exterior[i + 1]
	var d := interior[i + 1]
	var normal := (b - a).cross(d - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	_cara_orientada(g, a, b, c, d, col, normal, [Vector2(0, s), Vector2(ancho, s), Vector2(ancho, t), Vector2(0, t)])


func _construir_via(ciudad: Ciudad, v: Dictionary, lado_cfg: String, ancho: float, franja_verde: bool, lista_rebajes: Array, mat_nom := "hormigon") -> ArrayMesh:
	var g := Geo.new()
	var curva: Curve2D = v.curva
	var largo: float = float(v.largo)
	var radios := _radios_corte(ciudad, v)
	var col_base := color_material(mat_nom)
	var est: Array[float] = []
	for k: Vector2i in v.cortes:
		var sc := float(v.cortes[k])
		var rb := float(radios.get(k, 3.95))
		for st: float in [sc - rb, sc + rb]:
			if st > 0.05 and st < largo - 0.05:
				est.append(st)
	# Añadir estaciones cerca de cada rebaje vehicular para transiciones nítidas.
	for rb_it: Dictionary in lista_rebajes:
		var s_rb := float(rb_it.s)
		var r_rb := float(rb_it.get("radio", 2.0))
		for d_off: float in [-r_rb - 0.65, -r_rb, r_rb, r_rb + 0.65]:
			var s_e := clampf(s_rb + d_off, 0.05, largo - 0.05)
			est.append(s_e)
	var estaciones := Trazado.estaciones(curva, est, ciudad.altura)

	var lados: Array[float] = []
	if lado_cfg in ["ambos", "derecha"]:
		lados.append(1.0)
	if lado_cfg in ["ambos", "izquierda"]:
		lados.append(-1.0)
	var b_calzada: float = float(v.calzada) * 0.5
	var ancho_verde := Trazado.FRANJA if franja_verde else 0.0
	var ancho_solera := minf(ANCHO_SOLERA, ancho * 0.2)
	var ancho_piso := ancho - ancho_solera

	for lado: float in lados:
		var puntos_in: Array[Vector3] = []
		var puntos_solera: Array[Vector3] = []
		var puntos_v_end: Array[Vector3] = []
		var puntos_out: Array[Vector3] = []
		var puntos_suelo: Array[Vector3] = []
		var puntos_faldon: Array[Vector3] = []
		var normales_n: Array[Vector3] = []
		var factores: Array[float] = []
		var valido: Array[bool] = []
		for s: float in estaciones:
			var m := Trazado.marco(curva, s)
			var c_pt := m[0]
			var n := m[2] * lado
			var p_in := c_pt + n * (b_calzada - 0.08)
			var p_sol := c_pt + n * (b_calzada + ancho_solera)
			var p_ve := p_sol + n * ancho_verde
			var p_out := p_ve + n * ancho_piso
			var h_in := ciudad.altura(p_in)
			var h_ve := ciudad.altura(p_ve)
			var h_out := ciudad.altura(p_out)
			var f := _factor_rebaje(lado, lista_rebajes, s, largo, radios, v.cortes)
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
			puntos_solera.append(Vector3(p_sol.x, ciudad.altura(p_sol) + dy, p_sol.y))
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
			var desde := estaciones[i]
			var hasta := estaciones[i + 1]
			_piso(g, puntos_in, puntos_solera, i, col_sol, ancho_solera, desde, hasta)
			if ancho_verde > 0.0:
				var verde := COLOR_VERDE if not es_rebaje else col_piso
				_piso(g, puntos_solera, puntos_v_end, i, verde, ancho_verde, desde, hasta)
			_piso(g, puntos_v_end, puntos_out, i, col_piso, ancho_piso, desde, hasta)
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
