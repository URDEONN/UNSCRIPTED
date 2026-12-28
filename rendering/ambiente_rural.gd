extends RefCounted
## Mantiene el aspecto atmosférico común a ambas cámaras del mundo rural.

const Bosque = preload("res://world/vegetation/bosque.gd")
const MaterialesInfraestructura = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")
const SOL_SOMBRA_AEREA := [212.0, 240.0, 300.0]
const SOL_SOMBRA_CERCANA := [108.0, 160.0, 200.0]
const HORAS_PRESET := [8.0, 12.0, 17.0, 12.0, 22.0]

var _cielo := ProceduralSkyMaterial.new()
var _sol: DirectionalLight3D
var _calidad := 1
var viento_nubes := Vector2.ZERO
var _receptores: Array[ShaderMaterial] = []
var _fase_cielo := Vector2i(-1, -1)


func configurar(ambiente: Environment, sol: DirectionalLight3D, mundo: SubViewport) -> void:
	_sol = sol
	var cielo := Sky.new()
	cielo.process_mode = Sky.PROCESS_MODE_QUALITY
	cielo.radiance_size = Sky.RADIANCE_SIZE_32
	cielo.sky_material = _cielo
	ambiente.sky = cielo
	ambiente.background_mode = Environment.BG_SKY
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ambiente.ambient_light_sky_contribution = .64
	_cielo.sky_curve = .24
	_cielo.ground_curve = .18
	sol.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sol.shadow_bias = .052
	sol.shadow_normal_bias = .68
	sol.directional_shadow_blend_splits = true
	ambiente.fog_enabled = true
	ambiente.fog_mode = Environment.FOG_MODE_DEPTH
	ambiente.fog_height = 3.5
	ambiente.fog_height_density = .008
	ambiente.fog_sky_affect = .16
	ajustar_calidad(ambiente, sol, mundo, _calidad, true)


func conectar_receptores(arquitectura: ShaderMaterial, infraestructura: ShaderMaterial, vehiculos: ShaderMaterial) -> void:
	_receptores = [arquitectura, infraestructura, vehiculos, MaterialesInfraestructura.material_vidrio_translucido()]


func ajustar_calidad(ambiente: Environment, sol: DirectionalLight3D, mundo: SubViewport, calidad: int, sombras: bool) -> void:
	_calidad = clampi(calidad, 0, 2)
	sol.shadow_enabled = sombras
	sol.directional_shadow_mode = [
		DirectionalLight3D.SHADOW_ORTHOGONAL,
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
	][_calidad]
	ambiente.ssao_enabled = _calidad == 2 and RenderingServer.get_current_rendering_method() == "forward_plus"
	ambiente.ssao_radius = 1.3
	ambiente.ssao_intensity = 1.18
	ajustar_camara(ambiente, mundo)


func ajustar_camara(ambiente: Environment, mundo: SubViewport) -> void:
	var camara := mundo.get_camera_3d()
	var aerea := not camara or camara.projection == Camera3D.PROJECTION_ORTHOGONAL
	var sol := _sol
	if sol:
		var alcance: float = SOL_SOMBRA_AEREA[_calidad] if aerea else SOL_SOMBRA_CERCANA[_calidad]
		sol.directional_shadow_max_distance = alcance
		sol.directional_shadow_split_1 = 142.0 / alcance if aerea else .12
		sol.directional_shadow_split_2 = 171.0 / alcance if aerea else .32
		sol.directional_shadow_split_3 = 200.0 / alcance if aerea else .62
	ambiente.fog_depth_begin = 154.0 if aerea else 21.0
	ambiente.fog_depth_end = 308.0 if aerea else 258.0
	ambiente.fog_depth_curve = 1.16


func actualizar(ambiente: Environment, sol: DirectionalLight3D, suelo: ShaderMaterial, bosque: Bosque, hora: float) -> void:
	var altura := -cos(TAU * hora / 24.0)
	var dia := smoothstep(-.22, .30, altura)
	var luz := smoothstep(-.12, .75, altura)
	var cenit := smoothstep(.06, .86, altura)
	var crepusculo := (1.0 - cenit) * smoothstep(-.23, .06, altura)
	var calido := Color("ffc18d") if hora < 12.0 else Color("ff9c71")
	sol.rotation_degrees = Vector3(-9.0 - 47.0 * maxf(altura, 0.0), -34.0 + 92.0 * sin((hora - 12.0) * PI / 12.0), 0.0)
	sol.light_color = Color("95afd8").lerp(calido.lerp(Color("fff0df"), cenit), dia)
	sol.light_energy = lerpf(.10, 1.02, luz) + crepusculo * .10
	sol.shadow_opacity = lerpf(.38, .90, dia)
	_atmosfera(ambiente, dia, crepusculo, 0.0)
	_materiales(sol, suelo, bosque, hora, dia, 0.0)


func actualizar_preset(ambiente: Environment, sol: DirectionalLight3D, suelo: ShaderMaterial, bosque: Bosque, preset: int) -> void:
	var dia := 0.0 if preset == 4 else 1.0
	var crepusculo: float = [.46, .0, .71, .0, .0][preset]
	var nublado := 1.0 if preset == 3 else 0.0
	sol.shadow_opacity = .42 if preset == 4 else lerpf(.90, .48, nublado)
	_atmosfera(ambiente, dia, crepusculo, nublado)
	_materiales(sol, suelo, bosque, HORAS_PRESET[preset], dia, nublado)


func _atmosfera(ambiente: Environment, dia: float, crepusculo: float, nublado: float) -> void:
	ambiente.ambient_light_color = Color("8299bf").lerp(Color("c4cfdf"), dia)
	ambiente.ambient_light_energy = lerpf(.27, .48, dia) + nublado * .23
	ambiente.fog_light_color = Color("27344d").lerp(Color("b7bfad"), dia).lerp(Color("c39e8d"), crepusculo * .38)
	ambiente.fog_density = lerpf(.24, .31, dia) + nublado * .09
	var fase := Vector2i(roundi(dia * 32.0), roundi(crepusculo * 32.0) + 100 * roundi(nublado))
	if fase == _fase_cielo:
		return
	_fase_cielo = fase
	_cielo.sky_top_color = Color("182439").lerp(Color("8399b1"), dia).lerp(Color("a0a8aa"), nublado)
	_cielo.sky_horizon_color = Color("394a62").lerp(Color("d3cbb1"), dia).lerp(Color("d99c79"), crepusculo * .61)
	_cielo.ground_horizon_color = _cielo.sky_horizon_color
	_cielo.ground_bottom_color = Color("1a2635").lerp(Color("6f7358"), dia)


func _materiales(sol: DirectionalLight3D, suelo: ShaderMaterial, bosque: Bosque, hora: float, dia: float, nublado: float) -> void:
	var fase := hora * TAU / 24.0
	var desplazamiento := (Vector2(sol.basis.z.x, sol.basis.z.z) / maxf(.27, sol.basis.z.y)) * 29.0
	desplazamiento += Vector2(sin(fase), cos(fase)) * 18.0 - viento_nubes
	var nube := Vector3(desplazamiento.x, desplazamiento.y, dia * lerpf(.28, .41, nublado))
	if suelo.shader:
		suelo.set_shader_parameter("nube_solar", nube)
	bosque.iluminar(nube, dia)
	for receptor in _receptores:
		receptor.set_shader_parameter("nube_solar", nube)
