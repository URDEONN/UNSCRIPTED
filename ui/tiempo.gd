extends PanelContainer
## El reloj también permite salir de la comparación visual de F6.
var juego: Node
var hora := Button.new()
var pausa := Button.new()
var luces := Button.new()
var velocidades := {}

func montar(j: Node) -> void:
	juego = j
	j.interfaz.add_child(self)
	add_theme_stylebox_override("panel",j.Lab.estilo())
	var fila := HBoxContainer.new()
	add_child(fila)
	fila.add_child(hora)
	hora.tooltip_text = "Volver al ciclo solar del mundo"
	hora.pressed.connect(j.ciclo)
	fila.add_child(pausa)
	pausa.tooltip_text = "Pausa o reanuda · Espacio"
	pausa.pressed.connect(_pausar)
	for factor: int in j.reloj.VELOCIDADES:
		var b := Button.new()
		b.text = "×%d"%factor
		b.toggle_mode = true
		b.pressed.connect(_velocidad.bind(factor))
		fila.add_child(b)
		velocidades[factor] = b
	fila.add_child(luces)
	luces.pressed.connect(_faros)
	luces.tooltip_text = "Faros del mundo · Automáticos, apagados o encendidos"
	for b: Button in fila.get_children():
		b.focus_mode = Control.FOCUS_NONE
		b.flat = true
		b.add_theme_font_size_override("font_size",14)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	resized.connect(centrar)
	get_viewport().size_changed.connect(centrar)
	actualizar()

func centrar() -> void:
	position = Vector2((get_viewport_rect().size.x-size.x)*.5,8)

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
	hora.text = r.texto()+(" · F6" if juego.ensayo_luz else "")
	pausa.text = "Reanudar" if juego.pausado else ("Límite" if r.limitada else "Pausa")
	for n: int in velocidades:
		velocidades[n].set_pressed_no_signal(n==r.factor and not juego.pausado)
		velocidades[n].modulate = Color("a3d8c5") if n==r.factor else Color.WHITE
	luces.text = ["Sin faros","Con faros","Faros auto"][juego.modo_faros]
	reset_size()
	centrar()
