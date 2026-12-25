extends "res://tests/toma_urbana.gd"
## Pruebas gráficas con la escena de producción. Ninguna escritura usa user://.
const BASE := "res://.local/captures/sprint_02b3/"
const Pref = preload("res://ui/preferencias.gd")
const Estilo = preload("res://ui/estilo_comarca.gd")
var carpeta := BASE+"pruebas/"+str(Time.get_ticks_usec())+"/"
var fotos := "capturas" in OS.get_cmdline_user_args()
var errores := 0
var assertions := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	for ruta: String in [carpeta,BASE+"after/",BASE+"resolutions/"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ruta))
	probar.call_deferred()

func exigir(ok: bool,id: String) -> void:
	assertions += 1
	if not ok:
		errores += 1
		push_error("UI "+id)

func tecla(key: Key) -> void:
	for estado: bool in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = estado
		root.push_input(ev,true)
		await process_frame

func pulsar(b: Control,boton := MOUSE_BUTTON_LEFT) -> void:
	var p := b.get_global_rect().get_center()
	var mov := InputEventMouseMotion.new()
	mov.position = p
	root.push_input(mov,true)
	for estado: bool in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = boton
		ev.position = p
		ev.pressed = estado
		root.push_input(ev,true)
		await process_frame

func cuadros(n := 5) -> void:
	for i in n:
		await RenderingServer.frame_post_draw

func foto(id: String,p: Control,sub := "after/") -> void:
	if fotos or p==j.menu:
		await create_timer(.23).timeout
	await cuadros()
	var limites := Rect2(Vector2.ZERO,root.get_visible_rect().size)
	exigir(p.is_visible_in_tree() and limites.encloses(p.get_global_rect()),id+str(p.get_global_rect())+str(limites))
	if p==e:
		for f: Control in [e.barra,e.panel]:
			if f.visible:
				for b: Control in f.get_children():
					if b.visible:
						exigir(limites.encloses(b.get_global_rect()),id+" "+b.name)
	if fotos:
		exigir(root.get_texture().get_image().save_png(BASE+sub+id+".png")==OK,id)

func preparar() -> void:
	j.set_process_unhandled_input(true)
	j.menu.aviso.hide()
	j.menu.almacen.raiz = carpeta
	j.lab.archivo = carpeta+"ensayos.cfg"
	j.lab.conf = ConfigFile.new()
	j.lab._lista()
	j.preferencias.ruta = carpeta+"interfaz.cfg"
	j.menu.preferencias = carpeta+"auto.cfg"

func probar() -> void:
	await cargar()
	preparar()
	await tiempo()
	await construccion()
	await barra_estable()
	await miniaturas()
	await pausa()
	await laboratorio()
	await opciones()
	await guardar()
	await repetir()
	await resoluciones()
	await metricas()
	await cargar("main/Barrio02B1")
	preparar()
	j.menu.principal()
	await foto("urbana",j.menu)
	j.alternar_lab()
	j.lab.seleccionar(2)
	exigir(not j.lab.campos.semilla.editable,"semilla urbana")
	j.alternar_lab()
	j.menu.reanudar()
	print("UI verificaciones ",assertions," fallos ",errores)
	if not errores:
		print("UI_02B3_OK")
	quit(int(errores>0))

func tiempo() -> void:
	var t := j.mando_tiempo
	await foto("reloj",t)
	exigir(t.accesos.position.x>root.size.x*.6 and t.accesos.size.y<55,"límites accesos")
	t.hora.show_popup()
	await foto("selector_hora",t)
	t.hora.get_popup().hide()
	for factor: int in j.reloj.VELOCIDADES:
		await pulsar(t.velocidades[factor])
		exigir(j.reloj.factor==factor and not j.pausado,"factor "+str(factor))
	for pausa_previa: bool in [true,false]:
		j.pausado = pausa_previa
		var fisico := j.tiempo
		var u = j.trafico.flota[0]
		for h: int in t.HORARIO:
			t.hora.get_popup().id_pressed.emit(h)
			exigir(is_equal_approx(j.reloj.hora(),float(h)) and j.pausado==pausa_previa and j.tiempo==fisico and u==j.trafico.flota[0],"hora "+str(h))
	t._velocidad(1)
	t._elegir_hora(12)
	await tecla(KEY_F1)
	j.estadisticas()
	await foto("monitor",j.panel)
	await pulsar(j.panel.encabezado)
	exigir(j.panel.compacto and not j.panel.bloque.visible,"compacto")
	await foto("compacto",j.panel)
	var pref := Pref.new()
	pref.ruta = j.preferencias.ruta
	pref.cargar()
	exigir(pref.monitor==1,"persistencia monitor")
	await tecla(KEY_F2)
	exigir(not j.panel.is_visible_in_tree(),"F2")
	await tecla(KEY_F2)
	exigir(j.panel.is_visible_in_tree() and j.panel.compacto,"volver F2")
	await pulsar(j.panel.encabezado)
	exigir(not j.panel.compacto,"expandir")
	await tecla(KEY_F1)
	exigir(not j.panel.visible,"F1")
	await foto("oculto",t)

