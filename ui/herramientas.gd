extends RefCounted
const Estilo = preload("res://ui/estilo_comarca.gd")
const Ficha = preload("res://ui/previews/ficha.gd")
const GestorConstruccion = preload("res://world/urbanismo/herramientas/gestor_herramientas_construccion.gd")
const FORMAS := [
	"cursor",
	'<path fill="white" fill-rule="evenodd" d="M1 21L8 3H16L23 21ZM11.5 4h1v3h-1ZM11.3 9h1.4v4h-1.4ZM11 15h2v5h-2Z"/>',
	'<path fill="white" opacity=".58" d="M3 4h18v16H3z"/><g fill="white"><circle cx="3" cy="4" r="2.5"/><circle cx="21" cy="4" r="2.5"/><circle cx="3" cy="20" r="2.5"/><circle cx="21" cy="20" r="2.5"/></g>',
	'<path fill="white" fill-rule="evenodd" d="M1 11L12 2L23 11V12H21V21H3V12H1ZM9 11H11.5V14H9ZM12.5 11H15V14H12.5ZM9 15H11.5V18H9ZM12.5 15H15V18H12.5Z"/>',
	"storefront","bank",
	'<path fill="white" d="M1 19L12 8L9 5L14 1L23 10L19 15L15 11L4 22Q3 23 1 21Z"/>',
	"axe",
	'<path fill="white" fill-rule="evenodd" d="M7 2H17Q19 2 19 4V17Q19 19 17 19H13.5V22H10.5V19H7Q5 19 5 17V4Q5 2 7 2ZM12 4.5A2 2 0 1 0 12 8.5A2 2 0 1 0 12 4.5ZM12 9A2 2 0 1 0 12 13A2 2 0 1 0 12 9ZM12 13.5A2 2 0 1 0 12 17.5A2 2 0 1 0 12 13.5Z"/>',
	'<path fill="white" fill-rule="evenodd" d="M10 2H18V5H15V6H12V20H16V22H6V20H10V4H10ZM14.5 6H17.5V7.6H14.5Z"/>',
	'<path fill="white" d="M3 3H11V11H3ZM13 3H21V11H13ZM3 13H11V21H3ZM13 13H21V21H13Z"/>'
]
var auxiliar := HBoxContainer.new()
var base := PanelContainer.new()
var columna := VBoxContainer.new()
var datos := VBoxContainer.new()
var info: Button
var abrir_info := false
var editor: Node

func instalar(e: Node) -> void:
	editor = e
	e.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.add_child(columna)
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.add_theme_constant_override("separation",10)
	columna.add_child(datos)
	datos.add_child(e.estado)
	datos.add_child(e.detalle)
	datos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Label in [e.estado,e.detalle]:
		l.add_theme_stylebox_override("normal",Estilo.panel(10,5))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(e.subbarra)
	e.subbarra.alignment = BoxContainer.ALIGNMENT_CENTER
	e.subbarra.add_theme_constant_override("separation",6)
	e.subbarra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.add_child(e.panel)
	e.panel.alignment = FlowContainer.ALIGNMENT_CENTER
	e.panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.panel.sort_children.connect(_ordenar)
	# Un Control plano evita que la VBox resetee la escala de la barra.
	var envoltura := Control.new()
	envoltura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.add_child(envoltura)
	envoltura.add_child(base)
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.minimum_size_changed.connect(func() -> void: envoltura.custom_minimum_size = base.get_combined_minimum_size())
	envoltura.custom_minimum_size = base.get_combined_minimum_size()
	Estilo.cristal(base,e.juego,8,6,21,.76)
	base.add_child(e.barra)
	e.barra.add_theme_constant_override("separation",0)
	e.add_sibling(auxiliar)
	auxiliar.theme = e.theme
	auxiliar.add_theme_constant_override("separation",3)
	auxiliar.hide()
	e.visibility_changed.connect(func() -> void:
		auxiliar.visible = e.visible
		if e.visible:
			Estilo.aparecer(columna))
	for i in e.MODOS.size():
		var b: Button = e.boton(e.barra,e.MODOS[i].to_upper(),e.elegir_desde_barra.bind(i))
		Estilo.plano(b)
		b.icon = Estilo.svg(FORMAS[i],128) if FORMAS[i].begins_with("<") else load("res://ui/icons/"+FORMAS[i]+".svg")
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.focus_mode = Control.FOCUS_ALL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.accessibility_name = e.MODOS[i]
		b.add_theme_constant_override("v_separation",1)
		b.tooltip_text = ("%s · %d"%[e.MODOS[i],i+1]) if i<6 else ("Retirar obra, vía, señal o mobiliario" if i==6 else ("Talar árboles individuales o por área" if i==7 else ("%s · %s"%[e.MODOS[i],"9" if i==8 else ("0" if i==9 else "P")])))
		b.add_to_group("ayuda_ui")
		b.set_meta("pista",b.tooltip_text)
		b.draw.connect(_indicador.bind(b,i))
	for item: Array in [
		["deshacer","Deshacer · Ctrl + Z",e.juego.gestor_herramientas.deshacer],
		["rehacer","Rehacer · Ctrl + Y",e.juego.gestor_herramientas.rehacer],
		["ajuste","Ajuste magnético · G",e.alternar],
		["","Información de la ciudad y de la herramienta",_detalles],
		["","Rotar ±15° · R / Mayús + R",_rotar],["","Cancelar · Esc",e.juego.gestor_herramientas.cancelar_operacion],
		["cerrar","Cerrar construcción · B",e.abrir]]:
		var b: Button = e.boton(auxiliar,"",item[2])
		b.add_theme_font_size_override("font_size",16)
		if b.custom_minimum_size.y<38:
			b.custom_minimum_size.y = 38
		if item[0]:
			b.icon = Estilo.icono(item[0])
		else:
			b.text = item[1].get_slice(" ",0)
		b.tooltip_text = item[1]
		b.accessibility_name = item[1]
	auxiliar.get_child(2).toggle_mode = true
	auxiliar.get_child(2).set_pressed_no_signal(e.ajuste)
	info = auxiliar.get_child(3)
	info.toggle_mode = true
	actualizar()

