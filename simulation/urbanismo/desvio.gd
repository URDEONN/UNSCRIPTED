extends RefCounted
## Coordinación local de los viajes entre accesos del circuito rural.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Viaje = preload("res://simulation/urbanismo/viaje.gd")
var ciudad: Ciudad
var urbanos := {}
var planes := {}
var cierres := {}
var conflictos := {}
var reservas := {}
const DETENCION := 13.
# El vehículo detenido en la línea deja libre el cruce para la siguiente salida.
const RADIO_LIBRE := DETENCION-.05
var flota: Array
var largos: Array
var batallas: Array
var viajes := 0
var completos := 0
var longitud_recorrida := 0.
var recalculos := 0
var sin_ruta := 0
var revision := -1
var plan_us := 0
var activo: bool:
	get: return not urbanos.is_empty()
var coche: int:
	get: return urbanos.keys()[0] if activo else -1
var demora: float:
	get:
		var mayor := 0.
		for viaje: Viaje in urbanos.values():
			if viaje.indice>=viaje.tramos.size()-2:
				mayor = maxf(mayor,viaje.espera)
		return mayor

func _init(c: Ciudad) -> void:
	ciudad = c
	c.ocupacion = ocupada
	c.cambio.connect(_cambio)

func _cambio(o: Dictionary,_alta: bool) -> void:
	if o.clase=="via":
		if not _alta:
			cierres.erase(o.id)
		revisar()

func revisar() -> void:
	if revision==ciudad.red.revision:
		return
	revision = ciudad.red.revision
	planes.clear()
	conflictos.clear()
	for v: Viaje in urbanos.values():
		if v.vigente(ciudad.red):
			continue
		_recalcular(v)

func _opciones(id: String,tipo: int,signo: int) -> Array:
	var clave := id+str(tipo==5)+str(signo)
	if not planes.has(clave):
		var t := Time.get_ticks_usec()
		planes[clave] = ciudad.red.caminos(id,tipo,signo)
		plan_us += Time.get_ticks_usec()-t
	return planes[clave]

func nuevo(id: int,ids: Array) -> Viaje:
	var tipo: int = flota[id].tipo
	return Viaje.new(id,ids,ciudad.red,ciudad.mapa,largos[tipo],batallas[tipo])

func _recalcular(v: Viaje) -> void:
	var unidad = flota[v.coche]
	var red := ciudad.red
	var mejor := INF
	var elegido: Viaje
	# Proyectar en el mismo sentido. El carril opuesto puede quedar a sólo 3 m.
	for n: Vector2i in red.accesos:
		var inicio := red.rural(n,true,unidad.sentido)
		for ids: Array in _opciones(inicio,unidad.tipo,unidad.sentido):
			var candidato := nuevo(v.coche,ids)
			var s := candidato.ruta.get_closest_offset(v.punto)
			candidato.distancia = s
			candidato.actualizar()
			var d := v.punto.distance_to(candidato.punto)
			if d>1.6 or candidato.direccion.dot(v.direccion)<.1:
				continue
			var coste := d+1.-candidato.direccion.dot(v.direccion)
			if candidato.destino!=v.destino:
				coste += .25
			if coste<mejor:
				mejor = coste
				elegido = candidato
	recalculos += 1
	if elegido:
		urbanos[v.coche] = elegido
	else:
		# Por ejemplo, se ha demolido el único acceso de una isla.
		var cercano := INF
		var carril := {}
		for c: Dictionary in red.carriles.values():
			var distancia := v.punto.distance_to(c.eje.get_closest_point(v.punto))
			if distancia<cercano:
				cercano = distancia
				carril = c
		v.inmovilizar(v.punto,v.direccion,carril)
		unidad.velocidad = 0.
		unidad.estado = "sin ruta"
		sin_ruta += 1

func ocupada(id: int) -> bool:
	if id<=0 or not ciudad.vias.has(id):
		return false
	var via: Dictionary = ciudad.vias[id]
	for v: Viaje in urbanos.values():
		for i in range(-2,3):
			var p := v.punto+v.direccion*(i*v.largo*.25)
			if p.distance_to(via.curva.get_closest_point(p))<=via.ancho*.5+1.05:
				return true
	return false

