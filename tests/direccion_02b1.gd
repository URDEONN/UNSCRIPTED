extends SceneTree
## Perfiles, rutas completas y edición con tráfico. Semilla común de los ensayos urbanos.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const PERFILES := [
	["Calle","doble",6.8,9.8],["Calle","unica",3.4,4.9],["Calle","par",6.8,9.8],
	["Ruta","doble",7.4,11.4],["Ruta","par",7.4,11.4],["Ruta","clasica",6.8,6.8],
	["Tierra","doble",6.8,6.8],["Tierra","unica",3.4,3.4],["Tierra","par",6.8,6.8]]
var fallos := 0
var verificaciones := 0
var mapa := Ciudad.Mapa.new(37127)

func exigir(ok: bool,etiqueta: String) -> void:
	verificaciones += 1
	if not ok:
		fallos += 1
		push_error(etiqueta)

func _initialize() -> void:
	perfiles()
	conversiones()
	circuito()
	isla()
	if not fallos:
		print("DIRECCION_02B1_OK verificaciones ",verificaciones)
	quit(int(fallos>0))

func perfiles() -> void:
	for datos: Array in PERFILES:
		var tipo: String = datos[0]
		var perfil: String = datos[1]
		var titulo := tipo+" "+perfil
		for control: Vector2 in [Vector2.INF,Vector2(0,73)]:
			var c := Ciudad.new(mapa)
			var v := c.trazar(Vector2(0,43),Vector2(30,73),tipo,control,false,perfil)
			exigir(c.confirmar(v),"D01–07 "+titulo+" "+v.error)
			exigir(is_equal_approx(v.calzada,datos[2]) and is_equal_approx(v.ancho,datos[3]),"D08–09 "+titulo)
			var carriles := []
			for carril: Dictionary in c.red.carriles.values():
				if carril.via:
					carriles.append(carril)
					exigir(carril.signo==1 or perfil in ["doble","clasica"],"D10 sentido "+titulo)
					exigir((carril.inverso=="")== (perfil in ["unica","par"]),"D11 retorno "+titulo)
					exigir(c.red.compatible(carril.id,5)==(tipo=="Ruta"),"D28 camión "+titulo)
			exigir(carriles.size()==(1 if perfil=="unica" else 2),"Número de pistas "+titulo)
			if perfil=="par":
				var p: Vector2 = carriles[0].eje.sample_baked(0.)
				var q: Vector2 = carriles[1].eje.sample_baked(0.)
				exigir(absf(p.distance_to(q)-v.calzada*.5)<.01,"D12 ejes independientes")
			exigir(c.red.errores.is_empty(),"Topología "+titulo)
	exigir(Ciudad.perfil_vial("Ruta","unica").is_empty(),"Sin carretera de una pista")
	exigir(Ciudad.perfil_vial("Calle","doble",true).is_empty(),"Sin inversión de una calle bidireccional")

func conversiones() -> void:
	var c := Ciudad.new(mapa)
	exigir(c.confirmar(c.trazar(Vector2(0,3),Vector2(0,83))),"Calle inicial")
	var eje: Curve2D = c.vias[1].curva
	var par := c.convertir(1,"Calle","par")
	exigir(not par.aviso.is_empty() and c.red.avisos.is_empty(),"Prever pérdida de retorno sin modificar la red")
	exigir(c.confirmar(par) and c.vias[1].curva==eje and c.siguiente==2,"D15 doble a par")
	exigir(c.confirmar(c.convertir(1,"Calle","par",true)),"D13 invertir vía libre")
	exigir(c.vias[1].sentidos==[-1,-1] and c.historial.size()==3,"Un solo paso de historial por conversión")
	c.revertir()
	exigir(c.vias[1].sentidos==[1,1] and c.futuros.size()==1,"D24 deshacer")
	c.revertir(true)
	exigir(c.vias[1].sentidos==[-1,-1],"D25 rehacer")
	exigir(c.confirmar(c.convertir(1,"Calle","doble")) and c.red.avisos.is_empty(),"D16 par a doble")
	exigir(c.confirmar(c.convertir(1,"Calle","unica")),"Reducir perfil")
	exigir(c.confirmar(c.convertir(1,"Ruta","par")) and c.vias[1].berma==2.,"D17 ampliar con espacio")
	exigir(c.confirmar(c.convertir(1,"Calle","unica")),"Preparar prueba de parcela")
	var solar := c.proponer("Solar",Vector2(9,55),0.,false,Vector2(10,10))
	exigir(c.confirmar(solar),"Solar pendiente "+solar.error)
	var grande := c.convertir(1,"Calle","doble")
	exigir(not c.confirmar(grande) and grande.error.contains("parcela") and c.vias[1].ancho==4.9,"D18 invasión de parcela")
	c.demoler(solar.id)
	var casa := c.proponer("R01",Vector2(12,55),PI*.5,false)
	exigir(c.confirmar(casa),"Casa en el margen "+casa.error)
	exigir(c.confirmar(c.trazar(Vector2(19,30),Vector2(19,75),"Calle",Vector2.INF,false,"unica")),"Calle trasera")
	grande = c.convertir(c.siguiente-1,"Ruta","doble")
	exigir(not c.confirmar(grande) and grande.error.contains("edificio") and c.objetos.has(casa.id),"D18 invasión de edificio")

