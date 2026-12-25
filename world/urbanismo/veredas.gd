extends Node3D
## Generador procedural de veredas 3D con soleras, franja verde opcional,
## continuidad en curvas, rebajes vehiculares y rampas peatonales en cruces.
## No se genera automáticamente en caminos de tierra ni rutas rurales.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const COLOR_VEREDA := Color(.64, .62, .57, .7)
const COLOR_SOLERA := Color(.50, .49, .45, .7)
const COLOR_VERDE := Color(.35, .44, .24, .0)
const COLOR_RAMPA := Color(.72, .68, .54, .7)
const ALTO_SOLERA := 0.14
const ALTO_REBAJE := 0.035

var material := ShaderMaterial.new()
var _por_via := {}
var _revision_cache := -1

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	if _revision_cache == ciudad.revision:
		return
	_revision_cache = ciudad.revision
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_por_via.clear()
	# Recolectar puntos de rebaje vehicular por vía (accesos y garajes).
	var rebajes := {}
	for o: Dictionary in ciudad.objetos.values():
		if o.clase != "obra" or int(o.via) <= 0:
			continue
		var vid := int(o.via)
		if not rebajes.has(vid):
			rebajes[vid] = []
		rebajes[vid].append({p = o.frente, radio = 1.6})
		if bool(o.get("garaje", false)):
			rebajes[vid].append({p = o.salida, radio = 2.1})
			for pl: Dictionary in Ciudad.plazas_edificio(o, ciudad.vias):
				rebajes[vid].append({p = pl.entrada_calzada, radio = 2.2})
	for vid: int in ciudad.vias:
		if vid <= 0:
			continue
		var v: Dictionary = ciudad.vias[vid]
		var cfg: Dictionary = v.get("acera_cfg", Ciudad.acera_defecto(v.tipo, v.perfil))
		var lado_cfg: String = str(cfg.get("lado", "ninguno"))
		var ancho: float = float(cfg.get("ancho", 0.0))
		if lado_cfg == "ninguno" or ancho <= 0.05:
			continue
		var malla := _construir_via(ciudad, v, lado_cfg, ancho, bool(cfg.get("franja_verde", false)), rebajes.get(vid, []))
		if malla and malla.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = malla
			mi.material_override = material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_por_via[vid] = mi

func _factor_rebaje(p: Vector2, lista_rebajes: Array, s: float, largo: float, cortes: Dictionary) -> float:
	# Rampa peatonal en extremos e intersecciones.
	if s < 3.6 or s > largo - 3.6:
		return 0.0
	for k: Vector2i in cortes:
		if absf(s - float(cortes[k])) < 4.8:
			return 0.0
	for rb: Dictionary in lista_rebajes:
		if p.distance_to(rb.p) < float(rb.radio):
			return 0.25
	return 1.0

func _construir_via(ciudad: Ciudad, v: Dictionary, lado_cfg: String, ancho: float, franja_verde: bool, lista_rebajes: Array) -> ArrayMesh:
	var g := Geo.new()
	var curva: Curve2D = v.curva
	var largo: float = v.largo
	var paso := 2.0
	var pasos := maxi(2, ceili(largo / paso))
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
		var factores: Array[float] = []
		var valido: Array[bool] = []
		for i in pasos + 1:
			var s := lerpf(0.0, largo, float(i) / float(pasos))
			var c_pt := curva.sample_baked(s)
			var dir := (curva.sample_baked(minf(largo, s + 0.5)) - curva.sample_baked(maxf(0.0, s - 0.5))).normalized()
			var n := dir.orthogonal() * lado
			var p_in := c_pt + n * (b_calzada + 0.02)
			var p_ve := p_in + n * ancho_verde
			var p_out := p_ve + n * ancho_piso
			var h_in := ciudad.altura(p_in)
			var h_out := ciudad.altura(p_out)
			var f := _factor_rebaje(p_in, lista_rebajes, s, largo, v.cortes)
			# Evitar invadir calzadas de otras vías en cruces.
			var cerca_cruce := false
			for k: Vector2i in v.cortes:
				if absf(s - float(v.cortes[k])) < 3.4:
					cerca_cruce = true
					break
			var dy := lerpf(ALTO_REBAJE, ALTO_SOLERA, f)
			puntos_in.append(Vector3(p_in.x, h_in + dy, p_in.y))
			puntos_v_end.append(Vector3(p_ve.x, h_in + dy, p_ve.y))
			puntos_out.append(Vector3(p_out.x, h_out + dy, p_out.y))
			puntos_suelo.append(Vector3(p_in.x, h_in + 0.01, p_in.y))
			factores.append(f)
			valido.append(not cerca_cruce)

		for i in pasos:
			if not valido[i] or not valido[i + 1]:
				continue
			var f_med := (factores[i] + factores[i + 1]) * 0.5
			var col_sol := COLOR_RAMPA if f_med < 0.5 else COLOR_SOLERA
			var col_piso := COLOR_RAMPA if f_med < 0.5 else COLOR_VEREDA
			# Cara vertical de la solera hacia la calzada.
			g.cara(puntos_suelo[i], puntos_in[i], puntos_in[i + 1], puntos_suelo[i + 1], col_sol, Vector3.UP)
			if ancho_verde > 0.05:
				g.cara(puntos_in[i], puntos_v_end[i], puntos_v_end[i + 1], puntos_in[i + 1], COLOR_VERDE, Vector3.UP)
				g.cara(puntos_v_end[i], puntos_out[i], puntos_out[i + 1], puntos_v_end[i + 1], col_piso, Vector3.UP)
			else:
				g.cara(puntos_in[i], puntos_out[i], puntos_out[i + 1], puntos_in[i + 1], col_piso, Vector3.UP)
	if g.puntos.is_empty():
		return null
	return g.malla()
