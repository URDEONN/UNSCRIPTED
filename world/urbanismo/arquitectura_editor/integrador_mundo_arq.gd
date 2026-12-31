extends Node
class_name IntegradorMundoArq
## Coordinador nativo de Builder V3 dentro del mundo real de UNSCRIPTED (Sprint 02E.2-C).
##
## Integra:
##   1. CONSTRUIR → CASAS → Casa personalizada (selector de parcela/área + nivelación + Builder V3).
##   2. CONSTRUIR → CASAS → Mis planos (catálogo con miniaturas + previsualización + rotación).
##   3. Selección posterior de viviendas personalizadas (editar, guardar plano, duplicar, demoler).
##   4. CONSTRUIR → SUELO → Terraformación independiente (6 herramientas).
##   5. Reconstrucción persistente desde `ciudad.terreno_mods` y `ciudad.viviendas_personalizadas`.

const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const PanelArq = preload("res://ui/02e_arquitectura/panel_arquitectura.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Miniaturas = preload("res://ui/02e_arquitectura/miniaturas_arq.gd")
const TerrenoMod = preload("res://world/urbanismo/arquitectura_editor/terreno_mod_arq.gd")
const RegUrbano = preload("res://world/urbanismo/arquitectura_editor/registro_urbano_arq.gd")
const Estilo = preload("res://ui/estilo_comarca.gd")

signal estado_cambiado()
signal construccion_confirmada(datos: Dictionary)
signal seleccion_cambiada(datos: Dictionary)
signal cancelacion_solicitada()
signal mensaje_estado(texto: String, nivel: String)

const GestorConstruccion = preload("res://world/urbanismo/herramientas/gestor_herramientas_construccion.gd")

enum Modo { CERRADO, SELECTOR_PARCELA, PREPARAR_TERRENO, CONSTRUYENDO, COLOCANDO_PLANO, TERRAFORMANDO, CATALOGO_PLANOS }

var juego: Node = null
var editor_ui: Node = null
var controlador := Controlador.new()
var panel := PanelArq.new()
var terreno_mod := TerrenoMod.new()

var modo_actual: Modo = Modo.CERRADO
var persistir_planos_user := true
var _habilitado := false
var _regresar_vial := false
var _modo_antes_catalogo: Modo = Modo.CERRADO
var _proyectar_cursor: Callable
var _capa_ui := CanvasLayer.new()
var _panel_selector := PanelContainer.new()
var _lbl_selector := Label.new()
var _btn_construir_aqui: Button = null
var _btn_elegir_plano: Button = null
var _panel_prep := PanelContainer.new()
var _lbl_prep := Label.new()
var _panel_planos := PanelContainer.new()
var _grid_planos := GridContainer.new()
var _panel_acciones_viv := PanelContainer.new()
var _lbl_acciones_viv := Label.new()
var _panel_terra := PanelContainer.new()
var _lbl_terra := Label.new()
var _panel_plano_col := PanelContainer.new()

var _nodos_solares := MeshInstance3D.new()
var _nodo_preview_terra := MeshInstance3D.new()
var _solar_elegido: Dictionary = {}
var _pos_libre_elegida := Vector3.INF
var _viv_sel_id := ""
var _cam_prev_sup := {}
var _arrastrando_cam := false
var _herr_terra := "aplanar"
var _radio_terra := 6.0
var _intensidad_terra := 0.35
var _cota_igualar := INF
var _ultimo_doc_demolido: Dictionary = {}


func _init() -> void:
	name = "IntegradorMundoArq02E2"
	_capa_ui.layer = 19


func montar(rural: Node, urbanismo: Node) -> void:
	juego = rural
	editor_ui = urbanismo
	panel.mostrar_area_trabajo_virtual = false

	juego.mundo.add_child(controlador)
	add_child(panel)
	add_child(_capa_ui)
	panel.montar(controlador)
	panel.visible = false

	var mat_sol := StandardMaterial3D.new()
	mat_sol.vertex_color_use_as_albedo = true
	mat_sol.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_sol.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_sol.cull_mode = BaseMaterial3D.CULL_DISABLED
	_nodos_solares.material_override = mat_sol
	_nodos_solares.visible = false
	juego.mundo.add_child(_nodos_solares)

	var mat_pt := StandardMaterial3D.new()
	mat_pt.vertex_color_use_as_albedo = true
	mat_pt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_pt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_pt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_pt.no_depth_test = true
	mat_pt.render_priority = 4
	_nodo_preview_terra.material_override = mat_pt
	_nodo_preview_terra.visible = false
	juego.mundo.add_child(_nodo_preview_terra)

	controlador.adaptador.configurar(_contexto_mundo())
	controlador.terreno_mod = terreno_mod
	if editor_ui != null:
		controlador._ciudad_ref = editor_ui.ciudad
		controlador._obras_ref = editor_ui.obras
	controlador._bosque_ref = juego.bosque
	controlador.solicitud_camara_superior.connect(_on_camara_superior)
	controlador.estado_cambiado.connect(estado_cambiado.emit)
	controlador.construccion_confirmada.connect(construccion_confirmada.emit)
	controlador.seleccion_cambiada.connect(seleccion_cambiada.emit)
	controlador.mensaje_estado.connect(mensaje_estado.emit)

	panel.solicitud_cerrar.connect(cerrar_todo)
	panel.solicitud_confirmar.connect(confirmar_y_salir)
	panel.solicitud_guardar_plano.connect(func(nombre: String) -> void:
		var img: Image = await Miniaturas.capturar_plano(juego, controlador.doc, Vector2i(256, 160))
		Planos.guardar_plano(controlador.doc, nombre, img)
		panel.actualizar_lista_planos(Planos.listar_planos())
	)
	panel.solicitud_cargar_plano.connect(func(ruta: String) -> void:
		var res := Planos.cargar_plano(ruta)
		if bool(res["ok"]):
			iniciar_colocacion_plano(res["documento"])
	)
	panel.solicitud_vista_superior.connect(func() -> void: controlador.alternar_vista_superior())
	panel.solicitud_centrar.connect(func() -> void:
		if not controlador.doc.is_empty():
			juego.camara.foco = controlador.doc["parcela"]["origen_mundo"]
			juego.camara.size = 34.0
			juego.camara.objetivo = 34.0
			juego.camara.actualizar()
	)
	panel.solicitud_vista_realista.connect(func(on: bool) -> void:
		if juego.interfaz != null:
			juego.interfaz.visible = not on
	)
	panel.solicitud_hora_preset.connect(func(preset: String) -> void:
		if preset == "dia":
			juego.hora_temporal = 12.5
		elif preset == "atardecer":
			juego.hora_temporal = 18.2
		else:
			juego.hora_temporal = 22.0
		juego._solar()
		juego.actualizar_faros()
	)
	_construir_ui()
	panel.actualizar_lista_planos(Planos.listar_planos())


func _contexto_mundo() -> Dictionary:
	return {
		"mundo": juego.mundo,
		"camara": juego.camara,
		"terreno": juego.mapa,
		"terreno_visual": juego.terreno,
		"terreno_mod": terreno_mod,
		"obras": editor_ui.obras if editor_ui != null else null,
		"ciudad": editor_ui.ciudad if editor_ui != null else null,
		"interfaz": panel,
		"proveedor_parcelas": editor_ui.ciudad if editor_ui != null else null,
		"proveedor_accesos": editor_ui.ciudad if editor_ui != null else null,
		"lienzo": juego.lienzo,
		"material_referencia": editor_ui.fabrica.material if editor_ui != null else null,
		"bosque": juego.bosque,
		"entrada_gestionada": true,
	}


func esta_activo_en_mundo() -> bool:
	return modo_actual != Modo.CERRADO


func activar(contexto: Dictionary) -> void:
	_habilitado = true
	_proyectar_cursor = contexto.get("proyectar_cursor", Callable())
	if modo_actual in [Modo.CONSTRUYENDO, Modo.COLOCANDO_PLANO] and not controlador.esta_activo():
		# Durante una suspensión se muestra la vivienda confirmada si se está reeditando.
		var id := str(controlador.doc.get("id", ""))
		var vivienda: Node3D = controlador._nodos_finalizados.get(id)
		if is_instance_valid(vivienda):
			vivienda.hide()
			vivienda.queue_free()
			controlador._nodos_finalizados.erase(id)
		controlador.activar(_contexto_mundo())
		if controlador.modo_vista_realista:
			juego.interfaz.hide()
	_actualizar_visibilidad()


func desactivar() -> void:
	_habilitado = false
	_arrastrando_cam = false
	if controlador.esta_activo():
		controlador.desactivar()
		controlador.asegurar_nodos_finalizados()
	_actualizar_visibilidad()


func esta_activo() -> bool:
	return _habilitado and esta_activo_en_mundo()


func cancelar_operacion() -> void:
	if modo_actual == Modo.CATALOGO_PLANOS:
		_cerrar_catalogo()
	else:
		cerrar_todo()


func exportar_estado() -> Dictionary:
	# El guardado de Ciudad es dueño de las viviendas y de las operaciones confirmadas.
	return {version = 1, herramienta_terreno = _herr_terra}


func importar_estado(datos: Dictionary) -> void:
	var herramienta: Variant = datos.get("herramienta_terreno")
	if datos.get("version") == 1 and herramienta in ["aplanar", "elevar", "rebajar", "suavizar", "igualar"]:
		_herr_terra = herramienta
		_actualizar_lbl_terra()


func deshacer() -> void:
	if modo_actual == Modo.TERRAFORMANDO:
		if terreno_mod.deshacer(juego.mapa, juego.terreno, juego.bosque, editor_ui.obras, editor_ui.ciudad):
			estado_cambiado.emit()
	elif controlador.esta_activo():
		controlador.deshacer()


func rehacer() -> void:
	if modo_actual == Modo.TERRAFORMANDO:
		if terreno_mod.rehacer(juego.mapa, juego.terreno, juego.bosque, editor_ui.obras, editor_ui.ciudad):
			estado_cambiado.emit()
	elif controlador.esta_activo():
		controlador.rehacer()


func _gestor() -> Node:
	return juego.get("gestor_herramientas") if is_instance_valid(juego) else null


func _abrir_modo(modo: Modo) -> void:
	if not _habilitado:
		_regresar_vial = is_instance_valid(editor_ui) and editor_ui.visible
	modo_actual = modo
	if is_instance_valid(editor_ui):
		editor_ui.hide()
	_panel_acciones_viv.hide()
	var gestor := _gestor()
	if not is_instance_valid(gestor) or not gestor.activar(GestorConstruccion.ARQUITECTURA):
		activar({})
	else:
		_actualizar_visibilidad()
	estado_cambiado.emit()


func _actualizar_visibilidad() -> void:
	_capa_ui.visible = _habilitado or modo_actual == Modo.CERRADO
	panel.visible = _habilitado and modo_actual == Modo.CONSTRUYENDO
	_panel_selector.visible = _habilitado and modo_actual == Modo.SELECTOR_PARCELA
	_panel_prep.visible = _habilitado and modo_actual == Modo.PREPARAR_TERRENO
	_panel_planos.visible = _habilitado and modo_actual == Modo.CATALOGO_PLANOS
	_panel_plano_col.visible = _habilitado and modo_actual == Modo.COLOCANDO_PLANO
	_panel_terra.visible = _habilitado and modo_actual == Modo.TERRAFORMANDO
	_nodos_solares.visible = _panel_selector.visible and _nodos_solares.mesh != null
	_nodo_preview_terra.visible = _panel_prep.visible


func _punto_terreno(posicion: Vector2) -> Vector3:
	if _proyectar_cursor.is_valid():
		var impacto: Dictionary = _proyectar_cursor.call(posicion)
		return impacto.posicion if impacto.get("valido", false) else Vector3.INF
	return controlador.adaptador.proyectar_raton_a_plano(posicion, 0.0)


func reiniciar_mundo() -> void:
	cerrar_todo()
	terreno_mod.limpiar()
	controlador.limpiar_viviendas_finalizadas()
	_ultimo_doc_demolido.clear()


## Recarga modificaciones de terreno y viviendas personalizadas desde `ciudad` sin duplicar.
func sincronizar_desde_ciudad() -> void:
	if juego == null or editor_ui == null or editor_ui.ciudad == null:
		return
	var c: RefCounted = editor_ui.ciudad
	controlador.adaptador.configurar(_contexto_mundo())
	controlador.terreno_mod = terreno_mod
	controlador._ciudad_ref = c
	controlador._obras_ref = editor_ui.obras
	controlador._bosque_ref = juego.bosque

	if "terreno_mods" in c and not (c.terreno_mods as Array).is_empty():
		terreno_mod.importar(c.terreno_mods)
		terreno_mod.reconstruir_todas(juego.mapa, juego.terreno, juego.bosque, editor_ui.obras, c)
	controlador.limpiar_viviendas_finalizadas()
	if "viviendas_personalizadas" in c:
		for vid: String in c.viviendas_personalizadas:
			var reg: Dictionary = c.viviendas_personalizadas[vid]
			var dj: Variant = reg.get("doc_json", null)
			if dj is Dictionary:
				var doc_v := Datos.desde_json_dict(dj)
				controlador.instanciar_vivienda_finalizada(doc_v, true)
				# Asegurar cajas de colisión actualizadas en memoria.
				reg["cajas_colision"] = RegUrbano.extraer_cajas_colision(doc_v, controlador.adaptador.callable_altura())
				controlador.adaptador.despejar_vegetacion(doc_v, 1.0)
	c.revision += 1


func _on_camara_superior(activa: bool) -> void:
	if activa:
		_cam_prev_sup = {"angulo": juego.camara.angulo, "size": juego.camara.size, "giro": juego.camara.giro}
		juego.camara.angulo = 88.5
		if not controlador.doc.is_empty():
			juego.camara.foco = controlador.doc["parcela"]["origen_mundo"]
		juego.camara.size = minf(juego.camara.size, 32.0)
		juego.camara.objetivo = juego.camara.size
	elif not _cam_prev_sup.is_empty():
		juego.camara.angulo = float(_cam_prev_sup["angulo"])
		juego.camara.size = float(_cam_prev_sup["size"])
		juego.camara.objetivo = juego.camara.size
		juego.camara.giro = float(_cam_prev_sup["giro"])
	juego.camara.actualizar()


func _construir_ui() -> void:
	var tema := Estilo.tema(true)

	# 1. Selector de parcela / área libre
	_panel_selector.theme = tema
	_panel_selector.add_theme_stylebox_override("panel", Estilo.panel(12, 8, 12))
	_panel_selector.anchor_left = 0.5
	_panel_selector.anchor_right = 0.5
	_panel_selector.offset_left = -290.0
	_panel_selector.offset_right = 290.0
	_panel_selector.offset_top = 64.0
	_panel_selector.offset_bottom = 152.0
	_panel_selector.visible = false
	_capa_ui.add_child(_panel_selector)
	var vs := VBoxContainer.new()
	vs.add_theme_constant_override("separation", 6)
	_panel_selector.add_child(vs)
	_lbl_selector.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.add_child(_lbl_selector)
	var hs := HBoxContainer.new()
	hs.alignment = BoxContainer.ALIGNMENT_CENTER
	hs.add_theme_constant_override("separation", 8)
	vs.add_child(hs)
	_btn_construir_aqui = Button.new()
	_btn_construir_aqui.text = "Preparar terreno y construir"
	Estilo.principal(_btn_construir_aqui)
	_btn_construir_aqui.disabled = true
	_btn_construir_aqui.pressed.connect(_abrir_preparacion_terreno)
	_btn_elegir_plano = Button.new()
	_btn_elegir_plano.text = "Mis planos"
	_btn_elegir_plano.pressed.connect(abrir_mis_planos)
	var b_canc_sel := Button.new()
	b_canc_sel.text = "Cancelar"
	b_canc_sel.pressed.connect(cerrar_todo)
	hs.add_child(_btn_construir_aqui)
	hs.add_child(_btn_elegir_plano)
	hs.add_child(b_canc_sel)

	# 2. Modal de preparación del terreno (5 opciones antes de abrir el Builder)
	_panel_prep.theme = tema
	_panel_prep.add_theme_stylebox_override("panel", Estilo.panel(14, 10, 14))
	_panel_prep.anchor_left = 0.5
	_panel_prep.anchor_right = 0.5
	_panel_prep.offset_left = -330.0
	_panel_prep.offset_right = 330.0
	_panel_prep.offset_top = 66.0
	_panel_prep.offset_bottom = 190.0
	_panel_prep.visible = false
	_capa_ui.add_child(_panel_prep)
	var vp := VBoxContainer.new()
	vp.add_theme_constant_override("separation", 8)
	_panel_prep.add_child(vp)
	_lbl_prep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_prep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vp.add_child(_lbl_prep)
	var hp := HBoxContainer.new()
	hp.alignment = BoxContainer.ALIGNMENT_CENTER
	hp.add_theme_constant_override("separation", 6)
	vp.add_child(hp)
	for op: Array in [
		["Cimientos adapt.", "cimientos"],
		["Aplanar tierra", "aplanar"],
		["Radier hormigón", "radier"],
		["Nivelar parcela", "parcela"],
		["Cancelar", "cancelar"],
	]:
		var bo := Button.new()
		bo.text = str(op[0])
		if str(op[1]) == "radier":
			Estilo.principal(bo)
		var m_clave := str(op[1])
		bo.pressed.connect(func() -> void: _confirmar_preparacion_terreno(m_clave))
		hp.add_child(bo)

	# 3. Catálogo visual Mis Planos
	_panel_planos.theme = tema
	_panel_planos.add_theme_stylebox_override("panel", Estilo.panel(14, 10, 14))
	_panel_planos.anchor_left = 0.5
	_panel_planos.anchor_right = 0.5
	_panel_planos.anchor_top = 0.5
	_panel_planos.anchor_bottom = 0.5
	_panel_planos.offset_left = -360.0
	_panel_planos.offset_right = 360.0
	_panel_planos.offset_top = -220.0
	_panel_planos.offset_bottom = 220.0
	_panel_planos.visible = false
	_capa_ui.add_child(_panel_planos)
	var vpl := VBoxContainer.new()
	vpl.add_theme_constant_override("separation", 8)
	_panel_planos.add_child(vpl)
	var h_hdr := HBoxContainer.new()
	var tit := Estilo.rotulo("MIS PLANOS", 16)
	tit.add_theme_color_override("font_color", Estilo.SOL)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_hdr.add_child(tit)
	var bc := Button.new()
	bc.text = "Cerrar"
	bc.pressed.connect(_cerrar_catalogo)
	h_hdr.add_child(bc)
	vpl.add_child(h_hdr)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vpl.add_child(sc)
	_grid_planos.columns = 3
	_grid_planos.add_theme_constant_override("h_separation", 8)
	_grid_planos.add_theme_constant_override("v_separation", 8)
	sc.add_child(_grid_planos)

	# 4. Barra de colocación de plano en mundo
	_panel_plano_col.theme = tema
	_panel_plano_col.add_theme_stylebox_override("panel", Estilo.panel(12, 8, 12))
	_panel_plano_col.anchor_left = 0.5
	_panel_plano_col.anchor_right = 0.5
	_panel_plano_col.offset_left = -260.0
	_panel_plano_col.offset_right = 260.0
	_panel_plano_col.offset_top = 64.0
	_panel_plano_col.offset_bottom = 114.0
	_panel_plano_col.visible = false
	_capa_ui.add_child(_panel_plano_col)
	var hpc := HBoxContainer.new()
	hpc.alignment = BoxContainer.ALIGNMENT_CENTER
	hpc.add_theme_constant_override("separation", 8)
	_panel_plano_col.add_child(hpc)
	var br := Button.new()
	br.text = "Rotar 90° (R)"
	br.pressed.connect(func() -> void:
		controlador.doc["parcela"]["giro"] = fposmod(float(controlador.doc["parcela"]["giro"]) + PI * 0.5, TAU)
		controlador.reconstruir_todo()
	)
	var be := Button.new()
	be.text = "Editar antes"
	be.pressed.connect(_abrir_modo.bind(Modo.CONSTRUYENDO))
	var bconf := Button.new()
	bconf.text = "Confirmar"
	Estilo.principal(bconf)
	bconf.pressed.connect(confirmar_y_salir)
	var bcan := Button.new()
	bcan.text = "Cancelar"
	bcan.pressed.connect(cerrar_todo)
	hpc.add_child(br)
	hpc.add_child(be)
	hpc.add_child(bconf)
	hpc.add_child(bcan)

	# 5. Acciones sobre vivienda personalizada ya construida
	_panel_acciones_viv.theme = tema
	_panel_acciones_viv.add_theme_stylebox_override("panel", Estilo.panel(12, 8, 12))
	_panel_acciones_viv.anchor_left = 0.5
	_panel_acciones_viv.anchor_right = 0.5
	_panel_acciones_viv.offset_left = -310.0
	_panel_acciones_viv.offset_right = 310.0
	_panel_acciones_viv.offset_top = 64.0
	_panel_acciones_viv.offset_bottom = 148.0
	_panel_acciones_viv.visible = false
	_capa_ui.add_child(_panel_acciones_viv)
	var vav := VBoxContainer.new()
	vav.add_theme_constant_override("separation", 6)
	_panel_acciones_viv.add_child(vav)
	_lbl_acciones_viv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vav.add_child(_lbl_acciones_viv)
	var hav := HBoxContainer.new()
	hav.alignment = BoxContainer.ALIGNMENT_CENTER
	hav.add_theme_constant_override("separation", 6)
	vav.add_child(hav)
	var b_ed := Button.new()
	b_ed.text = "Editar vivienda"
	Estilo.principal(b_ed)
	b_ed.pressed.connect(func() -> void: editar_vivienda(_viv_sel_id))
	var b_gp := Button.new()
	b_gp.text = "Guardar plano"
	b_gp.pressed.connect(func() -> void:
		if editor_ui != null:
			controlador._ciudad_ref = editor_ui.ciudad
		if controlador.abrir_vivienda_para_edicion(_viv_sel_id):
			var img: Image = await Miniaturas.capturar_plano(juego, controlador.doc, Vector2i(256, 160))
			Planos.guardar_plano(controlador.doc, str(controlador.doc.get("nombre", "Plano")), img)
			controlador.confirmar_vivienda(false)
			panel.actualizar_lista_planos(Planos.listar_planos())
			_panel_acciones_viv.visible = false
	)
	var b_dup := Button.new()
	b_dup.text = "Duplicar"
	b_dup.pressed.connect(func() -> void:
		var reg: Dictionary = editor_ui.ciudad.viviendas_personalizadas.get(_viv_sel_id, {})
		if reg.has("doc_json"):
			_panel_acciones_viv.visible = false
			iniciar_colocacion_plano(Datos.desde_json_dict(reg["doc_json"]))
	)
	var b_dem := Button.new()
	b_dem.text = "Demoler"
	b_dem.pressed.connect(func() -> void:
		demoler_vivienda(_viv_sel_id)
		_panel_acciones_viv.visible = false
	)
	var b_cer := Button.new()
	b_cer.text = "Cerrar"
	b_cer.pressed.connect(func() -> void: _panel_acciones_viv.visible = false)
	for bt: Button in [b_ed, b_gp, b_dup, b_dem, b_cer]:
		hav.add_child(bt)

	# 6. Barra flotante de terraformación independiente (desde CONSTRUIR → SUELO)
	_panel_terra.theme = tema
	_panel_terra.add_theme_stylebox_override("panel", Estilo.panel(12, 8, 12))
	_panel_terra.anchor_left = 0.5
	_panel_terra.anchor_right = 0.5
	_panel_terra.offset_left = -330.0
	_panel_terra.offset_right = 330.0
	_panel_terra.offset_top = 64.0
	_panel_terra.offset_bottom = 148.0
	_panel_terra.visible = false
	_capa_ui.add_child(_panel_terra)
	var vt := VBoxContainer.new()
	vt.add_theme_constant_override("separation", 5)
	_panel_terra.add_child(vt)
	_lbl_terra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vt.add_child(_lbl_terra)
	var ht := HBoxContainer.new()
	ht.alignment = BoxContainer.ALIGNMENT_CENTER
	ht.add_theme_constant_override("separation", 6)
	vt.add_child(ht)
	for h_it: Array in [["Aplanar", "aplanar"], ["Elevar", "elevar"], ["Rebajar", "rebajar"], ["Suavizar", "suavizar"], ["Igualar", "igualar"]]:
		var bh := Button.new()
		bh.text = str(h_it[0])
		var hk := str(h_it[1])
		bh.pressed.connect(func() -> void:
			_herr_terra = hk
			_actualizar_lbl_terra()
		)
		ht.add_child(bh)
	var b_tu := Button.new()
	b_tu.text = "Deshacer"
	b_tu.pressed.connect(deshacer)
	var b_tc := Button.new()
	b_tc.text = "Salir"
	b_tc.pressed.connect(cerrar_todo)
	ht.add_child(b_tu)
	ht.add_child(b_tc)


func _dibujar_solares() -> void:
	var buf := Geo.BufferMalla.new()
	for sol: Dictionary in controlador.adaptador.listar_parcelas_mundo():
		var ori: Vector3 = sol["origen_mundo"]
		var tam: Vector2 = sol["tam"]
		var giro := float(sol["giro"])
		var col := Color(1.0, 0.78, 0.24, 0.45) if bool(sol["disponible"]) else Color(0.75, 0.35, 0.28, 0.28)
		var hw := tam.x * 0.5
		var hd := tam.y * 0.5
		var pts := PackedVector2Array()
		for c: Vector2 in [Vector2(-hw, hd), Vector2(hw, hd), Vector2(hw, -hd), Vector2(-hw, -hd)]:
			pts.append(Vector2(ori.x, ori.z) + c.rotated(giro))
		Geo.agregar_losa_poligonal(buf, pts, ori.y + 0.14, 0.0, col, [], false)
	_nodos_solares.mesh = buf.a_malla()
	_nodos_solares.visible = not buf.vacio()


func abrir_casa_personalizada() -> void:
	if editor_ui != null:
		controlador._ciudad_ref = editor_ui.ciudad
		controlador._obras_ref = editor_ui.obras
	controlador.adaptador.configurar(_contexto_mundo())
	_solar_elegido = {}
	_pos_libre_elegida = Vector3.INF
	_btn_construir_aqui.disabled = true
	_dibujar_solares()
	_lbl_selector.text = "Elige una parcela resaltada o haz clic en cualquier terreno libre para construir."
	_abrir_modo(Modo.SELECTOR_PARCELA)


func abrir_mis_planos() -> void:
	if modo_actual != Modo.CATALOGO_PLANOS:
		_modo_antes_catalogo = modo_actual if _habilitado else Modo.CERRADO
	_abrir_modo(Modo.CATALOGO_PLANOS)
	for ch: Node in _grid_planos.get_children():
		_grid_planos.remove_child(ch)
		ch.queue_free()
	var lista := Planos.listar_planos()
	for info: Dictionary in lista:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Estilo.panel(8, 6, 8))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		pc.add_child(vb)
		if info.has("miniatura") and info["miniatura"] is Texture2D:
			var tr := TextureRect.new()
			tr.texture = info["miniatura"]
			tr.custom_minimum_size = Vector2(200, 110)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			vb.add_child(tr)
		var l := Label.new()
		l.text = "%s\n%.0f m² · %d piso(s) · %d hab." % [str(info.get("nombre", "Plano")), float(info.get("superficie_m2", 0.0)), int(info.get("plantas", 1)), int(info.get("habitaciones", 0))]
		l.add_theme_font_size_override("font_size", 11)
		vb.add_child(l)
		var hb := HBoxContainer.new()
		var ruta := str(info.get("ruta", ""))
		var b_col := Button.new()
		b_col.text = "Colocar"
		Estilo.principal(b_col)
		b_col.pressed.connect(func() -> void:
			var res := Planos.cargar_plano(ruta)
			if bool(res["ok"]):
				iniciar_colocacion_plano(res["documento"])
		)
		var b_del := Button.new()
		b_del.text = "Borrar"
		b_del.pressed.connect(func() -> void:
			if FileAccess.file_exists(ruta):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
			abrir_mis_planos()
		)
		hb.add_child(b_col)
		hb.add_child(b_del)
		vb.add_child(hb)
		_grid_planos.add_child(pc)


