extends Node
## Envoltorio jugable del Barrio REAL de UNSCRIPTED con multitudes de Humanos V1 (Sprint 03A.1).
## Instancia `res://scenes/main/rural.tscn` intacta (terreno, vegetación, asfalto, veredas,
## viviendas procedurales/personalizadas, vehículos reales, iluminación, ciclo día/noche,
## conducción, editor B y guardado/carga) y acopla IntegradorMultitudes + PanelMultitudes.

const RuralEscena := preload("res://scenes/main/rural.tscn")
const IntegradorMultitudes := preload("res://simulation/peatones/integrador_multitudes.gd")
const PanelMultitudes := preload("res://rendering/diagnostico_peatonal/panel_multitudes.gd")

var rural: Node = null
var integrador: IntegradorMultitudes = null
var panel: PanelMultitudes = null

var _poblacion: int = 50
var _mostrar_panel: bool = false
var _mostrar_diag: bool = false
var _noche: bool = false


func _ready() -> void:
	_leer_args_cli()
	rural = RuralEscena.instantiate()
	rural.set("barrio", true)
	rural.set("integracion", true)
	add_child(rural)

	# Esperar un frame a que rural._ready() complete el montaje del barrio y equipamiento.
	call_deferred("_montar_multitudes")


func _montar_multitudes() -> void:
	if rural == null:
		return
	# Asegurar paradero y semáforo en la calle principal si no se pasó barrio-02c por CLI.
	var ciudad: Variant = rural.editor.ciudad if ("editor" in rural and rural.editor != null) else null
	if ciudad != null and ciudad.mobiliario.is_empty() and rural.has_method("_equipar_recorrido"):
		rural.call("_equipar_recorrido")
		if "obras" in rural.editor and rural.editor.obras != null:
			rural.editor.obras.refrescar()

	if _noche and rural.has_method("iluminar"):
		rural.set("hora", 4)
		rural.call("iluminar")

	integrador = IntegradorMultitudes.new()
	integrador.name = "IntegradorMultitudes"
	add_child(integrador)
	integrador.vincular_mundo(rural, _poblacion)
	if _mostrar_diag:
		integrador.establecer_diagnostico_visible(true)

	panel = PanelMultitudes.new()
	panel.name = "PanelMultitudes"
	var capa_ui: Node = rural.get("interfaz") if "interfaz" in rural else self
	capa_ui.add_child(panel)
	panel.vincular(integrador)
	if _mostrar_panel:
		panel.alternar_panel(true)

	print("BARRIO_MULTITUDES_03A1_OK poblacion=%d" % _poblacion)


func _leer_args_cli() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--poblacion="):
			_poblacion = clampi(int(arg.substr("--poblacion=".length())), 0, 500)
		elif arg == "--mostrar-panel":
			_mostrar_panel = true
		elif arg == "--mostrar-diag":
			_mostrar_diag = true
		elif arg == "--noche":
			_noche = true
