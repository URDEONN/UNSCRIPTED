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

func _init(c: Ciudad) -> void:
	ciudad = c

func preparar(n: Vector2i) -> void:
	var actual := n
	var anterior := 0
	var ida: Array = []
	usados.clear()
	ruta.clear_points()
	for paso in 6:
		var opciones: Array = []
		for id: int in ciudad.nodos[actual]:
			if id and id!=anterior and not usados.has(id):
				opciones.append(id)
		if opciones.is_empty():
			break
		var id: int = opciones[viajes%opciones.size()]
		var v: Dictionary = ciudad.vias[id]
		var a: float = v.cortes[actual]
		var signo := 1 if a<1 or (a<v.largo-1 and viajes%2==0) else -1
		var b: float = v.largo if signo==1 else 0.
		var destino := actual
		for k: Vector2i in v.cortes:
			var s: float = v.cortes[k]
			if (s-a)*signo>1 and absf(s-a)<=absf(b-a):
				b = s
				destino = k
		if absf(b-a)<8:
			break
		usados.append(id)
		ida.append([v.curva,a,b])
		if destino==actual or ciudad.nodos[destino].has(0):
			break
		anterior = id
		actual = destino
	if ida.is_empty():
		return
	var centro := ciudad.mapa.via.get_closest_offset(Vector3(n.x,0,n.y))
	salida = fposmod(centro-5,ciudad.mapa.longitud)
	regreso = fposmod(centro+5,ciudad.mapa.longitud)
	for i in 3:
		_rural(salida+i)
	for tramo: Array in ida:
		_carril(tramo[0],tramo[1],tramo[2])
	ida.reverse()
	for tramo: Array in ida:
		_carril(tramo[0],tramo[2],tramo[1])
	for i in 3:
		_rural(regreso-2+i)
	for i in range(1,ruta.point_count-1):
		var t := (ruta.get_point_position(i+1)-ruta.get_point_position(i-1)).normalized()*.45
		ruta.set_point_in(i,-t)
		ruta.set_point_out(i,t)
	distancia = 0.

func _rural(s: float) -> void:
	var p := ciudad.mapa.carril(s,1)
	ruta.add_point(Vector2(p.x,p.z))

func _carril(c: Curve2D,a: float,b: float) -> void:
	var signo := signf(b-a)
	for i in range(3,floori(absf(b-a))-2):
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
				if not libre(flota,s,11):
					continue
				preparar(n)
				if ruta.point_count>0:
					activo = true
					viajes += 1
					return true
		return false
	var unidad = flota[coche]
	var restante := ruta.get_baked_length()-distancia
	espera = restante<13 and restante>10 and not libre(flota,regreso-5,13)
	var velocidad := 0. if espera else (3.6 if restante<12 or distancia<9 else 7.5)
	unidad.velocidad = move_toward(unidad.velocidad,velocidad,dt*6.)
	unidad.frenando = unidad.velocidad>velocidad
	if not espera:
		distancia += unidad.velocidad*dt
	for id in usados:
		if not ciudad.vias.has(id):
			return reincorporar(flota,true)
	if distancia>=ruta.get_baked_length():
		return reincorporar(flota,false)
	return false

func reincorporar(flota: Array,emergencia: bool) -> bool:
	if emergencia:
		for i in ceili(ciudad.mapa.longitud):
			if libre(flota,regreso,10):
				break
			regreso = fposmod(regreso+1,ciudad.mapa.longitud)
	flota[coche].s = regreso
	flota[coche].avance = 0.
	activo = false
	return true
