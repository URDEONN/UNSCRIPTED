extends SceneTree
## Catálogo navegable. La captura de control no depende del mapa ni de la hora solar.
const Catalogo = preload("res://ui/previews/catalogo.gd")
const Estilo = preload("res://ui/estilo_comarca.gd")
const BASE := "res://.local/captures/sprint_02b3/after/"

func _initialize() -> void:
	mostrar.call_deferred()

func mostrar() -> void:
	var args := OS.get_cmdline_user_args()
	var foto := "foto" in args
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.theme = Estilo.tema()
	panel.add_theme_stylebox_override("panel",Estilo.caja(Estilo.PINO,22,14))
	var columna := VBoxContainer.new()
	panel.add_child(columna)
	var lista := Catalogo.entradas()
	columna.add_child(Estilo.rotulo("UNSCRIPTED     /     CATÁLOGO DE CONSTRUCCIÓN     ·     %d MUESTRAS"%lista.size(),24))
	var scroll := ScrollContainer.new()
	columna.add_child(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var adaptar := func() -> void:
		grid.columns = clampi(root.size.x/185,3,8)
	adaptar.call()
	root.size_changed.connect(adaptar)
	var vias := 0
	var edificios := 0
	for k: String in lista:
		var t := Catalogo.obtener(k)
		if not t or not comprobar(t.get_image()):
			push_error("Falta transparencia o contenido en "+k)
			quit(1)
			return
		var d: Dictionary = lista[k]
		var b := Button.new()
		b.icon = t
		b.text = k.replace("_"," ").to_upper()
		b.add_theme_font_override("font",Estilo.TITULO)
		b.add_theme_font_size_override("font_size",15)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width",126)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if d.has("perfil"):
			vias += 1
			if _perfil_invalido(d) or k!=Catalogo.via(d.tipo,d.curva,d.perfil,d.inversa):
				quit(1)
				return
			b.tooltip_text = d.tipo+" · "+d.perfil+(" · Inversa" if d.inversa else "")
		else:
			edificios += 1
			if d.tipo not in Catalogo.Ciudad.MODELOS or k!=d.tipo+"_"+str(d.id):
				quit(1)
				return
			b.tooltip_text = d.tipo+" · Modelo "+str(d.id+1)
		if foto:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			b.pressed.connect(ampliar.bind(t,b.tooltip_text))
		grid.add_child(b)
	if not foto:
		return
	for i in 8:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE))
	var nombre := "repeticion" if "repetir" in args else "catalogo"
	if vias!=26 or edificios!=21 or grid.size.y>scroll.size.y or root.get_texture().get_image().save_png(BASE+nombre+".png")!=OK:
		push_error("Catálogo incompleto "+str(grid.size)+" / "+str(scroll.size))
		quit(1)
		return
	print("MINIATURAS_02B3_OK vías ",vias," edificios ",edificios)
	quit()

func _perfil_invalido(d: Dictionary) -> bool:
	return Catalogo.Ciudad.perfil_vial(d.tipo,d.perfil,d.inversa).is_empty()

func comprobar(img: Image) -> bool:
	if img.is_empty() or img.get_pixel(0,0).a>0.:
		return false
	var usado := img.get_used_rect()
	return usado.size.x>img.get_width()*.55 and usado.size.y>img.get_height()*.30

func ampliar(t: Texture2D,titulo: String) -> void:
	var ventana := AcceptDialog.new()
	root.add_child(ventana)
	ventana.title = titulo
	var imagen := TextureRect.new()
	imagen.texture = t
	imagen.custom_minimum_size = t.get_size()*1.6
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ventana.add_child(imagen)
	ventana.confirmed.connect(ventana.queue_free)
	ventana.canceled.connect(ventana.queue_free)
	ventana.popup_centered()
