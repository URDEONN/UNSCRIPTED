extends SceneTree
## Capturas reales Vulkan Forward+ para verificar el hotfix de entradas en pendiente (C03, C04, C07),
## subestación P11 nivelada en Servicios, y cables evitando casas + máx 2 enlaces automáticos.

const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")

func _esperar(n := 10) -> void:
	for i in n:
		await process_frame

func _edif_forzado(c: RefCounted, tipo: String, p: Vector2, via_id: int, giro := 0.0, var_id := 0) -> int:
	var o: Dictionary = c.proponer(tipo, p, giro, false)
	o.variante = var_id
	o.error = ""
	o.etapa = 5
	o.cota = c.altura(p)
	var lx_g := CatEdif.x_garaje_local(tipo, var_id)
	o.entrada = o.acceso + Vector2(lx_g, 0.0).rotated(giro)
	o.garaje = CatEdif.tiene_garaje(tipo)
	o.via = via_id
	o.frente = c.vias[via_id].curva.get_closest_point(o.acceso) if via_id >= 0 and c.vias.has(via_id) else o.acceso
	o.salida = c.vias[via_id].curva.get_closest_point(o.entrada) if via_id >= 0 and c.vias.has(via_id) else o.entrada
	if c.confirmar(o):
		return int(o.id)
	return -1

func _foto(juego: Node, out_dir: String, nombre: String, foco: Vector3, size_cam: float, angulo := 36.0, giro := -10.0) -> void:
	juego.camara.foco = foco
	juego.camara.size = size_cam
	juego.camara.objetivo = size_cam
	juego.camara.angulo = angulo
	juego.camara.giro = giro
	juego.camara.actualizar()
	await _esperar(10)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(out_dir + "/" + nombre)
	img.save_png(ruta)
	print("CAPTURA ", nombre, " ", img.get_width(), "x", img.get_height())

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var out_dir := "res://captures/urbanismo_v2/hotfix"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	root.size = Vector2i(1280, 720)
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(15)

	var c = juego.editor.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 38.0
	var v_com: Dictionary = c.trazar(Vector2(-75.0, yb), Vector2(75.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_com)
	var vid_com := int(v_com.id)
	var tal_all: Array = juego.bosque.seleccionar(Vector2(0.0, yb - 12.0), 85.0)
	if not tal_all.is_empty():
		c.talar(tal_all)

	_edif_forzado(c, "C03", Vector2(-42.0, yb - 14.0), vid_com, 0.0, 0)
	_edif_forzado(c, "C07", Vector2(-10.0, yb - 14.0), vid_com, 0.0, 0)
	_edif_forzado(c, "C04", Vector2(24.0, yb - 14.5), vid_com, 0.0, 0)
	c.avanzar(21.0)
	juego.editor.reconstruir()
	juego.editor.obras.refrescar()
	juego.editor._refrescar_caminos_obras()

	# Subestación P11 nivelada en ladera + postes que NO atraviesan C04/casa.
	juego.editor.colocar_subestacion_local(Vector2(56.0, yb - 14.0), 0.0, int(v_com.id))
	for px: float in [2.0, 16.0, 30.0, 44.0]:
		c.colocar_mobiliario("poste_electrico", Vector2(px, yb - 4.4), 0.0, int(v_com.id), false)
	juego.editor.refrescar_capas_urbanas()

	await _foto(juego, out_dir, "01_c03_supermercado_entrada.png", Vector3(-42.0, 1.0, yb - 9.0), 22.0, 34.0, 0.0)
	await _foto(juego, out_dir, "02_c07_ferreteria_entrada.png", Vector3(-10.0, 1.0, yb - 9.0), 22.0, 32.0, 0.0)
	await _foto(juego, out_dir, "03_c04_servicentro_entrada.png", Vector3(24.0, 1.0, yb - 9.0), 24.0, 34.0, 0.0)
	await _foto(juego, out_dir, "04_p11_nivelada_y_cables.png", Vector3(44.0, 1.5, yb - 10.0), 34.0, 30.0, -14.0)

	# Verificar pestaña Servicios mostrando P11 con miniatura real.
	juego.editor.abrir()
	juego.editor.sub_servicios = 2
	juego.editor.elegir(5)
	await _foto(juego, out_dir, "05_ui_servicios_p11.png", Vector3(56.0, 1.5, yb - 12.0), 26.0, 32.0, -12.0)

	print("CAPTURAS_HOTFIX_V2_OK")
	quit(0)
