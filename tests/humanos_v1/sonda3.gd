extends SceneTree
## Depura posiciones reales de las partes del cuerpo en el mundo.

func _initialize() -> void:
	var escena: PackedScene = load("res://rendering/humanos_v1/humano_v1.tscn")
	var h: Node3D = escena.instantiate()
	root.add_child(h)
	h.configurar({"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74})
	await process_frame
	await process_frame
	var skel: Skeleton3D = null
	for n in h.find_children("*", "Skeleton3D", true, false):
		skel = n
	if skel == null:
		print("SIN ESQUELETO")
		quit()
		return
	print("huesos=", skel.get_bone_count())
	for i in skel.get_bone_count():
		var gp := skel.get_bone_global_pose(i)
		var lr := skel.get_bone_rest(i)
		print("BONE ", skel.get_bone_name(i), " padre=", skel.get_bone_parent(i),
			" gpos=", gp.origin, " rest=", lr.origin, " pose=", skel.get_bone_pose(i).origin)
	for att in skel.get_children():
		var mi: MeshInstance3D = null
		for c in att.get_children():
			mi = c
		if mi == null:
			continue
		print("ATT ", att.name, " bone_name=", att.bone_name, " find=", skel.find_bone(att.bone_name))
		var aabb := mi.get_aabb()
		var gt := mi.global_transform
		var centro := gt * aabb.get_center()
		print(att.bone_name, " att_y=", snappedf(att.global_position.y, 0.01),
			" mesh_c=(", snappedf(centro.x, 0.01), ",", snappedf(centro.y, 0.01), ",", snappedf(centro.z, 0.01), ")",
			" size=(", snappedf(aabb.size.x, 0.01), ",", snappedf(aabb.size.y, 0.01), ",", snappedf(aabb.size.z, 0.01), ")")
	quit()
