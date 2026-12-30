extends RefCounted
## Materiales compartidos y paletas chilenas para el constructor arquitectónico 02E-C.
##
## Reutiliza `res://rendering/shaders/arquitectura.gdshader` para heredar
## sombras de nubes, rugosidad PBR y ventanas iluminadas de noche sin duplicar shaders.

const SHADER_ARQ := preload("res://rendering/shaders/arquitectura.gdshader")

# Códigos alfa de COLOR.a compatibles con arquitectura.gdshader
const TIPO_PINTURA := 0.0
const TIPO_MADERA := 0.1
const TIPO_LADRILLO := 0.2
const TIPO_PIEDRA := 0.3
const TIPO_ZINC := 0.4
const TIPO_TEJA := 0.5
const TIPO_VIDRIO := 0.6
const TIPO_HORMIGON := 0.7
const TIPO_METAL := 0.8
const TIPO_ESTUCO := 0.9

# Acabados de muros
const MATERIALES_MURO := {
	"estuco": {"nombre": "Estuco", "color": Color(0.82, 0.79, 0.72, TIPO_ESTUCO)},
	"ladrillo": {"nombre": "Ladrillo", "color": Color(0.70, 0.36, 0.27, TIPO_LADRILLO)},
	"hormigon": {"nombre": "Hormigón", "color": Color(0.64, 0.62, 0.58, TIPO_HORMIGON)},
	"madera": {"nombre": "Madera", "color": Color(0.58, 0.44, 0.30, TIPO_MADERA)},
	"siding": {"nombre": "Siding", "color": Color(0.72, 0.74, 0.71, TIPO_MADERA)},
	"pintura_lisa": {"nombre": "Pintura lisa", "color": Color(0.85, 0.83, 0.77, TIPO_PINTURA)},
	"estuco_blanco": {"nombre": "Estuco blanco", "color": Color(0.91, 0.90, 0.86, TIPO_ESTUCO)},
	"estuco_gris": {"nombre": "Estuco gris", "color": Color(0.58, 0.60, 0.61, TIPO_ESTUCO)},
	"estuco_crema": {"nombre": "Estuco crema", "color": Color(0.85, 0.78, 0.65, TIPO_ESTUCO)},
	"hormigon_envejecido": {"nombre": "Hormigón envejecido", "color": Color(0.49, 0.48, 0.42, TIPO_HORMIGON)},
	"ladrillo_pintado": {"nombre": "Ladrillo pintado", "color": Color(0.83, 0.82, 0.77, TIPO_LADRILLO)},
	"madera_barnizada": {"nombre": "Madera barnizada", "color": Color(0.46, 0.26, 0.15, TIPO_MADERA)},
	"metal_pintado": {"nombre": "Metal pintado", "color": Color(0.22, 0.29, 0.32, TIPO_METAL)},
	"piedra": {"nombre": "Piedra", "color": Color(0.50, 0.47, 0.42, TIPO_PIEDRA)},
}

# Acabados de suelos interiores
const MATERIALES_SUELO := {
	"hormigon": {"nombre": "Hormigón", "color": Color(0.60, 0.58, 0.54, TIPO_HORMIGON)},
	"ceramica": {"nombre": "Cerámica", "color": Color(0.74, 0.70, 0.62, TIPO_PIEDRA)},
	"madera": {"nombre": "Madera", "color": Color(0.56, 0.40, 0.26, TIPO_MADERA)},
	"baldosas": {"nombre": "Baldosas", "color": Color(0.66, 0.62, 0.55, TIPO_HORMIGON)},
	"piso_flotante": {"nombre": "Piso flotante", "color": Color(0.64, 0.50, 0.34, TIPO_MADERA)},
	"pavimento_exterior": {"nombre": "Pavimento ext.", "color": Color(0.52, 0.51, 0.49, TIPO_HORMIGON)},
}

# Superficies exteriores / patio
const MATERIALES_EXTERIOR := {
	"cesped": {"nombre": "Césped", "color": Color(0.32, 0.46, 0.25, TIPO_PINTURA)},
	"tierra": {"nombre": "Tierra", "color": Color(0.46, 0.35, 0.24, TIPO_ESTUCO)},
	"hormigon": {"nombre": "Hormigón", "color": Color(0.60, 0.59, 0.55, TIPO_HORMIGON)},
	"gravilla": {"nombre": "Gravilla", "color": Color(0.58, 0.54, 0.47, TIPO_ESTUCO)},
	"ceramica_ext": {"nombre": "Cerámica ext.", "color": Color(0.68, 0.58, 0.48, TIPO_PIEDRA)},
	"madera": {"nombre": "Deck madera", "color": Color(0.52, 0.38, 0.24, TIPO_MADERA)},
	"adoquines": {"nombre": "Adoquines", "color": Color(0.50, 0.48, 0.45, TIPO_LADRILLO)},
}

