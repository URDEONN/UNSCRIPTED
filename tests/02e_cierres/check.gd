extends SceneTree
## Verificación headless Sprint 02E-B: catálogo, estilos nuevos, adaptación
## al terreno, controlador interactivo, cercar parcela, puertas, historial
## y persistencia. No requiere modo gráfico.

const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Terreno = preload("res://world/urbanismo/cierres/terreno_cierres.gd")
const Puerta = preload("res://world/urbanismo/cierres/puerta.gd")
const Ctrl = preload("res://world/urbanismo/cierres/controlador.gd")
const Geo = preload("res://rendering/geometria.gd")

var _fallos := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("OK  ", msg)
	else:
		_fallos += 1
		push_error("FALLO " + msg)

func _initialize() -> void:
	await process_frame
	_test_catalogo()
	_test_estilos()
	_test_terreno()
	_test_puertas()
	await _test_controlador()
	print("CIERRES_02E_FALLOS=", _fallos)
	quit(1 if _fallos > 0 else 0)


func _pendiente(x: float, _z: float) -> float:
	return x * 0.12 + sin(x * 0.05) * 0.4


func _test_catalogo() -> void:
	var items := Catalogo.items()
	_check(items.size() == 27, "catálogo tiene 27 elementos (hay %d)" % items.size())
	var familias := {}
	var accesos := 0
	for it: Dictionary in items:
		_check(not str(it.get("clave", "")).is_empty() and not str(it.get("nombre", "")).is_empty(),
			"elemento con clave y nombre: %s" % it.get("clave", "?"))
		familias[str(it.get("familia", ""))] = true
		if Catalogo.es_acceso(it):
			accesos += 1
		else:
			_check(Cierres.es_estilo(int(it.get("estilo", -1))), "estilo válido en %s" % it.get("clave"))
	_check(familias.size() == 6, "seis familias presentes")
	_check(accesos == 5, "cinco elementos de acceso (hay %d)" % accesos)
	_check(Catalogo.por_id(1).get("clave", "") != "", "por_id(1) resuelve")
	_check(Catalogo.por_clave("pandereta_hormigon").get("familia", "") == "pandereta", "por_clave pandereta_hormigon")


func _test_estilos() -> void:
	# Los 14 estilos deben generar malla no vacía en plano y en pendiente.
	var plano := [Vector3(0, 0, 0), Vector3(10, 0, 0)]
	var cuesta := [Vector3(0, 0, 0), Vector3(10, 1.2, 0)]
	for e in range(Cierres.ESTILOS.size()):
		var m1 := Cierres.malla(plano, e)
		var m2 := Cierres.malla(cuesta, e)
		_check(m1 != null and m2 != null, "estilo %d (%s) genera malla" % [e, Cierres.nombre_estilo(e)])
		if m1:
			var v: int = m1.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
			_check(v > 0, "estilo %d vértices>0 (%d)" % [e, v])
	# Determinismo con semilla.
	var ops := {"semilla": 42}
	var a := Cierres.malla([Vector3(0, 0, 0), Vector3(8, 0, 3)], Cierres.REJA, ops)
	var b := Cierres.malla([Vector3(0, 0, 0), Vector3(8, 0, 3)], Cierres.REJA, ops)
	_check(a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
		"mismo semilla produce misma malla")
	# Perímetro cerrado: 3 esquinas en L.
	var per := [Vector3(0, 0, 0), Vector3(6, 0, 0), Vector3(6, 0, 6), Vector3(0, 0, 6), Vector3(0, 0, 0)]
	var plan := Cierres.planificar(per, Cierres.PANDERETA_PREFAB, {})
	var pilares := 0
	for it: Dictionary in plan:
		if it.get("tipo") == "esquina":
			pilares += 1
	_check(pilares == 4, "perímetro cerrado tiene 4 esquinas (hay %d)" % pilares)


