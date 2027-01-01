extends SceneTree
## Diagnóstico geométrico del catálogo (Sprint 03E).
## Tabla completa: dims reales vs declaradas, tris, anclajes con Y.
## Uso: --script res://tests/mobiliario_v1/diagnostico.gd [-- --tabla]

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")

var _cat = CATALOGO.new()
var _tabla := false


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--tabla":
			_tabla = true
	var problemas := 0
	for id in _cat.listar():
		var n: Node3D = _cat.construir(id, 0, 0)
		var d: Dictionary = _cat.descriptor(id)
		var dim: Vector3 = d.get("dimensiones_m", Vector3.ONE)
		var aabb := AABB()
		var primero := true
		var tris := 0
		var meshes := _meshes(n)
		for mi in meshes:
			var m: Mesh = mi.mesh
			if m == null:
				continue
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var verts = arr[Mesh.ARRAY_VERTEX]
				for v in verts:
					var w: Vector3 = _punto_mundial(mi, v)
					if primero:
						aabb = AABB(w, Vector3.ZERO)
						primero = false
					else:
						aabb = aabb.expand(w)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null and idx.size() > 0:
					tris += idx.size() / 3
				else:
					tris += verts.size() / 3
		if primero:
			print("VACIO ", id)
			problemas += 1
			n.queue_free()
			continue
		var min_y := aabb.position.y
		var max_y := aabb.end.y
		var size := aabb.size
		var notas := []
		if min_y < -0.03:
			notas.append("min_y=%.3f" % min_y)
		var dxd := absf(size.x - dim.x)
		var dyd := absf(size.y - dim.y)
		var dzd := absf(size.z - dim.z)
		if _tabla or dxd > 0.08 or dyd > 0.08 or dzd > 0.08:
			print("%-24s real %5.2fx%5.2fx%5.2f decl %5.2fx%5.2fx%5.2f tris=%4d min_y=%+.2f %s" % [
				id, size.x, size.y, size.z, dim.x, dim.y, dim.z, tris, min_y,
				(" ".join(notas) if notas.size() else "")])
		if dxd > 0.15 or dyd > 0.15 or dzd > 0.15:
			problemas += 1
		# Anclajes: reportar alturas sospechosas.
		for an in n.find_children("anclaje_*", "Marker3D", true, false):
			var ay: float = (an as Marker3D).position.y
			if id.begins_with("silla") or id.begins_with("taburete") or id.begins_with("piso_bar") or id.begins_with("butaca") or id.begins_with("futon"):
				if an.name.contains("asiento") and ay < 0.30 or ay > 0.65:
					print("  ANCLAJE_SOSPECHOSO ", id, " ", an.name, " y=%.3f" % ay)
		n.queue_free()
	print("DIAG_FALLOS=", problemas)
	quit(problemas)


func _punto_mundial(mi: MeshInstance3D, v: Vector3) -> Vector3:
	var p := v
	var cur: Node = mi
	while cur != null:
		if cur is Node3D:
			p = (cur as Node3D).transform * p
		cur = cur.get_parent()
	return p


func _meshes(n: Node) -> Array:
	var out := []
	for h in n.get_children():
		if h is MeshInstance3D:
			out.append(h)
		elif h is Node3D:
			out.append_array(_meshes(h))
	return out
