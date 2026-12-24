extends "res://tests/toma_urbana.gd"

const BASE := "res://.local/captures/sprint_02b3/"
var ruta: String
var antiguo := "antes" in OS.get_cmdline_user_args()
var fallos := 0

func _initialize() -> void:
	ruta = BASE+("before/" if antiguo else "after/")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ruta))
	probar.call_deferred()

func medir(nombre: String) -> void:
	var ms: Array[float] = []
	var t := Time.get_ticks_usec()
	var sim := 0
	var ini := 0
	for i in 210:
		var s := Time.get_ticks_usec()
		j.avanzar_cuadro(1./60.)
		if i%15==0:
			j.mando_tiempo.actualizar()
			if j.panel.is_visible_in_tree():
				j.estadisticas()
		if j.camara.seguimiento>=0:
			j.camara.foco = j.flota.coches[j.camara.seguimiento].position
			j.camara.actualizar()
		if nombre=="alternar" and i%15==0:
			e.elegir((i/15)%8)
		if i>=60:
			sim += Time.get_ticks_usec()-s
		await RenderingServer.frame_post_draw
		var ahora := Time.get_ticks_usec()
		if i==59:
			ini = ahora
		if i>=60:
			ms.append((ahora-t)*.001)
		t = ahora
	ms.sort()
	var media := (t-ini)/150000.
	print("UI_METRICA ",JSON.stringify({caso=nombre,fps=1000./media,ms=media,p95=ms[142],p99=ms[148],cpu=sim/150000.,nodos=get_node_count(),recursos=Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),ram=OS.get_static_memory_usage()/1048576.,vram=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,draw=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}))
	if ms.size()!=150 or media<=0. or j.trafico.flota.size()!=56:
		fallos += 1
	if root.get_texture().get_image().save_png(ruta+nombre+".png")!=OK:
		fallos += 1

func probar() -> void:
	await cargar()
	print("EQUIPO ",RenderingServer.get_video_adapter_name(),root.size,j.metricas()," vsync ",DisplayServer.window_get_vsync_mode()," fps ",Engine.max_fps)
	j.menu.aviso.hide()
	j.panel.hide()
	j.visibilidad(false)
	await medir("sin_ui")
	j.visibilidad(true)
	await medir("normal")
	e.abrir()
	await medir("barra")
	e.elegir(1)
	await medir("vias")
	await medir("alternar")
	e.abrir()
	j.mando_tiempo.hora.get_popup().id_pressed.emit(22)
	await medir("noche")
	var t := Time.get_ticks_usec()
	j.menu.principal()
	print("PAUSA_US ",Time.get_ticks_usec()-t)
	await medir("pausa")
	j.menu.reanudar()
	j.alternar_lab()
	await medir("lab")
	j.alternar_lab()
	j.panel.show()
	j.estadisticas()
	await medir("monitor")
	if not antiguo:
		j.panel.call("contraer")
		await medir("compacto")
	j.panel.hide()
	j.reloj.factor = 5
	await medir("x5")
	j.reloj.factor = 1
	j.camara.seguimiento = 0
	await medir("seguir")
	await cargar("main/Barrio02B1")
	j.menu.aviso.hide()
	await medir("barrio")
	if not antiguo:
		e.abrir()
		e.elegir(1)
		for i in 3:
			j.call("ajustar_vidrio",i)
			await medir("vidrio"+str(i))
	if not fallos:
		print("RENDIMIENTO_UI_02B3_OK")
	quit(int(fallos>0))
