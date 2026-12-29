extends RefCounted
## Miniaturas procedurales del catálogo 02E: renderiza cada elemento con la
## geometría real (Cierres.malla) en un SubViewport y devuelve ImageTexture.
## Se generan una sola vez y se cachean por clave+semilla de estilo.

const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Geo = preload("res://rendering/geometria.gd")

static var _cache := {}


## Genera las 27 miniaturas. `material` es opcional (Estilo de la UI).
## Devuelve {clave: ImageTexture}. Requiere árbol de escenas activo.
static func generar(items: Array, material: Material = null) -> Dictionary:
	var out := {}
	if items.is_empty():
		return out
	var vp := SubViewport.new()
	vp.size = Vector2i(144, 96)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	var raiz := Node3D.new()
	vp.add_child(raiz)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.0
	cam.position = Vector3(4.2, 3.4, 4.2)
	cam.rotation_degrees = Vector3(-38, 45, 0)
	raiz.add_child(cam)
	cam.make_current()
	# Luz simple para materiales con sombreado.
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, -30, 0)
	sol.light_energy = 1.2
	raiz.add_child(sol)
	var mundo := Node.new()
	mundo.add_child(vp)
	# El SubViewport debe estar en el árbol para renderizar.
	var arbol := Engine.get_main_loop() as SceneTree
	var padre: Node = arbol.root if arbol != null else null
	padre.add_child(mundo)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	for it: Dictionary in items:
		var clave := str(it.get("clave", ""))
		if _cache.has(clave):
			out[clave] = _cache[clave]
			continue
		for c: Node in raiz.get_children():
			if c is MeshInstance3D:
				c.queue_free()
		var g := Geo.new()
		if Catalogo.es_acceso(it):
			_muestra_acceso(g, it)
		else:
			var estilo := int(it.estilo)
			var pts := [Vector3(-2.6, 0, 0), Vector3(2.6, 0, 0)]
			var ops: Dictionary = (it.get("opciones", {}) as Dictionary).duplicate(true)
			ops["semilla"] = 7
			Cierres.trazar(g, pts, estilo, ops)
		var mi := MeshInstance3D.new()
		mi.mesh = g.malla()
		mi.material_override = mat
		raiz.add_child(mi)
		# Esperar dos frames para que el viewport rasterice.
		await Engine.get_main_loop().process_frame
		await Engine.get_main_loop().process_frame
		var img := vp.get_texture().get_image()
		if img:
			var tex := ImageTexture.create_from_image(img)
			out[clave] = tex
			_cache[clave] = tex
	for c: Node in raiz.get_children():
		if c is MeshInstance3D:
			c.queue_free()
	mundo.queue_free()
	return out


static func _muestra_acceso(g: Geo, it: Dictionary) -> void:
	# Dintel + marco representativo del acceso.
	var acc: Dictionary = it.get("acceso", {})
	var tipo := str(acc.get("tipo", "peatonal"))
	var ancho := float(acc.get("ancho", 1.0))
	var h := 2.0 if tipo.begins_with("porton") or tipo == "vehicular" else 1.9
	var a := Vector3(-ancho * .5, 0, 0)
	var b := Vector3(ancho * .5, 0, 0)
	Cierres._base_vec(g, a + Vector3.UP * (h - .05), b + Vector3.UP * (h - .05), .08, .09, Color("d6ccb0"))
	Cierres._base_vec(g, a + Vector3.UP * .05, b + Vector3.UP * .05, .06, .06, Color("d6ccb0"))
	# Hoja cerrada de referencia.
	Cierres._base_vec(g, a + Vector3.UP * .1, b + Vector3.UP * .1, .04, h * .8, Color(.4, .45, .42, .8))
	Cierres._base_vec(g, a + Vector3.UP * (h * .8), b + Vector3.UP * (h * .8), .05, .05, Color("3a4140"))
