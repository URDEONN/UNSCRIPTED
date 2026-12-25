extends SceneTree
## Sprint 02B.4A Fase 4B.1: panel de diagnóstico de tráfico.
## Headless: adaptador, secciones, «Sin datos», ritmo de actualización y
## demanda de una población exclusivamente residencial.

const Mapa = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
const Reloj = preload("res://core/reloj.gd")
const Datos = preload("res://ui/diagnostico_datos.gd")
const Demanda = preload("res://simulation/urbanismo/demanda.gd")
const Diagnostico = preload("res://ui/diagnostico_trafico.gd")

class Juego:
	extends Node
	var trafico
	var editor
	var reloj := Reloj.new()
	var pausado := false
	var mundo := TextureRect.new()

class Editor:
	extends RefCounted
	var ciudad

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
		push_error("vía fallida "+str(a)+" "+str(b))
		return -1
	return v.id

func edificio(c: Ciudad,tipo: String,p: Vector2) -> int:
	var o := c.proponer(tipo,p,0.)
	if not o.has("id") or o.get("error","")!="" or not c.confirmar(o):
		push_error("edificio rechazado "+tipo+" "+str(p)+" "+str(o.get("error",o)))
		return -1
	return o.id

## Misma malla T del ensayo de demanda.
func ciudad_prueba(mapa: Mapa) -> Ciudad:
	var c := Ciudad.new(mapa)
	via(c,Vector2(0,20),Vector2(0,180))
	via(c,Vector2(-70,100),Vector2(70,100))
	via(c,Vector2(70,100),Vector2(130,100))
	return c

func poblar_residencial(c: Ciudad) -> void:
	edificio(c,"R01",Vector2(12,55))
	edificio(c,"R02",Vector2(12,75))
	edificio(c,"R01",Vector2(-32,88))
	edificio(c,"R03",Vector2(95,114))
	c.avanzar(21.)

func poblar_completo(c: Ciudad) -> void:
	poblar_residencial(c)
	edificio(c,"C01",Vector2(28,113))
	edificio(c,"P01",Vector2(-14,125))
	edificio(c,"P02",Vector2(-45,88))
	c.avanzar(21.)

func armar(mapa: Mapa,poblar: Callable) -> Array:
	var c := ciudad_prueba(mapa)
	poblar.call(c)
	var t := Transito.new(mapa,28)
	t.desvio = Desvio.new(c)
	var j := Juego.new()
	j.trafico = t
	var e := Editor.new()
	e.ciudad = c
	j.editor = e
	root.add_child(j)
	return [j,c,t,t.desvio]

func _ejecutar() -> void:
	adaptador_circuito()
	adaptador_travesia()
	adaptador_vacio()
	ritmo()
	residencial_exterior()
	compartida()
	panel()
	print("DIAGNOSTICO_OK" if fallos==0 else "DIAGNOSTICO_FALLOS %d"%fallos)
	quit(1 if fallos>0 else 0)

func adaptador_circuito() -> void:
	var a := armar(Mapa.new(777,Mapa.HISTORICO),poblar_completo)
	var j: Juego = a[0]
	var t: Transito = a[2]
	var ad := Datos.new()
	ad.montar(j)
	for i in 4:
		ad.paso(.3)
	for i in 4:
		t.avanzar(Transito.PASO)
	ad.paso(.3)
	ad.paso(.3)
	var d: Dictionary = ad.datos()
	var f: Dictionary = d.flota
	comprobar(f.total==t.flota.size() and f.total>0,"flota total real")
	comprobar(f.circulando+f.detenidos+f.estacionados+f.reserva==f.total,"circulando, detenidos, estacionados y reserva suman la flota")
	comprobar(f.reserva==0,"circuito sin reserva externa")
	comprobar(f.urbanos>=0 and f.interurbanos==f.total-f.urbanos,"reparto urbano/interurbano")
	comprobar(not f.categorias.is_empty(),"distribución por categoría")
	var r: Dictionary = d.red
	comprobar(r.carriles>0,"la red vial informa sus carriles")
	comprobar(r.has("motivos"),"la red agrupa motivos de rechazo")
	var dm: Dictionary = d.demanda
	comprobar(dm.accesibles.total==7,"siete edificios accesibles en el panel")
	comprobar(dm.accesibles.residencia==4 and dm.accesibles.comercio==1 and dm.accesibles.servicio==2,"accesibles por clase")
	comprobar(dm.pendientes>=0 and dm.atendidas!=null and dm.atendidas>=0,"atendidas integrada con valor real")
	comprobar(dm.has("franja") and dm.has("espera_media") and dm.has("motivos"),"demanda con motivos, franja y esperas")
	comprobar(d.tick.is_empty() or d.tick.has("plan"),"tick del desvío disponible tras avanzar")
	j.free()

func adaptador_travesia() -> void:
	var a := armar(Mapa.new(555,Mapa.TRAVESIA),poblar_residencial)
	var j: Juego = a[0]
	var t: Transito = a[2]
	var ad := Datos.new()
	ad.montar(j)
	for i in 6:
		ad.paso(.3)
	var f: Dictionary = ad.datos().flota
	comprobar(f.reserva!=null and f.reserva>=0 and f.reserva<=f.total,"reserva externa en modo línea")
	j.free()

