extends RefCounted
## Grafo derivado. Las claves de los intervalos incluyen la vía y ambos nudos.
const Transito = preload("res://simulation/vehicles/transito.gd")
var carriles := {}
var cruces := {}
var conectores := {}
var errores: Array[String] = []
var revision := 0
var accesos := {}
var alcanzables := {}
var coste_us := 0
var cierres := {}
var inaccesibles := {}
var avisos := {}
var sin_camiones := {}

## Para estudiar conversiones se reutiliza la geometría no afectada. Al
## reconstruir se asignan índices nuevos, sin vaciar los del mundo activo.
func duplicar_base() -> RefCounted:
	var copia = get_script().new()
	copia.carriles = carriles
	copia.conectores = conectores
	copia.cierres = cierres
	return copia

func reconstruir(vias: Dictionary,mapa: RefCounted) -> void:
	var inicio := Time.get_ticks_usec()
	revision += 1
	var anterior := carriles
	var giros_previos := conectores
	carriles = {}
	conectores = {}
	for tabla: Dictionary in [cruces,accesos]:
		tabla.clear()
	errores.clear()
	for via: Dictionary in vias.values():
		for tramo: Dictionary in via.tramos:
			if tramo.largo<.05 or not is_finite(tramo.largo) or not vias.has(tramo.via):
				errores.append("Intervalo inválido "+tramo.id)
				continue
			for indice in via.sentidos.size():
				var sentido: int = via.sentidos[indice]
				var lateral: float = via.laterales[indice]
				var dirigido: bool = via.perfil in ["unica","par"]
				# No cambiar las claves bidireccionales de guardados de 02B.
				var base: String = tramo.id
				if dirigido:
					base += "@%s.%s.%d"%[via.tipo,via.perfil,indice]
				elif via.berma>0.:
					base += "@ruta"
				var id := clave(base,sentido)
				var a: Vector2i = tramo.inicio if sentido==1 else tramo.fin
				var b: Vector2i = tramo.fin if sentido==1 else tramo.inicio
				var previo: Dictionary = anterior.get(id,{})
				var reutilizar: bool = not previo.is_empty() and previo.desde==tramo.desde and previo.hasta==tramo.hasta and previo.tipo==via.tipo
				var linea: Curve2D = previo.eje if reutilizar else _carril(via,tramo,sentido,lateral,mapa)
				if carriles.has(id) or linea.get_baked_length()<.01:
					errores.append("Carril duplicado o vacío "+id)
					continue
				var carril := {id=id,via=via.id,tramo=tramo.id,inicio=a,fin=b,signo=sentido,
					eje=linea,largo=linea.get_baked_length(),vel=via.kmh/3.6,tipo=via.tipo,
					inverso="" if dirigido else clave(base,-sentido),pista=indice if dirigido else 0,
					perfil=via.perfil,lateral=lateral,camiones=via.camiones,entradas=[],salidas=[],
					desde=tramo.desde,hasta=tramo.hasta}
				carriles[id] = carril
				for n: Vector2i in [a,b]:
					if not cruces.has(n):
						cruces[n] = {entradas=[],salidas=[],giros=[],rural=false}
					if via.id==0:
						cruces[n].rural = true
				cruces[a].salidas.append(id)
				cruces[b].entradas.append(id)
	for n: Vector2i in cruces:
		var cruce: Dictionary = cruces[n]
		if cruce.rural and (cruce.salidas.size()>2 or cruce.entradas.size()>2):
			accesos[n] = mapa.via.get_closest_offset(Vector3(n.x,0,n.y))
		for a: String in cruce.entradas:
			for b: String in cruce.salidas:
				if b==carriles[a].inverso and cruce.salidas.size()>1:
					continue
				var ca: Dictionary = carriles[a]
				var cb: Dictionary = carriles[b]
				# Si continúan dos pistas no se cruza de lado dentro del nudo.
				if ca.perfil=="par" and cb.perfil=="par" and ca.pista!=cb.pista:
					continue
				var id := a+">"+b
				if giros_previos.has(id) and anterior[a].eje==ca.eje and anterior[b].eje==cb.eje:
					_conectar(ca,cb,cruce,giros_previos[id])
				else:
					_unir(ca,cb,cruce)
	conectividad()
	coste_us = Time.get_ticks_usec()-inicio

func clave(id: String,sentido: int) -> String:
	return id+("+" if sentido==1 else "-")

