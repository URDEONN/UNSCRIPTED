extends RefCounted
## Materiales compartidos de la biblioteca de mobiliario V1.
## Un solo StandardMaterial3D con color por vértice sirve para todo el
## catálogo estático (madera, tela, metal, plástico, cerámica).
## Las pantallas/emisivos usan material_pantalla() (pocos recursos).

static var _material: StandardMaterial3D = null
static var _material_pantalla: StandardMaterial3D = null
static var _material_vidrio: StandardMaterial3D = null


static func material() -> Material:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.82
		_material.metallic = 0.0
		_material.metallic_specular = 0.3
	return _material


## Pantallas encendidas / detalles emisivos (TV, microondas, lámparas LED).
static func material_pantalla() -> Material:
	if _material_pantalla == null:
		_material_pantalla = StandardMaterial3D.new()
		_material_pantalla.vertex_color_use_as_albedo = true
		_material_pantalla.emission_enabled = true
		_material_pantalla.emission = Color(0.9, 0.85, 0.7)
		_material_pantalla.emission_energy_multiplier = 0.6
		_material_pantalla.roughness = 0.4
	return _material_pantalla


## Vidrio simple translúcido (puertas de muebles altos, vitrinas).
static func material_vidrio() -> Material:
	if _material_vidrio == null:
		_material_vidrio = StandardMaterial3D.new()
		_material_vidrio.vertex_color_use_as_albedo = true
		_material_vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material_vidrio.albedo_color = Color(1, 1, 1, 0.35)
		_material_vidrio.roughness = 0.15
		_material_vidrio.metallic_specular = 0.8
	return _material_vidrio


## Paletas de materiales por familia. `variante` elige combinación coherente.
static func paleta_madera(v: int) -> Dictionary:
	match v % 4:
		0: return {"claro": Color("c9a878"), "medio": Color("a8834f"), "oscuro": Color("7a5a36"), "tela": Color("8a5a44"), "tela2": Color("9a6a52"), "metal": Color("8a8f94")}
		1: return {"claro": Color("b98d5e"), "medio": Color("96683c"), "oscuro": Color("6d4c2c"), "tela": Color("5a6a72"), "tela2": Color("6a7a82"), "metal": Color("7a8084")}
		2: return {"claro": Color("d8c49a"), "medio": Color("b8a06e"), "oscuro": Color("8a7448"), "tela": Color("7a4a3a"), "tela2": Color("8a5a48"), "metal": Color("9aa0a4")}
		_: return {"claro": Color("a87a50"), "medio": Color("845c38"), "oscuro": Color("5f4226"), "tela": Color("4a5a6a"), "tela2": Color("5a6a7a"), "metal": Color("6a7078")}


static func paleta_tapizado(v: int) -> Dictionary:
	match v % 5:
		0: return {"tela": Color("7a6a58"), "tela2": Color("8a7a66"), "madera": Color("6d4c2c"), "pata": Color("4a3a28")}
		1: return {"tela": Color("5a6a72"), "tela2": Color("6a7a82"), "madera": Color("5f4226"), "pata": Color("3a2e22")}
		2: return {"tela": Color("8a5a5a"), "tela2": Color("9a6a68"), "madera": Color("7a5a36"), "pata": Color("4a3a28")}
		3: return {"tela": Color("4a5a44"), "tela2": Color("5a6a52"), "madera": Color("6d4c2c"), "pata": Color("3a2e22")}
		_: return {"tela": Color("6a5a72"), "tela2": Color("7a6a82"), "madera": Color("5f4226"), "pata": Color("3a2e22")}


static func paleta_ceramica(v: int) -> Dictionary:
	match v % 3:
		0: return {"blanco": Color("e8e6df"), "metal": Color("b8bcc0"), "agua": Color("7a9ab8"), "base": Color("9aa0a4")}
		1: return {"blanco": Color("dfe2dc"), "metal": Color("8a9094"), "agua": Color("6a92ac"), "base": Color("7a8084")}
		_: return {"blanco": Color("e4ddd0"), "metal": Color("a8a49a"), "agua": Color("7a9ab8"), "base": Color("8a8578")}


static func paleta_lacado(v: int) -> Dictionary:
	match v % 4:
		0: return {"cuerpo": Color("e8e6df"), "puerta": Color("d9d2c2"), "metal": Color("9aa0a4"), "vidrio": Color("b8d0d8"), "medio": Color("d9d2c2"), "oscuro": Color("9aa0a4"), "claro": Color("f0ede4")}
		1: return {"cuerpo": Color("dfe4e6"), "puerta": Color("c8d2d4"), "metal": Color("8a9094"), "vidrio": Color("a8c4d0"), "medio": Color("c8d2d4"), "oscuro": Color("8a9094"), "claro": Color("eef2f4")}
		2: return {"cuerpo": Color("e6e0d4"), "puerta": Color("d0c8b4"), "metal": Color("a8a49a"), "vidrio": Color("c0ccd0"), "medio": Color("d0c8b4"), "oscuro": Color("a8a49a"), "claro": Color("f0ece0")}
		_: return {"cuerpo": Color("d8dde0"), "puerta": Color("c0cbd0"), "metal": Color("9aa0a4"), "vidrio": Color("b0c8d4"), "medio": Color("c0cbd0"), "oscuro": Color("9aa0a4"), "claro": Color("e8edf0")}


## Variantes de color aplicables por categoría (para el selector del lab).
static func variantes_de(categoria: String) -> int:
	match categoria:
		"cama", "sofa", "silla", "escritorio", "almacen": return 5
		"cocina", "electrodomestico", "bano", "decoracion": return 4
		_: return 3


static func limpiar_cache() -> void:
	_material = null
	_material_pantalla = null
	_material_vidrio = null
