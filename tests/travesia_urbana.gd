extends SceneTree

const Mapa = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Datos = preload("res://simulation/vehicles/transito.gd")

func _initialize() -> void:
	var m := Mapa.new(37127,Mapa.TRAVESIA)
	var c := Ciudad.new(m)
	var densidad := 32. if "densidad" in OS.get_cmdline_user_args() else -1.
	var t := Datos.new(m,28,64.,Datos.CANTIDAD_TIPOS,densidad)
	var prevista := roundi(m.longitud*.032)*2 if densidad>0. else 56
	t.desvio = Datos.Desvio.new(c)
	var eje: Curve2D = c.vias[0].curva
	var medio := eje.get_baked_length()*.5
	var a := eje.sample_baked(medio-52.)
	var b := eje.sample_baked(medio-3.)
	var lado := (b-a).normalized().orthogonal()*30.
	for par in [[a,a+lado],[a+lado,b+lado],[b+lado,b]]:
		var via := c.trazar(par[0],par[1])
		if via.error or not c.confirmar(via):
			push_error(str(par," ",a," ",b," ",via.error))
			quit(1)
			return
	var sentidos := {}
	var minimo := INF
	var maximo := 0
	for i in 3600:
		t.avanzar(Datos.PASO)
		maximo = maxi(maximo,t.desvio.urbanos.size())
		for id in t.desvio.urbanos:
			sentidos[t.flota[id].sentido] = true
		for u in t.flota:
			if not t.desvio.urbanos.has(u.id):
				minimo = minf(minimo,u.separacion)
	print("Travesía 120 s · flota ",t.flota.size()," accesos ",c.red.accesos.size()," sentidos ",sentidos.keys()," urbanos máx ",maximo," viajes ",t.desvio.viajes," completados ",t.desvio.completos," margen rural ",minimo)
	var ok := c.red.accesos.size()==2 and t.flota.size()==prevista and sentidos.size()==2 and t.desvio.completos>0 and minimo>=0.
	quit(0 if ok else 1)
