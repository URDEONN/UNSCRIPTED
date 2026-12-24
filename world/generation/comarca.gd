extends RefCounted
## Coordenadas XZ en metros. La superficie y el tráfico muestrean la misma vía.

const N := 513
const RADIO := 256
const CARRIL := 3.4
var via := Curve3D.new()
var longitud: float
var altitudes := PackedFloat32Array()
var distancias := PackedFloat32Array()
var estaciones := PackedFloat32Array()
var humedad := FastNoiseLite.new()
var mancha := FastNoiseLite.new()
var relieve := FastNoiseLite.new()
const HISTORICO := 1
const ACTUAL := 2
const TRAVESIA := 3
var generador: int
var semilla: int
# Vía abierta de extremo a extremo: el tráfico entra y sale fuera del mapa.
var lineal := false
# Abscisas donde la vía cruza el borde del terreno visible.
var entrada := 0.0
var salida := 0.0


func _init(valor: int,version := HISTORICO) -> void:
	generador = version
	semilla = valor
	lineal = version==TRAVESIA
	for ruido: FastNoiseLite in [humedad, mancha, relieve]:
		ruido.seed = valor
		ruido.fractal_octaves = 3
	humedad.frequency = 0.024
	mancha.frequency = 0.108
	mancha.seed += 73
	relieve.frequency = 0.007
	relieve.fractal_gain = 0.27
	_trazar()
	altitudes.resize(N*N)
	for iz in N:
		var z := iz - RADIO
		for ix in N:
			var x := ix - RADIO
			var k := iz*N + ix
			var d := distancias[k]
			var suave := smoothstep(4.0, 12.0, d)
			var valle := relieve.get_noise_2d(x,z) * 6.0
			var loma := humedad.get_noise_2d(x,z) * 1.35 + mancha.get_noise_2d(x,z)*0.21
			altitudes[k] = valle + suave*loma - 0.27*exp(-pow((d-5.2)/0.85,2))


func _punto(x: float, z: float, dx: float, dz: float) -> void:
	var t := Vector3(dx,0,dz)
	via.add_point(Vector3(x,0,z), -t, t)


func _historico() -> void:
	_punto(0,3,12,-7)
	_punto(20,-59,6,-32)
	_punto(79,-132,35,-6)
	_punto(174,-61,0,51)
	_punto(117,121,-53,28)
	_punto(-74,146,-54,-7)
	_punto(-177,63,-4,-51)
	_punto(-117,-3,41,-7)
	_punto(-48,10,19,3)
	_punto(0,3,12,-7)

# Un anillo ordenado por ángulo. Dos ondas de baja frecuencia crean
# entrantes y salientes. Las tangentes de cada nudo son compartidas.
func _circuito() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var numero := rng.randi_range(11,15)
	var fase := rng.randf()*TAU
	var giro := rng.randf()*TAU
	var ondas := rng.randi_range(2,4)
	var escala := Vector2(rng.randf_range(.92,1.1),rng.randf_range(.82,1.04))
	var centro := Vector2(rng.randf_range(-18.,18.),rng.randf_range(-16.,16.))
	var puntos := PackedVector2Array()
	for i in numero:
		var a := TAU*i/numero
		var radio := 151.+28.*cos(ondas*a+fase)+19.*sin(3.*a+giro)+rng.randf_range(-9.,9.)
		var p := (Vector2.from_angle(a)*radio*escala).rotated(giro)+centro
		puntos.append(p.clamp(Vector2(-214,-175),Vector2(214,204)))
	for i in numero+1:
		var p := puntos[i%numero]
		var t := (puntos[(i+1)%numero]-puntos[(i-1)%numero])/6.
		_punto(p.x,p.y,t.x,t.y)

