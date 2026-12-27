extends RefCounted
## Coordinación local de los viajes entre accesos del circuito rural.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Viaje = preload("res://simulation/urbanismo/viaje.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
var ciudad: Ciudad
var urbanos := {}
var libres: Dictionary[int,Transform3D] = {}
var planes := {}
var cierres := {}
var conflictos := {}
var reservas := {}
# Longitud necesaria para la trasera, incluido el parachoques de la malla.
const RESGUARDO := .22
const LINEA := 15.
var ciclos := {}
var eventos: Array[Dictionary] = []
var ultimos := {}
var sin_causa := {}
var desde_permiso := {}
var bloqueos := 0
var recuperaciones := 0
var arbitraje_us := 0
var diagnostico_us := 0
var pasos := 0
var suspendidos := {}
var verificando := {}
var sentidos := {}
var zonas := {}
var ocupantes := {}
var finalizadas: Array[Vector2i] = []
var flota: Array
var largos: Array
var batallas: Array
var viajes := 0
var completos := 0
var longitud_recorrida := 0.
var recalculos := 0
var sin_ruta := 0
var revision := -1
var carriles_previos := {}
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
	c.red.cierres = cierres
	c.puede_convertir = permite
	c.validar_union = validar_union
	c.cambio.connect(_cambio)

# Un eje recto se puede dividir bajo un coche. No se puede sustituir el
# retorno que está ejecutando, ni cambiar la tangente bajo la carrocería.
func validar_union(nueva: Dictionary) -> String:
	for v: Viaje in urbanos.values():
		if v.detenido or not nueva.caja.grow(v.largo).has_point(v.punto):
			continue
		var tramo: Dictionary = v.tramos[v.indice]
		var eje: Curve2D = nueva.curva
		var distancia := v.punto.distance_to(eje.get_closest_point(v.punto))
		if distancia>v.largo*.5+5.:
			continue
		var giro: Dictionary = v.tramos[v.siguiente_giro()].g
		var curva: bool = ciudad.vias[tramo.via].control.is_finite()
		if not tramo.g.is_empty() or curva or (giro.vuelta and Vector2(giro.nodo).distance_to(v.punto)<v.largo*.5+5.):
			return "El vehículo #%d está maniobrando. Espera a que despeje la unión."%v.coche
	return ""

func permite(futura: RefCounted) -> bool:
	for v: Viaje in urbanos.values():
		if v.detenido:
			continue
		var u = flota[v.coche]
		var tramo: Dictionary = v.tramos[v.indice]
		var id: String = tramo.id if tramo.g.is_empty() else tramo.g.hasta
		if not futura.compatible(id,u.tipo):
			return false
		if futura.carriles[id].via and futura.desde_carril(id,u.tipo,u.sentido).is_empty():
			return false
	return true

func cerrar(id: int,cierre: bool) -> void:
	if id<=0 or not ciudad.vias.has(id) or cierres.has(id)==cierre:
		return
	if cierre:
		cierres[id] = true
	else:
		cierres.erase(id)
	ciudad.red.conectividad()
	planes.clear()
	for v: Viaje in urbanos.values():
		if v.detenido:
			_recalcular(v)
			continue
		if not cierre:
			continue
		var tramo: Dictionary = v.tramos[v.indice]
		if tramo.via==id or (not tramo.g.is_empty() and ciudad.red.carriles[tramo.g.hasta].via==id):
			continue
		for i in range(v.indice+1,v.tramos.size()):
			if v.tramos[i].via==id:
				_recalcular(v)
				break

func _cambio(o: Dictionary,_alta: bool) -> void:
	if o.clase=="via":
		if not _alta and not ciudad.vias.has(o.id):
			cierres.erase(o.id)
		revisar()

func revisar() -> void:
	if revision==ciudad.red.revision:
		return
	revision = ciudad.red.revision
	planes.clear()
	conflictos.clear()
	reservas.clear()
	sentidos.clear()
	_agrupar()
	for v: Viaje in urbanos.values():
		if v.vigente(ciudad.red):
			v.revision = revision
			continue
		_recalcular(v)
	carriles_previos = ciudad.red.carriles
	_arbitrar()

