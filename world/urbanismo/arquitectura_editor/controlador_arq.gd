extends Node3D
## Controlador principal del constructor arquitectónico 02E-C.
##
## Identificador exclusivo: `arquitectura_editor_02e`
##
## Contrato público requerido:
##   func activar(contexto: Dictionary) -> void
##   func desactivar() -> void
##   func esta_activo() -> bool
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
##
## Claves aceptadas en `contexto`:
##   - "mundo": Node (SubViewport o Node3D raíz donde montar mallas)
##   - "camara": Camera3D
##   - "terreno": Object (con método `altura(x, z) -> float`)
##   - "interfaz": Node (CanvasLayer o Control)
##   - "proveedor_parcelas": Object (opcional, solo lectura)
##   - "proveedor_accesos": Object (opcional, solo lectura)
##   - "lienzo": TextureRect (opcional si mundo es SubViewport escalado)
##   - "material_referencia": ShaderMaterial (opcional para sincronizar ambiente/nubes)
##   - "pendiente_sintetica": float (opcional para laboratorio)
##   - "cota_sintetica": float (opcional para laboratorio)

const ID_MODULO := "arquitectura_editor_02e"

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Historial = preload("res://world/urbanismo/arquitectura_editor/historial_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")
const Adaptador = preload("res://world/urbanismo/arquitectura_editor/adaptador_mundo.gd")

signal estado_cambiado()
signal construccion_confirmada(datos: Dictionary)
signal seleccion_cambiada(datos: Dictionary)
signal cancelacion_solicitada()

var adaptador := Adaptador.new()
var historial := Historial.new()

var activo := false
var doc: Dictionary = {}
var viviendas_guardadas: Array[Dictionary] = []

# Estado de herramienta e interacción
var categoria := "PAREDES" # PARCELA|CIMIENTOS|PAREDES|HABITACIONES|SUELOS|PUERTAS|VENTANAS|ESCALERAS|TECHOS|EXTERIOR|PINTURA|PLANOS|DEMOLICION
var subherramienta := "recta"
var nivel_activo := 0
var mostrar_techo := true
var modo_paredes := "completas" # completas|recortadas|ocultas
var mostrar_grid := true
var activar_grid := true
var paso_grid := 0.50
var mostrar_medidas := true
var restriccion_angular := false
var rotacion_actual := 0.0

# Parámetros activos de dibujo
var mat_muro_ext := "estuco"
var color_muro_ext := Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO)
var mat_muro_int := "pintura_lisa"
var color_muro_int := Color(0.90, 0.88, 0.84, Materiales.TIPO_PINTURA)
var altura_muro_act := 2.7
var grosor_muro_act := 0.18
var mat_suelo_act := "madera"
var mat_ext_act := "hormigon"
var mat_techo_act := "teja"
var color_techo_act := Color(0.52, 0.30, 0.22, Materiales.TIPO_TEJA)
var tipo_techo_act := "dos_aguas"
var pendiente_techo_act := 24.0
var alero_techo_act := 0.45
var tipo_puerta_act := "principal"
var tipo_ventana_act := "mediana"
var tipo_escalera_act := "recta"
var tipo_ext_act := "terraza"
var categoria_hab_act := "living"
var paleta_act := "suburbana"
var color_pintura_act := Color(0.76, 0.72, 0.64, Materiales.TIPO_ESTUCO)
var mat_pintura_act := "estuco"
var modo_finalizado := false

# Selección y trazado temporal
var seleccion: Dictionary = {} # {"tipo": "pared"|"abertura"|"habitacion"|"escalera"|"techo"|"superficie_ext"|"elemento_ext", "id": String}
var _punto_ancla := Vector2.INF
var _poligono_temp := PackedVector2Array()
var _hover_local := Vector2.INF
var _hover_valido := true
var _mensaje_estado := ""
var _ultima_medida := ""

# Nodos 3D agrupados por planta (sin un nodo por ladrillo ni CSG).
var _raiz_vivienda := Node3D.new()
var _nodos_planta: Dictionary = {} # nivel -> MeshInstance3D
var _nodos_colision: Dictionary = {} # nivel -> StaticBody3D
var _nodo_techos := MeshInstance3D.new()
var _nodo_grid := MeshInstance3D.new()
var _nodo_borde := MeshInstance3D.new()
var _nodo_preview := MeshInstance3D.new()
var _nodo_seleccion := MeshInstance3D.new()
var _nodo_referencia := MeshInstance3D.new()
var _nodos_finalizados: Dictionary = {} # doc_id -> Node3D
var _tiempo_sync_entorno := 0.0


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

	set_process(false)
	set_process_unhandled_input(false)


