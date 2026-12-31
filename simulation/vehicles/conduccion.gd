extends RefCounted
## Dinámica en XZ. La carrocería sigue los cuatro apoyos sobre el terreno.
const Mapa = preload("res://world/generation/comarca.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const CatInfra = preload("res://world/infraestructura_procedural/catalogo.gd")
const CELDA := 24.
const GRAVEDAD := 18.
const SUBPASOS := 4
enum Superficie { ASFALTO, TIERRA, HIERBA }
const TRACCION := [1., .79, .67]
const RODADURA := [1.0, 1.75, 2.33]

class Caja:
	var centro: Vector2
	var eje: Vector2
	var mitad: Vector2
	var radio: float
	var id: int
	var altura := 1.5
	var base := 0.
	var obra: Dictionary = {}
	var etapa_minima := 3

	func _init(p: Vector2,dir: Vector2,tam: Vector2,indice := -1) -> void:
		centro = p
		eje = dir
		mitad = tam
		radio = tam.length()
		id = indice

	func activa() -> bool:
		return obra.is_empty() or int(obra.etapa) >= etapa_minima

	func solapa_altura(y: float, alto: float) -> bool:
		return y <= base + altura + .15 and y + alto >= base - .08

	func extension(n: Vector2) -> float:
		return absf(n.dot(eje))*mitad.x+absf(n.cross(eje))*mitad.y

	# Separación mínima de dos rectángulos orientados.
	func separacion(otra: Caja) -> Vector2:
		var delta := centro-otra.centro
		if delta.length_squared()>(radio+otra.radio)*(radio+otra.radio):
			return Vector2.ZERO
		var profundidad := INF
		var normal := Vector2.ZERO
		for n: Vector2 in [eje,eje.orthogonal(),otra.eje,otra.eje.orthogonal()]:
			var d := delta.dot(n)
			var solape := extension(n)+otra.extension(n)-absf(d)
			if solape<=0.:
				return Vector2.ZERO
			if solape<profundidad:
				profundidad = solape
				normal = n if d>=0. else -n
		return normal*(profundidad+.001)

	# La IA conserva su ruta y frena si el jugador ocupa su trayectoria.
	func limite_para(otra: Caja,vel: Vector2,dt: float) -> float:
		var delta := centro-otra.centro
		var delante := delta.dot(otra.eje)
		if delante<=0. or absf(delta.cross(otra.eje))>otra.mitad.y+extension(otra.eje.orthogonal())+.12:
			return INF
		var hueco := maxf(0.,delante-otra.mitad.x-extension(otra.eje)-.45)
		var salida := maxf(0.,vel.dot(otra.eje))
		return minf(hueco/dt,sqrt(salida*salida+10.*hueco))


var coche: Caja
var mapa: Mapa
var batalla: float
var pose: Transform3D
var velocidad := Vector2.ZERO
var vertical := 0.
var volante := 0.
var gas := 0.
var giro := 0.
var mano := false
var frenando := false
var apoyado := true
var trafico: Array[Caja] = []
var obstaculos: Array[Caja] = []
var obras: Array[Dictionary] = []
var arboles: Callable
var ultimo_centro := Vector2.INF
var ciudad: RefCounted
var _revision := -1
var _indice: Dictionary = {}
var _radio := 4.
var _aceleracion := 6.
var _freno := 10.
var _vmax := 32.
var _peso := 1.
var _suelo := Vector2.INF
var _postes: Array[Vector2] = []
var _resaltos: Array[Caja] = []
var _resaltos_cercanos: Array[Caja] = []
var _gas_aplicado := 0.
var _presion_freno := 0.
var _derrape_mano := 0.
var _agarre_actual := 1.
var _rodadura_actual := 1.
var _transferencia := Vector2.ZERO
var _vel_transferencia := Vector2.ZERO
var superficie := Superficie.ASFALTO
var firme := true
var cabeceo := 0.
var balanceo := 0.
var impacto := 0.
var retroceso := false
var rueda_giro := 0.
var _radio_rueda := .33
var _relieve_ruedas := 0.


static func carroceria(id: int,tipo: int,t: Transform3D) -> Caja:
	var modelo := Cat.obtener(tipo)
	var caja := Caja.new(Vector2(t.origin.x,t.origin.z),-Vector2(t.basis.z.x,t.basis.z.z).normalized(),
		Vector2(modelo.largo*.5,modelo.w),id)
	caja.altura = float(modelo.techo)
	caja.base = t.origin.y
	return caja


func _init(m: Mapa,id: int,tipo: int,inicio: Transform3D,rapidez: float,troncos: Callable,objetos := {}, ciudad_actual: RefCounted = null) -> void:
	mapa = m
	coche = carroceria(id,tipo,inicio)
	var modelo := Cat.obtener(tipo)
	var perfil := Perfiles.obtener_perfil(modelo)
	ciudad = ciudad_actual
	batalla = modelo.batalla
	_radio_rueda = maxf(.18,float(modelo.radio))
	_radio = float(perfil.radio_giro)*.83
	_peso = clampf(float(modelo.largo)/4.6+float(modelo.techo)*.13-.19,.74,2.6)
	_aceleracion = clampf(float(modelo.acel_base)*3.55/pow(_peso,.28),3.1,10.8)
	_freno = clampf(float(modelo.freno_base)*2.35/pow(_peso,.21),6.8,14.5)
	_vmax = clampf(32.*float(modelo.get("max_vel_factor",1.)),21.,44.)
	arboles = troncos
	for o: Dictionary in objetos.values():
		if o.clase=="obra":
			obras.append(o)
	colocar(inicio)
	velocidad = coche.eje*rapidez


func colocar(t: Transform3D) -> void:
	pose = t
	coche.centro = Vector2(t.origin.x,t.origin.z)
	coche.eje = -Vector2(t.basis.z.x,t.basis.z.z).normalized()
	velocidad = Vector2.ZERO
	vertical = 0.
	volante = 0.
	frenando = false
	apoyado = true
	_gas_aplicado = 0.
	_presion_freno = 0.
	_derrape_mano = 0.
	_transferencia = Vector2.ZERO
	_vel_transferencia = Vector2.ZERO
	cabeceo = 0.
	balanceo = 0.
	impacto = 0.
	retroceso = false
	ultimo_centro = Vector2.INF
	_suelo = Vector2.INF
	_entorno()
	_superficie()
	_agarre_actual = TRACCION[superficie]
	_rodadura_actual = RODADURA[superficie]
	_apoyar(0.)


func _agregar(p: Vector2, eje: Vector2, mitad: Vector2, alto: float, obra := {}, etapa_minima := 3) -> void:
	var caja := Caja.new(p,eje,mitad)
	caja.altura = alto
	caja.base = float(obra.get("cota",mapa.altura(p.x,p.y)))
	caja.obra = obra
	caja.etapa_minima = etapa_minima
	var radio := Vector2.ONE*caja.radio
	var desde := Vector2i(((p-radio)/CELDA).floor())
	var hasta := Vector2i(((p+radio)/CELDA).floor())
	for x in range(desde.x,hasta.x+1):
		for z in range(desde.y,hasta.y+1):
			var celda := Vector2i(x,z)
			if not _indice.has(celda):
				_indice[celda] = []
			_indice[celda].append(caja)


func usar_postes(posiciones: Array[Vector2]) -> void:
	_postes = posiciones
	_revision = -1
	_entorno()


func _indexar() -> void:
	_indice.clear()
	_resaltos.clear()
	_suelo = Vector2.INF
	# puede_colocar también reindexa antes de avanzar. Invalidar la lista local
	# aunque el vehículo permanezca quieto al demoler o reconstruir.
	ultimo_centro = Vector2.INF
	_revision = ciudad.revision
	for o: Dictionary in ciudad.objetos.values():
		if o.clase!="obra":
			continue
		var descriptor := CatEdif.descriptor(str(o.tipo),int(o.get("variante",0)))
		for huella: Dictionary in descriptor.get("huella_solida",[]):
			var p := CatEdif.local_a_mundo_2d(o,huella.centro)
			_agregar(p,Vector2.from_angle(float(o.giro)),huella.tam*.5,float(huella.alto),o,int(huella.get("etapa_minima",3)))
	if "viviendas_personalizadas" in ciudad:
		for viv: Dictionary in ciudad.viviendas_personalizadas.values():
			for c: Dictionary in viv.get("cajas_colision", []):
				var cen_c: Vector2 = c["centro"]
				var eje_c: Vector2 = c["eje"]
				var mit_c: Vector2 = c["mitad"]
				var base_c := float(c.get("base", mapa.altura(cen_c.x, cen_c.y)))
				var alto_c := float(c.get("alto", 2.7))
				_agregar(cen_c, eje_c, mit_c, alto_c, {"cota": base_c, "etapa": 5}, 1)
	for caja: Dictionary in ciudad.cajas_cierres:
		var centro_dato: Variant = caja.get("centro", Vector2.ZERO)
		var eje_dato: Variant = caja.get("eje", Vector2.RIGHT)
		var centro_caja: Vector2
		var eje_caja: Vector2
		if centro_dato is Vector3:
			centro_caja = Vector2(centro_dato.x, centro_dato.z)
		elif centro_dato is Vector2:
			centro_caja = centro_dato
		else:
			continue
		if eje_dato is Vector3:
			eje_caja = Vector2(eje_dato.x, eje_dato.z)
		elif eje_dato is Vector2:
			eje_caja = eje_dato
		else:
			continue
		_agregar(centro_caja, eje_caja, caja.mitad, float(caja.alto), {"cota": float(caja.base), "etapa": 5}, 1)
	for o: Dictionary in ciudad.mobiliario.values():
		var tipo := str(o.tipo)
		var id := str(o.get("modelo_d3",""))
		var info := CatInfra.info(id)
		var categoria := str(info.get("categoria",""))
		var huella: Vector2 = info.get("huella",Vector2(.36,.36))
		var alto := 1.2
		if categoria in ["postes","alumbrado","semaforos"] or (info.is_empty() and tipo in ["poste_electrico","farol"]):
			huella = Vector2(.38,.38)
			alto = 6.
		elif categoria=="paraderos" or tipo.begins_with("paradero"):
			if info.is_empty():
				huella = Vector2(3.,1.35)
			alto = 2.55
		elif categoria=="electrica" or "transformador" in tipo:
			alto = 2.3
		elif categoria=="barreras" or "barrera" in tipo:
			if id.contains("separador"):
				continue
			if info.is_empty():
				huella = Vector2(2.5,.45)
			alto = 1.0
		elif tipo=="letrero_calle":
			huella = Vector2(.14,.14)
			alto = 2.4
		elif categoria!="mobiliario" and not ("bolardo" in tipo or "semáforo" in tipo):
			continue
		_agregar(o.p,Vector2.from_angle(float(o.giro)),huella*.5,alto)
	var postes_manuales := {}
	for o: Dictionary in ciudad.senales.values():
		if o.tipo == "resalto":
			var calle: Dictionary = ciudad.vias.get(int(o.via), {})
			var ancho := maxf(.5, float(calle.get("calzada", 6.34)) - .14)
			_resaltos.append(Caja.new(o.p, Vector2.from_angle(float(o.giro) - PI * .5), Vector2(.75, ancho * .5)))
			continue
		postes_manuales[o.p] = true
		_agregar(o.p, Vector2.RIGHT, Vector2(.075,.075), 2.4)
	for p in _postes:
		if not postes_manuales.has(p):
			_agregar(p, Vector2.RIGHT, Vector2(.13,.13), 4.5)


func _entorno() -> void:
	var cambio: bool = ciudad!=null and _revision!=ciudad.revision
	if cambio:
		_indexar()
	if not cambio and coche.centro.distance_squared_to(ultimo_centro)<16.:
		return
	ultimo_centro = coche.centro
	obstaculos.clear()
	_resaltos_cercanos.clear()
	for resalto in _resaltos:
		if resalto.centro.distance_squared_to(ultimo_centro) < (resalto.radio + 10.) ** 2:
			_resaltos_cercanos.append(resalto)
	if arboles.is_valid():
		for p: Vector2 in arboles.call(ultimo_centro,24.):
			var tronco := Caja.new(p,Vector2.RIGHT,Vector2(.22,.22))
			tronco.base = _altura(p)
			tronco.altura = 4.6
			obstaculos.append(tronco)
	if ciudad:
		var region := Vector2i((ultimo_centro/CELDA).floor())
		var vistas := {}
		for x in range(-1,2):
			for z in range(-1,2):
				for caja: Caja in _indice.get(region+Vector2i(x,z),[]):
					if not vistas.has(caja):
						vistas[caja] = true
						obstaculos.append(caja)
	else:
		for o in obras:
			if o.etapa>=2 and o.p.distance_squared_to(ultimo_centro)<36.*36.:
				var caja := Caja.new(o.p,Vector2.from_angle(o.giro),o.tam*.5)
				caja.base = _altura(o.p)
				caja.altura = 4.5
				obstaculos.append(caja)


func puede_colocar(caja: Caja) -> bool:
	if ciudad and _revision!=ciudad.revision:
		_indexar()
	var region := Vector2i((caja.centro/CELDA).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for otra: Caja in _indice.get(region+Vector2i(x,z),[]):
				if otra.activa() and otra.solapa_altura(caja.base, caja.altura) and caja.separacion(otra)!=Vector2.ZERO:
					return false
	if arboles.is_valid():
		for p: Vector2 in arboles.call(caja.centro,caja.radio+1.):
			if caja.separacion(Caja.new(p,Vector2.RIGHT,Vector2(.22,.22)))!=Vector2.ZERO:
				return false
	return true


func _superficie() -> void:
	if coche.centro.distance_squared_to(_suelo) < .64:
		return
	_suelo = coche.centro
	var distancia := mapa.distancia(_suelo.x, _suelo.y)
	superficie = Superficie.ASFALTO if distancia < 3.45 else (Superficie.TIERRA if distancia < 5.3 else Superficie.HIERBA)
	if ciudad:
		if superficie != Superficie.ASFALTO:
			var via: Dictionary = ciudad.cerca(_suelo)
			if via.id > 0:
				var calle: Dictionary = ciudad.vias[via.id]
				if via.d < float(calle.calzada) * .5:
					superficie = Superficie.TIERRA if calle.tipo == "Tierra" else Superficie.ASFALTO
		var celda := Vector2i((_suelo / Ciudad.PASO_PAVIMENTO).floor())
		match ciudad.pavimentos.get(celda, ""):
			"asfalto", "hormigon", "adoquin": superficie = Superficie.ASFALTO
			"tierra", "maicillo": superficie = Superficie.TIERRA
			"cesped": superficie = Superficie.HIERBA
	firme = superficie == Superficie.ASFALTO


func avanzar(dt: float) -> void:
	_entorno()
	_superficie()
	var velocidad_previa := velocidad.dot(coche.eje)
	var eje_previo := coche.eje
	impacto *= exp(-dt * 8.)
	var transicion_suelo := 1. - exp(-dt * 8.)
	_agarre_actual = lerpf(_agarre_actual, TRACCION[superficie], transicion_suelo)
	_rodadura_actual = lerpf(_rodadura_actual, RODADURA[superficie], transicion_suelo)
	# Limitar la distancia por integración al caer los FPS, incluso en reversa.
	var pasos := maxi(SUBPASOS, ceili(velocidad.length() * dt / 0.25))
	for i in pasos:
		var paso := dt / pasos
		if i > 0 and coche.centro.distance_squared_to(ultimo_centro) >= 16.0:
			_entorno()
		if apoyado:
			_motor(paso)
		coche.centro += velocidad*paso
		for caja in obstaculos:
			_resolver(caja)
		for caja in trafico:
			_resolver(caja)
		var limite := Vector2.ONE*Mapa.RADIO-Vector2(coche.extension(Vector2.RIGHT),coche.extension(Vector2.DOWN))
		var dentro := coche.centro.clamp(-limite,limite)
		if dentro.x!=coche.centro.x:
			velocidad.x = 0.
		if dentro.y!=coche.centro.y:
			velocidad.y = 0.
		coche.centro = dentro
		_apoyar(paso)
	var longitudinal := velocidad.dot(coche.eje)
	var impulso := (longitudinal - velocidad_previa) / dt
	var curva := eje_previo.angle_to(coche.eje) * longitudinal / dt
	var inclinacion := clampf(impulso * .006, -.078, .061)
	var lateral := clampf(curva * .014, -.096, .096)
	var objetivo := Vector2(inclinacion - impacto * .032 + _relieve_ruedas * .16, lateral)
	var frecuencia := 14. / pow(_peso, .24)
	for i in SUBPASOS:
		var paso := dt / SUBPASOS
		_vel_transferencia += ((objetivo - _transferencia) * frecuencia * frecuencia
			- _vel_transferencia * frecuencia * 1.56) * paso
		_transferencia += _vel_transferencia * paso
	cabeceo = _transferencia.x
	balanceo = _transferencia.y
	retroceso = longitudinal < -.45
	rueda_giro = wrapf(rueda_giro + longitudinal * dt / _radio_rueda, -PI, PI)


func _motor(dt: float) -> void:
	var longitudinal := velocidad.dot(coche.eje)
	var rapidez := absf(longitudinal)
	var direccion := signf(longitudinal)
	var giro_max := 1.62 / (1. + .054 * rapidez)
	var respuesta := (7.5 if is_zero_approx(giro) else 6.6) / sqrt(_peso)
	volante = lerpf(volante, giro, 1. - exp(-respuesta * dt))
	var tasa := minf(rapidez / _radio, giro_max)
	var agarre_giro := lerpf(.67, 1., _agarre_actual)
	_derrape_mano = lerpf(_derrape_mano, float(mano), 1. - exp(-dt * (12. if mano else 5.)))
	coche.eje = coche.eje.rotated(direccion * volante * tasa * agarre_giro * dt * (1. + .24 * _derrape_mano))

	var invirtiendo := gas * longitudinal < -.24
	var pide_freno := mano or invirtiendo
	var gas_objetivo := 0. if pide_freno else gas
	_gas_aplicado = lerpf(_gas_aplicado, gas_objetivo, 1. - exp(-dt * (18. if pide_freno else 7.)))
	var freno_objetivo := 1. if mano else (absf(gas) if invirtiendo else 0.)
	_presion_freno = lerpf(_presion_freno, freno_objetivo, 1. - exp(-dt * (10. if pide_freno else 7.)))
	frenando = pide_freno or (_presion_freno > .26 and rapidez > .8)

	var maxima := (_vmax if gas >= 0. else 6.8 + 2.1 / _peso) * lerpf(.58, 1., _agarre_actual)
	var rodadura := _rodadura_actual + .0028 * rapidez * rapidez
	var avance := velocidad.dot(coche.eje)
	if pide_freno:
		var frenada := _freno * _presion_freno * lerpf(.59, 1., _agarre_actual)
		if mano:
			frenada *= 1.19
		avance = move_toward(avance, 0., (frenada + rodadura) * dt)
	elif not is_zero_approx(gas):
		var entrega := maxf(.15, 1. - .93 * pow(minf(rapidez / maxima, 1.), 1.65))
		var motor := _aceleracion * absf(_gas_aplicado) * entrega * lerpf(.60, 1., _agarre_actual)
		motor *= 1. if gas > 0. else .62
		var limite := maxima * gas
		avance = move_toward(avance, limite, (motor if rapidez < absf(limite) else rodadura) * dt)
	else:
		avance = move_toward(avance, 0., rodadura * dt)
	if not pide_freno and (absf(avance) > .20 or not is_zero_approx(gas)):
		avance += pose.basis.z.y * 4.3 * dt
	var adherencia := lerpf(5.7, 11.8, smoothstep(.61, 1., _agarre_actual)) / sqrt(_peso)
	adherencia *= lerpf(1., .27, _derrape_mano) * lerpf(1., .78, _presion_freno)
	var lateral := velocidad.slide(coche.eje) * exp(-adherencia * dt)
	velocidad = coche.eje * avance + lateral
	if pide_freno and velocidad.length_squared() < .035:
		velocidad = Vector2.ZERO


func _altura(p: Vector2) -> float:
	return mapa.altura(p.x,p.y)


func _altura_rueda(p: Vector2) -> float:
	var suelo := _altura(p)
	for resalto in _resaltos_cercanos:
		var delta := p - resalto.centro
		var largo := absf(delta.dot(resalto.eje))
		if largo < resalto.mitad.x and absf(delta.cross(resalto.eje)) < resalto.mitad.y:
			var altura_resalto := .095 * (1. - smoothstep(.35, .75, largo))
			suelo = maxf(suelo, _altura(resalto.centro) + altura_resalto)
	return suelo


func _apoyar(dt: float) -> void:
	var centro := coche.centro
	var eje := coche.eje*batalla*.5
	var lado := Vector2(-coche.eje.y,coche.eje.x)
	var rueda := lado*(coche.mitad.y-.09)
	var di := _altura_rueda(centro+eje-rueda)
	var dd := _altura_rueda(centro+eje+rueda)
	var ti := _altura_rueda(centro-eje-rueda)
	var td := _altura_rueda(centro-eje+rueda)
	_relieve_ruedas = clampf(di + dd - ti - td, -.12, .12) if not _resaltos_cercanos.is_empty() else 0.
	var suelo := maxf((di+dd+ti+td)*.25,_altura(centro)-.08)
	var pendiente := coche.eje*((di+dd-ti-td)/(2.*batalla))+lado*((dd+td-di-ti)/(4.*rueda.length()))
	var normal := Vector3(-pendiente.x,1.,-pendiente.y).normalized()
	var frente := Vector3(coche.eje.x,pendiente.dot(coche.eje),coche.eje.y).normalized()
	vertical -= GRAVEDAD*dt
	var y := pose.origin.y+vertical*dt
	if dt==0. or y<=suelo+.002:
		y = suelo
		vertical = clampf(pendiente.dot(velocidad),-8.,6.)
		apoyado = true
		pose.basis = Basis.looking_at(frente,normal)
	else:
		apoyado = false
	pose.origin = Vector3(centro.x,y,centro.y)


func _resolver(otra: Caja) -> void:
	if not otra.activa():
		return
	var base := pose.origin.y
	if not otra.solapa_altura(base, coche.altura):
		return
	var separacion := coche.separacion(otra)
	if separacion!=Vector2.ZERO:
		# Sólo se pierde el impulso hacia el obstáculo. Permite salir en reversa.
		coche.centro += separacion
		var normal := separacion.normalized()
		var golpe := minf(0.,velocidad.dot(normal))
		impacto = maxf(impacto,clampf(-golpe/8.,0.,1.))
		velocidad -= normal*golpe
