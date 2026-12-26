extends RefCounted
## Contrato de datos puros. No se guardan Resources, referencias a nodos ni índices derivados.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const VERSION := 4
const Reloj = preload("res://core/reloj.gd")
const PERFIL := ["perfil","inversa","ancho","calzada","vereda","berma","carriles","sentidos","laterales","kmh","camiones"]
const MOVIL := ["id","tipo","sentido","s","avance","velocidad","deseada","aceleracion","frenando","estado","recorrido","orientacion","margen","separacion"]
const TERRENO := ["id","tipo","p","giro","tam","solar","via","frente","acceso","entrada","salida","minimo","maximo","cota","tiempo","edificio"]
const CAMARA := ["foco","size","objetivo","nivel","angulo","giro","seguimiento"]
const AMBIENTE := ["semilla","densidad","hora","viento","cantidad","kmh","tiempo"]
var error := ""

func extraer(o: Variant,campos: Array) -> Dictionary:
	var r := {}
	for k: String in campos:
		r[k] = o[k]
	return r

func capturar(j: Node,id: String,nombre: String,creado: int) -> Dictionary:
	var c: Ciudad = j.editor.ciudad
	var t: Transito = j.trafico
	var d := t.desvio
	var s := {formato=VERSION,generador=j.mapa.generador,juego="0.2B.4",catalogo=t.catalogo,dimension=512,id=id,nombre=nombre,
		creado=creado,fecha=int(Time.get_unix_time_from_system()*1000),mundo=extraer(j,AMBIENTE),
		camara=extraer(j.camara,CAMARA),pausa=j.anterior_pausa if j.menu.visible else j.pausado,
		solar={segundos=j.reloj.segundos,factor=j.reloj.factor,faros=j.modo_faros},
		talados=c.talados.keys(),reloj=c.reloj,resto=t.resto,duracion=c.duracion,siguiente=c.siguiente,objetos=[],vehiculos=[],
		viajes=d.viajes,completos=d.completos,distancia=d.longitud_recorrida,cierres=d.cierres.keys(),
		reserva_pos=t.reserva_pos.duplicate(),reserva_neg=t.reserva_neg.duplicate(),
		total_reinserciones=t.total_reinserciones,max_espera_reserva=t.max_espera_reserva,
		suma_espera_reserva=t.suma_espera_reserva,
		pasos_desvio=d.pasos,recuperacion=d.guardar_recuperacion(),
		demanda=(d.demanda.exportar() if d.demanda!=null else {}),
		estacionamiento=d.estacionamiento.guardar(),agenda=d.agenda.guardar(),
		transporte=d.transporte.guardar(),
		uso_carriles=d.uso_carriles.duplicate(),
		controles_cruce=_guardar_controles(c),
		senales=_guardar_senales(c),
		mobiliario=_guardar_mobiliario(c),siguiente_extra=c.siguiente_extra,
		red_electrica=c.electricidad.duplicate(true),pasos_peatonales=c.pasos_peatonales.duplicate(true),
		pavimentos_trazos=c.pavimentos_trazos.duplicate(true),
		pavimentos=_guardar_pavimentos(c),
		pavimentos_paso=Ciudad.PASO_PAVIMENTO}
	s.mundo.hora = j.hora_guardada
	# En la travesía la flota por sentido la fija la densidad, no el ajuste
	# "por carril" del laboratorio; se guarda el valor real de la flota.
	s.mundo.cantidad = t.flota.size()/2
	if j.mapa.lineal:
		s.mundo.densidad_transito = j.densidad_transito
	for o: Dictionary in c.objetos.values():
		if o.clase=="via":
			var vo := {id=o.id,tipo=o.tipo,a=o.curva.get_point_position(0),b=o.curva.get_point_position(1),
				control=o.control if o.control.is_finite() else null,pendiente=o.pendiente,media=o.media,vial=extraer(o,PERFIL)}
			if o.has("acera_cfg"):
				vo.acera_cfg = o.acera_cfg.duplicate()
			s.objetos.append(vo)
		else:
			var lo := extraer(o,TERRENO)
			if o.has("variante"):
				lo.variante = int(o.variante)
			if o.has("zona"):
				lo.zona = str(o.zona)
			s.objetos.append(lo)
	for u in t.flota:
		var v := extraer(u,MOVIL)
		v.variante = u.variante
		if u.en_reserva:
			v.en_reserva = true
			v.espera_reserva = u.espera_reserva
		if u.espera>0.:
			v.espera = u.espera
		if d.urbanos.has(u.id):
			var viaje: RefCounted = d.urbanos[u.id]
			if viaje.detenido:
				v.aislado = {p=viaje.punto,dir=viaje.direccion,carril=viaje.tramos[0].id}
			else:
				v.urbano = extraer(viaje,["ids","distancia","espera"])
				if viaje.solicitud_id>=0 or viaje.fase_est!="" or not viaje.hitos.is_empty():
					v.urbano.solicitud_id = viaje.solicitud_id
					v.urbano.ambito = viaje.ambito
					v.urbano.motivo = viaje.motivo
					v.urbano.linea = viaje.linea
					v.urbano.hitos = viaje.hitos.duplicate(true)
					v.urbano.hitos_cumplidos = viaje.hitos_cumplidos
					if viaje.fase_est!="":
						v.urbano.fase_est = viaje.fase_est
						v.urbano.permanencia = viaje.permanencia
						v.urbano.plaza_edificio = viaje.plaza_edificio
						v.urbano.plaza_idx = viaje.plaza_idx
						v.urbano.estancia_restante = viaje.estancia_restante
						v.urbano.punto_est = viaje.punto_est
						v.urbano.dir_est = viaje.dir_est
						v.urbano.dist_reincorporacion = viaje.dist_reincorporacion
						v.urbano.dist_est = viaje.dist_est
						v.urbano.id_plaza = viaje.id_plaza
						v.urbano.plaza_datos = viaje.plaza_datos.duplicate(true)
						v.urbano.cambio_marcha = viaje.cambio_marcha
						v.urbano.curva_est = []
						for k in viaje.curva_est.point_count:
							v.urbano.curva_est.append([viaje.curva_est.get_point_position(k),viaje.curva_est.get_point_in(k),viaje.curva_est.get_point_out(k)])
		s.vehiculos.append(v)
	return s.duplicate(true)

