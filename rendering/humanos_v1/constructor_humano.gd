extends RefCounted
## Ensambla el nodo visual de un humano V1 para un perfil y LOD dados.
## LOD0/LOD1: Skeleton3D + BoneAttachment3D + MeshInstance3D por parte.
## LOD2: malla única estática fusionada (sin esqueleto), barata para multitudes.
## Optimización 03A.2: caché compartida de mallas por perfil+parte+LOD y cambio de LOD
## sin reconstruir esqueletos ni destruir nodos.

const PERFIL = preload("res://rendering/humanos_v1/perfil_humano.gd")
const ESQ = preload("res://rendering/humanos_v1/esqueleto_humano.gd")
const MALLA = preload("res://rendering/humanos_v1/malla_humano.gd")
const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")

## Material compartido: un solo StandardMaterial3D con color por vértice
## sirve para todos los personajes, LODs y partes (cero materiales extra).
static var _material: StandardMaterial3D = null

## Cachés compartidas de geometría (evitan reconstrucción procedural en cambios de LOD / zoom).
static var _cache_partes: Dictionary = {} # clave (int) -> ArrayMesh
static var _cache_lod2: Dictionary = {}   # clave (int) -> ArrayMesh
const CACHE_MAX_PARTES := 4096
const CACHE_MAX_LOD2 := 512


static func material() -> Material:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.88
		_material.metallic = 0.0
		_material.metallic_specular = 0.25
	return _material


static func limpiar_cache() -> void:
	_cache_partes.clear()
	_cache_lod2.clear()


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


static func _firma_visual(perfil: Dictionary) -> int:
	return hash([
		perfil.get("arquetipo", ""),
		snappedf(float(perfil.get("altura_m", 1.75)), 0.05),
		perfil.get("contextura", 1),
		perfil.get("talla", 2),
		perfil.get("piel", 0),
		perfil.get("pelo", {}),
		perfil.get("atuendo", {}),
		perfil.get("inferior", {}),
		perfil.get("calzado", ""),
		perfil.get("barba", ""),
		perfil.get("accesorios", []),
	])


static func _malla_parte_cacheada(firma: int, parte: String, perfil: Dictionary, esq: Dictionary, lod: int) -> ArrayMesh:
	var clave := hash([firma, parte, lod])
	if _cache_partes.has(clave):
		return _cache_partes[clave] as ArrayMesh
	var mesh := MALLA.parte(parte, perfil, esq, lod)
	if _cache_partes.size() >= CACHE_MAX_PARTES:
		_cache_partes.clear()
	_cache_partes[clave] = mesh
	return mesh


## Construye el contenido visual dentro de `padre` (Node3D).
## Devuelve {"esq", "huesos", "skel", "lod2", "mallas_parte", "firma", "lod_skel"}
static func construir(perfil: Dictionary, lod: int, padre: Node3D) -> Dictionary:
	var esq := ESQ.construir(perfil)
	var skel: Skeleton3D = esq.nodo
	padre.add_child(skel)
	var firma := _firma_visual(perfil)
	var out := {
		"esq": esq,
		"huesos": esq.huesos,
		"skel": skel,
		"lod2": null,
		"mallas_parte": {}, # parte (String) -> MeshInstance3D
		"firma": firma,
		"lod_skel": -1,
	}
	if lod >= 2:
		skel.visible = false
		out["lod2"] = _fusionar_lod2(perfil, esq, padre)
		return out
	_poblar_esqueleto(out, perfil, lod)
	return out


## Cambia el LOD reutilizando el esqueleto, los MeshInstance3D y la caché de mallas.
## Cero reconstrucción de Skeleton3D ni destrucción de nodos en cambios de zoom.
static func actualizar_lod(datos_esq: Dictionary, perfil: Dictionary, lod: int, padre: Node3D) -> void:
	var skel: Skeleton3D = datos_esq.get("skel") as Skeleton3D
	var esq: Dictionary = datos_esq.get("esq", {})
	var firma: int = int(datos_esq.get("firma", _firma_visual(perfil)))
	var lod2: MeshInstance3D = datos_esq.get("lod2") as MeshInstance3D

	if lod >= 2:
		if skel != null:
			skel.visible = false
		if lod2 == null or not is_instance_valid(lod2):
			lod2 = _fusionar_lod2(perfil, esq, padre)
			datos_esq["lod2"] = lod2
		lod2.visible = true
		return

	if lod2 != null and is_instance_valid(lod2):
		lod2.visible = false
	if skel != null:
		skel.visible = true
	var mallas: Dictionary = datos_esq.get("mallas_parte", {})
	if mallas.is_empty():
		_poblar_esqueleto(datos_esq, perfil, lod)
	elif int(datos_esq.get("lod_skel", -1)) != lod:
		for parte: String in mallas:
			var mi: MeshInstance3D = mallas[parte]
			if is_instance_valid(mi):
				mi.mesh = _malla_parte_cacheada(firma, parte, perfil, esq, lod)
		datos_esq["lod_skel"] = lod


static func _poblar_esqueleto(out: Dictionary, perfil: Dictionary, lod: int) -> void:
	var skel: Skeleton3D = out["skel"] as Skeleton3D
	var esq: Dictionary = out["esq"]
	var firma: int = int(out["firma"])
	var mat := material()
	var mallas: Dictionary = {}
	for parte: String in PARTES:
		var hueso: String = PARTES[parte]
		var mesh := _malla_parte_cacheada(firma, parte, perfil, esq, lod)
		if mesh.get_surface_count() == 0:
			continue
		var att := ESQ.adjuntar(skel, hueso)
		mallas[parte] = ESQ.malla_en(att, mesh, mat)
	out["mallas_parte"] = mallas
	out["lod_skel"] = lod
	# Workaround Godot #95751: los BoneAttachment3D permanecen en el origen
	# del esqueleto hasta la primera actualización de pose.
	skel.reset_bone_poses()


## Fusiona todas las partes en una sola ArrayMesh cacheada en pose de reposo global.
static func _fusionar_lod2(perfil: Dictionary, esq: Dictionary, padre: Node3D) -> MeshInstance3D:
	var firma := _firma_visual(perfil)
	var mat := material()
	var final: ArrayMesh = _cache_lod2.get(firma) as ArrayMesh
	if final == null:
		var verts := PackedVector3Array()
		var cols := PackedColorArray()
		var nrms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var idx := PackedInt32Array()
		var global: Dictionary = esq.get("global", {})
		for parte: String in PARTES:
			var hueso: String = PARTES[parte]
			var xf: Transform3D = global.get(hueso, Transform3D.IDENTITY)
			var mesh := _malla_parte_cacheada(firma, parte, perfil, esq, 2)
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
		final = ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_NORMAL] = nrms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		final.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if _cache_lod2.size() >= CACHE_MAX_LOD2:
			_cache_lod2.clear()
		_cache_lod2[firma] = final
	var mi := MeshInstance3D.new()
	mi.name = "CuerpoLOD2"
	mi.mesh = final
	mi.material_override = mat
	padre.add_child(mi)
	return mi
