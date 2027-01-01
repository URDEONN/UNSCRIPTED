extends BTAction
## Convierte un objetivo aprobado en una orden verificable. El gestor ejecuta el movimiento.

var tipo := ""


func _tick(_delta: float) -> Status:
	var candidato: Dictionary = blackboard.get_var(&"candidato", {})
	var destino: Variant = candidato.get("pos")
	var categoria := str(candidato.get("tipo", ""))
	if not tipo.is_empty() and categoria != tipo:
		return FAILURE
	if not bool(candidato.get("disponible", true)) or not (destino is Vector3 and destino.is_finite()):
		return FAILURE

	var accion := "Caminar al destino"
	match categoria:
		"vivienda":
			accion = "Ir al acceso de la vivienda"
		"paradero":
			accion = "Ir a un asiento" if int(candidato.get("slot", -1)) == 1 else "Ir al punto de espera"

	blackboard.set_var(&"accion_limbo", accion)
	return SUCCESS
