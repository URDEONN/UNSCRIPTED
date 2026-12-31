extends Control
class_name PanelMultitudes
## Panel técnico desplegable para multitudes peatonales (Sprint 03A.2).
## Oculto por defecto al abrir el Barrio Real; se alterna con la tecla P.
## Conserva controles P, H, L, K, N y añade métricas avanzadas de bloqueos,
## interbloqueos, revisión de red, LOD/cuadro, escala temporal y overlays opcionales.

const IntegradorMultitudes := preload("res://simulation/peatones/integrador_multitudes.gd")

var integrador: IntegradorMultitudes = null
var _panel := PanelContainer.new()
var _lbl_resumen := Label.new()
var _lbl_trafico := Label.new()
var _lbl_rend := Label.new()
var _lbl_ayuda := Label.new()
var _acum_ui: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_construir_panel()
	_panel.visible = false


func vincular(p_integrador: IntegradorMultitudes) -> void:
	integrador = p_integrador


func alternar_panel(mostrar: Variant = null) -> void:
	if mostrar is bool:
		_panel.visible = bool(mostrar)
	else:
		_panel.visible = not _panel.visible
	if _panel.visible:
		_refrescar_texto()


func esta_visible() -> bool:
	return _panel.visible


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if integrador == null:
		return

	match k.keycode:
		KEY_P:
			alternar_panel()
			get_viewport().set_input_as_handled()
		KEY_H:
			if integrador.gestor != null:
				integrador.gestor.alternar_representacion(not integrador.gestor.usar_humanos_v1)
				_refrescar_texto()
			get_viewport().set_input_as_handled()
		KEY_K:
			if integrador.gestor != null:
				integrador.gestor.pausado_peatones = not integrador.gestor.pausado_peatones
				_refrescar_texto()
			get_viewport().set_input_as_handled()
		KEY_N:
			integrador.alternar_seguir_peaton()
			_refrescar_texto()
			get_viewport().set_input_as_handled()
		KEY_L:
			integrador.establecer_diagnostico_visible(not integrador.diagnostico_visible)
			_refrescar_texto()
			get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not _panel.visible or integrador == null:
		return
	_acum_ui += dt
	if _acum_ui >= 0.25:
		_acum_ui = 0.0
		_refrescar_texto()