func construccion() -> void:
	var rev := c.revision
	await pulsar(j.mando_tiempo.accesos.get_child(0))
	exigir(e.visible,"abrir construcción con ratón")
	await cuadros()
	exigir(e.barra.get_child_count()==e.MODOS.size(),"iconos")
	for i in e.MODOS.size():
		var b := e.barra.get_child(i) as Button
		exigir(b.icon!=null and not b.tooltip_text.is_empty(),"icono "+str(i))
		await pulsar(b)
		exigir(e.modo==i and c.revision==rev and not e.inicio.is_finite(),"pulsar "+str(i))
		await foto(["barra","vias","parcelas","casas","comercio","servicios","demoler","tala","trafico","urbano","suelo"][i],e)
		if i==1:
			for k in [1,2,0]:
				await pulsar(e.panel.get_child(k))
				await cuadros()
				exigir(e.tipo==["Calle","Tierra","Ruta"][k] and not e.inicio.is_finite(),"selección "+e.tipo)
				await foto(e.tipo.to_lower(),e)
			e._circulacion()
			e._carriles()
			e.invertir()
			await foto("inversa",e)
			e._circulacion()
	var zoom := j.camara.objetivo
	await pulsar(e.barra.get_child(2),MOUSE_BUTTON_WHEEL_UP)
	exigir(j.camara.objetivo==zoom and c.revision==rev,"rueda sobre panel")
	e.abrir()

## Regresión: la barra principal obedece sólo al porcentaje elegido.
func barra_estable() -> void:
	var pref := j.preferencias
	var previa := pref.barra
	var barra := e.herramientas.base
	for b: int in [40,60,80,100]:
		pref.barra = b
		pref.aplicar(j)
		if not e.visible:
			e.abrir()
		e.centrar()
		await cuadros(6)
		var ref := barra.get_global_rect()
		var escala := barra.scale.x
		for modo: int in e.MODOS.size():
			e.elegir(modo)
			await cuadros(4)
			var r := barra.get_global_rect()
			exigir(absf(barra.scale.x-escala)<.001,"escala barra b"+str(b)+" modo"+str(modo)+" "+str(barra.scale.x))
			exigir(absf(r.size.y-ref.size.y)<.5 and absf(r.size.x-ref.size.x)<4. and absf(r.end.y-ref.end.y)<.5,"dimensiones barra b"+str(b)+" modo"+str(modo)+" "+str(r)+" vs "+str(ref))
		j.menu.principal()
		await cuadros(4)
		j.menu.reanudar()
		await cuadros(4)
		var r2 := barra.get_global_rect()
		exigir(absf(r2.size.y-ref.size.y)<.5 and absf(r2.end.y-ref.end.y)<.5,"barra tras menú b"+str(b))
	pref.barra = previa
	pref.aplicar(j)
	e.centrar()
	if e.visible:
		e.abrir()

