extends SceneTree
## Captura el editor a tamaño nativo y el barrio en la cámara normal.
const M = preload("res://scenes/02e_arquitectura/muestrario.gd")
const DIR := "res://captures/02e3_arquitectura/despues/"

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	M.C.Persistencia.dir_base_override = "user://pruebas_02e3"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	run.call_deferred()

func guardar(nombre: String, cuadros := 3) -> void:
	for i in cuadros:
		await process_frame
	await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	if imagen.save_png(DIR+nombre+".png")!=OK:
		quit(1)
	print("VISTA ", nombre, " ", imagen.get_size(), " llamadas ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " primitivas ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func run() -> void:
	root.size = Vector2i(1280,720)
	var lab: Node = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	var c: M.C = lab.controlador
	M.casa(c,9)
	lab.enfocar(Vector3(0,2,0),18,-0.42,-0.85)
	c.fijar_nivel_activo(1)
	c.fijar_mostrar_techo(false)
	lab.panel._botones_cat["PUERTAS"].pressed.emit()
	for dim: Vector2i in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size = dim
		await guardar("20_Editor_%d" % dim.x,24 if dim.x==960 else 4)
	root.size = Vector2i(1280,720)
	lab.panel.visible = false
	await guardar("21_Entrepiso")
	lab.configurar_pendiente(0.12)
	c.preparar_terreno_vivienda("cimientos")
	c.fijar_mostrar_techo(true)
	c.fijar_vista_realista(true)
	lab.enfocar(Vector3(1,2,1),29,-0.42,-0.38)
	await guardar("22_Ladera")
	lab.queue_free()
	await process_frame
	var demo: Node = load("res://scenes/02e_arquitectura/Barrio02E3.tscn").instantiate()
	root.add_child(demo)
	current_scene = demo
	var j: Node = demo.barrio_escena
	j.menu.aviso.hide()
	await guardar("23_Barrio")
	j.seleccionado = 0
	j._conducir()
	await guardar("24_Conduccion",6)
	j.reloj.segundos = 22*3600
	j.iluminar()
	await guardar("25_Conduccion_nocturna")
	quit()
