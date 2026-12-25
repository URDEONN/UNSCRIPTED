extends RefCounted
## Demanda de desplazamientos urbanos. Genera solicitudes de viaje entre
## edificios terminados; no mueve vehículos ni toca la red vial.
## La integración con el tráfico se decide fuera de este módulo.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const MAX_COLA := 48
const MAX_CACHE := 512
const ALCANCE := 350.
const PERIODO := 9.
const PERIODOS_EXTERIOR := 4.
const PARTICIPACION_EXTERIOR := .45
const ACTIVIDAD_EXTERIOR := 6.

## Multiplicadores por franja horaria para cada motivo de desplazamiento.
const ACTIVIDAD := {
	"salida":{matutino=1.0,comercial=.55,vespertino=.4,nocturno=.08},
	"regreso":{matutino=.04,comercial=.12,vespertino=1.0,nocturno=.85},
	"visita":{matutino=.12,comercial=.35,vespertino=.55,nocturno=.4},
	"cliente":{matutino=.15,comercial=1.0,vespertino=.75,nocturno=.05},
	"proveedor":{matutino=.5,comercial=.6,vespertino=.3,nocturno=0.},
	"servicio":{matutino=.8,comercial=.9,vespertino=.5,nocturno=.1},
	"laboral":{matutino=.9,comercial=.15,vespertino=.85,nocturno=0.},
	"compras":{matutino=.1,comercial=.9,vespertino=.5,nocturno=.15},
}
## Atractivo base del destino según motivo y clase de edificio.
## «exterior» es la clase virtual de los portales rurales.
const ATRACTIVO := {
	"salida":{"comercio":.5,"servicio":1.0,"residencia":0.},
	"regreso":{"residencia":1.0},
	"visita":{"residencia":1.0,"exterior":.3},
	"cliente":{"comercio":1.0},
	"proveedor":{"comercio":.8},
	"servicio":{"servicio":1.0,"comercio":.25,"exterior":.5},
	"laboral":{"exterior":1.0},
	"compras":{"exterior":1.0},
}
## Clases de origen que puede tener cada motivo. «exterior» son los
## portales de la carretera rural: recogen visitas, clientes, proveedores,
## servicios y regresos hacia el interior sin abrir portal a portal.
const ORIGENES := {
	"salida":["residencia"],
	"regreso":["actividad","exterior"],
	"visita":["residencia","exterior"],
	"cliente":["residencia","exterior"],
	"proveedor":["actividad","exterior"],
	"servicio":["residencia","exterior"],
	"laboral":["residencia"],
	"compras":["residencia"],
}

var ciudad: Ciudad
var rng := RandomNumberGenerator.new()
var semilla := 0
var reloj := 0.
var hora := 8.
var proximos := {}
var cola: Array[Dictionary] = []
var metricas := {}
var _indice := {}
var _portales := {}
var _revision := -1
var _rutas := {}
var _inaccesibles := {}

func _init(c: Ciudad,semilla_mundo := 0) -> void:
	ciudad = c
	semilla = semilla_mundo if semilla_mundo else (c.mapa.semilla if c.mapa else 1)
	rng.seed = semilla
	metricas = {generados=0,en_cola=0,cancelados=0,descartados=0,inaccesibles=0,rechazadas=0,
		por_motivo={},por_franja={},por_ambito={urbano=0,interurbano=0}}
	ciudad.cambio.connect(_cambio)

func franja(h: float) -> String:
	var t := fmod(h,24.)
	if t>=5. and t<10.:
		return "matutino"
	if t<15.:
		return "comercial"
	if t<20.:
		return "vespertino"
	return "nocturno"

func _clase(o: Dictionary) -> String:
	match Ciudad.CLASES.get(o.tipo,""):
		"Comercial":return "comercio"
		"Pública":return "servicio"
	return "residencia"

## Índice de destinos: sólo obras terminadas con acceso vial vigente.
## La revisión de la ciudad cubre vías y demoliciones; el avance de etapa
## no la incrementa, así que se comprueba de forma incremental.
func _revisar() -> void:
	if ciudad.revision!=_revision:
		_revision = ciudad.revision
		_indice.clear()
		_rutas.clear()
		_inaccesibles.clear()
		metricas.inaccesibles = 0
		var anteriores := proximos.duplicate()
		proximos.clear()
		for o: Dictionary in ciudad.objetos.values():
			# via<=0: sin acceso urbano o frente a la carretera interurbana,
			# que permanece independiente de esta demanda.
			if o.clase!="obra" or o.etapa!=5 or o.via<=0 or o.get("error","")!="":
				continue
			var acceso := _acceso(o)
			if acceso.carriles.is_empty():
				continue
			_indice[o.id] = {o=o,clase=_clase(o),acceso=acceso}
			if anteriores.has(o.id):
				proximos[o.id] = anteriores[o.id]
			else:
				proximos[o.id] = reloj+rng.randf_range(.2,PERIODO)
		_portales = _crear_portales()
		for pid: int in _portales:
			if anteriores.has(pid):
				proximos[pid] = anteriores[pid]
			else:
				proximos[pid] = reloj+rng.randf_range(.5,PERIODO*PERIODOS_EXTERIOR)
	else:
		_mantenimiento()

