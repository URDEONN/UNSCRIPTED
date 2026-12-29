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
var _panel: Control
var _material: Material
var _mat_fantasma: StandardMaterial3D

var _item: Dictionary = {}
var _override: Dictionary = {}       ## modo/ajuste impuestos sobre el elemento
var _modo_trazado := TRAZ_POLILINEA
var _puntos: Array[Vector2] = []       ## borrador de trazado (XZ mundo)
var _cursor := Vector2.INF             ## punto bajo el ratÃ³n
var _trazando := false
var _es_doblectick := false
var _rect_ini := Vector2.INF
var _arrastrando_linea := false

var _cierres: Array[Node3D] = []       ## nodos confirmados
var _puertas: Array[Node3D] = []
var _seleccion: Node3D = null
var _historial_deshacer: Array = []
var _historial_rehacer: Array = []
var _prox_id := 1
var _ultimo_reporte: Dictionary = {}
var _aviso := ""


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


# ---------------------------------------------------------------------------
# Contrato de integraciÃ³n (B8).
# ---------------------------------------------------------------------------

func activar(contexto: Dictionary) -> void:
	if _activo:
		return
	_ctx = contexto.duplicate()
	var mundo: Node = _ctx.get("mundo")
	if mundo == null:
		var juego: Node = _ctx.get("juego")
		mundo = juego.mundo if juego else get_tree().root
	if is_instance_valid(mundo) and not _grupo.is_inside_tree():
		mundo.add_child(_grupo)
	_material = _ctx.get("material")
	if _material == null and _ctx.get("juego"):
		var ed: Variant = _ctx.juego.get("editor")
		if ed and ed.get("fabrica"):
			_material = ed.fabrica.material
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
	_activo = true
	estado_cambiado.emit()


func desactivar() -> void:
	if not _activo:
		return
	_activo = false
	_trazando = false
	_puntos.clear()
	if is_instance_valid(_panel):
		_panel.queue_free()
		_panel = null
	if is_instance_valid(_fantasma):
		_fantasma.visible = false
	if is_instance_valid(_nivel_mesh):
		_nivel_mesh.visible = false
	_cerrar_trazado()
	estado_cambiado.emit()


func esta_activo() -> bool:
	return _activo


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n: Node in _grupo.get_children():
			if n != _fantasma and n != _nivel_mesh:
				n.queue_free()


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
		_modo_trazado = TRAZ_POLILINEA
	_aviso = "Elemente: " + str(_item.nombre)
	_actualizar_fantasma()
	estado_cambiado.emit()


func modo_trazado() -> String:
	return _modo_trazado


func fijar_modo_trazado(m: String) -> void:
	_modo_trazado = m
	_puntos.clear()
	_trazando = false
	_actualizar_fantasma()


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
	estado_cambiado.emit()


func rehacer() -> void:
	if _historial_rehacer.is_empty():
		return
	var op: Dictionary = _historial_rehacer.pop_back()
	_aplicar_op(op, false)
	_historial_deshacer.append(op)
	estado_cambiado.emit()


func cancelar() -> void:
	if _trazando or not _puntos.is_empty():
		_trazando = false
		_puntos.clear()
		_cerrar_trazado()
		cancelacion_solicitada.emit()
	elif _seleccion:
		_seleccion = null
		seleccion_cambiada.emit({})


func eliminar_seleccion() -> bool:
	if _seleccion == null or not is_instance_valid(_seleccion):
		return false
	var op := {"accion": "eliminar", "datos": _exportar_nodo(_seleccion)}
	_historial_deshacer.append(op)
	_historial_rehacer.clear()
	_borrar_nodo(_seleccion)
	_seleccion = null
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
		if is_instance_valid(p):
			pu.append(p.exportar())
	return {"version": VERSION, "id": "cierres_02e", "seleccion": _id_de(_seleccion),
		"cierres": lista, "accesos": pu, "item": str(_item.get("clave", "")),
		"modo_trazado": _modo_trazado}


