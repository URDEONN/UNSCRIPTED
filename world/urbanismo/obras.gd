extends RefCounted
## Contribuciones dispersas por vértice. Se recalculan desde la altura original.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
var ciudad: Ciudad
var terreno: Node3D
var bosque: Node3D
var original: PackedFloat32Array
var capas := {}
var regiones := {}
var tiempos := {"nivelacion_us":0,"via_us":0,"regiones_us":0}
var marcas := {}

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
				var capa := Vector4.ZERO # altura, peso, distancia, perfil
				if via:
					var c: Curve2D = o.curva
					var s := c.get_closest_offset(p)
					var d := p.distance_to(c.sample_baked(s))
					if d>7:
						continue
					for i in [-4,-2,0,2,4]:
						var q := c.sample_baked(s+i*float(ciudad.PERFILES[o.tipo][2])*.5)
						capa.x += ciudad.mapa._muestra(original,q.x,q.y)*.2
					capa.y = (1.-smoothstep(3.6,7.,d))*smoothstep(3.,8.,ciudad.mapa.distancias[k])
					capa.z = d
					capa.w = 1 if o.tipo=="Calle" else (-3 if o.tipo=="Tierra" else 0)
					if o.tipo=="Ruta" and s>4 and s<o.largo-4 and d<2:
						var tangente := c.sample_baked(s+.5)-c.sample_baked(s-.5)
						if not marcas.has(k):
							marcas[k] = {}
						marcas[k][o.id] = Vector2(d*signf(tangente.cross(p-c.sample_baked(s))),cos(s*TAU/6.2))
				else:
					var d := ciudad.distancia(o,p)
					var acceso: bool = o.via>=0 and p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.acceso,o.frente))<1.65
					if o.via>=0 and o.garaje and p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.entrada,o.salida))<2.45:
						acceso = true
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
				if marcas.has(k):
					marcas[k].erase(o.id)
					if marcas[k].is_empty():
						marcas.erase(k)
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
	var calzadas := 0
	var apoyo := INF
	bosque.exclusion.erase(k)
	for capa: Vector4 in capas[k].values():
		if capa.z<5:
			calzadas += 1
		if capa.w==-1 and capa.y>.999:
			apoyo = capa.x
		peso += capa.y
		suma += capa.x*capa.y
		if capa.w==1:
			# Unión suave de calzadas. El contorno exterior genera el bordillo común.
			var radio := 1.65
			var mezcla := maxf(0,radio-absf(perfil.x-capa.z))
			perfil.x = minf(perfil.x,capa.z)-mezcla*mezcla/(4*radio)
		elif capa.w==-3:
			perfil.y = minf(perfil.y,capa.z)
		elif capa.w==0:
			ruta = minf(ruta,capa.z)
		if capa.z<5.7 or capa.w==-1:
			bosque.exclusion[k] = true
	if peso>0:
		h = lerpf(h,suma/peso,minf(1,peso))
	terreno.pintura.erase(k)
	if calzadas==1 and marcas.has(k) and ciudad.mapa.distancias[k]>5:
		terreno.pintura[k] = marcas[k].values()[0]
	ciudad.mapa.altitudes[k] = apoyo if is_finite(apoyo) else h
	if ruta<8:
		terreno.rutas[k] = ruta
	else:
		terreno.rutas.erase(k)
	if perfil.x<8 or perfil.y<8 or ruta<8:
		terreno.urbana[k] = perfil
	else:
		terreno.urbana.erase(k)
	if capas[k].is_empty():
		capas.erase(k)

func refrescar() -> void:
	var inicio := Time.get_ticks_usec()
	terreno.refrescar(ciudad.mapa)
	for pos: Vector2i in regiones:
		bosque.restaurar_region(pos)
	regiones.clear()
	tiempos.regiones_us += Time.get_ticks_usec()-inicio