func _mantenimiento() -> void:
	for o: Dictionary in ciudad.objetos.values():
		if o.clase!="obra" or o.etapa!=5 or o.via<=0 or o.get("error","")!="" or _indice.has(o.id):
			continue
		var acceso := _acceso(o)
		if acceso.carriles.is_empty():
			continue
		_indice[o.id] = {o=o,clase=_clase(o),acceso=acceso}
		proximos[o.id] = reloj+rng.randf_range(.2,PERIODO)

## Nodos donde la carretera rural (vía 0) toca la red urbana: los accesos
## legales registrados más los extremos del trazado cuando la vía no es
## un circuito cerrado. Cada nodo se convierte en un portal exterior.
func _extremos() -> Array:
	var r := {}
	if ciudad.red==null:
		return []
	for c: Dictionary in ciudad.red.carriles.values():
		if c.via!=0:
			continue
		var sigue := false
		for s: String in c.salidas:
			var d: Dictionary = ciudad.red.carriles.get(s,{})
			if not d.is_empty() and d.via==0:
				sigue = true
		if not sigue:
			r[c.fin] = true
		var previo := false
		for e: String in c.entradas:
			var d2: Dictionary = ciudad.red.carriles.get(e,{})
			if not d2.is_empty() and d2.via==0:
				previo = true
		if not previo:
			r[c.inicio] = true
	return r.keys()

## Todos los carriles rurales presentes en un cruce, en ambos sentidos.
func _carriles_rurales(nodo: Vector2i) -> Array:
	var vistos := {}
	var r := []
	if ciudad.red==null or not ciudad.red.cruces.has(nodo):
		return r
	var cr: Dictionary = ciudad.red.cruces[nodo]
	for id: String in cr.entradas+cr.salidas:
		if ciudad.red.carriles[id].via==0 and not vistos.has(id):
			vistos[id] = true
			r.append(id)
	return r

func _crear_portales() -> Dictionary:
	var r := {}
	if ciudad.red==null:
		return r
	var nodos := {}
	for n: Vector2i in ciudad.red.accesos:
		nodos[n] = true
	for n: Vector2i in _extremos():
		nodos[n] = true
	var lista := nodos.keys()
	lista.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
		return a.y<b.y or (a.y==b.y and a.x<b.x))
	var n := 0
	for nodo: Vector2i in lista:
		var carriles := _carriles_rurales(nodo)
		if carriles.is_empty():
			continue
		n += 1
		var pid := -n
		var punto := Vector2(nodo.x,nodo.y)
		r[pid] = {id=pid,clase="exterior",o={id=pid,tipo="EXT",p=punto,via=0,frente=punto},
			acceso={via=0,punto=punto,carriles=carriles}}
	return r

func _acceso(o: Dictionary) -> Dictionary:
	var carriles := []
	for id: String in ciudad.red.carriles:
		var c: Dictionary = ciudad.red.carriles[id]
		if c.via!=o.via:
			continue
		var s: float = c.eje.get_closest_offset(o.frente)
		var d: float = c.eje.sample_baked(s).distance_to(o.frente)
		if d<5.:
			carriles.append({id=id,d=d})
	carriles.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.d<b.d)
	var unicos := []
	var vistos := {}
	for e: Dictionary in carriles:
		if vistos.has(e.id):
			continue
		vistos[e.id] = true
		unicos.append(e.id)
		if unicos.size()>=4:
			break
	return {via=o.via,punto=o.frente,carriles=unicos}

