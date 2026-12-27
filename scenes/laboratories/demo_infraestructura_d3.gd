extends Node3D
## Escena independiente de demostracion urbana chilena — Sprint D3.
## Muestra los 40 modelos en contexto real: calle + interseccion + veredas + plaza,
## viviendas existentes del proyecto, vehiculos existentes como escala y 2 personas de 1.75 m.
## Controles:
##   Espacio  dia / noche (con alumbrado real SpotLight3D / OmniLight3D)
##   C        camara libre orbital
##   O        camara ortografica 50° equivalente al juego (referencia 960x540)
##   L        ciclar LOD (0 / 1 / 2)
##   F12      captura PNG
## CLI:
##   godot --path . scenes/laboratories/DemoInfraestructuraD3.tscn -- --capturar-demo captures/infraestructura/d3

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const GeoInf = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Taller = preload("res://rendering/taller.gd")

var _raiz_infra := Node3D.new()
var _raiz_luces := Node3D.new()
var _raiz_cables := Node3D.new()
var _instancias: Array[Dictionary] = []
var _luces_activas: Array[Light3D] = []
var _lod := 0
var _noche := false
var _ortografica := true
var _yaw := deg_to_rad(38.0)
var _pitch := deg_to_rad(50.0)
var _dist := 44.0
var _objetivo := Vector3(0.0, 1.0, 0.0)
var _arrastrando := false

var _cam := Camera3D.new()
var _sol := DirectionalLight3D.new()
var _ambiente := WorldEnvironment.new()
var _etiqueta := Label.new()
var _mat_veh := StandardMaterial3D.new()
var _mat_cables := StandardMaterial3D.new()


func _ready() -> void:
	_mat_veh.vertex_color_use_as_albedo = true
	_mat_veh.roughness = 0.65
	_mat_cables.albedo_color = Color("1f2126")
	_mat_cables.roughness = 0.85

	_setup_entorno()
	_setup_ciudad_base()
	_setup_viviendas_y_vehiculos()
	_registrar_infraestructura()
	_reconstruir_infra()
	_aplicar_camara()
	_aplicar_iluminacion()

	var args := OS.get_cmdline_user_args()
	var idx := args.find("--capturar-demo")
	if idx >= 0:
		var out_dir := args[idx + 1] if idx + 1 < args.size() else "captures/infraestructura/d3"
		_ejecutar_capturas_cli.call_deferred(out_dir)


func _setup_entorno() -> void:
	_sol.rotation_degrees = Vector3(-48, -32, 0)
	_sol.shadow_enabled = true
	_sol.directional_shadow_max_distance = 120.0
	add_child(_sol)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_ambiente.environment = env
	add_child(_ambiente)

	add_child(_raiz_infra)
	add_child(_raiz_cables)
	add_child(_raiz_luces)

	_cam.far = 300.0
	add_child(_cam)
	_cam.current = true

	var capa := CanvasLayer.new()
	_etiqueta.position = Vector2(12, 10)
	_etiqueta.add_theme_font_size_override("font_size", 14)
	_etiqueta.add_theme_color_override("font_color", Color(1, 1, 1, 0.94))
	_etiqueta.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_etiqueta.add_theme_constant_override("shadow_offset_x", 1)
	_etiqueta.add_theme_constant_override("shadow_offset_y", 1)
	capa.add_child(_etiqueta)
	add_child(capa)


