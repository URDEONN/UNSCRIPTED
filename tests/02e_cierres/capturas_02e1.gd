extends SceneTree
## Demostración gráfica Sprint 02E.1-B (reparación del constructor).
## Escena de demostración con el pipeline real + una toma del mundo rural
## completo con el constructor activo y un cierre construido.
## Uso: godot --path . --script res://tests/02e_cierres/capturas_02e1.gd
## Requiere modo gráfico real (Vulkan).

const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Terreno = preload("res://world/urbanismo/cierres/terreno_cierres.gd")
const Puerta = preload("res://world/urbanismo/cierres/puerta.gd")
const Ctrl = preload("res://world/urbanismo/cierres/controlador.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Geo = preload("res://rendering/geometria.gd")

var _out := "res://captures/02e_1_cierres"
var _n := 0
var _cam: Camera3D
var _mundo: Node3D
var _mat: Material


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capturas_02e1.gd requiere modo gráfico real.")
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


func _foto(nombre: String, viewport: Viewport = null) -> void:
	await _esperar(12)
	var vp: Viewport = viewport if viewport else root
	var img := vp.get_texture().get_image()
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

	# --- 01: Catálogo completo en la escena de demostración ---
	var cierres := []
	for it: Dictionary in items:
		if not Catalogo.es_acceso(it):
			cierres.append(it)
	var cols := 6
	for i in cierres.size():
		var f := Vector2i(i % cols, i / cols)
		_tramo([Vector2(f.x * 8.0, f.y * 8.0), Vector2(f.x * 8.0 + 5.5, f.y * 8.0)], cierres[i])
	_camara(Vector3(20, 0.5, 6), Vector3(0, 34, 26), 50.0)
	await _foto("01_catalogo.png")

	# --- 02: Panderetas chilenas (prioridad del sprint) sobre pendiente ---
	var pand := []
	for it: Dictionary in items:
		if str(it.get("familia", "")) == "pandereta":
			pand.append(it)
	for i in pand.size():
		var x := i * 9.0
		_tramo([Vector2(x, 0), Vector2(x + 6.5, 4.5)], pand[i], Vector3.ZERO, _pendiente)
	_camara(Vector3(18, 1.0, 3), Vector3(0, 9, 17), 45.0)
	await _foto("02_panderetas_chilenas.png")

	# --- 03: Perímetro cerrado con esquina reforzada y portón ---
	var per := [Vector2(110, 30), Vector2(122, 30), Vector2(122, 40), Vector2(110, 40), Vector2(110, 30)]
	_tramo(per, Catalogo.por_clave("pandereta_texturizada"), Vector3.ZERO, _pendiente)
	# Portón sobre el lado sur del perímetro.
	var defs := {"tipo": "porton_doble", "ancho": 3.0, "alto": 2.0,
		"a": [110.5, 0.0, 40.0], "b": [113.5, 0.0, 40.0]}
	var p := Puerta.desde(defs, _mat)
	_mundo.add_child(p)
	p.abrir()
	_camara(Vector3(116, 1.0, 35), Vector3(0, 14, 18), 45.0)
	await _foto("03_perimetro_porton.png")

	# --- 04: Panel del constructor con miniaturas reales (primer plano) ---
	var ctrl := Ctrl.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": _mundo, "camara": _cam, "terreno": _pendiente,
		"interfaz": null, "ruta_guardado": "user://02e_cierres_demo/"})
	await _esperar(40)
	var panel: Control = ctrl._panel
	if panel:
		panel.position = Vector2(30, 40)
		_camara(Vector3(126, 1.0, 35), Vector3(0, 16, 16), 45.0)
		await _foto("04_panel_catalogo.png")
	ctrl.desactivar()
	ctrl.queue_free()
	await _esperar(4)

	# --- 05: Previsualización fantasma válida (verde) e inválida (rojo) ---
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
	await _foto("05_preview_valida.png")
	ctrl2.desactivar()
	ctrl2.queue_free()
	await _esperar(4)

	# --- 06: Mundo rural REAL con constructor activo y cierres construidos ---
	# Liberar la escena de demostración para no contaminar la toma de UI.
	if is_instance_valid(_mundo):
		_mundo.queue_free()
	if is_instance_valid(_cam):
		_cam.queue_free()
	await _esperar(6)
	var paq := load("res://scenes/02e_cierres/ConstructorCierres.tscn") as PackedScene
	if paq:
		var esc: Node = paq.instantiate()
		root.add_child(esc)
		for i in 300:
			await process_frame
			if esc.get("juego") and is_instance_valid(esc.juego) and esc.juego.get("editor"):
				break
		await _esperar(30)
		var juego: Node = esc.get("juego")
		var rctrl: Node = esc.get("ctrl")
		if juego and rctrl and rctrl.has_method("activar"):
			esc.activar()
			rctrl.elegir_item("pandereta_hormigon")
			# Construir un cierre real junto al foco de la cámara del juego.
			var f: Vector3 = juego.camara.foco
			var pts := [Vector2(f.x - 5.0, f.z - 3.0), Vector2(f.x + 5.0, f.z - 3.0),
				Vector2(f.x + 5.0, f.z + 3.0), Vector2(f.x - 5.0, f.z + 3.0)]
			rctrl._crear_desde_puntos(pts)
			await _esperar(30)
			# El mundo 3D vive en el SubViewport `mundo`; la interfaz en root.
			await _foto("06_mundo_real_cierres.png", juego.mundo)
			await _foto("07_interfaz_mundo_real.png", root)
			esc.queue_free()
			await _esperar(6)

	print("ENTORNO engine=%s renderer=%s gpu=%s" % [
		Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name()])
	print("CIERRES_02E1_CAPTURAS_OK n=%d" % _n)
	quit(0 if _n >= 6 else 1)
