extends Node3D
## Controlador principal del constructor arquitectónico Builder V2 (Sprint 02E.1-C).
##
## Identificador exclusivo: `arquitectura_editor_02e`
##
## Contrato público compartido:
##   func activar(contexto: Dictionary) -> void
##   func desactivar() -> void
##   func esta_activo() -> bool
##   func procesar_evento(evento: InputEvent) -> bool
##   func cancelar_operacion() -> void
##   func exportar_estado() -> Dictionary
##   func importar_estado(datos: Dictionary) -> void
##   func deshacer() -> void
##   func rehacer() -> void
##
## Señales:
##   signal estado_cambiado()
##   signal construccion_confirmada(datos: Dictionary)
##   signal seleccion_cambiada(datos: Dictionary)
##   signal cancelacion_solicitada()
##   signal mensaje_estado(texto: String, nivel: String)

const ID_MODULO := "arquitectura_editor_02e"

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Cercos = preload("res://world/urbanismo/arquitectura_editor/cercos_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Historial = preload("res://world/urbanismo/arquitectura_editor/historial_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Adaptador = preload("res://world/urbanismo/arquitectura_editor/adaptador_mundo.gd")
const TerrenoMod = preload("res://world/urbanismo/arquitectura_editor/terreno_mod_arq.gd")
const RegUrbano = preload("res://world/urbanismo/arquitectura_editor/registro_urbano_arq.gd")

signal estado_cambiado()
signal medida_cambiada(texto: String, valida: bool)
signal construccion_confirmada(datos: Dictionary)
signal seleccion_cambiada(datos: Dictionary)
signal cancelacion_solicitada()
signal mensaje_estado(texto: String, nivel: String)
signal solicitud_camara_superior(activa: bool)

const UMBRAL_ARRASTRE_PX := 6.0

var estilo_cerco := Cercos.Cierres.PANDERETA
var puerta_cerco := ""
var adaptador := Adaptador.new()
var historial := Historial.new()
var terreno_mod: RefCounted = null
var _terreno_visual: Node3D = null
var _bosque_ref: Node3D = null
var _obras_ref: RefCounted = null
var _ciudad_ref: RefCounted = null
var _nodo_preview_terreno := MeshInstance3D.new()

var activo := false
var doc: Dictionary = {}
var viviendas_guardadas: Array[Dictionary] = []

# Herramienta activa (organizada según Builder V2)
var categoria := "PAREDES" # SELECCIONAR|PAREDES|HABITACIONES|CIMIENTOS|PUERTAS|VENTANAS|SUELOS|PINTURA|ESCALERAS|TECHOS|EXTERIOR|PLANOS|DEMOLICION|PARCELA
var subherramienta := "recta"
var nivel_activo := 0
var mostrar_techo := true
var modo_techo := "visible" # "visible"|"semitransparente"|"oculto"
var modo_paredes := "completas" # completas|recortadas|semitransparentes|ocultas
var solo_planta_activa := false
var camara_superior_activa := false
var longitud_objetivo := 0.0
var mostrar_grid := true
var activar_grid := true
var paso_grid := 0.50
var mostrar_medidas := true
var restriccion_angular := false
var rotacion_actual := 0.0
var mostrar_debug_geometria := false
var modo_vista_realista := false

# Parámetros de construcción
var mat_muro_ext := "estuco"
var color_muro_ext := Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO)
var mat_muro_int := "pintura_lisa"
var color_muro_int := Color(0.90, 0.88, 0.84, Materiales.TIPO_PINTURA)
var altura_muro_act := 2.7
var grosor_muro_act := 0.18
var mat_suelo_act := "madera"
var radio_pincel_suelo := 1.4
var mat_ext_act := "hormigon"
var mat_techo_act := "teja"
var color_techo_act := Color(0.52, 0.30, 0.22, Materiales.TIPO_TEJA)
var tipo_techo_act := "dos_aguas"
var pendiente_techo_act := 24.0
var alero_techo_act := 0.45
var tipo_puerta_act := "principal"
var invertir_puerta_act := false
var tipo_ventana_act := "mediana"
var tipo_escalera_act := "recta"
var tipo_ext_act := "terraza"
var categoria_hab_act := "living"
var paleta_act := "suburbana"
var color_pintura_act := Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO)
var mat_pintura_act := "estuco"

# Callback opcional de protección de UI: func(screen_pos: Vector2) -> bool
var verificar_ui_cb: Callable = Callable()

# Selección y manipulación directa
var seleccion: Dictionary = {} # {"tipo": "pared"|"abertura"|"habitacion"|"escalera"|"techo"|"superficie_ext"|"elemento_ext", "id": String}
var _punto_ancla := Vector2.INF
var _poligono_temp := PackedVector2Array()
var _hover_local := Vector2.INF
var _hover_raw := Vector2.INF
var _hover_valido := true
var _cache_cubierta := {}
var _en_lote := false
var _mensaje_estado := ""
var _nivel_mensaje := "info"
var _ultima_medida := ""

# Estado de arrastre fluido
var _arrastrando_izq := false
var _press_screen := Vector2.ZERO
var _press_local := Vector2.INF
var _press_raw := Vector2.INF
var _drag_supero_umbral := false
var _handle_activo := "" # ""|"pared_a"|"pared_b"|"pared_m"|"hab_n"|"hab_s"|"hab_e"|"hab_o"|"abertura"|"vertice_parcela"
var _handle_indice := -1
var _drag_id := ""
var _drag_origen := Vector2.INF
var _drag_hist_guardado := false
var _antes_arrastre: Dictionary = {}

# Nodos 3D agrupados por planta
var _raiz_vivienda := Node3D.new()
var _nodos_planta: Dictionary = {} # nivel -> MeshInstance3D
var _nodos_colision: Dictionary = {} # nivel -> StaticBody3D
var _nodo_techos := MeshInstance3D.new()
var _nodo_grid := MeshInstance3D.new()
var _nodo_borde := MeshInstance3D.new()
var _nodo_preview := MeshInstance3D.new()
var _nodo_seleccion := MeshInstance3D.new()
var _nodo_handles := MeshInstance3D.new()
var _nodo_referencia := MeshInstance3D.new()
var _nodo_debug := MeshInstance3D.new()
var _nodo_guias_overlay := MeshInstance3D.new()
var _nodos_finalizados: Dictionary = {} # doc_id -> Node3D
var _tiempo_sync_entorno := 0.0
var _mat_debug := StandardMaterial3D.new()
var _mat_handles := StandardMaterial3D.new()
var _mat_guias := StandardMaterial3D.new()
var _mat_transp := StandardMaterial3D.new()


func _init() -> void:
	name = "ConstructorArquitectura02E"
	_raiz_vivienda.name = "ViviendaActiva"
	add_child(_raiz_vivienda)

	_nodo_techos.name = "Techumbres"
	_nodo_techos.material_override = Materiales.material_arquitectura()
	_raiz_vivienda.add_child(_nodo_techos)

	_nodo_grid.name = "Cuadricula"
	_nodo_grid.material_override = Materiales.material_grid()
	_nodo_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz_vivienda.add_child(_nodo_grid)

	_nodo_borde.name = "BordeParcela"
	_nodo_borde.material_override = Materiales.material_parcela_borde(true)
	_nodo_borde.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz_vivienda.add_child(_nodo_borde)

	_nodo_referencia.name = "ReferenciaPlantaInf"
	_nodo_referencia.material_override = Materiales.material_referencia_planta()
	_nodo_referencia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz_vivienda.add_child(_nodo_referencia)

	_nodo_preview.name = "Previsualizacion"
	_nodo_preview.material_override = Materiales.material_preview_ok()
	_nodo_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz_vivienda.add_child(_nodo_preview)

	_nodo_seleccion.name = "Seleccion"
	_nodo_seleccion.material_override = Materiales.material_seleccion()
	_nodo_seleccion.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz_vivienda.add_child(_nodo_seleccion)

	_mat_handles.albedo_color = Color(1.0, 0.80, 0.22, 0.96)
	_mat_handles.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_handles.no_depth_test = true
	_mat_handles.render_priority = 8
	_nodo_handles.name = "HandlesEdicion"
	_nodo_handles.material_override = _mat_handles
	_nodo_handles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz_vivienda.add_child(_nodo_handles)

	_mat_debug.vertex_color_use_as_albedo = true
	_mat_debug.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_debug.no_depth_test = true
	_mat_debug.render_priority = 9
	_nodo_debug.name = "DebugGeometria"
	_nodo_debug.material_override = _mat_debug
	_nodo_debug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nodo_debug.visible = false
	_raiz_vivienda.add_child(_nodo_debug)

	_nodo_preview_terreno.name = "PreviewTerreno"
	_nodo_preview_terreno.visible = false
	_raiz_vivienda.add_child(_nodo_preview_terreno)

	_mat_guias.vertex_color_use_as_albedo = true
	_mat_guias.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_guias.no_depth_test = true
	_mat_guias.render_priority = 6
	_mat_guias.cull_mode = BaseMaterial3D.CULL_DISABLED
	_nodo_guias_overlay.name = "GuiasOverlay"
	_nodo_guias_overlay.material_override = _mat_guias
	_nodo_guias_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz_vivienda.add_child(_nodo_guias_overlay)

	_mat_transp.albedo_color = Color(0.86, 0.88, 0.90, 0.30)
	_mat_transp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_transp.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_transp.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_transp.roughness = 0.72

	set_process(false)
	set_process_unhandled_input(false)


# --- Contrato público compartido (`arquitectura_editor_02e`) ---

func activar(contexto: Dictionary) -> void:
	adaptador.configurar(contexto)
	if contexto.has("terreno_mod") and contexto["terreno_mod"] != null:
		terreno_mod = contexto["terreno_mod"]
	if contexto.has("terreno_visual") and contexto["terreno_visual"] is Node3D:
		_terreno_visual = contexto["terreno_visual"]
	if contexto.has("bosque") and contexto["bosque"] is Node3D:
		_bosque_ref = contexto["bosque"]
	if contexto.has("obras") and contexto["obras"] != null:
		_obras_ref = contexto["obras"]
	if contexto.has("ciudad") and contexto["ciudad"] != null:
		_ciudad_ref = contexto["ciudad"]
	if _nodo_preview_terreno.material_override == null:
		var mat_pt := StandardMaterial3D.new()
		mat_pt.vertex_color_use_as_albedo = true
		mat_pt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_pt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat_pt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat_pt.no_depth_test = true
		mat_pt.render_priority = 3
		_nodo_preview_terreno.material_override = mat_pt
		_nodo_preview_terreno.visible = false
	if adaptador.mundo != null and get_parent() != adaptador.mundo:
		if get_parent() != null:
			get_parent().remove_child(self)
		adaptador.mundo.add_child(self)
	if doc.is_empty():
		var origen := Vector3.ZERO
		if adaptador.terreno != null or adaptador.altura_terreno_cb.is_valid():
			origen.y = adaptador.altura_en(0.0, 0.0)
		doc = Datos.crear_documento("Mi vivienda", origen, 0.0, 16.0, 20.0, origen.y)
		Topo.recalcular_todo(doc)
	activo = true
	_nodo_preview.visible = true
	visible = true
	_raiz_vivienda.visible = true
	set_process(true)
	# Si un gestor central distribuye eventos, desactivar _unhandled_input duplicado.
	set_process_unhandled_input(not adaptador.entrada_gestionada)
	reconstruir_todo()
	_emitir_mensaje("Listo para construir", "info")
	estado_cambiado.emit()


func desactivar() -> void:
	activo = false
	_raiz_vivienda.visible = false
	cancelar_operacion()
	_nodo_grid.visible = false
	_nodo_borde.visible = false
	_nodo_preview.visible = false
	_nodo_preview_terreno.visible = false
	_nodo_guias_overlay.visible = false
	_nodo_seleccion.visible = false
	_nodo_handles.visible = false
	_nodo_debug.visible = false
	set_process(false)
	set_process_unhandled_input(false)
	estado_cambiado.emit()


func esta_activo() -> bool:
	return activo


func cancelar_operacion() -> void:
	if _drag_hist_guardado and not _antes_arrastre.is_empty():
		doc = _antes_arrastre
		_antes_arrastre = {}
		reconstruir_todo()
	_cancelar_trazo()
	_arrastrando_izq = false
	_drag_supero_umbral = false
	_handle_activo = ""
	_drag_id = ""
	_drag_hist_guardado = false
	_emitir_mensaje("", "info")
	estado_cambiado.emit()


func _emitir_mensaje(texto: String, nivel := "info") -> void:
	_mensaje_estado = texto
	_nivel_mensaje = nivel
	mensaje_estado.emit(texto, nivel)


func exportar_estado() -> Dictionary:
	var lista_v: Array = []
	for d: Dictionary in viviendas_guardadas:
		lista_v.append(Datos.a_json_dict(d))
	return {
		"modulo": ID_MODULO,
		"version": Datos.VERSION,
		"documento": Datos.a_json_dict(doc) if not doc.is_empty() else {},
		"viviendas": lista_v,
		"nivel_activo": nivel_activo,
		"mostrar_techo": mostrar_techo,
		"modo_paredes": modo_paredes,
	}


func importar_estado(datos: Dictionary) -> void:
	if datos.is_empty():
		return
	var doc_raw: Variant = datos.get("documento", {})
	if doc_raw is Dictionary and not (doc_raw as Dictionary).is_empty():
		var cargado := Datos.desde_json_dict(doc_raw)
		if bool(Datos.validar_documento(cargado)["ok"]):
			doc = cargado
			Topo.recalcular_todo(doc)
	viviendas_guardadas.clear()
	for v_raw: Variant in datos.get("viviendas", []):
		if v_raw is Dictionary:
			var vd := Datos.desde_json_dict(v_raw)
			if bool(Datos.validar_documento(vd)["ok"]):
				Topo.recalcular_todo(vd)
				viviendas_guardadas.append(vd)
	nivel_activo = clampi(int(datos.get("nivel_activo", 0)), 0, maxi(0, doc.get("plantas", []).size() - 1))
	mostrar_techo = bool(datos.get("mostrar_techo", true))
	modo_paredes = str(datos.get("modo_paredes", "completas"))
	seleccion.clear()
	historial.limpiar()
	reconstruir_todo()
	estado_cambiado.emit()


func deshacer() -> void:
	if not historial.puede_deshacer():
		return
	var prev := historial.deshacer(doc)
	if not prev.is_empty():
		doc = prev
		Topo.recalcular_todo(doc)
		nivel_activo = clampi(nivel_activo, 0, maxi(0, doc.get("plantas", []).size() - 1))
		seleccion.clear()
		reconstruir_todo()
		_emitir_mensaje("Acción deshecha", "info")
		estado_cambiado.emit()


func rehacer() -> void:
	if not historial.puede_rehacer():
		return
	var sig := historial.rehacer(doc)
	if not sig.is_empty():
		doc = sig
		Topo.recalcular_todo(doc)
		nivel_activo = clampi(nivel_activo, 0, maxi(0, doc.get("plantas", []).size() - 1))
		seleccion.clear()
		reconstruir_todo()
		_emitir_mensaje("Acción rehecha", "info")
		estado_cambiado.emit()


# --- Gestión del documento, confirmación en mundo y parcelas ---

func cargar_documento(nuevo_doc: Dictionary, registrar_undo := false) -> void:
	if registrar_undo and not doc.is_empty():
		historial.registrar(doc, "cargar_documento")
	else:
		historial.limpiar()
	doc = Datos.clonar_doc(nuevo_doc)
	Topo.recalcular_todo(doc)
	nivel_activo = clampi(0, 0, maxi(0, doc.get("plantas", []).size() - 1))
	seleccion.clear()
	_mensaje_estado = ""
	_cancelar_trazo()
	_raiz_vivienda.visible = true
	reconstruir_todo()
	estado_cambiado.emit()


## Confirma la vivienda activa como instancia definitiva en el mundo,
## despeja vegetación de forma reversible y guarda en persistencia de mundo.
func confirmar_vivienda(persistir_en_mundo := true) -> Dictionary:
	if doc.is_empty():
		return {"ok": false, "error": "No hay vivienda activa"}
	Topo.recalcular_todo(doc)
	var doc_fin := Datos.clonar_doc(doc)
	doc_fin["metadatos"]["finalizada"] = true
	var doc_id := str(doc_fin.get("id", ""))
	# Reemplazar entrada previa si ya existía (modo re-edición)
	var idx_prev := -1
	for i in viviendas_guardadas.size():
		if str(viviendas_guardadas[i].get("id", "")) == doc_id:
			idx_prev = i
			break
	if idx_prev >= 0:
		viviendas_guardadas[idx_prev] = doc_fin
	else:
		viviendas_guardadas.append(doc_fin)

	instanciar_vivienda_finalizada(doc_fin, false)
	if _ciudad_ref != null:
		RegUrbano.sincronizar_en_ciudad(_ciudad_ref, doc_fin)
	var despejadas := adaptador.despejar_vegetacion(doc_fin, 1.0)
	if persistir_en_mundo:
		Persistencia.guardar_viviendas_mundo(viviendas_guardadas)
	_raiz_vivienda.visible = false
	var resumen := {
		"ok": true,
		"id": doc_id,
		"nombre": doc_fin.get("nombre", "Vivienda"),
		"origen_mundo": doc_fin["parcela"]["origen_mundo"],
		"superficie_m2": consultar_superficie_construida(),
		"celdas_despejadas": despejadas,
	}
	construccion_confirmada.emit(resumen)
	_emitir_mensaje("Vivienda confirmada en el mundo", "ok")
	estado_cambiado.emit()
	return resumen


## Reabre una vivienda personalizada ya confirmada para editarla nuevamente.
func abrir_vivienda_para_edicion(doc_id: String) -> bool:
	for i in viviendas_guardadas.size():
		var vd: Dictionary = viviendas_guardadas[i]
		if str(vd.get("id", "")) == doc_id:
			if _nodos_finalizados.has(doc_id):
				(_nodos_finalizados[doc_id] as Node).queue_free()
				_nodos_finalizados.erase(doc_id)
			cargar_documento(vd, false)
			_raiz_vivienda.visible = true
			_emitir_mensaje("Editando: " + str(vd.get("nombre", "Vivienda")), "info")
			return true
	return false


## Reinstancia cualquier vivienda finalizada cuyo nodo se retiró para editarla
## y cuya edición se canceló sin confirmar (evita casas invisibles con colisión).
func asegurar_nodos_finalizados() -> int:
	var n := 0
	for vd: Dictionary in viviendas_guardadas:
		var vid := str(vd.get("id", ""))
		if vid.is_empty() or _nodos_finalizados.has(vid):
			continue
		instanciar_vivienda_finalizada(vd, false)
		n += 1
	return n


func buscar_vivienda_finalizada_en(mundo_xz: Vector2) -> Dictionary:
	for vd: Dictionary in viviendas_guardadas:
		var local_p := Datos.mundo_a_local_2d(vd, mundo_xz)
		var poli: PackedVector2Array = vd.get("parcela", {}).get("poligono", PackedVector2Array())
		if poli.size() >= 3 and Geometry2D.is_point_in_polygon(local_p, poli):
			return vd
	return {}


func cargar_viviendas_mundo_guardadas() -> int:
	var res := Persistencia.cargar_viviendas_mundo()
	if not bool(res["ok"]):
		return 0
	limpiar_viviendas_finalizadas()
	var n := 0
	for vd: Dictionary in res["viviendas"]:
		instanciar_vivienda_finalizada(vd, true)
		adaptador.despejar_vegetacion(vd, 1.0)
		n += 1
	return n


func nueva_parcela_rect(origen_mundo: Vector3, ancho: float, fondo: float, giro := 0.0, nombre := "Nueva vivienda") -> Dictionary:
	var cota := adaptador.altura_en(origen_mundo.x, origen_mundo.z) if (adaptador.terreno != null or adaptador.altura_terreno_cb.is_valid()) else origen_mundo.y
	var ori := Vector3(origen_mundo.x, cota, origen_mundo.z)
	var nuevo := Datos.crear_documento(nombre, ori, giro, ancho, fondo, cota)
	aplicar_paleta_a_doc(nuevo, paleta_act)
	cargar_documento(nuevo, false)
	return doc


