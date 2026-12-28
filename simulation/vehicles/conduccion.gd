extends RefCounted
## Dinámica en XZ. La carrocería sigue los cuatro apoyos sobre el terreno.
const Mapa = preload("res://world/generation/comarca.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const CatInfra = preload("res://world/infraestructura_procedural/catalogo.gd")
const CELDA := 24.
const GRAVEDAD := 18.
const SUBPASOS := 4

class Caja:
	var centro: Vector2
	var eje: Vector2
	var mitad: Vector2
	var radio: float
	var id: int
	var altura := 1.5
	var base := 0.
	var obra: Dictionary = {}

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
var ciudad: RefCounted
var _revision := -1
var _indice: Dictionary = {}
var _radio := 4.
var _aceleracion := 6.
var _freno := 10.
var _vmax := 32.
var _peso := 1.
var _suelo := Vector2.INF
var firme := true
var cabeceo := 0.
var balanceo := 0.
var impacto := 0.
var retroceso := false
var rueda_giro := 0.
var _radio_rueda := .33


static func carroceria(id: int,tipo: int,t: Transform3D) -> Caja:
	var modelo := Cat.obtener(tipo)
	var caja := Caja.new(Vector2(t.origin.x,t.origin.z),-Vector2(t.basis.z.x,t.basis.z.z).normalized(),
		Vector2(modelo.largo*.5,modelo.w),id)
	caja.altura = float(modelo.techo)
	caja.base = t.origin.y
	return caja


func _init(m: Mapa,id: int,tipo: int,inicio: Transform3D,rapidez: float,troncos: Callable,objetos := {}, ciudad_actual: RefCounted = null) -> void:
	mapa = m
	coche = carroceria(id,tipo,inicio)
	var modelo := Cat.obtener(tipo)
	var perfil := Perfiles.obtener_perfil(modelo)
	ciudad = ciudad_actual
	batalla = modelo.batalla
	_radio_rueda = maxf(.18,float(modelo.radio))
	_radio = float(perfil.radio_giro)*.83
	_peso = clampf(float(modelo.largo)/4.6+float(modelo.techo)*.13-.19,.74,2.6)
	_aceleracion = clampf(float(modelo.acel_base)*3.55/pow(_peso,.28),3.1,10.8)
	_freno = clampf(float(modelo.freno_base)*2.35/pow(_peso,.21),6.8,14.5)
	_vmax = clampf(32.*float(modelo.get("max_vel_factor",1.)),21.,44.)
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


func _agregar(p: Vector2, eje: Vector2, mitad: Vector2, alto: float, obra := {}) -> void:
	var caja := Caja.new(p,eje,mitad)
	caja.altura = alto
	caja.base = float(obra.get("cota",mapa.altura(p.x,p.y)))
	caja.obra = obra
	var radio := Vector2.ONE*caja.radio
	var desde := Vector2i(((p-radio)/CELDA).floor())
	var hasta := Vector2i(((p+radio)/CELDA).floor())
	for x in range(desde.x,hasta.x+1):
		for z in range(desde.y,hasta.y+1):
			var celda := Vector2i(x,z)
			if not _indice.has(celda):
				_indice[celda] = []
			_indice[celda].append(caja)


func _indexar() -> void:
	_indice.clear()
	_revision = ciudad.revision
	for o: Dictionary in ciudad.objetos.values():
		if o.clase!="obra":
			continue
		var descriptor := CatEdif.descriptor(str(o.tipo),int(o.get("variante",0)))
		for huella: Dictionary in descriptor.get("huella_solida",[]):
			var p := CatEdif.local_a_mundo_2d(o,huella.centro)
			_agregar(p,Vector2.from_angle(float(o.giro)),huella.tam*.5,float(huella.alto),o)
	for o: Dictionary in ciudad.mobiliario.values():
		var tipo := str(o.tipo)
		var id := str(o.get("modelo_d3",""))
		var info := CatInfra.info(id)
		var categoria := str(info.get("categoria",""))
		var huella: Vector2 = info.get("huella",Vector2(.36,.36))
		var alto := 1.2
		if categoria in ["postes","alumbrado","semaforos"] or (info.is_empty() and tipo in ["poste_electrico","farol"]):
			huella = Vector2(.38,.38)
			alto = 6.
		elif categoria=="paraderos" or tipo.begins_with("paradero"):
			if info.is_empty():
				huella = Vector2(3.,1.35)
			alto = 2.55
		elif categoria=="electrica" or "transformador" in tipo:
			alto = 2.3
		elif categoria=="barreras" or "barrera" in tipo:
			if id.contains("separador"):
				continue
			if info.is_empty():
				huella = Vector2(2.5,.45)
			alto = 1.0
		elif tipo=="letrero_calle":
			huella = Vector2(.14,.14)
			alto = 2.4
		elif categoria!="mobiliario" and not ("bolardo" in tipo or "semáforo" in tipo):
			continue
		_agregar(o.p,Vector2.from_angle(float(o.giro)),huella*.5,alto)
	for o: Dictionary in ciudad.senales.values():
		_agregar(o.p,Vector2.RIGHT,Vector2(.085,.085),2.25)


func _entorno() -> void:
	var cambio: bool = ciudad!=null and _revision!=ciudad.revision
	if cambio:
		_indexar()
	if not cambio and coche.centro.distance_squared_to(ultimo_centro)<16.:
		return
	ultimo_centro = coche.centro
	obstaculos.clear()
	if arboles.is_valid():
		for p: Vector2 in arboles.call(ultimo_centro,24.):
			var tronco := Caja.new(p,Vector2.RIGHT,Vector2(.22,.22))
			tronco.base = _altura(p)
			tronco.altura = 4.6
			obstaculos.append(tronco)
	if ciudad:
		var region := Vector2i((ultimo_centro/CELDA).floor())
		var vistas := {}
		for x in range(-1,2):
			for z in range(-1,2):
				for caja: Caja in _indice.get(region+Vector2i(x,z),[]):
					if not vistas.has(caja):
						vistas[caja] = true
						obstaculos.append(caja)
	else:
		for o in obras:
			if o.etapa>=2 and o.p.distance_squared_to(ultimo_centro)<36.*36.:
				var caja := Caja.new(o.p,Vector2.from_angle(o.giro),o.tam*.5)
				caja.base = _altura(o.p)
				caja.altura = 4.5
				obstaculos.append(caja)


func puede_colocar(caja: Caja) -> bool:
	if ciudad and _revision!=ciudad.revision:
		_indexar()
	var region := Vector2i((caja.centro/CELDA).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for otra: Caja in _indice.get(region+Vector2i(x,z),[]):
				if (otra.obra.is_empty() or otra.obra.etapa>=3) and caja.separacion(otra)!=Vector2.ZERO:
					return false
	if arboles.is_valid():
		for p: Vector2 in arboles.call(caja.centro,caja.radio+1.):
			if caja.separacion(Caja.new(p,Vector2.RIGHT,Vector2(.22,.22)))!=Vector2.ZERO:
				return false
	return true


func _superficie() -> void:
	if coche.centro.distance_squared_to(_suelo)<2.25:
		return
	_suelo = coche.centro
	var distancia := mapa.distancia(_suelo.x,_suelo.y)
	firme = distancia<4.1
	if not firme and ciudad:
		var via: Dictionary = ciudad.cerca(_suelo)
		if via.id>0:
			var calle: Dictionary = ciudad.vias[via.id]
			firme = calle.tipo!="Tierra" and via.d<float(calle.calzada)*.5


func avanzar(dt: float) -> void:
	_entorno()
	_superficie()
	var velocidad_previa := velocidad.dot(coche.eje)
	var eje_previo := coche.eje
	impacto *= exp(-dt*8.)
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
	var longitudinal := velocidad.dot(coche.eje)
	var inclinacion := clampf((longitudinal-velocidad_previa)/dt*.005,-.068,.045)
	var lateral := clampf(eje_previo.angle_to(coche.eje)*longitudinal/dt*.012,-.085,.085)
	cabeceo = lerpf(cabeceo,inclinacion-impacto*.035,1.-exp(-dt*8.))
	balanceo = lerpf(balanceo,lateral,1.-exp(-dt*7.))
	retroceso = longitudinal<-.45
	rueda_giro = wrapf(rueda_giro+longitudinal*dt/_radio_rueda,-PI,PI)


func _motor(dt: float) -> void:
	var longitudinal := velocidad.dot(coche.eje)
	var rapidez := absf(longitudinal)
	volante = move_toward(volante,giro,dt*(5.8 if is_zero_approx(giro) else 4.7)/sqrt(_peso))
	var limite_giro := 1.53/(1.+.046*rapidez)*lerpf(.73,1.,float(firme))
	var tasa := minf(rapidez/_radio,limite_giro)
	coche.eje = coche.eje.rotated(signf(longitudinal)*volante*tasa*dt*(1.19 if mano else 1.))
	frenando = mano or gas*longitudinal<-.22
	var maxima := (_vmax if gas>0. else 6.8+2.1/_peso)*lerpf(.61,1.,float(firme))
	var meta := 0. if mano or frenando else maxima*gas
	var impulso := (1.05 if firme else 2.1)+.0032*rapidez*rapidez
	if mano:
		impulso = _freno*1.22
	elif frenando:
		impulso = _freno*lerpf(.68,1.,clampf(rapidez/7.,0.,1.))
	elif not is_zero_approx(gas):
		impulso = _aceleracion*(1. if gas>0. else .64)*maxf(.14,1.-.91*pow(minf(rapidez/maxima,1.),1.5))
	var avance := move_toward(velocidad.dot(coche.eje),meta,impulso*dt)
	if not mano and (absf(avance)>.18 or not is_zero_approx(gas)):
		avance += pose.basis.z.y*3.3*dt
	var adherencia := (3.1 if mano else (11.8 if firme else 6.1))/sqrt(_peso)
	var lateral := velocidad.slide(coche.eje)*exp(-adherencia*dt)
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
	if (not otra.obra.is_empty() and otra.obra.etapa<3) or pose.origin.y>otra.base+otra.altura+.15:
		return
	var separacion := coche.separacion(otra)
	if separacion!=Vector2.ZERO:
		# Sólo se pierde el impulso hacia el obstáculo. Permite salir en reversa.
		coche.centro += separacion
		var normal := separacion.normalized()
		var golpe := minf(0.,velocidad.dot(normal))
		impacto = maxf(impacto,clampf(-golpe/8.,0.,1.))
		velocidad -= normal*golpe
