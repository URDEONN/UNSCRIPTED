extends RefCounted
## Dinámica en XZ. La carrocería sigue los cuatro apoyos sobre el terreno.
const Mapa = preload("res://world/generation/comarca.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const GRAVEDAD := 18.
const SUBPASOS := 4

class Caja:
	var centro: Vector2
	var eje: Vector2
	var mitad: Vector2
	var radio: float
	var id: int

	func _init(p: Vector2,dir: Vector2,tam: Vector2,indice := -1) -> void:
		centro = p
		eje = dir
		mitad = tam
		radio = tam.length()
		id = indice

	func extension(n: Vector2) -> float:
		return absf(n.dot(eje))*mitad.x+absf(n.cross(eje))*mitad.y

	# Separación mínima de dos rectángulos orientados.
	func separacion(otra: Caja) -> Vector2:
		var delta := centro-otra.centro
		if delta.length_squared()>(radio+otra.radio)*(radio+otra.radio):
			return Vector2.ZERO
		var profundidad := INF
		var normal := Vector2.ZERO
		for n: Vector2 in [eje,eje.orthogonal(),otra.eje,otra.eje.orthogonal()]:
			var d := delta.dot(n)
			var solape := extension(n)+otra.extension(n)-absf(d)
			if solape<=0.:
				return Vector2.ZERO
			if solape<profundidad:
				profundidad = solape
				normal = n if d>=0. else -n
		return normal*(profundidad+.001)

	# La IA conserva su ruta y frena si el jugador ocupa su trayectoria.
	func limite_para(otra: Caja,vel: Vector2,dt: float) -> float:
		var delta := centro-otra.centro
		var delante := delta.dot(otra.eje)
		if delante<=0. or absf(delta.cross(otra.eje))>otra.mitad.y+extension(otra.eje.orthogonal())+.12:
			return INF
		var hueco := maxf(0.,delante-otra.mitad.x-extension(otra.eje)-.45)
		var salida := maxf(0.,vel.dot(otra.eje))
		return minf(hueco/dt,sqrt(salida*salida+10.*hueco))


var coche: Caja
var mapa: Mapa
var batalla: float
var pose: Transform3D
var velocidad := Vector2.ZERO
var vertical := 0.
var volante := 0.
var gas := 0.
var giro := 0.
var mano := false
var frenando := false
var apoyado := true
var trafico: Array[Caja] = []
var obstaculos: Array[Caja] = []
var obras: Array[Dictionary] = []
var arboles: Callable
var ultimo_centro := Vector2.INF


static func carroceria(id: int,tipo: int,t: Transform3D) -> Caja:
	var modelo := Cat.obtener(tipo)
	return Caja.new(Vector2(t.origin.x,t.origin.z),-Vector2(t.basis.z.x,t.basis.z.z).normalized(),
		Vector2(modelo.largo*.5,modelo.w),id)


func _init(m: Mapa,id: int,tipo: int,inicio: Transform3D,rapidez: float,troncos: Callable,objetos := {}) -> void:
	mapa = m
	coche = carroceria(id,tipo,inicio)
	batalla = Cat.obtener(tipo).batalla
	arboles = troncos
	for o: Dictionary in objetos.values():
		if o.clase=="obra":
			obras.append(o)
	colocar(inicio)
	velocidad = coche.eje*rapidez


func colocar(t: Transform3D) -> void:
	pose = t
	coche.centro = Vector2(t.origin.x,t.origin.z)
	coche.eje = -Vector2(t.basis.z.x,t.basis.z.z).normalized()
	velocidad = Vector2.ZERO
	vertical = 0.
	volante = 0.
	frenando = false
	apoyado = true
	ultimo_centro = Vector2.INF
	_apoyar(0.)
	_entorno()


func _entorno() -> void:
	# La consulta del bosque excluye troncos talados y despejados por obras.
	if coche.centro.distance_squared_to(ultimo_centro)<16.:
		return
	ultimo_centro = coche.centro
	obstaculos.clear()
	if arboles.is_valid():
		for p: Vector2 in arboles.call(ultimo_centro,24.):
			obstaculos.append(Caja.new(p,Vector2.RIGHT,Vector2(.22,.22)))
	for o in obras:
		if o.etapa>=2 and o.p.distance_squared_to(ultimo_centro)<36.*36.:
			obstaculos.append(Caja.new(o.p,Vector2.from_angle(o.giro),o.tam*.5))


func avanzar(dt: float) -> void:
	_entorno()
	for i in SUBPASOS:
		var paso := dt/SUBPASOS
		if apoyado:
			_motor(paso)
		coche.centro += velocidad*paso
		for caja in obstaculos:
			_resolver(caja)
		for caja in trafico:
			_resolver(caja)
		var limite := Vector2.ONE*Mapa.RADIO-Vector2(coche.extension(Vector2.RIGHT),coche.extension(Vector2.DOWN))
		var dentro := coche.centro.clamp(-limite,limite)
		if dentro.x!=coche.centro.x:
			velocidad.x = 0.
		if dentro.y!=coche.centro.y:
			velocidad.y = 0.
		coche.centro = dentro
		_apoyar(paso)


func _motor(dt: float) -> void:
	var longitudinal := velocidad.dot(coche.eje)
	var rapidez := absf(longitudinal)
	volante = move_toward(volante,giro,dt*(5.5 if giro==0 else 3.8))
	var radio := maxf(3.6,batalla*1.55)
	var tasa := minf(rapidez/radio,1.75/(1.+.045*rapidez))
	coche.eje = coche.eje.rotated(signf(longitudinal)*volante*tasa*dt*(1.32 if mano else 1.))
	frenando = mano or gas*longitudinal<-.1
	var impulso := 0.
	var maxima := 32. if gas>0. else 10.
	if mano:
		impulso = 17.
	elif frenando:
		impulso = 13.
	elif gas!=0.:
		impulso = (8.8 if gas>0. else 5.)*maxf(.12,1.-.93*rapidez/maxima)
	else:
		impulso = 1.1+.0028*rapidez*rapidez
	var meta := 0. if mano or frenando else maxima*gas
	var avance := move_toward(velocidad.dot(coche.eje),meta,impulso*dt)
	var lateral := velocidad.slide(coche.eje)*exp(-(3. if mano else 13.)*dt)
	velocidad = coche.eje*avance+lateral
	if mano and velocidad.length_squared()<.04:
		velocidad = Vector2.ZERO


func _altura(p: Vector2) -> float:
	return mapa.altura(p.x,p.y)


func _apoyar(dt: float) -> void:
	var centro := coche.centro
	var eje := coche.eje*batalla*.5
	var lado := Vector2(-coche.eje.y,coche.eje.x)
	var rueda := lado*(coche.mitad.y-.09)
	var di := _altura(centro+eje-rueda)
	var dd := _altura(centro+eje+rueda)
	var ti := _altura(centro-eje-rueda)
	var td := _altura(centro-eje+rueda)
	var suelo := maxf((di+dd+ti+td)*.25,_altura(centro)-.08)
	var pendiente := coche.eje*((di+dd-ti-td)/(2.*batalla))+lado*((dd+td-di-ti)/(4.*rueda.length()))
	var normal := Vector3(-pendiente.x,1.,-pendiente.y).normalized()
	var frente := Vector3(coche.eje.x,pendiente.dot(coche.eje),coche.eje.y).normalized()
	vertical -= GRAVEDAD*dt
	var y := pose.origin.y+vertical*dt
	if dt==0. or y<=suelo+.002:
		y = suelo
		vertical = clampf(pendiente.dot(velocidad),-8.,6.)
		apoyado = true
		pose.basis = Basis.looking_at(frente,normal)
	else:
		apoyado = false
	pose.origin = Vector3(centro.x,y,centro.y)


func _resolver(otra: Caja) -> void:
	var separacion := coche.separacion(otra)
	if separacion!=Vector2.ZERO:
		# Sólo se pierde el impulso hacia el obstáculo. Permite salir en reversa.
		coche.centro += separacion
		var normal := separacion.normalized()
		velocidad -= normal*minf(0.,velocidad.dot(normal))
