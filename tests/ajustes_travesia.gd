extends "res://tests/ui_02b3.gd"

func probar() -> void:
	await cargar("main/rural",Vector2i(1280,720))
	preparar()
	j.menu.principal()
	j.menu.opciones()
	var op = j.menu.lista.get_child(1)
	op.elegir(2)
	var n: SpinBox = op.contenido.get_child(1).get_child(2)
	n.value = 67
	await foto("ajuste_barra",j.menu)
	j.menu.principal()
	j.menu.reanudar()
	var p := Pref.new()
	p.ruta = j.preferencias.ruta
	p.cargar()
	exigir(p.barra==67,"porcentaje guardado")
	e.abrir()
	await cuadros()
	await pulsar(e.barra.get_child(1))
	await foto("barra_67",e)
	exigir(e.modo==1 and is_equal_approx(e.scale.x,.67),"clic y escala")
	e.abrir()
	var flota := j.trafico
	j.alternar_lab()
	j.lab.sol.value = 22*60
	j.lab.campos.contraste.value = 1.3
	await foto("lab_mantener",j.lab)
	await pulsar(j.lab.mantener)
	exigir(not j.lab.visible and j.ensayo.mantenido and j.hora_temporal==22. and j.trafico==flota,"mantener luz")
	j.alternar_lab()
	exigir(j.lab.sol.value==1320 and is_equal_approx(j.contraste,1.3),"reabrir F8")
	j.lab._restaurar()
	j.lab.seleccionar(2)
	j.lab.campos.escenario.select(1)
	j.lab.campos.escenario.item_selected.emit(1)
	j.lab.campos.densidad_transito.value = 20
	await foto("lab_escenario",j.lab)
	j.lab._mantener()
	exigir(j.mapa.lineal and j.ensayo.mantenido and j.editor.obras.ciudad==e.ciudad,"mantener escenario")
	j.simular(1.)
	exigir(not j.menu.guardar() and j.menu.guardar("Ensayo independiente"),"copia protegida")
	j.alternar_lab()
	j.lab._restaurar()
	j.alternar_lab()
	exigir(j.trafico==flota and e.ciudad==c and not j.mapa.lineal and not j.ensayo.mantenido,"original")
	j.menu.cambios = true
	j.menu.nuevo_mundo()
	j.menu.escenario_nuevo.select(1)
	j.menu._previsualizar()
	await foto("nuevo_travesia",j.menu)
	j.menu.crear_mundo()
	await cuadros()
	j.menu._continuar(false)
	exigir(j.mapa.lineal,"nuevo mundo tras confirmación")
	var abierta := e.ciudad
	var t := j.trafico
	j.alternar_lab()
	j.lab.seleccionar(3)
	j.lab.campos.kmh.value = 75
	j.lab._mantener()
	exigir(j.ensayo.mantenido and j.kmh==75 and j.trafico!=t and j.editor.obras.ciudad==e.ciudad,"ensayo de tráfico")
	j.alternar_lab()
	j.lab._restaurar()
	j.alternar_lab()
	exigir(j.trafico==t and e.ciudad==abierta and j.kmh!=75,"restauración del tráfico")
	print("AJUSTES_TRAVESIA verificaciones ",assertions," fallos ",errores)
	quit(int(errores>0))
