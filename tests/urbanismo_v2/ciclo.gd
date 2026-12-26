extends "res://tests/urbanismo_v2/huellas.gd"
const Mundo = preload("res://core/persistence/mundo.gd")
const Rural = preload("res://scenes/main/rural.gd")
const T = preload("res://simulation/vehicles/transito.gd")
const Agenda = preload("res://simulation/vehicles/agenda.gd")
var mundo := Mundo.new()

func _initialize() -> void:
	_ensayo.call_deferred()

func _ensayo() -> void:
	var j: Rural = load("res://scenes/main/Barrio02B.tscn").instantiate()
	root.add_child(j)
	j.controlado = true
	j.reloj.segundos = 1360.
	var t := j.trafico
	var d := t.desvio
	var c := d.ciudad
	d.agenda.sincronizar(-1.,j.reloj.segundos,0.)
	d.agenda.revisar(c,t.flota,d.estacionamiento)
	var copia := Agenda.new()
	copia.sincronizar(-1.,1360.,0.)
	copia.revisar(c,t.flota,d.estacionamiento)
	exigir(not copia.hogares.is_empty() and copia.hogares==d.agenda.hogares,"Asignaciones deterministas")
	var plazas := {}
	for id: int in copia.hogares:
		var a: Dictionary = copia.hogares[id]
		exigir(not plazas.has(a.plaza),"Una asignación por plaza")
		plazas[a.plaza] = true
		exigir(Agenda.Distribucion.categoria_de(t.flota[id].tipo) in ["particulares","deportivos"],"Servicio sin agenda residencial")
	var v := _regreso(t)
	if not v:
		exigir(false,"Falta retorno realizable")
		quit(1)
		return
	var id := v.coche
	var a: Dictionary = copia.hogares[id]
	var u := t.flota[id]
	d.urbanos[id] = v
	t.ordenar()
	for paso in 300:
		d._indexar()
		if v.fase_est=="":
			d._verificar_hitos(v,u)
			if v.fase_est=="":
				v.distancia += .12
				v.actualizar()
		else:
			d._paso_estacionamiento(v,u,T.PASO)
		if v.fase_est=="entrando" and v.dist_est>=.3:
			break
	exigir(v.fase_est=="entrando","Acceso físico al domicilio")
	if v.fase_est=="":
		quit(1)
		return
	_verificar_carga(j,v)
	for paso in 560:
		d._indexar()
		d._paso_estacionamiento(v,u,T.PASO)
		if v.fase_est=="estacionado":
			break
	exigir(v.fase_est=="estacionado" and d.agenda.debe_esperar(id),"Noche en casa")
	_verificar_carga(j,v)
	j.reloj.segundos = 1440.+a.salida-.2
	j.simular(.1)
	exigir(v.fase_est=="estacionado","Conservar plaza tras medianoche")
	j.reloj.factor = 5
	j.pausado = false
	j.avanzar_cuadro(.04)
	exigir(v.fase_est=="saliendo","Salida al llegar el minuto previsto a x5")
	_verificar_carga(j,v)
	for paso in 700:
		d._indexar()
		d._paso_estacionamiento(v,u,T.PASO)
		if v.fase_est=="":
			break
	exigir(v.fase_est=="" and not d.estacionamiento.por_vehiculo.has(id),"Salida y liberación efectivas")
	if not fallos:
		print("CICLO_V2_OK hogares=",plazas.size()," fases=3")
	quit(int(fallos>0))

func _regreso(t: T) -> T.Desvio.Viaje:
	var d := t.desvio
	for id: int in d.agenda.hogares:
		var u := t.flota[id]
		for n: Vector2i in d.ciudad.red.accesos:
			var entrada := d.ciudad.red.rural(n,true,u.sentido)
			var plan := d.agenda.retorno(d.ciudad,d.estacionamiento,u,entrada)
			if plan.is_empty():
				continue
			var v := d.nuevo(id,plan.ruta)
			v.configurar_hitos(plan.hitos)
			for tramo: Dictionary in v.tramos:
				if not tramo.g.is_empty() or tramo.id not in plan.hitos[0].carriles:
					continue
				var s: float = tramo.eje.get_closest_offset(plan.hitos[0].punto)
				if s<6. or s+5.>tramo.eje.get_baked_length():
					continue
				v.distancia = tramo.desde+s-5.
				v.actualizar()
				return v
	return null

func _verificar_carga(j: Rural,v: T.Desvio.Viaje) -> void:
	var s := mundo.capturar(j,"a".repeat(32),"Agenda",1)
	var restaurado := mundo.preparar(bytes_to_var(var_to_bytes(s)))
	exigir(not restaurado.is_empty(),"Carga "+v.fase_est+" "+mundo.error)
	if restaurado.is_empty():
		return
	var d: T.Desvio = restaurado.trafico.desvio
	var otro: T.Desvio.Viaje = d.urbanos[v.coche]
	exigir(otro.fase_est==v.fase_est and otro.punto.distance_to(v.punto)<.001 and otro.direccion.dot(v.direccion)>.999,"Continuidad de pose")
	exigir(d.estacionamiento.ocupadas.get(v.id_plaza,-1)==v.coche,"Conservar titular")
	exigir(d.agenda.hogares==j.trafico.desvio.agenda.hogares,"Conservar agenda")
	exigir(d.huellas.corredores.has(v.coche)==(v.fase_est!="estacionado"),"Restaurar corredor")
