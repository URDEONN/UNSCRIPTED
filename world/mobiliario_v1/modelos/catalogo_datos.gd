extends RefCounted
## Registro del catálogo de mobiliario V1 — Sprint 03E.
## Mapea identificadores permanentes a {script, func, nombre, categoria}.
## Las funciones de modelo tienen firma (lod: int, variante: int) -> Dictionary
## con claves: malla, piezas, colisiones, anclajes, dimensiones_m, huella_xz,
## categoria, interacciones, capacidad, soporte, movilidad, masa_kg,
## colocacion, espacio_libre, destruccion.

const CAMAS = preload("res://world/mobiliario_v1/modelos/camas.gd")
const SALAS = preload("res://world/mobiliario_v1/modelos/salas.gd")
const SILLAS = preload("res://world/mobiliario_v1/modelos/sillas.gd")
const MESAS = preload("res://world/mobiliario_v1/modelos/mesas.gd")
const ESCRITORIOS = preload("res://world/mobiliario_v1/modelos/escritorios.gd")
const COCINA = preload("res://world/mobiliario_v1/modelos/cocina.gd")
const ELECTRO = preload("res://world/mobiliario_v1/modelos/electro.gd")
const BANO = preload("res://world/mobiliario_v1/modelos/bano.gd")
const ALMACEN = preload("res://world/mobiliario_v1/modelos/almacen.gd")
const DECORACION = preload("res://world/mobiliario_v1/modelos/decoracion.gd")
const MATERIALES = preload("res://world/mobiliario_v1/materiales_mobiliario.gd")

