extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Trafico = preload("res://simulation/vehicles/transito.gd")
var fallos := 0

func exigir(ok: bool,detalle: String) -> void:
	if not ok:
		fallos += 1
		push_error(detalle)

func _initialize() -> void:
	var m := Ciudad.Mapa.new(37127)
	var c := Ciudad.new(m)
	var t := Trafico.new(m)
	t.desvio = Trafico.Desvio.new(c)
	var d := t.desvio
	var extremo := Vector2(0,80)
	exigir(c.confirmar(c.trazar(Vector2(0,3),extremo)),"acceso")
	var entrada := c.red.rural(Vector2i(0,3),true,1)
	exigir(c.red.caminos(entrada,5,1).is_empty(),"retorno de camión")
	var planes := c.red.caminos(entrada,0,1)
	exigir(not planes.is_empty(),"retorno de automóvil")
	var v := d.nuevo(0,planes[0])
	d.urbanos[0] = v
	t.ordenar()
	v.distancia = (v.tramos[2].desde+v.tramos[2].hasta)*.5
	v.actualizar()
	var punto := v.punto
	var extension := c.trazar(extremo,Vector2(0,112))
	var acepta := c.confirmar(extension)
	print("MANIOBRA durante el retorno ",acepta," estado ",t.flota[0].estado," desplazamiento ",punto.distance_to(d.urbanos[0].punto))
	exigir(not acepta and not extension.error.is_empty(),"retirar giro ocupado")
	exigir(not d.urbanos[0].detenido and punto==d.urbanos[0].punto,"vehículo inmovilizado al prolongar")
	t.avanzar(4.)
	exigir(d.urbanos.has(0) and d.urbanos[0].punto.distance_to(punto)>3.,"terminar giro")
	exigir(c.confirmar(c.trazar(extremo,Vector2(0,112))),"prolongar tras despejar")
	t.avanzar(40.)
	exigir(d.completos>0 and not t.flota[0].estado=="sin ruta","recuperar tras prolongación")
	var u := Ciudad.new(m)
	exigir(u.confirmar(u.trazar(Vector2(0,3),extremo,"Calle",Vector2.INF,false,"unica")),"calle dirigida")
	exigir(u.red.caminos(u.red.rural(Vector2i(0,3),true,1),0,1).is_empty(),"sin vuelta ilegal")
	probar_cierre(m)
	if not fallos:
		print("MANIOBRA_02B2_OK")
	quit(int(fallos>0))

func probar_cierre(m: Ciudad.Mapa) -> void:
	var c := Ciudad.new(m)
	var retorno: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-68,7))
	exigir(c.confirmar(c.trazar(Vector2(0,3),Vector2(0,55),"Calle",Vector2.INF,false,"unica")),"origen dirigido")
	exigir(c.confirmar(c.trazar(Vector2(0,55),Vector2(-68,55),"Calle",Vector2.INF,false,"par")),"dos pistas")
	exigir(c.confirmar(c.trazar(retorno,Vector2(-68,55),"Tierra",Vector2.INF,false,"unica",true)),"salida")
	var t := Trafico.new(m)
	t.desvio = Trafico.Desvio.new(c)
	var d := t.desvio
	var ids: Array = c.red.caminos(c.red.rural(Vector2i(0,3),true,1),0,1)[0]
	var v := d.nuevo(0,ids)
	v.distancia = v.tramos[1].desde+18.
	v.actualizar()
	var p := v.punto
	d.urbanos[0] = v
	t.ordenar()
	d.revisar()
	d.cerrar(2,true)
	exigir(d.urbanos[0].detenido and d.urbanos[0].punto==p,"cierre de única salida futura")
	t.avanzar(6.)
	exigir(d.urbanos[0].detenido and d.reservas.is_empty(),"no conceder paso a un aislado")
	d.cerrar(2,false)
	exigir(not d.urbanos[0].detenido and d.urbanos[0].punto.distance_to(p)<.15,"reabrir y recuperar")
	d.cerrar(1,true)
	exigir(c.convertir(1,"Calle","par").error==Ciudad.OCUPADA,"proteger durante el despeje")
	t.avanzar(75.)
	exigir(d.completos==1 and not d.ocupada(1),"salir de la vía cerrada")
	exigir(c.confirmar(c.convertir(1,"Calle","par")),"convertir después del despeje")
	d.cerrar(1,false)
	exigir(d.cierres.is_empty(),"reabrir tras convertir")
