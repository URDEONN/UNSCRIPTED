extends PanelContainer
const Estilo = preload("res://ui/estilo_comarca.gd")
const Almacen = preload("res://core/persistence/partidas.gd")
const Catalogo = preload("res://ui/catalogo_partidas.gd")
const Comarca = preload("res://world/generation/comarca.gd")
const INTERVALOS := [0,5,10,15,30]
var juego: Node
var almacen := Almacen.new()
var lista := VBoxContainer.new()
var aviso := Label.new()
var id := ""
var nombre := ""
var creado := 0
var pendiente := ""
var archivo := ""
var entrada: LineEdit
var fondo := ColorRect.new()
var intervalo := 10
var contador := 0.
var revision := 0
var avance := 0.
var cambios := false
var procesando := false
var pagina := ""
var hasta := 0
var consulta: Almacen
var lector := Thread.new()
var grupo_pendiente := ""
var semilla: LineEdit
var previa: TextureRect
var nuevo_nombre := ""
var nueva_semilla := 0
var inicio_vista := 0
var preferencias := "user://autoguardado.cfg"

func _exit_tree() -> void:
	if lector.is_started():
		lector.wait_to_finish()

func _process(_dt: float) -> void:
	if lector.is_alive():
		return
	set_process(false)
	if lector.is_started():
		var filas: Array = lector.wait_to_finish()
		consulta = null
		if visible and pagina=="carga":
			mostrar_catalogo(filas,grupo_pendiente)


func montar(j: Node) -> void:
	juego = j
	set_process(false)
	theme = Estilo.tema()
	add_theme_stylebox_override("panel",Estilo.panel(18,15))
	add_child(lista)
	lista.custom_minimum_size.x = 370
	lista.add_theme_constant_override("separation",6)
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	resized.connect(centrar)
	get_viewport().size_changed.connect(centrar)
	get_tree().auto_accept_quit = false
	fondo.color = Color("09191177")
	j.interfaz.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.hide()
	j.interfaz.move_child(self,-1)
	j.interfaz.add_child(aviso)
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso.add_theme_stylebox_override("normal",Estilo.panel(14,8))
	aviso.add_theme_font_size_override("font_size",14)
	aviso.set_anchors_preset(Control.PRESET_CENTER_TOP)
	aviso.grow_horizontal = Control.GROW_DIRECTION_BOTH
	aviso.position.y = 70
	aviso.hide()
	hide()
	var cfg := ConfigFile.new()
	if cfg.load(preferencias)==OK and cfg.get_value("partidas","minutos",10) in INTERVALOS:
		intervalo = cfg.get_value("partidas","minutos")
	nueva_identidad()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(almacen.raiz)) and not j.abrir_lab:
		notificar("Esc · Continuar última partida")

func nueva_identidad() -> void:
	inicio_vista = Engine.get_frames_drawn()
	id = almacen.identificador()
	nombre = ""
	creado = int(Time.get_unix_time_from_system())
	revision = 0
	avance = 0.
	contador = 0.
	cambios = false

func centrar() -> void:
	position = (get_viewport_rect().size-size)*.5

func notificar(texto: String) -> void:
	aviso.text = texto
	aviso.reset_size()
	aviso.position.x = (get_viewport_rect().size.x-aviso.size.x)*.5
	aviso.show()
	hasta = Time.get_ticks_msec()+3600

func sucio() -> bool:
	return cambios or juego.editor.ciudad.revision!=revision or juego.editor.ciudad.avance_obras!=avance

func reloj(dt: float) -> void:
	if aviso.visible and Time.get_ticks_msec()>hasta:
		aviso.hide()
	if intervalo==0 or visible or procesando or not sucio():
		return
	contador += dt
	if contador>=intervalo*60:
		contador = 0.
		guardar("",true)

