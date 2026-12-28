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


const Estilo = preload("res://ui/estilo_comarca.gd")
const SECCIONES := ["LUZ","CÁMARA","NATURALEZA","TRÁFICO","DIAGNÓSTICO","ENSAYOS","ATMÓSFERA"]
const CLIMA := [.12, .54, .90]
var juego: Node
var nombre := LineEdit.new()
var paginas: Array[VBoxContainer] = []
var pestanas: Array[Button] = []
var pagina := 0
var sol := HSlider.new()
var lectura := Estilo.rotulo("",20)
var estado_sol := TextureRect.new()
var modos := []
var sombra := CheckButton.new()
var confirmar: Button
var mantener: Button
var nueva: Button
var quitar: Button
var volver: Button
var sincronizando := false
var preset_solar := false
var columna_actual: VBoxContainer
var informe := Label.new()
var atmosfera_scroll := ScrollContainer.new()

func montar(j: Node) -> void:
	juego = j
	theme = Estilo.tema()
	Estilo.cristal(self,j,19,14,20,.84)
	position = Vector2(17,18)
	add_child(columna)
	columna.add_theme_constant_override("separation",11)
	var fila := _fila(columna)
	var titulo := Estilo.rotulo("LABORATORIO DE ENTORNO",25)
	fila.add_child(titulo)
	titulo.size_flags_horizontal = SIZE_EXPAND_FILL
	var atajo := Estilo.rotulo("F8",19)
	atajo.modulate = Estilo.SOL
	fila.add_child(atajo)
	fila.add_child(VSeparator.new())
	var x := _boton(fila,"",juego.alternar_lab)
	x.icon = Estilo.icono("cerrar",23)
	x.tooltip_text = "Cerrar laboratorio · Esc"
	Estilo.plano(x)
	columna.add_child(HSeparator.new())
	var rejilla := GridContainer.new()
	rejilla.columns = 3
	columna.add_child(rejilla)
	for i in SECCIONES.size():
		var b := _boton(rejilla,SECCIONES[i],seleccionar.bind(i))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.toggle_mode = true
		Estilo.plano(b)
		b.custom_minimum_size.y = 38
		b.draw.connect(_linea.bind(b))
		pestanas.append(b)
	columna.add_child(HSeparator.new())
	for i in SECCIONES.size():
		columna_actual = VBoxContainer.new()
		columna_actual.add_theme_constant_override("separation",10)
		paginas.append(columna_actual)
		columna.add_child(columna_actual)
		match i:
			0: _luz()
			1:
				_numero("angulo","Inclinación",45,70,1)
				_numero("giro","Giro",-180,180,1)
				_numero("altura","Altura del foco",-10,10,.1)
				_numero("zoom","Zoom",6,125,1)
				_opcion("preset","Resolución",["480 × 270","640 × 360","960 × 540","1920 × 1080","720 × 720"])
				_opcion("calidad","Calidad",["Baja","Media","Alta"])
				_boton(columna_actual,"Restaurar cámara",_camara)
			2:
				_opcion("escenario","Escenario",["Circuito rural","Travesía"])
				_numero("semilla","Semilla",1,2147483647,1)
				_numero("arboles","Bosque",0,2,.1)
				_numero("pasto","Pasto",0,2,.1)
				_numero("flores","Flores",0,2,.1)
				_numero("viento","Viento",0,2,.01)
				nueva = _boton(columna_actual,"Crear otro mundo…",_nuevo)
			3:
				_numero("cantidad","Por carril",0,64,1)
				_numero("densidad_transito","Veh/km y carril",4,200,1)
				_numero("kmh","Velocidad km/h",10,95,1)
				columna_actual.add_child(informe)
				informe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				campos.cantidad.value_changed.connect(_trafico)
				campos.densidad_transito.value_changed.connect(_trafico)
				campos.escenario.item_selected.connect(_trafico)
			4:
				_opcion("capa","Vista técnica",VISTAS)
				campos.capa.item_selected.connect(func(i: int) -> void: capa.emit(i))
				_boton(columna_actual,"Carriles y circulación · F7",func() -> void:
					campos.capa.select(4)
					capa.emit(4))
				_boton(columna_actual,"Exportar diagnóstico · Ctrl + F7",_exportar)
			5: _ensayos()
			6: _atmosfera()
	columna.add_child(mensaje)
	mensaje.add_theme_color_override("font_color",Estilo.NIEBLA)
	mensaje.add_theme_font_size_override("font_size",16)
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(HSeparator.new())
	var pie := _fila(columna)
	volver = _boton(pie,"CICLO SOLAR",_ciclo)
	Estilo.plano(volver,16)
	volver.size_flags_horizontal = SIZE_EXPAND_FILL
	volver.alignment = HORIZONTAL_ALIGNMENT_LEFT
	volver.add_theme_color_override("font_color",Estilo.SOL)
	var r := _boton(pie,"RESTAURAR",_restaurar)
	r.add_theme_font_override("font",Estilo.TITULO)
	mantener = _boton(pie,"MANTENER",_mantener)
	mantener.add_theme_font_override("font",Estilo.TITULO)
	mantener.tooltip_text = "Aplica el ensayo y déjalo activo al salir de F8 hasta pulsar Restaurar."
	confirmar = _boton(pie,"APLICAR",_aplicar)
	confirmar.add_theme_font_override("font",Estilo.TITULO)
	Estilo.principal(confirmar)
	get_viewport().size_changed.connect(_ajustar)
	_ajustar()
	seleccionar(0)
	if conf.load(archivo)==OK:
		_lista()

