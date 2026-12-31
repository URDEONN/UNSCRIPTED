extends SceneTree
## Prueba mÃ­nima de Skeleton3D: 2 huesos, rests local/global, attachments.

func _initialize() -> void:
	var skel := Skeleton3D.new()
	root.add_child(skel)
	# Hueso raÃ­z en (0,1,0), hijo en (0,0.4,0) mundo.
	skel.add_bone("raiz")
	skel.set_bone_rest(0, Transform3D(Basis(), Vector3(0, 1, 0)))
	skel.add_bone("hijo")
	skel.set_bone_parent(1, 0)
	# rest local del hijo: padre esta en (0,1,0) con base identidad -> local (0,-0.6,0)
	skel.set_bone_rest(1, Transform3D(Basis(), Vector3(0, -0.6, 0)))
	var att := BoneAttachment3D.new()
	att.bone_name = &"hijo"
	skel.add_child(att)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.1, 0.1)
	mi.mesh = bm
	att.add_child(mi)
	skel_reset(skel)
	await process_frame
	await process_frame
	print("raiz gpose=", skel.get_bone_global_pose(0))
	print("hijo gpose=", skel.get_bone_global_pose(1))
	print("raiz pose=", skel.get_bone_pose(0))
	print("hijo pose=", skel.get_bone_pose(1))
	print("att pos=", att.global_position)
	print("mi aabb center mundo=", mi.global_transform * mi.get_aabb().get_center())
	quit()

func skel_reset(s: Skeleton3D) -> void:
	s.reset_bone_poses()
