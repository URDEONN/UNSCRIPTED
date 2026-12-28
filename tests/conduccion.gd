extends SceneTree

const Rural = preload("res://scenes/main/rural.gd")
const Motor = preload("res://simulation/vehicles/conduccion.gd")
var juego: Rural
var fallos := 0
var despeje := INF


func _initialize() -> void:
	_probar.call_deferred()


func comprobar(ok: bool,prueba: String) -> void:
	if ok:
		print("OK ",prueba)
	else:
		fallos += 1
		push_error(prueba)


func tecla(k: Key,activa: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = activa
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func pulsar(k: Key) -> void:
	tecla(k,true)
	tecla(k,false)


func clic(id: int) -> void:
	var coche := juego.flota.coches[id]
	var uv := juego.camara.unproject_position(coche.transform*coche.get_aabb().get_center())
	var rect := juego.lienzo.get_global_rect()
	var e := InputEventMouseButton.new()
	e.position = rect.position+uv/Vector2(juego.mundo.size)*rect.size
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	root.push_input(e)
	e.pressed = false
	root.push_input(e)


func orbitar(x: float,y: float) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(x,y)
	root.push_input(e)


func avanzar(n: int) -> void:
	for i in n:
		juego._process(1./60.)
		if juego.trafico.conductor:
			var cam := juego.perseguidora
			var objetivo := cam.centro+Vector3.UP*cam.altura
			for k in range(1,51):
				var p := objetivo.lerp(cam.position,k/50.)
				despeje = minf(despeje,p.y-juego.mapa.altura(p.x,p.z))


func foto(nombre: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/"+nombre+".png")


func _probar() -> void:
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(960,540)
	juego = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	current_scene = juego
	juego.set_process(false)
	juego.menu.intervalo = 0
	await process_frame
	await process_frame
	var flota := juego.flota
	var datos := juego.trafico
	var coche := flota.coches[0]
	var malla := coche.mesh
	var cam := juego.camara.transform
	var total := flota.coches.size()
	var inicial := coche.position
	var vecino := datos.flota[1].s
	clic(0)
	comprobar(juego.seleccionado==0,"selección en la vista aérea")
	await foto("seleccion")
	pulsar(KEY_F)
	var motor := datos.conductor
	comprobar(motor!=null and juego.mundo.get_camera_3d()==juego.perseguidora,"F activa la cámara")
	if not motor:
		quit(1)
		return
	var normal := juego.perseguidora.posicion
	pulsar(KEY_C)
	var alejada := juego.perseguidora.posicion
	pulsar(KEY_C)
	var cercana := juego.perseguidora.posicion
	pulsar(KEY_C)
	comprobar(normal != alejada and alejada != cercana and cercana != normal
		and juego.perseguidora.posicion == normal, "tres distancias con el mando de cámara")
	pulsar(KEY_B)
	pulsar(KEY_2)
	clic(0)
	tecla(KEY_W,true)
	avanzar(22)
	comprobar(not juego.editor.visible and not juego.pausado and juego.editor.ciudad.objetos.is_empty(),"construcción aislada")
	comprobar(coche.position.distance_to(inicial)>4. and datos.flota[1].s!=vecino and datos.libres.size()==1,"avance y tráfico simultáneo")
	await foto("conduccion")
	tecla(KEY_D,true)
	avanzar(48)
	tecla(KEY_D,false)
	avanzar(26)
	tecla(KEY_W,false)
	var lejos := juego.mapa.distancia(coche.position.x,coche.position.z)
	print("DISTANCIA_EJE ",lejos," ",coche.position)
	comprobar(lejos>5. and coche.mesh==malla and absf(coche.basis.determinant()-1.)<.001,"fuera de la calle sin deformar el modelo")
	await foto("campo")
	tecla(KEY_SPACE,true)
	avanzar(130)
	tecla(KEY_SPACE,false)
	comprobar(motor.velocidad.length()<.1 and not juego.pausado,"freno de mano")
	var previo := juego.perseguidora.transform
	orbitar(375.,-350.)
	avanzar(3)
	comprobar(not previo.is_equal_approx(juego.perseguidora.transform),"órbita con ratón")
	await foto("orbita")
	for i in 90:
		orbitar(19.,0.)
		avanzar(1)
	var final := coche.transform
	pulsar(KEY_F)
	comprobar(juego.mundo.get_camera_3d()==juego.camara and cam.is_equal_approx(juego.camara.transform),"restauración de la cámara")
	avanzar(120)
	comprobar(coche.transform.is_equal_approx(final) and total==flota.coches.size() and coche==flota.coches[0] and total==datos.flota.size(),"sin teletransporte ni duplicado al estacionar")
	var almacen := preload("res://core/persistence/partidas.gd").new("res://.local/prueba_conduccion/")
	var partida := almacen.mundo.capturar(juego,juego.menu.id,"Prueba",juego.menu.creado)
	comprobar(almacen.guardar(partida),"guardar sin modificar partidas del usuario")
	var carga := almacen.cargar(almacen.ultimo)
	comprobar(not carga.is_empty() and carga.trafico.pose(carga.trafico.flota[0]).is_equal_approx(final),"estacionamiento persistente")
	juego.camara.foco = coche.position
	juego.camara.actualizar()
	clic(0)
	pulsar(KEY_F)
	comprobar(datos.conductor!=null,"retomar el mismo coche")
	if not datos.conductor:
		quit(1)
		return
	pulsar(KEY_R)
	motor = datos.conductor
	comprobar(motor.apoyado and motor.velocidad.is_zero_approx() and juego.mapa.distancia(coche.position.x,coche.position.z)<2.2,"R recupera el vehículo")
	tecla(KEY_S,true)
	avanzar(40)
	tecla(KEY_S,false)
	comprobar(motor.velocidad.dot(motor.coche.eje)<-1.,"marcha atrás")
	pulsar(KEY_R)
	final = coche.transform
	pulsar(KEY_F)
	avanzar(1)
	comprobar(coche.position.distance_to(final.origin)<.1 and not datos.libres.has(0),"reincorporación sin salto")
	avanzar(120)
	comprobar(coche.position.distance_to(final.origin)>.5,"la IA vuelve a avanzar")
	_terreno()
	_postes_y_resalto()
	await _camion()
	await _barrio()
	await _travesia()
	print("DESPEJE_MIN ",despeje)
	comprobar(despeje>.24,"segmento de cámara sobre el terreno")
	print("CONDUCCION_FALLOS ",fallos)
	quit(1 if fallos else 0)


func _terreno() -> void:
	var mapa := juego.mapa
	var t := Transform3D(Basis.IDENTITY,mapa.lugar(20.,50.))
	var motor := Motor.new(mapa,0,0,t,0.,Callable())
	motor.gas = 1.
	motor.obras.append({p=Vector2(20.,33.),giro=0.,tam=Vector2(8.,7.),etapa=5})
	for i in 180:
		motor.avanzar(1./30.)
	comprobar(motor.coche.centro.y>38. and motor.coche.centro.y<39. and motor.velocidad.length()<.1,"colisión con edificio")
	motor.obras.clear()
	motor.colocar(t)
	motor.trafico.append(Motor.carroceria(1,3,Transform3D(Basis.IDENTITY,mapa.lugar(20.,33.))))
	for i in 100:
		motor.avanzar(1./30.)
	comprobar(motor.coche.centro.y>37. and motor.coche.centro.y<38.,"colisión con otro vehículo")
	motor.trafico.clear()
	motor.colocar(t)
	var cam := juego.perseguidora
	cam.iniciar(t,juego.flota.coches[0].get_aabb())
	var desnivel := 0.
	for i in 660:
		motor.avanzar(1./30.)
		desnivel = maxf(desnivel,absf(motor.pose.origin.y-t.origin.y))
		cam.girar(Vector2(21.,-50.))
		cam.seguir(motor.pose,motor,1./30.)
		var objetivo := cam.centro+Vector3.UP*cam.altura
		for k in range(1,51):
			var p := objetivo.lerp(cam.position,k/50.)
			despeje = minf(despeje,p.y-mapa.altura(p.x,p.z))
	comprobar(desnivel>1. and motor.coche.centro.y<=-250. and motor.coche.centro.y>=-256.,"desnivel y borde del mapa")


func _postes_y_resalto() -> void:
	var mapa := juego.mapa
	var ciudad := Motor.Ciudad.new(mapa)
	var resalto := Vector2(20., 44.)
	ciudad.colocar_senal("resalto", resalto)
	var inicio := Transform3D(Basis.IDENTITY, mapa.lugar(20., 50.))
	var motor := Motor.new(mapa, 0, 0, inicio, 0., Callable(), {}, ciudad)
	var postes: Array[Vector2] = [Vector2(20., 36.)]
	motor.usar_postes(postes)
	var sobre_resalto := Motor.carroceria(0, 0, Transform3D(Basis.IDENTITY, mapa.lugar(resalto.x, resalto.y)))
	comprobar(motor.puede_colocar(sobre_resalto) and motor._altura_rueda(resalto) > mapa.altura(resalto.x, resalto.y) + .08,
		"el resalto sostiene las ruedas sin actuar como poste")
	motor.gas = 1.
	var golpe := 0.
	for i in 180:
		motor.avanzar(1. / 30.)
		golpe = maxf(golpe, motor.impacto)
	var bloqueo := motor.coche.centro.y
	comprobar(bloqueo > 37.8 and bloqueo < 38.4 and golpe > .18 and motor.velocidad.length() < .1,
		"los postes automáticos bloquean el paso y registran impacto")
	motor.gas = -1.
	for i in 30:
		motor.avanzar(1. / 30.)
	comprobar(motor.coche.centro.y > bloqueo + .5, "el vehículo puede retroceder al golpear un poste")


func _camion() -> void:
	var id := 5
	var coche := juego.flota.coches[id]
	juego.camara.foco = coche.position
	juego.camara.actualizar()
	juego.pausado = true
	juego.reloj.factor = 5
	pulsar(KEY_B)
	clic(id)
	pulsar(KEY_F)
	var t := juego.trafico
	comprobar(t.conductor!=null and juego.seleccionado==id and not juego.pausado,"selección del camión en pausa y con el editor abierto")
	if not t.conductor:
		return
	var otra := t.flota[6].recorrido
	tecla(KEY_SPACE,true)
	avanzar(80)
	await foto("camion")
	avanzar(480)
	tecla(KEY_SPACE,false)
	var origen := coche.transform
	comprobar(t.flota[6].recorrido>otra+30. and t.flota[id].velocidad<.1,"tráfico alrededor del camión detenido")
	for v in t.flota:
		if v.id!=id and t.conductor.coche.separacion(Motor.carroceria(v.id,v.tipo,t.pose(v,false)))!=Vector2.ZERO:
			comprobar(false,"vehículo superpuesto al camión")
	pulsar(KEY_F)
	comprobar(juego.pausado and juego.reloj.factor==5 and juego.editor.is_visible_in_tree() and coche.transform.is_equal_approx(origen),"restaurar pausa, reloj y editor")
	pulsar(KEY_B)
	juego.pausado = false
	juego.reloj.factor = 1


func _barrio() -> void:
	var t := juego.trafico
	juego.Barrio.integrar(juego.editor.ciudad)
	juego.editor.obras.refrescar()
	var id := -1
	for i in 1200:
		juego.simular(1./30.)
		for v: Rural.Transito.Viaje in t.desvio.urbanos.values():
			if v.tramos[v.indice].g.is_empty() and v.distancia-v.tramos[v.indice].desde>6.:
				id = v.coche
				break
		if id>=0:
			break
	comprobar(id>=0,"entrada al barrio")
	if id<0:
		return
	var coche := juego.flota.coches[id]
	juego.camara.foco = coche.position
	juego.camara.actualizar()
	clic(id)
	pulsar(KEY_F)
	comprobar(t.conductor!=null and not t.desvio.urbanos.has(id) and not t.desvio.ocupantes.values().has(id),"suspender el viaje urbano sin reservas fantasma")
	if not t.conductor:
		return
	avanzar(5)
	await foto("barrio")
	var anterior := coche.transform
	pulsar(KEY_F)
	comprobar(coche.transform.is_equal_approx(anterior) and t.desvio.urbanos.has(id),"recuperar el viaje urbano desde el mismo punto")
	avanzar(240)
	comprobar(coche.position.distance_to(anterior.origin)>1.,"continuidad del viaje urbano")


func _travesia() -> void:
	juego.generador = juego.Comarca.TRAVESIA
	juego.densidad_transito = 90.
	juego.generar()
	var t := juego.trafico
	var total := t.flota.size()
	var id := total*3/4
	var coche := juego.flota.coches[id]
	juego.camara.foco = coche.position
	juego.camara.actualizar()
	juego.reloj.fijar_hora(22)
	juego.iluminar()
	clic(id)
	pulsar(KEY_F)
	comprobar(juego.seleccionado==id and t.conductor!=null,"conducir en la travesía y en sentido inverso")
	if not t.conductor:
		return
	avanzar(28)
	await foto("noche")
	comprobar(id in juego.flota.cercanos,"faros desde cámara de perspectiva")
	var eje := t.conductor.coche.eje
	tecla(KEY_A,true)
	tecla(KEY_W,true)
	avanzar(22)
	comprobar(eje.cross(t.conductor.coche.eje)<-.03,"giro a izquierda")
	tecla(KEY_A,false)
	tecla(KEY_W,false)
	tecla(KEY_S,true)
	avanzar(160)
	tecla(KEY_S,false)
	comprobar(t.conductor.velocidad.dot(t.conductor.coche.eje)<=0.,"frenada hasta detenerse o retroceder")
	pulsar(KEY_R)
	var anterior := coche.transform
	pulsar(KEY_F)
	comprobar(coche.transform.is_equal_approx(anterior) and t.flota.size()==total,"salida con tráfico denso")
	avanzar(120)
	comprobar(t.pose(t.flota[id]).is_finite() and juego.flota.coches.size()==total,"flota estable en travesía")