func importar_estado(datos: Dictionary) -> void:
	if int(datos.get("version", 0)) != VERSION:
		push_warning("cierres_02e: versiÃ³n de datos no compatible")
		return
	_borrar_todo()
	_historial_deshacer.clear()
	_historial_rehacer.clear()
	var lista: Array = datos.get("cierres", [])
	for c: Variant in lista:
		if c is Dictionary:
			_importar_cierre(c)
	for a: Variant in datos.get("accesos", []):
		if a is Dictionary:
			_crear_puerta(a)
	var sel := int(datos.get("seleccion", 0))
	for n: Node3D in _cierres:
		if _id_de(n) == sel:
			_seleccion = n
			break
	seleccion_cambiada.emit({"id": sel} if sel else {})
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
			out.append_array(_colisiones_de(n))
	for p: Node3D in _puertas:
		if is_instance_valid(p) and p.has_method("colision"):
			var c: Variant = p.colision()
			if c != null:
				out.append(c)
	return out


# ---------------------------------------------------------------------------
# Terreno y ratÃ³n.
# ---------------------------------------------------------------------------

func _altura(x: float, z: float) -> float:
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
	var cam: Camera3D = _ctx.get("camara")
	if cam == null:
		return Vector2.INF
	var rect := _lienzo_rect()
	if not rect.has_point(pos):
		return Vector2.INF
	var mundo_size := Vector2(512, 512)
	var juego: Node = _ctx.get("juego")
	if juego and juego.get("mundo") is SubViewport:
		mundo_size = Vector2(juego.mundo.size)
	var uv := (pos - rect.position) / rect.size * mundo_size
	var a := cam.project_ray_origin(uv)
	var r := cam.project_ray_normal(uv)
	if absf(r.y) < 0.001:
		return Vector2.INF
	var p := a
	for i in 8:
		p = a + r * ((_altura(p.x, p.z) - a.y) / r.y)
	return Vector2(p.x, p.z)


# ---------------------------------------------------------------------------
# Entrada.
# ---------------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if not _activo:
		return
	# La UI del panel consume sus propios eventos.
	if _panel and is_instance_valid(_panel) and _panel.get_global_rect().has_point(_pos_evento(e)):
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if _tecla(e):
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if _raton(e):
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		if _movimiento(e):
			get_viewport().set_input_as_handled()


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
			cancelar()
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
		KEY_DELETE:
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
			# R rota elementos de acceso colocados (no durante trazado).
			if not _trazando and _seleccion:
				_rotar_seleccion(15.0 if e.shift_pressed else -15.0)
				return true
		KEY_V:
			# Alternar modo de ajuste automÃ¡tico (snap a grid de 1 m).
			fijar_opcion("ajuste", not bool(_opciones_actuales().get("ajuste", true)))
			return true
	return false


func _raton(e: InputEventMouseButton) -> bool:
	var pos := punto_mouse(e.position)
	match e.button_index:
		MOUSE_BUTTON_LEFT:
			if not e.pressed:
				if _arrastrando_linea and _modo_trazado == TRAZ_LINEA and _trazando:
					_arrastrando_linea = false
					# Soltar confirma el tramo si hubo arrastre real.
					if _puntos.size() == 1 and _cursor.is_finite() and _cursor.distance_to(_puntos[0]) > 0.3:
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
			if _modo_trazado == TRAZ_SELECCION or (not _trazando and _modo_trazado not in [TRAZ_LINEA, TRAZ_PUERTA, TRAZ_PORTON]):
				return _clic_seleccion(pos)
			return _clic_trazado(pos)
		MOUSE_BUTTON_RIGHT:
			if e.pressed:
				if _trazando and not _puntos.is_empty():
					_puntos.pop_back()
					_actualizar_fantasma()
					return true
				cancelar()
				return true
			return false
	return false


func _movimiento(e: InputEventMouseMotion) -> bool:
	if not _trazando:
		return false
	_cursor = punto_mouse(e.position)
	if _arrastrando_linea and _modo_trazado == TRAZ_LINEA and _puntos.size() == 1 and _cursor.is_finite():
		_actualizar_fantasma()
		return true
	_actualizar_fantasma()
	return true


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
				_puntos = [Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(maxf(a.x, b.x), minf(a.y, b.y)),
					Vector2(maxf(a.x, b.x), maxf(a.y, b.y)), Vector2(minf(a.x, b.x), maxf(a.y, b.y))]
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
		return false
	var mejor: Node3D = null
	var mejor_d := 1.4
	for n: Node3D in _cierres:
		var d := _distancia_polilinea(pos, _puntos_de(n))
		if d < mejor_d:
			mejor_d = d
			mejor = n
	if mejor:
		_seleccion = mejor
		seleccion_cambiada.emit(_exportar_nodo(mejor))
		return true
	_seleccion = null
	seleccion_cambiada.emit({})
	return false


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
	_actualizar_fantasma()


