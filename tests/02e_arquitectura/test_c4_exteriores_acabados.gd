extends SceneTree
## Pruebas automatizadas Fase C4: patios, superficies exteriores, elementos de patio,
## puntos de conexión para cierres (Devin) y acabados/paletas chilenas.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")

var fallos := 0


func _assert_ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		push_error("FALLO C4: " + msg)
	else:
		print("OK: ", msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var ctrl := Controlador.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": root})

	ctrl.nueva_parcela_rect(Vector3.ZERO, 18.0, 22.0)
	ctrl.agregar_rectangulo_paredes(Vector2(-5, -5), Vector2(5, 2))
	ctrl.fijar_acceso_principal(Vector2(0, 11))
	ctrl.fijar_acceso_vehicular(Vector2(6.5, 11), true)

	# 1. Las 7 superficies exteriores
	var mats_ext := Materiales.MATERIALES_EXTERIOR.keys()
	_assert_ok(mats_ext.size() == 7, "Catálogo exterior contiene 7 materiales (got %d)" % mats_ext.size())
	for i in mats_ext.size():
		var x0 := -8.0 + float(i) * 2.1
		var poli := Topo.rect_poligono(Vector2(x0 + 1.0, 6.0), 1.9, 3.0)
		var rs := ctrl.agregar_superficie_exterior(poli, str(mats_ext[i]))
		_assert_ok(bool(rs["ok"]), "Superficie exterior '%s' agregada" % mats_ext[i])

	# 2. Elementos de patio y decoraciones de jardín (sin cierres perimetrales)
	var els_ext := Datos.TIPOS_ELEMENTO_EXT.keys()
	_assert_ok(els_ext.size() >= 17, "Catálogo elementos exteriores contiene al menos 17 tipos (got %d)" % els_ext.size())
	for j in els_ext.size():
		var tipo_e := str(els_ext[j])
		var pos := Vector2(-6.5 + float(j % 4) * 4.2, 8.5 if j < 4 else -7.5)
		if tipo_e in ["entrada_vehicular", "estacionamiento", "piscina"]:
			_assert_ok(not bool(ctrl.agregar_elemento_exterior(tipo_e, pos, 0.0)["ok"]), "Rechaza " + tipo_e + " fuera de los límites")
			pos = pos.clamp(Vector2(-6.0, -8.0), Vector2(6.0, 8.0))
		var re := ctrl.agregar_elemento_exterior(tipo_e, pos, 0.0)
		_assert_ok(bool(re["ok"]), "Elemento exterior '%s' agregado" % tipo_e)

	# 3. Verificar puntos de conexión de cierres (compatibilidad con Devin)
	var pts_cierre := ctrl.consultar_puntos_conexion_cierres()
	var tiene_peat := false
	var tiene_veh := false
	var n_vert := 0
	for p: Dictionary in pts_cierre:
		var t := str(p.get("tipo", ""))
		if t == "acceso_peatonal": tiene_peat = true
		elif t == "acceso_vehicular": tiene_veh = true
		elif t == "vertice_parcela": n_vert += 1
	_assert_ok(n_vert == 4 and tiene_peat and tiene_veh, "API cierres expone 4 vértices + peatonal + vehicular")

	# 4. Probar las 6 paletas chilenas y acabados por pared
	var paletas := Materiales.PALETAS_CHILENAS.keys()
	_assert_ok(paletas.size() == 6, "Existen 6 paletas chilenas (got %d)" % paletas.size())
	for pk: String in paletas:
		ctrl.aplicar_paleta(pk)
		_assert_ok(str(ctrl.doc.get("paleta", "")) == pk, "Paleta '%s' aplicada" % pk)

	var p0 := Datos.obtener_planta(ctrl.doc, 0)
	var pid := str(p0["paredes"][0]["id"])
	_assert_ok(ctrl.pintar_pared(pid, true, "ladrillo", Color(0.68, 0.34, 0.25)), "Acabado exterior por pared modificado a ladrillo")
	_assert_ok(ctrl.pintar_pared(pid, false, "madera", Color(0.66, 0.50, 0.34)), "Acabado interior por pared modificado a madera")

	var chk := Geo.verificar_malla_valida(Geo.construir_vivienda_combinada(ctrl.doc)["mesh"])
	_assert_ok(bool(chk["ok"]) and int(chk["triangulos"]) > 100, "Malla C4 completa válida (tris=%d inv=%d deg=%d)" % [chk["triangulos"], chk["invalidos"], chk["degenerados"]])

	# Cada pieza en un solar limpio permite comprobar la elección más cercana.
	for clave: String in Datos.TIPOS_ELEMENTO_EXT:
		ctrl.nueva_parcela_rect(Vector3.ZERO, 18, 18)
		var colocado := ctrl.agregar_elemento_exterior(clave, Vector2.ZERO)
		ctrl.categoria = "SELECCIONAR"
		ctrl._on_click_corto(Vector2.ZERO,Vector2.ZERO)
		_assert_ok(ctrl.seleccion.get("id") == colocado.id, "Selección " + clave)
		_assert_ok(ctrl.rotar_elemento_exterior(colocado.id,-PI*0.5), "Rotación inversa " + clave)
		var doc := Datos.desde_json_dict(JSON.parse_string(JSON.stringify(Datos.a_json_dict(ctrl.doc))))
		var el: Dictionary = doc.exterior.elementos[0]
		_assert_ok(el.tipo == clave and is_equal_approx(el.rotacion,1.5*PI), "Persistencia " + clave)
		ctrl.categoria = "DEMOLICION"
		ctrl._on_click_corto(Vector2.ZERO,Vector2.ZERO)
		_assert_ok(ctrl.doc.exterior.elementos.is_empty(), "Demolición " + clave)
		ctrl.deshacer()
		_assert_ok(ctrl.doc.exterior.elementos.size() == 1, "Deshacer " + clave)
		ctrl.rehacer()
		_assert_ok(ctrl.doc.exterior.elementos.is_empty(), "Rehacer " + clave)
	var patio := Topo.rect_poligono(Vector2.ZERO, 6, 4)
	ctrl.agregar_superficie_exterior(patio)
	ctrl.categoria = "SELECCIONAR"
	ctrl._on_click_corto(Vector2.ZERO,Vector2.ZERO)
	_assert_ok(ctrl.seleccion.get("tipo") == "superficie_ext", "Seleccionar superficie")
	ctrl.categoria = "DEMOLICION"
	ctrl._on_click_corto(Vector2.ZERO,Vector2.ZERO)
	_assert_ok(ctrl.doc.exterior.superficies.is_empty(), "Demoler superficie")
	var buf := Geo.BufferMalla.new()
	Geo.superficie_terreno(buf, ctrl.doc, func(x: float, z: float) -> float: return 0.15*x+0.05*z, patio, 0.02, Color.WHITE)
	var sigue_cota := buf.puntos.size() > 6
	for punto: Vector3 in buf.puntos:
		sigue_cota = sigue_cota and absf(punto.y-0.15*punto.x-0.05*punto.z-0.02)<0.001
	_assert_ok(sigue_cota,"Pavimento con cota muestreada")
	ctrl.queue_free()
	print("TEST_C4_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)
