extends RefCounted
## Demanda de desplazamientos urbanos e interurbanos.
## Genera solicitudes entre edificios terminados y portales rurales, delegando
## la búsqueda de rutas en el kernel único de red.gd y compartiendo su estado
## con el tráfico real (desvio.gd) y el panel de diagnóstico.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")

const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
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
	"patrulla":{matutino=.7,comercial=.8,vespertino=.9,nocturno=.75},
}
## Atractivo base del destino según motivo y clase de edificio.
const ATRACTIVO := {
	"salida":{"comercio":.5,"servicio":1.0,"residencia":0.},
	"regreso":{"residencia":1.0},
	"visita":{"residencia":1.0,"exterior":.3},
	"cliente":{"comercio":1.0},
	"proveedor":{"comercio":.8},
	"servicio":{"servicio":1.0,"comercio":.4,"residencia":.65,"exterior":.4},
	"laboral":{"exterior":1.0},
	"compras":{"exterior":1.0},
	"patrulla":{"residencia":.85,"comercio":.75,"servicio":.3,"exterior":.35},
}
## Clases de origen válidas por motivo («comercio» y «servicio» sustituyen a
## la clase muerta «actividad»).
const ORIGENES := {
	"salida":["residencia"],
	"regreso":["comercio","servicio","exterior"],
	"visita":["residencia","exterior"],
	"cliente":["residencia","exterior"],
	"proveedor":["comercio","servicio","exterior"],
	"servicio":["residencia","servicio","exterior"],
	"laboral":["residencia"],
	"compras":["residencia"],
	"patrulla":["servicio"],
}

var ciudad: Ciudad
var rng := RandomNumberGenerator.new()
var semilla := 0
var reloj := 0.
var hora := 8.
var siguiente_id := 1
var proximos := {}
var cola: Array[Dictionary] = []
var activas: Dictionary = {}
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
	metricas = {
		generados=0,atendidas=0,en_curso=0,en_cola=0,cancelados=0,
		descartados=0,inaccesibles=0,rechazadas=0,
		por_motivo={},por_franja={},
		por_ambito={urbano=0,interurbano=0,patrulla=0},
		visitados_edificios={},
	}
	ciudad.cambio.connect(_cambio)
	ciudad.etapa.connect(_on_etapa)
	ciudad.acceso_modificado.connect(_on_acceso_modificado)

func franja(h: float) -> String:
	var t := fposmod(h,24.)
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

func _clave_cierres() -> String:
	if ciudad.red==null or ciudad.red.cierres.is_empty():
		return ""
	var ks: Array = ciudad.red.cierres.keys()
	ks.sort()
	return str(ks)

func _id_portal_estable(nodo: Vector2i) -> int:
	# Codificación negativa determinista por coordenada de nudo rural.
	return -1 - ((nodo.x + 512) * 1024 + (nodo.y + 512))

func _on_etapa(obra: Dictionary) -> void:
	if int(obra.get("etapa",0))>=5 and int(obra.get("via",-1))>0 and obra.get("error","")=="":
		_mantenimiento()

func _on_acceso_modificado(obra: Dictionary) -> void:
	var oid: int = int(obra.get("id",0))
	if oid<=0:
		return
	_rutas.clear()
	_inaccesibles.clear()
	metricas.inaccesibles = 0
	if _indice.has(oid):
		_indice.erase(oid)
	_mantenimiento()
	_depurar_cola()

func _depurar_cola() -> void:
	if cola.is_empty():
		return
	var red := ciudad.red
	var quedan: Array[Dictionary] = []
	var canceladas := 0
	for s: Dictionary in cola:
		var oid: int = int(s.get("origen",0))
		var did: int = int(s.get("destino",0))
		var valida := (_indice.has(oid) or _portales.has(oid)) and (_indice.has(did) or _portales.has(did))
		if valida and red!=null:
			for cid: Variant in s.get("ida",[]):
				if not red.carriles.has(str(cid)) or red.cierres.has(red.carriles[str(cid)].via):
					valida = false
					break
		if valida and red!=null:
			for cid: Variant in s.get("vuelta",[]):
				if not red.carriles.has(str(cid)) or red.cierres.has(red.carriles[str(cid)].via):
					valida = false
					break
		if valida:
			quedan.append(s)
		else:
			canceladas += 1
	if canceladas>0:
		cola = quedan
		metricas.cancelados = int(metricas.get("cancelados",0)) + canceladas
		metricas.en_cola = cola.size()

