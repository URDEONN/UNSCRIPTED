extends "res://scenes/main/rural.gd"
## Reconoce los casos con las mismas capas y controles que el Barrio.

const CasosViales = preload("res://scenes/02e_vial/casos.gd")
const TRASLADO_MANUAL := Vector2(-70, -164)
const FOCO_ENCUENTRO := CasosViales.ENCUENTRO
const TRASLADO_LAZO := Vector2(-45, 40)
const TRASLADO_ESE := Vector2(75, 0)
const VISTAS := [
	["Cruces próximos", FOCO_ENCUENTRO, 76.0, 0.0, 79.0],
	["Vista aérea", Vector2(1, 63), 117.0, -9.0, 61.0],
	["Trazado manual", Vector2(-86, 84) + TRASLADO_MANUAL, 77.0, 0.0, 76.0],
	["Vía prediseñada", Vector2(-86, 84), 100.0, 0.0, 76.0],
	["Lazo cerrado", CasosViales.LAZO + TRASLADO_LAZO, 67.0, 0.0, 76.0],
	["Curva en S", CasosViales.ESE + TRASLADO_ESE + Vector2(0, 16), 104.0, 0.0, 76.0],
	["Cruce", Vector2(2, 55), 31.0, -12.0, 66.0],
	["Pendiente", Vector2(122, 42), 37.0, -36.0, 36.0],
]

var _controles_viales := HBoxContainer.new()


func _ready() -> void:
	super._ready()
	if not CasosViales.manual(editor.ciudad, TRASLADO_MANUAL) or not CasosViales.probetas(editor.ciudad, TRASLADO_LAZO, TRASLADO_ESE):
		return
	if not CasosViales.encuentro(editor.ciudad, FOCO_ENCUENTRO):
		return
	_montar_controles_viales()
	_enfocar(0)
	print("LABORATORIO_VIAL_OK ", editor.ciudad.vias.size())


func _montar_controles_viales() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 2
	add_child(capa)
	var margen := MarginContainer.new()
	margen.position = Vector2(12, 12)
	capa.add_child(margen)
	var fondo := PanelContainer.new()
	margen.add_child(fondo)
	fondo.add_child(_controles_viales)
	for indice in VISTAS.size():
		var boton := Button.new()
		boton.text = VISTAS[indice][0]
		boton.focus_mode = Control.FOCUS_NONE
		boton.pressed.connect(_enfocar.bind(indice))
		_controles_viales.add_child(boton)
	var luz := Button.new()
	luz.text = "Noche"
	luz.focus_mode = Control.FOCUS_NONE
	luz.toggle_mode = true
	luz.toggled.connect(_luz_vial.bind(luz))
	_controles_viales.add_child(luz)


func _enfocar(indice: int) -> void:
	if trafico.conductor:
		_abandonar()
	camara.make_current()
	camara.seguimiento = -1
	var vista: Array = VISTAS[indice]
	var punto: Vector2 = vista[1]
	camara.foco = mapa.lugar(punto.x, punto.y)
	_foco_altura = camara.foco.y
	camara.size = vista[2]
	camara.objetivo = vista[2]
	camara.giro = vista[3]
	camara.angulo = vista[4]
	camara.actualizar()
	editor.mobiliario.actualizar_lod_d3(camara.foco, camara.size)
	actualizar_faros()


func _luz_vial(noche: bool, boton: Button) -> void:
	boton.text = "Día" if noche else "Noche"
	hora_temporal = 22.0 if noche else 13.0
	reloj.fijar_hora(int(hora_temporal))
	_solar()
	actualizar_faros()
