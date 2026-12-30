extends RefCounted
## Doble de prueba. Cuenta las entradas y exige el mismo contrato que un módulo.

signal estado_cambiado()
signal construccion_confirmada(datos: Dictionary)
signal seleccion_cambiada(datos: Dictionary)
signal cancelacion_solicitada()
signal mensaje_estado(texto: String, nivel: String)

var contexto := {}
var activo := false
var clics := 0
var liberaciones := 0
var activaciones := 0
var desactivaciones := 0
var cancelaciones := 0
var confirmaciones := 0
var historial := 0
var pendiente := false


func activar(datos: Dictionary) -> void:
	contexto = datos
	activo = true
	activaciones += 1
	estado_cambiado.emit()


func desactivar() -> void:
	contexto.clear()
	activo = false
	pendiente = false
	desactivaciones += 1
	estado_cambiado.emit()


func esta_activo() -> bool:
	return activo


func procesar_evento(evento: InputEvent) -> bool:
	if evento.is_action_pressed("salir") and pendiente:
		cancelacion_solicitada.emit()
		return true
	if not evento is InputEventMouseButton or evento.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not evento.pressed:
		liberaciones += 1
		return true
	var impacto: Dictionary = contexto.proyectar_cursor.call(evento.position)
	if not impacto.valido:
		return false
	clics += 1
	if pendiente:
		historial += 1
		confirmaciones += 1
		construccion_confirmada.emit({id = confirmaciones})
	else:
		seleccion_cambiada.emit({posicion = impacto.posicion})
	pendiente = not pendiente
	return true


func cancelar_operacion() -> void:
	cancelaciones += 1
	pendiente = false
	estado_cambiado.emit()


func exportar_estado() -> Dictionary:
	return {version = 1, historial = historial}


func importar_estado(datos: Dictionary) -> void:
	if datos.get("version") == 1:
		historial = int(datos.get("historial", 0))
		estado_cambiado.emit()


func deshacer() -> void:
	historial -= 1


func rehacer() -> void:
	historial += 1
