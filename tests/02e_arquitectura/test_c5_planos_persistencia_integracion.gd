extends SceneTree
## Pruebas automatizadas Fase C5: planos reutilizables, duplicación, rotación,
## edición independiente, las 5 viviendas demo, exportación de estado y persistencia.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")

var fallos := 0


func _assert_ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		push_error("FALLO C5: " + msg)
	else:
		print("OK: ", msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	var args := OS.get_cmdline_user_args()
	if "verificar-proceso-2" in args:
		var carg := Persistencia.cargar_estado_completo("test_c5_cross_proc.json")
		_assert_ok(bool(carg["ok"]) and (carg["viviendas"] as Array).size() == 5, "Persistencia entre procesos recarga las 5 viviendas demo")
		for vd: Dictionary in carg["viviendas"]:
			var chk := Geo.verificar_malla_valida(Geo.construir_vivienda_combinada(vd)["mesh"])
			_assert_ok(bool(chk["ok"]), "Vivienda recargada '%s' tiene malla válida (tris=%d)" % [vd.get("nombre", ""), chk["triangulos"]])
		print("TEST_C5_PROC2_FIN fallos=", fallos)
		quit(1 if fallos > 0 else 0)
		return

	var ctrl := Controlador.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": root})

	# 1. Construir y guardar las 5 viviendas de demostración usando las APIs públicas
	var docs := Demos.construir_y_guardar_todas(ctrl, true)
	_assert_ok(docs.size() == 5, "Se construyeron las 5 viviendas de demostración")
	for d: Dictionary in docs:
		var nom := str(d.get("nombre", ""))
		var mesh_res := Geo.construir_vivienda_combinada(d)
		var chk := Geo.verificar_malla_valida(mesh_res["mesh"])
		var meta := Planos.calcular_metadatos_plano(d)
		_assert_ok(bool(chk["ok"]) and int(chk["triangulos"]) > 40, "%s válida (tris=%d habs=%d pisos=%d sup=%.1f m²)" % [nom, chk["triangulos"], meta["n_habitaciones"], meta["n_plantas"], meta["superficie_m2"]])

	# 2. Verificar catálogo de planos guardado y descriptor para catalogo_edificios.gd
	var lista := Planos.listar_planos()
	_assert_ok(lista.size() >= 5, "Catálogo de planos contiene las 5 viviendas (total=%d)" % lista.size())
	var desc_cat := Planos.exportar_descriptor_catalogo(docs[1])
	_assert_ok(desc_cat.has("accesos_vehiculares") and int(desc_cat["pisos"]) == 2, "Descriptor compatible con catálogo residencial futuro")

	# 3. Colocar copia independiente rotada en otra parcela y verificar que editar la copia NO altera el original
	var orig_casa := docs[0]
	var n_paredes_orig: int = Datos.obtener_planta(orig_casa, 0)["paredes"].size()
	var destino_ok := Topo.rect_poligono(Vector2.ZERO, 16.0, 20.0)
	var r_copia := Planos.instanciar_copia(orig_casa, Vector3(45.0, 0.0, 20.0), PI * 0.5, destino_ok, "Copia Rotada Casa 01")
	_assert_ok(bool(r_copia["ok"]), "Copia rotada 90° validada en parcela compatible")

	var destino_chico := Topo.rect_poligono(Vector2.ZERO, 5.0, 5.0)
	var r_rech := Planos.instanciar_copia(orig_casa, Vector3(0.0, 0.0, 0.0), 0.0, destino_chico)
	_assert_ok(not bool(r_rech["ok"]), "Copia rechazada en parcela demasiado pequeña")

	ctrl.cargar_documento(r_copia["documento"])
	ctrl.agregar_pared(Vector2(-4.5, 1.5), Vector2(0.5, 1.5), 0)
	var n_paredes_copia: int = Datos.obtener_planta(ctrl.doc, 0)["paredes"].size()
	_assert_ok(n_paredes_copia > n_paredes_orig and Datos.obtener_planta(orig_casa, 0)["paredes"].size() == n_paredes_orig, "Edición en copia es independiente del original")

	# 4. Variante y exportación/importación de estado completo del controlador
	var var_doc := Planos.crear_variante(docs[2], "Moderna Variante Sur", "sur_chile")
	_assert_ok(str(var_doc["id"]) != str(docs[2]["id"]) and str(var_doc["paleta"]) == "sur_chile", "Variante creada con identidad independiente")

	var estado := ctrl.exportar_estado()
	_assert_ok(str(estado["modulo"]) == "arquitectura_editor_02e", "exportar_estado cumple contrato arquitectura_editor_02e")
	var ctrl2 := Controlador.new()
	root.add_child(ctrl2)
	ctrl2.importar_estado(estado)
	_assert_ok(Datos.obtener_planta(ctrl2.doc, 0)["paredes"].size() == n_paredes_copia, "importar_estado reconstruye el mismo documento")
	ctrl2.queue_free()

	# 5. Guardar estado para verificación entre procesos independientes
	var gs := Persistencia.guardar_estado_completo(docs, "test_c5_cross_proc.json")
	_assert_ok(bool(gs["ok"]), "Estado guardado para prueba entre procesos")

	# 6. Verificar compatibilidad con contrato de activación/desactivación repetida
	ctrl.desactivar()
	_assert_ok(not ctrl.esta_activo(), "Salir del constructor deja activo=false")
	ctrl.activar({"mundo": root})
	_assert_ok(ctrl.esta_activo(), "Reingresar al constructor deja activo=true")

	# 7. Eliminar plano temporal de prueba
	var r_tmp := Planos.guardar_plano(var_doc, "tmp_borrar_02e")
	_assert_ok(Planos.eliminar_plano(str(r_tmp["ruta"])), "Eliminación de plano temporal OK")

	# 8. Verificar carga de `ConstructorEnMundo.tscn` con el mundo real `Barrio02B`
	var packed_mundo: PackedScene = load("res://scenes/02e_arquitectura/ConstructorEnMundo.tscn")
	_assert_ok(packed_mundo != null, "Escena ConstructorEnMundo.tscn carga correctamente")
	if packed_mundo != null:
		var inst := packed_mundo.instantiate()
		root.add_child(inst)
		await process_frame
		await process_frame
		inst.call("abrir_constructor", Vector3(45.0, 0.0, 65.0))
		_assert_ok(bool(inst.get("controlador").esta_activo()), "Constructor se inyecta y activa dentro de Barrio02B real")
		inst.call("cerrar_constructor")
		_assert_ok(not bool(inst.get("controlador").esta_activo()), "Constructor se cierra limpiamente sin afectar Barrio02B")
		inst.queue_free()

	ctrl.queue_free()
	print("TEST_C5_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)
