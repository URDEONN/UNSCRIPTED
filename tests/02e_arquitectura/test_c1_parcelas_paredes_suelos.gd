extends SceneTree
## Pruebas automatizadas Fase C1: parcelas, cimientos, paredes, suelos, historial y persistencia.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")

var fallos := 0


func _assert_ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		push_error("FALLO C1: " + msg)
	else:
		print("OK: ", msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	var ctrl := Controlador.new()
	root.add_child(ctrl)
	ctrl.activar({"mundo": root, "pendiente_sintetica": 0.12})

	# 1. Parcela rectangular y poligonal
	var doc := ctrl.nueva_parcela_rect(Vector3.ZERO, 16.0, 20.0, 0.0, "Casa C1")
	_assert_ok(is_equal_approx(Topo.area_poligono(doc["parcela"]["poligono"]), 320.0), "Área parcela rectangular 16x20 = 320 m²")

	var poli_ok := PackedVector2Array([Vector2(-8, 10), Vector2(8, 10), Vector2(10, -4), Vector2(2, -10), Vector2(-9, -8)])
	var res_p := ctrl.establecer_poligono_parcela(poli_ok)
	_assert_ok(bool(res_p["ok"]), "Parcela poligonal válida aceptada")

	var poli_auto := PackedVector2Array([Vector2(-5, -5), Vector2(5, 5), Vector2(5, -5), Vector2(-5, 5)])
	var res_auto := Topo.validar_parcela(poli_auto)
	_assert_ok(not bool(res_auto["ok"]), "Autointersección de parcela detectada y rechazada")

	# 2. Cuadrícula y snap
	var s_grid := Topo.aplicar_ajuste(Vector2(1.13, 2.38), 0.25, true, {})
	_assert_ok((s_grid["punto"] as Vector2).distance_to(Vector2(1.25, 2.50)) < 0.01, "Snap a cuadrícula 0.25 m")

	# 3. Paredes rectas, diagonales, cruces en T y deduplicación
	ctrl.agregar_rectangulo_paredes(Vector2(-5, -4), Vector2(5, 4))
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	_assert_ok(pl0["paredes"].size() == 4, "Rectángulo crea 4 paredes sin duplicados")

	# Pared interior creando cruce en T sobre paredes norte y sur
	ctrl.agregar_pared(Vector2(0, -4), Vector2(0, 4))
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	_assert_ok(pl0["paredes"].size() == 7, "Cruce en T subdivide 2 paredes y crea 1 interior (total=7)")

	# Intentar duplicar la misma pared interior
	ctrl.agregar_pared(Vector2(0, -4), Vector2(0, 4))
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	_assert_ok(pl0["paredes"].size() == 7, "Pared colineal duplicada es omitida")

	# Pared diagonal
	ctrl.agregar_pared(Vector2(0, 0), Vector2(5, 4))
	pl0 = Datos.obtener_planta(ctrl.doc, 0)
	_assert_ok(pl0["paredes"].size() >= 8, "Pared diagonal agregada")

	# 4. Suelo manual poligonal y verificación geométrica de malla + cimientos en pendiente
	var res_s := ctrl.agregar_suelo_poligono(PackedVector2Array([Vector2(-5, 4), Vector2(0, 4), Vector2(0, -4), Vector2(-5, -4)]), "madera")
	_assert_ok(bool(res_s["ok"]), "Suelo poligonal agregado")

	var mesh_res := Geo.construir_planta_malla(ctrl.doc, 0, "completas", ctrl.adaptador.callable_altura())
	var check := Geo.verificar_malla_valida(mesh_res["mesh"])
	_assert_ok(bool(check["ok"]) and int(check["triangulos"]) > 20, "Malla C1 válida (verts=%d tris=%d inv=%d deg=%d)" % [check["vertices"], check["triangulos"], check["invalidos"], check["degenerados"]])

	# 5. Deshacer / rehacer
	var n_antes: int = pl0["paredes"].size()
	ctrl.deshacer() # deshace suelo
	ctrl.deshacer() # deshace diagonal
	var n_undo: int = Datos.obtener_planta(ctrl.doc, 0)["paredes"].size()
	_assert_ok(n_undo < n_antes, "Deshacer reduce paredes (%d -> %d)" % [n_antes, n_undo])
	ctrl.rehacer()
	var n_redo: int = Datos.obtener_planta(ctrl.doc, 0)["paredes"].size()
	_assert_ok(n_redo == n_antes, "Rehacer restaura paredes (%d)" % n_redo)

	# 6. Persistencia JSON independiente
	var save_res := Persistencia.guardar_documento(ctrl.doc, "test_c1_temp.json")
	_assert_ok(bool(save_res["ok"]), "Persistencia guarda JSON en user://02e_arquitectura/")
	var load_res := Persistencia.cargar_documento(str(save_res["ruta"]))
	_assert_ok(bool(load_res["ok"]) and Datos.obtener_planta(load_res["documento"], 0)["paredes"].size() == n_antes, "Persistencia recarga documento intacto")

	# 7. Desactivar libera procesamiento
	ctrl.desactivar()
	_assert_ok(not ctrl.esta_activo() and not ctrl.is_processing(), "Desactivar detiene _process")

	ctrl.queue_free()
	print("TEST_C1_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)
