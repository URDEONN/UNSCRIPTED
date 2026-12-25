extends RefCounted
## Tema y variantes de controles. Los ajustes son locales al cliente.
const PAPEL := Color("f3ebd5")
const NIEBLA := Color("c0bfbb")
const PINO := Color("171819")
const SOL := Color("ffb52e")
const SALVIA := SOL
const TINTA := Color("353638")
const BORDE := Color("77797c")
const PELIGRO := Color("ed9986")
const TEXTO := preload("res://ui/fonts/InterVariable.ttf")
const TITULO := preload("res://ui/fonts/BarlowCondensed-SemiBold.ttf")
const LOGO := preload("res://ui/fonts/BebasNeue-Regular.ttf")
static var animar := true
static var contraste := false
static var ayuda := true
static var vidrio := 2
static var iconos := {}
## Tamaños mínimos en píxeles físicos tras todo el escalado de interfaz.
const MIN_FUENTE := 13.
const MIN_BOTON := 32.

static func caja(fondo: Color,x: int,y: int,radio := 6) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = fondo
	c.content_margin_left = x
	c.content_margin_right = x
	c.content_margin_top = y
	c.content_margin_bottom = y
	c.set_corner_radius_all(radio)
	return c

static func panel(x: int,y: int,radio := 14) -> StyleBoxFlat:
	var c := caja(Color("202123ed"),x,y,radio)
	c.set_border_width_all(1)
	c.border_color = Color("797a7ab0")
	c.border_width_top = 2
	c.shadow_color = Color("07070875")
	c.shadow_size = 7
	c.shadow_offset = Vector2(0,4)
	return c

static func cristal(p: PanelContainer,j: Node,x: int,y: int,radio := 14,opacidad := .8) -> void:
	var caja_panel := panel(x,y,radio)
	p.add_theme_stylebox_override("panel",caja_panel)
	p.mouse_force_pass_scroll_events = false
	var fondo := Control.new()
	fondo.name = "Vidrio"
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.set_as_top_level(false)
	fondo.show_behind_parent = true
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://rendering/shaders/vidrio.gdshader")
	mat.set_shader_parameter("mundo",j.mundo.get_texture())
	mat.set_shader_parameter("radio",float(radio))
	fondo.material = mat
	p.add_child(fondo)
	fondo.add_to_group("vidrios")
	# PanelContainer asigna a sus hijos el rectángulo interior. Este fondo se
	# dibuja fuera de ese flujo usando la señal draw del propio control.
	fondo.draw.connect(func() -> void:
		if fondo.visible:
			fondo.draw_texture_rect(j.mundo.get_texture(),Rect2(-fondo.position,p.size),false))
	var actualizar := func() -> void:
		mat.set_shader_parameter("medida",p.size)
		fondo.queue_redraw()
	p.resized.connect(actualizar)
	fondo.set_meta("opacidad",opacidad)
	actualizar.call()
	refrescar(fondo)

static func refrescar(fondo: Control) -> void:
	var nivel := 0 if contraste else vidrio
	var c: StyleBoxFlat = fondo.get_parent().get_theme_stylebox("panel")
	c.bg_color = Color(Color("202123"),1. if nivel==0 else fondo.get_meta("opacidad"))
	c.border_color = PAPEL if contraste else Color("898989b0")
	fondo.material.set_shader_parameter("nivel",nivel)
	fondo.visible = nivel>0