func _caja_suelo(pos: Vector3, tam: Vector3, color: Color, rugosidad := 0.92) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rugosidad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _setup_ciudad_base() -> void:
	# Terreno base verde pasto apagado chileno.
	_caja_suelo(Vector3(0, -0.25, 0), Vector3(120, 0.5, 120), Color("586848"), 0.98)
	# Avenida principal Este-Oeste (eje X, z=-4..+4, ancho 8 m).
	_caja_suelo(Vector3(0, 0.0, 0), Vector3(64, 0.04, 8.0), Color("34373c"), 0.90)
	# Calle transversal Norte-Sur (eje Z, x=-10..-3, ancho 7 m).
	_caja_suelo(Vector3(-6.5, 0.0, 0), Vector3(7.0, 0.04, 52.0), Color("34373c"), 0.90)

	# Demarcacion central discontinua y paso peatonal en la interseccion.
	for i in range(-28, 30, 5):
		if i > -12 and i < -1:
			continue
		_caja_suelo(Vector3(float(i), 0.025, 0.0), Vector3(2.4, 0.01, 0.14), Color("e4e2d8"), 0.85)
	for j in range(-20, 22, 5):
		if absf(float(j)) < 6.5:
			continue
		_caja_suelo(Vector3(-6.5, 0.025, float(j)), Vector3(0.14, 0.01, 2.4), Color("e4e2d8"), 0.85)
	# Paso cebra en brazo este (+X).
	for k in 6:
		var zc := lerpf(-2.9, 2.9, float(k) / 5.0)
		_caja_suelo(Vector3(-1.4, 0.026, zc), Vector3(2.6, 0.01, 0.45), Color("e6e4da"), 0.85)
	# Paso cebra en brazo sur (+Z).
	for k in 5:
		var xc := lerpf(-9.0, -4.0, float(k) / 4.0)
		_caja_suelo(Vector3(xc, 0.026, 5.6), Vector3(0.45, 0.01, 2.4), Color("e6e4da"), 0.85)

	# Veredas de hormigon (elevacion 0.14 m) y soleras.
	var ver := Color("a29d93")
	_caja_suelo(Vector3(12.5, 0.07, -5.6), Vector3(31.0, 0.14, 3.2), ver, 0.94)
	_caja_suelo(Vector3(12.5, 0.07, 5.6), Vector3(31.0, 0.14, 3.2), ver, 0.94)
	_caja_suelo(Vector3(-20.0, 0.07, -5.6), Vector3(20.0, 0.14, 3.2), ver, 0.94)
	_caja_suelo(Vector3(-20.0, 0.07, 5.6), Vector3(20.0, 0.14, 3.2), ver, 0.94)
	_caja_suelo(Vector3(-11.6, 0.07, -16.0), Vector3(3.2, 0.14, 18.0), ver, 0.94)
	_caja_suelo(Vector3(-1.4, 0.07, -16.0), Vector3(3.2, 0.14, 18.0), ver, 0.94)
	_caja_suelo(Vector3(-11.6, 0.07, 16.0), Vector3(3.2, 0.14, 18.0), ver, 0.94)
	_caja_suelo(Vector3(-1.4, 0.07, 16.0), Vector3(3.2, 0.14, 18.0), ver, 0.94)

	# Plaza de esquina (SE: x=0..22, z=7..23).
	_caja_suelo(Vector3(11.0, 0.05, 15.0), Vector3(22.0, 0.10, 16.0), Color("526d42"), 0.97)
	# Senderos pavimentados en cruz hacia la fuente central.
	_caja_suelo(Vector3(11.0, 0.08, 14.5), Vector3(20.0, 0.08, 3.0), Color("afa79b"), 0.94)
	_caja_suelo(Vector3(11.0, 0.08, 14.5), Vector3(3.2, 0.08, 14.0), Color("afa79b"), 0.94)
	# Explanada octogonal/cuadrada central de la plaza.
	_caja_suelo(Vector3(11.0, 0.09, 14.5), Vector3(7.4, 0.08, 7.4), Color("b7afa2"), 0.92)


