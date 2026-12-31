extends SceneTree
## Benchmark de mobiliario V1 (Sprint 03E) — headless.
## Mide generación/instanciación de 1, 100, 500 y 1000 muebles estáticos.

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")

var _fallos := 0


func _init() -> void:
	var cat = CATALOGO.new()
	var ids := cat.listar()

	for total in [1, 100, 500, 1000]:
		# Liberar escena previa.
		for c in root.get_children():
			if c.name.begins_with("bench"):
				c.queue_free()
		var cont := Node3D.new()
		cont.name = "bench_%d" % total
		root.add_child(cont)
		# Generación (construir nodos completos).
		var t0 := Time.get_ticks_msec()
		var nodos: Array = []
		for i in total:
			var id: StringName = ids[i % ids.size()]
			var n := cat.construir(id, i % 4, i % 3)
			n.position = Vector3((i % 25) * 1.2, 0, (i / 25) * 1.2)
			cont.add_child(n)
			nodos.append(n)
		var t_gen := Time.get_ticks_msec() - t0
		# Frame lógico de mantenimiento (sin trabajo por cuadro esperado).
		var t1 := Time.get_ticks_msec()
		for _f in 60:
			await process_frame
		var t_frame := (Time.get_ticks_msec() - t1) / 60.0
		print("BENCH total=%d generacion=%.1f ms (%.3f ms/mueble) frame=%.2f ms nodos=%d" % [
			total, float(t_gen), float(t_gen) / float(total), t_frame, cont.get_child_count()])
		if total == 1000:
			_ok_check("1000 muebles sin error", cont.get_child_count() == 1000, "")

	# Estadísticas agregadas del catálogo.
	var tris_total := 0
	var tris_max := 0
	var tris_min := 999999
	var tris_lod2 := 0
	for id in ids:
		var n: Node3D = cat.construir(id, 0, 0)
		var t := _tris(n)
		tris_total += t
		tris_max = maxi(tris_max, t)
		tris_min = mini(tris_min, t)
		n.queue_free()
		var n2: Node3D = cat.construir(id, 0, 2)
		tris_lod2 += _tris(n2)
		n2.queue_free()
	print("CATALOGO n=%d tris_media=%.0f tris_min=%d tris_max=%d tris_lod2_total=%d" % [
		ids.size(), float(tris_total) / ids.size(), tris_min, tris_max, tris_lod2])
	print("BENCH_FALLOS=%d" % _fallos)
	quit(_fallos)


func _ok_check(nombre: String, cond: bool, detalle: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO ", nombre, " ", detalle)


func _meshes(n: Node) -> Array:
	var out := []
	for h in n.get_children():
		if h is MeshInstance3D:
			out.append(h)
		elif h is Node3D:
			out.append_array(_meshes(h))
	return out


func _tris(n: Node) -> int:
	var total := 0
	for mi in _meshes(n):
		var m: Mesh = mi.mesh
		if m != null:
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null and idx.size() > 0:
					total += idx.size() / 3
				else:
					var verts = arr[Mesh.ARRAY_VERTEX]
					total += verts.size() / 3
	return total