const ENTRADAS := {
	# A. CAMAS
	&"cama_simple_01": {"s": CAMAS, "f": "cama_simple_01", "n": "Cama de una plaza", "c": "cama"},
	&"cama_simple_02": {"s": CAMAS, "f": "cama_simple_002", "n": "Cama 1 plaza con cajones", "c": "cama"},
	&"cama_simple_03": {"s": CAMAS, "f": "cama_simple_003", "n": "Cama 1 plaza con velador", "c": "cama"},
	&"cama_doble_01": {"s": CAMAS, "f": "cama_doble_01", "n": "Cama matrimonial tapizada", "c": "cama"},
	&"cama_doble_02": {"s": CAMAS, "f": "cama_doble_002", "n": "Cama doble cabecera listones", "c": "cama"},
	&"cama_doble_03": {"s": CAMAS, "f": "cama_doble_003", "n": "Cama doble con baulera", "c": "cama"},
	&"cama_camarote_01": {"s": CAMAS, "f": "cama_camarote_01", "n": "Litera con escalera", "c": "cama"},
	&"cama_camarote_02": {"s": CAMAS, "f": "cama_camarote_002", "n": "Litera escalera lateral", "c": "cama"},
	&"cama_nido_01": {"s": CAMAS, "f": "cama_nido_01", "n": "Cama nido con sofá-cama", "c": "cama"},
	&"cama_madera_01": {"s": CAMAS, "f": "cama_madera_001", "n": "Cama de madera maciza", "c": "cama"},
	# B. SOFÁS Y SILLONES
	&"sofa_01": {"s": SILLAS, "f": "sofa_01", "n": "Sofá familiar 3 plazas", "c": "sofa"},
	&"sofa_02": {"s": SALAS, "f": "sofa_002", "n": "Sofá compacto 2 plazas", "c": "sofa"},
	&"sofa_03": {"s": SALAS, "f": "sofa_003", "n": "Sofá largo 4 plazas", "c": "sofa"},
	&"sofa_04": {"s": SALAS, "f": "sofa_004", "n": "Sofá cama convertible", "c": "sofa"},
	&"sofa_05": {"s": SALAS, "f": "sofa_005", "n": "Sofá 3 plazas con chaise", "c": "sofa"},
	&"sofa_esquinero_01": {"s": SALAS, "f": "sofa_esquinero_001", "n": "Sofá en L grande", "c": "sofa"},
	&"sofa_esquinero_02": {"s": SALAS, "f": "sofa_esquinero_002", "n": "Sofá en L compacto", "c": "sofa"},
	&"sillon_01": {"s": SILLAS, "f": "sillon_01", "n": "Sillón tapizado", "c": "sofa"},
	&"sillon_02": {"s": SALAS, "f": "sillon_002", "n": "Sillón orejero", "c": "sofa"},
	&"futon_01": {"s": SALAS, "f": "futon_001", "n": "Futón bajo", "c": "sofa"},
	&"butaca_01": {"s": SALAS, "f": "butaca_001", "n": "Butaca de madera", "c": "sofa"},
	# C. SILLAS
	&"silla_01": {"s": SILLAS, "f": "silla_01", "n": "Silla de comedor", "c": "silla"},
	&"silla_02": {"s": SILLAS, "f": "silla_02", "n": "Silla de cocina redonda", "c": "silla"},
	&"silla_03": {"s": SILLAS, "f": "silla_03", "n": "Silla tapizada", "c": "silla"},
	&"silla_04": {"s": SILLAS, "f": "silla_04", "n": "Silla rústica listones", "c": "silla"},
	&"silla_oficina_01": {"s": SILLAS, "f": "silla_oficina_001", "n": "Silla oficina malla", "c": "silla"},
	&"silla_oficina_02": {"s": SILLAS, "f": "silla_oficina_002", "n": "Silla oficina ejecutiva", "c": "silla"},
	&"silla_plastica_01": {"s": SILLAS, "f": "silla_plastica_001", "n": "Silla plástica monobloc", "c": "silla"},
	&"silla_plegable_01": {"s": SILLAS, "f": "silla_plegable_001", "n": "Silla plegable metal", "c": "silla"},
	&"taburete_01": {"s": SILLAS, "f": "taburete_001", "n": "Taburete de madera", "c": "silla"},
	&"piso_bar_01": {"s": SILLAS, "f": "piso_bar_001", "n": "Taburete alto de bar", "c": "silla"},
	# D. MESAS
	&"mesa_comedor_01": {"s": MESAS, "f": "mesa_comedor_01", "n": "Mesa de comedor 6p", "c": "mesa"},
	&"mesa_comedor_02": {"s": MESAS, "f": "mesa_comedor_02", "n": "Mesa de comedor 4p", "c": "mesa"},
	&"mesa_comedor_03": {"s": MESAS, "f": "mesa_comedor_003", "n": "Mesa redonda 4p", "c": "mesa"},
	&"mesa_centro_01": {"s": MESAS, "f": "mesa_centro_01", "n": "Mesa de centro", "c": "mesa"},
	&"mesa_centro_02": {"s": MESAS, "f": "mesa_centro_002", "n": "Mesa centro con estante", "c": "mesa"},
	&"mesa_lateral_01": {"s": MESAS, "f": "mesa_lateral_01", "n": "Mesa lateral", "c": "mesa"},
	&"velador_01": {"s": MESAS, "f": "velador_01", "n": "Velador clásico", "c": "mesa"},
	&"velador_02": {"s": MESAS, "f": "velador_02", "n": "Velador moderno", "c": "mesa"},
	# E. ESCRITORIOS
	&"escritorio_01": {"s": ESCRITORIOS, "f": "escritorio_001", "n": "Escritorio con cajones", "c": "escritorio"},
	&"escritorio_02": {"s": ESCRITORIOS, "f": "escritorio_002", "n": "Escritorio doble cajón", "c": "escritorio"},
	&"escritorio_03": {"s": ESCRITORIOS, "f": "escritorio_003", "n": "Escritorio simple", "c": "escritorio"},
	&"escritorio_esquinero_01": {"s": ESCRITORIOS, "f": "escritorio_esquinero_001", "n": "Escritorio en L", "c": "escritorio"},
	&"escritorio_pc_01": {"s": ESCRITORIOS, "f": "escritorio_pc_001", "n": "Escritorio PC con torre", "c": "escritorio"},
	&"escritorio_pc_02": {"s": ESCRITORIOS, "f": "escritorio_pc_002", "n": "Escritorio PC bajo tablero", "c": "escritorio"},
	&"escritorio_estudiante_01": {"s": ESCRITORIOS, "f": "escritorio_estudiante_001", "n": "Escritorio estudiante", "c": "escritorio"},
	&"escritorio_oficina_01": {"s": ESCRITORIOS, "f": "escritorio_oficina_001", "n": "Escritorio oficina", "c": "escritorio"},
	# F. MUEBLES DE COCINA
	&"lavaplatos_01": {"s": COCINA, "f": "lavaplatos_001", "n": "Lavaplatos simple", "c": "cocina"},
	&"lavaplatos_02": {"s": COCINA, "f": "lavaplatos_002", "n": "Lavaplatos doble", "c": "cocina"},
	&"mueble_cocina_01": {"s": COCINA, "f": "mueble_cocina_001", "n": "Mueble bajo 2 puertas", "c": "cocina"},
	&"mueble_cocina_02": {"s": COCINA, "f": "mueble_cocina_002", "n": "Mueble bajo 3 cajones", "c": "cocina"},
	&"mueble_cocina_03": {"s": COCINA, "f": "mueble_cocina_003", "n": "Mueble bajo estante", "c": "cocina"},
	&"mueble_aereo_01": {"s": COCINA, "f": "mueble_aereo_001", "n": "Mueble aéreo 2 puertas", "c": "cocina"},
	&"mueble_aereo_02": {"s": COCINA, "f": "mueble_aereo_002", "n": "Mueble aéreo abierto", "c": "cocina"},
	&"isla_cocina_01": {"s": COCINA, "f": "isla_cocina_001", "n": "Isla de cocina", "c": "cocina"},
	&"despensa_01": {"s": COCINA, "f": "despensa_001", "n": "Despensa alta", "c": "cocina"},
	&"meson_cocina_01": {"s": COCINA, "f": "meson_cocina_001", "n": "Mesón corrido", "c": "cocina"},
	# G. ELECTRODOMÉSTICOS
	&"refrigerador_01": {"s": ELECTRO, "f": "refrigerador_01", "n": "Refrigerador 2 puertas", "c": "electrodomestico"},
	&"refrigerador_02": {"s": ELECTRO, "f": "refrigerador_002", "n": "Refrigerador 1 puerta", "c": "electrodomestico"},
	&"cocina_01": {"s": ELECTRO, "f": "cocina_01", "n": "Cocina a gas", "c": "electrodomestico"},
	&"cocina_02": {"s": ELECTRO, "f": "cocina_002", "n": "Cocina eléctrica", "c": "electrodomestico"},
	&"microondas_01": {"s": ELECTRO, "f": "microondas_01", "n": "Microondas", "c": "electrodomestico"},
	&"lavadora_01": {"s": ELECTRO, "f": "lavadora_01", "n": "Lavadora carga frontal", "c": "electrodomestico"},
	&"televisor_01": {"s": ELECTRO, "f": "televisor_01", "n": "Televisor con mueble", "c": "electrodomestico"},
	&"televisor_02": {"s": ELECTRO, "f": "televisor_002", "n": "Televisor de pie", "c": "electrodomestico"},
	# H. BAÑO
	&"inodoro_01": {"s": BANO, "f": "inodoro_01", "n": "Inodoro con estanque", "c": "bano"},
	&"inodoro_02": {"s": BANO, "f": "inodoro_002", "n": "Inodoro compacto", "c": "bano"},
	&"lavamanos_01": {"s": BANO, "f": "lavamanos_001", "n": "Lavamanos con pedestal", "c": "bano"},
	&"lavamanos_02": {"s": BANO, "f": "lavamanos_002", "n": "Lavamanos con mueble", "c": "bano"},
	&"ducha_01": {"s": BANO, "f": "ducha_001", "n": "Ducha con mampara", "c": "bano"},
	&"ducha_02": {"s": BANO, "f": "ducha_002", "n": "Ducha simple", "c": "bano"},
	&"tina_01": {"s": BANO, "f": "tina_001", "n": "Tina rectangular", "c": "bano"},
	&"mueble_bano_01": {"s": BANO, "f": "mueble_bano_001", "n": "Mueble de baño", "c": "bano"},
	# I. ALMACENAMIENTO
	&"armario_01": {"s": ALMACEN, "f": "armario_001", "n": "Armario 2 puertas", "c": "almacen"},
	&"armario_02": {"s": ALMACEN, "f": "armario_002", "n": "Armario 3 puertas", "c": "almacen"},
	&"armario_03": {"s": ALMACEN, "f": "armario_003", "n": "Vitrina con vidrio", "c": "almacen"},
	&"comoda_01": {"s": ALMACEN, "f": "comoda_001", "n": "Cómoda 4 cajones", "c": "almacen"},
	&"comoda_02": {"s": ALMACEN, "f": "comoda_002", "n": "Cómoda baja", "c": "almacen"},
	&"estanteria_01": {"s": ALMACEN, "f": "estanteria_001", "n": "Estantería con repisas", "c": "almacen"},
	&"estanteria_02": {"s": ALMACEN, "f": "estanteria_002", "n": "Estantería modular", "c": "almacen"},
	&"zapatero_01": {"s": ALMACEN, "f": "zapatero_001", "n": "Zapatero con repisas", "c": "almacen"},
	# J. DECORACIÓN
	&"lampara_pie_01": {"s": DECORACION, "f": "lampara_pie_001", "n": "Lámpara de pie", "c": "decoracion"},
	&"lampara_mesa_01": {"s": DECORACION, "f": "lampara_mesa_001", "n": "Lámpara de mesa", "c": "decoracion"},
	&"lampara_techo_01": {"s": DECORACION, "f": "lampara_techo_001", "n": "Lámpara colgante", "c": "decoracion"},
	&"alfombra_01": {"s": DECORACION, "f": "alfombra_001", "n": "Alfombra rectangular", "c": "decoracion"},
	&"alfombra_02": {"s": DECORACION, "f": "alfombra_002", "n": "Alfombra redonda", "c": "decoracion"},
	&"planta_interior_01": {"s": DECORACION, "f": "planta_interior_001", "n": "Planta en maceta", "c": "decoracion"},
	&"planta_interior_02": {"s": DECORACION, "f": "planta_interior_002", "n": "Planta colgante", "c": "decoracion"},
	&"cuadro_01": {"s": DECORACION, "f": "cuadro_001", "n": "Cuadro enmarcado", "c": "decoracion"},
	&"espejo_01": {"s": DECORACION, "f": "espejo_001", "n": "Espejo de pie", "c": "decoracion"},
	&"cortinas_01": {"s": DECORACION, "f": "cortinas_001", "n": "Cortinas laterales", "c": "decoracion"},
}

