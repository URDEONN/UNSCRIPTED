extends Camera3D

const Motor = preload("res://simulation/vehicles/conduccion.gd")
const DISTANCIAS := [.73, 1., 1.34]
const INCLINACION_BASE := .245
const FOV_BASE := 60.
const POSICIONES := ["Cercana", "Normal", "Alejada"]
var posicion := 1
var distancia: float
var altura: float
var centro: Vector3
var rumbo: float
var orbita := 0.
var inclinacion := INCLINACION_BASE
var reposo := 0.
var brazo: float
var _entrada := 1.
var _origen := Transform3D.IDENTITY
var _fov_origen := 63.
var _mirada := Vector3.ZERO
var _suspension := 0.
var _largo := 0.
var _fov := FOV_BASE
var _lateral := 0.
var _pendiente := 0.
var _altura_suelo := 0.
var _elevacion_obstaculo := 0.


func iniciar(t: Transform3D, caja: AABB, reiniciar := true) -> void:
	if reiniciar:
		posicion = 1
	near = .08
	far = 650.
	fov = FOV_BASE
	distancia = 4.1 + caja.size.z * .62 + caja.size.y * .44
	altura = caja.end.y * .80 + .32
	centro = t.origin
	rumbo = atan2(t.basis.z.x,t.basis.z.z)
	orbita = 0.
	inclinacion = INCLINACION_BASE
	reposo = 0.
	brazo = distancia * float(DISTANCIAS[posicion])
	_largo = brazo
	_fov = FOV_BASE
	_lateral = 0.
	_suspension = 0.
	_pendiente = 0.
	_altura_suelo = 0.
	_elevacion_obstaculo = 0.
	_mirada = t.origin+Vector3.UP*altura
	_entrada = 1.


func descender(origen: Camera3D) -> void:
	_origen = origen.transform
	var distancia_foco := _origen.origin.distance_to(centro)
	_fov_origen = rad_to_deg(2.*atan(origen.size*.5/maxf(1.,distancia_foco)))
	_entrada = 0.


func girar(movimiento: Vector2) -> void:
	orbita = wrapf(orbita-movimiento.x*.004,-PI,PI)
	inclinacion = clampf(inclinacion+movimiento.y*.003,-.22,1.18)
	reposo = 1.6


func cambiar_distancia() -> String:
	posicion = (posicion + 1) % DISTANCIAS.size()
	return POSICIONES[posicion]


