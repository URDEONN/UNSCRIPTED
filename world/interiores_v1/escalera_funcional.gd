extends Node3D
class_name EscaleraFuncional
## Escalera interior funcional con peldaños 3D, baranda lateral y rampa de colisión suave
## coherente con la geometría de peldaños y el hueco de entrepiso (Sprint 03D — Sección 13).
## Convención local:
##   - Arranque inferior (nivel 0) en `z = +largo * 0.5`, `y = 0.0`.
##   - Desembarco superior (nivel 1) en `z = -largo * 0.5`, `y = altura`.

var escalera_id: String = "escalera_0"
var ancho: float = 1.12
var largo: float = 3.24
var altura: float = 2.92
var peldanos: int = 15


func configurar(cfg: Dictionary) -> void:
	escalera_id = str(cfg.get("id", "escalera_0"))
	ancho = maxf(0.92, float(cfg.get("ancho", 1.12)))
	largo = maxf(2.60, float(cfg.get("largo", 3.24)))
	altura = maxf(2.20, float(cfg.get("altura", 2.92)))
	peldanos = maxi(10, int(cfg.get("peldanos", ceili(altura / 0.19))))
	var col_madera: Color = cfg.get("color_peldano", Color(0.52, 0.36, 0.24))
	var col_estructura: Color = cfg.get("color_estructura", Color(0.28, 0.27, 0.29))
	_construir(col_madera, col_estructura)


func punto_entrada_inferior_local() -> Vector3:
	return Vector3(0.0, 0.0, largo * 0.5 + 0.48)


func punto_salida_superior_local() -> Vector3:
	return Vector3(0.0, altura, -largo * 0.5 - 0.48)


func _construir(col_madera: Color, col_estructura: Color) -> void:
	for ch: Node in get_children():
		ch.queue_free()

	var mat_mad := StandardMaterial3D.new()
	mat_mad.albedo_color = col_madera
	mat_mad.roughness = 0.66

	var mat_est := StandardMaterial3D.new()
	mat_est.albedo_color = col_estructura
	mat_est.roughness = 0.55

	var huella := largo / float(peldanos)
	var contrahuella := altura / float(peldanos)

	var visual := Node3D.new()
	visual.name = "GeometriaPeldanos"
	add_child(visual)

	for i in peldanos:
		var z_c := largo * 0.5 - (float(i) + 0.5) * huella
		var y_top := float(i + 1) * contrahuella
		# Peldaño + contrahuella sólida para lectura limpia en primera y tercera persona.
		_caja(visual, Vector3(ancho, 0.045, huella + 0.025), Vector3(0.0, y_top - 0.0225, z_c), mat_mad)
		_caja(visual, Vector3(ancho - 0.06, contrahuella, 0.03), Vector3(0.0, y_top - contrahuella * 0.5, z_c + huella * 0.48), mat_est)

	# Limoneras laterales y pasamanos para evitar caída accidental al hueco.
	var hipotenusa := sqrt(largo * largo + altura * altura)
	var ang_rampa := atan2(altura, largo)
	for lado: float in [-1.0, 1.0]:
		var x_b := lado * (ancho * 0.5 - 0.03)
		var lim := _caja(visual, Vector3(0.05, 0.16, hipotenusa), Vector3(x_b, altura * 0.5 - 0.06, 0.0), mat_est)
		lim.rotation.x = ang_rampa
		var pas := _caja(visual, Vector3(0.045, 0.045, hipotenusa), Vector3(x_b, altura * 0.5 + 0.88, 0.0), mat_mad)
		pas.rotation.x = ang_rampa
		for p_i in [0, peldanos / 2, peldanos - 1]:
			var z_p := largo * 0.5 - (float(p_i) + 0.5) * huella
			var y_p := float(p_i + 1) * contrahuella
			_caja(visual, Vector3(0.035, 0.88, 0.035), Vector3(x_b, y_p + 0.44, z_p), mat_est)

	# Rampa de colisión continua + barandas laterales de seguridad.
	var sb := StaticBody3D.new()
	sb.name = "ColisionEscalera"
	sb.collision_layer = 1
	sb.collision_mask = 0

	var esp_rampa := 0.34
	var cs_rampa := CollisionShape3D.new()
	var box_rampa := BoxShape3D.new()
	box_rampa.size = Vector3(ancho, esp_rampa, hipotenusa + 0.24)
	cs_rampa.shape = box_rampa
	# Alinear la cara superior de la rampa con las aristas de los peldaños.
	var normal_perp := Vector3(0.0, cos(ang_rampa), sin(ang_rampa))
	cs_rampa.position = Vector3(0.0, altura * 0.5, 0.0) - normal_perp * (esp_rampa * 0.5)
	cs_rampa.rotation.x = ang_rampa
	sb.add_child(cs_rampa)

	for lado2: float in [-1.0, 1.0]:
		var cs_lat := CollisionShape3D.new()
		var box_lat := BoxShape3D.new()
		box_lat.size = Vector3(0.06, 1.05, hipotenusa)
		cs_lat.shape = box_lat
		cs_lat.position = Vector3(lado2 * (ancho * 0.5 + 0.02), altura * 0.5 + 0.45, 0.0)
		cs_lat.rotation.x = ang_rampa
		sb.add_child(cs_lat)

	add_child(sb)


static func _caja(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	padre.add_child(mi)
	return mi
