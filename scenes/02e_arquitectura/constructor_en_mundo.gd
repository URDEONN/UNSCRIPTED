extends Node
## Inyector en tiempo de ejecución del constructor arquitectónico 02E-C
## sobre la escena real `res://scenes/main/Barrio02B.tscn`.
##
## NO modifica `rural.gd`, `project.godot`, la barra principal ni ningún archivo compartido.

const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const PanelArq = preload("res://ui/02e_arquitectura/panel_arquitectura.gd")
const Estilo = preload("res://ui/estilo_comarca.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")
const Miniaturas = preload("res://ui/02e_arquitectura/miniaturas_arq.gd")
const Demos = preload("res://world/urbanismo/arquitectura_editor/demos_arq.gd")

var barrio_escena: Node = null
var controlador := Controlador.new()
var panel := PanelArq.new()
var _btn_abrir := Button.new()
var _capa_boton := CanvasLayer.new()


func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main/Barrio02B.tscn")
	barrio_escena = packed.instantiate()
	add_child(barrio_escena)
	_montar_lanzador.call_deferred()


func _montar_lanzador() -> void:
	# Esperar un frame para que `rural.gd` termine de inicializar `mundo`, `camara`, `editor`, `mapa`.
	await get_tree().process_frame
	if not is_instance_valid(barrio_escena):
		return
	var vp: SubViewport = barrio_escena.mundo
	vp.add_child(controlador)
	add_child(panel)
	panel.montar(controlador)
	panel.visible = false
	panel.solicitud_cerrar.connect(cerrar_constructor)
	panel.solicitud_guardar_plano.connect(func(nombre: String) -> void:
		var img: Image = await Miniaturas.capturar_plano(self, controlador.doc, Vector2i(256, 160))
		Planos.guardar_plano(controlador.doc, nombre, img)
		panel.actualizar_lista_planos(Planos.listar_planos())
	)
	panel.solicitud_cargar_plano.connect(func(ruta: String) -> void:
		var res := Planos.cargar_plano(ruta)
		if bool(res["ok"]):
			var ori: Vector3 = controlador.doc["parcela"]["origen_mundo"]
			var giro := float(controlador.doc["parcela"]["giro"])
			var copia := Planos.instanciar_copia(res["documento"], ori, giro)
			if bool(copia["ok"]):
				controlador.cargar_documento(copia["documento"], true)
	)
	panel.solicitud_cargar_demos.connect(func() -> void:
		var ori_prev: Vector3 = controlador.doc["parcela"]["origen_mundo"]
		Demos.construir_y_guardar_todas(controlador, true)
		controlador.doc["parcela"]["origen_mundo"] = ori_prev
		controlador.reconstruir_todo()
		panel.actualizar_lista_planos(Planos.listar_planos())
	)
	panel.actualizar_lista_planos(Planos.listar_planos())
	panel.solicitud_vista_superior.connect(func() -> void:
		barrio_escena.camara.angulo = 84.0
		barrio_escena.camara.actualizar()
	)

	_capa_boton.layer = 19
	add_child(_capa_boton)
	_btn_abrir.text = "Constructor 02E"
	_btn_abrir.theme = Estilo.tema(true)
	Estilo.principal(_btn_abrir)
	_btn_abrir.offset_left = 14.0
	_btn_abrir.offset_top = 64.0
	_btn_abrir.offset_right = 158.0
	_btn_abrir.offset_bottom = 98.0
	_btn_abrir.pressed.connect(abrir_constructor)
	_capa_boton.add_child(_btn_abrir)

	var args := OS.get_cmdline_user_args()
	if "abrir-constructor" in args:
		abrir_constructor()


func _contexto_mundo() -> Dictionary:
	return {
		"mundo": barrio_escena.mundo,
		"camara": barrio_escena.camara,
		"terreno": barrio_escena.mapa,
		"interfaz": panel,
		"proveedor_parcelas": barrio_escena.editor.ciudad,
		"proveedor_accesos": barrio_escena.editor.ciudad,
		"lienzo": barrio_escena.lienzo,
		"material_referencia": barrio_escena.editor.fabrica.material,
	}


func abrir_constructor(origen_opcional := Vector3.INF) -> void:
	var ctx := _contexto_mundo()
	if barrio_escena.editor.esta_abierto if "esta_abierto" in barrio_escena.editor else false:
		barrio_escena.editor.cerrar()
	controlador.activar(ctx)
	# Si existe un solar libre cerca del foco, vincularlo; si no, posicionar parcela frente al foco.
	if origen_opcional != Vector3.INF:
		controlador.nueva_parcela_rect(origen_opcional, 16.0, 20.0, 0.0, "Vivienda en barrio")
	else:
		var foco: Vector3 = barrio_escena.camara.foco
		var solar := controlador.adaptador.buscar_parcela_cercana(Vector2(foco.x, foco.z), 40.0)
		if not solar.is_empty():
			controlador.vincular_parcela_mundo(solar)
		else:
			controlador.nueva_parcela_rect(Vector3(foco.x, barrio_escena.mapa.altura(foco.x, foco.z), foco.z), 16.0, 20.0, 0.0, "Vivienda en barrio")
	panel.visible = true
	_btn_abrir.visible = false


func cerrar_constructor() -> void:
	controlador.desactivar()
	panel.visible = false
	_btn_abrir.visible = true
