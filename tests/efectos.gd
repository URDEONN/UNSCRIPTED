extends SceneTree
## Comparaciones A/B sin variar la pose del vehículo, el viento ni el sol.

const Rural = preload("res://scenes/main/rural.gd")
const Datos = preload("res://simulation/vehicles/transito.gd")
const CARPETA := "res://captures/sprint_01/iterations/"
var escena: Rural


func _initialize() -> void:
	_ejecutar.call_deferred()


func _toma(nombre: String) -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	if imagen.save_png(CARPETA+nombre+".png")!=OK:
		push_error("No se pudo guardar "+nombre)
	return imagen


func _ejecutar() -> void:
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	root.size = Vector2i(960,540)
	escena = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(escena)
	current_scene = escena
	escena.set_process_unhandled_input(false)
	escena.configurar_medicion({"modo":"foto","sin_ui":1,"zoom":10,"angulo":49,"giro":-52})
	var v := escena.trafico.flota[0]
	# El líder reduce su velocidad. Conservar el estado lógico de freno obtenido.
	escena.trafico.flota[v.lider].velocidad = 0.
	escena.trafico.avanzar(Datos.PASO)
	if not v.frenando:
		push_error("El líder detenido no activó el freno")
		quit(2)
		return
	escena.camara.foco = escena.trafico.pose(v).origin
	escena.camara.actualizar()
	escena.flota.actualizar(escena.trafico)
	var encendido := await _toma("freno_activo")
	v.frenando = false
	escena.flota.actualizar(escena.trafico)
	var apagado := await _toma("freno_reposo")
	var rojos := 0
	var otros := 0
	for y in encendido.get_height():
		for x in encendido.get_width():
			var cambio := encendido.get_pixel(x,y)-apagado.get_pixel(x,y)
			if cambio.r>.08 and cambio.r>cambio.g:
				rojos += 1
			elif absf(cambio.r)+absf(cambio.g)+absf(cambio.b)>.1:
				otros += 1
	print("FRENO ",rojos," pixeles mas rojos, otros cambios ",otros)
	escena.camara.restaurar()
	escena.bosque.soplar(0.,.52,escena.direccion,1.3)
	var inicio := await _toma("viento_inicio")
	escena.bosque.soplar(2.,.52,escena.direccion,1.3)
	var fin := await _toma("viento_fin")
	var cambia := inicio.get_data()!=fin.get_data()
	print("VIENTO ",cambia)
	quit(0 if rojos>20 and otros<10 and cambia else 3)