func _revisar() -> void:
	if ciudad.revision!=_revision:
		_revision = ciudad.revision
		_indice.clear()
		_rutas.clear()
		_inaccesibles.clear()
		metricas.inaccesibles = 0
		var anteriores := proximos.duplicate()
		proximos.clear()
		var ids_obj: Array = ciudad.objetos.keys()
		ids_obj.sort()
		for oid_v: Variant in ids_obj:
			var o: Dictionary = ciudad.objetos[oid_v]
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
		var pids: Array = _portales.keys()
		pids.sort()
		for pid: int in pids:
			if anteriores.has(pid):
				proximos[pid] = anteriores[pid]
			else:
				proximos[pid] = reloj+rng.randf_range(.5,PERIODO*PERIODOS_EXTERIOR)
		_depurar_cola()
	# Las altas por fin de obra y los cambios de acceso emiten sus propias señales.

func _mantenimiento() -> void:
	var ids_obj: Array = ciudad.objetos.keys()
	ids_obj.sort()
	for oid_v: Variant in ids_obj:
		var o: Dictionary = ciudad.objetos[oid_v]
		if o.clase!="obra" or o.etapa!=5 or o.via<=0 or o.get("error","")!="" or _indice.has(o.id):
			continue
		var acceso := _acceso(o)
		if acceso.carriles.is_empty():
			continue
		_indice[o.id] = {o=o,clase=_clase(o),acceso=acceso}
		proximos[o.id] = reloj+rng.randf_range(.2,PERIODO)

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

func _carriles_rurales(nodo: Vector2i) -> Dictionary:
	var entradas: Array[String] = []
	var salidas: Array[String] = []
	var todos: Array[String] = []
	var vistos := {}
	if ciudad.red==null or not ciudad.red.cruces.has(nodo):
		return {entradas=entradas,salidas=salidas,todos=todos}
	var cr: Dictionary = ciudad.red.cruces[nodo]
	for id: String in cr.entradas:
		if ciudad.red.carriles[id].via==0:
			entradas.append(id)
			if not vistos.has(id):
				vistos[id] = true
				todos.append(id)
	for id: String in cr.salidas:
		if ciudad.red.carriles[id].via==0:
			salidas.append(id)
			if not vistos.has(id):
				vistos[id] = true
				todos.append(id)
	return {entradas=entradas,salidas=salidas,todos=todos}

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
	for nodo: Vector2i in lista:
		var info_c := _carriles_rurales(nodo)
		if info_c.todos.is_empty():
			continue
		var pid := _id_portal_estable(nodo)
		var punto := Vector2(nodo.x,nodo.y)
		r[pid] = {
			id=pid,
			clase="exterior",
			nodo=nodo,
			o={id=pid,tipo="EXT",p=punto,via=0,frente=punto},
			acceso={
				via=0,punto=punto,nodo=nodo,
				carriles=info_c.todos,
				entradas=info_c.entradas,
				salidas=info_c.salidas,
				offsets={},
			},
		}
	return r

func _acceso(o: Dictionary) -> Dictionary:
	var punto_acceso: Vector2 = o.salida if bool(o.get("garaje",false)) and o.has("salida") else o.frente
	var carriles := []
	var candidatos: Array = ciudad.red.carriles_por_via.get(o.via,[])
	for id_v: Variant in candidatos:
		var id: String = str(id_v)
		if not ciudad.red.carriles.has(id):
			continue
		var c: Dictionary = ciudad.red.carriles[id]
		var s: float = c.eje.get_closest_offset(punto_acceso)
		var d: float = c.eje.sample_baked(s).distance_to(punto_acceso)
		if d<6.5:
			carriles.append({id=id,d=d,offset=s})
	carriles.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.d<b.d)
	var unicos: Array[String] = []
	var offsets := {}
	var vistos := {}
	for e: Dictionary in carriles:
		if vistos.has(e.id):
			continue
		vistos[e.id] = true
		unicos.append(e.id)
		offsets[e.id] = float(e.offset)
		if unicos.size()>=4:
			break
	return {via=o.via,punto=punto_acceso,frente=o.frente,carriles=unicos,offsets=offsets}

