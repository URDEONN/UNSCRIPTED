extends Button
const Estilo = preload("res://ui/estilo_comarca.gd")
var imagen := TextureRect.new()
var titulo := Estilo.rotulo("",19)
var clave := ""
var ajustes = null
var descripcion := ""

func preparar(recurso: Texture2D,rotulo: String,id: String) -> void:
	clave = id
	accessibility_name = rotulo
	toggle_mode = true
	text = ""
	add_theme_constant_override("icon_max_width",1)
	Estilo.plano(self)
	for estado: String in ["normal","hover","pressed","hover_pressed","focus"]:
		add_theme_color_override("icon_"+estado+"_color",Color.TRANSPARENT)
	add_child(imagen)
	imagen.mouse_filter = MOUSE_FILTER_IGNORE
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cambiar_textura(recurso)
	imagen.material = ShaderMaterial.new()
	imagen.material.shader = preload("res://rendering/shaders/miniatura.gdshader")
	add_child(titulo)
	titulo.text = rotulo.to_upper()
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titulo.add_theme_stylebox_override("normal",Estilo.panel(12,3,12))
	mouse_entered.connect(_sobre.bind(true))
	mouse_exited.connect(_sobre.bind(false))
	resized.connect(ajustar)
	adaptar()
	Estilo.aparecer(self)

func cambiar_textura(recurso: Texture2D) -> void:
	icon = recurso
	imagen.texture = recurso

func adaptar() -> void:
	var k := clampf(get_viewport_rect().size.x/1672.,.69,1.35)
	var m: float = ajustes.miniaturas*.01 if ajustes else 1.
	custom_minimum_size = Vector2(186,176)*k*m
	titulo.add_theme_font_size_override("font_size",maxi(12,roundi((13 if titulo.text.length()>10 else 16)*k)))
	ajustar.call_deferred()

func ajustar() -> void:
	var fuente := titulo.get_theme_font("font")
	var tam_f := titulo.get_theme_font_size("font_size")
	var ancho_txt := fuente.get_string_size(titulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_f).x + 28.0
	var ancho_ok := clampf(ancho_txt, size.x * 0.62, maxf(1., size.x - 4.))
	titulo.size = Vector2(ancho_ok, titulo.get_combined_minimum_size().y)
	titulo.position = Vector2((size.x-titulo.size.x)*.5,size.y-titulo.size.y)
	imagen.size = Vector2(size.x,titulo.position.y)
	imagen.pivot_offset = imagen.size*.5

func _sobre(activa: bool) -> void:
	Estilo.animacion(imagen,"scale",Vector2.ONE*(1.065 if activa else 1.),.11)
	imagen.material.set_shader_parameter("sobre",activa)

func marcar(activa: bool) -> void:
	set_pressed_no_signal(activa)
	imagen.material.set_shader_parameter("activa",activa)
	titulo.add_theme_color_override("font_color",Estilo.SOL if activa else Estilo.PAPEL)