func _validar_parcela_actual(poli_local: PackedVector2Array) -> Dictionary:
	var otros := adaptador.obtener_poligonos_ocupados(int(doc.get("parcela", {}).get("parcela_mundo_id", -1)))
	var val := Topo.validar_parcela(poli_local, otros, doc)
	if not val.ok:
		return val
	var candidato := {"parcela": {"poligono": poli_local}}
	for pl: Dictionary in doc.plantas:
		for muro: Dictionary in pl.paredes:
			if not Topo.segmento_en_parcela(candidato, muro.a, muro.b):
				return {"ok": false, "errores": ["La parcela debe contener los muros existentes"]}
	for cerco: Dictionary in doc.exterior.get("cercos", []):
		if not Topo.segmento_en_parcela(candidato, cerco.a, cerco.b):
			return {"ok": false, "errores": ["La parcela debe contener los cercos existentes"]}
	return val


func establecer_poligono_parcela(poli_local: PackedVector2Array) -> Dictionary:
	var val := _validar_parcela_actual(poli_local)
	if not bool(val["ok"]):
		_emitir_mensaje("; ".join(val["errores"]), "error")
		return val
	historial.registrar(doc, "editar_parcela")
	var poli_ccw := Topo.asegurar_ccw(poli_local)
	doc["parcela"]["poligono"] = poli_ccw
	var f_idx := clampi(int(doc["parcela"].get("frente_indice", 0)), 0, poli_ccw.size() - 1)
	doc["parcela"]["acceso_principal"] = (poli_ccw[f_idx] + poli_ccw[(f_idx + 1) % poli_ccw.size()]) * 0.5
	Topo._actualizar_puntos_cierre(doc)
	reconstruir_todo()
	estado_cambiado.emit()
	return val


func editar_vertice_parcela(indice: int, nueva_pos_local: Vector2) -> Dictionary:
	var poli: PackedVector2Array = doc["parcela"]["poligono"].duplicate()
	if indice < 0 or indice >= poli.size():
		return {"ok": false, "errores": ["Índice fuera de rango"]}
	poli[indice] = nueva_pos_local
	return establecer_poligono_parcela(poli)


func fijar_cota_base(cota: float, altura_cimiento := -1.0) -> void:
	historial.registrar(doc, "cota_base")
	doc["parcela"]["cota_base"] = cota
	doc["parcela"]["origen_mundo"].y = cota
	if altura_cimiento >= 0.1:
		doc["parcela"]["altura_cimiento"] = altura_cimiento
	reconstruir_todo()
	estado_cambiado.emit()


## Devuelve el polígono global XZ para nivelación (huella real de planta 0 o parcela si aún está vacía).
func obtener_huella_global_para_terreno(usar_parcela := false) -> PackedVector2Array:
	var poli_local := PackedVector2Array()
	if not usar_parcela:
		var p0 := Datos.obtener_planta(doc, 0)
		if not p0.is_empty():
			var hs := Topo.huella_real_planta(p0, false)
			if not hs.is_empty():
				poli_local = hs[0]
	if poli_local.size() < 3:
		poli_local = doc["parcela"]["poligono"]
	var out := PackedVector2Array()
	for v: Vector2 in poli_local:
		out.append(Datos.local_a_mundo_2d(doc, v))
	return out


## Analiza desnivel y muestra previsualización no destructiva de excavación/relleno.
func previsualizar_nivelacion(modo: String, cota_custom := INF, margen := 1.5) -> Dictionary:
	if modo == "cancelar":
		_nodo_preview_terreno.visible = false
		return {"ok": true, "cancelado": true}
	var usar_par := (modo == "parcela")
	var poli := obtener_huella_global_para_terreno(usar_par)
	var m_eff := 0.0 if usar_par else maxf(0.0, margen)
	var analisis := TerrenoMod.analizar_zona(adaptador.terreno, _ciudad_ref, poli, cota_custom, str(doc.get("id", "")), m_eff)
	if bool(analisis.get("ok", false)):
		var cota_obj := float(analisis["cota_objetivo"])
		_nodo_preview_terreno.mesh = TerrenoMod.construir_preview_nivelacion(analisis, cota_obj)
		_nodo_preview_terreno.visible = true
	return analisis


## Aplica la estrategia elegida de implantación:
##   "cimientos" | "aplanar" | "radier" | "parcela" | "cancelar"
func preparar_terreno_vivienda(modo: String, cota_custom := INF, margen := 1.5, talud := 2.8) -> Dictionary:
	_nodo_preview_terreno.visible = false
	if modo == "cancelar":
		return {"ok": false, "cancelado": true}
	var usar_par := (modo == "parcela")
	var poli := obtener_huella_global_para_terreno(usar_par)
	var m_eff := 0.0 if usar_par else maxf(0.0, margen)
	var analisis := TerrenoMod.analizar_zona(adaptador.terreno, _ciudad_ref, poli, cota_custom, str(doc.get("id", "")), m_eff)
	if not bool(analisis.get("ok", false)):
		return analisis
	historial.registrar(doc, "preparar_terreno")
	var cota_obj := float(analisis["cota_objetivo"])
	var c_max := float(analisis["cota_max"])
	var c_min := float(analisis["cota_min"])

	if modo == "cimientos":
		# Elevar piso 0 por encima del vértice más alto de la huella (+0.16 m margen) para que
		# el terreno jamás traspase el suelo interior ni en pendientes del 30%.
		var cota_segura := c_max + 0.16 if not is_finite(cota_custom) else maxf(cota_custom, c_max + 0.12)
		doc["parcela"]["modo_nivelacion"] = "cimientos"
		doc["parcela"]["radier_activo"] = false
		doc["parcela"]["cota_base"] = cota_segura
		doc["parcela"]["origen_mundo"].y = cota_segura
		doc["parcela"]["altura_cimiento"] = maxf(0.35, cota_segura - c_min + 0.25)
		reconstruir_todo()
		estado_cambiado.emit()
		return {"ok": true, "modo": modo, "cota_base": cota_segura, "analisis": analisis}

	if terreno_mod == null:
		terreno_mod = TerrenoMod.new()
	var herr := "radier" if modo == "radier" else "aplanar"
	var modo_sel := "parcela" if usar_par else "huella_margen"
	var op := TerrenoMod.crear_operacion(herr, modo_sel, poli, cota_obj, m_eff, talud, 1.0, true, str(doc.get("id", "")))
	var res_op: Dictionary = terreno_mod.call("aplicar_operacion", op, adaptador.terreno, _terreno_visual, _bosque_ref, _obras_ref, _ciudad_ref, true)
	if not bool(res_op.get("ok", false)):
		return res_op
	var cota_piso := cota_obj + (0.14 if modo == "radier" else 0.08)
	doc["parcela"]["modo_nivelacion"] = modo
	doc["parcela"]["radier_activo"] = (modo == "radier")
	doc["parcela"]["radier_margen"] = maxf(0.4, m_eff)
	doc["parcela"]["cota_base"] = cota_piso
	doc["parcela"]["origen_mundo"].y = cota_piso
	var op_ids: Array = doc["parcela"].get("terreno_op_ids", [])
	op_ids.append(str(res_op["id"]))
	doc["parcela"]["terreno_op_ids"] = op_ids
	reconstruir_todo()
	estado_cambiado.emit()
	return {"ok": true, "modo": modo, "cota_base": cota_piso, "op_id": res_op["id"], "analisis": analisis, "tiempo_ms": res_op.get("tiempo_ms", 0.0)}


func fijar_acceso_principal(pos_local: Vector2) -> void:
	historial.registrar(doc, "acceso_principal")
	doc["parcela"]["acceso_principal"] = pos_local
	Topo._actualizar_puntos_cierre(doc)
	reconstruir_todo()
	estado_cambiado.emit()


func fijar_acceso_vehicular(pos_local: Vector2, activo_veh := true) -> void:
	historial.registrar(doc, "acceso_vehicular")
	doc["parcela"]["acceso_vehicular"] = pos_local
	doc["parcela"]["tiene_acceso_vehicular"] = activo_veh
	Topo._actualizar_puntos_cierre(doc)
	reconstruir_todo()
	estado_cambiado.emit()


func vincular_parcela_mundo(solar_info: Dictionary) -> void:
	if solar_info.is_empty():
		return
	var tam: Vector2 = solar_info.get("tam", Vector2(14.0, 18.0))
	var ori: Vector3 = solar_info.get("origen_mundo", Vector3.ZERO)
	var giro := float(solar_info.get("giro", 0.0))
	var nuevo := Datos.crear_documento(str(doc.get("nombre", "Vivienda")), ori, giro, tam.x, tam.y, ori.y)
	nuevo["parcela"]["parcela_mundo_id"] = int(solar_info.get("id", -1))
	aplicar_paleta_a_doc(nuevo, paleta_act)
	cargar_documento(nuevo, true)


# --- APIs de paredes y habitaciones ---

func _error_limites() -> Dictionary:
	var msg := "El trazado sale de la parcela"
	_emitir_mensaje(msg, "error")
	return {"ok": false, "error": msg, "ids": []}


func agregar_pared(a: Vector2, b: Vector2, nivel := -1, altura := -1.0, grosor := -1.0, mat_ext := "", color_ext := Color(-1, -1, -1, -1), mat_int := "", color_int := Color(-1, -1, -1, -1)) -> Dictionary:
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return {"ok": false, "error": "Planta inexistente"}
	if not Topo.segmento_en_parcela(doc, a, b):
		return _error_limites()
	historial.registrar(doc, "agregar_pared")
	var alt := altura_muro_act if altura <= 0.0 else altura
	var gr := grosor_muro_act if grosor <= 0.0 else grosor
	var me := mat_muro_ext if mat_ext.is_empty() else mat_ext
	var ce := color_muro_ext if color_ext.r < 0.0 else Materiales.aplicar_alfa_muro(me, color_ext)
	var mi := mat_muro_int if mat_int.is_empty() else mat_int
	var ci := color_muro_int if color_int.r < 0.0 else Materiales.aplicar_alfa_muro(mi, color_int)
	var res := Topo.insertar_pared(doc, pl, a, b, alt, gr, me, ce, mi, ci)
	if bool(res["ok"]):
		_mensaje_estado = ""
		Topo.recalcular_habitaciones(doc, pl)
		reconstruir_planta(n)
		reconstruir_techos_si_auto()
		construccion_confirmada.emit({"tipo": "pared", "nivel": n, "ids": res["ids"]})
		estado_cambiado.emit()
	else:
		historial.deshacer(doc)
		_emitir_mensaje(str(res.get("error", "Error al trazar pared")), "error")
	return res


func agregar_rectangulo_paredes(a: Vector2, b: Vector2, nivel := -1, altura := -1.0, grosor := -1.0, mat_ext := "", color_ext := Color(-1, -1, -1, -1)) -> Dictionary:
	var x0 := minf(a.x, b.x)
	var x1 := maxf(a.x, b.x)
	var z0 := minf(a.y, b.y)
	var z1 := maxf(a.y, b.y)
	if x1 - x0 < 0.5 or z1 - z0 < 0.5:
		return {"ok": false, "error": "Rectángulo demasiado pequeño"}
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return {"ok": false, "error": "Planta inexistente"}
	if not Topo.contorno_en_parcela(doc, Topo.rect_poligono((a + b) * 0.5, x1 - x0, z1 - z0)):
		return _error_limites()
	historial.registrar(doc, "agregar_habitacion_rect")
	var alt := altura_muro_act if altura <= 0.0 else altura
	var gr := grosor_muro_act if grosor <= 0.0 else grosor
	var me := mat_muro_ext if mat_ext.is_empty() else mat_ext
	var ce := color_muro_ext if color_ext.r < 0.0 else Materiales.aplicar_alfa_muro(me, color_ext)
	var esquinas := [Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)]
	var ids: Array[String] = []
	for i in 4:
		var r := Topo.insertar_pared(doc, pl, esquinas[i], esquinas[(i + 1) % 4], alt, gr, me, ce, mat_muro_int, color_muro_int)
		for id_m: String in r.get("ids", []):
			ids.append(id_m)
	Topo.recalcular_habitaciones(doc, pl)
	reconstruir_planta(n)
	reconstruir_techos_si_auto()
	construccion_confirmada.emit({"tipo": "habitacion_rect", "nivel": n, "ids": ids})
	estado_cambiado.emit()
	return {"ok": not ids.is_empty(), "ids": ids}


func crear_habitacion_rect(a: Vector2, b: Vector2, categoria_hab := "", mat_suelo := "", nivel := -1) -> Dictionary:
	var n := nivel_activo if nivel < 0 else nivel
	var res := agregar_rectangulo_paredes(a, b, n)
	if not bool(res["ok"]):
		return res
	var centro := (a + b) * 0.5
	var pl := Datos.obtener_planta(doc, n)
	var hab := _buscar_habitacion_en(centro, pl)
	if not hab.is_empty():
		var cat := categoria_hab_act if categoria_hab.is_empty() else categoria_hab
		var ms := mat_suelo_act if mat_suelo.is_empty() else mat_suelo
		configurar_habitacion(str(hab["id"]), cat, "", ms)
		seleccion = {"tipo": "habitacion", "id": hab["id"]}
		seleccion_cambiada.emit(seleccion)
		return {"ok": true, "id": hab["id"], "ids_paredes": res["ids"]}
	return res


func agregar_poligono_paredes(pts: PackedVector2Array, nivel := -1, cerrar := true) -> Dictionary:
	if pts.size() < 2:
		return {"ok": false, "error": "Se necesitan al menos 2 puntos"}
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return {"ok": false, "error": "Planta inexistente"}
	if not Topo.contorno_en_parcela(doc, pts, cerrar):
		return _error_limites()
	historial.registrar(doc, "agregar_poligono_paredes")
	var total := pts.size() if cerrar and pts.size() >= 3 else pts.size() - 1
	var ids: Array[String] = []
	for i in total:
		var r := Topo.insertar_pared(doc, pl, pts[i], pts[(i + 1) % pts.size()], altura_muro_act, grosor_muro_act, mat_muro_ext, color_muro_ext, mat_muro_int, color_muro_int)
		for id_m: String in r.get("ids", []):
			ids.append(id_m)
	Topo.recalcular_habitaciones(doc, pl)
	reconstruir_planta(n)
	reconstruir_techos_si_auto()
	construccion_confirmada.emit({"tipo": "poligono_paredes", "nivel": n, "ids": ids})
	estado_cambiado.emit()
	return {"ok": not ids.is_empty(), "ids": ids}


func mover_vertice_pared(origen: Vector2, destino: Vector2, nivel := -1, guardar_undo := true) -> int:
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return 0
	for muro: Dictionary in pl.paredes:
		if (muro.a as Vector2).distance_to(origen) < 0.05 or (muro.b as Vector2).distance_to(origen) < 0.05:
			var otro: Vector2 = muro.b if (muro.a as Vector2).distance_to(origen) < 0.05 else muro.a
			if not Topo.segmento_en_parcela(doc, otro, destino) or otro.distance_to(destino) < Topo.MIN_LONG_PARED:
				return 0
	if guardar_undo:
		historial.registrar(doc, "mover_vertice")
	var movidas := Topo.mover_vertice(pl, origen, destino)
	if movidas > 0:
		Topo.recalcular_habitaciones(doc, pl)
		reconstruir_planta(n)
		reconstruir_techos_si_auto()
		_actualizar_handles()
		estado_cambiado.emit()
	return movidas


## Desplaza una pared completa adaptando los extremos de paredes conectadas.
func mover_pared(pared_id: String, delta_xy: Vector2, guardar_undo := true) -> bool:
	var info := Datos.buscar_pared(doc, pared_id)
	if info.is_empty():
		return false
	var pl: Dictionary = info["planta"]
	var m: Dictionary = info["pared"]
	var a_old: Vector2 = m["a"]
	var b_old: Vector2 = m["b"]
	if not Topo.segmento_en_parcela(doc, a_old + delta_xy, b_old + delta_xy):
		return false
	if guardar_undo:
		historial.registrar(doc, "mover_pared")
	var a_new := a_old + delta_xy
	var b_new := b_old + delta_xy
	Topo.mover_vertice(pl, a_old, a_new)
	Topo.mover_vertice(pl, b_old, b_new)
	Topo.recalcular_habitaciones(doc, pl)
	reconstruir_planta(int(pl["nivel"]))
	reconstruir_techos_si_auto()
	_actualizar_handles()
	estado_cambiado.emit()
	return true


func ajustar_propiedades_pared(pared_id: String, grosor := -1.0, altura := -1.0) -> bool:
	var info := Datos.buscar_pared(doc, pared_id)
	if info.is_empty():
		return false
	historial.registrar(doc, "propiedades_pared")
	var m: Dictionary = info["pared"]
	if grosor >= 0.08:
		m["grosor"] = clampf(grosor, 0.08, 0.60)
	if altura >= 1.5:
		m["altura"] = clampf(altura, 1.5, 5.5)
	reconstruir_planta(int(info["planta"]["nivel"]))
	reconstruir_techos_si_auto()
	estado_cambiado.emit()
	return true


func dividir_pared(pared_id: String, t := 0.5) -> Array[String]:
	var info := Datos.buscar_pared(doc, pared_id)
	if info.is_empty():
		return []
	historial.registrar(doc, "dividir_pared")
	var pl: Dictionary = info["planta"]
	var res := Topo.dividir_pared(doc, pl, pared_id, t)
	if not res.is_empty():
		Topo.recalcular_habitaciones(doc, pl)
		reconstruir_planta(int(pl["nivel"]))
		estado_cambiado.emit()
	return res


# --- Sistema de suelos sin superposición (C3) ---

func pintar_suelo_habitacion(hab_id: String, material := "", color := Color(-1, -1, -1, -1)) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	var h: Dictionary = info["habitacion"]
	var pl: Dictionary = info["planta"]
	var mat := mat_suelo_act if material.is_empty() else material
	var col := Materiales.color_suelo(mat) if color.r < 0.0 else Materiales.aplicar_alfa_suelo(mat, color)
	historial.registrar(doc, "pintar_suelo_habitacion")
	h["material_suelo"] = mat
	h["color_suelo"] = col
	Topo.pintar_acabado_suelo(doc, pl, h["poligono"], mat, col, true)
	reconstruir_planta(int(pl["nivel"]))
	estado_cambiado.emit()
	return true


func pintar_suelo_area(poli_local: PackedVector2Array, material := "", color := Color(-1, -1, -1, -1), nivel := -1) -> Dictionary:
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty() or poli_local.size() < 3:
		return {"ok": false, "error": "Área de suelo inválida"}
	var mat := mat_suelo_act if material.is_empty() else material
	var col := Materiales.color_suelo(mat) if color.r < 0.0 else Materiales.aplicar_alfa_suelo(mat, color)
	historial.registrar(doc, "pintar_suelo_area")
	var piezas := Topo.pintar_acabado_suelo(doc, pl, poli_local, mat, col, true)
	if piezas == 0:
		historial.deshacer(doc)
		_emitir_mensaje("El área debe estar dentro de una habitación", "error")
		return {"ok": false, "error": "Fuera del interior de habitaciones"}
	reconstruir_planta(n)
	estado_cambiado.emit()
	return {"ok": true, "piezas": piezas}


func restaurar_suelo_habitacion(hab_id: String) -> bool:
	var pal: Dictionary = Materiales.PALETAS_CHILENAS.get(paleta_act, Materiales.PALETAS_CHILENAS["suburbana"])
	return pintar_suelo_habitacion(hab_id, str(pal["suelo_mat"]))