func _opciones(id: String,tipo: int,signo: int) -> Array:
	var clave := id+str(Cat.es_pesado(tipo))+str(signo)
	if not planes.has(clave):
		var t := Time.get_ticks_usec()
		planes[clave] = ciudad.red.caminos(id,tipo,signo)
		plan_us += Time.get_ticks_usec()-t
	return planes[clave]

func nuevo(id: int,ids: Array) -> Viaje:
	var tipo: int = flota[id].tipo
	return Viaje.new(id,ids,ciudad.red,ciudad.mapa,largos[tipo],batallas[tipo])

func retirar(id: int) -> Viaje:
	var anterior: Viaje = urbanos.get(id)
	urbanos.erase(id)
	for zona: Vector2i in ocupantes.keys():
		if ocupantes[zona]==id:
			ocupantes.erase(zona)
	for nodo: Vector2i in reservas.keys():
		if reservas[nodo].coche==id:
			reservas.erase(nodo)
	desde_permiso.erase(id)
	suspendidos.erase(id)
	verificando.erase(id)
	return anterior

# Reconstruir la secuencia sobre los intervalos de la misma vía y pista.
# Al partir o fusionar un intervalo cambian sus extremos y por tanto su ID.
func _migrar(v: Viaje) -> Viaje:
	if v.detenido or v.revision==revision or carriles_previos.is_empty():
		return null
	var red := ciudad.red
	var ids := []
	for id: String in v.ids:
		if not carriles_previos.has(id):
			return null
		var viejo: Dictionary = carriles_previos[id]
		var partes := []
		if red.carriles.has(id):
			partes.append(id)
		elif not viejo.via:
			var entrada: bool = id==v.ids.front()
			var nuevo_id := red.rural(viejo.fin if entrada else viejo.inicio,entrada,viejo.signo)
			if nuevo_id:
				partes.append(nuevo_id)
		else:
			for c: Dictionary in red.carriles.values():
				if c.via==viejo.via and c.signo==viejo.signo and c.pista==viejo.pista and c.perfil==viejo.perfil and minf(c.hasta,viejo.hasta)-maxf(c.desde,viejo.desde)>.01:
					partes.append(c.id)
			partes.sort_custom(func(a: String,b: String) -> bool: return red.carriles[a].desde*viejo.signo<red.carriles[b].desde*viejo.signo)
		if partes.is_empty():
			return null
		for parte: String in partes:
			if not ids.is_empty() and ids.back()==parte:
				continue
			if not red.compatible(parte,flota[v.coche].tipo) or (not ids.is_empty() and not red.conectores.has(ids.back()+">"+parte)):
				return null
			ids.append(parte)
	if ids.size()<2:
		return null
	var resultado := nuevo(v.coche,ids)
	resultado.distancia = resultado.ruta.get_closest_offset(v.punto)
	resultado.actualizar()
	if resultado.punto.distance_to(v.punto)>.15 or resultado.direccion.dot(v.direccion)<.97:
		return null
	resultado.espera = v.espera
	return resultado

