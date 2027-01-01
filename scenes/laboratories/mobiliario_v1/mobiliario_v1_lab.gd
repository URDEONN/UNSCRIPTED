extends Node3D
## Laboratorio visual de Mobiliario V1 (Sprint 03E).
## Escena: res://scenes/laboratories/mobiliario_v1/MobiliarioLab.tscn
##
## Controles:
##   Arrastrar ratón     orbitar cámara
##   Rueda               zoom
##   Q / E               rotar objeto
##   1 frontal · 2 lateral · 3 posterior · 5 superior · 4 isométrica
##   V                   ciclar LOD 0/1/2
##   N                   ciclar variante de color
##   A                   mostrar/ocultar anclajes
##   X                   mostrar/ocultar colisiones
##   D                   mostrar/ocultar dimensiones/huella
##   H                   alternar Humano V1.1 de escala
##   I                   ocultar interfaz
##   F12                 captura PNG
## Args headless: --capturar <dir> --modelo <id> --lod <n> --variante <n>
##                --vista <frontal|lateral|posterior|superior|iso> --humano

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")
const HUMANO_ESCENA = "res://rendering/humanos_v1/humano_v1.tscn"

var _catalogo = CATALOGO.new()
var _mueble: Node3D = null
var _humano: Node3D = null
var _id: StringName = &"silla_01"
var _variante := 0
var _lod := 0
var _yaw := 0.0
var _pitch := deg_to_rad(38.0)
var _dist := 2.2
var _mostrar_anclajes := true
var _mostrar_colisiones := false
var _mostrar_dims := true
var _con_humano := false
var _ui_oculta := false

var _cam: Camera3D
var _etiqueta: Label
var _sel_categoria: OptionButton
var _sel_modelo: OptionButton
var _sel_variante: OptionButton
var _capa: CanvasLayer
var _marcadores: Array = []


func _ready() -> void:
	_setup_escena()
	_setup_ui()
	_reconstruir()
	var args := OS.get_cmdline_user_args()
	if args.has("--capturar"):
		var idx := args.find("--capturar")
		var out: String = args[idx + 1] if idx + 1 < args.size() else "captures/03e_mobiliario/lab"
		_aplicar_args(args)
		_capturar.call_deferred(out)


func _aplicar_args(args: PackedStringArray) -> void:
	var i := 0
	while i < args.size():
		match args[i]:
			"--modelo":
				if i + 1 < args.size():
					_id = StringName(args[i + 1])
			"--lod":
				if i + 1 < args.size():
					_lod = clampi(int(args[i + 1]), 0, 2)
			"--variante":
				if i + 1 < args.size():
					_variante = int(args[i + 1])
			"--humano":
				_con_humano = true
			"--vista":
				if i + 1 < args.size():
					_aplicar_vista(String(args[i + 1]))
		i += 1
	_reconstruir()