func _ajustar() -> void:
	custom_minimum_size.x = clampf(get_viewport_rect().size.x*.30,468.,565.)
	var compacto := get_viewport_rect().size.y<670
	atmosfera_scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 265.0, 200.0, 310.0)
	columna.add_theme_constant_override("separation",4 if compacto else 11)
	for p in paginas:
		p.add_theme_constant_override("separation",5 if compacto else 11)
	position = Vector2(10,6) if compacto else Vector2(18,18)
	reset_size.call_deferred()

func _linea(b: Button) -> void:
	if b.button_pressed:
		b.draw_line(Vector2(11,b.size.y-2),Vector2(b.size.x-11,b.size.y-2),Estilo.SOL,4)

func seleccionar(i: int) -> void:
	pagina = i
	for k in paginas.size():
		paginas[k].visible = k==i
		pestanas[k].set_pressed_no_signal(k==i)
	Estilo.aparecer(paginas[i])
	mensaje.text = "Ensayo activo · Restaurar vuelve a la partida original." if juego.ensayo.mantenido else "Aplicar para comparar · Mantener para seguir jugando con los cambios."
	if pagina==2 and _protegida():
		mensaje.text = "Semilla protegida por construcciones o tala. Crea otro mundo."
	volver.visible = i==0
	confirmar.visible = i!=5
	mantener.visible = i!=5 and not juego.ensayo.mantenido
	quitar.text = "Eliminar"
	reset_size.call_deferred()

func _fila(padre: Control) -> HBoxContainer:
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation",10)
	padre.add_child(f)
	return f

