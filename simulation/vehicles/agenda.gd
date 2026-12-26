extends RefCounted
## Minutos absolutos del mundo. Una plaza habitual no equivale a una reserva física.
const Distribucion = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Reloj = preload("res://core/reloj.gd")
const DIA := Reloj.SEGUNDOS_DIA
var hogares := {}
var ahora := -1.
var revision := -1
var completadas := 0

func sincronizar(hora: float,minutos: float,dt: float) -> void:
	if minutos>=0.:
		ahora = minutos
	elif hora>=0.:
		var dia := floorf(maxf(0.,ahora)/DIA)
		if fposmod(ahora,DIA)>18.*60. and hora<6. and ahora>=0.:
			dia += 1.
		ahora = dia*DIA+hora*60.
	else:
		ahora = (720. if ahora<0. else ahora)+dt

func invalidar(obra: Dictionary) -> void:
	if obra.etapa==5:
		revision = -1

func revisar(c: RefCounted,flota: Array,est: RefCounted) -> void:
	if revision==c.revision:
		return
	revision = c.revision
	var opciones := {}
	var ids: Array = c.objetos.keys()
	ids.sort()
	for id: int in ids:
		var o: Dictionary = c.objetos[id]
		if o.clase!="obra" or o.etapa!=5 or o.via<=0 or not c.CatEdif.es_vivienda(o.tipo):
			continue
		for pl: Dictionary in est.plazas_de(c,id):
			if not opciones.has(pl.id_plaza):
				opciones[pl.id_plaza] = []
			opciones[pl.id_plaza].append(pl)
	# Conservar asignaciones incluso si se construye una vivienda más próxima.
	for id: int in hogares.keys():
		var a: Dictionary = hogares[id]
		if not c.objetos.has(a.vivienda) or not opciones.has(a.plaza) or not opciones[a.plaza].any(func(pl: Dictionary) -> bool: return pl.edificio==a.vivienda):
			hogares.erase(id)
		else:
			opciones.erase(a.plaza)
	if opciones.is_empty() or c.red.accesos.is_empty():
		return
	var accesibles := {}
	for signo: int in [-1,1]:
		var desde: Dictionary = c.red._alcance(signo,0,false)
		var hasta: Dictionary = c.red._alcance(signo,0,true)
		var ambos := {}
		for carril: String in desde:
			if hasta.has(carril):
				ambos[carril] = true
		accesibles[signo] = ambos
	var n := 0
	for u in flota:
		if opciones.is_empty():
			break
		if hogares.has(u.id) or Distribucion.categoria_de(u.tipo) not in ["particulares","deportivos"]:
			continue
		for clave: String in opciones:
			var lista: Array = opciones[clave]
			var pl: Dictionary = lista[n%lista.size()]
			if not est.es_compatible_con_plaza(u.tipo,pl) or _hito(c,pl,accesibles[u.sentido]).is_empty():
				continue
			var valor := absi(hash(Vector3i(c.mapa.semilla,u.id,pl.edificio)))
			var salida := 360+valor%235 if valor%5 else 690+valor%91
			var regreso := 990+(valor>>9)%301
			hogares[u.id] = {vivienda=pl.edificio,plaza=clave,salida=salida,regreso=regreso,
				proxima=_siguiente(regreso),estado="fuera",permanencia="temporal"}
			n += 1
			break
		if hogares.has(u.id):
			opciones.erase(hogares[u.id].plaza)

func _siguiente(minuto: int) -> float:
	var t := floorf(ahora/DIA)*DIA+minuto
	return t+DIA if t<=ahora else t

