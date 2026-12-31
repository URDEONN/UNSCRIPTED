extends Node
## Constructor interactivo de cierres 02E-B (fase B4/B8).
##
## Controlador pÃºblico e independiente: se activa con `activar(contexto)`
## dentro de la escena real sin modificar archivos compartidos. Cuando estÃ¡
## inactivo no consume entrada ni procesa geometrÃ­a.
##
## Claves de `contexto` (todas opcionales salvo mundo/camara/terreno):
##   juego               Node raÃ­z de la escena (para lienzo/interfaz/mundo).
##   mundo               Node3D o SubViewport donde va la geometrÃ­a.
##   camara              Camera3D para proyectar el ratÃ³n al terreno.
##   terreno             Comarca (mÃ©todo altura(x,z)), Callable o null.
##   ciudad              Ciudad para proveedor de parcelas/obras.
##   proveedor_parcelas  Callable() -> Array de parcelas/obras.
##   proveedor_obstaculos Callable() -> Array de {centro,tam,giro,alto}.
##   interfaz            Control padre del panel (por defecto juego.interfaz).
##   material            Material para las mallas (por defecto la del editor).
##   ruta_guardado       Ruta user:// alternativa (por defecto user://02e_cierres/).

signal estado_cambiado()
signal construccion_confirmada(datos: Dictionary)
signal seleccion_cambiada(datos: Dictionary)
signal cancelacion_solicitada()
signal mensaje_estado(texto: String, nivel: String)
signal colisiones_cambiadas()
signal partida_cambiada()

const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Catalogo = preload("res://world/urbanismo/cierres/catalogo.gd")
const Terreno = preload("res://world/urbanismo/cierres/terreno_cierres.gd")
const Puerta = preload("res://world/urbanismo/cierres/puerta.gd")
const Geo = preload("res://rendering/geometria.gd")
const PanelUI = preload("res://ui/02e_cierres/panel.gd")

const VERSION := 1
const DIR_GUARDADO := "user://02e_cierres/"

# Modos de trazado.
const TRAZ_LINEA := "linea"
const TRAZ_POLILINEA := "polilinea"
const TRAZ_RECTANGULO := "rectangulo"
const TRAZ_PERIMETRO := "perimetro"
const TRAZ_CURVA := "curva"
const TRAZ_CERCAR := "cercar_parcela"
const TRAZ_EDITAR := "editar"
const TRAZ_PUERTA := "puerta"
const TRAZ_PORTON := "porton"
const TRAZ_SELECCION := "seleccion"

var _ctx: Dictionary = {}
var _activo := false
var _grupo: Node3D
var _fantasma: MeshInstance3D
var _nivel_mesh: MeshInstance3D
var _marca: MeshInstance3D
var _panel: Control
var _material: Material
var _mat_fantasma: StandardMaterial3D

var _item: Dictionary = {}
var _override: Dictionary = {}       ## modo/ajuste impuestos sobre el elemento
var _modo_trazado := TRAZ_LINEA
var _puntos: Array[Vector2] = []       ## borrador de trazado (XZ mundo)
var _cursor := Vector2.INF             ## punto bajo el ratÃ³n
var _trazando := false
var _es_doblectick := false
var _rect_ini := Vector2.INF
var _arrastrando_linea := false
var _press_pos := Vector2.ZERO
var _press_mundo := Vector2.INF

var _cierres: Array[Node3D] = []       ## nodos confirmados
var _puertas: Array[Node3D] = []
var _puertas_en_movimiento: Dictionary = {}
var _seleccion: Node3D = null
var _vertice_sel := -1
var _nodo_editando: Node3D = null
var _arrastrando_vertice := false
var _historial_deshacer: Array = []
var _historial_rehacer: Array = []
var _prox_id := 1
var _ultimo_reporte: Dictionary = {}
var _aviso := ""
var _firma_fantasma := ""
var _fantasma_ts := 0
var _previa_ts := 0
var _previa_pos := Vector2.INF
var _obstaculos_cache: Array = []
var _obstaculos_ts := 0
var _editor_estaba_visible := false
var _diagnostico := false
var _diag: Label = null


func _init() -> void:
	_grupo = Node3D.new()
	_grupo.name = "Cierres02E"
	_fantasma = MeshInstance3D.new()
	_fantasma.name = "FantasmaCierre"
	_fantasma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat_fantasma = StandardMaterial3D.new()
	_mat_fantasma.vertex_color_use_as_albedo = true
	_mat_fantasma.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_fantasma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_fantasma.albedo_color = Color(0.45, 0.95, 0.5, 0.42)
	_fantasma.material_override = _mat_fantasma
	_fantasma.visible = false
	_grupo.add_child(_fantasma)
	_nivel_mesh = MeshInstance3D.new()
	_nivel_mesh.name = "NivelacionPreview"
	_nivel_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat_n := StandardMaterial3D.new()
	mat_n.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_n.albedo_color = Color(1.0, 0.72, 0.15, 0.30)
	mat_n.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_n.cull_mode = BaseMaterial3D.CULL_DISABLED
	_nivel_mesh.material_override = mat_n
	_nivel_mesh.visible = false
	_grupo.add_child(_nivel_mesh)
	# Marcador de cursor: caja plana bajo el ratón, visible al seleccionar
	# un elemento y durante la edición de vértices.
	_marca = MeshInstance3D.new()
	_marca.name = "MarcaCursor"
	_marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.04, 0.34)
	_marca.mesh = bm
	var mat_m := StandardMaterial3D.new()
	mat_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_m.albedo_color = Color(1.0, 0.72, 0.15, 0.85)
	mat_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_m.no_depth_test = true
	_marca.material_override = mat_m
	_marca.visible = false
	_grupo.add_child(_marca)


# ---------------------------------------------------------------------------
# Contrato de integraciÃ³n (B8).
# ---------------------------------------------------------------------------

func configurar_contexto(contexto: Dictionary) -> void:
	_ctx = contexto.duplicate()
	var mundo: Node = _ctx.get("mundo")
	if mundo == null and is_inside_tree():
		var juego: Node = _ctx.get("juego")
		mundo = juego.mundo if juego else get_tree().root
	if is_instance_valid(mundo) and _grupo.get_parent() == null:
		mundo.add_child(_grupo)
	elif is_instance_valid(mundo) and _grupo.get_parent() != mundo:
		_grupo.reparent(mundo, false)
	_material = _ctx.get("material")
	if _material == null and _ctx.get("juego"):
		var ed: Variant = _ctx.juego.get("editor")
		if ed and ed.get("fabrica"):
			_material = ed.fabrica.material


func activar(contexto: Dictionary) -> void:
	if _activo:
		return
	configurar_contexto(contexto)
	_panel = PanelUI.new()
	_panel.name = "PanelCierres02E"
	var padre: Node = _ctx.get("interfaz")
	if padre == null:
		var juego2: Node = _ctx.get("juego")
		padre = juego2.interfaz if juego2 else get_tree().root
	if is_instance_valid(padre):
		padre.add_child(_panel)
	else:
		add_child(_panel)
	_panel.vincular(self)
	_panel.aplicar_catalogo(Catalogo.items())
	# Ocultar el editor urbanístico mientras el constructor está activo:
	# evita que "Elegir" consuma clics y elimina la competencia visual.
	# Se restaura exactamente como estaba al desactivar.
	_editor_estaba_visible = false
	var ed2: Variant = _ctx.get("juego")
	if ed2:
		var editor: Variant = ed2.get("editor")
		if editor is CanvasItem and editor.visible:
			editor.hide()
			_editor_estaba_visible = true
	# Diagnóstico temporal (tecla ` o ctx["diagnostico"]).
	_diagnostico = bool(_ctx.get("diagnostico", false)) \
		or "--cierres-diag" in OS.get_cmdline_user_args()
	if _diagnostico:
		_crear_diag()
	_activo = true
	estado_cambiado.emit()
	var salida := "✕ para salir" if _ctx.has("gestor_herramientas") else "F9 para salir"
	mensaje_estado.emit("Constructor de cierres activo · " + salida, "info")


func cerrar() -> void:
	var gestor: Node = _ctx.get("gestor_herramientas")
	if not is_instance_valid(gestor):
		desactivar()
	elif _editor_estaba_visible:
		gestor.activar(&"vial_02e")
	else:
		gestor.desactivar()


func desactivar() -> void:
	if not _activo:
		return
	_activo = false
	_trazando = false
	_puntos.clear()
	_vertice_sel = -1
	_nodo_editando = null
	_arrastrando_vertice = false
	if is_instance_valid(_panel):
		_panel.hide()
		_panel.queue_free()
		_panel = null
	if is_instance_valid(_fantasma):
		_fantasma.visible = false
	if is_instance_valid(_nivel_mesh):
		_nivel_mesh.visible = false
	if is_instance_valid(_marca):
		_marca.visible = false
	if is_instance_valid(_diag):
		_diag.queue_free()
		_diag = null
	# Restaurar el editor urbanístico si lo habíamos ocultado.
	if _editor_estaba_visible:
		_editor_estaba_visible = false
		var ed3: Variant = _ctx.get("juego")
		if ed3:
			var editor: Variant = ed3.get("editor")
			if editor is CanvasItem:
				editor.show()
	_diagnostico = false
	_cerrar_trazado()
	estado_cambiado.emit()
	mensaje_estado.emit("Constructor de cierres cerrado", "info")


func esta_activo() -> bool:
	return _activo


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if is_instance_valid(_panel):
			_panel.queue_free()
		if is_instance_valid(_grupo):
			if _grupo.is_inside_tree():
				_grupo.queue_free()
			else:
				_grupo.free()


# ---------------------------------------------------------------------------
# API pÃºblica del constructor.
# ---------------------------------------------------------------------------

