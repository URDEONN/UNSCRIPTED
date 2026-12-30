extends Node
## Escena adaptadora que inicia el mundo real (`Barrio02B.tscn`) y abre el flujo nativo
## `CONSTRUIR → CASAS → Casa personalizada` gestionado por `editor.integrador_arq`.

var barrio_escena: Node = null
var _persistir_cambios := true

# Referencias de conveniencia para pruebas existentes (`test_interaccion_v2.gd`).
var controlador: Node:
	get:
		return barrio_escena.editor.integrador_arq.controlador if (barrio_escena != null and barrio_escena.editor != null and barrio_escena.editor.integrador_arq != null) else null
var panel: Node:
	get:
		return barrio_escena.editor.integrador_arq.panel if (barrio_escena != null and barrio_escena.editor != null and barrio_escena.editor.integrador_arq != null) else null
var modo_actual: int:
	get:
		return int(barrio_escena.editor.integrador_arq.modo_actual) if (barrio_escena != null and barrio_escena.editor != null and barrio_escena.editor.integrador_arq != null) else 0


func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main/Barrio02B.tscn")
	barrio_escena = packed.instantiate()
	add_child(barrio_escena)
	await get_tree().process_frame
	if barrio_escena.menu and barrio_escena.menu.aviso:
		barrio_escena.menu.aviso.hide()
	var args := OS.get_cmdline_user_args()
	if "abrir-constructor" in args:
		abrir_selector_parcela()


func abrir_selector_parcela() -> void:
	if barrio_escena != null and barrio_escena.editor != null:
		barrio_escena.editor.integrador_arq.abrir_casa_personalizada()


func abrir_constructor(origen_mundo: Vector3) -> void:
	if barrio_escena == null or barrio_escena.editor == null:
		return
	var ia = barrio_escena.editor.integrador_arq
	ia.controlador.activar(ia._contexto_mundo())
	ia.controlador.nueva_parcela_rect(origen_mundo, 20.0, 22.0, 0.0, "Mi vivienda")
	ia.panel.visible = true
	ia.modo_actual = ia.Modo.CONSTRUYENDO


func editar_vivienda_existente(doc_id: String) -> void:
	if barrio_escena != null and barrio_escena.editor != null:
		barrio_escena.editor.integrador_arq.editar_vivienda(doc_id)


func cerrar_constructor() -> void:
	if barrio_escena != null and barrio_escena.editor != null:
		barrio_escena.editor.integrador_arq.cerrar_todo()
