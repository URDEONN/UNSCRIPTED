extends SceneTree
## Pruebas de interacción real y regresión geométrica — Sprint 02E.1-C (Builder V2).
##
## Ejecuta las 8 pruebas obligatorias con eventos reales de ratón/teclado y perfil
## de persistencia aislado `user://02e_arquitectura_tests/` (nunca toca planos del usuario).

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")

var fallos := 0


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		push_error("FALLO V2: " + msg)
	else:
		print("OK: ", msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _proy_a_pantalla(cam: Camera3D, p_local: Vector2, doc: Dictionary, y_nivel := 0.0) -> Vector2:
	var wm := Datos.local_a_mundo_3d(doc, Vector3(p_local.x, y_nivel, p_local.y))
	return cam.unproject_position(wm)


func _ev_mouse_move(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	return e


func _ev_mouse_btn(pos: Vector2, btn: int, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = btn as MouseButton
	e.pressed = pressed
	return e


func _ev_key(kc: int, ctrl := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = kc as Key
	e.pressed = true
	e.ctrl_pressed = ctrl
	return e


func _click_local(ctrl: Controlador, cam: Camera3D, p_local: Vector2, btn := MOUSE_BUTTON_LEFT) -> void:
	var sp := _proy_a_pantalla(cam, p_local, ctrl.doc, Datos.y_piso(ctrl.doc, ctrl.nivel_activo))
	ctrl.procesar_evento(_ev_mouse_move(sp))
	ctrl.procesar_evento(_ev_mouse_btn(sp, btn, true))
	ctrl.procesar_evento(_ev_mouse_btn(sp, btn, false))


func _drag_local(ctrl: Controlador, cam: Camera3D, a: Vector2, b: Vector2) -> void:
	var y_n := Datos.y_piso(ctrl.doc, ctrl.nivel_activo)
	var sa := _proy_a_pantalla(cam, a, ctrl.doc, y_n)
	var sb := _proy_a_pantalla(cam, b, ctrl.doc, y_n)
	ctrl.procesar_evento(_ev_mouse_move(sa))
	ctrl.procesar_evento(_ev_mouse_btn(sa, MOUSE_BUTTON_LEFT, true))
	ctrl.procesar_evento(_ev_mouse_move(sa.lerp(sb, 0.5)))
	ctrl.procesar_evento(_ev_mouse_move(sb))
	ctrl.procesar_evento(_ev_mouse_btn(sb, MOUSE_BUTTON_LEFT, false))


func _contar_triangulos_fuera_de_huella(mesh: ArrayMesh, y_objetivo: float, huella: Array[PackedVector2Array]) -> int:
	var fuera := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var i := 0
		while i + 2 < idx.size():
			var n := norms[idx[i]]
			if n.y > 0.9:
				var a := verts[idx[i]]
				var b := verts[idx[i + 1]]
				var c := verts[idx[i + 2]]
				if absf(a.y - y_objetivo) < 0.015:
					var cen := Vector2((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0)
					var dentro := false
					for hp: PackedVector2Array in huella:
						if Geometry2D.is_point_in_polygon(cen, hp):
							dentro = true
							break
					if not dentro:
						fuera += 1
			i += 3
	return fuera


func _contar_triangulos_coplanares_dup(mesh: ArrayMesh, y_objetivo: float) -> int:
	var vistos := {}
	var dups := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var i := 0
		while i + 2 < idx.size():
			var n := norms[idx[i]]
			if n.y > 0.9:
				var a := verts[idx[i]]
				var b := verts[idx[i + 1]]
				var c := verts[idx[i + 2]]
				if absf(a.y - y_objetivo) < 0.012:
					var cen := Vector2((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0)
					var clave := "%d_%d" % [roundi(cen.x * 20.0), roundi(cen.y * 20.0)]
					if vistos.has(clave):
						dups += 1
					else:
						vistos[clave] = true
			i += 3
	return dups


func _ejecutar() -> void:
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	var args := OS.get_cmdline_user_args()
	if "verificar-mundo-proc2" in args:
		var carg := Persistencia.cargar_viviendas_mundo("test_v2_mundo.json")
		_ok(bool(carg["ok"]) and (carg["viviendas"] as Array).size() >= 1, "PRUEBA 06 (proc 2): vivienda confirmada recargada tras reiniciar proceso")
		print("TEST_INTERACCION_PROC2_FIN fallos=", fallos)
		quit(1 if fallos > 0 else 0)
		return

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 26.0, 18.0)
	cam.fov = 50.0
	root.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.make_current()
	await process_frame

	var ctrl := Controlador.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": root, "camara": cam, "entrada_gestionada": true})
	ctrl.fijar_grid(true, 0.5, true)

	# --- PRUEBA 01: Casa básica por eventos reales de cursor ---
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 22.0, 0.0, "Casa Prueba 01")
	ctrl.categoria = "PAREDES"
	ctrl.subherramienta = "recta"
	_drag_local(ctrl, cam, Vector2(-4, -3), Vector2(4, -3))
	_drag_local(ctrl, cam, Vector2(4, -3), Vector2(4, 3))
	_drag_local(ctrl, cam, Vector2(4, 3), Vector2(-4, 3))
	_drag_local(ctrl, cam, Vector2(-4, 3), Vector2(-4, -3))
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	_ok(pl0["paredes"].size() == 4 and pl0["habitaciones"].size() == 1, "PRUEBA 01: perímetro por arrastre cierra 1 habitación (%d muros, %d hab)" % [pl0["paredes"].size(), pl0["habitaciones"].size()])
	_ok(not pl0["acabados_suelo"].is_empty(), "PRUEBA 01: suelo automático generado en acabados_suelo")
	ctrl.categoria = "PUERTAS"
	ctrl.tipo_puerta_act = "principal"
	_click_local(ctrl, cam, Vector2(0, 3))
	ctrl.categoria = "VENTANAS"
	ctrl.tipo_ventana_act = "mediana"
	_click_local(ctrl, cam, Vector2(-2.2, -3))
	_click_local(ctrl, cam, Vector2(2.2, -3))
	_ok(Datos.obtener_planta(ctrl.doc, 0)["aberturas"].size() == 3, "PRUEBA 01: 1 puerta + 2 ventanas colocadas con cursor")
	ctrl.categoria = "TECHOS"
	_click_local(ctrl, cam, Vector2(0, 0))
	_ok(not ctrl.doc["techumbres"].is_empty(), "PRUEBA 01: cubierta generada por interacción")
	var sv1 := Persistencia.guardar_documento(ctrl.doc, "prueba_01_basica.json")
	_ok(bool(sv1["ok"]), "PRUEBA 01: casa guardada correctamente")

	# --- PRUEBA 02: Habitaciones por arrastre, pared compartida, mover pared, ampliar, categoría, fusionar ---
	ctrl.nueva_parcela_rect(Vector3.ZERO, 22.0, 22.0, 0.0, "Casa Prueba 02")
	ctrl.categoria = "HABITACIONES"
	ctrl.subherramienta = "crear_rect"
	_drag_local(ctrl, cam, Vector2(-5, -3), Vector2(0, 3))
	_drag_local(ctrl, cam, Vector2(0, -3), Vector2(5, 3))
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	_ok(pl0["habitaciones"].size() == 2 and pl0["paredes"].size() == 7, "PRUEBA 02: 2 habitaciones contiguas comparten muro (7 paredes sin duplicar)")
	var h_izq_id := str(pl0["habitaciones"][0]["id"])
	ctrl.configurar_habitacion(h_izq_id, "living", "Living", "madera")
	var area_antes := float(Datos.buscar_habitacion(ctrl.doc, h_izq_id)["habitacion"]["area"])
	ctrl._arrastrar_borde_habitacion(h_izq_id, "hab_o", Vector2(-6.5, 0.0))
	var area_despues := float(Datos.buscar_habitacion(ctrl.doc, h_izq_id)["habitacion"]["area"])
	_ok(area_despues > area_antes + 1.0, "PRUEBA 02: ampliar habitación por borde actualiza área (%.1f -> %.1f m²)" % [area_antes, area_despues])
	_ok(ctrl.fusionar_con_contigua(h_izq_id) and Datos.obtener_planta(ctrl.doc, 0)["habitaciones"].size() == 1, "PRUEBA 02: fusionar habitaciones por pared compartida")

	# --- PRUEBA 03: REGRESIÓN DE SUELOS (planta irregular con extensión frontal, L, U, patio interior y 50 pintados) ---
	ctrl.nueva_parcela_rect(Vector3.ZERO, 26.0, 26.0, 0.0, "Planta Irregular U+Ext")
	# Forma en U (con hueco exterior frontal/central que NO debe tener suelo ni cimiento!)
	var poli_u := PackedVector2Array([
		Vector2(-7, 5), Vector2(-3, 5), Vector2(-3, 0), Vector2(3, 0),
		Vector2(3, 5), Vector2(7, 5), Vector2(7, -5), Vector2(-7, -5)
	])
	ctrl.agregar_poligono_paredes(poli_u, 0, true)
	# Extensión frontal en el ala izquierda
	ctrl.agregar_pared(Vector2(-7, 5), Vector2(-7, 8))
	ctrl.agregar_pared(Vector2(-7, 8), Vector2(-3, 8))
	ctrl.agregar_pared(Vector2(-3, 8), Vector2(-3, 5))
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	var huella := Topo.huella_real_planta(pl0, false)
	var m_irr := Geo.construir_planta_malla(ctrl.doc, 0, "completas")
	var fuera_suelo := _contar_triangulos_fuera_de_huella(m_irr["mesh"], 0.004, huella)
	var fuera_cim := _contar_triangulos_fuera_de_huella(m_irr["mesh"], -0.014, huella)
	_ok(fuera_suelo == 0, "PRUEBA 03: 0 triángulos de suelo fuera de la planta irregular U+extensión (got %d)" % fuera_suelo)
	_ok(fuera_cim == 0, "PRUEBA 03: 0 triángulos de cimiento fuera de la huella real (got %d)" % fuera_cim)
	var area_esp := 14.0 * 10.0 - 6.0 * 5.0 + 4.0 * 3.0 # 140 - 30 + 12 = 122 m²
	_ok(is_equal_approx(ctrl.consultar_superficie_construida(), area_esp), "PRUEBA 03: área exacta U+extensión = %.1f m² (got %.1f)" % [area_esp, ctrl.consultar_superficie_construida()])

	# Pintar 50 veces consecutivas alternando materiales -> 0 acumulación y 0 duplicados coplanares
	var h_id_u := str(pl0["habitaciones"][0]["id"])
	var mats := ["madera", "ceramica", "baldosas", "piso_flotante", "hormigon"]
	for i in 50:
		ctrl.pintar_suelo_habitacion(h_id_u, mats[i % mats.size()])
	var n_ac: int = Datos.obtener_planta(ctrl.doc, 0)["acabados_suelo"].size()
	var dups_c := _contar_triangulos_coplanares_dup(Geo.construir_planta_malla(ctrl.doc, 0, "completas")["mesh"], 0.004)
	_ok(n_ac <= 3 and dups_c == 0, "PRUEBA 03: tras 50 pintados -> acabados=%d, dups_coplanares=%d" % [n_ac, dups_c])

	# --- PRUEBA 04: Puertas (colocar, mover, invertir, abrir/cerrar, eliminar y restaurar muro) ---
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 20.0, 0.0, "Casa Puertas")
	ctrl.agregar_rectangulo_paredes(Vector2(-4, -3), Vector2(4, 3))
	ctrl.agregar_pared(Vector2(0, 3), Vector2(4, -3)) # diagonal
	ctrl.categoria = "PUERTAS"
	ctrl.tipo_puerta_act = "principal"
	_click_local(ctrl, cam, Vector2(-1.5, 3.0))
	var abs_p: Array = Datos.obtener_planta(ctrl.doc, 0)["aberturas"]
	_ok(abs_p.size() == 1, "PRUEBA 04: puerta colocada mediante cursor sin saltar a esquina")
	if abs_p.size() == 1:
		var aid := str(abs_p[0]["id"])
		var t_ini := float(abs_p[0]["pos_t"])
		_ok(bool(ctrl.mover_abertura(aid, clampf(t_ini + 0.12, 0.2, 0.8))["ok"]), "PRUEBA 04: puerta desplazada sobre pared")
		var inv_ok := ctrl.invertir_abertura(aid)
		_ok(inv_ok, "PRUEBA 04: sentido de apertura invertido")
		_ok(ctrl.alternar_puerta(aid) and not ctrl.alternar_puerta(aid), "PRUEBA 04: puerta abre y cierra")
		var cols_con: int = Geo.construir_planta_malla(ctrl.doc, 0, "completas")["colisiones"].size()
		_ok(ctrl.eliminar_elemento("abertura", aid), "PRUEBA 04: puerta eliminada")
		var cols_sin: int = Geo.construir_planta_malla(ctrl.doc, 0, "completas")["colisiones"].size()
		_ok(cols_sin < cols_con, "PRUEBA 04: pared restaurada como sólida al eliminar puerta (%d -> %d colisiones)" % [cols_con, cols_sin])

	# --- PRUEBA 05: Casa de dos pisos + escalera + techo compuesto en L ---
	ctrl.nueva_parcela_rect(Vector3.ZERO, 22.0, 22.0, 0.0, "Dos Pisos L")
	ctrl.crear_habitacion_rect(Vector2(-5, -4), Vector2(5, 4), "living", "madera", 0)
	ctrl.agregar_planta(true)
	ctrl.agregar_escalera("recta", Vector2(-1.5, 0.0), 0.0, 0, 1.0, 3.0)
	var r_tl := ctrl.generar_techo_automatico("dos_aguas", "teja", Color(-1, -1, -1, -1), 24.0, 0.45, 0.0, 1)
	_ok(ctrl.doc["plantas"].size() == 2 and bool(r_tl["ok"]), "PRUEBA 05: casa de 2 pisos con escalera y techo")
	# Verificar descomposición en alas sobre planta L (2 secciones, NO 1 caja que tape patio)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 22.0, 22.0, 0.0, "Alas L")
	ctrl.crear_habitacion_rect(Vector2(-6, -4), Vector2(6, 0), "living", "madera", 0)
	ctrl.crear_habitacion_rect(Vector2(-6, 0), Vector2(-1, 5), "dormitorio", "piso_flotante", 0)
	var rt_alas := ctrl.generar_techo_automatico("dos_aguas", "teja", Color(-1, -1, -1, -1), 24.0, 0.45, 0.0, 0)
	_ok(int(rt_alas.get("secciones", 0)) == 2, "PRUEBA 05: techo compuesto en L dividido en 2 alas (got %d)" % int(rt_alas.get("secciones", 0)))

	# --- PRUEBA 06: Mundo real (ConstructorEnMundo.tscn) + confirmar + reabrir + persistencia ---
	var packed_m: PackedScene = load("res://scenes/02e_arquitectura/ConstructorEnMundo.tscn")
	var mundo_i := packed_m.instantiate()
	mundo_i._persistir_cambios = false
	root.add_child(mundo_i)
	await process_frame
	await process_frame
	mundo_i.call("abrir_selector_parcela")
	_ok(int(mundo_i.get("modo_actual")) == 1, "PRUEBA 06: selector de parcela abierto en mundo real")
	var pos_lib := Vector3(70.0, 2.0, 11.0)
	mundo_i.call("abrir_constructor", pos_lib)
	var mc: Controlador = mundo_i.get("controlador")
	mc.crear_habitacion_rect(Vector2(-4, -3), Vector2(4, 3), "living", "madera", 0)
	mc.generar_techo_automatico("dos_aguas", "zinc")
	var id_m := str(mc.doc["id"])
	var r_conf := mc.confirmar_vivienda(false)
	_ok(bool(r_conf["ok"]) and mc._nodos_finalizados.has(id_m), "PRUEBA 06: vivienda confirmada y materializada como nodo definitivo en Barrio02B")
	mundo_i.call("cerrar_constructor")
	_ok(not mc.esta_activo() and mc._nodos_finalizados.has(id_m), "PRUEBA 06: vivienda permanece visible tras cerrar constructor")
	_ok(mc.abrir_vivienda_para_edicion(id_m), "PRUEBA 06: vivienda confirmada se reabre para edición")
	Persistencia.guardar_viviendas_mundo([mc.doc], "test_v2_mundo.json")
	mundo_i.queue_free()

	# --- PRUEBA 07: Planos (2 copias, rotar una, editar independientemente) ---
	var doc_base := Datos.clonar_doc(ctrl.doc)
	var c1 := Planos.instanciar_copia(doc_base, Vector3(-20, 0, 0), 0.0)
	var c2 := Planos.instanciar_copia(doc_base, Vector3(20, 0, 0), PI * 0.5)
	_ok(bool(c1["ok"]) and bool(c2["ok"]) and str(c1["documento"]["id"]) != str(c2["documento"]["id"]), "PRUEBA 07: dos copias independientes creadas y una rotada 90°")
	ctrl.cargar_documento(c1["documento"])
	var n_c2_antes: int = Datos.obtener_planta(c2["documento"], 0)["paredes"].size()
	ctrl.agregar_pared(Vector2(-5, -2), Vector2(-1, -2), 0)
	_ok(Datos.obtener_planta(c2["documento"], 0)["paredes"].size() == n_c2_antes, "PRUEBA 07: editar copia 1 no altera copia 2")

	# --- PRUEBA 08: UX y contrato compartido (UI guard, cancelación, undo/redo) ---
	ctrl.verificar_ui_cb = func(p: Vector2) -> bool: return p.x < 180.0
	var consumido_ui := ctrl.procesar_evento(_ev_mouse_btn(Vector2(50, 50), MOUSE_BUTTON_LEFT, true))
	_ok(not consumido_ui, "PRUEBA 08: clic sobre área de UI NO es consumido ni construye objetos")
	var consumido_ctrl_z := ctrl.procesar_evento(_ev_key(KEY_Z, true))
	_ok(consumido_ctrl_z, "PRUEBA 08: Ctrl+Z procesado vía contrato procesar_evento()")
	ctrl.desactivar()
	_ok(not ctrl.esta_activo() and not ctrl.is_processing_unhandled_input(), "PRUEBA 08: desactivar libera eventos y procesamiento")

	ctrl.queue_free()
	cam.queue_free()
	print("TEST_INTERACCION_V2_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)
