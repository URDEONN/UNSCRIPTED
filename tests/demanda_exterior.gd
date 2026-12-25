extends SceneTree
## Sprint 02B.4A Fase 4B.2: demanda exterior e interurbana.
## Headless: portales rurales, ambas direcciones, retorno legal,
## accesos múltiples, sentido único, cierres y persistencia.

const Mapa = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Demanda = preload("res://simulation/urbanismo/demanda.gd")

var fallos := 0

func comprobar(ok: bool,prueba: String) -> void:
	if ok:
		print("OK ",prueba)
	else:
		fallos += 1
		push_error(prueba)

func _initialize() -> void:
	_ejecutar.call_deferred()

func via(c: Ciudad,a: Vector2,b: Vector2,tipo := "Calle",perfil := "doble") -> int:
	var v := c.trazar(a,b,tipo,Vector2.INF,false,perfil)
	if v.get("error","")!="" or not c.confirmar(v):
		push_error("vía fallida "+str(a)+" "+str(b)+" "+str(v.get("error","?")))
		return -1
	return v.id

func edificio(c: Ciudad,tipo: String,p: Vector2) -> int:
	var o := c.proponer(tipo,p,0.)
	if not o.has("id") or o.get("error","")!="" or not c.confirmar(o):
		return -1
	return o.id

## T con fondo de saco: A vertical, B horizontal, C hacia el este.
## La vertical cruza la carretera rural en (0,148): un acceso legal.
func ciudad_prueba() -> Ciudad:
	var c := Ciudad.new(Mapa.new(777))
	via(c,Vector2(0,20),Vector2(0,180))
	via(c,Vector2(-70,100),Vector2(70,100))
	via(c,Vector2(70,100),Vector2(130,100))
	return c

func poblar(c: Ciudad,saco := true) -> Dictionary:
	var ids := {}
	ids.r1 = edificio(c,"R01",Vector2(12,55))
	ids.r2 = edificio(c,"R02",Vector2(12,75))
	ids.r3 = edificio(c,"R01",Vector2(-28,88))
	ids.comercio = edificio(c,"C01",Vector2(28,113))
	ids.servicio = edificio(c,"P01",Vector2(-14,125))
	ids.servicio2 = edificio(c,"P02",Vector2(-48,88))
	if saco:
		ids.saco = edificio(c,"R03",Vector2(95,114))
	c.avanzar(21.)
	return ids

func simular(d: Demanda,minutos: int,h0 := 8.) -> void:
	for i in maxi(1,minutos*2):
		d.paso(30.,h0+float(i)*.5)

func interurbana(s: Dictionary) -> bool:
	return s.get("ambito","")=="interurbano" and (s.origen<0 or s.destino<0)

func _ejecutar() -> void:
	aislada()
	poblacion()
	comercios()
	comercio_aislado()
	varios_accesos()
	calles_ciegas()
	sin_accesos()
	sentido_unico()
	cierres()
	demolicion()
	persistencia()
	api()
	print("DEMANDA_EXTERIOR_OK" if fallos==0 else "DEMANDA_EXTERIOR_FALLOS %d"%fallos)
	quit(1 if fallos>0 else 0)

## Una vivienda sola, sin comercios, debe poder ir a trabajar, comprar
## y recibir visitas desde el exterior.
func aislada() -> void:
	var c := ciudad_prueba()
	var r := edificio(c,"R01",Vector2(12,55))
	c.avanzar(21.)
	var d := Demanda.new(c,11)
	simular(d,10)
	var m := d.metricas_actuales()
	comprobar(m.exteriores==1,"la ciudad tiene un portal exterior")
	comprobar(m.por_ambito.get("interurbano",0)>0,"la vivienda aislada genera viajes interurbanos")
	var toca := false
	var bien := true
	for s: Dictionary in d.cola:
		if not interurbana(s):
			continue
		if s.origen!=r and s.destino!=r:
			continue
		toca = true
		if s.ida.is_empty() or s.vuelta.is_empty() or s.get("frente") is not Vector2:
			bien = false
		if s.destino>=0 and s.origen>=0:
			bien = false
	comprobar(toca,"hay solicitudes interurbanas de la vivienda")
	comprobar(bien,"ruta legal con frente vial en la solicitud")
	var motivos := {}
	for s: Dictionary in d.cola:
		if interurbana(s):
			motivos[s.motivo] = motivos.get(s.motivo,0)+1
	comprobar(motivos.has("laboral") or motivos.has("compras") or motivos.has("visita")
		or motivos.has("regreso") or motivos.has("cliente"),"motivos exteriores variados")

