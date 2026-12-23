extends PanelContainer
## El reloj también permite salir de la comparación visual de F6.
const Estilo = preload("res://ui/estilo_comarca.gd")
var dia := Estilo.icono("sol")
var noche := Estilo.icono("luna")
var detener := Estilo.icono("pausa")
var seguir := Estilo.icono("seguir")
var juego: Node
const HORARIO := {6:"Amanecer",9:"Mañana",12:"Mediodía",16:"Tarde",18:"Atardecer",22:"Noche"}
var hora := MenuButton.new()
var pausa := Button.new()
var luces := Button.new()
var velocidades := {}

func montar(j: Node) -> void:
	juego = j
	j.interfaz.add_child(self)
	theme = Estilo.tema(true)
	add_theme_stylebox_override("panel",Estilo.panel(5,5))
	var fila := HBoxContainer.new()
	add_child(fila)
	fila.add_theme_constant_override("separation",3)
	fila.add_child(hora)
	hora.custom_minimum_size.x = 148
	hora.add_theme_color_override("icon_normal_color",Estilo.SOL)
	hora.tooltip_text = "Elegir hora del día · sólo cambia la luz y el reloj solar"
	hora.flat = false
	var menu := hora.get_popup()
	menu.add_theme_stylebox_override("panel",Estilo.panel(9,8))
	menu.add_theme_constant_override("v_separation",10)
	menu.add_theme_font_size_override("font_size",15)
	menu.add_theme_stylebox_override("hover",Estilo.caja(Estilo.TINTA,6,4))
	for h: int in HORARIO:
		menu.add_item("%02d:00    %s"%[h,HORARIO[h]],h)
	menu.add_separator()
	menu.add_item("Volver al ciclo solar",0)
	menu.id_pressed.connect(_elegir_hora)
	fila.add_child(pausa)
	pausa.tooltip_text = "Pausa o reanuda · Espacio"
	pausa.pressed.connect(_pausar)
	for factor: int in j.reloj.VELOCIDADES:
		var b := Button.new()
		b.custom_minimum_size.x = 40
		b.text = "×%d"%factor
		b.toggle_mode = true
		b.pressed.connect(_velocidad.bind(factor))
		fila.add_child(b)
		velocidades[factor] = b
	fila.add_child(luces)
	luces.icon = Estilo.icono("faros")
	luces.pressed.connect(_faros)
	luces.tooltip_text = "Faros del mundo · Automáticos, apagados o encendidos"
	for b: Button in fila.get_children():
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 34
		b.add_theme_font_size_override("font_size",14)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	resized.connect(centrar)
	get_viewport().size_changed.connect(centrar)
	actualizar()

func centrar() -> void:
	var x := (get_viewport_rect().size.x-size.x)*.5
	if juego.leyenda.visible:
		x = minf(x,juego.leyenda.position.x-size.x-8.)
	position = Vector2(maxf(8.,x),8.)

func _elegir_hora(h: int) -> void:
	if HORARIO.has(h):
		juego.reloj.fijar_hora(h)
		juego.menu.cambios = true
	juego.ciclo()

func _pausar() -> void:
	juego.pausado = not juego.pausado
	actualizar()

func _velocidad(n: int) -> void:
	juego.reloj.factor = n
	juego.pausado = false
	juego.menu.cambios = true
	actualizar()

func _faros() -> void:
	juego.modo_faros = (juego.modo_faros+1)%3
	juego.ensayo_faros = -1
	juego.menu.cambios = true
	juego.actualizar_faros()
	actualizar()

func actualizar() -> void:
	visible = not juego.lab.visible and not juego.menu.visible
	var r = juego.reloj
	hora.text = r.texto()+(" · F6" if juego.ensayo_luz else "")+"  ▾"
	hora.icon = dia if r.altura_solar()>0. else noche
	pausa.icon = seguir if juego.pausado else detener
	pausa.text = "Reanudar" if juego.pausado else ("Límite" if r.limitada else "Pausa")
	for n: int in velocidades:
		velocidades[n].set_pressed_no_signal(n==r.factor and not juego.pausado)
	luces.text = ["Sin faros","Con faros","Faros auto"][juego.modo_faros]
	reset_size()
	centrar()