static var _cache_meta: Dictionary = {}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in ENTRADAS.keys():
		out.append(k)
	out.sort()
	return out


## Descriptor público: metadatos estáticos + campos derivados del modelo
## (dimensiones, huella, anclajes, interacciones). Se construye una vez por id
## y se cachea; el malla generada se descarta.
static func descriptor(id: StringName) -> Dictionary:
	var e: Dictionary = ENTRADAS.get(id, {})
	if e.is_empty():
		return {}
	var cat: String = e.c
	var base := {
		"id": id,
		"nombre": e.n,
		"categoria": cat,
		"variantes": MATERIALES.variantes_de(cat),
	}
	var spec: Dictionary = _spec_de(id)
	if not spec.is_empty():
		base.merge({
			"dimensiones_m": spec.get("dimensiones_m", Vector3.ONE),
			"huella_xz": spec.get("huella_xz", Vector2.ONE),
			"interacciones": spec.get("interacciones", []),
			"anclajes": spec.get("anclajes", {}),
			"colisiones": spec.get("colisiones", []),
			"capacidad": spec.get("capacidad", 0),
			"soporte": spec.get("soporte", ""),
			"movilidad": spec.get("movilidad", "fijo"),
			"masa_kg": spec.get("masa_kg", 0.0),
			"colocacion": spec.get("colocacion", "libre"),
			"espacio_libre": spec.get("espacio_libre", Vector3.ZERO),
			"destruccion": spec.get("destruccion", {}),
		}, true)
	return base


## Construye el spec (sin nodo) de un id en la variante/LOD dados.
static func construir(id: StringName, variante: int, lod: int) -> Dictionary:
	return _spec_de(id, variante, lod)


static func _spec_de(id: StringName, variante := 0, lod := 0) -> Dictionary:
	var key := "%s|%d|%d" % [id, variante, lod]
	if _cache_meta.has(key):
		return _cache_meta[key]
	var e: Dictionary = ENTRADAS.get(id, {})
	if e.is_empty():
		return {}
	var spec: Dictionary = e.s.call(e.f, lod, variante)
	# Cachear solo el spec completo (la malla ArrayMesh es reutilizable:
	# ArrayMesh es un recurso compartible, no se duplica por instancia).
	_cache_meta[key] = spec
	return spec


static func limpiar_cache() -> void:
	_cache_meta.clear()
	MATERIALES.limpiar_cache()