func _hito(c: RefCounted,pl: Dictionary,permitidos: Dictionary) -> Dictionary:
	var ids: Array[String] = []
	var via: int = c.objetos[pl.edificio].via
	for id: String in c.red.carriles_por_via.get(via,[]):
		var carril: Dictionary = c.red.carriles[id]
		var s: float = carril.eje.get_closest_offset(pl.entrada_calzada)
		if not permitidos.has(id) or carril.eje.sample_baked(s).distance_to(pl.entrada_calzada)>4.:
			continue
		if pl.uso=="borde":
			var t: Vector2 = carril.eje.sample_baked(s+1.)-carril.eje.sample_baked(s-1.)
			if t.dot(pl.dir)<.9 or s<1. or s+17.>carril.largo:
				continue
		ids.append(id)
	if ids.is_empty():
		return {}
	return {edificio=pl.edificio,rol="destino",carriles=ids,punto=pl.entrada_calzada,estacionar=true}

func en_casa(id: int) -> bool:
	if not hogares.has(id):
		return false
	var a: Dictionary = hogares[id]
	var minuto := fposmod(ahora,DIA)
	return minuto<a.salida or minuto>=a.regreso

func retorno(c: RefCounted,est: RefCounted,u: RefCounted,entrada: String) -> Dictionary:
	if not en_casa(u.id):
		return {}
	var a: Dictionary = hogares[u.id]
	var opciones: Array = est.plazas_de(c,a.vivienda).duplicate()
	# Ordenar por preferencia sin alterar la caché compartida.
	for i in opciones.size():
		if opciones[i].id_plaza==a.plaza:
			opciones.push_front(opciones.pop_at(i))
			break
	for pl: Dictionary in opciones:
		if est.ocupadas.has(pl.id_plaza) or not est.es_compatible_con_plaza(u.tipo,pl):
			continue
		var h := _hito(c,pl,c.red.carriles)
		if h.is_empty():
			continue
		var plan: Dictionary = c.red.ruta_con_paradas(entrada,[h],u.sentido,u.tipo)
		if not plan.is_empty():
			return {ruta=plan.ruta,hitos=[h],motivo="regreso",ambito="residencial",solicitud_id=-1}
	return {}

func estacionar(v: RefCounted) -> void:
	if not hogares.has(v.coche):
		return
	var a: Dictionary = hogares[v.coche]
	if v.plaza_edificio==a.vivienda and en_casa(v.coche):
		a.estado = "en casa"
		a.permanencia = "residencial"
		a.proxima = _siguiente(a.salida)
		completadas += 1
	else:
		a.estado = "estacionado"
		a.permanencia = v.permanencia

func debe_esperar(id: int) -> bool:
	if not hogares.has(id):
		return false
	var a: Dictionary = hogares[id]
	return a.estado=="en casa" and ahora<a.proxima and en_casa(id)

func salir(id: int) -> void:
	if hogares.has(id):
		var a: Dictionary = hogares[id]
		a.estado = "fuera"
		a.permanencia = "temporal"
		a.proxima = _siguiente(a.regreso)

func guardar() -> Dictionary:
	return {hogares=hogares.duplicate(true),ahora=ahora,completadas=completadas}

func cargar(d: Dictionary,total: int) -> bool:
	if not d.get("hogares",{}) is Dictionary or d.get("hogares",{}).size()>total:
		return false
	var plazas := {}
	for id: Variant in d.get("hogares",{}):
		var a: Variant = d.hogares[id]
		if not id is int or id<0 or id>=total or not a is Dictionary:
			return false
		if not (a.get("vivienda") is int and a.get("plaza") is String and a.get("estado") is String and a.get("permanencia") is String):
			return false
		if not (a.get("salida") is int and a.get("regreso") is int and a.get("proxima") is float):
			return false
		if a.salida<0 or a.regreso>=DIA or a.regreso<=a.salida or not is_finite(a.proxima) or plazas.has(a.plaza):
			return false
		plazas[a.plaza] = true
	hogares = d.get("hogares",{}).duplicate(true)
	ahora = d.get("ahora",-1.)
	completadas = d.get("completadas",0)
	return is_finite(ahora) and ahora>=-1. and completadas>=0
