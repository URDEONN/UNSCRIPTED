extends Node3D
class_name VentanaFuncional
## Ventana funcional con marco, cristal translúcido bidireccional, apertura corredera opcional
## e identificadores/estados preparados para futura rotura o destrucción (Sprint 03D — Sección 12).

signal estado_cambiado(ventana_id: String, abierta: bool)

var ventana_id: String = ""
var edificio_id: int = -1
var nivel: int = 0
var ancho: float = 1.35
var alto: float = 1.15
var antepecho: float = 0.90
var abrible: bool = true
var abierta: bool = false

# Preparación para futura destrucción física de cristales
var integridad_cristal: float = 1.0
var cristal_roto: bool = false

var _hoja_movil: Node3D = null
var _colision_hoja: CollisionShape3D = null
var _offset_objetivo_x: float = 0.0


func configurar(cfg: Dictionary) -> void:
	ventana_id = str(cfg.get("id", "ventana"))
	edificio_id = int(cfg.get("edificio_id", -1))
	nivel = int(cfg.get("nivel", 0))
	ancho = maxf(0.55, float(cfg.get("ancho", 1.35)))
	alto = maxf(0.45, float(cfg.get("alto", 1.15)))
	antepecho = maxf(0.10, float(cfg.get("antepecho", 0.90)))
	abrible = bool(cfg.get("abrible", true))
	var col_marco: Color = cfg.get("color_marco", Color(0.88, 0.87, 0.84))
	var col_vidrio: Color = cfg.get("color_vidrio", Color(0.70, 0.85, 0.94, 0.24))

	_construir(col_marco, col_vidrio)
	establecer_abierta(bool(cfg.get("abierta", false)), true)


func _construir(col_marco: Color, col_vidrio: Color) -> void:
	for ch: Node in get_children():
		ch.queue_free()

	var mat_marco := StandardMaterial3D.new()
	mat_marco.albedo_color = col_marco
	mat_marco.roughness = 0.62

	var mat_vidrio := StandardMaterial3D.new()
	mat_vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_vidrio.albedo_color = Color(col_vidrio.r, col_vidrio.g, col_vidrio.b, clampf(col_vidrio.a, 0.16, 0.34))
	mat_vidrio.roughness = 0.08
	mat_vidrio.metallic = 0.10
	mat_vidrio.cull_mode = BaseMaterial3D.CULL_DISABLED

	var esp := 0.05
	var prof := 0.12
	var marco := Node3D.new()
	marco.name = "MarcoVentana"
	add_child(marco)

	_caja(marco, Vector3(ancho, esp, prof), Vector3(0.0, esp * 0.5, 0.0), mat_marco, true)
	_caja(marco, Vector3(ancho, esp, prof), Vector3(0.0, alto - esp * 0.5, 0.0), mat_marco, true)
	_caja(marco, Vector3(esp, alto, prof), Vector3(-ancho * 0.5 + esp * 0.5, alto * 0.5, 0.0), mat_marco, true)
	_caja(marco, Vector3(esp, alto, prof), Vector3(ancho * 0.5 - esp * 0.5, alto * 0.5, 0.0), mat_marco, true)
	# Alféizar exterior/interior discreto.
	_caja(marco, Vector3(ancho + 0.08, 0.04, prof + 0.08), Vector3(0.0, 0.0, 0.0), mat_marco, true)

	var w_util := maxf(0.30, ancho - esp * 2.0)
	var h_util := maxf(0.30, alto - esp * 2.0)

	# Hoja izquierda fija + hoja derecha corredera.
	var cristal_fijo := _caja(marco, Vector3(w_util * 0.51, h_util, 0.018), Vector3(-w_util * 0.245, alto * 0.5, -0.012), mat_vidrio, false)
	cristal_fijo.name = "CristalFijo"

	_hoja_movil = Node3D.new()
	_hoja_movil.name = "HojaCorredera"
	_hoja_movil.position = Vector3(w_util * 0.245, alto * 0.5, 0.014)
	add_child(_hoja_movil)
	_caja(_hoja_movil, Vector3(w_util * 0.51, h_util, 0.018), Vector3.ZERO, mat_vidrio, false)
	_caja(_hoja_movil, Vector3(0.035, h_util, 0.038), Vector3(-w_util * 0.245, 0.0, 0.0), mat_marco, false)

	var sb := StaticBody3D.new()
	sb.name = "ColisionVentana"
	sb.collision_layer = 1
	sb.collision_mask = 0
	_colision_hoja = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ancho, alto, 0.10)
	_colision_hoja.shape = box
	_colision_hoja.position = Vector3(0.0, alto * 0.5, 0.0)
	sb.add_child(_colision_hoja)
	add_child(sb)


func alternar(instantaneo: bool = false) -> bool:
	if not abrible:
		return abierta
	establecer_abierta(not abierta, instantaneo)
	return abierta


func establecer_abierta(nuevo: bool, instantaneo: bool = false) -> void:
	abierta = nuevo and abrible
	var w_util := maxf(0.30, ancho - 0.10)
	_offset_objetivo_x = (-w_util * 0.22) if abierta else (w_util * 0.245)
	if _hoja_movil != null and (instantaneo or not is_inside_tree()):
		_hoja_movil.position.x = _offset_objetivo_x
		set_process(false)
	else:
		set_process(true)
	estado_cambiado.emit(ventana_id, abierta)


func obtener_etiqueta_accion() -> String:
	return "Cerrar ventana" if abierta else "Abrir ventana"


func centro_interaccion_mundo() -> Vector3:
	return global_transform * Vector3(0.0, alto * 0.5, 0.0)


func _process(dt: float) -> void:
	if _hoja_movil == null:
		set_process(false)
		return
	_hoja_movil.position.x = move_toward(_hoja_movil.position.x, _offset_objetivo_x, 1.8 * dt)
	if is_equal_approx(_hoja_movil.position.x, _offset_objetivo_x):
		_hoja_movil.position.x = _offset_objetivo_x
		set_process(false)


static func _caja(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material, sombra: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)
	return mi
