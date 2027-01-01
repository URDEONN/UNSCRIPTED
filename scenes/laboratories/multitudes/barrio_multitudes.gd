extends Node
## Envoltorio jugable del Barrio REAL de UNSCRIPTED con multitudes de Humanos V1.1 (Sprint 03A.2).
## Instancia `res://scenes/main/rural.tscn` intacta (terreno, vegetación, asfalto, veredas,
## viviendas procedurales/personalizadas, vehículos reales, iluminación, ciclo día/noche,
## conducción, editor B y guardado/carga) y acopla IntegradorMultitudes + PanelMultitudes.
## Soporta modos interactivos de prueba: --modo-multitudes, --modo-cruces, --modo-expansion, --modo-zoom.

const RuralEscena := preload("res://scenes/main/rural.tscn")
const IntegradorMultitudes := preload("res://simulation/peatones/integrador_multitudes.gd")
const PanelMultitudes := preload("res://rendering/diagnostico_peatonal/panel_multitudes.gd")

var rural: Node = null
var integrador: IntegradorMultitudes = null
var panel: PanelMultitudes = null

var _poblacion: int = 50
var _velocidad: int = 1
var _mostrar_panel: bool = false
var _mostrar_diag: bool = false
var _noche: bool = false
var _modo_escenario: String = "barrio"
var _zoom_auto_t: float = 0.0
var _zoom_ciclo: int = 0


func _ready() -> void:
	_leer_args_cli()
	rural = RuralEscena.instantiate()
	rural.set("barrio", true)
	rural.set("integracion", true)
	add_child(rural)

	call_deferred("_montar_multitudes")


func _montar_multitudes() -> void:
	if rural == null:
		return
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
	rural.reloj.factor = _velocidad
	if _mostrar_diag:
		integrador.establecer_diagnostico_visible(true)

	panel = PanelMultitudes.new()
	panel.name = "PanelMultitudes"
	var capa_ui: Node = rural.get("interfaz") if "interfaz" in rural else self
	capa_ui.add_child(panel)
	panel.vincular(integrador)
	if _mostrar_panel:
		panel.alternar_panel(true)

	_aplicar_escenario_interactivo()
	print("BARRIO_MULTITUDES_03A2_OK poblacion=%d modo=%s" % [_poblacion, _modo_escenario])


func _aplicar_escenario_interactivo() -> void:
	if integrador == null or rural == null:
		return
	match _modo_escenario:
		"multitudes":
			integrador.gestor.establecer_poblacion(_poblacion, false)
			integrador.mostrar_radios_personales = true
			if panel != null:
				panel.alternar_panel(true)
		"cruces":
			integrador.mostrar_huellas_vehiculos = true
			integrador.mostrar_zonas_conflicto = true
			if panel != null:
				panel.alternar_panel(true)
			# Acercar cámara a la intersección principal con paso de cebra.
			var cam: Variant = rural.get("camara") if "camara" in rural else null
			if cam != null and "foco" in cam:
				cam.foco = Vector3(4.0, 0.0, 0.0)
				if "size" in cam:
					cam.size = 34.0
				if cam.has_method("actualizar"):
					cam.call("actualizar")
		"expansion":
			if panel != null:
				panel.alternar_panel(true)
			integrador.establecer_diagnostico_visible(true)
			# Construir una prolongación de calle + calle perpendicular para probar navegación en vivo.
			var ciudad: Variant = rural.editor.ciudad if ("editor" in rural and rural.editor != null) else null
			if ciudad != null:
				var ve: Dictionary = ciudad.trazar(Vector2(4.0, 118.0), Vector2(4.0, 232.0), "Calle")
				if str(ve.get("error", "")) == "":
					ciudad.confirmar(ve)
				var vp: Dictionary = ciudad.trazar(Vector2(4.0, 175.0), Vector2(72.0, 175.0), "Calle")
				if str(vp.get("error", "")) == "":
					ciudad.confirmar(vp)
				if "obras" in rural.editor and rural.editor.obras != null:
					rural.editor.obras.refrescar()
		"inspector":
			integrador.mostrar_inspector_ia(1)
		"zoom":
			if panel != null:
				panel.alternar_panel(true)


func _process(dt: float) -> void:
	if _modo_escenario != "zoom" or rural == null:
		return
	var cam: Variant = rural.get("camara") if "camara" in rural else null
	if cam == null or not ("size" in cam):
		return
	_zoom_auto_t += dt
	# Oscilar suavemente entre size=16 (LOD0) y size=110 (LOD2) para inspeccionar tirones en vivo.
	var fase := 0.5 - 0.5 * cos(_zoom_auto_t * 2.2)
	var sz := lerpf(16.0, 110.0, fase)
	cam.size = sz
	if "objetivo" in cam:
		cam.set("objetivo", sz)
	if cam.has_method("actualizar"):
		cam.call("actualizar")


func _leer_args_cli() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--poblacion="):
			_poblacion = clampi(int(arg.substr("--poblacion=".length())), 0, 1000)
		elif arg.begins_with("--velocidad="):
			var velocidad := int(arg.substr("--velocidad=".length()))
			if velocidad in [1, 2, 5]:
				_velocidad = velocidad
		elif arg == "--modo-inspector":
			_modo_escenario = "inspector"
		elif arg == "--mostrar-panel":
			_mostrar_panel = true
		elif arg == "--mostrar-diag":
			_mostrar_diag = true
		elif arg == "--noche":
			_noche = true
		elif arg == "--modo-multitudes":
			_modo_escenario = "multitudes"
		elif arg == "--modo-cruces":
			_modo_escenario = "cruces"
		elif arg == "--modo-expansion":
			_modo_escenario = "expansion"
		elif arg == "--modo-zoom":
			_modo_escenario = "zoom"
