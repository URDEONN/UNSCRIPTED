extends RefCounted
## Generador de miniaturas 3D reales on-demand (sin SubViewport activo permanentemente).
##
## Renderiza un plano/vivienda en un `SubViewport` temporal, espera 2 frames,
## extrae la `Image`, destruye el `SubViewport` y guarda el resultado en caché.

const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")

static var _cache: Dictionary = {} # clave -> ImageTexture


static func obtener_miniatura_cache(clave: String) -> Texture2D:
	return _cache.get(clave, null)


static func limpiar_cache() -> void:
	_cache.clear()


static func capturar_plano(host: Node, doc: Dictionary, tam := Vector2i(256, 160)) -> Image:
	if DisplayServer.get_name() == "headless":
		return Image.new()
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = tam
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.transparent_bg = false
	host.add_child(vp)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.16, 0.19)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.84)
	env.ambient_light_energy = 0.72
	we.environment = env
	vp.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
	sol.light_energy = 1.3
	vp.add_child(sol)

	var res := Geo.construir_vivienda_combinada(doc, Callable(), true)
	var mi := MeshInstance3D.new()
	mi.mesh = res["mesh"]
	mi.material_override = Materiales.material_arquitectura()
	vp.add_child(mi)

	var p0 := Datos.obtener_planta(doc, 0)
	var hull := Topo.envolvente_planta(p0) if not p0.is_empty() else PackedVector2Array()
	var c := Topo.centroide_poligono(hull) if hull.size() >= 3 else Vector2.ZERO
	var dims := Topo.dimensiones_poligono(hull) if hull.size() >= 3 else Vector2(10, 10)
	var radio := maxf(8.0, maxf(dims.x, dims.y) * 1.15)
	var alto_m := float(doc.get("plantas", []).size()) * 2.8

	var cam := Camera3D.new()
	cam.fov = 38.0
	vp.add_child(cam)
	cam.look_at_from_position(
		Vector3(c.x + radio * 1.05, alto_m * 0.65 + radio * 0.68, c.y + radio * 1.18),
		Vector3(c.x, alto_m * 0.35, c.y),
		Vector3.UP
	)
	cam.make_current()

	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()

	if img != null and not img.is_empty():
		var clave := str(doc.get("id", "")) + "_" + str(doc.get("nombre", ""))
		_cache[clave] = ImageTexture.create_from_image(img)
	return img if img != null else Image.new()