func _recalcular(v: Viaje) -> void:
	var unidad = flota[v.coche]
	if ocupantes.get(v.zona)==v.coche:
		ocupantes.erase(v.zona)
	var red := ciudad.red
	var mejor := INF
	var elegido := _migrar(v)
	# Proyectar en el mismo sentido. El carril opuesto puede quedar a sólo 3 m.
	for n: Vector2i in ([] if elegido else red.accesos.keys()):
		var inicio := red.rural(n,true,unidad.sentido)
		for ids: Array in _opciones(inicio,unidad.tipo,unidad.sentido):
			var candidato := nuevo(v.coche,ids)
			var s := candidato.ruta.get_closest_offset(v.punto)
			candidato.distancia = s
			candidato.actualizar()
			var d := v.punto.distance_to(candidato.punto)
			if d>.15 or candidato.direccion.dot(v.direccion)<.65:
				continue
			var actual: Dictionary = v.tramos[v.indice]
			if not v.detenido and not actual.g.is_empty() and candidato.tramos[candidato.indice].id!=actual.id:
				continue
			var coste := d+1.-candidato.direccion.dot(v.direccion)
			if candidato.destino!=v.destino:
				coste += .25
			if coste<mejor:
				mejor = coste
				elegido = candidato
	# Si se perdió el acceso original, buscar directamente desde el carril
	# ocupado. La tangente impide tomar la pista contraria en una curva.
	if not elegido:
		for c: Dictionary in red.carriles.values():
			if not c.via or c.via!=v.tramos[v.indice].via or c.eje.get_closest_point(v.punto).distance_to(v.punto)>.15:
				continue
			for ids: Array in red.desde_carril(c.id,unidad.tipo,unidad.sentido):
				var candidato := nuevo(v.coche,ids)
				candidato.distancia = c.eje.get_closest_offset(v.punto)
				candidato.actualizar()
				if candidato.direccion.dot(v.direccion)>.65:
					elegido = candidato
					break
			if elegido:
				break
	recalculos += 1
	unidad.replanes += 1
	_registrar(v.coche,"revalidación de ruta","proyectar en sentido compatible","ruta válida" if elegido else "sin salida")
	if elegido:
		elegido.retenido = not elegido.tramos[elegido.indice].g.is_empty()
		elegido.reservado = elegido.indice==elegido.tramos.size()-1
		urbanos[v.coche] = elegido
		_restaurar_zona(elegido)
		unidad.estado = "desvío"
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
	for t: Transform3D in libres.values():
		var p := Vector2(t.origin.x,t.origin.z)
		if p.distance_to(via.curva.get_closest_point(p))<=via.ancho*.5+1.05:
			return true
	for v: Viaje in urbanos.values():
		for i in range(-2,3):
			var p := v.punto+v.direccion*(i*v.largo*.25)
			if p.distance_to(via.curva.get_closest_point(p))<=via.ancho*.5+1.05:
				return true
	return false

func _distancia(a: float,b: float) -> float:
	return absf(_relativa(a-b))

func _relativa(d: float) -> float:
	var l := ciudad.mapa.longitud
	return d if ciudad.mapa.lineal else wrapf(d,-l*.5,l*.5)

func _delante(d: float) -> float:
	if ciudad.mapa.lineal:
		return d if d>=0. else INF
	return fposmod(d,ciudad.mapa.longitud)

func _vecina(n: Vector2i) -> Viaje:
	for m: Vector2i in reservas:
		var v: Viaje = reservas[m]
		var separacion := _distancia(ciudad.red.accesos[n],ciudad.red.accesos[m])
		# Mantener un hueco para dos líneas de detención y el vehículo largo.
		# Los accesos distantes pueden arbitrar simultáneamente.
		if separacion<2.*LINEA+2.*largos[5]+v.largo or (not _entrando(v) and separacion<120.):
			return v
	return null

func _interfiere(g: Dictionary,signo: int) -> bool:
	# La rama que no cruza la línea central sólo ocupa su propio sentido.
	var clave: String = g.id+str(signo)
	if not sentidos.has(clave):
		var red := ciudad.red
		var entrada := red.rural(g.nodo,true,signo)
		var salida := red.rural(g.nodo,false,signo)
		var recto: Dictionary = red.conectores.get(entrada+">"+salida,{})
		sentidos[clave] = recto.is_empty() or g.desde==entrada or g.hasta==salida
		if not sentidos[clave]:
			for p: Vector2 in g.eje.get_baked_points():
				var q: Vector2 = recto.eje.get_closest_point(p)
				# En un giro la esquina delantera barre más que el centro del eje.
				var s: float = g.eje.get_closest_offset(p)
				var frente: Vector2 = (g.eje.sample_baked(s+1.5)-g.eje.sample_baked(s-1.5)).normalized()
				if p.distance_to(q)<2.3+3.*absf(frente.dot(p.direction_to(q))):
					sentidos[clave] = true
					break
	return sentidos[clave]

func _obstaculo(s: float,g: Dictionary,propio: int) -> int:
	for u in flota:
		if u.id==propio or libres.has(u.id) or urbanos.has(u.id):
			continue
		var d := _distancia(u.s,s)
		# Radio medido hasta los parachoques. Dejar pasar al que ya no puede frenar.
		if d>=LINEA or not _interfiere(g,u.sentido):
			continue
		var umbral: float = 10.+largos[u.tipo]*.5
		if not urbanos.has(propio) and u.sentido!=flota[propio].sentido:
			# Para entrar al barrio basta que la cola opuesta haya despejado
			# el barrido del giro. No se ocupa su carril de salida.
			var pasado := _relativa((u.s-s)*u.sentido)
			if pasado>0:
				# Al girar, la cola del que entra barre hacia fuera. Incluir
				# ambos voladizos y el recorte del conector.
				umbral = 4.6+(largos[u.tipo]+largos[flota[propio].tipo])*.5+RESGUARDO
		if d<umbral:
			return u.id
	return -1