# --- Contrato público obligatorio (`arquitectura_editor_02e`) ---

func activar(contexto: Dictionary) -> void:
	adaptador.configurar(contexto)
	if adaptador.mundo != null and get_parent() != adaptador.mundo:
		if get_parent() != null:
			get_parent().remove_child(self)
		adaptador.mundo.add_child(self)
	if doc.is_empty():
		var origen := Vector3.ZERO
		if adaptador.terreno != null:
			origen.y = adaptador.altura_en(0.0, 0.0)
		doc = Datos.crear_documento("Mi vivienda", origen, 0.0, 16.0, 20.0, origen.y)
		Topo.recalcular_todo(doc)
	activo = true
	visible = true
	_nodo_grid.visible = mostrar_grid
	_nodo_borde.visible = true
	_nodo_preview.visible = true
	set_process(true)
	set_process_unhandled_input(true)
	reconstruir_todo()
	estado_cambiado.emit()


func desactivar() -> void:
	activo = false
	_cancelar_trazo()
	_nodo_grid.visible = false
	_nodo_borde.visible = false
	_nodo_preview.visible = false
	_nodo_seleccion.visible = false
	set_process(false)
	set_process_unhandled_input(false)
	estado_cambiado.emit()


func esta_activo() -> bool:
	return activo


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
		estado_cambiado.emit()


# --- Gestión del documento y parcelas ---

func cargar_documento(nuevo_doc: Dictionary, registrar_undo := false) -> void:
	if registrar_undo and not doc.is_empty():
		historial.registrar(doc, "cargar_documento")
	doc = Datos.clonar_doc(nuevo_doc)
	Topo.recalcular_todo(doc)
	nivel_activo = clampi(0, 0, maxi(0, doc.get("plantas", []).size() - 1))
	seleccion.clear()
	_mensaje_estado = ""
	_cancelar_trazo()
	reconstruir_todo()
	estado_cambiado.emit()


func nueva_parcela_rect(origen_mundo: Vector3, ancho: float, fondo: float, giro := 0.0, nombre := "Nueva vivienda") -> Dictionary:
	var cota := adaptador.altura_en(origen_mundo.x, origen_mundo.z) if adaptador.terreno != null else origen_mundo.y
	var ori := Vector3(origen_mundo.x, cota, origen_mundo.z)
	var nuevo := Datos.crear_documento(nombre, ori, giro, ancho, fondo, cota)
	aplicar_paleta_a_doc(nuevo, paleta_act)
	cargar_documento(nuevo, not doc.is_empty())
	return doc


func establecer_poligono_parcela(poli_local: PackedVector2Array) -> Dictionary:
	var otros := adaptador.obtener_poligonos_ocupados(int(doc.get("parcela", {}).get("parcela_mundo_id", -1)))
	var val := Topo.validar_parcela(poli_local, otros, doc)
	if not bool(val["ok"]):
		_mensaje_estado = "; ".join(val["errores"])
		return val
	historial.registrar(doc, "editar_parcela")
	var poli_ccw := Topo.asegurar_ccw(poli_local)
	doc["parcela"]["poligono"] = poli_ccw
	# Reposicionar acceso principal al punto medio del frente.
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
	var nuevo := Datos.crear_documento(doc.get("nombre", "Vivienda"), ori, giro, tam.x, tam.y, ori.y)
	nuevo["parcela"]["parcela_mundo_id"] = int(solar_info.get("id", -1))
	aplicar_paleta_a_doc(nuevo, paleta_act)
	cargar_documento(nuevo, true)


# --- APIs de construcción (usadas por la UI, pruebas y las 5 viviendas demo) ---

func agregar_pared(a: Vector2, b: Vector2, nivel := -1, altura := -1.0, grosor := -1.0, mat_ext := "", color_ext := Color(-1, -1, -1, -1), mat_int := "", color_int := Color(-1, -1, -1, -1)) -> Dictionary:
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return {"ok": false, "error": "Planta inexistente"}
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
		historial.deshacer(doc) # no contaminar undo
		_mensaje_estado = str(res.get("error", "Error al trazar pared"))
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


func agregar_poligono_paredes(pts: PackedVector2Array, nivel := -1, cerrar := true) -> Dictionary:
	if pts.size() < 2:
		return {"ok": false, "error": "Se necesitan al menos 2 puntos"}
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return {"ok": false, "error": "Planta inexistente"}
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