func guardar(nuevo := "",auto := false) -> bool:
	if procesando:
		return false
	procesando = true
	var otro := not nuevo.is_empty()
	var destino := almacen.identificador() if otro else id
	var titulo := nuevo if otro else (nombre if nombre else "Comarca %d"%juego.semilla)
	var origen := int(Time.get_unix_time_from_system()) if otro else creado
	var s := almacen.mundo.capturar(juego,destino,titulo,origen)
	var ok := almacen.guardar(s,auto)
	procesando = false
	if not ok:
		notificar(almacen.error)
		return false
	_miniatura()
	id = destino
	creado = origen
	nombre = titulo
	_limpio()
	notificar(("Autoguardado · " if auto else "Guardado · ")+nombre)
	return true

func _miniatura() -> void:
	if DisplayServer.get_name()=="headless":
		return
	var ruta := almacen.raiz+almacen.ultimo
	if Engine.get_frames_drawn()<=inicio_vista:
		var mapa: Comarca = juego.mapa
		await RenderingServer.frame_post_draw
		if juego.mapa!=mapa or not FileAccess.file_exists(ruta):
			return
	var imagen: Image = juego.mundo.get_texture().get_image()
	if not imagen or imagen.is_empty():
		return
	var lado := mini(imagen.get_width(),roundi(imagen.get_height()*16./9.))
	var alto := roundi(lado*9./16.)
	imagen = imagen.get_region(Rect2i((imagen.get_width()-lado)/2,(imagen.get_height()-alto)/2,lado,alto))
	imagen.resize(256,144,Image.INTERPOLATE_BILINEAR)
	if imagen.save_png(ruta+".png")!=OK:
		push_warning("Partida guardada sin miniatura")

func _limpio() -> void:
	revision = juego.editor.ciudad.revision
	avance = juego.editor.ciudad.avance_obras
	contador = 0.
	cambios = false

func cargar(ruta := "") -> bool:
	if procesando:
		return false
	procesando = true
	var mundo := almacen.ultima() if ruta.is_empty() else almacen.cargar(ruta)
	if mundo.is_empty():
		notificar(almacen.error)
		procesando = false
		return false
	_aplicar(mundo)
	return true

func _aplicar(mundo: Dictionary) -> void:
	var s: Dictionary = mundo.datos
	inicio_vista = Engine.get_frames_drawn()
	juego.restaurar(mundo)
	id = s.id
	nombre = s.nombre
	creado = s.creado
	_limpio()
	hide()
	procesando = false
	notificar("Partida recuperada · "+nombre)

func boton(texto: String,accion: Callable,icono := "",tecla := "") -> Button:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(accion)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = 38
	if icono:
		b.icon = Estilo.icono(icono)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if tecla:
		var pista := Label.new()
		pista.text = tecla
		pista.add_theme_font_size_override("font_size",13)
		pista.add_theme_color_override("font_color",Estilo.PINO if icono=="seguir" else Estilo.NIEBLA)
		pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pista.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pista)
		pista.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pista.offset_right = -14
	if icono=="seguir" or accion==crear_mundo or accion==_crear:
		Estilo.principal(b)
	elif icono=="salir" or texto.begins_with("Eliminar"):
		b.add_theme_color_override("font_color",Color("edb198"))
	lista.add_child(b)
	return b

func _pagina(clave: String,titulo: String) -> void:
	pagina = clave
	for n in lista.get_children():
		lista.remove_child(n)
		n.queue_free()
	if clave=="pausa":
		var paisaje := Control.new()
		paisaje.custom_minimum_size.y = 84
		paisaje.draw.connect(_portada.bind(paisaje))
		paisaje.resized.connect(paisaje.queue_redraw)
		lista.add_child(paisaje)
	else:
		var encabezado := Label.new()
		encabezado.text = titulo.replace("   /   ","    ·    ")
		encabezado.add_theme_color_override("font_color",Estilo.SALVIA)
		encabezado.tooltip_text = encabezado.text
		encabezado.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		encabezado.mouse_filter = Control.MOUSE_FILTER_STOP
		encabezado.custom_minimum_size.y = 31
		lista.add_child(encabezado)
	reset_size.call_deferred()
	centrar.call_deferred()
	_enfocar.call_deferred(clave)

