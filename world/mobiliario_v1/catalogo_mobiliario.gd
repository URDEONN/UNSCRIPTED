extends RefCounted
## Catálogo de mobiliario procedural V1 — Sprint 03E.
## Contrato compartido con Antigravity (interiores funcionales):
##
##   var cat := CatalogoMobiliario.new()
##   cat.listar()                       -> Array[StringName]
##   cat.descriptor(&"silla_01")        -> Dictionary
##   var nodo := cat.construir(&"silla_01", 0, 0)   -> Node3D
##
## Convenciones: Y arriba, frente local -Z, origen en el centro de la base,
## 1 unidad = 1 m. Anclajes en coordenadas locales del mueble.
##
## El Node3D devuelto contiene:
##   - MeshInstance3D estáticos (1 material compartido por vértices).
##   - CollisionShape3D simplificados (caja/prisma/cápsula), hijas del raíz.
##   - Marker3D "anclaje_<nombre>" por cada anclaje del descriptor.
##   - Piezas móviles (puertas, tapas, cajones) como Node3D pivote con
##     MeshInstance3D hijo y meta "pivote"/"eje" para que otro sistema las
##     rote (p. ej. puerta de refrigerador, tapa de inodoro).
##   - meta["descriptor"] con toda la información del descriptor().
##
## Anclajes: "asiento"/"asiento_N" = centro de la superficie de apoyo con
## orientación frontal (-Z). El personaje debe situar su raíz en el anclaje
## y usar la acción "sentado" de Humanos V1: la pose apoya la pelvis ~0.40 m
## por encima del origen del anclaje mirando hacia -Z del anclaje.
## "acostarse" = punto de apoyo sobre el colchón (raíz del personaje a ~0.30 m
## sobre el anclaje, cuerpo extendido a lo largo de +Z del mueble).
## "superficie"/"apoyo" = plano de apoyo horizontal (mesas, repisas).
## "acceso" = punto de aproximación frontal para interactuar.
## "bisagra"/"apertura" = pivote y eje de piezas móviles.

const MODELOS := preload("res://world/mobiliario_v1/modelos/catalogo_datos.gd")
const MATERIAL = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")


func listar() -> Array[StringName]:
	return MODELOS.ids()


func descriptor(id: StringName) -> Dictionary:
	return MODELOS.descriptor(id)


## Construye el mueble. `variante` elige combinación de color/estilo
## (0..variantes-1). `lod` 0 cercano, 1 intermedio, 2 isométrico lejano.
func construir(id: StringName, variante := 0, lod := 0) -> Node3D:
	var desc: Dictionary = MODELOS.descriptor(id)
	if desc.is_empty():
		push_error("mobiliario_v1: id desconocido " + str(id))
		return Node3D.new()
	var spec: Dictionary = MODELOS.construir(id, clampi(variante, 0, int(desc.get("variantes", 1)) - 1), clampi(lod, 0, 2))
	return _ensamblar(id, spec, desc)


func _ensamblar(id: StringName, spec: Dictionary, desc: Dictionary) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = str(id)
	var mat := MATERIAL.material()
	# Malla estática principal.
	var malla: Mesh = spec.get("malla")
	if malla != null and malla.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.name = "Cuerpo"
		mi.mesh = malla
		mi.material_override = mat
		raiz.add_child(mi)
	# Mallas secundarias estáticas (p. ej. tela vs estructura si se separaron).
	for extra: Mesh in spec.get("mallas_extra", []):
		if extra == null or extra.get_surface_count() == 0:
			continue
		var mie := MeshInstance3D.new()
		mie.name = "Detalle"
		mie.mesh = extra
		mie.material_override = mat
		raiz.add_child(mie)
	# Piezas móviles: nodo pivote + malla. El pivote queda en la bisagra;
	# la malla se construyó en coordenadas locales del mueble, así que se
	# reexpresa respecto al pivote.
	for pieza: Dictionary in spec.get("piezas", []):
		var piv := Node3D.new()
		piv.name = str(pieza.get("nombre", "pieza"))
		var xf: Transform3D = pieza.get("pivote", Transform3D.IDENTITY)
		piv.transform = xf
		var pm: Mesh = pieza.get("malla")
		if pm != null and pm.get_surface_count() > 0:
			# La malla de la pieza está en espacio del mueble; se traslada al
			# espacio del pivote para que rotar el pivote abra la pieza.
			var pm2 := _reexpresar(pm, xf.affine_inverse())
			var mip := MeshInstance3D.new()
			mip.name = "Malla"
			mip.mesh = pm2
			var pmat: Material = MATERIAL.material_pantalla() if bool(pieza.get("emisiva", false)) else mat
			mip.material_override = pmat
			piv.add_child(mip)
		piv.set_meta("eje", str(pieza.get("eje", "y")))
		piv.set_meta("pieza", str(pieza.get("nombre", "pieza")))
		raiz.add_child(piv)
	# Colisiones simplificadas.
	for col: Dictionary in spec.get("colisiones", []):
		var cs := CollisionShape3D.new()
		var forma := str(col.get("forma", "box"))
		var xf: Transform3D = col.get("transform", Transform3D.IDENTITY)
		cs.transform = xf
		if forma == "capsula":
			var cap := CapsuleShape3D.new()
			cap.radius = float(col.get("radio", 0.2))
			cap.height = float(col.get("alto", 1.0))
			cs.shape = cap
		elif forma == "cilindro":
			var cyl := CylinderShape3D.new()
			cyl.radius = float(col.get("radio", 0.2))
			cyl.height = float(col.get("alto", 1.0))
			cs.shape = cyl
		else:
			var box := BoxShape3D.new()
			var tam: Vector3 = col.get("tam", Vector3.ONE)
			box.size = tam
			cs.shape = box
		cs.set_meta("tipo", forma)
		cs.set_meta("movil", bool(col.get("movil", false)))
		raiz.add_child(cs)
	# Anclajes como Marker3D para acceso directo por otros sistemas.
	for an: String in spec.get("anclajes", {}).keys():
		var mk := Marker3D.new()
		mk.name = "anclaje_" + an
		mk.transform = spec.anclajes[an]
		raiz.add_child(mk)
	# Metadatos del descriptor + stats.
	var d := desc.duplicate(true)
	d["tris"] = _contar_tris(malla)
	d["piezas_moviles"] = (spec.get("piezas", []) as Array).size()
	d["colisiones"] = (spec.get("colisiones", []) as Array).size()
	raiz.set_meta("descriptor", d)
	return raiz


## Traslada una malla por una transformación (para reexpresar piezas móviles).
func _reexpresar(m: Mesh, xf: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var nrms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx = arr[Mesh.ARRAY_INDEX]
		var nv := PackedVector3Array()
		var nc := PackedColorArray()
		var nn := PackedVector3Array()
		var nu := PackedVector2Array()
		nv.resize(verts.size())
		nc.resize(cols.size())
		nn.resize(nrms.size())
		nu.resize(uvs.size())
		var nb := xf.basis
		for i in verts.size():
			nv[i] = xf * verts[i]
			nc[i] = cols[i]
			nn[i] = (nb * nrms[i]).normalized()
			nu[i] = uvs[i]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = nv
		arrays[Mesh.ARRAY_COLOR] = nc
		arrays[Mesh.ARRAY_NORMAL] = nn
		arrays[Mesh.ARRAY_TEX_UV] = nu
		arrays[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(m.surface_get_primitive_type(s), arrays)
	return out


func _contar_tris(m: Mesh) -> int:
	if m == null:
		return 0
	var t := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null:
			t += idx.size() / 3
		else:
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			t += v.size() / 3
	return t
