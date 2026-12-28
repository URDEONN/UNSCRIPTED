extends SceneTree
## Pruebas unitarias para distribucion_vehiculos.gd, perfiles_vehiculos.gd y representación visual de los 59 modelos.

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")

var fallos: int = 0

func _exigir(ok: bool, msg: String) -> void:
	if not ok:
		fallos += 1
		push_error(msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	# 1. Verificar las 12 categorías y cobertura de los 59 modelos
	_exigir(Dist.CATEGORIAS.size() == 12, "Deben existir 12 categorías")
	var total_en_cats: int = 0
	for cat: String in Dist.CATEGORIAS:
		var ids: Array[int] = Dist.modelos_por_categoria(cat)
		_exigir(not ids.is_empty(), "Categoría sin modelos: " + cat)
		total_en_cats += ids.size()
	_exigir(total_en_cats == Cat.CANTIDAD_TIPOS, "Suma de modelos por categoría debe ser 59")

	# 2. Verificar frecuencias configurables y selección determinista
	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	var solo_emergencias: Dictionary = {}
	for cat: String in Dist.CATEGORIAS:
		solo_emergencias[cat] = 0.0
	solo_emergencias["ambulancias"] = 1.0
	for _i in 20:
		var id_amb: int = Dist.elegir_modelo(rng, solo_emergencias)
		_exigir(id_amb == 48, "Con frecuencia exclusiva de ambulancias debe salir ID 48, salió %d" % id_amb)

	# 3. Verificar perfiles vehiculares (59 modelos)
	var perfiles: Array[Dictionary] = Perfiles.todos_los_perfiles()
	_exigir(perfiles.size() == 59, "Deben generarse 59 perfiles")
	for p: Dictionary in perfiles:
		_exigir(not p.vias_permitidas.is_empty(), "Sin vías permitidas para ID %d" % p.id)
		_exigir(p.anchura_minima > 1.5, "Anchura mínima inválida para ID %d" % p.id)
		_exigir(p.radio_giro >= 4.2, "Radio de giro inválido para ID %d" % p.id)

	# Casos específicos de compatibilidad
	_exigir(not Perfiles.es_compatible_con_via(43, "residencial"), "Bus articulado no debe entrar en residencial")
	_exigir(not Perfiles.puede_retornar(43), "Bus articulado no debe tener capacidad de retorno")
	_exigir(not Perfiles.es_compatible_con_via(44, "arterial", 10.0, 20.0, 4.0), "Bus dos pisos requiere >4.0m altura libre")
	_exigir(Perfiles.es_compatible_con_via(47, "residencial"), "Patrulla debe poder entrar en residencial")
	_exigir(Perfiles.es_compatible_con_via(11, "urbana"), "Taxi debe ser compatible con vía urbana")

	# 4. Verificar representación visual de los 59 modelos
	var taller := Taller.new()
	for i in Cat.CANTIDAD_TIPOS:
		for nivel in range(3):
			var mesh: ArrayMesh = taller.modelo(i, 101, {}, nivel)
			_exigir(mesh != null and mesh.get_surface_count() == 1 and mesh.get_aabb().has_volume(),
				"Malla invalida para ID %d en LOD %d" % [i, nivel])

	if fallos == 0:
		print("DISTRIBUCION_PERFILES_59_OK")
	quit(fallos)