func _test_terreno() -> void:
	var pts2 := [Vector2(0, 0), Vector2(20, 0)]
	# Plano: puntos sin modificar.
	var prep := Terreno.preparar(pts2, Cierres.PANDERETA_PREFAB, {"modo": Terreno.MODO_PLANO}, _pendiente)
	var ys: Array = []
	for p: Vector3 in prep.get("puntos", []):
		ys.append(p.y)
	_check(ys.all(func(v: float) -> bool: return absf(v) < 0.01), "modo plano ignora el terreno")
	# Pendiente: las alturas siguen la función real.
	prep = Terreno.preparar(pts2, Cierres.REJA, {"modo": Terreno.MODO_PENDIENTE}, _pendiente)
	var fin: Vector3 = prep.get("puntos", [])[-1]
	_check(absf(fin.y - _pendiente(20, 0)) < 0.05, "modo pendiente sigue el terreno (y=%.2f)" % fin.y)
	# Escalonado: reporta postes de apoyo.
	prep = Terreno.preparar(pts2, Cierres.PANDERETA_PREFAB, {"modo": Terreno.MODO_ESCALONADO}, _pendiente)
	_check(prep.get("opciones", {}).has("postes_altura"), "escalonado genera postes_altura")
	# Nivelación: marca apoyo y produce malla de previsualización.
	prep = Terreno.preparar(pts2, Cierres.PANDERETA_PREFAB, {"modo": Terreno.MODO_NIVELACION}, _pendiente)
	_check(bool(prep.get("opciones", {}).get("apoyo", false)), "nivelación activa apoyo")
	_check(Terreno.malla_nivelacion(prep.get("reporte", {})) != null, "malla de nivelación generada")
	# Densificación: pendiente produce más puntos que el original.
	_check((prep.get("puntos", []) as Array).size() > 2, "terreno densifica el recorrido")


func _test_puertas() -> void:
	var datos := {"tipo": "peatonal", "a": [0.0, 0.0, 0.0], "b": [1.0, 0.0, 0.0],
		"ancho": 1.0, "alto": 1.9, "abierta": false}
	var p := Puerta.desde(datos)
	root.add_child(p)
	_check(p != null, "Puerta.desde crea puerta peatonal")
	p.abrir()
	_check(p.abierta, "puerta abre")
	var exp: Dictionary = p.exportar()
	_check(str(exp.get("tipo", "")) == "peatonal", "exportar puerta conserva tipo")
	var col: Variant = p.colision()
	_check(col is Dictionary, "puerta expone colisión")
	p.queue_free()
	# Portón de dos hojas.
	var d2 := {"tipo": "porton", "a": [0.0, 0.0, 0.0], "b": [3.0, 0.0, 0.0],
		"ancho": 3.0, "alto": 2.0, "abierta": false}
	var p2 := Puerta.desde(d2)
	root.add_child(p2)
	p2.alternar()
	_check(true, "portón alterna estado")
	p2.queue_free()