func seguir(t: Transform3D, motor: Motor, dt: float) -> void:
	var rapidez := motor.velocidad.length()
	var avance := motor.velocidad.dot(motor.coche.eje)
	reposo = maxf(0., reposo - dt)
	if reposo <= 0.:
		var reposicion := 1. - exp(-(2.3 if rapidez > 2. else .68) * dt)
		orbita = lerp_angle(orbita, 0., reposicion)
		inclinacion = lerpf(inclinacion, INCLINACION_BASE, reposicion)

	var rumbo_base := atan2(-motor.coche.eje.x, -motor.coche.eje.y)
	if avance > 2.:
		var movimiento := atan2(-motor.velocidad.x, -motor.velocidad.y)
		rumbo_base = lerp_angle(rumbo_base, movimiento, .18)
	var anticipo := motor.volante * smoothstep(2., 15., absf(avance)) * .15 * signf(avance)
	rumbo = lerp_angle(rumbo, rumbo_base + anticipo, 1. - exp(-7.4 * dt))
	centro = centro.lerp(t.origin, 1. - exp(-14. * dt))
	_pendiente = lerpf(_pendiente, -motor.pose.basis.z.y, 1. - exp(-4. * dt))
	_lateral = lerpf(_lateral, motor.volante * smoothstep(3., 20., absf(avance)) * .23 * signf(avance), 1. - exp(-4.4 * dt))
	_suspension = lerpf(_suspension, motor.impacto * .095, 1. - exp(-11. * dt))
	var giro_camara := rumbo + orbita
	var lado := Vector3(cos(giro_camara), 0., -sin(giro_camara))
	var foco := centro + Vector3.UP * altura
	var inclinada := inclinacion + _pendiente * .12
	var rayo := Vector3(sin(giro_camara) * cos(inclinada), sin(inclinada), cos(giro_camara) * cos(inclinada))
	rayo = (rayo + lado * _lateral / maxf(distancia, 1.)).normalized()
	var largo := distancia * float(DISTANCIAS[posicion]) + minf(1.13, rapidez * .036)
	_largo = lerpf(_largo, largo, 1. - exp(-4.8 * dt))
	# Levantar suavemente la l?nea de mira si una subida oculta la c?mara.
	var libre_suelo := _despejar_suelo(foco, rayo, _largo, motor)
	_altura_suelo = maxf(libre_suelo, lerpf(_altura_suelo, libre_suelo, 1. - exp(-6. * dt)))
	var base := rayo + Vector3.UP * (_altura_suelo / _largo)
	_elevacion_obstaculo *= exp(-4.5 * dt)
	rayo = (base + Vector3.UP * _elevacion_obstaculo).normalized()
	var deseado := _despejar(foco, rayo, _largo, motor)
	# Un poste bajo se puede franquear por arriba sin meter la cámara en el auto.
	if deseado < minf(distancia * .57, _largo) and _elevacion_obstaculo < .64:
		var elevacion := minf(.64, _elevacion_obstaculo + .38)
		var elevada := (base + Vector3.UP * elevacion).normalized()
		var libre := _despejar(foco, elevada, _largo, motor)
		if libre > deseado + .8:
			_elevacion_obstaculo = elevacion
			rayo = elevada
			deseado = libre
	brazo = minf(deseado, lerpf(brazo, deseado, 1. - exp(-4.5 * dt)))
	var destino := foco + rayo * brazo
	var alcance := Vector3(motor.velocidad.x, 0., motor.velocidad.y) * (.135 if avance >= 0. else .092)
	alcance = alcance.limit_length(4.4)
	var altura_mirada := clampf(_pendiente * alcance.length() * .80 - _suspension, -.38, .50)
	var objetivo := foco + alcance + Vector3.UP * altura_mirada
	_mirada = _mirada.lerp(objetivo, 1. - exp(-8. * dt))
	var vista := Transform3D(Basis.looking_at(_mirada - destino, Vector3.UP), destino)
	_entrada = minf(1., _entrada + dt / .40)
	var mezcla := smoothstep(0., 1., _entrada)
	transform = _origen.interpolate_with(vista, mezcla) if _entrada < 1. else vista
	_fov = lerpf(_fov, FOV_BASE + smoothstep(4., 34., rapidez) * 4., 1. - exp(-3.7 * dt))
	fov = lerpf(_fov_origen, _fov, mezcla)


func _despejar_suelo(foco: Vector3, rayo: Vector3, largo: float, motor: Motor) -> float:
	var elevacion := 0.
	var pasos := maxi(1, ceili(largo / .42))
	for i in range(1, pasos + 1):
		var fraccion := float(i) / pasos
		var p := foco + rayo * (largo * fraccion)
		var minimo := motor.mapa.altura(p.x,p.z) + .41
		elevacion = maxf(elevacion, (minimo - p.y) / fraccion)
	return elevacion


func _despejar(foco: Vector3,rayo: Vector3,largo: float,motor: Motor) -> float:
	var origen := Vector2(foco.x,foco.z)
	var plano := Vector2(rayo.x,rayo.z)
	var libre := largo
	for caja in motor.obstaculos:
		if not caja.obra.is_empty() and caja.obra.etapa<3:
			continue
		var delta := origen-caja.centro
		if delta.length_squared()>(libre+caja.radio+1.)**2:
			continue
		var margen := .09 if caja.radio < .45 else .24
		var inicio := Vector3(delta.dot(caja.eje),foco.y-caja.base,delta.cross(caja.eje))
		var sentido := Vector3(plano.dot(caja.eje),rayo.y,plano.cross(caja.eje))
		var esquina := Vector3(-caja.mitad.x-margen,-margen,-caja.mitad.y-margen)
		var tam := Vector3(2.*(caja.mitad.x+margen),caja.altura+2.*margen,2.*(caja.mitad.y+margen))
		var corte: Variant = AABB(esquina,tam).intersects_ray(inicio,sentido)
		if corte!=null:
			libre = minf(libre, inicio.distance_to(corte) - .14)
	return maxf(libre, .34)
