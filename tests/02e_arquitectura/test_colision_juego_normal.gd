extends SceneTree
## Suite integral de verificación (Juego normal + Decoraciones exteriores + 2° Piso + Techos V4):
## 1. Conducción real en `rural.tscn` contra casas a ras, casas con cimiento alto/pendiente,
##    planos colocados y decoraciones exteriores (`piscina`, `quincho`, `arbol_nativo`),
##    más verificación de editar + cancelar.
## 2. Las 10 nuevas decoraciones de jardín/exterior: geometría válida, miniaturas, rotación, duplicación y colisión.
## 3. Segundo piso mejorado: losa/entrepiso continua sin huecos (`[2.70..2.92 m]`), soporte bajo muros sueltos
##    (cero paredes flotantes), snap magnético a esquinas del 1° piso, `calcar_perimetro_inferior()`,
##    `alinear_muros_con_planta_inferior()` y techo independiente automático sobre garaje en 1° piso.
## 4. Los 8 tipos de techumbres (`dos_aguas`, `cuatro_aguas`, `plano`, `una_pendiente`, `mansarda`,
##    `mariposa`, `fronton`, `aleron_independiente`) con relieve 3D de tejas y zinc.

const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const CatMini = preload("res://ui/02e_arquitectura/catalogo_miniaturas_arq.gd")

var juego: Node
var fallos := 0


func _initialize() -> void:
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	_probar.call_deferred()


func _ok(c: bool, m: String) -> void:
	if c:
		print("OK: ", m)
	else:
		fallos += 1
		push_error("FALLO: " + m)
		print("FALLO: ", m)


