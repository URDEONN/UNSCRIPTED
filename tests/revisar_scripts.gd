extends SceneTree

var cantidad: int = 0
var fallos: int = 0


func _initialize() -> void:
	_revisar("res://")
	print("SCRIPTS ", cantidad, " FALLOS ", fallos)
	quit(1 if fallos else 0)


func _revisar(ruta: String) -> void:
	if FileAccess.file_exists(ruta.path_join(".gdignore")):
		return
	for nombre in DirAccess.get_files_at(ruta):
		if nombre.ends_with(".gd"):
			cantidad += 1
			var codigo := load(ruta.path_join(nombre)) as GDScript
			if codigo == null or not codigo.can_instantiate() and not codigo.is_abstract():
				fallos += 1
				push_error("No se pudo cargar " + ruta.path_join(nombre))
	for dir in DirAccess.get_directories_at(ruta):
		if not dir.begins_with("."):
			_revisar(ruta.path_join(dir))