## Compatibilidad con API de Sprint 02E-C: ahora delega al sistema no solapado.
func agregar_suelo_poligono(poli: PackedVector2Array, material := "", color := Color(-1, -1, -1, -1), nivel := -1, habitacion_id := "") -> Dictionary:
	if not habitacion_id.is_empty():
		var ok := pintar_suelo_habitacion(habitacion_id, material, color)
		return {"ok": ok, "id": habitacion_id}
	var res := pintar_suelo_area(poli, material, color, nivel)
	if bool(res["ok"]):
		return res
	# Si la llamada vino de un test C1 antes de cerrar una habitación, permitir registrar en acabados_suelo.
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty() or poli.size() < 3:
		return {"ok": false, "error": "Suelo inválido"}
	var mat := mat_suelo_act if material.is_empty() else material
	var col := Materiales.color_suelo(mat) if color.r < 0.0 else Materiales.aplicar_alfa_suelo(mat, color)
	historial.registrar(doc, "agregar_suelo")
	Topo.pintar_acabado_suelo(doc, pl, poli, mat, col, false)
	reconstruir_planta(n)
	estado_cambiado.emit()
	return {"ok": true}


func configurar_habitacion(hab_id: String, categoria_nueva := "", nombre_nuevo := "", material_suelo := "", color_suelo := Color(-1, -1, -1, -1)) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	historial.registrar(doc, "configurar_habitacion")
	var h: Dictionary = info["habitacion"]
	var pl: Dictionary = info["planta"]
	if not categoria_nueva.is_empty():
		h["categoria"] = categoria_nueva
		if nombre_nuevo.is_empty():
			h["nombre"] = str(Datos.NOMBRES_CATEGORIA.get(categoria_nueva, categoria_nueva.capitalize()))
	if not nombre_nuevo.is_empty():
		h["nombre"] = nombre_nuevo
	if not material_suelo.is_empty():
		h["material_suelo"] = material_suelo
		var col_s := Materiales.color_suelo(material_suelo) if color_suelo.r < 0.0 else Materiales.aplicar_alfa_suelo(material_suelo, color_suelo)
		h["color_suelo"] = col_s
		Topo.pintar_acabado_suelo(doc, pl, h["poligono"], material_suelo, col_s, true)
	elif color_suelo.r >= 0.0:
		var col_s2 := Materiales.aplicar_alfa_suelo(str(h.get("material_suelo", "hormigon")), color_suelo)
		h["color_suelo"] = col_s2
		Topo.pintar_acabado_suelo(doc, pl, h["poligono"], str(h.get("material_suelo", "hormigon")), col_s2, true)
	Topo._sincronizar_acabados_con_habitaciones(doc, pl)
	reconstruir_planta(int(pl["nivel"]))
	reconstruir_techos_si_auto()
	estado_cambiado.emit()
	return true


func mover_habitacion(hab_id: String, delta_xy: Vector2) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	var pl: Dictionary = info["planta"]
	var h: Dictionary = info["habitacion"]
	historial.registrar(doc, "mover_habitacion")
	var ya_movidos := {}
	for pid: String in h.get("pared_ids", []):
		var pi := Datos.buscar_pared(doc, pid)
		if pi.is_empty():
			continue
		var m: Dictionary = pi["pared"]
		for pt_v: Vector2 in [m["a"], m["b"]]:
			var kv := Topo._clave_v(pt_v)
			if not ya_movidos.has(kv):
				ya_movidos[kv] = true
				Topo.mover_vertice(pl, pt_v, pt_v + delta_xy)
	Topo.recalcular_habitaciones(doc, pl)
	reconstruir_planta(int(pl["nivel"]))
	reconstruir_techos_si_auto()
	estado_cambiado.emit()
	return true


func duplicar_habitacion(hab_id: String, desplazamiento := Vector2(1.5, 0.0)) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	var h: Dictionary = info["habitacion"]
	var box := Topo.aabb_poligono(h["poligono"])
	var off := Vector2(box.size.x + 0.5, 0.0) if desplazamiento == Vector2(1.5, 0.0) else desplazamiento
	var res := crear_habitacion_rect(box.position + off, box.end + off, str(h["categoria"]), str(h["material_suelo"]), int(info["planta"]["nivel"]))
	return bool(res.get("ok", false))


func rotar_habitacion_90(hab_id: String) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	var pl: Dictionary = info["planta"]
	var h: Dictionary = info["habitacion"]
	var c := Topo.centroide_poligono(h["poligono"])
	historial.registrar(doc, "rotar_habitacion")
	var movidos := {}
	for pid: String in h.get("pared_ids", []):
		var pi := Datos.buscar_pared(doc, pid)
		if pi.is_empty():
			continue
		var m: Dictionary = pi["pared"]
		for pt_v: Vector2 in [m["a"], m["b"]]:
			var kv := Topo._clave_v(pt_v)
			if not movidos.has(kv):
				movidos[kv] = true
				var nr := c + (pt_v - c).rotated(PI * 0.5)
				Topo.mover_vertice(pl, pt_v, nr)
	Topo.recalcular_habitaciones(doc, pl)
	reconstruir_planta(int(pl["nivel"]))
	reconstruir_techos_si_auto()
	estado_cambiado.emit()
	return true


func dividir_habitacion(hab_id: String, horizontal := false) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	var h: Dictionary = info["habitacion"]
	var box := Topo.aabb_poligono(h["poligono"])
	var c := box.get_center()
	var a := Vector2(box.position.x, c.y) if horizontal else Vector2(c.x, box.position.y)
	var b := Vector2(box.end.x, c.y) if horizontal else Vector2(c.x, box.end.y)
	var r := agregar_pared(a, b, int(info["planta"]["nivel"]))
	return bool(r.get("ok", false))


func fusionar_con_contigua(hab_id: String) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	var pl: Dictionary = info["planta"]
	var h: Dictionary = info["habitacion"]
	for pid: String in h.get("pared_ids", []):
		var pi := Datos.buscar_pared(doc, pid)
		if not pi.is_empty() and not bool(pi["pared"].get("es_exterior", true)):
			return eliminar_elemento("pared", pid)
	_emitir_mensaje("No hay una pared compartida interior para fusionar", "warn")
	return false


func eliminar_habitacion(hab_id: String) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	var pl: Dictionary = info["planta"]
	var h: Dictionary = info["habitacion"]
	historial.registrar(doc, "eliminar_habitacion")
	var borrar_ids := {}
	for pid: String in h.get("pared_ids", []):
		var pi := Datos.buscar_pared(doc, pid)
		if not pi.is_empty() and bool(pi["pared"].get("es_exterior", false)):
			borrar_ids[pid] = true
	var keep_m: Array = []
	for m: Dictionary in pl.get("paredes", []):
		if not borrar_ids.has(str(m["id"])):
			keep_m.append(m)
	pl["paredes"] = keep_m
	var keep_a: Array = []
	for ab: Dictionary in pl.get("aberturas", []):
		if not borrar_ids.has(str(ab.get("pared_id", ""))):
			keep_a.append(ab)
	pl["aberturas"] = keep_a
	Topo.recalcular_habitaciones(doc, pl)
	seleccion.clear()
	reconstruir_planta(int(pl["nivel"]))
	reconstruir_techos_si_auto()
	seleccion_cambiada.emit({})
	estado_cambiado.emit()
	return true


# --- Puertas y ventanas (C6) ---

func agregar_abertura(pared_id: String, clase: String, subtipo: String, pos_t := 0.5, ancho := -1.0, alto := -1.0, antepecho := -1.0) -> Dictionary:
	var info := Datos.buscar_pared(doc, pared_id)
	if info.is_empty():
		return {"ok": false, "error": "Pared no encontrada"}
	var pl: Dictionary = info["planta"]
	var pared: Dictionary = info["pared"]
	var ab := Datos.crear_abertura(doc, pared_id, clase, subtipo, pos_t, ancho, alto, antepecho)
	ab["invertir_lado"] = invertir_puerta_act
	var pal: Dictionary = Materiales.PALETAS_CHILENAS.get(paleta_act, Materiales.PALETAS_CHILENAS["suburbana"])
	ab["color_marco"] = pal["marco_color"]
	ab["color_hoja"] = pal["puerta_color"]
	var val := Topo.validar_abertura(pl, pared, float(ab["pos_t"]), float(ab["ancho"]), float(ab["alto"]), float(ab["antepecho"]))
	if not bool(val["ok"]):
		_emitir_mensaje(str(val["error"]), "error")
		return val
	historial.registrar(doc, "agregar_abertura")
	pl["aberturas"].append(ab)
	Topo._actualizar_conectividad_planta(pl)
	reconstruir_planta(int(pl["nivel"]))
	_mensaje_estado = ""
	construccion_confirmada.emit({"tipo": clase, "id": ab["id"], "pared_id": pared_id})
	estado_cambiado.emit()
	return {"ok": true, "id": ab["id"], "abertura": ab}


func alternar_puerta(abertura_id: String) -> bool:
	var info := Datos.buscar_abertura(doc, abertura_id)
	if info.is_empty():
		return false
	var ab: Dictionary = info["abertura"]
	if str(ab.get("clase", "")) != "puerta":
		return false
	historial.registrar(doc, "alternar_puerta")
	ab["abierta"] = not bool(ab.get("abierta", false))
	reconstruir_planta(int(info["planta"]["nivel"]))
	estado_cambiado.emit()
	return bool(ab["abierta"])


func invertir_abertura(abertura_id: String) -> bool:
	var info := Datos.buscar_abertura(doc, abertura_id)
	if info.is_empty():
		return false
	var ab: Dictionary = info["abertura"]
	historial.registrar(doc, "invertir_abertura")
	ab["invertir_lado"] = not bool(ab.get("invertir_lado", false))
	reconstruir_planta(int(info["planta"]["nivel"]))
	estado_cambiado.emit()
	return bool(ab["invertir_lado"])


func mover_abertura(abertura_id: String, nuevo_t: float, guardar_undo := true) -> Dictionary:
	var info := Datos.buscar_abertura(doc, abertura_id)
	if info.is_empty():
		return {"ok": false, "error": "Abertura no encontrada"}
	var ab: Dictionary = info["abertura"]
	var pl: Dictionary = info["planta"]
	var p_info := Datos.buscar_pared(doc, str(ab["pared_id"]))
	if p_info.is_empty():
		return {"ok": false, "error": "Pared asociada no existe"}
	var val := Topo.validar_abertura(pl, p_info["pared"], nuevo_t, float(ab["ancho"]), float(ab["alto"]), float(ab["antepecho"]), abertura_id)
	if not bool(val["ok"]):
		return val
	if guardar_undo:
		historial.registrar(doc, "mover_abertura")
	ab["pos_t"] = clampf(nuevo_t, 0.05, 0.95)
	reconstruir_planta(int(pl["nivel"]))
	estado_cambiado.emit()
	return {"ok": true}


func cambiar_subtipo_abertura(abertura_id: String, nuevo_subtipo: String) -> Dictionary:
	var info := Datos.buscar_abertura(doc, abertura_id)
	if info.is_empty():
		return {"ok": false, "error": "Abertura no encontrada"}
	var ab: Dictionary = info["abertura"]
	var pl: Dictionary = info["planta"]
	var clase := str(ab["clase"])
	var cat: Dictionary = Datos.TIPOS_PUERTA if clase == "puerta" else Datos.TIPOS_VENTANA
	if not cat.has(nuevo_subtipo):
		return {"ok": false, "error": "Subtipo desconocido"}
	var def: Dictionary = cat[nuevo_subtipo]
	var p_info := Datos.buscar_pared(doc, str(ab["pared_id"]))
	var sill := 0.0 if clase == "puerta" else float(def.get("antepecho", 0.9))
	var val := Topo.validar_abertura(pl, p_info["pared"], float(ab["pos_t"]), float(def["ancho"]), float(def["alto"]), sill, abertura_id)
	if not bool(val["ok"]):
		return val
	historial.registrar(doc, "cambiar_abertura")
	ab["subtipo"] = nuevo_subtipo
	ab["ancho"] = float(def["ancho"])
	ab["alto"] = float(def["alto"])
	ab["antepecho"] = sill
	reconstruir_planta(int(pl["nivel"]))
	estado_cambiado.emit()
	return {"ok": true}


func ajustar_dimensiones_abertura(abertura_id: String, ancho: float, alto: float, antepecho := -1.0) -> Dictionary:
	var info := Datos.buscar_abertura(doc, abertura_id)
	if info.is_empty():
		return {"ok": false, "error": "Abertura no encontrada"}
	var ab: Dictionary = info["abertura"]
	var pl: Dictionary = info["planta"]
	var p_info := Datos.buscar_pared(doc, str(ab["pared_id"]))
	var sill := 0.0 if str(ab["clase"]) == "puerta" else (antepecho if antepecho >= 0.0 else float(ab["antepecho"]))
	var val := Topo.validar_abertura(pl, p_info["pared"], float(ab["pos_t"]), ancho, alto, sill, abertura_id)
	if not bool(val["ok"]):
		return val
	historial.registrar(doc, "redimensionar_abertura")
	ab["ancho"] = ancho
	ab["alto"] = alto
	ab["antepecho"] = sill
	reconstruir_planta(int(pl["nivel"]))
	estado_cambiado.emit()
	return {"ok": true}


# --- Plantas ---

func agregar_planta(copiar_inferior := false) -> Dictionary:
	var plantas: Array = doc["plantas"]
	var nuevo_nivel := plantas.size()
	historial.registrar(doc, "agregar_planta")
	var nueva := Datos.crear_planta(doc, nuevo_nivel, altura_muro_act, 0.22)
	seleccion.clear()
	_cancelar_trazo()
	if copiar_inferior and nuevo_nivel > 0:
		var inf := Datos.obtener_planta(doc, nuevo_nivel - 1)
		if not inf.is_empty():
			var mapa_ids: Dictionary = {}
			for m: Dictionary in inf.get("paredes", []):
				var mc: Dictionary = m.duplicate(true)
				var old_id := str(m["id"])
				mc["id"] = Datos.nuevo_id(doc, "m")
				mapa_ids[old_id] = mc["id"]
				nueva["paredes"].append(mc)
			for ab: Dictionary in inf.get("aberturas", []):
				if str(ab.get("clase", "")) == "ventana" and mapa_ids.has(str(ab["pared_id"])):
					var abc: Dictionary = ab.duplicate(true)
					abc["id"] = Datos.nuevo_id(doc, "a")
					abc["pared_id"] = mapa_ids[str(ab["pared_id"])]
					nueva["aberturas"].append(abc)
	plantas.append(nueva)
	Topo.recalcular_habitaciones(doc, nueva)
	nivel_activo = nuevo_nivel
	reconstruir_techos_si_auto()
	reconstruir_todo()
	estado_cambiado.emit()
	return nueva


func eliminar_planta(nivel: int) -> bool:
	var plantas: Array = doc["plantas"]
	if nivel <= 0 or nivel >= plantas.size():
		return false
	historial.registrar(doc, "eliminar_planta")
	plantas.remove_at(nivel)
	# Las escaleras que llegaban al nivel eliminado ya no conectan las mismas plantas.
	plantas[nivel - 1].escaleras.clear()
	for i in plantas.size():
		plantas[i]["nivel"] = i
		for esc: Dictionary in plantas[i].escaleras:
			esc.nivel_origen = i
			esc.nivel_destino = i + 1
	nivel_activo = clampi(nivel_activo, 0, plantas.size() - 1)
	seleccion.clear()
	_cancelar_trazo()
	for t: Dictionary in doc.techumbres.duplicate():
		if int(t.nivel_base) == nivel and not t.automatico:
			doc.techumbres.erase(t)
		elif int(t.nivel_base) > nivel:
			t.nivel_base -= 1
	Topo.recalcular_todo(doc)
	reconstruir_techos_si_auto()
	reconstruir_todo()
	estado_cambiado.emit()
	return true


func ajustar_altura_planta(nivel: int, nueva_altura: float) -> void:
	var pl := Datos.obtener_planta(doc, nivel)
	if pl.is_empty():
		return
	historial.registrar(doc, "altura_planta")
	var alt := clampf(nueva_altura, 2.2, 5.0)
	pl["altura_muro"] = alt
	for m: Dictionary in pl.get("paredes", []):
		m["altura"] = alt
	Topo.recalcular_todo(doc)
	reconstruir_todo()
	estado_cambiado.emit()


func ajustar_espesor_losa(nivel: int, nuevo_espesor: float) -> void:
	var pl := Datos.obtener_planta(doc, nivel)
	if pl.is_empty():
		return
	historial.registrar(doc, "espesor_losa")
	pl["espesor_losa"] = clampf(nuevo_espesor, 0.16, 0.42)
	Topo.recalcular_todo(doc)
	reconstruir_todo()
	estado_cambiado.emit()


## Crea un piso superior copiando únicamente los muros perimetrales exteriores de la planta inferior.
func agregar_planta_perimetro() -> Dictionary:
	var nueva := agregar_planta(false)
	calcar_perimetro_inferior(int(nueva.get("nivel", nivel_activo)))
	return nueva


## Copia en `nivel_destino` solo los muros perimetrales exteriores de la planta inmediatamente inferior.
func calcar_perimetro_inferior(nivel_destino := -1) -> Dictionary:
	var n_dst := nivel_activo if nivel_destino < 0 else nivel_destino
	if n_dst <= 0:
		return {"ok": false, "error": "Solo aplica en pisos superiores"}
	var pl_dst := Datos.obtener_planta(doc, n_dst)
	var pl_inf := Datos.obtener_planta(doc, n_dst - 1)
	if pl_dst.is_empty() or pl_inf.is_empty():
		return {"ok": false, "error": "Planta inferior no disponible"}
	var huellas := Topo.huella_real_planta(pl_inf, false)
	historial.registrar(doc, "calcar_perimetro_inferior")
	var agregados := 0
	var me := mat_muro_ext
	var ce := color_muro_ext
	if not pl_inf.get("paredes", []).is_empty():
		me = str(pl_inf["paredes"][0].get("material_ext", me))
		ce = pl_inf["paredes"][0].get("color_ext", ce)
	if not huellas.is_empty():
		for poly: PackedVector2Array in huellas:
			for i in poly.size():
				var a := poly[i]
				var b := poly[(i + 1) % poly.size()]
				if a.distance_to(b) >= Topo.MIN_LONG_PARED:
					var r_add: Dictionary = Topo.insertar_pared(doc, pl_dst, a, b, float(pl_dst.get("altura_muro", altura_muro_act)), grosor_muro_act, me, ce, mat_muro_int, color_muro_int)
					if bool(r_add.get("ok", false)):
						agregados += (r_add.get("ids", []) as Array).size()
	else:
		for m_i: Dictionary in pl_inf.get("paredes", []):
			var r_m: Dictionary = Topo.insertar_pared(doc, pl_dst, m_i["a"], m_i["b"], float(pl_dst.get("altura_muro", altura_muro_act)), float(m_i.get("grosor", grosor_muro_act)), me, ce, mat_muro_int, color_muro_int)
			if bool(r_m.get("ok", false)):
				agregados += 1
	Topo.recalcular_habitaciones(doc, pl_dst)
	reconstruir_techos_si_auto()
	reconstruir_todo()
	_emitir_mensaje("Perímetro del piso inferior calcado (%d tramos)" % agregados, "ok")
	estado_cambiado.emit()
	return {"ok": agregados > 0, "tramos": agregados}


## Alinea extremos de muros de la planta activa contra esquinas y ejes de la planta inferior.
func alinear_muros_con_planta_inferior(tolerancia := 0.38) -> int:
	if nivel_activo <= 0:
		return 0
	var pl := Datos.obtener_planta(doc, nivel_activo)
	var pl_inf := Datos.obtener_planta(doc, nivel_activo - 1)
	if pl.is_empty() or pl_inf.is_empty() or pl.get("paredes", []).is_empty():
		return 0
	historial.registrar(doc, "alinear_muros_piso")
	var ajustados := 0
	for m: Dictionary in pl.get("paredes", []):
		for clave_ep: String in ["a", "b"]:
			var p_act: Vector2 = m[clave_ep]
			var mejor := p_act
			var mejor_d := tolerancia
			for mi: Dictionary in pl_inf.get("paredes", []):
				for cand: Vector2 in [mi["a"], mi["b"]]:
					var d_c := p_act.distance_to(cand)
					if d_c < mejor_d:
						mejor_d = d_c
						mejor = cand
			if mejor == p_act:
				for mi2: Dictionary in pl_inf.get("paredes", []):
					var cp := Geometry2D.get_closest_point_to_segment(p_act, mi2["a"], mi2["b"])
					var d_s := p_act.distance_to(cp)
					if d_s < mejor_d:
						mejor_d = d_s
						mejor = cp
			if mejor.distance_to(p_act) > 0.002:
				m[clave_ep] = mejor
				ajustados += 1
	if ajustados > 0:
		Topo.recalcular_habitaciones(doc, pl)
		reconstruir_todo()
		reconstruir_techos_si_auto()
		_emitir_mensaje("Alineados %d extremos con la planta inferior" % ajustados, "ok")
		estado_cambiado.emit()
	return ajustados


