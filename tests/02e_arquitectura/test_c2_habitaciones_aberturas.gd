extends SceneTree
## Pruebas automatizadas Fase C2: detección topológica de habitaciones,
## puertas funcionales, ventanas reales, colisiones con vanos y conectividad NPC.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")

var fallos := 0


func _assert_ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		push_error("FALLO C2: " + msg)
	else:
		print("OK: ", msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var ctrl := Controlador.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": root})

	# 1. Habitación rectangular única
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 20.0)
	ctrl.agregar_rectangulo_paredes(Vector2(-6, -4), Vector2(6, 4))
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	_assert_ok(pl0["habitaciones"].size() == 1, "Detecta 1 habitación rectangular (got %d)" % pl0["habitaciones"].size())
	if pl0["habitaciones"].size() == 1:
		var h0: Dictionary = pl0["habitaciones"][0]
		_assert_ok(is_equal_approx(float(h0["area"]), 96.0), "Área habitación 12×8 = 96 m² (got %.2f)" % float(h0["area"]))
		_assert_ok(is_equal_approx(float(h0["perimetro"]), 40.0), "Perímetro = 40 m (got %.2f)" % float(h0["perimetro"]))

	# 2. División de habitación en 2 contiguas con pared compartida
	ctrl.agregar_pared(Vector2(0, -4), Vector2(0, 4))
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	_assert_ok(pl0["habitaciones"].size() == 2, "División crea 2 habitaciones contiguas (got %d)" % pl0["habitaciones"].size())

	var n_ext := 0
	var n_int := 0
	var pared_compartida_id := ""
	var pared_sur_id := ""
	var pared_norte_id := ""
	for m: Dictionary in pl0["paredes"]:
		if bool(m["es_exterior"]):
			n_ext += 1
		else:
			n_int += 1
			pared_compartida_id = str(m["id"])
		var mid_p := ((m["a"] as Vector2) + (m["b"] as Vector2)) * 0.5
		if mid_p.y > 3.9 and mid_p.x < 0.0:
			pared_sur_id = str(m["id"])
		if mid_p.y < -3.9 and mid_p.x > 0.0:
			pared_norte_id = str(m["id"])
	_assert_ok(n_int == 1 and n_ext == 6, "Clasificación interior/exterior correcta (int=%d ext=%d)" % [n_int, n_ext])

	# Asignar categorías funcionales
	if pl0["habitaciones"].size() >= 2:
		ctrl.configurar_habitacion(str(pl0["habitaciones"][0]["id"]), "living", "Living", "madera")
		ctrl.configurar_habitacion(str(pl0["habitaciones"][1]["id"]), "dormitorio", "Dormitorio 1", "piso_flotante")

	# 3. Puerta interior + puerta exterior + apertura/cierre
	var r_pi := ctrl.agregar_abertura(pared_compartida_id, "puerta", "interior", 0.5)
	_assert_ok(bool(r_pi["ok"]), "Puerta interior insertada en pared compartida")
	var r_pe := ctrl.agregar_abertura(pared_sur_id, "puerta", "principal", 0.5)
	_assert_ok(bool(r_pe["ok"]), "Puerta exterior principal insertada")
	var ab_id := str(r_pe.get("id", ""))
	_assert_ok(ctrl.alternar_puerta(ab_id) == true, "Puerta exterior se abre")
	_assert_ok(ctrl.alternar_puerta(ab_id) == false, "Puerta exterior se cierra")

	# 4. Ventana cerca de esquina y superposición deben ser rechazadas
	var r_esq := ctrl.agregar_abertura(pared_norte_id, "ventana", "mediana", 0.05)
	_assert_ok(not bool(r_esq["ok"]), "Ventana demasiado cerca de esquina rechazada")
	var r_ov := ctrl.agregar_abertura(pared_sur_id, "ventana", "mediana", 0.5)
	_assert_ok(not bool(r_ov["ok"]), "Abertura superpuesta rechazada")

	# 5. Probar los 6 tipos de puertas y 6 tipos de ventanas en validación y malla
	var r_v1 := ctrl.agregar_abertura(pared_norte_id, "ventana", "grande", 0.5)
	_assert_ok(bool(r_v1["ok"]), "Ventana grande insertada")
	_assert_ok(bool(ctrl.mover_abertura(str(r_v1["id"]), 0.42)["ok"]), "Abertura desplazada correctamente")
	_assert_ok(bool(ctrl.cambiar_subtipo_abertura(str(r_v1["id"]), "ventanal")["ok"]), "Ventana cambiada a ventanal")

	# 6. Verificar conectividad habitación <-> habitación <-> exterior y manifiesto NPC
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	var tiene_vecino := false
	var tiene_ext := false
	for h: Dictionary in pl0["habitaciones"]:
		if not h.get("vecinos", []).is_empty():
			tiene_vecino = true
		for acc: Dictionary in h.get("accesos", []):
			if bool(acc.get("exterior", false)):
				tiene_ext = true
	_assert_ok(tiene_vecino, "Conectividad entre habitaciones contiguas registrada")
	_assert_ok(tiene_ext, "Acceso exterior registrado en grafo de habitaciones")

	var mani := ctrl.consultar_manifiesto_npc()
	_assert_ok(not mani["puerta_principal"].is_empty() and mani["habitaciones"].size() == 2, "Manifiesto NPC expone puerta principal y habitaciones")

	# 7. Colisiones respetan el vano de puerta (2 tramos sólidos en vez de 1)
	var mesh_res := Geo.construir_planta_malla(ctrl.doc, 0, "completas")
	var cols_sur := 0
	for col_seg: Dictionary in mesh_res["colisiones"]:
		var my := ((col_seg["a"] as Vector2).y + (col_seg["b"] as Vector2).y) * 0.5
		var mx := ((col_seg["a"] as Vector2).x + (col_seg["b"] as Vector2).x) * 0.5
		if my > 3.9 and mx < 0.0:
			cols_sur += 1
	_assert_ok(cols_sur >= 3, "Colisión de pared con puerta subdividida (pilares + dintel = %d tramos)" % cols_sur)
	var chk := Geo.verificar_malla_valida(mesh_res["mesh"])
	_assert_ok(bool(chk["ok"]), "Malla C2 válida (verts=%d tris=%d inv=%d deg=%d)" % [chk["vertices"], chk["triangulos"], chk["invalidos"], chk["degenerados"]])

	# 8. Forma en L (cóncava) y punto transitable seguro interior
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 20.0)
	var poli_l := PackedVector2Array([
		Vector2(-5, 5), Vector2(5, 5), Vector2(5, 0),
		Vector2(0, 0), Vector2(0, -5), Vector2(-5, -5)
	])
	ctrl.agregar_poligono_paredes(poli_l, 0, true)
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	_assert_ok(pl0["habitaciones"].size() == 1, "Detecta habitación en L (got %d)" % pl0["habitaciones"].size())
	if pl0["habitaciones"].size() == 1:
		var hl: Dictionary = pl0["habitaciones"][0]
		_assert_ok(is_equal_approx(float(hl["area"]), 75.0), "Área habitación en L = 75 m² (got %.2f)" % float(hl["area"]))
		var pt_t: Vector2 = hl["punto_transitable"]
		_assert_ok(Geometry2D.is_point_in_polygon(pt_t, hl["poligono"]), "Punto transitable en L está dentro del recinto (%s)" % pt_t)

	# 9. Eliminar pared compartida fusiona habitaciones
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 20.0)
	ctrl.agregar_rectangulo_paredes(Vector2(-4, -3), Vector2(4, 3))
	var r_div := ctrl.agregar_pared(Vector2(0, -3), Vector2(0, 3))
	_assert_ok(Datos.obtener_planta(ctrl.doc, 0)["habitaciones"].size() == 2, "Antes de borrar muro divisor: 2 habitaciones")
	ctrl.eliminar_elemento("pared", str(r_div["ids"][0]))
	_assert_ok(Datos.obtener_planta(ctrl.doc, 0)["habitaciones"].size() == 1, "Al borrar muro divisor: se fusionan en 1 habitación")

	# 10. Verificar que todas las 8 puertas y 8 ventanas se construyen sin vértices inválidos
	ctrl.nueva_parcela_rect(Vector3.ZERO, 30.0, 30.0)
	ctrl.agregar_rectangulo_paredes(Vector2(-12, -5), Vector2(12, 5))
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	var p_s := ""
	var p_n := ""
	for m: Dictionary in pl0["paredes"]:
		var mp := ((m["a"] as Vector2) + (m["b"] as Vector2)) * 0.5
		if mp.y > 4.9:
			p_s = str(m["id"])
		elif mp.y < -4.9:
			p_n = str(m["id"])
	var t_pos := [0.0625, 0.1875, 0.3125, 0.4375, 0.5625, 0.6875, 0.8125, 0.9375]
	var pk := Datos.TIPOS_PUERTA.keys()
	var vk := Datos.TIPOS_VENTANA.keys()
	for i in pk.size():
		_assert_ok(bool(ctrl.agregar_abertura(p_s, "puerta", str(pk[i]), t_pos[i])["ok"]), "Puerta tipo '%s' OK" % pk[i])
	for j in vk.size():
		_assert_ok(bool(ctrl.agregar_abertura(p_n, "ventana", str(vk[j]), t_pos[j])["ok"]), "Ventana tipo '%s' OK" % vk[j])
	var chk_all := Geo.verificar_malla_valida(Geo.construir_planta_malla(ctrl.doc, 0, "completas")["mesh"])
	_assert_ok(bool(chk_all["ok"]), "Malla con 8 puertas + 8 ventanas válida (tris=%d inv=%d deg=%d)" % [chk_all["triangulos"], chk_all["invalidos"], chk_all["degenerados"]])

	# 11. División de pared remapea aberturas sin perderlas
	var r_div_ab := ctrl.dividir_pared(p_n, 0.5)
	_assert_ok(r_div_ab.size() == 2, "Pared con ventanas dividida en 2 sub-tramos")
	var abs_restantes: int = Datos.obtener_planta(ctrl.doc, 0)["aberturas"].size()
	_assert_ok(abs_restantes == 16, "Las 16 aberturas se preservan tras dividir pared (got %d)" % abs_restantes)

	# 12. División diagonal crea 2 habitaciones triangulares
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 20.0)
	ctrl.agregar_rectangulo_paredes(Vector2(-4, -4), Vector2(4, 4))
	ctrl.agregar_pared(Vector2(-4, -4), Vector2(4, 4))
	var n_diag: int = Datos.obtener_planta(ctrl.doc, 0)["habitaciones"].size()
	_assert_ok(n_diag == 2, "División diagonal detecta 2 recintos triangulares (got %d)" % n_diag)

	ctrl.queue_free()
	print("TEST_C2_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)