func _enfocar(clave: String) -> void:
	if not visible or pagina!=clave:
		return
	for control in lista.get_children():
		if control is LineEdit:
			control.grab_focus()
			return
		if control is Catalogo:
			control.vista.grab_focus()
			return
		if control is Button and not control.disabled:
			if clave in ["eliminar","cambios"] and control.text!="Cancelar":
				continue
			control.grab_focus()
			return

func _portada(p: Control) -> void:
	# Viñeta dibujada sólo cuando cambia el tamaño o se abre la pausa.
	var w := p.size.x
	var fuente := get_theme_default_font()
	p.draw_string(fuente,Vector2(5,22),"UNSCRIPTED",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Estilo.PAPEL)
	p.draw_string(fuente,Vector2(5,46),"EN PAUSA",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Estilo.SOL)
	p.draw_circle(Vector2(w-58,21),14,Estilo.SOL)
	for i in 3:
		var linea := PackedVector2Array([Vector2(w-182,54)])
		for x in range(-180,0,3):
			var h := (15.-i*3.+sin(x*.047+i*2.)*8.+cos(x*.11+i)*3.)*minf(1.,(x+180)/95.)
			linea.append(Vector2(w+x,54-maxf(1.,roundf(h))*2.))
		linea.append(Vector2(w-3,54))
		p.draw_colored_polygon(linea,[Color("638172"),Color("3e6154"),Color("284636")][i])
	for x in [20,31,43,97,112,124,132]:
		var h: int = 12+x%17
		p.draw_colored_polygon(PackedVector2Array([Vector2(w-x-7,54),Vector2(w-x,54-h),Vector2(w-x+7,54)]),Estilo.PINO)
	var comarca := nombre if nombre else "Comarca %d"%juego.semilla
	var fecha: String = juego.reloj.texto()
	p.draw_string(fuente,Vector2(5,75),comarca,HORIZONTAL_ALIGNMENT_LEFT,w-138,15,Estilo.NIEBLA)
	p.draw_string(fuente,Vector2(w-128,75),fecha,HORIZONTAL_ALIGNMENT_RIGHT,124,14,Estilo.NIEBLA)

func abrir() -> void:
	if visible:
		return
	juego.visibilidad(true)
	juego.anterior_pausa = juego.pausado
	juego.pausado = true
	juego.camara.arrastrando = false
	juego.lab.hide()
	fondo.show()
	show()
	juego.mando_tiempo.actualizar()

func reanudar() -> void:
	hide()
	pendiente = ""
	juego.pausado = juego.anterior_pausa
	juego.mando_tiempo.actualizar()

func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and not visible and juego:
		fondo.hide()

func principal() -> void:
	abrir()
	pendiente = ""
	_pagina("pausa","UNSCRIPTED    /    PAUSA")
	boton("Reanudar",reanudar,"seguir","Esc")
	boton("Guardar partida",rapido,"guardar","Ctrl + S")
	boton("Guardar como…",como,"copia","Ctrl + Mayús + S")
	boton("Cargar partida…",selector,"cargar","Ctrl + O")
	boton("Continuar última partida",solicitar.bind("ultima"),"ultima")
	boton("Nuevo mundo",nuevo_mundo,"nuevo")
	boton("Opciones",opciones,"ajustes")
	boton("Salir",solicitar.bind("salir"),"salir")

func rapido() -> void:
	if guardar() and visible:
		reanudar()

func como() -> void:
	abrir()
	_pagina("como","GUARDAR COMO   /   Nueva partida independiente")
	entrada = LineEdit.new()
	entrada.placeholder_text = "Nombre de tu mundo"
	entrada.max_length = 64
	lista.add_child(entrada)
	entrada.grab_focus()
	entrada.text_submitted.connect(func(_s: String) -> void: _crear())
	boton("Guardar",_crear)
	boton("Cancelar",principal)

func _crear() -> void:
	var texto := entrada.text.strip_edges()
	if texto.is_empty():
		notificar("Escribe un nombre para la partida")
	elif guardar(texto):
		reanudar()

