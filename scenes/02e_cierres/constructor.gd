extends Node
## Escena de integración 02E-B/02E.1-B: constructor interactivo de cierres.
##
## Instancia la escena rural real y activa el controlador en tiempo de
## ejecución, sin modificar scenes/main ni la persistencia central.
##
## Uso:
##   - Tecla F9 (o `-- --cierres` al lanzar): alterna el constructor.
##   - `-- --cierres-diag`: activa el diagnóstico de entrada/proyección.
##   - Dentro del constructor: clic izquierdo traza, Enter/doble clic
##     confirma, Esc cancela, Suprimir elimina, Ctrl+Z/Y deshace/rehace,
##     R rota, V alterna el ajuste, ` (tilde) alterna el diagnóstico.
##
## Contexto entregado al controlador (contrato B8/B6):
##   juego, mundo, camara, terreno, interfaz, material,
##   proveedor_parcelas, proveedor_obstaculos, proveedor_cierres,
##   proyectar_cursor, altura_terreno, entrada_gestionada.

const CierresCtrl = preload("res://world/urbanismo/cierres/controlador.gd")

const TECLA := KEY_F9

var juego: Node
var ctrl: Node
var _contexto: Dictionary = {}


func _ready() -> void:
	juego = $Rural
	ctrl = CierresCtrl.new()
	ctrl.name = "ConstructorCierres02E"
	add_child(ctrl)
	_contexto = {
		"juego": juego,
		"mundo": juego.mundo,
		"camara": juego.camara,
		"terreno": juego.mapa,
		"interfaz": juego.interfaz,
		"material": _material_juego(),
		"proveedor_parcelas": _parcelas,
		"proveedor_obstaculos": _obstaculos,
		"proveedor_cierres": func() -> Array: return [],
		"proyectar_cursor": _proyectar_cursor,
		"altura_terreno": func(x: float, z: float) -> float:
			return float(juego.mapa.altura(x, z)) if juego and juego.get("mapa") else 0.0,
		"entrada_gestionada": false,
		"diagnostico": "--cierres-diag" in OS.get_cmdline_user_args(),
	}
	var args := OS.get_cmdline_user_args()
	if "--cierres" in args or "--catalogo" in args:
		activar()
		# Modo Catálogo del lanzador: resalta el panel de materiales.
		if "--catalogo" in args and ctrl.has_method("fijar_modo_trazado"):
			ctrl.fijar_modo_trazado("linea")


func _material_juego() -> Material:
	var ed: Variant = juego.get("editor")
	if ed and ed.get("fabrica"):
		return ed.fabrica.material
	return null


## Proyección compartida del cursor (contrato B6): recibe Vector2 en
## coordenadas de ventana y devuelve {valido, posicion, normal}.
func _proyectar_cursor(pos: Vector2) -> Dictionary:
	var rect: Rect2 = juego.lienzo.get_global_rect() if juego.get("lienzo") is Control else Rect2()
	if rect.size.x <= 0.0 or not rect.has_point(pos):
		return {"valido": false, "posicion": Vector3.INF, "normal": Vector3.UP}
	var uv := (pos - rect.position) / rect.size * Vector2(juego.mundo.size)
	var a: Vector3 = juego.camara.project_ray_origin(uv)
	var r: Vector3 = juego.camara.project_ray_normal(uv)
	if absf(r.y) < 0.001:
		return {"valido": false, "posicion": Vector3.INF, "normal": r}
	var p := a
	for i in 8:
		p = a + r * ((float(juego.mapa.altura(p.x, p.z)) - a.y) / r.y)
	return {"valido": true, "posicion": p, "normal": r}


## Parcelas/obras de la ciudad real (adaptador B5, sin tocar ciudad.gd).
func _parcelas() -> Array:
	var out: Array = []
	var ed: Variant = juego.get("editor")
	var ciudad: Variant = ed.ciudad if ed else null
	if ciudad == null:
		return out
	for o: Dictionary in ciudad.objetos.values():
		if str(o.get("clase", "")) in ["solar", "obra"]:
			out.append(o)
	return out


## Obstáculos para la validación de trazado (edificios y parcelas ocupadas).
func _obstaculos() -> Array:
	var out: Array = []
	var ed: Variant = juego.get("editor")
	var ciudad: Variant = ed.ciudad if ed else null
	if ciudad == null:
		return out
	for o: Dictionary in ciudad.objetos.values():
		if str(o.get("clase", "")) == "solar" or o.has("edificio"):
			out.append({"centro": o.get("p", Vector2.ZERO), "tam": o.get("tam", Vector2(4, 4)),
				"giro": float(o.get("giro", 0.0))})
	return out


func activar() -> void:
	if ctrl != null and ctrl.has_method("activar"):
		ctrl.activar(_contexto)


func desactivar() -> void:
	if ctrl != null and ctrl.has_method("desactivar"):
		ctrl.desactivar()


func esta_activo() -> bool:
	return ctrl != null and ctrl.has_method("esta_activo") and ctrl.esta_activo()


func _input(e: InputEvent) -> void:
	# F9 alterna el constructor. Solo se consume la tecla de alternancia.
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == TECLA \
			and not (get_viewport().gui_get_focus_owner() is LineEdit):
		if esta_activo():
			desactivar()
		else:
			activar()
		get_viewport().set_input_as_handled()
