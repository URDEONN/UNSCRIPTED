extends Node3D
## Escena de laboratorio aislado para Builder V3 (02E.2-C).
## Incluye mapa de alturas editable (1 m) compatible con `TerrenoModArq`,
## selector Edición / Vista Realista y cámara superior ortográfica.

const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const PanelArq = preload("res://ui/02e_arquitectura/panel_arquitectura.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Miniaturas = preload("res://ui/02e_arquitectura/miniaturas_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const TerrenoMod = preload("res://world/urbanismo/arquitectura_editor/terreno_mod_arq.gd")

var controlador := Controlador.new()
var panel := PanelArq.new()
var camara := Camera3D.new()
var sol := DirectionalLight3D.new()
var ambiente := Environment.new()
var _sky_mat := ProceduralSkyMaterial.new()
var foco := Vector3.ZERO
var distancia := 24.0
var yaw := -0.62
var pitch := -0.62
var _arrastrando := false
var _cam_superior := false
var _cam_prev := {}
var _ortho_size := 24.0
var pendiente := 0.0
var _hora_preset := "dia"


class TerrenoLab:
	const N := 513
	const RADIO := 256
	var pendiente_z := 0.0
	var altitudes := PackedFloat32Array()
	var _sucio := Rect2i()
	var _hay_sucio := false

	func _init() -> void:
		regenerar(0.0)

	func regenerar(nueva_pendiente: float) -> void:
		pendiente_z = nueva_pendiente
		altitudes.resize(N * N)
		for iz in N:
			var z := float(iz - RADIO)
			var h := z * pendiente_z
			for ix in N:
				altitudes[iz * N + ix] = h

	func altura(x: float, z: float) -> float:
		var u := clampf(x + float(RADIO), 0.0, 511.999)
		var v := clampf(z + float(RADIO), 0.0, 511.999)
		var ix := int(u)
		var iz := int(v)
		var k := iz * N + ix
		u -= float(ix)
		v -= float(iz)
		if u + v <= 1.0:
			return altitudes[k] + (altitudes[k + 1] - altitudes[k]) * u + (altitudes[k + N] - altitudes[k]) * v
		return altitudes[k + N + 1] + (altitudes[k + N] - altitudes[k + N + 1]) * (1.0 - u) + (altitudes[k + 1] - altitudes[k + N + 1]) * (1.0 - v)

	func marcar(x: int, z: int) -> void:
		var r := Rect2i(x - 1, z - 1, 3, 3)
		_sucio = _sucio.merge(r) if _hay_sucio else r
		_hay_sucio = true

	func refrescar(_mapa: Object) -> void:
		_hay_sucio = false
		_sucio = Rect2i()


var terreno_obj := TerrenoLab.new()
var terreno_mod := TerrenoMod.new()
var _suelo_mesh := MeshInstance3D.new()


func _ready() -> void:
	_configurar_entorno()
	_construir_suelo()
	_configurar_camara()

	add_child(controlador)
	add_child(panel)
	panel.montar(controlador)
	panel.solicitud_vista_superior.connect(func() -> void:
		fijar_camara_superior(not _cam_superior)
	)
	panel.solicitud_centrar.connect(func() -> void:
		var orig: Vector3 = controlador.doc.get("parcela", {}).get("origen_mundo", Vector3.ZERO)
		enfocar(orig + Vector3(0.0, 1.2, 0.0), 24.0, -0.58, -0.56)
	)
	panel.solicitud_cerrar.connect(func() -> void:
		if controlador.esta_activo():
			controlador.desactivar()
			panel.visible = false
		else:
			controlador.activar(_contexto())
			panel.visible = true
	)
	panel.solicitud_confirmar.connect(func() -> void:
		var res := controlador.confirmar_vivienda(false)
		if bool(res.get("ok", false)):
			var img: Image = await Miniaturas.capturar_plano(self, controlador.doc, Vector2i(256, 160))
			Planos.guardar_plano(controlador.doc, str(controlador.doc.get("nombre", "Mi vivienda")), img)
			panel.actualizar_lista_planos(Planos.listar_planos())
	)
	panel.solicitud_guardar_plano.connect(_on_guardar_plano)
	panel.solicitud_cargar_plano.connect(_on_cargar_plano)
	panel.solicitud_cargar_demos.connect(_on_cargar_demos)
	panel.solicitud_vista_realista.connect(_on_vista_realista)
	panel.solicitud_hora_preset.connect(fijar_hora_preset)

	controlador.activar(_contexto())
	controlador.fijar_grid(true, 0.50, true)
	panel.actualizar_lista_planos(Planos.listar_planos())

	var args := OS.get_cmdline_user_args()
	if "demos" in args:
		_on_cargar_demos()
	else:
		for a: String in args:
			if a.begins_with("plano="):
				_on_cargar_plano(a.substr(6))


func _on_guardar_plano(nombre: String) -> void:
	var img: Image = await Miniaturas.capturar_plano(self, controlador.doc, Vector2i(256, 160))
	Planos.guardar_plano(controlador.doc, nombre, img)
	panel.actualizar_lista_planos(Planos.listar_planos())


func _on_cargar_plano(ruta: String) -> void:
	var res := Planos.cargar_plano(ruta)
	if bool(res["ok"]):
		controlador.cargar_documento(res["documento"], true)
		var orig: Vector3 = controlador.doc["parcela"]["origen_mundo"]
		enfocar(orig + Vector3(0, 1.5, 0), 26.0, -0.62, -0.58)


func _on_cargar_demos() -> void:
	var docs := Demos.construir_y_guardar_todas(controlador, true)
	controlador.limpiar_viviendas_finalizadas()
	var posiciones := [
		Vector3(-28, 0, -18),
		Vector3(0, 0, -18),
		Vector3(28, 0, -18),
		Vector3(-18, 0, 18),
		Vector3(18, 0, 18),
	]
	for i in docs.size():
		var d: Dictionary = docs[i]
		d["parcela"]["origen_mundo"] = posiciones[i]
		d["parcela"]["cota_base"] = float(posiciones[i].y) + (0.85 if i == 4 else 0.0)
		if i == 0:
			controlador.cargar_documento(d, false)
		else:
			controlador.instanciar_vivienda_finalizada(d, true)
	panel.actualizar_lista_planos(Planos.listar_planos())
	enfocar(Vector3(0, 1.0, 0), 62.0, -0.45, -0.65)


func _contexto() -> Dictionary:
	return {
		"mundo": self,
		"camara": camara,
		"terreno": terreno_obj,
		"terreno_visual": self,
		"terreno_mod": terreno_mod,
		"interfaz": panel,
		"pendiente_sintetica": pendiente,
	}


func marcar(_x: int, _z: int) -> void:
	pass


func refrescar(_mapa: Object) -> void:
	_construir_suelo()


func configurar_pendiente(nueva_pendiente: float) -> void:
	pendiente = nueva_pendiente
	terreno_mod.limpiar()
	terreno_obj.regenerar(nueva_pendiente)
	_construir_suelo()
	if controlador.esta_activo():
		controlador.reconstruir_todo()


func _configurar_entorno() -> void:
	var we := WorldEnvironment.new()
	_sky_mat.sky_top_color = Color(0.26, 0.44, 0.70)
	_sky_mat.sky_horizon_color = Color(0.76, 0.80, 0.84)
	_sky_mat.ground_horizon_color = Color(0.42, 0.46, 0.38)
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	ambiente.background_mode = Environment.BG_SKY
	ambiente.sky = sky
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ambiente.ambient_light_sky_contribution = 0.62
	ambiente.tonemap_mode = Environment.TONE_MAPPER_ACES
	ambiente.tonemap_exposure = 1.0
	ambiente.ssao_radius = 0.57
	ambiente.ssao_intensity = 0.75
	we.environment = ambiente
	add_child(we)

	sol.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sol.light_energy = 1.45
	sol.light_color = Color(1.0, 0.96, 0.89)
	sol.shadow_enabled = true
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 160.0
	sol.shadow_bias = 0.044
	sol.shadow_normal_bias = 0.52
	add_child(sol)


func _on_vista_realista(activa: bool) -> void:
	ambiente.ssao_enabled = activa and RenderingServer.get_current_rendering_method() == "forward_plus"
	ambiente.fog_enabled = activa
	ambiente.fog_depth_begin = 55.0
	ambiente.fog_depth_end = 260.0
	ambiente.fog_aerial_perspective = 0.0
	ambiente.fog_density = 0.0025
	if activa:
		fijar_hora_preset(_hora_preset)
	else:
		fijar_hora_preset("dia")


func fijar_hora_preset(preset: String) -> void:
	_hora_preset = preset
	var mat := Materiales.material_arquitectura()
	match preset:
		"atardecer":
			sol.rotation_degrees = Vector3(-16.0, 56.0, 0.0)
			sol.light_energy = 1.35
			sol.light_color = Color(1.0, 0.66, 0.38)
			_sky_mat.sky_top_color = Color(0.18, 0.24, 0.42)
			_sky_mat.sky_horizon_color = Color(0.92, 0.56, 0.34)
			ambiente.fog_light_color = Color(0.78, 0.48, 0.32)
			ambiente.ambient_light_energy = 0.68
			mat.set_shader_parameter("noche", 0.35)
			mat.set_shader_parameter("hora_solar", 18.4)
		"noche":
			sol.rotation_degrees = Vector3(-38.0, -25.0, 0.0)
			sol.light_energy = 0.24
			sol.light_color = Color(0.46, 0.60, 0.90)
			_sky_mat.sky_top_color = Color(0.02, 0.04, 0.09)
			_sky_mat.sky_horizon_color = Color(0.06, 0.09, 0.17)
			ambiente.fog_light_color = Color(0.04, 0.06, 0.12)
			ambiente.ambient_light_energy = 0.32
			mat.set_shader_parameter("noche", 1.0)
			mat.set_shader_parameter("hora_solar", 22.0)
		_:
			sol.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
			sol.light_energy = 1.48
			sol.light_color = Color(1.0, 0.96, 0.88)
			_sky_mat.sky_top_color = Color(0.24, 0.44, 0.72)
			_sky_mat.sky_horizon_color = Color(0.74, 0.80, 0.86)
			ambiente.fog_light_color = Color(0.70, 0.78, 0.86)
			ambiente.ambient_light_energy = 0.95
			mat.set_shader_parameter("noche", 0.0)
			mat.set_shader_parameter("hora_solar", 13.0)


func fijar_noche(oscuro: bool) -> void:
	fijar_hora_preset("noche" if oscuro else "dia")


func _construir_suelo() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 48.0
	var pasos := 48
	var step := (half * 2.0) / float(pasos)
	var y_off := -0.02
	for iz in pasos:
		for ix in pasos:
			var x0 := -half + float(ix) * step
			var x1 := x0 + step
			var z0 := -half + float(iz) * step
			var z1 := z0 + step
			var p0 := Vector3(x0, terreno_obj.altura(x0, z0) + y_off, z0)
			var p1 := Vector3(x1, terreno_obj.altura(x1, z0) + y_off, z0)
			var p2 := Vector3(x1, terreno_obj.altura(x1, z1) + y_off, z1)
			var p3 := Vector3(x0, terreno_obj.altura(x0, z1) + y_off, z1)
			var n := (p2 - p0).cross(p1 - p0).normalized()
			var col := Color(0.26, 0.36, 0.20) if ((ix + iz) % 2 == 0) else Color(0.24, 0.33, 0.19)
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(p0)
			st.add_vertex(p1)
			st.add_vertex(p2)
			st.add_vertex(p0)
			st.add_vertex(p2)
			st.add_vertex(p3)
	_suelo_mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	_suelo_mesh.material_override = mat
	if _suelo_mesh.get_parent() == null:
		add_child(_suelo_mesh)


func _configurar_camara() -> void:
	camara.fov = 52.0
	camara.near = 0.1
	camara.far = 450.0
	add_child(camara)
	camara.make_current()
	_actualizar_camara()


func fijar_camara_superior(activa: bool) -> void:
	if activa == _cam_superior:
		return
	if activa:
		_cam_prev = {"foco": foco, "distancia": distancia, "yaw": yaw, "pitch": pitch}
		_cam_superior = true
		var orig: Vector3 = controlador.doc.get("parcela", {}).get("origen_mundo", Vector3.ZERO)
		foco = orig + Vector3(0.0, 1.5, 0.0)
		_ortho_size = clampf(distancia * 0.95, 10.0, 72.0)
		camara.projection = Camera3D.PROJECTION_ORTHOGONAL
		camara.size = _ortho_size
		yaw = 0.0
		pitch = -1.56
	else:
		_cam_superior = false
		camara.projection = Camera3D.PROJECTION_PERSPECTIVE
		if not _cam_prev.is_empty():
			foco = _cam_prev["foco"]
			distancia = float(_cam_prev["distancia"])
			yaw = float(_cam_prev["yaw"])
			pitch = float(_cam_prev["pitch"])
	if "camara_superior_activa" in controlador:
		controlador.camara_superior_activa = _cam_superior
	_actualizar_camara()


func enfocar(nuevo_foco: Vector3, nueva_dist: float, nuevo_yaw: float, nuevo_pitch: float) -> void:
	if _cam_superior:
		camara.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam_superior = false
	foco = nuevo_foco
	distancia = clampf(nueva_dist, 4.0, 140.0)
	yaw = nuevo_yaw
	pitch = clampf(nuevo_pitch, -1.56, -0.10)
	_actualizar_camara()


func _actualizar_camara() -> void:
	if _cam_superior:
		camara.size = _ortho_size
		camara.look_at_from_position(foco + Vector3(0.0, 80.0, 0.05), foco, Vector3.FORWARD)
		return
	var dir := Vector3(
		cos(pitch) * sin(yaw),
		-sin(pitch),
		cos(pitch) * cos(yaw)
	)
	camara.look_at_from_position(foco + dir * distancia, foco, Vector3.UP)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_arrastrando = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and not panel.punto_sobre_ui(mb.position):
			if _cam_superior:
				_ortho_size = maxf(6.0, _ortho_size * 0.9)
			else:
				distancia = maxf(5.0, distancia * 0.9)
			_actualizar_camara()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and not panel.punto_sobre_ui(mb.position):
			if _cam_superior:
				_ortho_size = minf(120.0, _ortho_size * 1.11)
			else:
				distancia = minf(120.0, distancia * 1.11)
			_actualizar_camara()
	elif event is InputEventMouseMotion and _arrastrando:
		var mm := event as InputEventMouseMotion
		if _cam_superior:
			var escala := _ortho_size / maxf(200.0, float(get_viewport().get_visible_rect().size.y))
			foco.x -= mm.relative.x * escala
			foco.z -= mm.relative.y * escala
		else:
			yaw -= mm.relative.x * 0.008
			pitch = clampf(pitch - mm.relative.y * 0.008, -1.50, -0.12)
		_actualizar_camara()