func _ingresar(n: Vector2i,s: float) -> bool:
	if _vecina(n):
		return false
	for v in flota:
		if libres.has(v.id) or urbanos.has(v.id):
			continue
		var d := _delante((s-v.s)*v.sentido)
		if d>6.:
			continue
		var entrada := ciudad.red.rural(n,true,v.sentido)
		var posibles := _opciones(entrada,v.tipo,v.sentido)
		if posibles.is_empty():
			continue
		var ids := _disponible(posibles)
		if ids.is_empty():
			continue
		var g: Dictionary = ciudad.red.conectores[entrada+">"+ids[1]]
		var inicio: Vector2 = g.eje.get_point_position(0)
		var centro := ciudad.mapa.via.get_closest_offset(Vector3(inicio.x,0,inicio.y))
		var falta := _relativa((centro-v.s)*v.sentido)
		if falta>maxf(.08,v.velocidad/30.) or falta<-.08 or _obstaculo(s,g,v.id)>=0:
			continue
		for otro: Viaje in urbanos.values():
			if otro.punto.distance_to(Vector2(n))<17. or (otro.reservado and otro.tramos.back().g.nodo==n):
				return false
		var viaje := nuevo(v.id,ids)
		# Si no cabe la carrocería entre ambas bocas, hay que poder
		# terminar también el segundo cruce antes de abandonar la ruta.
		if viaje.tramos[1].hasta-viaje.tramos[1].desde<viaje.largo+RESGUARDO+2.1:
			var siguiente: Dictionary = viaje.tramos[2].g
			if zonas.has(siguiente.nodo):
				if not _admitir_zona(viaje,2,zonas[siguiente.nodo]):
					continue
			elif not _paso_libre(viaje,2):
				continue
		# El primer tick cruza del circuito a la curva. Consumir primero
		# la porción rural en vez de avanzar un tick entero desde la boca.
		var origen := ciudad.mapa.carril(v.s,v.sentido)
		viaje.aproximacion = Vector2(origen.x,origen.z).distance_to(inicio)
		urbanos[v.id] = viaje
		reservas[n] = viaje
		viajes += 1
		return true
	return false

func _disponible(posibles: Array) -> Array:
	for offset in posibles.size():
		var ids: Array = posibles[(viajes+offset)%posibles.size()]
		var abierta := true
		var carga := 0
		# No asignar otra excursión hacia un acceso sin capacidad de descarga.
		for v: Viaje in urbanos.values():
			if v.detenido:
				continue
			if v.ids[-1]==ids[-1]:
				carga += 1
			if v.ids.size()>1 and v.ids[1]==ids[1] and v.distancia<28.:
				abierta = false
		if carga>=3 or not abierta:
			continue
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

# Si entre las bocas recortadas no caben un vehículo y su resguardo,
# nadie debe esperar allí. Las bocas contiguas comparten un permiso.
func _agrupar() -> void:
	zonas.clear()
	ocupantes.clear()
	var red := ciudad.red
	for n: Vector2i in red.cruces:
		if zonas.has(n) or red.accesos.has(n):
			continue
		var cola := [n]
		var vistos := {}
		while not cola.is_empty():
			var actual: Vector2i = cola.pop_back()
			if vistos.has(actual):
				continue
			vistos[actual] = true
			var cruce: Dictionary = red.cruces[actual]
			for id: String in cruce.entradas+cruce.salidas:
				var c: Dictionary = red.carriles[id]
				var vecino: Vector2i = c.inicio if c.fin==actual else c.fin
				if c.via and c.largo<10. and not red.accesos.has(vecino):
					cola.append(vecino)
		if vistos.size()>1:
			for vecino: Vector2i in vistos:
				zonas[vecino] = n
	for v: Viaje in urbanos.values():
		if not v.detenido and v.vigente(ciudad.red):
			_restaurar_zona(v)

