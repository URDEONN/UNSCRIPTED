extends SceneTree
## Comprueba la entrada del laboratorio y que todos los focos estén dentro del mapa.

const Lab = preload("res://scenes/02e_vial/laboratorio_vial.gd")
const ESCENA = preload("res://scenes/02e_vial/LaboratorioVial.tscn")

var _fallos := 0


func _initialize() -> void:
	_probar.call_deferred()


func _probar() -> void:
	var lab := ESCENA.instantiate() as Lab
	root.add_child(lab)
	var cantidad := Lab.VISTAS.size()
	if lab._controles_viales.get_child_count() != cantidad + 1:
		push_error("No se montaron los controles del laboratorio.")
		quit(1)
		return
	for i in cantidad:
		var boton := lab._controles_viales.get_child(i) as Button
		boton.pressed.emit()
		var punto: Vector2 = Lab.VISTAS[i][1]
		var foco := Vector2(lab.camara.foco.x, lab.camara.foco.z)
		_comprobar(foco.is_equal_approx(punto), "La cámara no llega a " + boton.text)
	var luz := lab._controles_viales.get_child(cantidad) as Button
	luz.button_pressed = true
	_comprobar(lab.hora_temporal == 22.0 and lab.faros, "El laboratorio no muestra la noche.")
	luz.button_pressed = false
	_comprobar(lab.hora_temporal == 13.0 and not lab.faros, "El laboratorio no vuelve al día.")
	if _fallos == 0:
		print("LABORATORIO_VIAL_UI_OK ", cantidad, " vistas y ciclo de luz")
	quit(int(_fallos > 0))


func _comprobar(condicion: bool, aviso: String) -> void:
	if not condicion:
		push_error(aviso)
		_fallos += 1
