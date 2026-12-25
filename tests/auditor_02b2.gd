extends RefCounted
## Indicadores de viaje y seguridad. Máximos de espera individuales y episodios de parada.
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
static func ancho_de(tipo: int) -> float:
	return float(Cat.obtener(tipo).get("w", 0.9))
var t: RefCounted
var inicial := []
var anterior := {}
var contactos := 0
var roces := 0
var entre_pasos := 0
var saltos := 0
var maximo := 0.
var esperas := PackedFloat64Array()
var parados := 0
var max_cola := 0
var acumulada := 0
var reservas := {}
var duraciones := PackedFloat64Array()
var ocupado := 0
var sin_ruta := 0
var edificios := {}
var cuadros := 0
var max_quietos := 0
var previo := 0.
var infracciones := 0
var ciclo_s := 0
var ciclo_max := 0
var cuentas := {}
var segundos := 0
var fila_max := 0
var filas := 0
var ocupacion_s := 0
var comprometidas_s := 0
var mayor_parada := 0

func _init(trafico: RefCounted) -> void:
	t = trafico
	for u in t.flota:
		inicial.append([u.id,u.tipo,u.sentido,u.recorrido])
	for o: Dictionary in t.desvio.ciudad.objetos.values():
		if o.clase=="obra":
			var r: float = o.tam.length()*.5+8.
			for x in range(floori((o.p.x-r)/16.),floori((o.p.x+r)/16.)+1):
				for y in range(floori((o.p.y-r)/16.),floori((o.p.y+r)/16.)+1):
					var k := Vector2i(x,y)
					if not edificios.has(k):
						edificios[k] = []
					edificios[k].append(o)

static func solape(a: Vector2,b: Vector2,p: Vector2,l: float,w: float,m: float,h: float) -> float:
	var margen := INF
	for eje: Vector2 in [a,b,a.orthogonal(),b.orthogonal()]:
		var alcance := absf(eje.dot(a))*l+absf(eje.dot(b))*m+w*absf(eje.cross(a))+h*absf(eje.cross(b))
		margen = minf(margen,alcance-absf(p.dot(eje)))
		if margen<-.02:
			break
	return margen

# Acotar el movimiento relativo de cualquier vértice en medio intervalo.
# Si el eje separador conserva el margen, se descarta todo el intervalo.
# Las posiciones se interpolan linealmente y la orientación por el arco corto.
static func barrido(a: Vector2,b: Vector2,p: Vector2,fin_a: Vector2,fin_b: Vector2,fin_p: Vector2,l: float,w: float,m: float,h: float,cota: float) -> float:
	var mitad := cota*.5
	var x := a.slerp(fin_a,.5)
	var y := b.slerp(fin_b,.5)
	var z := (p+fin_p)*.5
	var profundidad := solape(x,y,z,l,w,m,h)
	if profundidad>.02 or profundidad+mitad<=.02 or mitad<.001:
		return profundidad
	var izq := barrido(a,b,p,x,y,z,l,w,m,h,mitad)
	if izq>.02:
		return izq
	return barrido(x,y,z,fin_a,fin_b,fin_p,l,w,m,h,mitad)

func comparar(id: int,otro: int,propio: Array,b: Vector2,pos: Vector2,m: float,h: float) -> void:
	var a: Vector2 = propio[2]
	var p: Vector2 = pos-propio[0]
	var l: float = propio[3]
	var w: float = ancho_de(t.flota[id].tipo)
	var profundidad := solape(a,b,p,l,w,m,h)
	_medir(id,otro,profundidad)
	if profundidad>.02 or not anterior.has(id):
		return
	var antes: Array = anterior[id]
	var previo: Array = anterior[otro] if otro>=0 else [pos,0.,b]
	var inicio: Vector2 = previo[0]-antes[0]
	var cota := inicio.distance_to(p)
	var radio_a := Vector2(l,w).length()
	var radio_b := Vector2(m,h).length()
	var giro_a := absf(a.angle_to(antes[2]))
	var giro_b := absf(b.angle_to(previo[2]))
	cota += radio_a*giro_a+radio_b*giro_b
	if profundidad+cota<=.02 or cota<.001 or p.length()>radio_a+radio_b+cota:
		return
	if solape(antes[2],previo[2],inicio,l,w,m,h)>.02:
		return # Ya estaba registrado al inicio del intervalo.
	var dentro := barrido(antes[2],previo[2],inicio,a,b,p,l,w,m,h,cota)
	if dentro>.02:
		entre_pasos += 1
		_medir(id,otro,dentro)

