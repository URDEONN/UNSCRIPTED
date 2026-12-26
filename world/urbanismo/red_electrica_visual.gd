extends Node3D
## Renderizado agrupado de cables aéreos con curvatura catenaria parabólica (U18).
## Usa una sola malla ArrayMesh (sin sombras) que solo se reconstruye cuando cambia red.revision.

const Geo = preload("res://rendering/geometria.gd")
const RedElectrica = preload("res://simulation/infrastructure/red_electrica.gd")

const COLOR_CABLE := Color("202224")
const SEGMENTOS := 8

var red: RedElectrica = null
var altura_fn: Callable = Callable()
var _malla_inst: MeshInstance3D = null
var _mat := StandardMaterial3D.new()
var _rev_cache := -1

func _init() -> void:
	_mat.albedo_color = COLOR_CABLE
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_malla_inst = MeshInstance3D.new()
	_malla_inst.material_override = _mat
	_malla_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_malla_inst)

func configurar(red_ref: RedElectrica, fn_altura: Callable) -> void:
	red = red_ref
	altura_fn = fn_altura
	_rev_cache = -1

func forzar_reconstruccion() -> void:
	_rev_cache = -1

func actualizar() -> void:
	if not red or _rev_cache == red.revision:
		return
	_rev_cache = red.revision
	if red.cables.is_empty():
		_malla_inst.mesh = null
		return
	var g := Geo.new()
	for cb: Dictionary in red.cables.values():
		var na: Dictionary = red.nodos.get(int(cb.a_id), {})
		var nb: Dictionary = red.nodos.get(int(cb.b_id), {})
		if na.is_empty() or nb.is_empty():
			continue
		var pa2: Vector2 = na.p
		var pb2: Vector2 = nb.p
		var ha := float(na.altura_anclaje) + (float(altura_fn.call(pa2)) if altura_fn.is_valid() else 0.0)
		var hb := float(nb.altura_anclaje) + (float(altura_fn.call(pb2)) if altura_fn.is_valid() else 0.0)
		var dist := pa2.distance_to(pb2)
		var sag := clampf(dist * 0.032, 0.25, 1.45)
		var es_trifasico := (str(na.tipo) != "farol" and str(nb.tipo) != "farol")
		var dir_ab := (pb2 - pa2).normalized()
		if dir_ab.length_squared() < 0.001:
			continue
		var lat_a := Vector2.RIGHT.rotated(float(na.get("giro", 0.0)))
		var lat_b := Vector2.RIGHT.rotated(float(nb.get("giro", 0.0)))
		# Evitar cruce visual entre crucetas si apuntan en sentidos opuestos.
		if lat_a.dot(lat_b) < 0.0:
			lat_b = -lat_b
		var offsets: Array = [-0.72, 0.0, 0.72] if es_trifasico else [0.0]
		var radio := 0.022 if es_trifasico else 0.017
		for off: float in offsets:
			var oa := (pa2 + lat_a * off) if str(na.tipo) != "farol" else pa2
			var ob := (pb2 + lat_b * off) if str(nb.tipo) != "farol" else pb2
			var p_ini := Vector3(oa.x, ha, oa.y)
			var p_fin := Vector3(ob.x, hb, ob.y)
			var prev := p_ini
			for si in range(1, SEGMENTOS + 1):
				var t := float(si) / float(SEGMENTOS)
				var pt := p_ini.lerp(p_fin, t)
				pt.y -= 4.0 * sag * t * (1.0 - t)
				g.vara(prev, pt, radio, radio, COLOR_CABLE, 4)
				prev = pt
	_malla_inst.mesh = g.malla()
