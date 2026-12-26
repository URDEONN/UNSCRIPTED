extends RefCounted
## Servicios provisionales sobre la misma red, flota y arbitraje que el tráfico civil.
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const Viaje = preload("res://simulation/urbanismo/viaje.gd")
const INTERVALO := 90
const MAX_PEDIDOS := 64
var paradas := {}
var invalidas := {}
var proximas := {}
var recorridos := {}
var completadas := 0
var suspendidos := 0
var pedidos: Array[int] = []
var revision := -1
var _planes := {}
var _destinos: Array[Dictionary] = []

func invalidar(o: Dictionary) -> void:
	if o.etapa==5:
		revision = -1

func solicitar_taxi(edificio: int) -> bool:
	if edificio<=0 or pedidos.size()>=MAX_PEDIDOS:
		return false
	pedidos.append(edificio)
	return true

func revisar(c: RefCounted,urbanos: Dictionary) -> void:
	if revision==c.revision:
		return
	revision = c.revision
	_planes.clear()
	paradas.clear()
	invalidas.clear()
	_destinos.clear()
	var ids: Array = c.mobiliario.keys()
	ids.sort()
	for id: int in ids:
		var m: Dictionary = c.mobiliario[id]
		if m.tipo!="paradero":
			continue
		var propiedades: Dictionary = m.get("propiedades",{})
		var taxi := bool(propiedades.get("taxi",false))
		var p := _proyectar(c,m.via,m.p,taxi)
		if p.is_empty():
			invalidas[id] = "Sin carril compatible o demasiado cerca del cruce"
			continue
		p.paradero = id
		p.taxi = taxi
		p.linea = str(propiedades.get("linea","local"))
		p.frecuencia = clampi(int(propiedades.get("frecuencia",INTERVALO)),10,1800)
		p.duracion = clampf(float(propiedades.get("detencion",6. if taxi else 8.)),1.,45.)
		paradas[id] = p
	for o: Dictionary in c.objetos.values():
		if o.clase!="obra" or o.etapa!=5 or o.via<=0:
			continue
		var p := _proyectar(c,o.via,o.acceso,true)
		if not p.is_empty():
			p.edificio = o.id
			_destinos.append(p)
	for i in range(pedidos.size()-1,-1,-1):
		if not c.objetos.has(pedidos[i]):
			pedidos.remove_at(i)
	for v: Viaje in urbanos.values():
		if v.ambito!="transporte":
			continue
		for h: Dictionary in v.hitos:
			if h.cumplido or h.get("omitido",false):
				continue
			var p: Dictionary = paradas.get(h.paradero,{})
			if h.paradero<0 and c.objetos.has(h.edificio):
				var o: Dictionary = c.objetos[h.edificio]
				p = _proyectar(c,o.via,o.acceso,true)
			if p.is_empty() or not v.ids.has(p.carril):
				h.omitido = true
				suspendidos += 1
			else:
				h.carril = p.carril
				h.offset = p.offset
				h.punto = p.punto

func _proyectar(c: RefCounted,via: int,pos: Vector2,taxi: bool) -> Dictionary:
	if via<=0 or c.red.cierres.has(via):
		return {}
	var mejor := {}
	var distancia := 13. if taxi else 8.
	for id: String in c.red.carriles_por_via.get(via,[]):
		var carril: Dictionary = c.red.carriles[id]
		if not taxi and not c.red.compatible(id,13):
			continue
		var eje: Curve2D = carril.eje
		var s := eje.get_closest_offset(pos)
		var espacio := minf(s,carril.largo-s)
		var p := eje.sample_baked(s)
		var t := eje.sample_baked(s+.5)-eje.sample_baked(s-.5)
		if t.cross(pos-p)<=0. or espacio<(5. if taxi else 8.) or p.distance_to(pos)>=distancia:
			continue
		distancia = p.distance_to(pos)
		mejor = {via=via,carril=id,carriles=[id],sentido=carril.signo,offset=s,punto=p,
			espacio=espacio,paradero=-1,edificio=0,duracion=3.,rol="parada",cumplido=false}
	return mejor

func _apto(c: RefCounted,plan: Dictionary,tipo: int) -> bool:
	if plan.is_empty():
		return false
	var perfil := Perfiles.obtener_perfil(tipo)
	for i in plan.ruta.size()-1:
		var id: String = plan.ruta[i]
		var g: Dictionary = c.red.conectores[id+">"+plan.ruta[i+1]]
		if g.giro*perfil.radio_giro>g.eje.get_baked_length():
			return false
		var carril: Dictionary = c.red.carriles[id]
		if carril.via==0:
			continue
		var via: Dictionary = c.vias[carril.via]
		if via.calzada/via.carriles<perfil.anchura_minima or carril.largo<perfil.largo+1.:
			return false
		# Dos cuerdas de media batalla detectan las curvas cerradas del carril.
		var eje: Curve2D = carril.eje
		var paso: float = perfil.batalla*.5
		var s := paso
		while s+paso<carril.largo:
			var p := eje.sample_baked(s)
			var a := p-eje.sample_baked(s-paso)
			var b := eje.sample_baked(s+paso)-p
			if 2.*absf(a.cross(b))*perfil.radio_giro>a.length()*b.length()*(a+b).length():
				return false
			s += paso
	return true

