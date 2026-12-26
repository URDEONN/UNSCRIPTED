extends RefCounted
## Una única retícula por lado de vía, independiente de la casa que consulta.
const Huellas = preload("res://simulation/vehicles/huellas.gd")
const PASO := 9
const ALCANCE := 28.

static func plazas(c: RefCounted,o: Dictionary) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	var via: Dictionary = c.vias.get(o.via,{})
	if via.is_empty() or o.via<=0 or via.tipo=="Ruta":
		return r
	var curva: Curve2D = via.curva
	var centro := curva.get_closest_offset(o.p)
	var lado := 1 if (o.p-curva.sample_baked(centro)).dot(_tangente(curva,centro).orthogonal())<0. else -1
	if via.perfil=="doble" and lado not in via.sentidos:
		return r
	var cfg: Dictionary = via.acera_cfg
	var ancho := maxf(via.vereda,float(cfg.ancho))
	var margen: float = via.calzada*.5+ancho
	var volumenes: Array = c.volumenes()
	var desde := maxi(2,ceili((centro-ALCANCE)/PASO))
	var hasta := mini(floori((via.largo-12.)/PASO),floori((centro+ALCANCE)/PASO))
	for i in range(desde,hasta+1):
		var s := i*PASO
		var eje := curva.sample_baked(s)
		var t := _tangente(curva,s)
		var dir := t*(lado if via.perfil=="doble" else int(via.sentidos[0]))
		var p := eje-t.orthogonal()*lado*(margen+1.38)
		if not _libre(c,via,s,p,dir,margen,volumenes):
			continue
		r.append({id_plaza="borde:%d:%d:%d"%[via.id,lado,s],tipo="R07",edificio=o.id,
			uso="borde",punto=p,dir=dir,entrada_calzada=eje-dir*7.,solo_policia=false,
			ancho_max=2.1,largo_max=5.45})
	r.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.punto.distance_squared_to(o.p)<b.punto.distance_squared_to(o.p))
	for i in r.size():
		r[i].plaza_idx = i
	return r

static func _tangente(curva: Curve2D,s: float) -> Vector2:
	return (curva.sample_baked(s+.5)-curva.sample_baked(s-.5)).normalized()

static func _libre(c: RefCounted,via: Dictionary,s: float,p: Vector2,dir: Vector2,margen: float,volumenes: Array) -> bool:
	for corte: float in via.cortes.values():
		if absf(corte-s)<12.:
			return false
	var caja := Huellas.Caja.new(-1,p,dir,3.45,1.16)
	for k: int in [-1,0,1]:
		var q := p+dir*k*3.4
		if q.distance_to(via.curva.get_closest_point(q))<margen+1.16 or maxf(absf(q.x),absf(q.y))>254.:
			return false
		for otra: Dictionary in c.vias.values():
			if otra.id!=via.id and otra.caja.grow(2.).has_point(q) and q.distance_to(otra.curva.get_closest_point(q))<otra.ancho*.5+1.7:
				return false
	for b: Dictionary in volumenes:
		if b.get("tipo","")=="paradero" and p.distance_squared_to(b.p)<100.:
			return false
		if caja.toca(Huellas.objeto(b)):
			return false
	for b: Dictionary in c.objetos.values():
		if b.clase!="obra" or b.via!=via.id or p.distance_squared_to(b.p)>900.:
			continue
		var geo: Dictionary = c.geometria(b)
		var accesos: Array = geo.get("accesos_vehiculares",[]).duplicate()
		accesos.append_array(geo.get("puertas",[]))
		if accesos.is_empty():
			for x: float in ([-1.95,1.95] if b.tipo=="R07" else [0.]):
				accesos.append({pos=Vector2(x,b.tam.y*.5),ancho=1.15})
			if b.garaje:
				accesos.append({pos=(b.entrada-b.p).rotated(-b.giro),ancho=3.})
		for a: Dictionary in accesos:
			var q: Vector2 = b.p+a.pos.rotated(b.giro)
			var frente: Vector2 = via.curva.get_closest_point(q)
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,q,frente))<3.5+a.ancho*.5:
				return false
	return true