func selector(grupo := "") -> void:
	abrir()
	_pagina("carga","CARGAR   /   Consultando partidas…")
	boton("Volver",principal)
	grupo_pendiente = grupo
	if lector.is_started():
		return
	# El trabajador usa su propia instancia. Nunca toca el SceneTree.
	consulta = Almacen.new(almacen.raiz)
	if lector.start(consulta.listar)==OK:
		set_process(true)
	else:
		mostrar_catalogo(consulta.listar(),grupo)

func mostrar_catalogo(filas: Array,grupo: String) -> void:
	_pagina("carga","CARGAR   /   "+("Versiones del mundo" if grupo else "Mundos")+"    ·    Hora local")
	var catalogo := Catalogo.new()
	lista.add_child(catalogo)
	catalogo.montar(self,filas,grupo)

func editar_nombre(fila: Dictionary) -> void:
	_pagina("renombrar","RENOMBRAR COPIA   /   "+fila.clase+"   ·   "+fila.hora)
	entrada = LineEdit.new()
	entrada.max_length = 64
	entrada.placeholder_text = "Nombre de esta copia"
	entrada.text = fila.etiqueta
	lista.add_child(entrada)
	entrada.grab_focus()
	var aplicar := func() -> void:
		if almacen.renombrar(fila,entrada.text):
			selector(fila.id)
		else:
			notificar(almacen.error)
	entrada.text_submitted.connect(func(_texto: String) -> void: aplicar.call())
	boton("Aplicar nombre",aplicar)
	boton("Cancelar",selector.bind(fila.id))

func confirmar_retiro(filas: Array,grupo: String) -> void:
	var titulo := "Solo esta copia" if grupo else "Mundo y todas sus copias"
	_pagina("eliminar","ELIMINAR   /   "+titulo)
	var mensaje := Label.new()
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mensaje.custom_minimum_size.x = 745
	mensaje.text = "%s   ·   %d archivo(s) pasarán a saves/papelera."%[filas[0].nombre,filas.size()]
	mensaje.text += "\nSe conservan las demás copias." if grupo else "\nIncluye los respaldos y autoguardados de este mundo."
	mensaje.text += "\nLa sesión abierta seguirá en memoria."
	lista.add_child(mensaje)
	var archivos := ItemList.new()
	archivos.custom_minimum_size.y = 135
	lista.add_child(archivos)
	for f: Dictionary in filas:
		archivos.add_item(f.archivo)
	boton("Cancelar",selector.bind(grupo))
	boton("Eliminar esta copia" if grupo else "Eliminar todas las copias del mundo",func() -> void:
		if almacen.retirar(filas):
			if filas[0].id==id:
				cambios = true
			notificar("Selección trasladada a la papelera local")
		else:
			notificar(almacen.error)
		selector()
	)

func nuevo_mundo() -> void:
	abrir()
	_pagina("nuevo","NUEVO MUNDO   /   Semilla actual %d"%juego.semilla)
	entrada = LineEdit.new()
	entrada.max_length = 64
	entrada.accessibility_name = "Nombre del nuevo mundo"
	entrada.placeholder_text = "Nombre del nuevo mundo"
	lista.add_child(entrada)
	entrada.grab_focus()
	semilla = LineEdit.new()
	semilla.max_length = 8
	semilla.accessibility_name = "Semilla del terreno"
	semilla.placeholder_text = "Semilla entre 1 y 99999999"
	semilla.text = str(juego.semilla)
	lista.add_child(semilla)
	boton("Semilla aleatoria",aleatoria)
	boton("Previsualizar relieve, bosque y carretera · v2",_previsualizar)
	previa = TextureRect.new()
	previa.custom_minimum_size = Vector2(168,168)
	previa.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	previa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lista.add_child(previa)
	previa.hide()
	semilla.text_changed.connect(func(_valor: String) -> void: previa.hide())
	boton("Crear mundo independiente",crear_mundo)
	boton("Cancelar",reanudar)

func aleatoria() -> void:
	semilla.text = str(randi_range(1,99999999))
	previa.hide()

