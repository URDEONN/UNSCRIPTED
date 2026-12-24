extends "res://tests/toma_urbana.gd"
## Solo trabaja sobre las copias del lanzador, nunca sobre el perfil del jugador.
const DIR_PRUEBAS := "res://.local/captures/sprint_02b3/privadas/"
var errores := 0
var ruta: String

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0].length()!=32 or not args[0].is_valid_hex_number() or args[1] not in ["escribir","leer"]:
		quit(2)
		return
	ruta = DIR_PRUEBAS+args[0]+"/"
	probar.call_deferred(args[1]=="leer")

func exigir(ok: bool,s: String) -> void:
	if not ok:
		push_error(s)
		errores += 1

func probar(lectura: bool) -> void:
	await cargar()
	var menu := j.menu
	var casos := 0
	for clave: String in ["A","B","C"]:
		var dir := ruta+clave+"/"
		if not FileAccess.file_exists(dir+"origen.uns"):
			continue
		casos += 1
		menu.almacen.raiz = dir
		var origen := menu.almacen._leer("origen.uns")
		if origen.is_empty():
			push_error(menu.almacen.error)
			quit(1)
			return
		menu.principal()
		menu.cambios = false
		menu.revision = e.ciudad.revision
		menu.avance = e.ciudad.avance_obras
		menu.mostrar_catalogo(menu.almacen.listar(),"")
		var ficha = menu.lista.get_child(-1)
		exigir(ficha.fila.valido and ficha.foto.visible==FileAccess.file_exists(dir+ficha.fila.archivo+".png"),"catálogo "+clave)
		exigir((ficha.fila.archivo!="origen.uns")==lectura,"versión de la copia")
		ficha.cargar.pressed.emit()
		if menu.visible:
			push_error("No se aplicó el mundo "+clave)
			quit(1)
			return
		c = e.ciudad
		var n := c.vias.size()
		var ids := {}
		for d: Dictionary in origen.vehiculos:
			ids[d.id] = true
		for u in j.trafico.flota:
			exigir(ids.erase(u.id),"identidad "+clave)
		exigir(ids.is_empty() and j.trafico.flota.size()==56 and c.objetos.size()==origen.objetos.size(),"población y construcción")
		for o: Dictionary in origen.objetos:
			exigir(c.objetos.has(o.id) and c.objetos[o.id].tipo==o.tipo,"edificación o vía "+clave)
		var flota := j.trafico
		var t := j.tiempo
		j.mando_tiempo._velocidad(2)
		j.mando_tiempo._pausar()
		j.mando_tiempo._elegir_hora(22)
		j.panel.show()
		j.estadisticas()
		for i in 8:
			await RenderingServer.frame_post_draw
		menu.aviso.hide()
		menu.principal()
		exigir(menu.portada.imagen.texture==j.mundo.get_texture(),"cabecera "+clave)
		await create_timer(.28).timeout
		exigir(root.get_texture().get_image().save_png(dir+("recarga.png" if lectura else "pausa.png"))==OK,"evidencia")
		j.alternar_lab()
		j.lab.sol.value = 540
		j.lab._aplicar()
		exigir(j.trafico==flota and j.reloj.hora()==22 and j.pausado,"comparar "+clave)
		j.alternar_lab()
		menu.reanudar()
		exigir(j.pausado and j.tiempo==t and j.trafico==flota and e.ciudad==c and c.vias.size()==n and j.panel.visible,"integridad de la copia "+clave)
		j.mando_tiempo._velocidad(1)
		var antes := j.trafico.desvio.longitud_recorrida
		for i in 300:
			j.simular(1./30.)
		var distancia := j.trafico.desvio.longitud_recorrida-antes
		exigir(j.tiempo>t+9.99 and j.trafico.flota.size()==56 and distancia>0.,"avance "+clave)
		if not lectura:
			exigir(menu.guardar("Recuperada "+clave),"guardar copia "+clave)
		print("COPIA ",clave," lectura ",lectura," vehículos ",j.trafico.flota.size()," objetos ",c.objetos.size()," vías ",n," distancia ",distancia)
	if not errores and casos:
		print("PERSISTENCIA_UI_02B3_OK ",casos)
	quit(int(errores>0 or casos==0))