func _carril(v: Dictionary,t: Dictionary,signo: int,lateral: float,mapa: RefCounted) -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = .25
	var recorte := minf(4.6,t.largo*.32)
	var pasos := maxi(2,ceili(t.largo-recorte*2))
	var eje: Curve2D = v.curva
	for i in pasos+1:
		var s := lerpf(t.desde+recorte,t.hasta-recorte,float(i)/pasos if signo==1 else 1.-float(i)/pasos)
		if v.id==0:
			var p: Vector3 = mapa.carril(s*mapa.longitud/v.largo,signo)
			c.add_point(Vector2(p.x,p.z))
		else:
			var dir := (eje.sample_baked(s+.35)-eje.sample_baked(s-.35)).normalized()
			c.add_point(eje.sample_baked(s)-dir.orthogonal()*lateral*signo)
	return c

func _unir(a: Dictionary,b: Dictionary,cruce: Dictionary) -> void:
	var id: String = a.id+">"+b.id
	var p: Vector2 = a.eje.sample_baked(a.largo)
	var q: Vector2 = b.eje.sample_baked(0)
	var u: Vector2 = (p-a.eje.sample_baked(a.largo-.5)).normalized()
	var v: Vector2 = (b.eje.sample_baked(.5)-q).normalized()
	var vuelta: bool = a.inverso==b.id
	if (a.inverso=="" or b.inverso=="") and absf(u.angle_to(v))>deg_to_rad(155.):
		return
	var radio := 5.4 if vuelta else minf(4.6,p.distance_to(q)*.53)
	var curva := Curve2D.new()
	curva.bake_interval = .15
	curva.add_point(p,Vector2.ZERO,u*radio)
	curva.add_point(q,-v*radio)
	if not p.is_finite() or not q.is_finite() or curva.get_baked_length()<.01 or a.fin!=b.inicio:
		errores.append("Conector inválido "+id)
		return
	_conectar(a,b,cruce,{id=id,desde=a.id,hasta=b.id,nodo=a.fin,eje=curva,
		giro=absf(u.angle_to(v)),vuelta=vuelta,prioridad=2 if a.via==0 else int(a.tipo=="Ruta")})

func _conectar(a: Dictionary,b: Dictionary,cruce: Dictionary,g: Dictionary) -> void:
	conectores[g.id] = g
	a.salidas.append(b.id)
	b.entradas.append(a.id)
	cruce.giros.append(g.id)

func rural(n: Vector2i,entrada: bool,signo: int) -> String:
	if cruces.has(n):
		for id: String in (cruces[n].entradas if entrada else cruces[n].salidas):
			if carriles[id].via==0 and carriles[id].signo==signo:
				return id
	return ""

func compatible(id: String,tipo: int) -> bool:
	if not carriles.has(id):
		return false
	var c: Dictionary = carriles[id]
	return c.via==0 or not Transito.es_pesado(tipo) or (c.camiones and c.largo>=8)

func _admite(desde: String,hasta: String,tipo: int) -> bool:
	var g: Dictionary = conectores[desde+">"+hasta]
	if g.vuelta:
		# El giro sólo existe en un fondo bidireccional. La boca debe
		# ofrecer el ancho de dos pistas y longitud para la carrocería.
		var c: Dictionary = carriles[desde]
		return not Transito.es_pesado(tipo) and absf(c.lateral)>=1.6 and c.hasta-c.desde>=5.9
	return not Transito.es_pesado(tipo) or g.giro<=1.15

## Un viaje sale del circuito rural y debe volver al mismo sentido. Dos
## búsquedas lineales por sentido permiten detectar también islas dirigidas
## y vías con entradas pero sin retorno, sin buscar un plan por vehículo.
func _alcance(signo: int,tipo: int,inverso: bool) -> Dictionary:
	var cola: Array[String] = []
	var vistos := {}
	for n: Vector2i in accesos:
		var id := rural(n,not inverso,signo)
		if id:
			cola.append(id)
	while not cola.is_empty():
		var id: String = cola.pop_back()
		if vistos.has(id):
			continue
		vistos[id] = true
		var c: Dictionary = carriles[id]
		for otro: String in (c.entradas if inverso else c.salidas):
			var proximo: Dictionary = carriles[otro]
			if proximo.via==0 or cierres.has(proximo.via) or not compatible(otro,tipo):
				continue
			if _admite(otro,id,tipo) if inverso else _admite(id,otro,tipo):
				cola.append(otro)
	return vistos

