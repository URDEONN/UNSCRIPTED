extends SceneTree
## Pruebas automatizadas P1-07 (desconexión individual, bloqueo de autoreconexión,
## compatibilidad lógica con variantes de postes de Claude, guardado/carga y Ctrl+Z/Y)
## y P1-08 (preview real de catenaria, sin poste fantasma en modo conectar/desconectar).

const RedElectrica = preload("res://simulation/infrastructure/red_electrica.gd")

func _esperar(n := 4) -> void:
	for i in n:
		await process_frame

func _fallo(msg: String) -> void:
	printerr("FALLO P1_CABLES: ", msg)
	quit(1)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	# 1. Prueba lógica pura de variantes de postes y bloqueo manual.
	var red := RedElectrica.new()
	var n1 := red.registrar_nodo("poste_electrico", Vector2(0, 0), -1.0, 1, -1, 10, -1, 0.0, "hormigon_doble", [Vector3(-1.1, 0.0, 0.0), Vector3(1.1, 0.0, 0.0)], {"radio_servicio": 48.0})
	var n2 := red.registrar_nodo("poste_electrico", Vector2(18, 0), -1.0, 1, -1, 11, -1, 0.0, "hormigon_doble", [Vector3(-1.1, 0.0, 0.0), Vector3(1.1, 0.0, 0.0)], {"radio_servicio": 48.0})
	var pts1 := red.puntos_anclaje_mundo(int(n1.id))
	if pts1.size() != 2 or not is_equal_approx(pts1[0].x, -1.1):
		_fallo("Variante con anclajes_locales personalizados falló: %s" % str(pts1))
		return
	var auto_ids := red.autoconectar_nodo(int(n1.id))
	if auto_ids.size() != 1:
		_fallo("Autoconexión inicial falló: %s" % str(auto_ids))
		return
	var cid := auto_ids[0]
	if red.buscar_cable_cerca(Vector2(9.0, 0.8), 2.5) != cid:
		_fallo("buscar_cable_cerca no encontró el cable #%d" % cid)
		return
	if not red.desconectar(cid, true):
		_fallo("desconectar manual falló")
		return
	if not red.autoconectar_nodo(int(n1.id)).is_empty():
		_fallo("Autoconexión recreó un cable desconectado manualmente")
		return
	var exp := red.exportar()
	var red2 := RedElectrica.new()
	red2.importar(exp)
	if not red2.autoconectar_nodo(int(n1.id)).is_empty():
		_fallo("pares_bloqueados no persistió en exportar/importar")
		return
	# Conexión manual sí debe desbloquearlo.
	var man := red2.conectar(int(n1.id), int(n2.id), false)
	if man.has("error"):
		_fallo("Conexión manual no desbloqueó el par: %s" % str(man))
		return
	print("OK P1-07 lógica: variantes, desconexión, bloqueo autoreconexión y persistencia")

	# 2. Prueba integrada en UI: sin poste fantasma, catenaria real, desconexión y Ctrl+Z/Y.
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(6)
	var ed = juego.editor
	var c = ed.ciudad
	var pm: Vector3 = juego.mapa.eje(juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0)))
	var yb: float = pm.z + 40.0
	var v1: Dictionary = c.trazar(Vector2(-50.0, yb), Vector2(50.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v1)
	c.colocar_mobiliario("poste_electrico", Vector2(-10.0, yb + 4.4), 0.0, int(v1.id), false)
	c.colocar_mobiliario("poste_electrico", Vector2(10.0, yb + 4.4), 0.0, int(v1.id), false)
	ed.refrescar_capas_urbanas(true)
	if ed.red_electrica.cables.size() != 1:
		_fallo("Se esperaba 1 cable automático entre postes, hay %d" % ed.red_electrica.cables.size())
		return
	var cid_ui := int(ed.red_electrica.cables.keys()[0])
	var nid_a := int(ed.red_electrica.cables[cid_ui].a_id)
	var nid_b := int(ed.red_electrica.cables[cid_ui].b_id)
	var pos_b: Vector2 = ed.red_electrica.nodos[nid_b].p
	ed.abrir()
	ed.sub_urbano = 0
	ed.elegir(9)
	ed._elegir_extra("mob_poste_electrico")
	ed._modo_cable = "conectar"
	ed.conectar_cable_activo = true
	ed._nodo_cable_a = nid_a
	ed.cursor = Vector2.INF
	ed.prever(pos_b)
	if ed.fantasma_extra != null:
		_fallo("En modo Conectar cable todavía aparece un poste fantasma")
		return
	if not ed._preview_cable_mesh.visible or ed._preview_cable_mesh.mesh == null:
		_fallo("En modo Conectar cable no se mostró la vista previa catenaria")
		return
	# Desconectar desde modo desconectar + verificar Ctrl+Z y Ctrl+Y.
	ed._modo_cable = "desconectar"
	ed.conectar_cable_activo = false
	ed.cursor = Vector2.INF
	ed.prever(Vector2(0.0, yb + 4.4))
	if not ed._preview_cable_mesh.visible:
		_fallo("En modo Desconectar cable no se resaltó el tramo bajo el cursor")
		return
	var cb_snap: Dictionary = ed.red_electrica.cables[cid_ui].duplicate(true)
	ed.red_electrica.desconectar(cid_ui, true)
	ed._registrar_hist_extra("baja", [{"clase": "cable", "id": cid_ui, "id_actual": cid_ui, "a_id": int(cb_snap.a_id), "b_id": int(cb_snap.b_id)}])
	ed._sincronizar_red_electrica()
	if not ed.red_electrica.cables.is_empty():
		_fallo("sincronizar_red_electrica recreó el cable desconectado manualmente")
		return
	ed.historia(false)
	if ed.red_electrica.cables.size() != 1:
		_fallo("Ctrl+Z no restauró el cable desconectado")
		return
	ed.historia(true)
	if not ed.red_electrica.cables.is_empty():
		_fallo("Ctrl+Y no volvió a desconectar el cable")
		return
	ed.cancelar()
	if ed._preview_cable_mesh.visible:
		_fallo("Cancelar no ocultó _preview_cable_mesh")
		return
	print("OK P1-08 UI: sin poste fantasma, catenaria real, desconexión, no autoreconexión y Ctrl+Z/Y")
	print("TEST_P1_CABLES_OK")
	quit(0)
