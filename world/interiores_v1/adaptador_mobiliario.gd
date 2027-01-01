extends RefCounted
class_name AdaptadorMobiliario
## Adaptador de mobiliario interior compatible con la entrega paralela de Devin (Sprint 03D — Sección 15).
## - NO utiliza `preload` obligatorio hacia `res://world/mobiliario_v1/catalogo_mobiliario.gd`.
## - Detecta dinámicamente mediante `ResourceLoader.exists(...)` si el catálogo definitivo de Devin
##   está instalado; si no, o para cualquier identificador faltante, delega al proveedor provisional.

const RUTA_CATALOGO_DEVIN := "res://world/mobiliario_v1/catalogo_mobiliario.gd"
const ProveedorProvisionalScript := preload("res://world/interiores_v1/proveedor_mobiliario_provisional.gd")

var _catalogo_devin: RefCounted = null
var _provisional := ProveedorProvisionalScript.new()
var usando_catalogo_devin: bool = false


func _init() -> void:
	recargar_proveedor()


func recargar_proveedor() -> void:
	_catalogo_devin = null
	usando_catalogo_devin = false
	if ResourceLoader.exists(RUTA_CATALOGO_DEVIN):
		var scr: Variant = load(RUTA_CATALOGO_DEVIN)
		if scr is Script and (scr as Script).can_instantiate():
			var inst: Variant = (scr as Script).new()
			if inst is RefCounted and (inst as RefCounted).has_method("construir") and (inst as RefCounted).has_method("descriptor"):
				_catalogo_devin = inst as RefCounted
				usando_catalogo_devin = true


func listar() -> Array[StringName]:
	if usando_catalogo_devin and _catalogo_devin != null and _catalogo_devin.has_method("listar"):
		var lista_ext: Variant = _catalogo_devin.call("listar")
		if lista_ext is Array and not (lista_ext as Array).is_empty():
			var unidos: Array[StringName] = []
			var vistos: Dictionary = {}
			for id_v: Variant in (lista_ext as Array):
				var sn := StringName(str(id_v))
				vistos[sn] = true
				unidos.append(sn)
			for sn_p: StringName in _provisional.listar():
				if not vistos.has(sn_p):
					unidos.append(sn_p)
			return unidos
	return _provisional.listar()


func descriptor(id: StringName) -> Dictionary:
	if usando_catalogo_devin and _catalogo_devin != null:
		var d: Variant = _catalogo_devin.call("descriptor", id)
		if d is Dictionary and not (d as Dictionary).is_empty():
			return d as Dictionary
	return _provisional.descriptor(id)


func construir(id: StringName, variante: int = 0, lod: int = 0) -> Node3D:
	if usando_catalogo_devin and _catalogo_devin != null:
		var n_v: Variant = _catalogo_devin.call("construir", id, variante, lod)
		if n_v is Node3D and is_instance_valid(n_v):
			var nodo := n_v as Node3D
			_asegurar_colision_si_corresponde(nodo, id)
			return nodo
	return _provisional.construir(id, variante, lod)


func _asegurar_colision_si_corresponde(nodo: Node3D, id: StringName) -> void:
	for ch: Node in nodo.get_children():
		if ch is StaticBody3D:
			return
	var desc := descriptor(id)
	var cat := str(desc.get("categoria", ""))
	if cat in ["asiento"] and String(id) == "silla_01":
		return
	var dims: Vector3 = desc.get("dimensiones_m", Vector3(0.6, 0.8, 0.6))
	var sb := StaticBody3D.new()
	sb.name = "ColisionMuebleAdaptada"
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(0.2, dims.x - 0.06), maxf(0.3, dims.y), maxf(0.2, dims.z - 0.06))
	cs.shape = box
	cs.position = Vector3(0.0, dims.y * 0.5, 0.0)
	sb.add_child(cs)
	nodo.add_child(sb)