## Regresión: el tamaño de miniaturas obedece sólo a su porcentaje y no
## cambia al alternar herramientas; el texto conserva su tamaño.
func miniaturas() -> void:
	var pref := j.preferencias
	var previa := pref.miniaturas
	var guion := preload("res://ui/previews/ficha.gd")
	var fuentes := {}
	for m: int in [40,60,80,100]:
		pref.miniaturas = m
		pref.aplicar(j)
		if not e.visible:
			e.abrir()
		e.elegir(1)
		await cuadros(6)
		var ref: Vector2 = Vector2.INF
		var objetivo = null
		for b in e.panel.get_children():
			if b.get_script()==guion:
				ref = b.get_combined_minimum_size()
				objetivo = b
				break
		exigir(ref.is_finite(),"miniaturas modo1 m"+str(m))
		await foto("miniaturas"+str(m),e)
		# Alternar herramientas no debe alterar el tamaño configurado.
		for modo: int in e.MODOS.size():
			e.elegir(modo)
			await cuadros(4)
			for b in e.panel.get_children():
				if b.get_script()==guion:
					var s: Vector2 = b.get_combined_minimum_size()
					exigir(s.is_equal_approx(ref),"miniatura m"+str(m)+" modo"+str(modo)+" "+str(s)+" vs "+str(ref))
					var f: int = b.titulo.get_theme_font_size("font_size")
					var llave: String = str(modo)+"|"+b.titulo.text
					if m==40:
						fuentes[llave] = f
					else:
						exigir(f==fuentes.get(llave,f),"fuente miniatura m"+str(m)+" "+llave)
		e.elegir(1)
		await cuadros(6)
		# La descripción emerge encima de las miniaturas, sin taparlas.
		objetivo = null
		for b in e.panel.get_children():
			if b.get_script()==guion:
				objetivo = b
				break
		if objetivo==null:
			continue
		var centro: Vector2 = objetivo.get_global_rect().get_center()
		var mov := InputEventMouseMotion.new()
		mov.position = centro
		root.push_input(mov,true)
		await cuadros(4)
		exigir(e.explicacion.visible and not e.explicacion.text.is_empty(),"descripcion emergente m"+str(m))
		exigir(e.explicacion.get_global_rect().end.y<=objetivo.get_global_rect().position.y+1.,"descripcion tapada m"+str(m))
		var fuera := InputEventMouseMotion.new()
		fuera.position = Vector2(5,5)
		root.push_input(fuera,true)
		await cuadros(2)
		exigir(not e.explicacion.visible,"descripcion oculta m"+str(m))
	pref.miniaturas = 90
	pref.guardar()
	var restaurada := Pref.new()
	restaurada.ruta = pref.ruta
	restaurada.cargar()
	exigir(restaurada.miniaturas==90,"preferencia miniaturas persiste")
	pref.miniaturas = previa
	pref.aplicar(j)
	e.adaptar()
	if e.visible:
		e.abrir()

func pausa() -> void:
	j.pausado = false
	await tecla(KEY_ESCAPE)
	await foto("dia",j.menu)
	exigir(j.menu.portada.imagen.texture==j.mundo.get_texture() and j.pausado,"cabecera")
	var t := j.tiempo
	j.avanzar_cuadro(.1)
	exigir(j.tiempo==t,"pausa física")
	await tecla(KEY_DOWN)
	exigir(root.gui_get_focus_owner()==j.menu.lista.get_child(2),"flecha")
	await tecla(KEY_UP)
	await tecla(KEY_ENTER)
	exigir(not j.menu.visible and not j.pausado,"Intro")
	j.mando_tiempo._elegir_hora(22)
	await cuadros()
	await pulsar(j.mando_tiempo.accesos.get_child(1))
	exigir(j.menu.visible,"abrir menú con ratón")
	await foto("pausa",j.menu)
	await pulsar(j.menu.lista.get_child(6))
	exigir(j.lab.visible and j.pausado and not j.menu.visible,"desde pausa")
	await foto("lab_pausa",j.lab)
	await tecla(KEY_ESCAPE)
	exigir(not j.lab.visible and j.menu.visible and j.pausado,"devolver pausa")
	j.menu.reanudar()
	exigir(not j.pausado,"restaurar movimiento")
	j.mando_tiempo._elegir_hora(12)

