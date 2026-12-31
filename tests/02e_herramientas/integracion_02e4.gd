extends SceneTree

const Barrio = preload("res://scenes/02e_arquitectura/Barrio02E3.tscn")
const Gestor = preload("res://world/urbanismo/herramientas/gestor_herramientas_construccion.gd")
const Motor = preload("res://simulation/vehicles/conduccion.gd")
const SALIDA := "res://captures/02e4_integracion/"
const PORTON := Vector2(-14, 61)

var fallos := 0
var motor: RefCounted


func _initialize() -> void:
	probar.call_deferred()


func probar() -> void:
	root.size = Vector2i(1280, 720)
	var demo := Barrio.instantiate()
	root.add_child(demo)
	current_scene = demo
	var juego: Node = demo.barrio_escena
	juego.controlado = true
	motor = Motor.new(juego.mapa, 0, 0,
		Transform3D(Basis.IDENTITY, Vector3(PORTON.x, juego.mapa.altura(PORTON.x, PORTON.y), PORTON.y)),
		0.0, Callable(), {}, juego.editor.ciudad)
	var editor: Node = juego.editor
	var gestor: Gestor = juego.gestor_herramientas
	var cierres: Node = juego.constructor_cierres
	var arq: Node = editor.integrador_arq
	var partida: Node = juego.menu
	juego.camara.foco = Vector3(-9, 0, 58)
	juego.camara.size = 57
	juego.camara.objetivo = 57
	juego.camara.actualizar()
	await process_frame

	editor.abrir()
	comprobar(gestor.herramienta_activa() == Gestor.VIAL, "B activa la herramienta urbana")
	editor.elegir_desde_barra(editor.URBANO)
	var boton_cierres: Button
	for control: Node in editor.subbarra.get_children():
		if control is Button and control.text == "Cierres":
			boton_cierres = control
			break
	if not comprobar(boton_cierres != null, "La barra urbana ofrece Cierres"):
		quit(1)
		return
	boton_cierres.pressed.emit()
	comprobar(gestor.herramienta_activa() == Gestor.CIERRES and cierres.esta_activo(), "El constructor recibe el control del mundo")
	var parcela := {id = 77, p = Vector2(-14, 56), tam = Vector2(12, 10), giro = 0.0}
	var opciones := {item = "muro_ladrillo_fiscal", lados = ["frente"], distancia = 0.0}
	comprobar(cierres.cercar_parcela(parcela, opciones).size() == 1, "El constructor crea un tramo")
	cierres.elegir_item("porton_doble")
	comprobar(cierres._colocar_acceso(PORTON), "El portón se integra al tramo")
	comprobar(partida.cambios and juego.mundo_construido(), "La construcción se reconoce como cambio de partida")
	comprobar(not hueco_libre(juego), "El portón cerrado bloquea el índice de conducción")
	await capturar("01_cierres")

	comprobar(cierres.alternar_acceso_cercano(PORTON), "Se puede abrir el portón próximo")
	var limite := Time.get_ticks_msec() + 1500
	while not hueco_libre(juego) and Time.get_ticks_msec() < limite:
		await process_frame
	comprobar(hueco_libre(juego), "El vano abierto libera el índice de conducción")
	cierres.cerrar()
	comprobar(gestor.herramienta_activa() == Gestor.VIAL and not cierres.esta_activo(), "Cerrar regresa a la barra urbana")

	arq.abrir_casa_personalizada()
	comprobar(gestor.herramienta_activa() == Gestor.ARQUITECTURA and arq.esta_activo(), "Casa propia toma el control del mundo")
	var flujo: int = arq.modo_actual
	partida.show()
	comprobar(gestor.herramienta_activa().is_empty(), "El menú suspende arquitectura")
	partida.hide()
	comprobar(gestor.herramienta_activa() == Gestor.ARQUITECTURA and arq.modo_actual == flujo,
		"El flujo arquitectónico se conserva al cerrar el menú")
	await capturar("02_arquitectura")
	arq.cerrar_todo()
	comprobar(gestor.herramienta_activa() == Gestor.VIAL, "Cerrar arquitectura devuelve el control a la barra")

	var contrato: RefCounted = partida.almacen.mundo
	var instantanea: Dictionary = contrato.capturar(juego, "0123456789abcdef0123456789abcdef", "Prueba integrada", 1700000000)
	var estado: Dictionary = instantanea.herramientas_construccion.herramientas
	comprobar(estado.has_all([String(Gestor.VIAL), String(Gestor.CIERRES), String(Gestor.ARQUITECTURA)]),
		"El guardado incluye los tres módulos")
	var preparada: Dictionary = contrato.preparar(instantanea)
	if not comprobar(not preparada.is_empty(), "El guardado integrado es compatible con el lector"):
		quit(1)
		return
	juego.generar()
	comprobar(int(cierres.info().cierres) == 0 and juego.editor.ciudad.cajas_cierres.is_empty(), "Un mundo nuevo parte con cercos vacíos")
	juego.restaurar(preparada)
	comprobar(int(cierres.info().cierres) == 1 and int(cierres.info().puertas) == 1, "La recarga recupera un tramo y un portón")
	comprobar(juego.editor.ciudad.viviendas_personalizadas.size() == 10, "La recarga conserva las diez viviendas")
	limite = Time.get_ticks_msec() + 1500
	while not hueco_libre(juego) and Time.get_ticks_msec() < limite:
		await process_frame
	comprobar(hueco_libre(juego), "El portón conserva la apertura tras la recarga")
	print("INTEGRACION_02E4 fallos=", fallos)
	quit(0 if fallos == 0 else 1)


func hueco_libre(juego: Node) -> bool:
	var caja: Variant = motor.Caja.new(PORTON, Vector2.DOWN, Vector2(1.1, 0.8))
	caja.base = juego.mapa.altura(PORTON.x, PORTON.y)
	caja.altura = 1.45
	return motor.puede_colocar(caja)


func capturar(nombre: String) -> void:
	if not "captura" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA))
	var destino := SALIDA + nombre + ".png"
	comprobar(root.get_texture().get_image().save_png(destino) == OK, "Captura " + destino)


func comprobar(condicion: bool, texto: String) -> bool:
	if not condicion:
		fallos += 1
	print("OK " if condicion else "FALLO ", texto)
	return condicion