# ---------------------------------------------------------------------------
# GeometrÃ­a: previsualizaciÃ³n y construcciÃ³n.
# ---------------------------------------------------------------------------

func _puntos_borrador() -> Array:
	var out: Array = _puntos.duplicate()
	if _cursor.is_finite():
		if _modo_trazado == TRAZ_LINEA and _puntos.size() == 1:
			out.append(_cursor)
		elif _modo_trazado in [TRAZ_POLILINEA, TRAZ_PERIMETRO, TRAZ_CURVA] and _trazando:
			out.append(_cursor)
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
		var obst: Array = prov.call()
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
		return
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
	if mesh == null:
		var prep := _preparar(_puntos_desde(datos))
		var g := Geo.new()
		Cierres.trazar(g, prep.get("puntos", []), int(datos.get("estilo", 0)), prep.get("opciones", {}))
		mesh = _malla_segura(g)
	var mi := MeshInstance3D.new()
	mi.name = "Malla"
	mi.mesh = mesh
	mi.material_override = _material
	n.add_child(mi)
	_grupo.add_child(n)
	_cierres.append(n)
	return n


func _colisiones_de(n: Node3D) -> Array:
	var datos: Dictionary = n.get_meta("datos", {})
	var pts3 := _puntos3d(datos)
	var estilo := int(datos.get("estilo", 0))
	var h := Cierres.altura_estilo(estilo, {})
	var out: Array = []
	var grosor := 0.34 if estilo in [Cierres.MURO_LADRILLO, Cierres.MURO_BAJO_REJA, Cierres.PANDERETA_PREFAB] else 0.22
	for i in pts3.size() - 1:
		var a: Vector3 = pts3[i]
		var b: Vector3 = pts3[i + 1]
		var l := Vector2(a.x - b.x, a.z - b.z).length()
		if l < 0.3:
			continue
		var c := Vector2((a.x + b.x) * .5, (a.z + b.z) * .5)
		var dir := Vector2(b.x - a.x, b.z - a.z).normalized()
		# Caja alineada al segmento: tam.x = largo, tam.y = grosor.
		out.append({"centro": c, "tam": Vector2(l, grosor), "dir": dir,
			"giro": atan2(dir.x, dir.y), "alto": h + 0.2, "tipo": "cierre"})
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
	var pts2 := _puntos_desde(datos)
	var prep := _preparar(pts2)
	return prep.get("puntos", [])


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


func _id_de(n: Node3D) -> int:
	return int(n.get_meta("id", 0)) if n else 0


func _exportar_nodo(n: Node3D) -> Dictionary:
	var d: Dictionary = n.get_meta("datos", {})
	var out := d.duplicate(true)
	# Puertas hijas del cierre.
	var accs: Array = []
	for c: Node in n.get_children():
		if c is Node3D and c.has_method("exportar") and c != n.get_child(0):
			accs.append(c.exportar())
	out["accesos"] = accs
	return out


func _importar_cierre(c: Dictionary) -> void:
	var datos := {
		"id": int(c.get("id", _prox_id)), "item": str(c.get("item", "")),
		"puntos": c.get("puntos", []), "largo": float(c.get("largo", 0.0)),
		"modulos": int(c.get("modulos", 0)), "estilo": int(c.get("estilo", 0)),
		"opciones": _opciones_desde(c), "aberturas": c.get("aberturas", []),
		"accesos": c.get("accesos", []),
	}
	_prox_id = maxi(_prox_id, int(datos.id) + 1)
	var prep := _preparar(_puntos_desde(datos))
	var ops: Dictionary = (prep.get("opciones", {}) as Dictionary).merged(_opciones_desde(datos), true)
	var g := Geo.new()
	Cierres.trazar(g, prep.get("puntos", []), int(datos.estilo), ops)
	var nodo := _nodo_desde(datos, _malla_segura(g))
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
			p.queue_free()
	_cierres.erase(n)
	n.queue_free()


func _borrar_todo() -> void:
	for n: Node3D in _cierres.duplicate():
		_borrar_nodo(n)
	for p: Node3D in _puertas.duplicate():
		if is_instance_valid(p):
			_puertas.erase(p)
			p.queue_free()
	_seleccion = null


func _aplicar_op(op: Dictionary, deshacer: bool) -> void:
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
				# Eliminar la puerta cuyo export coincide.
				for p: Node3D in _puertas.duplicate():
					if is_instance_valid(p) and p.exportar() == op.datos:
						_puertas.erase(p)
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


