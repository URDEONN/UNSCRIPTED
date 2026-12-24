extends VBoxContainer
## La vista principal muestra solo la última generación de cada mundo.
const Almacen = preload("res://core/persistence/partidas.gd")
var menu: PanelContainer
var todas: Array
var filas: Array
var grupo: String
var fila := {}
var vista := ItemList.new()
var foto := TextureRect.new()
var datos := Label.new()
var cargar: Button
var versiones: Button
var renombrar: Button
var eliminar: Button
var cache := {}

func montar(padre: PanelContainer,contenido: Array,id_mundo: String) -> void:
	menu = padre
	todas = contenido
	grupo = id_mundo
	filas = Almacen.agrupar(todas,grupo)
	var columnas := HBoxContainer.new()
	add_child(columnas)
	columnas.add_theme_constant_override("separation",12)
	vista.accessibility_name = "Versiones guardadas" if grupo else "Mundos guardados"
	vista.custom_minimum_size = Vector2(620,300)
	vista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vista.add_theme_constant_override("v_separation",9)
	columnas.add_child(vista)
	var ficha := VBoxContainer.new()
	columnas.add_child(ficha)
	ficha.custom_minimum_size.x = 256
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.custom_minimum_size = Vector2(256,144)
	ficha.add_child(foto)
	datos.custom_minimum_size.x = 256
	datos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	datos.add_theme_font_size_override("font_size",15)
	ficha.add_child(datos)
	var acciones := HBoxContainer.new()
	add_child(acciones)
	cargar = _boton(acciones,"Cargar copia",_cargar)
	if grupo:
		renombrar = _boton(acciones,"Renombrar copia",_renombrar)
		eliminar = _boton(acciones,"Eliminar copia…",_confirmar)
		_boton(acciones,"Volver a mundos",menu.selector)
	else:
		versiones = _boton(acciones,"Ver versiones",_versiones)
		eliminar = _boton(acciones,"Eliminar mundo…",_confirmar)
		_boton(acciones,"Volver",menu.principal)
	preload("res://ui/estilo_comarca.gd").principal(cargar)
	eliminar.add_theme_color_override("font_color",Color("efb898"))
	var nombres := {}
	for f: Dictionary in filas:
		if f.valido:
			nombres[f.nombre] = nombres.get(f.nombre,0)+1
	for f: Dictionary in filas:
		var texto: String = f.texto
		if f.valido:
			var titulo: String = f.etiqueta if grupo and f.etiqueta else f.nombre
			if titulo.length()>23:
				titulo = titulo.left(22)+"…"
			# Dos copias pueden caer en el mismo minuto o dos mundos llamarse igual.
			var clase: String = "%d copias"%f.copias if f.copias>1 else "1 copia"
			if grupo:
				clase = "%s · %d de %d"%[f.clase,vista.item_count+1,f.copias]
			elif nombres[f.nombre]>1:
				titulo += " · "+f.id.left(6)
			texto = "%s   ·   %s   ·   %s"%[titulo,f.hora,clase]
			if f.ultima:
				texto = "Última   ·   "+texto
		var i := vista.add_item(texto)
		vista.set_item_tooltip(i,f.texto+"\n"+f.archivo)
		vista.set_item_disabled(i,not f.valido)
	vista.item_selected.connect(seleccionar)
	vista.item_activated.connect(func(i: int) -> void:
		seleccionar(i)
		_cargar()
	)
	var vacio: bool = filas.is_empty() or not filas[0].valido
	if vacio:
		datos.text = "Sin partidas disponibles"
		for b: Button in [cargar,versiones,renombrar,eliminar]:
			if b:
				b.disabled = true
	else:
		vista.select(0)
		seleccionar(0)

func _boton(fila_botones: HBoxContainer,texto: String,accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 36
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(accion)
	fila_botones.add_child(b)
	return b

func seleccionar(i: int) -> void:
	fila = filas[i]
	vista.select(i)
	var ruta: String = menu.almacen.raiz+fila.archivo+".png"
	if not cache.has(ruta):
		cache[ruta] = _miniatura(ruta)
	foto.texture = cache[ruta]
	foto.visible = foto.texture!=null
	datos.text = fila.nombre+"  ·  "+fila.id.left(6)+"\n"
	datos.text += fila.clase+("  ·  "+fila.etiqueta if fila.etiqueta else "")+"\n"
	datos.text += "%s   ·   %s\n%d edificios   ·   Semilla %d"%[fila.hora,fila.version,fila.edificios,fila.semilla]
	if fila.get("solar") is Dictionary and fila.solar.get("segundos") is float:
		var reloj := preload("res://core/reloj.gd").new()
		reloj.segundos = fila.solar.segundos
		datos.text += "\nHora del mundo · "+reloj.texto()
	if not foto.visible:
		datos.text += "\nSin miniatura"
	if fila.hora.begins_with("≈"):
		datos.text += "\n≈ Desfase local actual"

func _miniatura(ruta: String) -> ImageTexture:
	if not FileAccess.file_exists(ruta):
		return null
	var f := FileAccess.open(ruta,FileAccess.READ)
	if not f or f.get_length()<32 or f.get_length()>180000:
		return null
	# Solo imágenes PNG de dimensiones generadas por el juego.
	f.big_endian = true
	if f.get_32()!=0x89504e47:
		return null
	f.seek(16)
	if f.get_32()!=256 or f.get_32()!=144:
		return null
	f.seek(0)
	var imagen := Image.new()
	if imagen.load_png_from_buffer(f.get_buffer(f.get_length()))!=OK:
		return null
	return ImageTexture.create_from_image(imagen)

func _cargar() -> void:
	menu.archivo = fila.archivo
	menu.solicitar("cargar")

func _versiones() -> void:
	menu.mostrar_catalogo(todas,fila.id)

func _renombrar() -> void:
	menu.editar_nombre(fila)

func _confirmar() -> void:
	menu.confirmar_retiro([fila] if grupo else Almacen.agrupar(todas,fila.id),grupo)
