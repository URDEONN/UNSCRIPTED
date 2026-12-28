extends Camera3D

const Motor = preload("res://simulation/vehicles/conduccion.gd")
var distancia: float
var altura: float
var centro: Vector3
var rumbo: float
var orbita := 0.
var inclinacion := .29
var reposo := 0.
var brazo: float
var _entrada := 1.
var _origen := Transform3D.IDENTITY
var _fov_origen := 63.
var _mirada := Vector3.ZERO


func iniciar(t: Transform3D,caja: AABB) -> void:
	near = .08
	far = 650.
	fov = 63.
	distancia = 4.4+caja.size.z*.65+caja.size.y*.42
	altura = caja.end.y*.86+.32
	centro = t.origin
	rumbo = atan2(t.basis.z.x,t.basis.z.z)
	orbita = 0.
	inclinacion = .29
	reposo = 0.
	brazo = distancia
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


func seguir(t: Transform3D,motor: Motor,dt: float) -> void:
	var rapidez := motor.velocidad.length()
	var avance := motor.velocidad.dot(motor.coche.eje)
	reposo = maxf(0.,reposo-dt)
	if reposo<=0.:
		var reposicion := 1.-exp(-(2.4 if rapidez>2. else .65)*dt)
		orbita = lerp_angle(orbita,0.,reposicion)
		inclinacion = lerpf(inclinacion,.29,reposicion)
	var rumbo_base := atan2(t.basis.z.x,t.basis.z.z)
	if avance>2.:
		var movimiento := atan2(-motor.velocidad.x,-motor.velocidad.y)
		rumbo_base = lerp_angle(rumbo_base,movimiento,.18)
	rumbo = lerp_angle(rumbo,rumbo_base+motor.volante*.12*signf(avance),1.-exp(-7.5*dt))
	centro = centro.lerp(t.origin,1.-exp(-16.*dt))
	var foco := centro+Vector3.UP*altura
	var rayo := Vector3(sin(rumbo+orbita)*cos(inclinacion),sin(inclinacion),cos(rumbo+orbita)*cos(inclinacion))
	var largo := distancia+minf(1.45,rapidez*.042)
	var deseado := _despejar(foco,rayo,largo,motor)
	brazo = minf(deseado,lerpf(brazo,deseado,1.-exp(-4.6*dt)))
	var destino := foco+rayo*brazo
	destino.y += maxf(0.,distancia*.66-brazo)*.28
	var pasos := maxi(1,ceili(brazo/.4))
	for i in range(1,pasos+1):
		var f := float(i)/pasos
		var p := foco.lerp(destino,f)
		var minimo := motor.mapa.altura(p.x,p.z)+.39
		if p.y<minimo:
			destino.y += (minimo-p.y)/f
	var alcance := Vector3(motor.velocidad.x,0.,motor.velocidad.y)*(.105 if avance>=0. else .035)
	_mirada = _mirada.lerp(foco+alcance,1.-exp(-8.*dt))
	var pose := Transform3D(Basis.looking_at(_mirada-destino,Vector3.UP),destino)
	_entrada = minf(1.,_entrada+dt/.40)
	var mezcla := smoothstep(0.,1.,_entrada)
	transform = _origen.interpolate_with(pose,mezcla) if _entrada<1. else pose
	fov = lerpf(_fov_origen,62.+minf(5.,rapidez*.145),mezcla)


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
		var margen := .19 if caja.altura>1.5 else .10
		var inicio := Vector3(delta.dot(caja.eje),foco.y-caja.base,delta.cross(caja.eje))
		var sentido := Vector3(plano.dot(caja.eje),rayo.y,plano.cross(caja.eje))
		var esquina := Vector3(-caja.mitad.x-margen,-margen,-caja.mitad.y-margen)
		var tam := Vector3(2.*(caja.mitad.x+margen),caja.altura+2.*margen,2.*(caja.mitad.y+margen))
		var corte: Variant = AABB(esquina,tam).intersects_ray(inicio,sentido)
		if corte!=null:
			libre = minf(libre,inicio.distance_to(corte)-.10)
	return maxf(libre,.85)