func _cerrar_catalogo() -> void:
	if _modo_antes_catalogo == Modo.SELECTOR_PARCELA:
		_abrir_modo(Modo.SELECTOR_PARCELA)
	else:
		cerrar_todo()


func _abrir_preparacion_terreno() -> void:
	var ori := _pos_libre_elegida if _pos_libre_elegida != Vector3.INF else Vector3(juego.camara.foco.x, juego.mapa.altura(juego.camara.foco.x, juego.camara.foco.z), juego.camara.foco.z)
	var ancho := 18.0
	var fondo := 20.0
	var giro := 0.0
	if not _solar_elegido.is_empty():
		ori = _solar_elegido["origen_mundo"]
		var tam: Vector2 = _solar_elegido["tam"]
		ancho = tam.x
		fondo = tam.y
		giro = float(_solar_elegido["giro"])
	var poli := TerrenoMod.crear_poligono_rect(Vector2(ori.x, ori.z), ancho, fondo, giro)
	var analisis := TerrenoMod.analizar_zona(juego.mapa, editor_ui.ciudad if editor_ui != null else null, poli)
	_nodo_preview_terra.mesh = TerrenoMod.construir_preview_nivelacion(analisis, float(analisis.get("cota_objetivo", ori.y)))
	var msg := "Terreno %.0f×%.0f m · Desnivel: %.2f m (%.1f%%) · Cota %.2f a %.2f m" % [
		ancho, fondo, float(analisis.get("desnivel", 0.0)), float(analisis.get("pendiente_pct", 0.0)),
		float(analisis.get("cota_min", ori.y)), float(analisis.get("cota_max", ori.y))
	]
	if not (analisis.get("conflictos", []) as Array).is_empty():
		msg += "\nAviso: " + str((analisis["conflictos"] as Array)[0])
	_lbl_prep.text = msg
	_abrir_modo(Modo.PREPARAR_TERRENO)


