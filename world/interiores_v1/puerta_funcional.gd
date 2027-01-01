extends Node3D
class_name PuertaFuncional
## Puerta o portón funcional con marco, hoja, bisagra real y colisión solidaria a la hoja (Sprint 03D).
## - Al abrirse gira naturalmente alrededor del eje de la bisagra sin dejar colisiones invisibles
##   en el vano y eligiendo/respetando un sentido de apertura que no golpee al personaje ni a muros.

signal estado_cambiado(puerta_id: String, abierta: bool)

var puerta_id: String = ""
var edificio_id: int = -1
var nivel: int = 0
var es_porton: bool = false
var es_exterior: bool = false
var ancho: float = 0.96
var alto: float = 2.12
var grosor_hoja: float = 0.055
var angulo_apertura_deg: float = 88.0
var sentido_preferido: float = 1.0 # +1 o -1
var sentido_fijo: bool = false

var abierta: bool = false
var _angulo_actual: float = 0.0
var _angulo_objetivo: float = 0.0
var _bisagra: Node3D = null
var _colision_hoja: StaticBody3D = null


func configurar(cfg: Dictionary) -> void:
	puerta_id = str(cfg.get("id", "puerta"))
	edificio_id = int(cfg.get("edificio_id", -1))
	nivel = int(cfg.get("nivel", 0))
	es_porton = bool(cfg.get("es_porton", false))
	es_exterior = bool(cfg.get("es_exterior", false))
	ancho = maxf(0.65, float(cfg.get("ancho", 1.0 if es_exterior else 0.86)))
	alto = maxf(1.20, float(cfg.get("alto", 1.55 if es_porton else 2.12)))
	grosor_hoja = clampf(float(cfg.get("grosor_hoja", 0.055)), 0.035, 0.14)
	angulo_apertura_deg = clampf(float(cfg.get("angulo_deg", 88.0)), 60.0, 110.0)
	sentido_preferido = -1.0 if float(cfg.get("sentido", 1.0)) < 0.0 else 1.0
	sentido_fijo = bool(cfg.get("sentido_fijo", false))

	var col_marco: Color = cfg.get("color_marco", Color(0.86, 0.84, 0.79))
	var col_hoja: Color = cfg.get("color_hoja", Color(0.38, 0.25, 0.16))

	_construir_geometria(col_marco, col_hoja)
	var ab_ini := bool(cfg.get("abierta", false))
	establecer_abierta(ab_ini, true)