func definir_doble_altura(nivel_superior: int, poli: PackedVector2Array) -> void:
	var pl := Datos.obtener_planta(doc, nivel_superior)
	if pl.is_empty() or nivel_superior <= 0:
		return
	historial.registrar(doc, "doble_altura")
	pl["doble_altura"] = Topo.asegurar_ccw(poli)
	reconstruir_planta(nivel_superior)
	estado_cambiado.emit()


# --- Escaleras ---

func agregar_escalera(tipo: String, origen: Vector2, rotacion := 0.0, nivel_origen := -1, ancho := 1.0, largo := 3.2) -> Dictionary:
	var n := nivel_activo if nivel_origen < 0 else nivel_origen
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return {"ok": false, "error": "Planta origen inválida"}
	var previo := Datos.crear_escalera({"seq": 0}, tipo, origen, rotacion, n, ancho, largo)
	Topo.recalcular_escalera(doc, previo)
	if not Topo.contorno_en_parcela(doc, previo.poligono_hueco):
		return _error_limites()
	historial.registrar(doc, "agregar_escalera")
	var esc := Datos.crear_escalera(doc, tipo, origen, rotacion, n, ancho, largo)
	Topo.recalcular_escalera(doc, esc)
	pl["escaleras"].append(esc)
	reconstruir_planta(n)
	if n + 1 < doc["plantas"].size():
		reconstruir_planta(n + 1)
	construccion_confirmada.emit({"tipo": "escalera", "id": esc["id"], "nivel": n})
	estado_cambiado.emit()
	return {"ok": true, "id": esc["id"], "escalera": esc}


# --- Techumbres compuestas por alas (C8) ---

func _orientacion_aleron_hacia_muro(ala_inf: PackedVector2Array, pl_sup: Dictionary) -> float:
	var c_ala := Topo.centroide_poligono(ala_inf)
	var hs_sup := Topo.huella_real_planta(pl_sup, false)
	if hs_sup.is_empty():
		var dim_f := Topo.dimensiones_poligono(ala_inf)
		return PI * 0.5 if dim_f.y > dim_f.x * 1.15 else 0.0
	var c_sup := Topo.centroide_poligono(hs_sup[0])
	var delta := c_sup - c_ala
	# En `_construir_techo`, `+Z` rotado (`ori`) es la parte alta apoyada contra el muro principal.
	if absf(delta.x) > absf(delta.y):
		return -PI * 0.5 if delta.x > 0.0 else PI * 0.5
	return 0.0 if delta.y >= 0.0 else PI


func generar_techo_automatico(tipo := "", material := "", color := Color(-1, -1, -1, -1), pendiente_deg := -1.0, alero := -1.0, orientacion := 0.0, nivel_base := -1) -> Dictionary:
	return _generar_cubierta(tipo, material, color, pendiente_deg, alero, orientacion, nivel_base, true)


func _generar_cubierta(tipo: String, material: String, color: Color, pendiente_deg: float, alero: float, orientacion: float, nivel_base: int, registrar: bool, simular := false) -> Dictionary:
	# Crear IDs sobre una copia superficial deja intacta la secuencia real.
	var destino := doc.duplicate() if simular else doc
	if registrar:
		historial.registrar(doc, "techo_automatico")
	var t_tipo := tipo_techo_act if tipo.is_empty() else tipo
	var t_mat := mat_techo_act if material.is_empty() else material
	var t_col := color_techo_act if color.r < 0.0 else Materiales.aplicar_alfa_techo(t_mat, color)
	var t_pend := pendiente_techo_act if pendiente_deg <= 0.0 else pendiente_deg
	var t_alero := alero_techo_act if alero < 0.0 else alero
	var auto_multinivel := (nivel_base < 0)
	var n_base: int = (doc["plantas"].size() - 1) if nivel_base < 0 else nivel_base
	var pl := Datos.obtener_planta(doc, n_base)
	var alas: Array[PackedVector2Array] = []
	if not pl.is_empty():
		alas = Topo.descomponer_en_alas(pl)
	while alas.is_empty() and n_base > 0:
		n_base = n_base - 1
		alas = Topo.descomponer_en_alas(Datos.obtener_planta(doc, n_base))
	var manuales: Array = []
	for t: Dictionary in doc.get("techumbres", []):
		if not bool(t.get("automatico", true)):
			manuales.append(t)
	var primer_id := ""
	var primer_t: Dictionary = {}
	var total_sec := 0
	for ala: PackedVector2Array in _descontar_manuales(alas, n_base):
		var dim_ala := Topo.dimensiones_poligono(ala)
		var ori_ala := orientacion
		if absf(orientacion) < 0.01 and dim_ala.y > dim_ala.x * 1.15:
			ori_ala = PI * 0.5
		var nuevo_t := Datos.crear_techo(destino, n_base, t_tipo, ala, true, t_mat, t_col, t_pend, t_alero, ori_ala)
		nuevo_t["multinivel"] = auto_multinivel
		nuevo_t["orientacion_base"] = orientacion
		manuales.append(nuevo_t)
		total_sec += 1
		if primer_id.is_empty():
			primer_id = str(nuevo_t["id"])
			primer_t = nuevo_t
	# En viviendas de 2+ pisos, cubrir también garajes/ampliaciones descubiertas en pisos inferiores.
	if auto_multinivel and n_base > 0:
		for n_inf in range(n_base):
			var pl_i := Datos.obtener_planta(doc, n_inf)
			var pl_s := Datos.obtener_planta(doc, n_inf + 1)
			for ala_desc: PackedVector2Array in _descontar_manuales(Topo.alas_descubiertas_planta_inferior(pl_i, pl_s), n_inf):
				var tipo_inf := "plano" if t_tipo == "plano" else "aleron_independiente"
				var ori_inf := _orientacion_aleron_hacia_muro(ala_desc, pl_s)
				var t_inf := Datos.crear_techo(destino, n_inf, tipo_inf, ala_desc, true, t_mat, t_col, minf(t_pend, 18.0), maxf(0.28, t_alero * 0.75), ori_inf)
				manuales.append(t_inf)
				total_sec += 1
				if primer_id.is_empty():
					primer_id = str(t_inf["id"])
					primer_t = t_inf
	if simular:
		destino.techumbres = manuales.filter(func(t: Dictionary) -> bool: return t.automatico)
		return destino
	doc["techumbres"] = manuales
	if not registrar:
		reconstruir_techos()
		return {"ok": not primer_id.is_empty()}
	mostrar_techo = true
	reconstruir_techos()
	construccion_confirmada.emit({"tipo": "techo", "id": primer_id, "secciones": total_sec})
	estado_cambiado.emit()
	return {"ok": not primer_id.is_empty(), "id": primer_id, "techo": primer_t, "secciones": total_sec}


## Genera cubiertas independientes (`aleron_independiente`) sobre sectores del 1° piso no cubiertos por el 2° piso.
func cubrir_alas_inferiores_descubiertas(tipo_cubierta := "aleron_independiente") -> Dictionary:
	if doc.get("plantas", []).size() < 2:
		return {"ok": false, "error": "Requiere al menos 2 pisos"}
	historial.registrar(doc, "cubrir_alas_inferiores")
	for techo: Dictionary in doc.techumbres.duplicate():
		if techo.automatico and int(techo.nivel_base) < doc.plantas.size() - 1:
			doc.techumbres.erase(techo)
	var creados := 0
	var ultimo_id := ""
	for n_inf in range(doc["plantas"].size() - 1):
		var pl_i := Datos.obtener_planta(doc, n_inf)
		var pl_s := Datos.obtener_planta(doc, n_inf + 1)
		for ala_desc: PackedVector2Array in _descontar_manuales(Topo.alas_descubiertas_planta_inferior(pl_i, pl_s), n_inf):
			var ori_inf := _orientacion_aleron_hacia_muro(ala_desc, pl_s)
			var t_inf := Datos.crear_techo(doc, n_inf, tipo_cubierta, ala_desc, false, mat_techo_act, color_techo_act, 16.0, 0.34, ori_inf)
			doc["techumbres"].append(t_inf)
			ultimo_id = str(t_inf["id"])
			creados += 1
	if creados > 0:
		mostrar_techo = true
		reconstruir_techos()
		_emitir_mensaje("Cubiertas independientes creadas en piso inferior (%d)" % creados, "ok")
		estado_cambiado.emit()
	return {"ok": creados > 0, "creados": creados, "id": ultimo_id}


func agregar_techo_manual(poli: PackedVector2Array, tipo := "", material := "", nivel_base := -1, pendiente_deg := 24.0, orientacion := 0.0) -> Dictionary:
	var n_base := nivel_activo if nivel_base < 0 else nivel_base
	if not _techo_manual_valido(poli, n_base):
		_emitir_mensaje("Revisa la forma y los solapes con otras cubiertas manuales", "error")
		return {"ok": false, "error": _mensaje_estado}
	historial.registrar(doc, "techo_manual")
	var t_tipo := tipo_techo_act if tipo.is_empty() else tipo
	var t_mat := mat_techo_act if material.is_empty() else material
	var t := Datos.crear_techo(doc, n_base, t_tipo, Topo.asegurar_ccw(poli), false, t_mat, color_techo_act if material.is_empty() else Materiales.color_techo(material), pendiente_deg, alero_techo_act, orientacion)
	doc["techumbres"].append(t)
	reconstruir_techos_si_auto()
	mostrar_techo = true
	reconstruir_techos()
	estado_cambiado.emit()
	return {"ok": true, "id": t["id"]}


func _descontar_manuales(alas: Array[PackedVector2Array], nivel: int) -> Array[PackedVector2Array]:
	var huecos: Array = []
	for t: Dictionary in doc.techumbres:
		if not t.automatico and int(t.nivel_base) == nivel:
			huecos.append(t.poligono)
	if huecos.is_empty():
		return alas
	var libres: Array[PackedVector2Array] = []
	for ala: PackedVector2Array in alas:
		libres.append_array(Geo._recortar_huecos(ala, huecos))
	return libres


func _techo_manual_valido(poli: PackedVector2Array, nivel: int, ignorar := "") -> bool:
	if poli.size() < 3 or Topo.area_poligono(poli) < 0.1 or Topo.tiene_autointerseccion(poli):
		return false
	if Datos.obtener_planta(doc, nivel).is_empty() or not Topo.contorno_en_parcela(doc, poli):
		return false
	for t: Dictionary in doc.techumbres:
		if t.automatico or int(t.nivel_base) != nivel or str(t.id) == ignorar:
			continue
		for inter: PackedVector2Array in Geometry2D.intersect_polygons(poli, t.poligono):
			if Topo.area_poligono(inter) > 0.01:
				return false
	return true


func reconstruir_techos_si_auto() -> void:
	for t: Dictionary in doc.techumbres:
		if t.automatico:
			var nivel := -1 if bool(t.get("multinivel", true)) else mini(int(t.nivel_base), doc.plantas.size() - 1)
			_generar_cubierta(t.tipo, t.material, t.color, t.pendiente_deg, t.alero, t.get("orientacion_base", t.orientacion), nivel, false)
			return


# --- Patios y exteriores ---

func _tramo_cerco(a: Vector2, b: Vector2, estilo: int, puerta: String) -> Dictionary:
	if not Cercos.Cierres.es_estilo(estilo) or not Topo.segmento_en_parcela(doc, a, b):
		return {}
	var largo := a.distance_to(b)
	if largo < 0.25 or (puerta == "vehicular" and largo < 2.6) or (puerta == "peatonal" and largo < 0.8):
		return {}
	for tramo: Dictionary in doc.exterior.get("cercos", []):
		var dir := a.direction_to(b)
		var da: Vector2 = tramo.a - a
		var db: Vector2 = tramo.b - a
		if absf(da.cross(dir)) < 0.05 and absf(db.cross(dir)) < 0.05:
			if minf(largo, maxf(da.dot(dir), db.dot(dir))) - maxf(0.0, minf(da.dot(dir), db.dot(dir))) > 0.05:
				return {}
	var altura := 1.65 if not puerta.is_empty() or estilo == Cercos.Cierres.PANDERETA else Cercos.Cierres.altura_estilo(estilo)
	return {"id": "preview", "a": a, "b": b, "estilo": estilo, "altura": altura, "puerta": puerta}


func agregar_cerco(a: Vector2, b: Vector2, estilo: int, puerta := "") -> Dictionary:
	var tramo := _tramo_cerco(a, b, estilo, puerta)
	if tramo.is_empty():
		_emitir_mensaje("Revisa longitud, límites de parcela y tramos superpuestos", "error")
		return {"ok": false, "error": _mensaje_estado}
	historial.registrar(doc, "agregar_cerco")
	tramo.id = Datos.nuevo_id(doc, "cerco")
	doc.exterior.cercos.append(tramo)
	reconstruir_planta(0)
	estado_cambiado.emit()
	return {"ok": true, "id": tramo.id}


func alternar_porton(id: String) -> void:
	for tramo: Dictionary in doc.exterior.cercos:
		if tramo.id != id or str(tramo.get("puerta","")).is_empty():
			continue
		var propuesta := tramo.duplicate()
		propuesta.abierta = not tramo.get("abierta",false)
		if propuesta.abierta:
			for pieza: Dictionary in Cercos.planificar(propuesta):
				if not pieza.solo_poste and not Topo.segmento_en_parcela(doc,Vector2(pieza.a.x,pieza.a.z),Vector2(pieza.b.x,pieza.b.z)):
					_emitir_mensaje("Falta espacio para abrir dentro de la parcela","error")
					return
		historial.registrar(doc,"alternar_porton")
		tramo.abierta = propuesta.abierta
		reconstruir_planta(0)
		_actualizar_resaltado_seleccion()
		estado_cambiado.emit()
		return


func _buscar_pieza(pt: Vector2, planta: Dictionary) -> Dictionary:
	for esc: Dictionary in planta.get("escaleras", []):
		if Geometry2D.is_point_in_polygon(pt, esc.poligono_hueco):
			return {"tipo": "escalera", "id": esc.id}
	if nivel_activo == 0:
		for tramo: Dictionary in doc.exterior.get("cercos", []):
			if tramo.get("abierta",false):
				for pieza: Dictionary in Cercos.planificar(tramo):
					var a := Vector2(pieza.a.x,pieza.a.z)
					var b := Vector2(pieza.b.x,pieza.b.z)
					if pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,a,b)) <= 0.3:
						return {"tipo":"cerco","id":tramo.id}
			elif pt.distance_to(Geometry2D.get_closest_point_to_segment(pt, tramo.a, tramo.b)) <= 0.3:
				return {"tipo": "cerco", "id": tramo.id}
		if _buscar_elemento_ext_en(pt).is_empty() and _buscar_pared_cercana(pt, planta, 0.55).is_empty():
			for i in range(doc.exterior.superficies.size()-1,-1,-1):
				var sup: Dictionary = doc.exterior.superficies[i]
				if Geometry2D.is_point_in_polygon(pt,sup.poligono):
					return {"tipo":"superficie_ext","id":sup.id}
	return {}


func agregar_superficie_exterior(poli: PackedVector2Array, material := "", color := Color(-1, -1, -1, -1)) -> Dictionary:
	if poli.size() < 3:
		return {"ok": false, "error": "Superficie exterior requiere al menos 3 vértices"}
	if not Topo.contorno_en_parcela(doc, poli):
		return _error_limites()
	historial.registrar(doc, "superficie_exterior")
	var mat := mat_ext_act if material.is_empty() else material
	var col := Materiales.color_exterior(mat) if color.r < 0.0 else color
	var sup := Datos.crear_superficie_ext(doc, Topo.asegurar_ccw(poli), mat, col)
	doc["exterior"]["superficies"].append(sup)
	reconstruir_planta(0)
	construccion_confirmada.emit({"tipo": "superficie_ext", "id": sup["id"]})
	estado_cambiado.emit()
	return {"ok": true, "id": sup["id"]}


func agregar_elemento_exterior(tipo: String, centro: Vector2, rotacion := 0.0, ancho := -1.0, largo := -1.0, alto := -1.0, material := "") -> Dictionary:
	var def: Dictionary = Datos.TIPOS_ELEMENTO_EXT.get(tipo, {})
	if def.is_empty() or not _cabe_elemento(centro, rotacion, ancho if ancho > 0 else def.ancho, largo if largo > 0 else def.largo):
		return _error_limites()
	historial.registrar(doc, "elemento_exterior")
	var el := Datos.crear_elemento_ext(doc, tipo, centro, rotacion, ancho, largo, alto, material)
	doc["exterior"]["elementos"].append(el)
	reconstruir_planta(0)
	construccion_confirmada.emit({"tipo": "elemento_ext", "subtipo": tipo, "id": el["id"]})
	estado_cambiado.emit()
	return {"ok": true, "id": el["id"]}


func _cabe_elemento(centro: Vector2, rotacion: float, ancho: float, largo: float) -> bool:
	return Topo.contorno_en_parcela(doc, Topo.rect_poligono(centro, ancho, largo, rotacion))


func _buscar_elemento_ext_en(pt: Vector2) -> Dictionary:
	if nivel_activo != 0:
		return {}
	var arr: Array = doc.get("exterior", {}).get("elementos", [])
	for i in range(arr.size() - 1, -1, -1):
		var el: Dictionary = arr[i]
		var c: Vector2 = el.get("centro", Vector2.ZERO)
		var rot := float(el.get("rotacion", 0.0))
		var loc := (pt - c).rotated(-rot)
		var hw := maxf(0.35, float(el.get("ancho", 1.0)) * 0.5 + 0.15)
		var hl := maxf(0.35, float(el.get("largo", 1.0)) * 0.5 + 0.15)
		if absf(loc.x) <= hw and absf(loc.y) <= hl:
			return el
	return {}


func rotar_elemento_exterior(el_id: String, delta_rad := PI * 0.25) -> bool:
	for el: Dictionary in doc.get("exterior", {}).get("elementos", []):
		if str(el.get("id", "")) == el_id:
			if not _cabe_elemento(el.centro, el.rotacion + delta_rad, el.ancho, el.largo):
				_error_limites()
				return false
			historial.registrar(doc, "rotar_elemento_exterior")
			el["rotacion"] = fposmod(float(el.get("rotacion", 0.0)) + delta_rad, TAU)
			reconstruir_planta(0)
			_actualizar_resaltado_seleccion()
			estado_cambiado.emit()
			return true
	return false


func duplicar_elemento_exterior(el_id: String, offset := Vector2(1.5, 1.5)) -> Dictionary:
	for el: Dictionary in doc.get("exterior", {}).get("elementos", []):
		if str(el.get("id", "")) == el_id:
			if not _cabe_elemento(el.centro + offset, el.rotacion, el.ancho, el.largo):
				return _error_limites()
			historial.registrar(doc, "duplicar_elemento_exterior")
			var copia := el.duplicate(true)
			copia["id"] = Datos.nuevo_id(doc, "ex")
			copia["centro"] = (el.get("centro", Vector2.ZERO) as Vector2) + offset
			doc["exterior"]["elementos"].append(copia)
			reconstruir_planta(0)
			seleccion = {"tipo": "elemento_ext", "id": str(copia["id"])}
			_actualizar_resaltado_seleccion()
			seleccion_cambiada.emit(seleccion)
			estado_cambiado.emit()
			return {"ok": true, "id": copia["id"]}
	return {"ok": false}


# --- Acabados y paletas chilenas ---

