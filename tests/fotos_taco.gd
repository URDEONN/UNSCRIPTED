extends "res://tests/toma_urbana.gd"

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	probar.call_deferred()

func probar() -> void:
	await cargar()
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[1].is_valid_identifier():
		quit(2)
		return
	j.menu.almacen.raiz = args[0].get_base_dir()+"/"
	if not j.menu.cargar(args[0].get_file()):
		push_error(j.menu.almacen.error)
		quit(1)
		return
	j.menu.aviso.hide()
	j.camara.seguimiento = -1
	for tiempo in [0,10,60]:
		if tiempo:
			j.simular(10. if tiempo==10 else 50.)
		var focos := [Vector2(-122,130),Vector2(43,119)] if args[1]=="C" else [Vector2(-22,149),Vector2(-5,5),Vector2(12,-17)]
		for foco: Vector2 in focos:
			enfocar(foco,42.,-15.)
			j.capa(0)
			await foto(args[1]+"_%d_%d"%[tiempo,foco.y])
		j.camara.seguimiento = j.trafico.desvio.coche
		j.capa(4)
		await foto(args[1]+"_%d_F7"%tiempo)
		j.camara.seguimiento = -1
	print("FOTOS_OK")
	quit()

func foto(nombre: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png("res://.local/"+nombre+".png")!=OK:
		push_error("Fallo PNG "+nombre)