func numero(n: Variant,a: float,b: float) -> bool:
	return (n is int or n is float) and is_finite(n) and n>=a and n<=b

func entero(n: Variant,a: int,b: int) -> bool:
	return n is int and n>=a and n<=b

func punto(p: Variant) -> bool:
	return p is Vector2 and p.is_finite() and absf(p.x)<=512 and absf(p.y)<=512

func cabecera(s: Dictionary) -> bool:
	error = "Formato o generador incompatible"
	var antigua: bool = s.get("formato")==1 and s.get("juego")=="0.2B"
	var anterior: bool = s.get("formato")==2 and s.get("juego")=="0.2B.1"
	var v3: bool = s.get("formato")==3 and s.get("juego") in ["0.2B.2","0.2B.3"]
	var actual: bool = s.get("formato")==VERSION and s.get("juego") in ["0.2B.2","0.2B.3","0.2B.4"]
	if not (antigua or anterior or v3 or actual) or s.get("dimension")!=512:
		return false
	if not (entero(s.get("generador"),1,Ciudad.Mapa.TRAVESIA if (v3 or actual) else (Ciudad.Mapa.ACTUAL if anterior else Ciudad.Mapa.HISTORICO)) and entero(s.get("catalogo",Transito.CANTIDAD_LEGACY),Transito.CANTIDAD_LEGACY,Transito.CANTIDAD_TIPOS)):
		return false
	error = "Metadatos incompletos"
	if not (s.get("id") is String and s.id.length()==32 and s.id.is_valid_hex_number() and s.get("nombre") is String and s.nombre.length()>=1 and s.nombre.length()<=64):
		return false
	if not (s.get("creado") is int and s.get("fecha") is int and s.get("pausa") is bool and s.get("objetos") is Array and s.objetos.size()<=8192 and s.get("vehiculos") is Array):
		return false
	if not (s.get("mundo") is Dictionary and s.mundo.has_all(AMBIENTE) and s.get("camara") is Dictionary and s.camara.has_all(CAMARA)):
		return false
	var m: Dictionary = s.mundo
	var a: Dictionary = s.camara
	error = "Parámetros del mundo fuera de rango"
	if not numero(m.get("densidad_transito",32.),4.,200.):
		return false
	if not (entero(m.semilla,1,2147483647) and entero(m.cantidad,0,512 if s.generador==Ciudad.Mapa.TRAVESIA else 64) and s.vehiculos.size()==m.cantidad*2 and numero(m.kmh,10,95) and numero(m.tiempo,0,1e12) and numero(m.viento,0,2) and entero(m.hora,0,3)):
		return false
	if not (m.densidad is Vector3 and m.densidad.is_finite() and m.densidad==m.densidad.clamp(Vector3.ZERO,Vector3.ONE*2)):
		return false
	if not (a.foco is Vector3 and a.foco.is_finite() and numero(a.size,4,130) and numero(a.objetivo,4,130) and numero(a.angulo,10,85) and numero(a.giro,-1e10,1e10) and entero(a.nivel,0,3) and entero(a.seguimiento,-1,s.vehiculos.size()-1)):
		return false
	if not (numero(s.get("duracion"),.1,1e5) and numero(s.get("reloj"),-1e-6,.034) and numero(s.get("resto"),-1e-6,.034) and entero(s.get("siguiente"),1,2147483647) and s.get("cierres") is Array):
		return false
	if not (entero(s.get("viajes"),0,2147483647) and entero(s.get("completos"),0,s.viajes) and numero(s.get("distancia"),0,1e15)):
		return false
	error = ""
	return true