func aplicar_paleta_a_doc(target_doc: Dictionary, clave_paleta: String) -> void:
	var pal: Dictionary = Materiales.PALETAS_CHILENAS.get(clave_paleta, Materiales.PALETAS_CHILENAS["suburbana"])
	target_doc["paleta"] = clave_paleta
	for pl: Dictionary in target_doc.get("plantas", []):
		for m: Dictionary in pl.get("paredes", []):
			m["material_ext"] = pal["muro_ext"]
			m["color_ext"] = pal["color_ext"]
			m["material_int"] = pal["muro_int"]
			m["color_int"] = pal["color_int"]
		for ab: Dictionary in pl.get("aberturas", []):
			ab["color_marco"] = pal["marco_color"]
			ab["color_hoja"] = pal["puerta_color"]
		for h: Dictionary in pl.get("habitaciones", []):
			if Topo.es_habitacion_interior(h):
				h["material_suelo"] = pal["suelo_mat"]
				h["color_suelo"] = Materiales.color_suelo(str(pal["suelo_mat"]))
				Topo.pintar_acabado_suelo(target_doc, pl, h["poligono"], str(pal["suelo_mat"]), h["color_suelo"], true)
	for t: Dictionary in target_doc.get("techumbres", []):
		t["material"] = pal["techo_mat"]
		t["color"] = pal["techo_color"]


func aplicar_paleta(clave_paleta: String) -> void:
	if not Materiales.PALETAS_CHILENAS.has(clave_paleta):
		return
	var pal: Dictionary = Materiales.PALETAS_CHILENAS[clave_paleta]
	paleta_act = clave_paleta
	mat_muro_ext = pal["muro_ext"]
	color_muro_ext = pal["color_ext"]
	mat_muro_int = pal["muro_int"]
	color_muro_int = pal["color_int"]
	mat_techo_act = pal["techo_mat"]
	color_techo_act = pal["techo_color"]
	mat_suelo_act = pal["suelo_mat"]
	historial.registrar(doc, "aplicar_paleta")
	aplicar_paleta_a_doc(doc, clave_paleta)
	reconstruir_todo()
	estado_cambiado.emit()


func pintar_pared(pared_id: String, cara_exterior: bool, material: String, color := Color(-1, -1, -1, -1)) -> bool:
	var info := Datos.buscar_pared(doc, pared_id)
	if info.is_empty():
		return false
	historial.registrar(doc, "pintar_pared")
	var m: Dictionary = info["pared"]
	var col := Materiales.color_muro(material) if color.r < 0.0 else Materiales.aplicar_alfa_muro(material, color)
	if cara_exterior:
		m["material_ext"] = material
		m["color_ext"] = col
	else:
		m["material_int"] = material
		m["color_int"] = col
	reconstruir_planta(int(info["planta"]["nivel"]))
	estado_cambiado.emit()
	return true


# --- Eliminación ---

func eliminar_seleccion() -> bool:
	if seleccion.is_empty():
		return false
	return eliminar_elemento(str(seleccion.get("tipo", "")), str(seleccion.get("id", "")))


func eliminar_elemento(tipo: String, id_el: String) -> bool:
	var borrado := false
	match tipo:
		"cerco":
			for tramo: Dictionary in doc.exterior.get("cercos", []):
				if tramo.id == id_el:
					historial.registrar(doc, "eliminar_cerco")
					doc.exterior.cercos.erase(tramo)
					reconstruir_planta(0)
					borrado = true
					break
		"pared":
			for pl: Dictionary in doc.get("plantas", []):
				var arr: Array = pl.get("paredes", [])
				for i in arr.size():
					if str(arr[i]["id"]) == id_el:
						historial.registrar(doc, "eliminar_pared")
						arr.remove_at(i)
						var abs_keep: Array = []
						for ab: Dictionary in pl.get("aberturas", []):
							if str(ab.get("pared_id", "")) != id_el:
								abs_keep.append(ab)
						pl["aberturas"] = abs_keep
						Topo.recalcular_habitaciones(doc, pl)
						reconstruir_planta(int(pl["nivel"]))
						reconstruir_techos_si_auto()
						borrado = true
						break
				if borrado:
					break
		"abertura":
			for pl: Dictionary in doc.get("plantas", []):
				var arr_a: Array = pl.get("aberturas", [])
				for i in arr_a.size():
					if str(arr_a[i]["id"]) == id_el:
						historial.registrar(doc, "eliminar_abertura")
						arr_a.remove_at(i)
						Topo._actualizar_conectividad_planta(pl)
						reconstruir_planta(int(pl["nivel"]))
						borrado = true
						break
				if borrado:
					break
		"habitacion":
			return eliminar_habitacion(id_el)
		"escalera":
			for pl: Dictionary in doc.get("plantas", []):
				var arr_e: Array = pl.get("escaleras", [])
				for i in arr_e.size():
					if str(arr_e[i]["id"]) == id_el:
						historial.registrar(doc, "eliminar_escalera")
						var n_or := int(pl["nivel"])
						arr_e.remove_at(i)
						reconstruir_planta(n_or)
						if n_or + 1 < doc["plantas"].size():
							reconstruir_planta(n_or + 1)
						borrado = true
						break
				if borrado:
					break
		"techo":
			var arr_t: Array = doc.get("techumbres", [])
			for i in arr_t.size():
				if str(arr_t[i]["id"]) == id_el:
					historial.registrar(doc, "eliminar_techo")
					arr_t.remove_at(i)
					reconstruir_techos()
					borrado = true
					break
		"superficie_ext":
			var arr_s: Array = doc["exterior"]["superficies"]
			for i in arr_s.size():
				if str(arr_s[i]["id"]) == id_el:
					historial.registrar(doc, "eliminar_superficie_ext")
					arr_s.remove_at(i)
					reconstruir_planta(0)
					borrado = true
					break
		"elemento_ext":
			var arr_x: Array = doc["exterior"]["elementos"]
			for i in arr_x.size():
				if str(arr_x[i]["id"]) == id_el:
					historial.registrar(doc, "eliminar_elemento_ext")
					arr_x.remove_at(i)
					reconstruir_planta(0)
					borrado = true
					break
	if borrado:
		seleccion.clear()
		_actualizar_resaltado_seleccion()
		_actualizar_handles()
		seleccion_cambiada.emit({})
		estado_cambiado.emit()
	return borrado


# --- Reconstrucción 3D localizada ---

## Las recetas invocan las herramientas normales pero sólo necesitan
## visualizar el resultado después del último cambio.
func agrupar_vista(agrupar: bool) -> void:
	_en_lote = agrupar
	if not agrupar:
		reconstruir_todo()
		estado_cambiado.emit()


func reconstruir_todo() -> void:
	if _en_lote:
		return
	if doc.is_empty():
		return
	adaptador.sincronizar_entorno()
	_raiz_vivienda.transform = Datos.transform_mundo(doc)

	var niveles_validos: Dictionary = {}
	for pl: Dictionary in doc.get("plantas", []):
		var n := int(pl["nivel"])
		niveles_validos[n] = true
		reconstruir_planta(n)
	for k: int in _nodos_planta.keys():
		if not niveles_validos.has(k):
			(_nodos_planta[k] as Node).queue_free()
			_nodos_planta.erase(k)
	for k2: int in _nodos_colision.keys():
		if not niveles_validos.has(k2):
			(_nodos_colision[k2] as Node).queue_free()
			_nodos_colision.erase(k2)

	reconstruir_techos()
	_actualizar_visibilidad_plantas()
	_nodo_borde.mesh = Geo.construir_borde_parcela(doc)
	_nodo_grid.mesh = Geo.construir_grid_mesh(doc, paso_grid if activar_grid else 1.0, Datos.y_piso(doc, nivel_activo) + 0.035)
	_nodo_grid.visible = activo and mostrar_grid and not modo_vista_realista
	_nodo_borde.visible = activo and not modo_vista_realista
	_actualizar_referencia_inferior()
	_actualizar_resaltado_seleccion()
	_actualizar_handles()
	_actualizar_debug_geometria()


func reconstruir_planta(nivel: int) -> void:
	_cache_cubierta.clear()
	if _en_lote:
		return
	if doc.is_empty():
		return
	var res := Geo.construir_planta_malla(doc, nivel, modo_paredes if nivel == nivel_activo else "completas", adaptador.callable_altura())
	var mi: MeshInstance3D = _nodos_planta.get(nivel, null)
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "Planta_%d" % nivel
		mi.material_override = Materiales.material_arquitectura()
		_raiz_vivienda.add_child(mi)
		_nodos_planta[nivel] = mi
	mi.mesh = res["mesh"]

	var cuerpo: StaticBody3D = _nodos_colision.get(nivel, null)
	if cuerpo == null:
		cuerpo = StaticBody3D.new()
		cuerpo.name = "Colision_Planta_%d" % nivel
		# El borrador solo sirve para editar. La instancia final posee el cuerpo físico.
		cuerpo.collision_layer = 0
		cuerpo.collision_mask = 0
		_raiz_vivienda.add_child(cuerpo)
		_nodos_colision[nivel] = cuerpo
	Geo.sincronizar_colisiones(cuerpo, res["colisiones"])
	if nivel == nivel_activo:
		_actualizar_debug_geometria()


func reconstruir_techos() -> void:
	_cache_cubierta.clear()
	if _en_lote:
		return
	_nodo_techos.mesh = Geo.construir_techos_malla(doc)
	_actualizar_visibilidad_plantas()


func _actualizar_visibilidad_plantas() -> void:
	var n_plantas: int = doc.get("plantas", []).size()
	for nivel: int in _nodos_planta:
		var mi: MeshInstance3D = _nodos_planta[nivel]
		var vis := true
		if activo and not modo_vista_realista:
			vis = (nivel == nivel_activo) if solo_planta_activa else (nivel <= nivel_activo)
		mi.visible = vis
		if nivel == nivel_activo and modo_paredes == "semitransparentes" and activo and not modo_vista_realista:
			mi.material_override = _mat_transp
		else:
			mi.material_override = Materiales.material_arquitectura()
	var techo_on := mostrar_techo and modo_techo != "oculto"
	var techo_vis: bool = techo_on and (modo_vista_realista or nivel_activo >= n_plantas - 1 or not activo)
	_nodo_techos.visible = techo_vis
	if modo_techo == "semitransparente" and activo and not modo_vista_realista:
		_nodo_techos.material_override = _mat_transp
	else:
		_nodo_techos.material_override = Materiales.material_arquitectura()


func _actualizar_referencia_inferior() -> void:
	if not activo or nivel_activo <= 0 or modo_vista_realista:
		_nodo_referencia.visible = false
		return
	var inf := Datos.obtener_planta(doc, nivel_activo - 1)
	if inf.is_empty():
		_nodo_referencia.visible = false
		return
	var buf := Geo.BufferMalla.new()
	var y_ref := Datos.y_piso(doc, nivel_activo) + 0.014
	var col_guia := Color(1.0, 0.84, 0.30, 0.42)
	var col_esq := Color(1.0, 0.92, 0.55, 0.65)
	for m: Dictionary in inf.get("paredes", []):
		var gr := maxf(0.14, float(m.get("grosor", 0.18)))
		buf.prisma_orientado(m["a"], m["b"], y_ref, y_ref + 0.045, gr, col_guia, col_guia, col_guia)
		for ep: Vector2 in [m["a"], m["b"]]:
			buf.caja(Vector3(ep.x, y_ref + 0.035, ep.y), Vector3(gr + 0.06, 0.07, gr + 0.06), col_esq)
	_nodo_referencia.mesh = buf.a_malla()
	_nodo_referencia.visible = not buf.vacio()


func _actualizar_debug_geometria() -> void:
	_nodo_debug.visible = activo and mostrar_debug_geometria and not modo_vista_realista
	if _nodo_debug.visible:
		_nodo_debug.mesh = Geo.construir_debug_geometria(doc, nivel_activo)


func fijar_nivel_activo(nivel: int) -> void:
	var max_n := maxi(0, doc.get("plantas", []).size() - 1)
	cancelar_operacion()
	seleccion.clear()
	nivel_activo = clampi(nivel, 0, max_n)
	reconstruir_todo()
	estado_cambiado.emit()


func fijar_modo_paredes(modo: String) -> void:
	modo_paredes = modo
	reconstruir_planta(nivel_activo)
	_actualizar_visibilidad_plantas()
	estado_cambiado.emit()


func fijar_mostrar_techo(ver: bool) -> void:
	mostrar_techo = ver
	modo_techo = "visible" if ver else "oculto"
	_actualizar_visibilidad_plantas()
	estado_cambiado.emit()


func fijar_modo_techo(modo: String) -> void:
	modo_techo = modo if modo in ["visible", "semitransparente", "oculto"] else "visible"
	mostrar_techo = (modo_techo != "oculto")
	_actualizar_visibilidad_plantas()
	estado_cambiado.emit()


func fijar_solo_planta_activa(solo: bool) -> void:
	solo_planta_activa = solo
	_actualizar_visibilidad_plantas()
	estado_cambiado.emit()


func alternar_vista_superior() -> void:
	camara_superior_activa = not camara_superior_activa
	solicitud_camara_superior.emit(camara_superior_activa)
	estado_cambiado.emit()


func buscar_techo_en(pt: Vector2) -> Dictionary:
	for t: Dictionary in doc.get("techumbres", []):
		var poli: PackedVector2Array = t.get("poligono", PackedVector2Array())
		if poli.size() >= 3 and Geometry2D.is_point_in_polygon(pt, poli):
			return t
	return {}


func editar_techo(techo_id: String, props: Dictionary) -> bool:
	for t: Dictionary in doc.get("techumbres", []):
		if str(t.get("id", "")) == techo_id:
			historial.registrar(doc, "editar_techo")
			t["automatico"] = false
			for k: String in ["tipo", "material", "color", "pendiente_deg", "alero", "orientacion", "altura_manual", "poligono"]:
				if props.has(k):
					t[k] = props[k]
			if props.has("material") and not props.has("color"):
				t["color"] = Materiales.color_techo(str(props["material"]))
			reconstruir_techos()
			estado_cambiado.emit()
			return true
	return false


func mover_vertice_techo(techo_id: String, idx: int, nuevo_pt: Vector2) -> bool:
	for t: Dictionary in doc.get("techumbres", []):
		if str(t.get("id", "")) == techo_id:
			var poli: PackedVector2Array = t.get("poligono", PackedVector2Array()).duplicate()
			if idx < 0 or idx >= poli.size():
				return false
			poli[idx] = nuevo_pt
			if not _techo_manual_valido(poli, int(t.nivel_base), techo_id):
				return false
			t["poligono"] = poli
			t["automatico"] = false
			reconstruir_techos()
			_actualizar_handles()
			estado_cambiado.emit()
			return true
	return false


func duplicar_techo(techo_id: String, offset := Vector2(2.0, 2.0)) -> Dictionary:
	for t: Dictionary in doc.get("techumbres", []):
		if str(t.get("id", "")) == techo_id:
			var poli_n := PackedVector2Array()
			for v: Vector2 in t.get("poligono", PackedVector2Array()):
				poli_n.append(v + offset)
			if not _techo_manual_valido(poli_n, int(t.nivel_base)) or not Geometry2D.intersect_polygons(poli_n, t.poligono).is_empty():
				_emitir_mensaje("La copia se superpone o sale de la parcela", "error")
				return {"ok": false, "error": _mensaje_estado}
			historial.registrar(doc, "duplicar_techo")
			var nuevo := Datos.crear_techo(
				doc, int(t.get("nivel_base", nivel_activo)), str(t.get("tipo", "dos_aguas")),
				poli_n, false, str(t.get("material", "teja")), t.get("color", Materiales.color_techo("teja")),
				float(t.get("pendiente_deg", 24.0)), float(t.get("alero", 0.45)), float(t.get("orientacion", 0.0))
			)
			doc["techumbres"].append(nuevo)
			reconstruir_techos()
			estado_cambiado.emit()
			return {"ok": true, "id": nuevo["id"], "techo": nuevo}
	return {"ok": false, "error": "Techo no encontrado"}


func fijar_grid(ver: bool, paso := -1.0, snap := true) -> void:
	mostrar_grid = ver
	activar_grid = snap
	if paso > 0.0:
		paso_grid = paso
	_nodo_grid.visible = activo and mostrar_grid and not modo_vista_realista
	_nodo_grid.mesh = Geo.construir_grid_mesh(doc, paso_grid if activar_grid else 1.0, Datos.y_piso(doc, nivel_activo) + 0.035)
	estado_cambiado.emit()


func fijar_debug_geometria(ver: bool) -> void:
	mostrar_debug_geometria = ver
	_actualizar_debug_geometria()
	estado_cambiado.emit()


func fijar_vista_realista(realista: bool) -> void:
	modo_vista_realista = realista
	_nodo_grid.visible = activo and mostrar_grid and not realista
	_nodo_borde.visible = activo and not realista
	_nodo_preview.visible = activo and not realista
	_nodo_handles.visible = activo and not realista and not seleccion.is_empty()
	_nodo_seleccion.visible = activo and not realista and not seleccion.is_empty()
	_actualizar_debug_geometria()
	_actualizar_visibilidad_plantas()
	_actualizar_referencia_inferior()
	estado_cambiado.emit()


func instanciar_vivienda_finalizada(viv_doc: Dictionary, agregar_a_lista := true) -> Node3D:
	var id_v := str(viv_doc.get("id", "viv"))
	if _nodos_finalizados.has(id_v):
		(_nodos_finalizados[id_v] as Node).queue_free()
		_nodos_finalizados.erase(id_v)

	Topo.recalcular_todo(viv_doc)
	var cont := Node3D.new()
	cont.name = "ViviendaFin_" + id_v
	cont.transform = Datos.transform_mundo(viv_doc)

	var res := Geo.construir_vivienda_combinada(viv_doc, adaptador.callable_altura(), true)
	var lod0 := MeshInstance3D.new()
	lod0.name = "LOD0"
	lod0.mesh = res["mesh"]
	lod0.material_override = Materiales.material_arquitectura()
	lod0.visibility_range_end = 260.0
	lod0.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	cont.add_child(lod0)

	var lod1 := MeshInstance3D.new()
	lod1.name = "LOD1"
	lod1.mesh = Geo.construir_lod_exterior(viv_doc)
	lod1.material_override = Materiales.material_arquitectura()
	lod1.visibility_range_begin = 240.0
	lod1.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	cont.add_child(lod1)

	var body := StaticBody3D.new()
	body.name = "Colision"
	Geo.sincronizar_colisiones(body, res["colisiones"])
	cont.add_child(body)

	add_child(cont)
	_nodos_finalizados[id_v] = cont
	if agregar_a_lista:
		viviendas_guardadas.append(Datos.clonar_doc(viv_doc))
	return cont


func limpiar_viviendas_finalizadas() -> void:
	for k: String in _nodos_finalizados:
		(_nodos_finalizados[k] as Node).queue_free()
	_nodos_finalizados.clear()
	viviendas_guardadas.clear()


# --- Consultas públicas ---

func consultar_limites_parcela_globales() -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Vector2 in doc.get("parcela", {}).get("poligono", PackedVector2Array()):
		out.append(Datos.local_a_mundo_2d(doc, v))
	return out


func consultar_poligono_vivienda_global() -> PackedVector2Array:
	var p0 := Datos.obtener_planta(doc, 0)
	var huella := Topo.huella_real_planta(p0, false) if not p0.is_empty() else []
	var out := PackedVector2Array()
	if not huella.is_empty():
		for v: Vector2 in huella[0]:
			out.append(Datos.local_a_mundo_2d(doc, v))
	return out


func consultar_entradas_peatonales() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var par: Dictionary = doc.get("parcela", {})
	if par.has("acceso_principal"):
		var ap: Vector2 = par["acceso_principal"]
		out.append(Datos.local_a_mundo_3d(doc, Vector3(ap.x, 0.0, ap.y)))
	return out


func consultar_entradas_vehiculares() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var par: Dictionary = doc.get("parcela", {})
	if bool(par.get("tiene_acceso_vehicular", false)) and par.has("acceso_vehicular"):
		var av: Vector2 = par["acceso_vehicular"]
		out.append(Datos.local_a_mundo_3d(doc, Vector3(av.x, 0.0, av.y)))
	return out


