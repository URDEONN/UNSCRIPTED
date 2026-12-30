extends RefCounted
## Compatibilidad para la barra urbana anterior. La partida sigue siendo dueña de las obras.
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")

signal estado_cambiado()
signal construccion_confirmada(datos: Dictionary)
signal seleccion_cambiada(datos: Dictionary)
signal cancelacion_solicitada()
signal mensaje_estado(texto: String, nivel: String)

var _editor: Control
var _activo := false


func _init(editor: Control) -> void:
	_editor = editor
	_editor.estado_herramienta_cambiado.connect(estado_cambiado.emit)


func activar(_contexto: Dictionary) -> void:
	_activo = true
	estado_cambiado.emit()


func desactivar() -> void:
	_activo = false
	_editor.limpiar_entrada_construccion()
	estado_cambiado.emit()


func esta_activo() -> bool:
	return _activo and _editor.is_visible_in_tree()


func procesar_evento(evento: InputEvent) -> bool:
	if not esta_activo():
		return false
	if evento.is_action_pressed("salir"):
		cancelacion_solicitada.emit()
		return true
	var ciudad: Object = _editor.ciudad
	var anterior := int(ciudad.siguiente)
	var seleccion: Dictionary = _editor.sel_entidad
	var aviso := int(_editor.mostrar_hasta)
	var consumido: bool = _editor.entrada(evento)
	if int(ciudad.siguiente) > anterior:
		var ids: Array[int] = []
		for id: int in range(anterior, int(ciudad.siguiente)):
			if ciudad.objetos.has(id) or ciudad.mobiliario.has(id) or ciudad.senales.has(id):
				ids.append(id)
		if not ids.is_empty():
			construccion_confirmada.emit({id = ids[0], identificadores = ids})
			estado_cambiado.emit()
	if seleccion != _editor.sel_entidad:
		seleccion_cambiada.emit(_editor.sel_entidad.duplicate(true))
	if aviso != int(_editor.mostrar_hasta) and not str(_editor.resultado).is_empty():
		var nivel := "error" if str(_editor.propuesta.get("error", "")) == str(_editor.resultado) else "info"
		mensaje_estado.emit(_editor.resultado, nivel)
	return consumido


func cancelar_operacion() -> void:
	_editor.cancelar()
	estado_cambiado.emit()


func exportar_estado() -> Dictionary:
	return {version = 1, acera = {
		lado = _editor.vereda_lado_def, ancho = _editor.vereda_ancho_def,
		material = _editor.vereda_mat_def, franja_verde = _editor.vereda_franja_def
	}}


func importar_estado(datos: Dictionary) -> void:
	if datos.get("version") != 1 or not datos.get("acera") is Dictionary:
		return
	var cfg: Dictionary = datos.acera
	var lado: Variant = cfg.get("lado")
	var material: Variant = cfg.get("material")
	var ancho: Variant = cfg.get("ancho")
	var franja: Variant = cfg.get("franja_verde")
	if lado in Trazado.LADOS:
		_editor.vereda_lado_def = lado
	if material in Trazado.MATERIALES:
		_editor.vereda_mat_def = material
	if (ancho is float or ancho is int) and is_finite(float(ancho)):
		_editor.vereda_ancho_def = clampf(float(ancho), 0.5, 3.0)
	if franja is bool:
		_editor.vereda_franja_def = franja
	if esta_activo() and _editor.modo == 1:
		_editor.elegir(1)
	estado_cambiado.emit()


func deshacer() -> void:
	_editor.historia(false)
	estado_cambiado.emit()


func rehacer() -> void:
	_editor.historia(true)
	estado_cambiado.emit()