func _confirmar_preparacion_terreno(modo_niv: String) -> void:
	if modo_niv == "cancelar":
		cerrar_todo()
		return
	var ctx := _contexto_mundo()
	controlador.activar(ctx)
	if not _solar_elegido.is_empty():
		controlador.vincular_parcela_mundo(_solar_elegido)
	else:
		var ori: Vector3 = _pos_libre_elegida if _pos_libre_elegida != Vector3.INF else juego.camara.foco
		ori.y = juego.mapa.altura(ori.x, ori.z)
		controlador.nueva_parcela_rect(ori, 18.0, 20.0, 0.0, "Mi vivienda")
	controlador.preparar_terreno_vivienda(modo_niv)
	_abrir_modo(Modo.CONSTRUYENDO)
	juego.camara.foco = controlador.doc["parcela"]["origen_mundo"]
	juego.camara.size = 32.0
	juego.camara.objetivo = 32.0
	juego.camara.actualizar()


func iniciar_colocacion_plano(doc_plano: Dictionary) -> void:
	var ori := _pos_libre_elegida if _pos_libre_elegida != Vector3.INF else Vector3(juego.camara.foco.x, juego.mapa.altura(juego.camara.foco.x, juego.camara.foco.z), juego.camara.foco.z)
	var giro := 0.0
	if not _solar_elegido.is_empty():
		ori = _solar_elegido["origen_mundo"]
		giro = float(_solar_elegido["giro"])
	var copia := Planos.instanciar_copia(doc_plano, ori, giro)
	if not bool(copia["ok"]):
		return
	controlador.activar(_contexto_mundo())
	controlador.cargar_documento(copia["documento"], true)
	_abrir_modo(Modo.COLOCANDO_PLANO)


