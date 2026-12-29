extends RefCounted
## Pila de historial reversible (deshacer / rehacer) para el documento arquitectónico 02E-C.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")

const MAX_ESTADOS := 100

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []


func limpiar() -> void:
	_undo.clear()
	_redo.clear()


func registrar(doc_actual: Dictionary, etiqueta := "accion") -> void:
	var snap := {
		"etiqueta": etiqueta,
		"doc": Datos.a_json_dict(doc_actual),
	}
	_undo.append(snap)
	if _undo.size() > MAX_ESTADOS:
		_undo.remove_at(0)
	_redo.clear()


func puede_deshacer() -> bool:
	return not _undo.is_empty()


func puede_rehacer() -> bool:
	return not _redo.is_empty()


func deshacer(doc_actual: Dictionary) -> Dictionary:
	if _undo.is_empty():
		return {}
	_redo.append({
		"etiqueta": "redo",
		"doc": Datos.a_json_dict(doc_actual),
	})
	var snap: Dictionary = _undo.pop_back()
	return Datos.desde_json_dict(snap["doc"])


func rehacer(doc_actual: Dictionary) -> Dictionary:
	if _redo.is_empty():
		return {}
	_undo.append({
		"etiqueta": "undo",
		"doc": Datos.a_json_dict(doc_actual),
	})
	var snap: Dictionary = _redo.pop_back()
	return Datos.desde_json_dict(snap["doc"])


func contar_undo() -> int:
	return _undo.size()


func contar_redo() -> int:
	return _redo.size()
