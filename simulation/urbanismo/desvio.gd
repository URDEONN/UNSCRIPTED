extends RefCounted
## Genera un itinerario de ida y regreso por intervalos entre cruces.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
var ciudad: Ciudad
var ruta := Curve2D.new()
var usados: Array[int] = []
var salida := 0.
var regreso := 0.
var distancia := 0.
var activo := false
var viajes := 0
var coche := -1
var espera := false
var giros: Array[float] = []
var fin_espera := 0.
var reservado := false
var demora := 0.
var cedentes := {}
var longitud_recorrida := 0.
var completos := 0

func _init(c: Ciudad) -> void:
	ciudad = c

func preparar(n: Vector2i) -> void:
	var actual := n
	var ida: Array = []
	var recorridos := {}
	usados.clear()
	giros.clear()
	ruta.clear_points()
	reservado = false
	demora = 0
	cedentes.clear()
	espera = false
	for paso in 8:
		var opciones: Array = []
		for id: int in ciudad.nodos[actual]:
			if id==0:
				continue
			for t: Dictionary in ciudad.vias[id].tramos:
				if recorridos.has(t.id) or t.largo<8:
					continue
				if t.inicio==actual or t.fin==actual:
					opciones.append(t)
		if opciones.is_empty():
			break
		var tramo: Dictionary = opciones[(viajes+paso)%opciones.size()]
		var sentido: bool = tramo.inicio==actual
		var v: Dictionary = ciudad.vias[tramo.via]
		recorridos[tramo.id] = true
		usados.append(v.id)
		ida.append([v.curva,tramo.desde if sentido else tramo.hasta,tramo.hasta if sentido else tramo.desde])
		actual = tramo.fin if sentido else tramo.inicio
		if not ciudad.nodos.has(actual) or ciudad.nodos[actual].has(0):
			break
	if ida.is_empty():
		return
	var centro := ciudad.mapa.via.get_closest_offset(Vector3(n.x,0,n.y))
	salida = fposmod(centro-5,ciudad.mapa.longitud)
	regreso = fposmod(centro+5,ciudad.mapa.longitud)
	for i in 3:
		_rural(salida+i)
	for tramo: Array in ida:
		_carril(tramo[0],tramo[1],tramo[2])
	# Media vuelta tangente entre ambos carriles, dentro del remate de la calzada.
	var ultimo: Array = ida.back()
	var eje: Curve2D = ultimo[0]
	var dir := (eje.sample_baked(ultimo[2])-eje.sample_baked(ultimo[1])).normalized()
	var tang := (eje.sample_baked(ultimo[2])-eje.sample_baked(ultimo[2]-signf(ultimo[2]-ultimo[1]))).normalized()
	if tang.is_finite() and tang.length()>.9:
		dir = tang
	var centro_giro := eje.sample_baked(ultimo[2])-dir*1.8
	giros.append(ruta.get_baked_length())
	for j in 9:
		ruta.add_point(centro_giro-dir.orthogonal().rotated(-PI*j/8)*1.63)
	ida.reverse()
	for tramo: Array in ida:
		_carril(tramo[0],tramo[2],tramo[1])
	for i in 3:
		_rural(regreso-2+i)
	for i in range(1,ruta.point_count-1):
		var a := ruta.get_point_position(i)-ruta.get_point_position(i-1)
		var b := ruta.get_point_position(i+1)-ruta.get_point_position(i)
		var t := (a.normalized()+b.normalized()).normalized()*.34*minf(a.length(),b.length())
		ruta.set_point_in(i,-t)
		ruta.set_point_out(i,t)
	distancia = 0.
	fin_espera = ruta.get_baked_length()-10.

func _rural(s: float) -> void:
	var p := ciudad.mapa.carril(s,1)
	ruta.add_point(Vector2(p.x,p.z))