func _lineas(c: RefCounted,u: RefCounted,entrada: String) -> Array:
	var clave := entrada+"|"+str(u.tipo)
	if _planes.has(clave):
		return _planes[clave]
	var opciones := []
	var perfil := Perfiles.obtener_perfil(u.tipo)
	var grupos := {}
	for p: Dictionary in paradas.values():
		if p.taxi or p.espacio<perfil.largo*.5+3.:
			continue
		if not grupos.has(p.linea):
			grupos[p.linea] = []
		grupos[p.linea].append(p)
	for grupo: Array in grupos.values():
		# Tramos entre paraderos de una misma línea. Cada servicio recorre
		# un par alcanzable y regresa al circuito en su sentido original.
		for origen: Dictionary in grupo:
			for destino: Dictionary in grupo:
				if origen.paradero==destino.paradero:
					continue
				if origen.carril==destino.carril and destino.offset-origen.offset<perfil.largo+3.:
					continue
				var plan: Dictionary = c.red.ruta_con_paradas(entrada,[origen,destino],u.sentido,u.tipo)
				if not _apto(c,plan,u.tipo):
					continue
				var linea := "%s/%d/%d"%[origen.linea,origen.paradero,destino.paradero]
				opciones.append({motivo="bus",ambito="transporte",solicitud_id=-1,hitos=[origen,destino],
					ruta=plan.ruta,linea=linea,frecuencia=origen.frecuencia})
				break
	_planes[clave] = opciones
	return opciones

func despachar(c: RefCounted,u: RefCounted,entrada: String,pasos: int) -> Dictionary:
	if Perfiles.requiere_ruta_bus(u.tipo):
		var opciones := _lineas(c,u,entrada)
		for i in opciones.size():
			var plan: Dictionary = opciones[(u.id+i)%opciones.size()]
			if pasos>=proximas.get(plan.linea,0):
				return plan
	elif u.tipo in [11,46]:
		return _taxi(c,u,entrada)
	return {}

func _taxi(c: RefCounted,u: RefCounted,entrada: String) -> Dictionary:
	var esperas := []
	for p: Dictionary in paradas.values():
		if p.taxi:
			esperas.append(p)
	esperas.append({})
	for espera: Dictionary in esperas:
		for i in _destinos.size():
			var destino: Dictionary = _destinos[(i+u.id+int(recorridos.get("taxi",0)))%_destinos.size()]
			if not pedidos.is_empty() and pedidos[0]!=destino.edificio:
				continue
			var hitos := [destino] if espera.is_empty() else [espera,destino]
			var plan: Dictionary = c.red.ruta_con_paradas(entrada,hitos,u.sentido,u.tipo)
			if not plan.is_empty():
				return {motivo="taxi",ambito="transporte",solicitud_id=-1,hitos=hitos,
					ruta=plan.ruta,linea="taxi",frecuencia=0}
	return {}

func iniciar(plan: Dictionary,pasos: int) -> void:
	if plan.motivo=="bus":
		proximas[plan.linea] = pasos+plan.frecuencia*30
	elif not pedidos.is_empty() and pedidos[0]==plan.hitos.back().edificio:
		pedidos.pop_front()

func limite(v: Viaje,dt: float) -> float:
	for h: Dictionary in v.hitos:
		if h.cumplido or h.omitido:
			continue
		var tramo: Dictionary = v.tramos[v.indice]
		if tramo.id!=h.carril or not tramo.g.is_empty():
			return INF
		var falta: float = tramo.desde+h.offset-v.distancia
		if falta>.001:
			return falta
		if falta<-.1:
			return INF
		h.restante = maxf(0.,h.restante-dt)
		if h.restante<=.00001:
			h.cumplido = true
			v.hitos_cumplidos += 1
			completadas += 1
		return 0.
	return INF

func finalizar(v: Viaje) -> void:
	if v.hitos_cumplidos==v.hitos.size() and not v.hitos.is_empty():
		recorridos[v.linea] = int(recorridos.get(v.linea,0))+1

func guardar() -> Dictionary:
	return {proximas=proximas.duplicate(),recorridos=recorridos.duplicate(),pedidos=pedidos.duplicate(),
		completadas=completadas,suspendidos=suspendidos}

func cargar(data: Dictionary) -> bool:
	for campo: String in ["proximas","recorridos"]:
		if not data.get(campo,{}) is Dictionary:
			return false
		for k: Variant in data.get(campo,{}):
			if not k is String or not data[campo][k] is int or data[campo][k]<0:
				return false
	if not data.get("pedidos",[]) is Array or data.get("pedidos",[]).size()>MAX_PEDIDOS:
		return false
	for id: Variant in data.get("pedidos",[]):
		if not id is int or not solicitar_taxi(id):
			return false
	proximas = data.get("proximas",{}).duplicate()
	recorridos = data.get("recorridos",{}).duplicate()
	completadas = int(data.get("completadas",0))
	suspendidos = int(data.get("suspendidos",0))
	return completadas>=0 and suspendidos>=0
