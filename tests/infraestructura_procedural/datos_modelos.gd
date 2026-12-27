extends SceneTree
## Vuelca metadatos de los 40 modelos (tris por LOD, dimensiones AABB,
## anclajes) a captures/infraestructura/datos_modelos.json para la galeria.
## Uso: godot --headless --path . -s tests/infraestructura_procedural/datos_modelos.gd

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")


func _initialize() -> void:
	var datos := {}
	for id in Catalogo.ids():
		var info := Catalogo.info(id)
		var tris := {}
		var dims := Vector3.ZERO
		for lod in [0, 1, 2]:
			tris[str(lod)] = Catalogo.triangulos(id, lod)
		var res := Catalogo.construir(id, 1, 0, true, 4000)
		var mesh: ArrayMesh = res.malla
		if mesh != null:
			dims = mesh.get_aabb().size
		var meta: Dictionary = res.get("meta", {})
		datos[id] = {
			"nombre": info.nombre,
			"categoria": info.categoria,
			"descripcion": info.descripcion,
			"huella": [info.huella.x, info.huella.y],
			"dims": [dims.x, dims.y, dims.z],
			"tris": tris,
			"anclajes": meta.get("anclajes", {}).keys(),
			"variantes": "semilla 1-4 (geometria variable)"}
	var dir := "res://captures/infraestructura/d2"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open("%s/datos_modelos.json" % dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(datos, "  "))
	f.close()
	print("DATOS %d modelos -> %s/datos_modelos.json" % [datos.size(), dir])
	quit(0)