func mover_vertice_pared(origen: Vector2, destino: Vector2, nivel := -1) -> int:
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return 0
	historial.registrar(doc, "mover_vertice")
	var movidas := Topo.mover_vertice(pl, origen, destino)
	if movidas > 0:
		Topo.recalcular_habitaciones(doc, pl)
		reconstruir_planta(n)
		reconstruir_techos_si_auto()
		estado_cambiado.emit()
	return movidas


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


func agregar_suelo_poligono(poli: PackedVector2Array, material := "", color := Color(-1, -1, -1, -1), nivel := -1, habitacion_id := "") -> Dictionary:
	if poli.size() < 3:
		return {"ok": false, "error": "El suelo necesita al menos 3 vértices"}
	var n := nivel_activo if nivel < 0 else nivel
	var pl := Datos.obtener_planta(doc, n)
	if pl.is_empty():
		return {"ok": false, "error": "Planta inexistente"}
	historial.registrar(doc, "agregar_suelo")
	var mat := mat_suelo_act if material.is_empty() else material
	var col := Materiales.color_suelo(mat) if color.r < 0.0 else Materiales.aplicar_alfa_suelo(mat, color)
	var s := Datos.crear_suelo(doc, Topo.asegurar_ccw(poli), mat, col, habitacion_id)
	pl["suelos"].append(s)
	reconstruir_planta(n)
	construccion_confirmada.emit({"tipo": "suelo", "id": s["id"], "nivel": n})
	estado_cambiado.emit()
	return {"ok": true, "id": s["id"]}


func configurar_habitacion(hab_id: String, categoria_nueva := "", nombre_nuevo := "", material_suelo := "", color_suelo := Color(-1, -1, -1, -1)) -> bool:
	var info := Datos.buscar_habitacion(doc, hab_id)
	if info.is_empty():
		return false
	historial.registrar(doc, "configurar_habitacion")
	var h: Dictionary = info["habitacion"]
	if not categoria_nueva.is_empty():
		h["categoria"] = categoria_nueva
		if nombre_nuevo.is_empty():
			h["nombre"] = str(Datos.NOMBRES_CATEGORIA.get(categoria_nueva, categoria_nueva.capitalize()))
	if not nombre_nuevo.is_empty():
		h["nombre"] = nombre_nuevo
	if not material_suelo.is_empty():
		h["material_suelo"] = material_suelo
		h["color_suelo"] = Materiales.color_suelo(material_suelo) if color_suelo.r < 0.0 else Materiales.aplicar_alfa_suelo(material_suelo, color_suelo)
	elif color_suelo.r >= 0.0:
		h["color_suelo"] = Materiales.aplicar_alfa_suelo(str(h.get("material_suelo", "hormigon")), color_suelo)
	reconstruir_planta(int(info["planta"]["nivel"]))
	estado_cambiado.emit()
	return true


func agregar_abertura(pared_id: String, clase: String, subtipo: String, pos_t := 0.5, ancho := -1.0, alto := -1.0, antepecho := -1.0) -> Dictionary:
	var info := Datos.buscar_pared(doc, pared_id)
	if info.is_empty():
		return {"ok": false, "error": "Pared no encontrada"}
	var pl: Dictionary = info["planta"]
	var pared: Dictionary = info["pared"]
	var ab := Datos.crear_abertura(doc, pared_id, clase, subtipo, pos_t, ancho, alto, antepecho)
	var pal: Dictionary = Materiales.PALETAS_CHILENAS.get(paleta_act, Materiales.PALETAS_CHILENAS["suburbana"])
	ab["color_marco"] = pal["marco_color"]
	ab["color_hoja"] = pal["puerta_color"]
	var val := Topo.validar_abertura(pl, pared, float(ab["pos_t"]), float(ab["ancho"]), float(ab["alto"]), float(ab["antepecho"]))
	if not bool(val["ok"]):
		_mensaje_estado = str(val["error"])
		return val
	historial.registrar(doc, "agregar_abertura")
	pl["aberturas"].append(ab)
	Topo._actualizar_conectividad_planta(pl)
	reconstruir_planta(int(pl["nivel"]))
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


func mover_abertura(abertura_id: String, nuevo_t: float) -> Dictionary:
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


# --- Plantas ---

