extends SceneTree
## Demostración gráfica Sprint 02E-B: catálogo completo, panderetas
## chilenas, modos de terreno, esquinas/perímetros, accesos funcionales,
## vista aérea/cercana, panel de interfaz y previsualización.
## Uso: godot --path . --script res://tests/02e_cierres/capturas.gd
## Requiere modo gráfico real (Vulkan).

const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Terreno = preload("res://world/urbanismo/cierres/terreno_cierres.gd")
const Puerta = preload("res://world/urbanismo/cierres/puerta.gd")
const Ctrl = preload("res://world/urbanismo/cierres/controlador.gd")
const PanelUI = preload("res://ui/02e_cierres/panel.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Geo = preload("res://rendering/geometria.gd")

var _out := "res://captures/02e_cierres"
var _n := 0
var _cam: Camera3D
var _mundo: Node3D
var _mat: Material


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capturas.gd requiere modo gráfico real.")
		quit(2)
		return
	_ejecutar.call_deferred()


func _esperar(n := 10) -> void:
	for i in n:
		await process_frame


func _escena_base() -> void:
	_mundo = Node3D.new()
	root.add_child(_mundo)
	var suelo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(400, 0.5, 400)
	suelo.mesh = bm
	suelo.position = Vector3(0, -0.25, -60)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("5d6b46")
	sm.roughness = 1.0
	suelo.material_override = sm
	_mundo.add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-52, -35, 0)
	sol.light_energy = 1.15
	_mundo.add_child(sol)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("9db8d6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8c4d0")
	e.ambient_light_energy = 0.65
	env.environment = e
	_mundo.add_child(env)
	_cam = Camera3D.new()
	root.add_child(_cam)
	_cam.current = true
	_mat = Arq.new().material


