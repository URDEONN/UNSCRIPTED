extends SceneTree

const Rural = preload("res://scenes/main/rural.gd")
const BASE := "res://captures/sprint_01/"
var escena: Rural
var destino: String
var errores := 0


func _initialize() -> void:
	_ejecutar.call_deferred()


func _foto(nombre: String, ajustes := {}) -> void:
	var opciones := {"modo":"foto","pos":"0,0,0","zoom":54,"giro":0,"angulo":50,"hora":1,"preset":2,"calidad":1}
	opciones.merge(ajustes,true)
	escena.configurar_medicion(opciones)
	root.size = Vector2i(720,720) if opciones.preset==4 else Vector2i(1920,1080)
	root.move_to_center()
	escena.panel.visible = nombre.begins_with("22")
	escena.lab.visible = nombre.begins_with("23")
	if escena.lab.visible:
		escena.lab.sincronizar(escena.ajustes())
	if escena.panel.visible:
		escena.controlado = false
		await create_timer(2.).timeout
		escena.estadisticas()
	for i in 5:
		await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	if imagen.get_size()!=root.size or imagen.save_png(destino+nombre+".png")!=OK:
		errores += 1
	print("VISTA ",nombre," ",imagen.get_size())


func _ejecutar() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	root.borderless = true
	escena = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(escena)
	escena.set_process_unhandled_input(false)
	current_scene = escena
	var serie := OS.get_cmdline_user_args()[0]
	destino = BASE+serie+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destino))
	if serie=="comparisons":
		for angulo in [45,50,55,60,65,70]:
			await _foto("angulo_%d"%angulo,{"angulo":angulo,"preset":4})
		for hora in 4:
			await _foto("luz_%d"%hora,{"hora":hora,"preset":4})
		for preset in 5:
			await _foto("preset_%d"%preset,{"preset":preset})
		for i in 6:
			var coche := escena.trafico.flota[(6-i)%6]
			var p := escena.mapa.carril(coche.s,coche.sentido)
			await _foto("vehiculo_%d"%i,{"pos":"%f,%f,%f"%[p.x,p.y,p.z],"zoom":11,"angulo":55})
		for i in 6:
			await _foto("movimiento_%02d"%i,{"instante":i/30.,"preset":4})
		await _foto("repetida",{"preset":4})
	else:
		await _foto("01_principal")
		await _foto("02_panorama",{"zoom":94,"giro":-17})
		await _foto("03_cuadrada",{"preset":4})
		await _foto("04_asfalto",{"zoom":16,"pos":"-19,0,9"})
		await _foto("05_vehiculos",{"zoom":14,"pos":"4,0,1","angulo":56})
		await _foto("06_bosque",{"zoom":28,"pos":"28,3,17"})
		await _foto("07_claro",{"zoom":31,"pos":"-10,0,-10"})
		await _foto("08_flores",{"zoom":12,"pos":"-8,0,-8"})
		await _foto("09_ramas",{"zoom":19,"pos":"16,4,18","angulo":45,"giro":125})
		await _foto("10_sombras",{"zoom":37,"pos":"-11,0,-12","hora":0})
		for i in 4:
			await _foto(["11_manana","12_mediodia","13_tarde","14_nublado"][i],{"hora":i})
		for i in 4:
			await _foto(["15_480","16_640","17_960","18_nativa"][i],{"preset":i})
		for i in 3:
			await _foto(["19_baja","20_media","21_alta"][i],{"calidad":i})
		await _foto("22_rendimiento")
		await _foto("23_EnvironmentLab")
		await _foto("24_doble_sentido",{"zoom":37,"instante":2.7})
		await _foto("25_valle",{"instante":3.18})
	quit(errores)