func adaptador_vacio() -> void:
	var mapa := Mapa.new(888,Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var t := Transito.new(mapa,12)
	t.desvio = Desvio.new(c)
	var j := Juego.new()
	j.trafico = t
	var e := Editor.new()
	e.ciudad = c
	j.editor = e
	root.add_child(j)
	var ad := Datos.new()
	ad.montar(j)
	ad.paso(.3)
	var d: Dictionary = ad.datos()
	comprobar(d.flota.total==t.flota.size(),"flota sin ciudad poblada")
	comprobar(d.demanda.accesibles.total==0,"sin edificios accesibles")
	comprobar(d.demanda.pendientes==0,"sin solicitudes en ciudad vacía")
	j.free()

func ritmo() -> void:
	var a := armar(Mapa.new(777,Mapa.HISTORICO),poblar_residencial)
	var j: Juego = a[0]
	var ad := Datos.new()
	ad.montar(j)
	for i in 40:
		ad.paso(.01)
	comprobar(ad.actualizado==1,"40 llamadas de 10 ms producen una sola muestra")
	for i in 30:
		ad.paso(.01)
	comprobar(ad.actualizado==2,"el cuarto de segundo acumulado produce la siguiente muestra")
	# En pausa el reloj de demanda no avanza.
	j.pausado = true
	var cola := ad.demanda.cola.size() if ad.demanda else -1
	for i in 40:
		ad.paso(.3)
	comprobar(ad.demanda==null or ad.demanda.cola.size()==cola,"en pausa no se generan viajes nuevos")
	j.free()

func residencial_exterior() -> void:
	var a := armar(Mapa.new(777,Mapa.HISTORICO),poblar_residencial)
	var j: Juego = a[0]
	var ad := Datos.new()
	ad.montar(j)
	for i in 80:
		j.trafico.avanzar(0.25,12.)
		ad.paso(.25)
	var d: Dictionary = ad.datos()
	var dm: Dictionary = d.demanda
	comprobar(dm.pendientes>0 or dm.generadas>0,"la población residencial genera demanda")
	# Fase 4B.2: una población exclusivamente residencial sí alcanza el
	# exterior mediante portales (trabajo, compras, visitas, regresos).
	var local := 0
	var exterior := 0
	var motivos := {}
	for s: Dictionary in ad.demanda.cola:
		motivos[s.motivo] = true
		if s.origen<0 or s.destino<0:
			exterior += 1
		else:
			local += 1
	comprobar(local>0,"la demanda local entre viviendas se conserva")
	comprobar(exterior>0,"la población residencial alcanza el exterior")
	comprobar(motivos.has("laboral") or motivos.has("compras")
		or motivos.has("visita") or motivos.has("regreso"),
		"hay motivos de ida y vuelta al exterior")
	j.free()

func compartida() -> void:
	var a := armar(Mapa.new(777,Mapa.HISTORICO),poblar_completo)
	var j: Juego = a[0]
	var c: Ciudad = a[1]
	var ad := Datos.new()
	ad.montar(j)
	for i in 4:
		ad.paso(.3)
	comprobar(ad.datos().demanda.estimada==false,"el adaptador usa la instancia compartida de desvio sin estimar")
	var externa := Demanda.new(c)
	ad.compartir(externa)
	for i in 4:
		ad.paso(.3)
	comprobar(ad.demanda==externa,"el adaptador usa la instancia compartida")
	comprobar(ad.datos().demanda.estimada==false,"la demanda compartida no es estimación")
	comprobar(ad.datos().demanda.accesibles.total==7,"la instancia compartida informa accesibles")
	j.free()

func panel() -> void:
	var a := armar(Mapa.new(777,Mapa.HISTORICO),poblar_completo)
	var j: Juego = a[0]
	var p := Diagnostico.new()
	root.add_child(p)
	var img := Image.create(8,8,false,Image.FORMAT_RGBA8)
	img.fill(Color.GRAY)
	j.mundo.texture = ImageTexture.create_from_image(img)
	p.montar(j)
	p.hide()
	for i in 8:
		p.datos.paso(.3)
	p._pintar()
	comprobar(p.secciones.size()==5,"el panel tiene cinco secciones")
	comprobar(p.secciones["Flota"].text.contains("circulando"),"sección flota con datos")
	comprobar(p.secciones["Demanda urbana"].text.contains("atendida"),"demanda muestra atendida real")
	comprobar(not p.secciones["Demanda urbana"].text.contains("Estimación"),"no hay etiqueta de estimación")
	comprobar(p.secciones["Estacionamiento"].text.contains("Comisaría P02"),"sección estacionamiento presente")
	comprobar(p.secciones["Demanda urbana"].text.contains("Franja"),"sección demanda con franja")
	comprobar(p.secciones["Red vial"].text.contains("carriles"),"sección red con carriles")
	# Plegado de secciones y del panel completo.
	var b: Button = p.cuerpo.get_child(0)
	var estado: bool = p.secciones["Flota"].visible
	b.pressed.emit()
	comprobar(p.secciones["Flota"].visible!=estado,"la sección de flota se pliega")
	b.pressed.emit()
	comprobar(p.secciones["Flota"].visible==estado,"la sección de flota se despliega")
	p._alternar()
	comprobar(not p.scroll.visible,"el panel completo se pliega")
	p._alternar()
	comprobar(p.scroll.visible,"el panel completo se despliega")
	p.free()
	j.free()
