extends SceneTree
const Rural = preload("res://scenes/main/rural.gd")
const Auditor = preload("res://tests/auditor_02b2.gd")
var fallos := 0
var j: Rural

func exigir(valor: bool,caso: String) -> void:
	if not valor:
		fallos += 1
		push_error(caso)

func _initialize() -> void:
	probar.call_deferred()

func estado() -> Array:
	var firma := [j.trafico.desvio.completos,j.trafico.reloj,j.editor.ciudad.avance_obras]
	for u in j.trafico.flota:
		firma.append([u.s,u.velocidad,u.recorrido])
	return firma

func prueba(factor: int) -> Array:
	j.mando_tiempo.velocidades[factor].pressed.emit()
	var auditor := Auditor.new(j.trafico)
	var pausas := 0
	var reloj := j.reloj.segundos
	# Un tick por muestra, con el intervalo de cuadro correspondiente al factor.
	for paso in 1800:
		if pausas==0 and not j.trafico.desvio.reservas.is_empty():
			var antes := [j.tiempo,j.reloj.segundos,j.trafico.reloj,j.trafico.desvio.reservas.keys()]
			j.mando_tiempo.pausa.pressed.emit()
			j.avanzar_cuadro(1.)
			exigir(antes==[j.tiempo,j.reloj.segundos,j.trafico.reloj,j.trafico.desvio.reservas.keys()],"pausa con reserva")
			j.mando_tiempo.pausa.pressed.emit()
			pausas += 1
		j.avanzar_cuadro(1./(30*factor))
		auditor.comprobar()
	exigir(pausas==1 and auditor.contactos==0 and auditor.saltos==0 and not auditor.infracciones,"movimiento seguro")
	exigir(is_equal_approx(j.reloj.segundos,reloj+60.),"avance de reloj")
	var firma := estado()
	print("TIEMPO factor ",factor," tiempo ",j.tiempo," retornos ",firma[0]," obra ",firma[2]," firma ",hash(firma))
	return firma

func probar_cuadros(factores: Array,referencia: Array) -> void:
	var inicio := j.reloj.segundos
	# A 60 FPS hay cuadros con cero, uno o varios ticks. Los cambios se hacen
	# en límites de segundo mientras progresa la obra y se ocupan los cruces.
	var cambio_en_reserva := false
	for segundo in 60:
		var factor: int = factores[segundo%factores.size()]
		if j.reloj.factor!=factor and not j.trafico.desvio.reservas.is_empty():
			cambio_en_reserva = true
		j.mando_tiempo.velocidades[factor].pressed.emit()
		for i in int(60./factor):
			var instante := j.trafico.reloj
			j.avanzar_cuadro(1./60.)
			if j.trafico.reloj-instante>1.5*j.trafico.PASO:
				var u := j.trafico.flota[0]
				var delta := j.flota.actuales[0].origin.distance_to(j.flota.previas[0].origin)
				exigir(delta<=u.velocidad*j.trafico.PASO+.1 and (u.velocidad<1. or delta>.01),"conservar la penúltima pose")
	exigir(is_equal_approx(j.reloj.segundos,inicio+60.),"reloj a 60 FPS")
	var firma := estado()
	exigir(firma==referencia,"multitick "+str(factores))
	exigir(factores.size()==1 or cambio_en_reserva,"variación durante la reserva")
	print("TIEMPO 60 FPS ",factores," firma ",hash(firma))

func probar_noche() -> void:
	var menu := j.mando_tiempo.hora.get_popup()
	exigir(menu.get_item_text(menu.get_item_index(22)).contains("Noche"),"selector nocturno")
	j.pausado = true
	var antes := [estado(),j.tiempo,j.reloj.factor,j.trafico.desvio.reservas.keys()]
	j.reloj.segundos = j.reloj.SEGUNDOS_DIA*2.5
	menu.id_pressed.emit(22)
	exigir(j.pausado and j.reloj.texto().begins_with("Día 3   22:00") and j.faros,"noche directa en pausa")
	exigir(antes==[estado(),j.tiempo,j.reloj.factor,j.trafico.desvio.reservas.keys()],"hora sin mover tráfico ni obras")
	var p := j.menu.almacen.mundo.capturar(j,j.menu.id,"Noche",1)
	exigir(p.solar.segundos==j.reloj.segundos and p.pausa,"hora y pausa persistentes")
	menu.id_pressed.emit(12)
	exigir(not j.faros and j.reloj.hora()==12.,"luz diurna")
	j.alternar_lab()
	var op: OptionButton = j.lab.campos.hora
	exigir(op.get_item_text(4)=="Noche","opción de F8")
	op.select(4)
	j.aplicar(j.lab.valores())
	exigir(j.ensayo_luz and j.faros and j.reloj.hora()==12.,"noche temporal de F8")
	j.alternar_lab()
	exigir(not j.faros and j.reloj.hora()==12.,"volver al ciclo real")
	j.pausado = false

func probar() -> void:
	j = load("res://scenes/main/rural.tscn").instantiate()
	var raiz := "res://.local/reloj_%d/"%Time.get_ticks_usec()
	j.menu.almacen.raiz = raiz
	j.menu.preferencias = raiz+"opciones.cfg"
	j.lab.archivo = raiz+"lab.cfg"
	root.add_child(j)
	current_scene = j
	j.controlado = true
	var c := j.editor.ciudad
	j.Barrio.expandir(c)
	j.editor.obras.refrescar()
	var a := j.menu.almacen
	var inicial := a.mundo.capturar(j,j.menu.id,"Tiempo",1)
	var referencia := prueba(1)
	for n: int in [2,3,5]:
		j.restaurar(a.mundo.preparar(inicial))
		exigir(prueba(n)==referencia,"misma firma a ×"+str(n))
	for serie: Array in [[1],[2],[3],[5],[1,3,5,2]]:
		j.restaurar(a.mundo.preparar(inicial))
		probar_cuadros(serie,referencia)
	probar_noche()
	j.reloj.segundos = j.reloj.SEGUNDOS_DIA-.05
	j.ciclo()
	j.mando_tiempo.velocidades[2].pressed.emit()
	j.avanzar_cuadro(.05)
	exigir(j.reloj.texto().begins_with("Día 2") and j.faros,"medianoche")
	var ahora := j.reloj.segundos
	var ensayo := j.ajustes()
	ensayo.hora = 3
	ensayo.faros = 0
	j.aplicar(ensayo)
	var temporal := a.mundo.capturar(j,j.menu.id,"Ensayo",1)
	exigir(j.hora==3 and not j.faros,"comparación del laboratorio")
	exigir(temporal.mundo.hora==inicial.mundo.hora and temporal.solar.faros==2 and temporal.solar.segundos==ahora,"ensayo aislado de la partida")
	exigir(ahora==j.reloj.segundos,"ensayo no modifica hora")
	j.ciclo()
	j.avanzar_cuadro(1.)
	exigir(j.reloj.limitada and is_equal_approx(j.reloj.segundos-ahora,.2),"límite de pasos")
	var datos := a.mundo.capturar(j,j.menu.id,"Tiempo",1)
	datos.solar.factor = 75
	exigir(a.mundo.preparar(datos).is_empty(),"factor inválido")
	if not fallos:
		print("TIEMPO_02B2_OK")
	quit(int(fallos>0))
