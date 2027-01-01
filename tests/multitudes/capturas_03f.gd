extends SceneTree
## Captura del barrio y el inspector en la interfaz real del juego.

const Barrio := preload("res://scenes/laboratories/multitudes/BarrioMultitudes.tscn")


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("CAPTURAS_03F_REQUIERE_VULKAN")
		quit(2)
		return
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var argumentos := OS.get_cmdline_user_args()
	var indice := argumentos.find("--salida")
	var salida := "res://.local/03f/barrio"
	if indice >= 0 and indice + 1 < argumentos.size():
		salida = argumentos[indice + 1]
	var carpeta := ProjectSettings.globalize_path(salida)
	if DirAccess.make_dir_recursive_absolute(carpeta) != OK:
		push_error("CAPTURAS_03F_SALIDA_INVALIDA")
		quit(1)
		return
	var barrio := Barrio.instantiate()
	root.add_child(barrio)
	for cuadro in 85:
		await process_frame
	if barrio.integrador == null or barrio.integrador.gestor.ciudadanos.is_empty():
		push_error("CAPTURAS_03F_SIN_CIUDADANOS")
		quit(1)
		return
	var gestor: GestorMultitudes = barrio.integrador.gestor
	var camara: Variant = barrio.rural.camara
	camara.size = 32.0
	camara.objetivo = 32.0
	camara.foco = Vector3(4.0, 0.0, 10.0)
	camara.actualizar()
	await process_frame
	await RenderingServer.frame_post_draw
	var errores := _capturar(carpeta.path_join("Barrio_03F.png"))
	var elegido: Dictionary = gestor.ciudadanos[0]
	for c: Dictionary in gestor.ciudadanos:
		if (c.posicion as Vector3).distance_squared_to(camara.foco) < (elegido.posicion as Vector3).distance_squared_to(camara.foco):
			elegido = c
	camara.foco = elegido.posicion
	camara.actualizar()
	barrio.integrador.mostrar_inspector_ia(int(elegido.id))
	for cuadro in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	errores += _capturar(carpeta.path_join("Inspector_IA_03F.png"))
	print("CAPTURAS_BARRIO_03F archivos=%d fallos=%d" % [2 - errores, errores])
	quit(1 if errores else 0)


func _capturar(archivo: String) -> int:
	var imagen := root.get_texture().get_image()
	if imagen.is_empty() or imagen.save_png(archivo) != OK:
		push_error("No se pudo guardar " + archivo)
		return 1
	return 0