func _construir_geometria(col_marco: Color, col_hoja: Color) -> void:
	for ch: Node in get_children():
		ch.queue_free()

	var mat_marco := StandardMaterial3D.new()
	mat_marco.albedo_color = col_marco
	mat_marco.roughness = 0.78

	var mat_hoja := StandardMaterial3D.new()
	mat_hoja.albedo_color = col_hoja
	mat_hoja.roughness = 0.65

	var mat_herraje := StandardMaterial3D.new()
	mat_herraje.albedo_color = Color(0.74, 0.72, 0.66)
	mat_herraje.metallic = 0.55
	mat_herraje.roughness = 0.35

	var marco := Node3D.new()
	marco.name = "Marco"
	add_child(marco)

	var esp_jamba := 0.055
	var prof_marco := maxf(0.14, grosor_hoja + 0.08)
	_agregar_caja(marco, Vector3(esp_jamba, alto, prof_marco), Vector3(-ancho * 0.5 + esp_jamba * 0.5, alto * 0.5, 0.0), mat_marco)
	_agregar_caja(marco, Vector3(esp_jamba, alto, prof_marco), Vector3(ancho * 0.5 - esp_jamba * 0.5, alto * 0.5, 0.0), mat_marco)
	if not es_porton:
		_agregar_caja(marco, Vector3(ancho, esp_jamba, prof_marco), Vector3(0.0, alto - esp_jamba * 0.5, 0.0), mat_marco)

	var ancho_hoja := maxf(0.45, ancho - esp_jamba * 2.0 - 0.01)
	var alto_hoja := alto - (0.06 if es_porton else (esp_jamba + 0.015))

	_bisagra = Node3D.new()
	_bisagra.name = "Bisagra"
	_bisagra.position = Vector3(-ancho_hoja * 0.5, 0.02 if es_porton else 0.005, 0.0)
	add_child(_bisagra)

	if es_porton:
		# Reja/portón residencial permeable a la vista pero sólido cuando está cerrado.
		_agregar_caja(_bisagra, Vector3(ancho_hoja, 0.08, grosor_hoja), Vector3(ancho_hoja * 0.5, 0.14, 0.0), mat_hoja)
		_agregar_caja(_bisagra, Vector3(ancho_hoja, 0.08, grosor_hoja), Vector3(ancho_hoja * 0.5, alto_hoja - 0.10, 0.0), mat_hoja)
		var n_barras := maxi(4, int(round(ancho_hoja / 0.16)))
		for i in n_barras:
			var tx := (float(i) + 0.5) / float(n_barras) * ancho_hoja
			_agregar_caja(_bisagra, Vector3(0.035, alto_hoja - 0.12, grosor_hoja * 0.8), Vector3(tx, alto_hoja * 0.5, 0.0), mat_hoja)
	else:
		var hoja_mi := _agregar_caja(_bisagra, Vector3(ancho_hoja, alto_hoja, grosor_hoja), Vector3(ancho_hoja * 0.5, alto_hoja * 0.5, 0.0), mat_hoja)
		hoja_mi.name = "Hoja"

	# Manilla en ambos lados de la hoja.
	_agregar_caja(_bisagra, Vector3(0.11, 0.035, grosor_hoja + 0.08), Vector3(ancho_hoja - 0.10, minf(1.02, alto_hoja * 0.55), 0.0), mat_herraje)

	_colision_hoja = StaticBody3D.new()
	_colision_hoja.name = "ColisionHoja"
	_colision_hoja.collision_layer = 1
	_colision_hoja.collision_mask = 0
	_colision_hoja.set_meta("puerta_id", puerta_id)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ancho_hoja, alto_hoja, maxf(0.08, grosor_hoja))
	cs.shape = box
	cs.position = Vector3(ancho_hoja * 0.5, alto_hoja * 0.5, 0.0)
	_colision_hoja.add_child(cs)
	_bisagra.add_child(_colision_hoja)


func alternar(pos_actor_mundo: Vector3 = Vector3.INF, instantaneo: bool = false) -> bool:
	establecer_abierta(not abierta, instantaneo, pos_actor_mundo)
	return abierta


func establecer_abierta(nuevo_estado: bool, instantaneo: bool = false, pos_actor_mundo: Vector3 = Vector3.INF) -> void:
	abierta = nuevo_estado
	if abierta:
		var signo := sentido_preferido
		if not sentido_fijo and pos_actor_mundo != Vector3.INF and is_inside_tree():
			# Abrir alejándose del personaje para no empujarlo ni atravesarlo.
			var rel := global_transform.affine_inverse() * pos_actor_mundo
			# Con bisagra en -X: rotación +Y mueve la hoja hacia -Z; rotación -Y mueve hacia +Z.
			signo = 1.0 if rel.z >= 0.0 else -1.0
		_angulo_objetivo = deg_to_rad(angulo_apertura_deg * signo)
	else:
		_angulo_objetivo = 0.0

	if instantaneo or not is_inside_tree():
		_angulo_actual = _angulo_objetivo
		if _bisagra != null:
			_bisagra.rotation.y = _angulo_actual
		set_process(false)
	else:
		set_process(true)

	estado_cambiado.emit(puerta_id, abierta)


func obtener_etiqueta_accion() -> String:
	if es_porton:
		return "Cerrar portón" if abierta else "Abrir portón"
	return "Cerrar puerta" if abierta else "Abrir puerta"


func centro_interaccion_mundo() -> Vector3:
	return global_transform * Vector3(0.0, minf(1.05, alto * 0.5), 0.0)


func _process(dt: float) -> void:
	if _bisagra == null:
		set_process(false)
		return
	var vel_rad := deg_to_rad(300.0) * dt
	_angulo_actual = move_toward(_angulo_actual, _angulo_objetivo, vel_rad)
	_bisagra.rotation.y = _angulo_actual
	if is_equal_approx(_angulo_actual, _angulo_objetivo):
		_bisagra.rotation.y = _angulo_objetivo
		set_process(false)


static func _agregar_caja(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	padre.add_child(mi)
	return mi
