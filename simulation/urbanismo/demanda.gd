extends RefCounted
## Demanda de desplazamientos urbanos. Genera solicitudes de viaje entre
## edificios terminados; no mueve vehículos ni toca la red vial.
## La integración con el tráfico se decide fuera de este módulo.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

const MAX_COLA := 48
const MAX_CACHE := 512
const ALCANCE := 350.
const PERIODO := 9.

## Multiplicadores por franja horaria para cada motivo de desplazamiento.
const ACTIVIDAD := {
	"salida":{matutino=1.0,comercial=.55,vespertino=.4,nocturno=.08},
	"regreso":{matutino=.04,comercial=.12,vespertino=1.0,nocturno=.85},
	"visita":{matutino=.12,comercial=.35,vespertino=.55,nocturno=.4},
	"cliente":{matutino=.15,comercial=1.0,vespertino=.75,nocturno=.05},
	"proveedor":{matutino=.5,comercial=.6,vespertino=.3,nocturno=0.},
	"servicio":{matutino=.8,comercial=.9,vespertino=.5,nocturno=.1},
}
## Atractivo base del destino según motivo y clase de edificio.
const ATRACTIVO := {
	"salida":{"comercio":.5,"servicio":1.0,"residencia":0.},
	"regreso":{"residencia":1.0},
	"visita":{"residencia":1.0},
	"cliente":{"comercio":1.0},
	"proveedor":{"comercio":.8},
	"servicio":{"servicio":1.0,"comercio":.25},
}
## Orígenes que puede tener cada motivo: todos los edificios terminados
## pueden producir salidas; los regresos y proveedores nacen de actividades.
const ORIGENES := {
	"salida":"residencia",
	"regreso":"actividad",
	"visita":"residencia",
	"cliente":"residencia",
	"proveedor":"actividad",
	"servicio":"residencia",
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
var _revision := -1
var _rutas := {}
var _inaccesibles := {}

func _init(c: Ciudad,semilla_mundo := 0) -> void:
	ciudad = c
	semilla = semilla_mundo if semilla_mundo else (c.mapa.semilla if c.mapa else 1)
	rng.seed = semilla
	metricas = {generados=0,en_cola=0,cancelados=0,descartados=0,inaccesibles=0,rechazadas=0,
		por_motivo={},por_franja={}}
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
		metas[id] = true
	# Si ambos edificios dan a un mismo carril, el trayecto ya está cubierto.
	for id: String in origen:
		if metas.has(id):
			return {ruta=[id],coste=0.}
	var pendientes := {}
	var coste := {}
	var padre := {}
	for id: String in origen:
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
			if b.is_empty():
				continue
			var g: Dictionary = ciudad.red.conectores.get(id+">"+sig,{})
			var total: float = coste[id]+b.largo/maxf(1.,b.vel)+(g.giro*1.6 if not g.is_empty() else 0.)
			if total<coste.get(sig,INF):
				padre[sig] = id
				coste[sig] = total
				pendientes[sig] = total
	return {}

## Ruta ida y vuelta entre dos edificios. El retorno es obligatorio:
## una entrada sin vuelta legal no genera demanda.
func _ruta(oid: int,did: int) -> Dictionary:
	var clave := "%d>%d"%[oid,did]
	if _rutas.has(clave):
		return _rutas[clave]
	var resultado := {}
	if _indice.has(oid) and _indice.has(did) and oid!=did:
		var ida := _buscar(_indice[oid].acceso.carriles,_indice[did].acceso.carriles)
		if not ida.is_empty():
			var vuelta := _buscar(_indice[did].acceso.carriles,_indice[oid].acceso.carriles)
			if not vuelta.is_empty():
				resultado = {ida=ida.ruta,vuelta=vuelta.ruta,distancia=ida.coste}
	if resultado.is_empty():
		_inaccesibles[clave] = true
		metricas.inaccesibles = _inaccesibles.size()
	if _rutas.size()>=MAX_CACHE:
		_rutas.clear()
	_rutas[clave] = resultado
	return resultado

func _peso(o: Dictionary,motivo: String,h: float,dist: float) -> float:
	var clase: String = _indice[o.id].clase if _indice.has(o.id) else _clase(o)
	var base: float = ATRACTIVO.get(motivo,{}).get(clase,0.)
	if base<=0.:
		return 0.
	var actividad: float = float(Ciudad.MODELOS[o.tipo][3]+Ciudad.MODELOS[o.tipo][4])
	var peso: float = base*ACTIVIDAD[motivo][franja(h)]*actividad*exp(-dist/ALCANCE)
	return peso

func _elegir(oid: int,motivo: String,h: float) -> int:
	var candidatos := []
	for did: int in _indice:
		if did==oid:
			continue
		var d: Dictionary = _indice[did].o
		var permitida: bool = _indice[did].clase in ATRACTIVO.get(motivo,{})
		if not permitida:
			continue
		var dist: float = _indice[oid].o.p.distance_to(d.p)
		if _inaccesibles.has("%d>%d"%[oid,did]):
			continue
		var p := _peso(d,motivo,h,dist)
		if p>0.:
			candidatos.append({id=did,peso=p})
	if candidatos.is_empty():
		return -1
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
	var solicitud := {origen=oid,destino=did,motivo=motivo,hora=h,reloj=reloj,
		ida=r.ida,vuelta=r.vuelta,distancia=r.distancia,estado="pendiente"}
	cola.append(solicitud)
	metricas.generados += 1
	metricas.en_cola = cola.size()
	metricas.por_motivo[motivo] = metricas.por_motivo.get(motivo,0)+1
	var f := franja(h)
	metricas.por_franja[f] = metricas.por_franja.get(f,0)+1
	return true

## Solicitud explícita de viaje, usada por la integración y por NPC futuros.
func solicitar(oid: int,did: int,motivo := "visita") -> Dictionary:
	_revisar()
	if not _indice.has(oid) or not _indice.has(did) or oid==did:
		return {}
	if cola.size()>=MAX_COLA:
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
	if not _indice.has(oid):
		return lista
	for did: int in _indice:
		if did==oid or not _indice[did].clase in ATRACTIVO.get(motivo,{}):
			continue
		var d: Dictionary = _indice[did].o
		var dist: float = _indice[oid].o.p.distance_to(d.p)
		var p := _peso(d,motivo,hh,dist)
		if p>0. and not _inaccesibles.has("%d>%d"%[oid,did]):
			lista.append({id=did,tipo=d.tipo,clase=_indice[did].clase,peso=p,
				posicion=d.p,via=d.via,frente=d.frente})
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
	var info: Dictionary = _indice[oid]
	var clase: String = info.clase
	var motivos := []
	for motivo: String in ORIGENES:
		var permitido: bool = (ORIGENES[motivo]=="residencia" and clase=="residencia") or (ORIGENES[motivo]=="actividad" and clase!="residencia")
		if permitido and ACTIVIDAD[motivo][f]>0.:
			motivos.append(motivo)
	if motivos.is_empty():
		proximos[oid] = reloj+rng.randf_range(PERIODO*.6,PERIODO*1.6)
		return
	var suma := 0.
	for motivo: String in motivos:
		suma += ACTIVIDAD[motivo][f]
	var tiro := rng.randf()*suma
	var motivo: String = motivos[0]
	for m: String in motivos:
		tiro -= ACTIVIDAD[m][f]
		if tiro<=0.:
			motivo = m
			break
	var did := _elegir(oid,motivo,hora)
	if did>=0:
		_encolar(oid,did,motivo,hora)
	proximos[oid] = reloj+rng.randf_range(PERIODO*.7,PERIODO*1.4)

## Cancela las solicitudes que tocan un edificio y lo retira del índice.
func invalidar(oid: int) -> void:
	_revisar()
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
	return r

func metricas_actuales() -> Dictionary:
	var m := metricas.duplicate(true)
	m.en_cola = cola.size()
	m.reloj = reloj
	m.hora = hora
	m.entidades = _indice.size()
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
	_revision = -1
	_revisar()
	for k: Variant in estado.get("inaccesibles",[]):
		_inaccesibles[k] = true
	metricas.inaccesibles = _inaccesibles.size()
	metricas.en_cola = cola.size()
	return true
