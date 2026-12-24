extends Control
const Estilo = preload("res://ui/estilo_comarca.gd")
var imagen := TextureRect.new()
var marca := Label.new()
var meta := Estilo.rotulo("",24)

func montar(j: Node) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(imagen)
	imagen.mouse_filter = MOUSE_FILTER_IGNORE
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_SCALE
	imagen.texture = j.mundo.get_texture()
	imagen.material = ShaderMaterial.new()
	imagen.material.shader = preload("res://rendering/shaders/portada.gdshader")
	actualizar(j)
	add_child(marca)
	marca.text = "UNSCRIPTED"
	marca.clip_text = true
	meta.clip_text = true
	marca.mouse_filter = MOUSE_FILTER_IGNORE
	marca.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marca.add_theme_font_override("font",Estilo.LOGO)
	marca.add_theme_color_override("font_color",Color.WHITE)
	marca.add_theme_color_override("font_shadow_color",Color("000000ce"))
	marca.add_theme_constant_override("shadow_offset_y",4)
	marca.add_theme_constant_override("shadow_outline_size",6)
	add_child(meta)

	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta.add_theme_color_override("font_color",Color("f2f2f2"))
	resized.connect(ajustar)

func actualizar(j: Node) -> void:
	imagen.material.set_shader_parameter("exposicion",2.55 if j.sol.light_energy<.25 else 1.05)
	meta.text = "SEMILLA %d    ·    %s"%[j.semilla,j.reloj.texto().to_upper().replace("   ","    ·    ")]

func ajustar() -> void:
	imagen.size = Vector2(size.x,size.y*.75)
	marca.add_theme_font_size_override("font_size",floori(size.x*.221))
	marca.size = Vector2(size.x,size.y*.44)
	marca.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marca.position = Vector2(0,size.y*.019)
	meta.add_theme_font_size_override("font_size",floori(size.x*.052))
	meta.size = Vector2(size.x,0)
	meta.position = Vector2(0,size.y*.765)
	queue_redraw()

func _draw() -> void:
	draw_line(Vector2(24,size.y-9),Vector2(size.x-24,size.y-9),Color("8a8a89bf"),2.)