func _reemplazar_nodo(n: Node3D, datos_nuevos: Dictionary) -> void:
	var antes := _exportar_nodo(n)
	var id := _id_de(n)
	_historial_deshacer.append({"accion": "reemplazar", "id": id, "antes": antes, "despues": datos_nuevos})
	_historial_rehacer.clear()
	_borrar_nodo(n)
	_importar_cierre(datos_nuevos)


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
	# Buscar el cierre mÃ¡s cercano para definir el ancho/orientaciÃ³n.
	var cerca := _cierre_cerca(pos, 2.2)
	var acceso: Dictionary = _item.get("acceso", {})
	var tipo := str(acceso.get("tipo", "peatonal"))
	var ancho := float(acceso.get("ancho", 1.0))
	var dir := Vector2.RIGHT
	if cerca:
		var pts := _puntos_de(cerca)
		var mejor := INF
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var d := _dist_segmento(pos, a, b)
			if d < mejor:
				mejor = d
				var ab := b - a
				dir = ab.normalized() if ab.length() > 0.01 else dir
	var a3 := Vector3(pos.x - dir.x * ancho * .5, _altura(pos.x - dir.x * ancho * .5, pos.y - dir.y * ancho * .5), pos.y - dir.y * ancho * .5)
	var b3 := Vector3(pos.x + dir.x * ancho * .5, _altura(pos.x + dir.x * ancho * .5, pos.y + dir.y * ancho * .5), pos.y + dir.y * ancho * .5)
	var datos := {"tipo": tipo, "a": [a3.x, a3.y, a3.z], "b": [b3.x, b3.y, b3.z],
		"ancho": ancho, "alto": 2.0 if tipo.begins_with("porton") or tipo == "vehicular" else 1.9,
		"abierta": false}
	var cierre_id := 0
	if cerca:
		# La abertura reemplaza la geometrÃ­a del tramo (B6).
		if _insertar_abertura(cerca, pos, ancho, tipo):
			cierre_id = _id_de(cerca)
	else:
		_aviso = "Sin cierre cercano: la puerta queda exenta."
	var p := Puerta.desde(datos, _material)
	_grupo.add_child(p)
	_puertas.append(p)
	p.set_meta("cierre_id", cierre_id)
	_historial_deshacer.append({"accion": "acceso", "datos": datos})
	_historial_rehacer.clear()
	construccion_confirmada.emit({"acceso": datos})
	estado_cambiado.emit()
	return true


## Inserta una abertura en un cierre existente: reconstruye su geometrÃ­a con
## el vano declarado en las opciones y registra la operaciÃ³n en el historial.
func _insertar_abertura(n: Node3D, pos: Vector2, ancho: float, tipo: String) -> bool:
	var d := _exportar_nodo(n)
	var pts := _puntos_desde(d)
	if pts.size() < 2:
		return false
	var mejor := INF
	var dist_mejor := 0.0
	var acumulada := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var l := ab.length()
		var t := clampf((pos - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
		var dist := pos.distance_to(a + ab * t)
		if dist < mejor:
			mejor = dist
			dist_mejor = acumulada + l * t
		acumulada += l
	if mejor > 1.2:
		return false
	var ops := _opciones_desde(d)
	var abs_: Array = ops.get("aberturas", [])
	abs_.append({"dist": maxf(0.0, dist_mejor - ancho * .5), "ancho": ancho,
		"tipo": tipo, "hojas": false})
	ops["aberturas"] = abs_
	d["opciones"] = _serializar_opciones(ops)
	_reemplazar_nodo(n, d)
	return true


func _crear_puerta(datos: Dictionary, cierre_id := 0) -> Node3D:
	var p := Puerta.desde(datos, _material)
	_grupo.add_child(p)
	_puertas.append(p)
	p.set_meta("cierre_id", cierre_id)
	return p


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


func info() -> Dictionary:
	return {"activo": _activo, "item": str(_item.get("clave", "")), "modo": _modo_trazado,
		"trazando": _trazando, "puntos": _puntos.size(), "seleccion": _id_de(_seleccion),
		"cierres": _cierres.size(), "puertas": _puertas.size(),
		"reporte": _ultimo_reporte, "aviso": _aviso,
		"deshacer": _historial_deshacer.size(), "rehacer": _historial_rehacer.size()}
