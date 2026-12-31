extends RefCounted
## Ensambla el nodo visual de un humano V1 para un perfil y LOD dados.
## LOD0/LOD1: Skeleton3D + BoneAttachment3D + MeshInstance3D por parte.
## LOD2: malla única estática fusionada (sin esqueleto), barata para multitudes.

const PERFIL = preload("res://rendering/humanos_v1/perfil_humano.gd")
const ESQ = preload("res://rendering/humanos_v1/esqueleto_humano.gd")
const MALLA = preload("res://rendering/humanos_v1/malla_humano.gd")
const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")

## Material compartido: un solo StandardMaterial3D con color por vértice
## sirve para todos los personajes, LODs y partes (cero materiales extra).
static var _material: StandardMaterial3D = null


static func material() -> Material:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.88
		_material.metallic = 0.0
		_material.metallic_specular = 0.25
	return _material


## Partes visibles por hueso (nombre de parte -> hueso).
const PARTES := {
	"cadera": "cadera",
	"torso": "pecho",
	"cuello": "cuello",
	"cabeza": "cabeza",
	"brazo_izq": "brazo_izq", "brazo_der": "brazo_der",
	"antebrazo_izq": "antebrazo_izq", "antebrazo_der": "antebrazo_der",
	"mano_izq": "mano_izq", "mano_der": "mano_der",
	"muslo_izq": "muslo_izq", "muslo_der": "muslo_der",
	"pantorrilla_izq": "pantorrilla_izq", "pantorrilla_der": "pantorrilla_der",
	"pie_izq": "pie_izq", "pie_der": "pie_der",
}

## Construye el contenido visual dentro de `padre` (Node3D).
## Devuelve {"esq": datos_esqueleto, "huesos": {nombre: idx}, "lod2": MeshInstance3D|null}
static func construir(perfil: Dictionary, lod: int, padre: Node3D) -> Dictionary:
	var esq := ESQ.construir(perfil)
	var skel: Skeleton3D = esq.nodo
	padre.add_child(skel)
	var out := {"esq": esq, "huesos": esq.huesos, "skel": skel, "lod2": null}
	if lod >= 2:
		# LOD2: malla fusionada estática; el esqueleto se crea igualmente pero
		# queda oculto por si se degrada/ascendente de LOD en caliente.
		skel.visible = false
		out["lod2"] = _fusionar_lod2(perfil, esq, padre)
		return out
	var mat := material()
	for parte: String in PARTES:
		var hueso: String = PARTES[parte]
		var mesh := MALLA.parte(parte, perfil, esq, lod)
		if mesh.get_surface_count() == 0:
			continue
		var att := ESQ.adjuntar(skel, hueso)
		ESQ.malla_en(att, mesh, mat)
	# Workaround Godot #95751: los BoneAttachment3D permanecen en el origen
	# del esqueleto hasta la primera actualización de pose.
	skel.reset_bone_poses()
	return out


## Fusiona todas las partes en una sola ArrayMesh transformada por la pose
## de reposo global de cada hueso (personaje en A-pose estático).
static func _fusionar_lod2(perfil: Dictionary, esq: Dictionary, padre: Node3D) -> MeshInstance3D:
	var g := GINFRA.new()
	var mat := material()
	# Recolectar vértices/colores/normales/índices de cada parte transformada.
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var nrms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var global: Dictionary = esq.get("global", {})
	for parte: String in PARTES:
		var hueso: String = PARTES[parte]
		var xf: Transform3D = global.get(hueso, Transform3D.IDENTITY)
		var mesh := MALLA.parte(parte, perfil, esq, 2)
		if mesh.get_surface_count() == 0:
			continue
		var arr := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var t: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base_i := verts.size()
		var nb := xf.basis
		for i in v.size():
			verts.append(xf * v[i])
			cols.append(c[i])
			nrms.append((nb * n[i]).normalized())
			uvs.append(Vector2.ZERO)
		for j in t:
			idx.append(base_i + j)
	var final := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_NORMAL] = nrms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	final.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "CuerpoLOD2"
	mi.mesh = final
	mi.material_override = mat
	padre.add_child(mi)
	return mi
