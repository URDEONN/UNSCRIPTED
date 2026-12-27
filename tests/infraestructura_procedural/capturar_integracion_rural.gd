extends SceneTree
## Captura real Vulkan Forward+ de `scenes/main/rural.tscn` con modelos D3 integrados (dia y noche).
## Sigue el patron exacto de tests/urbanismo_v21/capturas_v21.gd sin modificar escenas principales.

const OUT_DIR := "res://captures/integracion_d3"


func _esperar(n := 10) -> void:
	for _i in n:
		await process_frame


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("ERROR: capturar_integracion_rural.gd requiere Vulkan Forward+")
		quit(2)
		return
	_ejecutar.call_deferred()


func _colocar_d3(c: RefCounted, ed: Node, tm: String, id_d3: String, p: Vector2, giro := 0.0) -> void:
	var m: Dictionary = c.colocar_mobiliario(tm, p, giro, -1, false)
	if not m.is_empty():
		m["modelo_d3"] = id_d3
		var alt := float(ed.mobiliario.altura_anclaje_d3(id_d3))
		if alt > 0.0 and tm in ["poste_electrico", "farol"]:
			m["altura_anclaje"] = alt


func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	root.size = Vector2i(1280, 720)
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(18)

	var ed: Node = juego.editor
	var c: RefCounted = ed.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 40.0

	# Limpiar claro y trazar calle de prueba + transversal con cruce semaforizado.
	var tal: Array = juego.bosque.seleccionar(Vector2(0.0, yb + 4.0), 55.0)
	if not tal.is_empty():
		c.talar(tal)
	var v1: Dictionary = c.trazar(Vector2(-40.0, yb), Vector2(40.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v1)
	var v2: Dictionary = c.trazar(Vector2(0.0, yb - 20.0), Vector2(0.0, yb + 24.0), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v2)
	var nodo_c := Vector2i(0, int(round(yb)))
	if c.red.cruces.has(nodo_c):
		c.configurar_cruce(nodo_c, {"tipo": "semaforo", "ciclo": 37.0, "fase_offset": 0.0, "prioritaria_via": -1})

	# Colocar muestra real de los nuevos modelos D3 alrededor del cruce.
	_colocar_d3(c, ed, "poste_electrico", "poste_transformador_cl_01", Vector2(-12.0, yb - 5.2), 0.0)
	_colocar_d3(c, ed, "poste_electrico", "poste_hormigon_cruceta_cl_01", Vector2(12.0, yb - 5.2), 0.0)
	_colocar_d3(c, ed, "paradero", "paradero_urbano_cl_01", Vector2(9.0, yb + 5.8), PI)
	_colocar_d3(c, ed, "paradero", "paradero_rural_cl_01", Vector2(-11.0, yb + 5.8), PI)
	_colocar_d3(c, ed, "banca", "banca_urbana_cl_01", Vector2(10.5, yb + 10.5), PI)
	_colocar_d3(c, ed, "banca", "escano_plazoleta_cl_01", Vector2(16.5, yb + 12.5), PI * 0.5)
	_colocar_d3(c, ed, "fuente_agua", "fuente_plaza_cl_01", Vector2(11.5, yb + 14.5), 0.0)
	_colocar_d3(c, ed, "farol", "luminaria_parque_cl_01", Vector2(7.5, yb + 11.5), 0.0)
	_colocar_d3(c, ed, "farol", "luminaria_parque_cl_01", Vector2(15.5, yb + 17.0), 0.0)
	_colocar_d3(c, ed, "farol", "luminaria_residencial_cl_01", Vector2(-6.0, yb - 4.8), 0.0)
	_colocar_d3(c, ed, "farol", "luminaria_doble_brazo_cl_01", Vector2(19.0, yb - 4.8), 0.0)
	_colocar_d3(c, ed, "barrera_vial", "barrera_hormigon_jerson_cl_01", Vector2(-15.0, yb - 3.9), 0.0)
	_colocar_d3(c, ed, "barrera_vial", "defensa_metalica_cl_01", Vector2(-15.0, yb + 3.9), PI)
	_colocar_d3(c, ed, "basurero", "basurero_reciclaje_cl_01", Vector2(6.5, yb + 6.5), PI)
	_colocar_d3(c, ed, "jardinera", "jardinera_urbana_cl_01", Vector2(13.5, yb + 8.5), 0.0)
	_colocar_d3(c, ed, "letrero_calle", "totem_informativo_cl_01", Vector2(5.2, yb + 8.8), PI)
	_colocar_d3(c, ed, "letrero_calle", "semaforo_vehicular_horizontal_cl_01", Vector2(-5.0, yb + 5.0), 0.0)

	ed.mobiliario.forzar_reconstruccion()
	ed.senaletica.forzar_reconstruccion() if ed.senaletica.has_method("forzar_reconstruccion") else null
	ed.refrescar_capas_urbanas()

	var foco := Vector3(4.0, c.altura(Vector2(4.0, yb + 4.0)), yb + 5.0)
	juego.camara.foco = foco
	juego.camara.size = 34.0
	juego.camara.objetivo = 34.0
	juego.camara.angulo = 40.0
	juego.camara.giro = -22.0
	juego.camara.actualizar()

	# Toma 1: DIA (13:00).
	juego.hora_temporal = 13.0
	juego._solar()
	juego.actualizar_faros()
	await _esperar(10)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/rural_d3_dia.png"))
	print("INT_PNG: rural_d3_dia.png")

	# Toma 2: NOCHE (22:00).
	juego.hora_temporal = 22.0
	juego._solar()
	juego.actualizar_faros()
	ed.mobiliario.actualizar_iluminacion(true, foco, 2)
	await _esperar(10)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/rural_d3_noche.png"))
	print("INT_PNG: rural_d3_noche.png")

	print("CAPTURA_INTEGRACION_OK")
	quit(0)