func _restaurar_zona(v: Viaje) -> void:
	v.fin_zona = -1.
	for k in v.tramos.size():
		var t: Dictionary = v.tramos[k]
		if t.desde>v.distancia:
			break
		if not t.g.is_empty() and zonas.has(t.g.nodo) and t.hasta+v.largo*.5>=v.distancia:
			_tomar_zona(v,k,zonas[t.g.nodo])
			return
		if t.g.is_empty() and k>0 and k+1<v.tramos.size() and t.hasta>=v.distancia:
			var inicio: Vector2i = v.tramos[k-1].g.nodo
			if zonas.has(inicio) and zonas[inicio]==zonas.get(v.tramos[k+1].g.nodo):
				_tomar_zona(v,k+1,zonas[inicio])
				return

func _fin_zona(v: Viaje,k: int,zona: Vector2i) -> int:
	while k+2<v.tramos.size() and zonas.get(v.tramos[k+2].g.nodo)==zona:
		k += 2
	return k

func _tomar_zona(v: Viaje,k: int,zona: Vector2i) -> void:
	v.fin_zona = v.tramos[_fin_zona(v,k,zona)].hasta+v.largo*.5+.5
	v.zona = zona
	ocupantes[zona] = v.coche

func _admitir_zona(v: Viaje,k: int,zona: Vector2i) -> bool:
	if ocupantes.has(zona):
		if ocupantes[zona]==v.coche:
			return true
		flota[v.coche].bloqueador = ocupantes[zona]
		return false
	var t: Dictionary = v.tramos[_fin_zona(v,k,zona)]
	var salida := v.ruta.sample_baked(t.hasta)
	for otro: Viaje in urbanos.values():
		if otro!=v and otro.tramos[otro.indice].id==t.g.hasta and otro.punto.distance_to(salida)<(v.largo+otro.largo)*.5+5.:
			flota[v.coche].bloqueador = otro.coche
			return false
	_tomar_zona(v,k,zona)
	return true

func _paso_libre(v: Viaje,k: int) -> bool:
	var giro: Dictionary = v.tramos[k].g
	if zonas.has(giro.nodo):
		return _admitir_zona(v,k,zonas[giro.nodo])
	var salida: Vector2 = v.ruta.sample_baked(v.tramos[k].hasta)
	for otro: Viaje in urbanos.values():
		if otro==v or otro.punto.distance_squared_to(Vector2(giro.nodo))>400:
			continue
		if otro.detenido:
			if otro.punto.distance_to(salida)<otro.largo+2:
				flota[v.coche].bloqueador = otro.coche
				return false
			continue
		if otro.indice>0:
			var anterior: Dictionary = otro.tramos[otro.indice-1]
			if not anterior.g.is_empty() and otro.distancia-anterior.hasta<otro.largo*.5+RESGUARDO and (otro.indice!=1 or _entrando(otro)) and _conflicto(giro,anterior.g):
				flota[v.coche].bloqueador = otro.coche
				return false
		var j := otro.siguiente_giro()
		var t: Dictionary = otro.tramos[j]
		if otro.tramos[otro.indice].id==giro.hasta and otro.punto.distance_to(salida)<otro.largo+2:
			flota[v.coche].bloqueador = otro.coche
			return false
		if not _conflicto(giro,t.g):
			continue
		if otro.indice==j or otro.retenido:
			flota[v.coche].bloqueador = otro.coche
			return false
		if t.desde-otro.distancia<5 and not suspendidos.has(otro.coche):
			# Ambos candidatos deben leer la misma foto. Si el primero ya
			# sumó dt a su espera, los dos pueden creerse segundos en un empate.
			var ventaja: float = otro.espera_inicial-v.espera_inicial+float(t.g.prioridad-giro.prioridad)*1.5
			if ventaja>.01 or (absf(ventaja)<=.01 and otro.coche<v.coche):
				flota[v.coche].bloqueador = otro.coche
				return false
	return true

