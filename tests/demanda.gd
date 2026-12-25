extends SceneTree
## Sprint 02B.4A Fase 4B: demanda residencial independiente.
## Headless: valida lógica, horarios, rutas, demoliciones y persistencia.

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

func via(c: Ciudad,a: Vector2,b: Vector2) -> int:
	var v := c.trazar(a,b)
	if v.get("error","")!="" or not c.confirmar(v):
		push_error("vía fallida "+str(a)+" "+str(b)+" "+str(v.get("error","?")))
		return -1
	return v.id

func edificio(c: Ciudad,tipo: String,p: Vector2) -> int:
	var o := c.proponer(tipo,p,0.)
	if not o.has("id") or o.get("error","")!="":
		push_error("edificio rechazado "+tipo+" "+str(p)+" "+str(o.get("error",o)))
		return -1
	if not c.confirmar(o):
		push_error("edificio no confirmado "+tipo+" "+str(p))
		return -1
	return o.id

## T con fondo de saco: A vertical, B horizontal, C hacia el este.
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
	ids.r3 = edificio(c,"R01",Vector2(-32,88))
	ids.comercio = edificio(c,"C01",Vector2(28,113))
	ids.servicio = edificio(c,"P01",Vector2(-14,125))
	ids.servicio2 = edificio(c,"P02",Vector2(-45,88))
	if saco:
		ids.saco = edificio(c,"R03",Vector2(95,114))
	c.avanzar(21.)
	return ids

func _ejecutar() -> void:
	vacio()
	poblado()
	incompletos()
	horarios()
	demoliciones()
	inaccesibles()
	persistencia()
	api()
	print("DEMANDA_OK" if fallos==0 else "DEMANDA_FALLOS %d"%fallos)
	quit(1 if fallos>0 else 0)

func vacio() -> void:
	var c := ciudad_prueba()
	var d := Demanda.new(c,4242)
	for i in 10:
		d.paso(30.,10.+i)
	var m := d.metricas_actuales()
	comprobar(m.entidades==0 and m.generados==0 and d.cola.is_empty(),"barrio vacío sin demanda")

func poblado() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	var d := Demanda.new(c,4242)
	for i in 8:
		d.paso(30.,12.)
	var m := d.metricas_actuales()
	comprobar(m.entidades==7,"siete edificios terminados en el índice")
	comprobar(m.generados>0,"barrio poblado genera viajes")
	comprobar(d.cola.size()<=Demanda.MAX_COLA,"cola limitada")
	var motivos := {}
	var rutas_bien := true
	for s: Dictionary in d.cola:
		motivos[s.motivo] = motivos.get(s.motivo,0)+1
		var extremo_valido := func(id: int) -> bool:
			return id<0 or id in ids.values()
		if s.ida.is_empty() or s.vuelta.is_empty():
			rutas_bien = false
		if not (extremo_valido.call(s.origen) and extremo_valido.call(s.destino)):
			rutas_bien = false
	comprobar(rutas_bien,"toda solicitud tiene ida y vuelta válidas")
	comprobar(motivos.has("salida") or motivos.has("cliente") or motivos.has("servicio"),"viviendas producen salidas")
	comprobar(d.destinos(ids.r1,"cliente",12.).size()>0,"consulta de destinos comerciales")
	var ds := d.destinos(ids.r1,"cliente",12.)
	if not ds.is_empty():
		comprobar(ds[0].clase=="comercio","el destino mejor puntuado es comercio")

func incompletos() -> void:
	var c := ciudad_prueba()
	var r := edificio(c,"R01",Vector2(12,55))
	var d := Demanda.new(c,99)
	d.paso(30.,9.)
	comprobar(d.metricas_actuales().entidades==0,"obra en etapa 1 no genera demanda")
	c.avanzar(21.)
	d.paso(30.,9.)
	comprobar(d.metricas_actuales().entidades==1,"obra terminada entra en el índice")
	var otra := edificio(c,"C01",Vector2(28,113))
	c.avanzar(21.)
	d.paso(30.,12.)
	comprobar(d.metricas_actuales().entidades==2,"segundo edificio terminado también entra")

func horarios() -> void:
	var resultado := {}
	for par in [["matutino",8.],["comercial",12.],["vespertino",18.],["nocturno",22.]]:
		var c := ciudad_prueba()
		poblar(c)
		var d := Demanda.new(c,31337)
		for i in 12:
			d.paso(30.,par[1])
		resultado[par[0]] = d.metricas_actuales()
	var noche: Dictionary = resultado.nocturno
	comprobar(noche.por_motivo.get("proveedor",0)==0,"sin proveedores de noche")
	var tarde: Dictionary = resultado.vespertino
	comprobar(tarde.por_motivo.get("regreso",0)>0,"regresos vespertinos")
	var manana: Dictionary = resultado.matutino
	comprobar(manana.por_motivo.get("salida",0)>0,"salidas matutinas")
	var medio: Dictionary = resultado.comercial
	comprobar(medio.por_motivo.get("cliente",0)>0,"clientes en horario comercial")

