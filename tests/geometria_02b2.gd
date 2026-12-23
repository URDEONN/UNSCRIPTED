extends "res://tests/toma_urbana.gd"
var fallos := 0
func exigir(ok: bool,nombre: String) -> void:
	if not ok:
		push_error(nombre)
		fallos += 1

func _initialize() -> void:
	probar.call_deferred()

func probar() -> void:
	await cargar("main/rural",Vector2i(1280,720))
	e.abrir()
	e.elegir(1)
	e.ajuste = false
	var p := Vector2(0,55)
	for i in 12:
		e.confirmar(p)
		e.prever(p+Vector2(14,1))
		e.prever(p)
		exigir(not e.propuesta.is_empty() and not e.propuesta.error.is_empty(),"extremos coincidentes")
		e.cancelar()
		e.elegir(1)
	for q: Vector2 in [p,p+Vector2(.001,0),Vector2.INF,Vector2(NAN,2),p+Vector2(5,0)]:
		exigir(not c.confirmar(c.trazar(p,q)),"coordenadas inválidas")
	for control: Vector2 in [p,p+Vector2(55,0),p-Vector2(12,0)]:
		exigir(not c.confirmar(c.trazar(p,p+Vector2(55,0),"Calle",control)),"control degenerado")
	e.ajuste = true
	e.confirmar(Vector2(0,3))
	e.prever(Vector2(0,3))
	var anterior: Mesh = e.marcas.mesh
	for i in 300:
		e.prever(Vector2(0,3))
	exigir(e.marcas.mesh==anterior,"cursor inmóvil")
	exigir(c.objetos.is_empty(),"sin obras accidentales")
	e.cancelar()
	if not fallos:
		print("GEOMETRIA_02B2_OK")
	quit(int(fallos>0))
