extends Camera3D

const ALTURAS := [94.0,54.0,26.0,12.0]
var foco := Vector3.ZERO
var angulo := 50.0
var giro := 0.0
var velocidad := Vector2.ZERO
var nivel := 1
var objetivo := 54.0
var seguimiento := -1
var arrastrando := false
var _retorno := 0.
var _tam_regreso := 0.


func regreso() -> void:
	_retorno = .30
	_tam_regreso = size


func restaurar() -> void:
	projection = PROJECTION_ORTHOGONAL
	near = 1
	far = 320
	foco = Vector3.ZERO
	angulo = 50
	giro = 0
	velocidad = Vector2.ZERO
	nivel = 1
	objetivo = ALTURAS[nivel]
	size = objetivo
	seguimiento = -1
	arrastrando = false
	actualizar()


func acercar(paso: int) -> void:
	nivel = clampi(nivel+paso,0,3)
	objetivo = ALTURAS[nivel]


func arrastrar(delta: Vector2, alto: float) -> void:
	seguimiento = -1
	_desplazar(-delta*size/alto)


func _desplazar(v: Vector2) -> void:
	foco += Basis(Vector3.UP,deg_to_rad(giro))*Vector3(v.x,0,v.y/sin(deg_to_rad(angulo)))


func mover(dt: float) -> void:
	var entrada := Input.get_vector("oeste","este","norte","sur")
	if entrada != Vector2.ZERO:
		seguimiento = -1
	var rapidez := size*(1.3 if Input.is_action_pressed("rapido") else 0.48)
	velocidad = velocidad.lerp(entrada*rapidez,1.0-exp(-12.0*dt))
	_desplazar(velocidad*dt)
	giro += Input.get_axis("derecha","izquierda")*66.0*dt
	size = lerpf(size,objetivo,1.0-exp(-7.5*dt))
	if _retorno>0.:
		_retorno = maxf(0.,_retorno-dt)
		var p := 1.-_retorno/.30
		size = lerpf(_tam_regreso*.86,_tam_regreso,smoothstep(0.,1.,p))
	actualizar()


func actualizar() -> void:
	var h := get_viewport().get_visible_rect().size.y
	var borde := 247.0-size*1.16
	foco = foco.clamp(Vector3(-borde,-10,-borde),Vector3(borde,10,borde))
	rotation_degrees = Vector3(-angulo,giro,0)
	var paso := size/maxf(1,h)
	var local := basis.inverse()*foco
	local.x = snappedf(local.x,paso)
	local.y = snappedf(local.y,paso)
	position = basis*(local+Vector3.BACK*145)
