extends Node3D
## Circulación y renderizado vehicular V2 con LOD dinámico (LOD0/LOD1/LOD2),
## cristales translúcidos LOD0, caché compartida bajo demanda y contratos 02C intactos.

const Transito = preload("res://simulation/vehicles/transito.gd")
const Taller = preload("res://rendering/taller.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

const PALETA := [
	Color("e4e3dc"), Color("b5babd"), Color("4b5158"), Color("68707a"),
	Color("2f3338"), Color("b9aa8d"), Color("8e312e"), Color("9a4e33"),
	Color("b88948"), Color("2d4661"), Color("3b5d6c"), Color("355344"),
	Color("5b6446"), Color("8a5437"),
]
const PALETA_CARGA := [Color("e6e5df"), Color("cfd2d0"), Color("c4b79e"), Color("839099"), Color("7f4438")]
const PALETA_BUS := [Color("a63632"), Color("2f6069"), Color("355278"), Color("b07a32")]

var coches: Array[MeshInstance3D] = []
var modelos: Array[ArrayMesh] = []
var taller := Taller.new()
var material := ShaderMaterial.new()
var material_vidrio := ShaderMaterial.new()
var previas: Array[Transform3D] = []
var actuales: Array[Transform3D] = []
var jugador_anterior := -1
var frenos_cache: PackedByteArray = PackedByteArray()
var instante := -1.
var forzar_lod0 := false

# Estado V2 de LOD e identidad por vehículo (paralelo a coches[])
var _sem_vars: PackedInt32Array = PackedInt32Array()
var _tipos: PackedInt32Array = PackedInt32Array()
var _var_infos: Array[Dictionary] = []
var _lod_actual: PackedByteArray = PackedByteArray()
var _lod0_nodos: Array[MeshInstance3D] = []
var _cristal_nodos: Array[MeshInstance3D] = []
var _lod1_nodos: Array[MeshInstance3D] = []
var _rueda_giro: PackedFloat32Array = PackedFloat32Array()
var _frame_lod := 0
var _nube_sync := 0


func _init() -> void:
	material.shader = preload("res://rendering/shaders/chapa.gdshader")
	material_vidrio.shader = preload("res://rendering/shaders/vidrio_vehiculo.gdshader")
	# Mantener modelos base pregenerados (LOD1) para escenas de calibración/inspección.
	for i in Transito.CANTIDAD_TIPOS:
		modelos.append(taller.modelo(i, 0, {}, 1))


static func color_para(semilla: int, id: int, tipo: int) -> Variant:
	var def := Cat.obtener(tipo)
	var v := Var.resolver(def, semilla + id * 31)
	if not v.usar_tinte:
		return null
	return v.pintura


func _aplicar_params(mi: MeshInstance3D, v_info: Dictionary, f_val := -1) -> void:
	if v_info.usar_tinte:
		mi.set_instance_shader_parameter("usar_tinte", 1.0)
		mi.set_instance_shader_parameter("tinte_chapa", v_info.pintura)
	else:
		mi.set_instance_shader_parameter("usar_tinte", 0.0)
	mi.set_instance_shader_parameter("desgaste", float(v_info.desgaste))
	mi.set_instance_shader_parameter("acabado", float(v_info.acabado))
	mi.set_instance_shader_parameter("polarizado", float(v_info.polarizado))
	mi.set_instance_shader_parameter("matricula_seed", float(v_info.matricula_seed))
	if f_val >= 0:
		mi.set_instance_shader_parameter("freno", float(f_val & 1))
		mi.set_instance_shader_parameter("reversa", float(f_val >> 1))


func _asegurar_lod(id: int, nivel: int) -> void:
	if nivel == 0 and _lod0_nodos[id] == null:
		var tipo := _tipos[id]
		var sem_var := _sem_vars[id]
		var v_info := _var_infos[id]
		var n0 := MeshInstance3D.new()
		n0.name = "LOD0"
		n0.mesh = taller.modelo(tipo, sem_var, {}, 0)
		n0.material_override = material
		n0.visible = false
		_aplicar_params(n0, v_info, int(frenos_cache[id]) if id < frenos_cache.size() else 0)
		coches[id].add_child(n0)
		_lod0_nodos[id] = n0
		var crist := taller.malla_cristal(tipo, sem_var, {})
		if crist != null and crist.get_surface_count() > 0:
			var cg := MeshInstance3D.new()
			cg.name = "Cristal0"
			cg.mesh = crist
			cg.material_override = material_vidrio
			cg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cg.set_instance_shader_parameter("polarizado", float(v_info.polarizado))
			cg.visible = false
			n0.add_child(cg)
			_cristal_nodos[id] = cg
	elif nivel == 1 and _lod1_nodos[id] == null:
		var tipo := _tipos[id]
		var sem_var := _sem_vars[id]
		var v_info := _var_infos[id]
		var n1 := MeshInstance3D.new()
		n1.name = "LOD1"
		n1.mesh = taller.modelo(tipo, sem_var, {}, 1)
		n1.material_override = material
		n1.visible = false
		_aplicar_params(n1, v_info, int(frenos_cache[id]) if id < frenos_cache.size() else 0)
		coches[id].add_child(n1)
		_lod1_nodos[id] = n1


func _fijar_lod(id: int, nuevo: int) -> void:
	if _lod_actual[id] == nuevo:
		return
	_asegurar_lod(id, nuevo)
	_lod_actual[id] = nuevo
	var base := coches[id]
	base.layers = 1 if nuevo == 2 else 0
	if _lod0_nodos[id] != null:
		_lod0_nodos[id].visible = (nuevo == 0)
	if _cristal_nodos[id] != null:
		_cristal_nodos[id].visible = (nuevo == 0)
	if _lod1_nodos[id] != null:
		_lod1_nodos[id].visible = (nuevo == 1)


func _nodo_activo(id: int) -> MeshInstance3D:
	var l := _lod_actual[id]
	if l == 0 and _lod0_nodos[id] != null:
		return _lod0_nodos[id]
	if l == 1 and _lod1_nodos[id] != null:
		return _lod1_nodos[id]
	return coches[id]


func _tamano_proyectado(cam: Camera3D, pos: Vector3, largo: float) -> float:
	if cam == null:
		return 0.08
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return largo / maxf(1.0, cam.size)
	var dist := maxf(0.5, cam.global_position.distance_to(pos))
	var fov_rad := deg_to_rad(cam.fov)
	return largo / (2.0 * dist * tan(fov_rad * 0.5))


func montar(datos: Transito) -> void:
	jugador_anterior = -1
	for coche in coches:
		coche.free()
	coches.clear()
	cercanos.clear()
	_sem_vars.clear()
	_tipos.clear()
	_var_infos.clear()
	_lod_actual.clear()
	_lod0_nodos.clear()
	_cristal_nodos.clear()
	_lod1_nodos.clear()
	_rueda_giro.clear()
	frenos_cache.clear()
	for luz in proyectores:
		luz.hide()
	previas.clear()
	actuales.clear()
	instante = -1.
	var n := datos.flota.size()
	frenos_cache.resize(n)
	frenos_cache.fill(0)
	for v in datos.flota:
		var def := Cat.obtener(v.tipo)
		var sem_var: int = v.variante if v.variante > 0 else datos.mapa.semilla + v.id * 31
		var var_info := Var.resolver(def, sem_var)
		var coche := MeshInstance3D.new()
		# Contrato 02C: coche.mesh se asigna una única vez (LOD2) para preservar coche.mesh == malla y AABB.
		coche.mesh = taller.modelo(v.tipo, sem_var, {}, 2)
		coche.material_override = material
		coche.layers = 1
		_aplicar_params(coche, var_info, 0)
		add_child(coche)
		coches.append(coche)
		_sem_vars.append(sem_var)
		_tipos.append(v.tipo)
		_var_infos.append(var_info)
		_lod_actual.append(2)
		_lod0_nodos.append(null)
		_cristal_nodos.append(null)
		_lod1_nodos.append(null)
		_rueda_giro.append(0.0)
		actuales.append(datos.pose(v, false))
		previas.append(actuales.back())
	actualizar(datos)


func registrar_penultima(datos: Transito) -> void:
	for v in datos.flota:
		actuales[v.id] = datos.pose(v, false)
	instante = datos.reloj


func elegir(camara: Camera3D, uv: Vector2) -> int:
	var origen := camara.project_ray_origin(uv)
	var direccion := camara.project_ray_normal(uv)
	var elegido := -1
	var distancia := INF
	for id in coches.size():
		var coche := coches[id]
		if not coche.is_visible_in_tree():
			continue
		var inversa := coche.global_transform.affine_inverse()
		var a := inversa * origen
		var impacto: Variant = coche.get_aabb().grow(.12).intersects_ray(a, inversa.basis * direccion)
		if impacto != null and a.distance_squared_to(impacto) < distancia:
			distancia = a.distance_squared_to(impacto)
			elegido = id
	return elegido


func sincronizar(id: int, t: Transform3D) -> void:
	previas[id] = t
	actuales[id] = t
	coches[id].transform = t


func actualizar(datos: Transito) -> void:
	# Sincronizar sombra de nube hacia el material translúcido periódicamente (sin tocar ambiente_rural.gd).
	_nube_sync += 1
	if _nube_sync >= 30:
		_nube_sync = 0
		var nube: Variant = material.get_shader_parameter("nube_solar")
		if nube != null:
			material_vidrio.set_shader_parameter("nube_solar", nube)

	var motor := datos.conductor
	var id_jugador := motor.coche.id if motor else -1
	if id_jugador != jugador_anterior:
		if jugador_anterior >= 0 and jugador_anterior < coches.size():
			var prev_n := _nodo_activo(jugador_anterior)
			prev_n.set_instance_shader_parameter("ruedas", Vector2.ZERO)
			coches[jugador_anterior].set_instance_shader_parameter("ruedas", Vector2.ZERO)
		if id_jugador >= 0:
			_fijar_lod(id_jugador, 0)
			var ancho := motor.coche.mitad.y - .09
			coches[id_jugador].set_instance_shader_parameter("ancho_eje", ancho)
			if _lod0_nodos[id_jugador] != null:
				_lod0_nodos[id_jugador].set_instance_shader_parameter("ancho_eje", ancho)
		jugador_anterior = id_jugador

	var cambio := instante != datos.reloj
	var consecutivo := is_equal_approx(datos.reloj - instante, Transito.PASO)
	var fraccion := clampf(datos.resto / Transito.PASO, 0., 1.)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_frame_lod = (_frame_lod + 1) & 3

	for v in datos.flota:
		var coche := coches[v.id]
		if v.en_reserva:
			coche.visible = false
			continue
		if cambio:
			var pose := datos.pose(v, false)
			var salto := pose.origin.distance_to(actuales[v.id].origin) > 24.
			previas[v.id] = actuales[v.id] if consecutivo and not salto else pose
			actuales[v.id] = pose
			if v.id != id_jugador and absf(v.velocidad) > 0.05:
				var rad := maxf(0.18, float(Cat.obtener(v.tipo).radio))
				_rueda_giro[v.id] = wrapf(_rueda_giro[v.id] + v.velocidad * Transito.PASO / rad, -TAU, TAU)
		var jugador := id_jugador == v.id
		var t := previas[v.id].interpolate_with(actuales[v.id], fraccion)
		if jugador:
			t.basis *= Basis(Vector3.RIGHT, motor.cabeceo) * Basis(Vector3.BACK, motor.balanceo)
		coche.transform = t
		if datos.mapa.lineal:
			var p := coche.transform.origin
			coche.visible = absf(p.x) <= 256.25 and absf(p.z) <= 256.25
		else:
			coche.visible = true
		if not coche.visible:
			continue

		# Selección de LOD con histéresis (actualización escalonada 1/4 de flota por cuadro)
		if jugador or forzar_lod0:
			_fijar_lod(v.id, 0)
		elif (v.id & 3) == _frame_lod:
			var tam := _tamano_proyectado(cam, coche.global_position, Transito.LARGOS[v.tipo])
			var l_act := _lod_actual[v.id]
			var nuevo := l_act
			if l_act == 0:
				if tam < 0.035:
					nuevo = 2
				elif tam < 0.11:
					nuevo = 1
			elif l_act == 1:
				if tam >= 0.14:
					nuevo = 0
				elif tam < 0.035:
					nuevo = 2
			else:
				if tam >= 0.14:
					nuevo = 0
				elif tam >= 0.045:
					nuevo = 1
			_fijar_lod(v.id, nuevo)

		# Estado de frenos / reversa / ruedas en el nodo LOD activo
		var nodo := _nodo_activo(v.id)
		var f_val := int(v.frenando) + 2 * int(jugador and motor.retroceso)
		if frenos_cache.size() <= v.id:
			frenos_cache.resize(datos.flota.size())
			frenos_cache.fill(255)
		if frenos_cache[v.id] != f_val:
			frenos_cache[v.id] = f_val
			var fr_f := float(f_val & 1)
			var rv_f := float(f_val >> 1)
			coches[v.id].set_instance_shader_parameter("freno", fr_f)
			coches[v.id].set_instance_shader_parameter("reversa", rv_f)
			if _lod0_nodos[v.id] != null:
				_lod0_nodos[v.id].set_instance_shader_parameter("freno", fr_f)
				_lod0_nodos[v.id].set_instance_shader_parameter("reversa", rv_f)
			if _lod1_nodos[v.id] != null:
				_lod1_nodos[v.id].set_instance_shader_parameter("freno", fr_f)
				_lod1_nodos[v.id].set_instance_shader_parameter("reversa", rv_f)
		if jugador:
			nodo.set_instance_shader_parameter("ruedas", Vector2(motor.rueda_giro, -motor.volante * .39))
		elif _lod_actual[v.id] <= 1 and cambio:
			nodo.set_instance_shader_parameter("ruedas", Vector2(-_rueda_giro[v.id], 0.0))
	instante = datos.reloj


func contar_lods() -> Vector3i:
	var c := Vector3i.ZERO
	for i in coches.size():
		if not coches[i].visible:
			continue
		var l := _lod_actual[i]
		if l == 0: c.x += 1
		elif l == 1: c.y += 1
		else: c.z += 1
	return c


const ALCANCE := 21.
const LIMITE_FAROS := 128
var proyectores: Array[SpotLight3D] = []
var cercanos: Array[int] = []

func proyectar(datos: Transito, camara: Camera3D, encendidos: bool) -> void:
	cercanos.clear()
	if not encendidos:
		for luz in proyectores:
			if luz.visible:
				luz.hide()
		return
	var pantalla := camara.get_viewport().get_visible_rect().size
	var escala := pantalla.y if camara.keep_aspect == Camera3D.KEEP_HEIGHT else pantalla.x
	var mitad := pantalla * (camara.size * .5 / maxf(1., escala))
	var vista := camara.get_camera_transform().affine_inverse()
	var candidatos: Array = []
	for v in datos.flota:
		if v.en_reserva or not coches[v.id].visible:
			continue
		var p := vista * coches[v.id].global_position
		var margen: float = ALCANCE + Transito.LARGOS[v.tipo] * .5 + 1.
		var borde := mitad
		if camara.projection == Camera3D.PROJECTION_PERSPECTIVE:
			borde = pantalla * (maxf(0., -p.z) * tan(deg_to_rad(camara.fov) * .5) / escala)
		if absf(p.x) > borde.x + margen or absf(p.y) > borde.y + margen:
			continue
		if -p.z < camara.near - margen or -p.z > camara.far + margen:
			continue
		candidatos.append([-p.z, v.id])
	candidatos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for c: Array in candidatos:
		if cercanos.size() >= LIMITE_FAROS:
			break
		cercanos.append(c[1])
	while proyectores.size() < cercanos.size():
		var luz := SpotLight3D.new()
		luz.light_color = Color("ffe0b2")
		luz.light_energy = 18.
		luz.spot_angle = 26.
		luz.spot_attenuation = .82
		luz.spot_range = ALCANCE
		luz.spot_angle_attenuation = 1.5
		luz.shadow_enabled = false
		add_child(luz)
		proyectores.append(luz)
	for i in proyectores.size():
		var luz := proyectores[i]
		luz.visible = i < cercanos.size()
		if luz.visible:
			var id := cercanos[i]
			var tipo := datos.flota[id].tipo
			var origen := Vector3(0, Transito.ALTURA_CINTURA[tipo] * .78, -Transito.LARGOS[tipo] * .5 - .14)
			luz.transform = coches[id].transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-6.)), origen)