func _indicador(b: Button,i: int) -> void:
	var w := b.size.x
	var h := b.size.y
	if i:
		b.draw_line(Vector2(0,8),Vector2(0,h-8),Color("ffffff33"),1.)
	if b.button_pressed or b.is_hovered():
		b.draw_line(Vector2(w*.20,h+2),Vector2(w*.80,h+2),Estilo.PELIGRO if i==6 else Estilo.SOL,4 if b.button_pressed else 2)

func _detalles() -> void:
	abrir_info = not abrir_info
	actualizar()

func _rotar() -> void:
	editor.giro += deg_to_rad(15.0)
	editor.cursor = Vector2.INF

func actualizar() -> void:
	var e := editor
	var usar_opciones: bool = e.automatico or e.juego.gestor_herramientas.herramienta_activa() == GestorConstruccion.VIAL
	auxiliar.get_child(2).visible = usar_opciones
	auxiliar.get_child(3).visible = usar_opciones
	auxiliar.get_child(4).visible = usar_opciones and e.modo in [2,3,4,5,8,9]
	if auxiliar.position.y!=72:
		auxiliar.set_anchors_preset(Control.PRESET_CENTER_TOP)
		auxiliar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		auxiliar.position = Vector2((e.get_viewport_rect().size.x-auxiliar.size.x)*.5,72)
	e.estado.visible = abrir_info or Time.get_ticks_msec()<e.aviso_vial_hasta
	e.detalle.visible = abrir_info or e.conversion or e.modo in [2,6,7] or e.seleccion>0 and e.modo==0 or e.inicio.is_finite() or e.propuesta.get("error","")!="" or Time.get_ticks_msec()<e.mostrar_hasta
	datos.visible = usar_opciones and (e.estado.visible or e.detalle.visible)
	e.subbarra.visible = usar_opciones and e.subbarra.get_child_count()>0
	e.panel.visible = usar_opciones and e.panel.get_child_count()>0

func adaptar() -> void:
	var w: float = editor.get_viewport_rect().size.x
	var k := clampf(w/1672.,.76,1.35)
	editor.custom_minimum_size.x = minf(980*k,w-28.)
	for b: Button in editor.barra.get_children():
		b.add_theme_constant_override("icon_max_width",roundi(54*k))
		b.add_theme_font_size_override("font_size",roundi(17*k))
		b.custom_minimum_size = Vector2(0,85*k)
	for b: Button in editor.panel.get_children():
		if b is Ficha:
			b.adaptar()
	actualizar()
	editor.reset_size.call_deferred()

func _ordenar() -> void:
	var p: HFlowContainer = editor.panel
	if editor.modo!=1 or not p.visible or p.get_child_count()<3:
		return
	# Dos filas independientes. El orden lógico conserva los tres materiales.
	var indices := [0,1,2] if editor.conversion else [0,3,1,2]
	var ancho := 0.
	var alto := 0.
	for i in indices:
		var minimo: Vector2 = p.get_child(i).get_combined_minimum_size()
		ancho += minimo.x+8
		alto = maxf(alto,minimo.y)
	var x := (p.size.x-ancho+8)*.5
	for i in indices:
		var b := p.get_child(i) as Button
		b.size = b.get_combined_minimum_size()
		b.position = Vector2(x,0)
		x += b.size.x+8
	ancho = 0.
	for i in range(indices.size(),p.get_child_count()):
		ancho += p.get_child(i).get_combined_minimum_size().x+4
	x = (p.size.x-ancho+4)*.5
	for i in range(indices.size(),p.get_child_count()):
		var b := p.get_child(i) as Button
		b.size = b.get_combined_minimum_size()
		b.position = Vector2(x,alto+8)
		x += b.size.x+4
	p.custom_minimum_size.y = alto+44