func preparar(s: Dictionary) -> Dictionary:
	if not cabecera(s):
		return {}
	var m: Dictionary = s.mundo
	var mapa := Ciudad.Mapa.new(m.semilla,s.generador)
	var c := Ciudad.new(mapa)
	if s.formato>=3:
		error = "Reloj o luces incompatibles"
		if not s.get("solar") is Dictionary or not numero(s.solar.get("segundos"),0,1e13):
			return {}
		if not s.solar.get("factor") is int or s.solar.factor not in Reloj.VELOCIDADES or not entero(s.solar.get("faros"),0,2):
			return {}
		error = "Registro de tala inválido"
		if not s.get("talados") is Array or s.talados.size()>65536:
			return {}
		for p in s.talados:
			if not punto(p) or absf(p.x)>256 or absf(p.y)>256 or c.talados.has(p):
				return {}
			c.talados[p] = true
	c.duracion = s.duracion
	c.reloj = s.reloj
	for o in s.objetos:
		error = "Identificador de construcción inválido o repetido"
		if not (o is Dictionary and entero(o.get("id"),1,s.siguiente-1) and o.get("tipo") is String) or c.objetos.has(o.id):
			return {}
		if Ciudad.PERFILES.has(o.tipo):
			error = "Geometría vial inválida"
			if not (punto(o.get("a")) and punto(o.get("b")) and o.has("control") and (o.control==null or punto(o.control)) and numero(o.get("pendiente"),0,1) and numero(o.get("media"),0,1)):
				return {}
			c.siguiente = o.id
			# La ruta sin bermas de 02B conserva su planta, incluso sin edificios.
			var perfil := "clasica" if o.tipo=="Ruta" else "doble"
			var inversa := false
			if s.formato>=2:
				error = "Perfil vial incompleto o incoherente"
				if not (o.get("vial") is Dictionary and o.vial.has_all(PERFIL) and o.vial.perfil is String and o.vial.inversa is bool):
					return {}
				perfil = o.vial.perfil
				inversa = o.vial.inversa
				var canon := Ciudad.perfil_vial(o.tipo,perfil,inversa)
				if canon.is_empty() or extraer(canon,PERFIL)!=o.vial:
					return {}
			error = "Geometría vial inválida"
			var via := c.trazar(o.a,o.b,o.tipo,Vector2.INF if o.control==null else o.control,true,perfil,inversa)
			if not c.confirmar(via):
				error += " · "+via.error
				return {}
			via.pendiente = o.pendiente
			via.media = o.media
			if o.has("acera_cfg") and o.acera_cfg is Dictionary:
				via.acera_cfg = o.acera_cfg.duplicate()
		else:
			error = "Parcela o construcción inválida"
			if not _lote(c,o):
				return {}
	error = "Enlaces de infraestructura inconsistentes"
	if not c.red.errores.is_empty():
		return {}
	for o: Dictionary in c.objetos.values():
		if o.clase=="via":
			continue
		if o.via!=-1 and not c.vias.has(o.via):
			return {}
		if o.solar and (not c.objetos.has(o.solar) or c.objetos[o.solar].clase!="solar" or c.objetos[o.solar].edificio!=o.id):
			return {}
		if o.edificio and (not c.objetos.has(o.edificio) or c.objetos[o.edificio].clase!="obra" or c.objetos[o.edificio].solar!=o.id):
			return {}
	c.siguiente = s.siguiente
	c.historial.clear()
	c.futuros.clear()
	_cargar_extras(s,c)
	var t: Transito = Transito.crear_para_restaurar(mapa,s.vehiculos,m.kmh,int(s.get("catalogo",Transito.CANTIDAD_LEGACY)))
	t.desvio = Transito.Desvio.new(c)
	t.resto = s.resto
	error = "Flota o itinerario incompatible"
	if t.flota.size()!=s.vehiculos.size() or not _trafico(s,t,c):
		return {}
	error = ""
	return {datos=s,ciudad=c,trafico=t}