func libre(s: float,radio: float,propio: int) -> bool:
	var l := ciudad.mapa.longitud
	for v in flota:
		if v.id!=propio and not urbanos.has(v.id) and absf(wrapf(v.s-s,-l*.5,l*.5))<radio:
			return false
	return true

func _ingresar(n: Vector2i,s: float) -> bool:
	var l := ciudad.mapa.longitud
	for v in flota:
		if urbanos.has(v.id):
			continue
		var d := fposmod((s-v.s)*v.sentido,l)
		if d<4.45 or d>5.1 or not libre(s,RADIO_LIBRE,v.id):
			continue
		var posibles := _opciones(ciudad.red.rural(n,true,v.sentido),v.tipo,v.sentido)
		if posibles.is_empty():
			continue
		for otro: Viaje in urbanos.values():
			if otro.punto.distance_to(Vector2(n))<12. or (otro.reservado and otro.tramos.back().g.nodo==n):
				return false
		var ids := _disponible(posibles)
		if ids.is_empty():
			continue
		var viaje := nuevo(v.id,ids)
		urbanos[v.id] = viaje
		viajes += 1
		return true
	return false

func _disponible(posibles: Array) -> Array:
	for offset in posibles.size():
		var ids: Array = posibles[(viajes+offset)%posibles.size()]
		var abierta := true
		for id: String in ids:
			if cierres.has(ciudad.red.carriles[id].via):
				abierta = false
				break
		if abierta:
			return ids
	return []

func _conflicto(a: Dictionary,b: Dictionary) -> bool:
	if a.nodo!=b.nodo:
		return false
	if a.hasta==b.hasta or a.desde==b.desde:
		return true
	var key: String = a.id+"|"+b.id
	if not conflictos.has(key):
		conflictos[key] = false
		# Una carrocería larga barre más ancho que su eje al doblar.
		var ancho := 4.2 if maxf(a.giro,b.giro)>.45 else 2.55
		for p: Vector2 in a.eje.get_baked_points():
			if p.distance_to(b.eje.get_closest_point(p))<ancho:
				conflictos[key] = true
				break
	return conflictos[key]

func _paso_libre(v: Viaje,k: int) -> bool:
	var giro: Dictionary = v.tramos[k].g
	var salida: Vector2 = v.ruta.sample_baked(v.tramos[k].hasta)
	for otro: Viaje in urbanos.values():
		if otro==v or otro.punto.distance_squared_to(Vector2(giro.nodo))>400:
			continue
		if otro.detenido:
			if otro.punto.distance_to(salida)<otro.largo+2:
				return false
			continue
		var j := otro.siguiente_giro()
		var t: Dictionary = otro.tramos[j]
		if otro.tramos[otro.indice].id==giro.hasta and otro.punto.distance_to(salida)<otro.largo+2:
			return false
		if not _conflicto(giro,t.g):
			continue
		if otro.indice==j or otro.retenido:
			return false
		if t.desde-otro.distancia<5:
			var ventaja: float = otro.espera-v.espera+float(t.g.prioridad-giro.prioridad)*1.5
			if ventaja>.01 or (absf(ventaja)<=.01 and otro.coche<v.coche):
				return false
	return true

