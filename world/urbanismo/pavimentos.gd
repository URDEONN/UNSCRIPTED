extends Node3D
## Pavimentación procedural del suelo (herramienta Suelo).
## Genera una única malla ArrayMesh por lotes (+0.032 m sobre el relieve)
## con soporte para: asfalto, hormigon, adoquin, maicillo, tierra y cesped.
## Compatible con el shader arquitectura.gdshader (sin shaders nuevos).

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const Y_OFF := 0.032
const PASO := 2.0

var material := ShaderMaterial.new()
var _revision_cache := -1

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")

static func _color_tipo(tipo_p: String, k: Vector2i) -> Color:
	var h := float(((k.x * 73856093) ^ (k.y * 19349663)) & 255) / 255.0
	var v := (h - 0.5) * 0.055
	match tipo_p:
		"asfalto":
			return Color(clampf(0.25 + v * 0.5, 0.18, 0.34), clampf(0.26 + v * 0.5, 0.19, 0.35), clampf(0.28 + v * 0.5, 0.21, 0.37), 0.9)
		"hormigon":
			return Color(clampf(0.66 + v * 0.6, 0.56, 0.75), clampf(0.64 + v * 0.6, 0.54, 0.73), clampf(0.59 + v * 0.6, 0.49, 0.68), 0.7)
		"adoquin":
			var warm := (h - 0.5) * 0.08
			return Color(clampf(0.53 + warm, 0.42, 0.64), clampf(0.49 + warm * 0.7, 0.39, 0.58), clampf(0.45 + warm * 0.4, 0.36, 0.54), 0.5)
		"maicillo":
			return Color(clampf(0.73 + v, 0.62, 0.82), clampf(0.65 + v * 0.9, 0.54, 0.74), clampf(0.49 + v * 0.7, 0.40, 0.58), 0.9)
		"tierra":
			return Color(clampf(0.48 + v, 0.38, 0.58), clampf(0.38 + v * 0.8, 0.29, 0.48), clampf(0.27 + v * 0.6, 0.20, 0.36), 0.9)
		"cesped":
			var stripe := 0.032 if (posmod(k.x, 2) == 0) else -0.020
			return Color(clampf(0.35 + stripe, 0.26, 0.48), clampf(0.49 + stripe, 0.38, 0.62), clampf(0.23 + stripe * 0.5, 0.16, 0.34), 0.0)
	return Color(0.55, 0.55, 0.55, 0.7)

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad or _revision_cache == ciudad.revision:
		return
	_revision_cache = ciudad.revision
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if ciudad.pavimentos.is_empty():
		return
	var g := Geo.new()
	for kv: Variant in ciudad.pavimentos:
		var k: Vector2i = kv
		var tipo_p := str(ciudad.pavimentos[k])
		var x0 := float(k.x) * PASO
		var z0 := float(k.y) * PASO
		var x1 := x0 + PASO
		var z1 := z0 + PASO
		var p0 := Vector2(x0, z0)
		var p1 := Vector2(x1, z0)
		var p2 := Vector2(x1, z1)
		var p3 := Vector2(x0, z1)
		var col := _color_tipo(tipo_p, k)
		g.cara(
			Vector3(p0.x, ciudad.altura(p0) + Y_OFF, p0.y),
			Vector3(p1.x, ciudad.altura(p1) + Y_OFF, p1.y),
			Vector3(p2.x, ciudad.altura(p2) + Y_OFF, p2.y),
			Vector3(p3.x, ciudad.altura(p3) + Y_OFF, p3.y),
			col, Vector3.UP
		)
	if not g.puntos.is_empty():
		var m := g.malla()
		if m and m.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

func crear_preview(tipo_p: String) -> Node3D:
	var root_p := Node3D.new()
	var g := Geo.new()
	if tipo_p == "quitar":
		var r := Color("c62828")
		g.vara(Vector3(-1.45, 0.12, -1.45), Vector3(1.45, 0.12, 1.45), 0.18, 0.18, r, 5)
		g.vara(Vector3(1.45, 0.12, -1.45), Vector3(-1.45, 0.12, 1.45), 0.18, 0.18, r, 5)
	else:
		for iz in range(-1, 1):
			for ix in range(-1, 1):
				var x0 := float(ix) * 1.9
				var z0 := float(iz) * 1.9
				var x1 := x0 + 1.9
				var z1 := z0 + 1.9
				var col := _color_tipo(tipo_p, Vector2i(ix + 2, iz + 2))
				g.cara(
					Vector3(x0, 0.08, z0),
					Vector3(x1, 0.08, z0),
					Vector3(x1, 0.08, z1),
					Vector3(x0, 0.08, z1),
					col, Vector3.UP
				)
				g.cara(Vector3(x0, 0.08, z1), Vector3(x1, 0.08, z1), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1), col.darkened(0.22), Vector3.BACK)
				g.cara(Vector3(x1, 0.08, z0), Vector3(x1, 0.08, z1), Vector3(x1, 0.0, z1), Vector3(x1, 0.0, z0), col.darkened(0.22), Vector3.RIGHT)
	var mi := MeshInstance3D.new()
	mi.mesh = g.malla()
	mi.material_override = material
	root_p.add_child(mi)
	return root_p
