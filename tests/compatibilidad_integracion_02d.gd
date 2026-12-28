extends SceneTree

const Rural = preload("res://scenes/main/rural.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const CatVeh = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Motor = preload("res://simulation/vehicles/conduccion.gd")

var fallos := 0


func _initialize() -> void:
	_probar.call_deferred()


func _comprobar(ok: bool, detalle: String) -> void:
	if not ok:
		fallos += 1
		push_error(detalle)


func _probar() -> void:
	root.size = Vector2i(1280, 720)
	var juego: Rural = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	current_scene = juego
	juego.set_process(false)
	juego.menu.intervalo = 0
	var viviendas := 0
	for obra: Dictionary in juego.editor.ciudad.objetos.values():
		if obra.clase == "obra" and CatEdif.es_vivienda(str(obra.tipo)):
			viviendas += 1
	_comprobar(viviendas > 0, "barrio-02c debe iniciar con viviendas")
	_comprobar(not juego.trafico.flota.is_empty(), "el barrio debe incluir trafico")
	for auto in juego.trafico.flota:
		_comprobar(bool(CatVeh.obtener(auto.tipo).trafico), "tipo no habilitado para trafico automatico")
	for hora: float in [12.0, 18.0, 23.0]:
		juego.reloj.fijar_hora(int(hora))
		juego.ciclo()
		if hora != 18.0:
			_comprobar(juego.faros == (hora == 23.0), "automatismo de faros a las %s" % hora)
		var vidrio := juego.flota.material_vidrio
		var chapa := juego.flota.material
		var vivienda := juego.editor.fabrica.material
		_comprobar(vidrio.get_shader_parameter("campo_nubes") != null, "cristal sin campo de nubes")
		for uniforme in ["campo_nubes", "umbral_nubes", "nube_solar"]:
			_comprobar(vidrio.get_shader_parameter(uniforme) == chapa.get_shader_parameter(uniforme)
				and vidrio.get_shader_parameter(uniforme) == vivienda.get_shader_parameter(uniforme),
				"ambiente desincronizado para " + uniforme)
	var caja := Motor.Caja.new(Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	caja.obra = {"etapa": 3}
	var cerco := CatEdif.cerco_solido_local("R07", 0)[0]
	caja.etapa_minima = int(cerco.etapa_minima)
	_comprobar(not caja.activa(), "cerco activo antes de instalarse")
	caja.obra.etapa = 5
	_comprobar(caja.activa() and not bool(cerco.es_edificio), "cerco terminado debe bloquear el auto a su altura")
	var coche := juego.flota.coches[0]
	for nivel in [0, 1, 2, 0]:
		juego.flota._fijar_lod(0, nivel)
		var malla := juego.flota._nodo_activo(0)
		_comprobar(malla.mesh != null and malla.is_visible_in_tree() and malla.layers != 0,
			"carroceria no visible en LOD %d" % nivel)
	_comprobar(coche.get_node_or_null("LOD0/Cristal0") != null, "vehiculo cercano sin cristales")
	_probar_taller()
	print("INTEGRACION_02D_FALLOS=", fallos, " VIVIENDAS=", viviendas, " FLOTA=", juego.trafico.flota.size())
	quit(int(fallos > 0))


func _probar_taller() -> void:
	var taller := preload("res://scenes/laboratories/TallerVehicular.tscn").instantiate()
	root.add_child(taller)
	_comprobar(taller.op_modelo.item_count == CatVeh.CANTIDAD_TIPOS, "catalogo del taller incompleto")
	taller.op_modelo.select(54)
	taller.op_modelo.item_selected.emit(54)
	var carroceria: MeshInstance3D = taller.escenario.get_child(0)
	var malla_original := carroceria.mesh
	_comprobar(taller.modelo_actual == 54 and carroceria.get_child_count() > 0,
		"taller no muestra la Kombi con cristales en LOD0")
	taller.op_lod.select(2)
	taller.op_lod.item_selected.emit(2)
	var simplificada: MeshInstance3D = taller.escenario.get_child(0)
	_comprobar(simplificada.mesh != null and simplificada.mesh != malla_original
		and simplificada.get_child_count() == 0, "taller no cambia al LOD2")
	taller.free()
