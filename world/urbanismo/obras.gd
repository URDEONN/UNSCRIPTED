extends RefCounted
## Contribuciones dispersas por vértice. Se recalculan desde la altura original.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
var ciudad: Ciudad
var terreno: Node3D
var bosque: Node3D
var original: PackedFloat32Array
var capas := {}
var regiones := {}
var tiempos := {"nivelacion_us":0,"via_us":0,"regiones_us":0}
const RADIO_BASE := 3.4 # Coordenada común del borde de calzada en el material.

func _init(c: Ciudad,t: Node3D,b: Node3D) -> void:
	ciudad = c
	terreno = t
	bosque = b
	original = c.mapa.altitudes.duplicate()
	c.cambio.connect(aplicar)
	c.acceso_modificado.connect(reconectar)

func reconectar(o: Dictionary) -> void:
	aplicar(o,false)
	aplicar(o,true)

func aplicar(o: Dictionary,alta: bool) -> void:
	if o.clase=="solar":
		return
	var inicio := Time.get_ticks_usec()
	var via: bool = o.clase=="via"
	var caja: Rect2 = o.caja if via else Rect2(o.p,Vector2.ZERO).grow(o.tam.length()*.5+19)
	for z in range(maxi(-256,floori(caja.position.y)),mini(256,ceili(caja.end.y))+1):
		for x in range(maxi(-256,floori(caja.position.x)),mini(256,ceili(caja.end.x))+1):
			var p := Vector2(x,z)
			var k := (z+256)*513+x+256
			if alta:
				var capa := Vector4.ZERO # altura, peso, distancia al eje, estación o clase de obra
				if via:
					var c: Curve2D = o.curva
					var s := c.get_closest_offset(p)
					var d := p.distance_to(c.sample_baked(s))
					var limite := maxf(7.,o.ancho*.5+2.)
					if d>limite:
						continue
					for i in [-4,-2,0,2,4]:
						var q := c.sample_baked(s+i*float(ciudad.PERFILES[o.tipo][2])*.5)
						capa.x += ciudad.mapa._muestra(original,q.x,q.y)*.2
					capa.y = (1.-smoothstep(o.calzada*.5+.2,limite,d))*smoothstep(3.,8.,ciudad.mapa.distancias[k])
					capa.z = d
					capa.w = s
				else:
					var d := ciudad.distancia(o,p)
					var var_o: int = int(o.get("variante", int(o.id) % 6))
					var acceso: bool = false
					if o.via>=0:
						var puertas_o: Array[Dictionary] = CatEdif.puertas_locales(str(o.tipo), var_o)
						if not puertas_o.is_empty():
							for pt_o: Dictionary in puertas_o:
								var ap_w: Vector2 = CatEdif.local_a_mundo_2d(o, pt_o.pos)
								var fp_w: Vector2 = ciudad.vias[int(o.via)].curva.get_closest_point(ap_w)
								if p.distance_to(Geometry2D.get_closest_point_to_segment(p, ap_w, fp_w)) < 1.35:
									acceso = true
									break
						else:
							acceso = p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.acceso,o.frente))<1.65
					var tiene_g: bool = CatEdif.tiene_garaje(str(o.tipo))
					if o.via>=0 and tiene_g and p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.entrada,o.salida))<2.45:
						acceso = true
					if o.via>=0 and tiene_g and o.clase=="obra":
						for pl: Dictionary in Ciudad.plazas_edificio(o,ciudad.vias):
							if p.distance_to(Geometry2D.get_closest_point_to_segment(p,pl.punto,pl.entrada_calzada))<2.6:
								acceso = true
								break
					if d>5.5 and not acceso:
						continue
					var local: Vector2 = (p-o.p).rotated(-o.giro)
					# Descanso horizontal bajo el porche y transición hacia el jardín.
					var borde := maxf(absf(local.x)-4.,absf(local.y-o.tam.y*.5)-2.4)
					d = minf(d,borde)
					if d>3 and not acceso:
						continue
					var peso := (1.-smoothstep(1.42,3.,d))*smoothstep(3.5,5.,ciudad.mapa.distancias[k])
					capa = Vector4(o.cota,peso,8,-1 if d<2.8 or acceso else -2)
				if not capas.has(k):
					capas[k] = {}
				capas[k][o.id] = capa
			elif capas.has(k) and capas[k].has(o.id):
				capas[k].erase(o.id)
			else:
				continue
			_combinar(k)
			terreno.marcar(x,z)
			for dz in [-1,1]:
				for dx in [-1,1]:
					var r := Vector2i(clampi(x+dx,-256,255),clampi(z+dz,-256,255))
					regiones[Vector2i(floori(r.x/32.)*32,floori(r.y/32.)*32)] = true

	tiempos["via_us" if via else "nivelacion_us"] += Time.get_ticks_usec()-inicio

