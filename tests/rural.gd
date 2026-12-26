extends SceneTree

const Rural = preload("res://scenes/main/rural.gd")
const Datos = preload("res://simulation/vehicles/transito.gd")
const Comarca = preload("res://world/generation/comarca.gd")
var fallos := 0
var escena: Rural


func _initialize() -> void:
	_ejecutar.call_deferred()


func comprobar(ok: bool, prueba: String) -> void:
	if ok:
		print("OK ",prueba)
	else:
		fallos += 1
		push_error(prueba)


func pulsar(k: Key) -> void:
	for activa in [true,false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = activa
		root.push_input(e)


func generacion() -> void:
	var m := escena.mapa
	var igual := Comarca.new(m.semilla)
	var otro := Comarca.new(m.semilla+1)
	comprobar(igual.altitudes==m.altitudes and igual.estaciones==m.estaciones,"semilla y trazado")
	comprobar(otro.altitudes!=m.altitudes,"cambio de semilla")
	var correcto := true
	var bosque := escena.bosque
	var raiz := bosque.posiciones.duplicate()
	var instancias := bosque.total
	for p in raiz:
		correcto = correcto and m.distancia(p.x,p.z)>8.1
	comprobar(correcto and raiz.size()>1000,"exclusión de árboles")
	var muestras: Array[Transform3D] = []
	var guardar := func(lista: Array) -> void:
		for dato: Array in lista:
			muestras.append(dato[0])
	bosque.lote_generado.connect(guardar)
	escena.plantar()
	bosque.lote_generado.disconnect(guardar)
	if DisplayServer.get_name()!="headless":
		var indice := 0
		for lote in bosque.lotes:
			var mm := lote.multimesh
			for i in mm.instance_count:
				if not mm.get_instance_transform(i).is_equal_approx(muestras[indice]):
					correcto = false
				indice += 1
		comprobar(correcto and indice==instancias,"lectura gráfica de MultiMesh")
	for t in muestras:
		var p := t.origin
		if not t.is_finite() or absf(p.y-m.altura(p.x,p.z))>.001 or m.distancia(p.x,p.z)<4.18:
			print("Raíz incorrecta ",p)
			correcto = false
			break
	comprobar(correcto and muestras.size()==instancias,"raíces finitas y apoyadas por triángulo")
	correcto = true
	for borde in range(-192,256,64):
		for i in range(-255,256):
			if absf(m.altura(borde-.001,i)-m.altura(borde+.001,i))>.01 or absf(m.altura(i,borde-.001)-m.altura(i,borde+.001))>.01:
				correcto = false
	comprobar(correcto and escena.terreno.get_child_count()==64,"continuidad de las 64 parcelas")
	comprobar(raiz==bosque.posiciones and bosque.total==instancias,"regeneración determinista")


func circulacion() -> void:
	var m := escena.mapa
	var a := Datos.new(m)
	var b := Datos.new(m)
	for i in 180:
		a.avanzar(1./30.)
	for i in 864:
		b.avanzar(1./144.)
	comprobar(is_equal_approx(a.flota[0].s,b.flota[0].s),"30 frente a 144 Hz")
	var frenos := 0
	var valido := true
	var curva := false
	for i in 4200:
		a.avanzar(Datos.PASO)
		for v in a.flota:
			if v.frenando:
				frenos += 1
			if i%15==0:
				var t := a.pose(v)
				var signo := (m.eje(v.s+.5)-m.eje(v.s-.5)).cross(Vector3.UP)
				if signo.dot(t.origin-m.eje(v.s))*v.sentido<1.35 or absf(m.distancia(t.origin.x,t.origin.z)-1.7)>.29 or not t.is_finite():
					valido = false
				if Datos.es_pesado(v.tipo) and v.estado=="curva":
					curva = true
	var menor := INF
	for v in a.flota:
		menor = minf(v.recorrido,menor)
	print("Ruta ",m.longitud," menor ",menor," separación ",a.minima," frenadas (ticks) ",frenos)
	comprobar(valido and curva,"ambos carriles y camión en curva")
	comprobar(frenos>0 and a.minima>2 and menor>m.longitud,"frenos, separación y vuelta de toda la flota")
	var c := Datos.new(m,60)
	c.flota[1].deseada = 0.
	c.avanzar(6.)
	comprobar(c.minima>1.4 and c.flota[0].velocidad<5,"frenado ante líder detenido")


func _ejecutar() -> void:
	escena = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(escena)
	current_scene = escena
	await process_frame
	generacion()
	circulacion()
	var cam := escena.camara
	Input.action_press("norte")
	Input.action_press("derecha")
	cam.mover(.1)
	Input.action_release("norte")
	Input.action_release("derecha")
	comprobar(cam.foco.length()>.1 and cam.giro!=0,"movimiento y giro")
	cam.arrastrar(Vector2(30000,50000),720.)
	cam.acercar(1)
	cam.mover(.12)
	comprobar(cam.size<54 and cam.foco.abs().max_axis_index()!=1 and absf(cam.foco.z)<230,"zoom y límites")
	pulsar(KEY_R)
	comprobar(cam.foco==Vector3.ZERO and cam.giro==0 and cam.size==54,"restauración")
	pulsar(KEY_SPACE)
	var s := escena.trafico.flota[0].s
	escena._process(.3)
	comprobar(escena.pausado and escena.trafico.flota[0].s==s,"pausa")
	pulsar(KEY_SPACE)
	pulsar(KEY_TAB)
	escena._process(.2)
	comprobar(cam.seguimiento==0 and cam.foco.distance_to(escena.flota.coches[0].position)<.01,"seguimiento")
	pulsar(KEY_F1)
	pulsar(KEY_F2)
	comprobar(not escena.interfaz.visible and escena.panel.visible,"interfaz y panel")
	pulsar(KEY_F2)
	pulsar(KEY_F4)
	comprobar(escena.mundo.size==Vector2i(1920,1080),"nativa")
	pulsar(KEY_F9)
	comprobar(escena.mundo.size==Vector2i(720,720) and escena.mundo.get_camera_3d()==cam,"cuadrada y SubViewport")
	if DisplayServer.get_name()!="headless":
		pulsar(KEY_F5)
		await RenderingServer.frame_post_draw
		await process_frame
	pulsar(KEY_F6)
	pulsar(KEY_F7)
	comprobar(escena.hora==2 and escena.guias.modo==4,"iluminación y carriles")
	pulsar(KEY_F8)
	comprobar(escena.lab.visible,"EnvironmentLab")
	escena.lab.archivo = "res://.local/lab_%d.cfg" % Time.get_ticks_usec()
	escena.lab._guardar()
	var prueba := ConfigFile.new()
	comprobar(prueba.load(escena.lab.archivo)==OK and prueba.has_section_key(escena.lab.comparaciones.text,"ajustes"),"guardar ajustes")
	escena.lab.campos.cantidad.value = 0
	escena.lab._cargar()
	comprobar(escena.cantidad==28 and escena.lab.campos.cantidad.value==28,"recargar ajustes")
	for i in 7:
		escena.capa(i)
	var v := escena.lab.valores()
	v.calidad = 0
	v.cantidad = 11
	v.hora = 3
	v.sombras = 0
	escena.aplicar(v)
	comprobar(escena.bosque.calidad==0 and escena.flota.coches.size()==22 and not escena.sol.shadow_enabled,"aplicar comparación")
	escena.predeterminado()
	comprobar(escena.preset==2 and escena.cantidad==28,"valores predeterminados")
	pulsar(KEY_ESCAPE)
	pulsar(KEY_ESCAPE)
	comprobar(escena.menu.visible and not escena.lab.visible,"cerrar herramientas y abrir pausa")
	pulsar(KEY_ESCAPE)
	var inicial := escena.semilla
	pulsar(KEY_F3)
	comprobar(escena.mapa.semilla==inicial+1 and escena.bosque.total>0,"F3 nueva semilla")
	if fallos==0:
		print("RURAL_TEST_OK")
	quit(fallos)
