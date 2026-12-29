extends SceneTree
## Pruebas automatizadas Fase C3: multi-planta, escaleras (recta/L/U),
## recorte real de hueco de escalera, doble altura, apoyos y 4 tipos de techumbre.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")

var fallos := 0


func _assert_ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		push_error("FALLO C3: " + msg)
	else:
		print("OK: ", msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var ctrl := Controlador.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": root})

	# 1. Crear casa base de 2 plantas
	ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 22.0)
	ctrl.agregar_rectangulo_paredes(Vector2(-5, -4), Vector2(5, 4), 0)
	ctrl.agregar_planta(true)
	_assert_ok(ctrl.doc["plantas"].size() == 2, "Segundo piso creado copiando perímetro inferior")

	# Ajustar altura de planta
	ctrl.ajustar_altura_planta(0, 2.8)
	_assert_ok(is_equal_approx(Datos.y_piso(ctrl.doc, 1), 3.02), "Cota del piso 2 = 2.80 + 0.22 = 3.02 m")

	# Comprobar apoyo estructural del piso 2 sobre el piso 1
	var apoyo := Topo.comprobar_apoyos_planta(ctrl.doc, 1)
	_assert_ok(bool(apoyo["ok"]) and float(apoyo["porcentaje_apoyo"]) >= 99.0, "Apoyo piso 2 = %.1f%%" % float(apoyo["porcentaje_apoyo"]))

	# 2. Agregar escaleras recta, en L y en U y verificar hueco real en losa superior
	for tipo_esc: String in ["recta", "en_l", "en_u"]:
		var r_esc := ctrl.agregar_escalera(tipo_esc, Vector2(-1.5, 0.0), 0.0, 0, 1.0, 3.0)
		_assert_ok(bool(r_esc["ok"]), "Escalera tipo '%s' creada" % tipo_esc)
		var esc: Dictionary = r_esc["escalera"]
		_assert_ok(int(esc["peldanos"]) >= 12, "Escalera '%s' tiene %d peldaños válidos" % [tipo_esc, esc["peldanos"]])
		var hp: PackedVector2Array = esc["poligono_hueco"]
		_assert_ok(hp.size() == 4 and Topo.area_poligono(hp) > 2.0, "Hueco de escalera '%s' calculado (%.2f m²)" % [tipo_esc, Topo.area_poligono(hp)])

		# Construir malla del piso 2 y verificar que el área superior de la losa NO cubre el hueco
		var m_p2 := Geo.construir_planta_malla(ctrl.doc, 1, "completas")
		var chk := Geo.verificar_malla_valida(m_p2["mesh"])
		_assert_ok(bool(chk["ok"]), "Losa piso 2 con hueco '%s' válida (tris=%d inv=%d deg=%d)" % [tipo_esc, chk["triangulos"], chk["invalidos"], chk["degenerados"]])

		# Verificar geométricamente que no hay triángulos de suelo horizontales en Y ~ 3.025 cubriendo el centro del hueco
		var centro_h := Topo.centroide_poligono(hp)
		var area_tapa_en_hueco := _medir_cobertura_hueco(m_p2["mesh"], Datos.y_piso(ctrl.doc, 1), centro_h)
		_assert_ok(area_tapa_en_hueco == 0, "Centro del hueco de escalera '%s' está realmente abierto en la losa superior" % tipo_esc)

		ctrl.eliminar_elemento("escalera", str(esc["id"]))

	# 3. Doble altura
	var da := PackedVector2Array([Vector2(1.0, 1.0), Vector2(4.0, 1.0), Vector2(4.0, -2.0), Vector2(1.0, -2.0)])
	ctrl.definir_doble_altura(1, da)
	var m_da := Geo.construir_planta_malla(ctrl.doc, 1, "completas")
	_assert_ok(bool(Geo.verificar_malla_valida(m_da["mesh"])["ok"]), "Doble altura recortada sin fallos")

	# 4. Los 4 tipos de techumbre con distintos materiales
	for par_t: Array in [
		["dos_aguas", "teja"],
		["cuatro_aguas", "teja_asfaltica"],
		["plano", "hormigon"],
		["una_pendiente", "zinc"],
	]:
		var rt := ctrl.generar_techo_automatico(par_t[0], par_t[1], Color(-1, -1, -1, -1), 26.0, 0.45, 0.0, 1)
		_assert_ok(bool(rt["ok"]), "Techo '%s' (%s) generado" % [par_t[0], par_t[1]])
		var mt := Geo.construir_techos_malla(ctrl.doc)
		var chkt := Geo.verificar_malla_valida(mt)
		_assert_ok(bool(chkt["ok"]) and int(chkt["triangulos"]) > 4, "Malla techo '%s' válida (tris=%d inv=%d deg=%d)" % [par_t[0], chkt["triangulos"], chkt["invalidos"], chkt["degenerados"]])

	# 5. Techo manual por secciones
	var rtm := ctrl.agregar_techo_manual(PackedVector2Array([Vector2(-5, 4), Vector2(0, 4), Vector2(0, -4), Vector2(-5, -4)]), "dos_aguas", "zinc", 1)
	_assert_ok(bool(rtm["ok"]), "Techo manual por sección creado")

	# 6. Eliminar segunda planta
	_assert_ok(ctrl.eliminar_planta(1), "Segunda planta eliminada limpiamente")
	_assert_ok(ctrl.doc["plantas"].size() == 1, "Queda 1 planta tras eliminación")
	_assert_ok(not ctrl.eliminar_planta(0), "Planta baja (nivel 0) protegida contra eliminación")

	ctrl.queue_free()
	print("TEST_C3_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)


func _medir_cobertura_hueco(mesh: ArrayMesh, y_piso: float, punto: Vector2) -> int:
	var hits := 0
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
				if absf(a.y - y_piso) < 0.08:
					var tri := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
					if Geometry2D.is_point_in_polygon(punto, tri):
						hits += 1
			i += 3
	return hits
