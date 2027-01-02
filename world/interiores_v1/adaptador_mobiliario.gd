extends RefCounted
class_name AdaptadorMobiliario
## Adaptador de mobiliario interior conectado al catálogo procedural de 91 objetos de Devin (Sprint 03D + 03E).
## - Detecta dinámicamente `res://world/mobiliario_v1/catalogo_mobiliario.gd` sin `preload` rígido.
## - Normaliza colisiones (`CollisionShape3D` hijos directos -> `StaticBody3D` en capa 1 para muebles sólidos),
##   orientación de respaldos (`silla_01..04` hacia +Z / frente -Z) y piezas móviles (`pieza`/`eje`),
##   pantalla emisiva de televisores y encendido de lámparas de pie/mesa.

const RUTA_CATALOGO_DEVIN := "res://world/mobiliario_v1/catalogo_mobiliario.gd"
const ProveedorProvisionalScript := preload("res://world/interiores_v1/proveedor_mobiliario_provisional.gd")

const SILLAS_RESPALDO_Z_NEG := [
	&"silla_01",
	&"silla_02",
	&"silla_03",
	&"silla_04",
]

const PREFIJOS_SIN_COLISION_SOLIDA := [
	"alfombra_",
	"lampara_techo_",
	"lampara_mesa_",
	"planta_interior_02",
	"cuadro_",
	"cortinas_",
	"mueble_aereo_",
	"microondas_",
]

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


func cantidad_catalogo_principal() -> int:
	if usando_catalogo_devin and _catalogo_devin != null and _catalogo_devin.has_method("listar"):
		var l: Variant = _catalogo_devin.call("listar")
		if l is Array:
			return (l as Array).size()
	return 0


func descriptor(id: StringName) -> Dictionary:
	if usando_catalogo_devin and _catalogo_devin != null:
		var d: Variant = _catalogo_devin.call("descriptor", id)
		if d is Dictionary and not (d as Dictionary).is_empty():
			return d as Dictionary
	return _provisional.descriptor(id)


func huella_de(id: StringName) -> Vector2:
	var desc := descriptor(id)
	if desc.has("huella_xz") and desc["huella_xz"] is Vector2:
		return desc["huella_xz"] as Vector2
	if desc.has("dimensiones_m") and desc["dimensiones_m"] is Vector3:
		var dm := desc["dimensiones_m"] as Vector3
		return Vector2(dm.x, dm.z)
	return Vector2(0.6, 0.6)


func construir(id: StringName, variante: int = 0, lod: int = 0) -> Node3D:
	if usando_catalogo_devin and _catalogo_devin != null:
		var d_chk: Variant = _catalogo_devin.call("descriptor", id)
		if d_chk is Dictionary and not (d_chk as Dictionary).is_empty():
			var n_v: Variant = _catalogo_devin.call("construir", id, variante, lod)
			if n_v is Node3D and is_instance_valid(n_v):
				var nodo := n_v as Node3D
				_normalizar_orientacion_modelo(nodo, id)
				_asegurar_colision_si_corresponde(nodo, id, d_chk as Dictionary)
				return nodo
	return _provisional.construir(id, variante, lod)


func _normalizar_orientacion_modelo(nodo: Node3D, id: StringName) -> void:
	# En `sillas.gd` de 03E, `silla_01..04` construyen el respaldo en -Z mientras los otros 87 modelos
	# y el contrato de Sección 15 definen frente -Z y respaldo en +Z. Rotar su malla 180° preserva
	# `anclaje_asiento` mirando hacia -Z con la espalda apoyada en el respaldo (+Z).
	if not (id in SILLAS_RESPALDO_Z_NEG):
		return
	var giro_pi := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	for ch: Node in nodo.get_children():
		if ch is MeshInstance3D or ch is CollisionShape3D:
			var n3 := ch as Node3D
			n3.transform = giro_pi * n3.transform


func _asegurar_colision_si_corresponde(nodo: Node3D, id: StringName, desc: Dictionary) -> void:
	for ch_prev: Node in nodo.get_children():
		if ch_prev is StaticBody3D:
			return

	var formas_directas: Array[CollisionShape3D] = []
	for ch: Node in nodo.get_children():
		if ch is CollisionShape3D:
			formas_directas.append(ch as CollisionShape3D)

	var id_str := String(id)
	var cat := str(desc.get("categoria", ""))
	var omitir_colision := (cat in ["silla", "asiento"])
	if not omitir_colision:
		for pref: String in PREFIJOS_SIN_COLISION_SOLIDA:
			if id_str.begins_with(pref):
				omitir_colision = true
				break

	if omitir_colision:
		for cs_rem: CollisionShape3D in formas_directas:
			nodo.remove_child(cs_rem)
			cs_rem.queue_free()
		return

	var sb := StaticBody3D.new()
	sb.name = "ColisionMueble03E"
	sb.collision_layer = 1
	sb.collision_mask = 0

	if not formas_directas.is_empty():
		for cs_mov: CollisionShape3D in formas_directas:
			var xf_local := cs_mov.transform
			nodo.remove_child(cs_mov)
			cs_mov.transform = xf_local
			sb.add_child(cs_mov)
	else:
		var dims: Vector3 = desc.get("dimensiones_m", Vector3(0.6, 0.8, 0.6))
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(0.18, dims.x - 0.04), maxf(0.24, dims.y), maxf(0.18, dims.z - 0.04))
		cs.shape = box
		cs.position = Vector3(0.0, dims.y * 0.5, 0.0)
		sb.add_child(cs)

	nodo.add_child(sb)


