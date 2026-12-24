extends Node3D
## Herramienta de diagnóstico temporal para visualizar y probar individualmente los 59 modelos.
## Controles: Izquierda/Derecha (o A/D) para cambiar de modelo, R para nueva semilla visual.

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")

var _taller: Taller
var _indice: int = 0
var _semilla: int = 101
var _mesh_inst: MeshInstance3D
var _label: Label

func _ready() -> void:
	_taller = Taller.new()
	_configurar_entorno()
	_configurar_ui()
	_mostrar_modelo(_indice)

func _configurar_entorno() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("3a4248")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d8dde4")
	env.environment.ambient_light_energy = 0.65
	add_child(env)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-45.0, -35.0, 0.0)
	sol.light_energy = 1.25
	add_child(sol)

	var cam := Camera3D.new()
	cam.position = Vector3(8.5, 4.2, 8.5)
	cam.look_at(Vector3(0.0, 0.8, 0.0), Vector3.UP)
	add_child(cam)

	var piso := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(24.0, 24.0)
	piso.mesh = plano
	var mat_piso := StandardMaterial3D.new()
	mat_piso.albedo_color = Color("2b3035")
	piso.material_override = mat_piso
	add_child(piso)

	_mesh_inst = MeshInstance3D.new()
	add_child(_mesh_inst)

func _configurar_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	canvas.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_label)

	var hbox := HBoxContainer.new()
	vbox.add_child(hbox)

	var btn_prev := Button.new()
	btn_prev.text = "← Anterior"
	btn_prev.pressed.connect(func() -> void: _cambiar(-1))
	hbox.add_child(btn_prev)

	var btn_next := Button.new()
	btn_next.text = "Siguiente →"
	btn_next.pressed.connect(func() -> void: _cambiar(1))
	hbox.add_child(btn_next)

	var btn_seed := Button.new()
	btn_seed.text = "Variante (R)"
	btn_seed.pressed.connect(func() -> void:
		_semilla += 17
		_mostrar_modelo(_indice)
	)
	hbox.add_child(btn_seed)

func _process(delta: float) -> void:
	if _mesh_inst:
		_mesh_inst.rotate_y(delta * 0.45)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_RIGHT or event.keycode == KEY_D:
			_cambiar(1)
		elif event.keycode == KEY_LEFT or event.keycode == KEY_A:
			_cambiar(-1)
		elif event.keycode == KEY_R:
			_semilla += 17
			_mostrar_modelo(_indice)

func _cambiar(delta_idx: int) -> void:
	_indice = posmod(_indice + delta_idx, Cat.CANTIDAD_TIPOS)
	_mostrar_modelo(_indice)

func _mostrar_modelo(id: int) -> void:
	var def: Dictionary = Cat.obtener(id)
	var perfil: Dictionary = Perfiles.obtener_perfil(def)
	var mesh: ArrayMesh = _taller.modelo(id, _semilla)
	_mesh_inst.mesh = mesh

	var mat := ShaderMaterial.new()
	mat.shader = preload("res://rendering/shaders/chapa.gdshader")
	_mesh_inst.material_override = mat

	var caja: AABB = mesh.get_aabb()
	var rest: Dictionary = perfil.restricciones
	var vias: String = ", ".join(perfil.vias_permitidas)
	_label.text = (
		"[%02d/%02d] %s (forma: %s)\n"
		+ "Categoría: %s | Familia: %s | Tráfico civil: %s\n"
		+ "Dimensiones: largo=%.2fm, batalla=%.2fm, ancho=%.2fm, techo=%.2fm\n"
		+ "AABB real: %.2f x %.2f x %.2f m (y_min=%.3f)\n"
		+ "Compatibilidad: ancho_min=%.2fm | radio_giro=%.2fm | retorno=%s\n"
		+ "Vías permitidas: %s\n"
		+ "Restricciones: altura_libre>=%.2fm | solo_bus=%s | emergencia=%s"
	) % [
		id, Cat.CANTIDAD_TIPOS - 1, def.nombre, def.forma,
		perfil.categoria, def.familia, str(def.trafico),
		def.largo, def.batalla, float(def.w) * 2.0, def.techo,
		caja.size.x, caja.size.y, caja.size.z, caja.position.y,
		perfil.anchura_minima, perfil.radio_giro, str(perfil.capacidad_retorno),
		vias,
		rest.requiere_altura_libre, str(rest.solo_rutas_bus), str(rest.prioridad_emergencia),
	]
