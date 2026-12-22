extends "res://tests/toma_urbana.gd"
const CARPETA := "res://.local/sprint_02b/galeria/"
var fallos := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	probar.call_deferred()

func exigir(ok: bool,etiqueta: String) -> void:
	if not ok:
		push_error(etiqueta)
		fallos += 1

func foto(nombre: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	exigir(not imagen.is_empty() and imagen.save_png(CARPETA+nombre+".png")==OK,nombre)
	for panel: Control in [j.menu,j.leyenda,e]:
		if panel.is_visible_in_tree():
			exigir(Rect2(Vector2.ZERO,root.size).encloses(panel.get_global_rect()),nombre+" fuera de pantalla "+str(panel.get_global_rect()))

func tecla(k: Key,ctrl := false,mayus := false) -> void:
	var evento := InputEventKey.new()
	evento.keycode = k
	evento.ctrl_pressed = ctrl
	evento.shift_pressed = mayus
	evento.pressed = true
	j._unhandled_input(evento)

func probar() -> void:
	await cargar("main/Barrio02B")
	j.menu.almacen.raiz = "user://pruebas_02b/"+j.menu.almacen.identificador()+"/"
	j.menu.aviso.hide()
	enfocar(Vector2(12,57),112,-12)
	for paso in 90:
		j.trafico.avanzar(1.)
		if j.trafico.desvio.urbanos.size()>=5:
			break
	j.flota.actualizar(j.trafico)
	exigir(j.trafico.desvio.urbanos.size()>=5,"cinco coches")
	await foto("barrio")
	var d := j.trafico.desvio
	j.camara.seguimiento = d.coche
	tecla(KEY_F7)
	await foto("f7")
	exigir(j.guias.revision==c.red.revision and j.guias.dibujo.get_surface_count()>0,"red completa")
	j.camara.seguimiento = -1
	tecla(KEY_F7)
	exigir(j.guias.dibujo.get_surface_count()==0,"ocultar F7")
	for vista: Array in [["enlace",42,76,42],["esquina",42,100,31],["y",111,55,42],["tierra",-38,56,29],["pendiente",0,86,38]]:
		enfocar(Vector2(vista[1],vista[2]),vista[3],25,18 if vista[0]=="pendiente" else 55)
		await foto(vista[0])
	var viaje = d.urbanos[d.coche]
	enfocar(viaje.punto,25)
	await foto("trafico")
	enfocar(Vector2(0,55),82)
	for i in [3,5,7,8,9]:
		j.capa(i)
		await foto("vista%d"%i)
	exigir(j.bosque.efectivas().size()<j.bosque.posiciones.size(),"bosque efectivo")
	j.capa(0)
	tecla(KEY_B)
	tecla(KEY_2)
	exigir(e.panel.get_child_count()==6 and e.miniaturas.size()==6,"miniaturas")
	for tam: Vector2i in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		for borde: bool in [true,false]:
			root.borderless = borde
			root.size = tam
			await foto("vias_%d_%d"%[tam.x,int(borde)])
			print("GALERIA ",tam," sin_bordes ",borde," real ",root.size)
	root.borderless = true
	root.size = Vector2i(1280,720)
	tecla(KEY_1)
	e.confirmar(Vector2(20,55))
	exigir(e.seleccion==2 and e.panel.get_child_count()>=5,"acciones de calle")
	await foto("contexto")
	e.prolongar()
	exigir(e.inicio.is_finite() and e.modo==1,"extremo contextual")
	tecla(KEY_B)
	tecla(KEY_ESCAPE)
	await foto("pausa")
	j.menu.reanudar()
	tecla(KEY_S,true,true)
	exigir(j.menu.pagina=="como","atajo de nombre")
	j.menu.entrada.text = "Río Ñuble"
	await foto("guardar")
	j.menu._crear()
	exigir(not j.menu.visible and not j.menu.sucio(),"guardar desde menú")
	j.menu.aviso.hide()
	tecla(KEY_O,true)
	exigir(j.menu.pagina=="carga","atajo de carga")
	await foto("cargar")
	j.menu.reanudar()
	j.menu.cambios = true
	j._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	exigir(j.menu.pagina=="cambios","cierre Windows")
	await foto("salir")
	j.menu.reanudar()
	exigir(j.menu.cargar(j.menu.almacen.ultimo),"carga gráfica "+j.menu.almacen.error)
	j.menu.aviso.hide()
	j.capa(4)
	await foto("recuperada")
	if not fallos:
		print("GALERIA_02B_OK")
	quit(int(fallos>0))