func consultar_puertas_exteriores() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pl: Dictionary in doc.get("plantas", []):
		var y_b := Datos.y_piso(doc, int(pl["nivel"]))
		for ab: Dictionary in pl.get("aberturas", []):
			if str(ab.get("clase", "")) != "puerta":
				continue
			var p_info := Datos.buscar_pared(doc, str(ab["pared_id"]))
			if p_info.is_empty():
				continue
			var m: Dictionary = p_info["pared"]
			if not bool(m.get("es_exterior", false)):
				continue
			var pos2 := (m["a"] as Vector2).lerp(m["b"], float(ab.get("pos_t", 0.5)))
			out.append({
				"id": ab["id"],
				"subtipo": ab["subtipo"],
				"nivel": pl["nivel"],
				"local_pos": Vector3(pos2.x, y_b, pos2.y),
				"mundo_pos": Datos.local_a_mundo_3d(doc, Vector3(pos2.x, y_b, pos2.y)),
				"abierta": bool(ab.get("abierta", false)),
			})
	return out


func consultar_habitaciones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pl: Dictionary in doc.get("plantas", []):
		var y_b := Datos.y_piso(doc, int(pl["nivel"]))
		for h: Dictionary in pl.get("habitaciones", []):
			var pt: Vector2 = h.get("punto_transitable", Vector2.ZERO)
			out.append({
				"id": h["id"],
				"nivel": h["nivel"],
				"categoria": h["categoria"],
				"nombre": h["nombre"],
				"area": h["area"],
				"perimetro": h["perimetro"],
				"punto_transitable_local": Vector3(pt.x, y_b, pt.y),
				"punto_transitable_mundo": Datos.local_a_mundo_3d(doc, Vector3(pt.x, y_b, pt.y)),
				"vecinos": h.get("vecinos", []),
				"accesos": h.get("accesos", []),
				"material_suelo": h.get("material_suelo", "hormigon"),
			})
	return out


func consultar_plantas() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pl: Dictionary in doc.get("plantas", []):
		var n := int(pl["nivel"])
		out.append({
			"nivel": n,
			"y_piso": Datos.y_piso(doc, n),
			"altura_muro": float(pl.get("altura_muro", 2.7)),
			"n_paredes": pl.get("paredes", []).size(),
			"n_habitaciones": pl.get("habitaciones", []).size(),
			"apoyo": Topo.comprobar_apoyos_planta(doc, n),
		})
	return out


func consultar_escaleras() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pl: Dictionary in doc.get("plantas", []):
		var y_o := Datos.y_piso(doc, int(pl["nivel"]))
		var y_d := Datos.y_piso(doc, int(pl["nivel"]) + 1)
		for esc: Dictionary in pl.get("escaleras", []):
			var el: Vector2 = esc.get("entrada_local", Vector2.ZERO)
			var sl: Vector2 = esc.get("salida_local", Vector2.ZERO)
			out.append({
				"id": esc["id"],
				"tipo": esc["tipo"],
				"nivel_origen": esc["nivel_origen"],
				"nivel_destino": esc["nivel_destino"],
				"peldanos": esc["peldanos"],
				"entrada_mundo": Datos.local_a_mundo_3d(doc, Vector3(el.x, y_o, el.y)),
				"salida_mundo": Datos.local_a_mundo_3d(doc, Vector3(sl.x, y_d, sl.y)),
			})
	return out


func consultar_conexiones_entre_plantas() -> Array[Dictionary]:
	return consultar_escaleras()


func consultar_superficie_construida() -> float:
	var total := 0.0
	for pl: Dictionary in doc.get("plantas", []):
		for h: Dictionary in pl.get("habitaciones", []):
			if Topo.es_habitacion_interior(h):
				total += float(h.get("area", 0.0))
	return total


func consultar_puntos_conexion_cierres() -> Array:
	Topo._actualizar_puntos_cierre(doc)
	return doc.get("exterior", {}).get("puntos_conexion_cierres", [])


func consultar_manifiesto_npc() -> Dictionary:
	var puertas_ext := consultar_puertas_exteriores()
	var puerta_principal := puertas_ext[0] if not puertas_ext.is_empty() else {}
	var garaje_pos: Variant = null
	for p: Dictionary in puertas_ext:
		if str(p.get("subtipo", "")) == "garaje":
			garaje_pos = p["mundo_pos"]
			break
	return {
		"vivienda_id": doc.get("id", ""),
		"parcela_id": doc.get("parcela", {}).get("id", ""),
		"nombre": doc.get("nombre", ""),
		"puerta_principal": puerta_principal,
		"accesos_secundarios": puertas_ext.slice(1) if puertas_ext.size() > 1 else [],
		"entradas_peatonales": consultar_entradas_peatonales(),
		"entradas_vehiculares": consultar_entradas_vehiculares(),
		"garaje_pos": garaje_pos,
		"habitaciones": consultar_habitaciones(),
		"plantas": consultar_plantas(),
		"escaleras": consultar_escaleras(),
		"superficie_m2": consultar_superficie_construida(),
	}


# --- Interacción unificada (procesar_evento para contrato compartido) ---

func _process(delta: float) -> void:
	if not activo:
		return
	_tiempo_sync_entorno += delta
	if _tiempo_sync_entorno >= 0.4:
		_tiempo_sync_entorno = 0.0
		adaptador.sincronizar_entorno()


func _unhandled_input(event: InputEvent) -> void:
	if not activo or adaptador.entrada_gestionada:
		return
	if procesar_evento(event):
		get_viewport().set_input_as_handled()


## Procesa un evento de entrada y devuelve `true` SOLO si lo consumió.
func procesar_evento(event: InputEvent) -> bool:
	if not activo:
		return false

	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.ctrl_pressed and ke.keycode == KEY_Z:
			deshacer()
			return true
		if ke.ctrl_pressed and ke.keycode == KEY_Y:
			rehacer()
			return true
		match ke.keycode:
			KEY_ESCAPE:
				if _punto_ancla != Vector2.INF or not _poligono_temp.is_empty() or _arrastrando_izq or not _handle_activo.is_empty():
					cancelar_operacion()
				elif not seleccion.is_empty():
					seleccion = {}
					seleccion_cambiada.emit(seleccion)
					_actualizar_resaltado_seleccion()
					_actualizar_handles()
				else:
					cancelacion_solicitada.emit()
				return true
			KEY_DELETE:
				return eliminar_seleccion()
			KEY_R, KEY_Q:
				var giro := PI * 0.25 if ke.keycode == KEY_R else -PI * 0.25
				if str(seleccion.get("tipo", "")) == "elemento_ext" and categoria == "SELECCIONAR":
					rotar_elemento_exterior(str(seleccion.id), giro)
				elif str(seleccion.get("tipo", "")) == "abertura":
					invertir_abertura(str(seleccion["id"]))
				else:
					rotacion_actual = fposmod(rotacion_actual + giro, TAU)
					invertir_puerta_act = not invertir_puerta_act
				_actualizar_preview()
				return true
			KEY_SHIFT:
				restriccion_angular = not restriccion_angular
				estado_cambiado.emit()
				return false

	if modo_vista_realista:
		return false

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _esta_sobre_ui(mm.position) and not _arrastrando_izq:
			return false
		_on_mouse_move(mm.position)
		return _arrastrando_izq
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _esta_sobre_ui(mb.position):
					return false
				return _on_press_izq(mb.position)
			else:
				if _arrastrando_izq:
					_on_release_izq(mb.position)
					return true
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if _esta_sobre_ui(mb.position):
				return false
			if categoria in ["PARCELA", "SUELOS", "EXTERIOR", "TECHOS", "PAREDES", "HABITACIONES"] and _poligono_temp.size() >= 3:
				_finalizar_poligono_temp()
			else:
				cancelar_operacion()
			return true
	return false


func _esta_sobre_ui(screen_pos: Vector2) -> bool:
	if verificar_ui_cb.is_valid():
		return bool(verificar_ui_cb.call(screen_pos))
	return false


func _mouse_a_local_crudo(screen_pos: Vector2) -> Vector2:
	var cota_b := float(doc.get("parcela", {}).get("cota_base", 0.0))
	var y_nivel := cota_b + Datos.y_piso(doc, nivel_activo)
	if categoria == "TECHOS":
		var pl_t := Datos.obtener_planta(doc, nivel_activo)
		y_nivel += float(pl_t.get("altura_muro", 2.7))
	elif categoria in ["EXTERIOR", "CERCOS", "CIMIENTOS", "TERRENO"] or (nivel_activo == 0 and categoria in ["SELECCIONAR","DEMOLICION"]):
		var p_t := adaptador.proyectar_raton_a_plano(screen_pos, cota_b)
		if p_t == Vector3.INF:
			return Vector2.INF
		var y_terr := adaptador.altura_en(p_t.x, p_t.z)
		p_t = adaptador.proyectar_raton_a_plano(screen_pos, y_terr)
		if p_t == Vector3.INF:
			return Vector2.INF
		return Datos.mundo_a_local_2d(doc, Vector2(p_t.x, p_t.z))
	var mundo_p := adaptador.proyectar_raton_a_plano(screen_pos, y_nivel)
	if mundo_p == Vector3.INF:
		return Vector2.INF
	return Datos.mundo_a_local_2d(doc, Vector2(mundo_p.x, mundo_p.z))


func _mouse_a_local(screen_pos: Vector2) -> Vector2:
	var raw := _mouse_a_local_crudo(screen_pos)
	if raw == Vector2.INF:
		return Vector2.INF
	var pl := Datos.obtener_planta(doc, nivel_activo)
	var pl_inf: Dictionary = Datos.obtener_planta(doc, nivel_activo - 1) if nivel_activo > 0 else {}
	var res := Topo.aplicar_ajuste(raw, paso_grid, activar_grid, pl, 0.32, _punto_ancla, restriccion_angular or Input.is_key_pressed(KEY_SHIFT), 45.0, pl_inf)
	return res["punto"]


func _buscar_handle_en(raw: Vector2, radio := 0.45) -> Dictionary:
	if raw == Vector2.INF or seleccion.is_empty():
		return {}
	var tipo := str(seleccion.get("tipo", ""))
	var sid := str(seleccion.get("id", ""))
	if tipo == "elemento_ext":
		var ext := _buscar_elemento_ext_en(raw)
		if str(ext.get("id", "")) == sid:
			return {"handle": "elemento_ext", "id": sid, "pos": ext.centro}
	elif tipo == "pared":
		var pi := Datos.buscar_pared(doc, sid)
		if not pi.is_empty():
			var m: Dictionary = pi["pared"]
			var a: Vector2 = m["a"]
			var b: Vector2 = m["b"]
			var mid := (a + b) * 0.5
			if raw.distance_to(a) <= radio:
				return {"handle": "pared_a", "id": sid, "pos": a}
			if raw.distance_to(b) <= radio:
				return {"handle": "pared_b", "id": sid, "pos": b}
			if raw.distance_to(mid) <= radio * 1.15:
				return {"handle": "pared_m", "id": sid, "pos": mid}
	elif tipo == "abertura":
		var ai := Datos.buscar_abertura(doc, sid)
		if not ai.is_empty():
			var ab: Dictionary = ai["abertura"]
			var p_info := Datos.buscar_pared(doc, str(ab["pared_id"]))
			if not p_info.is_empty():
				var pos := (p_info["pared"]["a"] as Vector2).lerp(p_info["pared"]["b"], float(ab["pos_t"]))
				if raw.distance_to(pos) <= maxf(radio, float(ab["ancho"]) * 0.5):
					return {"handle": "abertura", "id": sid, "pos": pos}
	elif tipo == "habitacion":
		var hi := Datos.buscar_habitacion(doc, sid)
		if not hi.is_empty():
			var box := Topo.aabb_poligono(hi["habitacion"]["poligono"])
			var c := box.get_center()
			if raw.distance_to(Vector2(c.x, box.position.y)) <= radio:
				return {"handle": "hab_n", "id": sid, "pos": Vector2(c.x, box.position.y)}
			if raw.distance_to(Vector2(c.x, box.end.y)) <= radio:
				return {"handle": "hab_s", "id": sid, "pos": Vector2(c.x, box.end.y)}
			if raw.distance_to(Vector2(box.position.x, c.y)) <= radio:
				return {"handle": "hab_o", "id": sid, "pos": Vector2(box.position.x, c.y)}
			if raw.distance_to(Vector2(box.end.x, c.y)) <= radio:
				return {"handle": "hab_e", "id": sid, "pos": Vector2(box.end.x, c.y)}
	elif tipo == "techo":
		for t: Dictionary in doc.get("techumbres", []):
			if str(t.get("id", "")) == sid:
				var poli_t: PackedVector2Array = t.get("poligono", PackedVector2Array())
				for vi in poli_t.size():
					if raw.distance_to(poli_t[vi]) <= maxf(radio, 0.55):
						return {"handle": "techo_v", "id": sid, "pos": poli_t[vi], "indice": vi}
				break
	return {}


func _on_press_izq(screen_pos: Vector2) -> bool:
	var raw := _mouse_a_local_crudo(screen_pos)
	var pt := _mouse_a_local(screen_pos)
	if raw == Vector2.INF:
		return false
	_arrastrando_izq = true
	_press_screen = screen_pos
	_press_raw = raw
	_press_local = pt
	_drag_supero_umbral = false
	_drag_hist_guardado = false
	_handle_activo = ""

	# 1. Comprobar handles de edición directa sobre la selección actual.
	var h_hit := _buscar_handle_en(raw, 0.55)
	if not h_hit.is_empty():
		_handle_activo = str(h_hit["handle"])
		_drag_id = str(h_hit["id"])
		_drag_origen = h_hit["pos"]
		_handle_indice = int(h_hit.get("indice", -1))
		return true

	# 2. En modo PARCELA (virtual): permitir arrastrar vértices de la parcela.
	if categoria == "PARCELA" and subherramienta == "vertices":
		var poli_p: PackedVector2Array = doc.get("parcela", {}).get("poligono", PackedVector2Array())
		for i in poli_p.size():
			if raw.distance_to(poli_p[i]) <= 0.75:
				_handle_activo = "vertice_parcela"
				_handle_indice = i
				_drag_origen = poli_p[i]
				return true

	# 3. En modo PAREDES (recta/rectángulo): guardar ancla inicial si aún no existe para soportar arrastre directo.
	if categoria == "PAREDES" and subherramienta in ["recta", "rectangulo"] and _punto_ancla == Vector2.INF:
		_punto_ancla = pt
	elif categoria == "HABITACIONES" and subherramienta in ["crear_rect", "crear_cuadrado", "extender_l"] and _punto_ancla == Vector2.INF:
		_punto_ancla = pt
	elif categoria == "SUELOS" and subherramienta == "rectangulo" and _punto_ancla == Vector2.INF:
		_punto_ancla = pt
	return true


func _on_mouse_move(screen_pos: Vector2) -> void:
	_hover_raw = _mouse_a_local_crudo(screen_pos)
	_hover_local = _mouse_a_local(screen_pos)
	if _arrastrando_izq and screen_pos.distance_to(_press_screen) >= UMBRAL_ARRASTRE_PX:
		_drag_supero_umbral = true

	# Edición directa por arrastre de handles (paredes, aberturas, bordes de habitación, vértices de parcela)
	if _arrastrando_izq and _drag_supero_umbral and not _handle_activo.is_empty():
		var destino := _hover_local if _handle_activo != "abertura" else _hover_raw
		if destino == Vector2.INF:
			return
		if not _drag_hist_guardado:
			_antes_arrastre = Datos.clonar_doc(doc)
			_drag_hist_guardado = true
		match _handle_activo:
			"elemento_ext":
				for el: Dictionary in doc.exterior.elementos:
					if el.id == _drag_id and el.centro != destino and _cabe_elemento(destino, el.rotacion, el.ancho, el.largo):
						el.centro = destino
						reconstruir_planta(0)
						_actualizar_resaltado_seleccion()
						break
			"pared_a", "pared_b":
				if destino.distance_to(_drag_origen) > 0.02:
					if mover_vertice_pared(_drag_origen, destino, nivel_activo, false) > 0:
						_drag_origen = destino
			"pared_m":
				var pi := Datos.buscar_pared(doc, _drag_id)
				if not pi.is_empty():
					var m: Dictionary = pi["pared"]
					var dir := ((m["b"] as Vector2) - (m["a"] as Vector2)).normalized()
					var perp := Vector2(-dir.y, dir.x)
					var delta_proj := perp * (destino - _drag_origen).dot(perp)
					if delta_proj.length() > 0.04:
						if mover_pared(_drag_id, delta_proj, false):
							_drag_origen += delta_proj
			"abertura":
				var ai := Datos.buscar_abertura(doc, _drag_id)
				if not ai.is_empty():
					var p_info := Datos.buscar_pared(doc, str(ai["abertura"]["pared_id"]))
					if not p_info.is_empty():
						var mp: Dictionary = p_info["pared"]
						var a: Vector2 = mp["a"]
						var b: Vector2 = mp["b"]
						var cp := Geometry2D.get_closest_point_to_segment(destino, a, b)
						var t_new := clampf(a.distance_to(cp) / maxf(0.1, a.distance_to(b)), 0.05, 0.95)
						mover_abertura(_drag_id, t_new, false)
			"hab_n", "hab_s", "hab_e", "hab_o":
				_arrastrar_borde_habitacion(_drag_id, _handle_activo, destino)
			"techo_v":
				if _handle_indice >= 0:
					mover_vertice_techo(_drag_id, _handle_indice, destino)
			"vertice_parcela":
				if _handle_indice >= 0:
					var poli_c: PackedVector2Array = doc["parcela"]["poligono"].duplicate()
					poli_c[_handle_indice] = destino
					var val := _validar_parcela_actual(poli_c)
					if bool(val["ok"]):
						doc["parcela"]["poligono"] = Topo.asegurar_ccw(poli_c)
						Topo._actualizar_puntos_cierre(doc)
						reconstruir_todo()
						estado_cambiado.emit()
		return

	_actualizar_preview()


func _arrastrar_borde_habitacion(hab_id: String, borde: String, destino: Vector2) -> void:
	var hi := Datos.buscar_habitacion(doc, hab_id)
	if hi.is_empty():
		return
	var h: Dictionary = hi["habitacion"]
	var pl: Dictionary = hi["planta"]
	var box := Topo.aabb_poligono(h["poligono"])
	var eje_y := borde in ["hab_n", "hab_s"]
	var ref_val := box.position.y if borde == "hab_n" else (box.end.y if borde == "hab_s" else (box.position.x if borde == "hab_o" else box.end.x))
	var dest_val := destino.y if eje_y else destino.x
	var delta_val := dest_val - ref_val
	if absf(delta_val) < 0.08:
		return
	var movidos := {}
	for pid: String in h.get("pared_ids", []):
		var pi := Datos.buscar_pared(doc, pid)
		if pi.is_empty():
			continue
		var m: Dictionary = pi["pared"]
		for pv: Vector2 in [m["a"], m["b"]]:
			var coord := pv.y if eje_y else pv.x
			if absf(coord - ref_val) <= 0.12:
				var kv := Topo._clave_v(pv)
				if not movidos.has(kv):
					movidos[kv] = true
					var np := Vector2(pv.x, dest_val) if eje_y else Vector2(dest_val, pv.y)
					Topo.mover_vertice(pl, pv, np)
	Topo.recalcular_habitaciones(doc, pl)
	reconstruir_planta(int(pl["nivel"]))
	reconstruir_techos_si_auto()
	_actualizar_resaltado_seleccion()
	_actualizar_handles()
	estado_cambiado.emit()