func _setup_viviendas_y_vehiculos() -> void:
	# 3 viviendas existentes del proyecto en la vereda norte (z = -12.5).
	var arq := Arq.new()
	var casas := [
		["R04", 0, Vector3(4.5, 0.0, -13.0), 0.0],
		["R07", 1, Vector3(16.0, 0.0, -13.2), 0.0],
		["R08", 2, Vector3(-19.5, 0.0, -13.0), 0.0],
	]
	for item: Array in casas:
		var m := arq.modelo(str(item[0]), 5, int(item[1]))
		if m != null:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = arq.material
			mi.position = item[2]
			mi.rotation.y = float(item[3])
			add_child(mi)

	# 3 vehiculos existentes de rendering/taller.gd como referencia de escala.
	var taller := Taller.new()
	var vehs := [
		[0, 11, Vector3(7.0, 0.02, -2.0), PI * 0.5],
		[3, 27, Vector3(-15.5, 0.02, 2.0), -PI * 0.5],
		[1, 45, Vector3(-4.8, 0.02, 12.0), PI],
	]
	for v: Array in vehs:
		var vm := taller.modelo(int(v[0]), int(v[1]))
		if vm != null:
			var mi := MeshInstance3D.new()
			mi.mesh = vm
			mi.material_override = _mat_veh
			mi.position = v[2]
			mi.rotation.y = float(v[3])
			add_child(mi)

	# Dos referencias humanas de 1.75 m.
	_persona_escala(Vector3(3.2, 0.14, 5.2))
	_persona_escala(Vector3(12.2, 0.12, 12.6))


