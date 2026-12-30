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
	var siguiente := ciudad.trazar(Casos.MANUAL_B, Vector2(-16, 115), "Calle", Vector2(-32, 116))
	if not str(siguiente.get("error", "")).is_empty():
		push_error("La prolongación no se pudo validar: " + str(siguiente.error))
		quit(1)
		return
	var tangente := ciudad.TrazadoVial.marco(via.curva, via.largo)[1]
	if tangente.dot(siguiente.curva.get_point_out(0).normalized()) < 0.999 or not ciudad.confirmar(siguiente):
		push_error("La prolongación debe conservar la tangente de salida de la vía.")
		quit(1)
		return
	var mundo := juego.menu.almacen.mundo
	var parte := mundo.capturar(juego, "0123456789abcdef0123456789abcdef", "Probeta vial", 1)
	var ult := int(siguiente.id)
	var preparado := mundo.preparar(parte)
	if preparado.is_empty():
		push_error("La prolongación no pudo recuperarse: " + mundo.error)
		quit(1)
		return
	var recuperada: Curve2D = preparado.ciudad.vias[ult].curva
	if not recuperada.get_point_out(0).is_equal_approx(siguiente.curva.get_point_out(0)):
		push_error("El guardado debe preservar el asa ajustada.")
		quit(1)
		return
	print("02E_PREVIEW_ALTURA_OK muestras=", puntos.size(), " diferencia_m=", error, " nivelacion_m=", nivelacion)
	quit()