# Materiales de techumbre
const MATERIALES_TECHO := {
	"zinc": {"nombre": "Zinc", "color": Color(0.38, 0.41, 0.43, TIPO_ZINC)},
	"zinc_pintado": {"nombre": "Zinc pintado", "color": Color(0.26, 0.37, 0.40, TIPO_ZINC)},
	"teja": {"nombre": "Teja", "color": Color(0.54, 0.30, 0.22, TIPO_TEJA)},
	"teja_asfaltica": {"nombre": "Teja asfáltica", "color": Color(0.28, 0.27, 0.26, TIPO_TEJA)},
	"hormigon": {"nombre": "Hormigón", "color": Color(0.62, 0.60, 0.56, TIPO_HORMIGON)},
}

# Colores de marcos de ventanas y puertas
const COLORES_MARCO := {
	"blanco": Color(0.89, 0.87, 0.82, TIPO_METAL),
	"grafito": Color(0.25, 0.27, 0.29, TIPO_METAL),
	"madera_oscura": Color(0.34, 0.23, 0.15, TIPO_MADERA),
	"madera_clara": Color(0.56, 0.40, 0.25, TIPO_MADERA),
	"aluminio": Color(0.68, 0.70, 0.72, TIPO_METAL),
}

# Paletas inspiradas en viviendas chilenas
const PALETAS_CHILENAS := {
	"economica": {
		"nombre": "Vivienda económica",
		"muro_ext": "estuco",
		"color_ext": Color(0.80, 0.77, 0.68, TIPO_ESTUCO),
		"muro_int": "pintura_lisa",
		"color_int": Color(0.89, 0.87, 0.82, TIPO_PINTURA),
		"zocalo": Color(0.52, 0.49, 0.44, TIPO_HORMIGON),
		"techo_mat": "zinc",
		"techo_color": Color(0.40, 0.42, 0.43, TIPO_ZINC),
		"marco_color": Color(0.86, 0.84, 0.79, TIPO_METAL),
		"puerta_color": Color(0.40, 0.28, 0.18, TIPO_MADERA),
		"suelo_mat": "ceramica",
	},
	"suburbana": {
		"nombre": "Casa suburbana",
		"muro_ext": "estuco",
		"color_ext": Color(0.76, 0.72, 0.64, TIPO_ESTUCO),
		"muro_int": "pintura_lisa",
		"color_int": Color(0.90, 0.88, 0.84, TIPO_PINTURA),
		"zocalo": Color(0.46, 0.43, 0.39, TIPO_PIEDRA),
		"techo_mat": "teja",
		"techo_color": Color(0.52, 0.30, 0.22, TIPO_TEJA),
		"marco_color": Color(0.88, 0.86, 0.80, TIPO_METAL),
		"puerta_color": Color(0.32, 0.21, 0.14, TIPO_MADERA),
		"suelo_mat": "piso_flotante",
	},
	"familiar": {
		"nombre": "Casa familiar",
		"muro_ext": "ladrillo",
		"color_ext": Color(0.70, 0.38, 0.28, TIPO_LADRILLO),
		"muro_int": "pintura_lisa",
		"color_int": Color(0.91, 0.89, 0.84, TIPO_PINTURA),
		"zocalo": Color(0.48, 0.44, 0.39, TIPO_HORMIGON),
		"techo_mat": "teja",
		"techo_color": Color(0.48, 0.29, 0.21, TIPO_TEJA),
		"marco_color": Color(0.28, 0.30, 0.32, TIPO_METAL),
		"puerta_color": Color(0.36, 0.24, 0.15, TIPO_MADERA),
		"suelo_mat": "madera",
	},
	"moderna": {
		"nombre": "Vivienda moderna",
		"muro_ext": "hormigon",
		"color_ext": Color(0.74, 0.73, 0.70, TIPO_HORMIGON),
		"muro_int": "pintura_lisa",
		"color_int": Color(0.92, 0.91, 0.89, TIPO_PINTURA),
		"zocalo": Color(0.36, 0.36, 0.37, TIPO_HORMIGON),
		"techo_mat": "hormigon",
		"techo_color": Color(0.48, 0.48, 0.47, TIPO_HORMIGON),
		"marco_color": Color(0.18, 0.20, 0.22, TIPO_METAL),
		"puerta_color": Color(0.22, 0.23, 0.25, TIPO_METAL),
		"suelo_mat": "hormigon",
	},
	"cabana_rural": {
		"nombre": "Cabaña rural chilena",
		"muro_ext": "madera",
		"color_ext": Color(0.56, 0.40, 0.26, TIPO_MADERA),
		"muro_int": "madera",
		"color_int": Color(0.72, 0.58, 0.40, TIPO_MADERA),
		"zocalo": Color(0.46, 0.42, 0.36, TIPO_PIEDRA),
		"techo_mat": "zinc",
		"techo_color": Color(0.34, 0.38, 0.40, TIPO_ZINC),
		"marco_color": Color(0.32, 0.22, 0.14, TIPO_MADERA),
		"puerta_color": Color(0.38, 0.25, 0.15, TIPO_MADERA),
		"suelo_mat": "madera",
	},
	"sur_chile": {
		"nombre": "Vivienda del sur",
		"muro_ext": "siding",
		"color_ext": Color(0.48, 0.55, 0.58, TIPO_MADERA),
		"muro_int": "madera",
		"color_int": Color(0.76, 0.65, 0.48, TIPO_MADERA),
		"zocalo": Color(0.42, 0.39, 0.35, TIPO_PIEDRA),
		"techo_mat": "teja_asfaltica",
		"techo_color": Color(0.26, 0.27, 0.29, TIPO_TEJA),
		"marco_color": Color(0.90, 0.88, 0.83, TIPO_METAL),
		"puerta_color": Color(0.35, 0.20, 0.13, TIPO_MADERA),
		"suelo_mat": "madera",
	},
}