func demoliciones() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	var d := Demanda.new(c,777)
	for i in 6:
		d.paso(30.,12.)
	comprobar(d.cola.size()>0,"cola con solicitudes antes de demoler")
	# Garantizar víctimas explícitas del edificio a demoler.
	d.solicitar(ids.r1,ids.comercio,"cliente")
	d.solicitar(ids.comercio,ids.r2,"regreso")
	var victimas := 0
	for s: Dictionary in d.cola:
		if s.origen==ids.comercio or s.destino==ids.comercio:
			victimas += 1
	comprobar(victimas>=2,"hay solicitudes que tocan el comercio")
	c.demoler(ids.comercio)
	d.paso(0.1,12.)
	var quedan := 0
	for s: Dictionary in d.cola:
		if s.origen==ids.comercio or s.destino==ids.comercio:
			quedan += 1
	comprobar(quedan==0,"demoler cancela solicitudes del edificio")
	comprobar(d.metricas_actuales().cancelados>=victimas,"las cancelaciones se contabilizan")
	comprobar(d.metricas_actuales().entidades==6,"el índice olvida al demolido")

func inaccesibles() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	# Segunda malla aislada al este, sin conexión con la principal.
	via(c,Vector2(190,20),Vector2(190,180))
	via(c,Vector2(150,100),Vector2(230,100))
	var aislada := edificio(c,"R01",Vector2(202,55))
	c.avanzar(21.)
	var d := Demanda.new(c,2024)
	for i in 10:
		d.paso(30.,12.)
	var m := d.metricas_actuales()
	comprobar(m.entidades==8,"la aislada también está en el índice")
	comprobar(m.inaccesibles>0,"los pares sin ruta se contabilizan")
	var usa_aislada := false
	for s: Dictionary in d.cola:
		if s.origen==aislada or s.destino==aislada:
			usa_aislada = true
	comprobar(not usa_aislada,"ninguna solicitud usa la zona inaccesible")
	# La vivienda del fondo de saco sí recibe demanda con retorno legal.
	var al_saco := false
	for s: Dictionary in d.cola:
		if s.destino==ids.saco or s.origen==ids.saco:
			al_saco = true
			comprobar(not s.vuelta.is_empty(),"el fondo de saco tiene retorno legal")
	comprobar(al_saco,"el fondo de saco participa en la demanda")

func persistencia() -> void:
	var c := ciudad_prueba()
	poblar(c)
	var d := Demanda.new(c,555)
	for i in 6:
		d.paso(30.,11.)
	var estado := d.exportar()
	var d2 := Demanda.new(c,555)
	comprobar(d2.restaurar(estado),"restaurar acepta el estado exportado")
	comprobar(d2.cola.size()==d.cola.size(),"la cola se restaura completa")
	for i in 6:
		d.paso(30.,12.)
		d2.paso(30.,12.)
	comprobar(var_to_str(d2.cola)==var_to_str(d.cola),"la demanda restaurada continúa igual")
	comprobar(var_to_str(d2.metricas_actuales())==var_to_str(d.metricas_actuales()),"las métricas restauradas coinciden")

func api() -> void:
	var c := ciudad_prueba()
	var ids := poblar(c)
	var d := Demanda.new(c,8080)
	d.paso(30.,12.)
	var manual := d.solicitar(ids.r1,ids.comercio,"cliente")
	comprobar(not manual.is_empty() and manual.motivo=="cliente","solicitar crea una visita explícita")
	comprobar(d.solicitar(ids.r1,ids.r1,"visita").is_empty(),"no se admite origen igual a destino")
	comprobar(d.solicitar(999999,ids.comercio,"visita").is_empty(),"no se admite origen inexistente")
	comprobar(d.solicitar(-1,-2,"visita").is_empty(),"portal desconocido no genera viaje")
	var antes := d.cola.size()
	for i in Demanda.MAX_COLA+5:
		d.solicitar(ids.r2,ids.servicio,"servicio")
	comprobar(d.cola.size()==Demanda.MAX_COLA,"la cola explícita se llena hasta el límite")
	comprobar(antes<Demanda.MAX_COLA,"la cola no estaba llena al empezar")
	d.invalidar(ids.servicio)
	for s: Dictionary in d.cola:
		comprobar(s.origen!=ids.servicio and s.destino!=ids.servicio,"invalidar retira al edificio")
	var m := d.metricas_actuales()
	comprobar(m.has("generados") and m.has("por_motivo") and m.has("franja"),"métricas públicas completas")
