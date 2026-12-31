extends SceneTree
## Carga los GLB importados por Godot y compara su geometria con el generador.

const HUMANO := preload("res://rendering/humanos_v1/humano_v1.tscn")
const PERFIL := preload("res://rendering/humanos_v1/perfil_humano.gd")
const MODELOS := "res://rendering/humanos_v1/modelos"


func _initialize() -> void:
	_comprobar.call_deferred()


func _comprobar() -> void:
	var fallos := 0
	for arquetipo: String in PERFIL.lista_arquetipos():
		if not _validar(arquetipo):
			fallos += 1
	print("HUMANOS_GLB_FALLOS=", fallos)
	quit(1 if fallos else 0)


func _validar(arquetipo: String) -> bool:
	var ruta := MODELOS.path_join(arquetipo.to_lower() + ".glb")
	var escena := load(ruta) as PackedScene
	if escena == null:
		push_error("No se pudo cargar %s" % ruta)
		return false
	var instancia := escena.instantiate() as Node3D
	if instancia == null:
		push_error("Escena sin raiz 3D en %s" % ruta)
		return false
	root.add_child(instancia)
	var meshes := instancia.find_children("*", "MeshInstance3D", true, false)
	if instancia is MeshInstance3D:
		meshes.append(instancia)
	var humano := HUMANO.instantiate()
	root.add_child(humano)
	humano.configurar({"arquetipo": arquetipo, "lod": 0})
	var esperado: int = humano.estadisticas().triangulos
	var altura: float = humano.obtener_perfil().altura_m
	humano.free()
	var total := 0
	var valido := meshes.size() == 1
	for nodo in meshes:
		var visual := nodo as MeshInstance3D
		var mesh := visual.mesh
		if mesh == null or mesh.get_surface_count() != 1:
			valido = false
			continue
		var limites: AABB = visual.global_transform * mesh.get_aabb()
		var arrays := mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var colores: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		total += indices.size() / 3
		valido = valido and not colores.is_empty() and material != null and material.vertex_color_use_as_albedo
		valido = valido and absf(limites.position.y) < 0.005 and absf(limites.end.y - altura) < altura * 0.04
	instancia.free()
	if not valido or total != esperado:
		push_error("%s: malla, altura, apoyo, material o triangulos invalidos (%d/%d)" % [ruta, total, esperado])
		return false
	print("HUMANOS_GLB_OK ", arquetipo, " ", total)
	return true