func editar_vivienda(doc_id: String) -> void:
	controlador.activar(_contexto_mundo())
	if controlador.abrir_vivienda_para_edicion(doc_id):
		_abrir_modo(Modo.CONSTRUYENDO)
		juego.camara.foco = controlador.doc["parcela"]["origen_mundo"]
		juego.camara.size = 32.0
		juego.camara.objetivo = 32.0
		juego.camara.actualizar()
	else:
		controlador.desactivar()


func demoler_vivienda(doc_id: String) -> bool:
	if doc_id.is_empty() or editor_ui == null or editor_ui.ciudad == null:
		return false
	if not editor_ui.ciudad.viviendas_personalizadas.has(doc_id) and not controlador._nodos_finalizados.has(doc_id):
		return false
	for i in controlador.viviendas_guardadas.size():
		if str(controlador.viviendas_guardadas[i].get("id", "")) == doc_id:
			_ultimo_doc_demolido = Datos.clonar_doc(controlador.viviendas_guardadas[i])
			controlador.viviendas_guardadas.remove_at(i)
			break
	if controlador._nodos_finalizados.has(doc_id):
		(controlador._nodos_finalizados[doc_id] as Node).queue_free()
		controlador._nodos_finalizados.erase(doc_id)
	terreno_mod.quitar_operaciones_de_doc(doc_id, juego.mapa, juego.terreno, juego.bosque, editor_ui.obras, editor_ui.ciudad, true)
	if editor_ui != null and editor_ui.ciudad != null:
		RegUrbano.eliminar_de_ciudad(editor_ui.ciudad, doc_id)
	controlador.adaptador.restaurar_vegetacion(doc_id)
	for restante: Dictionary in controlador.viviendas_guardadas:
		controlador.adaptador.despejar_vegetacion(restante, 1.0)
	return true