func _acceso_de(id: int) -> Dictionary:
	if _indice.has(id):
		return _indice[id].acceso
	if _portales.has(id):
		return _portales[id].acceso
	return {}

func _guardar_inaccesible(clave: String) -> void:
	if _inaccesibles.size()>=MAX_CACHE:
		_inaccesibles.clear()
	_inaccesibles[clave] = true
	metricas.inaccesibles = _inaccesibles.size()

## Ruta ida y vuelta delegada al kernel único de red.gd.
func _ruta(oid: int,did: int,tipo_vehiculo := 0) -> Dictionary:
	var ckey := _clave_cierres()
	var clave := "%d>%d|%s"%[oid,did,ckey]
	if tipo_vehiculo==0 and _rutas.has(clave):
		return _rutas[clave]
	var resultado := {}
	var a := _acceso_de(oid)
	var b := _acceso_de(did)
	var o_portal := _portales.has(oid)
	var d_portal := _portales.has(did)
	if not a.is_empty() and not b.is_empty() and oid!=did and not (o_portal and d_portal):
		var orig_ida: Array = a.get("entradas",a.carriles) if o_portal else a.carriles
		var dest_ida: Array = b.get("salidas",b.carriles) if d_portal else b.carriles
		if orig_ida.is_empty():
			orig_ida = a.carriles
		if dest_ida.is_empty():
			dest_ida = b.carriles
		var opts_ida := {permitir_salida_rural=d_portal}
		var ida: Dictionary = ciudad.red.camino_entre(orig_ida,dest_ida,tipo_vehiculo,false,{},-1.,-1.,opts_ida)
		if not ida.is_empty():
			var orig_v: Array = b.get("entradas",b.carriles) if d_portal else b.carriles
			var dest_v: Array = a.get("salidas",a.carriles) if o_portal else a.carriles
			if orig_v.is_empty():
				orig_v = b.carriles
			if dest_v.is_empty():
				dest_v = a.carriles
			var opts_v := {permitir_salida_rural=o_portal}
			var vuelta: Dictionary = ciudad.red.camino_entre(orig_v,dest_v,tipo_vehiculo,false,{},-1.,-1.,opts_v)
			if not vuelta.is_empty():
				resultado = {ida=ida.ruta,vuelta=vuelta.ruta,distancia=float(ida.coste)}
	if tipo_vehiculo==0:
		if resultado.is_empty():
			_guardar_inaccesible(clave)
		if _rutas.size()>=MAX_CACHE:
			_rutas.clear()
		_rutas[clave] = resultado
	return resultado

func _peso_destino(clase_d: String,tipo_d: String,motivo: String,h: float,dist: float) -> float:
	var base: float = float(ATRACTIVO.get(motivo,{}).get(clase_d,0.))
	if base<=0.:
		return 0.
	var actividad: float = ACTIVIDAD_EXTERIOR if tipo_d=="EXT" \
		else float(Ciudad.MODELOS[tipo_d][3]+Ciudad.MODELOS[tipo_d][4])
	return base*float(ACTIVIDAD[motivo][franja(h)])*actividad*exp(-dist/ALCANCE)

func _tiene_candidatos(oid: int,motivo: String) -> bool:
	var origen_portal := _portales.has(oid)
	var attr: Dictionary = ATRACTIVO.get(motivo,{})
	if attr.is_empty():
		return false
	for did: int in _indice:
		if did!=oid and float(attr.get(_indice[did].clase,0.))>0.:
			return true
	if not origen_portal and float(attr.get("exterior",0.))>0. and not _portales.is_empty():
		return true
	return false

