extends RefCounted
## Casos reproducibles en el mapa real. El lazo y la S son probetas geométricas.

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const MANUAL_A := Vector2(-94, 55)
const MANUAL_B := Vector2(-51, 111)
const MANUAL_CONTROL := Vector2(-109, 109)
const LAZO := Vector2(-100, -104)
const ESE := Vector2(-2, -142)
const ENCUENTRO := Vector2(-81, -142)

static func manual(ciudad: Ciudad, traslado := Vector2.ZERO) -> bool:
	var via := ciudad.trazar(MANUAL_A + traslado, MANUAL_B + traslado, "Calle", MANUAL_CONTROL + traslado)
	if not ciudad.confirmar(via):
		push_error("Trazado manual: " + str(via.get("error", "")))
		return false
	return true


static func probetas(ciudad: Ciudad, traslado_lazo := Vector2.ZERO, traslado_ese := Vector2.ZERO) -> bool:
	var lazo := Curve2D.new()
	lazo.bake_interval = 0.5
	var radio := 24.0
	for i in 5:
		var radial := Vector2.RIGHT.rotated(float(i % 4) * PI / 2.0)
		var asa := radial.rotated(PI / 2.0) * radio * 0.55228475
		lazo.add_point(LAZO + traslado_lazo + radial * radio, -asa, asa)
	var s := Curve2D.new()
	s.bake_interval = 0.5
	s.add_point(ESE + traslado_ese + Vector2(-44, 12), Vector2.ZERO, Vector2(30, 36))
	s.add_point(ESE + traslado_ese + Vector2(44, -12), Vector2(-30, -36))
	return _registrar(ciudad, lazo) and _registrar(ciudad, s)


static func _registrar(ciudad: Ciudad, curva: Curve2D) -> bool:
	var via: Dictionary = ciudad.dict_via(curva, "Calle", ciudad.siguiente)
	if not ciudad.confirmar(via):
		push_error("Probeta vial: " + str(via.get("error", "")))
		return false
	return true


static func encuentro(ciudad: Ciudad, centro := ENCUENTRO) -> bool:
	var ejes := [
		[Vector2(-43, 0), Vector2(47, 0), Vector2.INF, "doble"],
		[Vector2(-21, -32), Vector2(3, 35), Vector2(-15, 9), "doble"],
		[Vector2(5, -34), Vector2(37, 33), Vector2(-1, 12), "par"],
		[Vector2(-38, -26), Vector2(42, 20), Vector2.INF, "doble"],
	]
	for eje: Array in ejes:
		var control: Vector2 = eje[2] + centro if (eje[2] as Vector2).is_finite() else Vector2.INF
		var curva := Curve2D.new()
		curva.bake_interval = 0.5
		var a: Vector2 = eje[0] + centro
		var b: Vector2 = eje[1] + centro
		curva.add_point(a, Vector2.ZERO, (control - a) * (2.0 / 3.0) if control.is_finite() else Vector2.ZERO)
		curva.add_point(b, (control - b) * (2.0 / 3.0) if control.is_finite() else Vector2.ZERO)
		var via: Dictionary = ciudad.dict_via(curva, "Calle", ciudad.siguiente, eje[3])
		if not ciudad.confirmar(via):
			push_error("No se pudo montar el encuentro: " + str(via.get("error", "")))
			return false
	print("ENCUENTRO_02E_1 nodos=", ciudad.nodos.size())
	return true
