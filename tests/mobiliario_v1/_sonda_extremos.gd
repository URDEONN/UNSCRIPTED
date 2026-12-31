extends SceneTree
## Sonda: para un id, lista los vértices extremos por color.
## Uso: --script res://tests/mobiliario_v1/_sonda_extremos.gd -- <id>

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("falta id")
		quit(1)
		return
	var id := StringName(args[0])
	var cat := CATALOGO.new()
	var n: Node3D = cat.construir(id, 0, 0)
	for mi in _meshes(n):
		var m: Mesh = mi.mesh
		if m == null:
			continue
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			var xmin := 1e9
			var xmax := -1e9
			var ymin := 1e9
			var ymax := -1e9
			var zmin := 1e9
			var zmax := -1e9
			var cmin := Color.WHITE
			var cmax := Color.WHITE
			for i in verts.size():
				var v := verts[i]
				if v.x < xmin:
					xmin = v.x
					cmin = cols[i]
				if v.x > xmax:
					xmax = v.x
					cmax = cols[i]
				if v.y < ymin:
					ymin = v.y
				if v.y > ymax:
					ymax = v.y
				if v.z < zmin:
					zmin = v.z
				if v.z > zmax:
					zmax = v.z
			print(mi.name, " x[%.3f..%.3f] y[%.3f..%.3f] z[%.3f..%.3f] cmin=%s cmax=%s" % [xmin, xmax, ymin, ymax, zmin, zmax, cmin, cmax])
	quit(0)


func _meshes(n: Node) -> Array:
	var out := []
	for h in n.get_children():
		if h is MeshInstance3D:
			out.append(h)
		elif h is Node3D:
			out.append_array(_meshes(h))
	return out