func _elegir(oid: int,motivo: String,h: float) -> int:
	var origen_portal := _portales.has(oid)
	var po: Dictionary = (_portales[oid] if origen_portal else _indice[oid]).o
	var ckey := _clave_cierres()
	var candidatos := []
	var dids: Array = _indice.keys()
	dids.sort()
	for did: int in dids:
		if did==oid:
			continue
		var info: Dictionary = _indice[did]
		var d: Dictionary = info.o
		var dist: float = po.p.distance_to(d.p)
		if _inaccesibles.has("%d>%d|%s"%[oid,did,ckey]):
			continue
		var p := _peso_destino(info.clase,d.tipo,motivo,h,dist)
		if p>0.:
			candidatos.append({id=did,peso=p})
	if not origen_portal and "exterior" in ATRACTIVO.get(motivo,{}):
		var pids: Array = _portales.keys()
		pids.sort()
		for pid: int in pids:
			var dist2: float = po.p.distance_to(_portales[pid].o.p)
			if _inaccesibles.has("%d>%d|%s"%[oid,pid,ckey]):
				continue
			var p2 := _peso_destino("exterior","EXT",motivo,h,dist2)
			if p2>0.:
				candidatos.append({id=pid,peso=p2})
	if candidatos.is_empty():
		return 0
	var suma := 0.
	for c: Dictionary in candidatos:
		suma += float(c.peso)
	var tiro := rng.randf()*suma
	for c: Dictionary in candidatos:
		tiro -= float(c.peso)
		if tiro<=0.:
			return int(c.id)
	return int(candidatos.back().id)

func _es_estacionable(did: int) -> bool:
	if not _indice.has(did):
		return false
	var tipo: String = str(_indice[did].o.get("tipo",""))
	return CatEdif.es_vivienda(tipo) or tipo in ["P02","P10"]

func _encolar(oid: int,did: int,motivo: String,h: float) -> bool:
	var tipo_ruta := 47 if motivo=="patrulla" else 0
	var r := _ruta(oid,did,tipo_ruta)
	if r.is_empty():
		metricas.rechazadas = int(metricas.get("rechazadas",0)) + 1
		return false
	if cola.size()>=MAX_COLA:
		metricas.descartados = int(metricas.get("descartados",0)) + 1
		return false
	var es_patrulla := motivo=="patrulla"
	var ambito := "patrulla" if es_patrulla else ("interurbano" if _portales.has(oid) or _portales.has(did) else "urbano")
	var cat_pref := "patrullas" if es_patrulla else ("camiones" if motivo=="proveedor" else "")
	var sid := siguiente_id
	siguiente_id += 1
	var solicitud := {
		solicitud_id=sid,
		origen=oid,destino=did,motivo=motivo,hora=h,reloj=reloj,
		ida=r.ida,vuelta=r.vuelta,distancia=r.distancia,estado="pendiente",
		ambito=ambito,frente=_acceso_de(did).punto,
		categoria_preferida=cat_pref,
		estacionar=_es_estacionable(did),
	}
	cola.append(solicitud)
	metricas.generados = int(metricas.get("generados",0)) + 1
	metricas.en_cola = cola.size()
	metricas.por_motivo[motivo] = int(metricas.por_motivo.get(motivo,0)) + 1
	if not metricas.por_ambito.has(ambito):
		metricas.por_ambito[ambito] = 0
	metricas.por_ambito[ambito] = int(metricas.por_ambito[ambito]) + 1
	var f := franja(h)
	metricas.por_franja[f] = int(metricas.por_franja.get(f,0)) + 1
	return true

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

