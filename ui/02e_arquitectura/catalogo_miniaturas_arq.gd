extends Node
class_name CatalogoMiniaturasArq
## Biblioteca reutilizable de miniaturas 3D procedurales (Sprint 02E.2-C).
##
## Renderiza bajo demanda usando UN solo `SubViewport` compartido con `UPDATE_ONCE`,
## iluminación isométrica uniforme, encuadre automático por AABB y caché en memoria.
## También expone iconos sólidos vectoriales para `CONSTRUIR → CASAS` y `SUELO`.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Cercos = preload("res://world/urbanismo/arquitectura_editor/cercos_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")

const TAM_MINI := Vector2i(192, 136)

var _cache: Dictionary = {} # clave -> ImageTexture
var _cache_iconos: Dictionary = {}
var _vp: SubViewport = null
var _raiz: Node3D = null
var _cam: Camera3D = null
var _modelo: MeshInstance3D = null
var _busy := false


func _asegurar_rig(host: Node) -> void:
	if _vp != null and is_instance_valid(_vp):
		return
	_vp = SubViewport.new()
	_vp.name = "RigMiniaturasArq02E2"
	_vp.size = TAM_MINI
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.118, 0.125, 0.145)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.78, 0.84)
	env.ambient_light_energy = 0.88
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
	sol.light_energy = 1.35
	sol.shadow_enabled = true
	sol.light_color = Color(1.0, 0.96, 0.90)
	_vp.add_child(sol)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, -140.0, 0.0)
	fill.light_energy = 0.42
	fill.light_color = Color(0.72, 0.82, 0.98)
	_vp.add_child(fill)

	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.1
	_cam.far = 60.0
	_vp.add_child(_cam)

	_raiz = Node3D.new()
	_vp.add_child(_raiz)
	_modelo = MeshInstance3D.new()
	_modelo.material_override = Materiales.material_arquitectura()
	_raiz.add_child(_modelo)

	host.add_child(_vp)


func tiene_cache(clave: String) -> bool:
	return _cache.has(clave)


func obtener_cached(clave: String) -> Texture2D:
	return _cache.get(clave, null)


## Genera o devuelve una miniatura 3D real cacheada. Funciona también en headless
## devolviendo una tarjeta procedural limpia si no hay GPU.
func obtener_miniatura(host: Node, clave: String, categoria: String, subtipo: String, color_hint := Color(-1, -1, -1, -1)) -> Texture2D:
	if _cache.has(clave):
		return _cache[clave]
	if DisplayServer.get_name() == "headless":
		var tex_h := _generar_fallback_img(categoria, subtipo, color_hint)
		_cache[clave] = tex_h
		return tex_h
	while _busy:
		await host.get_tree().process_frame
	if _cache.has(clave):
		return _cache[clave]
	_busy = true
	_asegurar_rig(host)
	var mesh := _construir_malla_muestra(categoria, subtipo, color_hint)
	_modelo.mesh = mesh
	var box := mesh.get_aabb()
	var centro := box.get_center()
	var dir := Vector3(0.60, 0.56, 1.0).normalized()
	_cam.look_at_from_position(centro + dir * 10.0, centro, Vector3.UP)
	var proyeccion := _cam.transform.affine_inverse() * box
	_cam.size = 1.12 * maxf(proyeccion.size.y, proyeccion.size.x * float(TAM_MINI.y) / TAM_MINI.x)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var tex := ImageTexture.create_from_image(img)
	_cache[clave] = tex
	_busy = false
	return tex


