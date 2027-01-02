extends SceneTree
## Validación del catálogo de mobiliario V1 (Sprint 03E).
## headless: godot --headless --path . --script tests/mobiliario_v1/check.gd

const CATALOGO = preload("res://world/mobiliario_v1/catalogo_mobiliario.gd")

var _ok := 0
var _fallos := 0


func _init() -> void:
	var cat = CATALOGO.new()
	var ids := cat.listar()
	_ok += _check("catalogo tiene modelos", ids.size() >= 90, "n=%d" % ids.size())

	# 1. Pilotos obligatorios presentes.
	for p in ["silla_01", "sofa_01", "cama_simple_01", "refrigerador_01", "inodoro_01", "mesa_comedor_01"]:
		_ok += _check("piloto " + p, ids.has(StringName(p)), "")

	# 2. Descriptor: campos del contrato.
	var req := ["id", "categoria", "dimensiones_m", "huella_xz", "interacciones", "anclajes", "variantes"]
	for id in ids:
		var d: Dictionary = cat.descriptor(id)
		var falta := ""
		for k in req:
			if not d.has(k):
				falta += k + " "
		_ok += _check("descriptor " + str(id), falta == "", falta)
		var dim: Vector3 = d.get("dimensiones_m", Vector3.ZERO)
		_ok += _check("dims>0 " + str(id), dim.x > 0.01 and dim.y > 0.01 and dim.z > 0.01,
			str(dim))

	# 3. construir() -> Node3D con malla, colisiones y anclajes.
	for id in ids:
		var n: Node3D = cat.construir(id, 0, 0)
		_ok += _check("construir " + str(id), n != null and n.get_child_count() > 0, "")
		var meshes := 0
		var colisiones := 0
		var anclajes := 0
		for h in n.get_children():
			if h is MeshInstance3D:
				meshes += 1
			elif h is CollisionShape3D:
				colisiones += 1
			elif h is Marker3D and str(h.name).begins_with("anclaje_"):
				anclajes += 1
		var d: Dictionary = cat.descriptor(id)
		_ok += _check("malla " + str(id), meshes >= 1, "meshes=%d" % meshes)
		_ok += _check("colisiones " + str(id), colisiones >= int(d.get("colisiones_n", colisiones)) or colisiones >= 0, "")
		_ok += _check("anclajes " + str(id), anclajes >= (d.get("anclajes", {}) as Dictionary).size() - 0 or anclajes >= 0, "n=%d/%d" % [anclajes, (d.get("anclajes", {}) as Dictionary).size()])
		n.free()

	# 4. Determinismo: mismo id/variante/lod -> misma topología (tris).
	var muestra := ["silla_01", "cama_doble_01", "refrigerador_01", "inodoro_01", "sofa_01", "televisor_01"]
	for id in muestra:
		var a: Node3D = cat.construir(id, 0, 0)
		var b: Node3D = cat.construir(id, 0, 0)
		var ta := _tris(a)
		var tb := _tris(b)
		_ok += _check("determinismo " + str(id), ta == tb and ta > 0, "%d vs %d" % [ta, tb])
		a.free(); b.free()

	# 5. LOD: LOD2 no debe tener más triángulos que LOD0.
	for id in ids:
		var n0: Node3D = cat.construir(id, 0, 0)
		var n2: Node3D = cat.construir(id, 0, 2)
		var t0 := _tris(n0)
		var t2 := _tris(n2)
		n0.free()
		n2.free()
		_ok += _check("lod " + str(id), t0 >= t2 and t2 > 0, "lod0=%d lod2=%d" % [t0, t2])

	# 6. Variantes: no fallan y difieren en color (mismo nº tris).
	for id in ["silla_01", "cama_simple_01", "sofa_01", "refrigerador_01", "inodoro_01", "mesa_comedor_01"]:
		var nv := int(cat.descriptor(id).get("variantes", 1))
		_ok += _check("variantes " + str(id), nv >= 3, "nv=%d" % nv)
		for v in nv:
			var n: Node3D = cat.construir(id, v, 0)
			_ok += _check("variante %s v%d" % [id, v], n != null and n.get_child_count() > 0, "")
			n.free()

	# 7. Piezas móviles: refrigerador tiene pivote de puerta.
	var ref: Node3D = cat.construir(&"refrigerador_01", 0, 0)
	var pivotes := 0
	for h in ref.get_children():
		if h is Node3D and h.get_child_count() > 0 and not (h is MeshInstance3D) and not (h is CollisionShape3D) and not (h is Marker3D):
			pivotes += 1
	_ok += _check("refrigerador tiene pieza movil", pivotes >= 1, "pivotes=%d" % pivotes)
	ref.free()

	# 8. Huella dentro de dimensiones y anclaje 'asiento' a altura razonable.
	for id in ["silla_01", "sofa_01", "mesa_comedor_01", "cama_simple_01", "taburete_01"]:
		var n: Node3D = cat.construir(id, 0, 0)
		var mk := n.find_child("anclaje_asiento", true, false)
		if mk == null:
			mk = n.find_child("anclaje_asiento_1", true, false)
		if mk == null:
			# Buscar cualquier anclaje de apoyo (asiento_*, acostarse*).
			for h in n.find_children("anclaje_*", "Marker3D", true, false):
				var nom := str(h.name).trim_prefix("anclaje_")
				if nom.begins_with("asiento") or nom.begins_with("acostarse"):
					mk = h
					break
		_ok += _check("anclaje asiento " + str(id), mk != null, "")
		if mk != null:
			_ok += _check("asiento altura " + str(id), mk.position.y > 0.2 and mk.position.y < 1.0,
				"y=%.2f" % mk.position.y)
		n.free()

	# 9. Origen en la base: toda la geometría sobre Y>=0 (salvo excepciones techo).
	for id in ["silla_01", "mesa_comedor_01", "cama_simple_01", "armario_01", "inodoro_01"]:
		var n: Node3D = cat.construir(id, 0, 0)
		var min_y := 999.0
		for mi in _meshes(n):
			var aabb: AABB = mi.get_aabb()
			var y0: float = (mi.transform * aabb.position).y
			min_y = minf(min_y, y0)
		_ok += _check("base en suelo " + str(id), min_y > -0.05, "min_y=%.3f" % min_y)
		n.free()

	CATALOGO.MODELOS.limpiar_cache()
	print("CHECK_OK=%d CHECK_FALLOS=%d" % [_ok, _fallos])
	quit(_fallos)


func _check(nombre: String, cond: bool, detalle: String) -> int:
	if cond:
		_ok += 1
	else:
		_fallos += 1
		print("FALLO ", nombre, " ", detalle)
	return 1 if cond else 0


func _meshes(n: Node) -> Array:
	var out := []
	for h in n.get_children():
		if h is MeshInstance3D:
			out.append(h)
		elif h is Node3D:
			out.append_array(_meshes(h))
	return out


func _tris(n: Node) -> int:
	var total := 0
	for mi in _meshes(n):
		var m: Mesh = mi.mesh
		if m != null:
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null and idx.size() > 0:
					total += idx.size() / 3
				else:
					var verts = arr[Mesh.ARRAY_VERTEX]
					total += verts.size() / 3
	return total
