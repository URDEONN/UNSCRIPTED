extends RefCounted
## Observador independiente. Rectángulos orientados de referencia y reloj de progreso.
const Trafico = preload("res://simulation/vehicles/transito.gd")
var t: Trafico
var anteriores := {}
var contactos := 0
var saltos := 0
var espera_max := 0.
var colas: Array[float] = []
var tiempos: Array[float] = []
var accesos := 0
var inicio := {}
var primero := {}
var iniciales := []
var duracion := 0
var total_us := 0
var sin_ruta := 0
var ultimo := 0
var sin_avance := 0
var max_sin_avance := 0
var espera_actual := 0.
var distancia := 0.
var memoria := 0
var atascos := 0

func _init(trafico: Trafico) -> void:
	t = trafico
	accesos = t.desvio.completos
	for u in t.flota:
		inicio[u.id] = u.recorrido
		iniciales.append([u.id,u.tipo,u.sentido])
	_muestra(0)
	memoria = OS.get_static_memory_usage()

func _contacto(a: Vector2,b: Vector2,delta: Vector2,la: float,lb: float) -> bool:
	for eje: Vector2 in [a,b,a.orthogonal(),b.orthogonal()]:
		var borde := absf(eje.dot(a))*la*.5+absf(eje.dot(b))*lb*.5
		borde += .9*(absf(eje.cross(a))+absf(eje.cross(b)))
		if absf(delta.dot(eje))>borde:
			return false
	return true

func _muestra(tick: int) -> void:
	var urbanos := t.desvio.urbanos
	var puntos := {}
	for u in t.flota:
		if not urbanos.has(u.id) and not anteriores.has(u.id):
			continue
		var p: Vector2
		if urbanos.has(u.id):
			p = urbanos[u.id].punto
		else:
			var r := t.mapa.carril(u.s,u.sentido)
			p = Vector2(r.x,r.z)
		if anteriores.has(u.id):
			var salto := p.distance_to(anteriores[u.id].p)
			var paso: float = u.recorrido-anteriores[u.id].s
			if salto>paso+.35:
				saltos += 1
				if saltos<=3:
					print("SALTO ",tick," #",u.id," ",salto," / ",paso," ",p)
		if urbanos.has(u.id):
			puntos[u.id] = {p=p,s=u.recorrido}
	anteriores = puntos
	for v in urbanos.values():
		for u in t.flota:
			if u.id==v.coche:
				continue
			var p: Vector2
			var eje: Vector2
			if urbanos.has(u.id):
				if u.id<v.coche:
					continue
				p = urbanos[u.id].punto
				eje = urbanos[u.id].direccion
			else:
				var centro := t.mapa.eje(u.s)
				if v.punto.distance_squared_to(Vector2(centro.x,centro.z))>144.:
					continue
				var r := t.mapa.carril(u.s,u.sentido)
				p = Vector2(r.x,r.z)
				eje = Vector2(u.orientacion.x,u.orientacion.z).normalized()
			if p.distance_squared_to(v.punto)<100. and _contacto(v.direccion,eje,p-v.punto,v.largo,Trafico.LARGOS[u.tipo]):
				contactos += 1
				if contactos<=5:
					print("CONTACTO ",tick," #",v.coche," con ",u.id," ",v.punto," ",p," ",v.indice," ",v.tramos[v.indice].id," ",u.estado," ",v.direccion," ",eje)

func segundo() -> void:
	var antes := distancia
	for i in 10:
		var inicio_us := Time.get_ticks_usec()
		t.avanzar(.1)
		var us := Time.get_ticks_usec()-inicio_us
		tiempos.append(us/3.)
		total_us += us
		_muestra(duracion*30+i*3+3)
	duracion += 1
	espera_actual = 0.
	distancia = 0.
	for u in t.flota:
		var avance: float = u.recorrido-inicio[u.id]
		if avance>=1. and not primero.has(u.id):
			primero[u.id] = duracion
		distancia += avance
		espera_actual = maxf(espera_actual,u.espera)
		sin_ruta += int(u.estado=="sin ruta")
	espera_max = maxf(espera_actual,espera_max)
	colas.append(espera_actual)
	sin_avance = sin_avance+1 if distancia-antes<.1 else 0
	max_sin_avance = maxi(max_sin_avance,sin_avance)
	if sin_avance==10:
		atascos += 1

func resultado() -> bool:
	var d := t.desvio
	var ok := t.flota.size()==iniciales.size()
	for u in t.flota:
		ok = ok and [u.id,u.tipo,u.sentido]==iniciales[u.id]
	tiempos.sort()
	colas.sort()
	print("RESUMEN ",duracion," s, ",t.flota.size()," veh, progreso ",primero.size()," retornos ",d.completos-accesos,
		" max_espera ",espera_max," p95_max ",colas[int(colas.size()*.95)]," ciclos ",d.bloqueos," recuperaciones ",d.recuperaciones,
		" sin_avance_s ",max_sin_avance," sin_ruta ",sin_ruta," mínimo_rural ",t.minima," contactos ",contactos," saltos ",saltos,
		" paso_us ",total_us/float(duracion*30)," p95_us ",tiempos[int(tiempos.size()*.95)]," max_us ",tiempos.back(),
		" plan_us ",d.plan_us," arbitraje_us/paso ",d.arbitraje_us/float(duracion*30)," diagnostico_us/paso ",d.diagnostico_us/float(duracion*30),
		" MiB ",OS.get_static_memory_usage()/1048576.," delta_MiB ",(OS.get_static_memory_usage()-memoria)/1048576.)
	return ok and contactos==0 and saltos==0 and t.minima>0 and sin_ruta==0 and atascos==0 and (duracion<120 or (primero.size()==iniciales.size() and d.completos>accesos and espera_actual<90.))
