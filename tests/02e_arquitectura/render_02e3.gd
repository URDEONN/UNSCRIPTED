extends SceneTree
## Barrido de carga gráfica con instancias finales (cuerpos y dos LOD).
## Incluye todas las casas en el encuadre. Usa las mismas recetas en ambas ramas.
const M = preload("res://scenes/02e_arquitectura/muestrario.gd")
const MUESTRAS := 12

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280,720)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 1200
	var sol := DirectionalLight3D.new()
	root.add_child(sol)
	sol.rotation_degrees = Vector3(-48,32,0)
	sol.shadow_enabled = true
	var c := M.C.new()
	root.add_child(c)
	var recetas := []
	for i in 10:
		recetas.append(M.casa(c,i,Vector3.ZERO,0.0,false))
	c.desactivar()
	var acumulados := 0
	for n: int in [1,10,50,100,250]:
		var t0 := Time.get_ticks_usec()
		for i in range(acumulados,n):
			var doc: Dictionary = recetas[i%10].duplicate(true)
			doc.id = "v_%d" % i
			# Expandir la cuadrícula sin desplazar las casas existentes.
			var lado := floori(sqrt(i))
			var k := i-lado*lado
			var columna := k if k<lado else lado
			var fila := lado if k<lado else 2*lado-k
			doc.parcela.origen_mundo = Vector3(columna*25,0,fila*25)
			c.instanciar_vivienda_finalizada(doc)
		var ms := (Time.get_ticks_usec()-t0)*0.001
		var ancho := ceili(sqrt(n))
		var centro := Vector3(12.5,0,12.5)*(ancho-1)
		cam.size = 25*ancho
		cam.look_at_from_position(centro+Vector3(0,0.8,0.6)*maxf(32,23*ancho),centro)
		for j in 5:
			await RenderingServer.frame_post_draw
		var t := Time.get_ticks_usec()
		var pico := 0.0
		var dt := 0.0
		for j in MUESTRAS:
			await RenderingServer.frame_post_draw
			var ahora := Time.get_ticks_usec()
			var intervalo := (ahora-t)*0.001
			pico = maxf(pico,intervalo)
			dt += intervalo
			t = ahora
		print("RENDER_02E3 ",JSON.stringify({"casas":n,"nuevas":n-acumulados,"generar_ms":ms,
			"ms":dt/MUESTRAS,"max":pico,"fps":1000*MUESTRAS/dt,"nodos":get_node_count(),
			"llamadas":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitivas":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			"memoria":OS.get_static_memory_usage()}))
		acumulados = n
	quit()