## Despacha la primera solicitud pendiente compatible con el acceso rural,
## el tipo vehicular y el sentido de marcha. Marca la solicitud como en curso
## y devuelve sus paradas físicas (`hitos`) listas para ruteo multi-parada.
func despachar_para(nodo_acceso: Vector2i,tipo_vehiculo: int,signo: int,red: RefCounted) -> Dictionary:
	_revisar()
	if cola.is_empty():
		return {}
	var def := Cat.obtener(tipo_vehiculo)
	var cat := Dist.categoria_de(def)
	var es_patrulla_v := cat=="patrullas" or tipo_vehiculo==47
	var es_pesado_v := Cat.es_pesado(tipo_vehiculo)
	var entrada_rural: String = str(red.rural(nodo_acceso,true,signo))
	if entrada_rural=="":
		return {}
	var elegido_idx := -1
	var mejor_score := -1
	for i in cola.size():
		var s: Dictionary = cola[i]
		var motivo: String = str(s.get("motivo",""))
		var cat_pref: String = str(s.get("categoria_preferida",""))
		# Patrullas reservan exclusivamente solicitudes de patrullaje cuando existan.
		if cat_pref=="patrullas" and not es_patrulla_v:
			continue
		if es_pesado_v and _es_destino_residencial(int(s.destino)):
			continue
		var oid: int = int(s.origen)
		var did: int = int(s.destino)
		if not (_indice.has(oid) or _portales.has(oid)) or not (_indice.has(did) or _portales.has(did)):
			continue
		var hitos := _construir_hitos(s)
		if hitos.is_empty():
			continue
		# Comprobar que la primera parada es alcanzable con este tipo de vehículo.
		var cands_0: Array = hitos[0].get("carriles",[])
		var comp_0 := false
		for cid: String in cands_0:
			if red.compatible(cid,tipo_vehiculo) and not red.cierres.has(red.carriles[cid].via):
				comp_0 = true
				break
		if not comp_0:
			continue
		var score := 10
		if cat_pref=="patrullas" and es_patrulla_v:
			score += 50
		elif cat_pref!="" and cat_pref==cat:
			score += 20
		if _portales.has(oid) and _portales[oid].get("nodo",Vector2i.ZERO)==nodo_acceso:
			score += 15
		if _portales.has(did) and _portales[did].get("nodo",Vector2i.ZERO)==nodo_acceso:
			score += 5
		if score>mejor_score:
			mejor_score = score
			elegido_idx = i
	if elegido_idx<0:
		return {}
	var sol: Dictionary = cola.pop_at(elegido_idx)
	sol.estado = "en_curso"
	sol.vehiculo_tipo = tipo_vehiculo
	sol.hitos = _construir_hitos(sol)
	var sid: int = int(sol.solicitud_id)
	activas[sid] = sol
	metricas.en_cola = cola.size()
	metricas.en_curso = activas.size()
	return sol

func _es_destino_residencial(did: int) -> bool:
	return _indice.has(did) and _indice[did].clase=="residencia"

func _construir_hitos(sol: Dictionary) -> Array[Dictionary]:
	var hitos: Array[Dictionary] = []
	var oid: int = int(sol.origen)
	var did: int = int(sol.destino)
	var motivo: String = str(sol.get("motivo",""))
	if _indice.has(oid):
		var a: Dictionary = _indice[oid].acceso
		var o_tipo: String = str(_indice[oid].o.tipo)
		hitos.append({
			edificio=oid,
			rol="origen",
			carriles=a.carriles.duplicate(),
			offsets=a.get("offsets",{}).duplicate(),
			punto=a.punto,
			cumplido=false,
			estacionar=(motivo=="patrulla" and o_tipo=="P02" and not _indice.has(did)),
		})
	if _indice.has(did):
		var b: Dictionary = _indice[did].acceso
		var d_tipo: String = str(_indice[did].o.tipo)
		hitos.append({
			edificio=did,
			rol="destino",
			carriles=b.carriles.duplicate(),
			offsets=b.get("offsets",{}).duplicate(),
			punto=b.punto,
			cumplido=false,
			estacionar=bool(sol.get("estacionar",false)) and (CatEdif.es_vivienda(d_tipo) or d_tipo in ["P02","P10"]),
		})
	return hitos

## Marca una solicitud en curso como atendida (solo tras paso físico por el destino).
func completar(solicitud_id: int) -> bool:
	if not activas.has(solicitud_id):
		return false
	var sol: Dictionary = activas[solicitud_id]
	activas.erase(solicitud_id)
	metricas.atendidas = int(metricas.get("atendidas",0)) + 1
	metricas.en_curso = activas.size()
	var visitados: Dictionary = metricas.get("visitados_edificios",{})
	var did: int = int(sol.get("destino",0))
	var oid: int = int(sol.get("origen",0))
	if did>0:
		visitados[did] = int(visitados.get(did,0)) + 1
	if oid>0:
		visitados[oid] = int(visitados.get(oid,0)) + 1
	metricas.visitados_edificios = visitados
	return true

