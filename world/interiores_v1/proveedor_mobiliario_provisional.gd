extends RefCounted
class_name ProveedorMobiliarioProvisional
## Proveedor provisional de mobiliario interior (Sprint 03D — Sección 15).
## Implementa exactamente el contrato acordado con Devin (`listar`, `descriptor`, `construir`)
## en nuestro propio directorio (`world/interiores_v1/`) mientras se integra `world/mobiliario_v1/`.
## Convenciones:
##   - Eje Y hacia arriba.
##   - Frente local -Z.
##   - Origen centrado en la base (0, 0, 0).
##   - Unidades en metros.
##   - Anclajes en coordenadas locales.

const CATALOGO := {
	&"silla_01": {
		"id": "silla_01",
		"categoria": "asiento",
		"dimensiones_m": Vector3(0.46, 0.88, 0.46),
		"huella_xz": Vector2(0.46, 0.46),
		"interacciones": ["sentarse"],
		"colision_solida": false,
		"anclajes": {
			"asiento": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, -0.02)),
		},
	},
	&"mesa_comedor_01": {
		"id": "mesa_comedor_01",
		"categoria": "mesa",
		"dimensiones_m": Vector3(1.36, 0.76, 0.84),
		"huella_xz": Vector2(1.36, 0.84),
		"interacciones": [],
		"colision_solida": true,
		"anclajes": {},
	},
	&"sofa_01": {
		"id": "sofa_01",
		"categoria": "asiento",
		"dimensiones_m": Vector3(1.82, 0.84, 0.80),
		"huella_xz": Vector2(1.82, 0.80),
		"interacciones": ["sentarse"],
		"colision_solida": true,
		"anclajes": {
			"asiento": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.43, -0.06)),
			"asiento_izq": Transform3D(Basis.IDENTITY, Vector3(-0.48, 0.43, -0.06)),
			"asiento_der": Transform3D(Basis.IDENTITY, Vector3(0.48, 0.43, -0.06)),
		},
	},
	&"cama_simple_01": {
		"id": "cama_simple_01",
		"categoria": "cama",
		"dimensiones_m": Vector3(0.98, 0.58, 1.94),
		"huella_xz": Vector2(0.98, 1.94),
		"interacciones": ["acostarse"],
		"colision_solida": true,
		"anclajes": {
			"acostarse": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 0.05)),
		},
	},
	&"cama_doble_01": {
		"id": "cama_doble_01",
		"categoria": "cama",
		"dimensiones_m": Vector3(1.52, 0.60, 1.98),
		"huella_xz": Vector2(1.52, 1.98),
		"interacciones": ["acostarse"],
		"colision_solida": true,
		"anclajes": {
			"acostarse": Transform3D(Basis.IDENTITY, Vector3(-0.32, 0.54, 0.05)),
			"acostarse_der": Transform3D(Basis.IDENTITY, Vector3(0.32, 0.54, 0.05)),
		},
	},
	&"refrigerador_01": {
		"id": "refrigerador_01",
		"categoria": "electrodomestico",
		"dimensiones_m": Vector3(0.70, 1.76, 0.68),
		"huella_xz": Vector2(0.70, 0.68),
		"interacciones": ["abrir_refrigerador"],
		"colision_solida": true,
		"anclajes": {
			"frente": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.75)),
		},
	},
	&"cocina_01": {
		"id": "cocina_01",
		"categoria": "electrodomestico",
		"dimensiones_m": Vector3(0.64, 0.88, 0.62),
		"huella_xz": Vector2(0.64, 0.62),
		"interacciones": [],
		"colision_solida": true,
		"anclajes": {},
	},
	&"lavaplatos_01": {
		"id": "lavaplatos_01",
		"categoria": "cocina",
		"dimensiones_m": Vector3(1.12, 0.88, 0.60),
		"huella_xz": Vector2(1.12, 0.60),
		"interacciones": [],
		"colision_solida": true,
		"anclajes": {},
	},
	&"inodoro_01": {
		"id": "inodoro_01",
		"categoria": "bano",
		"dimensiones_m": Vector3(0.44, 0.76, 0.64),
		"huella_xz": Vector2(0.44, 0.64),
		"interacciones": ["sentarse"],
		"colision_solida": false,
		"anclajes": {
			"asiento": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -0.05)),
		},
	},
	&"lavamanos_01": {
		"id": "lavamanos_01",
		"categoria": "bano",
		"dimensiones_m": Vector3(0.58, 0.86, 0.46),
		"huella_xz": Vector2(0.58, 0.46),
		"interacciones": [],
		"colision_solida": true,
		"anclajes": {},
	},
	&"ducha_01": {
		"id": "ducha_01",
		"categoria": "bano",
		"dimensiones_m": Vector3(0.90, 2.02, 0.90),
		"huella_xz": Vector2(0.90, 0.90),
		"interacciones": [],
		"colision_solida": false,
		"anclajes": {},
	},
	&"armario_01": {
		"id": "armario_01",
		"categoria": "almacenaje",
		"dimensiones_m": Vector3(1.10, 1.98, 0.54),
		"huella_xz": Vector2(1.10, 0.54),
		"interacciones": [],
		"colision_solida": true,
		"anclajes": {},
	},
	&"escritorio_01": {
		"id": "escritorio_01",
		"categoria": "mesa",
		"dimensiones_m": Vector3(1.16, 0.75, 0.60),
		"huella_xz": Vector2(1.16, 0.60),
		"interacciones": [],
		"colision_solida": true,
		"anclajes": {},
	},
	&"televisor_01": {
		"id": "televisor_01",
		"categoria": "electronica",
		"dimensiones_m": Vector3(1.08, 0.96, 0.38),
		"huella_xz": Vector2(1.08, 0.38),
		"interacciones": ["encender_televisor"],
		"colision_solida": true,
		"anclajes": {},
	},
}