func _construir_malla_muestra(categoria: String, subtipo: String, color_hint: Color) -> ArrayMesh:
	var buf := Geo.BufferMalla.new()
	match categoria:
		"PAREDES", "PINTURA":
			var d_m: Dictionary = Materiales.MATERIALES_MURO.get(subtipo, Materiales.MATERIALES_MURO["estuco"])
			var c_m: Color = d_m["color"] if color_hint.r < 0.0 else color_hint
			buf.caja(Vector3(0.0, 1.0, 0.0), Vector3(2.2, 2.0, 0.24), c_m)
			buf.caja(Vector3(0.0, 0.08, 0.0), Vector3(2.24, 0.16, 0.30), Materiales.COLOR_ZOCALO_BASE)
		"SUELOS":
			var d_s: Dictionary = Materiales.MATERIALES_SUELO.get(subtipo, Materiales.MATERIALES_SUELO["madera"])
			var c_s: Color = d_s["color"] if color_hint.r < 0.0 else color_hint
			buf.caja(Vector3(0.0, 0.0, 0.0), Vector3(2.2, 0.18, 2.2), c_s)
			buf.caja(Vector3(0.0, -0.14, 0.0), Vector3(2.26, 0.12, 2.26), Materiales.COLOR_CIMIENTO)
		"PUERTAS", "VENTANAS":
			var doc := Datos.crear_documento("Vano", Vector3.ZERO, 0, 8, 8, 0, "mini")
			var clase := "puerta" if categoria == "PUERTAS" else "ventana"
			var ab := Datos.crear_abertura(doc, "m", clase, subtipo, 0.5)
			var lado := Vector2(float(ab.ancho) * 0.5 + 0.28, 0)
			var muro := Datos.crear_pared(doc, -lado, lado, float(ab.alto) + float(ab.antepecho) + 0.22)
			Geo._construir_pared(buf, [], muro, [ab], 0.0, "completas", [0])
		"ESCALERAS":
			var doc := Datos.crear_documento("Escalera", Vector3.ZERO, 0, 8, 8, 0, "mini")
			var esc := Datos.crear_escalera(doc, subtipo, Vector2.ZERO, 0.0, 0)
			Topo.recalcular_escalera(doc, esc)
			Geo._construir_escalera(buf, doc, esc, 0.0)
		"CERCOS":
			var estilo := int(Cercos.Cierres.ESTILOS.get(subtipo, 0))
			var puerta := subtipo if subtipo in ["peatonal", "vehicular"] else ""
			var ancho := 1.1 if puerta == "peatonal" else 3.5
			var altura := 1.65 if not puerta.is_empty() or estilo == 7 else Cercos.Cierres.altura_estilo(estilo)
			var tramo := {"id": "mini", "estilo": estilo, "puerta": puerta, "altura": altura, "a": Vector2.ZERO, "b": Vector2(ancho, 0)}
			Cercos.agregar(buf, [], {"exterior": {"cercos": [tramo]}}, Callable())
		"TECHOS":
			var d_t := Datos.crear_documento("ThumbTecho", Vector3.ZERO, 0.0, 8.0, 8.0, 0.0, "thumb_t")
			var pl0 := Datos.obtener_planta(d_t, 0)
			pl0["altura_muro"] = 1.45
			var poli := PackedVector2Array([Vector2(-2.2, 1.8), Vector2(2.2, 1.8), Vector2(2.2, -1.8), Vector2(-2.2, -1.8)])
			var mat_t := subtipo if Materiales.MATERIALES_TECHO.has(subtipo) else "teja"
			var tipo_t := subtipo if Datos.TIPOS_TECHO.has(subtipo) else "dos_aguas"
			var col_t: Color = Materiales.color_techo(mat_t) if color_hint.r < 0.0 else color_hint
			buf.caja(Vector3(0.0, 0.725, 0.0), Vector3(4.2, 1.45, 3.4), Color(0.80, 0.76, 0.70, Materiales.TIPO_ESTUCO))
			var pend_t := 30.0 if tipo_t in ["mansarda", "fronton"] else (16.0 if tipo_t == "aleron_independiente" else 26.0)
			var th := Datos.crear_techo(d_t, 0, tipo_t, poli, false, mat_t, col_t, pend_t, 0.38, 0.0)
			Geo._construir_techo(buf, d_t, th)
		"EXTERIOR":
			if Datos.TIPOS_ELEMENTO_EXT.has(subtipo):
				var def_el: Dictionary = Datos.TIPOS_ELEMENTO_EXT[subtipo]
				var w_el := float(def_el["ancho"])
				var l_el := float(def_el["largo"])
				var h_el := float(def_el["alto"])
				var mat_el := str(def_el.get("material", "madera"))
				var col_el := Materiales.color_exterior(mat_el)
				# Peana discreta de jardín para contexto visual coherente
				buf.caja(Vector3(0.0, -0.06, 0.0), Vector3(w_el + 0.55, 0.12, l_el + 0.55), Color(0.29, 0.42, 0.23, Materiales.TIPO_PINTURA))
				Geo._construir_elemento_exterior_malla(buf, subtipo, Vector2.ZERO, 0.0, 0.0, w_el, l_el, h_el, col_el)
			else:
				var d_ex: Dictionary = Materiales.MATERIALES_EXTERIOR.get(subtipo, Materiales.MATERIALES_EXTERIOR["hormigon"])
				buf.caja(Vector3(0.0, 0.06, 0.0), Vector3(2.4, 0.12, 2.4), d_ex["color"])
				buf.caja(Vector3(0.0, -0.05, 0.0), Vector3(2.48, 0.10, 2.48), Materiales.COLOR_CIMIENTO)
		"TERRENO", "CIMIENTOS":
			var col_t2 := Color(0.46, 0.36, 0.24, Materiales.TIPO_HORMIGON)
			if subtipo == "radier":
				buf.caja(Vector3(0.0, -0.15, 0.0), Vector3(2.8, 0.32, 2.4), Color(0.58, 0.57, 0.55, Materiales.TIPO_HORMIGON))
				buf.caja(Vector3(0.0, -0.45, 0.0), Vector3(2.84, 0.36, 2.44), Color(0.40, 0.39, 0.38, Materiales.TIPO_HORMIGON))
			elif subtipo == "elevar":
				buf.caja(Vector3(0.0, 0.15, 0.0), Vector3(2.6, 0.30, 2.6), col_t2)
				buf.caja(Vector3(0.0, 0.48, 0.0), Vector3(1.5, 0.42, 1.5), col_t2.lightened(0.1))
			elif subtipo == "rebajar":
				buf.caja(Vector3(0.0, 0.15, 0.0), Vector3(2.6, 0.30, 2.6), col_t2)
				buf.caja(Vector3(0.0, 0.32, 0.0), Vector3(1.2, 0.08, 1.2), col_t2.darkened(0.25))
			else:
				buf.caja(Vector3(0.0, 0.0, 0.0), Vector3(2.8, 0.28, 2.4), col_t2)
				buf.caja(Vector3(0.0, 0.16, 0.0), Vector3(2.2, 0.08, 1.8), Color(0.95, 0.78, 0.22, Materiales.TIPO_PINTURA))
		_:
			buf.caja(Vector3.ZERO, Vector3(1.6, 1.6, 1.6), Color(0.75, 0.73, 0.68, Materiales.TIPO_ESTUCO))
	return buf.a_malla()