func laboratorio() -> void:
	j.panel.show()
	var u := j.trafico
	var segundos := j.reloj.segundos
	await tecla(KEY_F8)
	exigir(j.lab.visible and not j.pausado and not j.panel.visible,"F8 directo")
	var lab := j.lab
	lab.sol.value = 22*60
	exigir(j.reloj.segundos==segundos and j.ensayo_luz and not j.menu.guardar("Temporal"),"ensayo temporal")
	for i in 6:
		await pulsar(lab.pestanas[i])
		exigir(lab.pagina==i and lab.paginas[i].visible,"pestaña "+str(i))
		await foto(["lab","camara","naturaleza","trafico","diagnostico","ensayos"][i],lab)
	exigir(not FileAccess.file_exists(lab.archivo),"sin ensayos automáticos")
	lab.nombre.text = "Luz de invierno"
	lab._guardar()
	lab._guardar()
	exigir(lab.comparaciones.item_count==1,"evitar duplicados")
	lab.nombre.text = "Invierno"
	lab._renombrar()
	lab._cargar()
	exigir(lab.comparaciones.text=="Invierno","renombrado")
	lab._eliminar()
	exigir(lab.comparaciones.item_count==1,"confirmación")
	lab._eliminar()
	exigir(lab.comparaciones.item_count==0,"eliminar")
	lab.seleccionar(3)
	lab.campos.cantidad.value = 10
	lab._aplicar()
	exigir(j.trafico!=u and j.trafico.flota.size()==20,"flota temporal")
	j.simular(1./30.)
	await tecla(KEY_F8)
	exigir(not lab.visible and j.panel.visible and j.trafico==u and j.reloj.segundos==segundos and not j.ensayo_luz,"restauración")
	j.panel.hide()
	j.alternar_lab()
	lab.seleccionar(2)
	var mapa := j.mapa
	lab.campos.semilla.value = 732
	lab._aplicar()
	exigir(j.mapa!=mapa and j.semilla==732,"mapa aislado")
	j.alternar_lab()
	exigir(j.mapa==mapa and j.trafico==u and j.editor.ciudad==c,"restaurar semilla")

func opciones() -> void:
	j.menu.principal()
	j.menu.opciones()
	var op = j.menu.lista.get_child(1)
	for i in 5:
		op.elegir(i)
		await foto(["opciones","pantalla","interfaz","controles","accesibilidad"][i],j.menu)
	op._cambiar(1,"movimiento")
	exigir(not op.Estilo.animar,"movimiento reducido")
	op._cambiar(0,"movimiento")
	op._grafica(1,"preset")
	exigir(j.mundo.size==Vector2i(640,360),"resolución interna")
	op._grafica(2,"preset")
	op._grafica(0,"calidad")
	exigir(j.calidad==0,"calidad")
	op._grafica(1,"calidad")
	op.elegir(1)
	var previo := root.mode
	op.propuesta.modo = 2
	op.probar()
	await cuadros(10)
	exigir(root.mode==Window.MODE_FULLSCREEN,"pantalla completa")
	op.elegir(1)
	await cuadros(10)
	exigir(root.mode==previo,"revertir")
	j.menu.reanudar()

func guardar() -> void:
	j.menu.como()
	await foto("guardar",j.menu)
	exigir(j.menu.guardar("Barrio de prueba"),"guardado")
	j.menu.aviso.hide()
	j.menu.mostrar_catalogo(j.menu.almacen.listar(),"")
	await foto("cargar",j.menu)
	var ficha = j.menu.lista.get_child(-1)
	exigir(ficha.foto.visible and "Hora del mundo" in ficha.datos.text,"miniatura y reloj")
	j.menu.nuevo_mundo()
	await foto("nuevo",j.menu)
	j.menu.cambios = true
	j.menu.solicitar("nuevo")
	await foto("confirmacion",j.menu)
	exigir(root.gui_get_focus_owner()==j.menu.lista.get_child(-1),"cancelar por defecto")
	j.menu.reanudar()
	exigir(j.menu.cargar() and j.menu.nombre=="Barrio de prueba" and j.trafico.flota.size()==56,"carga")

