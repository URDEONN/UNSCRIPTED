extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Trafico = preload("res://simulation/vehicles/transito.gd")
const Auditor = preload("res://tests/auditor_02b2.gd")
const Comarca = Ciudad.Mapa
const Bosque = preload("res://world/vegetation/bosque.gd")
const SEMILLAS := [1,2,7,42,37127,37129,140011,9876543,99999999,2147483647]
var fallos := 0

func exigir(ok: bool,mensaje: String) -> void:
	if not ok:
		if fallos<5:
			push_error(mensaje)
		fallos += 1

func revisar(m: Comarca) -> void:
	var previas := PackedVector2Array()
	var radio := INF
	var pendiente := 0.
	var n := ceili(m.longitud/4.)
	for i in n+1:
		var s := i*m.longitud/n
		var p := m.eje(s)
		var a := m.eje(s-2.)
		var b := m.eje(s+2.)
		var angulo := (p-a).angle_to(b-p)
		radio = minf(radio,2./maxf(.00001,angulo))
		pendiente = maxf(pendiente,absf(m.altura(b.x,b.z)-m.altura(a.x,a.z))/4.)
		exigir(p.is_finite() and absf(p.x)<239 and absf(p.z)<239 and m.distancia(p.x,p.z)<1.,"límite o máscara")
		var punto := Vector2(p.x,p.z)
		if i>2:
			for j in i-2:
				if i==n and j==0:
					continue
				exigir(Geometry2D.segment_intersects_segment(previas[j],previas[j+1],previas[-1],punto)==null,"autocruce")
		previas.append(punto)
	var c := Ciudad.new(m)
	print("SEMILLA ",m.semilla," largo ",m.longitud," radio mínimo aproximado ",radio," pendiente ",pendiente)
	exigir(c.red.errores.is_empty() and m.longitud>720. and radio>10. and pendiente<.28 and previas[0].distance_to(previas[-1])<.001,"geometría "+str(m.semilla))

func circular(m: Comarca,segundos: int) -> void:
	var c := Ciudad.new(m)
	# Buscar una boca que admita una calle real en el relieve generado.
	for i in 12:
		var distancia := m.longitud*i/12.
		var centro := m.eje(distancia)
		var tangente := m.eje(distancia+1.)-m.eje(distancia-1.)
		var inicio := Vector2(centro.x,centro.z)
		var normal := Vector2(tangente.x,tangente.z).orthogonal().normalized()
		if normal.dot(inicio)>0.:
			normal = -normal
		if c.confirmar(c.trazar(inicio,inicio+normal*64.)):
			break
	exigir(not c.red.accesos.is_empty(),"acceso para la semilla "+str(m.semilla))
	var t := Trafico.new(m,28,95.)
	t.desvio = Trafico.Desvio.new(c)
	var a := Auditor.new(t)
	exigir(a.probar(segundos) and t.desvio.completos>0,"tráfico para la semilla "+str(m.semilla))

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var segundos := int(args[0]) if not args.is_empty() else 0
	var original := Comarca.new(37127,Comarca.HISTORICO)
	exigir(absf(original.longitud-1062.25415)<.001 and original.eje(0)==Vector3(0,0,3),"circuito histórico")
	var rutas := {}
	var terrenos := {}
	var bosques := {}
	var bosque := Bosque.new()
	for semilla: int in SEMILLAS:
		var m := Comarca.new(semilla,Comarca.ACTUAL)
		var repetido := Comarca.new(semilla,Comarca.ACTUAL)
		exigir(m.via.get_baked_points()==repetido.via.get_baked_points() and m.altitudes==repetido.altitudes,"determinismo")
		revisar(m)
		if segundos>0:
			circular(m,segundos)
		rutas[hash(m.via.get_baked_points())] = true
		terrenos[hash(m.altitudes)] = true
		bosque.poblar(m)
		var arboles := hash(bosque.posiciones)
		bosques[arboles] = true
		bosque.poblar(repetido)
		exigir(arboles==hash(bosque.posiciones),"bosque reproducible")
	bosque.free()
	for vistos: Dictionary in [rutas,terrenos,bosques]:
		exigir(vistos.size()==SEMILLAS.size(),"variación")
	if not fallos:
		print("SEMILLAS_02B2_OK ",rutas.size())
	quit(int(fallos>0))