## Dijkstra sobre el grafo público de carriles. El costo mezcla tiempo de
## recorrido y giro, con la misma forma que usa la planificación urbana.
func _buscar(origen: Array,destino: Array) -> Dictionary:
	var metas := {}
	for id: String in destino:
		var c: Dictionary = ciudad.red.carriles.get(id,{})
		if c.is_empty() or ciudad.red.cierres.has(c.via):
			continue
		metas[id] = true
	var origen_ok := []
	for id: String in origen:
		var c2: Dictionary = ciudad.red.carriles.get(id,{})
		if not c2.is_empty() and not ciudad.red.cierres.has(c2.via):
			origen_ok.append(id)
	if origen_ok.is_empty():
		return {}
	# Si ambos edificios dan a un mismo carril, el trayecto ya está cubierto.
	for id: String in origen_ok:
		if metas.has(id):
			return {ruta=[id],coste=0.}
	var pendientes := {}
	var coste := {}
	var padre := {}
	for id: String in origen_ok:
		pendientes[id] = 0.
		coste[id] = 0.
	while not pendientes.is_empty():
		var id: String = pendientes.keys()[0]
		for k: String in pendientes:
			if pendientes[k]<pendientes[id]:
				id = k
		pendientes.erase(id)
		if metas.has(id):
			var ruta := [id]
			while padre.has(ruta[0]):
				ruta.push_front(padre[ruta[0]])
			return {ruta=ruta,coste=coste[id]}
		var a: Dictionary = ciudad.red.carriles[id]
		for sig: String in a.salidas:
			var b: Dictionary = ciudad.red.carriles.get(sig,{})
			if b.is_empty() or ciudad.red.cierres.has(b.via):
				continue
			var g: Dictionary = ciudad.red.conectores.get(id+">"+sig,{})
			var total: float = coste[id]+b.largo/maxf(1.,b.vel)+(g.giro*1.6 if not g.is_empty() else 0.)
			if total<coste.get(sig,INF):
				padre[sig] = id
				coste[sig] = total
				pendientes[sig] = total
	return {}

func _acceso_de(id: int) -> Dictionary:
	if _indice.has(id):
		return _indice[id].acceso
	if _portales.has(id):
		return _portales[id].acceso
	return {}

## Ruta ida y vuelta entre un edificio y otro edificio u portal exterior.
## El retorno es obligatorio: una entrada sin vuelta legal no genera demanda
## y nunca se encadena portal con portal (eso sería tráfico de paso).
func _ruta(oid: int,did: int) -> Dictionary:
	var clave := "%d>%d|%s"%[oid,did,str(ciudad.red.cierres)]
	if _rutas.has(clave):
		return _rutas[clave]
	var resultado := {}
	var a := _acceso_de(oid)
	var b := _acceso_de(did)
	if not a.is_empty() and not b.is_empty() and oid!=did \
			and not (_portales.has(oid) and _portales.has(did)):
		var ida := _buscar(a.carriles,b.carriles)
		if not ida.is_empty():
			var vuelta := _buscar(b.carriles,a.carriles)
			if not vuelta.is_empty():
				resultado = {ida=ida.ruta,vuelta=vuelta.ruta,distancia=ida.coste}
	if resultado.is_empty():
		_inaccesibles[clave] = true
		metricas.inaccesibles = _inaccesibles.size()
	if _rutas.size()>=MAX_CACHE:
		_rutas.clear()
	_rutas[clave] = resultado
	return resultado

func _peso_destino(clase_d: String,tipo_d: String,motivo: String,h: float,dist: float) -> float:
	var base: float = ATRACTIVO.get(motivo,{}).get(clase_d,0.)
	if base<=0.:
		return 0.
	var actividad: float = ACTIVIDAD_EXTERIOR if tipo_d=="EXT" \
		else float(Ciudad.MODELOS[tipo_d][3]+Ciudad.MODELOS[tipo_d][4])
	return base*ACTIVIDAD[motivo][franja(h)]*actividad*exp(-dist/ALCANCE)

## Elige destino ponderado; devuelve 0 si no hay candidato. Los ids
## válidos nunca son 0: edificios y vías son >0, portales exteriores <0.
func _elegir(oid: int,motivo: String,h: float) -> int:
	var origen_portal := _portales.has(oid)
	var po: Dictionary = (_portales[oid] if origen_portal else _indice[oid]).o
	var candidatos := []
	for did: int in _indice:
		if did==oid:
			continue
		var info: Dictionary = _indice[did]
		var d: Dictionary = info.o
		var dist: float = po.p.distance_to(d.p)
		if _inaccesibles.has("%d>%d|%s"%[oid,did,str(ciudad.red.cierres)]):
			continue
		var p := _peso_destino(info.clase,d.tipo,motivo,h,dist)
		if p>0.:
			candidatos.append({id=did,peso=p})
	# Los portales solo compiten como destino cuando el motivo admite la
	# clase exterior; un portal nunca genera viajes hacia otro portal.
	if not origen_portal and "exterior" in ATRACTIVO.get(motivo,{}):
		for pid: int in _portales:
			var dist2: float = po.p.distance_to(_portales[pid].o.p)
			if _inaccesibles.has("%d>%d|%s"%[oid,pid,str(ciudad.red.cierres)]):
				continue
			var p2 := _peso_destino("exterior","EXT",motivo,h,dist2)
			if p2>0.:
				candidatos.append({id=pid,peso=p2})
	if candidatos.is_empty():
		return 0
	var suma := 0.
	for c: Dictionary in candidatos:
		suma += c.peso
	var tiro := rng.randf()*suma
	for c: Dictionary in candidatos:
		tiro -= c.peso
		if tiro<=0.:
			return c.id
	return candidatos.back().id

