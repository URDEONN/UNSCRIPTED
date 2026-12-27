extends RefCounted
## Paleta y materiales compartidos para los modelos de infraestructura (D3).
## Colores en sRGB; el alfa codifica la familia para arquitectura.gdshader.
## Vidrio translucido y agua usan materiales dedicados sin emision nocturna.

const Geo = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")

const FAMILIA_MADERA := Geo.FAMILIA_MADERA
const FAMILIA_ZINC := Geo.FAMILIA_ZINC
const FAMILIA_VIDRIO := Geo.FAMILIA_VIDRIO
const FAMILIA_HORMIGON := Geo.FAMILIA_HORMIGON
const FAMILIA_METAL := Geo.FAMILIA_METAL
const FAMILIA_ESTRUCTURA := Geo.FAMILIA_ESTRUCTURA

const HORMIGON_NUEVO := Color("b3aca0")
const HORMIGON_USO := Color("a29b8f")
const HORMIGON_VIEJO := Color("8d867b")
const HORMIGON_BASE := Color("767069")
const GALVANIZADO := Color("a7adb2")
const ACERO_PINTADO := Color("59636e")
const ACERO_OSCURO := Color("3c4148")
const VERDE_POSTE := Color("3d5646")
const CERAMICA := Color("cfc9bd")
const CERAMICA_VIEJA := Color("a89f8e")
const CABLE := Color("26262b")
const CABLE_GRIS := Color("3a3d42")
const POLICARBONATO := Color("8ea6b5")
const PANEL_PARADERO := Color("2c547a")
const MADERA_ASIENTO := Color("8a613c")
const MADERA_OSCURA := Color("5f4128")
const PLACA_ACERO := Color("d8d4c8")
const RUSTICO := Color("6e5236")
const ZINC := Color("838b91")

static var _material: ShaderMaterial = null
static var _mat_vidrio: StandardMaterial3D = null
static var _mat_agua: ShaderMaterial = null
static var _cache_led := {}


## Material compartido (arquitectura.gdshader) para todas las mallas opacas.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://rendering/shaders/arquitectura.gdshader")
	return _material


## Vidrio / policarbonato translucido para paraderos y globos de luminarias (sin brillo de ventana de edificio).
static func material_vidrio_translucido() -> StandardMaterial3D:
	if _mat_vidrio == null:
		_mat_vidrio = StandardMaterial3D.new()
		_mat_vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_vidrio.albedo_color = Color(0.68, 0.78, 0.85, 0.34)
		_mat_vidrio.roughness = 0.14
		_mat_vidrio.metallic = 0.08
		_mat_vidrio.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_vidrio.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return _mat_vidrio


## Material de agua realista reutilizando rendering/shaders/agua.gdshader del proyecto.
static func material_agua() -> ShaderMaterial:
	if _mat_agua == null:
		_mat_agua = ShaderMaterial.new()
		_mat_agua.shader = preload("res://rendering/shaders/agua.gdshader")
	return _mat_agua


static func col(rgb: Color, familia: float) -> Color:
	return Color(rgb.r, rgb.g, rgb.b, familia)


static func hormigon(nuevo: bool) -> Color:
	return col(HORMIGON_NUEVO if nuevo else HORMIGON_USO, FAMILIA_HORMIGON)


static func metal(pintado := false) -> Color:
	return col(ACERO_PINTADO if pintado else GALVANIZADO, FAMILIA_METAL)


static func madera(oscura := false) -> Color:
	return col(MADERA_OSCURA if oscura else MADERA_ASIENTO, FAMILIA_MADERA)


static func zinc(oscuro := false) -> Color:
	return col(Color("666e75") if oscuro else ZINC, FAMILIA_ZINC)


static func estructura() -> Color:
	return col(ACERO_OSCURO, FAMILIA_ESTRUCTURA)


static func ceramica(vieja := false) -> Color:
	return col(CERAMICA_VIEJA if vieja else CERAMICA, FAMILIA_ESTRUCTURA)


static func vidrio() -> Color:
	return col(POLICARBONATO, FAMILIA_VIDRIO)


## Material emisivo para LED / opticas (cacheado por estado y temperatura).
static func material_led(encendido: bool, temperatura := 4000) -> StandardMaterial3D:
	var key := "%d:%d" % [1 if encendido else 0, int(round(temperatura / 100.0)) * 100]
	if _cache_led.has(key):
		return _cache_led[key]
	var m := StandardMaterial3D.new()
	if encendido:
		var kelvin := clampf(float(temperatura), 2200.0, 6500.0)
		var t := kelvin / 100.0
		var r := 255.0
		var g := 255.0
		var b := 255.0
		if t <= 66.0:
			r = 255.0
			g = 99.4708025861 * log(t) - 161.1195681661
		else:
			r = 329.698727446 * pow(t - 60.0, -0.1332047592)
			g = 288.1221695283 * pow(t - 60.0, -0.0755148492)
		if t >= 66.0:
			b = 255.0
		elif t <= 19.0:
			b = 0.0
		else:
			b = 138.5177312231 * log(t - 10.0) - 305.0447927307
		var c := Color(clampf(r, 0, 255) / 255.0, clampf(g, 0, 255) / 255.0, clampf(b, 0, 255) / 255.0)
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.8
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.albedo_color = Color("3a3f45")
		m.roughness = 0.4
		m.metallic = 0.3
	_cache_led[key] = m
	return m