var _cache_mat: Dictionary = {}


func listar() -> Array[StringName]:
	var ids: Array[StringName] = []
	for k: StringName in CATALOGO.keys():
		ids.append(k)
	return ids


func descriptor(id: StringName) -> Dictionary:
	if not CATALOGO.has(id):
		return {}
	return (CATALOGO[id] as Dictionary).duplicate(true)


func construir(id: StringName, variante: int = 0, _lod: int = 0) -> Node3D:
	var desc := descriptor(id)
	if desc.is_empty():
		return null

	var raiz := Node3D.new()
	raiz.name = String(id)
	raiz.set_meta("mueble_id", String(id))
	raiz.set_meta("estado_secundario", false)

	var mad := _color_madera(variante)
	var tela := _color_tela(variante)
	var metal := Color(0.76, 0.78, 0.80)
	var porc := Color(0.93, 0.93, 0.95)
	var oscuro := Color(0.16, 0.17, 0.20)

	match id:
		&"silla_01":
			_caja(raiz, Vector3(0.44, 0.05, 0.43), Vector3(0.0, 0.43, 0.0), mad)
			_caja(raiz, Vector3(0.42, 0.42, 0.05), Vector3(0.0, 0.67, 0.19), mad)
			for sx: float in [-0.18, 0.18]:
				for sz: float in [-0.17, 0.17]:
					_caja(raiz, Vector3(0.05, 0.42, 0.05), Vector3(sx, 0.21, sz), mad.darkened(0.12))
		&"mesa_comedor_01":
			_caja(raiz, Vector3(1.36, 0.06, 0.84), Vector3(0.0, 0.73, 0.0), mad)
			for sx: float in [-0.60, 0.60]:
				for sz: float in [-0.34, 0.34]:
					_caja(raiz, Vector3(0.07, 0.70, 0.07), Vector3(sx, 0.35, sz), mad.darkened(0.14))
		&"sofa_01":
			_caja(raiz, Vector3(1.80, 0.36, 0.76), Vector3(0.0, 0.22, 0.0), tela)
			_caja(raiz, Vector3(1.80, 0.46, 0.18), Vector3(0.0, 0.61, 0.29), tela.darkened(0.08))
			_caja(raiz, Vector3(0.16, 0.54, 0.76), Vector3(-0.82, 0.31, 0.0), tela.darkened(0.10))
			_caja(raiz, Vector3(0.16, 0.54, 0.76), Vector3(0.82, 0.31, 0.0), tela.darkened(0.10))
		&"cama_simple_01":
			_caja(raiz, Vector3(0.98, 0.24, 1.94), Vector3(0.0, 0.16, 0.0), mad)
			_caja(raiz, Vector3(0.92, 0.20, 1.86), Vector3(0.0, 0.38, -0.02), Color(0.92, 0.91, 0.88))
			_caja(raiz, Vector3(0.92, 0.06, 1.24), Vector3(0.0, 0.49, -0.30), tela)
			_caja(raiz, Vector3(0.62, 0.10, 0.34), Vector3(0.0, 0.52, 0.66), Color(0.96, 0.96, 0.97))
			_caja(raiz, Vector3(0.98, 0.56, 0.07), Vector3(0.0, 0.56, 0.93), mad.darkened(0.10))
		&"cama_doble_01":
			_caja(raiz, Vector3(1.52, 0.25, 1.98), Vector3(0.0, 0.17, 0.0), mad)
			_caja(raiz, Vector3(1.44, 0.22, 1.88), Vector3(0.0, 0.40, -0.02), Color(0.93, 0.92, 0.89))
			_caja(raiz, Vector3(1.44, 0.06, 1.28), Vector3(0.0, 0.52, -0.30), tela)
			_caja(raiz, Vector3(0.56, 0.10, 0.34), Vector3(-0.34, 0.55, 0.68), Color(0.96, 0.96, 0.97))
			_caja(raiz, Vector3(0.56, 0.10, 0.34), Vector3(0.34, 0.55, 0.68), Color(0.96, 0.96, 0.97))
			_caja(raiz, Vector3(1.52, 0.62, 0.08), Vector3(0.0, 0.60, 0.95), mad.darkened(0.10))
		&"refrigerador_01":
			_caja(raiz, Vector3(0.70, 1.74, 0.60), Vector3(0.0, 0.88, 0.04), metal)
			var piv := Node3D.new()
			piv.name = "BisagraPuertaRefri"
			piv.position = Vector3(0.34, 0.0, -0.26)
			raiz.add_child(piv)
			_caja(piv, Vector3(0.68, 1.70, 0.06), Vector3(-0.34, 0.88, -0.03), metal.lightened(0.06))
			_caja(piv, Vector3(0.03, 0.44, 0.04), Vector3(-0.62, 1.02, -0.07), oscuro)
		&"cocina_01":
			_caja(raiz, Vector3(0.64, 0.86, 0.62), Vector3(0.0, 0.43, 0.0), Color(0.86, 0.86, 0.88))
			_caja(raiz, Vector3(0.52, 0.44, 0.04), Vector3(0.0, 0.38, -0.30), oscuro)
			for bx: float in [-0.16, 0.16]:
				for bz: float in [-0.14, 0.14]:
					_caja(raiz, Vector3(0.16, 0.03, 0.16), Vector3(bx, 0.875, bz), oscuro)
		&"lavaplatos_01":
			_caja(raiz, Vector3(1.12, 0.86, 0.60), Vector3(0.0, 0.43, 0.0), mad.lightened(0.08))
			_caja(raiz, Vector3(1.14, 0.04, 0.62), Vector3(0.0, 0.87, 0.0), metal)
			_caja(raiz, Vector3(0.05, 0.24, 0.16), Vector3(0.0, 1.00, 0.18), metal.lightened(0.10))
		&"inodoro_01":
			_caja(raiz, Vector3(0.38, 0.40, 0.46), Vector3(0.0, 0.20, -0.06), porc)
			_caja(raiz, Vector3(0.42, 0.38, 0.20), Vector3(0.0, 0.56, 0.20), porc)
		&"lavamanos_01":
			_caja(raiz, Vector3(0.22, 0.72, 0.22), Vector3(0.0, 0.36, 0.06), porc.darkened(0.05))
			_caja(raiz, Vector3(0.58, 0.14, 0.46), Vector3(0.0, 0.79, 0.0), porc)
			_caja(raiz, Vector3(0.54, 0.68, 0.03), Vector3(0.0, 1.32, 0.21), Color(0.76, 0.88, 0.94))
		&"ducha_01":
			_caja(raiz, Vector3(0.90, 0.08, 0.90), Vector3(0.0, 0.04, 0.0), porc)
			_caja(raiz, Vector3(0.05, 1.85, 0.05), Vector3(0.0, 0.98, 0.40), metal)
			var mampara := _caja(raiz, Vector3(0.88, 1.92, 0.03), Vector3(0.0, 1.00, -0.43), Color(0.78, 0.90, 0.96, 0.28), true)
			mampara.name = "MamparaVidrio"
		&"armario_01":
			_caja(raiz, Vector3(1.10, 1.98, 0.54), Vector3(0.0, 0.99, 0.0), mad)
			_caja(raiz, Vector3(0.02, 1.86, 0.02), Vector3(0.0, 0.99, -0.275), mad.darkened(0.22))
		&"escritorio_01":
			_caja(raiz, Vector3(1.16, 0.05, 0.60), Vector3(0.0, 0.73, 0.0), mad)
			_caja(raiz, Vector3(0.06, 0.71, 0.56), Vector3(-0.53, 0.355, 0.0), mad.darkened(0.12))
			_caja(raiz, Vector3(0.34, 0.71, 0.56), Vector3(0.39, 0.355, 0.0), mad.darkened(0.08))
		&"televisor_01":
			_caja(raiz, Vector3(1.08, 0.42, 0.38), Vector3(0.0, 0.21, 0.0), mad.darkened(0.14))
			_caja(raiz, Vector3(0.98, 0.54, 0.05), Vector3(0.0, 0.72, 0.02), oscuro)
			var pant := _caja(raiz, Vector3(0.92, 0.48, 0.02), Vector3(0.0, 0.72, -0.015), Color(0.07, 0.09, 0.12))
			pant.name = "PantallaTV"

	if bool(desc.get("colision_solida", false)):
		var dims: Vector3 = desc["dimensiones_m"]
		var sb := StaticBody3D.new()
		sb.name = "ColisionMueble"
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(0.2, dims.x - 0.06), maxf(0.3, dims.y), maxf(0.2, dims.z - 0.06))
		cs.shape = box
		cs.position = Vector3(0.0, dims.y * 0.5, 0.0)
		sb.add_child(cs)
		raiz.add_child(sb)

	return raiz


