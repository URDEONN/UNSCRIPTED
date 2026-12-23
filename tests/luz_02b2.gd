extends "res://tests/perfil_02b.gd"
var fallos := 0

func exigir(valor: bool,caso: String) -> void:
	if not valor:
		push_error(caso)
		fallos += 1

func instante(h: float) -> void:
	j.reloj.segundos = j.reloj.SEGUNDOS_DIA*h/24.
	j.ciclo()

func ejecutar() -> void:
	carpeta = "res://.local/"
	await cargar()
	j.menu.aviso.hide()
	var coche := j.flota.coches[0]
	var p := coche.position
	enfocar(Vector2(p.x,p.z),37.,-20.)
	for h: int in [6,12,18,23]:
		instante(h)
		await foto("solar_%02d"%h)
		exigir(j.faros==(h!=12),"automatismo")

	exigir(j.flota.proyectores.size()>0 and j.flota.proyectores.size()<=j.flota.LIMITE_FAROS,"presupuesto de faros")
	# Mantener la emisión en la chapa y variar sólo la luz proyectada.
	var con := root.get_texture().get_image()
	j.flota.proyectar(j.trafico,j.camara.foco,j.camara.size,false)
	await foto("sin_haz")
	var sin := root.get_texture().get_image()
	var iluminados := 0
	for y in range(0,con.get_height(),2):
		for x in range(0,con.get_width(),2):
			if con.get_pixel(x,y).get_luminance()-sin.get_pixel(x,y).get_luminance()>.025:
				iluminados += 1
	print("HAZ muestras iluminadas ",iluminados," proyectores ",j.flota.proyectores.size())
	exigir(iluminados>180,"el haz debe iluminar el entorno")
	instante(12)
	await medir("dia")
	j.reiniciar()
	instante(23)
	j.modo_faros = 0
	j.actualizar_faros()
	await medir("noche_sin_faros")
	j.reiniciar()
	instante(23)
	j.modo_faros = 2
	j.actualizar_faros()
	await medir("noche_faros")
	for factor: int in [3,5]:
		j.reiniciar()
		instante(23)
		j.mando_tiempo.velocidades[factor].pressed.emit()
		await medir("noche_x%d"%factor,true)
		exigir(is_equal_approx(j.tiempo,4.*factor),"tiempo acelerado")
	j.mando_tiempo.velocidades[1].pressed.emit()
	for tam: Vector2i in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = tam
		j.mando_tiempo.actualizar()
		await foto("reloj_"+str(tam.x))
		exigir(Rect2(Vector2.ZERO,Vector2(tam)).encloses(j.mando_tiempo.get_global_rect()),"reloj fuera de la ventana")
	for semilla: int in [37127,42]:
		j.semilla = semilla
		j.generador = j.Comarca.ACTUAL
		j.generar()
		enfocar(Vector2.ZERO,125.,-12.)
		await foto("campo_"+str(semilla))
		j.menu.nuevo_mundo()
		j.menu._previsualizar()
		await foto("mapa_"+str(semilla))
		j.menu.reanudar()
	if not fallos:
		print("LUZ_02B2_OK")
	quit(int(fallos>0))
