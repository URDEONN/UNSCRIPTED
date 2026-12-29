extends RefCounted
## Casos reproducibles en el mapa real. El lazo y la S son probetas geométricas.

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const MANUAL_A := Vector2(-94, 55)
const MANUAL_B := Vector2(-51, 111)
const MANUAL_CONTROL := Vector2(-109, 109)
const LAZO := Vector2(-100, -104)
const ESE := Vector2(-2, -142)

static func manual(ciudad: Ciudad, traslado := Vector2.ZERO) -> bool:
	var via := ciudad.trazar(MANUAL_A + traslado, MANUAL_B + traslado, "Calle", MANUAL_CONTROL + traslado)
	if not ciudad.confirmar(via):
		push_error("Trazado manual: " + str(via.get("error", "")))
		return false
	return true


static func probetas(ciudad: Ciudad) -> bool:
	var lazo := Curve2D.new()
	lazo.bake_interval = 0.5
	var radio := 24.0
	for i in 5:
		var radial := Vector2.RIGHT.rotated(float(i % 4) * PI / 2.0)
		var asa := radial.rotated(PI / 2.0) * radio * 0.55228475
		lazo.add_point(LAZO + radial * radio, -asa, asa)
	var s := Curve2D.new()
	s.bake_interval = 0.5
	s.add_point(ESE + Vector2(-44, 12), Vector2.ZERO, Vector2(30, 36))
	s.add_point(ESE + Vector2(44, -12), Vector2(-30, -36))
	return _registrar(ciudad, lazo) and _registrar(ciudad, s)


static func _registrar(ciudad: Ciudad, curva: Curve2D) -> bool:
	var via: Dictionary = ciudad.dict_via(curva, "Calle", ciudad.siguiente)
	if not ciudad.confirmar(via):
		push_error("Probeta vial: " + str(via.get("error", "")))
		return false
	return true