func _generar_fallback_img(categoria: String, subtipo: String, color_hint: Color) -> ImageTexture:
	var img := Image.create(TAM_MINI.x, TAM_MINI.y, false, Image.FORMAT_RGBA8)
	var bg := Color(0.13, 0.14, 0.16, 1.0)
	img.fill(bg)
	var c := color_hint if color_hint.r >= 0.0 else Color(0.82, 0.66, 0.34, 1.0)
	if categoria == "SUELOS" and Materiales.MATERIALES_SUELO.has(subtipo):
		c = Materiales.MATERIALES_SUELO[subtipo]["color"]
	elif categoria in ["PAREDES", "PINTURA"] and Materiales.MATERIALES_MURO.has(subtipo):
		c = Materiales.MATERIALES_MURO[subtipo]["color"]
	elif categoria == "TECHOS" and Materiales.MATERIALES_TECHO.has(subtipo):
		c = Materiales.MATERIALES_TECHO[subtipo]["color"]
	c = Color(c.r, c.g, c.b, 1.0)
	img.fill_rect(Rect2i(40, 28, TAM_MINI.x - 80, TAM_MINI.y - 56), c)
	img.fill_rect(Rect2i(40, 28, TAM_MINI.x - 80, 3), Color(1.0, 0.80, 0.22, 1.0))
	return ImageTexture.create_from_image(img)


## Iconos sólidos vectoriales para integración nativa en `CONSTRUIR → CASAS` y `SUELO`.
static func icono_casa_personalizada() -> ImageTexture:
	var img := Image.create(96, 72, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.13, 0.14, 0.16, 1.0))
	var sol := Color(1.0, 0.78, 0.22, 1.0)
	var papel := Color(0.92, 0.90, 0.84, 1.0)
	# Cuerpo de la vivienda
	img.fill_rect(Rect2i(22, 34, 42, 26), papel)
	img.fill_rect(Rect2i(36, 44, 12, 16), Color(0.24, 0.26, 0.30, 1.0))
	# Techo triangular
	for i in 16:
		img.fill_rect(Rect2i(43 - i * 2, 18 + i, i * 4, 2), sol)
	# Lápiz / regla arquitectónica en la esquina derecha
	img.fill_rect(Rect2i(68, 22, 8, 36), sol)
	img.fill_rect(Rect2i(68, 16, 8, 6), papel)
	img.fill_rect(Rect2i(70, 58, 4, 5), Color(0.88, 0.56, 0.20, 1.0))
	return ImageTexture.create_from_image(img)


static func icono_mis_planos() -> ImageTexture:
	var img := Image.create(96, 72, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.13, 0.14, 0.16, 1.0))
	var azul := Color(0.24, 0.44, 0.66, 1.0)
	var linea := Color(0.94, 0.95, 0.98, 1.0)
	var sol := Color(1.0, 0.78, 0.22, 1.0)
	img.fill_rect(Rect2i(14, 12, 68, 48), azul)
	img.fill_rect(Rect2i(20, 18, 56, 36), Color(0.18, 0.34, 0.54, 1.0))
	# Plano de planta
	img.fill_rect(Rect2i(24, 22, 48, 2), linea)
	img.fill_rect(Rect2i(24, 50, 48, 2), linea)
	img.fill_rect(Rect2i(24, 22, 2, 30), linea)
	img.fill_rect(Rect2i(70, 22, 2, 30), linea)
	img.fill_rect(Rect2i(46, 22, 2, 28), sol)
	img.fill_rect(Rect2i(46, 36, 24, 2), sol)
	return ImageTexture.create_from_image(img)