static func tema(compacto := false) -> Theme:
	var t := Theme.new()
	t.default_font = TEXTO
	t.default_font_size = 14 if compacto else 16
	var x := 8 if compacto else 13
	var y := 6 if compacto else 8
	var estados := {
		"normal":[Color("353638eb"),PAPEL],
		"hover":[Color("4a443a"),SOL],
		"pressed":[SOL,PINO],
		"hover_pressed":[Color("ffc760"),PINO],
		"disabled":[Color("292a2c"),Color("969592")]
	}
	for tipo: String in ["Button","MenuButton","OptionButton"]:
		for clave: String in estados:
			var estado: Array = estados[clave]
			var sufijo := "" if clave=="normal" else "_"+clave
			t.set_stylebox(clave,tipo,caja(estado[0],x,y,7))
			t.set_color("font"+sufijo+"_color",tipo,estado[1])
			t.set_color("icon_"+clave+"_color",tipo,estado[1])
		t.set_constant("h_separation",tipo,8)
	t.set_type_variation("Accion","Button")
	t.set_stylebox("normal","Accion",caja(SOL,13,7))
	t.set_stylebox("hover","Accion",caja(Color("ffcb72"),13,7))
	for k: String in ["font_color","font_focus_color","font_hover_color","icon_normal_color","icon_hover_color"]:
		t.set_color(k,"Accion",PINO)
	t.set_color("font_color","Label",PAPEL)
	var campo := caja(Color("161719"),10,7)
	campo.set_border_width_all(1)
	campo.border_color = BORDE
	for clase: String in ["LineEdit","ItemList"]:
		t.set_stylebox("normal",clase,campo)
		t.set_color("font_color",clase,PAPEL)
	for clave: String in ["selected","selected_focus","hovered","hovered_selected","hovered_selected_focus"]:
		t.set_stylebox(clave,"ItemList",caja(Color("674a21"),6,4))
	var foco := campo.duplicate() as StyleBoxFlat
	foco.draw_center = false
	foco.border_color = SOL
	for tipo: String in ["LineEdit","Button","ItemList","OptionButton","MenuButton","CheckButton"]:
		t.set_stylebox("focus",tipo,foco)
	t.set_color("caret_color","LineEdit",SOL)
	t.set_color("font_placeholder_color","LineEdit",NIEBLA)
	t.set_stylebox("panel","TooltipPanel",panel(12,8,8))
	t.set_font_size("font_size","TooltipLabel",14)
	t.set_color("font_color","TooltipLabel",PAPEL)
	t.set_stylebox("panel","PopupMenu",panel(10,8))
	t.set_stylebox("hover","PopupMenu",caja(Color("604525"),6,4))
	t.set_constant("v_separation","PopupMenu",10)
	t.set_stylebox("slider","HSlider",caja(BORDE,0,2,3))
	for k: String in ["grabber_area","grabber_area_highlight"]:
		t.set_stylebox(k,"HSlider",caja(SOL,0,2,3))
	for k: String in ["grabber","grabber_highlight"]:
		t.set_icon(k,"HSlider",svg('<circle cx="12" cy="12" r="10" fill="#f3ebd5" stroke="white" stroke-width="2"/>',20))
	t.set_stylebox("scroll","VScrollBar",caja(Color("15161766"),3,0,4))
	t.set_stylebox("grabber","VScrollBar",caja(Color("797a7ab8"),3,0,4))
	t.set_stylebox("grabber_highlight","VScrollBar",caja(SOL,3,0,4))
	t.set_stylebox("grabber_pressed","VScrollBar",caja(PAPEL,3,0,4))
	return t

static func principal(b: Button) -> void:
	b.theme_type_variation = "Accion"

static func plano(b: Button,tam := 19) -> void:
	b.add_theme_font_override("font",TITULO)
	b.add_theme_font_size_override("font_size",tam)
	for k: String in ["normal","pressed","hover","hover_pressed","disabled"]:
		b.add_theme_stylebox_override(k,caja(Color.TRANSPARENT,6,2))
	for k: String in ["hover","pressed","hover_pressed","focus"]:
		b.add_theme_color_override("font_"+k+"_color",SOL)
		b.add_theme_color_override("icon_"+k+"_color",SOL)

static func rotulo(s: String,tam := 18) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font",TITULO)
	l.add_theme_font_size_override("font_size",tam)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func animacion(c: Control,prop: String,valor: Variant,duracion: float,original: Variant=null) -> void:
	var llave := "tween_"+prop.replace(":","_")
	if c.has_meta(llave):
		var previo: Tween = c.get_meta(llave)
		if previo and previo.is_valid():
			previo.kill()
	if not animar or not c.is_inside_tree():
		c.set_indexed(prop,valor)
		return
	var t := c.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	c.set_meta(llave,t)
	var a := t.tween_property(c,prop,valor,duracion)
	if original!=null:
		a.from(original)

static func aparecer(c: Control) -> void:
	animacion(c,"modulate:a",1.,.16,0.)

static func svg(contenido: String,tam: int) -> ImageTexture:
	var im := Image.new()
	var s := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24">%s</svg>'
	if im.load_svg_from_string(s%[tam,tam,contenido])!=OK:
		push_error("Icono inválido")
	return ImageTexture.create_from_image(im)

static func icono(clave: String,tam := 20) -> Texture2D:
	var id := clave+str(tam)
	if not iconos.has(id):
		var trazos := {
			"ultima":"M4 10A8 8 0 1 1 5 17M3 5V11H9M12 7V12L15 14",
			"faros":"M12 5C24 5 24 19 12 19ZM3 7L8 6M3 13L8 12M3 19L8 18",
			"deshacer":"M9 5L3 11 9 17M4 11H15Q21 11 21 19",
			"rehacer":"M15 5L21 11 15 17M20 11H9Q3 11 3 19",
			"ajuste":"M4 4H9V14Q12 19 15 14V4H20V14A8 8 0 0 1 4 14ZM4 9H9M15 9H20"
		}
		if trazos.has(clave):
			iconos[id] = svg('<path fill="none" stroke="white" stroke-linejoin="round" stroke-linecap="round" stroke-width="2" d="%s"/>'%trazos[clave],tam)
		else:
			var textura: Texture2D = load("res://ui/icons/"+clave+".svg")
			var im := textura.get_image()
			im.resize(tam,tam,Image.INTERPOLATE_LANCZOS)
			iconos[id] = ImageTexture.create_from_image(im)
	return iconos[id]
