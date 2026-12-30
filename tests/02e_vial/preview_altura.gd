extends SceneTree

const Rural = preload("res://scenes/main/rural.gd")
const Casos = preload("res://scenes/02e_vial/casos.gd")


func _initialize() -> void:
	_probar.call_deferred()


func _probar() -> void:
	var juego := load("res://scenes/main/rural.tscn").instantiate() as Rural
	root.add_child(juego)
	juego.controlado = true
	var ciudad := juego.editor.ciudad
	var obras := juego.editor.obras
	var via := ciudad.trazar(Casos.MANUAL_A, Casos.MANUAL_B, "Calle", Casos.MANUAL_CONTROL)
	if not str(via.get("error", "")).is_empty():
		push_error("La propuesta de pendiente es inválida: " + str(via.error))
		quit(1)
		return
	var altura := obras.altura_previa(via)
	var puntos: Array[Vector2] = []
	var esperadas: Array[float] = []
	var nivelacion := 0.0
	for s in range(1, floori(via.largo), 3):
		var m := ciudad.TrazadoVial.marco(via.curva, float(s))
		for d: float in [-5.1, -2.3, 0.0, 2.3, 5.1]:
			var p := m[0] + m[2] * d
			puntos.append(p)
			esperadas.append(altura.call(p))
			nivelacion = maxf(nivelacion, absf(esperadas[-1] - ciudad.altura(p)))
	if not ciudad.confirmar(via):
		push_error("No se confirmó la propuesta.")
		quit(1)
		return
	var error := 0.0
	for i in puntos.size():
		error = maxf(error, absf(ciudad.altura(puntos[i]) - esperadas[i]))
	if error > 0.00002 or nivelacion < 0.015:
		push_error("La altura previa difiere de la cota final o no se probó nivelación: %f m, %f m." % [error, nivelacion])
		quit(1)
		return
	print("02E_PREVIEW_ALTURA_OK muestras=", puntos.size(), " diferencia_m=", error, " nivelacion_m=", nivelacion)
	quit()
