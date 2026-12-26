extends CanvasLayer

var panel := PanelContainer.new()
var datos := Label.new()
var pie := Label.new()
var acumulado: float = 0.0
var fotogramas: int = 0


func _ready() -> void:
	add_child(panel)
	panel.position = Vector2(16, 16)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color("101c26ed")
	fondo.border_color = Color("75dcbd")
	fondo.border_width_left = 3
	fondo.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", fondo)
	var columna := VBoxContainer.new()
	panel.add_child(columna)
	var titulo := Label.new()
	titulo.text = "UNSCRIPTED   /   00"
	titulo.add_theme_color_override("font_color", Color("75dcbd"))
	columna.add_child(titulo)
	datos.add_theme_font_size_override("font_size", 16)
	columna.add_child(datos)
	add_child(pie)
	pie.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pie.offset_left = 18
	pie.offset_top = -34
	pie.add_theme_font_size_override("font_size", 16)
	pie.add_theme_constant_override("outline_size", 4)
	pie.add_theme_color_override("font_outline_color", Color("101c26"))
	pie.text = "WASD  mover     Q/E  girar     Rueda  zoom     Espacio  pausa     F1  datos     F2  interfaz     F5  foto     Esc  salir"
	_actualizar(0.0)


func _process(delta: float) -> void:
	acumulado += delta
	fotogramas += 1
	if acumulado >= 0.25:
		_actualizar(acumulado / fotogramas)
		acumulado = 0
		fotogramas = 0


func _actualizar(segundos: float) -> void:
	var tam := get_viewport().get_visible_rect().size
	var fps := 1.0 / segundos if segundos > 0 else 0.0
	datos.text = "%5.1f FPS    %5.2f ms\n%d × %d   ·   %s\nRetícula  1 m   ·   %s" % [
		fps, segundos * 1000, tam.x, tam.y, RenderingServer.get_current_rendering_method(),
		"PAUSA" if get_parent().pausado else "ACTIVO"]
	pie.visible = tam.x >= pie.get_minimum_size().x + 36
