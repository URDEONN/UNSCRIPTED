extends VBoxContainer
const Estilo = preload("res://ui/estilo_comarca.gd")
const Preferencias = preload("res://ui/preferencias.gd")
const Mandos = preload("res://core/mandos.gd")
const NOMBRES := ["GRÁFICOS","PANTALLA","INTERFAZ","CONTROLES","ACCESIBILIDAD"]
const ACCIONES := {"norte":"Avanzar","sur":"Retroceder","oeste":"Izquierda","este":"Derecha","izquierda":"Girar a la izquierda","derecha":"Girar a la derecha","invertir_via":"Invertir sentido","camara_conduccion":"Cámara de conducción"}
var j: Node
var p: Preferencias
var barra := HBoxContainer.new()
var contenido := VBoxContainer.new()
var propuesta := {}
var original := {}
var espera := 0
var accion := ""
var titulo: Label

func montar(juego: Node) -> void:
	j = juego
	p = j.preferencias
	custom_minimum_size.x = 610
	add_theme_constant_override("separation",14)
	add_child(barra)
	add_child(HSeparator.new())
	add_child(contenido)
	contenido.add_theme_constant_override("separation",10)
	for i in NOMBRES.size():
		var b := boton(barra,NOMBRES[i],elegir.bind(i))
		b.toggle_mode = true
		Estilo.plano(b,18)
	elegir(0)
	set_process(false)

