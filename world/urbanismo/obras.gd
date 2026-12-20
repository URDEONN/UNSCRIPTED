extends RefCounted
## Contribuciones dispersas por vértice. Se recalculan desde la altura original.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
var ciudad: Ciudad
var terreno: Node3D
var bosque: Node3D
var original: PackedFloat32Array
var capas := {}
var regiones := {}

func _init(c: Ciudad,t: Node3D,b: Node3D) -> void:
	ciudad = c
	terreno = t
	bosque = b
	original = c.mapa.altitudes.duplicate()
	c.cambio.connect(aplicar)

func aplicar(o: Dictionary,alta: bool) -> void:
	if o.clase=="solar":
		return
	var via: bool = o.clase=="via"
	var caja: Rect2 = o.caja if via else Rect2(o.p,Vector2.ZERO).grow(o.tam.length()*.5+15)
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
						var q := c.sample_baked(s+i)
						capa.x += ciudad.mapa._muestra(original,q.x,q.y)*.2
					capa.y = (1.-smoothstep(3.6,7.,d))*smoothstep(3.,8.,ciudad.mapa.distancias[k])
					capa.z = d
					capa.w = 1 if o.tipo=="Calle" else 0
				else:
					var d := ciudad.distancia(o,p)
					var acceso := p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.acceso,o.frente))<1.65
					if o.garaje and p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.entrada,o.salida))<2.45:
						acceso = true
					if d>3 and not acceso:
						continue
					capa = Vector4(o.cota,(1.-smoothstep(1.4,3.,d))*smoothstep(3.5,5.,ciudad.mapa.distancias[k]),8,-1 if d<2.7 or acceso else -2)
				if not capas.has(k):
					capas[k] = {}
				capas[k][o.id] = capa
			elif capas.has(k) and capas[k].has(o.id):
				capas[k].erase(o.id)
			else:
				continue
			_combinar(k)
			for dz in [-1,1]:
				for dx in [-1,1]:
					var r := Vector2i(clampi(x+dx,-256,255),clampi(z+dz,-256,255))
					terreno.pendientes[Vector2i(floori(r.x/64.)*64,floori(r.y/64.)*64)] = true
					regiones[Vector2i(floori(r.x/32.)*32,floori(r.y/32.)*32)] = true

func _combinar(k: int) -> void:
	var h := original[k]
	var peso := 0.
	var suma := 0.
	var perfil := Vector2(8,0)
	bosque.exclusion.erase(k)
	for capa: Vector4 in capas[k].values():
		peso += capa.y
		suma += capa.x*capa.y
		if capa.z<perfil.x:
			perfil = Vector2(capa.z,capa.w)
		if capa.z<5.7 or capa.w==-1:
			bosque.exclusion[k] = true
	if peso>0:
		h = lerpf(h,suma/peso,minf(1,peso))
	ciudad.mapa.altitudes[k] = h
	if perfil.x<8:
		terreno.urbana[k] = perfil
	else:
		terreno.urbana.erase(k)
	if capas[k].is_empty():
		capas.erase(k)

func refrescar() -> void:
	terreno.refrescar(ciudad.mapa)
	for pos: Vector2i in regiones:
		bosque.restaurar_region(pos)
	regiones.clear()
