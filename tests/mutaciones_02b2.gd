extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Trafico = preload("res://simulation/vehicles/transito.gd")
const Auditor = preload("res://tests/auditor_02b2.gd")
var c: Ciudad
var t: Trafico
var a: Auditor
var fallos := 0
var acciones := 0
var en_union := 0
var rechazos := 0

func exigir(ok: bool,etiqueta: String) -> void:
	if not ok:
		if fallos<10:
			push_error(etiqueta+" en operación "+str(acciones))
		fallos += 1

func validar(anterior: int,cierre := false) -> void:
	var d := t.desvio
	acciones += 1
	exigir(cierre or c.revision==anterior+1,"revisión")
	exigir(c.red.errores.is_empty() and d.revision==c.red.revision,"red")
	for id: String in c.red.carriles:
		var carril: Dictionary = c.red.carriles[id]
		exigir(c.vias.has(carril.via) and carril.largo>.01,"carril huérfano")
	for v in d.urbanos.values():
		exigir(not v.detenido and v.vigente(c.red) and v.revision==d.revision,"ruta perdida #"+str(v.coche))
		exigir(v.punto.is_finite() and v.direccion.is_normalized(),"pose")
	for v in d.reservas.values():
		exigir(d.urbanos.get(v.coche)==v and not v.detenido,"permiso obsoleto")
	for i in t.flota.size():
		exigir(t.flota[i].id==i and t.flota[i].recorrido>=0,"identidad")
	exigir(t.flota.size()==56,"flota")
	a.comprobar()
	for i in 6:
		t.avanzar(Trafico.PASO)
		a.comprobar()

func cambio(o: Dictionary) -> void:
	var rev := c.revision
	exigir(c.confirmar(o),"propuesta "+o.error)
	validar(rev)

func historia(rehacer := false) -> void:
	var rev := c.revision
	c.revertir(rehacer)
	validar(rev)

func cruce_ocupado() -> void:
	var mapa := Ciudad.Mapa.new(37127)
	c = Ciudad.new(mapa)
	t = Trafico.new(mapa)
	t.desvio = Trafico.Desvio.new(c)
	a = Auditor.new(t)
	var centro := Vector2(0,55)
	var salida := Vector2(0,111)
	cambio(c.trazar(Vector2(0,3),centro))
	cambio(c.trazar(Vector2(-64,55),Vector2(60,55)))
	cambio(c.trazar(Vector2(-64,55),c.vias[0].curva.get_closest_point(Vector2(-64,3))))
	var protegido := false
	for i in 5400:
		t.avanzar(Trafico.PASO)
		a.comprobar()
		var cerca := 0
		var maniobra := false
		for v in t.desvio.urbanos.values():
			var metros: float = v.punto.distance_to(centro)
			cerca += int(metros<15.)
			if metros<5. and not v.tramos[v.indice].g.is_empty():
				maniobra = true
		if not protegido and cerca>=2 and maniobra:
			var via := c.trazar(centro,salida)
			var rev := c.revision
			exigir(not c.confirmar(via) and c.revision==rev and "maniobrando" in via.error,"modificación incompatible")
			print("CRUCE protegido con ",cerca," vehículos ",via.error)
			protegido = true
			rechazos += 1
		elif protegido and cerca==0:
			cambio(c.trazar(centro,salida))
			exigir(a.saltos==0 and a.contactos==0 and Auditor.new(t).probar(60),"avance tras completar el cruce")
			return
	exigir(false,"no se comprobó la secuencia de protección y despeje")

func _initialize() -> void:
	var mapa := Ciudad.Mapa.new(37127)
	c = Ciudad.new(mapa)
	t = Trafico.new(mapa)
	t.desvio = Trafico.Desvio.new(c)
	a = Auditor.new(t)
	cambio(c.trazar(Vector2(0,3),Vector2(0,90)))
	var d := t.desvio
	for i in 1800:
		t.avanzar(Trafico.PASO)
		a.comprobar()
		if not d.urbanos.is_empty():
			var v = d.urbanos.values()[0]
			if v.punto.y>34. and v.punto.y<60.:
				var union := Vector2(0,v.punto.y)
				var previa: Vector2 = v.punto
				var rev := c.revision
				var propuesta := c.trazar(union,union+Vector2(42,0))
				exigir(propuesta.error.is_empty(),"unión sobre vehículo "+propuesta.error)
				if c.confirmar(propuesta):
					en_union += 1
					exigir(previa.distance_to(d.urbanos[v.coche].punto)<.16,"salto al dividir")
					validar(rev)
				else:
					exigir(c.revision==rev and not propuesta.error.is_empty(),"rechazo seguro")
					rechazos += 1
				break
	exigir(en_union+rechazos>0,"vehículo en el empalme")
	# Extensión, curva y división en una conexión futura del itinerario.
	cambio(c.trazar(Vector2(0,90),Vector2(0,124)))
	cambio(c.trazar(Vector2(0,124),Vector2(50,101),"Calle",Vector2(40,124)))
	var curva: Curve2D = c.vias[c.siguiente-1].curva
	var p := curva.sample_baked(curva.get_baked_length()*.5)
	cambio(c.trazar(p,p+Vector2(0,-36)))
	for vuelta in 10:
		var id := c.siguiente
		var origen := Vector2(70+vuelta,-176+vuelta*2)
		var final := origen+Vector2(56-vuelta,1-vuelta)
		var control_curva := origen+Vector2(28,-8+vuelta)
		cambio(c.trazar(origen,final,"Calle",control_curva))
		cambio(c.convertir(id,"Calle","unica"))
		cambio(c.convertir(id,"Calle","par",true))
		cambio(c.convertir(id,"Ruta","doble"))
		d.cerrar(id,true)
		exigir(d.cierres.has(id),"cierre")
		validar(c.revision,true)
		d.cerrar(id,false)
		exigir(not d.cierres.has(id),"reabrir")
		validar(c.revision,true)
		historia()
		historia(true)
		var rev := c.revision
		c.demoler(id)
		validar(rev)
		historia()
		historia(true)
	var control := Auditor.new(t)
	exigir(control.probar(120),"circulación posterior")
	exigir(a.contactos==0 and a.saltos==0 and acciones>=100,"seguridad")
	cruce_ocupado()
	print("FINAL mutaciones ",acciones," unión ",en_union," protegidas ",rechazos," contactos ",a.contactos," saltos ",a.saltos," fallos ",fallos)
	if not fallos:
		print("MUTACIONES_02B2_OK")
	quit(int(fallos>0))