func _boton(padre: Control,texto: String,fn: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 38
	b.pressed.connect(fn)
	padre.add_child(b)
	return b

func _campo(clave: String,n: String,c: Control) -> HBoxContainer:
	var f := _fila(columna_actual)
	var l := Estilo.rotulo(n.to_upper(),18)
	l.custom_minimum_size.x = 140
	f.add_child(l)
	f.add_child(c)
	if c is OptionButton or c is SpinBox or c is LineEdit:
		if c.custom_minimum_size.y<38:
			c.custom_minimum_size.y = 38
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	campos[clave] = c
	return f

func _opcion(clave: String,n: String,items: Array) -> OptionButton:
	var op := OptionButton.new()
	op.fit_to_longest_item = false
	for s in items:
		op.add_item(s)
	_campo(clave,n,op)
	return op

func _numero(clave: String,n: String,minimo: float,maximo: float,paso: float) -> void:
	var r: Range = SpinBox.new() if clave=="semilla" else HSlider.new()
	r.min_value = minimo
	r.max_value = maximo
	r.step = paso
	var f := _campo(clave,n,r)
	if r is HSlider:
		var l := Estilo.rotulo("",18)
		l.custom_minimum_size.x = 48
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		f.add_child(l)
		r.value_changed.connect(func(v: float) -> void: l.text = str(snappedf(v,paso)).replace(".",","))
		r.value_changed.emit(r.value)
		if clave in ["saturacion","contraste","angulo","giro","altura","zoom","viento"]:
			r.value_changed.connect(_vista)
		if clave in juego.entorno.CONTROLES:
			r.value_changed.connect(_ajuste_atmosfera)

func _luz() -> void:
	columna_actual.add_child(Estilo.rotulo("VISTA TEMPORAL",19))
	var f := _fila(columna_actual)
	var op := OptionButton.new()
	for h: String in ["Amanecer","Mediodía","Atardecer","Nublado","Noche"]:
		op.add_item(h)
	campos.hora = op
	op.custom_minimum_size.y = 38
	f.add_child(estado_sol)
	estado_sol.modulate = Estilo.SOL
	estado_sol.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	f.add_child(op)
	op.size_flags_horizontal = SIZE_EXPAND_FILL
	op.item_selected.connect(_hora)
	f.add_child(lectura)
	sol.max_value = 1439
	sol.step = 1
	sol.custom_minimum_size.y = 23
	sol.value_changed.connect(_solar)
	var grad := GradientTexture1D.new()
	grad.gradient = Gradient.new()
	grad.gradient.colors = PackedColorArray([Color("ffb229"),Color("102864")])
	var banda := StyleBoxTexture.new()
	banda.texture = grad
	banda.content_margin_top = 5
	banda.content_margin_bottom = 5
	sol.add_theme_stylebox_override("slider",banda)
	for k: String in ["grabber_area","grabber_area_highlight"]:
		sol.add_theme_stylebox_override(k,StyleBoxEmpty.new())
	columna_actual.add_child(sol)
	columna_actual.add_child(HSeparator.new())
	_campo("sombras","Sombras",sombra)
	Estilo.plano(sombra)
	sombra.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	sombra.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for k: String in ["checked","unchecked","checked_disabled","unchecked_disabled"]:
		var si := k.begins_with("checked")
		sombra.add_theme_icon_override(k,Estilo.svg('<rect x="0" y="6" width="24" height="12" rx="6" fill="%s"/><circle cx="%d" cy="12" r="5" fill="#fff6df"/>'%["#f5ad32" if si else "#55565a",18 if si else 6],42))
	sombra.toggled.connect(_vista)
	var fila := HBoxContainer.new()
	_campo("faros","Faros",fila)
	fila.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	fila.custom_minimum_size.x = 235
	for i in [2,1,0]:
		var b := _boton(fila,["NO","SÍ","AUTO"][i],_faros.bind(i))
		b.toggle_mode = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_override("font",Estilo.TITULO)
		modos.append(b)
	_numero("saturacion","Saturación",0,1.8,.05)
	_numero("contraste","Contraste",.5,1.6,.05)

func _atmosfera() -> void:
	atmosfera_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columna_actual.add_child(atmosfera_scroll)
	columna_actual = VBoxContainer.new()
	columna_actual.size_flags_horizontal = SIZE_EXPAND_FILL
	atmosfera_scroll.add_child(columna_actual)
	var clima := _opcion("clima", "Nubosidad", ["Despejado", "Parcialmente nublado", "Nublado", "Personalizado"])
	clima.set_item_disabled(CLIMA.size(), true)
	clima.item_selected.connect(_clima)
	_numero("cobertura", "Cobertura", 0, 1, .01)
	_numero("sombra_nubes", "Sombra de nubes", 0, .75, .01)
	_numero("niebla", "Bruma", 0, 2, .05)
	_numero("altura_bruma", "Altura bruma m", -2, 8, .25)
	_numero("luz_solar", "Luz solar", .25, 1.65, .05)
	_numero("luz_ambiente", "Luz ambiental", .25, 1.65, .05)
	_numero("oclusion", "Oclusión", 0, 1.35, .05)


func _clima(i: int) -> void:
	if i < CLIMA.size():
		campos.cobertura.value = CLIMA[i]


func _mostrar_clima() -> void:
	var seleccion := CLIMA.size()
	for i in CLIMA.size():
		if is_equal_approx(campos.cobertura.value, CLIMA[i]):
			seleccion = i
			break
	campos.clima.select(seleccion)


func _ajuste_atmosfera(_valor: float) -> void:
	if sincronizando:
		return
	_mostrar_clima()
	juego.entorno.configurar_ensayo(valores())
	juego.iluminar()


func _ensayos() -> void:
	nombre.placeholder_text = "Nombre del ensayo"
	nombre.max_length = 42
	nombre.custom_minimum_size.y = 38
	columna_actual.add_child(nombre)
	_boton(columna_actual,"Guardar ensayo nuevo",_guardar)
	columna_actual.add_child(comparaciones)
	comparaciones.custom_minimum_size.y = 38
	comparaciones.fit_to_longest_item = false
	var fila := _fila(columna_actual)
	_boton(fila,"Cargar",_cargar)
	_boton(fila,"Renombrar",_renombrar)
	quitar = _boton(fila,"Eliminar",_eliminar)
	quitar.add_theme_color_override("font_color",Estilo.PELIGRO)
	comparaciones.item_selected.connect(func(_i: int) -> void: quitar.text = "Eliminar")

var modo_faros := 2

func _protegida() -> bool:
	return juego.editor.ciudad!=null and (juego.editor.ciudad.siguiente!=1 or not juego.editor.ciudad.talados.is_empty())

func sincronizar(v: Dictionary) -> void:
	sincronizando = true
	foco = v.get("foco",Vector3.ZERO)
	for k: String in campos:
		if not v.has(k) and k in ["escenario","densidad_transito"]:
			continue
		var valor = v.get(k, foco.y if k=="altura" else juego.entorno.CONTROLES.get(k, 0))
		if campos[k] is Range:
			campos[k].value = valor
		elif campos[k] is OptionButton:
			campos[k].select(int(valor))
	sombra.button_pressed = bool(v.sombras)
	_faros(juego.ensayo_faros if juego.ensayo.mantenido and juego.ensayo_faros>=0 and not v.has("solar") else v.faros)
	campos.escenario.disabled = _protegida()
	campos.semilla.editable = not _protegida()
	campos.semilla.tooltip_text = "Semilla protegida · Crea otro mundo" if _protegida() else "Se aplicará sobre una copia temporal"
	var hora_actual: float = juego.hora_temporal if juego.hora_temporal>=0. else juego.reloj.hora()
	sol.set_value_no_signal(v.get("solar",floori(hora_actual*60.)))
	preset_solar = v.get("preset_solar",juego.ensayo_luz and juego.hora_temporal<0.)
	if not preset_solar:
		campos.hora.select(_periodo(sol.value))
	_mostrar_sol()
	_mostrar_clima()
	_trafico(campos.cantidad.value)
	sincronizando = false

func valores() -> Dictionary:
	var v := {"foco":foco,"sombras":int(sombra.button_pressed),"faros":modo_faros,"solar":sol.value,"preset_solar":preset_solar}
	for k: String in campos:
		if campos[k] is Range:
			v[k] = campos[k].value
		elif campos[k] is OptionButton:
			v[k] = campos[k].selected
	v.foco.y = v.altura
	return v

func _mostrar_sol() -> void:
	lectura.text = "%02d:%02d"%[int(sol.value)/60,int(sol.value)%60]
	estado_sol.texture = Estilo.icono("sol" if sol.value>=360 and sol.value<1080 else "luna",24)

func _hora(i: int) -> void:
	sol.set_value_no_signal(roundi(juego.entorno.HORAS_PRESET[i]*60.0))
	_mostrar_sol()
	preset_solar = true
	juego.hora = i
	juego.ensayo_luz = true
	juego.hora_temporal = -1.
	juego.iluminar()

func _periodo(v: float) -> int:
	return 4 if v<360 or v>=1110 else (0 if v<660 else (1 if v<900 else 2))

func _solar(v: float) -> void:
	_mostrar_sol()
	preset_solar = false
	campos.hora.select(_periodo(v))
	juego.ensayo_luz = true
	juego.hora_temporal = v/60.
	juego.iluminar()

func _vista(_valor: Variant=null) -> void:
	if sincronizando:
		return
	juego.sombras = sombra.button_pressed
	juego.sol.shadow_enabled = juego.sombras
	for k: String in ["contraste","saturacion"]:
		juego.set(k,campos[k].value)
		juego.lienzo.material.set_shader_parameter(k,campos[k].value)
	juego.viento = campos.viento.value
	if pagina==1:
		var cam = juego.camara
		cam.foco = Vector3(foco.x,campos.altura.value,foco.z)
		cam.giro = campos.giro.value
		cam.angulo = campos.angulo.value
		cam.size = campos.zoom.value
		cam.objetivo = cam.size
		cam.actualizar()
	juego.actualizar_faros()

func _faros(i: int) -> void:
	modo_faros = i
	for k in 3:
		modos[k].set_pressed_no_signal(k==2-i)
	if not sincronizando:
		juego.ensayo_faros = i
		juego.actualizar_faros()

func _camara() -> void:
	juego.camara.restaurar()
	foco = juego.camara.foco
	for k: String in ["angulo","giro","zoom","altura"]:
		campos[k].value = {"angulo":50,"giro":0,"zoom":54,"altura":0}[k]

func _trafico(_n: float) -> void:
	var abierta: bool = campos.escenario.selected==1
	campos.densidad_transito.get_parent().visible = abierta
	campos.cantidad.get_parent().visible = not abierta
	var reinicia: bool = abierta!=juego.mapa.lineal or (campos.densidad_transito.value!=juego.densidad_transito if abierta else campos.cantidad.value!=juego.cantidad)
	informe.text = "Se reiniciará el tráfico de prueba." if reinicia else "%d vehículos · La velocidad conserva las rutas."%juego.trafico.flota.size()

func _exportar() -> void:
	var ruta: String = juego.trafico.desvio.exportar()
	mensaje.text = "Informe en "+ruta if ruta else "No se pudo exportar"

func _ciclo() -> void:
	juego.ciclo()
	sol.set_value_no_signal(floori(juego.reloj.hora()*60.))
	_mostrar_sol()
	preset_solar = false
	campos.hora.select(_periodo(sol.value))
	sincronizando = true
	_faros(juego.modo_faros)
	sincronizando = false
	mensaje.text = "Ciclo solar de la partida"

func _mantener() -> void:
	_aplicar()
	if juego.ensayo.aplicado:
		juego.ensayo.mantenido = true
		juego.alternar_lab()

func _aplicar() -> void:
	juego.ensayo.aplicado = false
	var v := valores()
	if (v.semilla!=juego.semilla or v.escenario!=int(juego.mapa.lineal)) and _protegida():
		juego._proteger_semilla()
		return
	var con_ciclo: bool = not juego.ensayo_luz and not preset_solar
	aplicar.emit(v)
	if not juego.ensayo.aplicado:
		return
	if con_ciclo:
		juego.ciclo()
		_faros(v.faros)
	elif not preset_solar:
		_solar(sol.value)
	mensaje.text = "Ensayo activo · F8 para volver al juego." if juego.ensayo.mantenido else "Comparación temporal · Mantener conserva los cambios al cerrar."

func _restaurar() -> void:
	restaurar.emit()
	juego.menu.aviso.hide()
	mantener.visible = pagina!=5
	sincronizar(juego.ajustes())
	mensaje.text = "Ensayo restaurado."

func _nuevo() -> void:
	juego.alternar_lab()
	juego.menu.nuevo_mundo()

func _lista(actual := "") -> void:
	comparaciones.clear()
	for n in conf.get_sections():
		comparaciones.add_item(n)
		if n==actual:
			comparaciones.select(comparaciones.item_count-1)
	quitar.text = "Eliminar"

func _persistir(actual: String) -> void:
	if conf.save(archivo)!=OK:
		mensaje.text = "No se pudo escribir el archivo de ensayos"
		return
	_lista(actual)
	mensaje.text = "Ensayo guardado." if actual else "Ensayo eliminado."

func _valido(n: String) -> bool:
	if n.is_empty() or n.contains("[") or n.contains("]") or n.contains(";") or conf.has_section(n):
		mensaje.text = "Elige un nombre válido y distinto."
		return false
	return true

func _guardar() -> void:
	var n := nombre.text.strip_edges()
	if n.is_empty():
		n = "Vista "+Time.get_datetime_string_from_system(false,true)
	if _valido(n):
		conf.set_value(n,"ajustes",valores())
		_persistir(n)

func _renombrar() -> void:
	var n := nombre.text.strip_edges()
	if comparaciones.selected>=0 and _valido(n):
		var anterior := comparaciones.text
		conf.set_value(n,"ajustes",conf.get_value(anterior,"ajustes"))
		conf.erase_section(anterior)
		_persistir(n)

func _eliminar() -> void:
	if comparaciones.selected<0:
		return
	if quitar.text=="Eliminar":
		quitar.text = "Confirmar"
		mensaje.text = "Pulsa Confirmar para eliminar «%s»."%comparaciones.text
		return
	conf.erase_section(comparaciones.text)
	_persistir("")

func _cargar() -> void:
	if comparaciones.selected<0:
		mensaje.text = "Selecciona un ensayo guardado."
		return
	var v = conf.get_value(comparaciones.text,"ajustes",{})
	if not v is Dictionary or not v.has_all(["hora","semilla","sombras","faros","kmh","cantidad"]):
		mensaje.text = "Ensayo incompatible."
		return
	sincronizar(v)
	mensaje.text = "Valores cargados · Revisa los cambios antes de aplicar."