func _medir(a: int,b: int,profundidad: float) -> void:
	if profundidad<-.02:
		return
	if profundidad<=.02:
		roces += 1
		return
	contactos += 1
	if contactos<=5:
		for id in [a,b]:
			if not t.desvio.urbanos.has(id):
				continue
			var v = t.desvio.urbanos[id]
			print("MANIOBRA ",id," largo ",v.largo," ",v.direccion," ",v.tramos[v.indice].id," zona ",v.zona," restante ",v.fin_zona-v.distancia," sig ",v.tramos[v.siguiente_giro()].desde-v.distancia," gesto ",t.flota[id].motivo," v ",t.flota[id].velocidad)
		print("CONTACTO ",cuadros," ",a,"/",b," m ",profundidad," posiciones ",t.pose(t.flota[a]).origin," ",t.pose(t.flota[b]).origin if b>=0 else "obra")

func comprobar() -> void:
	cuadros += 1
	var d = t.desvio
	var puntos := {}
	var celdas := {}
	for u in t.flota:
		if u.en_reserva:
			anterior.erase(u.id)
			continue
		var v = d.urbanos.get(u.id)
		var p: Vector2
		var eje: Vector2
		if v:
			p = v.punto
			eje = v.direccion
			if v.fase_est=="" and not v.detenido and v.tramos[v.indice].g.is_empty():
				var tramo: Dictionary = v.tramos[v.indice]
				if not d.ciudad.red.carriles.has(tramo.id) or d.ciudad.red.carriles[tramo.id].signo!=tramo.signo:
					infracciones += 1
		else:
			var r: Vector3 = t.mapa.carril(u.s,u.sentido)
			p = Vector2(r.x,r.z)
			eje = Vector2(u.orientacion.x,u.orientacion.z).normalized()
		var l: float = t.LARGOS[u.tipo]*.5+.12
		puntos[u.id] = [p,u.recorrido,eje,l]
		var celda := Vector2i((p/16.).floor())
		for o: Dictionary in edificios.get(celda,[]):
			if v and v.fase_est!="" and o.id==v.plaza_edificio:
				continue
			comparar(u.id,-o.id,puntos[u.id],Vector2.RIGHT.rotated(o.giro),o.p,o.tam.x*.5,o.tam.y*.5)
		# Diámetro máximo de la caja incluye buses articulados (14.20 m -> 256 m^2).
		for x in range(celda.x-1,celda.x+2):
			for y in range(celda.y-1,celda.y+2):
				var k := Vector2i(x,y)
				if not celdas.has(k):
					continue
				for otro: int in celdas[k]:
					var q: Array = puntos[otro]
					if p.distance_squared_to(q[0])<256.:
						comparar(u.id,otro,puntos[u.id],q[2],q[0],q[3],ancho_de(t.flota[otro].tipo))
		if not celdas.has(celda):
			celdas[celda] = []
		celdas[celda].append(u.id)
		if anterior.has(u.id) and (not v or v.fase_est!="estacionado"):
			var delta: float = u.recorrido-anterior[u.id][1]
			if p.distance_to(anterior[u.id][0])>delta+.35:
				saltos += 1
				if saltos<=4:
					print("SALTO ",cuadros," #",u.id," ",p," anterior ",anterior[u.id][0]," avance ",delta)
	anterior = puntos

# Agrupar sólo el seguimiento entre unidades detenidas. Quienes
# esperan el mismo permiso en dos bocas distintas no forman una fila.
func medir_filas() -> void:
	var cabeceras := {}
	var longitudes := {}
	for u in t.flota:
		if u.en_reserva or u.estado=="estacionado" or u.velocidad>=.01 or cabeceras.has(u.id):
			continue
		var cadena := []
		var id: int = u.id
		while not cabeceras.has(id):
			cadena.append(id)
			cabeceras[id] = id
			var actual = t.flota[id]
			if actual.motivo!="líder" or actual.bloqueador<0 or t.flota[actual.bloqueador].velocidad>=.01:
				break
			id = actual.bloqueador
		var cabeza: int = cabeceras[id]
		for k in cadena:
			cabeceras[k] = cabeza
		longitudes[cabeza] = longitudes.get(cabeza,0)+cadena.size()
		fila_max = maxi(fila_max,longitudes[cabeza])
	filas += longitudes.size()

