extends RefCounted
## Grafo derivado. Las claves de los intervalos incluyen la vía y ambos nudos.
const Transito = preload("res://simulation/vehicles/transito.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")
# Ciudad es propietaria del grafo. Una referencia fuerte de vuelta retendría
# toda la comarca, su terreno y las viviendas tras cada carga.
var _ciudad: WeakRef
var ciudad_ref: RefCounted:
	get:
		return _ciudad.get_ref() if _ciudad != null else null
	set(valor):
		_ciudad = weakref(valor) if valor != null else null

var carriles := {}
var carriles_por_via := {}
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
	carriles_por_via = {}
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
				if not carriles_por_via.has(via.id):
					carriles_por_via[via.id] = []
				carriles_por_via[via.id].append(id)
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

func _tipo_via_perfil(c: Dictionary) -> String:
	if c.via==0:
		return "rural"
	if c.tipo=="Ruta":
		return "arterial"
	if c.perfil=="par":
		return "urbana"
	return "residencial"

func compatible(id: String,tipo: int) -> bool:
	if not carriles.has(id):
		return false
	var c: Dictionary = carriles[id]
	if c.via==0:
		return true
	var es_emerg := Perfiles.es_emergencia(tipo)
	var perfil: Dictionary = Perfiles.obtener_perfil(tipo)
	var cat: String = str(perfil.get("categoria",""))
	if es_emerg or cat=="municipales":
		return c.largo>=6. or not Transito.es_pesado(tipo)
	if not bool(perfil.get("capacidad_retorno",true)) and _tipo_via_perfil(c)=="residencial":
		return false
	return not Transito.es_pesado(tipo) or (c.camiones and c.largo>=8)

func _admite(desde: String,hasta: String,tipo: int) -> bool:
	var g: Dictionary = conectores[desde+">"+hasta]
	if g.vuelta:
		# El giro sólo existe en un fondo bidireccional. La boca debe
		# ofrecer el ancho de dos pistas y longitud para la carrocería.
		var c: Dictionary = carriles[desde]
		if Perfiles.es_extralargo(tipo):
			return false
		return not Transito.es_pesado(tipo) and absf(c.lateral)>=1.6 and c.hasta-c.desde>=5.9
	return not Transito.es_pesado(tipo) or g.giro<=1.15

func _arista_valida(desde: String,hasta: String,tipo: int,permitir_cierre: bool,permitir_salida_rural := false,signo_salida := 0) -> bool:
	if not carriles.has(desde) or not carriles.has(hasta) or not conectores.has(desde+">"+hasta):
		return false
	var a: Dictionary = carriles[desde]
	var b: Dictionary = carriles[hasta]
	if not compatible(hasta,tipo):
		return false
	if b.via==0:
		if not permitir_salida_rural or a.via==0:
			return false
		if signo_salida!=0 and b.signo!=signo_salida:
			return false
	if not permitir_cierre and cierres.has(b.via) and b.via!=a.via:
		return false
	if ciudad_ref!=null and not ciudad_ref.senales.is_empty():
		var g_c: Dictionary = conectores[desde+">"+hasta]
		if not bool(g_c.vuelta):
			var da: Vector2 = (a.eje.sample_baked(a.largo)-a.eje.sample_baked(maxf(0.,a.largo-0.8))).normalized()
			var db: Vector2 = (b.eje.sample_baked(minf(b.largo,0.8))-b.eje.sample_baked(0.)).normalized()
			if ControlTrafico.giro_prohibido(ciudad_ref,da,db,g_c.nodo):
				return false
	return _admite(desde,hasta,tipo)

func _peso_arista(desde: String,hasta: String,penalizacion: Dictionary = {},pista := -1) -> float:
	var b: Dictionary = carriles[hasta]
	var g: Dictionary = conectores.get(desde+">"+hasta,{})
	var giro: float = float(g.giro) if not g.is_empty() else 0.
	var total: float = b.largo/maxf(1.,b.vel)+giro*1.6+float(penalizacion.get(hasta,0.))
	if pista>=0 and b.perfil=="par" and b.pista!=pista:
		total += 4.
	return total

func salidas_rurales(signo: int) -> Array[String]:
	var r: Array[String] = []
	for n: Vector2i in accesos:
		var id := rural(n,false,signo)
		if id:
			r.append(id)
	return r