func _lote(c: Ciudad,dato: Dictionary) -> bool:
	if not dato.has_all(TERRENO) or not (dato.tipo=="Solar" or Ciudad.MODELOS.has(dato.tipo)):
		return false
	for k: String in ["p","tam","frente","acceso","entrada","salida"]:
		if not punto(dato[k]):
			return false
	if not (numero(dato.giro,-1e6,1e6) and numero(dato.tiempo,0,c.duracion) and numero(dato.minimo,-100,100) and numero(dato.maximo,dato.minimo,100) and numero(dato.cota,dato.minimo,dato.maximo)):
		return false
	if not (entero(dato.solar,0,2147483647) and entero(dato.edificio,0,2147483647) and entero(dato.via,-1,2147483647)):
		return false
	var o := extraer(dato,TERRENO)
	var solar: bool = o.tipo=="Solar"
	if solar and (o.solar or not numero(o.tam.x,4,100) or not numero(o.tam.y,4,100)):
		return false
	if not solar and (o.edificio or o.tam!=Ciudad.MODELOS[o.tipo][1]):
		return false
	o.clase = "solar" if solar else "obra"
	o.variante = int(dato.get("variante",o.id%6))
	o.zona = str(dato.get("zona","Mixto"))
	o.garaje = not solar and o.tipo!="R07" and Ciudad.CatEdif.tiene_garaje(o.tipo)
	o.uso = "Mixto" if solar else Ciudad.CLASES[o.tipo]
	o.superficie = o.tam.x*o.tam.y if solar else Ciudad.AREAS[o.tipo]
	o.pendiente = (o.maximo-o.minimo)/o.tam.length()
	o.etapa = 1
	o.error = ""
	o.pol = PackedVector2Array()
	for signo: Vector2 in [Vector2.ONE,Vector2(-1,1),-Vector2.ONE,Vector2(1,-1)]:
		var p: Vector2 = o.p+(signo*o.tam*.5).rotated(o.giro)
		if maxf(absf(p.x),absf(p.y))>254.01:
			return false
		o.pol.append(p)
	c.objetos[o.id] = o
	c.actualizar(o)
	return true