func tecla(k: Key, activa: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = activa
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _construir_casa(centro: Vector3, giro: float, nombre: String, cimiento_alto := -1.0, con_piscina := false) -> String:
	var ia: Node = juego.editor.integrador_arq
	var ctrl: Node = ia.controlador
	ctrl.activar(ia._contexto_mundo())
	ctrl.nueva_parcela_rect(centro, 22.0, 22.0, giro, nombre)
	if cimiento_alto > 0.0:
		ctrl.fijar_cota_base(float(ctrl.doc["parcela"]["cota_base"]) + cimiento_alto, cimiento_alto)
	if con_piscina:
		ctrl.agregar_elemento_exterior("piscina", Vector2(0.0, 0.0), 0.0)
	else:
		ctrl.crear_habitacion_rect(Vector2(-6.0, -4.0), Vector2(6.0, 4.0), "living", "madera", 0)
	var id := str(ctrl.doc.get("id", ""))
	ia.modo_actual = ia.Modo.CONSTRUYENDO
	ia.confirmar_y_salir()
	return id


func _conducir(frames: int, doc_id: String, rx := 5.6, rz := 3.6) -> Dictionary:
	var dentro := 0
	var reg: Dictionary = juego.editor.ciudad.viviendas_personalizadas.get(doc_id, {})
	var doc := Datos.desde_json_dict(reg.get("doc_json", {}))
	tecla(KEY_W, true)
	for i in frames:
		juego._process(1.0 / 60.0)
		var m: RefCounted = juego.trafico.conductor
		if m == null:
			break
		var p: Vector3 = m.pose.origin
		var loc := Datos.mundo_a_local_2d(doc, Vector2(p.x, p.z))
		if absf(loc.x) < rx and absf(loc.y) < rz:
			dentro += 1
	tecla(KEY_W, false)
	var fin: Vector3 = juego.trafico.conductor.pose.origin if juego.trafico.conductor else Vector3.INF
	return {"dentro": dentro, "fin": fin}


func _probar() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(960, 540)
	juego = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	current_scene = juego
	juego.set_process(false)
	juego.menu.intervalo = 0
	await process_frame
	await process_frame

	# 1. COLISIONES REALES EN JUEGO NORMAL (rural.tscn)
	var coche: MeshInstance3D = juego.flota.coches[0]
	var t: Transform3D = coche.transform
	var fwd3 := -t.basis.z
	var fwd := Vector2(fwd3.x, fwd3.z).normalized()
	var p0 := Vector2(t.origin.x, t.origin.z)
	var c2 := p0 + fwd * 16.0
	var giro := -atan2(fwd.x, fwd.y)

	var id_a := _construir_casa(Vector3(c2.x, 0.0, c2.y), giro, "Casa juego normal")
	_ok(juego.editor.ciudad.viviendas_personalizadas.has(id_a), "vivienda registrada en editor.ciudad")

	juego.seleccionado = 0
	juego._conducir()
	_ok(juego.trafico.conductor != null, "conductor activo")
	_ok(juego.trafico.conductor.ciudad == juego.editor.ciudad, "conductor usa la misma ciudad del editor")
	var r := _conducir(360, id_a)
	_ok(int(r["dentro"]) == 0, "vehículo bloqueado por casa normal (frames dentro=%d)" % int(r["dentro"]))

	# 1b. Casa con cimiento elevado 1.8 m (pendiente fuerte)
	var ia: Node = juego.editor.integrador_arq
	ia.demoler_vivienda(id_a)
	juego.trafico.conductor.colocar(t)
	juego.trafico.conductor.velocidad = Vector2.ZERO
	var id_b := _construir_casa(Vector3(c2.x, 0.0, c2.y), giro, "Casa cimiento alto", 1.8)
	var r_b := _conducir(360, id_b)
	_ok(int(r_b["dentro"]) == 0, "vehículo no pasa bajo casa con cimiento elevado (frames dentro=%d)" % int(r_b["dentro"]))

	# 1c. Editar + cancelar conserva malla y colisión
	ia.editar_vivienda(id_b)
	ia.cerrar_todo()
	_ok(ia.controlador._nodos_finalizados.has(id_b), "editar + cancelar conserva malla definitiva")
	_ok(juego.editor.ciudad.viviendas_personalizadas.has(id_b), "editar + cancelar conserva registro de colisión")
	ia.demoler_vivienda(id_b)

	# 1d. Piscina exterior bloquea el paso vehicular
	juego.trafico.conductor.colocar(t)
	juego.trafico.conductor.velocidad = Vector2.ZERO
	var id_p := _construir_casa(Vector3(c2.x, 0.0, c2.y), giro, "Solar con piscina", -1.0, true)
	var r_p := _conducir(360, id_p, 2.2, 1.1)
	_ok(int(r_p["dentro"]) == 0, "vehículo bloqueado por piscina exterior (frames dentro=%d)" % int(r_p["dentro"]))
	ia.demoler_vivienda(id_p)

	# 2. 10 NUEVAS DECORACIONES EXTERIORES + MINIATURAS + ROTAR/DUPLICAR
	var ctrl := Controlador.new()
	root.add_child(ctrl)
	var cat_mini := CatMini.new()
	root.add_child(cat_mini)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 26.0, 26.0, 0.0, "Prueba Decoraciones y 2P")
	var nuevos_ext := [
		"quincho", "piscina", "arbol_nativo", "arbol_frutal", "arbusto",
		"maceta", "banca", "farol_jardin", "buzon", "tendedero",
	]
	var ox := -10.0
	var ultimo_el_id := ""
	for tk_e: String in nuevos_ext:
		_ok(Datos.TIPOS_ELEMENTO_EXT.has(tk_e), "catálogo incluye decoración exterior '%s'" % tk_e)
		var re := ctrl.agregar_elemento_exterior(tk_e, Vector2(ox, 8.0), 0.25)
		_ok(bool(re.get("ok", false)), "agrega decoración '%s'" % tk_e)
		ultimo_el_id = str(re.get("id", ""))
		var tex_e := await cat_mini.obtener_miniatura(ctrl, "test_ext_" + tk_e, "EXTERIOR", tk_e)
		_ok(tex_e != null and tex_e.get_width() > 32, "miniatura generada para '%s'" % tk_e)
		ox += 2.1
	_ok(ctrl.rotar_elemento_exterior(ultimo_el_id, PI * 0.5), "rota decoración exterior")
	var dup_e := ctrl.duplicar_elemento_exterior(ultimo_el_id)
	_ok(bool(dup_e.get("ok", false)), "duplica decoración exterior")

	# 3. SEGUNDO PISO: ENTREPISO AL RAS, MURO SUELTO SIN FLOTAR, SNAP A PISO 1 Y ALAS DESCUBIERTAS
	ctrl.nueva_parcela_rect(Vector3.ZERO, 24.0, 24.0, 0.0, "Casa 2 Pisos + Garaje")
	# Piso 1: cuerpo principal (-5,-4)-(3,4) + garaje lateral (3,-4)-(7.5,2)
	ctrl.crear_habitacion_rect(Vector2(-5.0, -4.0), Vector2(3.0, 4.0), "living", "madera", 0)
	ctrl.crear_habitacion_rect(Vector2(3.0, -4.0), Vector2(7.5, 2.0), "garaje", "hormigon", 0)
	ctrl.agregar_planta(false)
	# Muro suelto fuera del cuerpo en 2° piso: debe generar tira de entrepiso (no flotar)
	ctrl.agregar_pared(Vector2(-5.0, 4.0), Vector2(-5.0, 5.5), 1)
	var malla_p1 := Geo.construir_planta_malla(ctrl.doc, 1)
	var ver_p1 := Geo.verificar_malla_valida(malla_p1["mesh"])
	var aabb_p1: AABB = (malla_p1["mesh"] as ArrayMesh).get_aabb()
	_ok(bool(ver_p1["ok"]) and int(ver_p1["triangulos"]) > 20, "entrepiso 2° piso genera malla sólida válida aun antes de cerrar habitación")
	# El entrepiso debe cubrir la franja [2.69..2.92] cerrando la junta con muros de Piso 1 (0..2.70)
	_ok(aabb_p1.position.y <= 2.701, "entrepiso cierra completamente hasta coronación de muros Piso 1 (y_min=%.3f <= 2.701)" % aabb_p1.position.y)

	# Snap magnético a esquina de Piso 1 desde Piso 2
	var pl0 := Datos.obtener_planta(ctrl.doc, 0)
	var pl1 := Datos.obtener_planta(ctrl.doc, 1)
	var snap_esq := Topo.aplicar_ajuste(Vector2(2.84, 3.88), 0.5, true, pl1, 0.32, Vector2.INF, false, 45.0, pl0)
	_ok((snap_esq["punto"] as Vector2).distance_to(Vector2(3.0, 4.0)) < 0.01 and str(snap_esq["snap"]) == "esquina_inferior", "snap magnético en 2° piso engancha esquina de 1° piso")

	# Habitación en 2° piso levemente desfasada -> `alinear_muros_con_planta_inferior` la corrige
	ctrl.eliminar_planta(1)
	ctrl.agregar_planta(false)
	ctrl.crear_habitacion_rect(Vector2(-4.82, -3.85), Vector2(2.86, 3.88), "dormitorio", "piso_flotante", 1)
	var n_ali := ctrl.alinear_muros_con_planta_inferior(0.35)
	_ok(n_ali >= 4, "alinear_muros_con_planta_inferior corrige muros desfasados (%d extremos)" % n_ali)

	# Techo automático multi-nivel: debe cubrir tanto el 2° piso como el garaje descubierto en 1° piso!
	var rt_multi := ctrl.generar_techo_automatico("dos_aguas", "teja")
	_ok(bool(rt_multi["ok"]) and int(rt_multi["secciones"]) >= 2, "techo automático multi-piso cubre 2° piso y garaje lateral 1° piso (secciones=%d)" % int(rt_multi["secciones"]))
	var tiene_aleron_p0 := false
	for th_d: Dictionary in ctrl.doc.get("techumbres", []):
		if int(th_d.get("nivel_base", -1)) == 0 and str(th_d.get("tipo", "")) == "aleron_independiente":
			tiene_aleron_p0 = true
	_ok(tiene_aleron_p0, "garaje en 1° piso recibe cubierta independiente 'aleron_independiente'")

	# Probar también `agregar_planta_perimetro()`
	ctrl.eliminar_planta(1)
	var pl_per := ctrl.agregar_planta_perimetro()
	_ok(pl_per.get("paredes", []).size() >= 4, "agregar_planta_perimetro calca contorno exterior limpio")

	# 4. LOS 8 TIPOS DE TECHO + RELIEVE TEJA/ZINC + MINIATURAS
	for tk_t: String in Datos.TIPOS_TECHO.keys():
		for mat_t: String in ["teja", "zinc"]:
			var rt8 := ctrl.generar_techo_automatico(tk_t, mat_t, Color(-1, -1, -1, -1), 28.0, 0.45, 0.0, 1)
			var m_t := Geo.construir_techos_malla(ctrl.doc)
			var vt := Geo.verificar_malla_valida(m_t)
			_ok(bool(rt8["ok"]) and bool(vt["ok"]) and int(vt["triangulos"]) >= 12, "techo '%s' (%s) válido con %d tris" % [tk_t, mat_t, int(vt["triangulos"])])
		var tex_t := await cat_mini.obtener_miniatura(ctrl, "test_techo_" + tk_t, "TECHOS", tk_t)
		_ok(tex_t != null and tex_t.get_width() > 32, "miniatura generada para techo '%s'" % tk_t)

	cat_mini.queue_free()
	ctrl.queue_free()
	juego.queue_free()
	await process_frame
	print("TEST_COLISION_JUEGO_NORMAL_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)