func muestra(i: int) -> void:
	var d = t.desvio
	ciclo_s = 0 if d.ciclos.is_empty() else ciclo_s+1
	ciclo_max = maxi(ciclo_max,ciclo_s)
	var quietos := 0
	var total := 0.
	var velocidad := 0.
	for u in t.flota:
		if u.en_reserva or u.estado=="estacionado":
			continue
		total += u.recorrido-inicial[u.id][3]
		velocidad += u.velocidad
		maximo = maxf(maximo,u.espera)
		sin_ruta += int(u.estado=="sin ruta")
		if u.velocidad<.01:
			quietos += 1
			cuentas[u.id] = cuentas.get(u.id,0)+1
		elif cuentas.has(u.id):
			esperas.append(cuentas[u.id])
			cuentas.erase(u.id)
	if quietos:
		medir_filas()
	for n in cuentas.values():
		mayor_parada = maxi(mayor_parada,n)
	for v in d.urbanos.values():
		if not v.detenido and not v.tramos[v.indice].g.is_empty():
			ocupacion_s += 1
	for v in d.reservas.values():
		if v.reservado:
			comprometidas_s += 1
	parados += quietos
	max_quietos = maxi(max_quietos,quietos)
	if total-previo<.1:
		acumulada += 1
		max_cola = maxi(max_cola,acumulada)
	else:
		acumulada = 0
	previo = total
	for k in reservas.keys():
		if not d.reservas.has(k) or d.reservas[k].coche!=reservas[k][0]:
			duraciones.append(i-reservas[k][1])
			reservas.erase(k)
	for k in d.reservas:
		if not reservas.has(k):
			reservas[k] = [d.reservas[k].coche,i]
	ocupado += d.reservas.size()
	if i in [1,5,10,30,60,120,3600,21600,86400,segundos] or i%1800==0 or acumulada==10:
		var progreso := 0
		for u in t.flota:
			progreso += int(u.recorrido-inicial[u.id][3]>=1.)
		print("T ",i," progreso ",progreso," parados ",quietos," urbanos ",d.urbanos.size()," media ",velocidad/t.flota.size()," m ",total," retornos ",d.completos," ciclos ",d.ciclos," espera ",maximo," contactos ",contactos," saltos ",saltos," MiB ",OS.get_static_memory_usage()/1048576.)
		if i==120 or i==segundos or acumulada==10:
			print("ZONAS ",d.ocupantes," accesos ",d.reservas.keys())
			for v in d.urbanos.values():
				if v.detenido:
					continue
				var u = t.flota[v.coche]
				print("U ",v.coche," ",v.punto," ",u.motivo," -> ",u.bloqueador," t ",v.indice,"/",v.tramos.size()," giro ",v.tramos[v.siguiente_giro()].g.id," r ",v.retenido,v.reservado," zona ",v.zona," margen ",v.distancia-v.fin_zona," trasera ",v.distancia-v.tramos[0].hasta-v.largo*.5)
			for u in t.flota:
				if u.espera>=15. or u.estado=="sin ruta":
					print("ESPERA ",u.id," ",u.motivo," -> ",u.bloqueador," ",u.espera," s")

func probar(duracion: int) -> bool:
	if inicial.is_empty():
		return false
	segundos = duracion
	var d = t.desvio
	var antes: int = d.completos
	var inicio := Time.get_ticks_msec()
	print("RED ",d.ciudad.red.cruces.size()," cruces, ",d.ciudad.red.carriles.size()," carriles")
	comprobar()
	for i in duracion:
		for paso in 30:
			t.avanzar(1./30.)
			comprobar()
		muestra(i+1)
		if acumulada>=120:
			break
	var ok: bool = t.flota.size()==inicial.size() and d.ciudad.red.errores.is_empty() and t.minima>0 and not sin_ruta and not infracciones
	var progreso := 0
	for u in t.flota:
		ok = ok and inicial[u.id].slice(0,3)==[u.id,u.tipo,u.sentido]
		progreso += int(u.recorrido-inicial[u.id][3]>=1.)
	for n in cuentas.values():
		esperas.append(n)
	for k in reservas:
		duraciones.append(duracion+1-reservas[k][1])
	esperas.sort()
	var media := 0.
	for e in esperas:
		media += e/maxi(1,esperas.size())
	var reserva := 0.
	for e in duraciones:
		reserva += e/maxi(1,duraciones.size())
	var mediana := esperas[esperas.size()/2] if esperas.size() else 0.
	var p95 := esperas[int(esperas.size()*.95)] if esperas.size() else 0.
	var s := (cuadros-1)/30.
	print("FILAS longitud_media ",float(parados)/maxi(1,filas)," longitud_max ",fila_max," parada_max_s ",mayor_parada," conector_veh_s ",ocupacion_s," permisos_comprometidos_s ",comprometidas_s)
	print("FINAL s ",s," flota ",inicial.size()," progreso ",progreso," sin_ruta ",sin_ruta," retornos ",d.completos-antes," por_min ",(d.completos-antes)*60./s," media ",media," mediana ",mediana," p95 ",p95," max ",maximo," cola_max ",max_quietos," cola_media ",parados/s," %parado ",parados*100./s/inicial.size()," permisos_s ",ocupado," duracion ",reserva," ciclo_max_s ",ciclo_max," ciclos ",d.bloqueos," recuperaciones ",d.recuperaciones," sin_avance ",max_cola," contactos ",contactos," entre_pasos ",entre_pasos," roces ",roces," saltos ",saltos," sentido ",infracciones," real_ms ",Time.get_ticks_msec()-inicio)
	return ok and contactos==0 and saltos==0 and max_cola<15 and ciclo_max<15 and maximo<120. and mayor_parada<120 and (duracion<120 or (progreso==inicial.size() and d.completos>antes))
