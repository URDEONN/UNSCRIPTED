extends Node3D
## Demarcaciones viales procedurales sobre malla superpuesta (+0.042 m sin z-fighting).
## - Líneas centrales discontinuas únicamente en Calle doble (Ruta/unica/par ya van en suelo.gdshader).
## - Pasos de cebra de ANCHO COMPLETO (de solera a solera) alineados con el eje real de cada brazo.
## - Líneas de detención únicamente en la mitad entrante y detrás del paso de cebra.
## - Marcas PARE/CEDA alineadas en la pista entrante.
## Nunca se pinta sobre caminos de tierra.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const BLANCO := Color(.92, .91, .87, .9)
const AMARILLO := Color(.92, .76, .20, .9)
const Y_OFF := 0.042

var _mat := StandardMaterial3D.new()
var _revision_cache := -1
var _cebras_info: Array[Dictionary] = []

func _init() -> void:
	_mat.vertex_color_use_as_albedo = true
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.render_priority = 1

func cebras_info() -> Array[Dictionary]:
	return _cebras_info.duplicate()

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad or _revision_cache == ciudad.revision:
		return
	_revision_cache = ciudad.revision
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_cebras_info.clear()
	var g := Geo.new()
	for vid_v: Variant in ciudad.vias:
		var vid := int(vid_v)
		if vid <= 0:
			continue
		var v: Dictionary = ciudad.vias[vid]
		if str(v.tipo) == "Tierra":
			continue
		_pintar_via(g, ciudad, v)

	# Pasos de cebra de ancho completo y líneas de detención por cada brazo real del cruce.
	for n: Vector2i in ciudad.nodos:
		var brazos := Ciudad.brazos_cruce(ciudad.vias, ciudad.nodos, n)
		if brazos.size() < 2:
			continue
		var tiene_ctrl := ciudad.controles_cruce.has(n)
		for brazo: Dictionary in brazos:
			var v: Dictionary = brazo.via
			if int(v.id) <= 0 or str(v.tipo) == "Tierra":
				continue
			var largo_brazo: float = float(brazo.largo_brazo)
			var d_cebra: float = float(brazo.d_cebra_centro)
			var d_det: float = float(brazo.d_detencion)
			if largo_brazo < d_cebra * 2.0 + 4.5:
				continue
			var curva: Curve2D = v.curva
			var largo: float = float(v.largo)
			var s_corte: float = float(brazo.s_corte)
			var signo_h: float = float(brazo.signo_hacia)
			var ac_cfg: Dictionary = v.get("acera_cfg", Ciudad.acera_defecto(v.tipo, v.perfil))
			var half_w: float = float(v.calzada) * 0.5 - 0.28

			# Paso de cebra de ancho completo sobre el eje de v.curva.
			if str(ac_cfg.get("lado", "ninguno")) != "ninguno" or tiene_ctrl:
				var s_c := clampf(s_corte - signo_h * d_cebra, 1.0, largo - 1.0)
				var p_c := curva.sample_baked(s_c)
				var t_c := (curva.sample_baked(clampf(s_c + signo_h * 0.6, 0.0, largo)) - curva.sample_baked(clampf(s_c - signo_h * 0.6, 0.0, largo))).normalized()
				if t_c.length_squared() < 0.01:
					t_c = brazo.dir_hacia
				var n_lat := Ciudad.derecha_2d(t_c)
				var n_franjas: int = maxi(4, int(round((half_w * 2.0) / 0.82)))
				var min_lat := INF
				var max_lat := -INF
				for k in n_franjas:
					var lat := lerpf(-half_w + 0.20, half_w - 0.20, float(k) / float(maxi(1, n_franjas - 1)))
					var pc := p_c + n_lat * lat
					var pa := pc - t_c * 1.12
					var pb := pc + t_c * 1.12
					if ciudad.punto_libre_de_calzadas(pa, -0.05, int(v.id)) and ciudad.punto_libre_de_calzadas(pb, -0.05, int(v.id)):
						_banda(g, ciudad, pa, pb, 0.38, BLANCO)
						min_lat = minf(min_lat, lat)
						max_lat = maxf(max_lat, lat)
				if max_lat > min_lat:
					_cebras_info.append({nodo = n, via = int(v.id), ancho_franjas = max_lat - min_lat, calzada = float(v.calzada)})

			# Línea de detención sólo en la pista entrante y detrás del paso de cebra.
			if bool(brazo.entra) and largo_brazo >= d_det + 0.8:
				var s_d := clampf(s_corte - signo_h * d_det, 0.8, largo - 0.8)
				var p_d := curva.sample_baked(s_d)
				var t_d := (curva.sample_baked(clampf(s_d + signo_h * 0.6, 0.0, largo)) - curva.sample_baked(clampf(s_d - signo_h * 0.6, 0.0, largo))).normalized()
				if t_d.length_squared() < 0.01:
					t_d = brazo.dir_hacia
				var n_d := Ciudad.derecha_2d(t_d)
				var lat_ini := 0.14 if str(v.perfil) == "doble" else -(float(v.calzada) * 0.5 - 0.18)
				var lat_fin := float(v.calzada) * 0.5 - 0.18
				_banda(g, ciudad, p_d + n_d * lat_ini, p_d + n_d * lat_fin, 0.36, BLANCO)

				if tiene_ctrl:
					var tc := str(ciudad.controles_cruce[n].get("tipo", ""))
					if tc in ["pare", "ceda"]:
						var s_m := clampf(s_corte - signo_h * (d_det + 1.35), 0.8, largo - 0.8)
						var p_m := curva.sample_baked(s_m)
						var lat_centro := float(v.calzada) * 0.25 if str(v.perfil) == "doble" else 0.0
						var pc_m := p_m + n_d * lat_centro
						var hw_m := 0.85 if tc == "pare" else 0.68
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

func _pintar_via(g: Geo, ciudad: Ciudad, v: Dictionary) -> void:
	# suelo.gdshader ya pinta ejes y flechas para Ruta, unica y par.
	if str(v.tipo) != "Calle" or str(v.perfil) != "doble":
		return
	var curva: Curve2D = v.curva
	var largo: float = float(v.largo)
	var exclusiones: Array[Vector2] = []
	for k: Vector2i in v.cortes:
		var sc := float(v.cortes[k])
		var rad := _radio_corte(ciudad, v, k)
		exclusiones.append(Vector2(sc - rad, sc + rad))
	var s := 3.5
	while s < largo - 3.5:
		var s2 := minf(largo - 3.5, s + 2.8)
		var libre := true
		for ex: Vector2 in exclusiones:
			if s2 > ex.x and s < ex.y:
				libre = false
				break
		if libre:
			_banda(g, ciudad, curva.sample_baked(s), curva.sample_baked(s2), 0.14, BLANCO)
		s += 6.2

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