static func aplicar_estado_secundario(nodo_mueble: Node3D, activo: bool) -> void:
	if nodo_mueble == null or not is_instance_valid(nodo_mueble):
		return
	nodo_mueble.set_meta("estado_secundario", activo)
	var piv := nodo_mueble.get_node_or_null("BisagraPuertaRefri") as Node3D
	if piv != null:
		piv.rotation.y = deg_to_rad(72.0 if activo else 0.0)
	var pant := nodo_mueble.get_node_or_null("PantallaTV") as MeshInstance3D
	if pant != null:
		var mat := StandardMaterial3D.new()
		if activo:
			mat.albedo_color = Color(0.24, 0.56, 0.86)
			mat.emission_enabled = true
			mat.emission = Color(0.20, 0.48, 0.78)
			mat.emission_energy_multiplier = 1.35
		else:
			mat.albedo_color = Color(0.07, 0.09, 0.12)
		pant.material_override = mat


func _caja(padre: Node3D, tam: Vector3, pos: Vector3, col: Color, transparente: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _obtener_mat(col, transparente)
	if transparente:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)
	return mi


func _obtener_mat(col: Color, transparente: bool) -> StandardMaterial3D:
	var k := "%.2f_%.2f_%.2f_%.2f_%s" % [col.r, col.g, col.b, col.a, str(transparente)]
	if _cache_mat.has(k):
		return _cache_mat[k] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.25 if transparente else 0.72
	if transparente:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache_mat[k] = m
	return m


static func _color_madera(variante: int) -> Color:
	var paleta := [
		Color(0.54, 0.37, 0.24),
		Color(0.44, 0.29, 0.19),
		Color(0.64, 0.48, 0.32),
		Color(0.36, 0.25, 0.18),
	]
	return paleta[posmod(variante, paleta.size())]


static func _color_tela(variante: int) -> Color:
	var paleta := [
		Color(0.34, 0.46, 0.56),
		Color(0.56, 0.48, 0.39),
		Color(0.35, 0.50, 0.42),
		Color(0.58, 0.35, 0.33),
	]
	return paleta[posmod(variante, paleta.size())]