# Carretera abierta de esquina a esquina. La curva sobresale del mapa en
# ambos extremos para que la entrada y salida del tráfico ocurran fuera de
# la vista. El trazado interior varía con la semilla.
const EXTENSION := 320.
func _travesia() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla*31+7
	var esquinas := [Vector2(-236,-206),Vector2(236,-206),Vector2(236,206),Vector2(-236,206)]
	var orden := [0,1,2,3]
	for i in range(3,0,-1):
		var j := rng.randi_range(0,i)
		var aux: int = orden[i]
		orden[i] = orden[j]
		orden[j] = aux
	var a: Vector2 = esquinas[orden[0]]
	var b: Vector2 = esquinas[(orden[0]+2)%4]
	var tramo := b-a
	var perpendicular := tramo.orthogonal().normalized()
	var numero := rng.randi_range(8,11)
	var ondas := rng.randi_range(3,4)
	var fase := rng.randf()*TAU
	var amplitud := rng.randf_range(52.,92.)
	var puntos := PackedVector2Array([a])
	for i in numero:
		var t := float(i+1)/(numero+1)
		var envolvente := sin(PI*t)
		var ola := sin(TAU*ondas*t+fase)*.72+sin(TAU*(ondas+1.7)*t+fase*1.7)*.28
		var p := a+tramo*t+perpendicular*(ola*amplitud*envolvente)
		p += tramo.normalized()*sin(TAU*t*1.3+fase)*10.*envolvente
		puntos.append(p.clamp(Vector2(-230,-198),Vector2(230,198)))
	puntos.append(b)
	# Extensiones fuera del mapa siguiendo las tangentes de los extremos.
	var lista := PackedVector2Array()
	var t0 := (puntos[1]-puntos[0]).normalized()
	var t1 := (puntos[puntos.size()-1]-puntos[puntos.size()-2]).normalized()
	lista.append(puntos[0]-t0*EXTENSION)
	for p in puntos:
		lista.append(p)
	lista.append(puntos[puntos.size()-1]+t1*EXTENSION)
	for i in lista.size():
		var p := lista[i]
		var t := (lista[mini(lista.size()-1,i+1)]-lista[maxi(0,i-1)])/6.
		_punto(p.x,p.y,t.x,t.y)

func _trazar() -> void:
	via.bake_interval = 0.4
	if generador==HISTORICO:
		_historico()
	elif lineal:
		_travesia()
	else:
		_circuito()
	longitud = via.get_baked_length()
	if lineal:
		# Localizar el tramo que queda dentro del terreno visible.
		var primero := -1
		var ultimo := -1
		for i in range(0,ceili(longitud)+1,2):
			var p := via.sample_baked(minf(float(i),longitud))
			if absf(p.x)<=256. and absf(p.z)<=256.:
				if primero<0:
					primero = i
				ultimo = i
		entrada = float(primero) if primero>=0 else longitud*.12
		salida = float(ultimo) if ultimo>=primero else longitud*.88
	distancias.resize(N*N)
	distancias.fill(18.0)
	estaciones.resize(N*N)
	# Proyectar los vértices de la franja en segmentos cortos, evitando búsquedas por celda.
	var a := via.sample_baked(0)
	for i in ceili(longitud):
		var b := via.sample_baked(minf(i+1,longitud))
		var v := b-a
		if v.length_squared()<=1e-12:
			continue
		var inv := 1.0 / v.length_squared()
		for z in range(roundi(a.z)-13,roundi(a.z)+14):
			for x in range(roundi(a.x)-13,roundi(a.x)+14):
				if x<-RADIO or x>RADIO or z<-RADIO or z>RADIO:
					continue
				var k := (z+RADIO)*N+x+RADIO
				var p := Vector3(x,0,z)-a
				var t := clampf(p.dot(v)*inv,0,1)
				var d := (p - v*t).length()
				if d < distancias[k]:
					distancias[k] = d
					estaciones[k] = i + t*v.length()
		a = b


func _muestra(campo: PackedFloat32Array, x: float, z: float) -> float:
	var u := clampf(x+RADIO,0,511.999)
	var v := clampf(z+RADIO,0,511.999)
	var k := int(v)*N+int(u)
	u -= int(u)
	v -= int(v)
	# La diagonal coincide con los dos triángulos de la malla.
	if u+v <= 1.0:
		return campo[k] + (campo[k+1]-campo[k])*u + (campo[k+N]-campo[k])*v
	return campo[k+N+1] + (campo[k+N]-campo[k+N+1])*(1-u) + (campo[k+1]-campo[k+N+1])*(1-v)


func altura(x: float, z: float) -> float:
	return _muestra(altitudes,x,z)


func distancia(x: float, z: float) -> float:
	return _muestra(distancias,x,z)


func lugar(x: float, z: float) -> Vector3:
	return Vector3(x,altura(x,z),z)


func eje(s: float) -> Vector3:
	if lineal:
		return via.sample_baked(clampf(s,0.,longitud))
	return via.sample_baked(fposmod(s, longitud))


func carril(s: float, sentido: int, offset: float = CARRIL*0.5) -> Vector3:
	var dir := (eje(s+0.8)-eje(s-0.8)).normalized()
	var p := eje(s) + dir.cross(Vector3.UP)*offset*sentido
	return lugar(p.x,p.z)


func bosque(x: float,z: float) -> float:
	var agua := humedad.get_noise_2d(x,z)
	var grupos := mancha.get_noise_2d(x*0.38,z*0.38)
	var claro := 1.0-smoothstep(9,21,Vector2((x+9)*0.8,z+10).length())
	var borde := 1.0-smoothstep(25,57,Vector2(x,z).length())
	return clampf(0.56+agua*0.68+grupos*0.55+0.29*borde-1.35*claro,0,1)