## Kernel único de búsqueda Dijkstra sobre carriles con soporte de penalización
## por uso, cierres, compatibilidad por perfiles y validación de offset en un mismo carril.
func camino_entre(
	origenes: Array,
	destinos: Array,
	tipo: int,
	permitir_cierre := false,
	penalizacion: Dictionary = {},
	offset_origen := -1.,
	offset_destino := -1.,
	opciones := {}
) -> Dictionary:
	var metas := {}
	var permitir_rural := bool(opciones.get("permitir_salida_rural",false))
	var signo_salida := int(opciones.get("signo_salida",0))
	var evitar_siguiente := str(opciones.get("evitar_siguiente",""))
	var pista := int(opciones.get("pista",-1))
	for id_v: Variant in destinos:
		var id: String = str(id_v)
		var c: Dictionary = carriles.get(id,{})
		if c.is_empty() or not compatible(id,tipo):
			continue
		if not permitir_cierre and c.via>0 and cierres.has(c.via):
			continue
		if c.via==0 and (not permitir_rural or (signo_salida!=0 and c.signo!=signo_salida)):
			continue
		metas[id] = true
	if metas.is_empty():
		return {}
	var origen_ok: Array[String] = []
	for id_v: Variant in origenes:
		var id: String = str(id_v)
		var c: Dictionary = carriles.get(id,{})
		if c.is_empty() or not compatible(id,tipo):
			continue
		if not permitir_cierre and c.via>0 and cierres.has(c.via):
			continue
		origen_ok.append(id)
	if origen_ok.is_empty():
		return {}
	for id: String in origen_ok:
		if metas.has(id) and (offset_origen<0. or offset_destino<0. or offset_destino>=offset_origen-.5):
			return {ruta=[id],coste=0.}
	var pendientes := {}
	var coste := {}
	var padre := {}
	# Si origen y destino están en el mismo carril pero el destino ya quedó atrás,
	# forzar al menos una arista para completar la vuelta legal.
	var requiere_avance := {}
	for id: String in origen_ok:
		if metas.has(id):
			requiere_avance[id] = true
		pendientes[id] = 0.
		coste[id] = 0.
	var mejor_meta := ""
	var mejor_coste := INF
	var padre_meta := {}
	while not pendientes.is_empty():
		var id: String = pendientes.keys()[0]
		for k: String in pendientes:
			if pendientes[k]<pendientes[id]:
				id = k
		var c_id: float = float(pendientes[id])
		pendientes.erase(id)
		if c_id>=mejor_coste:
			break
		if metas.has(id) and not requiere_avance.has(id):
			mejor_meta = id
			mejor_coste = c_id
			break
		var a: Dictionary = carriles[id]
		for sig: String in a.salidas:
			var b: Dictionary = carriles[sig]
			if not _arista_valida(id,sig,tipo,permitir_cierre,permitir_rural and metas.has(sig),signo_salida):
				continue
			if b.via==0 and not metas.has(sig):
				continue
			var extra: float = 0.
			if id in origen_ok and evitar_siguiente!="" and sig==evitar_siguiente:
				extra = 12.
			var total: float = c_id+_peso_arista(id,sig,penalizacion,pista)+extra
			if metas.has(sig) and requiere_avance.has(sig) and padre.has(id):
				if total<mejor_coste:
					mejor_coste = total
					mejor_meta = sig
					padre_meta = padre.duplicate()
					padre_meta[sig] = id
				continue
			if total<float(coste.get(sig,INF)):
				padre[sig] = id
				coste[sig] = total
				pendientes[sig] = total
	if mejor_meta=="":
		return {}
	if not padre_meta.is_empty():
		var ruta_c := [mejor_meta]
		var cursor: String = padre_meta.get(mejor_meta,"")
		var guard := 0
		while cursor!="" and guard<carriles.size()+4:
			ruta_c.push_front(cursor)
			if cursor in origen_ok and ruta_c.size()>1:
				break
			cursor = padre_meta.get(cursor,"")
			guard += 1
		return {ruta=ruta_c,coste=mejor_coste}
	var ruta := [mejor_meta]
	while padre.has(ruta[0]):
		ruta.push_front(padre[ruta[0]])
	return {ruta=ruta,coste=mejor_coste}

## Construye una secuencia continua origen -> parada_1 -> ... -> parada_n -> salida rural.
## Cada parada puede ser Dictionary {carriles, offset} o Array de IDs de carril.
func ruta_con_paradas(
	origen: String,
	paradas: Array,
	destino_signo: int,
	tipo: int,
	penalizacion: Dictionary = {},
	permitir_cierre := false,
	destinos_salida: Array = []
) -> Dictionary:
	if not carriles.has(origen) or not compatible(origen,tipo):
		return {}
	var secuencia := [origen]
	var coste_total := 0.
	var actual := origen
	var off_actual := -1.
	for p: Variant in paradas:
		var cand: Array = p.get("carriles",[]) if p is Dictionary else (p as Array)
		var off_dest: float = float(p.get("offset",-1.)) if p is Dictionary else -1.
		if cand.is_empty():
			return {}
		var tramo := camino_entre([actual],cand,tipo,permitir_cierre,penalizacion,off_actual,off_dest,{permitir_salida_rural=false})
		if tramo.is_empty():
			return {}
		coste_total += float(tramo.coste)
		for k in range(1,tramo.ruta.size()):
			secuencia.append(tramo.ruta[k])
		actual = str(secuencia.back())
		if p is Dictionary and p.has("offset"):
			off_actual = float(p.offset)
		else:
			off_actual = -1.
	var salidas: Array = destinos_salida if not destinos_salida.is_empty() else salidas_rurales(destino_signo)
	if salidas.is_empty():
		return {}
	if actual in salidas and secuencia.size()>=2:
		return {ruta=secuencia,coste=coste_total}
	var fin := camino_entre([actual],salidas,tipo,permitir_cierre,penalizacion,-1.,-1.,{permitir_salida_rural=true,signo_salida=destino_signo})
	if fin.is_empty():
		return {}
	coste_total += float(fin.coste)
	for k in range(1,fin.ruta.size()):
		secuencia.append(fin.ruta[k])
	if secuencia.size()<2:
		return {}
	return {ruta=secuencia,coste=coste_total}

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
			if not _arista_valida(id,siguiente,tipo,permitir_cierre,true,signo):
				continue
			var b: Dictionary = carriles[siguiente]
			if b.via==0:
				var circuito := _secuencia(origen,id,padre)
				circuito.append(siguiente)
				rutas.append(circuito)
				continue
			var total: float = coste[id]+_peso_arista(id,siguiente,{},pista)
			if total<coste.get(siguiente,INF):
				padre[siguiente] = id
				coste[siguiente] = total
				pendientes[siguiente] = total
	return rutas
