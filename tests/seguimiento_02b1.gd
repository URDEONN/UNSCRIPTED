extends SceneTree
const Trafico = preload("res://simulation/vehicles/transito.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
var fallos := 0

func exigir(ok: bool,mensaje: String) -> void:
	if not ok:
		push_error(mensaje)
		fallos += 1

func _initialize() -> void:
	var m := Ciudad.Mapa.new(37129)
	for atras in [0,5]:
		for delante in [0,5]:
			var t := Trafico.new(m,2)
			var u := t.flota[0]
			var v := t.flota[1]
			u.s = m.longitud-24.
			u.tipo = atras
			v.tipo = delante
			u.velocidad = 7.
			v.s = 6.
			v.velocidad = 0.
			v.deseada = 0.
			t.avanzar(20.)
			var objetivo := 5.8 if atras==5 else 4.45
			exigir(absf(t.distancia(u)-objetivo)<.08 and u.velocidad<.01,"C01–05 distancia en cola")
			print("TRAFICO cola ",atras," detrás de ",delante," hueco ",t.distancia(u))
			u.s = fposmod(v.s-(t.LARGOS[atras]+t.LARGOS[delante])*.5-2.,m.longitud)
			var previa := u.recorrido
			v.deseada = 12.
			t.avanzar(.3)
			exigir(u.recorrido==previa and v.velocidad>0.,"C11 arranque escalonado")
			t.avanzar(10.)
			exigir(u.recorrido>previa+5. and t.minima>=1.59,"C12 separación heredada")
	var t := Trafico.new(m,10)
	var u := t.flota[0]
	var distancia := 0.
	for kmh in [30.,60.,90.,95.,120.]:
		u.velocidad = kmh/3.6
		var meta := u.distancia_objetivo(u.velocidad)
		exigir(meta>distancia and u.distancia_objetivo(0.)>meta,"C06–10 velocidad relativa")
		if kmh==30.:
			exigir(meta>=10. and meta<=15.,"30 km/h")
		if kmh==60.:
			exigir(meta>=25. and meta<=35.,"60 km/h")
		if kmh==90.:
			exigir(meta>=45. and meta<=55.,"90 km/h")
		distancia = meta
		print("TRAFICO objetivo ",kmh," km/h ",meta," m")
	var c := Ciudad.new(m)
	t.desvio = Trafico.Desvio.new(c)
	var d := t.desvio
	for i in 3:
		t.flota[i].espera = 5.
		t.flota[i].bloqueador = (i+1)%3
	d._diagnosticar()
	exigir(d.ciclos.size()==3 and d.bloqueos==1,"B15 tres dependencias circulares")
	t.flota[1].bloqueador = -1
	d._diagnosticar()
	exigir(d.ciclos.is_empty() and not d.recuperaciones,"B16 sin avance todavía")
	u.recorrido += 10.
	d._diagnosticar()
	exigir(d.recuperaciones==1,"B16 progreso observado")
	exigir(is_equal_approx(d._distancia(m.longitud-4.,2.),6.),"B21 distancia circular")
	var origen := Vector2(0,3)
	exigir(c.confirmar(c.trazar(origen,Vector2(0,80))),"Acceso")
	var planes := c.red.caminos(c.red.rural(Vector2i(origen),true,1),0,1)
	exigir(not planes.is_empty(),"B01 retorno")
	if not planes.is_empty():
		var v := d.nuevo(0,planes[0])
		d.urbanos[0] = v
		v.distancia = 21.
		v.actualizar()
		var id: String = v.tramos[v.indice].id
		v.inmovilizar(v.punto,v.direccion,c.red.carriles[id])
		u.velocidad = 0.
		t.ordenar()
		t.avanzar(6.)
		exigir(not d.urbanos[0].detenido and u.velocidad>0.,"B22 reintento sin edición")
		var comprometidos := d.completos+d.urbanos.size()
		print("TRAFICO ocupantes ",d.urbanos.keys()," completos ",d.completos)
		d.cerrar(1,true)
		exigir(c.red.caminos(c.red.rural(Vector2i(origen),true,1),0,1).is_empty(),"D29 cierre efectivo")
		t.avanzar(80.)
		print("TRAFICO restante ",d.urbanos.keys()," completos ",d.completos)
		exigir(not d.ocupada(1) and d.urbanos.is_empty() and d.completos==comprometidos,"D29 salida del ocupante")
		d.cerrar(1,false)
		exigir(c.red.avisos.is_empty(),"D29 reapertura")
	if not fallos:
		print("SEGUIMIENTO_02B1_OK")
	quit(int(fallos>0))
