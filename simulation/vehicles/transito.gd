extends RefCounted
## Estado lógico. La abscisa en el eje es circular y aumenta con sentido +1.

const Mapa = preload("res://world/generation/comarca.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const Conduccion = preload("res://simulation/vehicles/conduccion.gd")
const Viaje = preload("res://simulation/urbanismo/viaje.gd")
const NOMBRES := [
	"Compacto","Sedán","SUV","Pickup","Furgoneta","Camión",
	"Hatchback","Familiar","Coupé","Minivan","Pickup doble cabina","Taxi",
	"Camión plataforma","Microbús urbano",
	"Kurogane R-34","Boreas ST-05","Kestrel IX","Solstice MK4","Kaze RX","Stallion GT",
	"Brisa Compact","Lumen Sedán","Pichón City","Alba Compact","Clásico V-16","Chispa Mini",
	"Cordillera HT","Toro Wide","Sendero Mini 4x4","Cañón L2","Roca 4x4","Bosque AWD",
	"Portacontenedor","Camión cisterna","Camión tolva","Camión hormigonera","Reparto refrigerado","Camión forestal","Recolector de basura","Grúa de remolque","Portavehículos",
	"Bus rural chileno","Bus urbano eléctrico","Bus urbano articulado","Bus dos pisos","Furgón escolar","Taxi colectivo",
	"Patrulla policial","Ambulancia","Carro de bomberos","Seguridad municipal","Barredora urbana","Mantenimiento eléctrico",
	"Escarabajo clásico","Furgón clásico","Berlina 504","Carrera 91","Monarca G","Bávaro M3"
]
const LARGOS := [
	3.96,4.68,4.75,5.36,5.88,8.64,4.22,4.86,4.48,5.08,5.64,4.68,8.40,8.60,
	4.60,4.46,4.49,4.52,4.29,4.78,
	3.84,4.42,3.50,4.37,4.36,3.60,
	5.32,5.89,3.65,5.28,4.33,4.64,
	10.80,8.50,8.30,8.40,7.40,9.60,8.55,7.80,11.60,
	9.60,10.80,14.20,11.40,5.75,4.62,
	4.78,6.10,8.50,5.42,4.95,7.60,
	4.06,4.32,4.49,4.42,4.72,4.49
]
const BATALLAS := [
	2.48,2.76,2.81,3.21,3.45,5.15,2.58,2.82,2.68,3.05,3.42,2.76,4.95,4.85,
	2.67,2.54,2.62,2.55,2.43,2.72,
	2.45,2.55,2.36,2.57,2.43,2.40,
	3.09,3.70,2.25,3.00,2.46,2.67,
	6.40,4.95,4.70,4.80,4.35,5.60,4.90,4.55,6.80,
	5.30,5.80,8.20,6.20,3.35,2.72,
	2.82,3.62,4.85,3.18,2.70,4.45,
	2.40,2.40,2.74,2.35,2.85,2.73
]
const ALTURA_CINTURA := [
	.91,.92,1.08,1.12,1.17,1.45,.93,.94,.84,1.04,1.14,.92,1.42,1.24,
	.84,.88,.87,.80,.77,.86,
	.90,.92,.95,.91,.86,.96,
	1.10,1.24,1.08,1.09,1.14,1.02,
	1.46,1.44,1.46,1.44,1.34,1.50,1.44,1.36,1.46,
	1.30,1.28,1.28,1.32,1.16,.91,
	.95,1.22,1.46,1.10,1.18,1.34,
	.88,1.12,.89,.80,1.22,.84
]
const CANTIDAD_LEGACY := Cat.CANTIDAD_LEGACY_6
const CANTIDAD_LEGACY_14 := Cat.CANTIDAD_LEGACY_14
const CANTIDAD_TIPOS := Cat.CANTIDAD_TIPOS
const PASO := 1.0/30.0
var catalogo := CANTIDAD_TIPOS

static func es_pesado(tipo: int) -> bool:
	return Cat.es_pesado(tipo)

static func es_autobus(tipo: int) -> bool:
	return tipo in [13,41,42,43,44]

class Vehiculo:
	var id: int
	var tipo: int
	var variante := 0
	var sentido: int
	var lider: int
	var s: float
	var avance: float
	var velocidad: float
	var deseada: float
	var aceleracion: float
	var freno: float
	var frenando: bool
	var margen: float
	var separacion: float
	var estado := "crucero"
	var orientacion: Vector3
	var recorrido := 0.0
	var bloqueador := -1
	var espera := 0.
	var objetivo_libre := 0.
	var motivo := ""
	var ultimo_progreso := 0.
	var referencia := 0.
	var replanes := 0
	var cruce := INF
	var cediendo := -1
	var en_reserva := false
	var espera_reserva := 0.0
	var limite_manual := INF
	var ajuste := Transform3D.IDENTITY
	var mezcla := 0.

	# Hueco entre parachoques. Reacción, reserva creciente con la velocidad
	# y diferencia de frenado sólo al aproximarse al líder.
	func distancia_objetivo(vel_lider: float) -> float:
		var base := 5.8 if Cat.es_pesado(tipo) else 4.45
		var reaccion := .68+clampf(margen-1.35,-.25,.25)*.35
		var cierre := maxf(0.,velocidad-vel_lider)*velocidad/(2.*freno)
		return base+velocidad*(reaccion+.045*velocidad)+cierre

var flota: Array[Vehiculo] = []
var conductor: Conduccion
var libres: Dictionary[int,Transform3D] = {}
var viaje_previo: Viaje
var mapa: Mapa
var lineal := false
var resto := 0.0
var limite: float
var minima := INF
var reloj := 0.
var ticks := 0
var suciedad_orden := true
var frecuencias: Dictionary = {}
var reserva_pos: Array[int] = []
var reserva_neg: Array[int] = []
var total_reinserciones: int = 0
var max_espera_reserva: float = 0.0
var suma_espera_reserva: float = 0.0
var esperas_reserva: Array[float] = []

## Indica si un vehículo (por instancia o id) está actualmente en reserva externa.
## Útil para excluirlo de renderizado, selección e interacción en la escena.
func esta_en_reserva(id_o_veh: Variant) -> bool:
	if id_o_veh is Vehiculo:
		return id_o_veh.en_reserva
	var idx := int(id_o_veh)
	return idx >= 0 and idx < flota.size() and flota[idx].en_reserva

func es_activo(v: Vehiculo) -> bool:
	return not v.en_reserva

func ids_en_reserva() -> Array[int]:
	var r: Array[int] = []
	for id: int in reserva_pos:
		r.append(id)
	for id: int in reserva_neg:
		r.append(id)
	return r

func vehiculos_activos() -> Array[Vehiculo]:
	var r: Array[Vehiculo] = []
	for v in flota:
		if not v.en_reserva:
			r.append(v)
	return r

func metricas_reserva() -> Dictionary:
	var en_res := reserva_pos.size() + reserva_neg.size()
	var detenidos_activos := 0
	for v in flota:
		if not v.en_reserva and v.velocidad < 0.1:
			detenidos_activos += 1
	var p95 := 0.0
	if not esperas_reserva.is_empty():
		var copia := esperas_reserva.duplicate()
		copia.sort()
		var idx := mini(copia.size() - 1, int(floor(float(copia.size()) * 0.95)))
		p95 = copia[idx]
	return {
		"activos": flota.size() - en_res,
		"en_reserva": en_res,
		"reserva_pos": reserva_pos.size(),
		"reserva_neg": reserva_neg.size(),
		"total_reinserciones": total_reinserciones,
		"espera_max": snappedf(max_espera_reserva, 0.01),
		"espera_promedio": snappedf(suma_espera_reserva / float(maxi(1, total_reinserciones)), 0.01),
		"espera_p95": snappedf(p95, 0.01),
		"congestiones_fisicas": detenidos_activos,
		"saturacion_capacidad": en_res > 0,
	}
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
var desvio: Desvio:
	set(valor):
		desvio = valor
		if desvio:
			desvio.largos = LARGOS
			desvio.batallas = BATALLAS
			desvio.flota = flota
			desvio.libres = libres


func _init(
	m: Mapa,
	cantidad := 28,
	kmh := 64.0,
	total_tipos := CANTIDAD_TIPOS,
	densidad := -1.,
	frecuencias_cfg := {},
	sin_generar_flota := false
) -> void:
	mapa = m
	limite = kmh/3.6
	lineal = mapa.lineal
	catalogo = CANTIDAD_TIPOS if total_tipos>=CANTIDAD_TIPOS else (CANTIDAD_LEGACY_14 if total_tipos==CANTIDAD_LEGACY_14 else CANTIDAD_LEGACY)
	frecuencias = Dist.crear_configuracion(frecuencias_cfg)
	if sin_generar_flota:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = mapa.semilla+151
	var rng_var := RandomNumberGenerator.new()
	rng_var.seed = mapa.semilla+919
	# En vías abiertas la cantidad se deriva de la densidad por kilómetro y
	# carril; -1 conserva la cantidad fija del circuito. La capacidad real
	# la fija el hueco físico entre parachoques, no la longitud sola.
	var unidades := cantidad
	if lineal and densidad>0.:
		unidades = clampi(roundi(mapa.longitud/1000.*densidad),1,512)
	if lineal:
		unidades = mini(unidades,maxi(2,floori((mapa.longitud-8.)/10.5)))
	var ids_compatibles: Array[int] = []
	for def: Dictionary in Cat.pool_civil():
		if Perfiles.es_compatible_con_via(def, "rural", 3.5, 22.0, 99.0):
			ids_compatibles.append(int(def.id))
	var filas: Array = [[],[]]
	for si in 2:
		var signo: int = 1 if si==0 else -1
		var fila: Array[Vehiculo] = []
		for i in unidades:
			var v := Vehiculo.new()
			v.sentido = signo
			if catalogo==CANTIDAD_TIPOS:
				# Garantizar al menos un camión pesado por carril en flotas >= 10.
				if unidades>=10 and i==5:
					v.tipo = 5 if signo==1 else 12
				else:
					v.tipo = Dist.elegir_modelo(rng_var, frecuencias, ids_compatibles)
			else:
				v.tipo = (i*5+(0 if signo==1 else 1))%catalogo
			v.variante = rng_var.randi_range(1,999999)
			var def := Cat.obtener(v.tipo)
			v.deseada = limite*rng.randf_range(.87,1.05)*float(def.max_vel_factor)
			v.velocidad = v.deseada*.82
			v.freno = float(def.freno_base)
			v.margen = rng.randf_range(1.12,1.61)
			fila.append(v)
		if lineal:
			_colocar(fila,rng)
		filas[si] = fila
	if lineal:
		# Ambos sentidos conservan el mismo número de vehículos.
		var n: int = mini(filas[0].size(),filas[1].size())
		filas[0].resize(n)
		filas[1].resize(n)
	for si in 2:
		var signo: int = 1 if si==0 else -1
		var inicio := flota.size()
		var desfase := -0.7 if signo==1 else 7.0
		for i in filas[si].size():
			var v: Vehiculo = filas[si][i]
			v.id = flota.size()
			v.lider = -1 if lineal else inicio+(i+1)%filas[si].size()
			if not lineal:
				v.s = fposmod(signo*(i*mapa.longitud/unidades-desfase),mapa.longitud)
			v.orientacion = direccion(v,v.s)
			flota.append(v)
	if lineal:
		ordenar()
	for v in flota:
		v.separacion = distancia(v)


## Construye un contenedor de tránsito sin regenerar flota aleatoria, listo
## para restaurar exactamente los vehículos guardados en mundo.gd::preparar.
static func crear_para_restaurar(m: Mapa, vehiculos: Array, kmh: float, total_tipos: int):
	var t: RefCounted = load("res://simulation/vehicles/transito.gd").new(m, 0, kmh, total_tipos, -1.0, {}, true)
	var mitad: int = vehiculos.size() / 2
	for i in vehiculos.size():
		var o: Variant = vehiculos[i]
		var v := Vehiculo.new()
		v.id = i
		var tipo_guardado: int = 0
		var sentido_def: int = 1 if i < mitad else -1
		if o is Dictionary:
			tipo_guardado = clampi(int(o.get("tipo", 0)), 0, CANTIDAD_TIPOS - 1)
			v.sentido = int(o.get("sentido", sentido_def))
		else:
			v.sentido = sentido_def
		v.tipo = tipo_guardado
		var fis: Dictionary = Perfiles.propiedades_fisicas(v.tipo)
		v.freno = float(fis.freno_base)
		v.lider = -1 if t.lineal else (i + 1) % maxi(1, mitad) if i < mitad else mitad + ((i - mitad + 1) % maxi(1, vehiculos.size() - mitad))
		t.flota.append(v)
	return t

# Coloca la fila sobre la vía abierta con un hueco físico real entre
# parachoques. Si la demanda excede la capacidad, conserva los que caben.
func _colocar(fila: Array[Vehiculo],rng: RandomNumberGenerator) -> void:
	var parcial: Array[Vehiculo] = []
	for ajuste in [1.0,0.72,0.52,0.38]:
		var cursor := rng.randf_range(1.5,4.)
		var prueba: Array[Vehiculo] = []
		var cabe := true
		for v in fila:
			var medio: float = LARGOS[v.tipo]*.5
			if cursor+medio>mapa.longitud-2.:
				cabe = false
				break
			v.s = cursor+medio
			cursor = v.s+medio+maxf(2.6,rng.randf_range(4.5,7.5)*ajuste)
			prueba.append(v)
		if cabe:
			parcial = prueba
			break
		parcial = prueba
	fila.clear()
	fila.append_array(parcial)
	# Distribuir el espacio sobrante para que haya tráfico visible desde el inicio.
	if not fila.is_empty():
		var resto_libre: float = mapa.longitud-fila.back().s-LARGOS[fila.back().tipo]*.5
		for i in fila.size():
			fila[i].s += resto_libre*(i+.5)/fila.size()


func distancia(v: Vehiculo) -> float:
	if v.lider<0:
		# Último vehículo del carril en una vía abierta.
		return mapa.longitud
	var otro := flota[v.lider]
	if otro==v:
		return mapa.longitud-LARGOS[v.tipo]
	if lineal:
		return (otro.s-v.s)*v.sentido-(LARGOS[v.tipo]+LARGOS[otro.tipo])*.5
	return fposmod((otro.s-v.s)*v.sentido,mapa.longitud)-(LARGOS[v.tipo]+LARGOS[otro.tipo])*.5


func direccion(v: Vehiculo, s: float) -> Vector3:
	var b: float = BATALLAS[v.tipo]*.5*v.sentido
	return (mapa.carril(s+b,v.sentido)-mapa.carril(s-b,v.sentido)).normalized()


func pose(v: Vehiculo,anticipar := true) -> Transform3D:
	var t: Transform3D
	if libres.has(v.id):
		t = libres[v.id]
	elif desvio and desvio.urbanos.has(v.id):
		t = desvio.urbanos[v.id].pose(mapa)
	else:
		var s := v.s+v.sentido*v.avance*resto/PASO if anticipar else v.s
		t = Transform3D(Basis.looking_at(direccion(v,s),Vector3.UP),mapa.carril(s,v.sentido))
	if v.mezcla>0.:
		t.origin += v.ajuste.origin*v.mezcla
		t.basis = t.basis.slerp(v.ajuste.basis,v.mezcla)
	return t


func tomar(id: int,visible: Transform3D,arboles: Callable) -> void:
	if conductor or id<0 or id>=flota.size() or esta_en_reserva(id):
		return
	var v := flota[id]
	conductor = Conduccion.new(mapa,id,v.tipo,visible,v.velocidad,arboles,{},desvio.ciudad if desvio else null)
	if desvio:
		viaje_previo = desvio.retirar(id)
		if viaje_previo and viaje_previo.solicitud_id>=0 and desvio.demanda:
			desvio.demanda.devolver_a_cola(viaje_previo.solicitud_id)
			viaje_previo.solicitud_id = -1
			viaje_previo.hitos.clear()
			viaje_previo.hitos_cumplidos = 0
	libres[id] = visible
	v.mezcla = 0.
	v.lider = -1
	v.bloqueador = -1
	v.motivo = ""
	v.cediendo = -1
	v.espera = 0.
	v.avance = 0.
	v.estado = "conducción"
	ordenar()


func _cabe(v: Vehiculo,t: Transform3D,margen: float) -> bool:
	var caja := Conduccion.carroceria(v.id,v.tipo,t)
	caja.mitad.x += margen
	caja.radio = caja.mitad.length()
	for u in flota:
		if u==v or u.en_reserva:
			continue
		var otra := pose(u,false)
		if otra.origin.distance_squared_to(t.origin)<400. and caja.separacion(Conduccion.carroceria(u.id,u.tipo,otra))!=Vector2.ZERO:
			return false
	return true


func reposicionar() -> void:
	var v := flota[conductor.coche.id]
	var origen := mapa.via.get_closest_offset(conductor.pose.origin)
	# Si no hay un hueco cercano, enderezar donde está sin invadir otro coche.
	var destino := conductor.pose
	for i in 61:
		var s := origen+float((i+1)/2)*(2. if i%2 else -2.)
		if not lineal:
			s = fposmod(s,mapa.longitud)
		elif s<mapa.entrada+10. or s>mapa.salida-10.:
			continue
		var t := Transform3D(Basis.looking_at(direccion(v,s),Vector3.UP),mapa.carril(s,v.sentido))
		if _cabe(v,t,2.) and conductor.puede_colocar(Conduccion.carroceria(v.id,v.tipo,t)):
			destino = t
			break
	conductor.colocar(destino)
	libres[v.id] = conductor.pose
	v.velocidad = 0.
	v.orientacion = -conductor.pose.basis.z


func _reincorporar(v: Vehiculo,t: Transform3D) -> bool:
	# Reanudar únicamente una trayectoria que ya coincida con la carrocería.
	var s := mapa.via.get_closest_offset(t.origin)
	var carril := Transform3D(Basis.looking_at(direccion(v,s),Vector3.UP),mapa.carril(s,v.sentido))
	if carril.origin.distance_to(t.origin)<1.1 and carril.basis.z.dot(t.basis.z)>.88 and _cabe(v,carril,.2):
		v.s = s
	elif viaje_previo and viaje_previo.fase_est=="" and viaje_previo.vigente(desvio.ciudad.red):
		var viaje := desvio.nuevo(v.id,viaje_previo.ids)
		viaje.distancia = viaje.ruta.get_closest_offset(Vector2(t.origin.x,t.origin.z))
		viaje.actualizar()
		carril = viaje.pose(mapa)
		if not viaje.tramos[viaje.indice].g.is_empty() or carril.origin.distance_to(t.origin)>1.:
			return false
		if carril.basis.z.dot(t.basis.z)<.9 or not _cabe(v,carril,.2):
			return false
		desvio._copiar_meta_viaje(viaje_previo,viaje)
		desvio.urbanos[v.id] = viaje
	else:
		return false
	v.ajuste = Transform3D(t.basis,t.origin-carril.origin)
	v.mezcla = 1.
	v.velocidad = clampf(conductor.velocidad.dot(conductor.coche.eje),0.,v.deseada)
	v.estado = "crucero"
	libres.erase(v.id)
	return true


func soltar(visible: Transform3D) -> void:
	var v := flota[conductor.coche.id]
	v.aceleracion = 0.
	v.frenando = false
	v.orientacion = -visible.basis.z
	if not _reincorporar(v,visible):
		libres[v.id] = visible
		# Si F se pulsó en el aire, terminar el descenso sin desplazar el coche en XZ.
		if not conductor.apoyado:
			conductor.colocar(visible)
			libres[v.id] = conductor.pose
			v.ajuste = Transform3D(visible.basis,visible.origin-conductor.pose.origin)
			v.mezcla = 1.
		v.velocidad = 0.
		v.estado = "estacionado"
	conductor = null
	viaje_previo = null
	for u in flota:
		u.limite_manual = INF
	ordenar()


func _conducir() -> void:
	var cajas: Array[Conduccion.Caja] = []
	var vecinos: Array[Conduccion.Caja] = []
	if conductor:
		conductor.trafico.clear()
	for id: int in libres:
		if conductor and id==conductor.coche.id:
			cajas.append(conductor.coche)
		else:
			var aparcado := Conduccion.carroceria(id,flota[id].tipo,libres[id])
			cajas.append(aparcado)
			if conductor:
				conductor.trafico.append(aparcado)
	for v in flota:
		v.limite_manual = INF
		if v.en_reserva or libres.has(v.id):
			continue
		var p: Vector2
		if desvio and desvio.urbanos.has(v.id):
			p = desvio.urbanos[v.id].punto
		else:
			var punto := mapa.eje(v.s)
			p = Vector2(punto.x,punto.z)
		for caja in cajas:
			if caja.centro.distance_squared_to(p)<45.*45.:
				var vecino := Conduccion.carroceria(v.id,v.tipo,pose(v,false))
				vecinos.append(vecino)
				if conductor:
					conductor.trafico.append(vecino)
				break
	if conductor:
		var v := flota[conductor.coche.id]
		var antes := conductor.coche.centro
		conductor.avanzar(PASO)
		libres[v.id] = conductor.pose
		v.recorrido += antes.distance_to(conductor.coche.centro)
		v.aceleracion = (conductor.velocidad.length()-v.velocidad)/PASO
		v.velocidad = conductor.velocidad.length()
		v.orientacion = -conductor.pose.basis.z
		v.frenando = conductor.frenando
	for vecino in vecinos:
		var u := flota[vecino.id]
		for caja in cajas:
			var vel := conductor.velocidad if conductor and caja==conductor.coche else Vector2.ZERO
			u.limite_manual = minf(u.limite_manual,caja.limite_para(vecino,vel,PASO))


func avanzar(dt: float,hora_sim := -1.) -> void:
	resto += dt
	while resto+1e-10>=PASO:
		_paso(hora_sim)
		resto -= PASO


func _paso(hora_sim := -1.) -> void:
	reloj += PASO
	ticks += 1
	if not libres.is_empty():
		_conducir()
	# Las entradas y salidas urbanas también cambian los líderes de la vía abierta.
	var cambio := desvio!=null and desvio.paso(flota,PASO,hora_sim)
	if cambio or (lineal and (suciedad_orden or ticks%30==0)):
		ordenar()
		suciedad_orden = false
	# Leer todos los líderes antes de modificar sus velocidades.
	for v in flota:
		if v.en_reserva or libres.has(v.id) or (desvio and desvio.urbanos.has(v.id)):
			continue
		var otro: Vehiculo = flota[v.lider] if v.lider>=0 else null
		var libre := distancia(v)
		v.separacion = libre
		minima = minf(minima,libre)
		var previsto := mapa.eje(v.s+v.sentido*21.0)-mapa.eje(v.s+v.sentido*10.0)
		var curva := v.orientacion.angle_to(previsto)
		var objetivo := v.deseada*clampf(1.06-curva*.62,.52,1.)
		v.bloqueador = -1
		v.motivo = ""
		v.cruce = INF
		if desvio and not desvio.reservas.is_empty():
			objetivo = minf(objetivo,desvio.limite_cruce(v))
		else:
			v.cediendo = -1
		var seguro := v.distancia_objetivo(otro.velocidad)+minf(curva,1.)*v.velocidad*.12 if otro else libre
		v.objetivo_libre = seguro
		var seguir := otro.velocidad+(libre-seguro)*.49 if otro else INF
		v.estado = "seguimiento" if seguir<objetivo else ("curva" if objetivo<v.deseada else "crucero")
		if seguir<objetivo:
			v.bloqueador = v.lider
			v.motivo = "líder"
		elif v.cruce<INF:
			v.estado = "ceda el paso"
		var acelerar := float(Cat.obtener(v.tipo).acel_base)
		v.aceleracion = clampf((minf(objetivo,seguir)-v.velocidad)*1.45,-v.freno,acelerar)
		v.frenando = v.aceleracion<-.55
	for v in flota:
		v.mezcla = maxf(0.,v.mezcla-PASO*1.6)
		if v.en_reserva:
			v.espera_reserva += PASO
			v.espera = v.espera_reserva
			continue
		if libres.has(v.id):
			continue
		if desvio and desvio.urbanos.has(v.id):
			_progreso(v)
			continue
		v.velocidad = clampf(v.velocidad+v.aceleracion*PASO,0,maxf(0,v.separacion-1.6)/PASO)
		v.velocidad = minf(v.velocidad,v.cruce/PASO)
		if v.velocidad>v.limite_manual:
			v.velocidad = v.limite_manual
			v.frenando = true
		if lineal and v.lider<0:
			var hasta_fin: float = (mapa.longitud-v.s if v.sentido>0 else v.s)-LARGOS[v.tipo]*.5-RETIRO
			v.velocidad = minf(v.velocidad,maxf(0.,hasta_fin)/PASO)
		v.avance = PASO*v.velocidad
		v.recorrido += v.avance
		v.s += v.sentido*v.avance
		if not lineal:
			v.s = fposmod(v.s,mapa.longitud)
		v.orientacion = direccion(v,v.s)
		_progreso(v)
	if lineal:
		# Comprobar salida del mapa -> cola FIFO externa, y reinsertar solo el primero de cada cola.
		for v in flota:
			if v.en_reserva or libres.has(v.id):
				continue
			if v.lider<0 and not (desvio and desvio.urbanos.has(v.id)):
				_reciclar(v)
		_procesar_reservas()
		if suciedad_orden:
			ordenar()
			suciedad_orden = false
	if desvio and not desvio.finalizadas.is_empty():
		for n: Vector2i in desvio.finalizadas:
			desvio.reservas.erase(n)
		desvio.finalizadas.clear()


func _progreso(v: Vehiculo) -> void:
	if v.recorrido-v.referencia>=.25:
		v.referencia = v.recorrido
		v.ultimo_progreso = reloj
		v.espera = 0.
	elif v.velocidad<.1:
		v.espera += PASO


func ordenar() -> void:
	for signo: int in [-1,1]:
		var carril: Array[Vehiculo] = []
		for v in flota:
			if v.sentido==signo and not v.en_reserva and not libres.has(v.id) and not (desvio and desvio.urbanos.has(v.id)):
				carril.append(v)
		carril.sort_custom(func(a: Vehiculo,b: Vehiculo) -> bool: return a.s*signo<b.s*signo)
		for i in carril.size():
			if lineal:
				carril[i].lider = carril[i+1].id if i+1<carril.size() else -1
			else:
				carril[i].lider = carril[(i+1)%carril.size()].id


# Vía abierta: al salir del tramo visible el vehículo abandona el mapa hacia
# una cola FIFO externa por sentido si el destino está ocupado, evitando que
# la cabeza bloquee la propia circulación. Sólo se evalúa el primero de cada cola.
const RETIRO := 10.
const DESTINO := 45.
const HUECO_MINIMO := 6.5

func _destino_reentrada(v: Vehiculo) -> float:
	var medio: float = LARGOS[v.tipo]*.5
	if v.sentido == 1:
		return clampf(mapa.entrada-medio-DESTINO,medio+1.,mapa.longitud-medio-1.)
	return clampf(mapa.salida+medio+DESTINO,medio+1.,mapa.longitud-medio-1.)

func _hueco_seguro_en(v: Vehiculo, destino: float) -> Dictionary:
	var delante := INF
	var detras := -INF
	var vecino := -1
	var vecino_atras := -1
	for u in flota:
		if u==v or u.en_reserva or libres.has(u.id) or u.sentido!=v.sentido or (desvio and desvio.urbanos.has(u.id)):
			continue
		var d: float = (u.s-destino)*v.sentido
		if d>=0. and d<delante:
			delante = d
			vecino = u.id
		elif d<0. and d>detras:
			detras = d
			vecino_atras = u.id
	var libre := true
	if vecino>=0:
		var u := flota[vecino]
		libre = delante-(LARGOS[v.tipo]+LARGOS[u.tipo])*.5>=HUECO_MINIMO
	if libre and vecino_atras>=0:
		var u := flota[vecino_atras]
		libre = -detras-(LARGOS[v.tipo]+LARGOS[u.tipo])*.5>=HUECO_MINIMO
	if libre and not libres.is_empty():
		var punto := mapa.carril(destino,v.sentido)
		var caja := Transform3D(Basis.looking_at(direccion(v,destino),Vector3.UP),punto)
		libre = _cabe(v,caja,HUECO_MINIMO*.5)
	return {"libre": libre, "vecino": vecino}

func _reciclar(v: Vehiculo) -> void:
	var medio: float = LARGOS[v.tipo]*.5
	if v.sentido==1:
		if v.s+medio<mapa.longitud-RETIRO-.0001:
			return
	else:
		if v.s-medio>RETIRO+.0001:
			return
	var cola: Array[int] = reserva_pos if v.sentido==1 else reserva_neg
	var destino := _destino_reentrada(v)
	if cola.is_empty():
		var h := _hueco_seguro_en(v, destino)
		if bool(h.libre):
			v.s = destino
			v.orientacion = direccion(v,v.s)
			v.lider = -1
			v.velocidad = minf(v.velocidad,v.deseada)
			if int(h.vecino) >= 0:
				v.velocidad = minf(v.velocidad, flota[int(h.vecino)].velocidad)
			total_reinserciones += 1
			suciedad_orden = true
			return
	# Sin hueco seguro o con cola existente: salir del mapa hacia la reserva FIFO externa.
	v.en_reserva = true
	v.espera_reserva = 0.0
	v.velocidad = 0.0
	v.avance = 0.0
	v.lider = -1
	v.estado = "reserva"
	cola.append(v.id)
	suciedad_orden = true

func _procesar_reservas() -> void:
	for signo: int in [1, -1]:
		var cola: Array[int] = reserva_pos if signo==1 else reserva_neg
		if cola.is_empty():
			continue
		var v: Vehiculo = flota[cola[0]]
		var destino := _destino_reentrada(v)
		var h := _hueco_seguro_en(v, destino)
		if not bool(h.libre):
			continue
		cola.pop_front()
		v.en_reserva = false
		v.s = destino
		v.orientacion = direccion(v, v.s)
		v.lider = -1
		var vel_obj := v.deseada * 0.85
		if int(h.vecino) >= 0:
			vel_obj = minf(vel_obj, maxf(2.0, flota[int(h.vecino)].velocidad))
		v.velocidad = vel_obj
		v.avance = 0.0
		v.estado = "crucero"
		max_espera_reserva = maxf(max_espera_reserva, v.espera_reserva)
		suma_espera_reserva += v.espera_reserva
		esperas_reserva.append(v.espera_reserva)
		if esperas_reserva.size() > 2048:
			esperas_reserva.pop_front()
		v.espera_reserva = 0.0
		v.espera = 0.0
		total_reinserciones += 1
		suciedad_orden = true