func cancelar_activa(solicitud_id: int) -> bool:
	if not activas.has(solicitud_id):
		return false
	activas.erase(solicitud_id)
	metricas.cancelados = int(metricas.get("cancelados",0)) + 1
	metricas.en_curso = activas.size()
	return true

## Devuelve a la cola una solicitud que no pudo iniciar su ingreso en este tick
## (sin contabilizarla como cancelación espuria).
func devolver_a_cola(solicitud_id: int) -> bool:
	if not activas.has(solicitud_id):
		return false
	var sol: Dictionary = activas[solicitud_id]
	activas.erase(solicitud_id)
	sol.estado = "pendiente"
	if cola.size()<MAX_COLA:
		cola.push_front(sol)
	else:
		metricas.descartados = int(metricas.get("descartados",0)) + 1
	metricas.en_cola = cola.size()
	metricas.en_curso = activas.size()
	return true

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
	var ckey := _clave_cierres()
	for did: int in _indice:
		if did==oid:
			continue
		var info: Dictionary = _indice[did]
		var d: Dictionary = info.o
		var dist: float = po.p.distance_to(d.p)
		var p := _peso_destino(info.clase,d.tipo,motivo,hh,dist)
		if p>0. and not _inaccesibles.has("%d>%d|%s"%[oid,did,ckey]):
			lista.append({id=did,tipo=d.tipo,clase=info.clase,peso=p,
				posicion=d.p,via=d.via,frente=d.frente,exterior=false})
	if not origen_portal and "exterior" in ATRACTIVO.get(motivo,{}):
		for pid: int in _portales:
			var dist2: float = po.p.distance_to(_portales[pid].o.p)
			var p2 := _peso_destino("exterior","EXT",motivo,hh,dist2)
			if p2>0. and not _inaccesibles.has("%d>%d|%s"%[oid,pid,ckey]):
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
	var vencidos: Array = []
	for oid: int in proximos:
		if proximos[oid]<=reloj:
			vencidos.append(oid)
	vencidos.sort()
	for oid: int in vencidos:
		_decidir(oid,f)

func _decidir(oid: int,f: String) -> void:
	var clase := ""
	var tipo_o := ""
	if _indice.has(oid):
		clase = _indice[oid].clase
		tipo_o = str(_indice[oid].o.tipo)
	elif _portales.has(oid):
		clase = "exterior"
		tipo_o = "EXT"
	else:
		proximos[oid] = reloj+rng.randf_range(PERIODO*.6,PERIODO*1.6)
		return
	var periodo := PERIODO*PERIODOS_EXTERIOR if clase=="exterior" else PERIODO
	var factor := PARTICIPACION_EXTERIOR if clase=="exterior" else 1.
	var motivos: Array[String] = []
	for motivo: String in ORIGENES:
		if motivo=="patrulla" and tipo_o!="P02":
			continue
		if clase in ORIGENES[motivo] and float(ACTIVIDAD[motivo][f])>0. and _tiene_candidatos(oid,motivo):
			motivos.append(motivo)
	if motivos.is_empty():
		proximos[oid] = reloj+rng.randf_range(periodo*.6,periodo*1.6)
		return
	var suma := 0.
	for motivo: String in motivos:
		suma += float(ACTIVIDAD[motivo][f])*factor
	var tiro := rng.randf()*suma
	var motivo: String = motivos[0]
	for m: String in motivos:
		tiro -= float(ACTIVIDAD[m][f])*factor
		if tiro<=0.:
			motivo = m
			break
	var did := _elegir(oid,motivo,hora)
	if did!=0:
		_encolar(oid,did,motivo,hora)
	proximos[oid] = reloj+rng.randf_range(periodo*.7,periodo*1.4)

