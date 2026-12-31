extends SceneTree
## Depura el merge LOD2: tamaños de arrays por parte.

func _initialize() -> void:
	var PERFIL = preload("res://rendering/humanos_v1/perfil_humano.gd")
	var ESQ = preload("res://rendering/humanos_v1/esqueleto_humano.gd")
	var MALLA = preload("res://rendering/humanos_v1/malla_humano.gd")
	var perfil: Dictionary = PERFIL.resolver({"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74})
	var esq: Dictionary = ESQ.construir(perfil)
	var PARTES := ["cadera", "torso", "cuello", "cabeza", "brazo_izq", "brazo_der",
		"antebrazo_izq", "antebrazo_der", "mano_izq", "mano_der",
		"muslo_izq", "muslo_der", "pantorrilla_izq", "pantorrilla_der", "pie_izq", "pie_der"]
	for parte in PARTES:
		var mesh: ArrayMesh = MALLA.parte(parte, perfil, esq, 2)
		print("PARTE ", parte, " superficies=", mesh.get_surface_count())
		if mesh.get_surface_count() > 0:
			var arr := mesh.surface_get_arrays(0)
			var v = arr[Mesh.ARRAY_VERTEX]
			var c = arr[Mesh.ARRAY_COLOR]
			var n = arr[Mesh.ARRAY_NORMAL]
			var t = arr[Mesh.ARRAY_INDEX]
			print("  v=", (v as PackedVector3Array).size() if v != null else -1,
				" c=", (c as PackedColorArray).size() if c != null else -1,
				" n=", (n as PackedVector3Array).size() if n != null else -1,
				" t=", (t as PackedInt32Array).size() if t != null else -1)
	# Probar el merge LOD2 directamente.
	var CONSTR = preload("res://rendering/humanos_v1/constructor_humano.gd")
	var padre := Node3D.new()
	root.add_child(padre)
	var lod2 := CONSTR._fusionar_lod2(perfil, esq, padre)
	print("LOD2 mesh superficies=", lod2.mesh.get_surface_count())
	if lod2.mesh.get_surface_count() > 0:
		var arr2 := lod2.mesh.surface_get_arrays(0)
		print("LOD2 v=", (arr2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),
			" c=", (arr2[Mesh.ARRAY_COLOR] as PackedColorArray).size(),
			" n=", (arr2[Mesh.ARRAY_NORMAL] as PackedVector3Array).size(),
			" uv=", (arr2[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size(),
			" i=", (arr2[Mesh.ARRAY_INDEX] as PackedInt32Array).size())
	quit()
