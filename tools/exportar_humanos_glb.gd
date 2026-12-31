extends SceneTree
## Exporta los cinco modelos estaticos a partir del generador del juego.
## godot --headless --path . --script res://tools/exportar_humanos_glb.gd

const PERFIL := preload("res://rendering/humanos_v1/perfil_humano.gd")
const ESQUELETO := preload("res://rendering/humanos_v1/esqueleto_humano.gd")
const CONSTRUCTOR := preload("res://rendering/humanos_v1/constructor_humano.gd")
const MALLA := preload("res://rendering/humanos_v1/malla_humano.gd")
const ANIM := preload("res://rendering/humanos_v1/animacion_humana.gd")
const SALIDA := "res://rendering/humanos_v1/modelos"


func _initialize() -> void:
	_exportar.call_deferred()


func _exportar() -> void:
	var destino := ProjectSettings.globalize_path(SALIDA)
	var error := DirAccess.make_dir_recursive_absolute(destino)
	if error != OK:
		push_error("No se pudo crear la carpeta de modelos: %s" % error_string(error))
		quit(1)
		return

	var material := CONSTRUCTOR.material().duplicate() as StandardMaterial3D
	# glTF usa colores de vertice lineales. La malla procedural se crea en sRGB.
	material.vertex_color_is_srgb = false
	material.resource_name = "Humanos_V1"
	for arquetipo: String in PERFIL.lista_arquetipos():
		var nombre := arquetipo.to_lower()
		var modelo := _crear_modelo(arquetipo, material)
		var documento := GLTFDocument.new()
		var estado := GLTFState.new()
		error = documento.append_from_scene(modelo, estado)
		if error == OK:
			error = documento.write_to_filesystem(estado, destino.path_join(nombre + ".glb"))
		modelo.free()
		if error != OK:
			push_error("%s: %s" % [arquetipo, error_string(error)])
			quit(1)
			return
		print("HUMANO_GLB ", arquetipo)
	quit()


func _crear_modelo(arquetipo: String, material: Material) -> Node3D:
	var perfil := PERFIL.resolver({"arquetipo": arquetipo})
	var datos := ESQUELETO.construir(perfil)
	var esqueleto: Skeleton3D = datos.nodo
	root.add_child(esqueleto)
	ANIM.aplicar(esqueleto, datos.huesos, perfil, &"quieto", 0.0, 0.0, 0.0)
	esqueleto.force_update_all_bone_transforms()

	var superficie := SurfaceTool.new()
	superficie.begin(Mesh.PRIMITIVE_TRIANGLES)
	superficie.set_material(material)
	for parte: String in CONSTRUCTOR.PARTES:
		var hueso: String = CONSTRUCTOR.PARTES[parte]
		var pose := esqueleto.get_bone_global_pose(datos.huesos[hueso])
		var malla := MALLA.parte(parte, perfil, datos, 0)
		if malla.get_surface_count() == 0:
			continue
		var datos_malla := malla.surface_get_arrays(0)
		var vertices: PackedVector3Array = datos_malla[Mesh.ARRAY_VERTEX]
		var normales: PackedVector3Array = datos_malla[Mesh.ARRAY_NORMAL]
		var colores: PackedColorArray = datos_malla[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = datos_malla[Mesh.ARRAY_INDEX]
		for indice in indices:
			superficie.set_normal((pose.basis * normales[indice]).normalized())
			superficie.set_color(colores[indice].srgb_to_linear())
			superficie.add_vertex(pose * vertices[indice])
	esqueleto.free()
	superficie.index()

	var modelo := Node3D.new()
	modelo.name = arquetipo
	var malla := MeshInstance3D.new()
	malla.name = "Cuerpo"
	malla.mesh = superficie.commit()
	modelo.add_child(malla)
	malla.owner = modelo
	return modelo
