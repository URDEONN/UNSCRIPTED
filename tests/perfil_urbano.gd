extends "res://tests/toma_urbana.gd"
## Escenarios separados. A mide el mundo sin editar de la rama actual.
const CALOR := 120
const MUESTRAS := 600

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR+"benchmarks"))
	ejecutar.call_deferred()

func ejecutar() -> void:
	var resultados := []
	for caso: String in ["A","B","C","D","E","F","G","H"]:
		var inicio := Time.get_ticks_usec()
		await cargar("main/Barrio" if caso in ["C","D","E","G"] else "main/rural")
		var carga := Time.get_ticks_usec()-inicio
		inicio = Time.get_ticks_usec()
		if caso in ["D","E"]:
			ampliar(50 if caso=="D" else 100)
		if caso in ["B","F","H"]:
			e.abrir()
		if caso=="H":
			e.elegir(1)
			e.vial("Calle",true)
			e.confirmar(Vector2(0,3))
			e.confirmar(Vector2(14,12))
		var montaje := Time.get_ticks_usec()-inicio
		var preparacion := e.obras.tiempos.duplicate()
		var muestras: Array[float] = []
		var total := 0.
		var tiempos := []
		var anterior := Time.get_ticks_usec()
		for f in CALOR+MUESTRAS:
			if f==CALOR:
				for k in e.obras.tiempos:
					e.obras.tiempos[k] = 0
			var paso := Time.get_ticks_usec()
			match caso:
				"F":
					if f%15==0:
						if c.objetos.is_empty():
							if not c.confirmar(c.proponer("R01",Vector2(-21,-4),0)):
								push_error("No se pudo medir la obra")
								quit(1)
								return
						else:
							c.demoler(c.objetos.keys()[0])
						e.obras.refrescar()
						if f>=CALOR:
							tiempos.append((Time.get_ticks_usec()-paso)*.001)
				"G":
					var fase := f*TAU/MUESTRAS
					enfocar(Vector2(32*sin(fase),55+14*cos(fase)),64+24*sin(fase),f*.16)
				"H":
					e.prever(Vector2(10.+16.*sin(f*.026),30.+6*cos(f*.015)))
			j.simular(1./60.)
			await RenderingServer.frame_post_draw
			var ahora := Time.get_ticks_usec()
			if f>=CALOR:
				var ms := (ahora-anterior)*.001
				muestras.append(ms)
				total += ms
			anterior = ahora
		muestras.sort()
		var bajo := 0.
		for i in 6:
			bajo += muestras[-1-i]
		var fila := {caso=caso,edificios=e.modelos.size()-e.solares.size(),configuracion=j.metricas(),
			sistema=OS.get_name()+" "+OS.get_version(),cpu=OS.get_processor_name(),motor=Engine.get_version_info().string,
			gpu=RenderingServer.get_video_adapter_name(),driver=RenderingServer.get_current_rendering_driver_name(),
			renderer=RenderingServer.get_current_rendering_method(),vsync=DisplayServer.window_get_vsync_mode(),
			salida=str(root.size),calentamiento=CALOR,muestras=MUESTRAS,duracion_s=total*.001,
			fps=MUESTRAS*1000./total,minimo=1000./muestras.back(),bajo_1=6000./bajo,
			media=total/MUESTRAS,p95=muestras[569],p99=muestras[593],nodos=get_node_count(),
			CPU_MiB=OS.get_static_memory_usage()/1048576.,GPU_MiB=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,
			objetos=Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			llamadas=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			iniciar_us=carga,montaje_us=montaje,preparacion=preparacion,ediciones_ms=tiempos,costes=e.obras.tiempos.duplicate()}
		resultados.append(fila)
		print("PERFIL ",caso," ",fila.edificios," ",fila.fps)
		var archivo := FileAccess.open(DIR+"benchmarks/urbano.json",FileAccess.WRITE)
		archivo.store_string(JSON.stringify(resultados,"  "))
		archivo.close()
	print("PERFIL_OK")
	quit()

func ampliar(meta: int) -> void:
	var n := e.modelos.size()-e.solares.size()
	for z: int in [-181,188,-222,228]:
		if n>=meta:
			break
		var via := c.trazar(Vector2(-226,z),Vector2(226,z))
		if c.confirmar(via):
			n += Barrio.repartir(c,via.id,["R01","R02","R03","R04"],meta-n)
	e.obras.refrescar()
	acabar()
	if n!=meta:
		push_error("Objetivo de estrés %d, obtenido %d"%[meta,n])
