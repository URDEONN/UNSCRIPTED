extends Node3D
## Taller vehicular interactivo para inspeccionar los 59 modelos base y variantes.
## Ejecutar con: .\tools\Iniciar-Unscripted.ps1 -Escena scenes/laboratories/TallerVehicular.tscn

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

var taller := Taller.new()
var material := ShaderMaterial.new()
var material_vidrio := ShaderMaterial.new()
var escenario := Node3D.new()
var cam := Camera3D.new()
var sol := DirectionalLight3D.new()

var op_familia := OptionButton.new()
var op_modelo := OptionButton.new()
var op_cond := OptionButton.new()
var op_llanta := OptionButton.new()
var op_lod := OptionButton.new()
var op_acc := OptionButton.new()
var op_color := OptionButton.new()
var sp_semilla := SpinBox.new()
var btn_galeria := Button.new()
var info := Label.new()

var familia_actual := "todos"
var modelo_actual := 0
var vista_actual := 0
var galeria_activa := false
var giro := -36.0
var inclinacion := 32.0
var zoom := 10.5
var arrastrando := false
var modelos_lista: Array[Dictionary] = []

const COLORES_MANUAL := [
	["Automático", null],
	["Blanco perla", Color("e4e3dc")],
	["Plata", Color("c4c8cb")],
	["Grafito", Color("4b5158")],
	["Burdeo", Color("8e3430")],
	["Azul marino", Color("2e527a")],
	["Verde bosque", Color("3b5848")],
	["Ocre", Color("b58a48")],
	["Teja", Color("9c5236")],
]

func _ready() -> void:
	material.shader = preload("res://rendering/shaders/chapa.gdshader")
	material_vidrio.shader = preload("res://rendering/shaders/vidrio_vehiculo.gdshader")
	_montar_escena()
	_montar_ui()
	_cargar_familia(0)

func _montar_escena() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("343a36")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d8dde4")
	env.environment.ambient_light_energy = .58
	add_child(env)
	sol.rotation_degrees = Vector3(-48,-36,0)
	sol.light_energy = 1.05
	sol.shadow_enabled = true
	add_child(sol)
	var suelo := MeshInstance3D.new()
	var plano := BoxMesh.new()
	plano.size = Vector3(68,.2,48)
	suelo.mesh = plano
	suelo.position.y = -.1
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("2e3033")
	ms.roughness = .92
	suelo.material_override = ms
	add_child(suelo)
	add_child(escenario)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	cam.current = true
	_actualizar_camara()

