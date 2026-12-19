extends SceneTree
## Muestreo exacto sin depender del ritmo de escritura en disco.

const Rural = preload("res://scenes/main/rural.gd")
const FPS := 30
var juego: Rural
var seguido := -1


func _initialize() -> void:
	_grabar.call_deferred()


func _camara(t: float) -> void:
	var c := juego.camara
	var bosque := Vector3(19,2,16)
	if t>=10. and t<15.:
		var viaje := smoothstep(10,15,t)
		c.foco = Vector3.ZERO.lerp(bosque,viaje)
		c.size = lerpf(54,39,viaje)
	elif t>=15.:
		# Elegir el coche que está entrando en la curva desde el oeste.
		if seguido<0:
			var mejor := INF
			for v in juego.trafico.flota:
				if v.sentido==1:
					var distancia := absf(juego.mapa.longitud-v.s-93.)
					if distancia<mejor:
						seguido = v.id
						mejor = distancia
		var regreso := smoothstep(25,30,t)
		var viaje := smoothstep(15,20,t)
		var p := juego.flota.coches[seguido].position
		c.foco = bosque.lerp(p,viaje).lerp(Vector3.ZERO,regreso)
		c.size = lerpf(lerpf(39.,20.,viaje),54.,regreso)
	c.actualizar()


func _grabar() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	var archivo := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	if archivo==null:
		quit(3)
		return
	var cuadrado := OS.get_cmdline_user_args()[1]=="cuadrado"
	var tam := Vector2i(720,720) if cuadrado else Vector2i(960,540)
	root.borderless = true
	root.size = tam
	juego = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	current_scene = juego
	juego.set_process_unhandled_input(false)
	juego.configurar_medicion({"modo":"foto","sin_ui":1,"preset":4 if cuadrado else 2})
	for i in 8:
		await RenderingServer.frame_post_draw
	for i in FPS*(11 if cuadrado else 30):
		if i>0:
			juego.simular(1./FPS)
		if not cuadrado:
			_camara(float(i)/FPS)
		await RenderingServer.frame_post_draw
		var imagen := root.get_texture().get_image()
		if imagen.get_size()!=tam:
			quit(4)
			return
		imagen.convert(Image.FORMAT_RGBA8)
		archivo.store_buffer(imagen.get_data())
		if i%150==0:
			print("Cuadro ",i)
	archivo.close()
	print("VIDEO_OK")
	quit()
