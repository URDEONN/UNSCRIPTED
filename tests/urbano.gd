extends SceneTree
const Rural = preload("res://scenes/main/rural.gd")
var j: Rural
var fallos := 0

func _initialize() -> void:
	probar.call_deferred()

func validar(ok: bool,etiqueta: String) -> void:
	if not ok:
		fallos += 1
		push_error(etiqueta)

func tecla(k: Key,ctrl := false) -> void:
	for presion in [true,false]:
		var evento := InputEventKey.new()
		evento.keycode = k
		evento.pressed = presion
		evento.ctrl_pressed = ctrl
		root.push_input(evento)

func clic(pos: Vector2) -> void:
	for presion in [true,false]:
		var evento := InputEventMouseButton.new()
		evento.button_index = MOUSE_BUTTON_LEFT
		evento.position = pos
		evento.pressed = presion
		root.push_input(evento)

func pantalla(p: Vector2) -> Vector2:
	var uv := j.camara.unproject_position(j.mapa.lugar(p.x,p.y))
	return j.lienzo.position+uv*j.lienzo.size/Vector2(j.mundo.size)

func probar() -> void:
	root.borderless = true
	j = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(j)
	current_scene = j
	var e := j.editor
	e.automatico = true
	var c := e.ciudad
	var h := j.mapa.altitudes.duplicate()
	var arboles := j.bosque.total
	await process_frame
	tecla(KEY_B)
	tecla(KEY_SPACE)
	validar(j.pausado and e.visible,"B y pausa")
	var fase := j.trafico.flota[0].s
	tecla(KEY_4)
	await process_frame
	for tam: Vector2i in [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]:
		root.size = tam
		for i in 4:
			await process_frame
		for preset: int in [0,2,3,4]:
			j.preset = preset
			j.encuadrar()
			for zoom: float in [12.,94.]:
				j.camara.foco = Vector3(-57,0,32)
				j.camara.size = zoom
				j.camara.objetivo = zoom
				j.camara.giro = 37
				j.camara.actualizar()
				var p := Vector2(-56.5,33)
				validar(e.punto(pantalla(p)).distance_to(p)<.04,"proyección %s %s %s"%[tam,preset,zoom])
			if preset==4:
				validar(not e.punto(Vector2(9,18)).is_finite(),"bandas laterales")
		if DisplayServer.get_name()!="headless":
			validar(e.size.x<=tam.x and e.position.x>=0 and e.position.y>=0 and e.get_global_rect().end.y<=tam.y,"barra %s %s"%[tam,e.get_global_rect()])
	validar(e.panel.get_child_count()==4,"catálogo")
	tecla(KEY_R)
	validar(e.giro!=0 and j.camara.giro==37,"R contextual")
	tecla(KEY_G)
	validar(not e.ajuste,"ajuste libre")
	tecla(KEY_G)
	tecla(KEY_ESCAPE)
	tecla(KEY_R)
	validar(e.modo==0 and j.camara.giro==0,"restaurar cámara")
	j.preset = 2
	j.encuadrar()
	e.confirmar(Vector2(0,3))
	validar(e.seleccion==0,"seleccionar circuito sin demolerlo")
	tecla(KEY_2)
	tecla(KEY_M)
	e.prever(Vector2(17.4,27.1))
	validar(e.cursor==Vector2(17,27),"cuadrícula opcional")
	tecla(KEY_M)
	await process_frame
	await process_frame
	var boton_ambos := e.subbarra.get_child(0) as Button
	clic(boton_ambos.get_global_transform_with_canvas() * (boton_ambos.size * 0.5))
	validar(not e.inicio.is_finite(),"clic de interfaz")
	clic(pantalla(Vector2(0,3)))
	validar(e.inicio.is_finite(),"inicio desde pantalla")
	tecla(KEY_ESCAPE)
	validar(not e.inicio.is_finite() and c.objetos.is_empty(),"cancelación")
	e.confirmar(Vector2(0,3))
	e.confirmar(Vector2(4,118))
	validar(c.vias.size()==2,"conexión rural construida")
	e.obras.refrescar()
	var altura_via := j.mapa.altitudes.duplicate()
	var cantidad_via := j.bosque.total
	tecla(KEY_4)
	var p := Vector2(-14,42)
	e.prever(p)
	validar(e.propuesta.error=="" and e.fantasma.visible and altura_via==j.mapa.altitudes,"previsualización sin mutar")
	e.confirmar(p)
	if not c.objetos.has(2):
		push_error("Obra no creada "+e.detalle.text)
		quit(1)
		return
	var o: Dictionary = c.objetos[2]
	validar(e.obras.regiones.size()>0 and e.obras.regiones.size()<16,"actualización localizada")
	e.obras.refrescar()
	validar(j.bosque.total<cantidad_via and j.bosque.total>arboles*.95,"conservación del bosque")
	for esquina: Vector2 in o.pol:
		validar(absf(c.altura(esquina)-o.cota)<.01,"cota bajo la esquina")
	if DisplayServer.get_name()!="headless":
		for k: Vector2i in j.terreno.piezas:
			if not Rect2(Vector2(k),Vector2(64,64)).grow(20).has_point(o.p):
				continue
			var vertices: PackedVector3Array = j.terreno.piezas[k].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var coincide := true
			for punto in vertices:
				if absf(punto.y-c.altura(Vector2(punto.x,punto.z)))>.0005:
					coincide = false
					break
			validar(coincide,"malla y altura lógica de la región %s"%k)
	var contacto := true
	for raiz in j.bosque.posiciones:
		if c.distancia(o,Vector2(raiz.x,raiz.z))<=0:
			contacto = contacto and j.bosque.exclusion.has(roundi(raiz.x)+256+(roundi(raiz.z)+256)*513)
	validar(contacto,"exclusión de árboles en la casa")
	j._process(6.)
	validar(o.tiempo==0 and fase==j.trafico.flota[0].s,"edición en pausa")
	tecla(KEY_1)
	j.camara.foco = j.mapa.lugar(o.p.x,o.p.y)
	j.camara.actualizar()
	var uv := j.camara.unproject_position(j.camara.foco+Vector3.UP*2.85)
	clic(j.lienzo.position+uv*j.lienzo.size/Vector2(j.mundo.size))
	validar(e.seleccion==o.id,"seleccionar por cubierta")
	e.resumen()
	validar(e.detalle.text.contains("R01"),"inspector")
	e.terminar()
	validar(o.etapa==5 and e.modelos[2].find_children("*","StaticBody3D",true,false).size()==1,"colisión y finalización")
	var con_casa := j.mapa.altitudes.duplicate()
	var vecino := c.proponer("R01",Vector2(-13,55),0)
	validar(c.confirmar(vecino),"segunda casa")
	c.revertir()
	validar(j.mapa.altitudes==con_casa,"deshacer sin modificar vecino")
	tecla(KEY_DELETE)
	e.obras.refrescar()
	validar(j.mapa.altitudes==altura_via and j.bosque.total==cantidad_via and not e.modelos.has(2),"demolición reversible")
	tecla(KEY_Z,true)
	validar(c.objetos.has(2) and j.mapa.altitudes==con_casa,"Ctrl Z")
	tecla(KEY_Y,true)
	validar(not c.objetos.has(2),"Ctrl Y")
	c.revertir()
	c.revertir()
	c.revertir()
	e.obras.refrescar()
	validar(j.bosque.total==arboles and j.mapa.altitudes==h and j.bosque.exclusion.is_empty() and j.terreno.urbana.is_empty(),"restauración exacta")
	tecla(KEY_F3)
	validar(j.semilla==37127,"protección de semilla")
	tecla(KEY_F2)
	validar(not j.interfaz.visible,"ocultar interfaz")
	tecla(KEY_F2)
	tecla(KEY_B)
	validar(not e.visible,"cerrar")
	if not fallos:
		print("URBANO_OK")
	quit(int(fallos>0))
