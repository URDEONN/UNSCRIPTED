extends RefCounted
## Ciclo solar, iluminación de entorno y capa de nubes común a ambas cámaras.

const Bosque = preload("res://world/vegetation/bosque.gd")
const MaterialesInfraestructura = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const SOL_SOMBRA_AEREA := [212.0, 240.0, 300.0]
const SOL_SOMBRA_CERCANA := [116.0, 162.0, 208.0]
const HORAS_PRESET := [6.75, 12.0, 17.4, 12.0, 22.0]
const CONTROLES := {
	"cobertura": .54, "sombra_nubes": .40, "niebla": 1.0, "altura_bruma": 2.5,
	"luz_solar": 1.0, "luz_ambiente": 1.0, "oclusion": .70,
}
const LATITUD := -34.0 * PI / 180.0
const NORTE_VISUAL := -.32

static var _campo_nubes: ImageTexture

var viento_nubes := Vector2.ZERO
var controles: Dictionary = CONTROLES.duplicate()
var _cielo := ShaderMaterial.new()
var _radiancia := ProceduralSkyMaterial.new()
var _fase_radiancia := Vector3i(-1, -1, -1)
var _sol: DirectionalLight3D
var _calidad := 1
var _aerea := true
var _densidad_altura := .003
var _receptores: Array[ShaderMaterial] = []


func configurar(ambiente: Environment, sol: DirectionalLight3D, mundo: SubViewport) -> void:
	_sol = sol
	if not _campo_nubes:
		var ruido := FastNoiseLite.new()
		ruido.seed = 73610
		ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		ruido.frequency = .038
		ruido.fractal_type = FastNoiseLite.FRACTAL_FBM
		ruido.fractal_octaves = 4
		ruido.fractal_gain = .48
		var imagen := ruido.get_seamless_image(256, 256, false, false, .16)
		imagen.generate_mipmaps()
		_campo_nubes = ImageTexture.create_from_image(imagen)
	_cielo.shader = preload("res://rendering/shaders/cielo_rural.gdshader")
	_cielo.set_shader_parameter("campo_nubes", _campo_nubes)
	_montar_fondo(mundo)
	var cielo := Sky.new()
	cielo.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	cielo.radiance_size = Sky.RADIANCE_SIZE_32
	cielo.sky_material = _radiancia
	_radiancia.sky_curve = .37
	_radiancia.ground_curve = .22
	ambiente.sky = cielo
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ambiente.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	ambiente.ambient_light_sky_contribution = .51
	sol.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sol.directional_shadow_blend_splits = true
	ambiente.fog_enabled = true
	ambiente.fog_mode = Environment.FOG_MODE_DEPTH
	ambiente.fog_sky_affect = .0
	ambiente.ssao_radius = .57
	ambiente.ssao_power = 1.0
	ambiente.ssao_detail = .42
	ambiente.ssao_sharpness = .94
	ajustar_calidad(ambiente, sol, mundo, _calidad, true)


# El plano visible no invalida la radiancia con la posición de la cámara o el viento.
func _montar_fondo(mundo: SubViewport) -> void:
	var fondo := MeshInstance3D.new()
	fondo.name = "CieloProcedural"
	fondo.mesh = QuadMesh.new()
	fondo.material_override = _cielo
	_cielo.render_priority = Material.RENDER_PRIORITY_MIN
	fondo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fondo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	fondo.custom_aabb = AABB(Vector3(-420.0, -180.0, -420.0), Vector3(840.0, 420.0, 840.0))
	mundo.add_child(fondo)


func conectar_receptores(arquitectura: ShaderMaterial, infraestructura: ShaderMaterial, vehiculos: ShaderMaterial, cristales: ShaderMaterial) -> void:
	_receptores = [arquitectura, infraestructura, vehiculos, cristales, MaterialesInfraestructura.material_vidrio_translucido()]


func configurar_ensayo(valores: Dictionary) -> void:
	for clave: String in CONTROLES:
		controles[clave] = float(valores.get(clave, CONTROLES[clave]))


