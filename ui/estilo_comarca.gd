extends RefCounted
## Paleta, estados de entrada y pictogramas del juego. Sin recursos externos.
const PAPEL := Color("f4f1df")
const NIEBLA := Color("bbcdc0")
const PINO := Color("13241f")
const SALVIA := Color("b8dbb5")
const SOL := Color("f4c682")
const TINTA := Color("2a4039")
const BORDE := Color("51695b")

static func caja(fondo: Color,x: int,y: int,radio := 6) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = fondo
	c.content_margin_left = x
	c.content_margin_right = x
	c.content_margin_top = y
	c.content_margin_bottom = y
	c.set_corner_radius_all(radio)
	return c

static func panel(x: int,y: int) -> StyleBoxFlat:
	var c := caja(Color("12221ef7"),x,y,11)
	c.set_border_width_all(1)
	c.border_color = BORDE
	c.shadow_color = Color("07120e70")
	c.shadow_size = 6
	c.shadow_offset = Vector2(0,3)
	return c

static func tema(compacto := false) -> Theme:
	var t := Theme.new()
	t.default_font_size = 14 if compacto else 16
	var x := 8 if compacto else 13
	var y := 6 if compacto else 7
	var estados := {
		"normal":[Color("233730"),PAPEL],
		"hover":[Color("39564a"),Color.WHITE],
		"pressed":[SALVIA,PINO],
		"hover_pressed":[Color("d1ebca"),PINO],
		"disabled":[Color("1c2d27"),Color("90a097")]
	}
	for clave: String in estados:
		var estado: Array = estados[clave]
		var sufijo := "" if clave=="normal" else "_"+clave
		t.set_stylebox(clave,"Button",caja(estado[0],x,y))
		t.set_color("font"+sufijo+"_color","Button",estado[1])
		t.set_color("icon_"+clave+"_color","Button",estado[1] if clave.ends_with("pressed") else Color.WHITE)
	t.set_constant("h_separation","Button",6 if compacto else 10)
	t.set_color("font_color","Label",PAPEL)
	var campo := caja(Color("0b1915"),10,7)
	campo.set_border_width_all(1)
	campo.border_color = BORDE
	t.set_stylebox("normal","LineEdit",campo)
	t.set_stylebox("normal","ItemList",campo)
	t.set_stylebox("selected","ItemList",caja(Color("3e6054"),6,4))
	t.set_stylebox("selected_focus","ItemList",t.get_stylebox("selected","ItemList"))
	var foco := campo.duplicate() as StyleBoxFlat
	foco.draw_center = false
	foco.border_color = SOL
	for tipo: String in ["LineEdit","Button","ItemList"]:
		t.set_stylebox("focus",tipo,foco)
	t.set_color("caret_color","LineEdit",SOL)
	t.set_color("font_placeholder_color","LineEdit",Color("a9bcae"))
	return t

static func principal(b: Button) -> void:
	b.add_theme_stylebox_override("normal",caja(SALVIA,13,7))
	b.add_theme_stylebox_override("hover",caja(Color("d4ebc6"),13,7))
	for estado: String in ["","_hover"]:
		b.add_theme_color_override("font"+estado+"_color",PINO)
	b.add_theme_color_override("font_focus_color",PINO)
	b.add_theme_color_override("icon_focus_color",PINO)
	b.add_theme_color_override("icon_normal_color",PINO)
	b.add_theme_color_override("icon_hover_color",PINO)

# Trazos originales en una retícula de 24 unidades.
const FORMAS := {
	"seguir":"M7 4L20 12 7 20Z",
	"pausa":"M8 5V19M16 5V19",
	"guardar":"M4 4H16L20 8V20H4ZM8 4V10H15V4M8 20V14H16V20",
	"copia":"M15 8V3H3V16H7M8 8H21V21H8ZM11 14H18M14.5 11V18",
	"cargar":"M3 18V5H10L13 8H20V11M3 19L7 11H22L18 19Z",
	"ultima":"M4 10A8 8 0 1 1 5 17M3 5V11H9M12 7V12L15 14",
	"nuevo":"M2 19L9 6 14 15 17 11 22 19ZM18 2V8M15 5H21",
	"ajustes":"M3 7H8M12 7H21M3 17H13M17 17H21M8 4V10H12V4ZM13 14V20H17V14Z",
	"salir":"M11 4H4V20H11M9 12H21M16 7L21 12 16 17",
	"sol":"M7 12A5 5 0 1 0 17 12A5 5 0 1 0 7 12M12 2V4M12 20V22M2 12H4M20 12H22M5 5L6 6M18 18L19 19M5 19L6 18M18 6L19 5",
	"luna":"M19 16A9 9 0 0 1 9 4A9 9 0 1 0 19 16ZM16 4V10M13 7H19",
	"faros":"M12 5C24 5 24 19 12 19ZM3 7L8 6M3 13L8 12M3 19L8 18",
	"deshacer":"M9 5L3 11 9 17M4 11H15Q21 11 21 19",
	"rehacer":"M15 5L21 11 15 17M20 11H9Q3 11 3 19",
	"cerrar":"M6 6L18 18M6 18L18 6",
	"ajuste":"M4 4H9V14Q12 19 15 14V4H20V14A8 8 0 0 1 4 14ZM4 9H9M15 9H20"
}

static func icono(clave: String) -> ImageTexture:
	var im := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24"><path fill="none" stroke="white" stroke-linejoin="round" stroke-linecap="round" stroke-width="2" d="%s"/></svg>'
	if im.load_svg_from_string(svg%FORMAS[clave])!=OK:
		push_error("Icono inválido "+clave)
		return null
	return ImageTexture.create_from_image(im)
