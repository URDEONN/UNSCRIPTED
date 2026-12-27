extends Node3D
## Laboratorio interactivo de infraestructura procedural — catalogo D2 (40).
##
## Controles:
##   TAB     ciclar categoria (todas + 7)
##   1-8     seleccionar modelo dentro de la categoria
##   V       cambiar variante (semilla)
##   L       ciclar LOD (0/1/2)
##   E       conmutar LED / estado encendido
##   Espacio alternar dia/noche
##   A       mostrar/ocultar anclajes y puntos de contrato
##   G       alternar vista de galeria (todos los modelos en grilla)
##   C       ciclar preset de camara
##   Rueda   zoom, arrastrar orbita
##   F12     captura PNG en captures/infraestructura/

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")

var _lod := 0
var _noche := false
var _encendida := true
var _semilla := 1
var _cat_idx := 0 ## 0 = todas
var _idx := 0
var _mostrar_anclajes := false
var _galeria := false
var _galeria_raiz: Node3D = null
var _modelo_raiz: Node3D = null
var _anclajes_raiz: Node3D = null

var _cam := Camera3D.new()
var _yaw := 0.7
var _pitch := 0.9
var _dist := 14.0
var _objetivo := Vector3(0, 3.0, 0)
var _arrastrando := false

var _sol := DirectionalLight3D.new()
var _ambiente := WorldEnvironment.new()
var _etiqueta := Label.new()

var _mat_anclaje: StandardMaterial3D = null


func _ready() -> void:
	_setup_escena()
	_set_modelo(0)
	_update_camara()


func _setup_escena() -> void:
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(120, 120)
	plano.subdivide_width = 120
	plano.subdivide_depth = 120
	suelo.mesh = plano
	var mat_suelo := StandardMaterial3D.new()
	mat_suelo.albedo_color = Color("6f7a72")
	mat_suelo.roughness = 0.95
	suelo.material_override = mat_suelo
	add_child(suelo)

	var rejilla := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	rejilla.mesh = im
	for i in range(-10, 11):
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		im.surface_set_color(Color(1, 1, 1, 0.10))
		im.surface_add_vertex(Vector3(i, 0.01, -10))
		im.surface_add_vertex(Vector3(i, 0.01, 10))
		im.surface_add_vertex(Vector3(-10, 0.01, i))
		im.surface_add_vertex(Vector3(10, 0.01, i))
		im.surface_end()
	var mat_lineas := StandardMaterial3D.new()
	mat_lineas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_lineas.vertex_color_use_as_albedo = true
	mat_lineas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rejilla.material_override = mat_lineas
	add_child(rejilla)

	_referencia_persona()
	_referencia_vehiculo()

	_sol.rotation_degrees = Vector3(-52, -35, 0)
	_sol.light_energy = 1.1
	_sol.shadow_enabled = true
	add_child(_sol)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("87a8c8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8c8d8")
	env.ambient_light_energy = 0.6
	_ambiente.environment = env
	add_child(_ambiente)

	_modelo_raiz = Node3D.new()
	add_child(_modelo_raiz)
	_anclajes_raiz = Node3D.new()
	add_child(_anclajes_raiz)

	_cam.fov = 45
	add_child(_cam)
	_cam.current = true

	_etiqueta.position = Vector2(12, 10)
	_etiqueta.add_theme_font_size_override("font_size", 13)
	_etiqueta.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_etiqueta.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_etiqueta.add_theme_constant_override("shadow_offset_x", 1)
	_etiqueta.add_theme_constant_override("shadow_offset_y", 1)
	var capa := CanvasLayer.new()
	capa.add_child(_etiqueta)
	add_child(capa)


func _referencia_persona() -> void:
	var m := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.18
	cap.height = 1.75
	m.mesh = cap
	m.position = Vector3(2.2, 0.875, 2.0)
	m.material_override = _material_simple(Color("d8b08a"))
	add_child(m)