## Veinte viviendas: distribución medida durante diez minutos simulados.
func poblacion() -> void:
	var c := Ciudad.new(Mapa.new(777))
	via(c,Vector2(0,20),Vector2(0,180))
	via(c,Vector2(-70,100),Vector2(70,100))
	via(c,Vector2(70,100),Vector2(130,100))
	edificio(c,"C01",Vector2(28,113))
	edificio(c,"P01",Vector2(-14,125))
	edificio(c,"P02",Vector2(-45,88))
	var n := 0
	var colocadas := 0
	for fila in [60.,85.,115.,140.]:
		for x in range(-60,61,12):
			n += 1
			if edificio(c,"R01",Vector2(x,fila))>0:
				colocadas += 1
			if colocadas>=20:
				break
		if colocadas>=20:
			break
	c.avanzar(30.)
	var d := Demanda.new(c,777)
	simular(d,10)
	var d2 := Demanda.new(c,777)
	simular(d2,10)
	var m := d.metricas_actuales()
	comprobar(colocadas>=15,"población de veinte viviendas colocada")
	comprobar(m.entidades>=15,"las viviendas terminadas entran en el índice")
	comprobar(m.por_ambito.get("urbano",0)>0,"la población genera viajes urbanos")
	comprobar(m.por_ambito.get("interurbano",0)>0,"la población genera viajes interurbanos")
	comprobar(m.por_ambito.interurbano<=m.por_ambito.urbano,
		"la demanda exterior no desborda la urbana")
	comprobar(m.por_motivo.has("laboral") or m.por_motivo.has("compras"),
		"trabajo y compras hacia el exterior")
	comprobar(m.generados==d2.metricas_actuales().generados
		and var_to_str(d.cola)==var_to_str(d2.cola),"la población es determinista")

## Con comercios y servicios, el exterior también empuja hacia dentro:
## clientes, proveedores y visitantes llegando por la carretera.
func comercios() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	var d := Demanda.new(c,21)
	simular(d,10)
	var entra := false
	var motivos := {}
	for s: Dictionary in d.cola:
		if s.origen<0 and s.destino>0 and interurbana(s):
			entra = true
			motivos[s.motivo] = motivos.get(s.motivo,0)+1
	comprobar(entra,"llegan desplazamientos desde el exterior")
	comprobar(motivos.has("cliente") or motivos.has("proveedor")
		or motivos.has("servicio") or motivos.has("visita") or motivos.has("regreso"),
		"motivos de entrada variados")

## Un comercio aislado recibe clientes y proveedores de fuera.
func comercio_aislado() -> void:
	var c := ciudad_prueba()
	var cid := edificio(c,"C01",Vector2(28,113))
	c.avanzar(21.)
	var d := Demanda.new(c,31)
	simular(d,10)
	var clientes := false
	for s: Dictionary in d.cola:
		if s.destino==cid and s.origen<0:
			clientes = true
			comprobar(s.ida.size()>0 and s.vuelta.size()>0,"el cliente exterior tiene ruta completa")
	comprobar(clientes,"el comercio aislado atrae clientes exteriores")

## Varios accesos: la demanda se reparte entre portales, no todo entra
## por el más cercano.
func varios_accesos() -> void:
	var c := Ciudad.new(Mapa.new(777))
	via(c,Vector2(-60,-20),Vector2(-60,200))
	via(c,Vector2(0,-20),Vector2(0,200))
	via(c,Vector2(60,-20),Vector2(60,200))
	via(c,Vector2(-60,100),Vector2(120,100))
	var ids := {}
	var n := 0
	for x in range(-50,51,20):
		for y in [85.,115.]:
			n += 1
			ids[n] = edificio(c,"R01",Vector2(x,y))
	c.avanzar(30.)
	var d := Demanda.new(c,41)
	simular(d,10)
	var m := d.metricas_actuales()
	comprobar(m.exteriores>=3,"varios accesos generan varios portales")
	var destinos := {}
	var salidas := 0
	for s: Dictionary in d.cola:
		if s.destino<0:
			destinos[s.destino] = true
			salidas += 1
	comprobar(salidas>0,"hay viajes hacia el exterior")
	comprobar(destinos.size()>=2,"los viajes usan más de un acceso")

## Una vivienda al fondo de una calle sin salida mantiene retorno legal.
func calles_ciegas() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	var d := Demanda.new(c,51)
	simular(d,8)
	var toca := false
	var bien := true
	for s: Dictionary in d.cola:
		if s.origen==ids.saco or s.destino==ids.saco:
			toca = true
			if s.vuelta.is_empty():
				bien = false
	comprobar(toca,"el fondo de saco participa en la demanda")
	comprobar(bien,"toda solicitud del fondo de saco tiene retorno")