func boton(padre: Control,texto: String,fn: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 38
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(fn)
	padre.add_child(b)
	return b

func elegir(i: int) -> void:
	if not original.is_empty():
		_revertir()
	accion = ""
	for k in NOMBRES.size():
		barra.get_child(k).set_pressed_no_signal(k==i)
	_limpiar()
	match i:
		0:
			_opcion("Resolución interna",["480 × 270","640 × 360","960 × 540","1920 × 1080","720 × 720"],j.preset,_grafica.bind("preset"))
			_opcion("Calidad",["Baja","Media","Alta"],j.calidad,_grafica.bind("calidad"))
			_opcion("Sombras",["Desactivadas","Proyectadas"],int(j.sombras),_grafica.bind("sombras"))
			_vidrio()
		1:
			propuesta = p.estado(get_window())
			var resoluciones := []
			for t: Vector2i in p.TAM:
				resoluciones.append("%d × %d"%[t.x,t.y])
			if propuesta.tam not in p.TAM:
				resoluciones.append("%d × %d"%[propuesta.tam.x,propuesta.tam.y])
			_opcion("Resolución de ventana",resoluciones,p.TAM.find(propuesta.tam) if propuesta.tam in p.TAM else p.TAM.size(),_tam)
			_opcion("Modo de pantalla",["Ventana","Sin bordes","Pantalla completa"],propuesta.modo,func(n: int) -> void: propuesta.modo = n)
			_opcion("Sincronización vertical",["Desactivada","Activada"],int(propuesta.vsync!=0),func(n: int) -> void: propuesta.vsync = n)
			_opcion("Límite de FPS",["Sin límite","60","90","120","144"],maxi(0,p.LIMITES.find(propuesta.fps)),func(n: int) -> void: propuesta.fps = p.LIMITES[n])
			Estilo.principal(boton(contenido,"Probar cambios durante 12 segundos",probar))
		2:
			_escala()
			_barra()
			_miniaturas()
			_vidrio()
			_opcion("Animaciones",["Desactivadas","Activadas"],int(p.animar),_cambiar.bind("animar"))
			_opcion("Ayuda contextual",["Reducida","Completa"],int(p.ayuda),_cambiar.bind("ayuda"))
			_opcion("Monitor · F1",["Oculto","Compacto","Expandido"],p.monitor,_cambiar.bind("monitor"))
		3:
			_controles()
		4:
			_escala()
			_opcion("Reducir movimiento",["No","Sí"],int(p.movimiento),_cambiar.bind("movimiento"))
			_opcion("Contraste del panel",["Normal","Alto"],int(p.contraste),_cambiar.bind("contraste"))
			_nota("Las flechas desplazan el foco. Intro confirma y Esc vuelve atrás.")
	Estilo.aparecer(contenido)
	j.menu.reset_size.call_deferred()

func _limpiar() -> void:
	for n in contenido.get_children():
		contenido.remove_child(n)
		n.queue_free()

func _nota(s: String) -> Label:
	var nota := Label.new()
	nota.text = s
	nota.add_theme_font_size_override("font_size",16)
	nota.add_theme_color_override("font_color",Estilo.NIEBLA)
	contenido.add_child(nota)
	return nota

func _opcion(s: String,lista: Array,actual: int,fn: Callable) -> void:
	var fila := HBoxContainer.new()
	contenido.add_child(fila)
	var etiqueta := Label.new()
	etiqueta.text = s
	etiqueta.custom_minimum_size.x = 275
	fila.add_child(etiqueta)
	var op := OptionButton.new()
	op.custom_minimum_size.y = 38
	op.size_flags_horizontal = SIZE_EXPAND_FILL
	for valor: String in lista:
		op.add_item(valor)
	op.select(actual)
	op.item_selected.connect(fn)
	fila.add_child(op)

func _escala() -> void:
	_opcion("Escala de la interfaz",["85 %","100 %","115 %","130 %"],p.escala,_cambiar.bind("escala"))

func _rango(titulo: String,valor: int,tooltip: String,cambiar: Callable,leer: Callable) -> void:
	var fila := HBoxContainer.new()
	contenido.add_child(fila)
	var etiqueta := Label.new()
	etiqueta.text = titulo
	etiqueta.custom_minimum_size.x = 275
	fila.add_child(etiqueta)
	var ajuste := HSlider.new()
	ajuste.size_flags_horizontal = SIZE_EXPAND_FILL
	ajuste.min_value = 40
	ajuste.max_value = 150
	ajuste.step = 1
	ajuste.value = valor
	ajuste.tooltip_text = tooltip
	fila.add_child(ajuste)
	var numero := SpinBox.new()
	numero.suffix = "%"
	numero.custom_minimum_size = Vector2(115,38)
	fila.add_child(numero)
	ajuste.share(numero)
	ajuste.value_changed.connect(cambiar)
	var inicial := valor
	ajuste.tree_exiting.connect(func() -> void:
		if leer.call()!=inicial:
			p.guardar())

func _barra() -> void:
	_rango("Barra de construcción",p.barra,"Solo la barra de herramientas. Se ajusta al espacio disponible.",
		func(v: float) -> void:
			p.barra = roundi(v)
			j.editor.centrar(),
		func() -> int: return p.barra)

func _miniaturas() -> void:
	_rango("Tamaño de miniaturas",p.miniaturas,"Previsualizaciones de vías y edificios. Los textos no cambian de tamaño.",
		func(v: float) -> void:
			p.miniaturas = roundi(v)
			j.editor.adaptar(),
		func() -> int: return p.miniaturas)

func _vidrio() -> void:
	_opcion("Vidrio grafito",["Desactivado","Reducido","Completo"],p.vidrio,_cambiar.bind("vidrio"))

func _cambiar(i: int,k: String) -> void:
	p.set(k,bool(i) if p.get(k) is bool else i)
	p.guardar()
	p.aplicar(j)
	j.hud[j.panel] = p.monitor!=0

func _grafica(i: int,k: String) -> void:
	p.set(k,bool(i) if k=="sombras" else i)
	j.set(k,p.get(k))
	if k=="calidad":
		j.plantar()
	j.encuadrar()
	j.iluminar()
	j.mundo.render_target_update_mode = SubViewport.UPDATE_ONCE
	p.guardar()

func _tam(i: int) -> void:
	propuesta.tam = p.TAM[i] if i<p.TAM.size() else get_window().size

func probar() -> void:
	original = p.estado(get_window())
	propuesta.erase("pos")
	p.mostrar(get_window(),propuesta)
	espera = Time.get_ticks_msec()+12000
	_limpiar()
	titulo = _nota("Confirmar pantalla")
	var b := boton(contenido,"Cancelar",elegir.bind(1))
	b.grab_focus()
	Estilo.principal(boton(contenido,"Conservar pantalla",_aceptar))
	set_process(true)

func _aceptar() -> void:
	p.pantalla = propuesta.duplicate()
	p.guardar()
	original = {}
	set_process(false)
	elegir(1)

func _process(_dt: float) -> void:
	var restante := espera-Time.get_ticks_msec()
	if restante<=0:
		elegir(1)
	else:
		titulo.text = "Se restaurará la pantalla anterior en %d s."%ceili(restante*.001)

func _revertir() -> void:
	set_process(false)
	if not original.is_empty():
		p.mostrar(get_window(),original)
		original = {}

func _exit_tree() -> void:
	_revertir()

func _controles() -> void:
	var fila := HBoxContainer.new()
	contenido.add_child(fila)
	var opciones := OptionButton.new()
	opciones.custom_minimum_size.y = 38
	for clave: String in ACCIONES:
		var texto := OS.get_keycode_string(p.teclas.get(clave,Mandos.TECLAS[clave]))
		opciones.add_item(ACCIONES[clave]+"  ·  "+texto)
	fila.add_child(opciones)
	boton(fila,"Asignar tecla",func() -> void:
		accion = ACCIONES.keys()[opciones.selected]
		titulo.text = "Pulsa una letra libre o Esc para cancelar.")
	boton(fila,"Restaurar",func() -> void:
		p.teclas.clear()
		_cambiar(p.escala,"escala")
		elegir(3))
	titulo = _nota("Elige una acción para cambiar su tecla.")
	_nota("B  Construcción    ·    1–6  Categoría    ·    G  Ajuste    ·    M  Cuadrícula\nR  Girar +15° (o restaurar cámara)    ·    Mayús + R  Girar -15°    ·    Supr  Demoler\nEspacio  Pausa    ·    Tab  Seguir vehículo    ·    Esc  Cancelar o abrir menú\nF1  Monitor    ·    F2  Interfaz    ·    F3  Semilla    ·    F4  Resolución    ·    F5  Captura\nF6  Luz    ·    F7  Red    ·    Ctrl + F7  Exportar    ·    F8  Laboratorio    ·    F9  Cuadrado\nCtrl + S  Guardar    ·    Ctrl + Mayús + S  Guardar como    ·    Ctrl + O  Cargar\nCtrl + Z / Y  Deshacer / rehacer    ·    Rueda  Zoom    ·    Botón central  Mover")

func _input(e: InputEvent) -> void:
	if accion.is_empty() or not is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo:
		return
	get_viewport().set_input_as_handled()
	if e.keycode==KEY_ESCAPE:
		elegir(3)
		return
	if e.keycode<KEY_A or e.keycode>KEY_Z or e.keycode in [KEY_B,KEY_V,KEY_G,KEY_M] or e.ctrl_pressed or e.alt_pressed or e.shift_pressed:
		titulo.text = "Tecla reservada. Prueba otra letra."
		return
	for k: String in Mandos.TECLAS:
		if k!=accion and p.teclas.get(k,Mandos.TECLAS[k])==e.keycode:
			titulo.text = "La tecla ya está asignada. Elige otra."
			return
	p.teclas[accion] = e.keycode
	_cambiar(p.escala,"escala")
	elegir(3)