func _setup_escena() -> void:
	var suelo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(60, 0.2, 60)
	suelo.mesh = bm
	suelo.position = Vector3(0, -0.1, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("8a9478")
	sm.roughness = 1.0
	suelo.material_override = sm
	suelo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(suelo)
	# Cuadrícula de 1 m para escala.
	for i in range(-5, 6):
		var linea := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.02, 0.005, 10.0)
		linea.mesh = lb
		linea.position = Vector3(i, 0.005, 0)
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("a8b094") if i != 0 else Color("c8b090")
		lm.roughness = 1.0
		linea.material_override = lm
		linea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(linea)
		var linea2 := MeshInstance3D.new()
		linea2.mesh = lb
		linea2.rotation.y = PI * 0.5
		linea2.position = Vector3(0, 0.005, i)
		linea2.material_override = lm
		linea2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(linea2)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-52, -32, 0)
	sol.light_energy = 1.15
	sol.shadow_enabled = false
	add_child(sol)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("a8bdd8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("bcc6d4")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	_cam = Camera3D.new()
	_cam.far = 200.0
	add_child(_cam)
	_cam.current = true
	_aplicar_camara()


func _setup_ui() -> void:
	_capa = CanvasLayer.new()
	add_child(_capa)
	var panel := PanelContainer.new()
	panel.position = Vector2(10, 10)
	panel.custom_minimum_size = Vector2(250, 0)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(250, 560)
	panel.add_child(scroll)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(vbox)
	var titulo := Label.new()
	titulo.text = "MOBILIARIO V1 · laboratorio"
	titulo.add_theme_font_size_override("font_size", 16)
	vbox.add_child(titulo)
	_etiqueta = Label.new()
	_etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta.custom_minimum_size = Vector2(230, 0)
	vbox.add_child(_etiqueta)
	# Categoría.
	vbox.add_child(_lbl("Categoría"))
	_sel_categoria = OptionButton.new()
	for cat in _categorias():
		_sel_categoria.add_item(cat)
	_sel_categoria.item_selected.connect(_al_cambiar_categoria)
	vbox.add_child(_sel_categoria)
	# Modelo.
	vbox.add_child(_lbl("Modelo"))
	_sel_modelo = OptionButton.new()
	_sel_modelo.custom_minimum_size = Vector2(230, 0)
	_sel_modelo.item_selected.connect(_al_cambiar_modelo)
	vbox.add_child(_sel_modelo)
	# Variante.
	vbox.add_child(_lbl("Variante"))
	_sel_variante = OptionButton.new()
	_sel_variante.item_selected.connect(_al_cambiar_variante)
	vbox.add_child(_sel_variante)
	# Botones de vista.
	var fila_v := HBoxContainer.new()
	for par in [["Frontal", "frontal"], ["Lateral", "lateral"], ["Post.", "posterior"], ["Sup.", "superior"], ["Iso", "iso"]]:
		var b := Button.new()
		b.text = par[0]
		b.pressed.connect(_aplicar_vista.bind(par[1]))
		fila_v.add_child(b)
	vbox.add_child(fila_v)
	var fila2 := HBoxContainer.new()
	for par in [["LOD (V)", _alternar_lod], ["Humano (H)", _alternar_humano], ["Anclajes (A)", _alternar_anclajes], ["Colis. (X)", _alternar_colisiones], ["Dims (D)", _alternar_dims], ["UI (I)", _alternar_ui]]:
		var b := Button.new()
		b.text = par[0]
		b.pressed.connect(par[1])
		fila2.add_child(b)
	vbox.add_child(fila2)
	_capa.add_child(panel)
	_rellenar_selectores()


func _lbl(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 11)
	return l


func _categorias() -> Array[String]:
	var cats: Array[String] = []
	for id in _catalogo.listar():
		var c: String = String(_catalogo.descriptor(id).get("categoria", ""))
		if not cats.has(c):
			cats.append(c)
	cats.sort()
	return cats


func _ids_de_categoria(cat: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in _catalogo.listar():
		if String(_catalogo.descriptor(id).get("categoria", "")) == cat:
			out.append(id)
	return out


func _rellenar_selectores() -> void:
	_sel_categoria.clear()
	var cats := _categorias()
	for c in cats:
		_sel_categoria.add_item(c)
	_al_cambiar_categoria(0)


func _al_cambiar_categoria(idx: int) -> void:
	var cat := _sel_categoria.get_item_text(idx)
	var ids := _ids_de_categoria(cat)
	_sel_modelo.clear()
	for id in ids:
		_sel_modelo.add_item(str(id))
	if ids.size() > 0 and not ids.has(_id):
		_id = ids[0]
	var sel := ids.find(_id)
	if sel >= 0:
		_sel_modelo.select(sel)
	_al_cambiar_modelo(sel if sel >= 0 else 0)


func _al_cambiar_modelo(idx: int) -> void:
	var ids := _ids_de_categoria(_sel_categoria.get_item_text(_sel_categoria.selected))
	if idx >= 0 and idx < ids.size():
		_id = ids[idx]
	_reconstruir()


func _al_cambiar_variante(idx: int) -> void:
	_variante = idx
	_reconstruir()


func _aplicar_vista(v: String) -> void:
	match v:
		"frontal":
			_yaw = 0.0; _pitch = deg_to_rad(12.0); _dist = maxf(_dist, 1.6)
		"lateral":
			_yaw = PI * 0.5; _pitch = deg_to_rad(12.0); _dist = maxf(_dist, 1.8)
		"posterior":
			_yaw = PI; _pitch = deg_to_rad(12.0); _dist = maxf(_dist, 1.6)
		"superior":
			_yaw = 0.0; _pitch = deg_to_rad(80.0); _dist = maxf(_dist, 2.2)
		"iso":
			_yaw = PI * 0.25; _pitch = deg_to_rad(38.0); _dist = maxf(_dist, 2.4)
	_aplicar_camara()


func _aplicar_camara() -> void:
	var d: Vector3 = _catalogo.descriptor(_id).get("dimensiones_m", Vector3.ONE)
	var radio: float = maxf(d.x, maxf(d.y, d.z)) * 0.5
	radio = clampf(radio, 0.4, 3.0)
	var objetivo_dist := clampf(_dist, radio * 1.1, 12.0)
	var off := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * objetivo_dist
	_cam.position = off + Vector3(0, d.y * 0.45, 0)
	_cam.look_at(Vector3(0, d.y * 0.45, 0), Vector3.UP)


func _reconstruir() -> void:
	if _mueble != null and is_instance_valid(_mueble):
		_mueble.queue_free()
		_mueble = null
	_mueble = _catalogo.construir(_id, _variante, _lod)
	add_child(_mueble)
	# Variantes disponibles.
	_sel_variante.clear()
	var nv := int(_catalogo.descriptor(_id).get("variantes", 1))
	for i in nv:
		_sel_variante.add_item("V%d" % i)
	if nv > 0:
		_sel_variante.select(clampi(_variante, 0, nv - 1))
	_actualizar_humano()
	_actualizar_overlay()
	_actualizar_etiqueta()


func _actualizar_humano() -> void:
	var quiere := _con_humano or OS.get_cmdline_user_args().has("--humano")
	if quiere and _humano == null:
		var escena: PackedScene = load(HUMANO_ESCENA)
		if escena != null:
			_humano = escena.instantiate()
			_humano.configurar({"id": 99, "semilla": 1234, "arquetipo": "H01"})
			# Junto al mueble, a su derecha, para comparar escala.
			var d: Vector3 = _catalogo.descriptor(_id).get("dimensiones_m", Vector3.ONE)
			_humano.position = Vector3(d.x * 0.5 + 0.6, 0, 0)
			_humano.rotation.y = -PI * 0.5
			add_child(_humano)
	elif not quiere and _humano != null and is_instance_valid(_humano):
		_humano.queue_free()
		_humano = null


func _overlay_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = false
	return m


func _actualizar_overlay() -> void:
	for m in _marcadores:
		if is_instance_valid(m):
			m.queue_free()
	_marcadores.clear()
	if _mueble == null:
		return
	var desc: Dictionary = _catalogo.descriptor(_id)
	# Anclajes: esferas pequeñas + nombre.
	if _mostrar_anclajes:
		for an in desc.get("anclajes", {}).keys():
			var mk := _mueble.find_child("anclaje_" + str(an), true, false)
			if mk == null:
				continue
			var es := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.03
			sm.height = 0.06
			es.mesh = sm
			var mat := _overlay_material()
			mat.albedo_color = Color("ffd24a")
			es.material_override = mat
			mk.add_child(es)
			var lb := Label3D.new()
			lb.text = str(an)
			lb.font_size = 48
			lb.pixel_size = 0.004
			lb.modulate = Color("ffd24a")
			lb.outline_size = 8
			lb.outline_modulate = Color(0, 0, 0, 0.8)
			lb.position = Vector3(0, 0.08, 0)
			mk.add_child(lb)
	# Colisiones: cajas wireframe aproximadas (usamos BoxMesh semitransparente).
	if _mostrar_colisiones:
		for col in desc.get("colisiones", []):
			var cs := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = col.get("tam", Vector3.ONE)
			cs.mesh = bm
			var mat := _overlay_material()
			mat.albedo_color = Color(1, 0.3, 0.3, 0.35)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cs.material_override = mat
			cs.transform = col.get("transform", Transform3D.IDENTITY)
			_mueble.add_child(cs)
			_marcadores.append(cs)
	# Dimensiones: línea de huella en el suelo.
	if _mostrar_dims:
		var huella: Vector2 = desc.get("huella_xz", Vector2.ONE)
		var linea := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(huella.x, 0.01, huella.y)
		linea.mesh = bm
		var mat := _overlay_material()
		mat.albedo_color = Color(0.2, 0.6, 1.0, 0.25)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		linea.material_override = mat
		linea.position = Vector3(0, 0.012, 0)
		_mueble.add_child(linea)
		_marcadores.append(linea)


func _actualizar_etiqueta() -> void:
	var desc: Dictionary = _catalogo.descriptor(_id)
	var d: Vector3 = desc.get("dimensiones_m", Vector3.ONE)
	var tris := int(desc.get("tris", -1)) if _mueble != null and _mueble.has_meta("descriptor") else -1
	var meta: Dictionary = _mueble.get_meta("descriptor", {}) if _mueble != null else {}
	tris = int(meta.get("tris", tris))
	_etiqueta.text = "%s · %s\nDim: %.2f×%.2f×%.2f m · huella %.2f×%.2f\nInteracciones: %s\nLOD %d · variante %d · tris %d\nAnclajes: %s\nColisiones: %d · masa %.0f kg · %s" % [
		_id, desc.get("categoria", ""), d.x, d.y, d.z,
		float(desc.get("huella_xz", Vector2.ZERO).x), float(desc.get("huella_xz", Vector2.ZERO).y),
		str(desc.get("interacciones", [])), _lod, _variante, tris,
		str(desc.get("anclajes", {}).keys()),
		(meta.get("colisiones", 0) if not meta.is_empty() else (desc.get("colisiones", []) as Array).size()),
		float(desc.get("masa_kg", 0.0)), str(desc.get("colocacion", "")),
	]


func _alternar_lod() -> void:
	_lod = (_lod + 1) % 3
	_reconstruir()


func _alternar_humano() -> void:
	_con_humano = not _con_humano
	_actualizar_humano()


func _alternar_anclajes() -> void:
	_mostrar_anclajes = not _mostrar_anclajes
	_actualizar_overlay()


func _alternar_colisiones() -> void:
	_mostrar_colisiones = not _mostrar_colisiones
	_actualizar_overlay()


func _alternar_dims() -> void:
	_mostrar_dims = not _mostrar_dims
	_actualizar_overlay()


func _alternar_ui() -> void:
	_ui_oculta = not _ui_oculta
	_capa.visible = not _ui_oculta


func _capturar(dir_s: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_s))
	var img := get_viewport().get_texture().get_image()
	var nombre := "%s/%s_v%d_lod%d.png" % [dir_s, _id, _variante, _lod]
	img.save_png(nombre)
	print("CAPTURA ", nombre)
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(0.5, _dist * 0.9)
			_aplicar_camara()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(14.0, _dist * 1.1)
			_aplicar_camara()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.006, deg_to_rad(3), deg_to_rad(85))
		_aplicar_camara()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _aplicar_vista("frontal")
			KEY_2: _aplicar_vista("lateral")
			KEY_3: _aplicar_vista("posterior")
			KEY_5: _aplicar_vista("superior")
			KEY_4: _aplicar_vista("iso")
			KEY_V: _alternar_lod()
			KEY_N: _al_cambiar_variante((_variante + 1) % _sel_variante.item_count)
			KEY_A: _alternar_anclajes()
			KEY_X: _alternar_colisiones()
			KEY_D: _alternar_dims()
			KEY_H: _alternar_humano()
			KEY_I: _alternar_ui()
			KEY_Q: _mueble.rotation.y += 0.08; _aplicar_camara()
			KEY_E: _mueble.rotation.y -= 0.08; _aplicar_camara()
