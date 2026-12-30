extends SceneTree
## Sonda: genera miniaturas reales y reporta contenido de píxeles.
## Uso: godot --path . --script res://tests/02e_cierres/sonda_miniaturas.gd

const Miniaturas = preload("res://ui/02e_cierres/miniaturas.gd")
const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("sonda_miniaturas requiere modo gráfico real.")
		quit(2)
		return
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var items := Catalogo.items()
	var texturas: Dictionary = await Miniaturas.generar(items)
	print("SONDA texturas=", texturas.size())
	var dir := "res://captures/02e_1_cierres"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for clave: String in texturas:
		var tex: Texture2D = texturas[clave]
		var img := tex.get_image()
		var colores := {}
		var opacos := 0
		var total := img.get_width() * img.get_height()
		for y in range(0, img.get_height(), 2):
			for x in range(0, img.get_width(), 2):
				var c := img.get_pixel(x, y)
				if c.a > 0.05:
					opacos += 1
				colores[c.to_html(false)] = true
		print("SONDA ", clave, " opacos=", opacos, "/", total / 4, " colores=", colores.size())
		if opacos < 10:
			img.save_png(dir + "/mini_vacia_" + clave + ".png")
		elif clave in ["pandereta_hormigon", "reja_vertical", "puerta_peatonal"]:
			img.save_png(dir + "/mini_" + clave + ".png")
	quit(0)