func _referencia_vehiculo() -> void:
	var m := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(1.8, 1.5, 4.4)
	m.mesh = caja
	m.position = Vector3(-2.6, 0.75, 2.2)
	m.material_override = _material_simple(Color("8a4a3a"))
	add_child(m)


func _material_simple(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.7
	return mat


func _lista_actual() -> Array:
	if _cat_idx == 0:
		return Catalogo.ids()
	return Catalogo.por_categoria(Catalogo.CATEGORIAS[_cat_idx - 1])


func _id_actual() -> String:
	var lista := _lista_actual()
	return lista[clampi(_idx, 0, lista.size() - 1)]


func _set_modelo(idx: int) -> void:
	var lista := _lista_actual()
	_idx = clampi(idx, 0, lista.size() - 1)
	for hijo in _modelo_raiz.get_children():
		hijo.queue_free()
	for hijo in _anclajes_raiz.get_children():
		hijo.queue_free()
	var id := _id_actual()
	var res := Catalogo.construir(id, _semilla, _lod, _encendida, 4000)
	if res.is_empty():
		return
	var malla := MeshInstance3D.new()
	malla.mesh = res.malla
	malla.material_override = Mat.material()
	_modelo_raiz.add_child(malla)
	if res.get("emisiva") != null and res.emisiva.get_surface_count() > 0:
		var em := MeshInstance3D.new()
		em.mesh = res.emisiva
		em.material_override = res.get("material_emisivo")
		_modelo_raiz.add_child(em)
	if res.get("vidrio") != null and res.vidrio.get_surface_count() > 0:
		var vid := MeshInstance3D.new()
		vid.mesh = res.vidrio
		vid.material_override = res.get("material_vidrio", Mat.material_vidrio_translucido())
		vid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_modelo_raiz.add_child(vid)
	if res.get("agua") != null and res.agua.get_surface_count() > 0:
		var ag := MeshInstance3D.new()
		ag.mesh = res.agua
		ag.material_override = res.get("material_agua", Mat.material_agua())
		ag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_modelo_raiz.add_child(ag)
	if _mostrar_anclajes:
		_pintar_anclajes(res.get("meta", {}))
	_actualizar_etiqueta(id, res.get("meta", {}))


func _pintar_anclajes(meta: Dictionary) -> void:
	if _mat_anclaje == null:
		_mat_anclaje = StandardMaterial3D.new()
		_mat_anclaje.albedo_color = Color("f0c040")
		_mat_anclaje.emission_enabled = true
		_mat_anclaje.emission = Color("f0c040")
		_mat_anclaje.emission_energy_multiplier = 2.0
	_mat_anclaje.albedo_color = Color("f0c040") if not _noche else Color("ffd070")
	var esferas := []
	var anclajes: Dictionary = meta.get("anclajes", {})
	for k in anclajes:
		esferas.append([anclajes[k], "anclaje:" + k])
	for p in meta.get("puntos_espera", []):
		esferas.append([p, "espera"])
	for p in meta.get("accesos", []):
		esferas.append([p, "acceso"])
	for luz in meta.get("puntos_luz", []):
		esferas.append([luz.get("pos", Vector3.ZERO), "luz"])
	for luz in meta.get("luces", []):
		esferas.append([luz.get("pos", Vector3.ZERO), "lente"])
	for e in esferas:
		var pos: Vector3 = e[0]
		var es := MeshInstance3D.new()
		var esf := SphereMesh.new()
		esf.radius = 0.06
		esf.height = 0.12
		es.mesh = esf
		es.material_override = _mat_anclaje
		es.position = pos
		_anclajes_raiz.add_child(es)


func _actualizar_etiqueta(id: String, meta: Dictionary) -> void:
	var info := Catalogo.info(id)
	var tris := Catalogo.triangulos(id, _lod)
	var cat: String = Catalogo.NOMBRES_CATEGORIA.get(info.get("categoria", ""), info.get("categoria", ""))
	var lista := _lista_actual()
	_etiqueta.text = "%s  ·  %s\n%s — %d/%d  |  lod=%d  semilla=%d  led=%s  %s\ntris(lod%d)=%d  anclajes=%s" % [
		id, info.get("nombre", ""), cat, _idx + 1, lista.size(), _lod, _semilla,
		"ON" if _encendida else "OFF", "noche" if _noche else "dia",
		_lod, tris, "si" if _mostrar_anclajes else "no"]


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				_cat_idx = (_cat_idx + 1) % (Catalogo.CATEGORIAS.size() + 1)
				_idx = 0
				_set_modelo(0)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				_set_modelo(event.keycode - KEY_1)
			KEY_V:
				_semilla += 1
				_set_modelo(_idx)
			KEY_L:
				_lod = (_lod + 1) % 3
				_set_modelo(_idx)
			KEY_E:
				_encendida = not _encendida
				_set_modelo(_idx)
			KEY_SPACE:
				_noche = not _noche
				_aplicar_noche()
			KEY_A:
				_mostrar_anclajes = not _mostrar_anclajes
				_set_modelo(_idx)
			KEY_G:
				_galeria = not _galeria
				_toggle_galeria()
			KEY_C:
				_aplicar_preset_camara()
			KEY_F12:
				_capturar()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_dist = maxf(3.0, _dist * 0.9)
			_update_camara()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_dist = minf(120.0, _dist * 1.1)
			_update_camara()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_arrastrando = event.pressed
	elif event is InputEventMouseMotion and _arrastrando:
		var d: Vector2 = event.relative
		_yaw -= d.x * 0.008
		_pitch = clampf(_pitch + d.y * 0.008, 0.15, 1.45)
		_update_camara()


func _aplicar_noche() -> void:
	if _noche:
		_sol.light_energy = 0.0
		var env := _ambiente.environment
		env.background_color = Color("0a0e18")
		env.ambient_light_color = Color("2a3242")
		env.ambient_light_energy = 0.15
	else:
		_sol.light_energy = 1.1
		var env := _ambiente.environment
		env.background_color = Color("87a8c8")
		env.ambient_light_color = Color("b8c8d8")
		env.ambient_light_energy = 0.6
	_actualizar_etiqueta(_id_actual(), Catalogo.construir(_id_actual(), _semilla, _lod, _encendida, 4000).get("meta", {}))


func _aplicar_preset_camara() -> void:
	var presets := [
		[Vector3(0, 3.0, 0), 0.7, 0.9, 14.0],
		[Vector3(0, 4.0, -1.0), 0.0, 0.55, 18.0],
		[Vector3(0, 1.2, 0), 0.9, 1.2, 8.0],
	]
	if _galeria:
		_objetivo = Vector3(0, 2.5, -6)
		_yaw = 0.0
		_pitch = 1.15
		_dist = 55.0
	else:
		var p: Array = presets[randi() % presets.size()]
		_objetivo = p[0]
		_yaw = p[1]
		_pitch = p[2]
		_dist = p[3]
	_update_camara()


func _update_camara() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_cam.position = _objetivo + dir * _dist
	_cam.look_at(_objetivo)


func _toggle_galeria() -> void:
	if _galeria_raiz != null:
		_galeria_raiz.queue_free()
		_galeria_raiz = null
	if not _galeria:
		_set_modelo(_idx)
		return
	for hijo in _modelo_raiz.get_children():
		hijo.queue_free()
	_galeria_raiz = Node3D.new()
	add_child(_galeria_raiz)
	# Grilla: 8 columnas x 5 filas, una por modelo en orden de catalogo.
	var ids := Catalogo.ids()
	var cols := 8
	var sep_x := 4.0
	var sep_z := 5.0
	for i in ids.size():
		var id: String = ids[i]
		var col := i % cols
		var fila := i / cols
		var pos := Vector3((col - (cols - 1) * 0.5) * sep_x, 0, -fila * sep_z + 6)
		var holder := Node3D.new()
		holder.position = pos
		_galeria_raiz.add_child(holder)
		var res := Catalogo.construir(id, 1, 1, true, 4000)
		if res.is_empty():
			continue
		var m := MeshInstance3D.new()
		m.mesh = res.malla
		m.material_override = Mat.material()
		holder.add_child(m)
		if res.get("vidrio") != null and res.vidrio.get_surface_count() > 0:
			var vid := MeshInstance3D.new()
			vid.mesh = res.vidrio
			vid.material_override = res.get("material_vidrio", Mat.material_vidrio_translucido())
			vid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(vid)
		if res.get("agua") != null and res.agua.get_surface_count() > 0:
			var ag := MeshInstance3D.new()
			ag.mesh = res.agua
			ag.material_override = res.get("material_agua", Mat.material_agua())
			ag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(ag)
		# Etiqueta de id con ImmediateMesh? Se omite: la vista general es
		# solo de siluetas; la seleccion individual da el detalle.
	_aplicar_preset_camara()
	_etiqueta.text = "GALERIA — %d modelos | [G] volver | [C] camara" % ids.size()


func _capturar() -> void:
	var img := get_viewport().get_texture().get_image()
	var dir := "res://captures/infraestructura"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var nombre: String = _galeria if _galeria else _id_actual()
	var ruta := "%s/lab_%s_lod%d.png" % [dir, nombre, _lod]
	img.save_png(ruta)
	print("CAPTURA ", ruta)


## Punto de entrada para tests/medicion.gd.
func configurar_medicion(opciones: Dictionary) -> bool:
	if opciones.has("categoria"):
		var c := str(opciones["categoria"])
		var ci := Catalogo.CATEGORIAS.find(c)
		_cat_idx = ci + 1 if ci >= 0 else 0
		_idx = 0
	if opciones.has("modelo"):
		var mid := str(opciones["modelo"])
		var lista := _lista_actual()
		if lista.has(mid):
			_idx = lista.find(mid)
		else:
			var global_idx := Catalogo.ids().find(mid)
			if global_idx >= 0:
				# Buscar el id dentro de la lista actual por posicion relativa
				# si coincide; si no, usar indice global sobre lista actual.
				_idx = clampi(global_idx, 0, lista.size() - 1)
	if opciones.has("semilla"):
		_semilla = int(opciones["semilla"])
	if opciones.has("lod"):
		_lod = clampi(int(opciones["lod"]), 0, 2)
	if opciones.has("encendida"):
		_encendida = opciones["encendida"] != "0"
	if opciones.has("noche"):
		_noche = opciones["noche"] == "1"
	if opciones.has("galeria"):
		_galeria = opciones["galeria"] == "1"
	if opciones.has("anclajes"):
		_mostrar_anclajes = opciones["anclajes"] == "1"
	if _galeria:
		_toggle_galeria()
	else:
		_set_modelo(_idx)
	if _noche:
		_aplicar_noche()
	# Camara: preset fijo o parametros libres.
	if opciones.has("preset") and int(opciones["preset"]) >= 0:
		var p: Array = [[Vector3(0, 3.0, 0), 0.7, 0.9, 14.0],
			[Vector3(0, 4.0, -1.0), 0.0, 0.55, 18.0],
			[Vector3(0, 1.2, 0), 0.9, 1.2, 8.0]][clampi(int(opciones["preset"]), 0, 2)]
		_objetivo = p[0]
		_yaw = p[1]
		_pitch = p[2]
		_dist = p[3]
	for clave in ["dist", "yaw", "pitch", "objetivo"]:
		if opciones.has(clave):
			match clave:
				"dist": _dist = float(opciones[clave])
				"yaw": _yaw = float(opciones[clave])
				"pitch": _pitch = float(opciones[clave])
				"objetivo":
					var v := str(opciones[clave]).split_floats(",")
					if v.size() == 3:
						_objetivo = Vector3(v[0], v[1], v[2])
	_update_camara()
	return true