const COLOR_VIDRIO := Color(0.22, 0.30, 0.34, TIPO_VIDRIO)
const COLOR_ZOCALO_BASE := Color(0.48, 0.45, 0.40, TIPO_PIEDRA)
const COLOR_CIMIENTO := Color(0.56, 0.54, 0.50, TIPO_HORMIGON)
const COLOR_BARANDA := Color(0.24, 0.25, 0.27, TIPO_METAL)
const COLOR_ESCALERA_PEL := Color(0.52, 0.38, 0.25, TIPO_MADERA)
const COLOR_ESCALERA_EST := Color(0.30, 0.31, 0.33, TIPO_METAL)
const COLOR_VEGETACION := Color(0.25, 0.39, 0.20, TIPO_PINTURA)

# Instancias compartidas para minimizar draw calls y evitar materiales duplicados.
static var _mat_arq: ShaderMaterial
static var _mat_preview_ok: StandardMaterial3D
static var _mat_preview_err: StandardMaterial3D
static var _mat_seleccion: StandardMaterial3D
static var _mat_grid: StandardMaterial3D
static var _mat_parcela_ok: StandardMaterial3D
static var _mat_parcela_err: StandardMaterial3D
static var _mat_referencia: StandardMaterial3D


static func material_arquitectura() -> ShaderMaterial:
	if _mat_arq == null:
		_mat_arq = ShaderMaterial.new()
		_mat_arq.shader = SHADER_ARQ
		_mat_arq.set_shader_parameter("noche", 0.0)
		_mat_arq.set_shader_parameter("hora_solar", 12.0)
		_mat_arq.set_shader_parameter("reloj_obra", 0.0)
	return _mat_arq


static func material_preview_ok() -> StandardMaterial3D:
	if _mat_preview_ok == null:
		_mat_preview_ok = StandardMaterial3D.new()
		_mat_preview_ok.albedo_color = Color(1.0, 0.72, 0.18, 0.50)
		_mat_preview_ok.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_preview_ok.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_preview_ok.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_preview_ok.no_depth_test = false
		_mat_preview_ok.render_priority = 4
	return _mat_preview_ok


static func material_preview_err() -> StandardMaterial3D:
	if _mat_preview_err == null:
		_mat_preview_err = StandardMaterial3D.new()
		_mat_preview_err.albedo_color = Color(0.95, 0.28, 0.22, 0.56)
		_mat_preview_err.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_preview_err.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_preview_err.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_preview_err.render_priority = 5
	return _mat_preview_err


