extends Node3D
## Demarcaciones viales procedurales sobre malla superpuesta (+0.038 m sin z-fighting).
## Incluye líneas centrales (continuas/discontinuas), líneas de detención, pasos de cebra,
## flechas direccionales, marcas PARE/CEDA y zonas de intersección.
## Nunca se pinta sobre caminos de tierra.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const BLANCO := Color(.92, .91, .87, .9)
const AMARILLO := Color(.92, .76, .20, .9)
const Y_OFF := 0.042

var _mat := StandardMaterial3D.new()
var _revision_cache := -1

func _init() -> void:
	_mat.vertex_color_use_as_albedo = true
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.render_priority = 1

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad or _revision_cache == ciudad.revision:
		return
	_revision_cache = ciudad.revision
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var g := Geo.new()
	for vid: int in ciudad.vias:
		if vid <= 0:
			continue
		var v: Dictionary = ciudad.vias[vid]
		if v.tipo == "Tierra":
			continue
		_pintar_via(g, ciudad, v)
	# Pasos de cebra y líneas de detención en intersecciones controladas o con vereda.
	for n: Vector2i in ciudad.red.cruces:
		var cr: Dictionary = ciudad.red.cruces[n]
		var tiene_ctrl := ciudad.controles_cruce.has(n)
		if cr.entradas.size() < 2 and not tiene_ctrl:
			continue
		for cid: String in cr.entradas:
			var car: Dictionary = ciudad.red.carriles[cid]
			if int(car.via) <= 0:
				continue
			var v_c: Dictionary = ciudad.vias.get(int(car.via), {})
			if v_c.is_empty() or v_c.tipo == "Tierra":
				continue
			var pt: Vector2 = car.eje.sample_baked(float(car.largo))
			var dir: Vector2 = (pt - car.eje.sample_baked(maxf(0.0, float(car.largo) - 0.8))).normalized()
			var n_lat: Vector2 = dir.orthogonal()
			# Línea de detención.
			var p_det: Vector2 = pt - dir * 0.65
			_banda(g, ciudad, p_det - n_lat * 1.45, p_det + n_lat * 1.45, 0.36, BLANCO)
			# Paso de cebra en calles con vereda o intersecciones con control.
			var ac_cfg: Dictionary = v_c.get("acera_cfg", Ciudad.acera_defecto(v_c.tipo, v_c.perfil))
			if str(ac_cfg.get("lado", "ninguno")) != "ninguno" or tiene_ctrl:
				var p_cebra: Vector2 = pt + dir * 0.9
				for k in 5:
					var lat := lerpf(-1.35, 1.35, float(k) / 4.0)
					var pc: Vector2 = p_cebra + n_lat * lat
					_banda(g, ciudad, pc - dir * 1.05, pc + dir * 1.05, 0.34, BLANCO)
			# Triángulo/marca amarilla de advertencia en PARE o CEDA.
			if tiene_ctrl:
				var tc: String = str(ciudad.controles_cruce[n].get("tipo", ""))
				if tc == "pare":
					_banda(g, ciudad, pt - dir * 2.1 - n_lat * 0.9, pt - dir * 2.1 + n_lat * 0.9, 0.28, BLANCO)
				elif tc == "ceda":
					_banda(g, ciudad, pt - dir * 2.0 - n_lat * 0.7, pt - dir * 2.0 + n_lat * 0.7, 0.26, AMARILLO)
	if not g.puntos.is_empty():
		var malla := g.malla()
		if malla and malla.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = malla
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

func _pintar_via(g: Geo, ciudad: Ciudad, v: Dictionary) -> void:
	var curva: Curve2D = v.curva
	var largo: float = v.largo
	var es_doble: bool = str(v.perfil) == "doble"
	var es_ruta: bool = v.tipo == "Ruta"
	var color_eje := AMARILLO if es_ruta else BLANCO
	var s := 3.5
	while s < largo - 3.5:
		var s2 := minf(largo - 3.5, s + 2.8)
		var p1 := curva.sample_baked(s)
		var p2 := curva.sample_baked(s2)
		var libre := true
		for k: Vector2i in v.cortes:
			if absf(s - float(v.cortes[k])) < 4.5 or absf(s2 - float(v.cortes[k])) < 4.5:
				libre = false
				break
		if libre:
			if es_doble:
				_banda(g, ciudad, p1, p2, 0.14, color_eje)
			elif str(v.perfil) == "par":
				_banda(g, ciudad, p1, p2, 0.12, BLANCO)
		s += 6.2
	# Flechas direccionales en calles de un sentido.
	if str(v.perfil) in ["unica", "par"]:
		var sf := 10.0
		var sig := -1.0 if bool(v.inversa) else 1.0
		while sf < largo - 8.0:
			var c_pt := curva.sample_baked(sf)
			var dir := ((curva.sample_baked(minf(largo, sf + 0.5)) - curva.sample_baked(maxf(0.0, sf - 0.5))).normalized()) * sig
			var n := dir.orthogonal()
			_banda(g, ciudad, c_pt - dir * 1.1, c_pt + dir * 0.9, 0.18, BLANCO)
			_banda(g, ciudad, c_pt + dir * 0.9, c_pt + dir * 0.2 + n * 0.45, 0.16, BLANCO)
			_banda(g, ciudad, c_pt + dir * 0.9, c_pt + dir * 0.2 - n * 0.45, 0.16, BLANCO)
			sf += 24.0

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