func repetir() -> void:
	j.pausado = true
	e.abrir()
	e.elegir(3)
	# Calentar por igual los recursos de pausa y del laboratorio tras recargar.
	var fria := OS.get_static_memory_usage()
	for i in 6:
		j.menu.principal()
		await process_frame
		j.menu.reanudar()
		j.alternar_lab()
		j.lab.seleccionar(i)
		j.alternar_lab()
		await process_frame
	print("CALENTAMIENTO bytes ",OS.get_static_memory_usage()-fria)
	await create_timer(.4).timeout
	# Comparar la memoria en la misma fase del ciclo de renderizado.
	await cuadros(15)
	var nodos := get_node_count()
	var ram := OS.get_static_memory_usage()
	for i in 100:
		j.menu.principal()
		await process_frame
		j.menu.reanudar()
		j.alternar_lab()
		j.lab.seleccionar(i%6)
		j.alternar_lab()
		exigir(j.pausado and e.visible and e.modo==3,"ciclo "+str(i))
		if i%10==0:
			print("MUESTRA ",i," bytes ",OS.get_static_memory_usage()-ram," recursos ",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
			e.abrir()
			e.abrir()
			e.elegir(3)
	await create_timer(.5).timeout
	await cuadros(15)
	var delta := OS.get_static_memory_usage()-ram
	print("CICLOS 100 pausa y F8 · delta nodos ",get_node_count()-nodos," bytes ",delta," tweens ",get_processed_tweens().size())
	exigir(get_node_count()<=nodos+1 and delta<4194304,"crecimiento")
	exigir(get_processed_tweens().size()==0 and j.lab.aplicar.get_connections().size()==1,"animaciones y señales")
	e.abrir()

func resoluciones() -> void:
	var tamanos: Array[Vector2i] = [Vector2i(960,540)]
	tamanos.append_array(Pref.TAM)
	for tam: Vector2i in tamanos:
		root.size = tam
		await cuadros(12)
		exigir(root.size==tam,"ventana "+str(root.size))
		j.panel.show()
		j.estadisticas()
		j.mando_tiempo.centrar()
		e.abrir()
		e.elegir(1)
		var sufijo := "_"+str(tam.x)
		await foto("vias"+sufijo,e,"resolutions/")
		exigir(not j.panel.get_global_rect().intersects(j.mando_tiempo.get_global_rect()),"monitor "+sufijo)
		e.abrir()
		j.panel.hide()
		j.menu.principal()
		await foto("pausa"+sufijo,j.menu,"resolutions/")
		j.alternar_lab()
		await foto("lab"+sufijo,j.lab,"resolutions/")
		j.alternar_lab()
		j.menu.reanudar()

## Mínimos físicos de texto y control en el rango completo de escalado.
func _escala_efectiva(c: Control) -> float:
	var s := root.content_scale_factor
	var n := c.get_parent() as Control
	while n:
		s *= n.scale.x
		n = n.get_parent() as Control
	return s

func _medir(raiz: Control,tag: String) -> void:
	var fuente := 99.
	var alto := 99.
	for n: Node in raiz.find_children("*","Control",true,false):
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var k := _escala_efectiva(c)
		if c is Label or c is Button or c is LineEdit or c is OptionButton or c is ItemList or c is TextEdit or c is RichTextLabel or c is SpinBox or c is MenuButton:
			var f := c.get_theme_font_size("font_size")
			if f>0:
				fuente = minf(fuente,f*k)
		if c is Button or c is OptionButton or c is SpinBox or c is LineEdit or c is MenuButton:
			var h := c.get_combined_minimum_size().y*k
			if h<alto:
				alto = h
				if h<Estilo.MIN_BOTON-.05:
					var cadena := c.name
					var p := c.get_parent()
					for i in 4:
						if p==null or p==raiz.get_parent():
							break
						cadena = str(p.name)+"/"+cadena
						p = p.get_parent()
					push_warning("MINBOTON "+tag+" "+cadena+" "+str(h)+" min="+str(c.custom_minimum_size))
	if fuente<99.:
		exigir(fuente>=Estilo.MIN_FUENTE-.05,tag+" fuente "+str(fuente))
	if alto<99.:
		exigir(alto>=Estilo.MIN_BOTON-.05,tag+" boton "+str(alto))

func metricas() -> void:
	var pref := j.preferencias
	var previa_e := pref.escala
	var previa_b := pref.barra
	var prev := root.size
	for cfg: Array in [[Vector2i(960,540),0,40],[Vector2i(1280,720),1,80],[Vector2i(1920,1080),2,150],[Vector2i(2560,1440),3,100]]:
		root.size = cfg[0]
		pref.escala = cfg[1]
		pref.barra = cfg[2]
		pref.aplicar(j)
		e.abrir()
		e.elegir(1)
		j.menu.principal()
		j.alternar_lab()
		await cuadros(10)
		var tag := "m"+str(cfg[0].x)+"_"+str(cfg[1])+"_"+str(cfg[2])
		for raiz: Control in [j.menu,e,j.mando_tiempo,j.lab,j.panel]:
			if raiz.is_visible_in_tree():
				_medir(raiz,tag)
		j.alternar_lab()
		j.menu.reanudar()
		j.panel.show()
		_medir(j.panel,tag)
		j.panel.hide()
		e.abrir()
	pref.escala = previa_e
	pref.barra = previa_b
	pref.aplicar(j)
	e.centrar()
	root.size = prev
	await cuadros(10)