func _on_release_izq(screen_pos: Vector2) -> void:
	var fue_arrastre := _drag_supero_umbral
	var handle_usado := _handle_activo
	if _drag_hist_guardado and not _antes_arrastre.is_empty():
		historial.registrar(_antes_arrastre, "arrastrar_" + handle_usado)
		_antes_arrastre = {}
		estado_cambiado.emit()
	_arrastrando_izq = false
	_drag_supero_umbral = false
	_handle_activo = ""
	_drag_id = ""
	_drag_hist_guardado = false
	if not handle_usado.is_empty():
		_actualizar_handles()
		return

	var raw := _mouse_a_local_crudo(screen_pos)
	var pt := _mouse_a_local(screen_pos)
	if raw == Vector2.INF or pt == Vector2.INF:
		return

	# Si fue arrastre en herramientas de caja/pared, confirmar directamente al soltar!
	if fue_arrastre:
		if categoria == "PAREDES" and subherramienta == "recta" and _punto_ancla != Vector2.INF:
			agregar_pared(_punto_ancla, pt)
			_punto_ancla = Vector2.INF
			_actualizar_preview()
			return
		if categoria == "PAREDES" and subherramienta == "rectangulo" and _punto_ancla != Vector2.INF:
			agregar_rectangulo_paredes(_punto_ancla, pt)
			_punto_ancla = Vector2.INF
			_actualizar_preview()
			return
		if categoria == "HABITACIONES" and subherramienta in ["crear_rect", "crear_cuadrado", "extender_l"] and _punto_ancla != Vector2.INF:
			var p_end := pt
			if subherramienta == "crear_cuadrado":
				var d := pt - _punto_ancla
				var s := maxf(absf(d.x), absf(d.y))
				p_end = _punto_ancla + Vector2(signf(d.x if d.x != 0 else 1.0) * s, signf(d.y if d.y != 0 else 1.0) * s)
			crear_habitacion_rect(_punto_ancla, p_end)
			_punto_ancla = Vector2.INF
			_actualizar_preview()
			return
		if categoria == "SUELOS" and subherramienta == "rectangulo" and _punto_ancla != Vector2.INF:
			var x0 := minf(_punto_ancla.x, pt.x)
			var x1 := maxf(_punto_ancla.x, pt.x)
			var z0 := minf(_punto_ancla.y, pt.y)
			var z1 := maxf(_punto_ancla.y, pt.y)
			if x1 - x0 >= 0.2 and z1 - z0 >= 0.2:
				pintar_suelo_area(PackedVector2Array([Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)]))
			_punto_ancla = Vector2.INF
			_actualizar_preview()
			return

	# Si fue clic corto, ejecutar la lógica clásica de dos clics / colocación.
	_on_click_corto(pt, raw)


func _on_click_corto(pt: Vector2, raw: Vector2) -> void:
	var pl := Datos.obtener_planta(doc, nivel_activo)
	if categoria in ["SELECCIONAR", "DEMOLICION"]:
		var pieza := _buscar_pieza(raw, pl)
		if not pieza.is_empty():
			if categoria == "DEMOLICION":
				eliminar_elemento(pieza.tipo, pieza.id)
			else:
				seleccion = pieza
				_actualizar_resaltado_seleccion()
				_actualizar_handles()
				seleccion_cambiada.emit(pieza)
				estado_cambiado.emit()
			return

	match categoria:
		"CERCOS":
			if _punto_ancla == Vector2.INF or agregar_cerco(_punto_ancla, pt, estilo_cerco, puerta_cerco).ok:
				_punto_ancla = pt
		"SELECCIONAR":
			var hit_ab_s := _buscar_abertura_cercana(raw, pl, 0.70)
			if not hit_ab_s.is_empty():
				seleccion = {"tipo": "abertura", "id": hit_ab_s["id"]}
			else:
				var hit_p_s := _buscar_pared_cercana(raw, pl, 0.55)
				if not hit_p_s.is_empty():
					seleccion = {"tipo": "pared", "id": hit_p_s["pared"]["id"]}
				else:
					var hab_s := _buscar_habitacion_en(raw, pl)
					if not hab_s.is_empty():
						seleccion = {"tipo": "habitacion", "id": hab_s["id"]}
					else:
						var hit_el_s := _buscar_elemento_ext_en(raw)
						if not hit_el_s.is_empty():
							seleccion = {"tipo": "elemento_ext", "id": hit_el_s["id"]}
						else:
							var hit_t_s := buscar_techo_en(raw)
							if not hit_t_s.is_empty():
								seleccion = {"tipo": "techo", "id": hit_t_s["id"]}
							else:
								seleccion.clear()
			_actualizar_resaltado_seleccion()
			_actualizar_handles()
			seleccion_cambiada.emit(seleccion)
			estado_cambiado.emit()
		"PAREDES":
			if subherramienta == "rectangulo":
				if _punto_ancla != Vector2.INF and _punto_ancla.distance_to(pt) > 0.35:
					agregar_rectangulo_paredes(_punto_ancla, pt)
					_punto_ancla = Vector2.INF
				else:
					_punto_ancla = pt
			elif subherramienta == "poligono":
				_poligono_temp.append(pt)
				_punto_ancla = pt
			else:
				if _punto_ancla != Vector2.INF and _punto_ancla.distance_to(pt) >= Topo.MIN_LONG_PARED:
					agregar_pared(_punto_ancla, pt)
					_punto_ancla = pt if subherramienta == "polilinea" else Vector2.INF
				else:
					_punto_ancla = pt
		"HABITACIONES":
			if subherramienta in ["crear_rect", "crear_cuadrado", "extender_l"]:
				if _punto_ancla != Vector2.INF and _punto_ancla.distance_to(pt) > 0.5:
					var p_end2 := pt
					if subherramienta == "crear_cuadrado":
						var d2 := pt - _punto_ancla
						var s2 := maxf(absf(d2.x), absf(d2.y))
						p_end2 = _punto_ancla + Vector2(signf(d2.x if d2.x != 0 else 1.0) * s2, signf(d2.y if d2.y != 0 else 1.0) * s2)
					crear_habitacion_rect(_punto_ancla, p_end2)
					_punto_ancla = Vector2.INF
				else:
					_punto_ancla = pt
			elif subherramienta == "poligono":
				_poligono_temp.append(pt)
				_punto_ancla = pt
			else: # modo editar
				var hab := _buscar_habitacion_en(raw, pl)
				if not hab.is_empty():
					seleccion = {"tipo": "habitacion", "id": hab["id"]}
					_actualizar_resaltado_seleccion()
					_actualizar_handles()
					seleccion_cambiada.emit(seleccion)
					estado_cambiado.emit()
		"PARCELA":
			if subherramienta == "acceso":
				fijar_acceso_principal(pt)
			elif subherramienta == "acceso_vehicular":
				fijar_acceso_vehicular(pt, true)
			elif subherramienta == "poligonal":
				_poligono_temp.append(pt)
				_punto_ancla = pt
		"SUELOS":
			if subherramienta in ["habitacion", "relleno"]:
				var h := _buscar_habitacion_en(raw, pl)
				if not h.is_empty():
					pintar_suelo_habitacion(str(h["id"]), mat_suelo_act)
			elif subherramienta == "area":
				var pincel := PackedVector2Array()
				for k in 12:
					pincel.append(pt + Vector2.from_angle(TAU * float(k) / 12.0) * radio_pincel_suelo)
				pintar_suelo_area(pincel, mat_suelo_act)
			elif subherramienta == "restaurar":
				var hr := _buscar_habitacion_en(raw, pl)
				if not hr.is_empty():
					restaurar_suelo_habitacion(str(hr["id"]))
			elif subherramienta == "rectangulo":
				if _punto_ancla != Vector2.INF and _punto_ancla.distance_to(pt) > 0.25:
					var x0 := minf(_punto_ancla.x, pt.x)
					var x1 := maxf(_punto_ancla.x, pt.x)
					var z0 := minf(_punto_ancla.y, pt.y)
					var z1 := maxf(_punto_ancla.y, pt.y)
					pintar_suelo_area(PackedVector2Array([Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)]))
					_punto_ancla = Vector2.INF
				else:
					_punto_ancla = pt
			else:
				_poligono_temp.append(pt)
				_punto_ancla = pt
		"PUERTAS", "VENTANAS":
			# Seleccionar abertura existente si el clic cae encima; si no, insertar en pared usando proyección CRUDA (sin snap a esquina).
			var hit_ab_e := _buscar_abertura_cercana(raw, pl, 0.55)
			if not hit_ab_e.is_empty() and str(hit_ab_e.get("clase", "")) == ("puerta" if categoria == "PUERTAS" else "ventana"):
				seleccion = {"tipo": "abertura", "id": hit_ab_e["id"]}
				_actualizar_resaltado_seleccion()
				_actualizar_handles()
				seleccion_cambiada.emit(seleccion)
				estado_cambiado.emit()
				return
			var hit := _buscar_pared_cercana(raw, pl, 0.90)
			if not hit.is_empty():
				var clase := "puerta" if categoria == "PUERTAS" else "ventana"
				var sub := tipo_puerta_act if clase == "puerta" else tipo_ventana_act
				var res_ab := agregar_abertura(str(hit["pared"]["id"]), clase, sub, float(hit["t"]))
				if bool(res_ab.get("ok", false)):
					seleccion = {"tipo": "abertura", "id": res_ab["id"]}
					seleccion_cambiada.emit(seleccion)
		"ESCALERAS":
			agregar_escalera(tipo_escalera_act, pt, rotacion_actual)
		"TECHOS":
			if subherramienta == "manual":
				_poligono_temp.append(pt)
				_punto_ancla = pt
			else:
				var hit_t := buscar_techo_en(raw)
				if not hit_t.is_empty():
					seleccion = {"tipo": "techo", "id": str(hit_t["id"])}
					seleccion_cambiada.emit(seleccion)
					_actualizar_resaltado_seleccion()
					_actualizar_handles()
				else:
					generar_techo_automatico(tipo_techo_act, mat_techo_act, color_techo_act, pendiente_techo_act, alero_techo_act, rotacion_actual)
		"EXTERIOR":
			if subherramienta == "superficie":
				_poligono_temp.append(pt)
				_punto_ancla = pt
			else:
				agregar_elemento_exterior(tipo_ext_act, pt, rotacion_actual)
		"PINTURA":
			var hp := _buscar_pared_cercana(raw, pl, 0.80)
			if not hp.is_empty():
				pintar_pared(str(hp["pared"]["id"]), subherramienta != "interior", mat_pintura_act, color_pintura_act)
		"DEMOLICION":
			var hit_ab := _buscar_abertura_cercana(raw, pl, 0.65)
			if not hit_ab.is_empty():
				eliminar_elemento("abertura", str(hit_ab["id"]))
				return
			var hit_p := _buscar_pared_cercana(raw, pl, 0.55)
			if not hit_p.is_empty():
				eliminar_elemento("pared", str(hit_p["pared"]["id"]))
				return
			var hit_ex_d := _buscar_elemento_ext_en(raw)
			if not hit_ex_d.is_empty():
				eliminar_elemento("elemento_ext", str(hit_ex_d["id"]))
				return
			var hit_t_d := buscar_techo_en(raw)
			if not hit_t_d.is_empty():
				eliminar_elemento("techo", str(hit_t_d["id"]))
				return
	_actualizar_preview()


func _finalizar_poligono_temp() -> void:
	if _poligono_temp.size() < 3:
		_cancelar_trazo()
		return
	var poly := _poligono_temp.duplicate()
	_poligono_temp.clear()
	_punto_ancla = Vector2.INF
	match categoria:
		"PARCELA":
			establecer_poligono_parcela(poly)
		"PAREDES", "HABITACIONES":
			agregar_poligono_paredes(poly, nivel_activo, true)
		"SUELOS":
			pintar_suelo_area(poly)
		"EXTERIOR":
			agregar_superficie_exterior(poly)
		"TECHOS":
			agregar_techo_manual(poly, "", "", nivel_activo, pendiente_techo_act, rotacion_actual)


func _cancelar_trazo() -> void:
	_ultima_medida = ""
	_hover_valido = true
	_punto_ancla = Vector2.INF
	_poligono_temp.clear()
	_nodo_preview.mesh = ArrayMesh.new()
	_nodo_guias_overlay.mesh = ArrayMesh.new()
	_nodo_guias_overlay.visible = false


func _buscar_pared_cercana(pt: Vector2, pl: Dictionary, max_dist := 0.85) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_d := max_dist
	for m: Dictionary in pl.get("paredes", []):
		var a: Vector2 = m["a"]
		var b: Vector2 = m["b"]
		var cp := Geometry2D.get_closest_point_to_segment(pt, a, b)
		var d := cp.distance_to(pt)
		if d < mejor_d:
			mejor_d = d
			var ab := b - a
			var t := clampf((cp - a).dot(ab) / maxf(1e-5, ab.length_squared()), 0.03, 0.97)
			mejor = {"pared": m, "t": t, "dist": d, "punto": cp}
	return mejor


func _buscar_abertura_cercana(pt: Vector2, pl: Dictionary, max_dist := 0.65) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_d := max_dist
	for ab: Dictionary in pl.get("aberturas", []):
		var p_info := Datos.buscar_pared(doc, str(ab["pared_id"]))
		if p_info.is_empty():
			continue
		var m: Dictionary = p_info["pared"]
		var pos := (m["a"] as Vector2).lerp(m["b"], float(ab.get("pos_t", 0.5)))
		var d := pos.distance_to(pt)
		if d < mejor_d:
			mejor_d = d
			mejor = ab
	return mejor


func _buscar_habitacion_en(pt: Vector2, pl: Dictionary) -> Dictionary:
	for h: Dictionary in pl.get("habitaciones", []):
		if Geometry2D.is_point_in_polygon(pt, h.get("poligono", PackedVector2Array())):
			return h
	return {}


func _actualizar_preview() -> void:
	var anterior := _ultima_medida
	var valido := _hover_valido
	_generar_preview()
	if anterior != _ultima_medida or valido != _hover_valido:
		medida_cambiada.emit(_ultima_medida, _hover_valido)


