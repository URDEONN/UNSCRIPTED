extends RefCounted
## Grafo derivado. Las claves de los intervalos incluyen la vía y ambos nudos.
var carriles := {}
var cruces := {}
var conectores := {}
var errores: Array[String] = []
var revision := 0
var accesos := {}
var alcanzables := {}
var coste_us := 0

func reconstruir(vias: Dictionary,mapa: RefCounted) -> void:
	var inicio := Time.get_ticks_usec()
	revision += 1
	var anterior := carriles
	carriles = {}
	for tabla: Dictionary in [cruces,conectores,accesos,alcanzables]:
		tabla.clear()
	errores.clear()
	for via: Dictionary in vias.values():
		for tramo: Dictionary in via.tramos:
			if tramo.largo<.05 or not is_finite(tramo.largo) or not vias.has(tramo.via):
				errores.append("Intervalo inválido "+tramo.id)
				continue
			for sentido: int in via.sentidos:
				var id := clave(tramo.id,sentido)
				var a: Vector2i = tramo.inicio if sentido==1 else tramo.fin
				var b: Vector2i = tramo.fin if sentido==1 else tramo.inicio
				var previo: Dictionary = anterior.get(id,{})
				var reutilizar: bool = not previo.is_empty() and previo.desde==tramo.desde and previo.hasta==tramo.hasta
				var linea: Curve2D = previo.eje if reutilizar else _carril(via,tramo,sentido,mapa)
				if carriles.has(id) or linea.get_baked_length()<.01:
					errores.append("Carril duplicado o vacío "+id)
					continue
				var carril := {id=id,via=via.id,tramo=tramo.id,inicio=a,fin=b,signo=sentido,
					eje=linea,largo=linea.get_baked_length(),vel=via.kmh/3.6,tipo=via.tipo,
					inverso=clave(tramo.id,-sentido),salidas=[],desde=tramo.desde,hasta=tramo.hasta}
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
		if cruce.rural and cruce.salidas.size()>2:
			accesos[n] = mapa.via.get_closest_offset(Vector3(n.x,0,n.y))
		for a: String in cruce.entradas:
			for b: String in cruce.salidas:
				if b==carriles[a].inverso and cruce.salidas.size()>1:
					continue
				_unir(carriles[a],carriles[b],cruce)
	var cola: Array = accesos.keys()
	while not cola.is_empty():
		var n: Vector2i = cola.pop_back()
		if alcanzables.has(n):
			continue
		alcanzables[n] = true
		for id: String in cruces[n].salidas:
			cola.append(carriles[id].fin)
	coste_us = Time.get_ticks_usec()-inicio

func clave(id: String,sentido: int) -> String:
	return id+("+" if sentido==1 else "-")

func _carril(v: Dictionary,t: Dictionary,signo: int,mapa: RefCounted) -> Curve2D:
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
			c.add_point(eje.sample_baked(s)-dir.orthogonal()*1.63*signo)
	return c

func _unir(a: Dictionary,b: Dictionary,cruce: Dictionary) -> void:
	var id: String = a.id+">"+b.id
	var p: Vector2 = a.eje.sample_baked(a.largo)
	var q: Vector2 = b.eje.sample_baked(0)
	var u: Vector2 = (p-a.eje.sample_baked(a.largo-.5)).normalized()
	var v: Vector2 = (b.eje.sample_baked(.5)-q).normalized()
	var vuelta: bool = a.inverso==b.id
	var radio := 5.4 if vuelta else minf(4.6,p.distance_to(q)*.53)
	var curva := Curve2D.new()
	curva.bake_interval = .15
	curva.add_point(p,Vector2.ZERO,u*radio)
	curva.add_point(q,-v*radio)
	if not p.is_finite() or not q.is_finite() or curva.get_baked_length()<.01 or a.fin!=b.inicio:
		errores.append("Conector inválido "+id)
		return
	conectores[id] = {id=id,desde=a.id,hasta=b.id,nodo=a.fin,eje=curva,
		giro=absf(u.angle_to(v)),vuelta=vuelta,prioridad=2 if a.via==0 else int(a.tipo=="Ruta")}
	a.salidas.append(b.id)
	cruce.giros.append(id)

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
	return tipo<5 or (c.tipo=="Ruta" and c.largo>=8)

## Dijkstra por tiempo. Devuelve alternativas hasta un extremo o una salida rural.
func caminos(origen: String,tipo: int,signo: int) -> Array:
	var rutas := []
	if not carriles.has(origen):
		return rutas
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
		if id!=origen and a.salidas==[a.inverso]:
			var camino := [id]
			while camino.front()!=origen:
				camino.push_front(padre[camino.front()])
			if tipo!=5 and carriles[origen].via==0:
				for i in range(camino.size()-1,0,-1):
					camino.append(carriles[camino[i]].inverso)
				camino.append(rural(carriles[origen].fin,false,signo))
				rutas.append(camino)
			continue
		for siguiente: String in a.salidas:
			var b: Dictionary = carriles[siguiente]
			if not compatible(siguiente,tipo) or (b.via==0 and (a.via==0 or b.signo!=signo)):
				continue
			var giro: Dictionary = conectores[id+">"+siguiente]
			if tipo==5 and giro.giro>1.15:
				continue
			if b.via==0:
				var circuito := [id,siguiente]
				while circuito.front()!=origen:
					circuito.push_front(padre[circuito.front()])
				rutas.append(circuito)
				continue
			var total: float = coste[id]+b.largo/b.vel+giro.giro*1.6
			if total<coste.get(siguiente,INF):
				padre[siguiente] = id
				coste[siguiente] = total
				pendientes[siguiente] = total
	return rutas