func circuito() -> void:
	var c := Ciudad.new(mapa)
	var origen := Vector2i(0,3)
	var final: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-68,7))
	exigir(c.confirmar(c.trazar(Vector2(origen),Vector2(0,55),"Calle",Vector2.INF,false,"unica")),"D20 vía incompleta")
	var entrada := c.red.rural(origen,true,1)
	exigir(c.red.avisos.has(1) and c.red.caminos(entrada,0,1).is_empty(),"D19 sin retorno")
	exigir(c.confirmar(c.trazar(Vector2(0,55),Vector2(-68,55),"Calle",Vector2.INF,false,"par")),"D21 tramo de dos pistas")
	exigir(c.confirmar(c.trazar(final,Vector2(-68,55),"Tierra",Vector2.INF,false,"unica",true)),"D21 retorno invertido")
	exigir(c.red.inaccesibles.is_empty() and c.red.accesos.size()==2,"D22 entrada y salida diferenciadas")
	# La nueva salida divide el tramo rural de origen.
	entrada = c.red.rural(origen,true,1)
	var rutas := c.red.caminos(entrada,0,1)
	exigir(rutas.size()==2,"D12 planes de ambas pistas")
	for ruta: Array in rutas:
		for i in range(1,ruta.size()):
			exigir(c.red.conectores.has(ruta[i-1]+">"+ruta[i]),"D11 solo conectores reales")
	exigir(c.red.caminos(entrada,5,1).is_empty(),"D28 camión no compatible")
	c.red.cierres[2] = true
	c.red.conectividad()
	exigir(c.red.caminos(entrada,0,1).is_empty() and c.red.avisos.has(2),"D29 cierre")
	if rutas.size()==2:
		exigir(not c.red.desde_carril(rutas[0][2],0,1).is_empty(),"D29 salida de ocupante")
	c.red.cierres.clear()
	c.red.conectividad()
	exigir(c.confirmar(c.convertir(2,"Calle","par",true)) and c.red.caminos(entrada,0,1).is_empty(),"D23 invalidación")
	c.revertir()
	exigir(c.red.caminos(entrada,0,1).size()==2,"D24 restitución de alternativas")
	var t := Transito.new(mapa)
	t.desvio = Transito.Desvio.new(c)
	var d := t.desvio
	var propuesta := c.convertir(2,"Calle","par",true)
	var pistas := {}
	var protegido := false
	for i in 3600:
		t.avanzar(Transito.PASO)
		for v in d.urbanos.values():
			var tramo: Dictionary = v.tramos[v.indice]
			if tramo.via!=2 or not tramo.g.is_empty():
				continue
			pistas[tramo.id] = true
			if not protegido:
				exigir(not c.confirmar(propuesta) and propuesta.error==Ciudad.OCUPADA,"D14 ocupación desde la propuesta")
				exigir(c.convertir(2,"Calle","par",true).error==Ciudad.OCUPADA,"D14 ocupación inicial")
				c.demoler(2)
				exigir(c.vias.has(2),"D30 impedir demolición de vía ocupada")
				c.revertir(true)
				exigir(not c.vias[2].inversa and c.futuros.size()==1,"D25 conservar historial con ocupación")
				protegido = true
	exigir(protegido and d.completos>0 and pistas.size()==2,"D12 uso de ambas pistas")
	print("DIRECCION viajes ",d.viajes," completos ",d.completos," pistas ",pistas.size())

func isla() -> void:
	var c := Ciudad.new(mapa)
	var puntos := [Vector2(-65,50),Vector2(-65,95),Vector2(-25,95),Vector2(-25,50)]
	for i in puntos.size():
		exigir(c.confirmar(c.trazar(puntos[i],puntos[(i+1)%4],"Calle",Vector2.INF,false,"unica")),"Anillo aislado")
	exigir(c.red.avisos.size()==4 and c.red.accesos.is_empty(),"D19 isla sin entrada ni salida")
	for id: String in c.red.inaccesibles:
		exigir(c.red.desde_carril(id,0,1).is_empty(),"D19 no hay salida ficticia")
