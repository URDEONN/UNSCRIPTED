extends "res://tests/toma_urbana.gd"

var carpeta: String

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	carpeta = "res://.local/sprint_02b/"+("antes/" if "antes" in OS.get_cmdline_user_args() else "despues/")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(carpeta))
	ejecutar.call_deferred()

func foto(nombre: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(carpeta+nombre+".png")!=OK:
		push_error(nombre)

func medir(caso: String,acelerado := false) -> void:
	var ms: Array[float] = []
	var inicio := 0
	var cpu := 0
	var anterior := Time.get_ticks_usec()
	for i in 240:
		var t := Time.get_ticks_usec()
		if acelerado:
			j.avanzar_cuadro(1./60.)
		else:
			j.simular(1./60.)
		if i>=60:
			cpu += Time.get_ticks_usec()-t
		await RenderingServer.frame_post_draw
		var ahora := Time.get_ticks_usec()
		if i==59:
			inicio = ahora
		if i>=60:
			ms.append((ahora-anterior)*.001)
		anterior = ahora
	ms.sort()
	print("MEDIDA ",caso," ",{urbanos=j.trafico.desvio.urbanos.size(),fps=180e6/(anterior-inicio),media=(anterior-inicio)/180000.,p95=ms[170],p99=ms[178],maximo=ms.back(),simular_ms=cpu/180000.,ram=OS.get_static_memory_usage()/1048576.,vram=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,dibujos=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),vsync=DisplayServer.window_get_vsync_mode(),tope=Engine.max_fps})

func ejecutar() -> void:
	await cargar()
	print(j.metricas(),RenderingServer.get_video_adapter_name(),root.size)
	await foto("rural")
	await medir("rural")
	var t := Time.get_ticks_usec()
	Barrio.calles(c)
	var tierra := c.trazar(Vector2(42,55),Vector2(42,105),"Tierra")
	if not c.confirmar(tierra):
		push_error(tierra.error)
	e.obras.refrescar()
	print("CALLES_MS ",(Time.get_ticks_usec()-t)*.001)
	for vista: Array in [["tierra",42,55,26],["curva",-86,77,66],["cruce",2,55,35],["acceso",0,3,29],["t",74,55,29],["bosque",0,90,46]]:
		enfocar(Vector2(vista[1],vista[2]),vista[3],15)
		await foto(vista[0])
	enfocar(Vector2(1,40),47,84,18)
	await foto("lateral")
	enfocar(Vector2(1,55),86,-12)
	Barrio.poblar(c)
	e.obras.refrescar()
	await foto("barrio")
	await medir("barrio")
	j.capa(4)
	await foto("red")
	await medir("red")
	j.capa(2)
	await foto("ambiente")
	j.capa(0)
	e.abrir()
	e.elegir(1)
	await foto("menu")
	await cargar("main/Barrio02B")
	for segundo in 120:
		j.trafico.avanzar(1.)
		if j.trafico.desvio.urbanos.size()>=5:
			break
	await medir("integracion")
	j.capa(4)
	await medir("integracion_f7")
	print("PERFIL_02B_OK")
	quit()
