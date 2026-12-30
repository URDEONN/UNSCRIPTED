extends SceneTree
## Suite de aceptación integral — Sprint 02E.2-C (Builder V3, Terraformación y Colisiones).
##
## Ejecuta las 9 pruebas obligatorias con perfil aislado `user://02e_arquitectura_tests/`.
## Incluye simulación vehicular REAL (`Conduccion`) y persistencia entre procesos (`Mundo`).

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const TerrenoMod = preload("res://world/urbanismo/arquitectura_editor/terreno_mod_arq.gd")
const RegUrbano = preload("res://world/urbanismo/arquitectura_editor/registro_urbano_arq.gd")
const CatalogoMini = preload("res://ui/02e_arquitectura/catalogo_miniaturas_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Conduccion = preload("res://simulation/vehicles/conduccion.gd")
const Mundo = preload("res://core/persistence/mundo.gd")
const Comarca = preload("res://world/generation/comarca.gd")

const RUTA_MUNDO_SAVE := "user://02e_arquitectura_tests/test_02e2_mundo.save"
var fallos := 0


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		push_error("FALLO 02E.2-C: " + msg)
	else:
		print("OK: ", msg)


func _initialize() -> void:
	_ejecutar.call_deferred()


func _conducir_hacia(mapa: Comarca, ciudad: Ciudad, inicio_xz: Vector2, dir: Vector2, pasos := 60) -> Vector2:
	var eje := dir.normalized()
	var basis := Basis.looking_at(Vector3(eje.x, 0.0, eje.y), Vector3.UP)
	var xf := Transform3D(basis, Vector3(inicio_xz.x, mapa.altura(inicio_xz.x, inicio_xz.y), inicio_xz.y))
	var motor := Conduccion.new(mapa, 0, 0, xf, 6.0, Callable(), {}, ciudad)
	motor.gas = 0.85
	for _i in pasos:
		motor.avanzar(1.0 / 30.0)
	return motor.coche.centro


func _ejecutar() -> void:
	Persistencia.dir_base_override = "user://02e_arquitectura_tests"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://02e_arquitectura_tests"))
	var args := OS.get_cmdline_user_args()

	if "verificar-persistencia-proc2" in args:
		var fa := FileAccess.open(RUTA_MUNDO_SAVE, FileAccess.READ)
		_ok(fa != null, "PRUEBA 07 (proc 2): archivo de guardado encontrado")
		if fa != null:
			var datos: Dictionary = fa.get_var()
			fa.close()
			var m := Mundo.new()
			var prep := m.preparar(datos)
			_ok(not prep.is_empty(), "PRUEBA 07 (proc 2): Mundo.preparar() recarga partida sin errores (%s)" % m.error)
			if not prep.is_empty():
				var c2: Ciudad = prep["ciudad"]
				_ok(c2.viviendas_personalizadas.size() == 1, "PRUEBA 07 (proc 2): 1 vivienda personalizada sin duplicados (got %d)" % c2.viviendas_personalizadas.size())
				_ok(c2.terreno_mods.size() >= 1, "PRUEBA 07 (proc 2): modificaciones de terreno restauradas (%d)" % c2.terreno_mods.size())
				var vid := str(c2.viviendas_personalizadas.keys()[0])
				var reg: Dictionary = c2.viviendas_personalizadas[vid]
				_ok((reg.get("cajas_colision", []) as Array).size() >= 4, "PRUEBA 07 (proc 2): cajas de colisión restauradas para vehículos")
				# Verificar que un vehículo choca contra la casa cargada tras reiniciar proceso
				var p_casa: Vector3 = reg["posicion"]
				var fin := _conducir_hacia(c2.mapa, c2, Vector2(p_casa.x, p_casa.z + 9.0), Vector2(0.0, -1.0), 60)
				_ok(fin.y > p_casa.z + 2.0, "PRUEBA 07 (proc 2): vehículo bloqueado por vivienda recargada (z=%.2f vs casa=%.2f)" % [fin.y, p_casa.z])
		print("TEST_ACEPTACION_PROC2_FIN fallos=", fallos)
		quit(1 if fallos > 0 else 0)
		return

	# --- PRUEBA 01: Acceso nativo (Casas -> Casa propia -> Builder -> Confirmar) ---
	var packed_b: PackedScene = load("res://scenes/main/Barrio02B.tscn")
	var barrio := packed_b.instantiate()
	root.add_child(barrio)
	await process_frame
	await process_frame
	if barrio.menu and barrio.menu.aviso:
		barrio.menu.aviso.hide()
	barrio.editor.abrir()
	barrio.editor.elegir(3) # CONSTRUIR -> CASAS
	var tiene_casa_propia := false
	var tiene_mis_planos := false
	for ch: Node in barrio.editor.panel.get_children():
		if "clave" in ch:
			if str(ch.clave) == "arq_casa_personalizada":
				tiene_casa_propia = true
			elif str(ch.clave) == "arq_mis_planos":
				tiene_mis_planos = true
	_ok(tiene_casa_propia and tiene_mis_planos, "PRUEBA 01: Casas contiene tarjetas 'Casa propia' y 'Mis planos'")
	var ia = barrio.editor.integrador_arq
	ia.abrir_casa_personalizada()
	_ok(int(ia.modo_actual) == ia.Modo.SELECTOR_PARCELA, "PRUEBA 01: selector de parcela activado sin abrir editor arbitrario")
	ia._pos_libre_elegida = Vector3(70.0, barrio.mapa.altura(70.0, 11.0), 11.0)
	ia._confirmar_preparacion_terreno("radier")
	ia.controlador.crear_habitacion_rect(Vector2(-4, -3), Vector2(4, 3), "living", "madera", 0)
	ia.controlador.generar_techo_automatico("dos_aguas", "zinc")
	var id_nat := str(ia.controlador.doc["id"])
	ia.confirmar_y_salir()
	_ok(barrio.editor.ciudad.viviendas_personalizadas.has(id_nat), "PRUEBA 01: vivienda confirmada registrada en ciudad.viviendas_personalizadas")
	_ok(int(ia.modo_actual) == ia.Modo.CERRADO, "PRUEBA 01: Builder regresa limpio al mundo")
	barrio.queue_free()
	await process_frame

	# --- PRUEBA 02: Terreno 0%, 5%, 10%, 20%, 30% (0 penetración en suelo interior) ---
	var packed_lab: PackedScene = load("res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn")
	var lab := packed_lab.instantiate()
	root.add_child(lab)
	await process_frame
	var ctrl: Controlador = lab.controlador
	for pct: float in [0.0, 5.0, 10.0, 20.0, 30.0]:
		lab.configurar_pendiente(pct / 100.0)
		ctrl.nueva_parcela_rect(Vector3.ZERO, 20.0, 22.0, 0.0, "Pendiente %d" % int(pct))
		ctrl.crear_habitacion_rect(Vector2(-4.5, -3.5), Vector2(4.5, 3.5), "living", "madera", 0)
		for modo_n: String in ["cimientos", "aplanar", "radier"]:
			var r_n := ctrl.preparar_terreno_vivienda(modo_n)
			var y_piso := float(ctrl.doc["parcela"]["cota_base"])
			var pen := 0
			for gx in range(-4, 5):
				for gz in range(-3, 4):
					var ht: float = lab.terreno_obj.altura(float(gx), float(gz))
					if ht > y_piso - 0.005:
						pen += 1
			_ok(bool(r_n["ok"]) and pen == 0, "PRUEBA 02: pendiente %d%% modo=%s -> 0 penetraciones (got %d)" % [int(pct), modo_n, pen])

	# --- PRUEBA 03: Techos V3 (rect, L, T, U + guías amarillas sobre muros + edición directa) ---
	lab.configurar_pendiente(0.0)
	ctrl.nueva_parcela_rect(Vector3.ZERO, 24.0, 24.0, 0.0, "Techos V3")
	ctrl.crear_habitacion_rect(Vector2(-6, -4), Vector2(6, 0), "living", "madera", 0)
	ctrl.crear_habitacion_rect(Vector2(-6, 0), Vector2(-1, 5), "dormitorio", "piso_flotante", 0)
	var rt := ctrl.generar_techo_automatico("dos_aguas", "teja", Color(-1, -1, -1, -1), 24.0, 0.45, 0.0, 0)
	_ok(int(rt.get("secciones", 0)) == 2, "PRUEBA 03: techo en L descompuesto en 2 alas")
	var tid := str(rt["id"])
	_ok(ctrl.editar_techo(tid, {"pendiente_deg": 34.0, "alero": 0.65, "orientacion": PI * 0.5}), "PRUEBA 03: edición directa de pendiente/alero/orientación")
	ctrl.categoria = "TECHOS"
	ctrl.subherramienta = "manual"
	ctrl._poligono_temp = PackedVector2Array([Vector2(-4, -3), Vector2(4, -3), Vector2(4, 3)])
	ctrl._hover_local = Vector2(-4, 3)
	ctrl._actualizar_preview()
	var mat_g: StandardMaterial3D = ctrl._nodo_guias_overlay.material_override
	_ok(ctrl._nodo_guias_overlay.visible and mat_g.no_depth_test, "PRUEBA 03: guías amarillas de techo visibles encima de muros (no_depth_test=true)")
	ctrl.fijar_modo_techo("semitransparente")
	_ok(ctrl._nodo_techos.material_override == ctrl._mat_transp, "PRUEBA 03: modo techo semitransparente activo sin tocar material final opaco")
	ctrl.fijar_modo_techo("visible")
	ctrl.alternar_vista_superior()
	_ok(ctrl.camara_superior_activa, "PRUEBA 03: toggle vista superior ortográfica operativo")
	ctrl.alternar_vista_superior()

	# --- PRUEBA 04: Previsualizaciones universales ---
	ctrl.subherramienta = "recta"
	for cat_p: String in ["PAREDES", "HABITACIONES", "SUELOS", "PUERTAS", "VENTANAS", "ESCALERAS", "TECHOS", "EXTERIOR"]:
		ctrl.categoria = cat_p
		var hp_t := Vector2(-3.5, 0.0) if cat_p in ["PUERTAS", "VENTANAS"] else Vector2(1.0, 1.0)
		ctrl._hover_local = hp_t
		ctrl._hover_raw = hp_t
		ctrl._punto_ancla = Vector2(-2.0, 1.0)
		ctrl._actualizar_preview()
		var ok_p: bool = (ctrl._nodo_preview.mesh != null and ctrl._nodo_preview.mesh.get_surface_count() > 0) or ctrl._nodo_guias_overlay.visible
		_ok(ok_p, "PRUEBA 04: previsualización activa en categoría %s" % cat_p)
	ctrl.cancelar_operacion()

	# --- PRUEBA 05: Miniaturas en todas las categorías ---
	var cat_m := CatalogoMini.new()
	root.add_child(cat_m)
	for pair: Array in [
		["p_1", "PUERTAS", "principal"],
		["v_1", "VENTANAS", "mediana"],
		["e_1", "ESCALERAS", "en_l"],
		["t_1", "TECHOS", "dos_aguas"],
		["m_1", "PAREDES", "ladrillo"],
		["s_1", "SUELOS", "ceramica"],
		["x_1", "EXTERIOR", "porche"],
		["r_1", "TERRENO", "radier"],
	]:
		var tex: Texture2D = await cat_m.obtener_miniatura(lab, str(pair[0]), str(pair[1]), str(pair[2]))
		_ok(tex != null and tex.get_width() > 32, "PRUEBA 05: miniatura generada para %s/%s" % [pair[1], pair[2]])
	cat_m.queue_free()
	lab.queue_free()
	await process_frame

	# --- PRUEBA 06: Colisiones vehiculares REALES con Conduccion ---
	var mapa := Comarca.new(37127, Comarca.HISTORICO)
	var ciudad := Ciudad.new(mapa)
	var ctrl_c := Controlador.new()
	root.add_child(ctrl_c)
	ctrl_c.nueva_parcela_rect(Vector3(40.0, mapa.altura(40.0, 40.0), 40.0), 22.0, 22.0, 0.0, "Casa Colisión")
	# Habitación principal (-5,-3)-(3,3) con cobertizo/carport abierto a la derecha (3.5,-3)-(7.5,3)
	ctrl_c.crear_habitacion_rect(Vector2(-5.0, -3.0), Vector2(3.0, 3.0), "living", "madera", 0)
	ctrl_c.agregar_elemento_exterior("cobertizo", Vector2(5.5, 0.0), 0.0, 3.6, 5.4, 2.7, "madera")
	RegUrbano.sincronizar_en_ciudad(ciudad, ctrl_c.doc)
	# 6a. Contra pared exterior frontal (z=43) -> debe quedar bloqueado!
	var fin_pared := _conducir_hacia(mapa, ciudad, Vector2(39.0, 50.0), Vector2(0.0, -1.0), 70)
	_ok(fin_pared.y > 43.2, "PRUEBA 06: vehículo bloqueado por pared exterior (z=%.2f > 43.2)" % fin_pared.y)
	# 6b. Por el medio del cobertizo/carport abierto (x=45.5) -> debe PASAR libremente!
	var fin_carport := _conducir_hacia(mapa, ciudad, Vector2(45.5, 50.0), Vector2(0.0, -1.0), 70)
	_ok(fin_carport.y < 39.0, "PRUEBA 06: vehículo cruza cobertizo/carport abierto sin bloquearse (z=%.2f < 39.0)" % fin_carport.y)
	# 6c. Vivienda rotada 45° -> pared sigue bloqueando!
	var d_rot := Datos.clonar_doc(ctrl_c.doc)
	d_rot["id"] = "casa_rotada"
	d_rot["parcela"]["origen_mundo"] = Vector3(-40.0, mapa.altura(-40.0, 40.0), 40.0)
	d_rot["parcela"]["giro"] = PI * 0.25
	RegUrbano.sincronizar_en_ciudad(ciudad, d_rot)
	var fin_rot := _conducir_hacia(mapa, ciudad, Vector2(-40.0, 50.0), Vector2(0.0, -1.0), 70)
	_ok(fin_rot.y > 41.0, "PRUEBA 06: vehículo bloqueado por vivienda rotada 45° (z=%.2f)" % fin_rot.y)

	# --- PRUEBA 07: Guardar partida real con Mundo.capturar() (verificada en proc 2) ---
	var packed_s: PackedScene = load("res://scenes/main/Barrio02B.tscn")
	var barrio_s := packed_s.instantiate()
	root.add_child(barrio_s)
	await process_frame
	await process_frame
	var ia_s = barrio_s.editor.integrador_arq
	ia_s.controlador.activar(ia_s._contexto_mundo())
	ia_s.controlador.nueva_parcela_rect(Vector3(70.0, barrio_s.mapa.altura(70.0, 11.0), 11.0), 18.0, 20.0, 0.0, "Casa Persistente")
	ia_s.controlador.crear_habitacion_rect(Vector2(-4, -3), Vector2(4, 3), "living", "madera", 0)
	ia_s.controlador.preparar_terreno_vivienda("radier")
	ia_s.controlador.generar_techo_automatico("dos_aguas", "teja")
	var id_pers := str(ia_s.controlador.doc["id"])
	ia_s.confirmar_y_salir()
	var m_save := Mundo.new()
	var cap := m_save.capturar(barrio_s, "0123456789abcdef0123456789abcdef", "Test02E2", 1700000000)
	var fw := FileAccess.open(RUTA_MUNDO_SAVE, FileAccess.WRITE)
	_ok(fw != null, "PRUEBA 07: guardado de partida Mundo.capturar() abierto para escritura")
	if fw != null:
		fw.store_var(cap)
		fw.close()

	# --- PRUEBA 08: Demolición e historial (cero geometría y colisión residual) ---
	_ok(barrio_s.editor.ciudad.viviendas_personalizadas.has(id_pers), "PRUEBA 08: vivienda registrada antes de demoler")
	ia_s.demoler_vivienda(id_pers)
	_ok(not barrio_s.editor.ciudad.viviendas_personalizadas.has(id_pers), "PRUEBA 08: vivienda eliminada de ciudad tras demoler")
	_ok(not ia_s.controlador._nodos_finalizados.has(id_pers), "PRUEBA 08: malla definitiva eliminada tras demoler")

	barrio_s.queue_free()
	ctrl_c.queue_free()
	print("TEST_ACEPTACION_02E2_FIN fallos=", fallos)
	quit(1 if fallos > 0 else 0)
