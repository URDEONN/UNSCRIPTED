extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
var fallos := 0

func exigir(ok: bool,nombre: String) -> void:
	if not ok:
		fallos += 1
		push_error(nombre)

func _initialize() -> void:
	var m := Ciudad.Mapa.new(37127)
	var c := Ciudad.new(m)
	for i in 10:
		var a := Vector2(0,3+i*10)
		exigir(c.confirmar(c.trazar(a,a+Vector2(0,10))),"intervalo "+str(i))
	var entrada := c.red.rural(Vector2i(0,3),true,1)
	var rutas := c.red.caminos(entrada,0,1)
	exigir(not rutas.is_empty() and rutas[0].size()==22,"diez intervalos en cada sentido")
	exigir(c.red.caminos(entrada,5,1).is_empty(),"camión incompatible")
	exigir(c.red.caminos("ausente",0,1).is_empty(),"destino inaccesible")
	var t := Transito.new(m)
	t.desvio = Transito.Desvio.new(c)
	var d := t.desvio
	var v := d.nuevo(0,rutas[0])
	d.urbanos[0] = v
	v.distancia = 22.
	v.actualizar()
	t.flota[0].velocidad = 0.
	var p := v.punto
	exigir(d.ocupada(3),"detenido sobre el tramo")
	c.demoler(3)
	exigir(c.vias.has(3) and c.revision==10,"bloqueo directo")
	c.demoler(9)
	exigir(not c.vias.has(9) and d.recalculos==1 and d.urbanos[0].punto.distance_to(p)<.1,"demolición futura y recálculo")
	c.revertir()
	exigir(c.vias.has(9) and not d.urbanos[0].detenido,"restaurar destino")
	c.demoler(10)
	c.revertir()
	v = d.urbanos[0]
	v.distancia = 96.
	v.actualizar()
	exigir(d.ocupada(10),"vehículo girando")
	c.revertir(true)
	exigir(c.vias.has(10) and c.futuros.size()==1,"rehacer demolición bloqueada")
	probar_barrio(m)
	if not fallos:
		print("PRUEBA_SEGURIDAD_OK")
	quit(int(fallos>0))

func probar_barrio(m: RefCounted) -> void:
	var c := Ciudad.new(m)
	Barrio.integrar(c)
	var t := Transito.new(m)
	t.desvio = Transito.Desvio.new(c)
	var d := t.desvio
	var menor := INF
	var espera := 0.
	var eventos := 0
	var solapes := 0
	var sentidos := {}
	var utilizados := {}
	var anteriores := {}
	var salto := 0.
	for paso in 6000:
		t.avanzar(.1)
		var posiciones := []
		for u in t.flota:
			var pos: Vector3 = t.pose(u).origin
			posiciones.append(Vector2(pos.x,pos.z))
		for v in d.urbanos.values():
			sentidos[t.flota[v.coche].sentido] = true
			utilizados[v.tramos[v.indice].via] = true
			espera = maxf(espera,v.espera)
			if anteriores.has(v.coche):
				salto = maxf(salto,v.punto.distance_to(anteriores[v.coche]))
			for u in t.flota:
				if u.id==v.coche:
					continue
				var dist: float = v.punto.distance_to(posiciones[u.id])
				if dist<9. and (not d.urbanos.has(u.id) or u.id>v.coche):
					var dir := Vector2(u.orientacion.x,u.orientacion.z).normalized()
					var delta: Vector2 = posiciones[u.id]-v.punto
					var libre := false
					for eje: Vector2 in [dir,dir.orthogonal(),v.direccion,v.direccion.orthogonal()]:
						var borde: float = absf(eje.dot(dir))*Transito.LARGOS[u.tipo]*.5+absf(eje.dot(v.direccion))*v.largo*.5
						borde += .9*(absf(eje.cross(dir))+absf(eje.cross(v.direccion)))
						if absf(delta.dot(eje))>borde:
							libre = true
							break
					if not libre:
						if solapes<6:
							print("TRAFICO contacto ",paso," ",v.coche," ",u.id," ",v.punto," ",posiciones[u.id]," ",u.estado)
						solapes += 1
				if dist<menor:
					menor = dist
					if menor<2.5 and eventos<6:
						print("TRAFICO proximidad ",paso," ",v.coche," ",u.id," ",v.punto," ",posiciones[u.id]," ",u.estado)
						eventos += 1
		anteriores.clear()
		for v in d.urbanos.values():
			anteriores[v.coche] = v.punto
	print("TRAFICO 02B sentidos ",sentidos," vias ",utilizados.keys()," espera ",espera," separación centros ",menor," salto ",salto," completos ",d.completos," solapes ",solapes)
	exigir(espera<30 and solapes==0 and menor>=2.5 and salto<2.2,"separación y avance en el barrio")
	exigir(d.completos>0 and sentidos.size()==2 and utilizados.has(10),"tierra, retorno y dos sentidos")
