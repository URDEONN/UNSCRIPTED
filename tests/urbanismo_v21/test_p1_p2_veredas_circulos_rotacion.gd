extends SceneTree
## Pruebas unitarias y de integración para P1-09 (veredas y UI), P1-10 (círculos suaves) y P2-11 (rotación bidireccional).

const Geo = preload("res://rendering/geometria.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")

func _esperar(n := 4) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	_ejecutar.call_deferred()

func _verificar_normales_vereda(mesh: Mesh, etiqueta: String) -> void:
	assert(mesh != null and mesh.get_surface_count() > 0, "Vereda vacía en " + etiqueta)
	var arrays := mesh.surface_get_arrays(0)
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	assert(verts.size() > 0 and norms.size() == verts.size(), "Atributos inválidos en " + etiqueta)
	var sup_ok := 0
	var sup_inv := 0
	for n: Vector3 in norms:
		if absf(n.y) > 0.7:
			if n.y > 0.5:
				sup_ok += 1
			else:
				sup_inv += 1
	assert(sup_ok > 0, "Sin caras superiores en " + etiqueta)
	assert(sup_inv == 0, "Normales invertidas (%d) en %s" % [sup_inv, etiqueta])

func _ejecutar() -> void:
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(8)
	var ed = juego.editor
	var c = ed.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 40.0

	# 1. P1-09: Veredas en recta, curva y cruce con los 4 materiales.
	var v_recta: Dictionary = c.trazar(Vector2(-60.0, yb), Vector2(60.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_recta)
	var vid_recta := int(v_recta.id)
	var v_curva: Dictionary = c.trazar(Vector2(-50.0, yb + 34.0), Vector2(10.0, yb + 50.0), "Calle", Vector2(-20.0, yb + 64.0), false, "doble")
	c.confirmar(v_curva)
	var vid_curva := int(v_curva.id)
	var v_cruce: Dictionary = c.trazar(Vector2(0.0, yb), Vector2(0.0, yb + 34.0), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_cruce)
	var vid_cruce := int(v_cruce.id)

	ed.veredas.limpiar()
	ed.veredas.reconstruir(c)
	assert(ed.veredas.material.shader.resource_path == "res://rendering/shaders/vereda.gdshader", "Shader de vereda incorrecto")
	var nodos_ver := 0
	for ch: Node in ed.veredas.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
			_verificar_normales_vereda((ch as MeshInstance3D).mesh, ch.name)
			nodos_ver += 1
	assert(nodos_ver >= 3, "Se esperaban al menos 3 mallas de vereda/esquina")

	for mat_n: String in ["hormigon", "adoquin", "baldosa", "tierra"]:
		var m_pv: ArrayMesh = ed.veredas.crear_preview_via(c, c.vias[vid_recta], {"lado": "ambos", "ancho": 2.0, "material": mat_n, "franja_verde": true})
		_verificar_normales_vereda(m_pv, "preview_" + mat_n)

	# Flujo UI de Veredas: VÍAS + editor en calle seleccionada + aplicar + cancelar.
	ed.abrir()
	ed.elegir(1)
	assert(ed.subbarra.get_child_count() >= 10, "Controles de Veredas ausentes en VÍAS")
	ed.elegir(0)
	ed.seleccion = vid_recta
	ed.elegir(0)
	ed._abrir_editor_veredas()
	assert(ed.vereda_editando, "No se activó vereda_editando")
	assert(ed._preview_vereda_mesh.visible, "No se mostró preview 3D de vereda")
	ed.vereda_tmp_cfg = {"lado": "izquierda", "ancho": 2.5, "material": "baldosa", "franja_verde": false}
	ed._actualizar_preview_vereda()
	assert(ed._preview_vereda_mesh.visible, "Preview oculta tras cambiar cfg")
	ed._aplicar_vereda_en_via(vid_recta, ed.vereda_tmp_cfg, false)
	assert(str(c.vias[vid_recta].acera_cfg.get("lado", "")) == "izquierda", "No se aplicó lado izquierda")
	assert(is_equal_approx(float(c.vias[vid_recta].acera_cfg.get("ancho", 0.0)), 2.5), "No se aplicó ancho 2.5")
	assert(str(c.vias[vid_recta].acera_cfg.get("material", "")) == "baldosa", "No se aplicó material baldosa")
	ed._cancelar_editor_veredas()
	assert(not ed.vereda_editando and not ed._preview_vereda_mesh.visible, "Preview residual tras cancelar editor de veredas")

	# 2. P1-10: Círculos suaves adaptativos y precisión radial.
	var prev_verts := 0
	for rad: float in [0.8, 3.0, 6.0, 12.0]:
		var g := Geo.new()
		var centro := Vector2(10.0, yb + 12.0)
		var grosor := 0.14
		ed._circulo_suave(g, centro, rad, grosor)
		var m_c: ArrayMesh = g.malla()
		assert(m_c != null and m_c.get_surface_count() > 0, "Círculo vacío r=%.1f" % rad)
		var arr_c := m_c.surface_get_arrays(0)
		var vc: PackedVector3Array = arr_c[Mesh.ARRAY_VERTEX]
		assert(vc.size() >= 24 * 4, "Pocos segmentos en círculo r=%.1f" % rad)
		if rad >= 6.0:
			assert(vc.size() > prev_verts, "El muestreo no escala con el radio")
		prev_verts = vc.size()
		for p3: Vector3 in vc:
			var dist := Vector2(p3.x, p3.z).distance_to(centro)
			assert(absf(dist - rad) <= grosor * 0.5 + 0.02, "Vértice fuera de radio r=%.1f (dist=%.3f)" % [rad, dist])
	# Verificar P06 y P09 construyen sin errores.
	var arq := Arq.new()
	var m_p06 := arq.modelo("P06", 5, 0)
	var m_p09 := arq.modelo("P09", 5, 0)
	assert(m_p06 != null and m_p06.get_surface_count() > 0, "P06 vacío")
	assert(m_p09 != null and m_p09.get_surface_count() > 0, "P09 vacío")

	# 3. P2-11: Rotación bidireccional R (+15°) y Shift+R (-15°).
	var paso := deg_to_rad(15.0)
	for m_test: int in [3, 8, 9, 10]:
		ed.elegir(m_test)
		ed.giro = 0.0
		ed.giro_suelo = 0.0
		var ev_r := InputEventKey.new()
		ev_r.keycode = KEY_R
		ev_r.pressed = true
		ev_r.shift_pressed = false
		ed.entrada(ev_r)
		var val_mas: float = ed.giro_suelo if m_test == 10 else ed.giro
		assert(absf(val_mas - paso) < 0.001, "R no giró +15° en modo %d (got %.4f)" % [m_test, val_mas])
		var ev_sr := InputEventKey.new()
		ev_sr.keycode = KEY_R
		ev_sr.pressed = true
		ev_sr.shift_pressed = true
		ed.entrada(ev_sr)
		var val_cero: float = ed.giro_suelo if m_test == 10 else ed.giro
		assert(absf(val_cero) < 0.001, "Shift+R no giró -15° en modo %d (got %.4f)" % [m_test, val_cero])
		ed.entrada(ev_sr)
		var val_menos: float = ed.giro_suelo if m_test == 10 else ed.giro
		assert(absf(val_menos + paso) < 0.001, "Shift+R segundo giro erróneo en modo %d (got %.4f)" % [m_test, val_menos])

	print("TEST_P1_P2_VEREDAS_CIRCULOS_ROT_OK nodos_vereda=%d" % nodos_ver)
	juego.free()
	quit(0)