func _encolar(oid: int,did: int,motivo: String,h: float) -> bool:
	var r := _ruta(oid,did)
	if r.is_empty():
		metricas.rechazadas += 1
		return false
	if cola.size()>=MAX_COLA:
		metricas.descartados += 1
		return false
	var ambito := "interurbano" if _portales.has(oid) or _portales.has(did) else "urbano"
	var solicitud := {origen=oid,destino=did,motivo=motivo,hora=h,reloj=reloj,
		ida=r.ida,vuelta=r.vuelta,distancia=r.distancia,estado="pendiente",
		ambito=ambito,frente=_acceso_de(did).punto}
	cola.append(solicitud)
	metricas.generados += 1
	metricas.en_cola = cola.size()
	metricas.por_motivo[motivo] = metricas.por_motivo.get(motivo,0)+1
	metricas.por_ambito[ambito] = metricas.por_ambito.get(ambito,0)+1
	var f := franja(h)
	metricas.por_franja[f] = metricas.por_franja.get(f,0)+1
	return true

## Solicitud explícita de viaje, usada por la integración y por NPC futuros.
## Acepta edificios (id positivo) y portales exteriores (id negativo);
## nunca portal con portal.
func solicitar(oid: int,did: int,motivo := "visita") -> Dictionary:
	_revisar()
	if oid==did or cola.size()>=MAX_COLA:
		return {}
	if _acceso_de(oid).is_empty() or _acceso_de(did).is_empty():
		return {}
	if _portales.has(oid) and _portales.has(did):
		return {}
	if not _encolar(oid,did,motivo,hora):
		return {}
	return cola.back()

## Destinos puntuados para un origen y motivo dados, ordenados de mayor a
## menor peso. Devuelve como máximo `maximo` entradas.
func destinos(oid: int,motivo: String,h := -1.,maximo := 32) -> Array:
	_revisar()
	var hh := hora if h<0. else h
	var lista := []
	var origen_portal := _portales.has(oid)
	var po: Dictionary
	if origen_portal:
		po = _portales[oid].o
	elif _indice.has(oid):
		po = _indice[oid].o
	else:
		return lista
	for did: int in _indice:
		if did==oid:
			continue
		var info: Dictionary = _indice[did]
		var d: Dictionary = info.o
		var dist: float = po.p.distance_to(d.p)
		var p := _peso_destino(info.clase,d.tipo,motivo,hh,dist)
		if p>0. and not _inaccesibles.has("%d>%d|%s"%[oid,did,str(ciudad.red.cierres)]):
			lista.append({id=did,tipo=d.tipo,clase=info.clase,peso=p,
				posicion=d.p,via=d.via,frente=d.frente,exterior=false})
	if not origen_portal and "exterior" in ATRACTIVO.get(motivo,{}):
		for pid: int in _portales:
			var dist2: float = po.p.distance_to(_portales[pid].o.p)
			var p2 := _peso_destino("exterior","EXT",motivo,hh,dist2)
			if p2>0. and not _inaccesibles.has("%d>%d|%s"%[oid,pid,str(ciudad.red.cierres)]):
				lista.append({id=pid,tipo="EXT",clase="exterior",peso=p2,
					posicion=_portales[pid].o.p,via=0,frente=_portales[pid].o.p,
					exterior=true})
	lista.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.peso>b.peso)
	return lista.slice(0,maximo)

func paso(dt: float,h := -1.) -> void:
	if h>=0.:
		hora = h
	reloj += dt
	_revisar()
	var f := franja(hora)
	var vencidos := []
	for oid: int in proximos:
		if proximos[oid]<=reloj:
			vencidos.append(oid)
	for oid: int in vencidos:
		_decidir(oid,f)