func _limite(v: Viaje,dt: float) -> float:
	var margen := INF
	var i := v.siguiente_giro()
	var t: Dictionary = v.tramos[i]
	var d: float = t.desde-v.distancia
	var parada := v.largo*.5+(2.1 if i==v.tramos.size()-1 else .45)
	if d>0 and d<22 and not v.retenido:
		if i==v.tramos.size()-1 and not v.reservado and d<9:
			var centro: float = ciudad.red.accesos[t.g.nodo]
			v.reservado = libre(centro,RADIO_LIBRE,v.coche)
		var permiso: bool = i!=v.tramos.size()-1 or v.reservado
		if permiso and d<=parada+3.5 and _paso_libre(v,i):
			v.retenido = true
		if not v.retenido:
			margen = maxf(0.,d-parada)
	for otro: Viaje in urbanos.values():
		if v==otro or otro.punto.distance_squared_to(v.punto)>625:
			continue
		var delta := otro.punto-v.punto
		var delante := delta.dot(v.direccion)
		if delante<=0 or absf(delta.cross(v.direccion))>2.35:
			continue
		if otro.direccion.dot(v.direccion)>.45:
			margen = minf(margen,maxf(0,delante-(v.largo+otro.largo)*.5-1.25))
	if margen<.5:
		v.espera += dt
	else:
		v.espera = 0
	return margen

func paso(unidades: Array,dt: float) -> bool:
	flota = unidades
	revisar()
	var cambio := false
	for n: Vector2i in ciudad.red.accesos:
		if _ingresar(n,ciudad.red.accesos[n]):
			cambio = true
	for v: Viaje in urbanos.values():
		var u = flota[v.coche]
		if v.detenido:
			u.frenando = true
			continue
		var espacio := _limite(v,dt)
		var meta := minf(v.objetivo(),sqrt(7.*espacio))
		if v.reservado:
			meta = minf(meta,4.6)
		var antes: float = u.velocidad
		u.velocidad = minf(espacio/dt,move_toward(antes,meta,dt*(6. if antes>meta else 2.25)))
		u.separacion = minf(espacio,ciudad.mapa.longitud)
		u.aceleracion = (u.velocidad-antes)/dt
		u.frenando = u.aceleracion<-.55 or v.espera>0
		u.estado = "sin ruta" if v.detenido else ("ceda el paso" if v.espera>0 else "desvío")
		var avance := minf(v.ruta.get_baked_length()-v.distancia,u.velocidad*dt)
		v.distancia += avance
		u.recorrido += avance
		longitud_recorrida += avance
		var anterior := v.indice
		v.actualizar()
		if anterior!=v.indice and v.tramos[v.indice].g.is_empty():
			v.retenido = false
		u.orientacion = -v.pose(ciudad.mapa).basis.z
		if v.distancia>=v.ruta.get_baked_length()-.0001:
			u.s = v.regreso
			u.avance = 0.
			urbanos.erase(v.coche)
			completos += 1
			cambio = true
	reservas.clear()
	for v: Viaje in urbanos.values():
		if v.detenido:
			continue
		if v.distancia<v.tramos[0].hasta+4.:
			reservas[v.tramos[0].g.nodo] = v
		if v.reservado or (v.indice>=v.tramos.size()-2 and v.espera>1.):
			var n: Vector2i = v.tramos.back().g.nodo
			if v.reservado or not reservas.has(n):
				reservas[n] = v
	return cambio

func limite_cruce(v: RefCounted) -> float:
	var limite := INF
	for n: Vector2i in reservas:
		var viaje: Viaje = reservas[n]
		var d := fposmod((ciudad.red.accesos[n]-v.s)*v.sentido,ciudad.mapa.longitud)
		if d>85:
			continue
		if viaje.reservado or viaje.indice<2:
			limite = minf(limite,sqrt(6.*maxf(0,d-DETENCION)))
		else:
			if not viaje.cedentes.has(v.id):
				viaje.cedentes[v.id] = d>18.+v.velocidad*v.velocidad/(2.*v.freno)
			if viaje.cedentes[v.id]:
				limite = minf(limite,sqrt(6.*maxf(0,d-17.)))
	return limite

func margen_rural(v: RefCounted) -> float:
	var margen := INF
	for n: Vector2i in reservas:
		var viaje: Viaje = reservas[n]
		if viaje.reservado or viaje.indice<2 or viaje.cedentes.get(v.id,false):
			var d := fposmod((ciudad.red.accesos[n]-v.s)*v.sentido,ciudad.mapa.longitud)
			margen = minf(margen,maxf(0,d-(DETENCION if viaje.reservado or viaje.indice<2 else 17.)))
	return margen