func _carril(c: Curve2D,a: float,b: float) -> void:
	giros.append(ruta.get_baked_length())
	var signo := signf(b-a)
	for i in range(4,floori(absf(b-a))-2):
		var s := a+i*signo
		var t := (c.sample_baked(s+.5)-c.sample_baked(s-.5)).normalized()
		ruta.add_point(c.sample_baked(s)-t.orthogonal()*1.63*signo)

func punto(s: float) -> Vector3:
	var p := ruta.sample_baked(s)
	return ciudad.mapa.lugar(p.x,p.y)

func pose() -> Transform3D:
	var t := punto(distancia+1.3)-punto(distancia-1.3)
	return Transform3D(Basis.looking_at(t.normalized(),Vector3.UP),punto(distancia))

func libre(flota: Array,abscisa: float,radio: float) -> bool:
	for v in flota:
		if v.id!=coche and absf(wrapf(v.s-abscisa,-ciudad.mapa.longitud*.5,ciudad.mapa.longitud*.5))<radio:
			return false
	return true

func paso(flota: Array,dt: float) -> bool:
	if not activo:
		for n: Vector2i in ciudad.vias[0].cortes:
			var s := ciudad.mapa.via.get_closest_offset(Vector3(n.x,0,n.y))
			for v in flota:
				if v.sentido<0 or v.tipo>2 or fposmod(s-v.s,ciudad.mapa.longitud)<5 or fposmod(s-v.s,ciudad.mapa.longitud)>5.7:
					continue
				coche = v.id
				if not libre(flota,s,13):
					continue
				preparar(n)
				if ruta.point_count>0:
					activo = true
					viajes += 1
					return true
		return false
	var unidad = flota[coche]
	var restante := ruta.get_baked_length()-distancia
	var velocidad := 7.5
	for giro in giros:
		if absf(giro-distancia)<7:
			velocidad = 3.2
	if restante<20 and not reservado:
		velocidad = minf(velocidad,sqrt(maxf(0,7.*(fin_espera-distancia))))
		if restante<=13:
			demora += dt
			reservado = libre(flota,regreso,19) or (demora>=2. and libre(flota,regreso,11))
			if reservado:
				velocidad = 4.
	espera = not reservado and distancia>=fin_espera-.05
	if reservado:
		velocidad = 4.6
	var previa: float = unidad.velocidad
	unidad.velocidad = move_toward(previa,velocidad,dt*(6. if previa>velocidad else 2.5))
	unidad.aceleracion = (unidad.velocidad-previa)/dt
	unidad.frenando = unidad.aceleracion<-.55 or espera
	unidad.estado = "ceda el paso" if espera else "desvío"
	var paso_m: float = minf(restante,unidad.velocidad*dt)
	if not reservado:
		paso_m = clampf(paso_m,0,fin_espera-distancia)
	distancia += paso_m
	unidad.recorrido += paso_m
	longitud_recorrida += paso_m
	unidad.orientacion = -pose().basis.z
	for id in usados:
		if not ciudad.vias.has(id):
			return reincorporar(flota,true)
	if distancia>=ruta.get_baked_length():
		return reincorporar(flota,false)
	return false

func limite_cruce(v: RefCounted) -> float:
	if not activo or (not reservado and demora<2.):
		return INF
	var d := fposmod((regreso-v.s)*v.sentido,ciudad.mapa.longitud)
	if d>72:
		return INF
	# Al pedir paso, dejar salir a quien ya no podría frenar antes del cruce.
	if not cedentes.has(v.id):
		cedentes[v.id] = d>16.+v.velocidad*v.velocidad/(2.*v.freno)
	if not cedentes[v.id]:
		return INF
	return sqrt(4.2*maxf(0,d-16.))

func reincorporar(flota: Array,emergencia: bool) -> bool:
	if emergencia:
		for i in ceili(ciudad.mapa.longitud):
			if libre(flota,regreso,10):
				break
			regreso = fposmod(regreso+1,ciudad.mapa.longitud)
	if not emergencia:
		completos += 1
	flota[coche].s = regreso
	flota[coche].avance = 0.
	activo = false
	return true