static func aplicar_estado_secundario(nodo_mueble: Node3D, activo: bool) -> void:
	if nodo_mueble == null or not is_instance_valid(nodo_mueble):
		return
	nodo_mueble.set_meta("estado_secundario", activo)
	var cat_id := str(nodo_mueble.get_meta("catalogo_id", nodo_mueble.name))

	# 1. Piezas móviles articuladas del catálogo 03E (puertas de refrigerador, tapas de inodoro, hornos, muebles).
	var movio_pieza := false
	for ch: Node in nodo_mueble.get_children():
		if ch is Node3D and ch.has_meta("pieza"):
			var piv := ch as Node3D
			if not piv.has_meta("_basis_base_03d"):
				piv.set_meta("_basis_base_03d", piv.transform.basis)
			var base_b: Basis = piv.get_meta("_basis_base_03d")
			if not activo:
				piv.transform.basis = base_b
			else:
				var eje := str(piv.get_meta("eje", "y"))
				var nom_p := str(piv.get_meta("pieza", ""))
				if eje == "x":
					var ang_x := deg_to_rad(96.0) if nom_p.contains("inodoro") else deg_to_rad(74.0)
					piv.transform.basis = base_b * Basis(Vector3.RIGHT, ang_x)
				elif eje == "z":
					piv.transform.basis = base_b * Basis(Vector3.BACK, deg_to_rad(74.0))
				else:
					piv.transform.basis = base_b * Basis(Vector3.UP, deg_to_rad(78.0))
			movio_pieza = true

	# 2. Televisores 03E: pantalla emisiva sobre `anclaje_pantalla`.
	if cat_id.begins_with("televisor_"):
		var pant := nodo_mueble.get_node_or_null("PantallaEncendida03E") as MeshInstance3D
		if activo:
			if pant == null:
				pant = MeshInstance3D.new()
				pant.name = "PantallaEncendida03E"
				var qm := BoxMesh.new()
				var desc_tv: Dictionary = nodo_mueble.get_meta("descriptor", {}) if nodo_mueble.has_meta("descriptor") else {}
				var dm_tv: Vector3 = desc_tv.get("dimensiones_m", Vector3(1.05, 0.72, 0.25))
				qm.size = Vector3(clampf(dm_tv.x - 0.12, 0.55, 1.25), clampf(dm_tv.y * 0.52, 0.36, 0.68), 0.008)
				pant.mesh = qm
				var mat_p := StandardMaterial3D.new()
				mat_p.albedo_color = Color(0.22, 0.56, 0.86)
				mat_p.emission_enabled = true
				mat_p.emission = Color(0.20, 0.52, 0.88)
				mat_p.emission_energy_multiplier = 1.45
				mat_p.roughness = 0.22
				pant.material_override = mat_p
				var mk_p := nodo_mueble.get_node_or_null("anclaje_pantalla") as Node3D
				pant.position = (mk_p.position + Vector3(0.0, 0.0, -0.008)) if mk_p != null else Vector3(0.0, 0.68, -0.04)
				nodo_mueble.add_child(pant)
			pant.visible = true
		elif pant != null:
			pant.visible = false
		return

	# 3. Lámparas de pie y de mesa 03E: luz cálida puntual en `anclaje_luz`.
	if cat_id.begins_with("lampara_pie_") or cat_id.begins_with("lampara_mesa_"):
		var omni := nodo_mueble.get_node_or_null("LuzLampara03E") as OmniLight3D
		if activo:
			if omni == null:
				omni = OmniLight3D.new()
				omni.name = "LuzLampara03E"
				omni.light_color = Color(1.0, 0.90, 0.72)
				omni.omni_range = 4.6
				omni.shadow_enabled = false
				var mk_l := nodo_mueble.get_node_or_null("anclaje_luz") as Node3D
				omni.position = mk_l.position if mk_l != null else Vector3(0.0, 1.25, 0.0)
				nodo_mueble.add_child(omni)
			omni.visible = true
			omni.light_energy = 0.95
		elif omni != null:
			omni.visible = false
			omni.light_energy = 0.0
		return

	if not movio_pieza:
		ProveedorProvisionalScript.aplicar_estado_secundario(nodo_mueble, activo)


func limpiar_caches() -> void:
	if ResourceLoader.exists("res://world/mobiliario_v1/modelos/catalogo_datos.gd"):
		var scr_d: Variant = load("res://world/mobiliario_v1/modelos/catalogo_datos.gd")
		if scr_d != null and scr_d.has_method("limpiar_cache"):
			scr_d.call("limpiar_cache")
