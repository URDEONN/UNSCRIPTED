extends Node3D

const Captura = preload("res://core/persistence/captura.gd")

var pausado: bool = false
var fase: float = 0.0
@onready var movil: MeshInstance3D = $Movil
@onready var interfaz: CanvasLayer = $Interfaz


func _ready() -> void:
	var marfil := _material("e5e4cf")
	var naranja := _material("dc6038")
	var azul := _material("176477")
	for i in 6:
		_caja(Vector3(i - 2.5, 0.012, 5.45), Vector3(1, 0.024, 0.22), marfil if i % 2 else azul)
	for i in 3:
		var h: float = i + 1
		_caja(Vector3(-2.2 + 1.55 * i, h / 2, -0.85), Vector3(1.25, h, 1.25), [marfil, azul, naranja][i])
	for i in 4:
		var cilindro := CylinderMesh.new()
		cilindro.top_radius = 0.34
		cilindro.bottom_radius = 0.34
		cilindro.height = 0.42
		_agregar(cilindro, Vector3(5.65, i * 0.42 + 0.21, -3.8), marfil if i % 2 else naranja)
	print("UNSCRIPTED_DIAGNOSTICO_OK")


func _material(hex: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	return mat


func _caja(centro: Vector3, medidas: Vector3, mat: Material) -> void:
	var caja := BoxMesh.new()
	caja.size = medidas
	_agregar(caja, centro, mat)


func _agregar(malla: Mesh, centro: Vector3, mat: Material) -> void:
	var objeto := MeshInstance3D.new()
	objeto.mesh = malla
	objeto.material_override = mat
	objeto.position = centro
	add_child(objeto)


func _process(delta: float) -> void:
	if not pausado:
		fase = fmod(fase + delta * 0.8, TAU)
		movil.position = Vector3(cos(fase) * 4.0, 0.55, sin(fase) * 3.35)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE:
			pausado = not pausado
		KEY_F1:
			interfaz.panel.visible = not interfaz.panel.visible
		KEY_F2:
			interfaz.visible = not interfaz.visible
		KEY_F5:
			var archivo := "res://captures/diagnostics/%s_diagnostico_F5_%d.png" % [
				Time.get_datetime_string_from_system().replace(":", "-"), Time.get_ticks_msec()]
			Captura.guardar(get_viewport(), archivo)
		KEY_ESCAPE:
			get_tree().quit()
		_:
			return
	get_viewport().set_input_as_handled()
