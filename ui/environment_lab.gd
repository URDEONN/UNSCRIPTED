extends PanelContainer
## Los cambios costosos se aplican juntos al confirmar la comparación.

signal aplicar(valores: Dictionary)
signal restaurar
signal capa(indice: int)

var archivo := "user://comparaciones.cfg"
var foco := Vector3.ZERO
const VISTAS := ["Paisaje","Límites de regiones","Bosque · humedad · suelo","Exclusión vial","Carriles y trayectoria","Bosque original","Distancias de seguimiento","Vegetación efectiva","Pendiente","Humedad"]
const LEYENDAS := [
	"",
	"Regiones · líneas naranjas cada 32 m",
	"Suelo · mezcla RGB de 0 a 1\nRojo bosque · verde humedad · azul mancha",
	"Exclusión vial · franja naranja a < 7 m del eje\nReferencia visual de infraestructura",
	"Red vial   /   Tab para seguir\n→ sentido   Verde operativo   Azul giro\n◇ amarillo acceso   | extremo   Gris aislado\nⅡ espera   × cierre   Rojo ciclo o sin salida\nMorado recorrido seleccionado",
	"Bosque original · troncos amarillos\nIncluye árboles suprimidos por las obras",
	"Seguimiento · distancia disponible\nTurquesa suficiente · rojo bajo el objetivo",
	"Vegetación efectiva · troncos turquesa\nÁrboles tras las exclusiones de obras",
	"Pendiente del terreno · verde 0 % a naranja 32 % o más",
	"Humedad relativa del generador · ocre 0 a azul 1"
]
var campos := {}
var columna := VBoxContainer.new()
var mensaje := Label.new()
var comparaciones := OptionButton.new()
var conf := ConfigFile.new()


static func estilo() -> StyleBoxFlat:
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color("141e1dfa")
	caja.border_color = Color("93aa77")
	caja.border_width_top = 3
	caja.set_corner_radius_all(6)
	caja.content_margin_left = 18
	caja.content_margin_right = 18
	caja.content_margin_top = 14
	caja.content_margin_bottom = 14
	return caja


func _ready() -> void:
	add_theme_stylebox_override("panel",estilo())
	set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	offset_left = 22
	offset_right = 432
	offset_top = 22
	offset_bottom = -22
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.add_child(columna)
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_theme_constant_override("separation",6)
	var titulo := Label.new()
	titulo.text = "EnvironmentLab"
	titulo.add_theme_font_size_override("font_size",24)
	columna.add_child(titulo)
	_seccion("COMPARACIÓN    /    F8 para cerrar")
	_opcion("capa","Vista técnica",VISTAS)
	campos.capa.item_selected.connect(func(i: int) -> void: capa.emit(i))
	_opcion("preset","Resolución",["480 × 270","640 × 360","960 × 540","1920 × 1080","720 × 720"])
	_opcion("calidad","Calidad",["Baja","Media","Alta"])
	_opcion("hora","Iluminación",["Mañana","Mediodía","Tarde","Nublado","Noche"])
	_numero("angulo","Inclinación",45,70,1)
	_numero("giro","Giro",-360,360,1)
	_numero("zoom","Altura de vista",6,94,1)
	_opcion("sombras","Sombras",["Sin sombras","Proyectadas"])
	_opcion("faros","Faros",["Apagados","Encendidos","Automáticos"])
	_numero("saturacion","Saturación",0,1.8,.05)
	_numero("contraste","Contraste",.5,1.6,.05)
	_seccion("TERRENO Y CIRCULACIÓN")
	_numero("semilla","Semilla",1,99999999,1)
	_numero("arboles","Bosque",0,2,.1)
	_numero("pasto","Pasto",0,2,.1)
	_numero("flores","Flores",0,2,.1)
	_numero("viento","Viento",0,2,.01)
	_numero("cantidad","Por carril",0,64,1)
	_numero("kmh","Velocidad km/h",10,95,1)
	var fila := HBoxContainer.new()
	columna.add_child(fila)
	_boton(fila,"Aplicar",func() -> void: aplicar.emit(valores()))
	_boton(fila,"Restaurar",func() -> void: restaurar.emit())
	_boton(fila,"Guardar",_guardar)
	var carga := HBoxContainer.new()
	columna.add_child(carga)
	carga.add_child(comparaciones)
	comparaciones.size_flags_horizontal = SIZE_EXPAND_FILL
	_boton(carga,"Cargar",_cargar)
	columna.add_child(mensaje)
	mensaje.modulate = Color("d2dfaa")
	if conf.load(archivo)==OK:
		for nombre in conf.get_sections():
			comparaciones.add_item(nombre)


func _seccion(texto: String) -> void:
	var titulo := Label.new()
	titulo.text = texto
	titulo.add_theme_font_size_override("font_size",13)
	titulo.modulate = Color("bed690")
	columna.add_child(titulo)


func _boton(fila: Control, texto: String, accion: Callable) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = texto
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(accion)
	fila.add_child(b)


func _campo(clave: String,nombre: String,valor: Control) -> void:
	var fila := HBoxContainer.new()
	var label := Label.new()
	label.text = nombre
	label.custom_minimum_size.x = 153
	fila.add_child(label)
	fila.add_child(valor)
	valor.size_flags_horizontal = SIZE_EXPAND_FILL
	columna.add_child(fila)
	campos[clave] = valor


func _opcion(clave: String,nombre: String,items: Array) -> void:
	var op := OptionButton.new()
	op.fit_to_longest_item = false
	for texto: String in items:
		op.add_item(texto)
	_campo(clave,nombre,op)


func _numero(clave: String,nombre: String,desde: float,hasta: float,paso: float) -> void:
	var entrada := SpinBox.new()
	entrada.max_value = hasta
	entrada.min_value = desde
	entrada.step = paso
	_campo(clave,nombre,entrada)


func sincronizar(v: Dictionary) -> void:
	foco = v.get("foco",Vector3.ZERO)
	for k: String in campos:
		if campos[k] is SpinBox:
			campos[k].value = v[k]
		else:
			campos[k].select(int(v[k]))


func valores() -> Dictionary:
	var v := {"foco":foco}
	for k: String in campos:
		v[k] = campos[k].value if campos[k] is SpinBox else campos[k].selected
	return v


func _guardar() -> void:
	var nombre := "Ensayo %03d" % (comparaciones.item_count+1)
	conf.set_value(nombre,"ajustes",valores())
	if conf.save(archivo)!=OK:
		mensaje.text = "No se pudo escribir el archivo"
		return
	comparaciones.add_item(nombre)
	comparaciones.select(comparaciones.item_count-1)
	mensaje.text = nombre+" guardado"


func _cargar() -> void:
	if comparaciones.selected>=0:
		var v: Dictionary = conf.get_value(comparaciones.text,"ajustes")
		sincronizar(v)
		aplicar.emit(valores())