static func material_seleccion() -> StandardMaterial3D:
	if _mat_seleccion == null:
		_mat_seleccion = StandardMaterial3D.new()
		_mat_seleccion.albedo_color = Color(1.0, 0.76, 0.22, 0.42)
		_mat_seleccion.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_seleccion.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_seleccion.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_seleccion.render_priority = 6
	return _mat_seleccion


static func material_grid() -> StandardMaterial3D:
	if _mat_grid == null:
		_mat_grid = StandardMaterial3D.new()
		_mat_grid.albedo_color = Color(0.95, 0.88, 0.68, 0.22)
		_mat_grid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_grid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_grid.vertex_color_use_as_albedo = true
		_mat_grid.render_priority = 2
	return _mat_grid


static func material_parcela_borde(valido := true) -> StandardMaterial3D:
	if valido:
		if _mat_parcela_ok == null:
			_mat_parcela_ok = StandardMaterial3D.new()
			_mat_parcela_ok.albedo_color = Color(1.0, 0.72, 0.18, 0.92)
			_mat_parcela_ok.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mat_parcela_ok.render_priority = 4
		return _mat_parcela_ok
	if _mat_parcela_err == null:
		_mat_parcela_err = StandardMaterial3D.new()
		_mat_parcela_err.albedo_color = Color(0.94, 0.30, 0.22, 0.95)
		_mat_parcela_err.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_parcela_err.render_priority = 5
	return _mat_parcela_err


static func material_referencia_planta() -> StandardMaterial3D:
	if _mat_referencia == null:
		_mat_referencia = StandardMaterial3D.new()
		_mat_referencia.albedo_color = Color(0.75, 0.76, 0.80, 0.26)
		_mat_referencia.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_referencia.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_referencia.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_referencia.render_priority = 1
	return _mat_referencia


static func sincronizar_entorno(referencia: ShaderMaterial) -> void:
	if referencia == null:
		return
	var dst := material_arquitectura()
	for param: String in ["campo_nubes", "nube_solar", "noche", "hora_solar"]:
		var val: Variant = referencia.get_shader_parameter(param)
		if val != null:
			dst.set_shader_parameter(param, val)


static func color_muro(clave: String, override_rgb := Color(-1, -1, -1, -1)) -> Color:
	var def: Dictionary = MATERIALES_MURO.get(clave, MATERIALES_MURO["estuco"])
	var base: Color = def["color"]
	if override_rgb.r >= 0.0:
		return Color(override_rgb.r, override_rgb.g, override_rgb.b, base.a)
	return base


static func color_suelo(clave: String, override_rgb := Color(-1, -1, -1, -1)) -> Color:
	var def: Dictionary = MATERIALES_SUELO.get(clave, MATERIALES_SUELO["hormigon"])
	var base: Color = def["color"]
	if override_rgb.r >= 0.0:
		return Color(override_rgb.r, override_rgb.g, override_rgb.b, base.a)
	return base


static func color_exterior(clave: String, override_rgb := Color(-1, -1, -1, -1)) -> Color:
	var def: Dictionary = MATERIALES_EXTERIOR.get(clave, MATERIALES_EXTERIOR["hormigon"])
	var base: Color = def["color"]
	if override_rgb.r >= 0.0:
		return Color(override_rgb.r, override_rgb.g, override_rgb.b, base.a)
	return base


static func color_techo(clave: String, override_rgb := Color(-1, -1, -1, -1)) -> Color:
	var def: Dictionary = MATERIALES_TECHO.get(clave, MATERIALES_TECHO["zinc"])
	var base: Color = def["color"]
	if override_rgb.r >= 0.0:
		return Color(override_rgb.r, override_rgb.g, override_rgb.b, base.a)
	return base


static func aplicar_alfa_muro(clave: String, color: Color) -> Color:
	var def: Dictionary = MATERIALES_MURO.get(clave, MATERIALES_MURO["estuco"])
	var base: Color = def["color"]
	return Color(color.r, color.g, color.b, base.a)


static func aplicar_alfa_techo(clave: String, color: Color) -> Color:
	var def: Dictionary = MATERIALES_TECHO.get(clave, MATERIALES_TECHO["zinc"])
	var base: Color = def["color"]
	return Color(color.r, color.g, color.b, base.a)


static func aplicar_alfa_suelo(clave: String, color: Color) -> Color:
	var def: Dictionary = MATERIALES_SUELO.get(clave, MATERIALES_SUELO["hormigon"])
	var base: Color = def["color"]
	return Color(color.r, color.g, color.b, base.a)
