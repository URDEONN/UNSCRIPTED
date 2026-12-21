extends "res://tests/toma_urbana.gd"
const CARPETA := DIR+"captures/"

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	generar.call_deferred()

func foto(nombre: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	if imagen.is_empty() or imagen.save_png(CARPETA+nombre+".png")!=OK:
		push_error(nombre)
		quit(3)

func generar() -> void:
	await cargar("main/rural",Vector2i(1280,720))
	await foto("01_rural")
	e.abrir()
	await foto("02_editor")
	e.elegir(1)
	await foto("03_barra")
	e.cuadricula()
	e.prever(Vector2(14.3,8.9))
	await foto("03_cuadricula")
	e.cuadricula()
	e.elegir(3)
	await foto("04_catalogo")
	e.elegir(4)
	await foto("05_comercio")
	e.elegir(3)
	e.prever(Vector2(-21,-4))
	if e.propuesta.error:
		push_error(e.propuesta.error)
	await foto("06_valida")
	e.alternar()
	e.prever(Vector2(0,3))
	if not e.propuesta.error:
		push_error("Debe rechazar la carretera")
	await foto("07_invalida")
	e.alternar()
	e.abrir()
	Barrio.calles(c)
	e.obras.refrescar()
	enfocar(Vector2(0,26),39,16)
	await foto("08_recta")
	enfocar(Vector2(-79,84),62,-16)
	await foto("09_curva")
	enfocar(Vector2(74,55),31)
	await foto("10_T")
	enfocar(Vector2(2,55),34,27)
	await foto("11_cruce")
	enfocar(Vector2(0,3),40,14)
	await foto("12_desvio")
	enfocar(Vector2(2,55),94)
	await foto("22_antes")
	Barrio.poblar(c)
	e.obras.refrescar()
	await foto("23_despues")
	enfocar(Vector2(38,52),49,24,39)
	await foto("26_parcial")
	e.abrir()
	e.elegir(2)
	enfocar(Vector2(80,37),55)
	await foto("25_parcelas")
	e.abrir()
	acabar()
	root.size = Vector2i(1920,1080)
	var mas := casa("R01")
	for o: Dictionary in c.objetos.values():
		if o.clase=="obra" and o.pendiente>mas.pendiente:
			mas = o
	retrato(mas,-25,24)
	await foto("20_pendiente")
	for i in 5:
		mas.tiempo = i*c.duracion/4
		c.actualizar(mas)
		await foto("24_etapa_%d"%(i+1))
		if i==1:
			await foto("21_cimiento")
	var n := 13
	for tipo: String in c.MODELOS:
		var o := casa(tipo)
		retrato(o)
		await foto("%d_%s"%[n,tipo])
		retrato(o,155,47)
		await foto("%d_%s_reverso"%[n,tipo])
		n += 1
	enfocar(Vector2(0,53),91,-13,47)
	await foto("27_barrio")
	enfocar(Vector2(1,55),118,6,65)
	await foto("28_aerea")
	retrato(casa("R03"),-22,22,12)
	await foto("29_occlusion")
	retrato(casa("R03"),8,34,13)
	await foto("29_porche")
	j.panel.show()
	j.estadisticas()
	await foto("31_diagnostico")
	j.panel.hide()
	enfocar(Vector2.ZERO,54)
	await foto("32_comparacion")
	await cargar("laboratories/UrbanLab",Vector2i(1600,900))
	e.abrir()
	j.patron.enfocar()
	await foto("30_escala")
	j.patron.enfocar()
	await foto("30_escala_aerea")
	j.patron.enfocar()
	e.abrir()
	e.guias.show()
	e.red()
	await foto("33_urbanlab")
	print("GALERIA_OK")
	quit()