func _trafico(s: Dictionary,t: Transito,c: Ciudad) -> bool:
	var d := t.desvio
	d.viajes = s.viajes
	d.completos = s.completos
	d.longitud_recorrida = s.distancia
	for id in s.cierres:
		if not id is int or not c.vias.has(id) or id==0:
			return false
		d.cierres[id] = true
	c.red.conectividad()
	for i in t.flota.size():
		var o: Variant = s.vehiculos[i]
		var u := t.flota[i]
		if not (o is Dictionary and o.has_all(MOVIL) and o.id==i and entero(o.tipo,0,Transito.CANTIDAD_TIPOS-1) and o.sentido==u.sentido):
			return false
		if s.get("catalogo",Transito.CANTIDAD_LEGACY)!=Transito.CANTIDAD_TIPOS:
			var cat_legacy: int = int(s.get("catalogo",Transito.CANTIDAD_LEGACY))
			var mitad: int = t.flota.size()/2
			var idx_fila: int = i if i<mitad else i-mitad
			var esperado: int = (idx_fila*5+(0 if u.sentido==1 else 1))%cat_legacy
			if o.tipo!=esperado:
				return false
		if o.has("variante") and not entero(o.variante,0,2147483647):
			return false
		if not (numero(o.s,0,c.mapa.longitud) and numero(o.avance,0,2) and numero(o.velocidad,0,50) and numero(o.deseada,0,50) and numero(o.aceleracion,-2000,2000) and numero(o.recorrido,0,1e15) and numero(o.margen,0,4) and numero(o.separacion,0,2000)):
			return false
		if not (o.frenando is bool and o.estado is String and o.orientacion is Vector3 and o.orientacion.is_finite()):
			return false
		for k: String in MOVIL:
			u[k] = o[k]
		if o.has("variante"):
			u.variante = int(o.variante)
		# Restaurar propiedades físicas reales según el tipo guardado (compatible con formatos 1–3).
		var fis: Dictionary = Transito.Perfiles.propiedades_fisicas(u.tipo)
		u.freno = float(o.freno) if (o.has("freno") and numero(o.freno, 0.5, 20.0)) else float(fis.freno_base)
		u.en_reserva = bool(o.get("en_reserva", false))
		u.espera_reserva = float(o.get("espera_reserva", 0.0)) if numero(o.get("espera_reserva", 0.0), 0.0, 1e12) else 0.0
		if o.has("espera") and numero(o.espera, 0.0, 1e12):
			u.espera = float(o.espera)
		if o.has("aislado"):
			var a: Variant = o.aislado
			if not (a is Dictionary and punto(a.get("p")) and punto(a.get("dir")) and is_equal_approx(a.dir.length(),1.) and a.get("carril") is String and c.red.carriles.has(a.carril)):
				return false
			if c.cerca(a.p).d>4 or o.has("urbano") or u.velocidad!=0:
				return false
			var detenido := d.nuevo(i,[])
			detenido.inmovilizar(a.p,a.dir,c.red.carriles[a.carril])
			d.urbanos[i] = detenido
		if not o.has("urbano"):
			continue
		var r: Variant = o.urbano
		if not (r is Dictionary and r.get("ids") is Array and r.ids.size()>=(3 if s.formato==1 else 2) and r.ids.size()<=c.red.carriles.size()+2 and numero(r.get("espera"),0,1e12)):
			return false
		if s.formato==1:
			if not (r.get("reservado") is bool and r.get("retenido") is bool and r.get("cedentes") is Dictionary):
				return false
			for k in r.cedentes:
				if not entero(k,0,t.flota.size()-1) or not r.cedentes[k] is bool:
					return false
		for k in r.ids.size():
			var id: Variant = r.ids[k]
			if not id is String or not c.red.compatible(id,o.tipo):
				return false
			var carril: Dictionary = c.red.carriles[id]
			if k==r.ids.size()-1 or (k==0 and (s.formato==1 or not carril.via)):
				if carril.via!=0 or carril.signo!=u.sentido:
					return false
			elif not carril.via:
				return false
			if k>0 and not c.red.conectores.has(r.ids[k-1]+">"+id):
				return false
		if r.ids.size()==2 and c.red.carriles[r.ids[0]].via==0:
			return false
		var v := d.nuevo(i,r.ids)
		if not numero(r.get("distancia"),0,v.ruta.get_baked_length()):
			return false
		v.distancia = r.distancia
		v.espera = r.espera
		v.actualizar()
		if r.has("solicitud_id"):
			v.solicitud_id = int(r.get("solicitud_id",-1))
			v.ambito = str(r.get("ambito","paso"))
			v.motivo = str(r.get("motivo",""))
			v.linea = str(r.get("linea",""))
			if r.get("hitos") is Array:
				v.configurar_hitos(r.hitos)
		if r.has("fase_est") and str(r.fase_est)!="":
			v.fase_est = str(r.fase_est)
			v.permanencia = str(r.get("permanencia","temporal"))
			v.plaza_edificio = int(r.get("plaza_edificio",0))
			v.plaza_idx = int(r.get("plaza_idx",-1))
			v.estancia_restante = float(r.get("estancia_restante",0.))
			v.punto_est = r.get("punto_est",Vector2.ZERO)
			v.dir_est = r.get("dir_est",Vector2.RIGHT)
			v.dist_reincorporacion = float(r.get("dist_reincorporacion",v.distancia))
			v.dist_est = float(r.get("dist_est",0.))
			if not r.get("plaza_datos",{}) is Dictionary or not numero(r.get("cambio_marcha",-1.),-1.,128.):
				return false
			v.plaza_datos = r.get("plaza_datos",{}).duplicate(true)
			v.cambio_marcha = r.get("cambio_marcha",-1.)
			var plaza_r := {punto=v.punto_est,dir=v.dir_est}
			if v.fase_est not in ["entrando","estacionado","saliendo"] or not c.objetos.has(v.plaza_edificio) or v.plaza_idx<0:
				return false
			v.id_plaza = str(r.get("id_plaza","%d:%d"%[v.plaza_edificio,v.plaza_idx]))
			if r.has("curva_est"):
				if not r.curva_est is Array or r.curva_est.size()<2 or r.curva_est.size()>128:
					return false
				v.curva_est = Curve2D.new()
				v.curva_est.bake_interval = .2
				for fila: Variant in r.curva_est:
					if not fila is Array or fila.size()!=3 or not punto(fila[0]) or not punto(fila[1]) or not punto(fila[2]):
						return false
					v.curva_est.add_point(fila[0],fila[1],fila[2])
				if not numero(v.dist_est,0.,v.curva_est.get_baked_length()+.001):
					return false
			elif v.fase_est=="entrando":
				v.curva_est = d.estacionamiento.construir_maniobra_entrada(v.ruta.sample_baked(v.distancia),v.direccion if v.direccion.length_squared()>1e-4 else -v.dir_est,plaza_r)
			elif v.fase_est=="saliendo":
				var p_sal := v.ruta.sample_baked(v.dist_reincorporacion)
				var dir_sal := (v.ruta.sample_baked(minf(v.ruta.get_baked_length(),v.dist_reincorporacion+1.))-p_sal).normalized()
				v.curva_est = d.estacionamiento.construir_maniobra_salida(plaza_r,p_sal,dir_sal if dir_sal.length_squared()>1e-4 else -v.dir_est)
			else:
				v.curva_est = d.estacionamiento.construir_maniobra_entrada(v.ruta.sample_baked(v.distancia),-v.dir_est,plaza_r)
		v.actualizar()
		# Sólo la ocupación física obliga a mantener el paso al reconstruir el mundo.
		v.reservado = v.indice==v.tramos.size()-1
		v.retenido = not v.tramos[v.indice].g.is_empty()
		d.urbanos[i] = v
	t.reserva_pos.clear()
	t.reserva_neg.clear()
	for id_r in s.get("reserva_pos", []):
		if not entero(id_r, 0, t.flota.size() - 1):
			return false
		t.reserva_pos.append(int(id_r))
		t.flota[int(id_r)].en_reserva = true
	for id_r in s.get("reserva_neg", []):
		if not entero(id_r, 0, t.flota.size() - 1):
			return false
		t.reserva_neg.append(int(id_r))
		t.flota[int(id_r)].en_reserva = true
	t.total_reinserciones = int(s.get("total_reinserciones", 0))
	t.max_espera_reserva = float(s.get("max_espera_reserva", 0.0))
	t.suma_espera_reserva = float(s.get("suma_espera_reserva", 0.0))
	if s.has("pasos_desvio"):
		if not entero(s.pasos_desvio, 0, 2147483647):
			return false
		d.pasos = int(s.pasos_desvio)
	if s.has("recuperacion"):
		if not (s.recuperacion is Dictionary) or not d.cargar_recuperacion(s.recuperacion):
			return false
	if s.has("demanda") and s.demanda is Dictionary and not s.demanda.is_empty() and d.demanda!=null:
		d.demanda.restaurar(s.demanda)
	if not s.get("transporte",{}) is Dictionary or not d.transporte.cargar(s.get("transporte",{})):
		return false
	if not s.get("agenda",{}) is Dictionary or not d.agenda.cargar(s.get("agenda",{}),t.flota.size()):
		return false
	if s.has("estacionamiento") and s.estacionamiento is Dictionary:
		d.estacionamiento.cargar(s.estacionamiento)
	# Un viaje físico es la fuente de ocupación, también en partidas antiguas
	# que ya habían liberado la plaza al iniciar la reversa.
	d.estacionamiento.ocupadas.clear()
	d.estacionamiento.por_vehiculo.clear()
	d.estacionamiento.fases.clear()
	d._indexar()
	for v: Transito.Desvio.Viaje in d.urbanos.values():
		if v.fase_est=="":
			continue
		if not d.estacionamiento.tomar(v.id_plaza,v.coche,v.fase_est):
			return false
		if v.fase_est!="estacionado":
			d.huellas.reservar(v.coche,v.curva_est,v.reversa,true,v.dist_est,v.cambio_marcha)
	if s.has("uso_carriles") and s.uso_carriles is Dictionary:
		d.uso_carriles = s.uso_carriles.duplicate()
	t.ordenar()
	d.revisar()
	d._arbitrar()
	return true

