extends "res://tests/toma_urbana.gd"
## Recorrido gráfico. Las capturas de interfaz quedan en la carpeta privada del proyecto.
var fallos := 0
var carpeta := "res://.local/interfaz_02b2/"

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	if "antes" in OS.get_cmdline_user_args():
		carpeta += "antes/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(carpeta))
	probar.call_deferred()

func exigir(ok: bool,clave: String) -> void:
	if not ok:
		fallos += 1
		push_error(clave)

func foto(clave: String,panel: Control) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	var rect := Rect2(Vector2.ZERO,root.size)
	var archivo := carpeta+clave+"_"+str(root.size.x)+".png"
	exigir(panel.is_visible_in_tree() and rect.encloses(panel.get_global_rect()),archivo+str(panel.get_global_rect()))
	if panel==e:
		for fila: Container in [e.barra,e.panel]:
			for b: Button in fila.get_children():
				exigir(rect.encloses(b.get_global_rect()),archivo+" "+b.text)
	exigir(root.get_texture().get_image().save_png(archivo)==OK,archivo)

func tecla(codigo: Key) -> void:
	for presionada: bool in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = codigo
		ev.pressed = presionada
		root.push_input(ev,true)
		await process_frame

func probar() -> void:
	await cargar("main/Barrio02B1",Vector2i(1280,720))
	j.menu.almacen.raiz = carpeta+"pruebas/"
	j.menu.aviso.hide()
	for tam: Vector2i in [Vector2i(1280,720),Vector2i(960,540),Vector2i(1920,1080)]:
		root.size = tam
		await foto("tiempo",j.mando_tiempo)
		var reloj := j.mando_tiempo.hora
		reloj.show_popup()
		await foto("horas",j.mando_tiempo)
		exigir(reloj.get_popup().visible,"desplegar el horario")
		reloj.get_popup().hide()
		reloj.get_popup().id_pressed.emit(22)
		exigir(j.faros and j.reloj.hora()==22.,"noche directa")
		reloj.get_popup().id_pressed.emit(12)
		j.menu.principal()
		await foto("pausa",j.menu)
		exigir(root.gui_get_focus_owner()==j.menu.lista.get_child(1),"foco al abrir")
		await tecla(KEY_DOWN)
		exigir(root.gui_get_focus_owner()==j.menu.lista.get_child(2),"navegación por teclado")
		await tecla(KEY_UP)
		await tecla(KEY_ENTER)
		exigir(not j.menu.visible and j.mando_tiempo.visible,"reanudar con Intro")
		j.menu.principal()
		j.menu.cambios = true
		j.menu.solicitar("salir")
		await foto("cambios",j.menu)
		var cancelar := root.gui_get_focus_owner() as Button
		exigir(cancelar!=null and cancelar.text=="Cancelar","cancelar por defecto con cambios")
		j.menu.reanudar()
		j.menu.nuevo_mundo()
		j.menu._previsualizar()
		await foto("crear",j.menu)
		j.menu.reanudar()
		e.abrir()
		for indice: int in [1,3,7]:
			e.barra.get_child(indice).pressed.emit()
			exigir(e.modo==indice,"cambio de herramienta")
			await foto("modo"+str(indice),e)
			if indice==3:
				exigir(e.panel.get_line_count()==1,"viviendas en una línea a "+str(tam))
		e.elegir(0)
		e.seleccion = 2
		e.elegir(0)
		await foto("acciones",e)
		e.abrir()
		j.capa(4)
		j.mando_tiempo.actualizar()
		await foto("trafico",j.leyenda)
		exigir(not j.leyenda.get_global_rect().intersects(j.mando_tiempo.get_global_rect()),"F7 solapa el reloj")
		j.camara.seguimiento = 0
		j.explicar()
		j.mando_tiempo.actualizar()
		await foto("seguimiento",j.leyenda)
		exigir(not j.leyenda.get_global_rect().intersects(j.mando_tiempo.get_global_rect()),"detalle solapa el reloj")
		j.camara.seguimiento = -1
		j.capa(0)
		j.mando_tiempo.actualizar()
	if not fallos:
		print("INTERFAZ_02B2_OK")
	quit(int(fallos>0))