func invalidar(oid: int) -> void:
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
	for sid: int in activas.keys():
		var sa: Dictionary = activas[sid]
		if int(sa.get("origen",0))==oid or int(sa.get("destino",0))==oid:
			activas.erase(sid)
			canceladas += 1
	metricas.en_cola = cola.size()
	metricas.en_curso = activas.size()
	metricas.cancelados = int(metricas.get("cancelados",0)) + canceladas
	_indice.erase(oid)
	proximos.erase(oid)

func _cambio(o: Dictionary,alta: bool) -> void:
	if not alta and _indice.has(o.id):
		invalidar(o.id)

func conteo() -> Dictionary:
	_revisar()
	var r := {residencia=0,comercio=0,servicio=0}
	for id: int in _indice:
		r[_indice[id].clase] += 1
	r.total = _indice.size()
	r.exterior = _portales.size()
	return r

func resumen_cobertura() -> Dictionary:
	_revisar()
	var total := _indice.size()
	var visitados_map: Dictionary = metricas.get("visitados_edificios",{})
	var visitados := 0
	for eid: int in _indice:
		if visitados_map.has(eid):
			visitados += 1
	var pct := 100.0 * float(visitados) / float(maxi(1,total)) if total>0 else 0.0
	return {
		total_edificios=total,
		visitados=visitados,
		pct_cobertura=snappedf(pct,0.1),
		generados=int(metricas.get("generados",0)),
		atendidas=int(metricas.get("atendidas",0)),
		en_curso=activas.size(),
		en_cola=cola.size(),
		rechazadas=int(metricas.get("rechazadas",0)),
		cancelados=int(metricas.get("cancelados",0)),
		descartados=int(metricas.get("descartados",0)),
	}

func metricas_actuales() -> Dictionary:
	var m := metricas.duplicate(true)
	m.en_cola = cola.size()
	m.en_curso = activas.size()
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
	var act_serial := {}
	var act_ids: Array = activas.keys()
	act_ids.sort()
	for sid: int in act_ids:
		act_serial[sid] = activas[sid].duplicate(true)
	var tiempos := {}
	var p_ids: Array = proximos.keys()
	p_ids.sort()
	for oid: int in p_ids:
		tiempos[oid] = proximos[oid]
	var registro := metricas.duplicate(true)
	registro.en_cola = cola.size()
	registro.en_curso = activas.size()
	return {
		semilla=semilla,rng_state=rng.state,reloj=reloj,hora=hora,
		siguiente_id=siguiente_id,
		cola=solicitudes,activas=act_serial,proximos=tiempos,
		inaccesibles=_inaccesibles.keys(),metricas=registro,
	}

func restaurar(estado: Dictionary) -> bool:
	if estado.is_empty() or not estado.has("cola") or not estado.has("rng_state"):
		return false
	semilla = int(estado.get("semilla",semilla))
	rng.state = estado.rng_state
	reloj = float(estado.get("reloj",0.))
	hora = float(estado.get("hora",8.))
	siguiente_id = int(estado.get("siguiente_id",1))
	cola.clear()
	for s: Dictionary in estado.cola:
		cola.append(s.duplicate(true))
	activas.clear()
	if estado.has("activas") and estado.activas is Dictionary:
		for k: Variant in estado.activas.keys():
			activas[int(k)] = estado.activas[k].duplicate(true)
	proximos.clear()
	for k: Variant in estado.get("proximos",{}):
		proximos[int(k)] = float(estado.proximos[k])
	metricas = estado.get("metricas",metricas).duplicate(true)
	if not metricas.has("por_ambito"):
		metricas.por_ambito = {urbano=0,interurbano=0,patrulla=0}
	if not metricas.has("atendidas"):
		metricas.atendidas = 0
	if not metricas.has("en_curso"):
		metricas.en_curso = activas.size()
	if not metricas.has("visitados_edificios"):
		metricas.visitados_edificios = {}
	_revision = -1
	_revisar()
	for k: Variant in estado.get("inaccesibles",[]):
		_inaccesibles[k] = true
	metricas.inaccesibles = _inaccesibles.size()
	metricas.en_cola = cola.size()
	metricas.en_curso = activas.size()
	return true