func _guardar_controles(c: Ciudad) -> Array:
	var r := []
	var ks: Array = c.controles_cruce.keys()
	ks.sort()
	for k: Vector2i in ks:
		var v: Dictionary = c.controles_cruce[k]
		r.append({x=k.x,y=k.y,tipo=str(v.get("tipo","ninguno")),ciclo=float(v.get("ciclo",37.)),fase_offset=float(v.get("fase_offset",0.)),prioritaria_via=int(v.get("prioritaria_via",-1))})
	return r

func _guardar_senales(c: Ciudad) -> Array:
	var r := []
	var ks: Array = c.senales.keys()
	ks.sort()
	for k: int in ks:
		r.append(c.senales[k].duplicate())
	return r

func _guardar_mobiliario(c: Ciudad) -> Array:
	var r := []
	var ks: Array = c.mobiliario.keys()
	ks.sort()
	for k: int in ks:
		r.append(c.mobiliario[k].duplicate())
	return r

func _guardar_pavimentos(c: Ciudad) -> Array:
	var r := []
	var ks: Array = c.pavimentos.keys()
	ks.sort()
	for k: Vector2i in ks:
		r.append([k.x, k.y, str(c.pavimentos[k])])
	return r

func _cargar_extras(s: Dictionary, c: Ciudad) -> void:
	var max_id := 0
	if s.get("controles_cruce") is Array:
		for item: Variant in s.controles_cruce:
			if item is Dictionary:
				var k := Vector2i(int(item.get("x",0)),int(item.get("y",0)))
				c.controles_cruce[k] = {tipo=str(item.get("tipo","ninguno")),ciclo=float(item.get("ciclo",37.)),fase_offset=float(item.get("fase_offset",0.)),prioritaria_via=int(item.get("prioritaria_via",-1))}
	if s.get("senales") is Array:
		for item: Variant in s.senales:
			if item is Dictionary:
				var id_s := int(item.get("id",0))
				c.senales[id_s] = item.duplicate()
				max_id = maxi(max_id,id_s)
	if s.get("mobiliario") is Array:
		for item: Variant in s.mobiliario:
			if item is Dictionary:
				var id_m := int(item.get("id",0))
				c.mobiliario[id_m] = item.duplicate(true)
				max_id = maxi(max_id,id_m)
	c.pavimentos.clear()
	if s.get("pavimentos") is Array:
		var paso_guardado := float(s.get("pavimentos_paso", 2.0))
		var expandir_2m := paso_guardado >= 1.9
		for item: Variant in s.pavimentos:
			if item is Array and item.size() == 3:
				var px := int(item[0])
				var pz := int(item[1])
				var tipo_pv := str(item[2])
				if expandir_2m:
					for dz in 2:
						for dx in 2:
							c.pavimentos[Vector2i(px * 2 + dx, pz * 2 + dz)] = tipo_pv
				else:
					c.pavimentos[Vector2i(px, pz)] = tipo_pv
	c.siguiente_extra = maxi(int(s.get("siguiente_extra",1)),max_id+1)
	if s.get("red_electrica") is Dictionary:
		c.electricidad = s.red_electrica.duplicate(true)
	if s.get("pasos_peatonales") is Dictionary:
		c.pasos_peatonales = s.pasos_peatonales.duplicate(true)
	if s.get("pavimentos_trazos") is Array:
		for trazo: Variant in s.pavimentos_trazos:
			if trazo is Dictionary:
				c.pavimentos_trazos.append(trazo.duplicate(true))
