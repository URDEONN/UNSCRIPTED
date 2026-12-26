extends RefCounted
## Una secuencia de carriles. La curva de seguimiento se recompone desde la red.
var coche: int
var ids: Array
var ruta := Curve2D.new()
var distancia := 0.
var aproximacion := 0.
var regreso := 0.
var tramos: Array[Dictionary] = []
var indice := 0
var espera := 0.
var espera_inicial := 0.
var cedentes := {}
var reservado := false
var revision: int
var detenido := false
var destino: Vector2i
var punto: Vector2
var direccion: Vector2
var largo: float
var batalla: float
var retenido := false
var fin_zona := -1.
var zona: Vector2i
var zonas_ocupadas: Array[Dictionary] = []
# Estado de demanda e hitos físicos (Fase 4D).
var solicitud_id := -1
var ambito := "paso"
var linea := ""
var motivo := ""
var hitos: Array[Dictionary] = []
var hitos_cumplidos := 0
# Estado de estacionamiento (garajes residenciales y Comisaría P02).
var fase_est := ""
var permanencia := "temporal"
var plaza_edificio := 0
var plaza_idx := -1
var id_plaza := ""
var estancia_restante := 0.
var curva_est: Curve2D = null
var dist_est := 0.
var plaza_datos := {}
var cambio_marcha := -1.
var reversa: bool:
	get: return fase_est=="saliendo" and not plaza_datos.has("maniobra") and plaza_datos.get("uso","")!="borde"
var punto_est := Vector2.ZERO
var dir_est := Vector2.RIGHT
var dist_reincorporacion := 0.

func _init(id: int,secuencia: Array,red: RefCounted,mapa: RefCounted,longitud: float,ejes: float) -> void:
	coche = id
	ids = secuencia
	largo = longitud
	batalla = ejes
	revision = red.revision
	if ids.is_empty():
		detenido = true
		return
	destino = red.carriles[ids[-1]].inicio
	ruta.bake_interval = .25
	var primero: Dictionary = red.carriles[ids.front()]
	if primero.via:
		_agregar(primero.eje,primero,{},primero.vel)
	for i in ids.size()-1:
		var a: Dictionary = red.carriles[ids[i]]
		var b: Dictionary = red.carriles[ids[i+1]]
		var g: Dictionary = red.conectores[a.id+">"+b.id]
		var velocidad := 2.5 if g.vuelta else clampf(9.-g.giro*3.4,3.5,8.5)
		if g.vuelta:
			destino = g.nodo
		_agregar(g.eje,a,g,velocidad)
		if b.via:
			_agregar(b.eje,b,{},b.vel)
	regreso = mapa.via.get_closest_offset(Vector3(ruta.get_point_position(ruta.point_count-1).x,0,ruta.get_point_position(ruta.point_count-1).y))
	actualizar()

func _agregar(linea: Curve2D,c: Dictionary,g: Dictionary,velocidad: float) -> void:
	var desde := ruta.get_baked_length()
	for i in linea.point_count:
		var p := linea.get_point_position(i)
		if ruta.point_count and i==0:
			ruta.set_point_out(ruta.point_count-1,linea.get_point_out(i))
		else:
			ruta.add_point(p,linea.get_point_in(i),linea.get_point_out(i))
	tramos.append({eje=linea,desde=desde,hasta=ruta.get_baked_length(),via=c.via,id=c.id,signo=c.signo,g=g,vel=velocidad})

func configurar_hitos(lista_hitos: Array) -> void:
	hitos.clear()
	hitos_cumplidos = 0
	for h: Variant in lista_hitos:
		if not (h is Dictionary):
			continue
		var item := {
			edificio=int(h.get("edificio",0)),
			rol=str(h.get("rol","destino")),
			carril=str(h.get("carril","")),
			punto=h.get("punto",Vector2.ZERO),
			cumplido=bool(h.get("cumplido",false)),
			estacionar=bool(h.get("estacionar",false)),
		}
		if item.rol=="parada":
			item.paradero = int(h.get("paradero",-1))
			item.offset = float(h.get("offset",0.))
			item.restante = float(h.get("restante",h.get("duracion",0.)))
			item.omitido = bool(h.get("omitido",false))
		if item.cumplido:
			hitos_cumplidos += 1
		hitos.append(item)

