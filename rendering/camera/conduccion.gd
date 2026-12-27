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


func girar(movimiento: Vector2) -> void:
	orbita = wrapf(orbita-movimiento.x*.004,-PI,PI)
	inclinacion = clampf(inclinacion+movimiento.y*.003,-.22,1.18)
	reposo = 1.6


func seguir(t: Transform3D,motor: Motor,dt: float) -> void:
	var rapidez := motor.velocidad.length()
	reposo = maxf(0.,reposo-dt)
	if reposo<=0. and rapidez>2.:
		orbita = lerp_angle(orbita,0.,1.-exp(-3.*dt))
		inclinacion = lerpf(inclinacion,.29,1.-exp(-3.*dt))
	rumbo = lerp_angle(rumbo,atan2(t.basis.z.x,t.basis.z.z),1.-exp(-9.*dt))
	centro = centro.lerp(t.origin,1.-exp(-17.*dt))
	var foco := centro+Vector3.UP*altura
	var dir := Vector3(sin(rumbo+orbita),0.,cos(rumbo+orbita))
	var largo := distancia+rapidez*.035
	var deseado := _despejar(foco,dir,largo,motor)
	brazo = minf(deseado,lerpf(brazo,deseado,1.-exp(-5.*dt)))
	var destino := foco+dir*brazo*cos(inclinacion)
	destino.y += brazo*sin(inclinacion)+maxf(0.,distancia*.72-brazo)*.56
	# Comprobar todo el segmento hasta el foco, también al orbitar cuesta abajo.
	# La corrección vertical se aplica después del suavizado, incluso al frenar.
	var pasos := ceili(brazo/.32)
	for i in range(1,pasos+1):
		var f := float(i)/pasos
		var p := foco.lerp(destino,f)
		var minimo := motor.mapa.altura(p.x,p.z)+.38
		if p.y<minimo:
			destino.y += (minimo-p.y)/f
	position = destino
	look_at(foco,Vector3.UP)


func _despejar(foco: Vector3,dir: Vector3,largo: float,motor: Motor) -> float:
	var origen := Vector2(foco.x,foco.z)
	var rayo := Vector2(dir.x,dir.z)*cos(inclinacion)
	var libre := largo
	for caja in motor.obstaculos:
		var delta := caja.centro-origen
		if delta.length_squared()>(libre+caja.radio+1.)**2:
			continue
		var inicio := Vector3(-delta.dot(caja.eje),0.,-delta.cross(caja.eje))
		var sentido := Vector3(rayo.dot(caja.eje),0.,rayo.cross(caja.eje))
		var borde := Vector3(caja.mitad.x+.32,1.,caja.mitad.y+.32)
		var corte: Variant = AABB(-borde,borde*2.).intersects_ray(inicio,sentido)
		if corte!=null:
			libre = minf(libre,inicio.distance_to(corte)/rayo.length())
	return maxf(libre,1.35)
