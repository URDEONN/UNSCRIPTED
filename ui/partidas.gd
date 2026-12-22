extends PanelContainer
const Almacen = preload("res://core/persistence/partidas.gd")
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

func montar(j: Node) -> void:
	juego = j
	add_theme_stylebox_override("panel",j.Lab.estilo())
	add_child(lista)
	lista.custom_minimum_size.x = 340
	lista.add_theme_constant_override("separation",6)
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	resized.connect(centrar)
	get_viewport().size_changed.connect(centrar)
	get_tree().auto_accept_quit = false
	fondo.color = Color(0,0,0,.26)
	j.interfaz.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.hide()
	j.interfaz.move_child(self,-1)
	j.interfaz.add_child(aviso)
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso.add_theme_stylebox_override("normal",j.Lab.estilo())
	aviso.set_anchors_preset(Control.PRESET_CENTER_TOP)
	aviso.grow_horizontal = Control.GROW_DIRECTION_BOTH
	aviso.position.y = 15
	aviso.hide()
	hide()
	var cfg := ConfigFile.new()
	if cfg.load("user://autoguardado.cfg")==OK and cfg.get_value("partidas","minutos",10) in INTERVALOS:
		intervalo = cfg.get_value("partidas","minutos")
	nueva_identidad()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(almacen.raiz)) and not j.abrir_lab:
		notificar("Esc · Continuar última partida")

func nueva_identidad() -> void:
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
	id = destino
	creado = origen
	nombre = titulo
	_limpio()
	notificar(("Autoguardado · " if auto else "Guardado · ")+nombre)
	return true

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
	var s: Dictionary = mundo.datos
	juego.restaurar(mundo)
	id = s.id
	nombre = s.nombre
	creado = s.creado
	_limpio()
	hide()
	procesando = false
	notificar("Partida recuperada · "+nombre)
	return true

func boton(texto: String,accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(accion)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 34
	lista.add_child(b)
	return b

func _pagina(clave: String,titulo: String) -> void:
	pagina = clave
	for n in lista.get_children():
		lista.remove_child(n)
		n.queue_free()
	var encabezado := Label.new()
	encabezado.text = titulo
	encabezado.modulate = Color("bcd9af")
	lista.add_child(encabezado)
	reset_size.call_deferred()
	centrar.call_deferred()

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

func reanudar() -> void:
	hide()
	pendiente = ""
	juego.pausado = juego.anterior_pausa

func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and not visible and juego:
		fondo.hide()

func principal() -> void:
	abrir()
	pendiente = ""
	_pagina("pausa","UNSCRIPTED    /    PAUSA")
	boton("Reanudar",reanudar)
	boton("Guardar partida   ·   Ctrl S",rapido)
	boton("Guardar como…",como)
	boton("Cargar partida…   ·   Ctrl O",selector)
	boton("Continuar última partida",solicitar.bind("ultima"))
	boton("Nuevo mundo",solicitar.bind("nuevo"))
	boton("Opciones",opciones)
	boton("Salir",solicitar.bind("salir"))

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
	entrada.grab_focus.call_deferred()
	entrada.text_submitted.connect(func(_s: String) -> void: _crear())
	boton("Guardar",_crear)
	boton("Cancelar",principal)

func _crear() -> void:
	var texto := entrada.text.strip_edges()
	if texto.is_empty():
		notificar("Escribe un nombre para la partida")
	elif guardar(texto):
		reanudar()

func selector() -> void:
	abrir()
	_pagina("carga","CARGAR   /   Mundos, autoguardados y respaldos")
	var filas := almacen.listar()
	var opciones_lista := ItemList.new()
	opciones_lista.custom_minimum_size = Vector2(820,275)
	lista.add_child(opciones_lista)
	for f: Dictionary in filas:
		var i := opciones_lista.add_item(f.texto)
		opciones_lista.set_item_tooltip(i,f.texto)
		opciones_lista.set_item_disabled(i,not f.valido)
	var elegir := func(i: int) -> void:
		if i>=0 and filas[i].valido:
			archivo = filas[i].archivo
			solicitar("cargar")
	opciones_lista.item_activated.connect(elegir)
	boton("Cargar selección" if filas else "Sin partidas",func() -> void:
		if opciones_lista.is_anything_selected():
			elegir.call(opciones_lista.get_selected_items()[0])
	).disabled = filas.is_empty()
	boton("Volver",principal)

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
		if cfg.save("user://autoguardado.cfg")!=OK:
			notificar("Ajuste temporal. No se pudo guardar la preferencia.")
	)
	lista.add_child(eleccion)
	boton("Volver",principal)

func solicitar(accion: String) -> void:
	abrir()
	pendiente = accion
	if accion=="ultima" and sucio():
		for fila: Dictionary in almacen.listar():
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
	if salvar and not guardar():
		return
	match accion:
		"salir":
			get_tree().quit()
		"nuevo":
			juego.semilla = juego.SEMILLA
			juego.camara.restaurar()
			juego.generar()
			nueva_identidad()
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