func elegir_item(id_o_clave: Variant) -> void:
	_item = Catalogo.por_clave(str(id_o_clave)) if id_o_clave is String else Catalogo.por_id(int(id_o_clave))
	if _item.is_empty():
		return
	if Catalogo.es_acceso(_item):
		_modo_trazado = TRAZ_PUERTA if str(_item.acceso.tipo).begins_with("peatonal") else TRAZ_PORTON
		_aviso = "Coloca la abertura sobre un cierre existente o traza uno nuevo."
	else:
		_modo_trazado = TRAZ_LINEA
	_aviso = "Elemento: " + str(_item.nombre)
	_cancelar_borrador()
	_actualizar_fantasma()
	estado_cambiado.emit()
	mensaje_estado.emit(_aviso, "info")


func modo_trazado() -> String:
	return _modo_trazado


func fijar_modo_trazado(m: String) -> void:
	_modo_trazado = m
	_cancelar_borrador()
	_rect_ini = Vector2.INF
	_actualizar_fantasma()
	estado_cambiado.emit()


func fijar_opcion(clave: String, valor: Variant) -> void:
	if valor == null:
		_override.erase(clave)
	else:
		_override[clave] = valor
	_actualizar_fantasma()
	estado_cambiado.emit()


func rotar_seleccion(grados: float) -> void:
	_rotar_seleccion(grados)


func deshacer() -> void:
	if _historial_deshacer.is_empty():
		return
	var op: Dictionary = _historial_deshacer.pop_back()
	_aplicar_op(op, true)
	_historial_rehacer.append(op)
	_marcar_cambio()
	estado_cambiado.emit()


func rehacer() -> void:
	if _historial_rehacer.is_empty():
		return
	var op: Dictionary = _historial_rehacer.pop_back()
	_aplicar_op(op, false)
	_historial_deshacer.append(op)
	_marcar_cambio()
	estado_cambiado.emit()


func _marcar_cambio() -> void:
	colisiones_cambiadas.emit()
	partida_cambiada.emit()


func cancelar() -> void:
	cancelar_operacion()


## Cancela la operación en curso (trazado, selección de vértice o selección).
func cancelar_operacion() -> void:
	if _trazando or not _puntos.is_empty() or _rect_ini.is_finite():
		_trazando = false
		_puntos.clear()
		_rect_ini = Vector2.INF
		_cerrar_trazado()
		_aviso = "Trazado cancelado."
		mensaje_estado.emit(_aviso, "info")
		cancelacion_solicitada.emit()
	elif _arrastrando_vertice or _vertice_sel >= 0:
		_arrastrando_vertice = false
		_vertice_sel = -1
		_nodo_editando = null
		_aviso = "Edición de vértice cancelada."
		mensaje_estado.emit(_aviso, "info")
	elif _seleccion:
		_seleccion = null
		seleccion_cambiada.emit({})
	else:
		_aviso = "Nada que cancelar."
		mensaje_estado.emit(_aviso, "info")


func eliminar_seleccion() -> bool:
	if _seleccion == null or not is_instance_valid(_seleccion):
		return false
	var op := {"accion": "eliminar", "datos": _exportar_nodo(_seleccion)}
	_historial_deshacer.append(op)
	_historial_rehacer.clear()
	_borrar_nodo(_seleccion)
	_seleccion = null
	_marcar_cambio()
	seleccion_cambiada.emit({})
	estado_cambiado.emit()
	return true


## Cercar una parcela/obra existente (fase B5). Devuelve ids creados.
func cercar_parcela(parcela: Dictionary, opciones: Dictionary = {}) -> Array:
	var ids: Array = []
	if parcela.is_empty():
		return ids
	var p: Vector2 = parcela.get("p", Vector2.ZERO)
	var tam: Vector2 = parcela.get("tam", Vector2(10, 10))
	var giro := float(parcela.get("giro", 0.0))
	var dist := float(opciones.get("distancia", 0.45))
	var lados: Array = opciones.get("lados", ["frente", "laterales", "fondo"])
	# Esquinas locales del rectÃ¡ngulo (x = ancho, z = fondo; frente = +z).
	var hw := tam.x * .5 + dist
	var hd := tam.y * .5 + dist
	var base := Basis(Vector3.UP, giro)
	var m2w := func(v: Vector2) -> Vector2:
		var w := base * Vector3(v.x, 0, v.y)
		return p + Vector2(w.x, w.z)
	var esquinas := {
		"frente_izq": m2w.call(Vector2(-hw, hd)), "frente_der": m2w.call(Vector2(hw, hd)),
		"fondo_der": m2w.call(Vector2(hw, -hd)), "fondo_izq": m2w.call(Vector2(-hw, -hd)),
	}
	var tramos := {
		"frente": [esquinas.frente_izq, esquinas.frente_der],
		"lateral_der": [esquinas.frente_der, esquinas.fondo_der],
		"fondo": [esquinas.fondo_der, esquinas.fondo_izq],
		"lateral_izq": [esquinas.fondo_izq, esquinas.frente_izq],
	}
	var item := Catalogo.por_clave(str(opciones.get("item", "reja_vertical")))
	if item.is_empty():
		item = Catalogo.por_id(11)
	var acc: bool = bool(opciones.get("accesos", true))
	for lado: String in lados:
		if lado == "laterales":
			for sub: String in ["lateral_der", "lateral_izq"]:
				if _tramo_libre(tramos[sub][0], tramos[sub][1]):
					ids.append(_crear_tramo_cerrado(item, tramos[sub], {"parcela": parcela, "accesos": acc}))
			continue
		if tramos.has(lado) and _tramo_libre(tramos[lado][0], tramos[lado][1]):
			ids.append(_crear_tramo_cerrado(item, tramos[lado], {"parcela": parcela, "accesos": acc}))
	if not ids.is_empty():
		_historial_rehacer.clear()
		_marcar_cambio()
		estado_cambiado.emit()
	return ids


## Crea un cierre de dos puntos (tramo de parcela) con aberturas derivadas
## de los accesos declarados por el proveedor de parcelas.
func _crear_tramo_cerrado(item: Dictionary, puntos2d: Array, extra: Dictionary = {}) -> int:
	var ops: Dictionary = (item.get("opciones", {}) as Dictionary).duplicate(true)
	for k: String in extra:
		if k != "parcela" and k != "accesos":
			ops[k] = extra[k]
	var aberturas: Array = []
	var parcela: Dictionary = extra.get("parcela", {})
	# Accesos declarados: lista "accesos" o el punto Ãºnico "acceso" de ciudad.gd.
	var lista_accesos: Array = []
	var acc_raw: Variant = parcela.get("accesos", [])
	if acc_raw is Array:
		lista_accesos = acc_raw
	elif acc_raw is Dictionary:
		lista_accesos = [acc_raw]
	var acceso_unico: Variant = parcela.get("acceso")
	if lista_accesos.is_empty() and acceso_unico is Vector2:
		lista_accesos = [{"pos": acceso_unico, "tipo": "peatonal", "ancho": 1.2}]
	if bool(extra.get("accesos", true)):
		for acc: Variant in lista_accesos:
			if not (acc is Dictionary):
				continue
			var apos := Vector2(float(acc.get("pos", Vector2.ZERO).x if acc.get("pos") is Vector2 else acc.get("x", 0.0)),
				float(acc.get("pos", Vector2.ZERO).y if acc.get("pos") is Vector2 else acc.get("z", 0.0)))
			var a: Vector2 = puntos2d[0]
			var b: Vector2 = puntos2d[puntos2d.size() - 1]
			var ab: Vector2 = b - a
			var largo: float = ab.length()
			if largo < 0.1:
				continue
			var t: float = clampf((apos - a).dot(ab) / (largo * largo), 0.0, 1.0)
			var proj: Vector2 = a + ab * t
			if apos.distance_to(proj) < 1.6:
				var ancho_acc := float(acc.get("ancho", 1.0 if str(acc.get("tipo", "peatonal")) == "peatonal" else 3.0))
				aberturas.append({"dist": t * largo - ancho_acc * .5, "ancho": ancho_acc,
					"tipo": str(acc.get("tipo", "peatonal")), "hojas": false})
	if not aberturas.is_empty():
		ops["aberturas"] = aberturas
		ops["hojas"] = false
	var estilo := int(item.estilo)
	var prep := Terreno.preparar(puntos2d, estilo, ops, _altura_fn())
	var g := Geo.new()
	var res := Cierres.trazar(g, prep.get("puntos", []), estilo, prep.get("opciones", {}))
	var pieza: Variant = parcela_id(parcela)
	var pid := "" if pieza == null else str(pieza)
	var datos := {"id": _prox_id, "item": str(item.get("clave", "")),
		"puntos": _serializar_puntos(puntos2d), "largo": float(res.get("largo", 0.0)),
		"modulos": int(res.get("modulos", 0)), "estilo": estilo,
		"opciones": _serializar_opciones(ops),
		"aberturas": res.get("aberturas", []), "accesos": [],
		"parcela": pid}
	_prox_id += 1
	var nodo := _nodo_desde(datos, _malla_segura(g))
	_historial_deshacer.append({"accion": "crear", "datos": datos})
	return int(datos.id)


func parcela_id(parcela: Dictionary) -> Variant:
	return parcela.get("id", parcela.get("oid", ""))


## Datos serializables de toda la construcciÃ³n (contrato B8).
func exportar_estado() -> Dictionary:
	var lista: Array = []
	for n: Node3D in _cierres:
		if is_instance_valid(n):
			lista.append(_exportar_nodo(n))
	var pu: Array = []
	for p: Node3D in _puertas:
		if is_instance_valid(p) and int(p.get_meta("cierre_id", 0)) == 0:
			pu.append(p.exportar())
	return {"version": VERSION, "id": "cierres_02e", "seleccion": _id_de(_seleccion),
		"cierres": lista, "accesos": pu, "item": str(_item.get("clave", "")),
		"modo_trazado": _modo_trazado}