func conectividad() -> void:
	alcanzables.clear()
	inaccesibles.clear()
	avisos.clear()
	sin_camiones.clear()
	var entrada := {}
	var salida := {}
	var recorrido := {}
	var pesados := {}
	for tipo: int in [0,5]:
		for signo: int in [1,-1]:
			var desde := _alcance(signo,tipo,false)
			var hasta := _alcance(signo,tipo,true)
			if tipo==0:
				entrada.merge(desde)
				salida.merge(hasta)
			for id: String in desde:
				if hasta.has(id):
					if tipo==0:
						recorrido[id] = true
					else:
						pesados[id] = true
	for c: Dictionary in carriles.values():
		if not c.via:
			continue
		if entrada.has(c.id):
			alcanzables[c.inicio] = true
			alcanzables[c.fin] = true
		if not pesados.has(c.id):
			sin_camiones[c.id] = true
		if recorrido.has(c.id):
			continue
		var aviso := "El sentido seleccionado no permite un viaje de retorno."
		if cierres.has(c.via):
			aviso = "Cerrada al tráfico."
		elif c.salidas==[c.inverso] and not _admite(c.id,c.inverso,0):
			aviso = "Fondo de saco sin espacio para retornar."
		elif c.salidas.is_empty() or (entrada.has(c.id) and not salida.has(c.id)):
			aviso = "Esta vía todavía no tiene una salida válida."
		elif c.entradas.is_empty() or salida.has(c.id):
			aviso = "Esta vía todavía no tiene una entrada válida."
		elif not entrada.has(c.id):
			aviso = "Sector aislado. Conecta esta vía al circuito."
		inaccesibles[c.id] = aviso
		avisos[c.via] = aviso

func _secuencia(origen: String,id: String,padre: Dictionary) -> Array:
	var secuencia := [id]
	while secuencia.front()!=origen:
		secuencia.push_front(padre[secuencia.front()])
	return secuencia

## Nunca invertir implícitamente un sentido único al salir de un fondo
## de saco. Si la vuelta exacta no existe, Dijkstra sigue desde el giro.
func _retorno(camino: Array,signo: int) -> Array:
	var vuelta := camino.duplicate()
	for i in range(camino.size()-1,0,-1):
		var salida: String = carriles[camino[i]].inverso
		if not salida or not carriles[vuelta.back()].salidas.has(salida):
			return []
		vuelta.append(salida)
	var final := rural(carriles[camino.front()].fin,false,signo)
	if not final or not carriles[vuelta.back()].salidas.has(final):
		return []
	vuelta.append(final)
	return vuelta

func desde_carril(id: String,tipo: int,signo: int) -> Array:
	if not compatible(id,tipo) or not carriles[id].via:
		return []
	return caminos(id,tipo,signo)

## La primera pista se elige al entrar. Una segunda exploración permite
## conservar las dos alternativas aunque más adelante confluyan en una.
func caminos(origen: String,tipo: int,signo: int,permitir_cierre := false) -> Array:
	if not carriles.has(origen):
		return []
	var rutas := _buscar(origen,tipo,signo,permitir_cierre,-1)
	for ruta: Array in rutas:
		for id: String in ruta:
			if carriles[id].perfil=="par":
				var pista: int = 1-carriles[id].pista
				for otra: Array in _buscar(origen,tipo,signo,permitir_cierre,pista):
					if otra not in rutas:
						rutas.append(otra)
				return rutas
	return rutas

## Dijkstra por tiempo, sin recorrer un segundo tramo rural. Un cierre
## impide entrar en la vía, pero permite salir de un segmento ya ocupado.
func _buscar(origen: String,tipo: int,signo: int,permitir_cierre: bool,pista: int) -> Array:
	var rutas := []
	var pendientes := {origen:0.}
	var coste := {origen:0.}
	var padre := {}
	while not pendientes.is_empty():
		var id: String = pendientes.keys()[0]
		for k: String in pendientes:
			if pendientes[k]<pendientes[id]:
				id = k
		pendientes.erase(id)
		var a: Dictionary = carriles[id]
		if id!=origen and a.salidas==[a.inverso] and _admite(id,a.inverso,tipo) and carriles[origen].via==0:
			var vuelta := _retorno(_secuencia(origen,id,padre),signo)
			if not vuelta.is_empty():
				rutas.append(vuelta)
				continue
		for siguiente: String in a.salidas:
			var b: Dictionary = carriles[siguiente]
			if not compatible(siguiente,tipo) or (b.via==0 and (a.via==0 or b.signo!=signo)):
				continue
			if not permitir_cierre and cierres.has(b.via) and b.via!=a.via:
				continue
			if not _admite(id,siguiente,tipo):
				continue
			if b.via==0:
				var circuito := _secuencia(origen,id,padre)
				circuito.append(siguiente)
				rutas.append(circuito)
				continue
			var giro: Dictionary = conectores[id+">"+siguiente]
			var total: float = coste[id]+b.largo/b.vel+giro.giro*1.6
			if pista>=0 and b.perfil=="par" and b.pista!=pista:
				total += 4.
			if total<coste.get(siguiente,INF):
				padre[siguiente] = id
				coste[siguiente] = total
				pendientes[siguiente] = total
	return rutas
