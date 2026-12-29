extends Node
## Escena de integración 02E-B: constructor interactivo de cierres.
##
## Instancia la escena rural real y activa el controlador en tiempo de
## ejecución, sin modificar scenes/main ni la persistencia central.
##
## Uso:
##   - Tecla F9 (o `-- --cierres` al lanzar): alterna el constructor.
##   - Dentro del constructor: clic izquierdo traza, Enter/doble clic
##     confirma, Esc cancela, Suprimir elimina la selección, Ctrl+Z/Y
##     deshace/rehace, R rota, V alterna el ajuste a cuadrícula.
##
## Contexto entregado al controlador (contrato B8):
##   juego, mundo, camara, terreno (Comarca), interfaz, material,
##   proveedor_parcelas, proveedor_obstaculos, proveedor_cierres.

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
	}
	if "--cierres" in OS.get_cmdline_user_args():
		activar()


func _material_juego() -> Material:
	var ed: Variant = juego.get("editor")
	if ed and ed.get("fabrica"):
		return ed.fabrica.material
	return null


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
