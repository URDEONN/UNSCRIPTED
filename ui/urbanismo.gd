extends PanelContainer

signal estado_herramienta_cambiado()

const Estilo = preload("res://ui/estilo_comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Obras = preload("res://world/urbanismo/obras.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Geo = preload("res://rendering/geometria.gd")
const Vivero = preload("res://world/vegetation/vivero.gd")
const RedElectrica = preload("res://simulation/infrastructure/red_electrica.gd")
const RedElectricaVisual = preload("res://world/urbanismo/red_electrica_visual.gd")
const IntegradorArq = preload("res://world/urbanismo/arquitectura_editor/integrador_mundo_arq.gd")
const CatMiniArq = preload("res://ui/02e_arquitectura/catalogo_miniaturas_arq.gd")
const GestorConstruccion = preload("res://world/urbanismo/herramientas/gestor_herramientas_construccion.gd")
const ProyeccionTerreno = preload("res://world/urbanismo/herramientas/proyeccion_terreno.gd")
const MODOS := ["Elegir","Vías","Parcelas","Casas","Comercio","Servicios","Demoler","Tala","Tráfico","Urbano","Suelo"]
const TALA := 7
const TRAFICO := 8
const URBANO := 9
const SUELO := 10
var sub_casas := 0
var sub_comercio := 0
var sub_servicios := 0
var sub_trafico := 0
var sub_urbano := 0
var radio_suelo := 4.0
var tipo_suelo := "hormigon"
var forma_suelo := "redondo"
var dureza_suelo := 0.85
var giro_suelo := 0.0
var poli_suelo: PackedVector2Array = PackedVector2Array()
var trazos_suelo: Array[Dictionary] = []
var pintando_suelo := false
var _luz_tick_ms := 0
var _luz_rev_cache := -1
var fantasma_extra: Node3D = null
var extra_clave := ""
var extra_nodo := Vector2i.ZERO
var extra_valido := false
var extra_pos := Vector2.INF
var extra_giro := 0.0
var extra_via := -1
var extra_en_plaza := false
var arbol_especie := "quillay"
var arbol_copa := "estandar"
var arbol_edad := "maduro"
var arbol_tamano := 1.0
var arbol_semilla := 1
var modelo_d3_sel: Dictionary = {}
var sel_entidad: Dictionary = {}
var _pendiente_confirmar_borrado: Dictionary = {}
var _hist_extra_undo: Array[Dictionary] = []
var _hist_extra_redo: Array[Dictionary] = []
var _hist_seq := 0
var _btn_confirmar_borrado: Button = null
var red_electrica := RedElectrica.new()
var _energia_revision := -1
var red_electrica_vis := RedElectricaVisual.new()
var integrador_arq := IntegradorArq.new()
var _subestaciones_locales: Array[Dictionary] = []
var _nodos_sub_locales: Dictionary = {}
var _sig_sub_local := 900001
var conectar_cable_activo := false
var _modo_cable := "" # "" | "conectar" | "desconectar"
var _nodo_cable_a := -1
var _cable_hover_id := -1
var _preview_cable_mesh := MeshInstance3D.new()
var _preview_cable_mat := StandardMaterial3D.new()
var vereda_lado_def := "ambos"
var vereda_ancho_def := 1.5
var vereda_mat_def := "hormigon"
var vereda_franja_def := false
var vereda_editando := false
var vereda_tmp_cfg: Dictionary = {}
var _preview_vereda_mesh := MeshInstance3D.new()
var _preview_calzada := MeshInstance3D.new()
var _temporizador_vial := Timer.new()
var paso_postes := 18.0
var _arrastre_postes := false
var _arrastre_ini := Vector2.INF
var _arrastre_giro_ini := 0.0
var _arrastre_via := -1
var _arrastre_s_ini := 0.0
var _arrastre_lado := 1.0
var _arrastre_cands: Array[Dictionary] = []
var _arrastre_sig_prev := ""
var _fantasmas_arrastre: Array[Node3D] = []
var _fantasma_clave := ""
var _sig_vias_capas := ""
var _sig_pav_capas := ""
var _omitir_refresco_capas := false
var _ultimo_pintado_p := Vector2.INF
var _trazos_pendientes_legacy: Array[Dictionary] = []
var _pincelada_act: Dictionary = {}
var _sel_mesh_clave := ""
var _sel_mesh_cache: ArrayMesh = null
var _sel_color_cache := Color.TRANSPARENT
var _dem_hover_clave := ""
var _dem_hover_mesh: ArrayMesh = null
var _dem_hover_color := Color.TRANSPARENT
const GRUPOS_CASAS := [
	["Sur / Rural", ["R01","R02","R03","R05","R10"]],
	["Urbano Chile", ["R04","R06","R07","R08","R09"]],
	["Norteamérica", ["R11","R12"]]
]
const GRUPOS_COMERCIO := [
	["Barrio", ["C01","C02","C05","C08"]],
	["Gran / Vial", ["C03","C04","C06","C07"]]
]
const GRUPOS_SERVICIOS := [
	["Cívico / Emerg.", ["P01","P02","P03","P04"]],
	["Educ. / Cultura", ["P05","P08","P09"]],
	["Plazas / Transp.", ["P06","P07","P10","P11"]]
]
const GRUPOS_TRAFICO := [
	["Cruces", ["ctrl_semaforo","ctrl_pare","ctrl_ceda","ctrl_ninguno"]],
	["Señales", ["sig_vel_max_30","sig_vel_max_50","sig_resalto","sig_no_virar_izq","sig_no_virar_der","sig_paso_peatonal","sig_zona_escolar"]]
]
const GRUPOS_URBANO := [
	["Vial / Luz", ["mob_farol","mob_poste_electrico","mob_hidrante","mob_bolardo","mob_letrero_calle","mob_barrera_vial"]],
	["Vereda", ["mob_banca","mob_basurero","mob_paradero","mob_jardinera","mob_arbol_urbano","mob_reja"]],
	["Plaza / Ocio", ["mob_fuente_agua","mob_juegos_plaza","mob_kiosco","mob_reloj_plaza","mob_bandera","mob_bicicletero"]]
]
const PAVIMENTOS_UI := ["asfalto","hormigon","adoquin","maicillo","tierra","cesped","quitar"]
const NOMBRES_CORTOS_CASAS := {
	"R01":"Cabaña sur","R02":"Familiar","R03":"Sureña cont.","R04":"Mediterránea",
	"R05":"Rural corredor","R06":"Social 1 piso","R07":"Pareada 2P","R08":"Contemporánea",
	"R09":"Media-alta","R10":"Parcela amplia","R11":"Craftsman","R12":"Ranch",
	"C01":"Almacén Junco","C02":"Panadería/Café","C03":"Supermercado","C04":"Servicentro",
	"C05":"Farmacia","C06":"Taller mec.","C07":"Ferretería","C08":"Mercado",
	"P01":"Municipio","P02":"Comisaría","P03":"Bomberos","P04":"CESFAM",
	"P05":"Escuela","P06":"Plaza Armas","P07":"Multicancha","P08":"Biblioteca",
	"P09":"Iglesia sur","P10":"Estacionam.","P11":"Subestación"
}
const NOMBRES_EXTRA := {
	"ctrl_semaforo":"Semáforo","ctrl_pare":"PARE","ctrl_ceda":"CEDA","ctrl_ninguno":"Sin control",
	"sig_vel_max_30":"Máx 30","sig_vel_max_50":"Máx 50","sig_resalto":"Resalto",
	"sig_no_virar_izq":"No virar ←","sig_no_virar_der":"No virar →","sig_paso_peatonal":"Paso peatonal","sig_zona_escolar":"Zona escolar",
	"mob_farol":"Farol","mob_poste_electrico":"Poste eléc.","mob_hidrante":"Hidrante","mob_bolardo":"Bolardo",
	"mob_letrero_calle":"Nombre calle","mob_barrera_vial":"Barrera vial","mob_banca":"Banca","mob_basurero":"Basurero",
	"mob_subestacion_local":"Subestación (local)",
	"mob_paradero":"Paradero","mob_jardinera":"Jardinera","mob_arbol_urbano":"Árbol urbano","mob_reja":"Reja",
	"mob_fuente_agua":"Fuente agua","mob_juegos_plaza":"Juegos plaza","mob_kiosco":"Kiosco",
	"mob_reloj_plaza":"Reloj plaza","mob_bandera":"Bandera","mob_bicicletero":"Bicicletero",
	"pav_asfalto":"Asfalto","pav_hormigon":"Hormigón","pav_adoquin":"Adoquín",
	"pav_maicillo":"Maicillo","pav_tierra":"Tierra","pav_cesped":"Césped","pav_quitar":"Quitar"
}
var radio_tala := 0.
var elegidos := []
var confirmar_tala: Button
var juego: Node
var ciudad: Ciudad
var obras: Obras
var fabrica := Arq.new()
var veredas := preload("res://world/urbanismo/veredas.gd").new()
var senaletica := preload("res://world/urbanismo/senaletica.gd").new()
var demarcaciones := preload("res://world/urbanismo/demarcaciones.gd").new()
var mobiliario := preload("res://world/urbanismo/mobiliario.gd").new()
var pavimentos := preload("res://world/urbanismo/pavimentos.gd").new()
var red_peatonal := preload("res://simulation/urbanismo/red_peatonal.gd").new()
var _rev_resumen := -1
var _txt_resumen := ""
var grupo := Node3D.new()
var marcas := MeshInstance3D.new()
var fantasma := MeshInstance3D.new()
var camino_mat := StandardMaterial3D.new()
var tinta := StandardMaterial3D.new()
var estado := Label.new()
var detalle := Label.new()
var explicacion := Label.new()
var subbarra := HBoxContainer.new()
var panel := HFlowContainer.new()
var barra := HBoxContainer.new()
var modo := 0
var tipo := "Calle"
var curva := false
var unica := false
var estrecha := false
var inversa := false
var conversion := false
var aplicar_perfil: Button
var resumen_perfil := ""
var revision_ocupacion := 0
var giro := 0.
var ajuste := true
var reticula := false
var inicio := Vector2.INF
var control := Vector2.INF
var propuesta := {}
var seleccion := -1
var modelos := {}
var solares := {}
var cursor := Vector2.INF
var revision_previa := -1
var ultimo_ajuste := Vector2.INF
var previa_shift := false
var ancho := 20.
var automatico := false
var guias := MeshInstance3D.new()
var miniaturas := {}
var prolongacion := Vector2.INF
var candidato := -1
var cierre: Button
var resultado := ""
var mostrar_hasta := 0
const Catalogo = preload("res://ui/previews/catalogo.gd")
const Ficha = preload("res://ui/previews/ficha.gd")
var _miniaturas_viales := preload("res://ui/02e_vial/miniaturas.gd").new()
var _fichas_calle: Dictionary[Ficha, bool] = {}
var herramientas := preload("res://ui/herramientas.gd").new()

func _exit_tree() -> void:
	Catalogo.cache.clear()
	Estilo.iconos.clear()

func montar(rural: Node) -> void:
	juego = rural
	juego.interfaz.add_child(self)
	_temporizador_vial.one_shot = true
	_temporizador_vial.wait_time = 0.075
	_temporizador_vial.timeout.connect(_resolver_preview_vial)
	add_child(_temporizador_vial)
	juego.mundo.add_child(grupo)
	grupo.add_child(veredas)
	grupo.add_child(demarcaciones)
	grupo.add_child(senaletica)
	grupo.add_child(mobiliario)
	grupo.add_child(red_electrica_vis)
	_preview_cable_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_cable_mat.vertex_color_use_as_albedo = true
	_preview_cable_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_preview_cable_mesh.material_override = _preview_cable_mat
	_preview_cable_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_cable_mesh.hide()
	grupo.add_child(_preview_cable_mesh)
	_preview_vereda_mesh.material_override = veredas.material
	_preview_vereda_mesh.visibility_changed.connect(_restaurar_veredas_preview)
	_preview_vereda_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_vereda_mesh.hide()
	grupo.add_child(_preview_vereda_mesh)
	_preview_vereda_mesh.position.y = 0.025
	var material_calzada := StandardMaterial3D.new()
	material_calzada.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_calzada.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_calzada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_calzada.albedo_color = Color(0.19, 0.34, 0.33, 0.60)
	_preview_calzada.material_override = material_calzada
	_preview_calzada.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_calzada.hide()
	grupo.add_child(_preview_calzada)
	grupo.add_child(pavimentos)
	grupo.add_child(marcas)
	grupo.add_child(guias)
	guias.material_override = tinta.duplicate()
	guias.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guias.material_override.vertex_color_use_as_albedo = true
	guias.material_override.no_depth_test = true
	guias.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	guias.hide()
	grupo.add_child(fantasma)
	tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
	tinta.no_depth_test = true
	tinta.render_priority = 2
	marcas.material_override = tinta
	fantasma.material_override = fabrica.material
	theme = Estilo.tema(true)

	for etiqueta: Label in [estado,detalle]:
		etiqueta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		etiqueta.add_theme_font_size_override("font_size",16)
		etiqueta.mouse_filter = Control.MOUSE_FILTER_STOP
		etiqueta.mouse_entered.connect(func() -> void: etiqueta.tooltip_text = etiqueta.text)
	explicacion.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	explicacion.add_theme_font_size_override("font_size",16)
	explicacion.add_theme_color_override("font_color",Estilo.NIEBLA)
	explicacion.add_theme_stylebox_override("normal",Estilo.panel(10,5))
	explicacion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	explicacion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	explicacion.hide()
	juego.interfaz.add_child(explicacion)
	estado.add_theme_color_override("font_color",Estilo.SALVIA)
	detalle.add_theme_color_override("font_color",Estilo.NIEBLA)
	panel.add_theme_constant_override("h_separation",5)
	panel.add_theme_constant_override("v_separation",5)
	herramientas.instalar(self)
	get_viewport().size_changed.connect(adaptar)
	adaptar()
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	resized.connect(centrar)
	get_viewport().size_changed.connect(centrar)
	reiniciar()
	add_child(integrador_arq)
	integrador_arq.montar(juego, self)
	hide()

func adaptar() -> void:
	herramientas.adaptar()
	centrar()

func centrar() -> void:
	var ventana := get_viewport_rect().size
	pivot_offset = Vector2(size.x*.5,size.y)
	scale = Vector2.ONE
	# Sólo la barra principal obedece al porcentaje elegido. Los controles
	# secundarios conservan su tamaño fijo y pueden ser más anchos.
	var barra := herramientas.base
	var limite := minf((ventana.x-20.)/maxf(1.,barra.size.x),(ventana.y-128.)/maxf(1.,barra.size.y))
	barra.pivot_offset = Vector2(barra.size.x*.5,barra.size.y)
	barra.scale = Vector2.ONE*minf(juego.preferencias.barra*.01,maxf(.1,limite))
	position = Vector2((ventana.x-size.x)*.5,ventana.y-size.y-10)

func _limpiar_fantasma_extra() -> void:
	if is_instance_valid(fantasma_extra):
		fantasma_extra.free()
	fantasma_extra = null
	_fantasma_clave = ""
	for h: Node in grupo.get_children():
		if h.has_meta("_preview_extra"):
			h.free()

func _asegurar_fantasma_extra(clave: String, fabrica_fn: Callable) -> Node3D:
	if clave == _fantasma_clave and is_instance_valid(fantasma_extra):
		fantasma_extra.show()
		return fantasma_extra
	_limpiar_fantasma_extra()
	var n_prev: Node3D = fabrica_fn.call()
	if n_prev:
		n_prev.set_meta("_preview_extra", true)
		grupo.add_child(n_prev)
		fantasma_extra = n_prev
		_fantasma_clave = clave
	return fantasma_extra

func reiniciar(preparada: Ciudad = null,anteriores: Obras = null) -> void:
	for nodo: Node in modelos.values():
		nodo.free()
	modelos.clear()
	solares.clear()
	trazos_suelo.clear()
	poli_suelo.clear()
	sel_entidad.clear()
	_pendiente_confirmar_borrado.clear()
	_hist_extra_undo.clear()
	_hist_extra_redo.clear()
	_limpiar_arrastre_postes()
	_limpiar_fantasma_extra()
	_trazos_pendientes_legacy.clear()
	_ultimo_pintado_p = Vector2.INF
	_sel_mesh_clave = ""
	if integrador_arq != null and integrador_arq.is_inside_tree():
		integrador_arq.reiniciar_mundo()
	_sel_mesh_cache = null
	_dem_hover_clave = ""
	_dem_hover_mesh = null
	_sig_vias_capas = ""
	_sig_pav_capas = ""
	_luz_rev_cache = -1
	revision_previa = -1
	for n_sub: Node in _nodos_sub_locales.values():
		if is_instance_valid(n_sub):
			n_sub.free()
	_nodos_sub_locales.clear()
	_subestaciones_locales.clear()
	red_electrica.limpiar()
	conectar_cable_activo = false
	_modo_cable = ""
	_nodo_cable_a = -1
	_cable_hover_id = -1
	_preview_cable_mesh.hide()
	vereda_editando = false
	vereda_tmp_cfg.clear()
	_preview_vereda_mesh.hide()
	senaletica.limpiar()
	veredas.limpiar()
	mobiliario.limpiar()
	demarcaciones.limpiar()
	for c_pav: Node in pavimentos.get_children():
		pavimentos.remove_child(c_pav)
		c_pav.queue_free()
	if juego and juego.terreno:
		if juego.terreno.has_method("limpiar_trazos_pavimento"):
			juego.terreno.limpiar_trazos_pavimento()
		if juego.terreno.has_method("actualizar_pavimentos"):
			juego.terreno.actualizar_pavimentos({}, true)
	if juego and juego.bosque:
		juego.bosque.exclusion_pav.clear()
		if juego.bosque.has_method("limpiar_despeje"):
			juego.bosque.limpiar_despeje()
	guias.hide()
	ciudad = preparada if preparada else Ciudad.new(juego.mapa)
	red_electrica_vis.configurar(red_electrica, ciudad.altura)
	if not preparada:
		juego.trafico.desvio = preload("res://simulation/urbanismo/desvio.gd").new(ciudad)
	juego.bosque.talados = ciudad.talados
	if anteriores:
		# La ciudad suspendida conserva su historial y las señales originales.
		obras = anteriores
		obras.terreno = juego.terreno
	else:
		obras = Obras.new(ciudad,juego.terreno,juego.bosque)
		ciudad.tala_modificada.connect(juego.bosque.actualizar_tala)
		ciudad.cambio.connect(cambio)
		ciudad.etapa.connect(mostrar)
		ciudad.acceso_modificado.connect(_actualizar_acceso)
		ciudad.detalle_modificado.connect(refrescar_capas_urbanas)
	_rev_resumen = -1
	refrescar_capas_urbanas(true)
	seleccion = -1
	limpiar()
	if is_inside_tree() and visible:
		elegir(0)

func reconstruir() -> void:
	for o: Dictionary in ciudad.objetos.values():
		obras.aplicar(o,true)
	obras.refrescar()
	for o: Dictionary in ciudad.objetos.values():
		if o.clase!="via":
			cambio(o,true)
	refrescar_capas_urbanas()
	if integrador_arq != null and integrador_arq.is_inside_tree():
		integrador_arq.sincronizar_desde_ciudad()

func _firma_vias_capas() -> String:
	var n_v := ciudad.vias.size()
	var n_o := ciudad.objetos.size()
	var n_c := ciudad.controles_cruce.size()
	var n_s := ciudad.senales.size()
	var h := n_v * 31 + n_o * 17 + n_c * 13 + n_s * 7
	for v: Dictionary in ciudad.vias.values():
		var ac: Dictionary = v.get("acera_cfg", {})
		h = (h * 37 + int(v.id) * 11 + hash([ac, v.tipo, v.calzada, v.inversa])) & 0x7fffffff
	return "%d:%d:%d:%d:%d" % [n_v, n_o, n_c, n_s, h]

func _firma_pav_capas() -> String:
	return "%d:%d" % [ciudad.pavimentos.size(), trazos_suelo.size()]

func refrescar_capas_urbanas(forzar := false) -> void:
	if not ciudad or _omitir_refresco_capas:
		return
	var sig_v := _firma_vias_capas()
	if forzar or sig_v != _sig_vias_capas:
		_sig_vias_capas = sig_v
		veredas.reconstruir(ciudad)
		demarcaciones.reconstruir(ciudad)
		senaletica.reconstruir(ciudad)
		red_peatonal.reconstruir(ciudad)
	mobiliario.reconstruir(ciudad)
	pavimentos.reconstruir(ciudad)
	var sig_p := _firma_pav_capas()
	if forzar or sig_p != _sig_pav_capas:
		_sig_pav_capas = sig_p
		if juego.terreno.has_method("actualizar_pavimentos"):
			juego.terreno.actualizar_pavimentos(ciudad.pavimentos, forzar)
		juego.bosque.actualizar_pavimentos(ciudad.pavimentos)
	_sincronizar_red_electrica()
	_rev_resumen = -1

func _obstaculos_electricos() -> Array:
	var obs: Array = []
	if not ciudad:
		return obs
	for o: Dictionary in ciudad.objetos.values():
		if str(o.get("clase", "")) != "obra" or int(o.get("etapa", 0)) < 2:
			continue
		var tipo_o := str(o.get("tipo", ""))
		var var_o := int(o.get("variante", int(o.get("id", 0)) % 6))
		var desc := CatEdif.descriptor(tipo_o, var_o)
		var es_abierto_o := bool(desc.get("es_abierto", false))
		for hs: Dictionary in desc.get("huella_solida", []):
			if int(o.etapa) < int(hs.get("etapa_minima", 2)):
				continue
			var centro_m := CatEdif.local_a_mundo_2d(o, hs.get("centro", Vector2.ZERO) as Vector2)
			obs.append({
				"id": int(o.id),
				"p": centro_m,
				"tam": hs.get("tam", o.tam) as Vector2,
				"giro": float(o.get("giro", 0.0)),
				"alto": float(hs.get("alto", 6.0)),
				"es_edificio": bool(hs.get("es_edificio", not es_abierto_o or tipo_o == "P11")),
				"nombre": tipo_o,
			})
	for se: Dictionary in _subestaciones_locales:
		obs.append({
			"id": int(se.id),
			"p": se.p,
			"tam": se.get("tam", Vector2(12, 10)) as Vector2,
			"giro": float(se.get("giro", 0.0)),
			"alto": 6.2,
			"es_edificio": true,
			"nombre": "P11",
		})
	return obs

func _sincronizar_red_electrica() -> void:
	if not ciudad:
		return
	red_electrica.sincronizar_desde_ciudad(ciudad.objetos, ciudad.mobiliario, _subestaciones_locales, _obstaculos_electricos(), ciudad.altura)
	red_electrica_vis.actualizar()
	actualizar_energia_visual()


func actualizar_energia_visual() -> void:
	if not ciudad:
		return
	mobiliario.actualizar_energia_visual(red_electrica)
	if _energia_revision == red_electrica.revision:
		return
	_energia_revision = red_electrica.revision
	for id: int in modelos:
		var obra: Dictionary = ciudad.objetos.get(id, {})
		if obra.get("clase", "") == "obra" and int(obra.etapa) >= 4:
			modelos[id].set_instance_shader_parameter("edificio_energizado", red_electrica.punto_energizado(obra.p))

func _proponer_p11_local(p: Vector2) -> Dictionary:
	var tam_p := Vector2(12, 10)
	var giro_p := giro
	var ref_v := ciudad.cerca(p)
	var via_p := -1
	var pos_p := p.round() if reticula else p
	if ajuste and ref_v.id >= 0 and ref_v.d <= 18.0:
		via_p = int(ref_v.id)
		var v_r: Dictionary = ciudad.vias[via_p]
		var s_r: float = float(ref_v.s)
		var dir_r: Vector2 = (v_r.curva.sample_baked(minf(v_r.largo, s_r + 0.6)) - v_r.curva.sample_baked(maxf(0.0, s_r - 0.6))).normalized()
		if dir_r.length_squared() < 0.01:
			dir_r = Vector2.RIGHT
		var der_r := Ciudad.derecha_2d(dir_r)
		var lado_r := 1.0 if (p - ref_v.p).dot(der_r) >= 0.0 else -1.0
		pos_p = ref_v.p + der_r * lado_r * (float(v_r.ancho) * 0.5 + tam_p.y * 0.5 + 1.8)
		giro_p = Ciudad.giro_hacia(-der_r * lado_r) + giro
	var hw := tam_p.x * 0.5
	var hd := tam_p.y * 0.5
	var pol := [
		pos_p + Vector2(-hw, -hd).rotated(giro_p),
		pos_p + Vector2(hw, -hd).rotated(giro_p),
		pos_p + Vector2(hw, hd).rotated(giro_p),
		pos_p + Vector2(-hw, hd).rotated(giro_p),
	]
	var h_min := INF
	var h_max := -INF
	var h_sum := 0.0
	for pt_c: Vector2 in pol:
		var hc := ciudad.altura(pt_c)
		h_min = minf(h_min, hc)
		h_max = maxf(h_max, hc)
		h_sum += hc
	var cota_p := h_sum * 0.25
	var acc := pos_p + Vector2(0.0, hd).rotated(giro_p)
	var fr: Vector2 = ciudad.vias[via_p].curva.get_closest_point(acc) if via_p >= 0 and ciudad.vias.has(via_p) else acc
	var err := ""
	if not ciudad.punto_libre_de_calzadas(pos_p, 5.2):
		err = "Invade una calzada"
	else:
		for o: Dictionary in ciudad.objetos.values():
			if o.clase == "obra" and ciudad.distancia(o, pos_p) < 5.0:
				err = "Superpuesto con otra construcción"
				break
	return {
		"id": _sig_sub_local, "clase": "obra", "tipo": "P11", "p": pos_p, "giro": giro_p,
		"tam": tam_p, "pol": pol, "cota": cota_p, "minimo": h_min, "maximo": h_max,
		"via": via_p, "acceso": acc, "frente": fr, "entrada": acc, "salida": fr,
		"garaje": false, "etapa": 5, "variante": 0, "error": err, "local_p11": true,
	}

func colocar_subestacion_local(p: Vector2, giro_s := 0.0, via_id := -1, prop_previa: Dictionary = {}) -> Dictionary:
	var sid := _sig_sub_local
	_sig_sub_local += 1
	var d_sub: Dictionary = prop_previa.duplicate(true) if not prop_previa.is_empty() else _proponer_p11_local(p)
	d_sub["id"] = sid
	if prop_previa.is_empty():
		d_sub["p"] = p
		d_sub["giro"] = giro_s
		d_sub["via"] = via_id
		d_sub["cota"] = ciudad.altura(p)
		var hw := 6.0
		var hd := 5.0
		d_sub["pol"] = [
			p + Vector2(-hw, -hd).rotated(giro_s),
			p + Vector2(hw, -hd).rotated(giro_s),
			p + Vector2(hw, hd).rotated(giro_s),
			p + Vector2(-hw, hd).rotated(giro_s),
		]
	d_sub["etapa"] = 5
	d_sub["local_p11"] = true
	_subestaciones_locales.append(d_sub)
	# Nivelar terreno y despejar vegetación bajo la subestación igual que un edificio real.
	obras.aplicar(d_sub, true)
	obras.refrescar()
	var nodo_s := fabrica.instancia(d_sub)
	grupo.add_child(nodo_s)
	_nodos_sub_locales[sid] = nodo_s
	_sincronizar_red_electrica()
	return d_sub

func _quitar_subestacion_local(sid: int) -> bool:
	var idx := -1
	var d_sub: Dictionary = {}
	for i in _subestaciones_locales.size():
		if int(_subestaciones_locales[i].id) == sid:
			idx = i
			d_sub = _subestaciones_locales[i]
			break
	if idx < 0:
		return false
	_subestaciones_locales.remove_at(idx)
	if _nodos_sub_locales.has(sid):
		var n_s: Node = _nodos_sub_locales[sid]
		if is_instance_valid(n_s):
			n_s.free()
		_nodos_sub_locales.erase(sid)
	obras.aplicar(d_sub, false)
	obras.refrescar()
	_sincronizar_red_electrica()
	return true

func _limpiar_arrastre_postes() -> void:
	_arrastre_postes = false
	_arrastre_ini = Vector2.INF
	_arrastre_via = -1
	_arrastre_cands.clear()
	_arrastre_sig_prev = ""
	for fn: Node3D in _fantasmas_arrastre:
		if is_instance_valid(fn):
			fn.free()
	_fantasmas_arrastre.clear()

func boton(fila: Container,texto: String,accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 38
	# Las miniaturas ya tienen color propio. Sólo teñir los pictogramas.
	if fila==panel:
		b.add_theme_color_override("icon_pressed_color",Color.WHITE)
		b.add_theme_color_override("icon_hover_pressed_color",Color.WHITE)
	if texto in ["Aplicar","Confirmar tala"]:
		Estilo.principal(b)
	if texto.begins_with("Demoler"):
		b.add_theme_color_override("font_color",Color("efb898"))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",16)
	b.pressed.connect(accion)
	fila.add_child(b)
	return b

func ficha(texto: String,clave: String,accion: Callable,textura: Texture2D = null) -> Ficha:
	var b := Ficha.new()
	b.ajustes = juego.preferencias
	panel.add_child(b)
	if textura == null:
		textura = Catalogo.obtener(clave)
	miniaturas[clave] = textura
	b.preparar(textura,texto,clave)
	b.pressed.connect(accion)
	b.mouse_entered.connect(_describir.bind(b,true))
	b.mouse_exited.connect(_describir.bind(b,false))
	return b

func _describir(b: Ficha,activa: bool) -> void:
	explicacion.visible = activa
	if not activa:
		return
	explicacion.text = b.descripcion
	var medida := explicacion.get_combined_minimum_size()
	medida.x = minf(medida.x,maxf(1.,panel.size.x))
	explicacion.size = medida
	var pos := panel.get_global_rect().position+Vector2((panel.size.x-medida.x)*.5,-medida.y-8)
	explicacion.global_position = pos

func abrir() -> void:
	var era_activa: bool = juego.gestor_herramientas.herramienta_activa() == GestorConstruccion.VIAL
	visible = not visible
	if visible:
		juego.visibilidad(true)
		juego.gestor_herramientas.activar(GestorConstruccion.VIAL)
	elif era_activa:
		juego.gestor_herramientas.desactivar()
	elegir(0)
	guias.hide()
	for m: Node3D in solares.values():
		m.visible = visible
	if visible:
		juego.camara.seguimiento = -1
		herramientas.actualizar()

func elegir_desde_barra(indice: int) -> void:
	juego.gestor_herramientas.activar(GestorConstruccion.VIAL)
	elegir(indice)
	estado_herramienta_cambiado.emit()

func sincronizar_barra_construccion(_id: StringName) -> void:
	actualizar_reticula()
	herramientas.actualizar()

func limpiar_entrada_construccion() -> void:
	pintando_suelo = false
	_volcar_trazos_legacy()
	poli_suelo.clear()
	vereda_editando = false
	vereda_tmp_cfg.clear()
	conversion = false
	_pendiente_confirmar_borrado.clear()
	_modo_cable = ""
	conectar_cable_activo = false
	_nodo_cable_a = -1
	limpiar()

func limpiar() -> void:
	explicacion.hide()
	elegidos.clear()
	if is_instance_valid(confirmar_tala):
		confirmar_tala.disabled = true
	inicio = Vector2.INF
	candidato = -1
	control = Vector2.INF
	cursor = Vector2.INF
	propuesta = {}
	marcas.hide()
	fantasma.hide()
	_preview_cable_mesh.hide()
	_cable_hover_id = -1
	_ocultar_preview_vial()
	_sel_mesh_clave = ""
	_dem_hover_clave = ""
	_limpiar_fantasma_extra()
	extra_pos = Vector2.INF
	extra_valido = false
	_limpiar_arrastre_postes()
	detalle.text = ""

func _perfil() -> String:
	return "doble" if not unica else ("unica" if estrecha else "par")

func _vaciar_panel() -> void:
	_fichas_calle.clear()
	panel.custom_minimum_size.y = 0
	for b in subbarra.get_children():
		subbarra.remove_child(b)
		b.queue_free()
	for b in panel.get_children():
		panel.remove_child(b)
		b.queue_free()

func _acera_miniatura(perfil: Dictionary) -> Dictionary:
	if str(perfil.tipo) != "Calle":
		return Ciudad.acera_defecto(perfil.tipo, perfil.perfil)
	if conversion:
		var actual: Dictionary = ciudad.vias.get(seleccion, {})
		if str(actual.get("tipo", "")) == "Calle":
			return Ciudad.TrazadoVial.acera(actual)
		return Ciudad.acera_defecto(perfil.tipo, perfil.perfil)
	return {lado = vereda_lado_def, ancho = vereda_ancho_def, material = vereda_mat_def,
		franja_verde = vereda_franja_def}

func _ficha_vial(titulo: String, perfil: Dictionary, curvada: bool, accion: Callable) -> Ficha:
	var clave := Catalogo.via(perfil.tipo, curvada, perfil.perfil, perfil.inversa)
	var textura := _miniaturas_viales.obtener(perfil, curvada, _acera_miniatura(perfil))
	var b := ficha(titulo, clave, accion, textura)
	if perfil.tipo == "Calle":
		_fichas_calle[b] = curvada
	return b

func _refrescar_miniaturas_viales() -> void:
	if _fichas_calle.is_empty():
		return
	var perfil := Ciudad.perfil_vial("Calle", _perfil(), inversa)
	var acera := _acera_miniatura(perfil)
	for b: Ficha in _fichas_calle:
		var textura := _miniaturas_viales.obtener(perfil, _fichas_calle[b], acera)
		miniaturas[b.clave] = textura
		b.cambiar_textura(textura)

func _selector() -> void:
	_vaciar_panel()
	var perfil_actual := Ciudad.perfil_vial(tipo, _perfil(), inversa)
	resumen_perfil = _descripcion(perfil_actual)
	for nombre: String in ["Calle","Tierra","Ruta"]:
		var codigo := "par" if estrecha and nombre=="Ruta" else _perfil()
		var perfil := Ciudad.perfil_vial(nombre, codigo, inversa)
		var b := _ficha_vial(nombre, perfil, curva, _superficie.bind(nombre))
		b.marcar(nombre==tipo)
		b.descripcion = nombre+" · "+_descripcion(perfil)
	if not conversion:
		var trazado := _ficha_vial("Recta" if curva else "Curva", perfil_actual, not curva, _trazado)
		trazado.descripcion = "Cambiar el trazado de "+tipo+" · la curva requiere un punto de control"
	boton(panel,"Sentido único" if unica else "Doble sentido",_circulacion).tooltip_text = "Alternar circulación"
	var carriles := boton(panel,"1 carril" if estrecha else "2 carriles",_carriles)
	carriles.disabled = not unica or tipo=="Ruta"
	carriles.tooltip_text = "Una pista requiere sentido único en calle o tierra" if carriles.disabled else "Alternar ancho y número de carriles"
	if unica:
		var teclas := InputMap.action_get_events("invertir_via")
		var atajo := teclas[0].as_text() if not teclas.is_empty() else ""
		boton(panel,atajo+" · Invertir",invertir)
	if conversion:
		aplicar_perfil = boton(panel,"Aplicar",_aceptar_conversion)
		boton(panel,"Cancelar",elegir.bind(0))
		_prever_conversion()
	else:
		if tipo == "Calle":
			_poblar_subbarra_vereda(false)
		detalle.text = "Inicio → control → final   ·   Mayús ajusta el ángulo" if curva else "Inicio → final   ·   Mayús ajusta el ángulo"
		marcas.hide()
		cursor = Vector2.INF
	herramientas.actualizar()
	panel.queue_sort()
	reset_size.call_deferred()

func _superficie(nombre: String) -> void:
	tipo = nombre
	if nombre=="Ruta":
		estrecha = false
	_selector()

func _trazado() -> void:
	curva = not curva
	control = Vector2.INF
	_selector()

func _circulacion() -> void:
	unica = not unica
	inversa = false
	estrecha = false
	_selector()

func _carriles() -> void:
	if unica and tipo!="Ruta":
		estrecha = not estrecha
		_selector()

func invertir() -> void:
	if unica and modo==1:
		inversa = not inversa
		_selector()

func convertir(invertir_actual := false) -> void:
	if seleccion<=0 or not ciudad.vias.has(seleccion):
		return
	var v: Dictionary = ciudad.vias[seleccion]
	elegir(1)
	conversion = true
	tipo = v.tipo
	curva = v.control.is_finite()
	unica = v.perfil in ["par","unica"]
	estrecha = v.carriles==1
	inversa = not v.inversa if invertir_actual and unica else v.inversa
	_selector()

func _prever_conversion() -> void:
	propuesta = ciudad.convertir(seleccion,tipo,_perfil(),inversa)
	if not propuesta.has("curva"):
		elegir(0)
		return
	var g := Geo.new()
	dibujar_via(g,propuesta)
	_previsualizar_via(propuesta)
	aplicar_perfil.disabled = not propuesta.error.is_empty()
	var mensaje: String = propuesta.error if propuesta.error else propuesta.aviso
	detalle.text = mensaje if mensaje else "Vista previa · Aplicar para confirmar o Esc para cancelar"
	tinta.albedo_color = Color("da7666") if propuesta.error else (Color("e2b564") if propuesta.aviso else Color("6bb695"))
	marcas.mesh = g.malla()
	marcas.show()

func _aceptar_conversion() -> void:
	if ciudad.confirmar(propuesta):
		juego.menu.cambios = true
		elegir(0)
	else:
		_prever_conversion()

func _descripcion(v: Dictionary) -> String:
	var sentido := "Doble sentido"
	if v.perfil in ["par","unica"]:
		sentido = "Final → inicio" if v.inversa else "Inicio → final"
	var borde := "Borde natural"
	if v.vereda>0:
		borde = "Veredas"
	elif v.tipo=="Ruta":
		borde = "Bermas" if v.berma>0 else "Sin bermas"
	return "%s · %d %s · Calzada %.1f m · Total %.1f m · %s · %d km/h · %s"%[
		sentido,v.carriles,"carril" if v.carriles==1 else "carriles",v.calzada,v.ancho,borde,v.kmh,
		"Admite camiones" if v.camiones else "Sin camiones"]

func elegir(i: int) -> void:
	limpiar()
	modo = i
	if i != 0:
		vereda_editando = false
		vereda_tmp_cfg.clear()
		_preview_vereda_mesh.hide()
	actualizar_reticula()
	giro = 0
	conversion = false
	mostrar_hasta = 0
	_vaciar_panel()
	for j in MODOS.size():
		var tab := barra.get_child(j) as Button
		tab.toggle_mode = true
		tab.set_pressed_no_signal(i==j)
	adaptar()
	if i==6:
		detalle.text = "Demoler · selecciona una obra o una vía desocupada"
	if i==1:
		tipo = "Calle"
		curva = false
		unica = false
		estrecha = false
		inversa = false
		_selector()
	elif i==2:
		detalle.text = "Selecciona una vía con 1 antes de parcelar o poblar"
		tipo = "Solar"
		for metros: int in [14,20,25]:
			boton(panel,"%d × 20 m"%metros,dimension.bind(metros))
		acciones_solar()
		boton(panel,"M · Cuadrícula",cuadricula)
	elif i in [3,4,5]:
		var grupos_cat: Array = [GRUPOS_CASAS, GRUPOS_COMERCIO, GRUPOS_SERVICIOS][i-3]
		var idx_g: int = [sub_casas, sub_comercio, sub_servicios][i-3]
		var tipos: Array = (grupos_cat[idx_g][1] as Array).duplicate()
		if i == 5 and idx_g == 2 and Ciudad.MODELOS.has("P11") and "P11" not in tipos:
			tipos.append("P11")
		tipo = tipos[0]
		detalle.text = "R / Mayús+R para girar ±15°   ·   G para ajuste   ·   12 tipologías con garaje lateral" if i==3 else "R / Mayús+R para girar ±15°   ·   G para ajuste   ·   Se requiere un acceso a la calle"
		for gi in grupos_cat.size():
			var gb := boton(subbarra,str(grupos_cat[gi][0]),func() -> void:
				if i==3: sub_casas = gi
				elif i==4: sub_comercio = gi
				else: sub_servicios = gi
				elegir(i))
			gb.custom_minimum_size.y = 32
			gb.add_theme_font_size_override("font_size",14)
			gb.toggle_mode = true
			gb.set_pressed_no_signal(gi==idx_g)
		for codigo: String in tipos:
			var info: Array
			var area_m := 0
			if ciudad.MODELOS.has(codigo):
				info = ciudad.MODELOS[codigo]
				area_m = int(ciudad.AREAS[codigo])
			else:
				var def_c: Dictionary = CatEdif.TIPOS[codigo]
				info = [def_c.nombre, def_c.tam, def_c.pisos, def_c.capacidad, def_c.puestos, def_c.region]
				area_m = int(def_c.area)
			var rotulo: String = str(NOMBRES_CORTOS_CASAS.get(codigo, info[0]))
			var clave_img := (codigo + "_0") if codigo == "P11" else (codigo + "_" + str(ciudad.siguiente % 3))
			var b := ficha(rotulo, clave_img, modelo.bind(codigo))
			b.descripcion = "%s · %s · %d m² · %d planta(s) · %d puestos · %d × %d m" % [info[0], info[5], area_m, info[2], info[4], info[1].x, info[1].y]
			if not ciudad.MODELOS.has(codigo):
				b.descripcion += " (adaptador local · integración pendiente en ciudad.gd)"
		if i == 3:
			var b_pers := Ficha.new()
			b_pers.ajustes = juego.preferencias
			panel.add_child(b_pers)
			b_pers.preparar(CatMiniArq.icono_casa_personalizada(), "Casa propia", "arq_casa_personalizada")
			b_pers.descripcion = "Abre el Builder V3: elige terreno, nivela o crea radier y diseña tu propia vivienda."
			b_pers.pressed.connect(func() -> void: integrador_arq.abrir_casa_personalizada())
			b_pers.mouse_entered.connect(_describir.bind(b_pers, true))
			b_pers.mouse_exited.connect(_describir.bind(b_pers, false))
			var b_plan := Ficha.new()
			b_plan.ajustes = juego.preferencias
			panel.add_child(b_plan)
			b_plan.preparar(CatMiniArq.icono_mis_planos(), "Mis planos", "arq_mis_planos")
			b_plan.descripcion = "Explora tus viviendas guardadas con miniatura, rótalas y colócalas sobre el terreno."
			b_plan.pressed.connect(func() -> void: integrador_arq.abrir_mis_planos())
			b_plan.mouse_entered.connect(_describir.bind(b_plan, true))
			b_plan.mouse_exited.connect(_describir.bind(b_plan, false))
	elif i==SUELO:
		extra_clave = "pav_" + tipo_suelo
		for forma_b: Array in [["redondo","Redondo"],["cuadrado","Cuadrado"],["poligono","Polígono"],["relleno","Relleno"]]:
			var fb := boton(subbarra,str(forma_b[1]),func() -> void:
				forma_suelo = str(forma_b[0])
				poli_suelo.clear()
				elegir(SUELO))
			fb.custom_minimum_size.y = 32
			fb.add_theme_font_size_override("font_size",14)
			fb.toggle_mode = true
			fb.set_pressed_no_signal(forma_suelo == str(forma_b[0]))
		for tam_b: float in [2.0, 4.0, 8.0, 12.0, 16.0]:
			var gb := boton(subbarra,"%d m"%int(tam_b),func() -> void:
				radio_suelo = tam_b * 0.5
				elegir(SUELO))
			gb.custom_minimum_size.y = 32
			gb.add_theme_font_size_override("font_size",14)
			gb.toggle_mode = true
			gb.set_pressed_no_signal(is_equal_approx(radio_suelo, tam_b * 0.5))
		for dur_b: Array in [[0.25,"Suave"],[0.60,"Media"],[0.92,"Firme"]]:
			var db := boton(subbarra,str(dur_b[1]),func() -> void:
				dureza_suelo = float(dur_b[0])
				elegir(SUELO))
			db.custom_minimum_size.y = 32
			db.add_theme_font_size_override("font_size",14)
			db.toggle_mode = true
			db.set_pressed_no_signal(is_equal_approx(dureza_suelo, float(dur_b[0])))
		for pv: String in PAVIMENTOS_UI:
			var pk := "pav_" + pv
			var b := ficha(str(NOMBRES_EXTRA.get(pk,pv)),pk,func() -> void:
				tipo_suelo = pv
				_elegir_extra(pk))
			b.descripcion = "Arrastra sobre el terreno para quitar pavimento" if pv=="quitar" else "Pinta %s · R / Mayús+R girar cuadrado ±15° · G ajustar a parcelas/edificios"%str(NOMBRES_EXTRA.get(pk,pv)).to_lower()
		_elegir_extra(extra_clave)
		var bt_tf := boton(subbarra, "Terraformar", func() -> void: integrador_arq.activar_terraformacion("aplanar"))
		bt_tf.custom_minimum_size.y = 32
		bt_tf.add_theme_font_size_override("font_size", 14)
	elif i==TRAFICO:
		var g_items: Array = GRUPOS_TRAFICO[sub_trafico][1]
		extra_clave = str(g_items[0])
		for gi in GRUPOS_TRAFICO.size():
			var gb := boton(subbarra,str(GRUPOS_TRAFICO[gi][0]),func() -> void:
				sub_trafico = gi
				elegir(TRAFICO))
			gb.custom_minimum_size.y = 32
			gb.add_theme_font_size_override("font_size",14)
			gb.toggle_mode = true
			gb.set_pressed_no_signal(gi==sub_trafico)
		for ck: String in g_items:
			var b := ficha(str(NOMBRES_EXTRA.get(ck,ck)),ck,_elegir_extra.bind(ck))
			b.descripcion = "Clic sobre un cruce" if ck.begins_with("ctrl_") else "Clic junto a una vía (resalto sobre la calzada)"
		_elegir_extra(extra_clave)
	elif i==URBANO:
		var m_items: Array = (GRUPOS_URBANO[sub_urbano][1] as Array).duplicate()
		if extra_clave not in m_items:
			extra_clave = str(m_items[0])
		for gi in GRUPOS_URBANO.size():
			var gb := boton(subbarra,str(GRUPOS_URBANO[gi][0]),func() -> void:
				sub_urbano = gi
				conectar_cable_activo = false
				_nodo_cable_a = -1
				elegir(URBANO))
			gb.custom_minimum_size.y = 32
			gb.add_theme_font_size_override("font_size",14)
			gb.toggle_mode = true
			gb.set_pressed_no_signal(gi==sub_urbano)
		var cierres := boton(subbarra, "Cierres", juego.abrir_cierres)
		cierres.custom_minimum_size.y = 32
		cierres.add_theme_font_size_override("font_size",14)
		for mk: String in m_items:
			var b := ficha(str(NOMBRES_EXTRA.get(mk,mk)),mk,_elegir_extra.bind(mk))
			b.descripcion = "Colocar en vereda o plaza · R / Mayús+R girar ±15°"
		if extra_clave == "mob_arbol_urbano":
			_poblar_controles_arbol()
		else:
			if sub_urbano == 0:
				_poblar_controles_electrico()
			if extra_clave.begins_with("mob_"):
				_poblar_controles_variante_d3(extra_clave.trim_prefix("mob_"))
		_elegir_extra(extra_clave, false)
	elif i==TALA:
		for radio: int in [0,6,14,24]:
			boton(panel,"Individual" if not radio else "Radio %d m"%radio,_radio_tala.bind(radio))
		confirmar_tala = boton(panel,"Confirmar tala",_talar)
		boton(panel,"Cancelar",cancelar)
		_radio_tala(0)
	elif i==0:
		_btn_confirmar_borrado = null
		if not sel_entidad.is_empty() and str(sel_entidad.get("clase", "")) in ["mobiliario", "senal", "control"]:
			var lbl_sel := boton(panel, "Sel: " + str(sel_entidad.get("etiqueta", "")), func() -> void: pass)
			lbl_sel.disabled = true
			boton(panel, "Eliminar seleccionado", func() -> void: _ejecutar_borrado_entidad(sel_entidad, true))
		elif seleccion == 0 and ciudad.vias.has(0):
			boton(panel,"Inspeccionar",inspeccionar)
		elif seleccion>0 and ciudad.vias.has(seleccion):
			acciones_solar()
			boton(panel,"Prolongar vía",prolongar)
			boton(panel,"Convertir",convertir)
			if ciudad.vias[seleccion].perfil in ["par","unica"]:
				boton(panel,"Invertir sentido",convertir.bind(true))
			boton(panel,"Inspeccionar",inspeccionar)
			var b_ver := boton(panel,"Veredas",_abrir_editor_veredas)
			b_ver.toggle_mode = true
			b_ver.set_pressed_no_signal(vereda_editando)
			boton(panel,"Pasos peatonales",_alternar_cebras_via)
			boton(panel,"Equipar vía",_equipar_via_sel)
			boton(panel,"Semáforo en cruce",_semaforo_via_sel)
			cierre = boton(panel,"Cerrar al tráfico",cerrar_via)
			boton(panel,"Demoler selección",borrar)
			if vereda_editando:
				_poblar_subbarra_vereda(true)
				_actualizar_preview_vereda()
		else:
			boton(panel,"Terminar obra",terminar)
			boton(panel,"Demoler selección",borrar)
		if not _pendiente_confirmar_borrado.is_empty():
			_btn_confirmar_borrado = boton(panel, "Confirmar borrado", func() -> void: _ejecutar_borrado_entidad(_pendiente_confirmar_borrado, true))
		boton(panel, "Deshacer", func() -> void: historia(false))
		boton(panel, "Rehacer", func() -> void: historia(true))
	indicar()
	herramientas.actualizar()
	reset_size.call_deferred()

func _radio_tala(radio: int) -> void:
	limpiar()
	radio_tala = radio
	detalle.text = "Haz clic en la base del árbol" if not radio else "Marca el centro del área"
	for i in 4:
		panel.get_child(i).toggle_mode = true
		panel.get_child(i).set_pressed_no_signal(radio==[0,6,14,24][i])

func _prever_tala(p: Vector2,g: Geo) -> void:
	var puntos: Array = juego.bosque.seleccionar(p,radio_tala)
	var radio := maxf(2.5,radio_tala)
	_circulo_suave(g,p,radio,.075)
	for q: Vector2 in puntos:
		for d: Vector2 in [Vector2(.65,.65),Vector2(.65,-.65)]:
			linea(g,q-d,q+d,.16)
	tinta.albedo_color = Color("ffe0a2") if not puntos.is_empty() else Color("d97065")
	marcas.mesh = g.malla()
	marcas.show()
	detalle.text = "%d árboles · clic para seleccionar"%puntos.size() if puntos else "No hay árboles disponibles aquí"
	propuesta = {puntos=puntos}

func _talar() -> void:
	if modo!=TALA or elegidos.is_empty():
		return
	var puntos: Array = juego.bosque.seleccionar(inicio,radio_tala)
	if puntos!=elegidos:
		limpiar()
		detalle.text = "La selección cambió. Vuelve a marcar los árboles."
		return
	if ciudad.talar(puntos):
		_hist_extra_redo.clear()
		juego.menu.cambios = true
		limpiar()
		detalle.text = "Tala realizada · Ctrl + Z para deshacer"

func acciones_solar() -> void:
	boton(panel,"Parcelar vía",distribuir.bind(false)).tooltip_text = "Divide los terrenos disponibles junto a esta vía en parcelas vacías."
	boton(panel,"Poblar vía",distribuir.bind(true)).tooltip_text = "Genera parcelas y construye viviendas automáticamente."

func prolongar() -> void:
	if not ciudad.vias.has(seleccion):
		return
	var v: Dictionary = ciudad.vias[seleccion]
	elegir(1)
	tipo = v.tipo
	unica = v.perfil in ["par","unica"]
	estrecha = v.carriles==1
	inicio = prolongacion if prolongacion.is_finite() else v.curva.sample_baked(v.largo)
	inversa = unica and (v.inversa!=inicio.is_equal_approx(v.curva.sample_baked(0)))
	_selector()

func inspeccionar() -> void:
	juego.capa(0 if juego.guias.modo==4 else 4)

func cerrar_via() -> void:
	var d = juego.trafico.desvio
	if not ciudad.vias.has(seleccion):
		return
	d.cerrar(seleccion,not d.cierres.has(seleccion))
	juego.menu.cambios = true

func indicar() -> void:
	if modo not in [2,3,4,5,TRAFICO,URBANO,SUELO]:
		return
	for b: Button in panel.get_children():
		if b is Ficha:
			if modo in [TRAFICO,URBANO,SUELO]:
				b.marcar(b.clave==extra_clave)
			else:
				b.marcar(b.clave.begins_with(tipo+"_"))
			continue
		var activa := false
		if modo==2:
			if "×" not in b.text:
				continue
			activa = b.text.begins_with("%d ×"%ancho)
		elif modo in [3,4,5,TRAFICO,URBANO,SUELO]:
			continue
		b.toggle_mode = true
		b.set_pressed_no_signal(activa)

func _poblar_controles_electrico() -> void:
	var b_paso := boton(subbarra, "Paso: %d m" % int(paso_postes), func() -> void:
		var opts: Array[float] = [14.0, 18.0, 24.0]
		var idx := 0
		for oi in opts.size():
			if is_equal_approx(paso_postes, opts[oi]):
				idx = (oi + 1) % opts.size()
		paso_postes = opts[idx]
		elegir(URBANO))
	b_paso.custom_minimum_size.y = 32
	b_paso.add_theme_font_size_override("font_size", 13)
	var b_cab := boton(subbarra, "Conectar cable", func() -> void:
		_modo_cable = "" if _modo_cable == "conectar" else "conectar"
		conectar_cable_activo = (_modo_cable == "conectar")
		_nodo_cable_a = -1
		_cable_hover_id = -1
		_limpiar_fantasma_extra()
		_preview_cable_mesh.hide()
		detalle.text = "Conectar cable · clic en poste o subestación origen (Esc cancela)" if _modo_cable == "conectar" else "Modo colocación de postes"
		cursor = Vector2.INF
		elegir(URBANO))
	b_cab.custom_minimum_size.y = 32
	b_cab.add_theme_font_size_override("font_size", 13)
	b_cab.toggle_mode = true
	b_cab.set_pressed_no_signal(_modo_cable == "conectar")
	var b_desc := boton(subbarra, "Desconectar cable", func() -> void:
		_modo_cable = "" if _modo_cable == "desconectar" else "desconectar"
		conectar_cable_activo = false
		_nodo_cable_a = -1
		_cable_hover_id = -1
		_limpiar_fantasma_extra()
		_preview_cable_mesh.hide()
		detalle.text = "Desconectar cable · clic en un tramo de cable (Esc cancela)" if _modo_cable == "desconectar" else "Modo colocación de postes"
		cursor = Vector2.INF
		elegir(URBANO))
	b_desc.custom_minimum_size.y = 32
	b_desc.add_theme_font_size_override("font_size", 13)
	b_desc.toggle_mode = true
	b_desc.set_pressed_no_signal(_modo_cable == "desconectar")

func _nodo_electrico_cerca(p: Vector2, radio := 4.5) -> int:
	var best_id := -1
	var best_d := radio
	for nid_v: Variant in red_electrica.nodos:
		var nid := int(nid_v)
		var d := p.distance_to(red_electrica.nodos[nid].p as Vector2)
		if d < best_d:
			best_d = d
			best_id = nid
	return best_id

func _actualizar_arrastre_postes(pm: Vector2) -> void:
	_arrastre_cands.clear()
	var tm := extra_clave.trim_prefix("mob_")
	var ref_pm := ciudad.cerca(pm)
	var g := Geo.new()
	var dist_drag := _arrastre_ini.distance_to(pm)
	if dist_drag < 3.0:
		return
	var muestras: Array[Dictionary] = []
	if _arrastre_via > 0 and ciudad.vias.has(_arrastre_via) and ref_pm.id == _arrastre_via:
		var v_d: Dictionary = ciudad.vias[_arrastre_via]
		var largo_d := float(v_d.largo)
		var s_fin := float(ref_pm.s)
		var s_dir := 1.0 if s_fin >= _arrastre_s_ini else -1.0
		var dist_s := absf(s_fin - _arrastre_s_ini)
		var paso_eff := maxf(8.0, paso_postes)
		var pasos := int(floor(dist_s / paso_eff))
		for k in range(pasos + 1):
			var sk := clampf(_arrastre_s_ini + s_dir * float(k) * paso_eff, 0.5, maxf(0.5, largo_d - 0.5))
			var pt_k: Vector2 = v_d.curva.sample_baked(sk)
			var dir_k: Vector2 = (v_d.curva.sample_baked(minf(largo_d, sk + 0.6)) - v_d.curva.sample_baked(maxf(0.0, sk - 0.6))).normalized()
			if dir_k.length_squared() < 0.01:
				dir_k = Vector2.RIGHT
			var der_k := Ciudad.derecha_2d(dir_k)
			var off_k := float(v_d.calzada) * 0.5 + 0.72
			muestras.append({"p": pt_k + der_k * _arrastre_lado * off_k, "giro": Ciudad.giro_hacia(-der_k * _arrastre_lado) + giro, "via": _arrastre_via})
		if pasos == 0 and dist_s >= 3.0:
			var sk_e := clampf(s_fin, 0.5, maxf(0.5, largo_d - 0.5))
			var pt_e: Vector2 = v_d.curva.sample_baked(sk_e)
			var dir_e: Vector2 = (v_d.curva.sample_baked(minf(largo_d, sk_e + 0.6)) - v_d.curva.sample_baked(maxf(0.0, sk_e - 0.6))).normalized()
			if dir_e.length_squared() < 0.01:
				dir_e = Vector2.RIGHT
			var der_e := Ciudad.derecha_2d(dir_e)
			var off_e := float(v_d.calzada) * 0.5 + 0.72
			muestras.append({"p": pt_e + der_e * _arrastre_lado * off_e, "giro": Ciudad.giro_hacia(-der_e * _arrastre_lado) + giro, "via": _arrastre_via})
	else:
		var dir_l := (pm - _arrastre_ini).normalized()
		var paso_l := maxf(8.0, paso_postes)
		var pasos_l := int(floor(dist_drag / paso_l))
		var g_l := Ciudad.giro_hacia(Ciudad.derecha_2d(dir_l)) + giro
		for k in range(pasos_l + 1):
			muestras.append({"p": _arrastre_ini + dir_l * (float(k) * paso_l), "giro": g_l, "via": -1})
		if pasos_l == 0 and dist_drag >= 3.0:
			muestras.append({"p": pm, "giro": g_l, "via": -1})
	var n_ok := 0
	var n_bad := 0
	var prev_p := Vector2.INF
	var validos_pos: Array[Dictionary] = []
	var sig_arr := "%s:%d" % [tm, muestras.size()]
	for ms: Dictionary in muestras:
		var pos_m: Vector2 = ms.p
		var err_c := ciudad.validar_mobiliario(pos_m, tm)
		var ok_c := err_c.is_empty()
		ms["valido"] = ok_c
		ms["error"] = err_c
		_arrastre_cands.append(ms)
		sig_arr += "|%d,%d,%d" % [roundi(pos_m.x * 2.0), roundi(pos_m.y * 2.0), 1 if ok_c else 0]
		if prev_p.is_finite():
			linea(g, prev_p, pos_m, 0.12)
		prev_p = pos_m
		_circulo_suave(g, pos_m, 0.85, 0.09)
		if ok_c:
			n_ok += 1
			validos_pos.append(ms)
		else:
			n_bad += 1
			linea(g, pos_m + Vector2(-0.7, -0.7), pos_m + Vector2(0.7, 0.7), 0.12)
			linea(g, pos_m + Vector2(-0.7, 0.7), pos_m + Vector2(0.7, -0.7), 0.12)
	if sig_arr != _arrastre_sig_prev:
		_arrastre_sig_prev = sig_arr
		for fn: Node3D in _fantasmas_arrastre:
			if is_instance_valid(fn):
				fn.free()
		_fantasmas_arrastre.clear()
		for vp: Dictionary in validos_pos:
			var pos_v: Vector2 = vp.p
			var cfg_arr := _cfg_mob_preview(tm)
			var pv_n := mobiliario.crear_preview(tm, cfg_arr)
			if pv_n:
				pv_n.position = Vector3(pos_v.x, ciudad.altura(pos_v), pos_v.y)
				pv_n.rotation.y = -float(vp.giro)
				grupo.add_child(pv_n)
				_fantasmas_arrastre.append(pv_n)
	tinta.albedo_color = Color("6bb695") if n_ok > 0 else Color("da7666")
	marcas.mesh = g.malla()
	marcas.show()
	detalle.text = "Arrastre postes: %d válidos · %d omitidos · paso %d m (suelta para colocar)" % [n_ok, n_bad, int(paso_postes)]

func _confirmar_arrastre_postes() -> int:
	var tm := extra_clave.trim_prefix("mob_")
	var colocados: Array[Dictionary] = []
	_omitir_refresco_capas = true
	for ms: Dictionary in _arrastre_cands:
		if not bool(ms.get("valido", false)):
			continue
		var res_p := ciudad.colocar_mobiliario(tm, ms.p as Vector2, float(ms.giro), int(ms.via), true)
		if not res_p.is_empty():
			_aplicar_meta_d3(res_p, tm)
			colocados.append({"clase": "mobiliario", "id": int(res_p.id), "id_actual": int(res_p.id), "datos": res_p.duplicate(true)})
	_omitir_refresco_capas = false
	_limpiar_arrastre_postes()
	if not colocados.is_empty():
		_registrar_hist_extra("alta", colocados)
		refrescar_capas_urbanas()
		juego.menu.cambios = true
		resultado = "Fila colocada: %d %s (Ctrl+Z deshacer)" % [colocados.size(), str(NOMBRES_EXTRA.get(extra_clave, tm))]
		mostrar_hasta = Time.get_ticks_msec() + 2800
		detalle.text = resultado
	return colocados.size()

func _colocar_poste_unico(p_pos: Vector2, g_pos: float, v_pos: int) -> void:
	var tm := extra_clave.trim_prefix("mob_")
	var res_p := ciudad.colocar_mobiliario(tm, p_pos, g_pos, v_pos, true)
	if not res_p.is_empty():
		_aplicar_meta_d3(res_p, tm)
		mobiliario.forzar_reconstruccion()
		mobiliario.reconstruir(ciudad)
		_registrar_hist_extra("alta", [{"clase": "mobiliario", "id": int(res_p.id), "id_actual": int(res_p.id), "datos": res_p.duplicate(true)}])
		juego.menu.cambios = true
		resultado = "Colocado: %s" % _etiqueta_mobiliario(res_p)
		mostrar_hasta = Time.get_ticks_msec() + 2200
		detalle.text = resultado

func _modelo_d3_actual(tm: String) -> String:
	var pedido := str(modelo_d3_sel.get(tm, ""))
	return mobiliario.resolver_modelo_d3(tm, pedido)

func _cfg_mob_preview(tm: String) -> Dictionary:
	if tm == "arbol_urbano":
		return {"especie": arbol_especie, "copa": arbol_copa, "edad": arbol_edad, "tamano": arbol_tamano, "semilla": arbol_semilla}
	var id_d3 := _modelo_d3_actual(tm)
	return {"modelo_d3": id_d3} if not id_d3.is_empty() else {}

func _aplicar_meta_d3(res_m: Dictionary, tm: String) -> void:
	var id_d3 := _modelo_d3_actual(tm)
	if not id_d3.is_empty():
		res_m["modelo_d3"] = id_d3
		var alt := mobiliario.altura_anclaje_d3(id_d3)
		if alt > 0.0 and tm in ["poste_electrico", "farol"]:
			res_m["altura_anclaje"] = alt

func _poblar_controles_variante_d3(tm: String) -> void:
	var vs: Array = mobiliario.variantes_d3(tm)
	if vs.size() <= 1:
		return
	var act := _modelo_d3_actual(tm)
	var idx := maxi(0, vs.find(act))
	var b_var := boton(subbarra, "Var %d/%d: %s" % [idx + 1, vs.size(), mobiliario.nombre_variante_d3(act)], func() -> void:
		var sig := (maxi(0, vs.find(_modelo_d3_actual(tm))) + 1) % vs.size()
		modelo_d3_sel[tm] = str(vs[sig])
		cursor = Vector2.INF
		elegir(URBANO))
	b_var.custom_minimum_size.y = 32
	b_var.add_theme_font_size_override("font_size", 13)

func _poblar_controles_arbol() -> void:
	var b_esp := boton(subbarra, "Especie: " + Vivero.nombre_especie(arbol_especie), func() -> void:
		var idx := (Vivero.ESPECIES_ORDEN.find(arbol_especie) + 1) % Vivero.ESPECIES_ORDEN.size()
		arbol_especie = Vivero.ESPECIES_ORDEN[idx]
		cursor = Vector2.INF
		elegir(URBANO))
	b_esp.custom_minimum_size.y = 32
	b_esp.add_theme_font_size_override("font_size", 13)
	var b_cop := boton(subbarra, "Copa: " + arbol_copa, func() -> void:
		var idx := (Vivero.COPAS_ORDEN.find(arbol_copa) + 1) % Vivero.COPAS_ORDEN.size()
		arbol_copa = Vivero.COPAS_ORDEN[idx]
		cursor = Vector2.INF
		elegir(URBANO))
	b_cop.custom_minimum_size.y = 32
	b_cop.add_theme_font_size_override("font_size", 13)
	var b_ed := boton(subbarra, "Edad: " + arbol_edad, func() -> void:
		var idx := (Vivero.EDADES_ORDEN.find(arbol_edad) + 1) % Vivero.EDADES_ORDEN.size()
		arbol_edad = Vivero.EDADES_ORDEN[idx]
		cursor = Vector2.INF
		elegir(URBANO))
	b_ed.custom_minimum_size.y = 32
	b_ed.add_theme_font_size_override("font_size", 13)
	var b_tam := boton(subbarra, "Tam: %.2f×" % arbol_tamano, func() -> void:
		var opts: Array[float] = [0.75, 1.0, 1.25]
		var idx := 0
		for oi in opts.size():
			if is_equal_approx(arbol_tamano, opts[oi]):
				idx = (oi + 1) % opts.size()
		arbol_tamano = opts[idx]
		cursor = Vector2.INF
		elegir(URBANO))
	b_tam.custom_minimum_size.y = 32
	b_tam.add_theme_font_size_override("font_size", 13)
	var b_sem := boton(subbarra, "Sem #%d" % arbol_semilla, func() -> void:
		arbol_semilla = (arbol_semilla % 9) + 1
		cursor = Vector2.INF
		elegir(URBANO))
	b_sem.custom_minimum_size.y = 32
	b_sem.add_theme_font_size_override("font_size", 13)

func _elegir_extra(clave: String, refrescar_ui := true) -> void:
	var cambio_tipo := clave != extra_clave and modo == URBANO and (clave.begins_with("mob_") or extra_clave.begins_with("mob_"))
	limpiar()
	extra_clave = clave
	if refrescar_ui and modo == URBANO and cambio_tipo:
		elegir(URBANO)
		return
	if clave.begins_with("ctrl_"):
		detalle.text = "%s · haz clic sobre una intersección"%str(NOMBRES_EXTRA.get(clave,clave))
	elif clave.begins_with("sig_"):
		detalle.text = "%s · haz clic junto a una vía · R / Mayús+R girar ±15°"%str(NOMBRES_EXTRA.get(clave,clave))
	elif clave.begins_with("pav_"):
		detalle.text = "Pavimento %s · %s %d m · clic o arrastra sobre el suelo"%[str(NOMBRES_EXTRA.get(clave,clave)), forma_suelo, int(round(radio_suelo * 2.0))]
	elif clave == "mob_arbol_urbano":
		detalle.text = "Árbol %s · %s · %s · %.2f× · Sem #%d · R / Mayús+R girar ±15°"%[Vivero.nombre_especie(arbol_especie), arbol_copa, arbol_edad, arbol_tamano, arbol_semilla]
	else:
		detalle.text = "%s · haz clic en vereda/plaza · R / Mayús+R girar ±15°"%str(NOMBRES_EXTRA.get(clave,clave))
	indicar()

func modelo(codigo: String) -> void:
	limpiar()
	tipo = codigo
	if ciudad.MODELOS.has(codigo):
		detalle.text = "%s   ·   %d m²   ·   R / Mayús+R girar ±15°   ·   G para ajuste"%[ciudad.CLASES[codigo],ciudad.AREAS[codigo]]
	indicar()

func dimension(m: int) -> void:
	limpiar()
	ancho = m
	indicar()

func vial(nombre: String,activa: bool) -> void:
	limpiar()
	curva = activa
	_superficie(nombre)

func actualizar_reticula() -> void:
	var activo: bool = juego.gestor_herramientas.herramienta_activa() == GestorConstruccion.VIAL
	juego.terreno.material.set_shader_parameter("reticula", reticula and is_visible_in_tree() and activo and modo in [1,2,3,4,5])

func alternar() -> void:
	ajuste = not ajuste
	herramientas.auxiliar.get_child(2).set_pressed_no_signal(ajuste)
	cursor = Vector2.INF

func cuadricula() -> void:
	reticula = not reticula
	actualizar_reticula()
	cursor = Vector2.INF

func distribuir(casas: bool) -> void:
	if ciudad.vias.has(seleccion):
		var tipos: Array = ciudad.CatEdif.VIVIENDAS
		var n := Barrio.ocupar(ciudad,seleccion,tipos) if casas else 0
		if n==0:
			n = Barrio.repartir(ciudad,seleccion,tipos if casas else ["Solar"])
		resultado = ("%d viviendas en obra" if casas else "%d parcelas nuevas")%n
		mostrar_hasta = Time.get_ticks_msec()+2500
		detalle.text = resultado
	else:
		detalle.text = "Selecciona una vía con 1 y vuelve a Parcelas"

func terminar() -> void:
	var o: Dictionary = ciudad.objetos.get(seleccion,{})
	if o.get("clase")=="obra":
		o.tiempo = ciudad.duracion
		ciudad.actualizar(o)

var aviso_vial_hasta := 0

func via_ocupada(id: int) -> bool:
	if juego.trafico.desvio.ocupada(id):
		aviso_vial_hasta = Time.get_ticks_msec()+3000
		return true
	return false

func _etiqueta_mobiliario(m: Dictionary) -> String:
	var tm := str(m.get("tipo", ""))
	if tm == "arbol_urbano":
		var esp_k := str(m.get("especie", "quillay"))
		return "Árbol (%s) #%d" % [Vivero.nombre_especie(esp_k), int(m.get("id", 0))]
	var id_d3 := str(m.get("modelo_d3", ""))
	if not id_d3.is_empty() and id_d3 != "clasico":
		return "%s #%d" % [mobiliario.nombre_variante_d3(id_d3), int(m.get("id", 0))]
	return "%s #%d" % [str(NOMBRES_EXTRA.get("mob_" + tm, tm)), int(m.get("id", 0))]

func _buscar_entidad_en(p: Vector2) -> Dictionary:
	if ciudad.has_method("seleccionar_entidad"):
		return ciudad.seleccionar_entidad(p)
	# Prioridad 0: subestaciones locales P11 (adaptador).
	for se: Dictionary in _subestaciones_locales:
		if (se.p as Vector2).distance_to(p) <= 6.5:
			return {"clase": "subestacion_local", "id": int(se.id), "p": se.p, "giro": float(se.get("giro", 0.0)), "tam": Vector2(12, 10), "etiqueta": "Subestación P11 #%d" % int(se.id)}
	# Prioridad 1: mobiliario urbano (incluyendo elementos dentro de plazas abiertas P06/P07/P10).
	var mejor_d := 1.45
	var mejor_m: Dictionary = {}
	for m: Dictionary in ciudad.mobiliario.values():
		var dm := p.distance_to(m.p as Vector2)
		if dm < mejor_d:
			mejor_d = dm
			mejor_m = m
	if not mejor_m.is_empty():
		return {"clase": "mobiliario", "id": int(mejor_m.id), "p": mejor_m.p, "giro": float(mejor_m.get("giro", 0.0)), "tam": Vector2(1.4, 1.4), "etiqueta": _etiqueta_mobiliario(mejor_m), "datos": mejor_m.duplicate(true)}
	# Prioridad 2: señales CONASET y resaltos (área orientada completa para resaltos).
	mejor_d = 1.55
	var mejor_s: Dictionary = {}
	for s: Dictionary in ciudad.senales.values():
		var ts := str(s.get("tipo", ""))
		if ts == "resalto":
			var v_r: Dictionary = ciudad.vias.get(int(s.get("via", -1)), {})
			var half_w := (float(v_r.calzada) * 0.5) if not v_r.is_empty() else 3.1
			var loc_s := (p - (s.p as Vector2)).rotated(-float(s.get("giro", 0.0)))
			if absf(loc_s.x) <= half_w + 0.35 and absf(loc_s.y) <= 1.25:
				var dr := absf(loc_s.y) * 0.5
				if dr < mejor_d:
					mejor_d = dr
					mejor_s = s
		else:
			var ds := p.distance_to(s.p as Vector2)
			if ds < mejor_d:
				mejor_d = ds
				mejor_s = s
	if not mejor_s.is_empty():
		return {"clase": "senal", "id": int(mejor_s.id), "p": mejor_s.p, "giro": float(mejor_s.get("giro", 0.0)), "tam": Vector2(6.2, 1.8) if str(mejor_s.tipo) == "resalto" else Vector2(1.0, 1.0), "etiqueta": "Señal %s #%d" % [str(mejor_s.tipo), int(mejor_s.id)], "datos": mejor_s.duplicate(true)}
	# Prioridad 3: controles de cruce.
	var bd_k := 3.0
	var mejor_k := Vector2i.ZERO
	var hallado_k := false
	for k: Vector2i in ciudad.controles_cruce:
		var dk := p.distance_to(Vector2(k.x, k.y))
		if dk < bd_k:
			bd_k = dk
			mejor_k = k
			hallado_k = true
	if hallado_k:
		var cfg_k: Dictionary = ciudad.controles_cruce[mejor_k]
		return {"clase": "control", "id": mejor_k, "p": Vector2(mejor_k.x, mejor_k.y), "giro": 0.0, "tam": Vector2(2.6, 2.6), "etiqueta": "Control %s %s" % [str(cfg_k.get("tipo", "")).to_upper(), str(mejor_k)], "datos": cfg_k.duplicate(true)}
	# Prioridad 4: obras, solares y vías (nota: las vías NO tienen clave "p").
	var id_obj := ciudad.seleccionar(p)
	if id_obj == 0:
		return {"clase": "via", "id": 0, "p": p, "giro": 0.0, "tam": Vector2.ZERO, "etiqueta": "Circuito rural principal"}
	if id_obj > 0 and ciudad.objetos.has(id_obj):
		var o: Dictionary = ciudad.objetos[id_obj]
		var cl := str(o.get("clase", "obra"))
		var pos_o: Vector2 = p if cl == "via" else (o.get("p", p) as Vector2)
		var etq := ("Vía #%d" % id_obj) if cl == "via" else ("%s #%d" % [str(NOMBRES_CORTOS_CASAS.get(str(o.get("tipo", "")), o.get("tipo", "Obra"))), id_obj])
		return {"clase": cl, "id": id_obj, "p": pos_o, "giro": float(o.get("giro", 0.0)), "tam": o.get("tam", Vector2(4, 4)), "etiqueta": etq}
	return {}

func _validar_eliminacion_entidad(ent: Dictionary) -> String:
	if ent.is_empty():
		return "Nada seleccionado"
	if ciudad.has_method("validar_eliminacion"):
		return ciudad.validar_eliminacion(ent)
	var cl := str(ent.get("clase", ""))
	if cl == "via":
		var id_v := int(ent.get("id", -1))
		if id_v == 0:
			return "Circuito rural protegido"
		if id_v > 0 and ciudad.vias.has(id_v) and juego.trafico.desvio.ocupada(id_v):
			return "Hay un vehículo circulando por esta vía"
	return ""

func _registrar_hist_extra(accion: String, items: Array) -> void:
	_hist_seq += 1
	_hist_extra_undo.append({
		"accion": accion,
		"items": items.duplicate(true),
		"seq": _hist_seq,
		"ciudad_len": ciudad.historial.size(),
		"ciudad_rev": ciudad.revision,
	})
	_hist_extra_redo.clear()
	if _hist_extra_undo.size() > 30:
		_hist_extra_undo.pop_front()

func _aplicar_op_extra(op: Dictionary, invertir: bool) -> bool:
	var es_alta := (str(op.accion) == "alta") != invertir
	var items: Array = op.get("items", [])
	var cambio := false
	for it: Dictionary in items:
		var cl := str(it.get("clase", ""))
		var datos: Dictionary = it.get("datos", {})
		if cl == "mobiliario":
			if es_alta:
				var m_new := ciudad.colocar_mobiliario(str(datos.tipo), datos.p, float(datos.get("giro", 0.0)), int(datos.get("via", -1)), false)
				if not m_new.is_empty():
					for k_opt: String in ["especie", "tamano", "copa", "edad", "semilla", "modelo_d3", "altura_anclaje"]:
						if datos.has(k_opt):
							m_new[k_opt] = datos[k_opt]
					it["id_actual"] = int(m_new.id)
					cambio = true
			else:
				var id_rm := int(it.get("id_actual", it.get("id", -1)))
				if ciudad.quitar_mobiliario(id_rm):
					cambio = true
		elif cl == "senal":
			if es_alta:
				var s_new := ciudad.colocar_senal(str(datos.tipo), datos.p, float(datos.get("giro", 0.0)), int(datos.get("via", -1)), int(datos.get("valor", 30)))
				if not s_new.is_empty():
					if datos.has("texto"):
						s_new["texto"] = datos["texto"]
					it["id_actual"] = int(s_new.id)
					cambio = true
			else:
				var id_rs := int(it.get("id_actual", it.get("id", -1)))
				if ciudad.quitar_senal(id_rs):
					cambio = true
		elif cl == "control":
			var nodo_c: Vector2i = it.id
			var estado_obj: Dictionary = it.get("datos_despues", datos) if es_alta else it.get("datos_antes", {})
			if estado_obj.is_empty() or str(estado_obj.get("tipo", "ninguno")) == "ninguno":
				ciudad.quitar_control_cruce(nodo_c)
			else:
				ciudad.configurar_cruce(nodo_c, estado_obj)
			cambio = true
		elif cl == "cable":
			var a_c := int(it.get("a_id", -1))
			var b_c := int(it.get("b_id", -1))
			var cid_c := int(it.get("id_actual", it.get("id", -1)))
			if es_alta:
				var rc := red_electrica.conectar(a_c, b_c, false, _obstaculos_electricos(), ciudad.altura)
				if not rc.has("error"):
					it["id_actual"] = int(rc.id)
					red_electrica_vis.actualizar()
					cambio = true
			else:
				if cid_c <= 0 or not red_electrica.cables.has(cid_c):
					for ck_v: Variant in red_electrica.cables:
						var cbd: Dictionary = red_electrica.cables[ck_v]
						if (int(cbd.a_id) == a_c and int(cbd.b_id) == b_c) or (int(cbd.a_id) == b_c and int(cbd.b_id) == a_c):
							cid_c = int(ck_v)
							break
				if red_electrica.desconectar(cid_c, true):
					red_electrica_vis.actualizar()
					cambio = true
		elif cl == "pintura":
			var trs_p: Array = it.get("trazos", [])
			var arb_p: Array = it.get("arboles", [])
			var cel_p: Array = it.get("celdas", [])
			var pav_antes: Dictionary = it.get("pav_antes", {})
			var pav_desp: Dictionary = it.get("pav_desp", {})
			if invertir:
				# Restaurar celdas legacy previas, quitar despeje y restaurar árboles eliminados por esta pincelada.
				for kv_a: Variant in pav_antes:
					var val_a := str(pav_antes[kv_a])
					if val_a.is_empty():
						ciudad.pavimentos.erase(kv_a)
					else:
						ciudad.pavimentos[kv_a] = val_a
				for pt_a: Vector2 in arb_p:
					ciudad.talados.erase(pt_a)
				if juego.bosque.has_method("aplicar_despeje"):
					juego.bosque.aplicar_despeje(cel_p, true)
				if not arb_p.is_empty():
					juego.bosque.actualizar_tala(arb_p)
				for ti in range(trs_p.size()):
					if not trazos_suelo.is_empty():
						trazos_suelo.pop_back()
				if juego.terreno.has_method("reconstruir_trazos"):
					juego.terreno.reconstruir_trazos(ciudad.pavimentos, trazos_suelo)
			else:
				for kv_d: Variant in pav_desp:
					var val_d := str(pav_desp[kv_d])
					if val_d.is_empty():
						ciudad.pavimentos.erase(kv_d)
					else:
						ciudad.pavimentos[kv_d] = val_d
				for pt_d: Vector2 in arb_p:
					ciudad.talados[pt_d] = true
				if juego.bosque.has_method("aplicar_despeje"):
					juego.bosque.aplicar_despeje(cel_p, false)
				if not arb_p.is_empty():
					juego.bosque.actualizar_tala(arb_p)
				for tr_d: Dictionary in trs_p:
					trazos_suelo.append(tr_d.duplicate(true))
					if juego.terreno.has_method("aplicar_trazo_pavimento"):
						juego.terreno.aplicar_trazo_pavimento(tr_d, false)
				if juego.terreno.has_method("subir_pav_si_sucio"):
					juego.terreno.subir_pav_si_sucio()
			ciudad.revision += 1
			_sincronizar_rev_capas_sin_reconstruir()
			_sig_pav_capas = _firma_pav_capas()
			juego.bosque.actualizar_pavimentos(ciudad.pavimentos)
			cambio = true
	if cambio:
		mobiliario.forzar_reconstruccion()
		senaletica.limpiar()
		demarcaciones.limpiar()
		refrescar_capas_urbanas()
		juego.menu.cambios = true
	return cambio

func _dibujar_resaltado_entidad(g: Geo, ent: Dictionary) -> void:
	if ent.is_empty():
		return
	var cl := str(ent.get("clase", ""))
	if cl == "via":
		var id_v := int(ent.get("id", -1))
		if ciudad.vias.has(id_v):
			dibujar_via(g, ciudad.vias[id_v])
			return
	if cl == "subestacion_local":
		for se: Dictionary in _subestaciones_locales:
			if int(se.id) == int(ent.get("id", -1)):
				contorno(g, se)
				return
	if cl in ["obra", "solar"]:
		var id_o := int(ent.get("id", -1))
		if ciudad.objetos.has(id_o):
			contorno(g, ciudad.objetos[id_o])
			return
	var pe: Vector2 = ent.get("p", Vector2.ZERO)
	var rad := 1.8 if cl == "control" else 1.25
	_circulo_suave(g, pe, rad, 0.11)

func _ejecutar_borrado_entidad(ent: Dictionary, confirmado := false) -> bool:
	var err := _validar_eliminacion_entidad(ent)
	if not err.is_empty():
		resultado = err
		mostrar_hasta = Time.get_ticks_msec() + 3000
		detalle.text = err
		return false
	var cl := str(ent.get("clase", ""))
	var etq := str(ent.get("etiqueta", cl))
	if cl in ["obra", "via"] and not confirmado:
		if _pendiente_confirmar_borrado.get("clase", "") == cl and _pendiente_confirmar_borrado.get("id", -999) == ent.get("id", -998):
			confirmado = true
		else:
			_pendiente_confirmar_borrado = ent.duplicate(true)
			resultado = "Pulsa de nuevo o Confirmar borrado para eliminar %s (Esc cancela)" % etq
			mostrar_hasta = Time.get_ticks_msec() + 4500
			detalle.text = resultado
			if modo == 0:
				elegir(0)
			return false
	_pendiente_confirmar_borrado.clear()
	if ciudad.has_method("eliminar_entidad"):
		if not ciudad.eliminar_entidad(ent):
			return false
		sel_entidad.clear()
		seleccion = -1
		resultado = "Eliminado: " + etq
		mostrar_hasta = Time.get_ticks_msec() + 2500
		detalle.text = resultado
		return true
	if cl == "subestacion_local":
		if _quitar_subestacion_local(int(ent.get("id", -1))):
			sel_entidad.clear()
			seleccion = -1
			resultado = "Eliminado: " + etq
			mostrar_hasta = Time.get_ticks_msec() + 2500
			detalle.text = resultado
			if modo == 0:
				elegir(0)
			return true
		return false
	if cl in ["obra", "solar", "via"]:
		var id_b := int(ent.get("id", -1))
		if via_ocupada(id_b):
			return false
		aviso_vial_hasta = 0
		ciudad.demoler(id_b)
		_hist_extra_redo.clear()
		sel_entidad.clear()
		seleccion = -1
		resultado = "Eliminado: " + etq
		mostrar_hasta = Time.get_ticks_msec() + 2500
		limpiar()
		if modo == 0:
			elegir(0)
		return true
	var snap := ent.duplicate(true)
	snap["id_actual"] = ent.get("id")
	var ok := false
	if cl == "mobiliario":
		ok = ciudad.quitar_mobiliario(int(ent.id))
	elif cl == "senal":
		ok = ciudad.quitar_senal(int(ent.id))
	elif cl == "control":
		ciudad.quitar_control_cruce(ent.id)
		ok = true
	if ok:
		_registrar_hist_extra("baja", [snap])
		sel_entidad.clear()
		seleccion = -1
		juego.menu.cambios = true
		resultado = "Eliminado: %s (Ctrl+Z deshacer)" % etq
		mostrar_hasta = Time.get_ticks_msec() + 2800
		detalle.text = resultado
		if modo == 0:
			elegir(0)
	return ok

func borrar() -> void:
	if not sel_entidad.is_empty():
		_ejecutar_borrado_entidad(sel_entidad, true)
		return
	if seleccion > 0 and ciudad.vias.has(seleccion):
		var ent_v := {"clase": "via", "id": seleccion, "p": Vector2.ZERO, "etiqueta": "Vía #%d" % seleccion}
		_ejecutar_borrado_entidad(ent_v, true)
		return
	if seleccion > 0 and ciudad.objetos.has(seleccion):
		var obj_s: Dictionary = ciudad.objetos[seleccion]
		if obj_s.has("p"):
			var ent := _buscar_entidad_en(obj_s.p as Vector2)
			if not ent.is_empty():
				_ejecutar_borrado_entidad(ent, true)
				return
	if via_ocupada(seleccion):
		return
	aviso_vial_hasta = 0
	ciudad.demoler(seleccion)
	seleccion = -1
	limpiar()

func historia(rehacer: bool) -> void:
	var pila_ext: Array[Dictionary] = _hist_extra_redo if rehacer else _hist_extra_undo
	if not pila_ext.is_empty():
		var len_tope := int(pila_ext.back().get("ciudad_len", -1))
		if len_tope == ciudad.historial.size():
			var op_ext: Dictionary = pila_ext.pop_back()
			if _aplicar_op_extra(op_ext, not rehacer):
				var dest: Array[Dictionary] = _hist_extra_undo if rehacer else _hist_extra_redo
				dest.append(op_ext)
				resultado = ("Rehecho: " if rehacer else "Deshecho: ") + str(op_ext.accion)
				mostrar_hasta = Time.get_ticks_msec() + 2200
				detalle.text = resultado
				return
			return
	var pila: Array = ciudad.futuros if rehacer else ciudad.historial
	if not pila.is_empty():
		var paso: Array = pila.back()
		var elimina: bool = bool(paso[1]) != rehacer
		if paso.size()==3 and juego.trafico.desvio.ocupada(paso[0].id):
			resultado = Ciudad.OCUPADA
			mostrar_hasta = Time.get_ticks_msec()+3000
			return
		if elimina and via_ocupada(paso[0].id):
			return
	aviso_vial_hasta = 0
	limpiar()
	ciudad.revertir(rehacer)
	if ciudad.rechazo:
		resultado = ciudad.rechazo
		mostrar_hasta = Time.get_ticks_msec()+3000
		return
	if not ciudad.objetos.has(seleccion):
		seleccion = -1
	if conversion or modo==0:
		elegir(0)

func entrada(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_B:
		abrir()
		return true
	if not is_visible_in_tree():
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_V and juego.urbano:
			guias.visible = not guias.visible
			red()
		elif e.keycode>=KEY_1 and e.keycode<=KEY_9:
			elegir(e.keycode-KEY_1)
		elif e.keycode==KEY_0:
			elegir(URBANO)
		elif e.keycode==KEY_P:
			elegir(SUELO)
		elif e.is_action_pressed("invertir_via") and modo==1:
			invertir()
		elif e.keycode==KEY_G:
			alternar()
		elif e.keycode==KEY_M:
			cuadricula()
		elif e.keycode==KEY_R and modo in [2,3,4,5,TRAFICO,URBANO,SUELO]:
			var delta_r := deg_to_rad(-15.0 if e.shift_pressed else 15.0)
			if modo == SUELO:
				giro_suelo += delta_r
			else:
				giro += delta_r
			cursor = Vector2.INF
		elif e.keycode==KEY_ENTER and modo==SUELO and forma_suelo=="poligono" and poli_suelo.size()>=3:
			_cerrar_poligono_suelo()
			return true
		elif e.keycode==KEY_DELETE and not conversion:
			borrar()
		elif e.ctrl_pressed and e.keycode in [KEY_Z,KEY_Y]:
			historia(e.keycode==KEY_Y)
		elif e.keycode==KEY_ESCAPE:
			cancelar()
		else:
			return false
		return true
	if e is InputEventMouseButton:
		if not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			if pintando_suelo:
				pintando_suelo = false
				_volcar_trazos_legacy()
			if _arrastre_postes:
				if not _arrastre_cands.is_empty():
					_confirmar_arrastre_postes()
				else:
					var p_up := _arrastre_ini
					var g_up := _arrastre_giro_ini
					var v_up := _arrastre_via
					_limpiar_arrastre_postes()
					if p_up.is_finite():
						_colocar_poste_unico(p_up, g_up, v_up)
				return true
			return false
		if e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
			pintando_suelo = false
			_volcar_trazos_legacy()
			_limpiar_arrastre_postes()
			cancelar()
			return true
		if e.pressed and e.button_index==MOUSE_BUTTON_LEFT and not e.double_click and not e.is_echo():
			if modo == 0 and juego._seleccionar(e.position):
				sel_entidad = {}
				seleccion = -1
				vereda_editando = false
				vereda_tmp_cfg.clear()
				prolongacion = Vector2.INF
				_pendiente_confirmar_borrado.clear()
				elegir(0)
				return true
			var p := punto(e.position)
			if p.is_finite():
				if modo == 0 and integrador_arq != null and integrador_arq.intentar_seleccionar_en_mundo(p):
					return true
				if modo==SUELO:
					pintando_suelo = true
					_ultimo_pintado_p = Vector2.INF
				elif modo==URBANO and (_modo_cable == "conectar" or conectar_cable_activo):
					var nid_hit := _nodo_electrico_cerca(p)
					if nid_hit < 0:
						detalle.text = "Acerca el clic a un poste o subestación (< 4,5 m)"
					elif _nodo_cable_a < 0:
						_nodo_cable_a = nid_hit
						detalle.text = "Origen #%d · mueve hacia otro poste/subestación y haz clic" % nid_hit
					else:
						var res_c := red_electrica.conectar(_nodo_cable_a, nid_hit, false, _obstaculos_electricos(), ciudad.altura)
						if res_c.has("error"):
							resultado = "Cable rechazado: " + str(res_c.error)
						else:
							_registrar_hist_extra("alta", [{"clase": "cable", "id": int(res_c.id), "id_actual": int(res_c.id), "a_id": _nodo_cable_a, "b_id": nid_hit}])
							red_electrica_vis.actualizar()
							resultado = "Cable conectado (#%d ↔ #%d · Ctrl+Z deshacer)" % [_nodo_cable_a, nid_hit]
						_nodo_cable_a = -1
						_preview_cable_mesh.hide()
						mostrar_hasta = Time.get_ticks_msec() + 3000
						detalle.text = resultado
					return true
				elif modo==URBANO and _modo_cable == "desconectar":
					var cid_hit := red_electrica.buscar_cable_cerca(p, 2.8)
					if cid_hit < 0:
						detalle.text = "Acerca el clic a un cable para desconectarlo"
					else:
						var cb_rm: Dictionary = red_electrica.cables[cid_hit].duplicate(true)
						if red_electrica.desconectar(cid_hit, true):
							_registrar_hist_extra("baja", [{"clase": "cable", "id": cid_hit, "id_actual": cid_hit, "a_id": int(cb_rm.a_id), "b_id": int(cb_rm.b_id)}])
							red_electrica_vis.actualizar()
							resultado = "Cable #%d desconectado (sin autoreconexión · Ctrl+Z deshacer)" % cid_hit
							mostrar_hasta = Time.get_ticks_msec() + 3000
							detalle.text = resultado
						_cable_hover_id = -1
						_preview_cable_mesh.hide()
					return true
				elif modo==URBANO and extra_clave in ["mob_farol", "mob_poste_electrico"]:
					prever(p)
					_arrastre_postes = true
					_arrastre_ini = extra_pos if extra_pos.is_finite() else p
					_arrastre_giro_ini = extra_giro
					_arrastre_via = extra_via
					_arrastre_cands.clear()
					_arrastre_sig_prev = ""
					if _arrastre_via > 0 and ciudad.vias.has(_arrastre_via):
						var rf_i := ciudad.cerca(_arrastre_ini)
						_arrastre_s_ini = float(rf_i.s)
						var v_i: Dictionary = ciudad.vias[_arrastre_via]
						var dir_i: Vector2 = (v_i.curva.sample_baked(minf(v_i.largo, _arrastre_s_ini + 0.6)) - v_i.curva.sample_baked(maxf(0.0, _arrastre_s_ini - 0.6))).normalized()
						_arrastre_lado = 1.0 if (_arrastre_ini - rf_i.p).dot(Ciudad.derecha_2d(dir_i)) >= 0.0 else -1.0
					return true
				confirmar(p)
				return modo != 0 or not sel_entidad.is_empty()
			return false
	if e is InputEventMouseMotion and _arrastre_postes:
		var pm_p := punto(e.position)
		if pm_p.is_finite():
			_actualizar_arrastre_postes(pm_p)
		return true
	if e is InputEventMouseMotion and pintando_suelo and modo==SUELO and forma_suelo in ["redondo","cuadrado"]:
		var pm := punto(e.position)
		if pm.is_finite() and (not _ultimo_pintado_p.is_finite() or _ultimo_pintado_p.distance_to(pm) >= maxf(0.65, radio_suelo * 0.28)):
			if _pintar_suelo_trazo(pm, true) > 0:
				juego.menu.cambios = true
		return true
	return false

func cancelar() -> void:
	if not _modo_cable.is_empty() or conectar_cable_activo:
		_modo_cable = ""
		conectar_cable_activo = false
		_nodo_cable_a = -1
		_cable_hover_id = -1
		_preview_cable_mesh.hide()
		resultado = "Modo cable cancelado"
		mostrar_hasta = Time.get_ticks_msec() + 1800
		if modo == URBANO:
			elegir(URBANO)
	elif vereda_editando:
		_cancelar_editor_veredas()
	elif not _pendiente_confirmar_borrado.is_empty():
		_pendiente_confirmar_borrado.clear()
		resultado = "Eliminación cancelada"
		mostrar_hasta = Time.get_ticks_msec() + 1800
		if modo == 0:
			elegir(0)
	elif inicio.is_finite():
		limpiar()
	elif modo:
		elegir(0)
	else:
		abrir()

func punto(pos: Vector2) -> Vector2:
	var impacto_terreno: Dictionary = juego.proyectar_cursor_construccion(pos)
	var suelo: Vector3 = impacto_terreno.posicion
	# Intersección analítica con el volumen de la obra para seleccionar también por el techo.
	if modo in [0,6]:
		var uv := ProyeccionTerreno.coordenadas_mundo(pos, juego.lienzo, juego.mundo)
		var camara: Camera3D = juego.mundo.get_camera_3d()
		if not uv.is_finite() or not is_instance_valid(camara):
			return Vector2.INF
		var a := camara.project_ray_origin(uv)
		var r := camara.project_ray_normal(uv)
		var distancia := a.distance_to(suelo) if impacto_terreno.valido else INF
		var elegida := Vector2.INF
		for o: Dictionary in ciudad.objetos.values():
			if o.clase!="obra" or o.etapa<2:
				continue
			var altura := .36 if o.etapa==2 else 3.1*float(ciudad.MODELOS[o.tipo][2])
			var inversa := Basis(Vector3.UP,o.giro)
			var origen := inversa*(a-Vector3(o.p.x,o.cota,o.p.y))
			var caja := AABB(Vector3(-o.tam.x*.5,0,-o.tam.y*.5),Vector3(o.tam.x,altura,o.tam.y))
			var impacto: Variant = caja.intersects_ray(origen,inversa*r)
			if impacto!=null and origen.distance_to(impacto)<distancia:
				distancia = origen.distance_to(impacto)
				elegida = o.p
		if elegida.is_finite():
			return elegida
	return Vector2(suelo.x, suelo.z) if impacto_terreno.valido else Vector2.INF

func confirmar(p: Vector2) -> void:
	if conversion:
		return
	if modo==TALA:
		limpiar()
		prever(p)
		elegidos = propuesta.get("puntos",[]).duplicate()
		if not elegidos.is_empty():
			inicio = p
			confirmar_tala.disabled = false
			detalle.text = "Selección de %d árboles · confirma la tala o pulsa Esc"%elegidos.size()
		return
	if modo==0 or modo==6:
		var ent := _buscar_entidad_en(p)
		if modo==6:
			if not ent.is_empty():
				_ejecutar_borrado_entidad(ent, false)
			else:
				_pendiente_confirmar_borrado.clear()
				var msg := ciudad.quitar_extra_cerca(p)
				if not msg.is_empty():
					juego.menu.cambios = true
					resultado = msg
					mostrar_hasta = Time.get_ticks_msec()+2500
					detalle.text = msg
		else:
			sel_entidad = ent
			_pendiente_confirmar_borrado.clear()
			prolongacion = Vector2.INF
			if str(ent.get("clase", "")) in ["obra", "solar", "via"]:
				seleccion = int(ent.get("id", -1))
				if str(ent.get("clase", "")) == "via" and ciudad.vias.has(seleccion):
					var v: Dictionary = ciudad.vias[seleccion]
					var a: Vector2 = v.curva.sample_baked(0)
					var b: Vector2 = v.curva.sample_baked(v.largo)
					prolongacion = a if p.distance_to(a)<p.distance_to(b) else b
			else:
				seleccion = -1
			elegir(0)
			if not sel_entidad.is_empty():
				detalle.text = "Seleccionado: %s · Supr eliminar · Esc volver"%str(sel_entidad.get("etiqueta", ""))
		return
	if modo==SUELO:
		var centro_p := p.round() if ajuste else p
		if forma_suelo == "poligono":
			if poli_suelo.size() >= 3 and p.distance_to(poli_suelo[0]) < 1.8:
				_cerrar_poligono_suelo()
			else:
				poli_suelo.append(centro_p)
				detalle.text = "Polígono: %d vértices · Clic en el origen o Intro para cerrar"%poli_suelo.size()
			return
		var n_p := _pintar_suelo_trazo(centro_p)
		if n_p > 0:
			juego.menu.cambios = true
			resultado = "Pavimento %s (%s): %d m²"%[tipo_suelo, forma_suelo, n_p]
			mostrar_hasta = Time.get_ticks_msec()+2000
			detalle.text = resultado
		return
	if modo in [TRAFICO,URBANO]:
		prever(p)
		if not extra_valido:
			return
		if extra_clave.begins_with("ctrl_"):
			var tc := extra_clave.trim_prefix("ctrl_")
			var antes_c: Dictionary = (ciudad.controles_cruce.get(extra_nodo, {}) as Dictionary).duplicate(true)
			var desp_c: Dictionary = {}
			if tc=="ninguno":
				ciudad.quitar_control_cruce(extra_nodo)
				resultado = "Control retirado del cruce %s"%str(extra_nodo)
			else:
				desp_c = {tipo=tc,ciclo=37.0}
				ciudad.configurar_cruce(extra_nodo, desp_c)
				resultado = "Cruce %s → %s"%[str(extra_nodo),tc.to_upper()]
			_registrar_hist_extra("alta", [{"clase": "control", "id": extra_nodo, "datos_antes": antes_c, "datos_despues": desp_c.duplicate(true), "datos": desp_c.duplicate(true)}])
			juego.menu.cambios = true
			mostrar_hasta = Time.get_ticks_msec()+2500
			detalle.text = resultado
		elif extra_clave.begins_with("sig_"):
			var raw := extra_clave.trim_prefix("sig_")
			var ts := raw
			var val := 30
			if raw.begins_with("vel_max_"):
				ts = "vel_max"
				val = int(raw.get_slice("_",2))
			var res := ciudad.colocar_senal(ts,extra_pos,extra_giro,extra_via,val)
			if not res.is_empty():
				_registrar_hist_extra("alta", [{"clase": "senal", "id": int(res.id), "id_actual": int(res.id), "datos": res.duplicate(true)}])
				juego.menu.cambios = true
				resultado = "Señal colocada: %s"%str(NOMBRES_EXTRA.get(extra_clave,ts))
				mostrar_hasta = Time.get_ticks_msec()+2500
				detalle.text = resultado
		else:
			var tm := extra_clave.trim_prefix("mob_")
			var res_m := ciudad.colocar_mobiliario(tm,extra_pos,extra_giro,extra_via,not extra_en_plaza)
			if not res_m.is_empty():
				if tm == "arbol_urbano":
					res_m["especie"] = arbol_especie
					res_m["tamano"] = arbol_tamano
					res_m["copa"] = arbol_copa
					res_m["edad"] = arbol_edad
					res_m["semilla"] = arbol_semilla
				else:
					_aplicar_meta_d3(res_m, tm)
				mobiliario.forzar_reconstruccion()
				mobiliario.reconstruir(ciudad)
				_registrar_hist_extra("alta", [{"clase": "mobiliario", "id": int(res_m.id), "id_actual": int(res_m.id), "datos": res_m.duplicate(true)}])
				juego.menu.cambios = true
				resultado = "Colocado%s: %s"%[" en plaza" if extra_en_plaza else "", _etiqueta_mobiliario(res_m)]
				mostrar_hasta = Time.get_ticks_msec()+2500
				detalle.text = resultado
		return
	cursor = Vector2.INF
	prever(p)
	if modo == 5 and tipo == "P11" and not Ciudad.MODELOS.has("P11"):
		if propuesta.get("error", "") == "":
			colocar_subestacion_local(propuesta.p, float(propuesta.giro), int(propuesta.via), propuesta)
			juego.menu.cambios = true
			resultado = "Subestación P11 colocada y nivelada (integración nativa pendiente en ciudad.gd)"
			mostrar_hasta = Time.get_ticks_msec() + 3500
			detalle.text = resultado
			limpiar()
		else:
			resultado = str(propuesta.error)
			mostrar_hasta = Time.get_ticks_msec() + 2500
		return
	if modo==1:
		if not inicio.is_finite():
			inicio = cursor
			return
		if curva and not control.is_finite():
			if inicio.distance_to(cursor)<.05:
				return
			control = cursor
			return
	if ciudad.confirmar(propuesta):
		_hist_extra_redo.clear()
		seleccion = propuesta.id
		limpiar()
		if modo in [3,4,5]:
			var previo := tipo
			var angulo := giro
			elegir(modo)
			modelo(previo)
			giro = angulo
		if modo==1:
			inicio = ciudad.vias[seleccion].curva.sample_baked(ciudad.vias[seleccion].largo)
			if ciudad.red.avisos.has(seleccion):
				resultado = ciudad.red.avisos[seleccion]
				mostrar_hasta = Time.get_ticks_msec()+2500
	elif modo==1 and propuesta.get("error",""):
		resultado = propuesta.error
		mostrar_hasta = Time.get_ticks_msec()+3000
		cursor = Vector2.INF

func _process(_dt: float) -> void:
	if not obras.regiones.is_empty():
		obras.refrescar()
		_refrescar_caminos_obras()
	if juego and juego.terreno and juego.terreno.has_method("subir_pav_si_sucio"):
		juego.terreno.subir_pav_si_sucio()
	var ahora_ms := Time.get_ticks_msec()
	if ciudad and juego and ahora_ms >= _luz_tick_ms:
		_luz_tick_ms = ahora_ms + 250
		if _luz_rev_cache != ciudad.revision:
			_luz_rev_cache = ciudad.revision
			mobiliario.sincronizar_luminarias_edificios(ciudad)
		actualizar_energia_visual()
		var hora_s: float = juego.reloj.hora() if juego.get("reloj") != null else 12.0
		var noche_raw: Variant = fabrica.material.get_shader_parameter("noche")
		var noche_v: float = float(noche_raw) if noche_raw != null else 0.0
		fabrica.material.set_shader_parameter("hora_solar", hora_s)
		if noche_v > 0.05 and juego.get("camara") != null:
			mobiliario.actualizar_iluminacion(true, juego.camara.foco, int(juego.calidad))
	if not is_visible_in_tree() or juego.menu.visible or juego.lab.visible:
		marcas.hide()
		fantasma.hide()
		cursor = Vector2.INF
		return
	var activa: StringName = juego.gestor_herramientas.herramienta_activa()
	if activa != GestorConstruccion.VIAL:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if _arrastre_postes:
			_limpiar_arrastre_postes()
		if pintando_suelo:
			pintando_suelo = false
			_volcar_trazos_legacy()
	resumen()
	herramientas.actualizar()
	if Time.get_ticks_msec()<mostrar_hasta:
		detalle.text = resultado
	if Time.get_ticks_msec() < aviso_vial_hasta:
		estado.text = "No se puede demoler. Hay un vehículo circulando por esta vía. Espera a que quede libre."
	if conversion:
		if Time.get_ticks_msec()>=revision_ocupacion:
			revision_ocupacion = Time.get_ticks_msec()+300
			if propuesta.error==Ciudad.OCUPADA and not juego.trafico.desvio.ocupada(seleccion):
				_prever_conversion()
		marcas.show()
		return
	if modo==TALA and inicio.is_finite():
		marcas.show()
		return
	if _arrastre_postes:
		return
	if automatico:
		return
	var p := punto(get_viewport().get_mouse_position())
	var bajo_cursor := get_viewport().gui_get_hovered_control()
	if not p.is_finite() or (bajo_cursor and bajo_cursor.mouse_filter == Control.MOUSE_FILTER_STOP):
		marcas.hide()
		fantasma.hide()
		if modo == 1:
			_ocultar_preview_vial()
		cursor = Vector2.INF
	elif modo!=0:
		prever(p)
	elif not sel_entidad.is_empty():
		var cl_sel := str(sel_entidad.get("clase", ""))
		var id_sel := str(sel_entidad.get("id", ""))
		var pend_b := 1 if not _pendiente_confirmar_borrado.is_empty() else 0
		var sk := "%s|%s|%d|%d" % [cl_sel, id_sel, ciudad.revision, pend_b]
		if sk != _sel_mesh_clave or not _sel_mesh_cache:
			_sel_mesh_clave = sk
			var g_sel := Geo.new()
			_dibujar_resaltado_entidad(g_sel, sel_entidad)
			_sel_mesh_cache = g_sel.malla()
			_sel_color_cache = Color("da7666") if pend_b == 1 else Color("e2b564")
		tinta.albedo_color = _sel_color_cache
		marcas.mesh = _sel_mesh_cache
		marcas.show()

func _alternar_vereda_via() -> void:
	if seleccion<=0 or not ciudad.vias.has(seleccion):
		return
	var v: Dictionary = ciudad.vias[seleccion]
	var cur: String = str(v.get("acera_cfg",Ciudad.acera_defecto(v.tipo,v.perfil)).get("lado","ambos"))
	var orden := ["ambos","derecha","izquierda","ninguno"]
	var sig: String = orden[(orden.find(cur)+1)%orden.size()]
	var cfg := Ciudad.TrazadoVial.acera(v)
	cfg.lado = sig
	cfg.ancho = float(cfg.ancho) if float(cfg.ancho) > 0.05 else vereda_ancho_def
	_aplicar_vereda_en_via(seleccion, cfg)


func _abrir_editor_veredas() -> void:
	if seleccion <= 0 or not ciudad.vias.has(seleccion):
		return
	if vereda_editando:
		_cancelar_editor_veredas()
		return
	var v: Dictionary = ciudad.vias[seleccion]
	var cfg_act: Dictionary = v.get("acera_cfg", Ciudad.acera_defecto(v.tipo, v.perfil))
	vereda_tmp_cfg = {
		"lado": str(cfg_act.get("lado", "ambos")),
		"ancho": float(cfg_act.get("ancho", Ciudad.ACERA)) if float(cfg_act.get("ancho", Ciudad.ACERA)) > 0.05 else 1.5,
		"franja_verde": bool(cfg_act.get("franja_verde", false)),
		"material": str(cfg_act.get("material", vereda_mat_def)),
	}
	vereda_editando = true
	elegir(0)

func _cancelar_editor_veredas() -> void:
	vereda_editando = false
	vereda_tmp_cfg.clear()
	_preview_vereda_mesh.hide()
	if modo == 0:
		elegir(0)

func _restaurar_veredas_preview() -> void:
	if not _preview_vereda_mesh.is_visible_in_tree():
		veredas.restaurar_preview()


func _actualizar_preview_vereda() -> void:
	if not vereda_editando or seleccion <= 0 or not ciudad.vias.has(seleccion):
		_preview_vereda_mesh.hide()
		return
	var via: Dictionary = ciudad.vias[seleccion]
	if Ciudad.TrazadoVial.validar(via, vereda_tmp_cfg):
		_preview_vereda_mesh.hide()
		return
	var m_pv := veredas.presentar_preview(ciudad, via, vereda_tmp_cfg, {}, Callable(), _preview_vereda_mesh)
	if m_pv:
		_preview_vereda_mesh.mesh = m_pv
		_preview_vereda_mesh.show()
	else:
		# Una previsualización vacía también sustituye la vereda existente.
		_preview_vereda_mesh.mesh = null
		_preview_vereda_mesh.show()

func _aplicar_vereda_en_via(vid: int, cfg: Dictionary, mostrar_aviso := true) -> bool:
	if vid <= 0 or not ciudad.vias.has(vid):
		return false
	var via: Dictionary = ciudad.vias[vid]
	var error_vial := Ciudad.TrazadoVial.validar(via, cfg)
	if error_vial or not ciudad.configurar_acera(vid, cfg):
		resultado = error_vial if error_vial else "No se pudo ajustar la vereda"
		mostrar_hasta = Time.get_ticks_msec() + 3000
		return false
	if mostrar_aviso:
		var nueva: Dictionary = via.acera_cfg
		resultado = "Vereda #%d: %s, %.1f m, %s" % [vid, nueva.lado, nueva.ancho, nueva.material]
		mostrar_hasta = Time.get_ticks_msec() + 2600
	juego.menu.cambios = true
	return true


func _poblar_subbarra_vereda(para_seleccion: bool) -> void:
	for b in subbarra.get_children():
		subbarra.remove_child(b)
		b.queue_free()
	var cfg_ref: Dictionary = vereda_tmp_cfg if para_seleccion else _acera_miniatura(Ciudad.perfil_vial("Calle", _perfil(), inversa))
	var lado_act := str(cfg_ref.get("lado", "ambos"))
	var ancho_act := float(cfg_ref.get("ancho", 1.5))
	var mat_act := str(cfg_ref.get("material", "hormigon"))
	for par_l: Array in [["ambos", "Ambos"], ["izquierda", "Izq."], ["derecha", "Der."], ["ninguno", "Sin vereda"]]:
		var lk := str(par_l[0])
		var bl := boton(subbarra, str(par_l[1]), func() -> void:
			if para_seleccion:
				vereda_tmp_cfg["lado"] = lk
				_actualizar_preview_vereda()
			else:
				vereda_lado_def = lk
				_refrescar_miniaturas_viales()
			_poblar_subbarra_vereda(para_seleccion))
		bl.custom_minimum_size.y = 30
		bl.add_theme_font_size_override("font_size", 13)
		bl.toggle_mode = true
		bl.set_pressed_no_signal(lado_act == lk)
	for an_v: float in [1.5, 2.0, 2.5]:
		var ba := boton(subbarra, "%.1f m" % an_v, func() -> void:
			if para_seleccion:
				vereda_tmp_cfg["ancho"] = an_v
				_actualizar_preview_vereda()
			else:
				vereda_ancho_def = an_v
				_refrescar_miniaturas_viales()
			_poblar_subbarra_vereda(para_seleccion))
		ba.custom_minimum_size.y = 30
		ba.add_theme_font_size_override("font_size", 13)
		ba.toggle_mode = true
		ba.set_pressed_no_signal(is_equal_approx(ancho_act, an_v))
	for par_m: Array in [["hormigon", "Hormigón"], ["adoquin", "Adoquín"], ["baldosa", "Baldosa"], ["tierra", "Tierra"]]:
		var mk := str(par_m[0])
		var bm := boton(subbarra, str(par_m[1]), func() -> void:
			if para_seleccion:
				vereda_tmp_cfg["material"] = mk
				_actualizar_preview_vereda()
			else:
				vereda_mat_def = mk
				_refrescar_miniaturas_viales()
			_poblar_subbarra_vereda(para_seleccion))
		bm.custom_minimum_size.y = 30
		bm.add_theme_font_size_override("font_size", 13)
		bm.toggle_mode = true
		bm.set_pressed_no_signal(mat_act == mk)
	var franja := bool(cfg_ref.get("franja_verde", false))
	var b_franja := boton(subbarra, "Franja verde", func() -> void:
		if para_seleccion:
			vereda_tmp_cfg.franja_verde = not franja
			_actualizar_preview_vereda()
		else:
			vereda_franja_def = not franja
			_refrescar_miniaturas_viales()
		_poblar_subbarra_vereda(para_seleccion))
	b_franja.custom_minimum_size.y = 30
	b_franja.add_theme_font_size_override("font_size", 13)
	b_franja.toggle_mode = true
	b_franja.set_pressed_no_signal(franja)
	b_franja.disabled = lado_act == "ninguno"
	if para_seleccion:
		var b_ap := boton(subbarra, "Aplicar vereda", func() -> void:
			if not _aplicar_vereda_en_via(seleccion, vereda_tmp_cfg):
				return
			vereda_editando = false
			vereda_tmp_cfg.clear()
			_preview_vereda_mesh.hide()
			elegir(0))
		var error_vial := Ciudad.TrazadoVial.validar(ciudad.vias[seleccion], vereda_tmp_cfg)
		b_ap.disabled = not error_vial.is_empty()
		b_ap.tooltip_text = error_vial
		b_ap.custom_minimum_size.y = 30
		b_ap.add_theme_font_size_override("font_size", 13)
		var b_ca := boton(subbarra, "Cancelar", _cancelar_editor_veredas)
		b_ca.custom_minimum_size.y = 30
		b_ca.add_theme_font_size_override("font_size", 13)
		detalle.text = error_vial if error_vial else "Previsualizando vereda en vía #%d · %s · %.1f m · %s" % [seleccion, lado_act, ancho_act, mat_act]
	estado_herramienta_cambiado.emit()

func _alternar_cebras_via() -> void:
	if seleccion <= 0 or not ciudad.vias.has(seleccion):
		return
	var estado_c: String = demarcaciones.ciclar_overrides_via(ciudad, seleccion)
	resultado = "Pasos peatonales vía #%d → %s"%[seleccion, estado_c]
	mostrar_hasta = Time.get_ticks_msec()+2500

func _recortes_edificios_cerca(centro: Vector2, rad_busqueda: float) -> Array:
	var recs: Array = []
	for o: Dictionary in ciudad.objetos.values():
		if o.clase != "obra":
			continue
		if CatEdif.descriptor(str(o.tipo), int(o.get("variante", int(o.id)%6))).get("es_abierto", false):
			continue
		if (o.p as Vector2).distance_to(centro) <= rad_busqueda + (o.tam as Vector2).length():
			recs.append({"p": o.p, "tam": o.tam, "giro": o.giro})
	return recs

func _angulo_suelo_efectivo(p: Vector2) -> float:
	if not ajuste:
		return giro_suelo
	for o: Dictionary in ciudad.objetos.values():
		if o.clase in ["solar", "obra"] and ciudad.distancia(o, p) < 4.5:
			return float(o.giro) + giro_suelo
	var ref := ciudad.cerca(p)
	if ref.id >= 0 and ref.d < 12.0:
		return (ref.t as Vector2).angle() + giro_suelo
	return giro_suelo

func _sincronizar_rev_capas_sin_reconstruir() -> void:
	veredas.sincronizar_revision(ciudad.revision)
	demarcaciones.sincronizar_revision(ciudad.revision)
	senaletica.sincronizar_revision(ciudad.revision)
	mobiliario.sincronizar_revision(ciudad.revision)
	_luz_rev_cache = ciudad.revision

func _aplicar_despeje_trazo(trazo: Dictionary) -> Dictionary:
	var out := {"arboles": [], "celdas": []}
	if str(trazo.get("op", "pintar")) != "pintar" or not juego or not juego.bosque:
		return out
	if not juego.bosque.has_method("seleccionar_en_trazo"):
		return out
	var info: Dictionary = juego.bosque.seleccionar_en_trazo(trazo)
	var arb: Array = info.get("arboles", [])
	var cel: Array = info.get("celdas", [])
	if not arb.is_empty():
		for pt_a: Vector2 in arb:
			ciudad.talados[pt_a] = true
		juego.bosque.actualizar_tala(arb)
	if not cel.is_empty():
		juego.bosque.aplicar_despeje(cel, false)
	out["arboles"] = arb
	out["celdas"] = cel
	return out

func _capturar_celdas_trazo(trazo: Dictionary) -> Dictionary:
	var snap := {}
	var forma := str(trazo.get("forma", "circulo"))
	var cen: Vector2 = trazo.get("centro", Vector2.ZERO)
	var r := clampf(float(trazo.get("radio", 3.0)), 0.5, 24.0)
	var x0 := floori(cen.x - r)
	var x1 := floori(cen.x + r)
	var z0 := floori(cen.y - r)
	var z1 := floori(cen.y + r)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var k := Vector2i(cx, cz)
			snap[k] = str(ciudad.pavimentos.get(k, ""))
	return snap

func _cerrar_pincelada() -> void:
	if _pincelada_act.is_empty():
		return
	var trs: Array = _pincelada_act.get("trazos", [])
	if not trs.is_empty():
		_registrar_hist_extra("alta", [_pincelada_act])
	_pincelada_act = {}

func _volcar_trazos_legacy() -> void:
	if _trazos_pendientes_legacy.is_empty():
		_cerrar_pincelada()
		return
	var pendientes := _trazos_pendientes_legacy.duplicate(true)
	_trazos_pendientes_legacy.clear()
	_omitir_refresco_capas = true
	for tr: Dictionary in pendientes:
		var forma_l := "redondo" if str(tr.get("forma", "circulo")) == "circulo" else "cuadrado"
		ciudad.pintar_pavimento(tr.centro as Vector2, float(tr.radio), str(tr.tipo), forma_l)
	_omitir_refresco_capas = false
	_sincronizar_rev_capas_sin_reconstruir()
	_sig_pav_capas = _firma_pav_capas()
	if juego.terreno.has_method("subir_pav_si_sucio"):
		juego.terreno.subir_pav_si_sucio()
	juego.bosque.actualizar_pavimentos(ciudad.pavimentos)
	if not _pincelada_act.is_empty():
		var pav_d: Dictionary = _pincelada_act.get("pav_desp", {})
		for k_v: Variant in _pincelada_act.get("pav_antes", {}):
			pav_d[k_v] = str(ciudad.pavimentos.get(k_v, ""))
		_pincelada_act["pav_desp"] = pav_d
	_cerrar_pincelada()

func _pintar_suelo_trazo(centro_p: Vector2, diferir_legacy := false) -> int:
	_ultimo_pintado_p = centro_p
	var quitar := tipo_suelo == "quitar"
	var op := "borrar" if quitar else "pintar"
	var ang := _angulo_suelo_efectivo(centro_p)
	var recortes := _recortes_edificios_cerca(centro_p, maxf(14.0, radio_suelo + 4.0)) if ajuste else []
	var trazo_eff: Dictionary = {}
	var legacy_rad := radio_suelo
	var legacy_forma := "redondo"
	var legacy_cen := centro_p
	if forma_suelo == "relleno":
		var solar_hit := {}
		for o: Dictionary in ciudad.objetos.values():
			if o.clase == "solar" and ciudad.distancia(o, centro_p) <= 0.2:
				solar_hit = o
				break
		if not solar_hit.is_empty():
			trazo_eff = {
				"op": op, "forma": "cuadrado", "tipo": tipo_suelo,
				"centro": solar_hit.p, "radio": float(solar_hit.tam.x) * 0.5, "radio_z": float(solar_hit.tam.y) * 0.5,
				"giro": float(solar_hit.giro), "dureza": 0.94, "recortes": recortes,
			}
			legacy_cen = solar_hit.p
			legacy_rad = minf(20.0, maxf(solar_hit.tam.x, solar_hit.tam.y) * 0.5)
			legacy_forma = "cuadrado"
	if trazo_eff.is_empty():
		var forma_tr := "circulo" if forma_suelo in ["redondo", "relleno"] else "cuadrado"
		var rad_tr := minf(12.0, radio_suelo) if forma_suelo == "relleno" else radio_suelo
		trazo_eff = {
			"op": op, "forma": forma_tr, "tipo": tipo_suelo,
			"centro": centro_p, "radio": rad_tr, "radio_z": rad_tr,
			"giro": ang, "dureza": dureza_suelo, "recortes": recortes,
		}
		legacy_rad = rad_tr
		legacy_forma = "redondo" if forma_tr == "circulo" else "cuadrado"
	if _pincelada_act.is_empty():
		_pincelada_act = {"clase": "pintura", "trazos": [], "arboles": [], "celdas": [], "pav_antes": {}, "pav_desp": {}}
	var snap_antes := _capturar_celdas_trazo(trazo_eff)
	var pa_dict: Dictionary = _pincelada_act.pav_antes
	for k_s: Variant in snap_antes:
		if not pa_dict.has(k_s):
			pa_dict[k_s] = snap_antes[k_s]
	(_pincelada_act.trazos as Array).append(trazo_eff.duplicate(true))
	trazos_suelo.append(trazo_eff)
	if trazos_suelo.size() > 256:
		trazos_suelo.pop_front()
	if juego.terreno.has_method("aplicar_trazo_pavimento"):
		juego.terreno.aplicar_trazo_pavimento(trazo_eff, not diferir_legacy)
	# P1-06: despeje permanente de vegetación natural solo al pintar material (no al borrar).
	var desp := _aplicar_despeje_trazo(trazo_eff)
	for pt_a: Vector2 in desp.arboles:
		(_pincelada_act.arboles as Array).append(pt_a)
	for cl_i: int in desp.celdas:
		(_pincelada_act.celdas as Array).append(cl_i)
	if diferir_legacy:
		_trazos_pendientes_legacy.append(trazo_eff)
		return 1
	_omitir_refresco_capas = true
	var n_legacy := ciudad.pintar_pavimento(legacy_cen, legacy_rad, tipo_suelo, legacy_forma)
	_omitir_refresco_capas = false
	_sincronizar_rev_capas_sin_reconstruir()
	_sig_pav_capas = _firma_pav_capas()
	juego.bosque.actualizar_pavimentos(ciudad.pavimentos)
	var pd_dict: Dictionary = _pincelada_act.pav_desp
	for k_s2: Variant in snap_antes:
		pd_dict[k_s2] = str(ciudad.pavimentos.get(k_s2, ""))
	_cerrar_pincelada()
	return maxi(1, n_legacy) if trazos_suelo.size() > 0 else n_legacy

func _cerrar_poligono_suelo() -> void:
	if poli_suelo.size() < 3:
		return
	var quitar := tipo_suelo == "quitar"
	var cen := Vector2.ZERO
	for pv: Vector2 in poli_suelo:
		cen += pv
	cen /= float(poli_suelo.size())
	var recortes := _recortes_edificios_cerca(cen, 28.0) if ajuste else []
	var trazo := {
		"op": "borrar" if quitar else "pintar",
		"forma": "poligono",
		"tipo": tipo_suelo,
		"centro": cen,
		"puntos": poli_suelo.duplicate(),
		"dureza": dureza_suelo,
		"recortes": recortes,
	}
	trazos_suelo.append(trazo)
	if trazos_suelo.size() > 256:
		trazos_suelo.pop_front()
	if juego.terreno.has_method("aplicar_trazo_pavimento"):
		juego.terreno.aplicar_trazo_pavimento(trazo, true)
	var desp_p := _aplicar_despeje_trazo(trazo)
	_registrar_hist_extra("alta", [{"clase": "pintura", "trazos": [trazo.duplicate(true)], "arboles": desp_p.arboles, "celdas": desp_p.celdas, "pav_antes": {}, "pav_desp": {}}])
	juego.menu.cambios = true
	resultado = "Polígono %s (%d vértices)"%[tipo_suelo, poli_suelo.size()]
	mostrar_hasta = Time.get_ticks_msec()+2500
	detalle.text = resultado
	poli_suelo.clear()

func _equipar_via_sel() -> void:
	if seleccion<=0 or not ciudad.vias.has(seleccion):
		return
	var n := ciudad.equipar_via(seleccion)
	resultado = "Equipamiento colocado: %d elementos"%n
	mostrar_hasta = Time.get_ticks_msec()+2500

func _semaforo_via_sel() -> void:
	if seleccion<=0 or not ciudad.vias.has(seleccion):
		return
	var v: Dictionary = ciudad.vias[seleccion]
	var cambiados := 0
	var orden := ["semaforo","pare","ceda","ninguno"]
	for k: Vector2i in v.cortes:
		var actual := str(ciudad.controles_cruce.get(k,{}).get("tipo","ninguno"))
		var nuevo: String = orden[(orden.find(actual)+1)%orden.size()]
		if nuevo=="ninguno":
			ciudad.quitar_control_cruce(k)
		else:
			ciudad.configurar_cruce(k,{tipo=nuevo})
		cambiados += 1
	resultado = "Cruces actualizados: %d"%cambiados
	mostrar_hasta = Time.get_ticks_msec()+2500

func resumen() -> void:
	if modo==TALA:
		estado.text = "TALA   /   %s   ·   %d talados"%["Individual" if not radio_tala else "Radio %d m"%radio_tala,ciudad.talados.size()]
		return
	if modo==1:
		estado.text = resumen_perfil
		return
	if _rev_resumen!=ciudad.revision:
		_rev_resumen = ciudad.revision
		var listas := 0
		var plazas := 0
		var vacias := 0
		var curso := 0
		for o: Dictionary in ciudad.objetos.values():
			if o.clase=="solar" and not o.edificio:
				vacias += 1
			if o.tipo.begins_with("R") and o.clase=="obra":
				if o.etapa==5:
					listas += 1
					plazas += ciudad.MODELOS[o.tipo][3]
				else:
					curso += 1
		_txt_resumen = "%s   /   %d %s · %d en obra · %d %s   /   Capacidad %d · Mob %d · G %s"%[
			MODOS[modo],listas,"vivienda" if listas==1 else "viviendas",curso,vacias,
			"solar" if vacias==1 else "solares",plazas,ciudad.mobiliario.size(),("asistido" if ajuste else "libre")+(" · M 1 m" if reticula else "")]
	if estado.text!=_txt_resumen:
		estado.text = _txt_resumen
	if modo==0:
		if seleccion<0:
			detalle.text = "1–6 herramientas   ·   Clic para inspeccionar   ·   Esc para salir"
			if juego.urbano:
				detalle.text = "UrbanLab   ·   F10 escala   ·   F11 etapa   ·   F12 reinicio   ·   V red y huellas"
			return
		var o: Dictionary = ciudad.objetos.get(seleccion,ciudad.vias[0])
		if o.clase=="via":
			estado.text = _descripcion(o)
			detalle.text = "%s #%d · %.1f m · %d cruces · máx. 5 m %.1f %%"%[o.tipo,o.id,o.largo,o.cortes.size(),100*o.pendiente]
			var acera := Ciudad.TrazadoVial.acera(o)
			for lado: float in [-1.0, 1.0]:
				if Ciudad.TrazadoVial.ancho_efectivo(o, acera, lado) + 0.01 < Ciudad.TrazadoVial.ancho_lado(acera, lado):
					detalle.text += " · Vereda ajustada al radio de la vía guardada"
					break
			if ciudad.red.avisos.has(o.id):
				detalle.text += " · "+ciudad.red.avisos[o.id]
			if is_instance_valid(cierre) and cierre.is_inside_tree():
				var d = juego.trafico.desvio
				cierre.text = "Reabrir" if d.cierres.has(o.id) else "Cerrar al tráfico"
				if d.cierres.has(o.id):
					detalle.text += " · Cerrada, en uso" if d.ocupada(o.id) else " · Cerrada, despejada"
		elif o.clase=="solar":
			var estado_solar := "Disponible" if not o.edificio else ("Construida" if ciudad.objetos[o.edificio].etapa==5 else "En construcción")
			var disponibles := PackedStringArray()
			if not o.edificio and o.via>=0:
				for codigo: String in ciudad.MODELOS:
					var tam: Vector2 = ciudad.MODELOS[codigo][1]
					if tam.x<o.tam.x-.7 and tam.y<o.tam.y-.7:
						disponibles.append(codigo)
			detalle.text = "Solar %d · %.0f m² · %s · %s · %s"%[o.id,o.superficie,o.uso,estado_solar,"Sin acceso" if o.via<0 else "Vía %d"%o.via]
			if not disponibles.is_empty():
				detalle.text += " · Por tamaño "+", ".join(disponibles)
		else:
			var m: Array = ciudad.MODELOS[o.tipo]
			detalle.text = "%s %s · %d m² · %d plantas · %s · %s · %d plazas"%[o.tipo,m[0]+" · "+o.uso,o.superficie,m[2],
				"Terminado" if o.etapa==5 else "Obra %d %%"%(100*o.tiempo/ciudad.duracion),"Sin acceso" if o.via<0 else "Vía %d"%o.via,m[3]+m[4]]

func prever(p: Vector2) -> void:
	if reticula and modo in [1,2,3,4,5]:
		p = p.round()
	if not p.is_finite():
		limpiar()
		return
	var shift := Input.is_key_pressed(KEY_SHIFT)
	if cursor.is_finite() and ciudad.revision==revision_previa and previa_shift==shift and ultimo_ajuste.distance_to(p)<.035:
		return
	var anterior_cursor := cursor
	var misma_red := revision_previa==ciudad.revision
	revision_previa = ciudad.revision
	ultimo_ajuste = p
	previa_shift = shift
	cursor = p
	var g := Geo.new()
	var aviso := ""
	var error := ""
	if modo==TALA:
		_prever_tala(p,g)
		return
	if modo in [TRAFICO,URBANO,SUELO]:
		_prever_extra(p,g)
		return
	if modo==6:
		var ent_b := _buscar_entidad_en(p)
		if ent_b.is_empty():
			marcas.hide()
			_dem_hover_clave = ""
			detalle.text = "Demoler · selecciona una construcción, vía, señal o mobiliario"
		else:
			var err_b := _validar_eliminacion_entidad(ent_b)
			var hk := "%s|%s|%d|%s" % [str(ent_b.get("clase", "")), str(ent_b.get("id", "")), ciudad.revision, err_b]
			if hk != _dem_hover_clave or not _dem_hover_mesh:
				_dem_hover_clave = hk
				_dibujar_resaltado_entidad(g, ent_b)
				_dem_hover_mesh = g.malla()
				_dem_hover_color = Color("e2b564") if not err_b.is_empty() else Color("da7666")
			tinta.albedo_color = _dem_hover_color
			marcas.mesh = _dem_hover_mesh
			marcas.show()
			if not err_b.is_empty():
				detalle.text = "%s · Bloqueado: %s"%[str(ent_b.get("etiqueta", "")), err_b]
			elif str(ent_b.get("clase", "")) in ["obra", "via"]:
				detalle.text = "Eliminar %s (clic para pedir confirmación)"%str(ent_b.get("etiqueta", ""))
			else:
				detalle.text = "Eliminar %s (clic inmediato · Ctrl+Z deshacer)"%str(ent_b.get("etiqueta", ""))
		return
	if modo==1:
		var r := ciudad.cerca(p)
		if ajuste and ciudad.vias.has(candidato) and candidato!=r.id:
			var anterior: Curve2D = ciudad.vias[candidato].curva
			var q := anterior.get_closest_point(p)
			if q.distance_to(p)<minf(4,r.d+.42):
				r = {id=candidato,p=q,d=q.distance_to(p),s=anterior.get_closest_offset(p)}
		candidato = r.id if ajuste and r.d<4 else -1
		if ajuste and r.d<4:
			cursor = r.p
			var v: Dictionary = ciudad.vias[r.id]
			if r.s<3 or r.s>v.largo-3:
				cursor = v.curva.sample_baked(0 if r.s<3 else v.largo)
		elif inicio.is_finite() and Input.is_key_pressed(KEY_SHIFT):
			cursor = inicio+Vector2.RIGHT.rotated(snappedf((p-inicio).angle(),PI/12))*p.distance_to(inicio)
		if misma_red and anterior_cursor.is_finite() and anterior_cursor.is_equal_approx(cursor) and not propuesta.is_empty():
			return
		linea(g,cursor-Vector2.RIGHT,cursor+Vector2.RIGHT,.15)
		linea(g,cursor-Vector2.DOWN,cursor+Vector2.DOWN,.15)
		detalle.text = tipo+" · Inicio"
		if inicio.is_finite():
			var cfg := _acera_miniatura(Ciudad.perfil_vial(tipo, _perfil(), inversa))
			propuesta = ciudad.trazar(inicio, cursor, tipo, control, false, _perfil(), inversa, cfg)
			error = propuesta.error
			_programar_preview_vial(propuesta)
			if not error:
				dibujar_via(g,propuesta)
			else:
				if inicio.distance_squared_to(cursor)>.01:
					linea(g,inicio,cursor,.12)
				detalle.text = error
				tinta.albedo_color = Color("da7666")
				marcas.mesh = g.malla()
				marcas.show()
				return
			detalle.text = "%s \u00b7 %.1f m de largo \u00b7 %.1f m de calzada \u00b7 pendiente m\u00e1x. %.1f %% \u00b7 %d enlaces" % [
				"Control" if curva and not control.is_finite() else tipo,
				propuesta.largo, propuesta.calzada, 100 * propuesta.pendiente, propuesta.conexiones]
	else:
		if modo == 5 and tipo == "P11" and not Ciudad.MODELOS.has("P11"):
			propuesta = _proponer_p11_local(p)
		else:
			propuesta = ciudad.proponer(tipo,p,giro,ajuste,Vector2(ancho,20))
		error = propuesta.error
		contorno(g,propuesta)
		if modo != 2:
			var var_p: int = int(propuesta.get("variante", int(propuesta.id) % 6))
			var puertas_p: Array[Dictionary] = CatEdif.puertas_locales(tipo, var_p)
			if not puertas_p.is_empty() and int(propuesta.via) >= 0 and ciudad.vias.has(int(propuesta.via)):
				var c_via_p: Curve2D = ciudad.vias[int(propuesta.via)].curva
				for pt_p: Dictionary in puertas_p:
					var ap_p: Vector2 = CatEdif.local_a_mundo_2d(propuesta, pt_p.pos)
					var fp_p: Vector2 = c_via_p.get_closest_point(ap_p)
					linea(g, ap_p, fp_p, .19)
			else:
				linea(g,propuesta.acceso,propuesta.frente,.19)
			if CatEdif.tiene_garaje(tipo):
				linea(g,propuesta.entrada,propuesta.salida,.34)
		else:
			linea(g,propuesta.acceso,propuesta.frente,.19)
		var h: float = propuesta.maximo-propuesta.minimo
		if h>1:
			aviso = " · Nivelación"
		detalle.text = "%s · R / Mayús+R girar ±15° · Desnivel %.2f m%s"%[tipo,h,aviso]
		if modo!=2:
			fantasma.mesh = fabrica.modelo(tipo,5,int(propuesta.get("variante",propuesta.id%6)))
			fantasma.position = Vector3(propuesta.p.x,propuesta.cota,propuesta.p.y)
			fantasma.rotation.y = -propuesta.giro
			fantasma.show()
	tinta.albedo_color = Color("da7666") if error else (Color("e2b564") if aviso else Color("6bb695"))
	if error:
		detalle.text = error+"   /   "+detalle.text if modo!=1 else "%s · %.1f m   /   %s"%[tipo,propuesta.largo,error]
	marcas.mesh = g.malla()
	marcas.show()

func _buscar_plaza_en(p: Vector2) -> Dictionary:
	for o: Dictionary in ciudad.objetos.values():
		if o.clase != "obra" or str(o.tipo) != "P06":
			continue
		var loc := (p - (o.p as Vector2)).rotated(-float(o.giro))
		var tam: Vector2 = o.tam
		if absf(loc.x) <= tam.x * 0.5 and absf(loc.y) <= tam.y * 0.5:
			return o
	return {}

func _dibujar_rect_local(g: Geo, o: Dictionary, r: Rect2, col: Color, grosor := 0.08) -> void:
	var pts := [
		CatEdif.local_a_mundo_2d(o, r.position),
		CatEdif.local_a_mundo_2d(o, Vector2(r.end.x, r.position.y)),
		CatEdif.local_a_mundo_2d(o, r.end),
		CatEdif.local_a_mundo_2d(o, Vector2(r.position.x, r.end.y)),
	]
	for i in 4:
		linea(g, pts[i], pts[(i + 1) % 4], grosor, col)

func _validar_mobiliario_plaza(plaza: Dictionary, p: Vector2, g: Geo) -> String:
	var desc := CatEdif.descriptor("P06", int(plaza.get("variante", int(plaza.id) % 6)))
	for zm: Rect2 in desc.get("zonas_mobiliario", []):
		_dibujar_rect_local(g, plaza, zm, Color("6bb695"), 0.06)
	for hs: Dictionary in desc.get("huella_solida", []):
		var rh := Rect2((hs.centro as Vector2) - (hs.tam as Vector2) * 0.5, hs.tam)
		_dibujar_rect_local(g, plaza, rh, Color("da7666"), 0.06)
	var loc := (p - (plaza.p as Vector2)).rotated(-float(plaza.giro))
	for hs: Dictionary in desc.get("huella_solida", []):
		var rh := Rect2((hs.centro as Vector2) - (hs.tam as Vector2) * 0.5, hs.tam).grow(0.45)
		if rh.has_point(loc):
			return "Sobre fuente o alcorque existente"
	for zr: Rect2 in desc.get("zonas_reservadas", []):
		if zr.has_point(loc):
			return "Zona de acceso reservada"
	var en_zona := false
	for zm: Rect2 in desc.get("zonas_mobiliario", []):
		if zm.has_point(loc):
			en_zona = true
			break
	if not en_zona:
		return "Coloca en uno de los 4 cuadrantes verdes de la plaza"
	for m: Dictionary in ciudad.mobiliario.values():
		if (m.p as Vector2).distance_to(p) < 1.35:
			return "Muy cerca de otro mobiliario"
	return ""

func _validar_reja_magnetica(pos: Vector2, dir_via: Vector2, v_rj: Dictionary, ac_w: float) -> String:
	var base_err := ciudad.validar_mobiliario(pos, "reja")
	# Asegurar que ninguno de los extremos del segmento (2.5 m) invada calzada o vereda.
	var ext_a := pos - dir_via * 1.25
	var ext_b := pos + dir_via * 1.25
	var min_dist_eje := float(v_rj.calzada) * 0.5 + ac_w + 0.12
	for pt_s: Vector2 in [ext_a, pos, ext_b]:
		var q_s: Vector2 = v_rj.curva.get_closest_point(pt_s)
		if pt_s.distance_to(q_s) < min_dist_eje:
			return "Colocar detrás de la vereda"
		if not ciudad.punto_libre_de_calzadas(pt_s, 0.35):
			return "No invadir calzada"
	return _validar_reja_segmento(pos, dir_via, base_err)

func _validar_reja_segmento(pos: Vector2, dir_seg: Vector2, err_previo: String) -> String:
	if not err_previo.is_empty():
		return err_previo
	var a := pos - dir_seg * 1.25
	var b := pos + dir_seg * 1.25
	for o: Dictionary in ciudad.objetos.values():
		if o.clase != "obra" or int(o.via) < 0 or not ciudad.vias.has(int(o.via)):
			continue
		if pos.distance_to(o.p) > o.tam.length() + 14.0:
			continue
		var v_o: Dictionary = ciudad.vias[int(o.via)]
		var var_o: int = int(o.get("variante", int(o.id) % 6))
		for pt_o: Dictionary in CatEdif.puertas_locales(str(o.tipo), var_o):
			var ap: Vector2 = CatEdif.local_a_mundo_2d(o, pt_o.pos)
			var fp: Vector2 = v_o.curva.get_closest_point(ap)
			if Geometry2D.segment_intersects_segment(a, b, ap, fp) != null:
				return "No bloquear acceso peatonal"
			if a.distance_to(Geometry2D.get_closest_point_to_segment(a, ap, fp)) < 0.70 or b.distance_to(Geometry2D.get_closest_point_to_segment(b, ap, fp)) < 0.70:
				return "No bloquear acceso peatonal"
		if CatEdif.tiene_garaje(str(o.tipo)):
			for pl: Dictionary in Ciudad.plazas_edificio(o, ciudad.vias):
				var vp: Vector2 = pl.punto
				var ep: Vector2 = pl.entrada_calzada
				if Geometry2D.segment_intersects_segment(a, b, vp, ep) != null:
					return "No bloquear acceso vehicular"
	return ""

func _prever_extra(p: Vector2, g: Geo) -> void:
	extra_valido = false
	extra_via = -1
	if modo == URBANO and (_modo_cable in ["conectar", "desconectar"] or conectar_cable_activo):
		_limpiar_fantasma_extra()
		_preview_cable_mesh.hide()
		extra_pos = p
		if _modo_cable == "desconectar":
			var cid_h := red_electrica.buscar_cable_cerca(p, 2.8)
			_cable_hover_id = cid_h
			if cid_h > 0 and red_electrica.cables.has(cid_h):
				var cb_h: Dictionary = red_electrica.cables[cid_h]
				var pts_a_h := red_electrica.puntos_anclaje_mundo(int(cb_h.a_id), ciudad.altura)
				var pts_b_h := red_electrica.puntos_anclaje_mundo(int(cb_h.b_id), ciudad.altura)
				_preview_cable_mesh.mesh = RedElectricaVisual.construir_malla_catenaria(pts_a_h, pts_b_h, Color("e05f52"), 0.055)
				_preview_cable_mesh.show()
				for nid_e: int in [int(cb_h.a_id), int(cb_h.b_id)]:
					if red_electrica.nodos.has(nid_e):
						var pe_n: Vector2 = red_electrica.nodos[nid_e].p
						_circulo_suave(g, pe_n, 1.1, 0.09)
				tinta.albedo_color = Color("da7666")
				detalle.text = "Desconectar cable #%d (#%d ↔ #%d) · clic confirmar · Esc cancelar" % [cid_h, int(cb_h.a_id), int(cb_h.b_id)]
			else:
				tinta.albedo_color = Color("e2b564")
				detalle.text = "Desconectar cable · acerca el cursor a un cable aéreo"
		else:
			# Modo conectar: ocultar poste fantasma, resaltar nodos compatibles y dibujar catenaria real.
			for nid_v: Variant in red_electrica.nodos:
				var nid_i := int(nid_v)
				var pn: Vector2 = red_electrica.nodos[nid_i].p
				var r_n := 1.45 if nid_i == _nodo_cable_a else 0.95
				_circulo_suave(g, pn, r_n, 0.09 if nid_i == _nodo_cable_a else 0.06, Color("f0c665") if nid_i == _nodo_cable_a else Color("6bb695"))
			if _nodo_cable_a < 0 or not red_electrica.nodos.has(_nodo_cable_a):
				tinta.albedo_color = Color("6bb695")
				detalle.text = "Conectar cable · clic en poste o subestación origen (Esc cancela)"
			else:
				var pts_src := red_electrica.puntos_anclaje_mundo(_nodo_cable_a, ciudad.altura)
				var dst_id := _nodo_electrico_cerca(p, 4.5)
				var pts_dst: Array[Vector3] = []
				var col_prev := Color("6bb695")
				if dst_id >= 0 and dst_id != _nodo_cable_a:
					pts_dst = red_electrica.puntos_anclaje_mundo(dst_id, ciudad.altura)
					var err_c := red_electrica.validar_cable(_nodo_cable_a, dst_id, _obstaculos_electricos(), ciudad.altura)
					extra_valido = err_c.is_empty()
					col_prev = Color("6bb695") if extra_valido else Color("da7666")
					detalle.text = ("Conectar #%d ↔ #%d · clic para confirmar" % [_nodo_cable_a, dst_id]) if extra_valido else ("Cable inválido: " + err_c)
				else:
					var h_cur := float(red_electrica.nodos[_nodo_cable_a].altura_anclaje) + ciudad.altura(p)
					var lat_c := Vector2.RIGHT.rotated(float(red_electrica.nodos[_nodo_cable_a].get("giro", 0.0)))
					if pts_src.size() >= 3:
						for off_c: float in [-0.72, 0.0, 0.72]:
							pts_dst.append(Vector3(p.x + lat_c.x * off_c, h_cur, p.y + lat_c.y * off_c))
					else:
						pts_dst.append(Vector3(p.x, h_cur, p.y))
					col_prev = Color("f0c665")
					detalle.text = "Origen #%d · acerca el cursor a otro poste o subestación" % _nodo_cable_a
				_preview_cable_mesh.mesh = RedElectricaVisual.construir_malla_catenaria(pts_src, pts_dst, col_prev, 0.042)
				_preview_cable_mesh.show()
				tinta.albedo_color = col_prev
		marcas.mesh = g.malla()
		marcas.show()
		return
	if extra_clave.begins_with("pav_") or extra_clave.begins_with("ctrl_"):
		_limpiar_fantasma_extra()
	if extra_clave.begins_with("pav_"):
		var centro_p := p.round() if ajuste else p
		extra_pos = centro_p
		extra_valido = true
		var r := radio_suelo
		var ang_s := _angulo_suelo_efectivo(centro_p)
		if forma_suelo == "poligono":
			for vi in poli_suelo.size():
				var a_p := poli_suelo[vi]
				var b_p := poli_suelo[vi + 1] if vi + 1 < poli_suelo.size() else centro_p
				linea(g, a_p, b_p, 0.14)
			_circulo_suave(g, centro_p, 0.45, 0.10)
			if poli_suelo.size() >= 3:
				linea(g, centro_p, poli_suelo[0], 0.08, Color("d8d59a"))
		elif forma_suelo in ["redondo", "relleno"]:
			_circulo_suave(g, centro_p, r, 0.14)
			if dureza_suelo < 0.85:
				var r_int := maxf(0.4, r - lerpf(1.6, 0.25, dureza_suelo) * 0.5)
				_circulo_suave(g, centro_p, r_int, 0.07, Color("dfe5c8"))
		else:
			var a := centro_p + Vector2(-r, -r).rotated(ang_s)
			var b := centro_p + Vector2(r, -r).rotated(ang_s)
			var c2 := centro_p + Vector2(r, r).rotated(ang_s)
			var d2 := centro_p + Vector2(-r, r).rotated(ang_s)
			linea(g, a, b, 0.14)
			linea(g, b, c2, 0.14)
			linea(g, c2, d2, 0.14)
			linea(g, d2, a, 0.14)
		tinta.albedo_color = Color("da7666") if tipo_suelo=="quitar" else Color("6bb695")
		marcas.mesh = g.malla()
		marcas.show()
		detalle.text = "Pavimento %s · %s %d m · Dureza %.0f%% · R / Mayús+R girar ±15° · G ajustar"%[str(NOMBRES_EXTRA.get(extra_clave,tipo_suelo)), forma_suelo, int(round(r * 2.0)), dureza_suelo * 100.0]
		return
	if extra_clave.begins_with("ctrl_"):
		var mejor_d := 14.0
		var mejor_n := Vector2i.ZERO
		var hallado := false
		for k: Vector2i in ciudad.nodos:
			var d := p.distance_to(Vector2(k.x,k.y))
			if d < mejor_d:
				mejor_d = d
				mejor_n = k
				hallado = true
		if hallado:
			extra_nodo = mejor_n
			extra_pos = Vector2(mejor_n.x,mejor_n.y)
			extra_valido = true
			var brazos := Ciudad.brazos_cruce(ciudad.vias,ciudad.nodos,mejor_n)
			_circulo_suave(g,extra_pos,4.2,.14)
			detalle.text = "Cruce %s (%d brazos) → %s"%[str(mejor_n),brazos.size(),str(NOMBRES_EXTRA.get(extra_clave,extra_clave))]
		else:
			_circulo_suave(g,p,2.2,.10)
			detalle.text = "Acerca el cursor a una intersección"
		tinta.albedo_color = Color("6bb695") if extra_valido else Color("da7666")
		marcas.mesh = g.malla()
		marcas.show()
		return
	var ref := ciudad.cerca(p)
	if extra_clave.begins_with("sig_"):
		var raw := extra_clave.trim_prefix("sig_")
		var es_resalto := raw=="resalto"
		if ref.id>0 and ref.d<=16.0:
			extra_via = int(ref.id)
			var v: Dictionary = ciudad.vias[ref.id]
			var s_c: float = float(ref.s)
			var dir: Vector2 = (v.curva.sample_baked(minf(v.largo,s_c+0.6))-v.curva.sample_baked(maxf(0.0,s_c-0.6))).normalized()
			if dir.length_squared()<0.01:
				dir = Vector2.RIGHT
			var der := Ciudad.derecha_2d(dir)
			if ajuste:
				if es_resalto:
					extra_pos = ref.p
					extra_giro = Ciudad.giro_hacia(dir)+giro
					extra_valido = true
				else:
					var lado := 1.0 if (p-ref.p).dot(der)>=0.0 else -1.0
					extra_pos = ref.p + der * lado * (float(v.calzada)*0.5+0.58)
					extra_giro = Ciudad.giro_hacia(-dir*lado)+giro
					extra_valido = ciudad.punto_libre_de_calzadas(extra_pos,0.40)
			else:
				extra_pos = p
				extra_giro = giro
				extra_valido = true if es_resalto else ciudad.punto_libre_de_calzadas(extra_pos,0.40)
			detalle.text = "%s · vía #%d · G %s · R / Mayús+R girar ±15°"%[str(NOMBRES_EXTRA.get(extra_clave,raw)),extra_via,"imán" if ajuste else "libre"]
			if not extra_valido:
				detalle.text += " · Ocupa una calzada"
			var pv_s := _asegurar_fantasma_extra(extra_clave, func() -> Node3D: return senaletica.crear_preview(raw))
			if pv_s:
				pv_s.position = Vector3(extra_pos.x,ciudad.altura(extra_pos),extra_pos.y)
				pv_s.rotation.y = -extra_giro
		elif not ajuste:
			extra_pos = p
			extra_giro = giro
			extra_valido = true if es_resalto else ciudad.punto_libre_de_calzadas(extra_pos,0.40)
			detalle.text = "%s · modo libre · R / Mayús+R girar ±15°"%str(NOMBRES_EXTRA.get(extra_clave,raw))
			var pv_s2 := _asegurar_fantasma_extra(extra_clave, func() -> Node3D: return senaletica.crear_preview(raw))
			if pv_s2:
				pv_s2.position = Vector3(extra_pos.x,ciudad.altura(extra_pos),extra_pos.y)
				pv_s2.rotation.y = -extra_giro
		else:
			extra_pos = p
			if is_instance_valid(fantasma_extra):
				fantasma_extra.hide()
			detalle.text = "Acerca el cursor a una vía (o pulsa G para modo libre)"
	else:
		var tm := extra_clave.trim_prefix("mob_")
		extra_pos = p
		extra_giro = giro
		extra_en_plaza = false
		var plaza_hit := _buscar_plaza_en(p)
		if not plaza_hit.is_empty() and tm in ["banca","juegos_plaza","arbol_urbano","jardinera","fuente_agua","kiosco","reloj_plaza","bandera","basurero","farol","bicicletero"]:
			extra_pos = p.round() if reticula else p
			extra_giro = giro
			extra_via = int(plaza_hit.get("via", -1))
			extra_en_plaza = true
			var err_pl := _validar_mobiliario_plaza(plaza_hit, extra_pos, g)
			extra_valido = err_pl.is_empty()
			detalle.text = str(NOMBRES_EXTRA.get(extra_clave, tm)) + (" · Plaza editable · Clic colocar · R / Mayús+R girar ±15°" if extra_valido else " · " + err_pl)
		else:
			if ajuste:
				if ref.id>0 and ref.d<=14.0:
					var v_m: Dictionary = ciudad.vias[ref.id]
					var s_m: float = float(ref.s)
					var dir_m: Vector2 = (v_m.curva.sample_baked(minf(v_m.largo,s_m+0.6))-v_m.curva.sample_baked(maxf(0.0,s_m-0.6))).normalized()
					if dir_m.length_squared()<0.01:
						dir_m = Vector2.RIGHT
					var der_m := Ciudad.derecha_2d(dir_m)
					var lado_m := 1.0 if (p-ref.p).dot(der_m)>=0.0 else -1.0
					var dist_acera := float(v_m.calzada)*0.5 + (0.72 if tm in ["farol","poste_electrico","hidrante","bolardo","letrero_calle","basurero"] else 1.05)
					if ref.d <= dist_acera + 2.2:
						extra_pos = ref.p + der_m * lado_m * dist_acera
					else:
						extra_pos = p.round()
					extra_giro = Ciudad.giro_hacia(-der_m*lado_m)+giro
					extra_via = int(ref.id)
				else:
					extra_pos = p.round()
					extra_giro = giro
			var err_m := ciudad.validar_mobiliario(extra_pos,tm)
			# Modo magnético específico para rejas residenciales: detrás de la vereda y sin bloquear accesos.
			if tm == "reja" and ajuste and ref.id > 0 and ref.d <= 16.0:
				var v_rj: Dictionary = ciudad.vias[ref.id]
				var s_rj: float = float(ref.s)
				var dir_rj: Vector2 = (v_rj.curva.sample_baked(minf(v_rj.largo, s_rj + 0.6)) - v_rj.curva.sample_baked(maxf(0.0, s_rj - 0.6))).normalized()
				if dir_rj.length_squared() < 0.01:
					dir_rj = Vector2.RIGHT
				var der_rj := Ciudad.derecha_2d(dir_rj)
				var lado_rj := 1.0 if (p - ref.p).dot(der_rj) >= 0.0 else -1.0
				var ac_cfg_rj: Dictionary = v_rj.get("acera_cfg", Ciudad.acera_defecto(v_rj.tipo, v_rj.perfil))
				var ac_lado_rj := str(ac_cfg_rj.get("lado", "ninguno"))
				var tiene_ac_lado := (ac_lado_rj == "ambos") or (ac_lado_rj == "derecha" and lado_rj > 0.0) or (ac_lado_rj == "izquierda" and lado_rj < 0.0)
				var ac_w_rj := float(ac_cfg_rj.get("ancho", Ciudad.ACERA)) if tiene_ac_lado else 0.0
				var dist_reja := float(v_rj.calzada) * 0.5 + ac_w_rj + 0.28
				extra_pos = ref.p + der_rj * lado_rj * dist_reja
				extra_giro = Ciudad.giro_hacia(-der_rj * lado_rj) + giro
				extra_via = int(ref.id)
				err_m = _validar_reja_magnetica(extra_pos, dir_rj, v_rj, ac_w_rj)
			elif tm == "reja":
				err_m = _validar_reja_segmento(extra_pos, Vector2.RIGHT.rotated(extra_giro), err_m)
			extra_valido = err_m.is_empty()
			detalle.text = str(NOMBRES_EXTRA.get(extra_clave,tm))+(" · Clic colocar · R / Mayús+R girar ±15° · G %s"%("imán" if ajuste else "libre") if extra_valido else " · "+err_m)
		var cfg_arb := _cfg_mob_preview(tm)
		var fk := extra_clave + ("|%s|%s|%s|%.2f|%d" % [arbol_especie, arbol_copa, arbol_edad, arbol_tamano, arbol_semilla] if tm == "arbol_urbano" else ("|%s" % str(cfg_arb.get("modelo_d3", ""))))
		var pv_m := _asegurar_fantasma_extra(fk, func() -> Node3D: return mobiliario.crear_preview(tm, cfg_arb))
		if pv_m:
			pv_m.position = Vector3(extra_pos.x,ciudad.altura(extra_pos),extra_pos.y)
			pv_m.rotation.y = -extra_giro
	_circulo_suave(g,extra_pos,1.0,.09)
	tinta.albedo_color = Color("6bb695") if extra_valido else Color("da7666")
	marcas.mesh = g.malla()
	marcas.show()

func _ocultar_preview_vial() -> void:
	_temporizador_vial.stop()
	_preview_calzada.hide()
	_preview_vereda_mesh.hide()


func _programar_preview_vial(v: Dictionary) -> void:
	_ocultar_preview_vial()
	if not v.error:
		_temporizador_vial.start()


func _resolver_preview_vial() -> void:
	if modo == 1 and inicio.is_finite() and not propuesta.is_empty() and is_visible_in_tree():
		_previsualizar_via(propuesta)


func _previsualizar_via(v: Dictionary) -> void:
	_preview_calzada.hide()
	_preview_vereda_mesh.hide()
	if v.error or not v.has("curva"):
		return
	var red := ciudad.red_previa(v)
	var altura := obras.altura_previa(v)
	var g := Geo.new()
	var curva_vial: Curve2D = v.curva
	var estaciones := Ciudad.TrazadoVial.estaciones(curva_vial, [], altura)
	var mitad := float(v.calzada) * 0.5
	var previa: Array[Vector3] = []
	for estacion: float in estaciones:
		var m := Ciudad.TrazadoVial.marco(curva_vial, estacion)
		var perfil: Array[Vector3] = []
		for lado: float in [-1.0, 1.0]:
			var p := m[0] + m[2] * (mitad * lado)
			perfil.append(Vector3(p.x, float(altura.call(p)) + 0.04, p.y))
		if not previa.is_empty():
			g.cara(previa[0], previa[1], perfil[1], perfil[0], Color.WHITE, Vector3.UP)
		previa = perfil
	if not g.puntos.is_empty():
		_preview_calzada.mesh = g.malla()
		_preview_calzada.show()
	var malla := veredas.presentar_preview(ciudad, v, v.acera_cfg, red, altura, _preview_vereda_mesh)
	_preview_vereda_mesh.mesh = malla
	_preview_vereda_mesh.show()


func dibujar_via(g: Geo, v: Dictionary) -> void:
	var c: Curve2D = v.get("curva")
	if not c or c.point_count < 2 or c.get_baked_length() < 0.05:
		return
	var estaciones := Ciudad.TrazadoVial.estaciones(c, [], ciudad.altura)
	for lado: float in [-1.0, 1.0]:
		var previo := Vector2.INF
		for estacion: float in estaciones:
			var seccion := Ciudad.TrazadoVial.seccion(v, estacion, lado, ciudad.altura)
			var borde: Vector2 = seccion.borde_vereda
			if float(seccion.ancho_vereda) <= 0.0:
				borde += seccion.normal * float(v.berma)
			if previo.is_finite():
				linea(g, previo, borde, 0.08)
			previo = borde

func red() -> void:
	if not guias.visible:
		return
	var g := Geo.new()
	for o: Dictionary in ciudad.objetos.values():
		if o.clase=="via":
			dibujar_via(g,o)
		else:
			contorno(g,o)
			linea(g,o.acceso,o.frente,.14,Color("d5af62"))
	for k: Vector2i in ciudad.nodos:
		linea(g,Vector2(k)-Vector2.ONE,Vector2(k)+Vector2.ONE,.65,Color("df8551"))
	if g.puntos.is_empty():
		guias.hide()
	else:
		guias.mesh = g.malla()

func linea(g: Geo,a: Vector2,b: Vector2,r: float,color := Color.WHITE) -> void:
	var n := (b-a).normalized().orthogonal()*r
	var v: Array[Vector3] = []
	for p: Vector2 in [a-n,a+n,b+n,b-n]:
		v.append(juego.mapa.lugar(p.x,p.y)+Vector3.UP*.07)
	g.cara(v[0],v[1],v[2],v[3],color,Vector3.UP)

## Anillo circular continuo con muestreo adaptativo según el radio (evita polígonos escalonados o huecos).
func _circulo_suave(g: Geo, centro: Vector2, radio: float, grosor: float, color := Color.WHITE) -> void:
	var r_base := maxf(0.25, radio)
	var segs := clampi(ceili(TAU * r_base / 0.55), 24, 96)
	var r_in := maxf(0.05, r_base - grosor * 0.5)
	var r_out := r_base + grosor * 0.5
	var p_in_prev := Vector3.ZERO
	var p_out_prev := Vector3.ZERO
	for i in segs + 1:
		var ang := TAU * float(i) / float(segs)
		var dir := Vector2.from_angle(ang)
		var a2 := centro + dir * r_in
		var b2 := centro + dir * r_out
		var vi: Vector3 = juego.mapa.lugar(a2.x, a2.y) + Vector3.UP * 0.075
		var vo: Vector3 = juego.mapa.lugar(b2.x, b2.y) + Vector3.UP * 0.075
		if i > 0:
			g.cara(p_in_prev, p_out_prev, vo, vi, color, Vector3.UP)
		p_in_prev = vi
		p_out_prev = vo

func contorno(g: Geo,o: Dictionary) -> void:
	for i in 4:
		var a: Vector2 = o.pol[i]
		var b: Vector2 = o.pol[(i+1)%4]
		for j in 20:
			linea(g,a.lerp(b,j*.05),a.lerp(b,(j+1)*.05),.073)

func cambio(o: Dictionary,alta: bool) -> void:
	if guias.visible:
		red()
	if o.clase=="via":
		veredas.invalidar_area(ciudad, o.caja)
		if not alta and ciudad.vias.has(o.id):
			return
		if not alta and seleccion==o.id and not ciudad.vias.has(o.id):
			seleccion = -1
		refrescar_capas_urbanas()
		return
	if not alta:
		if seleccion==o.id:
			seleccion = -1
		modelos[o.id].free()
		modelos.erase(o.id)
		solares.erase(o.id)
	elif o.clase=="obra":
		mostrar(o)
	else:
		var m := MeshInstance3D.new()
		var g := Geo.new()
		contorno(g,o)
		m.mesh = g.malla()
		m.material_override = StandardMaterial3D.new()
		var col_zona: String = str({"Mixto":"dfcf93","Residencial":"95cf8b","Comercial":"7db3d8","Pública":"c9a8de"}.get(str(o.get("zona","Mixto")),"dfcf93"))
		m.material_override.albedo_color = Color(col_zona)
		m.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.visible = is_visible_in_tree()
		grupo.add_child(m)
		modelos[o.id] = m
		solares[o.id] = m

func _actualizar_acceso(o: Dictionary) -> void:
	if o.clase=="obra":
		veredas.invalidar_area(ciudad, Rect2(o.p, Vector2.ZERO).grow((o.tam as Vector2).length()))
		mostrar(o)

func _franja_terreno(g: Geo, a: Vector2, b: Vector2, semiancho: float, col_base: Color, con_bordillo := true) -> void:
	var largo := a.distance_to(b)
	if largo < 0.08:
		return
	var dir := (b - a) / largo
	var perp := Vector2(-dir.y, dir.x)
	var n_lon := maxi(2, ceili(largo / 0.45))
	const FRAC := [-1.0, -0.5, 0.0, 0.5, 1.0]
	var grilla: Array = []
	for i in range(n_lon + 1):
		var t_lon := float(i) / float(n_lon)
		var cen := a.lerp(b, t_lon)
		var fila_v: Array[Vector3] = []
		for f_lat: float in FRAC:
			var pt2 := cen + perp * (semiancho * f_lat)
			fila_v.append(Vector3(pt2.x, ciudad.altura(pt2) + 0.11, pt2.y))
		grilla.append(fila_v)
	for i in n_lon:
		var c_seg := col_base.darkened(0.08 if (i % 6 == 0) else 0.015)
		var f0: Array = grilla[i]
		var f1: Array = grilla[i + 1]
		for j in range(FRAC.size() - 1):
			g.cara(f0[j], f0[j + 1], f1[j + 1], f1[j], c_seg, Vector3.UP)
		if con_bordillo:
			var c_borde := col_base.darkened(0.24)
			var l0: Vector3 = f0[0]
			var l1: Vector3 = f1[0]
			var r0: Vector3 = f0[4]
			var r1: Vector3 = f1[4]
			var drop := Vector3.DOWN * 0.38
			g.cara(l0, l1, l1 + drop, l0 + drop, c_borde, Vector3(-perp.x, 0.0, -perp.y))
			g.cara(r1, r0, r0 + drop, r1 + drop, c_borde, Vector3(perp.x, 0.0, perp.y))

func _refrescar_caminos_obras() -> void:
	for id_o: Variant in modelos:
		if ciudad.objetos.has(id_o):
			_actualizar_camino_obra(ciudad.objetos[id_o])

func _actualizar_camino_obra(o: Dictionary) -> void:
	if not modelos.has(o.id):
		return
	var edificio: Node3D = modelos[o.id]
	var viejo := edificio.get_node_or_null("CaminoObra")
	if viejo:
		viejo.free()
	if o.etapa<5 or o.via<0 or not ciudad.vias.has(int(o.via)):
		return
	var g := Geo.new()
	var var_o: int = int(o.get("variante", int(o.id) % 6))
	var v_obj: Dictionary = ciudad.vias[int(o.via)]
	var puertas_o: Array[Dictionary] = CatEdif.puertas_locales(str(o.tipo), var_o)
	var b_acera: float = float(v_obj.calzada) * 0.5
	var ac_cfg_o: Dictionary = v_obj.get("acera_cfg", Ciudad.acera_defecto(v_obj.tipo, v_obj.perfil))
	var ac_lado_o := str(ac_cfg_o.get("lado", "ninguno"))
	var ac_w_o := float(ac_cfg_o.get("ancho", Ciudad.ACERA)) if ac_lado_o != "ninguno" else 0.0
	var margen_fin := (b_acera + ac_w_o - 0.08) if ac_w_o > 0.05 else (b_acera - 0.12)
	var col_peat := Color("b6aa92")
	var col_veh := Color("3e4244") if str(o.tipo) in ["C01", "C03", "C04", "C06", "P04"] else Color("9e9786")
	var tiene_gar := CatEdif.tiene_garaje(str(o.tipo))
	if str(o.tipo) == "P10":
		# P10: solo las dos rampas vehiculares exteriores (entrada/salida) y el sendero peatonal lateral.
		# Nunca dibujar franjas sobre el interior del estacionamiento (evita lámina tapando demarcaciones).
		var dir_frente_10 := Vector2.DOWN.rotated(float(o.giro))
		for lx_p10: float in [-5.6, 5.6]:
			var ap_10: Vector2 = CatEdif.local_a_mundo_2d(o, Vector2(lx_p10, 6.92))
			var bp_10: Vector2 = v_obj.curva.get_closest_point(ap_10)
			var dir_10 := ap_10.direction_to(bp_10)
			var l_10 := ap_10.distance_to(bp_10) - margen_fin
			if l_10 > 0.15 and dir_10.dot(dir_frente_10) > 0.15:
				_franja_terreno(g, ap_10, ap_10 + dir_10 * l_10, 1.45, Color("3e4244"), true)
		var ap_pt: Vector2 = CatEdif.local_a_mundo_2d(o, Vector2(8.1, 6.92))
		var bp_pt: Vector2 = v_obj.curva.get_closest_point(ap_pt)
		var dir_pt10 := ap_pt.direction_to(bp_pt)
		var l_pt := ap_pt.distance_to(bp_pt) - margen_fin
		if l_pt > 0.15 and dir_pt10.dot(dir_frente_10) > 0.15:
			_franja_terreno(g, ap_pt, ap_pt + dir_pt10 * l_pt, 0.65, col_peat, true)
		if not g.puntos.is_empty():
			var cam10 := MeshInstance3D.new()
			cam10.name = "CaminoObra"
			cam10.mesh = g.malla()
			cam10.material_override = camino_mat
			camino_mat.albedo_color = Color.WHITE
			camino_mat.vertex_color_use_as_albedo = true
			cam10.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
			edificio.add_child(cam10)
			cam10.global_transform = Transform3D.IDENTITY
		return
	var plazas_o: Array[Dictionary] = []
	if tiene_gar:
		plazas_o = Ciudad.plazas_edificio(o, ciudad.vias)
	if not puertas_o.is_empty():
		for pt_o: Dictionary in puertas_o:
			var pos_loc_pt: Vector2 = pt_o.pos
			var cubierta_por_bahia := false
			for pl_chk: Dictionary in plazas_o:
				var loc_pl_chk: Vector2 = ((pl_chk.punto as Vector2) - (o.p as Vector2)).rotated(-float(o.giro))
				if absf(loc_pl_chk.x - pos_loc_pt.x) < 1.35:
					cubierta_por_bahia = true
					break
			if cubierta_por_bahia:
				continue
			var a_p: Vector2 = CatEdif.local_a_mundo_2d(o, pos_loc_pt)
			var b_p: Vector2 = v_obj.curva.get_closest_point(a_p)
			var largo_p := a_p.distance_to(b_p) - margen_fin
			var dir_p := a_p.direction_to(b_p)
			if largo_p > 0.15:
				_franja_terreno(g, a_p, a_p + dir_p * largo_p, 0.58, col_peat, true)
	else:
		var a_p0: Vector2 = o.acceso
		var b_p0: Vector2 = o.frente
		var largo_p0 := a_p0.distance_to(b_p0) - margen_fin
		var dir_p0 := a_p0.direction_to(b_p0)
		if largo_p0 > 0.15:
			_franja_terreno(g, a_p0, a_p0 + dir_p0 * largo_p0, 0.65, col_peat, true)
	if tiene_gar:
		for pl: Dictionary in plazas_o:
			var ap: Vector2 = pl.punto
			var bp: Vector2 = pl.entrada_calzada
			var ap_ini := ap
			var loc_ap: Vector2 = (ap - (o.p as Vector2)).rotated(-float(o.giro))
			if loc_ap.y > float(o.tam.y) * 0.5:
				var cand_ini: Vector2 = CatEdif.local_a_mundo_2d(o, Vector2(loc_ap.x, float(o.tam.y) * 0.5 - 0.12))
				if (bp - cand_ini).dot(bp - ap) > 0.0:
					ap_ini = cand_ini
			var l_d := ap_ini.distance_to(bp) - margen_fin
			var d_d := ap_ini.direction_to(bp)
			if l_d > 0.15:
				_franja_terreno(g, ap_ini, ap_ini + d_d * l_d, 1.48, col_veh, true)
	if not g.puntos.is_empty():
		var camino := MeshInstance3D.new()
		camino.name = "CaminoObra"
		camino.mesh = g.malla()
		camino.material_override = camino_mat
		camino_mat.albedo_color = Color.WHITE
		camino_mat.vertex_color_use_as_albedo = true
		camino.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		edificio.add_child(camino)
		camino.global_transform = Transform3D.IDENTITY

func mostrar(o: Dictionary) -> void:
	if modelos.has(o.id):
		modelos[o.id].free()
	var edificio := fabrica.instancia(o)
	modelos[o.id] = edificio
	grupo.add_child(edificio)
	if int(o.etapa) >= 2 and int(o.etapa) <= 4:
		edificio.set_instance_shader_parameter("obra_inicio", juego.tiempo - maxf(0.0, float(o.tiempo) - ciudad.duracion * float(o.etapa - 1) * .25))
	if int(o.etapa) >= 4:
		edificio.set_instance_shader_parameter("edificio_energizado", red_electrica.punto_energizado(o.p))
		_luz_rev_cache = -1
	if o.etapa>=2:
		var cuerpo := StaticBody3D.new()
		var forma := CollisionShape3D.new()
		forma.shape = BoxShape3D.new()
		var alto: float = 3.1*ciudad.MODELOS[o.tipo][2] if o.etapa>2 else .35
		forma.shape.size = Vector3(o.tam.x,alto,o.tam.y)
		forma.position.y = alto*.5
		cuerpo.add_child(forma)
		edificio.add_child(cuerpo)
	_actualizar_camino_obra(o)