func _limite(v: Viaje,dt: float) -> float:
	var u = flota[v.coche]
	u.bloqueador = -1
	u.motivo = ""
	var margen := INF
	u.separacion = ciudad.mapa.longitud
	u.objetivo_libre = u.distancia_objetivo(u.velocidad)
	var i := v.siguiente_giro()
	var t: Dictionary = v.tramos[i]
	var d: float = t.desde-v.distancia
	var parada := v.largo*.5+(2.1 if i==v.tramos.size()-1 else .45)
	# En un nudo compuesto la esquina delantera de una furgoneta
	# que sale girando puede invadir la boca opuesta. Dejar un margen
	# lateral adicional en la aproximación, antes de entrar en la zona.
	if i>0 and i<v.tramos.size()-1 and zonas.has(t.g.nodo) and v.fin_zona<0.:
		var acceso: Dictionary = v.tramos[i-1]
		if acceso.hasta-acceso.desde>=v.largo+2.*RESGUARDO+3.:
			parada += RESGUARDO*2.+maxf(0.,v.largo-4.)*.2
	if d>0 and d<22 and not v.retenido:
		if d<=parada+3.5 and _paso_libre(v,i):
			if i==v.tramos.size()-1:
				var n: Vector2i = t.g.nodo
				var vecino := _vecina(n)
				if vecino and vecino!=v:
					u.bloqueador = vecino.coche
				else:
					u.bloqueador = _obstaculo(ciudad.red.accesos[n],t.g,v.coche)
					if u.bloqueador<0:
						v.reservado = true
						reservas[n] = v
				v.retenido = v.reservado
			else:
				v.retenido = true
		if not v.retenido:
			margen = maxf(0.,d-parada)
			u.motivo = "incorporación" if i==v.tramos.size()-1 else "cruce"
	for otro: Viaje in urbanos.values():
		if v==otro or otro.punto.distance_squared_to(v.punto)>625:
			continue
		var delta := otro.punto-v.punto
		var delante := delta.dot(v.direccion)
		if delante<=0 or absf(delta.cross(v.direccion))>2.35:
			continue
		if otro.direccion.dot(v.direccion)>.45:
			var libre := delante-(v.largo+otro.largo)*.5
			var lider = flota[otro.coche]
			var meta: float = u.distancia_objetivo(lider.velocidad)
			var reserva := minf(meta,maxf(1.6,libre-lider.velocidad*.4))
			var hueco := maxf(0.,libre-reserva)
			if libre<u.separacion:
				u.separacion = maxf(0.,libre)
				u.objetivo_libre = meta
			if hueco<margen:
				margen = hueco
				u.motivo = "líder"
				u.bloqueador = otro.coche
	if margen<.5:
		v.espera += dt
	else:
		v.espera = 0
	return margen

func paso(unidades: Array,dt: float) -> bool:
	flota = unidades
	revisar()
	var cambio := false
	pasos += 1
	var inicio := Time.get_ticks_usec()
	if pasos%30==0:
		_diagnosticar()
		diagnostico_us += Time.get_ticks_usec()-inicio
		inicio = Time.get_ticks_usec()
	_arbitrar()
	arbitraje_us += Time.get_ticks_usec()-inicio
	for n: Vector2i in ciudad.red.accesos:
		if _ingresar(n,ciudad.red.accesos[n]):
			cambio = true
	for solicitante: Viaje in urbanos.values():
		solicitante.espera_inicial = solicitante.espera
	for v: Viaje in urbanos.values():
		var u = flota[v.coche]
		if v.detenido:
			desde_permiso.erase(v.coche)
			if (pasos+v.coche*13)%150==0:
				_recalcular(v)
			u.motivo = "sin salida compatible"
			u.bloqueador = -1
			u.frenando = true
			continue
		var espacio := _limite(v,dt)
		if v.retenido or not v.tramos[v.indice].g.is_empty() or v.fin_zona>=0:
			if not desde_permiso.has(v.coche):
				desde_permiso[v.coche] = pasos
		else:
			desde_permiso.erase(v.coche)
		var meta := minf(v.objetivo(),sqrt(7.*espacio))
		if v.reservado:
			# La velocidad del conector ya limita los giros cerrados.
			meta = minf(meta,v.tramos.back().vel)
		var antes: float = u.velocidad
		u.velocidad = minf(espacio/dt,move_toward(antes,meta,dt*(6. if antes>meta else 2.25)))
		u.velocidad = minf(u.velocidad,u.limite_manual)
		if u.motivo!="líder":
			u.separacion = minf(espacio,ciudad.mapa.longitud)
		u.aceleracion = (u.velocidad-antes)/dt
		u.frenando = u.aceleracion<-.55 or v.espera>0
		u.estado = "sin ruta" if v.detenido else ("ceda el paso" if v.espera>0 else "desvío")
		var avance := minf(v.ruta.get_baked_length()-v.distancia,u.velocidad*dt)
		v.distancia += maxf(0.,avance-v.aproximacion)
		v.aproximacion = 0.
		u.recorrido += avance
		longitud_recorrida += avance
		var anterior := v.indice
		v.actualizar()
		if v.fin_zona>=0. and v.distancia>=v.fin_zona:
			if ocupantes.get(v.zona)==v.coche:
				ocupantes.erase(v.zona)
			v.fin_zona = -1.
		if anterior!=v.indice and v.tramos[v.indice].g.is_empty():
			v.retenido = false
		u.orientacion = -v.pose(ciudad.mapa).basis.z
		if v.distancia>=v.ruta.get_baked_length()-.0001:
			u.s = v.regreso
			u.avance = 0.
			desde_permiso.erase(v.coche)
			urbanos.erase(v.coche)
			finalizadas.append(v.tramos.back().g.nodo)
			completos += 1
			cambio = true
	return cambio