## Una malla sin contacto con la carretera no tiene portales: la demanda
## queda exclusivamente urbana.
func sin_accesos() -> void:
	var c := Ciudad.new(Mapa.new(777))
	via(c,Vector2(180,60),Vector2(245,60))
	via(c,Vector2(180,100),Vector2(245,100))
	via(c,Vector2(180,140),Vector2(245,140))
	via(c,Vector2(220,60),Vector2(220,140))
	var ids := {}
	ids.a = edificio(c,"R01",Vector2(200,100))
	ids.b = edificio(c,"R02",Vector2(230,100))
	ids.c = edificio(c,"C01",Vector2(200,125))
	c.avanzar(21.)
	var d := Demanda.new(c,61)
	simular(d,8)
	var m := d.metricas_actuales()
	comprobar(m.exteriores==0,"sin contacto con la carretera no hay portales")
	comprobar(m.por_ambito.get("interurbano",0)==0,"sin portales no hay interurbanos")
	var solo_urbano := true
	for s: Dictionary in d.cola:
		if s.origen<0 or s.destino<0:
			solo_urbano = false
	comprobar(solo_urbano,"toda solicitud queda entre edificios")

## Una única vía unidireccional que cruza la carretera no ofrece retorno
## legal: la demanda exterior se niega en lugar de fabricarlo.
func sentido_unico() -> void:
	var c := Ciudad.new(Mapa.new(777))
	via(c,Vector2(0,60),Vector2(0,180),"Calle","unica")
	via(c,Vector2(-40,100),Vector2(40,100))
	var ids := {}
	ids.a = edificio(c,"R01",Vector2(-20,88))
	ids.b = edificio(c,"R02",Vector2(20,88))
	ids.c = edificio(c,"R01",Vector2(-20,112))
	c.avanzar(21.)
	var d := Demanda.new(c,71)
	simular(d,8)
	var m := d.metricas_actuales()
	comprobar(m.por_ambito.get("interurbano",0)==0,
		"sin retorno legal no se genera interurbano")
	var externa := false
	for s: Dictionary in d.cola:
		if s.origen<0 or s.destino<0:
			externa = true
	comprobar(not externa,"ninguna solicitud usa el acceso de sentido único")
	comprobar(m.inaccesibles>0,"los pares sin vuelta se marcan inaccesibles")

## Cerrar la vía del único acceso corta la demanda exterior.
func cierres() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	# La vertical x=0 (vía 1) es el único acceso a la carretera rural.
	c.red.cierres[1] = true
	var d := Demanda.new(c,81)
	simular(d,6)
	var m := d.metricas_actuales()
	comprobar(m.por_ambito.get("interurbano",0)==0,
		"con el acceso cerrado no hay viajes interurbanos")
	comprobar(m.rechazadas>0,"los viajes exteriores se rechazan")

## Demoler un edificio cancela también sus viajes exteriores y no toca
## los portales.
func demolicion() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	var d := Demanda.new(c,91)
	var pid: int = d.destinos(ids.r1,"laboral",12.)[0].id
	d.solicitar(ids.r1,pid,"laboral")
	comprobar(d.cola.size()>0,"solicitud explícita hacia el portal")
	c.demoler(ids.r1)
	d.paso(0.1,12.)
	for s: Dictionary in d.cola:
		comprobar(s.origen!=ids.r1 and s.destino!=ids.r1,"la demolición cancela sus viajes")
	comprobar(d.metricas_actuales().exteriores==1,"los portales sobreviven a la demolición")

## Exportar y restaurar conserva portales, cola y métricas.
func persistencia() -> void:
	var c := ciudad_prueba()
	poblar(c)
	var d := Demanda.new(c,101)
	simular(d,4)
	var estado := d.exportar()
	var d2 := Demanda.new(c,101)
	comprobar(d2.restaurar(estado),"restaurar acepta el estado con portales")
	for i in 8:
		d.paso(30.,12.+i)
		d2.paso(30.,12.+i)
	comprobar(var_to_str(d2.cola)==var_to_str(d.cola),"la demanda exterior restaurada continúa igual")
	comprobar(var_to_str(d2.metricas_actuales())==var_to_str(d.metricas_actuales()),
		"las métricas con ámbito coinciden")

func api() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	var d := Demanda.new(c,111)
	d.paso(0.,12.)
	var ds := d.destinos(ids.r1,"laboral",12.)
	var pid: int = ds[0].id
	var ida := d.solicitar(ids.r1,pid,"laboral")
	comprobar(not ida.is_empty() and ida.ambito=="interurbano" and ida.destino==pid,
		"solicitar hacia el portal crea viaje interurbano")
	comprobar(ida.get("frente") is Vector2,"la solicitud lleva el frente vial")
	var vuelta := d.solicitar(pid,ids.r1,"visita")
	comprobar(not vuelta.is_empty() and vuelta.origen==pid,"el portal puede ser origen")
	var externos := true
	for e: Dictionary in ds:
		if not (e.get("exterior",false) and e.clase=="exterior" and e.id<0):
			externos = false
	comprobar(not ds.is_empty() and externos,"destinos laborales son portales exteriores")
	var dentro := d.destinos(pid,"cliente",12.)
	var solo_edificios := true
	for e: Dictionary in dentro:
		if e.id<0 or e.get("exterior",false):
			solo_edificios = false
	comprobar(solo_edificios,"desde el portal sólo se llega a edificios")
	comprobar(d.conteo().exterior==1,"conteo informa un portal")
