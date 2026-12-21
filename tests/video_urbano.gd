extends "res://tests/toma_urbana.gd"
## Un fotograma de Godot por paso. No se captura el escritorio.
const DURACIONES := [45,32,32,24]
const PUNTO := Vector2(-21,-4)
var obra := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	grabar.call_deferred()

func grabar() -> void:
	var args := OS.get_cmdline_user_args()
	var modo := int(args[0])-1
	var ensayo := args[1]=="ensayo"
	var destino := FileAccess.open(args[1],FileAccess.WRITE) if not ensayo else null
	if not ensayo and destino==null:
		quit(3)
		return
	await cargar("main/rural" if modo in [0,2] else "main/Barrio")
	if modo in [1,3]:
		acabar()
	for f: int in DURACIONES[modo]*30:
		j.simular(1./30.)
		var t := f/30.
		match modo:
			0: general(f,t)
			1:
				var o := casa("R0%d"%(1+floori(t/8)))
				var avance := smoothstep(0.,7.99,fmod(t,8))
				retrato(o,lerpf(-10,33,avance),lerpf(48,26,avance),maxf(13.,o.tam.x*1.18)-avance*1.4)
			2: construccion(f,t)
			3:
				var fase := TAU*t/24.
				enfocar(Vector2(31*sin(fase),44+11*cos(fase)),63+23*cos(fase),-20+t*3,49.)
		if ensayo:
			continue
		await RenderingServer.frame_post_draw
		var imagen := root.get_texture().get_image()
		if imagen.get_size()!=Vector2i(1920,1080):
			quit(4)
			return
		imagen.convert(Image.FORMAT_RGBA8)
		destino.store_buffer(imagen.get_data())
		if destino.get_error()!=OK:
			quit(5)
			return
	if destino:
		destino.close()
	if modo==0 and (c.vias.size()!=5 or c.objetos.size()<36):
		push_error("Barrio incompleto")
	if modo==2 and not c.objetos.has(obra):
		push_error("Falló el historial de la grabación")
	print("VIDEO_OK ",modo+1)
	quit()

func general(f: int,t: float) -> void:
	var abrir := smoothstep(1.,9.,t)
	var fin := smoothstep(36.,45.,t)
	enfocar(Vector2(0,52)*abrir,54+47*abrir-fin*19,fin*-18)
	match f:
		60:
			e.abrir()
			e.elegir(1)
		90: e.confirmar(Vector2(0,3))
		210: e.confirmar(Vector2(4,118))
		225:
			e.limpiar()
			e.confirmar(Vector2(-94,55))
		345:
			e.confirmar(Vector2(111,55))
			e.limpiar()
		360:
			e.vial("Calle",true)
			e.confirmar(Vector2(-94,55))
			e.confirmar(Vector2(-109,109))
		420:
			e.confirmar(Vector2(-51,111))
			e.limpiar()
			e.confirmar(Vector2(74,55))
			e.confirmar(Vector2(77,15))
		480:
			e.confirmar(Vector2(101,0))
			e.elegir(2)
		540:
			Barrio.poblar(c)
			for o: Dictionary in c.objetos.values():
				if o.clase=="obra":
					o.tiempo = 0.
					c.actualizar(o)
			e.elegir(3)
		660: e.elegir(4)
		720: e.elegir(5)
		825: e.abrir()
	if f>90 and f<210:
		e.prever(Vector2(0,3).lerp(Vector2(4,118),(t-3)/4.))
	elif f>225 and f<345:
		e.prever(Vector2(-94,55).lerp(Vector2(111,55),(t-7.5)/4.))
	elif f>360 and f<420:
		e.prever(Vector2(-99,82).lerp(Vector2(-51,111),(t-12)/2.))
	elif f>420 and f<480:
		e.prever(Vector2(76,38).lerp(Vector2(101,0),(t-14)/2.))

func construccion(f: int,t: float) -> void:
	enfocar(Vector2(-18,-2),38.-smoothstep(8.,15.,t)*10,9*sin(t*.31))
	match f:
		0:
			e.abrir()
			e.elegir(3)
			e.prever(PUNTO)
		60:
			e.giro = PI*.25
			e.cursor = Vector2.INF
			e.prever(PUNTO)
		105:
			e.alternar()
			e.prever(Vector2.ZERO)
		150: e.cancelar()
		180:
			e.elegir(3)
			e.alternar()
			e.prever(PUNTO)
		240:
			c.duracion = 12.
			e.confirmar(PUNTO)
			obra = e.seleccion
			if not obra:
				push_error("No se confirmó la vivienda")
			e.elegir(0)
		660:
			e.elegir(6)
			e.prever(c.objetos[obra].p)
		720:
			e.confirmar(c.objetos[obra].p)
			e.elegir(0)
		765: e.historia(false)
		825: e.historia(true)
		885:
			e.historia(false)
			e.abrir()