func _antes(a: Viaje,b: Viaje) -> bool:
	return a.espera>b.espera if a.espera!=b.espera else a.coche<b.coche

func _entrando(v: Viaje) -> bool:
	var t: Dictionary = v.tramos[0]
	if t.g.is_empty() or v.distancia-t.hasta>=v.largo*.5+RESGUARDO:
		return false
	if v.indice==0:
		return true
	# En un acceso oblicuo el recorte del eje puede prolongarse más allá
	# de la calzada. Comprobar que la trasera ha salido del barrido rural.
	var cola := v.punto-v.direccion*(v.largo*.5+RESGUARDO)
	var nodo: Vector2i = t.g.nodo
	var s: float = ciudad.red.accesos[nodo]
	var tangente := ciudad.mapa.eje(s+1.)-ciudad.mapa.eje(s-1.)
	var dir := Vector2(tangente.x,tangente.z).normalized()
	var centro := ciudad.mapa.eje(s)
	var distancia := absf((cola-Vector2(centro.x,centro.z)).cross(dir))
	return distancia<3.65+1.25*absf(dir.dot(v.direccion))

func _arbitrar() -> void:
	reservas.clear()
	var solicitudes: Array[Viaje] = []
	for v: Viaje in urbanos.values():
		if v.detenido:
			continue
		if _entrando(v):
			reservas[v.tramos[0].g.nodo] = v
		if v.reservado or v.indice==v.tramos.size()-1:
			reservas[v.tramos.back().g.nodo] = v
		elif v.indice==v.tramos.size()-2 and v.espera>.6 and v.tramos.back().desde-v.distancia<=v.largo*.5+2.6:
			solicitudes.append(v)
	solicitudes.sort_custom(_antes)
	for v in solicitudes:
		var n: Vector2i = v.tramos.back().g.nodo
		if not _vecina(n) and not suspendidos.has(v.coche) and _paso_libre(v,v.tramos.size()-1):
			reservas[n] = v

func limite_cruce(u: RefCounted) -> float:
	var limite := INF
	for n: Vector2i in reservas:
		var v: Viaje = reservas[n]
		var d := _delante((ciudad.red.accesos[n]-u.s)*u.sentido)
		if d>maxf(85.,LINEA+u.velocidad*u.velocidad/6.+5.):
			continue
		var entrando: bool = _entrando(v) and v.tramos[0].g.nodo==n
		var g: Dictionary = v.tramos[0].g if entrando else v.tramos.back().g
		if not _interfiere(g,u.sentido):
			continue
		var linea: float = 10.8+largos[u.tipo]*.5
		var margen := maxf(0.,d-linea)
		if not entrando and not v.reservado:
			# Una petición no tiene derecho a inmovilizar el vehículo que necesita salir.
			if d<linea-.001 or (u.cediendo!=v.coche and margen+.001<u.velocidad*u.velocidad/(2.*u.freno)):
				continue
		if margen<u.cruce:
			u.cruce = margen
			u.cediendo = v.coche
			u.bloqueador = v.coche
			u.motivo = "acceso"
			limite = sqrt(6.*margen)
	if limite==INF:
		u.cediendo = -1
	return limite

func margen_rural(u: RefCounted) -> float:
	return u.cruce