func _nodo_malla(mesh: ArrayMesh, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.position = pos
	_mundo.add_child(mi)
	return mi


## Tramo con el pipeline real: Terreno.preparar + Cierres.trazar.
func _tramo(pts2: Array, item: Dictionary, pos := Vector3.ZERO, altura_fn := Callable()) -> MeshInstance3D:
	var ops: Dictionary = item.get("opciones", {}).duplicate(true)
	if altura_fn.is_valid():
		ops["modo"] = Terreno.MODO_PENDIENTE
	var prep := Terreno.preparar(pts2, int(item.get("estilo", 0)), ops, altura_fn)
	var g := Geo.new()
	Cierres.trazar(g, prep.get("puntos", []), int(item.get("estilo", 0)), prep.get("opciones", {}))
	return _nodo_malla(_malla_segura(g), pos)


func _malla_segura(g: Geo) -> ArrayMesh:
	return g.malla() if not g.puntos.is_empty() else ArrayMesh.new()


func _camara(foco: Vector3, offset: Vector3, fov := 45.0) -> void:
	_cam.position = foco + offset
	_cam.look_at(foco, Vector3.UP)
	_cam.fov = fov


func _foto(nombre: String) -> void:
	await _esperar(12)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(_out + "/" + nombre)
	var err := img.save_png(ruta)
	if err == OK:
		_n += 1
		print("CAPTURA ", nombre, " ", img.get_width(), "x", img.get_height())
	else:
		push_error("No se pudo guardar " + ruta)


func _pendiente(x: float, z: float) -> float:
	return x * 0.10 + sin(x * 0.04 + z * 0.02) * 0.8


func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	_escena_base()
	var items := Catalogo.items()

	# --- 01: Catálogo completo (22 cierres en retícula) ---
	var cierres := []
	for it: Dictionary in items:
		if not Catalogo.es_acceso(it):
			cierres.append(it)
	var cols := 6
	for i in cierres.size():
		var f := Vector2i(i % cols, i / cols)
		_tramo([Vector2(f.x * 8.0, f.y * 8.0), Vector2(f.x * 8.0 + 5.5, f.y * 8.0)], cierres[i])
	_camara(Vector3(20, 0.5, 6), Vector3(0, 34, 26), 50.0)
	await _foto("01_catalogo_27.png")

	# --- 02: Panderetas chilenas sobre pendiente real ---
	var pand := []
	for it: Dictionary in items:
		if str(it.get("familia", "")) == "pandereta":
			pand.append(it)
	for i in pand.size():
		var x := i * 9.0
		_tramo([Vector2(x, 0), Vector2(x + 6.5, 4.5)], pand[i], Vector3.ZERO, _pendiente)
	_camara(Vector3(18, 1.0, 3), Vector3(0, 9, 17), 45.0)
	await _foto("02_panderetas_chilenas.png")

	# --- 03: Modos de terreno sobre la misma línea ---
	var base := Vector2(60, 0)
	var linea := [base, base + Vector2(14, 0), base + Vector2(26, 3)]
	# Mismo trazado en los 4 modos, separados en Z para comparar.
	var modos := [Terreno.MODO_PLANO, Terreno.MODO_PENDIENTE, Terreno.MODO_ESCALONADO, Terreno.MODO_NIVELACION]
	for i in modos.size():
		var it := Catalogo.por_clave("pandereta_hormigon")
		var ops: Dictionary = (it.get("opciones", {}) as Dictionary).duplicate(true)
		ops["modo"] = modos[i]
		var prep := Terreno.preparar(linea, int(it.estilo), ops, _pendiente)
		var g := Geo.new()
		Cierres.trazar(g, prep.get("puntos", []), int(it.estilo), prep.get("opciones", {}))
		_nodo_malla(_malla_segura(g), Vector3(0, 0, 14.0 * i))
	_camara(Vector3(73, 1.2, 20), Vector3(0, 10, 20), 45.0)
	await _foto("03_modos_terreno.png")

	# --- 04: Esquinas y perímetro residencial cerrado ---
	var per := [Vector2(110, 30), Vector2(122, 30), Vector2(122, 40), Vector2(110, 40), Vector2(110, 30)]
	_tramo(per, Catalogo.por_clave("pandereta_texturizada"), Vector3.ZERO, _pendiente)
	_tramo([Vector2(130, 30), Vector2(130, 40), Vector2(142, 40), Vector2(142, 30), Vector2(130, 30)],
		Catalogo.por_clave("reja_ornamental"), Vector3.ZERO, _pendiente)
	_camara(Vector3(126, 1.0, 35), Vector3(0, 14, 18), 45.0)
	await _foto("04_esquinas_perimetro.png")

	# --- 05: Accesos funcionales abiertos y cerrados ---
	var defs := [
		{"tipo": "peatonal", "ancho": 1.0, "alto": 1.9},
		{"tipo": "peatonal_madera", "ancho": 1.0, "alto": 1.9},
		{"tipo": "porton_doble", "ancho": 3.0, "alto": 2.0},
		{"tipo": "porton_corredera", "ancho": 3.0, "alto": 2.0},
		{"tipo": "porton_madera", "ancho": 3.0, "alto": 2.0},
	]
	for i in defs.size():
		var d: Dictionary = defs[i]
		d["a"] = [i * 8.0, 0.0, 60.0]
		d["b"] = [i * 8.0 + float(d.ancho), 0.0, 60.0]
		var p := Puerta.desde(d, _mat)
		_mundo.add_child(p)
		if i == 0 or i == 2 or i == 4:
			p.abrir()
	_camara(Vector3(16, 0.8, 60), Vector3(0, 6, 12), 50.0)
	await _foto("05_accesos_abiertos.png")

	# --- 06: Vista aérea del barrio de pruebas ---
	_camara(Vector3(60, 0, 30), Vector3(0, 90, 60), 55.0)
	await _foto("06_vista_aerea.png")

	# --- 07: Vista cercana (calidad de detalle) ---
	_camara(Vector3(116, 1.2, 34), Vector3(3, 2.2, 7), 40.0)
	await _foto("07_vista_cercana.png")

	# --- 08: Panel de interfaz con miniaturas reales ---
	var ctrl := Ctrl.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": _mundo, "camara": _cam, "terreno": _pendiente,
		"interfaz": null, "ruta_guardado": "user://02e_cierres_demo/"})
	await _esperar(40)
	var panel: Control = ctrl._panel
	if panel:
		panel.position = Vector2(40, 60)
		_camara(Vector3(126, 1.0, 35), Vector3(0, 16, 16), 45.0)
		await _foto("08_panel_ui.png")
		panel.queue_free()
	ctrl.desactivar()
	ctrl.queue_free()

	# --- 09: Previsualización fantasma (verde/rojo según validación) ---
	var ctrl2 := Ctrl.new()
	root.add_child(ctrl2)
	ctrl2.activar({"mundo": _mundo, "camara": _cam, "terreno": _pendiente,
		"interfaz": null, "ruta_guardado": "user://02e_cierres_demo/"})
	ctrl2.elegir_item("muro_ladrillo_fiscal")
	ctrl2.fijar_modo_trazado("polilinea")
	ctrl2._puntos = [Vector2(150, 55), Vector2(165, 55)]
	ctrl2._trazando = true
	ctrl2._cursor = Vector2(170, 60)
	ctrl2._actualizar_fantasma()
	_camara(Vector3(157, 1.0, 57), Vector3(0, 8, 14), 45.0)
	await _foto("09_preview_fantasma.png")
	ctrl2.desactivar()
	ctrl2.queue_free()

	print("ENTORNO engine=%s renderer=%s gpu=%s" % [
		Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name()])
	print("CIERRES_02E_CAPTURAS_OK n=%d" % _n)
	quit(0 if _n >= 9 else 1)