func importar_estado(datos: Dictionary) -> void:
	if int(datos.get("version", 0)) != VERSION:
		push_warning("cierres_02e: versiÃ³n de datos no compatible")
		return
	_borrar_todo()
	_cancelar_borrador()
	_prox_id = 1
	_historial_deshacer.clear()
	_historial_rehacer.clear()
	var lista: Variant = datos.get("cierres", [])
	var vinculadas: Array = []
	if lista is Array:
		for c: Variant in lista:
			if c is Dictionary:
				_importar_cierre(c)
				if c.get("accesos") is Array:
					vinculadas.append_array(c.accesos)
	var accesos: Variant = datos.get("accesos", [])
	if accesos is Array:
		for a: Variant in accesos:
			if a is Dictionary and a not in vinculadas:
				_crear_puerta(a)
	_item = Catalogo.por_clave(str(datos.get("item", "")))
	_override.clear()
	var trazado := str(datos.get("modo_trazado", TRAZ_LINEA))
	_modo_trazado = trazado if trazado in [TRAZ_LINEA, TRAZ_POLILINEA, TRAZ_RECTANGULO,
		TRAZ_PERIMETRO, TRAZ_CURVA, TRAZ_CERCAR, TRAZ_EDITAR, TRAZ_PUERTA, TRAZ_PORTON,
		TRAZ_SELECCION] else TRAZ_LINEA
	var sel := int(datos.get("seleccion", 0))
	for n: Node3D in _cierres:
		if _id_de(n) == sel:
			_seleccion = n
			break
	seleccion_cambiada.emit({"id": sel} if sel else {})
	colisiones_cambiadas.emit()
	estado_cambiado.emit()


func guardar(ruta: String = "") -> String:
	var destino: String = ruta if not ruta.is_empty() else str(_ctx.get("ruta_guardado", DIR_GUARDADO)) + "partida.json"
	var dir: String = destino.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(destino, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(exportar_estado()))
	f.close()
	return destino


func cargar(ruta: String = "") -> bool:
	var origen: String = ruta if not ruta.is_empty() else str(_ctx.get("ruta_guardado", DIR_GUARDADO)) + "partida.json"
	if not FileAccess.file_exists(origen):
		return false
	var f := FileAccess.open(origen, FileAccess.READ)
	if f == null:
		return false
	var datos: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (datos is Dictionary):
		return false
	importar_estado(datos)
	return true


## Colisiones de todos los cierres y puertas (adaptador para vehÃ­culos).
func colisiones_solidas() -> Array:
	var out: Array = []
	for n: Node3D in _cierres:
		if is_instance_valid(n):
			out.append_array(n.get_meta("colisiones", []))
	for p: Node3D in _puertas:
		if is_instance_valid(p) and p.has_method("colision"):
			var c: Variant = p.colision()
			if c is Dictionary:
				c.eje = c.dir
				c.mitad = c.tam * 0.5
				c.base = p.position.y
				out.append(c)
	return out


func alternar_acceso_cercano(pos: Vector2, alcance := 3.0) -> bool:
	var mejor: Node3D = null
	var distancia := alcance
	for puerta: Node3D in _puertas:
		if not is_instance_valid(puerta):
			continue
		var centro := Vector2(puerta.position.x, puerta.position.z)
		var d := pos.distance_to(centro)
		if d <= distancia:
			mejor = puerta
			distancia = d
	if mejor == null:
		return false
	mejor.alternar()
	return true


# ---------------------------------------------------------------------------
# Terreno y ratÃ³n.
# ---------------------------------------------------------------------------

func _altura(x: float, z: float) -> float:
	# 1) Callable dedicado del contexto compartido (B6).
	var afn: Variant = _ctx.get("altura_terreno")
	if afn is Callable and afn.is_valid():
		if afn.get_argument_count() == 1:
			return float(afn.call(Vector2(x, z)))
		return float(afn.call(x, z))
	# 2) Terreno del contexto: Comarca.altura, Callable u objeto con _muestra.
	var t: Variant = _ctx.get("terreno")
	if t == null:
		return 0.0
	if t is Callable:
		return float(t.call(x, z))
	if t.has_method("altura"):
		return float(t.altura(x, z))
	if t.has_method("_muestra") and t.get("altitudes") is PackedFloat32Array:
		return float(t._muestra(t.altitudes, x, z))
	return 0.0


func _altura_fn() -> Callable:
	return func(x: float, z: float) -> float: return _altura(x, z)


func _lienzo_rect() -> Rect2:
	var juego: Node = _ctx.get("juego")
	if juego and juego.get("lienzo") is Control:
		return juego.lienzo.get_global_rect()
	return get_viewport().get_visible_rect()


## Punto de terreno bajo una posiciÃ³n de pantalla (Vector2 en pÃ­xeles).
func punto_mouse(pos: Vector2) -> Vector2:
	var rect := _lienzo_rect()
	if not rect.has_point(pos):
		return Vector2.INF
	# 1) Proyector externo del gestor de herramientas (contrato B6).
	var proy: Variant = _ctx.get("proyectar_cursor")
	if proy is Callable and proy.is_valid():
		var r: Variant = proy.call(pos)
		if r is Dictionary and bool(r.get("valido", false)):
			var p3: Variant = r.get("posicion", Vector3.INF)
			if p3 is Vector3 and p3.is_finite():
				return Vector2(p3.x, p3.z)
	# 2) Proyección propia: rayo de cámara + altura procedural real.
	var cam: Camera3D = _ctx.get("camara")
	if cam == null:
		return Vector2.INF
	var mundo_size := Vector2(512, 512)
	var juego: Node = _ctx.get("juego")
	if juego and juego.get("mundo") is SubViewport:
		mundo_size = Vector2(juego.mundo.size)
	var uv := (pos - rect.position) / rect.size * mundo_size
	var a := cam.project_ray_origin(uv)
	var r2 := cam.project_ray_normal(uv)
	if absf(r2.y) < 0.001:
		return Vector2.INF
	var p := a
	for i in 8:
		p = a + r2 * ((_altura(p.x, p.z) - a.y) / r2.y)
	return Vector2(p.x, p.z)


# ---------------------------------------------------------------------------
# Entrada.
# ---------------------------------------------------------------------------

## Entrada propia (adaptador local cuando no hay gestor central, B6).
func _input(e: InputEvent) -> void:
	if not _activo or bool(_ctx.get("entrada_gestionada", false)):
		return
	if procesar_evento(e):
		get_viewport().set_input_as_handled()


## Procesa un evento de entrada. Devuelve true solo si lo consumió.
## Es el punto de entrada del contrato compartido (gestor de herramientas).
func procesar_evento(e: InputEvent) -> bool:
	if not _activo or _entrada_bloqueada():
		return false
	# La UI del panel consume sus propios eventos.
	if _panel and is_instance_valid(_panel) and _panel.get_global_rect().has_point(_pos_evento(e)):
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		return _tecla(e)
	if e is InputEventMouseButton:
		return _raton(e)
	if e is InputEventMouseMotion:
		return _movimiento(e)
	return false


func acepta_doble_clic() -> bool:
	return _trazando and _puntos.size() >= 2


## true cuando otro sistema está usando la entrada (menú, laboratorio,
## conducción, edición de texto). En ese caso no procesamos nada.
func _entrada_bloqueada() -> bool:
	var j: Variant = _ctx.get("juego")
	if j == null:
		return false
	var menu: Variant = j.get("menu")
	if menu is CanvasItem and menu.visible:
		return true
	var lab: Variant = j.get("lab")
	if lab is CanvasItem and lab.visible:
		return true
	var trafico: Variant = j.get("trafico")
	if trafico != null and trafico.get("conductor") != null:
		return true
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return true
	return false


func _pos_evento(e: InputEvent) -> Vector2:
	if e is InputEventMouse:
		return e.position
	return Vector2(-1, -1)


func _tecla(e: InputEventKey) -> bool:
	# No capturar teclas mientras se escribe en un campo de texto.
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	match e.keycode:
		KEY_ESCAPE:
			if _ctx.has("gestor_herramientas") and not (_trazando or _seleccion or _rect_ini.is_finite()):
				cerrar()
				return true
			cancelar()
			return true
		KEY_QUOTELEFT:
			_diagnostico = not _diagnostico
			if _diagnostico:
				_crear_diag()
			elif is_instance_valid(_diag):
				_diag.queue_free()
				_diag = null
			return true
		KEY_ENTER, KEY_KP_ENTER:
			if _trazando:
				_finalizar_trazado()
				return true
		KEY_BACKSPACE:
			if _trazando and not _puntos.is_empty():
				_puntos.pop_back()
				_actualizar_fantasma()
				return true
			if _vertice_sel >= 0 and is_instance_valid(_nodo_editando):
				return _eliminar_vertice()
			return false
		KEY_DELETE:
			if _vertice_sel >= 0 and is_instance_valid(_nodo_editando):
				return _eliminar_vertice()
			return eliminar_seleccion()
		KEY_Z:
			if e.ctrl_pressed:
				if e.shift_pressed:
					rehacer()
				else:
					deshacer()
				return true
		KEY_Y:
			if e.ctrl_pressed:
				rehacer()
				return true
		KEY_R:
			# R rota el cierre seleccionado (no durante trazado).
			if not _trazando and _seleccion:
				_rotar_seleccion(15.0 if e.shift_pressed else -15.0)
				return true
		KEY_V:
			# Alternar modo de ajuste automático (snap a grid de 0.5 m).
			fijar_opcion("ajuste", not bool(_opciones_actuales().get("ajuste", true)))
			return true
		KEY_G:
			return alternar_acceso_cercano(punto_mouse(_pos_mouse_actual()), 1.5)
		KEY_B:
			# Evita que el editor urbanístico se reabra mientras construimos.
			return true
	return false


