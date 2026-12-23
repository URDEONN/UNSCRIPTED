extends RefCounted
## Estado lógico. La abscisa en el eje es circular y aumenta con sentido +1.

const Mapa = preload("res://world/generation/comarca.gd")
const LARGOS := [3.96,4.68,4.75,5.36,5.88,8.64]
const BATALLAS := [2.48,2.76,2.81,3.21,3.45,5.15]
const PASO := 1.0/30.0

class Vehiculo:
	var id: int
	var tipo: int
	var sentido: int
	var lider: int
	var s: float
	var avance: float
	var velocidad: float
	var deseada: float
	var aceleracion: float
	var freno: float
	var frenando: bool
	var margen: float
	var separacion: float
	var estado := "crucero"
	var orientacion: Vector3
	var recorrido := 0.0
	var bloqueador := -1
	var espera := 0.
	var objetivo_libre := 0.
	var motivo := ""
	var ultimo_progreso := 0.
	var referencia := 0.
	var replanes := 0
	var cruce := INF
	var cediendo := -1

	# Hueco entre parachoques. Reacción, reserva creciente con la velocidad
	# y diferencia de frenado sólo al aproximarse al líder.
	func distancia_objetivo(vel_lider: float) -> float:
		var base := 5.8 if tipo==5 else 4.45
		var reaccion := .68+clampf(margen-1.35,-.25,.25)*.35
		var cierre := maxf(0.,velocidad-vel_lider)*velocidad/(2.*freno)
		return base+velocidad*(reaccion+.045*velocidad)+cierre

var flota: Array[Vehiculo] = []
var mapa: Mapa
var resto := 0.0
var limite: float
var minima := INF
var reloj := 0.
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
var desvio: Desvio:
	set(valor):
		desvio = valor
		if desvio:
			desvio.largos = LARGOS
			desvio.batallas = BATALLAS
			desvio.flota = flota


func _init(m: Mapa, cantidad := 28, kmh := 64.0) -> void:
	mapa = m
	limite = kmh/3.6
	var rng := RandomNumberGenerator.new()
	rng.seed = mapa.semilla+151
	for signo: int in [1,-1]:
		var inicio := flota.size()
		for i in cantidad:
			var v := Vehiculo.new()
			v.id = flota.size()
			v.sentido = signo
			v.tipo = (i*5+(0 if signo==1 else 1))%6
			v.lider = inicio+(i+1)%cantidad
			var desfase := -0.7 if signo==1 else 7.0
			v.s = fposmod(signo*(i*mapa.longitud/cantidad-desfase),mapa.longitud)
			v.deseada = limite*rng.randf_range(.87,1.05)*(.79 if v.tipo==5 else 1.0)
			v.velocidad = v.deseada*.82
			v.freno = 3.4 if v.tipo==5 else 4.4
			v.margen = rng.randf_range(1.12,1.61)
			v.orientacion = direccion(v,v.s)
			flota.append(v)
	for v in flota:
		v.separacion = distancia(v)


func distancia(v: Vehiculo) -> float:
	var otro := flota[v.lider]
	if otro==v:
		return mapa.longitud-LARGOS[v.tipo]
	return fposmod((otro.s-v.s)*v.sentido,mapa.longitud)-(LARGOS[v.tipo]+LARGOS[otro.tipo])*.5


func direccion(v: Vehiculo, s: float) -> Vector3:
	var b: float = BATALLAS[v.tipo]*.5*v.sentido
	return (mapa.carril(s+b,v.sentido)-mapa.carril(s-b,v.sentido)).normalized()


func pose(v: Vehiculo,anticipar := true) -> Transform3D:
	if desvio and desvio.urbanos.has(v.id):
		return desvio.urbanos[v.id].pose(mapa)
	var s := v.s+v.sentido*v.avance*resto/PASO if anticipar else v.s
	return Transform3D(Basis.looking_at(direccion(v,s),Vector3.UP),mapa.carril(s,v.sentido))


func avanzar(dt: float) -> void:
	resto += dt
	while resto+1e-10>=PASO:
		_paso()
		resto -= PASO


func _paso() -> void:
	reloj += PASO
	if desvio and desvio.paso(flota,PASO):
		ordenar()
	# Leer todos los líderes antes de modificar sus velocidades.
	for v in flota:
		if desvio and desvio.urbanos.has(v.id):
			continue
		var otro := flota[v.lider]
		var libre := distancia(v)
		v.separacion = libre
		minima = minf(minima,libre)
		var previsto := mapa.eje(v.s+v.sentido*21.0)-mapa.eje(v.s+v.sentido*10.0)
		var curva := v.orientacion.angle_to(previsto)
		var objetivo := v.deseada*clampf(1.06-curva*.62,.52,1.)
		v.bloqueador = -1
		v.motivo = ""
		v.cruce = INF
		if desvio and not desvio.reservas.is_empty():
			objetivo = minf(objetivo,desvio.limite_cruce(v))
		else:
			v.cediendo = -1
		var seguro := v.distancia_objetivo(otro.velocidad)+minf(curva,1.)*v.velocidad*.12
		v.objetivo_libre = seguro
		var seguir := otro.velocidad+(libre-seguro)*.49
		v.estado = "seguimiento" if seguir<objetivo else ("curva" if objetivo<v.deseada else "crucero")
		if seguir<objetivo:
			v.bloqueador = v.lider
			v.motivo = "líder"
		elif v.cruce<INF:
			v.estado = "ceda el paso"
		var acelerar := 1.18 if v.tipo==5 else 2.1
		v.aceleracion = clampf((minf(objetivo,seguir)-v.velocidad)*1.45,-v.freno,acelerar)
		v.frenando = v.aceleracion<-.55
	for v in flota:
		if desvio and desvio.urbanos.has(v.id):
			_progreso(v)
			continue
		v.velocidad = clampf(v.velocidad+v.aceleracion*PASO,0,maxf(0,v.separacion-1.6)/PASO)
		v.velocidad = minf(v.velocidad,v.cruce/PASO)
		v.avance = PASO*v.velocidad
		v.recorrido += v.avance
		v.s = fposmod(v.s+v.sentido*v.avance,mapa.longitud)
		v.orientacion = direccion(v,v.s)
		_progreso(v)
	if desvio and not desvio.finalizadas.is_empty():
		for n: Vector2i in desvio.finalizadas:
			desvio.reservas.erase(n)
		desvio.finalizadas.clear()


func _progreso(v: Vehiculo) -> void:
	if v.recorrido-v.referencia>=.25:
		v.referencia = v.recorrido
		v.ultimo_progreso = reloj
		v.espera = 0.
	elif v.velocidad<.1:
		v.espera += PASO


func ordenar() -> void:
	for signo: int in [-1,1]:
		var carril: Array[Vehiculo] = []
		for v in flota:
			if v.sentido==signo and not desvio.urbanos.has(v.id):
				carril.append(v)
		carril.sort_custom(func(a: Vehiculo,b: Vehiculo) -> bool: return a.s*signo<b.s*signo)
		for i in carril.size():
			carril[i].lider = carril[(i+1)%carril.size()].id
