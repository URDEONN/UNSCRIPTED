extends Node3D

@export_range(10.0, 85.0) var inclinacion: float = 35.0
@export var giro: float = 32.0
@onready var camara: Camera3D = $Camara


func _ready() -> void:
	orientar(giro, inclinacion)


func orientar(angulo: float, elevacion: float) -> void:
	giro = wrapf(angulo, -180.0, 180.0)
	inclinacion = clampf(elevacion, 10.0, 85.0)
	rotation_degrees = Vector3(-inclinacion, giro, 0.0)


func _process(delta: float) -> void:
	var rotar: float = float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var x: float = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var z: float = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	if rotar != 0:
		orientar(giro + rotar * delta * 58.0, inclinacion)
	if x != 0 or z != 0:
		var direccion := Vector3(x, 0, z).normalized().rotated(Vector3.UP, rotation.y)
		position += direccion * delta * camara.size * 0.45


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camara.size = maxf(4.0, camara.size / 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camara.size = minf(60.0, camara.size * 1.12)