func _raton(e: InputEventMouseButton) -> bool:
	var pos := punto_mouse(e.position)
	match e.button_index:
		MOUSE_BUTTON_LEFT:
			if not e.pressed:
				# Soltar tras arrastrar vértice: aplicar movimiento una vez.
				if _arrastrando_vertice:
					_arrastrando_vertice = false
					if pos.is_finite():
						_aplicar_vertice(pos)
					_vertice_sel = -1
					_nodo_editando = null
					return true
				if _arrastrando_linea and _modo_trazado == TRAZ_LINEA and _trazando:
					_arrastrando_linea = false
					# Arrastre real (umbrales en metros y píxeles) confirma el tramo.
					var arrastrado := _cursor.is_finite() and _puntos.size() == 1 \
						and _cursor.distance_to(_puntos[0]) > 0.3
					if not arrastrado and _press_pos.is_finite():
						arrastrado = e.position.distance_to(_press_pos) > 6.0
					if arrastrado and _puntos.size() == 1:
						if _cursor.is_finite():
							_puntos.append(_cursor)
						_finalizar_trazado()
						return true
					# Clic sin arrastre: queda el punto inicial para el siguiente clic.
					return false
				return false
			if e.double_click:
				if _trazando and _puntos.size() >= 2:
					_finalizar_trazado()
					return true
				return false
			_press_pos = e.position
			_press_mundo = pos
			if _modo_trazado in [TRAZ_SELECCION, TRAZ_EDITAR]:
				return _clic_edicion(pos)
			return _clic_trazado(pos)
		MOUSE_BUTTON_RIGHT:
			if e.pressed:
				if _arrastrando_vertice:
					_arrastrando_vertice = false
					_vertice_sel = -1
					_nodo_editando = null
					return true
				if _trazando and not _puntos.is_empty():
					_puntos.pop_back()
					_actualizar_fantasma()
					return true
				cancelar()
				return true
			return false
	return false


## El movimiento nunca se consume: la cámara debe seguir siendo arrastrable
## con el botón central mientras el constructor está activo.
func _movimiento(e: InputEventMouseMotion) -> bool:
	var pos := punto_mouse(e.position)
	if not pos.is_finite():
		return false
	_cursor = pos
	# Arrastre de vértice: solo mover el marcador (la malla se reconstruye
	# una vez al soltar, para no regenerar geometría por cada píxel).
	if _arrastrando_vertice and is_instance_valid(_nodo_editando):
		_actualizar_marca(pos)
		return false
	if not _trazando:
		# Previsualización bajo el cursor con un elemento elegido.
		if not _item.is_empty() and not Catalogo.es_acceso(_item):
			_actualizar_previa_suelta()
			return false
		if _seleccion:
			_actualizar_marca_seleccion()
			return false
		return false
	_actualizar_fantasma()
	return false


# ---------------------------------------------------------------------------
# Marcador y previsualización sin trazado.
# ---------------------------------------------------------------------------

func _actualizar_marca(pos: Vector2) -> void:
	if not is_instance_valid(_marca):
		return
	_marca.visible = true
	_marca.position = Vector3(pos.x, _altura(pos.x, pos.y) + 0.06, pos.y)


func _actualizar_marca_seleccion() -> void:
	if not is_instance_valid(_marca) or not is_instance_valid(_seleccion):
		return
	var pts := _puntos_de(_seleccion)
	if pts.is_empty():
		_marca.visible = false
		return
	# Resaltar el vértice seleccionado, si lo hay.
	if _vertice_sel >= 0 and _vertice_sel < pts.size():
		var v: Vector2 = pts[_vertice_sel]
		_marca.visible = true
		_marca.position = Vector3(v.x, _altura(v.x, v.y) + 0.12, v.y)
		_marca.scale = Vector3(1.6, 1.0, 1.6)
	else:
		_marca.visible = true
		_marca.scale = Vector3.ONE
		var c := Vector2.ZERO
		for p: Vector2 in pts:
			c += p
		c /= pts.size()
		_marca.position = Vector3(c.x, _altura(c.x, c.y) + 0.10, c.y)


## Antes del primer clic: muestra el marcador y, en modo línea, una pieza
## nominal de 4 m que sigue al cursor para que la herramienta se sienta viva.
func _actualizar_previa_suelta() -> void:
	if not is_instance_valid(_marca):
		return
	_marca.visible = true
	_marca.scale = Vector3.ONE
	_marca.position = Vector3(_cursor.x, _altura(_cursor.x, _cursor.y) + 0.06, _cursor.y)
	if _modo_trazado != TRAZ_LINEA:
		_fantasma.visible = false
		return
	# La pieza nominal de 4 m se reconstruye como máximo cada 60 ms.
	var ahora := Time.get_ticks_msec()
	if ahora - _previa_ts < 60 and _previa_pos.distance_to(_cursor) < 0.4:
		return
	_previa_ts = ahora
	_previa_pos = _cursor
	var dir := _direccion_camara()
	var pts2 := [_cursor, _cursor + dir * 4.0]
	var prep := _preparar(pts2)
	var g := Geo.new()
	Cierres.trazar(g, prep.get("puntos", []), int(_item.estilo), prep.get("opciones", {}))
	_fantasma.mesh = _malla_segura(g)
	_fantasma.visible = true
	_mat_fantasma.albedo_color = Color(0.45, 0.95, 0.5, 0.30)


## Dirección horizontal hacia donde mira la cámara (para la pieza nominal).
func _direccion_camara() -> Vector2:
	var cam: Camera3D = _ctx.get("camara")
	if cam == null:
		return Vector2.RIGHT
	var f := -cam.global_transform.basis.z
	var d := Vector2(f.x, f.z)
	return d.normalized() if d.length() > 0.05 else Vector2.RIGHT


# ---------------------------------------------------------------------------
# Trazado.
# ---------------------------------------------------------------------------

func _opciones_actuales() -> Dictionary:
	return _item.get("opciones", {}).duplicate(true).merged(_override, true)


func _clic_trazado(pos: Vector2) -> bool:
	if not pos.is_finite():
		return false
	# Ajuste a cuadrÃ­cula de 0.5 m cuando estÃ¡ activo.
	if bool(_opciones_actuales().get("ajuste", true)):
		pos = Vector2(snappedf(pos.x, 0.5), snappedf(pos.y, 0.5))
	match _modo_trazado:
		TRAZ_LINEA:
			if not _trazando:
				_puntos = [pos]
				_trazando = true
				_arrastrando_linea = true
			else:
				_puntos.append(pos)
				_finalizar_trazado()
			return true
		TRAZ_RECTANGULO:
			if not _trazando:
				_rect_ini = pos
				_trazando = true
			else:
				var a := _rect_ini
				var b := pos
				var c00 := Vector2(minf(a.x, b.x), minf(a.y, b.y))
				_puntos = [c00, Vector2(maxf(a.x, b.x), minf(a.y, b.y)),
					Vector2(maxf(a.x, b.x), maxf(a.y, b.y)), Vector2(minf(a.x, b.x), maxf(a.y, b.y)),
					c00]
				_finalizar_trazado()
			return true
		TRAZ_PUERTA, TRAZ_PORTON:
			return _colocar_acceso(pos)
		TRAZ_CERCAR:
			var parc := _parcela_cercana(pos)
			if parc.is_empty():
				_aviso = "No hay parcela cerca del punto."
				estado_cambiado.emit()
				return true
			var clave := "reja_vertical"
			if not _item.is_empty() and Catalogo.es_cierre(_item):
				clave = str(_item.get("clave", clave))
			var creados := cercar_parcela(parc, {"item": clave})
			_aviso = "Parcela cercada: %d tramos." % creados.size()
			estado_cambiado.emit()
			return true
		_:
			# polilinea / perimetro / curva
			_puntos.append(pos)
			_trazando = true
			_actualizar_fantasma()
			return true


func _clic_seleccion(pos: Vector2) -> bool:
	if not pos.is_finite():
		return true
	var mejor: Node3D = null
	var mejor_d := 1.4
	for n: Node3D in _cierres:
		var d := _distancia_polilinea(pos, _puntos_de(n))
		if d < mejor_d:
			mejor_d = d
			mejor = n
	if mejor:
		_seleccion = mejor
		_vertice_sel = -1
		_nodo_editando = null
		seleccion_cambiada.emit(_exportar_nodo(mejor))
		mensaje_estado.emit("Cierre #%d seleccionado · arrastra un vértice para moverlo" % _id_de(mejor), "ok")
		return true
	_seleccion = null
	_vertice_sel = -1
	_nodo_editando = null
	seleccion_cambiada.emit({})
	return true


## Clic en modo Seleccionar/Editar: elige cierre, vértice o inserta punto.
func _clic_edicion(pos: Vector2) -> bool:
	if not pos.is_finite():
		return true
	# 1) ¿Clic sobre un vértice del cierre seleccionado? → arrastrar.
	if is_instance_valid(_seleccion):
		var vi := _vertice_cercano(pos, _seleccion, 0.8)
		if vi >= 0:
			_vertice_sel = vi
			_nodo_editando = _seleccion
			_arrastrando_vertice = true
			_actualizar_marca(pos)
			mensaje_estado.emit("Vértice %d · arrastra para mover · Supr elimina" % vi, "info")
			return true
		# 2) En modo Editar, clic sobre un segmento inserta un punto.
		if _modo_trazado == TRAZ_EDITAR:
			var ins := _segmento_cercano(pos, _seleccion, 0.7)
			if ins.size() >= 2:
				_insertar_vertice(_seleccion, int(ins[0]), float(ins[1]))
				return true
	# 3) ¿Clic sobre otro cierre? → seleccionarlo.
	var mejor: Node3D = null
	var mejor_d := 1.4
	for n: Node3D in _cierres:
		var d := _distancia_polilinea(pos, _puntos_de(n))
		if d < mejor_d:
			mejor_d = d
			mejor = n
	if mejor and mejor != _seleccion:
		_seleccion = mejor
		_vertice_sel = -1
		_nodo_editando = null
		seleccion_cambiada.emit(_exportar_nodo(mejor))
		mensaje_estado.emit("Cierre #%d seleccionado" % _id_de(mejor), "ok")
		return true
	if mejor == _seleccion:
		# Clic sobre el cuerpo del cierre ya seleccionado: conservar.
		return true
	# 4) Clic en el vacío: deseleccionar.
	if _seleccion:
		_seleccion = null
		_vertice_sel = -1
		_nodo_editando = null
		seleccion_cambiada.emit({})
	return true


