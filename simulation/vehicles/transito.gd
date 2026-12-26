extends RefCounted
## Estado lógico. La abscisa en el eje es circular y aumenta con sentido +1.

const Mapa = preload("res://world/generation/comarca.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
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
	var centro := Vector2.ZERO
	var centro_s := INF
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

	# Hueco entre parachoques. Reacción, reserva creciente con la velocidad
	# y diferencia de frenado sólo al aproximarse al líder.
	func distancia_objetivo(vel_lider: float) -> float:
		var base := 5.8 if Cat.es_pesado(tipo) else 4.45
		var reaccion := .68+clampf(margen-1.35,-.25,.25)*.35
		var cierre := maxf(0.,velocidad-vel_lider)*velocidad/(2.*freno)
		return base+velocidad*(reaccion+.045*velocidad)+cierre

var flota: Array[Vehiculo] = []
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
			desvio.curvas_rurales = curvas
			desvio.centro_carril = centro_carril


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
	_localizar_curvas()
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
	var ids_compatibles: Array[int] = Perfiles.ids_compatibles_con_via("rural", 3.5, 22.0, 99.0)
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


const SEMIANCHO_MAX := 1.24
const DESPLAZAMIENTO := Mapa.CARRIL*.5-SEMIANCHO_MAX-.06

func centro_carril(s: float, sentido: int) -> Vector3:
	# Mantener el centro y las ruedas sobre el asfalto. El vehículo más
	# ancho mide 2,48 m y se dejan 6 cm al borde en una pista de 3,4 m.
	var z: Dictionary = curvas.get(floori(s),{})
	var extra := 0.
	if lineal and not z.is_empty():
		var margen := minf(s-z.desde,z.hasta-s)
		extra = smoothstep(-8.,7.,margen)*DESPLAZAMIENTO
	return mapa.carril(s,sentido,Mapa.CARRIL*.5+extra)

func direccion(v: Vehiculo, s: float) -> Vector3:
	var b: float = BATALLAS[v.tipo]*.5*v.sentido
	return (centro_carril(s+b,v.sentido)-centro_carril(s-b,v.sentido)).normalized()


func pose(v: Vehiculo,anticipar := true) -> Transform3D:
	if desvio and desvio.urbanos.has(v.id):
		return desvio.urbanos[v.id].pose(mapa)
	var s := v.s+v.sentido*v.avance*resto/PASO if anticipar and (not desvio or desvio.urbanos.is_empty()) else v.s
	return Transform3D(Basis.looking_at(direccion(v,s),Vector3.UP),centro_carril(s,v.sentido))


func avanzar(dt: float,hora_sim := -1.,minutos := -1.) -> void:
	resto += dt
	while resto+1e-10>=PASO:
		_paso(hora_sim,maxf(0.,minutos-resto+PASO) if minutos>=0. else -1.)
		resto -= PASO


# En curvas cerradas el voladizo del vehículo largo en el carril interior
# barre la pista contraria. Retener antes de la tangente, nunca en el vértice.
var curvas := {}
# Anticipar la frenada sin ampliar la zona de exclusión ni el índice de huellas.
var aproximaciones := {1:{},-1:{}}
const ANTICIPO := 36
var huellas_rurales := Desvio.Huellas.new()

func _indexar_rural() -> void:
	huellas_rurales.celdas.clear()
	huellas_rurales.moviles.clear()
	for v in flota:
		if v.en_reserva or not curvas.has(floori(v.s)):
			continue
		var p := centro_carril(v.s,v.sentido)
		huellas_rurales.insertar(Desvio.Huellas.auto(v.id,v.tipo,Vector2(p.x,p.z),Vector2(v.orientacion.x,v.orientacion.z)))

func _localizar_curvas() -> void:
	curvas.clear()
	aproximaciones[1].clear()
	aproximaciones[-1].clear()
	var ultima := -100
	var zona := {}
	for s in range(0,int(mapa.longitud),2):
		var p := mapa.eje(s)
		var a := p-mapa.eje(s-6)
		var b := mapa.eje(s+6)-p
		var giro := Vector2(a.x,a.z).angle_to(Vector2(b.x,b.z))
		if absf(giro)<.28:
			continue
		if s-ultima>18:
			zona = {desde=s-10,hasta=s+10,interior=int(signf(giro)),radio=INF}
		zona.radio = minf(zona.radio,3./sin(absf(giro)*.5))
		zona.hasta = s+10
		for i in range(s-20,s+21):
			curvas[i] = zona
		ultima = s
	if lineal:
		for k: int in curvas:
			var z: Dictionary = curvas[k]
			if k!=z.desde:
				continue
			for signo: int in [1,-1]:
				var borde: int = z.desde if signo>0 else z.hasta
				for i in range(ANTICIPO):
					var estacion := borde-i*signo
					aproximaciones[signo][estacion] = z

func _requiere_paso(v: Vehiculo,z: Dictionary) -> bool:
	if v.sentido!=z.interior:
		return false
	if not lineal:
		return LARGOS[v.tipo]>=8.
	# Radio exterior de la esquina delantera en la trayectoria interior.
	# El arco se estima con dos cuerdas de seis metros. El barrido real
	# sigue comprobándose con las huellas de ambos vehículos en cada paso.
	var eje := Mapa.CARRIL*.5+DESPLAZAMIENTO
	var borde: float = z.radio-eje+Cat.obtener(v.tipo).w
	var frente: float = LARGOS[v.tipo]*.5+.12
	return sqrt(borde*borde+frente*frente)>z.radio+eje-SEMIANCHO_MAX-.22

func _ceder_curvas() -> Dictionary:
	var dentro := {}
	var exclusivos := {}
	var cercanos: Array[Vehiculo] = []
	for v in flota:
		if v.en_reserva or (desvio and desvio.urbanos.has(v.id)):
			continue
		var z: Dictionary = curvas.get(floori(v.s),{})
		if not z.is_empty() and z.desde<=v.s and v.s<=z.hasta:
			dentro[[z.desde,v.sentido]] = v.id
			if _requiere_paso(v,z):
				exclusivos[[z.desde,v.sentido]] = v.id
			continue
		if lineal:
			z = _zona_entrada(v)
			if not z.is_empty() and v.lider>=0:
				# Sólo la cabeza puede tomar el paso. Los demás conservan
				# su líder, sin emitir solicitudes detrás de una fila.
				var entrada: float = z.desde if v.sentido>0 else z.hasta
				if (flota[v.lider].s-entrada)*v.sentido<0.:
					continue
		if z.is_empty() or (v.s<z.desde)!=(v.sentido>0):
			continue
		var distancia_borde := minf(absf(v.s-z.desde),absf(v.s-z.hasta))
		if not lineal and distancia_borde>=3.:
			continue
		cercanos.append(v)
		# El interior solicita el paso antes de entrar. Quienes ya están
		# dentro mantienen la prioridad para despejar la curva.
		if lineal and distancia_borde<maxf(9.,v.deseada*1.5) and _requiere_paso(v,z):
			exclusivos[[z.desde,v.sentido]] = v.id
	var esperar := {}
	for v: Vehiculo in cercanos:
		var z: Dictionary = _zona_entrada(v)
		var largo: bool = _requiere_paso(v,z)
		if not largo and (v.sentido==z.interior or (lineal and not exclusivos.has([z.desde,-v.sentido]))):
			continue
		# No llenar un estrechamiento si la cola siguiente ya impide salir.
		var lider := v.lider
		var limite: float = z.hasta if v.sentido>0 else z.desde
		if lider>=0 and (not lineal or (largo and flota[lider].velocidad<.1)):
			var cola := flota[lider]
			var hueco := (cola.s-limite)*v.sentido
			if hueco> -float(z.hasta-z.desde)-3. and hueco<(LARGOS[cola.tipo]+LARGOS[v.tipo])*.5+2.:
				esperar[v.id] = lider
				continue
		var otro: int = (dentro if largo else exclusivos).get([z.desde,-v.sentido],-1)
		if otro>=0:
			esperar[v.id] = otro
		elif not lineal:
			dentro[[z.desde,v.sentido]] = v.id
			if largo:
				exclusivos[[z.desde,v.sentido]] = v.id
	return esperar

func _zona_entrada(v: Vehiculo) -> Dictionary:
	if lineal:
		return aproximaciones[v.sentido].get(floori(v.s) if v.sentido>0 else ceili(v.s),{})
	return curvas[floori(v.s)]

func _aproximar_curva(v: Vehiculo,otro: Vehiculo) -> void:
	# Programar la llegada al borde de la curva para después del despeje.
	# El límite de distancia impide pasar aunque cambie la velocidad del otro.
	var z: Dictionary = _zona_entrada(v)
	var meta: float = z.desde if v.sentido>0 else z.hasta
	var libre := maxf(0.,(meta-v.s)*v.sentido-.3)
	var salida: float = z.hasta if otro.sentido>0 else z.desde
	var falta := maxf(0.,(salida-otro.s)*otro.sentido)
	var tiempo := falta/maxf(otro.velocidad,1.)+.35
	var objetivo := libre/tiempo
	var frenada := maxf(0.,v.velocidad-v.freno*PASO)
	v.velocidad = minf(v.velocidad,minf(libre/PASO,maxf(frenada,objetivo)))

func _paso(hora_sim := -1.,minutos := -1.) -> void:
	reloj += PASO
	ticks += 1
	# Las entradas y salidas urbanas también cambian los líderes de la vía abierta.
	var cambio := desvio!=null and desvio.paso(flota,PASO,hora_sim,minutos)
	if cambio or (lineal and (suciedad_orden or ticks%30==0)):
		ordenar()
		suciedad_orden = false
	if not desvio and not curvas.is_empty():
		_indexar_rural()
	var indice := desvio.huellas if desvio else huellas_rurales
	var ceder := _ceder_curvas() if not curvas.is_empty() else {}
	# Leer todos los líderes antes de modificar sus velocidades.
	for v in flota:
		if v.en_reserva or (desvio and desvio.urbanos.has(v.id)):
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
		if v.en_reserva:
			v.espera_reserva += PASO
			v.espera = v.espera_reserva
			continue
		if desvio and desvio.urbanos.has(v.id):
			_progreso(v)
			continue
		v.velocidad = clampf(v.velocidad+v.aceleracion*PASO,0,maxf(0,v.separacion-1.6)/PASO)
		v.velocidad = minf(v.velocidad,v.cruce/PASO)
		if ceder.has(v.id):
			if lineal:
				_aproximar_curva(v,flota[ceder[v.id]])
			else:
				v.velocidad = 0.
			v.bloqueador = ceder[v.id]
			v.motivo = "curva estrecha"
			v.frenando = true
		if lineal and v.lider<0:
			var hasta_fin: float = (mapa.longitud-v.s if v.sentido>0 else v.s)-LARGOS[v.tipo]*.5-RETIRO
			v.velocidad = minf(v.velocidad,maxf(0.,hasta_fin)/PASO)
		v.avance = PASO*v.velocidad
		if v.avance>0. and indice.moviles.has(v.id):
			var destino := v.s+v.sentido*v.avance
			var p := centro_carril(destino,v.sentido)
			var dir := direccion(v,destino)
			if not indice.avanzar(v.id,Vector2(p.x,p.z),Vector2(dir.x,dir.z).normalized()):
				v.avance = 0.
				v.velocidad = 0.
				v.frenando = true
				v.bloqueador = indice.bloqueador
				v.motivo = "huella"
			else:
				v.centro = Vector2(p.x,p.z)
				v.centro_s = destino
				v.orientacion = dir
		v.recorrido += v.avance
		v.s += v.sentido*v.avance
		if not lineal:
			v.s = fposmod(v.s,mapa.longitud)
		if not desvio or v.centro_s!=v.s:
			v.orientacion = direccion(v,v.s)
		_progreso(v)
	if lineal:
		# Comprobar salida del mapa -> cola FIFO externa, y reinsertar solo el primero de cada cola.
		for v in flota:
			if v.en_reserva:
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
			if v.sentido==signo and not v.en_reserva and not (desvio and desvio.urbanos.has(v.id)):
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
		if u==v or u.en_reserva or u.sentido!=v.sentido or (desvio and desvio.urbanos.has(u.id)):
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
