extends RefCounted
## Miniaturas procedurales del catálogo 02E: renderiza cada elemento con la
## geometría real (Cierres.malla) en un SubViewport y devuelve ImageTexture.
## Se generan una sola vez y se cachean por clave. El encuadre es automático
## según la caja delimitadora de cada malla (02E.1-B).

const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Geo = preload("res://rendering/geometria.gd")

const ANCHO := 192
const ALTO := 128

static var _cache := {}


## Genera las miniaturas. `material` es opcional (no se usa: material propio
## no sombreado para que el modelo se lea en cualquier tema).
## Devuelve {clave: ImageTexture}. Requiere árbol de escenas activo.
static func generar(items: Array, material: Material = null) -> Dictionary:
	var out := {}
	if items.is_empty():
		return out
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null or arbol.root == null:
		return out
	# El renderizador headless no produce imágenes de Viewport.
	if DisplayServer.get_name() == "headless":
		return out
	var vp := SubViewport.new()
	vp.size = Vector2i(ANCHO, ALTO)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	var raiz := Node3D.new()
	vp.add_child(raiz)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	raiz.add_child(cam)
	# Iluminación uniforme: direccional + ambiente para que nada quede negro.
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, -30, 0)
	sol.light_energy = 0.9
	sol.shadow_enabled = false
	raiz.add_child(sol)
	var relleno := DirectionalLight3D.new()
	relleno.rotation_degrees = Vector3(-20, 140, 0)
	relleno.light_energy = 0.45
	relleno.shadow_enabled = false
	raiz.add_child(relleno)
	var mundo := Node.new()
	mundo.add_child(vp)
	arbol.root.add_child(mundo)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.metallic = 0.0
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
		var mesh := g.malla()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		raiz.add_child(mi)
		# Encuadre automático: la cámara ortográfica abarca la AABB del modelo.
		var aabb := mesh.get_aabb()
		var centro := aabb.get_center()
		var diag := maxf(aabb.size.x, aabb.size.z) * 1.15 + 0.6
		var alto := maxf(aabb.size.y, 0.8) * 1.2 + 0.4
		cam.size = maxf(diag, alto * float(ANCHO) / float(ALTO))
		cam.position = centro + Vector3(diag * 0.62, diag * 0.78, diag * 0.62)
		cam.look_at(centro, Vector3.UP)
		cam.make_current()
		# Esperar dos frames para que el viewport rasterice.
		await arbol.process_frame
		await arbol.process_frame
		var tex_vp := vp.get_texture()
		if tex_vp == null:
			continue
		var img := tex_vp.get_image()
		if img == null or img.is_empty():
			continue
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