func ajustar_calidad(ambiente: Environment, sol: DirectionalLight3D, mundo: SubViewport, calidad: int, sombras: bool) -> void:
	_calidad = clampi(calidad, 0, 2)
	sol.shadow_enabled = sombras
	sol.directional_shadow_mode = [
		DirectionalLight3D.SHADOW_ORTHOGONAL,
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
	][_calidad]
	ajustar_camara(ambiente, mundo)


func ajustar_camara(ambiente: Environment, mundo: SubViewport) -> void:
	var camara := mundo.get_camera_3d()
	_aerea = not camara or camara.projection == Camera3D.PROJECTION_ORTHOGONAL
	if _sol:
		var alcance: float = SOL_SOMBRA_AEREA[_calidad] if _aerea else SOL_SOMBRA_CERCANA[_calidad]
		_sol.directional_shadow_max_distance = alcance
		_sol.directional_shadow_split_1 = 154.0 / alcance if _aerea else (.29 if _calidad == 1 else .115)
		_sol.directional_shadow_split_2 = 180.0 / alcance if _aerea else .29
		_sol.directional_shadow_split_3 = minf(.96, 220.0 / alcance) if _aerea else .58
		_sol.shadow_bias = .055 if _aerea else .044
		_sol.shadow_normal_bias = .69 if _aerea else .52
		_sol.directional_shadow_fade_start = .82
	ambiente.fog_depth_begin = 166.0 if _aerea else 33.0
	ambiente.fog_depth_end = 316.0 if _aerea else 288.0
	ambiente.fog_depth_curve = 1.32
	ambiente.fog_height_density = 0.0 if _aerea else _densidad_altura
	ambiente.ssao_enabled = (_calidad == 2 or (_calidad == 1 and not _aerea)) \
		and controles.oclusion > .0 and RenderingServer.get_current_rendering_method() == "forward_plus"
	ambiente.ssao_intensity = controles.oclusion


func actualizar(ambiente: Environment, sol: DirectionalLight3D, suelo: ShaderMaterial, bosque: Bosque, hora: float) -> void:
	_ciclo(ambiente, sol, suelo, bosque, hora, controles.cobertura)


func actualizar_preset(ambiente: Environment, sol: DirectionalLight3D, suelo: ShaderMaterial, bosque: Bosque, preset: int) -> void:
	var cobertura: float = maxf(controles.cobertura, .88) if preset == 3 else controles.cobertura
	_ciclo(ambiente, sol, suelo, bosque, HORAS_PRESET[preset], cobertura)


func _ciclo(ambiente: Environment, sol: DirectionalLight3D, suelo: ShaderMaterial, bosque: Bosque, hora: float, cobertura: float) -> void:
	var angulo := (hora - 12.0) * TAU / 24.0
	var meridiano := cos(angulo)
	var solar := Vector3(-sin(angulo), cos(LATITUD) * meridiano, sin(LATITUD) * meridiano).rotated(Vector3.UP, NORTE_VISUAL)
	var lunar := -solar.rotated(Vector3.UP, .36)
	var altura := solar.y
	var dia := smoothstep(-.22, .36, altura)
	var cenital := smoothstep(.08, .80, altura)
	var crepusculo := (1.0 - cenital) * smoothstep(-.22, .08, altura)
	var velado := smoothstep(.48, 1.0, cobertura)
	var calido := Color("ffbd91").lerp(Color("ff936a"), smoothstep(10.0, 14.0, hora))
	var factor_sol := smoothstep(.002, .22, altura)
	var factor_luna := smoothstep(.04, .56, -altura)
	sol.basis = Basis.looking_at(-solar if altura >= 0.0 else -lunar)
	sol.light_energy = (factor_sol * lerpf(.72, 1.15, cenital) * lerpf(1.0, .69, velado)
		+ .15 * factor_luna) * float(controles.luz_solar)
	sol.light_color = calido.lerp(Color("fff4e9"), cenital) if altura >= 0.0 else Color("a4bcee")
	sol.shadow_opacity = lerpf(.30, lerpf(.96, .74, velado), smoothstep(.006, .12, altura))

	_atmosfera(ambiente, dia, crepusculo, velado)
	_cielo.set_shader_parameter("direccion_sol", solar)
	_cielo.set_shader_parameter("direccion_luna", lunar)
	_cielo.set_shader_parameter("color_solar", calido.lerp(Color("fff1d7"), cenital))
	_cielo.set_shader_parameter("fase_nubes", -viento_nubes)
	var umbral := lerpf(.82, .34, pow(cobertura, .75))
	_cielo.set_shader_parameter("umbral_nubes", umbral)
	_materiales(suelo, bosque, dia, factor_sol, umbral)