func _persona_escala(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d86e3c")
	var mat_c := StandardMaterial3D.new()
	mat_c.albedo_color = Color("e2c4a2")
	var cuerpo := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.21
	cap.height = 1.44
	cuerpo.mesh = cap
	cuerpo.position = Vector3(0, 0.72, 0)
	cuerpo.material_override = mat
	var cabeza := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.14
	sp.height = 0.28
	cabeza.mesh = sp
	cabeza.position = Vector3(0, 1.61, 0)
	cabeza.material_override = mat_c
	root.add_child(cuerpo)
	root.add_child(cabeza)
	add_child(root)


func _add_inst(id: String, pos: Vector3, yaw_deg := 0.0, semilla := 1) -> void:
	_instancias.append({"id": id, "pos": pos, "yaw": deg_to_rad(yaw_deg), "semilla": semilla})


func _registrar_infraestructura() -> void:
	# 1. Postes electricos en fila norte (z = -6.2) + transformador + equipos.
	_add_inst("poste_transformador_cl_01", Vector3(-18.0, 0.14, -6.4), 0.0, 1)
	_add_inst("poste_hormigon_cl_01", Vector3(0.5, 0.14, -6.4), 0.0, 2)
	_add_inst("poste_hormigon_cruceta_cl_01", Vector3(13.5, 0.14, -6.4), 0.0, 3)
	_add_inst("poste_madera_rural_cl_01", Vector3(25.5, 0.14, -6.4), 0.0, 4)
	_add_inst("poste_madera_cl_01", Vector3(-11.8, 0.14, -18.5), 90.0, 5)
	_add_inst("poste_hormigon_compacto_cl_01", Vector3(-11.8, 0.14, 14.5), 90.0, 6)
	# Gabinete y padmount junto a la acera norte.
	_add_inst("gabinete_electrico_cl_01", Vector3(2.2, 0.14, -6.8), 180.0, 1)
	_add_inst("transformador_caja_cl_01", Vector3(21.5, 0.14, -8.8), 180.0, 1)

	# 2. Semaforos en la interseccion.
	_add_inst("semaforo_vehicular_horizontal_cl_01", Vector3(-1.8, 0.14, 4.6), 0.0, 1)
	_add_inst("semaforo_vehicular_vertical_cl_01", Vector3(-10.9, 0.14, -4.6), 180.0, 2)
	_add_inst("semaforo_combinado_cl_01", Vector3(-10.9, 0.14, 4.6), -90.0, 3)
	_add_inst("semaforo_peatonal_cl_01", Vector3(-1.8, 0.14, -4.5), 90.0, 4)
	_add_inst("semaforo_carretel_cl_01", Vector3(-11.4, 0.14, 11.2), -90.0, 5)

	# 3. Paraderos.
	_add_inst("paradero_urbano_cl_01", Vector3(5.8, 0.14, 5.6), 0.0, 1)
	_add_inst("paradero_urbano_simple_cl_01", Vector3(11.6, 0.14, -5.6), 180.0, 2)
	_add_inst("paradero_bidireccional_cl_01", Vector3(-19.5, 0.14, 5.8), 0.0, 3)
	_add_inst("paradero_rural_cl_01", Vector3(22.5, 0.14, 5.6), 0.0, 4)

	# 4. Alumbrado publico.
	_add_inst("luminaria_residencial_cl_01", Vector3(8.4, 0.14, -4.6), 180.0, 1)
	_add_inst("luminaria_vial_alta_cl_01", Vector3(17.5, 0.14, 4.6), 0.0, 2)
	_add_inst("luminaria_doble_brazo_cl_01", Vector3(-16.0, 0.14, -4.6), 0.0, 3)
	_add_inst("luminaria_parque_cl_01", Vector3(7.6, 0.10, 11.2), 0.0, 4)
	_add_inst("luminaria_parque_cl_01", Vector3(14.4, 0.10, 17.8), 180.0, 5)
	_add_inst("luminaria_peatonal_cl_01", Vector3(14.6, 0.10, 11.2), 0.0, 6)
	_add_inst("luminaria_columna_cl_01", Vector3(7.6, 0.10, 17.8), 0.0, 7)

	# 5. Plaza de esquina (mobiliario urbano).
	_add_inst("fuente_plaza_cl_01", Vector3(11.0, 0.13, 14.5), 0.0, 1)
	_add_inst("banca_urbana_cl_01", Vector3(11.0, 0.13, 11.3), 180.0, 1)
	_add_inst("banca_urbana_cl_01", Vector3(11.0, 0.13, 17.7), 0.0, 2)
	_add_inst("escano_plazoleta_cl_01", Vector3(14.6, 0.13, 14.5), 90.0, 3)
	_add_inst("totem_informativo_cl_01", Vector3(4.5, 0.10, 8.6), 180.0, 1)
	_add_inst("basurero_urbano_cl_01", Vector3(2.8, 0.14, 5.1), 0.0, 1)
	_add_inst("basurero_reciclaje_cl_01", Vector3(17.8, 0.10, 8.8), 180.0, 1)
	_add_inst("jardinera_urbana_cl_01", Vector3(8.5, 0.13, 8.5), 0.0, 1)
	_add_inst("jardinera_urbana_cl_01", Vector3(13.5, 0.13, 8.5), 0.0, 2)
	_add_inst("bolardo_acero_cl_01", Vector3(0.8, 0.14, 4.4), 0.0, 1)
	_add_inst("bolardo_acero_cl_01", Vector3(1.8, 0.14, 4.4), 0.0, 2)

	# 6. Barreras y proteccion vial.
	_add_inst("barrera_hormigon_jerson_cl_01", Vector3(-16.0, 0.02, -3.7), 0.0, 1)
	_add_inst("defensa_metalica_cl_01", Vector3(-16.5, 0.02, 4.2), 180.0, 1)
	_add_inst("separador_carril_cl_01", Vector3(12.0, 0.02, -3.5), 0.0, 1)
	_add_inst("barrera_peatonal_cl_01", Vector3(0.6, 0.14, 7.0), 0.0, 1)
	_add_inst("delineador_vial_cl_01", Vector3(-2.6, 0.02, 9.2), 0.0, 1)
	_add_inst("poste_guia_vial_cl_01", Vector3(-2.6, 0.02, -9.2), 0.0, 1)


func _reconstruir_infra() -> void:
	for r: Node in [_raiz_infra, _raiz_cables, _raiz_luces]:
		for h in r.get_children():
			r.remove_child(h)
			h.queue_free()
	_luces_activas.clear()

	var anclajes_postes: Array[Vector3] = []
	for item: Dictionary in _instancias:
		var id := str(item.id)
		var res := Catalogo.construir(id, int(item.semilla), _lod, true, 3200 if id.contains("parque") or id.contains("peatonal") else 4000)
		if res.is_empty():
			continue
		var nodo := Node3D.new()
		nodo.position = item.pos
		nodo.rotation.y = float(item.yaw)
		_raiz_infra.add_child(nodo)

		var m: ArrayMesh = res.get("malla")
		if m != null and m.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = Mat.material()
			nodo.add_child(mi)
		var mv: ArrayMesh = res.get("vidrio")
		if mv != null and mv.get_surface_count() > 0:
			var miv := MeshInstance3D.new()
			miv.mesh = mv
			miv.material_override = Mat.material_vidrio_translucido()
			miv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nodo.add_child(miv)
		var ma: ArrayMesh = res.get("agua")
		if ma != null and ma.get_surface_count() > 0:
			var mia := MeshInstance3D.new()
			mia.mesh = ma
			mia.material_override = Mat.material_agua()
			mia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nodo.add_child(mia)
		var me: ArrayMesh = res.get("emisiva")
		if me != null and me.get_surface_count() > 0:
			var mie := MeshInstance3D.new()
			mie.mesh = me
			mie.material_override = res.get("material_emisivo", Mat.material_led(true, 3500))
			mie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nodo.add_child(mie)

		# Guardar posicion de cabeza de postes electricos de la fila norte para tender cables.
		var meta: Dictionary = res.get("meta", {})
		if id in ["poste_transformador_cl_01", "poste_hormigon_cl_01", "poste_hormigon_cruceta_cl_01", "poste_madera_rural_cl_01"]:
			var alt := float(meta.get("altura", 9.0))
			anclajes_postes.append((item.pos as Vector3) + Vector3(0.0, alt - 0.65, 0.0))

		# Registrar luces nocturnas reales para alumbrado.
		if meta.has("puntos_luz") and Catalogo.info(id).get("categoria", "") == "alumbrado":
			var xf := Transform3D(Basis(Vector3.UP, float(item.yaw)), item.pos)
			for pl: Dictionary in meta.puntos_luz:
				var p_m := xf * (pl.pos as Vector3)
				var sp := OmniLight3D.new()
				sp.position = p_m + Vector3(0, -0.1, 0)
				sp.light_color = Color("ffd08c") if id.contains("parque") or id.contains("peatonal") else Color("eaf2ff")
				sp.light_energy = 1.6 if id.contains("parque") else 2.8
				sp.omni_range = 10.5 if id.contains("parque") or id.contains("peatonal") else 15.0
				sp.omni_attenuation = 1.5
				sp.shadow_enabled = false
				sp.visible = _noche
				_raiz_luces.add_child(sp)
				_luces_activas.append(sp)
				if id.contains("parque"):
					break # 1 luz agrupada por farol de parque para buen presupuesto

	# Cables aereos en catenaria conectando los 4 postes norte.
	anclajes_postes.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var gc := GeoInf.new()
	for i in anclajes_postes.size() - 1:
		for dz: float in [-0.72, 0.0, 0.72]:
			var a := anclajes_postes[i] + Vector3(0.0, 0.0, dz)
			var b := anclajes_postes[i + 1] + Vector3(0.0, 0.0, dz)
			var sag := clampf(a.distance_to(b) * 0.032, 0.25, 0.85)
			gc.tubo(GeoInf.catenaria(a, b, sag, 10), 0.018, 4, Color("202228"))
	if gc.num_triangulos() > 0:
		var mc := MeshInstance3D.new()
		mc.mesh = gc.malla()
		mc.material_override = _mat_cables
		mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_raiz_cables.add_child(mc)

	_actualizar_etiqueta()


func _aplicar_iluminacion() -> void:
	var env := _ambiente.environment
	if _noche:
		env.background_color = Color("0f1522")
		env.ambient_light_color = Color("2d3b54")
		env.ambient_light_energy = 0.26
		_sol.light_color = Color("869ed0")
		_sol.light_energy = 0.22
	else:
		env.background_color = Color("9ab8d4")
		env.ambient_light_color = Color("d8e0e6")
		env.ambient_light_energy = 0.56
		_sol.light_color = Color("fff2dc")
		_sol.light_energy = 1.25
	for l: Light3D in _luces_activas:
		l.visible = _noche
	_actualizar_etiqueta()


func _aplicar_camara() -> void:
	if _ortografica:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = _dist * 0.68
	else:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = 45.0
	var dir := Vector3(
		cos(_pitch) * sin(_yaw),
		sin(_pitch),
		cos(_pitch) * cos(_yaw)
	)
	_cam.position = _objetivo + dir * _dist
	_cam.look_at(_objetivo, Vector3.UP)
	_actualizar_etiqueta()


func _actualizar_etiqueta() -> void:
	_etiqueta.text = "Demo Urbana D3 | %s | %s | LOD %d | Espacio: Dia/Noche | O: Orto 50° | C: Libre | L: LOD" % [
		"Noche" if _noche else "Dia",
		"Orto 50° (Juego)" if _ortografica else "Perspectiva Libre",
		_lod,
	]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				_noche = not _noche
				_aplicar_iluminacion()
			KEY_O:
				_ortografica = true
				_pitch = deg_to_rad(50.0)
				_yaw = deg_to_rad(32.0)
				_dist = 42.0
				_objetivo = Vector3(2.0, 1.0, 4.0)
				_aplicar_camara()
			KEY_C:
				_ortografica = false
				_pitch = deg_to_rad(22.0)
				_yaw = deg_to_rad(145.0)
				_dist = 24.0
				_objetivo = Vector3(4.0, 1.8, 6.0)
				_aplicar_camara()
			KEY_L:
				_lod = (_lod + 1) % 3
				_reconstruir_infra()
			KEY_F12:
				_guardar_png("captures/infraestructura/d3/demo_manual.png")
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(6.0, _dist * 0.90)
			_aplicar_camara()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(90.0, _dist * 1.12)
			_aplicar_camara()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_arrastrando = event.pressed
	elif event is InputEventMouseMotion and _arrastrando:
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.006, deg_to_rad(8.0), deg_to_rad(80.0))
		_aplicar_camara()