func _semilla_valida() -> bool:
	var texto := semilla.text.strip_edges()
	if not texto.is_valid_int() or texto.to_int()<1 or texto.to_int()>99999999:
		notificar("Escribe una semilla entre 1 y 99999999")
		return false
	return true

func _previsualizar() -> void:
	if not _semilla_valida():
		return
	# Muestrear la generación real sin aplicar cambios a la comarca en curso.
	var mapa := Comarca.new(semilla.text.to_int(),Comarca.ACTUAL)
	var imagen := Image.create(128,128,false,Image.FORMAT_RGB8)
	for y in 128:
		var z := y*4-254
		for x in 128:
			var p := x*4-254
			var color := Color("b8b077").lerp(Color("294332"),mapa.bosque(p,z))
			color *= clampf(1.+mapa.altura(p,z)*.06,.6,1.4)
			imagen.set_pixel(x,y,Color("ddded3") if mapa.distancia(p,z)<3.4 else color)
	previa.texture = ImageTexture.create_from_image(imagen)
	previa.show()
	reset_size.call_deferred()

func crear_mundo() -> void:
	if not _semilla_valida():
		return
	nueva_semilla = semilla.text.to_int()
	nuevo_nombre = entrada.text.strip_edges()
	if nuevo_nombre.is_empty():
		nuevo_nombre = "Comarca %d"%nueva_semilla
	solicitar("nuevo")

func opciones() -> void:
	_pagina("opciones","OPCIONES   /   Autoguardado")
	var eleccion := OptionButton.new()
	for minutos: int in INTERVALOS:
		eleccion.add_item("Cada %d minutos"%minutos if minutos else "Desactivado")
	eleccion.select(INTERVALOS.find(intervalo))
	eleccion.item_selected.connect(func(i: int) -> void:
		intervalo = INTERVALOS[i]
		contador = 0.
		var cfg := ConfigFile.new()
		cfg.set_value("partidas","minutos",intervalo)
		if cfg.save(preferencias)!=OK:
			notificar("Ajuste temporal. No se pudo guardar la preferencia.")
	)
	lista.add_child(eleccion)
	boton("Volver",principal)

func solicitar(accion: String) -> void:
	abrir()
	pendiente = accion
	if accion=="ultima" and sucio():
		for fila: Dictionary in almacen.listar(false):
			if fila.valido:
				archivo = fila.archivo
				pendiente = "cargar"
				break
	if not sucio():
		_continuar(false)
		return
	var salir := accion=="salir"
	_pagina("cambios","CAMBIOS SIN GUARDAR   /   "+(nombre if nombre else "Nueva comarca"))
	boton("Guardar y salir" if salir else "Guardar y continuar",_continuar.bind(true))
	boton("Salir sin guardar" if salir else "Continuar sin guardar",_continuar.bind(false))
	boton("Cancelar",reanudar)

func _continuar(salvar: bool) -> void:
	var accion := pendiente
	# Una escritura puede rotar precisamente el respaldo seleccionado.
	var destino := {}
	if salvar and accion=="cargar":
		destino = almacen.cargar(archivo)
		if destino.is_empty():
			notificar(almacen.error)
			return
	if salvar and not guardar():
		return
	if not destino.is_empty():
		_aplicar(destino)
		return
	match accion:
		"salir":
			get_tree().quit()
		"nuevo":
			juego.semilla = nueva_semilla
			juego.generador = Comarca.ACTUAL
			juego.camara.restaurar()
			juego.generar()
			nueva_identidad()
			nombre = nuevo_nombre
			cambios = true
			juego.anterior_pausa = false
			reanudar()
		"ultima","cargar":
			if not cargar(archivo if accion=="cargar" else ""):
				selector()

func atajo(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo and e.ctrl_pressed and not get_viewport().gui_get_focus_owner() is LineEdit:
		if e.keycode==KEY_O:
			selector()
			return true
		if e.keycode==KEY_S:
			if e.shift_pressed:
				como()
			else:
				rapido()
			return true
	return false