func agregar_planta(copiar_inferior := false) -> Dictionary:
	var plantas: Array = doc["plantas"]
	var nuevo_nivel := plantas.size()
	historial.registrar(doc, "agregar_planta")
	var nueva := Datos.crear_planta(doc, nuevo_nivel, altura_muro_act, 0.22)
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
	# Actualizar nivel_base de techos automáticos al piso superior.
	for t: Dictionary in doc.get("techumbres", []):
		if bool(t.get("automatico", true)):
			t["nivel_base"] = nuevo_nivel
	reconstruir_todo()
	estado_cambiado.emit()
	return nueva


func eliminar_planta(nivel: int) -> bool:
	var plantas: Array = doc["plantas"]
	if nivel <= 0 or nivel >= plantas.size():
		return false
	historial.registrar(doc, "eliminar_planta")
	plantas.remove_at(nivel)
	for i in plantas.size():
		plantas[i]["nivel"] = i
	nivel_activo = clampi(nivel_activo, 0, plantas.size() - 1)
	for t: Dictionary in doc.get("techumbres", []):
		t["nivel_base"] = mini(int(t.get("nivel_base", 0)), plantas.size() - 1)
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


# --- Techumbres ---

func generar_techo_automatico(tipo := "", material := "", color := Color(-1, -1, -1, -1), pendiente_deg := -1.0, alero := -1.0, orientacion := 0.0, nivel_base := -1) -> Dictionary:
	historial.registrar(doc, "techo_automatico")
	var t_tipo := tipo_techo_act if tipo.is_empty() else tipo
	var t_mat := mat_techo_act if material.is_empty() else material
	var t_col := color_techo_act if color.r < 0.0 else Materiales.aplicar_alfa_techo(t_mat, color)
	var t_pend := pendiente_techo_act if pendiente_deg <= 0.0 else pendiente_deg
	var t_alero := alero_techo_act if alero < 0.0 else alero
	var n_base: int = (doc["plantas"].size() - 1) if nivel_base < 0 else nivel_base
	var pl := Datos.obtener_planta(doc, n_base)
	var env := Topo.envolvente_planta(pl) if not pl.is_empty() else PackedVector2Array()
	if env.size() < 3 and n_base > 0:
		n_base = n_base - 1
		env = Topo.envolvente_planta(Datos.obtener_planta(doc, n_base))
	# Reemplazar techos automáticos previos.
	var manuales: Array = []
	for t: Dictionary in doc.get("techumbres", []):
		if not bool(t.get("automatico", true)):
			manuales.append(t)
	var nuevo_t := Datos.crear_techo(doc, n_base, t_tipo, env, true, t_mat, t_col, t_pend, t_alero, orientacion)
	manuales.append(nuevo_t)
	doc["techumbres"] = manuales
	mostrar_techo = true
	reconstruir_techos()
	construccion_confirmada.emit({"tipo": "techo", "id": nuevo_t["id"]})
	estado_cambiado.emit()
	return {"ok": true, "id": nuevo_t["id"], "techo": nuevo_t}


func agregar_techo_manual(poli: PackedVector2Array, tipo := "", material := "", nivel_base := -1, pendiente_deg := 24.0, orientacion := 0.0) -> Dictionary:
	if poli.size() < 3:
		return {"ok": false, "error": "Polígono de techo inválido"}
	historial.registrar(doc, "techo_manual")
	var n_base := nivel_activo if nivel_base < 0 else nivel_base
	var t_tipo := tipo_techo_act if tipo.is_empty() else tipo
	var t_mat := mat_techo_act if material.is_empty() else material
	var t := Datos.crear_techo(doc, n_base, t_tipo, Topo.asegurar_ccw(poli), false, t_mat, color_techo_act, pendiente_deg, alero_techo_act, orientacion)
	doc["techumbres"].append(t)
	mostrar_techo = true
	reconstruir_techos()
	estado_cambiado.emit()
	return {"ok": true, "id": t["id"]}


func reconstruir_techos_si_auto() -> void:
	var tiene_auto := false
	for t: Dictionary in doc.get("techumbres", []):
		if bool(t.get("automatico", true)):
			var pl := Datos.obtener_planta(doc, int(t.get("nivel_base", 0)))
			if not pl.is_empty():
				t["poligono"] = Topo.envolvente_planta(pl)
			tiene_auto = true
	if tiene_auto:
		reconstruir_techos()


# --- Patios y exteriores ---