func actualizar() -> void:
	if fase_est!="" and curva_est!=null:
		var largo_e := curva_est.get_baked_length()
		if fase_est=="estacionado":
			punto = punto_est
			direccion = dir_est
		else:
			var s := clampf(dist_est,0.,largo_e)
			punto = curva_est.sample_baked(s)
			var retrocede := cambio_marcha>=0. and s>=cambio_marcha
			var inicio := cambio_marcha if retrocede else 0.
			var fin := cambio_marcha if cambio_marcha>=0. and not retrocede else largo_e
			var a := curva_est.sample_baked(maxf(inicio,s-.35))
			var b := curva_est.sample_baked(minf(fin,s+.35))
			if a.distance_squared_to(b)>1e-5:
				var tang := (b-a).normalized()
				direccion = -tang if reversa!=retrocede else tang
		return
	while indice>0 and distancia<tramos[indice].desde:
		indice -= 1
	while indice+1<tramos.size() and distancia>=tramos[indice].hasta:
		indice += 1
	punto = ruta.sample_baked(distancia)
	direccion = (ruta.sample_baked(distancia+batalla*.5)-ruta.sample_baked(distancia-batalla*.5)).normalized()

func inmovilizar(pos: Vector2,dir: Vector2,carril: Dictionary) -> void:
	detenido = true
	reservado = false
	retenido = false
	fin_zona = -1.
	zonas_ocupadas.clear()
	ids = []
	punto = pos
	direccion = dir
	indice = 0
	tramos = [{id=carril.id,via=carril.via}]
	destino = carril.fin
	ruta.clear_points()
	ruta.add_point(punto-dir*batalla*.5)
	ruta.add_point(punto+dir*batalla*.5)
	distancia = batalla*.5

func pose(mapa: RefCounted) -> Transform3D:
	if fase_est!="" and curva_est!=null:
		var p3: Vector3 = mapa.lugar(punto.x,punto.y)
		var f3: Vector3 = mapa.lugar(punto.x+direccion.x*batalla*.5,punto.y+direccion.y*batalla*.5)-p3
		if f3.length_squared()>1e-6:
			return Transform3D(Basis.looking_at(f3.normalized(),Vector3.UP),p3)
	var a := ruta.sample_baked(distancia-batalla*.5)
	var b := ruta.sample_baked(distancia+batalla*.5)
	var dir: Vector3 = mapa.lugar(b.x,b.y)-mapa.lugar(a.x,a.y)
	return Transform3D(Basis.looking_at(dir.normalized(),Vector3.UP),mapa.lugar(punto.x,punto.y))

func vigente(red: RefCounted) -> bool:
	if fase_est!="":
		return not detenido
	for i in ids.size()-1:
		if not red.conectores.has(ids[i]+">"+ids[i+1]):
			return false
	if detenido:
		return false
	for t: Dictionary in tramos:
		if t.g.is_empty() and (red.carriles[t.id].vel!=t.vel or red.carriles[t.id].eje!=t.eje):
			return false
	return true

func siguiente_giro() -> int:
	return indice if not tramos[indice].g.is_empty() else indice+1

func objetivo() -> float:
	var t: Dictionary = tramos[indice]
	var vel: float = t.vel
	if indice+1<tramos.size():
		var prox: float = tramos[indice+1].vel
		vel = minf(vel,sqrt(prox*prox+7.*maxf(0,t.hasta-distancia)))
	var futuro := ruta.sample_baked(distancia+7.)-punto
	if futuro.length()>1.:
		vel = minf(vel,10./(1.+3.*absf(direccion.angle_to(futuro))))
	return vel