func _generar_preview() -> void:
	if not activo or modo_vista_realista or _hover_local == Vector2.INF:
		_nodo_preview.mesh = ArrayMesh.new()
		_nodo_guias_overlay.visible = false
		return
	var buf := Geo.BufferMalla.new()
	var g_pts := PackedVector3Array()
	var g_cols := PackedColorArray()
	var y_b := Datos.y_piso(doc, nivel_activo)
	var pl_act := Datos.obtener_planta(doc, nivel_activo)
	var y_top := y_b + float(pl_act.get("altura_muro", 2.7)) + 0.05
	_hover_valido = true
	_ultima_medida = ""

	# Previsualización dedicada Techumbres V3 (siempre sobre la coronación de muros y visible encima).
	if categoria == "TECHOS":
		var poli_prev := _poligono_temp.duplicate()
		if subherramienta == "manual":
			poli_prev.append(_hover_local)
			_hover_valido = poli_prev.size() < 3 or _techo_manual_valido(poli_prev, nivel_activo)
			var pr := Geo.construir_preview_techo_v3(doc, poli_prev, tipo_techo_act, pendiente_techo_act, alero_techo_act, rotacion_actual, nivel_activo, _hover_valido)
			_nodo_preview.mesh = pr["solido"]
			_nodo_preview.material_override = Materiales.material_preview_ok() if _hover_valido else Materiales.material_preview_err()
			_nodo_guias_overlay.mesh = pr["guias"]
			_nodo_guias_overlay.visible = true
			_ultima_medida = "Techo manual · %d vértices · %.0f° (clic derecho cierra)" % [_poligono_temp.size(), pendiente_techo_act]
			return
		var clave := [tipo_techo_act,mat_techo_act,color_techo_act,pendiente_techo_act,alero_techo_act,rotacion_actual,nivel_activo]
		if _cache_cubierta.get("clave") != clave:
			var sim := _generar_cubierta(tipo_techo_act,mat_techo_act,color_techo_act,pendiente_techo_act,alero_techo_act,rotacion_actual,-1,false,true)
			var lineas := ArrayMesh.new()
			for t: Dictionary in Geo._alas_visibles(sim):
				var guia := Geo.construir_preview_techo_v3(sim,t.poligono,t.tipo,t.pendiente_deg,t.alero,t.orientacion,t.nivel_base,true,false)
				if guia.guias.get_surface_count():
					lineas.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,guia.guias.surface_get_arrays(0))
			_cache_cubierta = {"clave":clave,"mesh":Geo.construir_techos_malla(sim),"guias":lineas,"cantidad":sim.techumbres.size()}
		_hover_valido = _cache_cubierta.cantidad > 0
		_nodo_preview.mesh = _cache_cubierta.mesh
		_nodo_preview.material_override = Materiales.material_preview_ok()
		_nodo_guias_overlay.mesh = _cache_cubierta.guias
		_nodo_guias_overlay.visible = _hover_valido
		_ultima_medida = "Techo %s (%d alas) · %.0f° · alero %.2f m" % [tipo_techo_act,_cache_cubierta.cantidad,pendiente_techo_act,alero_techo_act] if _hover_valido else "Cierra una habitación para generar una cubierta"
		return

	var add_ln := func(a3: Vector3, b3: Vector3, c: Color) -> void:
		g_pts.append(a3)
		g_pts.append(b3)
		g_cols.append(c)
		g_cols.append(c)

	if (categoria == "PAREDES" and subherramienta == "rectangulo" and _punto_ancla != Vector2.INF) or (categoria == "HABITACIONES" and subherramienta in ["crear_rect", "crear_cuadrado", "extender_l"] and _punto_ancla != Vector2.INF):
		var p_fin := _hover_local
		if subherramienta == "crear_cuadrado":
			var d := _hover_local - _punto_ancla
			var s := maxf(absf(d.x), absf(d.y))
			p_fin = _punto_ancla + Vector2(signf(d.x if d.x != 0 else 1.0) * s, signf(d.y if d.y != 0 else 1.0) * s)
		var x0 := minf(_punto_ancla.x, p_fin.x)
		var x1 := maxf(_punto_ancla.x, p_fin.x)
		var z0 := minf(_punto_ancla.y, p_fin.y)
		var z1 := maxf(_punto_ancla.y, p_fin.y)
		var esq := [Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)]
		for i in 4:
			buf.prisma_orientado(esq[i], esq[(i + 1) % 4], y_b, y_b + altura_muro_act, grosor_muro_act, Color.WHITE, Color.WHITE, Color.WHITE)
			add_ln.call(Vector3(esq[i].x, y_top, esq[i].y), Vector3(esq[(i + 1) % 4].x, y_top, esq[(i + 1) % 4].y), Color(1.0, 0.85, 0.22, 1.0))
		Geo.agregar_losa_poligonal(buf, PackedVector2Array(esq), y_b + 0.05, 0.0, Color.WHITE, [], false)
		_ultima_medida = "%.2f × %.2f m (%.1f m²)" % [x1 - x0, z1 - z0, (x1 - x0) * (z1 - z0)]
		_hover_valido = (x1 - x0 >= 0.5 and z1 - z0 >= 0.5) and Topo.contorno_en_parcela(doc, PackedVector2Array(esq))
	elif categoria == "PAREDES" and _punto_ancla != Vector2.INF:
		var fin_m := _hover_local
		if longitud_objetivo > 0.25 and _punto_ancla.distance_to(_hover_local) > 0.05:
			fin_m = _punto_ancla + (_hover_local - _punto_ancla).normalized() * longitud_objetivo
		var l := _punto_ancla.distance_to(fin_m)
		buf.prisma_orientado(_punto_ancla, fin_m, y_b, y_b + altura_muro_act, grosor_muro_act, Color.WHITE, Color.WHITE, Color.WHITE)
		_hover_valido = l >= Topo.MIN_LONG_PARED and Topo.segmento_en_parcela(doc, _punto_ancla, fin_m)
		var c_guia := Color(1.0, 0.85, 0.22, 1.0) if _hover_valido else Color(1.0, 0.28, 0.24, 1.0)
		add_ln.call(Vector3(_punto_ancla.x, y_top, _punto_ancla.y), Vector3(fin_m.x, y_top, fin_m.y), c_guia)
		# Líneas de alineación H/V blancas de precisión
		if absf(fin_m.x - _punto_ancla.x) < 0.08:
			add_ln.call(Vector3(fin_m.x, y_b + 0.1, fin_m.y - 4.0), Vector3(fin_m.x, y_b + 0.1, fin_m.y + 4.0), Color(1.0, 1.0, 1.0, 0.65))
		elif absf(fin_m.y - _punto_ancla.y) < 0.08:
			add_ln.call(Vector3(fin_m.x - 4.0, y_b + 0.1, fin_m.y), Vector3(fin_m.x + 4.0, y_b + 0.1, fin_m.y), Color(1.0, 1.0, 1.0, 0.65))
		_ultima_medida = "Largo: %.2f m · Alt.: %.2f m" % [l, altura_muro_act]
	elif categoria == "SUELOS" and subherramienta == "rectangulo" and _punto_ancla != Vector2.INF:
		var xs0 := minf(_punto_ancla.x, _hover_local.x)
		var xs1 := maxf(_punto_ancla.x, _hover_local.x)
		var zs0 := minf(_punto_ancla.y, _hover_local.y)
		var zs1 := maxf(_punto_ancla.y, _hover_local.y)
		Geo.agregar_losa_poligonal(buf, PackedVector2Array([Vector2(xs0, zs1), Vector2(xs1, zs1), Vector2(xs1, zs0), Vector2(xs0, zs0)]), y_b + 0.04, 0.0, Color.WHITE, [], false)
		_ultima_medida = "Suelo %.2f × %.2f m" % [xs1 - xs0, zs1 - zs0]
	elif categoria == "SUELOS" and subherramienta == "area":
		var pincel := PackedVector2Array()
		for k in 12:
			pincel.append(_hover_local + Vector2.from_angle(TAU * float(k) / 12.0) * radio_pincel_suelo)
		Geo.agregar_losa_poligonal(buf, pincel, y_b + 0.04, 0.0, Color.WHITE, [], false)
		_ultima_medida = "Pincel Ø %.1f m" % (radio_pincel_suelo * 2.0)
	elif categoria == "SUELOS" and subherramienta in ["habitacion", "relleno", "restaurar"]:
		var hs := _buscar_habitacion_en(_hover_raw, pl_act)
		if not hs.is_empty():
			Geo.agregar_losa_poligonal(buf, hs["poligono"], y_b + 0.045, 0.0, Color.WHITE, [], false)
			_ultima_medida = "%s (%.1f m²)" % [hs["nombre"], float(hs["area"])]
	elif categoria in ["PUERTAS", "VENTANAS"] and _hover_raw != Vector2.INF:
		var hit := _buscar_pared_cercana(_hover_raw, pl_act, 1.0)
		if not hit.is_empty():
			var clase := "puerta" if categoria == "PUERTAS" else "ventana"
			var cat_d: Dictionary = Datos.TIPOS_PUERTA if clase == "puerta" else Datos.TIPOS_VENTANA
			var sub := tipo_puerta_act if clase == "puerta" else tipo_ventana_act
			var def: Dictionary = cat_d[sub]
			var sill := 0.0 if clase == "puerta" else float(def.get("antepecho", 0.9))
			var val := Topo.validar_abertura(pl_act, hit["pared"], float(hit["t"]), float(def["ancho"]), float(def["alto"]), sill)
			_hover_valido = bool(val["ok"])
			var cp: Vector2 = hit["punto"]
			var m: Dictionary = hit["pared"]
			var dir := ((m["b"] as Vector2) - (m["a"] as Vector2)).normalized()
			var n2 := Vector2(-dir.y, dir.x) * (-1.0 if invertir_puerta_act else 1.0)
			buf.prisma_orientado(cp - dir * float(def["ancho"]) * 0.5, cp + dir * float(def["ancho"]) * 0.5, y_b + sill, y_b + sill + float(def["alto"]), 0.28, Color.WHITE, Color.WHITE, Color.WHITE)
			if clase == "puerta":
				var h_pos := cp - dir * (float(def["ancho"]) * 0.45)
				var w_d := float(def["ancho"]) * 0.9
				buf.prisma_orientado(h_pos, h_pos + n2 * w_d, y_b + 0.05, y_b + 0.14, 0.08, Color.WHITE, Color.WHITE, Color.WHITE)
				# Arco de barrido visible encima de las paredes
				var prev_arc := h_pos + dir * w_d
				for step_i in range(1, 9):
					var ang := (PI * 0.5) * float(step_i) / 8.0
					var next_arc := h_pos + (dir * cos(ang) + n2 * sin(ang)) * w_d
					add_ln.call(Vector3(prev_arc.x, y_b + 0.25, prev_arc.y), Vector3(next_arc.x, y_b + 0.25, next_arc.y), Color(1.0, 0.85, 0.22, 1.0))
					prev_arc = next_arc
			_ultima_medida = "%s (%.2f×%.2f m)" % [def["nombre"], def["ancho"], def["alto"]]
			if not _hover_valido:
				_ultima_medida += " · " + str(val["error"])
	elif categoria == "CERCOS" and _punto_ancla != Vector2.INF:
		var tramo := _tramo_cerco(_punto_ancla, _hover_local, estilo_cerco, puerta_cerco)
		_hover_valido = not tramo.is_empty()
		_ultima_medida = "Tramo %.2f m" % _punto_ancla.distance_to(_hover_local)
		if _hover_valido:
			Cercos.agregar(buf, [], {"parcela": doc.parcela, "exterior": {"cercos": [tramo]}}, adaptador.callable_altura())
		else:
			buf.prisma_orientado(_punto_ancla, _hover_local, 0, 1, 0.14, Color.WHITE, Color.WHITE, Color.WHITE)
	elif categoria == "ESCALERAS":
		var esc := Datos.crear_escalera({"seq": 0}, tipo_escalera_act, _hover_local, rotacion_actual, nivel_activo)
		Topo.recalcular_escalera(doc, esc)
		_hover_valido = Topo.contorno_en_parcela(doc, esc.poligono_hueco)
		Geo._construir_escalera(buf, doc, esc, y_b)
		_ultima_medida = "Escalera " + tipo_escalera_act + " · R para rotar"
	elif categoria == "EXTERIOR" and subherramienta != "superficie":
		var def_e: Dictionary = Datos.TIPOS_ELEMENTO_EXT.get(tipo_ext_act, Datos.TIPOS_ELEMENTO_EXT["terraza"])
		var wm_e := Datos.local_a_mundo_2d(doc, _hover_local)
		var y_e := adaptador.altura_en(wm_e.x, wm_e.y) - float(doc.get("parcela", {}).get("cota_base", 0.0))
		_hover_valido = _cabe_elemento(_hover_local, rotacion_actual, def_e.ancho, def_e.largo)
		if tipo_ext_act in ["sendero","entrada_vehicular","estacionamiento"]:
			Geo._pavimento(buf,doc,adaptador.callable_altura(),_hover_local,rotacion_actual,def_e.ancho,def_e.largo,def_e.alto,Color.WHITE,tipo_ext_act=="estacionamiento")
		else:
			Geo._construir_elemento_exterior_malla(buf, tipo_ext_act, _hover_local, y_e, rotacion_actual, def_e.ancho, def_e.largo, def_e.alto, Color.WHITE)
		_ultima_medida = "%s (%.1f×%.1f m) · R rotar" % [def_e["nombre"], def_e["ancho"], def_e["largo"]]
	elif not _poligono_temp.is_empty():
		for i in _poligono_temp.size():
			var p0 := _poligono_temp[i]
			var p1 := _poligono_temp[i + 1] if i + 1 < _poligono_temp.size() else _hover_local
			buf.prisma_orientado(p0, p1, y_b + 0.02, y_b + 0.22, 0.14, Color.WHITE, Color.WHITE, Color.WHITE)
			add_ln.call(Vector3(p0.x, y_top, p0.y), Vector3(p1.x, y_top, p1.y), Color(1.0, 0.85, 0.22, 1.0))
		_ultima_medida = "%d vértices (clic derecho cierra)" % _poligono_temp.size()
	else:
		buf.caja(Vector3(_hover_local.x, y_b + 0.08, _hover_local.y), Vector3(0.28, 0.14, 0.28), Color.WHITE)
		add_ln.call(Vector3(_hover_local.x - 0.35, y_b + 0.15, _hover_local.y), Vector3(_hover_local.x + 0.35, y_b + 0.15, _hover_local.y), Color(1.0, 0.85, 0.22, 1.0))
		add_ln.call(Vector3(_hover_local.x, y_b + 0.15, _hover_local.y - 0.35), Vector3(_hover_local.x, y_b + 0.15, _hover_local.y + 0.35), Color(1.0, 0.85, 0.22, 1.0))

	_nodo_preview.mesh = buf.a_malla()
	_nodo_preview.material_override = Materiales.material_preview_ok() if _hover_valido else Materiales.material_preview_err()
	if not g_pts.is_empty():
		var mesh_g := ArrayMesh.new()
		var arr_g := []
		arr_g.resize(Mesh.ARRAY_MAX)
		arr_g[Mesh.ARRAY_VERTEX] = g_pts
		arr_g[Mesh.ARRAY_COLOR] = g_cols
		mesh_g.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr_g)
		_nodo_guias_overlay.mesh = mesh_g
		_nodo_guias_overlay.visible = true
	else:
		_nodo_guias_overlay.visible = false


func _actualizar_resaltado_seleccion() -> void:
	if not activo or modo_vista_realista or seleccion.is_empty():
		_nodo_seleccion.visible = false
		return
	var buf := Geo.BufferMalla.new()
	var tipo := str(seleccion.get("tipo", ""))
	var sid := str(seleccion.get("id", ""))
	if tipo == "superficie_ext":
		for sup: Dictionary in doc.exterior.superficies:
			if sup.id == sid:
				Geo.superficie_terreno(buf,doc,adaptador.callable_altura(),sup.poligono,0.09,Color.WHITE)
	elif tipo == "cerco":
		for tramo: Dictionary in doc.exterior.cercos:
			if tramo.id == sid:
				Cercos.agregar(buf, [], {"parcela": doc.parcela, "exterior": {"cercos": [tramo]}}, adaptador.callable_altura())
	elif tipo == "escalera":
		for esc: Dictionary in Datos.obtener_planta(doc, nivel_activo).escaleras:
			if esc.id == sid:
				Geo.agregar_losa_poligonal(buf, esc.poligono_hueco, Datos.y_piso(doc, nivel_activo) + 0.06, 0.03, Color.WHITE)
	elif tipo == "habitacion":
		var info := Datos.buscar_habitacion(doc, sid)
		if not info.is_empty():
			var y_b := Datos.y_piso(doc, int(info["planta"]["nivel"])) + 0.04
			Geo.agregar_losa_poligonal(buf, info["habitacion"]["poligono"], y_b, 0.04, Color.WHITE, [], false)
	elif tipo == "pared":
		var pi := Datos.buscar_pared(doc, sid)
		if not pi.is_empty():
			var m: Dictionary = pi["pared"]
			var y_p := Datos.y_piso(doc, int(pi["planta"]["nivel"]))
			buf.prisma_orientado(m["a"], m["b"], y_p, y_p + float(m["altura"]) + 0.04, float(m["grosor"]) + 0.08, Color.WHITE, Color.WHITE, Color.WHITE)
	elif tipo == "abertura":
		var ai := Datos.buscar_abertura(doc, sid)
		if not ai.is_empty():
			var ab: Dictionary = ai["abertura"]
			var p_info := Datos.buscar_pared(doc, str(ab["pared_id"]))
			if not p_info.is_empty():
				var mp: Dictionary = p_info["pared"]
				var dir := ((mp["b"] as Vector2) - (mp["a"] as Vector2)).normalized()
				var cp := (mp["a"] as Vector2).lerp(mp["b"], float(ab["pos_t"]))
				var y_a := Datos.y_piso(doc, int(ai["planta"]["nivel"])) + float(ab.get("antepecho", 0.0))
				buf.prisma_orientado(cp - dir * float(ab["ancho"]) * 0.5, cp + dir * float(ab["ancho"]) * 0.5, y_a, y_a + float(ab["alto"]), float(mp["grosor"]) + 0.14, Color.WHITE, Color.WHITE, Color.WHITE)
	elif tipo == "elemento_ext":
		for el_s: Dictionary in doc.get("exterior", {}).get("elementos", []):
			if str(el_s.get("id", "")) == sid:
				var ce: Vector2 = el_s.get("centro", Vector2.ZERO)
				var he := maxf(0.25, float(el_s.get("alto", 0.8)))
				var punto := Datos.local_a_mundo_2d(doc,ce)
				var cota := adaptador.altura_en(punto.x,punto.y) - float(doc.parcela.cota_base)
				buf.caja(Vector3(ce.x, cota + he * 0.5, ce.y), Vector3(float(el_s.get("ancho", 1.0)) + 0.14, he + 0.10, float(el_s.get("largo", 1.0)) + 0.14), Color.WHITE, -float(el_s.get("rotacion", 0.0)))
				break
	elif tipo == "techo":
		for t_s: Dictionary in doc.get("techumbres", []):
			if str(t_s.get("id", "")) == sid:
				var n_bt := int(t_s.get("nivel_base", 0))
				var pl_bt := Datos.obtener_planta(doc, n_bt)
				var yt_s := Datos.y_piso(doc, n_bt) + float(pl_bt.get("altura_muro", 2.7)) + 0.06
				Geo.agregar_losa_poligonal(buf, t_s.get("poligono", PackedVector2Array()), yt_s, 0.05, Color.WHITE, [], false)
				break
	_nodo_seleccion.mesh = buf.a_malla()
	_nodo_seleccion.visible = not buf.vacio()


func _actualizar_handles() -> void:
	if not activo or modo_vista_realista:
		_nodo_handles.visible = false
		return
	var buf := Geo.BufferMalla.new()
	var y_h := Datos.y_piso(doc, nivel_activo) + 0.25
	var tipo := str(seleccion.get("tipo", ""))
	var sid := str(seleccion.get("id", ""))
	if tipo == "pared":
		var pi := Datos.buscar_pared(doc, sid)
		if not pi.is_empty():
			var m: Dictionary = pi["pared"]
			var a: Vector2 = m["a"]
			var b: Vector2 = m["b"]
			var mid := (a + b) * 0.5
			buf.caja(Vector3(a.x, y_h + float(m["altura"]) * 0.45, a.y), Vector3(0.32, 0.32, 0.32), Color.WHITE)
			buf.caja(Vector3(b.x, y_h + float(m["altura"]) * 0.45, b.y), Vector3(0.32, 0.32, 0.32), Color.WHITE)
			buf.caja(Vector3(mid.x, y_h + float(m["altura"]) * 0.5, mid.y), Vector3(0.42, 0.24, 0.42), Color.WHITE)
	elif tipo == "habitacion":
		var hi := Datos.buscar_habitacion(doc, sid)
		if not hi.is_empty():
			var box := Topo.aabb_poligono(hi["habitacion"]["poligono"])
			var c := box.get_center()
			for hp: Vector2 in [Vector2(c.x, box.position.y), Vector2(c.x, box.end.y), Vector2(box.position.x, c.y), Vector2(box.end.x, c.y)]:
				buf.caja(Vector3(hp.x, y_h, hp.y), Vector3(0.42, 0.22, 0.42), Color.WHITE)
	elif tipo == "abertura":
		var ai := Datos.buscar_abertura(doc, sid)
		if not ai.is_empty():
			var p_info := Datos.buscar_pared(doc, str(ai["abertura"]["pared_id"]))
			if not p_info.is_empty():
				var mp: Dictionary = p_info["pared"]
				var pos := (mp["a"] as Vector2).lerp(mp["b"], float(ai["abertura"]["pos_t"]))
				buf.caja(Vector3(pos.x, y_h + 1.0, pos.y), Vector3(0.36, 0.36, 0.36), Color.WHITE)
	elif tipo == "techo":
		for t: Dictionary in doc.get("techumbres", []):
			if str(t.get("id", "")) == sid:
				var pl_t := Datos.obtener_planta(doc, int(t.get("nivel_base", nivel_activo)))
				var y_t := Datos.y_piso(doc, int(t.get("nivel_base", nivel_activo))) + float(pl_t.get("altura_muro", 2.7)) + 0.12
				for vp_t: Vector2 in t.get("poligono", PackedVector2Array()):
					buf.caja(Vector3(vp_t.x, y_t, vp_t.y), Vector3(0.45, 0.28, 0.45), Color.WHITE)
				break
	elif categoria == "PARCELA" and subherramienta == "vertices":
		for vp: Vector2 in doc.get("parcela", {}).get("poligono", PackedVector2Array()):
			buf.caja(Vector3(vp.x, 0.35, vp.y), Vector3(0.55, 0.35, 0.55), Color.WHITE)
	_nodo_handles.mesh = buf.a_malla()
	_nodo_handles.visible = not buf.vacio()


func obtener_instruccion_contextual() -> String:
	match categoria:
		"SELECCIONAR": return "Haz clic en una pared, puerta o habitación · Arrastra los manejadores amarillos para editar"
		"PAREDES":
			if subherramienta == "rectangulo": return "Haz clic y arrastra para crear un rectángulo de paredes · Escape para cancelar"
			if subherramienta == "poligono": return "Marca vértices con clic izquierdo · Clic derecho para cerrar el perímetro"
			return "Haz clic y arrastra (o dos clics) para trazar una pared · Escape para cancelar"
		"HABITACIONES":
			if subherramienta == "editar": return "Haz clic en una habitación y arrastra sus bordes amarillos para ampliarla o reducirla"
			if subherramienta == "poligono": return "Dibuja los vértices de la habitación · Clic derecho para cerrar"
			return "Haz clic y arrastra para crear una habitación completa con paredes y suelo"
		"PUERTAS": return "Acerca el cursor a una pared y haz clic para colocar la puerta · R invierte la apertura"
		"VENTANAS": return "Acerca el cursor a una pared y haz clic para colocar la ventana"
		"SUELOS":
			if subherramienta == "area": return "Haz clic dentro de una habitación para pintar el área con el pincel"
			if subherramienta == "rectangulo": return "Haz clic y arrastra un rectángulo dentro de las habitaciones"
			if subherramienta == "restaurar": return "Haz clic en una habitación para restaurar el suelo predeterminado"
			if subherramienta == "poligono": return "Dibuja una región interior · Clic derecho para aplicar el acabado"
			return "Haz clic en una habitación para cambiar su suelo sin superponer capas"
		"CERCOS": return "Marca puntos consecutivos · Clic derecho termina · Demoler elimina un tramo"
		"ESCALERAS": return "Haz clic para colocar la escalera · Q / R para rotar 45°"
		"TECHOS": return "Haz clic para generar la cubierta por alas sobre las habitaciones"
		"EXTERIOR": return "Coloca elementos de patio o dibuja superficies exteriores (clic derecho cierra)"
		"PINTURA": return "Haz clic en una pared para pintar su acabado o elige una paleta chilena"
		"DEMOLICION": return "Haz clic sobre una pared o abertura para eliminarla · Ctrl+Z para deshacer"
		"PARCELA": return "Arrastra los vértices amarillos del área de trabajo o ajusta sus dimensiones"
		_: return "Selecciona una herramienta para comenzar"


func obtener_resumen_ui() -> Dictionary:
	var par: Dictionary = doc.get("parcela", {})
	var poli: PackedVector2Array = par.get("poligono", PackedVector2Array())
	return {
		"nombre": doc.get("nombre", ""),
		"area_parcela": Topo.area_poligono(poli),
		"dims_parcela": Topo.dimensiones_poligono(poli),
		"area_construida": consultar_superficie_construida(),
		"n_plantas": doc.get("plantas", []).size(),
		"nivel_activo": nivel_activo,
		"n_habitaciones": Datos.obtener_planta(doc, nivel_activo).get("habitaciones", []).size() if not doc.is_empty() else 0,
		"puede_deshacer": historial.puede_deshacer(),
		"puede_rehacer": historial.puede_rehacer(),
		"medida": _ultima_medida,
		"mensaje": _mensaje_estado,
		"nivel_mensaje": _nivel_mensaje,
		"instruccion": obtener_instruccion_contextual(),
		"valido": _hover_valido,
	}