func agregar_superficie_exterior(poli: PackedVector2Array, material := "", color := Color(-1, -1, -1, -1)) -> Dictionary:
	if poli.size() < 3:
		return {"ok": false, "error": "Superficie exterior requiere al menos 3 vértices"}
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
	historial.registrar(doc, "elemento_exterior")
	var el := Datos.crear_elemento_ext(doc, tipo, centro, rotacion, ancho, largo, alto, material)
	doc["exterior"]["elementos"].append(el)
	reconstruir_planta(0)
	construccion_confirmada.emit({"tipo": "elemento_ext", "subtipo": tipo, "id": el["id"]})
	estado_cambiado.emit()
	return {"ok": true, "id": el["id"]}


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
			h["material_suelo"] = pal["suelo_mat"]
			h["color_suelo"] = Materiales.color_suelo(str(pal["suelo_mat"]))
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


# --- Eliminación de elementos ---

func eliminar_seleccion() -> bool:
	if seleccion.is_empty():
		return false
	return eliminar_elemento(str(seleccion.get("tipo", "")), str(seleccion.get("id", "")))


func eliminar_elemento(tipo: String, id_el: String) -> bool:
	var borrado := false
	match tipo:
		"pared":
			for pl: Dictionary in doc.get("plantas", []):
				var arr: Array = pl.get("paredes", [])
				for i in arr.size():
					if str(arr[i]["id"]) == id_el:
						historial.registrar(doc, "eliminar_pared")
						arr.remove_at(i)
						# Borrar aberturas asociadas a esa pared.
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
		seleccion_cambiada.emit({})
		estado_cambiado.emit()
	return borrado


# --- Reconstrucción 3D localizada ---

func reconstruir_todo() -> void:
	if doc.is_empty():
		return
	adaptador.sincronizar_entorno()
	_raiz_vivienda.transform = Datos.transform_mundo(doc)

	# Limpiar nodos de plantas eliminadas.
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
	_nodo_grid.visible = activo and mostrar_grid
	_nodo_borde.visible = activo
	_actualizar_referencia_inferior()
	_actualizar_resaltado_seleccion()


func reconstruir_planta(nivel: int) -> void:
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
		_raiz_vivienda.add_child(cuerpo)
		_nodos_colision[nivel] = cuerpo
	Geo.sincronizar_colisiones(cuerpo, res["colisiones"])


func reconstruir_techos() -> void:
	_nodo_techos.mesh = Geo.construir_techos_malla(doc)
	_actualizar_visibilidad_plantas()


func _actualizar_visibilidad_plantas() -> void:
	var n_plantas: int = doc.get("plantas", []).size()
	for nivel: int in _nodos_planta:
		var vis: bool = (nivel <= nivel_activo) if activo else true
		(_nodos_planta[nivel] as MeshInstance3D).visible = vis
	var techo_vis: bool = mostrar_techo and (nivel_activo >= n_plantas - 1 or not activo)
	_nodo_techos.visible = techo_vis


func _actualizar_referencia_inferior() -> void:
	if not activo or nivel_activo <= 0:
		_nodo_referencia.visible = false
		return
	var inf := Datos.obtener_planta(doc, nivel_activo - 1)
	if inf.is_empty():
		_nodo_referencia.visible = false
		return
	var buf := Geo.BufferMalla.new()
	var y_ref := Datos.y_piso(doc, nivel_activo) + 0.025
	for m: Dictionary in inf.get("paredes", []):
		buf.prisma_orientado(m["a"], m["b"], y_ref, y_ref + 0.08, 0.14, Color(0.85, 0.85, 0.88, 0.35), Color(0.85, 0.85, 0.88, 0.35), Color(0.85, 0.85, 0.88, 0.35))
	_nodo_referencia.mesh = buf.a_malla()
	_nodo_referencia.visible = not buf.vacio()


func fijar_nivel_activo(nivel: int) -> void:
	var max_n := maxi(0, doc.get("plantas", []).size() - 1)
	nivel_activo = clampi(nivel, 0, max_n)
	_cancelar_trazo()
	reconstruir_todo()
	estado_cambiado.emit()


func fijar_modo_paredes(modo: String) -> void:
	modo_paredes = modo
	reconstruir_planta(nivel_activo)
	estado_cambiado.emit()


func fijar_mostrar_techo(ver: bool) -> void:
	mostrar_techo = ver
	_actualizar_visibilidad_plantas()
	estado_cambiado.emit()


func fijar_grid(ver: bool, paso := -1.0, snap := true) -> void:
	mostrar_grid = ver
	activar_grid = snap
	if paso > 0.0:
		paso_grid = paso
	_nodo_grid.visible = activo and mostrar_grid
	_nodo_grid.mesh = Geo.construir_grid_mesh(doc, paso_grid if activar_grid else 1.0, Datos.y_piso(doc, nivel_activo) + 0.035)
	estado_cambiado.emit()