func intentar_seleccionar_en_mundo(mundo_xz: Vector2) -> bool:
	if modo_actual != Modo.CERRADO:
		return false
	var viv := controlador.buscar_vivienda_finalizada_en(mundo_xz)
	if viv.is_empty():
		return false
	_viv_sel_id = str(viv.get("id", ""))
	_lbl_acciones_viv.text = "Vivienda personalizada: %s" % str(viv.get("nombre", _viv_sel_id))
	_panel_acciones_viv.visible = true
	return true


func activar_terraformacion(herramienta := "aplanar") -> void:
	_herr_terra = herramienta
	_actualizar_lbl_terra()
	_abrir_modo(Modo.TERRAFORMANDO)


func _actualizar_lbl_terra() -> void:
	_lbl_terra.text = "Terraformación: %s · Radio %.1f m · Clic sobre terreno para aplicar" % [_herr_terra.capitalize(), _radio_terra]


func confirmar_y_salir() -> void:
	if controlador.doc.is_empty():
		cerrar_todo()
		return
	if editor_ui != null and editor_ui.ciudad != null:
		controlador._ciudad_ref = editor_ui.ciudad
	var res := controlador.confirmar_vivienda(false)
	if bool(res.get("ok", false)):
		# El controlador ya registró la copia finalizada. Evitar una segunda revisión.
		cerrar_todo()