func _combinar(k: int) -> void:
	var h := original[k]
	var peso := 0.
	var suma := 0.
	var perfil := Vector2(8,8)
	var ruta := 8.
	var berma := 0.
	var vereda := 0.
	var tierra_unica := 0.
	var limite_acera := 8.
	var calzadas := 0
	var apoyo := INF
	var p := Vector2((k%513)-256,floori(k/513.)-256)
	var marca := Vector4.ZERO
	bosque.exclusion.erase(k)
	for id: int in capas[k]:
		var capa: Vector4 = capas[k][id]
		peso += capa.y
		suma += capa.x*capa.y
		if capa.w<0:
			if capa.w==-1:
				bosque.exclusion[k] = true
				if capa.y>.999:
					apoyo = capa.x
			continue
		if not ciudad.vias.has(id):
			continue
		var v: Dictionary = ciudad.vias[id]
		var d: float = capa.z+RADIO_BASE-v.calzada*.5
		if capa.z<v.ancho*.5+.8:
			calzadas += 1
		if capa.z<maxf(v.ancho*.5+.8,v.calzada*.5+2.3):
			bosque.exclusion[k] = true
		if v.tipo=="Calle":
			if d<perfil.x:
				var ac_cfg: Dictionary = v.get("acera_cfg",{})
				vereda = 0.0 if str(ac_cfg.get("lado","ambos"))=="ninguno" else float(v.vereda)
			# Unión suave de calzadas de distinto ancho.
			const RADIO := 1.65
			var mezcla := maxf(0,RADIO-absf(perfil.x-d))
			perfil.x = minf(perfil.x,d)-mezcla*mezcla/(4*RADIO)
		else:
			# La distancia radial al extremo no debe abrir la vereda opuesta.
			# Al salir del intervalo se suma la proyección más allá de la boca.
			var extra := 0.
			if capa.w<.01 or capa.w>v.largo-.01:
				var q: Vector2 = v.curva.sample_baked(capa.w)
				var eje := q.direction_to(v.curva.sample_baked(.5 if capa.w<.01 else v.largo-.5))
				extra = maxf(0.,(q-p).dot(eje))
			limite_acera = minf(limite_acera,d+extra)
			if v.tipo=="Tierra" and d<perfil.y:
				perfil.y = d
				tierra_unica = float(v.carriles==1)
			elif v.tipo=="Ruta" and d<ruta:
				ruta = d
				berma = v.berma
		if calzadas==1 and capa.z<v.ancho*.5+.8 and (v.tipo=="Ruta" or (v.tipo=="Calle" and v.perfil in ["par","unica"])):
			marca = _pintura(v,p,capa.w)
	if peso>0:
		h = lerpf(h,suma/peso,minf(1,peso))
	if calzadas==1 and marca.w>0. and ciudad.mapa.distancias[k]>5.:
		terreno.pintura[k] = marca
	else:
		terreno.pintura.erase(k)
	ciudad.mapa.altitudes[k] = apoyo if is_finite(apoyo) else h
	if perfil.x<8 or perfil.y<8 or ruta<8:
		terreno.urbana[k] = perfil
		terreno.rutas[k] = Vector4(ruta,berma,vereda*smoothstep(3.5,5.55,limite_acera),tierra_unica)
	else:
		terreno.rutas.erase(k)
		terreno.urbana.erase(k)
	if capas[k].is_empty():
		capas.erase(k)

func _pintura(v: Dictionary,p: Vector2,s: float) -> Vector4:
	if s<2.5 or s>v.largo-2.5:
		return Vector4.ZERO
	var c: Curve2D = v.curva
	var avance := c.sample_baked(s-.4).direction_to(c.sample_baked(s+.4))
	var lateral := avance.cross(p-c.sample_baked(s))
	# Coordenada continua a lo largo de la curva. El shader repite cada 32 m.
	var fase: float = (s-v.largo*.5)*(-1 if v.inversa else 1)
	if floori(maxf(0.,v.largo-16.)/32.)%2:
		fase += 16.
	var pista: float = v.laterales[0] if v.perfil in ["par","unica"] else -1.
	return Vector4(lateral,fase,pista,1.)

func refrescar() -> void:
	var inicio := Time.get_ticks_usec()
	terreno.refrescar(ciudad.mapa)
	for pos: Vector2i in regiones:
		bosque.restaurar_region(pos)
	regiones.clear()
	tiempos.regiones_us += Time.get_ticks_usec()-inicio