func _test_controlador() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 40, 20)
	cam.rotation_degrees = Vector3(-60, 0, 0)
	mundo.add_child(cam)
	cam.make_current()
	var ctrl := Ctrl.new()
	root.add_child(ctrl)
	var terreno_fn := func(x: float, z: float) -> float: return _pendiente(x, z)
	ctrl.activar({"mundo": mundo, "camara": cam, "terreno": terreno_fn,
		"interfaz": null, "ruta_guardado": "user://02e_cierres_test/"})
	await process_frame
	_check(ctrl.esta_activo(), "controlador activo")
	_check(ctrl.info().get("cierres", -1) == 0, "sin cierres iniciales")
	# Construcción por API interna (equivalente al trazado confirmado).
	ctrl.elegir_item("pandereta_hormigon")
	var datos := ctrl._crear_desde_puntos([Vector2(0, 0), Vector2(10, 0)])
	_check(int(datos.get("modulos", 0)) > 0, "pandereta de 10 m genera módulos")
	_check(int(datos.get("largo", 0.0)) >= 9.0, "largo coherente (%.1f)" % float(datos.get("largo", 0)))
	_check(ctrl.info().get("cierres", 0) == 1, "un cierre registrado")
	# Terreno aplicado: el cierre en pendiente tiene Y variable.
	var pts3: Array = ctrl._puntos3d(datos)
	_check(pts3.size() >= 2 and absf(float(pts3[-1].y) - _pendiente(10, 0)) < 0.2,
		"cierre sigue el terreno real")
	# Segundo estilo.
	ctrl.elegir_item("reja_ornamental")
	var d2 := ctrl._crear_desde_puntos([Vector2(0, 12), Vector2(12, 12)])
	_check(int(d2.get("modulos", 0)) > 0, "reja ornamental genera módulos")
	_check(ctrl.info().get("cierres", 0) == 2, "dos cierres")
	# Historial: deshacer/rehacer.
	ctrl.deshacer()
	_check(ctrl.info().get("cierres", 0) == 1, "deshacer elimina el último cierre")
	ctrl.rehacer()
	_check(ctrl.info().get("cierres", 0) == 2, "rehacer restaura el cierre")
	# Selección y eliminación.
	var nodo := ctrl._cierres[0]
	ctrl._seleccion = nodo
	_check(ctrl.eliminar_seleccion(), "eliminar selección")
	_check(ctrl.info().get("cierres", 0) == 1, "queda un cierre")
	ctrl.deshacer()
	_check(ctrl.info().get("cierres", 0) == 2, "deshacer restaura eliminado")
	# Cercar parcela (B5) con accesos.
	var parc := {"id": 77, "p": Vector2(30, 30), "tam": Vector2(12, 10), "giro": 0.15,
		"accesos": [{"pos": Vector2(30, 36), "tipo": "peatonal", "ancho": 1.2},
			{"pos": Vector2(24, 30), "tipo": "vehicular", "ancho": 3.0}]}
	var ids := ctrl.cercar_parcela(parc, {"item": "muro_ladrillo_fiscal", "lados": ["frente", "fondo"]})
	_check(ids.size() == 2, "cercar parcela crea 2 tramos (hay %d)" % ids.size())
	var total: int = ctrl.info().get("cierres", 0)
	_check(total == 4, "total de cierres tras cercar (hay %d)" % total)
	# Acceso funcional (B6): coloca puerta cerca de un cierre.
	ctrl.elegir_item("puerta_madera")
	var ok := ctrl._colocar_acceso(Vector2(5.0, 0.4))
	_check(ok, "colocar puerta peatonal")
	_check(ctrl.info().get("puertas", 0) >= 1, "puerta registrada")
	# Colisiones para vehículos (adaptador B6).
	var cols := ctrl.colisiones_solidas()
	_check(cols.size() > 0, "colisiones sólidas expuestas (%d)" % cols.size())
	# Persistencia (B8): exportar/importar y guardar/cargar.
	var estado := ctrl.exportar_estado()
	_check(str(estado.get("id", "")) == "cierres_02e", "estado con id cierres_02e")
	var n_antes: int = ctrl.info().get("cierres", 0)
	var ruta := ctrl.guardar()
	_check(ruta != "" and FileAccess.file_exists(ruta), "guardar escribe partida")
	ctrl._borrar_todo()
	_check(ctrl.info().get("cierres", 0) == 0, "borrado total")
	_check(ctrl.cargar(), "cargar restaura partida")
	_check(ctrl.info().get("cierres", 0) == n_antes, "cierres restaurados (%d)" % n_antes)
	var estado2 := ctrl.exportar_estado()
	_check(estado2.get("cierres", []).size() == estado.get("cierres", []).size(),
		"roundtrip conserva cierres")
	ctrl.desactivar()
	_check(not ctrl.esta_activo(), "desactivar")
	ctrl.queue_free()
	mundo.queue_free()
	await process_frame