func cerrar_todo() -> void:
	var habia_sesion := esta_activo_en_mundo()
	var regresar_vial := _regresar_vial
	var vista_realista := controlador.modo_vista_realista
	modo_actual = Modo.CERRADO
	_modo_antes_catalogo = Modo.CERRADO
	_regresar_vial = false
	_solar_elegido = {}
	_pos_libre_elegida = Vector3.INF
	_viv_sel_id = ""
	_panel_acciones_viv.hide()
	if vista_realista:
		controlador.fijar_vista_realista(false)
		if is_instance_valid(juego) and juego.interfaz != null:
			juego.interfaz.show()
	desactivar()
	controlador.asegurar_nodos_finalizados()
	if habia_sesion:
		var gestor := _gestor()
		if is_instance_valid(gestor):
			if regresar_vial:
				editor_ui.show()
				gestor.activar(GestorConstruccion.VIAL)
			else:
				gestor.desactivar()
		estado_cambiado.emit()


func procesar_evento(event: InputEvent) -> bool:
	if not esta_activo():
		return false
	if modo_actual != Modo.CONSTRUYENDO and event.is_action_pressed("salir"):
		var modo_anterior := modo_actual
		cancelacion_solicitada.emit()
		if modo_actual == modo_anterior:
			cancelar_operacion()
		return true
	if modo_actual in [Modo.CATALOGO_PLANOS, Modo.PREPARAR_TERRENO]:
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_arrastrando_cam = mb.pressed
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and not panel.punto_sobre_ui(mb.position):
			juego.camara.acercar(1)
			juego.camara.actualizar()
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and not panel.punto_sobre_ui(mb.position):
			juego.camara.acercar(-1)
			juego.camara.actualizar()
			return true
	elif event is InputEventMouseMotion and _arrastrando_cam:
		juego.camara.arrastrar((event as InputEventMouseMotion).relative, juego.lienzo.size.y)
		juego.camara.actualizar()
		return true

	if modo_actual == Modo.SELECTOR_PARCELA:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _panel_selector.get_global_rect().has_point(event.position):
				return false
			var p3 := _punto_terreno(event.position)
			if p3 == Vector3.INF:
				return false
			var cerca := controlador.adaptador.buscar_parcela_cercana(Vector2(p3.x, p3.z), 12.0, true)
			if not cerca.is_empty():
				_solar_elegido = cerca
				_pos_libre_elegida = Vector3.INF
				_lbl_selector.text = "Solar #%d seleccionado (%d×%d m)." % [int(cerca["id"]), roundi((cerca["tam"] as Vector2).x), roundi((cerca["tam"] as Vector2).y)]
			else:
				_solar_elegido = {}
				_pos_libre_elegida = Vector3(p3.x, juego.mapa.altura(p3.x, p3.z), p3.z)
				_lbl_selector.text = "Terreno libre elegido (%.1f, %.1f m · 18×20 m)." % [p3.x, p3.z]
			_btn_construir_aqui.disabled = false
			return true
		return false

	if modo_actual == Modo.TERRAFORMANDO:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _panel_terra.get_global_rect().has_point(event.position):
				return false
			var pt3 := _punto_terreno(event.position)
			if pt3 == Vector3.INF:
				return false
			var h_pt: float = float(juego.mapa.altura(pt3.x, pt3.z))
			if _herr_terra == "igualar" and not is_finite(_cota_igualar):
				_cota_igualar = h_pt
				_lbl_terra.text = "Cota tomada: %.2f m · Haz clic para igualar otras zonas" % _cota_igualar
				return true
			var poli_t := TerrenoMod.crear_poligono_circulo(Vector2(pt3.x, pt3.z), _radio_terra, 16)
			var c_obj: float = _cota_igualar if (_herr_terra == "igualar" and is_finite(_cota_igualar)) else h_pt
			var op := TerrenoMod.crear_operacion(_herr_terra, "circulo", poli_t, c_obj, 0.0, 2.5, _intensidad_terra, false, "")
			var resultado := terreno_mod.aplicar_operacion(op, juego.mapa, juego.terreno, juego.bosque, editor_ui.obras, editor_ui.ciudad, true)
			if resultado.get("ok", false):
				construccion_confirmada.emit({id = resultado.id})
				estado_cambiado.emit()
			return true
		return false

	if modo_actual == Modo.COLOCANDO_PLANO:
		if event is InputEventKey and event.pressed:
			if event.keycode == KEY_R:
				controlador.doc["parcela"]["giro"] = fposmod(float(controlador.doc["parcela"]["giro"]) + PI * 0.5, TAU)
				controlador.reconstruir_todo()
				return true
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not _panel_plano_col.get_global_rect().has_point(event.position):
				confirmar_y_salir()
				return true
		if event is InputEventMouseMotion and not _panel_plano_col.get_global_rect().has_point(event.position):
			var p3m := _punto_terreno(event.position)
			if p3m != Vector3.INF:
				var h_max := float(juego.mapa.altura(p3m.x, p3m.z))
				var pl0 := Datos.obtener_planta(controlador.doc, 0)
				var giro_p := float(controlador.doc.get("parcela", {}).get("giro", 0.0))
				for m_p: Dictionary in pl0.get("paredes", []):
					for ep: Vector2 in [m_p["a"], m_p["b"]]:
						var w_ep := Vector2(p3m.x, p3m.z) + ep.rotated(giro_p)
						h_max = maxf(h_max, float(juego.mapa.altura(w_ep.x, w_ep.y)))
				p3m.y = h_max + 0.14
				controlador.doc["parcela"]["origen_mundo"] = p3m
				controlador.doc["parcela"]["cota_base"] = p3m.y
				controlador.reconstruir_todo()
				return true
		return false

	if modo_actual == Modo.CONSTRUYENDO:
		return controlador.procesar_evento(event)
	return false
