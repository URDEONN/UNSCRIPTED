extends Node3D
class_name SelectorCiudadano
## Selección de ciudadanos mediante raycast compatible con la cámara ortográfica del Sandbox
## (`rural.camara` sobre el `SubViewport` `rural.mundo`) y con cámaras en perspectiva.
## Muestra un anillo inferior discreto a ras de suelo sin ocultar el cuerpo del personaje.

const ProyeccionTerreno := preload("res://world/urbanismo/herramientas/proyeccion_terreno.gd")
const AdaptadorPoblacionScript := preload("res://simulation/control_ciudadano/adaptador_poblacion_codex.gd")

const RADIO_PICK_M := 0.56

var _anillo: MeshInstance3D = null
var _mat_anillo: StandardMaterial3D = null
var _pulso: float = 0.0


func _ready() -> void:
	_anillo = MeshInstance3D.new()
	_anillo.name = "MarcadorSeleccionCiudadano"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.35
	torus.outer_radius = 0.45
	torus.rings = 28
	torus.ring_segments = 10
	_anillo.mesh = torus
	_anillo.scale = Vector3(1.0, 0.22, 1.0)
	_anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_mat_anillo = StandardMaterial3D.new()
	_mat_anillo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_anillo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_anillo.albedo_color = Color(0.24, 0.88, 0.96, 0.82)
	_mat_anillo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_anillo.material_override = _mat_anillo
	_anillo.visible = false
	add_child(_anillo)


func seleccionar_por_pantalla(
	pos_pantalla: Vector2,
	rural: Node,
	camara: Camera3D,
	adaptador: AdaptadorPoblacionScript,
	ignorar_id: int = -1
) -> int:
	if camara == null or adaptador == null or not adaptador.esta_disponible():
		return -1

	var coord_vp := pos_pantalla
	if rural != null:
		var lienzo: Control = rural.get("lienzo") if "lienzo" in rural else null
		var mundo_vp: SubViewport = rural.get("mundo") if "mundo" in rural else null
		if lienzo != null and mundo_vp != null:
			coord_vp = ProyeccionTerreno.coordenadas_mundo(pos_pantalla, lienzo, mundo_vp)

	var origen := camara.project_ray_origin(coord_vp)
	var dir := camara.project_ray_normal(coord_vp)
	if dir.length_squared() < 0.0001:
		return -1
	dir = dir.normalized()
	return seleccionar_por_rayo(origen, dir, adaptador, ignorar_id)


func seleccionar_por_rayo(
	origen_rayo: Vector3,
	dir_rayo: Vector3,
	adaptador: AdaptadorPoblacionScript,
	ignorar_id: int = -1
) -> int:
	if adaptador == null or not adaptador.esta_disponible():
		return -1
	var dir := dir_rayo.normalized()
	var mejor_id := -1
	var mejor_profundidad := INF

	for c: Dictionary in adaptador.listar_ciudadanos():
		var cid := int(c.get("id", -1))
		if cid <= 0 or cid == ignorar_id:
			continue
		var vis: Node3D = adaptador.obtener_visual_ciudadano(cid)
		if vis != null and not vis.visible:
			continue
		var pos: Vector3 = c.get("posicion", Vector3.ZERO)
		var alt := clampf(float(c.get("altura_m", 1.72)), 1.35, 2.05)
		var seg_a := pos + Vector3(0.0, 0.15, 0.0)
		var seg_b := pos + Vector3(0.0, alt - 0.08, 0.0)
		var hit := _distancia_rayo_segmento(origen_rayo, dir, seg_a, seg_b)
		var dist_min := float(hit.x)
		var t_rayo := float(hit.y)
		if t_rayo < 0.0:
			continue
		if dist_min <= RADIO_PICK_M and t_rayo < mejor_profundidad:
			mejor_profundidad = t_rayo
			mejor_id = cid

	return mejor_id


func seleccionar_mas_cercano(
	punto_mundo: Vector3,
	adaptador: AdaptadorPoblacionScript,
	radio_max: float = 18.0,
	ignorar_id: int = -1
) -> int:
	if adaptador == null or not adaptador.esta_disponible():
		return -1
	var mejor_id := -1
	var mejor_d := radio_max
	for c: Dictionary in adaptador.listar_ciudadanos():
		var cid := int(c.get("id", -1))
		if cid <= 0 or cid == ignorar_id:
			continue
		var pos: Vector3 = c.get("posicion", Vector3.ZERO)
		var d := pos.distance_to(punto_mundo)
		if d < mejor_d:
			mejor_d = d
			mejor_id = cid
	return mejor_id


func actualizar_marcador(
	posicion: Vector3,
	mostrar: bool,
	controlado_activo: bool,
	dt: float
) -> void:
	if _anillo == null:
		return
	_anillo.visible = mostrar
	if not mostrar:
		return
	_pulso = fmod(_pulso + dt * 3.2, TAU)
	var factor := 1.0 + 0.06 * sin(_pulso)
	_anillo.global_position = posicion + Vector3(0.0, 0.045, 0.0)
	_anillo.scale = Vector3(factor, 0.22, factor)
	if _mat_anillo != null:
		if controlado_activo:
			_mat_anillo.albedo_color = Color(0.32, 0.94, 0.56, 0.68)
		else:
			_mat_anillo.albedo_color = Color(0.24, 0.88, 0.96, 0.84)


static func _distancia_rayo_segmento(
	ro: Vector3,
	rd: Vector3,
	a: Vector3,
	b: Vector3
) -> Vector2:
	# Devuelve Vector2(distancia_minima, t_a_lo_largo_del_rayo)
	var u := rd
	var v := b - a
	var w := ro - a
	var a_dot := u.dot(u)
	var b_dot := u.dot(v)
	var c_dot := v.dot(v)
	var d_dot := u.dot(w)
	var e_dot := v.dot(w)
	var denom := a_dot * c_dot - b_dot * b_dot

	var sc := 0.0
	var tc := 0.0
	if denom < 1e-6:
		sc = 0.0
		tc = clampf(e_dot / maxf(1e-6, c_dot), 0.0, 1.0)
	else:
		sc = (b_dot * e_dot - c_dot * d_dot) / denom
		tc = (a_dot * e_dot - b_dot * d_dot) / denom
		if tc < 0.0:
			tc = 0.0
			sc = -d_dot / maxf(1e-6, a_dot)
		elif tc > 1.0:
			tc = 1.0
			sc = (b_dot - d_dot) / maxf(1e-6, a_dot)

	if sc < 0.0:
		return Vector2(INF, -1.0)
	var p_rayo := ro + u * sc
	var p_seg := a + v * tc
	return Vector2(p_rayo.distance_to(p_seg), sc)
