extends Node3D
## Escena de laboratorio aislado para el constructor arquitectónico 02E-C.
## Permite probar parcela vacía (plana o en pendiente), edición completa y demos.

const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const PanelArq = preload("res://ui/02e_arquitectura/panel_arquitectura.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Miniaturas = preload("res://ui/02e_arquitectura/miniaturas_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")

var controlador := Controlador.new()
var panel := PanelArq.new()
var camara := Camera3D.new()
var sol := DirectionalLight3D.new()
var ambiente := Environment.new()
var foco := Vector3.ZERO
var distancia := 24.0
var yaw := -0.62
var pitch := -0.62
var _arrastrando := false
var pendiente := 0.0


class TerrenoLab:
	var pendiente_z := 0.0
	func altura(_x: float, z: float) -> float:
		return z * pendiente_z

var terreno_obj := TerrenoLab.new()
var _suelo_mesh := MeshInstance3D.new()


func _ready() -> void:
	_configurar_entorno()
	_construir_suelo()
	_configurar_camara()

	add_child(controlador)
	add_child(panel)
	panel.montar(controlador)
	panel.solicitud_vista_superior.connect(func() -> void:
		pitch = -1.48
		yaw = 0.0
		_actualizar_camara()
	)
	panel.solicitud_cerrar.connect(func() -> void:
		if controlador.esta_activo():
			controlador.desactivar()
			panel.visible = false
		else:
			controlador.activar(_contexto())
			panel.visible = true
	)
	controlador.activar(_contexto())
	controlador.fijar_grid(true, 0.50, true)
	panel.solicitud_guardar_plano.connect(_on_guardar_plano)
	panel.solicitud_cargar_plano.connect(_on_cargar_plano)
	panel.solicitud_cargar_demos.connect(_on_cargar_demos)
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
		"interfaz": panel,
		"pendiente_sintetica": pendiente,
	}


func configurar_pendiente(nueva_pendiente: float) -> void:
	pendiente = nueva_pendiente
	terreno_obj.pendiente_z = nueva_pendiente
	_construir_suelo()
	if controlador.esta_activo():
		controlador.reconstruir_todo()


func _configurar_entorno() -> void:
	var we := WorldEnvironment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.44, 0.68)
	sky_mat.sky_horizon_color = Color(0.74, 0.78, 0.82)
	sky_mat.ground_horizon_color = Color(0.45, 0.47, 0.42)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	ambiente.background_mode = Environment.BG_SKY
	ambiente.sky = sky
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ambiente.ambient_light_sky_contribution = 0.65
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = ambiente
	add_child(we)

	sol.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sol.light_energy = 1.45
	sol.light_color = Color(1.0, 0.96, 0.89)
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 160.0
	add_child(sol)


func _construir_suelo() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 90.0
	var pasos := 24
	var step := (half * 2.0) / float(pasos)
	for iz in pasos:
		for ix in pasos:
			var x0 := -half + float(ix) * step
			var x1 := x0 + step
			var z0 := -half + float(iz) * step
			var z1 := z0 + step
			var p0 := Vector3(x0, terreno_obj.altura(x0, z0) - 0.34, z0)
			var p1 := Vector3(x1, terreno_obj.altura(x1, z0) - 0.34, z0)
			var p2 := Vector3(x1, terreno_obj.altura(x1, z1) - 0.34, z1)
			var p3 := Vector3(x0, terreno_obj.altura(x0, z1) - 0.34, z1)
			var n := (p2 - p0).cross(p1 - p0).normalized()
			var col := Color(0.24, 0.34, 0.19) if ((ix + iz) % 2 == 0) else Color(0.22, 0.31, 0.18)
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
	mat.roughness = 0.92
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


func enfocar(nuevo_foco: Vector3, nueva_dist: float, nuevo_yaw: float, nuevo_pitch: float) -> void:
	foco = nuevo_foco
	distancia = clampf(nueva_dist, 4.0, 140.0)
	yaw = nuevo_yaw
	pitch = clampf(nuevo_pitch, -1.52, -0.10)
	_actualizar_camara()


func _actualizar_camara() -> void:
	var dir := Vector3(
		cos(pitch) * sin(yaw),
		-sin(pitch),
		cos(pitch) * cos(yaw)
	)
	camara.look_at_from_position(foco + dir * distancia, foco, Vector3.UP)


func fijar_noche(oscuro: bool) -> void:
	var mat := Materiales.material_arquitectura()
	mat.set_shader_parameter("noche", 1.0 if oscuro else 0.0)
	mat.set_shader_parameter("hora_solar", 22.0 if oscuro else 13.0)
	sol.light_energy = 0.18 if oscuro else 1.45
	sol.light_color = Color(0.50, 0.60, 0.85) if oscuro else Color(1.0, 0.96, 0.89)
	ambiente.ambient_light_energy = 0.25 if oscuro else 1.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_arrastrando = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distancia = maxf(5.0, distancia * 0.9)
			_actualizar_camara()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distancia = minf(120.0, distancia * 1.11)
			_actualizar_camara()
	elif event is InputEventMouseMotion and _arrastrando:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.008
		pitch = clampf(pitch - mm.relative.y * 0.008, -1.50, -0.12)
		_actualizar_camara()
