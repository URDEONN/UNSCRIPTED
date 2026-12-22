extends RefCounted
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

static func repartir(c: Ciudad,id: int,modelos: Array,limite := 24) -> int:
	var v: Dictionary = c.vias[id]
	var total := 0
	for lado: int in [-1,1]:
		var s := 13. if lado<0 else 19.
		while s<v.largo-6 and total<limite:
			var punto: Vector2 = v.curva.sample_baked(s)
			var tangente: Vector2 = (v.curva.sample_baked(s+1)-punto).normalized()
			var pos := punto+tangente.orthogonal()*12*lado
			var tipo: String = modelos[total%modelos.size()]
			var ancho := 20. if tipo=="Solar" else float(c.MODELOS[tipo][1].x)+3
			var solar := c.proponer("Solar",pos,0,true,Vector2(ancho,19))
			if solar.via!=id or solar.error or (tipo!="Solar" and c.proponer(tipo,solar.p,solar.giro,false).error):
				s += 4
				continue
			if not c.confirmar(solar):
				s += 4
				continue
			if tipo!="Solar":
				var casa := c.proponer(tipo,solar.p,0)
				if not c.confirmar(casa):
					# Si la geometría no admite esta clase, se conserva un solar vacante.
					s += 5
					continue
			total += 1
			s += ancho+1
	return total

static func ocupar(c: Ciudad,id: int,modelos: Array) -> int:
	var total := 0
	for solar: Dictionary in c.objetos.values():
		if solar.clase!="solar" or solar.via!=id or solar.edificio:
			continue
		for i in modelos.size():
			var o := c.proponer(modelos[(total+i)%modelos.size()],solar.p,0.)
			if c.confirmar(o):
				total += 1
				break
	return total

static func calles(c: Ciudad) -> void:
	for v: Array in [
		[Vector2(0,3),Vector2(4,118),Vector2.INF],
		[Vector2(-94,55),Vector2(111,55),Vector2.INF],
		[Vector2(-94,55),Vector2(-51,111),Vector2(-109,109)],
		[Vector2(74,55),Vector2(101,0),Vector2(77,15)]]:
		var o := c.trazar(v[0],v[1],"Calle",v[2])
		if not c.confirmar(o):
			push_error(o.error)

static func poblar(c: Ciudad) -> void:
	var casas := ["R01","R02","R03","R04"]
	repartir(c,2,["C01","P01"]+casas+casas,10)
	repartir(c,1,casas,5)
	repartir(c,3,casas,3)
	var creados := repartir(c,4,["P02","Solar","Solar"],3)
	if creados<3:
		repartir(c,1,["Solar"],3-creados)
	var i := 0
	for o: Dictionary in c.objetos.values():
		if o.clase=="obra":
			i += 1
			o.tiempo = c.duracion if i%7 else c.duracion*.55
			c.actualizar(o)

static func integrar(c: Ciudad) -> void:
	calles(c)
	var acceso: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-68,7))
	var oeste: Vector2 = c.vias[1].curva.get_closest_point(Vector2(4,100))
	for par: Array in [
		[Vector2(-68,55),acceso,"Calle"],
		[Vector2(42,55),Vector2(42,72),"Calle"],
		[Vector2(42,79.2),Vector2(42,100),"Calle"],
		[Vector2(42,72),Vector2(42,79.2),"Calle"],
		[Vector2(42,100),oeste,"Calle"],
		[Vector2(-38,55),Vector2(-38,103),"Tierra"],
		[Vector2(111,55),Vector2(137,31),"Ruta"],
		[Vector2(111,55),Vector2(139,76),"Calle"]]:
		var v := c.trazar(par[0],par[1],par[2])
		if not c.confirmar(v):
			push_error("Barrio 02B %s · %s"%[par,v.error])
	poblar(c)

## El barrio de referencia queda al sur. Al norte, dos accesos rurales
## garantizan un retorno en ambos sentidos sin girar sobre una vía única.
static func expandir(c: Ciudad) -> void:
	integrar(c)
	var acceso: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-120,-3))
	var salida: Vector2 = c.vias[0].curva.get_closest_point(Vector2(19,-55))
	var oeste := Vector2(-120,-55)
	var norte := Vector2(-120,-110)
	var este := Vector2(-30,-110)
	var sur := Vector2(-30,-55)
	for tramo: Array in [
		[acceso,oeste,"Ruta","doble",false],
		[oeste,norte,"Calle","unica",false],
		[norte,este,"Calle","par",false],
		[este,sur,"Ruta","par",false],
		[oeste,sur,"Calle","unica",true],
		[sur,salida,"Ruta","doble",false],
		[Vector2(-89.8,-55),Vector2(-89.8,-110),"Tierra","doble",false],
		[Vector2(-83,-55),Vector2(-83,-110),"Tierra","par",false],
		[Vector2(-76.2,-55),Vector2(-76.2,-110),"Tierra","doble",false],
		[Vector2(-120,-82),Vector2(-152,-88),"Tierra","unica",false]]:
		var v := c.trazar(tramo[0],tramo[1],tramo[2],Vector2.INF,false,tramo[3],tramo[4])
		if not c.confirmar(v):
			push_error("Barrio 02B.1 %s · %s"%[tramo,v.error])