func _montar_ui() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("1f2022dc")
	st.border_color = Color("6e7175")
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel",st)
	panel.position = Vector2(16,16)
	panel.custom_minimum_size.x = 300
	capa.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",6)
	panel.add_child(col)
	var tit := Label.new()
	tit.text = "TALLER VEHICULAR · 59 MODELOS"
	tit.add_theme_color_override("font_color",Color("f5ad32"))
	tit.add_theme_font_size_override("font_size",16)
	col.add_child(tit)

	op_familia.add_item("Todas las familias")
	for f: String in Cat.FAMILIAS:
		op_familia.add_item(Cat.FAMILIA_ETIQUETAS[f])
	op_familia.item_selected.connect(_cargar_familia)
	_fila(col,"Categoría",op_familia)

	op_modelo.item_selected.connect(func(i: int) -> void:
		if i>=0 and i<modelos_lista.size():
			modelo_actual = int(modelos_lista[i].id)
			galeria_activa = false
			_regenerar()
	)
	_fila(col,"Modelo",op_modelo)

	sp_semilla.min_value = 0
	sp_semilla.max_value = 999999
	sp_semilla.step = 1
	sp_semilla.value = 1
	sp_semilla.value_changed.connect(func(_v: float) -> void: _regenerar())
	_fila(col,"Semilla",sp_semilla)

	for lbl: String in ["Nuevo","Usado","Descuidado","Desgastado"]:
		op_cond.add_item(lbl)
	op_cond.item_selected.connect(func(_i: int) -> void: _regenerar())
	_fila(col,"Condición",op_cond)

	for lbl: String in ["Auto", "Acero", "Tapacubos", "5 radios", "6 radios", "Multirradio", "Deportiva", "Comercial", "Todoterreno", "Pesado"]:
		op_llanta.add_item(lbl)
	op_llanta.item_selected.connect(func(_i: int) -> void: _regenerar())
	_fila(col,"Llantas",op_llanta)

	for lbl: String in ["LOD0 (cerca)", "LOD1 (medio)", "LOD2 (lejos)"]:
		op_lod.add_item(lbl)
	op_lod.item_selected.connect(func(_i: int) -> void: _regenerar())
	_fila(col, "Nivel LOD", op_lod)

	for lbl: String in ["Auto","Sin opcionales","Todos"]:
		op_acc.add_item(lbl)
	op_acc.item_selected.connect(func(_i: int) -> void: _regenerar())
	_fila(col,"Accesorios",op_acc)

	for item: Array in COLORES_MANUAL:
		op_color.add_item(item[0])
	op_color.item_selected.connect(func(_i: int) -> void: _regenerar())
	_fila(col,"Pintura",op_color)

	var fila_btn := HBoxContainer.new()
	col.add_child(fila_btn)
	var b_rand := Button.new()
	b_rand.text = "Azar"
	b_rand.custom_minimum_size.y = 38
	b_rand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_rand.pressed.connect(func() -> void:
		sp_semilla.value = randi_range(1,999999)
	)
	fila_btn.add_child(b_rand)
	btn_galeria.text = "Galería"
	btn_galeria.custom_minimum_size.y = 38
	btn_galeria.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_galeria.pressed.connect(func() -> void:
		galeria_activa = not galeria_activa
		_regenerar()
	)
	fila_btn.add_child(btn_galeria)

	var fila_cam := HBoxContainer.new()
	col.add_child(fila_cam)
	for entry: Array in [["50°",0],["Frente",1],["Lado",2],["Atrás",3],["3/4",4],["Cerca",5]]:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size.y = 38
		b.pressed.connect(_set_vista.bind(entry[1]))
		fila_cam.add_child(b)

	info.add_theme_font_size_override("font_size",16)
	info.add_theme_color_override("font_color",Color("e6e4dc"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(info)

func _fila(padre: Container,etiqueta: String,ctrl: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = etiqueta
	l.custom_minimum_size.x = 84
	l.add_theme_font_size_override("font_size",16)
	if ctrl is OptionButton or ctrl is SpinBox or ctrl is LineEdit:
		if ctrl.custom_minimum_size.y<38:
			ctrl.custom_minimum_size.y = 38
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(ctrl)
	padre.add_child(h)

func _cargar_familia(idx: int) -> void:
	familia_actual = "todos" if idx==0 else Cat.FAMILIAS[idx-1]
	modelos_lista = Cat.por_familia(familia_actual)
	op_modelo.clear()
	for d: Dictionary in modelos_lista:
		op_modelo.add_item("%02d · %s"%[d.id,d.nombre])
	if not modelos_lista.is_empty():
		modelo_actual = int(modelos_lista[0].id)
		_regenerar()

func _overrides() -> Dictionary:
	var o := {
		"condicion": op_cond.selected,
		"accesorios_modo": op_acc.selected,
	}
	if op_llanta.selected>0:
		o.llanta = ["auto","acero","tapacubos","cinco_radios","seis_radios","multirradio","deportiva","comercial","todoterreno","pesado"][op_llanta.selected]
	if op_color.selected>0:
		o.color = COLORES_MANUAL[op_color.selected][1]
	return o

func _regenerar() -> void:
	for n in escenario.get_children():
		n.free()
	var sem := int(sp_semilla.value)
	var ov := _overrides()
	if galeria_activa:
		var cols := maxi(2,ceili(sqrt(float(modelos_lista.size())*1.4)))
		var sep_x := 4.4
		var sep_z := 11.2 if familia_actual in ["industriales","transporte","todos"] else 7.2
		for i in modelos_lista.size():
			var d := modelos_lista[i]
			var col_i := i%cols
			var row_i := i/cols
			var n := _instancia(d.id,sem+i*13,{})
			n.position = Vector3((col_i-(cols-1)*.5)*sep_x,0,(row_i-((modelos_lista.size()-1)/cols)*.5)*sep_z)
			escenario.add_child(n)
		zoom = maxf(18.,cols*3.8)
		inclinacion = 42.
		giro = -24.
		info.text = "Galería: %d modelos (%s)\nArrastra para orbitar · Rueda zoom"%[modelos_lista.size(),familia_actual]
	else:
		var def := Cat.obtener(modelo_actual)
		var v := Var.resolver(def,sem,ov)
		var n := _instancia(modelo_actual,sem,ov)
		escenario.add_child(n)
		var tris := 0
		var m := n.mesh as ArrayMesh
		if m and m.get_surface_count()>0:
			var arr := m.surface_get_arrays(0)
			if arr[Mesh.ARRAY_INDEX]:
				tris = arr[Mesh.ARRAY_INDEX].size()/3
		var traf := "Civil ponderado" if def.trafico else "Solo taller / servicio"
		var cabecera := Cat.nombre_visible(def)
		if str(def.get("real","")).length()>0:
			cabecera += "\nFicticio: %s · %s"%[def.nombre,Cat.categoria(def)]
		info.text = "%s\nFamilia: %s · %s\nRef dev: %s\n%.2f × %.2f × %.2f m · Batalla %.2f m · %d ejes\nTriángulos: %d · Superficies: %d · LOD%d\nCondición: %s · Llanta: %s · Patente: %s\nTráfico: %s · Caché: %d"%[
			cabecera,def.familia,def.uso,def.ref,
			def.largo,def.w*2.,def.techo,def.batalla,def.ejes,
			tris,m.get_surface_count(),op_lod.selected,
			Var.etiqueta_condicion(v.condicion),v.llanta,v.matricula_texto,traf,Taller.tamano_cache()
		]
	_actualizar_camara()

func _instancia(id: int,sem: int,ov: Dictionary) -> MeshInstance3D:
	var def := Cat.obtener(id)
	var v := Var.resolver(def,sem,ov)
	var lod := op_lod.selected
	var n := MeshInstance3D.new()
	n.mesh = taller.modelo(id,sem,ov,lod)
	n.material_override = material
	n.set_instance_shader_parameter("usar_tinte", 1.0 if v.usar_tinte else 0.0)
	n.set_instance_shader_parameter("tinte_chapa", v.pintura)
	n.set_instance_shader_parameter("desgaste", float(v.desgaste))
	n.set_instance_shader_parameter("acabado", float(v.acabado))
	n.set_instance_shader_parameter("polarizado", float(v.polarizado))
	n.set_instance_shader_parameter("matricula_seed", float(v.matricula_seed))
	if lod == 0:
		var crist := taller.malla_cristal(id, sem, ov)
		if crist != null:
			var cg := MeshInstance3D.new()
			cg.mesh = crist
			cg.material_override = material_vidrio
			cg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cg.set_instance_shader_parameter("polarizado", float(v.polarizado))
			n.add_child(cg)
	return n

func _set_vista(idx: int) -> void:
	vista_actual = idx
	match idx:
		0: # Cámara habitual del juego (50°)
			giro = 0.; inclinacion = 50.; zoom = 14. if not galeria_activa else zoom
		1: # Frente
			giro = 0.; inclinacion = 8.; zoom = 6.5
		2: # Lateral
			giro = 90.; inclinacion = 6.; zoom = 9.0
		3: # Trasera
			giro = 180.; inclinacion = 10.; zoom = 6.5
		4: # Tres cuartos
			giro = -36.; inclinacion = 26.; zoom = 8.5
		5: # Cercana
			giro = -28.; inclinacion = 20.; zoom = 4.6
	_actualizar_camara()

func _actualizar_camara() -> void:
	var a := deg_to_rad(inclinacion)
	var g := deg_to_rad(giro)
	var dist := 34.
	var pos := Vector3(sin(g)*cos(a)*dist,sin(a)*dist+1.0,-cos(g)*cos(a)*dist)
	cam.size = zoom
	cam.look_at_from_position(pos,Vector3(0,1.0,0))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			arrastrando = e.pressed
		elif e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(3.0,zoom*.88); _actualizar_camara()
		elif e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(68.0,zoom*1.14); _actualizar_camara()
	elif e is InputEventMouseMotion and arrastrando:
		giro += e.relative.x*.45
		inclinacion = clampf(inclinacion+e.relative.y*.35,4.,85.)
		_actualizar_camara()
