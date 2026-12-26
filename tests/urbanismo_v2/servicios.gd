extends "res://tests/carga_02b1.gd"
const Transporte = preload("res://simulation/vehicles/transporte.gd")
var fallos := 0

func comprobar(ok: bool,mensaje: String) -> void:
	if not ok:
		fallos += 1
		push_error(mensaje)

func _initialize() -> void:
	var m := Ciudad.Mapa.new(37127)
	circuito(m)
	var c := Ciudad.new(m)
	var puntos := [Vector2(-145,-195),Vector2(-94,-230),Vector2(94,-230),Vector2(145,-195)]
	for i in 3:
		var via := c.trazar(puntos[i],puntos[i+1],"Ruta")
		if not c.confirmar(via):
			push_error(via.error)
			quit(1)
			return
	var ids := c.colocar_lote_mobiliario([
		{tipo="paradero",via=2,p=Vector2(-61,-223)},
		{tipo="paradero",via=2,p=Vector2(-18,-223),propiedades={taxi=true}},
		{tipo="paradero",via=2,p=Vector2(21,-223)}])
	var o := c.proponer("C01",Vector2(58,-215),0.)
	if ids.size()!=3 or not c.confirmar(o):
		push_error("Paraderos o destino "+c.rechazo+o.error)
		quit(1)
		return
	c.avanzar(21.)
	var t := Trafico.new(m,2)
	t.desvio = Trafico.Desvio.new(c)
	var d := t.desvio
	var s := d.transporte
	s.revisar(c,{})
	var entrada := c.red.rural(Vector2i(-145,-195),true,1)
	var u := t.flota[0]
	u.tipo = 13
	var plan := s.despachar(c,u,entrada,0)
	if plan.is_empty():
		print("PARADAS ",s.paradas," INVALIDAS ",s.invalidas," ENTRADA ",entrada," CAMINOS ",c.red.caminos(entrada,13,1))
		push_error("Sin servicio de bus")
		quit(1)
		return
	comprobar(plan.hitos.size()==2 and plan.hitos[1].paradero==ids[2],"Solo paraderos de bus")
	s.iniciar(plan,0)
	comprobar(s.despachar(c,u,entrada,1).is_empty(),"Respetar intervalo")
	comprobar(not s.despachar(c,u,entrada,3000).is_empty(),"Repetir itinerario")
	var v := d.nuevo(0,plan.ruta)
	v.ambito = plan.ambito
	v.linea = plan.linea
	v.configurar_hitos(plan.hitos)
	d.urbanos[0] = v
	t.ordenar()
	var parado := 0
	for i in 3000:
		t.avanzar(Trafico.PASO)
		if u.motivo=="paradero":
			parado += 1
			if parado==20:
				comprobar(not c.quitar_mobiliario(ids[0]),"Proteger parada ocupada")
				var copia := d.nuevo(0,v.ids)
				copia.configurar_hitos(bytes_to_var(var_to_bytes(v.hitos)))
				comprobar(copia.hitos[0].restante==v.hitos[0].restante,"Guardar la espera restante")
		if not d.urbanos.has(0):
			break
	comprobar(parado==480 and s.completadas==2 and s.recorridos.get(plan.linea,0)==1,"Dos paradas de 8 s y retorno, ticks="+str(parado))
	var taxi := t.flota[1]
	taxi.tipo = 11
	s.solicitar_taxi(o.id)
	var pedido := s.despachar(c,taxi,entrada,3000)
	comprobar(not pedido.is_empty() and pedido.hitos[0].paradero==ids[1] and pedido.hitos.back().edificio==o.id,"Taxi con zona de espera y destino")
	var copia := Transporte.new()
	comprobar(copia.cargar(s.guardar()) and copia.guardar()==s.guardar(),"Persistir ruta, frecuencia y pedidos")
	comprobar(c.quitar_mobiliario(ids[0]),"Retirar paradero libre")
	s.revisar(c,d.urbanos)
	comprobar(s.despachar(c,u,entrada,6000).is_empty(),"Invalidar línea sin origen")
	if not fallos:
		print("SERVICIOS_V2_OK")
	quit(int(fallos>0))