# Historial acotado. Un intento sólo cuenta como recuperación tras avanzar.
func _registrar(id: int,motivo: String,accion: String,resultado := "pendiente") -> void:
	var u = flota[id]
	var nodo := ""
	if urbanos.has(id):
		var v: Viaje = urbanos[id]
		if not v.detenido:
			nodo = str(v.tramos[v.siguiente_giro()].g.nodo)
	var e := {vehiculo=id,paso=pasos,motivo=motivo,anterior=u.estado,bloqueador=u.bloqueador,
		cruce=nodo,espera=u.espera,accion=accion,resultado=resultado,revision=revision}
	ultimos[id] = e
	eventos.append(e)
	if eventos.size()>128:
		eventos.pop_front()

func cadena_de(id: int) -> PackedStringArray:
	var cadena := PackedStringArray()
	var vistos := {}
	while id>=0 and id<flota.size() and cadena.size()<8:
		cadena.append(str(id))
		if vistos.has(id):
			break
		vistos[id] = true
		id = flota[id].bloqueador
	return cadena

func exportar(directorio := "user://") -> String:
	var ruta := directorio.path_join("trafico_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()])
	var f := FileAccess.open(ruta,FileAccess.WRITE)
	if not f:
		return ""
	var filas := []
	for u in flota:
		var v = urbanos.get(u.id)
		filas.append({id=u.id,tipo=u.tipo,velocidad=u.velocidad,espera=u.espera,estado=u.estado,
			cadena=cadena_de(u.id),motivo=u.motivo,s=u.s,sentido=u.sentido,
			ruta=v.ids if v else [],distancia=v.distancia if v else u.s})
	f.store_string(JSON.stringify({semilla=ciudad.mapa.semilla,paso=pasos,revision=revision,
		vehiculos=filas,eventos=eventos,cierres=cierres.keys(),cruces=reservas.keys()},"  "))
	f.close()
	return ProjectSettings.globalize_path(ruta)

# El grafo tiene una arista por coche: el impedimento más próximo.
# Se recorre una vez por segundo, sólo para esperas sostenidas sin avance.
func _diagnosticar() -> void:
	sin_causa.clear()
	for u in flota:
		if u.espera<15. or u.bloqueador>=0 or u.estado=="sin ruta":
			continue
		sin_causa[u.id] = true
		var previo: Dictionary = ultimos.get(u.id,{})
		if pasos-previo.get("paso",-300)<300:
			continue
		if urbanos.has(u.id):
			var v: Viaje = urbanos[u.id]
			if not v.vigente(ciudad.red):
				_recalcular(v)
				continue
			if not v.retenido and not v.reservado:
				suspendidos.erase(u.id)
		_registrar(u.id,"sin bloqueador","revisar ocupación y prioridad")
		verificando[u.id] = u.recorrido
	for id: int in suspendidos.keys():
		if suspendidos[id]<=pasos:
			suspendidos.erase(id)
	for id: int in verificando.keys():
		if flota[id].recorrido-verificando[id]>flota[id].objetivo_libre:
			recuperaciones += 1
			if ultimos.has(id):
				ultimos[id].resultado = "avance verificado"
			verificando.erase(id)
	var vistos := {}
	var anteriores := ciclos
	ciclos = {}
	for u in flota:
		if u.espera<3 or vistos.has(u.id) or u.bloqueador<0:
			continue
		var cadena := {}
		var id: int = u.id
		while id>=0 and not vistos.has(id) and flota[id].espera>=3:
			vistos[id] = true
			cadena[id] = flota[id].bloqueador
			id = cadena[id]
		if not cadena.has(id):
			continue
		if not anteriores.has(id):
			bloqueos += 1
			verificando[id] = flota[id].recorrido
			_registrar(id,"ciclo","reordenar solicitudes")
		var prioridad := -1
		var inicio := id
		while not ciclos.has(id):
			ciclos[id] = cadena[id]
			# Ceder una petición permite drenar la dependencia. Nunca quitar
			# el derecho de paso a quien ha comprometido el movimiento.
			if urbanos.has(id):
				var v: Viaje = urbanos[id]
				if not v.detenido and not v.retenido and not v.reservado:
					if prioridad<0 or _antes(v,urbanos[prioridad]):
						prioridad = id
			id = cadena[id]
		id = inicio
		while true:
			if id!=prioridad and urbanos.has(id) and not urbanos[id].retenido and not urbanos[id].reservado:
				suspendidos[id] = pasos+300
			id = cadena[id]
			if id==inicio:
				break