func _atmosfera(ambiente: Environment, dia: float, crepusculo: float, velado: float) -> void:
	ambiente.ambient_light_color = Color("8199c9").lerp(Color("d0dbe8"), dia)
	ambiente.ambient_light_energy = (lerpf(.41, .48, dia) + .07 * velado * dia) * float(controles.luz_ambiente)
	ambiente.fog_light_color = (Color("232d49").lerp(Color("9fb8ca"), snappedf(dia, .03125))
		.lerp(Color("c9a295"), snappedf(crepusculo, .03125) * .54))
	ambiente.fog_density = snappedf(
		(lerpf(.12, .24, dia) + .09 * crepusculo + .07 * velado * dia) * float(controles.niebla), .005)
	ambiente.fog_height = controles.altura_bruma
	_densidad_altura = (.003 + .008 * crepusculo) * float(controles.niebla)
	ambiente.fog_height_density = .0 if _aerea else _densidad_altura
	_cielo.set_shader_parameter("dia", dia)
	_cielo.set_shader_parameter("crepusculo", crepusculo)
	var cenit := Color("0a1430").lerp(Color("3e80b9"), dia).lerp(Color("6d88a3"), velado * dia * .43)
	var horizonte := Color("29374f").lerp(Color("bacfdc"), dia).lerp(Color("f0ae91"), crepusculo * .63)
	var tierra := Color("20283b").lerp(Color("7d816f"), dia)
	_cielo.set_shader_parameter("cenit", cenit)
	_cielo.set_shader_parameter("horizonte", horizonte)
	_cielo.set_shader_parameter("suelo_distante", tierra)
	var fase := Vector3i(roundi(dia * 32.0), roundi(crepusculo * 32.0), roundi(velado * 16.0))
	if fase != _fase_radiancia:
		_fase_radiancia = fase
		_radiancia.sky_top_color = cenit
		_radiancia.sky_horizon_color = horizonte
		_radiancia.ground_horizon_color = horizonte
		_radiancia.ground_bottom_color = tierra
	_cielo.set_shader_parameter("nube_clara", Color("55617a").lerp(Color("fff7ed"), dia)
		.lerp(Color("f4b796"), crepusculo * .78))
	_cielo.set_shader_parameter("nube_oscura", Color("333b54").lerp(Color("aebfd7"), dia)
		.lerp(Color("8492ab"), velado * .48).lerp(Color("9c8296"), crepusculo * .48))


func _materiales(suelo: ShaderMaterial, bosque: Bosque, dia: float, factor_sol: float, umbral: float) -> void:
	var nube := Vector3(-viento_nubes.x, -viento_nubes.y, float(controles.sombra_nubes) * factor_sol)
	bosque.iluminar(nube, dia)
	var receptores := [suelo, bosque.hojas] + bosque.hierbas + _receptores
	for receptor: ShaderMaterial in receptores:
		if not receptor.shader:
			continue
		if receptor.get_shader_parameter("campo_nubes") != _campo_nubes:
			receptor.set_shader_parameter("campo_nubes", _campo_nubes)
		receptor.set_shader_parameter("umbral_nubes", umbral)
		receptor.set_shader_parameter("nube_solar", nube)