func _construir_panel() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.13, 0.15, 0.86)
	sb.border_color = Color(0.32, 0.37, 0.42, 0.78)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)

	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2(14, 58)
	_panel.custom_minimum_size = Vector2(400, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_panel.add_child(vb)

	var titulo := Label.new()
	titulo.text = "MULTITUDES PEATONALES · 03A.2  [P]"
	titulo.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	vb.add_child(titulo)

	_lbl_resumen.add_theme_font_size_override("font_size", 12)
	_lbl_resumen.add_theme_color_override("font_color", Color(0.82, 0.86, 0.88))
	vb.add_child(_lbl_resumen)

	_lbl_trafico.add_theme_font_size_override("font_size", 12)
	_lbl_trafico.add_theme_color_override("font_color", Color(0.84, 0.80, 0.68))
	vb.add_child(_lbl_trafico)

	_lbl_rend.add_theme_font_size_override("font_size", 12)
	_lbl_rend.add_theme_color_override("font_color", Color(0.70, 0.78, 0.84))
	vb.add_child(_lbl_rend)

	# Selector de población.
	var hb_pop := HBoxContainer.new()
	hb_pop.add_theme_constant_override("separation", 4)
	vb.add_child(hb_pop)
	for cant: int in [0, 10, 25, 50, 100, 250, 500]:
		_btn(hb_pop, str(cant), func() -> void:
			if integrador != null and integrador.gestor != null:
				integrador.gestor.establecer_poblacion(cant, false)
				_refrescar_texto()
		)

	# Capas base.
	var hb_cap := HBoxContainer.new()
	hb_cap.add_theme_constant_override("separation", 4)
	vb.add_child(hb_cap)
	_btn(hb_cap, "Humanos/Cáps [H]", func() -> void:
		if integrador != null and integrador.gestor != null:
			integrador.gestor.alternar_representacion(not integrador.gestor.usar_humanos_v1)
			_refrescar_texto()
	)
	_btn(hb_cap, "Red/Rutas [L]", func() -> void:
		if integrador != null:
			integrador.establecer_diagnostico_visible(not integrador.diagnostico_visible)
			_refrescar_texto()
	)

	# Overlays avanzados 03A.2 (todos ocultos por defecto).
	var hb_ov := HBoxContainer.new()
	hb_ov.add_theme_constant_override("separation", 4)
	vb.add_child(hb_ov)
	_btn(hb_ov, "Radios", func() -> void:
		if integrador != null:
			integrador.mostrar_radios_personales = not integrador.mostrar_radios_personales
	)
	_btn(hb_ov, "Huellas Veh.", func() -> void:
		if integrador != null:
			integrador.mostrar_huellas_vehiculos = not integrador.mostrar_huellas_vehiculos
	)
	_btn(hb_ov, "Cruces/Conflicto", func() -> void:
		if integrador != null:
			integrador.mostrar_zonas_conflicto = not integrador.mostrar_zonas_conflicto
	)

	var hb_cap2 := HBoxContainer.new()
	hb_cap2.add_theme_constant_override("separation", 4)
	vb.add_child(hb_cap2)
	_btn(hb_cap2, "Nodos", func() -> void: _toggle_vis("mostrar_nodos"))
	_btn(hb_cap2, "Accesos", func() -> void: _toggle_vis("mostrar_accesos"))
	_btn(hb_cap2, "Espera", func() -> void: _toggle_vis("mostrar_zonas_espera"))
	_btn(hb_cap2, "Rutas", func() -> void: _toggle_vis("mostrar_rutas"))

	# Acciones de prueba.
	var hb_acc := HBoxContainer.new()
	hb_acc.add_theme_constant_override("separation", 4)
	vb.add_child(hb_acc)
	_btn(hb_acc, "Pausa [K]", func() -> void:
		if integrador != null and integrador.gestor != null:
			integrador.gestor.pausado_peatones = not integrador.gestor.pausado_peatones
			_refrescar_texto()
	)
	_btn(hb_acc, "Seguir [N]", func() -> void:
		if integrador != null:
			integrador.alternar_seguir_peaton()
			_refrescar_texto()
	)
	_btn(hb_acc, "Reiniciar", func() -> void:
		if integrador != null and integrador.gestor != null:
			integrador.gestor.reiniciar_poblacion(-1, false)
			_refrescar_texto()
	)
	_btn(hb_acc, "Replan Masiva", func() -> void:
		if integrador != null and integrador.gestor != null:
			integrador.gestor.provocar_replanificacion_masiva()
			_refrescar_texto()
	)

	_lbl_ayuda.text = "P: Panel · H: Humanos/Cáps · L: Red · K: Pausa · N: Seguir"
	_lbl_ayuda.add_theme_font_size_override("font_size", 11)
	_lbl_ayuda.add_theme_color_override("font_color", Color(0.58, 0.64, 0.68))
	vb.add_child(_lbl_ayuda)


func _toggle_vis(prop: String) -> void:
	if integrador == null or integrador.visualizador == null:
		return
	var v := integrador.visualizador
	if not integrador.diagnostico_visible:
		integrador.establecer_diagnostico_visible(true)
	v.set(prop, not bool(v.get(prop)))
	v.actualizar_grafo(integrador.navegacion)


func _refrescar_texto() -> void:
	if integrador == null:
		return
	var g := integrador.obtener_metricas_globales()
	var m: Dictionary = g.get("multitudes", {})
	var nav_m: Dictionary = g.get("navegacion", {})
	var cola: Dictionary = m.get("cola_rutas", {})
	var tr: Dictionary = g.get("trafico", {})
	var lods: Array = m.get("lods", [0, 0, 0])
	var modo_rep := "Humanos V1.1" if bool(m.get("usar_humanos_v1", true)) else "Cápsulas"
	var estado_p := " [PAUSA]" if bool(m.get("pausado", false)) else ""
	var seg_txt := " · #%d" % (int(g.get("siguiendo_idx", -1)) + 1) if int(g.get("siguiendo_idx", -1)) >= 0 else ""

	_lbl_resumen.text = (
		"Ciudadanos: %d/%d (%s)%s%s | x%.1f\n" +
		"Caminando: %d | Detenidos/Esp: %d | Cruzando: %d | Sentados: %d\n" +
		"Bloq. reales: %d | Max espera: %.1fs | Rev. red: %d"
	) % [
		int(m.get("total", 0)), int(m.get("objetivo", 0)), modo_rep, estado_p, seg_txt,
		float(g.get("escala_tiempo", 1.0)),
		int(m.get("caminando", 0)), int(m.get("esperando", 0)), int(m.get("cruzando", 0)), int(m.get("sentados", 0)),
		int(m.get("bloqueados_sin_causa", 0)), float(m.get("tiempo_max_espera_s", 0.0)), int(nav_m.get("revision", 0)),
	]
	_lbl_trafico.text = (
		"Cruces ocup: %d | Cediendo: %d | Despejando: %d\n" +
		"Interbloqueos: %d det / %d res | Rutas pend: %d | Obsol: %d"
	) % [
		int(tr.get("cruces_ocupados", 0)), int(tr.get("vehiculos_cediendo", 0)), int(tr.get("vehiculos_despejando", 0)),
		int(tr.get("interbloqueos_detectados", 0)), int(tr.get("interbloqueos_resueltos", 0)),
		int(cola.get("pendientes", 0)), int(cola.get("rutas_obsoletas_descartadas", 0)),
	]
	_lbl_rend.text = (
		"FPS: %d | Cuadro: %.2f ms (peor %.2f ms) | LOD/f: %d (%.2f ms)\n" +
		"LOD0/1/2: %d / %d / %d | Modelos: %.2f ms | Veh: %d"
	) % [
		int(g.get("fps", 0)), float(g.get("tiempo_ultimo_cuadro_ms", 0.0)), float(g.get("peor_cuadro_ms", 0.0)),
		int(m.get("cambios_lod_cuadro", 0)), float(m.get("tiempo_lod_ms", 0.0)),
		int(lods[0]), int(lods[1]), int(lods[2]),
		float(m.get("tiempo_construccion_modelos_ms", 0.0)), int(tr.get("vehiculos_leidos", 0)),
	]


static func _btn(padre: Container, texto: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(fn)
	padre.add_child(b)
