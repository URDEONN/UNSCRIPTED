extends PanelContainer
const Estilo = preload("res://ui/estilo_comarca.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const NOMBRES := ["Resolución","Calidad","Llamadas","Semilla","Instancias","Vehículos","Tiempo","Estado"]
var juego: Node
var encabezado := Button.new()
var bloque := VBoxContainer.new()
var fps := Label.new()
var lapso := Label.new()
var campos := []
var compacto := false
var ultimo := 0
var muestras := 0
var suma := 0
var seguimiento := Label.new()

func montar(j: Node) -> void:
	juego = j
	theme = Estilo.tema()
	Estilo.cristal(self,j,16,9,15)
	position = Vector2(18,12)
	var columna := VBoxContainer.new()
	add_child(columna)
	columna.add_child(encabezado)
	encabezado.icon = Estilo.icono("actividad",26)
	encabezado.add_theme_color_override("icon_normal_color",Estilo.SOL)
	encabezado.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Estilo.plano(encabezado,19)
	encabezado.custom_minimum_size.y = 40
	encabezado.pressed.connect(contraer)
	columna.add_child(bloque)
	var fila := HBoxContainer.new()
	bloque.add_child(fila)
	fila.add_child(fps)
	fps.add_theme_font_size_override("font_size",29)
	fps.custom_minimum_size.x = 144
	fila.add_child(VSeparator.new())
	fila.add_child(lapso)
	lapso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lapso.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lapso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lapso.add_theme_font_size_override("font_size",20)
	bloque.add_child(HSeparator.new())
	var tabla := GridContainer.new()
	tabla.columns = 2
	tabla.custom_minimum_size.x = 278
	bloque.add_child(tabla)
	for titulo: String in NOMBRES:
		var label := Label.new()
		label.text = titulo
		label.custom_minimum_size.x = 151
		tabla.add_child(label)
		var dato := Label.new()
		tabla.add_child(dato)
		campos.append(dato)
	bloque.add_child(seguimiento)
	seguimiento.add_theme_font_size_override("font_size",16)
	seguimiento.hide()
	visibility_changed.connect(_iniciar)
	actualizar()

func _iniciar() -> void:
	ultimo = 0
	muestras = 0
	suma = 0

func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	var t := Time.get_ticks_usec()
	if ultimo:
		muestras += 1
		suma += t-ultimo
	ultimo = t

func contraer() -> void:
	compacto = not compacto
	actualizar()
	Estilo.aparecer(self)
	juego.preferencias.monitor = 1 if compacto else 2
	juego.preferencias.guardar()

func actualizar() -> void:
	if not juego:
		return
	if muestras and suma>0:
		fps.text = "%d FPS"%roundi(muestras*1000000./suma)
		lapso.text = ("%.2f ms"%(suma*.001/muestras)).replace(".",",")
	elif lapso.text.is_empty():
		fps.text = "— FPS"
		lapso.text = "— ms"
	muestras = 0
	suma = 0
	bloque.visible = not compacto
	encabezado.text = (fps.text+"   |   "+lapso.text+"   ▾") if compacto else "RENDIMIENTO                         ▴"
	encabezado.tooltip_text = "Expandir monitor" if compacto else "Contraer monitor · F1 para ocultar"
	if not compacto:
		var valores := ["%d × %d"%[juego.mundo.size.x,juego.mundo.size.y],["Baja","Media","Alta"][juego.calidad],
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),juego.semilla,juego.bosque.total,
			juego.flota.coches.size(),("%.1f s"%juego.tiempo).replace(".",","),"Pausa" if juego.pausado else "En marcha"]
		for i in campos.size():
			campos[i].text = str(valores[i])
		seguimiento.visible = juego.camara.seguimiento>=0
		if seguimiento.visible:
			var v = juego.trafico.flota[juego.camara.seguimiento]
			seguimiento.text = "#%d · %s\n%.1f km/h · %.1f m · %s"%[v.id,Cat.etiqueta(v.tipo),v.velocidad*3.6,v.separacion,v.estado]
	reset_size.call_deferred()