func _guardar_png(ruta: String) -> void:
	var dir := ruta.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + dir))
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://" + ruta))
	print("DEMO_PNG: ", ruta, " (", img.get_width(), "x", img.get_height(), ")")


func _ejecutar_capturas_cli(out_dir: String) -> void:
	get_window().size = Vector2i(1280, 720)
	var Tomas := [
		["demo_dia_juego.png", false, true, Vector3(2.0, 1.0, 4.0), deg_to_rad(32.0), deg_to_rad(50.0), 42.0],
		["demo_noche_juego.png", true, true, Vector3(2.0, 1.0, 4.0), deg_to_rad(32.0), deg_to_rad(50.0), 42.0],
		["demo_dia_libre.png", false, false, Vector3(4.0, 2.0, 5.0), deg_to_rad(145.0), deg_to_rad(20.0), 25.0],
		["demo_noche_libre.png", true, false, Vector3(4.0, 2.0, 5.0), deg_to_rad(145.0), deg_to_rad(20.0), 25.0],
	]
	for t: Array in Tomas:
		_noche = bool(t[1])
		_ortografica = bool(t[2])
		_objetivo = t[3]
		_yaw = float(t[4])
		_pitch = float(t[5])
		_dist = float(t[6])
		_aplicar_iluminacion()
		_aplicar_camara()
		for _f in 6:
			await get_tree().process_frame
		_guardar_png(out_dir.path_join(str(t[0])))
	print("DEMO_D3_CAPTURAS_OK")
	get_tree().quit(0)