func _vertice_cercano(pos: Vector2, n: Node3D, radio: float) -> int:
	var pts := _puntos_de(n)
	var mejor := -1
	var mejor_d := radio
	for i in pts.size():
		var d: float = pos.distance_to(pts[i])
		if d < mejor_d:
			mejor_d = d
			mejor = i
	return mejor


## Devuelve [índice_segmento, t] del punto más cercano sobre la polilínea.
func _segmento_cercano(pos: Vector2, n: Node3D, radio: float) -> Array:
	var pts := _puntos_de(n)
	var mejor := []
	var mejor_d := radio
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((pos - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
		var d := pos.distance_to(a + ab * t)
		if d < mejor_d:
			mejor_d = d
			mejor = [i, t]
	return mejor


## Reescribe los puntos 2D de un cierre y reconstruye su geometría
## (una operación de historial: deshacer/rehacer funciona).
func _reescribir_puntos(n: Node3D, nuevos: Array) -> void:
	if nuevos.size() < 2:
		_aviso = "El cierre necesita al menos 2 puntos."
		mensaje_estado.emit(_aviso, "error")
		return
	var d := _exportar_nodo(n)
	var pts: Array = []
	for p: Vector2 in nuevos:
		pts.append([snappedf(p.x, 0.05), snappedf(p.y, 0.05)])
	d["puntos"] = pts
	_reemplazar_nodo(n, d)
	var nuevo_n := _buscar_nodo(_id_de(n))
	if nuevo_n:
		_seleccion = nuevo_n
		seleccion_cambiada.emit(_exportar_nodo(nuevo_n))


func _insertar_vertice(n: Node3D, seg: int, t: float) -> void:
	var pts := _puntos_de(n)
	if seg < 0 or seg >= pts.size() - 1:
		return
	var nuevo: Array = pts.duplicate()
	var a: Vector2 = pts[seg]
	var b: Vector2 = pts[seg + 1]
	nuevo.insert(seg + 1, a.lerp(b, t))
	_reescribir_puntos(n, nuevo)
	_aviso = "Punto insertado en el tramo."
	mensaje_estado.emit(_aviso, "ok")


func _aplicar_vertice(pos: Vector2) -> void:
	var n := _nodo_editando
	if not is_instance_valid(n):
		return
	var pts := _puntos_de(n)
	if _vertice_sel < 0 or _vertice_sel >= pts.size():
		return
	var nuevo: Array = pts.duplicate()
	if bool(_item.get("opciones", {}).get("ajuste", true)):
		pos = Vector2(snappedf(pos.x, 0.5), snappedf(pos.y, 0.5))
	nuevo[_vertice_sel] = pos
	_reescribir_puntos(n, nuevo)
	_aviso = "Vértice movido."
	mensaje_estado.emit(_aviso, "ok")


func _eliminar_vertice() -> bool:
	var n := _nodo_editando
	if not is_instance_valid(n) or _vertice_sel < 0:
		return false
	var pts := _puntos_de(n)
	if pts.size() <= 2:
		_aviso = "No se puede eliminar: el cierre necesita al menos 2 puntos."
		mensaje_estado.emit(_aviso, "error")
		return true
	var nuevo: Array = pts.duplicate()
	nuevo.remove_at(_vertice_sel)
	_vertice_sel = -1
	_nodo_editando = null
	_reescribir_puntos(n, nuevo)
	_aviso = "Vértice eliminado."
	mensaje_estado.emit(_aviso, "ok")
	return true


## Selecciona un vértice concreto del cierre (API para pruebas y futuras UI).
func seleccionar_vertice(n: Node3D, indice: int) -> bool:
	if not is_instance_valid(n) or indice < 0 or indice >= _puntos_de(n).size():
		return false
	_seleccion = n
	_vertice_sel = indice
	_nodo_editando = n
	seleccion_cambiada.emit(_exportar_nodo(n))
	return true


## Mueve el vértice seleccionado a una posición mundo XZ.
func mover_vertice_seleccionado(delta: Vector2) -> bool:
	var n := _nodo_editando
	if not is_instance_valid(n) or _vertice_sel < 0:
		return false
	var pts := _puntos_de(n)
	var nuevo: Array = pts.duplicate()
	var v: Vector2 = nuevo[_vertice_sel]
	nuevo[_vertice_sel] = v + delta
	_reescribir_puntos(n, nuevo)
	return true


## Edita propiedades del cierre seleccionado: item (clave), altura, modo
## (terreno), colores. Cada cambio es una operación de historial.
func editar_seleccion(cambios: Dictionary) -> bool:
	var n := _seleccion
	if not is_instance_valid(n):
		return false
	var d := _exportar_nodo(n)
	var ops: Dictionary = _opciones_desde(d)
	var estilo := int(d.get("estilo", 0))
	var item_clave := str(d.get("item", ""))
	if cambios.has("item"):
		var it := Catalogo.por_clave(str(cambios.item))
		if it.is_empty():
			_aviso = "Elemento desconocido: " + str(cambios.item)
			mensaje_estado.emit(_aviso, "error")
			return false
		item_clave = str(it.get("clave", ""))
		estilo = int(it.estilo)
		# Las opciones por defecto del nuevo elemento pasan a ser la base.
		var base: Dictionary = (it.get("opciones", {}) as Dictionary).duplicate(true)
		ops = base.merged(ops, true)
	if cambios.has("altura"):
		ops["altura"] = float(cambios.altura)
	if cambios.has("modo"):
		ops["modo"] = str(cambios.modo)
	if cambios.has("modulo"):
		ops["modulo"] = float(cambios.modulo)
	if cambios.has("colores") and cambios.colores is Dictionary:
		var cols: Dictionary = ops.get("colores", {})
		for k: String in cambios.colores:
			cols[k] = cambios.colores[k]
		ops["colores"] = cols
	if cambios.has("grosor"):
		ops["grosor"] = float(cambios.grosor)
	if cambios.has("juntas"):
		ops["juntas"] = int(cambios.juntas)
	d["item"] = item_clave
	d["estilo"] = estilo
	d["opciones"] = _serializar_opciones(ops)
	_reemplazar_nodo(n, d)
	_aviso = "Cierre #%d actualizado." % _id_de(n)
	mensaje_estado.emit(_aviso, "ok")
	return true


func _puntos_de(n: Node3D) -> Array:
	var pts: Array = []
	for v: Array in n.get_meta("puntos2d", []):
		pts.append(Vector2(float(v[0]), float(v[1])))
	return pts


func _distancia_polilinea(p: Vector2, pts: Array) -> float:
	var mejor := INF
	for i in pts.size() - 1:
		mejor = minf(mejor, _dist_segmento(p, pts[i], pts[i + 1]))
	return mejor


func _dist_segmento(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _cerrar_trazado() -> void:
	_trazando = false
	_arrastrando_linea = false


func _finalizar_trazado() -> void:
	if _item.is_empty() or Catalogo.es_acceso(_item):
		_cancelar_borrador()
		return
	var pts := _puntos.duplicate()
	# La curva se densifica a polilínea real antes de construir.
	if _modo_trazado == TRAZ_CURVA and pts.size() >= 3:
		pts = _muestrear_curva(pts)
	if _modo_trazado == TRAZ_PERIMETRO and pts.size() >= 3:
		pts.append(pts[0])
	if pts.size() < 2:
		_cancelar_borrador()
		return
	var datos := _crear_desde_puntos(pts)
	if not datos.is_empty():
		_historial_deshacer.append({"accion": "crear", "datos": datos})
		_historial_rehacer.clear()
		construccion_confirmada.emit(datos)
	_aviso = "%d mÃ³dulos Â· %.1f m" % [int(datos.get("modulos", 0)), float(datos.get("largo", 0.0))]
	_cancelar_borrador()
	estado_cambiado.emit()


func _cancelar_borrador() -> void:
	_trazando = false
	_puntos.clear()
	_cursor = Vector2.INF
	_rect_ini = Vector2.INF
	_arrastrando_linea = false
	_actualizar_fantasma()


# ---------------------------------------------------------------------------
# GeometrÃ­a: previsualizaciÃ³n y construcciÃ³n.
# ---------------------------------------------------------------------------

func _puntos_borrador() -> Array:
	var out: Array = _puntos.duplicate()
	if not _cursor.is_finite():
		return out
	match _modo_trazado:
		TRAZ_LINEA:
			if _puntos.size() == 1:
				out.append(_cursor)
		TRAZ_POLILINEA, TRAZ_PERIMETRO:
			if _trazando:
				out.append(_cursor)
		TRAZ_RECTANGULO:
			# Los cuatro lados se muestran en vivo mientras se mueve el cursor.
			if _rect_ini.is_finite():
				var a := _rect_ini
				var b := _cursor
				out = [Vector2(minf(a.x, b.x), minf(a.y, b.y)),
					Vector2(maxf(a.x, b.x), minf(a.y, b.y)),
					Vector2(maxf(a.x, b.x), maxf(a.y, b.y)),
					Vector2(minf(a.x, b.x), maxf(a.y, b.y)),
					Vector2(minf(a.x, b.x), minf(a.y, b.y))]
		TRAZ_CURVA:
			# Curva real (Catmull-Rom) muestreada de forma adaptativa.
			if _trazando and _puntos.size() >= 2:
				out = _muestrear_curva(_puntos + [_cursor])
	return out


## Muestrea una curva Catmull-Rom suavizada a través de los puntos de
## control. Devuelve una polilínea densa apta para `trazar`.
func _muestrear_curva(ctrl: Array) -> Array:
	var n := ctrl.size()
	if n < 3:
		return ctrl.duplicate()
	var out: Array = []
	for i in n - 1:
		var p0: Vector2 = ctrl[maxi(0, i - 1)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(n - 1, i + 2)]
		var largo := p1.distance_to(p2)
		var pasos := maxi(2, int(largo / 0.45))
		for s in pasos:
			var t := float(s) / pasos
			var t2 := t * t
			var t3 := t2 * t
			var x := 0.5 * ((2.0 * p1.x) + (-p0.x + p2.x) * t + (2.0 * p0.x - 5.0 * p1.x + 4.0 * p2.x - p3.x) * t2 + (-p0.x + 3.0 * p1.x - 3.0 * p2.x + p3.x) * t3)
			var y := 0.5 * ((2.0 * p1.y) + (-p0.y + p2.y) * t + (2.0 * p0.y - 5.0 * p1.y + 4.0 * p2.y - p3.y) * t2 + (-p0.y + 3.0 * p1.y - 3.0 * p2.y + p3.y) * t3)
			out.append(Vector2(x, y))
	out.append(ctrl[n - 1])
	return out


func _preparar(puntos2d: Array) -> Dictionary:
	if _item.is_empty() or Catalogo.es_acceso(_item):
		return {}
	var estilo := int(_item.estilo)
	var ops := _opciones_actuales()
	return Terreno.preparar(puntos2d, estilo, ops, _altura_fn())


func _validar(puntos2d: Array, prep: Dictionary) -> Dictionary:
	var avisos: Array = []
	var errores := 0
	if puntos2d.size() < 2:
		errores += 1
		avisos.append("se necesitan al menos 2 puntos")
	# AutointersecciÃ³n simple: segmentos no consecutivos que se cruzan.
	for i in puntos2d.size() - 1:
		for j in range(i + 2, puntos2d.size() - 1):
			if i == 0 and j == puntos2d.size() - 2 and _puntos_cerrados(puntos2d):
				continue
			if _segmentos_cruzan(puntos2d[i], puntos2d[i + 1], puntos2d[j], puntos2d[j + 1]):
				errores += 1
				avisos.append("el trazado se cruza a sÃ­ mismo")
				break
	# ObstÃ¡culos (viviendas, Ã¡rboles) vÃ­a proveedor del contexto.
	var prov: Variant = _ctx.get("proveedor_obstaculos")
	if prov is Callable and prov.is_valid() and not puntos2d.is_empty():
		# Se cachean ~750 ms: el proveedor recorre todos los objetos de la
		# ciudad y antes se ejecutaba en cada evento de ratón.
		var ahora := Time.get_ticks_msec()
		if ahora - _obstaculos_ts > 750:
			_obstaculos_cache = prov.call()
			_obstaculos_ts = ahora
		var obst: Array = _obstaculos_cache
		var cruza := 0
		for o: Variant in obst:
			if not (o is Dictionary):
				continue
			var c := Vector2.INF
			var cv: Variant = o.get("centro", o.get("p", Vector2.INF))
			if cv is Vector2:
				c = cv
			elif cv is Dictionary:
				c = Vector2(float(cv.get("x", 0.0)), float(cv.get("z", cv.get("y", 0.0))))
			elif o.has("x"):
				c = Vector2(float(o.x), float(o.get("z", o.get("y", 0.0))))
			if not c.is_finite():
				continue
			var tam: Vector2 = o.get("tam", Vector2(4, 4))
			var margen := maxf(float(tam.x), float(tam.y)) * .5 + 0.4
			for i in puntos2d.size() - 1:
				var a: Vector2 = puntos2d[i]
				var b: Vector2 = puntos2d[i + 1]
				if _dist_segmento(c, a, b) < margen * .5:
					cruza += 1
					break
		if cruza > 0:
			errores += cruza
			avisos.append("cruza %d obstÃ¡culos" % cruza)
	var rep: Dictionary = prep.get("reporte", {})
	var pendiente := float(rep.get("pendiente_max", 0.0))
	if pendiente > 0.45:
		avisos.append("pendiente fuerte (%.0f%%)" % (pendiente * 100.0))
	var n_mod := 0
	for it: Dictionary in Cierres.planificar(prep.get("puntos", []), int(_item.get("estilo", 0)), prep.get("opciones", {})):
		if it.get("tipo") == "modulo":
			n_mod += 1
	return {"errores": errores, "avisos": avisos, "pendiente": pendiente,
		"largo": float(rep.get("largo", 0.0)), "modulos": n_mod}


func _puntos_cerrados(pts: Array) -> bool:
	return pts.size() > 2 and pts[0].distance_to(pts[pts.size() - 1]) < 0.01


func _segmentos_cruzan(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var d1 := _cruce(a, b, c)
	var d2 := _cruce(a, b, d)
	var d3 := _cruce(c, d, a)
	var d4 := _cruce(c, d, b)
	return ((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0))


func _cruce(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b - a).cross(c - a)


func _actualizar_fantasma() -> void:
	if not is_instance_valid(_fantasma):
		return
	var pts2 := _puntos_borrador()
	var nivel: MeshInstance3D = _nivel_mesh
	if nivel:
		nivel.visible = false
	if _item.is_empty() or Catalogo.es_acceso(_item) or pts2.size() < 2:
		_fantasma.visible = false
		_firma_fantasma = ""
		return
	# Evitar reconstruir la misma geometría en cada evento de ratón:
	# la firma redondea el cursor a 0.3 m y se impone un intervalo mínimo.
	var pts_firma: Array = pts2.duplicate()
	if pts_firma.size() > _puntos.size():
		var ultimo: Vector2 = pts_firma[pts_firma.size() - 1]
		pts_firma[pts_firma.size() - 1] = Vector2(snappedf(ultimo.x, 0.3), snappedf(ultimo.y, 0.3))
	var firma := "%s|%s|%s" % [_modo_trazado, str(_item.get("clave", "")),
		str(pts_firma.map(func(p: Vector2) -> String: return "%.2f,%.2f" % [p.x, p.y]))]
	var ahora := Time.get_ticks_msec()
	if firma == _firma_fantasma or ahora - _fantasma_ts < 40:
		return
	_firma_fantasma = firma
	_fantasma_ts = ahora
	var prep := _preparar(pts2)
	var val := _validar(pts2, prep)
	_ultimo_reporte = val.merged(prep.get("reporte", {}), true)
	_ultimo_reporte["errores"] = val.errores
	_ultimo_reporte["avisos"] = val.avisos
	var g := Geo.new()
	Cierres.trazar(g, prep.get("puntos", []), int(_item.estilo), prep.get("opciones", {}))
	_fantasma.mesh = _malla_segura(g)
	_fantasma.visible = true
	_mat_fantasma.albedo_color = Color(0.45, 0.95, 0.5, 0.40) if int(val.errores) == 0 else Color(0.95, 0.35, 0.3, 0.42)
	# PrevisualizaciÃ³n de nivelaciÃ³n.
	if nivel and bool(prep.get("opciones", {}).get("apoyo", false)):
		var mm := Terreno.malla_nivelacion(prep.get("reporte", {}))
		if mm:
			nivel.mesh = mm
			nivel.visible = true


func _crear_desde_puntos(pts2d: Array) -> Dictionary:
	if _item.is_empty() or Catalogo.es_acceso(_item):
		return {}
	var prep := _preparar(pts2d)
	var g := Geo.new()
	var res := Cierres.trazar(g, prep.get("puntos", []), int(_item.estilo), prep.get("opciones", {}))
	var datos := {
		"id": _prox_id, "item": str(_item.get("clave", _item.get("id", ""))),
		"puntos": _serializar_puntos(pts2d), "largo": float(res.get("largo", 0.0)),
		"modulos": int(res.get("modulos", 0)), "estilo": int(_item.estilo),
		"opciones": _serializar_opciones(_opciones_actuales()),
		"aberturas": res.get("aberturas", []), "accesos": [],
	}
	_prox_id += 1
	var nodo := _nodo_desde(datos, _malla_segura(g))
	_historial_deshacer.append({"accion": "crear", "datos": datos})
	_marcar_cambio()
	return datos


func _nodo_desde(datos: Dictionary, mesh: ArrayMesh = null) -> Node3D:
	var n := Node3D.new()
	n.name = "Cierre%04d" % int(datos.get("id", 0))
	n.set_meta("id", int(datos.get("id", 0)))
	var pts2: Array = []
	for v: Array in datos.get("puntos", []):
		pts2.append([float(v[0]), float(v[1])])
	n.set_meta("puntos2d", pts2)
	n.set_meta("datos", datos)
	var prep := _preparar_documento(datos)
	if mesh == null:
		var g := Geo.new()
		Cierres.trazar(g, prep.get("puntos", []), int(datos.get("estilo", 0)), prep.get("opciones", {}))
		mesh = _malla_segura(g)
	n.set_meta("colisiones", _colisiones_documento(datos, prep))
	var mi := MeshInstance3D.new()
	mi.name = "Malla"
	mi.mesh = mesh
	mi.material_override = _material
	n.add_child(mi)
	_grupo.add_child(n)
	_cierres.append(n)
	return n


func _colisiones_documento(datos: Dictionary, prep: Dictionary) -> Array:
	var estilo := int(datos.get("estilo", 0))
	var opciones: Dictionary = prep.get("opciones", {})
	var h := Cierres.altura_estilo(estilo, opciones)
	var out: Array = []
	var grosor_base := 0.34 if estilo in [Cierres.MURO_LADRILLO, Cierres.MURO_BAJO_REJA, Cierres.PANDERETA_PREFAB] else 0.22
	var grosor := float(opciones.get("grosor", grosor_base))
	for tramo: Dictionary in Cierres.planificar(prep.get("puntos", []), estilo, opciones):
		if tramo.tipo != "modulo":
			continue
		var a: Vector3 = tramo.a
		var b: Vector3 = tramo.b
		var centro := Vector2((a.x + b.x) * .5, (a.z + b.z) * .5)
		var eje := Vector2(b.x - a.x, b.z - a.z)
		var tam := Vector2(eje.length(), grosor)
		if tam.x < 0.05:
			continue
		eje = eje.normalized()
		var base := minf(a.y, b.y)
		if opciones.get("apoyo", false):
			base = minf(base, _altura(centro.x, centro.y))
		out.append({"centro": centro, "eje": eje, "mitad": tam * 0.5, "base": base,
			"tam": tam, "dir": eje, "giro": atan2(eje.x, eje.y),
			"alto": maxf(a.y, b.y) - base + h + 0.2, "tipo": "cierre"})
	return out


func _serializar_puntos(pts: Array) -> Array:
	var out: Array = []
	for p: Vector2 in pts:
		out.append([p.x, p.y])
	return out


func _malla_segura(g: Geo) -> ArrayMesh:
	return g.malla() if not g.puntos.is_empty() else ArrayMesh.new()


func _puntos_desde(datos: Dictionary) -> Array:
	var out: Array = []
	for v: Array in datos.get("puntos", []):
		out.append(Vector2(float(v[0]), float(v[1])))
	return out


func _puntos3d(datos: Dictionary) -> Array:
	return _preparar_documento(datos).get("puntos", [])


func _preparar_documento(datos: Dictionary) -> Dictionary:
	var opciones := _opciones_desde(datos)
	if opciones.has("modulo"):
		opciones.modulo = maxf(0.12, float(opciones.modulo))
	return Terreno.preparar(_puntos_desde(datos), int(datos.get("estilo", 0)), opciones, _altura_fn())


func _serializar_opciones(ops: Dictionary) -> Dictionary:
	var out := {}
	for k: String in ops:
		var v: Variant = ops[k]
		if v is Callable:
			continue
		elif v is Color:
			out[k] = {"$color": v.to_html(true)}
		elif v is Dictionary:
			out[k] = _serializar_opciones(v)
		elif v is Array:
			var arr: Array = []
			for x: Variant in v:
				arr.append({"$color": x.to_html(true)} if x is Color else x)
			out[k] = arr
		else:
			out[k] = v
	return out


func _opciones_desde(datos: Dictionary) -> Dictionary:
	var ops: Dictionary = datos.get("opciones", {})
	return _des_opciones(ops)


func _des_opciones(v: Dictionary) -> Dictionary:
	var out := {}
	for k: String in v:
		var x: Variant = v[k]
		if x is Dictionary and x.has("$color"):
			out[k] = Color.html(str(x["$color"]))
		elif x is Dictionary:
			out[k] = _des_opciones(x)
		elif x is Array:
			var arr: Array = []
			for y: Variant in x:
				arr.append(Color.html(str(y["$color"])) if y is Dictionary and y.has("$color") else y)
			out[k] = arr
		else:
			out[k] = x
	return out


func _id_de(n) -> int:
	# Variant: admite referencias a nodos ya liberados sin error de tipo.
	if n == null or not is_instance_valid(n):
		return 0
	return int(n.get_meta("id", 0))


func _exportar_nodo(n: Node3D) -> Dictionary:
	var d: Dictionary = n.get_meta("datos", {})
	var out := d.duplicate(true)
	# Puertas asociadas a este cierre (viven en _puertas con meta cierre_id).
	var accs: Array = []
	var id := _id_de(n)
	for p: Node3D in _puertas:
		if is_instance_valid(p) and int(p.get_meta("cierre_id", 0)) == id \
				and p.has_method("exportar"):
			accs.append(p.exportar())
	# Normalizar opciones a la forma serializable (Color -> {"$color": html}).
	# Sin esto, JSON.stringify convierte Color a "(r, g, b, a)" y la carga
	# posterior entrega Strings donde el motor espera Color.
	out["opciones"] = _serializar_opciones(_opciones_desde({"opciones": d.get("opciones", {})}))
	out.erase("aberturas") # Se regeneran desde las opciones, que contienen distancias y anchos.
	out["accesos"] = accs
	return out


func _importar_cierre(c: Dictionary) -> void:
	var datos := {
		"id": int(c.get("id", _prox_id)), "item": str(c.get("item", "")),
		"puntos": c.get("puntos", []), "largo": float(c.get("largo", 0.0)),
		"modulos": int(c.get("modulos", 0)), "estilo": int(c.get("estilo", 0)),
		"opciones": _opciones_desde(c), "parcela": c.get("parcela", ""),
		"accesos": c.get("accesos", []),
	}
	_prox_id = maxi(_prox_id, int(datos.id) + 1)
	_nodo_desde(datos)
	for a: Variant in datos.get("accesos", []):
		if a is Dictionary:
			_crear_puerta(a, int(datos.id))


func _borrar_nodo(n: Node3D) -> void:
	if not is_instance_valid(n):
		return
	var id := _id_de(n)
	# Puertas asociadas a este cierre.
	for p: Node3D in _puertas.duplicate():
		if is_instance_valid(p) and int(p.get_meta("cierre_id", 0)) == id:
			_puertas.erase(p)
			_puertas_en_movimiento.erase(p)
			p.hide()
			p.queue_free()
	_cierres.erase(n)
	n.hide()
	n.queue_free()


func _borrar_todo() -> void:
	for n: Node3D in _cierres.duplicate():
		_borrar_nodo(n)
	for p: Node3D in _puertas.duplicate():
		if is_instance_valid(p):
			_puertas.erase(p)
			p.hide()
			p.queue_free()
	_puertas_en_movimiento.clear()
	_seleccion = null


func _aplicar_op(op: Dictionary, deshacer: bool) -> void:
	# Recordar a qué cierre apuntaban selección/edición por si el nodo se
	# libera y se reconstruye con el mismo id.
	var sel_id := _id_de(_seleccion)
	var edit_id := _id_de(_nodo_editando)
	match str(op.get("accion", "")):
		"crear":
			if deshacer:
				for n: Node3D in _cierres.duplicate():
					if _id_de(n) == int(op.datos.get("id", 0)):
						_borrar_nodo(n)
						break
			else:
				_importar_cierre(op.datos)
		"eliminar":
			if deshacer:
				_importar_cierre(op.datos)
			else:
				for n: Node3D in _cierres.duplicate():
					if _id_de(n) == int(op.datos.get("id", 0)):
						_borrar_nodo(n)
						break
		"acceso":
			if deshacer:
				for p: Node3D in _puertas.duplicate():
					if not is_instance_valid(p):
						continue
					var acceso: Dictionary = p.exportar()
					if acceso.a == op.datos.a and acceso.b == op.datos.b:
						_puertas.erase(p)
						_puertas_en_movimiento.erase(p)
						p.hide()
						p.queue_free()
						break
			else:
				_crear_puerta(op.datos)
		"reemplazar":
			# {"id", "antes", "despues"}: deshacer restaura "antes", rehacer "despues".
			var objetivo: Dictionary = op.despues if not deshacer else op.antes
			for n: Node3D in _cierres.duplicate():
				if _id_de(n) == int(op.get("id", 0)):
					_borrar_nodo(n)
					break
			_importar_cierre(objetivo)
	# Reasignar selección/edición si su nodo fue liberado por la operación.
	if _seleccion == null or not is_instance_valid(_seleccion):
		_seleccion = _buscar_nodo(sel_id)
	if _nodo_editando == null or not is_instance_valid(_nodo_editando):
		_nodo_editando = _buscar_nodo(edit_id)
		_vertice_sel = clampi(_vertice_sel, -1, _puntos_de(_nodo_editando).size() - 1) if _nodo_editando else -1
	_actualizar_marca_seleccion()


func _reemplazar_nodo(n: Node3D, datos_nuevos: Dictionary) -> void:
	var antes := _exportar_nodo(n)
	var id := _id_de(n)
	_historial_deshacer.append({"accion": "reemplazar", "id": id, "antes": antes, "despues": datos_nuevos})
	_historial_rehacer.clear()
	var era_seleccion := (_seleccion == n)
	var era_editando := (_nodo_editando == n)
	var vi := _vertice_sel
	_borrar_nodo(n)
	_importar_cierre(datos_nuevos)
	# Reasignar referencias al nodo reconstruido (mismo id).
	var nuevo := _buscar_nodo(id)
	if era_seleccion and nuevo:
		_seleccion = nuevo
		_actualizar_marca_seleccion()
	if era_editando:
		_nodo_editando = nuevo
		_vertice_sel = clampi(vi, -1, _puntos_de(nuevo).size() - 1) if nuevo else -1
	_marcar_cambio()


func mover_seleccion(delta: Vector2) -> void:
	if _seleccion == null or not is_instance_valid(_seleccion):
		return
	var d := _exportar_nodo(_seleccion)
	var pts: Array = []
	for v: Array in d.get("puntos", []):
		pts.append([float(v[0]) + delta.x, float(v[1]) + delta.y])
	d["puntos"] = pts
	_reemplazar_nodo(_seleccion, d)


func _buscar_nodo(id: int) -> Node3D:
	for n: Node3D in _cierres:
		if _id_de(n) == id:
			return n
	return null


func _rotar_seleccion(grados: float) -> void:
	var n := _seleccion
	if n == null:
		return
	var d := _exportar_nodo(n)
	var pts: Array = d.get("puntos", [])
	var c := Vector2.ZERO
	for v: Array in pts:
		c += Vector2(float(v[0]), float(v[1]))
	c /= maxf(1.0, pts.size())
	var ang := deg_to_rad(grados)
	var ca := cos(ang)
	var sa := sin(ang)
	for v: Array in pts:
		var rel := Vector2(float(v[0]), float(v[1])) - c
		v[0] = c.x + rel.x * ca - rel.y * sa
		v[1] = c.y + rel.x * sa + rel.y * ca
	_reemplazar_nodo(n, d)


# ---------------------------------------------------------------------------
# Accesos (puertas y portones).
# ---------------------------------------------------------------------------

func _colocar_acceso(pos: Vector2) -> bool:
	if _item.is_empty() or not Catalogo.es_acceso(_item):
		return false
	var cerca := _cierre_cerca(pos, 1.2)
	var acceso: Dictionary = _item.get("acceso", {})
	var tipo := str(acceso.get("tipo", "peatonal"))
	var ancho := float(acceso.get("ancho", 1.0))
	var alto := 2.0 if tipo.begins_with("porton") or tipo == "vehicular" else 1.9
	if cerca:
		return _insertar_abertura(cerca, pos, ancho, tipo, alto)
	_aviso = "Sin cierre cercano: la puerta queda exenta."
	var x0 := pos.x - ancho * 0.5
	var x1 := pos.x + ancho * 0.5
	var datos := _datos_puerta(Vector3(x0, _altura(x0, pos.y), pos.y),
		Vector3(x1, _altura(x1, pos.y), pos.y), tipo, ancho, alto)
	_crear_puerta(datos)
	_historial_deshacer.append({"accion": "acceso", "datos": datos})
	_historial_rehacer.clear()
	_marcar_cambio()
	construccion_confirmada.emit({"acceso": datos})
	estado_cambiado.emit()
	return true


func _datos_puerta(a: Vector3, b: Vector3, tipo: String, ancho: float, alto: float) -> Dictionary:
	return {"tipo": tipo, "a": [a.x, a.y, a.z], "b": [b.x, b.y, b.z],
		"ancho": ancho, "alto": alto, "abierta": false}


## La abertura y la puerta se registran en una única operación de historial.
func _insertar_abertura(n: Node3D, pos: Vector2, ancho: float, tipo: String, alto: float) -> bool:
	var d := _exportar_nodo(n)
	var puntos: Array[Vector3] = []
	puntos.assign(_puntos3d(d))
	var mejor := INF
	var dist_mejor := 0.0
	var acumulada := 0.0
	for i in puntos.size() - 1:
		var a := Vector2(puntos[i].x, puntos[i].z)
		var b := Vector2(puntos[i + 1].x, puntos[i + 1].z)
		var ab := b - a
		var l := puntos[i].distance_to(puntos[i + 1])
		var t := clampf((pos - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
		var dist := pos.distance_to(a + ab * t)
		if dist < mejor:
			mejor = dist
			dist_mejor = acumulada + l * t
		acumulada += l
	if mejor > 1.2 or acumulada < ancho:
		mensaje_estado.emit("El tramo es demasiado corto para este acceso.", "aviso")
		return false
	var inicio := clampf(dist_mejor - ancho * .5, 0.0, acumulada - ancho)
	var fin := inicio + ancho
	var a3 := Cierres.punto_en_distancia(puntos, inicio)
	var b3 := Cierres.punto_en_distancia(puntos, fin)
	if a3.distance_to(b3) < ancho * 0.9:
		mensaje_estado.emit("El acceso necesita un tramo recto.", "aviso")
		return false
	var ops := _opciones_desde(d)
	var abs_: Array = ops.get("aberturas", [])
	for abertura: Dictionary in abs_:
		var desde := float(abertura.get("dist", 0.0))
		if inicio < desde + float(abertura.get("ancho", 1.0)) and fin > desde:
			mensaje_estado.emit("Ya existe un acceso en ese tramo.", "aviso")
			return false
	abs_.append({"dist": inicio, "ancho": ancho, "tipo": tipo, "hojas": false})
	ops["aberturas"] = abs_
	ops["hojas"] = false
	d["opciones"] = _serializar_opciones(ops)
	var datos := _datos_puerta(a3, b3, tipo, ancho, alto)
	d.accesos.append(datos)
	_reemplazar_nodo(n, d)
	construccion_confirmada.emit({"id": int(d.id), "acceso": datos})
	estado_cambiado.emit()
	return true


func _crear_puerta(datos: Dictionary, cierre_id := 0) -> Node3D:
	var p := Puerta.desde(datos, _material)
	_grupo.add_child(p)
	_puertas.append(p)
	p.set_meta("cierre_id", cierre_id)
	p.estado_cambiado.connect(_al_alternar_puerta.bind(p))
	if p.abierta:
		_puertas_en_movimiento[p] = p.colision() != null
	return p


func _al_alternar_puerta(_abierta: bool, puerta: Node3D) -> void:
	_puertas_en_movimiento[puerta] = puerta.colision() != null
	partida_cambiada.emit()


func _cierre_cerca(pos: Vector2, radio: float) -> Node3D:
	var mejor: Node3D = null
	var mejor_d := radio
	for n: Node3D in _cierres:
		var d := _distancia_polilinea(pos, _puntos_de(n))
		if d < mejor_d:
			mejor_d = d
			mejor = n
	return mejor


## Parcela mÃ¡s cercana al punto (proveedor_parcelas del contexto, B5).
func _parcela_cercana(pos: Vector2) -> Dictionary:
	var prov: Variant = _ctx.get("proveedor_parcelas")
	if not (prov is Callable and prov.is_valid()):
		return {}
	var mejor := {}
	var mejor_d := 6.0
	for p: Variant in prov.call():
		if not (p is Dictionary):
			continue
		var c: Vector2 = p.get("p", Vector2.INF)
		var tam: Vector2 = p.get("tam", Vector2.ZERO)
		if not c.is_finite() or tam.x <= 0.0 or tam.y <= 0.0:
			continue
		var giro := float(p.get("giro", 0.0))
		var rel := pos - c
		var ca := cos(-giro)
		var sa := sin(-giro)
		var local := Vector2(rel.x * ca - rel.y * sa, rel.x * sa + rel.y * ca)
		var d := maxf(absf(local.x) - tam.x * .5, absf(local.y) - tam.y * .5)
		if d <= 0.0:
			return p
		if d < mejor_d:
			mejor_d = d
			mejor = p
	return mejor


## Â¿El tramo estÃ¡ libre de cierres propios y de cierres declarados por el
## proveedor de parcelas/ajustes en un radio de 0.7 m?
func _tramo_libre(a: Vector2, b: Vector2) -> bool:
	var medio := (a + b) * .5
	for n: Node3D in _cierres:
		if _distancia_polilinea(medio, _puntos_de(n)) < 0.7:
			return false
	var prov: Variant = _ctx.get("proveedor_cierres")
	if prov is Callable and prov.is_valid():
		for pts: Variant in prov.call():
			if pts is Array and pts.size() >= 2:
				for i in pts.size() - 1:
					var pa: Vector2 = pts[i] if pts[i] is Vector2 else Vector2(float(pts[i][0]), float(pts[i][1]))
					var pb: Vector2 = pts[i + 1] if pts[i + 1] is Vector2 else Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
					if _dist_segmento(medio, pa, pb) < 0.7:
						return false
	return true


# ---------------------------------------------------------------------------
# Diagnóstico temporal (tecla ` o ctx["diagnostico"]).
# ---------------------------------------------------------------------------

func _crear_diag() -> void:
	if is_instance_valid(_diag):
		return
	var padre: Node = _ctx.get("interfaz")
	if padre == null:
		var j: Variant = _ctx.get("juego")
		padre = j.interfaz if j else get_tree().root
	_diag = Label.new()
	_diag.name = "DiagCierres02E"
	_diag.add_theme_font_size_override("font_size", 12)
	_diag.add_theme_color_override("font_color", Color("ffe28a"))
	_diag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_diag.add_theme_constant_override("shadow_offset_x", 1)
	_diag.add_theme_constant_override("shadow_offset_y", 1)
	_diag.autowrap_mode = TextServer.AUTOWRAP_OFF
	if is_instance_valid(padre):
		padre.add_child(_diag)
		_diag.position = Vector2(12, 12)
	_diag.text = "diag"


func _process(_dt: float) -> void:
	if _diagnostico and is_instance_valid(_diag):
		_diag.text = _diag_texto()
	var cambiaron := false
	for puerta: Variant in _puertas_en_movimiento.keys():
		var bloquea: bool = puerta.colision() != null
		if bloquea != bool(_puertas_en_movimiento[puerta]):
			cambiaron = true
			_puertas_en_movimiento[puerta] = bloquea
		if bloquea != bool(puerta.abierta):
			_puertas_en_movimiento.erase(puerta)
	if cambiaron:
		colisiones_cambiadas.emit()


func _diag_texto() -> String:
	var pos2 := _pos_mouse_actual()
	var pos3 := punto_mouse(pos2)
	var item := str(_item.get("clave", "-")) if not _item.is_empty() else "-"
	var proy := "propio"
	var pr: Variant = _ctx.get("proyectar_cursor")
	if pr is Callable and pr.is_valid():
		proy = "externo"
	return "Cierres02E · activo=%s modo=%s item=%s\nmouse2d=%s mundo=%s proy=%s\npts=%d trazando=%s sel=%d vert=%d conf=%d\nultimo=%s" % [
		str(_activo), _modo_trazado, item,
		str(pos2), str(pos3), proy,
		_puntos.size(), str(_trazando), _id_de(_seleccion), _vertice_sel,
		_historial_deshacer.size() + _historial_rehacer.size(),
		_aviso if not _aviso.is_empty() else "ok"]


func _pos_mouse_actual() -> Vector2:
	var vp := get_viewport()
	return vp.get_mouse_position() if vp else Vector2.ZERO


func info() -> Dictionary:
	return {"activo": _activo, "item": str(_item.get("clave", "")), "modo": _modo_trazado,
		"modo_terreno": str(_opciones_actuales().get("modo", "")),
		"trazando": _trazando, "puntos": _puntos.size(), "seleccion": _id_de(_seleccion),
		"vertice": _vertice_sel, "cierres": _cierres.size(), "puertas": _puertas.size(),
		"reporte": _ultimo_reporte, "aviso": _aviso,
		"deshacer": _historial_deshacer.size(), "rehacer": _historial_rehacer.size()}