func _decidir(oid: int,f: String) -> void:
	var clase := ""
	if _indice.has(oid):
		clase = _indice[oid].clase
	elif _portales.has(oid):
		clase = "exterior"
	else:
		proximos[oid] = reloj+rng.randf_range(PERIODO*.6,PERIODO*1.6)
		return
	var periodo := PERIODO*PERIODOS_EXTERIOR if clase=="exterior" else PERIODO
	# La demanda exterior de entrada participa con una fracción del peso
	# potencial para que la carretera no vierta todo su flujo en el barrio.
	var factor := PARTICIPACION_EXTERIOR if clase=="exterior" else 1.
	var motivos := []
	for motivo: String in ORIGENES:
		if clase in ORIGENES[motivo] and ACTIVIDAD[motivo][f]>0.:
			motivos.append(motivo)
	if motivos.is_empty():
		proximos[oid] = reloj+rng.randf_range(periodo*.6,periodo*1.6)
		return
	var suma := 0.
	for motivo: String in motivos:
		suma += ACTIVIDAD[motivo][f]*factor
	var tiro := rng.randf()*suma
	var motivo: String = motivos[0]
	for m: String in motivos:
		tiro -= ACTIVIDAD[m][f]*factor
		if tiro<=0.:
			motivo = m
			break
	var did := _elegir(oid,motivo,hora)
	if did!=0:
		_encolar(oid,did,motivo,hora)
	proximos[oid] = reloj+rng.randf_range(periodo*.7,periodo*1.4)

## Cancela las solicitudes que tocan un edificio y lo retira del índice.
## Los portales no se invalidan: dependen de la red, no de las obras.
func invalidar(oid: int) -> void:
	# La marca se toma antes de _revisar(): la demolición ya puede haber
	# sacado al edificio del índice reconstruido y aun así hay que limpiar
	# sus solicitudes pendientes. Los portales nunca se invalidan.
	var indexado := _indice.has(oid)
	_revisar()
	if not indexado:
		return
	var quedan: Array[Dictionary] = []
	var canceladas := 0
	for s: Dictionary in cola:
		if s.origen==oid or s.destino==oid:
			canceladas += 1
		else:
			quedan.append(s)
	cola = quedan
	metricas.en_cola = cola.size()
	metricas.cancelados += canceladas
	_indice.erase(oid)
	proximos.erase(oid)

func _cambio(o: Dictionary,alta: bool) -> void:
	if not alta and _indice.has(o.id):
		invalidar(o.id)

## Edificios accesibles del índice agrupados por clase.
func conteo() -> Dictionary:
	_revisar()
	var r := {residencia=0,comercio=0,servicio=0}
	for id: int in _indice:
		r[_indice[id].clase] += 1
	r.total = _indice.size()
	r.exterior = _portales.size()
	return r

func metricas_actuales() -> Dictionary:
	var m := metricas.duplicate(true)
	m.en_cola = cola.size()
	m.reloj = reloj
	m.hora = hora
	m.entidades = _indice.size()
	m.exteriores = _portales.size()
	m.franja = franja(hora)
	return m

func exportar() -> Dictionary:
	_revisar()
	var solicitudes := []
	for s: Dictionary in cola:
		solicitudes.append(s.duplicate(true))
	var tiempos := {}
	for oid: int in proximos:
		tiempos[oid] = proximos[oid]
	var registro := metricas.duplicate(true)
	registro.en_cola = cola.size()
	return {semilla=semilla,rng_state=rng.state,reloj=reloj,hora=hora,
		cola=solicitudes,proximos=tiempos,inaccesibles=_inaccesibles.keys(),
		metricas=registro}

func restaurar(estado: Dictionary) -> bool:
	if estado.is_empty() or not estado.has("cola") or not estado.has("rng_state"):
		return false
	semilla = estado.get("semilla",semilla)
	rng.state = estado.rng_state
	reloj = estado.get("reloj",0.)
	hora = estado.get("hora",8.)
	cola.clear()
	for s: Dictionary in estado.cola:
		cola.append(s.duplicate(true))
	proximos.clear()
	for k: Variant in estado.get("proximos",{}):
		proximos[int(k)] = estado.proximos[k]
	metricas = estado.get("metricas",metricas).duplicate(true)
	if not metricas.has("por_ambito"):
		metricas.por_ambito = {urbano=0,interurbano=0}
	_revision = -1
	_revisar()
	for k: Variant in estado.get("inaccesibles",[]):
		_inaccesibles[k] = true
	metricas.inaccesibles = _inaccesibles.size()
	metricas.en_cola = cola.size()
	return true