## Fija una vivienda adicional finalizada en el mundo con LOD optimizado.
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
	lod0.visibility_range_end = 95.0
	lod0.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	cont.add_child(lod0)

	var lod1 := MeshInstance3D.new()
	lod1.name = "LOD1"
	lod1.mesh = Geo.construir_lod_exterior(viv_doc)
	lod1.material_override = Materiales.material_arquitectura()
	lod1.visibility_range_begin = 90.0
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


# --- Consultas públicas para integración (Devin cierres, Codex vías, futuros NPC) ---

func consultar_limites_parcela_globales() -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Vector2 in doc.get("parcela", {}).get("poligono", PackedVector2Array()):
		out.append(Datos.local_a_mundo_2d(doc, v))
	return out


func consultar_poligono_vivienda_global() -> PackedVector2Array:
	var p0 := Datos.obtener_planta(doc, 0)
	var hull := Topo.envolvente_planta(p0) if not p0.is_empty() else PackedVector2Array()
	var out := PackedVector2Array()
	for v: Vector2 in hull:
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


# --- Interacción con ratón y teclado ---

func _process(delta: float) -> void:
	if not activo:
		return
	_tiempo_sync_entorno += delta
	if _tiempo_sync_entorno >= 0.4:
		_tiempo_sync_entorno = 0.0
		adaptador.sincronizar_entorno()


func _unhandled_input(event: InputEvent) -> void:
	if not activo:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.ctrl_pressed and ke.keycode == KEY_Z:
			deshacer()
			get_viewport().set_input_as_handled()
			return
		if ke.ctrl_pressed and ke.keycode == KEY_Y:
			rehacer()
			get_viewport().set_input_as_handled()
			return
		match ke.keycode:
			KEY_ESCAPE:
				if _punto_ancla != Vector2.INF or not _poligono_temp.is_empty():
					_cancelar_trazo()
				else:
					cancelacion_solicitada.emit()
				get_viewport().set_input_as_handled()
				return
			KEY_DELETE:
				eliminar_seleccion()
				get_viewport().set_input_as_handled()
				return
			KEY_R:
				rotacion_actual = fposmod(rotacion_actual + PI * 0.25, TAU)
				_actualizar_preview()
				get_viewport().set_input_as_handled()
				return
			KEY_SHIFT:
				restriccion_angular = not restriccion_angular
				estado_cambiado.emit()
				return

	if event is InputEventMouseMotion:
		_on_mouse_move((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_on_click_izq(mb.position)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if categoria in ["PARCELA", "SUELOS", "EXTERIOR", "TECHOS", "PAREDES"] and _poligono_temp.size() >= 3:
				_finalizar_poligono_temp()
			else:
				_cancelar_trazo()
			get_viewport().set_input_as_handled()


func _mouse_a_local(screen_pos: Vector2) -> Vector2:
	var y_nivel := float(doc.get("parcela", {}).get("cota_base", 0.0)) + Datos.y_piso(doc, nivel_activo)
	var mundo_p := adaptador.proyectar_raton_a_plano(screen_pos, y_nivel)
	if mundo_p == Vector3.INF:
		return Vector2.INF
	var local_raw := Datos.mundo_a_local_2d(doc, Vector2(mundo_p.x, mundo_p.z))
	var pl := Datos.obtener_planta(doc, nivel_activo)
	var res := Topo.aplicar_ajuste(local_raw, paso_grid, activar_grid, pl, 0.30, _punto_ancla, restriccion_angular or Input.is_key_pressed(KEY_SHIFT), 45.0)
	return res["punto"]


func _on_mouse_move(screen_pos: Vector2) -> void:
	_hover_local = _mouse_a_local(screen_pos)
	_actualizar_preview()


func _on_click_izq(screen_pos: Vector2) -> void:
	var pt := _mouse_a_local(screen_pos)
	if pt == Vector2.INF:
		return
	var pl := Datos.obtener_planta(doc, nivel_activo)

	match categoria:
		"PAREDES":
			if subherramienta == "rectangulo":
				if _punto_ancla == Vector2.INF:
					_punto_ancla = pt
				else:
					agregar_rectangulo_paredes(_punto_ancla, pt)
					_punto_ancla = Vector2.INF
			elif subherramienta == "poligono":
				_poligono_temp.append(pt)
				_punto_ancla = pt
			else:
				if _punto_ancla == Vector2.INF:
					_punto_ancla = pt
				else:
					agregar_pared(_punto_ancla, pt)
					_punto_ancla = pt if subherramienta == "polilinea" else Vector2.INF
		"PARCELA":
			if subherramienta == "acceso":
				fijar_acceso_principal(pt)
			elif subherramienta == "acceso_vehicular":
				fijar_acceso_vehicular(pt, true)
			else:
				_poligono_temp.append(pt)
				_punto_ancla = pt
		"SUELOS":
			if subherramienta == "relleno":
				var h := _buscar_habitacion_en(pt, pl)
				if not h.is_empty():
					configurar_habitacion(str(h["id"]), "", "", mat_suelo_act)
			else:
				_poligono_temp.append(pt)
				_punto_ancla = pt
		"HABITACIONES":
			var hab := _buscar_habitacion_en(pt, pl)
			if not hab.is_empty():
				seleccion = {"tipo": "habitacion", "id": hab["id"]}
				configurar_habitacion(str(hab["id"]), categoria_hab_act)
				seleccion_cambiada.emit(seleccion)
		"PUERTAS", "VENTANAS":
			var hit := _buscar_pared_cercana(pt, pl, 0.75)
			if not hit.is_empty():
				var clase := "puerta" if categoria == "PUERTAS" else "ventana"
				var sub := tipo_puerta_act if clase == "puerta" else tipo_ventana_act
				agregar_abertura(str(hit["pared"]["id"]), clase, sub, float(hit["t"]))
		"ESCALERAS":
			agregar_escalera(tipo_escalera_act, pt, rotacion_actual)
		"TECHOS":
			if subherramienta == "manual":
				_poligono_temp.append(pt)
				_punto_ancla = pt
			else:
				generar_techo_automatico(tipo_techo_act, mat_techo_act, color_techo_act, pendiente_techo_act, alero_techo_act, rotacion_actual)
		"EXTERIOR":
			if subherramienta == "superficie":
				_poligono_temp.append(pt)
				_punto_ancla = pt
			else:
				agregar_elemento_exterior(tipo_ext_act, pt, rotacion_actual)
		"PINTURA":
			var hp := _buscar_pared_cercana(pt, pl, 0.75)
			if not hp.is_empty():
				pintar_pared(str(hp["pared"]["id"]), subherramienta != "interior", mat_pintura_act, color_pintura_act)
		"DEMOLICION":
			var hit_ab := _buscar_abertura_cercana(pt, pl, 0.65)
			if not hit_ab.is_empty():
				eliminar_elemento("abertura", str(hit_ab["id"]))
				return
			var hit_p := _buscar_pared_cercana(pt, pl, 0.55)
			if not hit_p.is_empty():
				eliminar_elemento("pared", str(hit_p["pared"]["id"]))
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
		"PAREDES":
			agregar_poligono_paredes(poly, nivel_activo, true)
		"SUELOS":
			agregar_suelo_poligono(poly)
		"EXTERIOR":
			agregar_superficie_exterior(poly)
		"TECHOS":
			agregar_techo_manual(poly)


func _cancelar_trazo() -> void:
	_punto_ancla = Vector2.INF
	_poligono_temp.clear()
	_nodo_preview.mesh = ArrayMesh.new()


func _buscar_pared_cercana(pt: Vector2, pl: Dictionary, max_dist := 0.75) -> Dictionary:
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
			var t := clampf((cp - a).dot(ab) / maxf(1e-5, ab.length_squared()), 0.05, 0.95)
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
	if not activo or _hover_local == Vector2.INF:
		_nodo_preview.mesh = ArrayMesh.new()
		return
	var buf := Geo.BufferMalla.new()
	var y_b := Datos.y_piso(doc, nivel_activo)
	_hover_valido = true
	_ultima_medida = ""

	if categoria == "PAREDES" and _punto_ancla != Vector2.INF:
		if subherramienta == "rectangulo":
			var x0 := minf(_punto_ancla.x, _hover_local.x)
			var x1 := maxf(_punto_ancla.x, _hover_local.x)
			var z0 := minf(_punto_ancla.y, _hover_local.y)
			var z1 := maxf(_punto_ancla.y, _hover_local.y)
			var esq := [Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)]
			for i in 4:
				buf.prisma_orientado(esq[i], esq[(i + 1) % 4], y_b, y_b + altura_muro_act, grosor_muro_act, Color.WHITE, Color.WHITE, Color.WHITE)
			_ultima_medida = "%.2f × %.2f m (%.1f m²)" % [x1 - x0, z1 - z0, (x1 - x0) * (z1 - z0)]
			_hover_valido = (x1 - x0 >= 0.5 and z1 - z0 >= 0.5)
		else:
			var l := _punto_ancla.distance_to(_hover_local)
			buf.prisma_orientado(_punto_ancla, _hover_local, y_b, y_b + altura_muro_act, grosor_muro_act, Color.WHITE, Color.WHITE, Color.WHITE)
			_ultima_medida = "Largo: %.2f m" % l
			_hover_valido = l >= Topo.MIN_LONG_PARED
	elif categoria in ["PUERTAS", "VENTANAS"]:
		var pl := Datos.obtener_planta(doc, nivel_activo)
		var hit := _buscar_pared_cercana(_hover_local, pl, 0.9)
		if not hit.is_empty():
			var clase := "puerta" if categoria == "PUERTAS" else "ventana"
			var cat_d: Dictionary = Datos.TIPOS_PUERTA if clase == "puerta" else Datos.TIPOS_VENTANA
			var sub := tipo_puerta_act if clase == "puerta" else tipo_ventana_act
			var def: Dictionary = cat_d[sub]
			var sill := 0.0 if clase == "puerta" else float(def.get("antepecho", 0.9))
			var val := Topo.validar_abertura(pl, hit["pared"], float(hit["t"]), float(def["ancho"]), float(def["alto"]), sill)
			_hover_valido = bool(val["ok"])
			var cp: Vector2 = hit["punto"]
			var m: Dictionary = hit["pared"]
			var dir := ((m["b"] as Vector2) - (m["a"] as Vector2)).normalized()
			buf.prisma_orientado(cp - dir * float(def["ancho"]) * 0.5, cp + dir * float(def["ancho"]) * 0.5, y_b + sill, y_b + sill + float(def["alto"]), 0.28, Color.WHITE, Color.WHITE, Color.WHITE)
			_ultima_medida = "%s (%.2f×%.2f m)" % [def["nombre"], def["ancho"], def["alto"]]
	elif categoria == "ESCALERAS":
		buf.caja(Vector3(_hover_local.x, y_b + 0.6, _hover_local.y), Vector3(1.1, 1.2, 3.0), Color.WHITE, -rotacion_actual)
		_ultima_medida = "Escalera " + tipo_escalera_act
	elif categoria == "EXTERIOR" and subherramienta != "superficie":
		var def_e: Dictionary = Datos.TIPOS_ELEMENTO_EXT.get(tipo_ext_act, Datos.TIPOS_ELEMENTO_EXT["terraza"])
		buf.caja(Vector3(_hover_local.x, 0.1, _hover_local.y), Vector3(float(def_e["ancho"]), maxf(0.18, float(def_e["alto"])), float(def_e["largo"])), Color.WHITE, -rotacion_actual)
		_ultima_medida = "%s (%.1f×%.1f m)" % [def_e["nombre"], def_e["ancho"], def_e["largo"]]
	elif not _poligono_temp.is_empty():
		for i in _poligono_temp.size():
			var p0 := _poligono_temp[i]
			var p1 := _poligono_temp[i + 1] if i + 1 < _poligono_temp.size() else _hover_local
			buf.prisma_orientado(p0, p1, y_b + 0.02, y_b + 0.22, 0.14, Color.WHITE, Color.WHITE, Color.WHITE)
		_ultima_medida = "%d vértices (clic derecho cierra)" % _poligono_temp.size()
	else:
		buf.caja(Vector3(_hover_local.x, y_b + 0.08, _hover_local.y), Vector3(0.32, 0.16, 0.32), Color.WHITE)

	_nodo_preview.mesh = buf.a_malla()
	_nodo_preview.material_override = Materiales.material_preview_ok() if _hover_valido else Materiales.material_preview_err()


func _actualizar_resaltado_seleccion() -> void:
	if not activo or seleccion.is_empty():
		_nodo_seleccion.visible = false
		return
	var buf := Geo.BufferMalla.new()
	if str(seleccion.get("tipo", "")) == "habitacion":
		var info := Datos.buscar_habitacion(doc, str(seleccion["id"]))
		if not info.is_empty():
			var y_b := Datos.y_piso(doc, int(info["planta"]["nivel"])) + 0.04
			Geo.agregar_losa_poligonal(buf, info["habitacion"]["poligono"], y_b, 0.04, Color.WHITE, [], false)
	_nodo_seleccion.mesh = buf.a_malla()
	_nodo_seleccion.visible = not buf.vacio()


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
		"valido": _hover_valido,
	}
