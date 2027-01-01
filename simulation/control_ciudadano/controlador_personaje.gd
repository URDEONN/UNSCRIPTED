extends CharacterBody3D
class_name ControladorPersonaje
## Controlador físico de ciudadano en el mundo real (Sprint 03D).
## Separa física (`CharacterBody3D`), entrada, cámara y modelo visual (`HumanoV1`).
## - Escala métrica 1:1 sin alterar la escala visual del arquetipo.
## - Colisiona contra paredes interiores/exteriores, puertas cerradas, losas, escaleras,
##   mobiliario, cercos (`ciudad.cajas_cierres` + `constructor_cierres`) y vehículos cercanos.
## - Respeta pendiente máxima (~43°) y sube soleras/escalones pequeños de hasta 0.34 m.

const CatalogoEdificios := preload("res://simulation/urbanismo/catalogo_edificios.gd")

const RADIO_CAPSULA := 0.25
const ALTURA_PIE := 1.68
const ALTURA_AGACHADO := 1.10
const ALTURA_PASO_MAX := 0.35
const POOL_PROXIES_ENTORNO := 28
const RADIO_PROXIES_M := 19.0

@export var velocidad_caminata: float = 1.62
@export var velocidad_carrera: float = 4.75
@export var velocidad_agachado: float = 0.86
@export var aceleracion_suelo: float = 12.0
@export var frenado_suelo: float = 15.0
@export var aceleracion_aire: float = 3.5
@export var velocidad_salto: float = 4.35
@export var gravedad: float = 19.6

var rural: Node = null
var gestor_interiores: Node = null

var activo: bool = false
var agachado: bool = false
var corriendo: bool = false
var direccion_mirada: Vector3 = Vector3(0.0, 0.0, 1.0)
var velocidad_real: Vector3 = Vector3.ZERO
var altura_personaje: float = 1.72

var _colision: CollisionShape3D = null
var _capsula: CapsuleShape3D = null
var _en_terreno: bool = false
var _contenedor_proxies: Node3D = null
var _proxies: Array[StaticBody3D] = []
var _formas_proxies: Array[BoxShape3D] = []
var _acum_proxies: float = 0.0

# Entrada programática opcional para pruebas físicas deterministas (suite C01..I20)
var _usar_entrada_prueba: bool = false
var _prueba_dir_mundo: Vector3 = Vector3.ZERO
var _prueba_correr: bool = false
var _prueba_agachar: bool = false
var _prueba_saltar: bool = false


func _ready() -> void:
	# Capa 2 para el personaje, máscara 1 para geometría sólida del mundo (evita auto-impacto de cámara).
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.30
	floor_stop_on_slope = true
	floor_constant_speed = true
	wall_min_slide_angle = deg_to_rad(10.0)
	safe_margin = 0.015

	_capsula = CapsuleShape3D.new()
	_capsula.radius = RADIO_CAPSULA
	_capsula.height = ALTURA_PIE
	_colision = CollisionShape3D.new()
	_colision.name = "ColisionCapsula"
	_colision.shape = _capsula
	_colision.position = Vector3(0.0, ALTURA_PIE * 0.5, 0.0)
	add_child(_colision)

	_inicializar_pool_proxies()
	establecer_activo(false)


func vincular_contexto(p_rural: Node, p_gestor_interiores: Node) -> void:
	rural = p_rural
	gestor_interiores = p_gestor_interiores
	if _contenedor_proxies != null and _contenedor_proxies.get_parent() == null:
		var vp: Node = rural.get("mundo") if (rural != null and "mundo" in rural) else get_parent()
		if vp != null:
			vp.add_child(_contenedor_proxies)


func _exit_tree() -> void:
	if _contenedor_proxies != null and is_instance_valid(_contenedor_proxies):
		if _contenedor_proxies.get_parent() != null:
			_contenedor_proxies.queue_free()
		else:
			_contenedor_proxies.free()
		_contenedor_proxies = null


func establecer_activo(p_activo: bool, pos_inicial: Vector3 = Vector3.ZERO, dir_inicial: Vector3 = Vector3.BACK, p_altura: float = 1.72) -> void:
	activo = p_activo
	altura_personaje = clampf(p_altura, 1.45, 2.05)
	if _colision != null:
		_colision.disabled = not activo
	if activo:
		global_position = pos_inicial
		velocity = Vector3.ZERO
		velocidad_real = Vector3.ZERO
		agachado = false
		corriendo = false
		_aplicar_altura_capsula(false)
		var d_xz := Vector3(dir_inicial.x, 0.0, dir_inicial.z)
		if d_xz.length_squared() > 0.0001:
			direccion_mirada = d_xz.normalized()
		_sincronizar_proxies_entorno()
	else:
		_desactivar_proxies()
		limpiar_entrada_prueba()


func establecer_entrada_prueba(dir_mundo: Vector3, p_correr: bool = false, p_agachar: bool = false, p_saltar: bool = false) -> void:
	_usar_entrada_prueba = true
	_prueba_dir_mundo = Vector3(dir_mundo.x, 0.0, dir_mundo.z)
	if _prueba_dir_mundo.length_squared() > 1.0:
		_prueba_dir_mundo = _prueba_dir_mundo.normalized()
	_prueba_correr = p_correr
	_prueba_agachar = p_agachar
	_prueba_saltar = p_saltar


func limpiar_entrada_prueba() -> void:
	_usar_entrada_prueba = false
	_prueba_dir_mundo = Vector3.ZERO
	_prueba_correr = false
	_prueba_agachar = false
	_prueba_saltar = false


func esta_en_suelo() -> bool:
	return is_on_floor() or _en_terreno


func obtener_accion_visual() -> StringName:
	var rap_xz := Vector2(velocidad_real.x, velocidad_real.z).length()
	if rap_xz > 2.35:
		return &"correr"
	if rap_xz > 0.10:
		return &"caminar"
	return &"quieto"


func paso_fisico(dt: float, base_camara_xz: Basis) -> void:
	if not activo or dt <= 0.0:
		return

	_acum_proxies += dt
	if _acum_proxies >= 0.12:
		_acum_proxies = 0.0
		_sincronizar_proxies_entorno()

	# 1. Leer entrada (teclado relativo a cámara o entrada determinista de prueba).
	var deseo_dir := Vector3.ZERO
	var quiere_correr := false
	var quiere_agachar := false
	var quiere_saltar := false

	if _usar_entrada_prueba:
		deseo_dir = _prueba_dir_mundo
		quiere_correr = _prueba_correr
		quiere_agachar = _prueba_agachar
		quiere_saltar = _prueba_saltar
		_prueba_saltar = false
	else:
		var in_x := 0.0
		var in_z := 0.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_D):
			in_x += 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_A):
			in_x -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_S):
			in_z += 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_W):
			in_z -= 1.0

		var vec_in := Vector2(in_x, in_z)
		if vec_in.length_squared() > 0.001:
			vec_in = vec_in.normalized()
			var eje_x := Vector3(base_camara_xz.x.x, 0.0, base_camara_xz.x.z).normalized()
			var eje_z := Vector3(base_camara_xz.z.x, 0.0, base_camara_xz.z.z).normalized()
			deseo_dir = (eje_x * vec_in.x + eje_z * vec_in.y).normalized()

		quiere_correr = Input.is_key_pressed(KEY_SHIFT)
		quiere_agachar = Input.is_key_pressed(KEY_CTRL)
		quiere_saltar = Input.is_key_pressed(KEY_SPACE)

	# 2. Gestionar postura agachada con verificación de techo libre al levantarse.
	if quiere_agachar != agachado:
		if quiere_agachar:
			agachado = true
			_aplicar_altura_capsula(true)
		elif _hay_espacio_para_levantarse():
			agachado = false
			_aplicar_altura_capsula(false)

	corriendo = quiere_correr and not agachado and deseo_dir.length_squared() > 0.01

	var rapidez_obj := velocidad_caminata
	if agachado:
		rapidez_obj = velocidad_agachado
	elif corriendo:
		rapidez_obj = velocidad_carrera

	var vel_obj_xz := deseo_dir * rapidez_obj
	var en_suelo_prev := esta_en_suelo()

	# 3. Aceleración y frenado progresivos.
	var vel_xz := Vector3(velocity.x, 0.0, velocity.z)
	var tasa := aceleracion_aire
	if en_suelo_prev:
		tasa = aceleracion_suelo if vel_obj_xz.length_squared() > vel_xz.length_squared() else frenado_suelo
	vel_xz = vel_xz.move_toward(vel_obj_xz, tasa * dt)
	velocity.x = vel_xz.x
	velocity.z = vel_xz.z

	# 4. Gravedad y salto moderado.
	if en_suelo_prev:
		if quiere_saltar and not agachado and _hay_espacio_salto():
			velocity.y = velocidad_salto
			_en_terreno = false
		elif velocity.y < 0.0:
			velocity.y = -0.15
	else:
		velocity.y = maxf(velocity.y - gravedad * dt, -28.0)

	var pos_antes := global_position
	var vel_intento_xz := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()

	# 5. Subida suave de soleras, umbrales y peldaños bajos sin atascos.
	if en_suelo_prev and is_on_wall() and vel_intento_xz.length_squared() > 0.04:
		var avance_xz := Vector2(global_position.x - pos_antes.x, global_position.z - pos_antes.z).length()
		if avance_xz < vel_intento_xz.length() * dt * 0.35:
			_intentar_subir_escalon(vel_intento_xz.normalized(), vel_intento_xz.length() * dt)

	# 6. Suelo del terreno procedural cuando el personaje no está sobre una losa interior activa.
	_ajustar_cota_terreno()

	# 7. Velocidad física real y orientación suave.
	velocidad_real = (global_position - pos_antes) / maxf(0.0001, dt)
	var dir_mov := Vector3(velocidad_real.x, 0.0, velocidad_real.z)
	if deseo_dir.length_squared() > 0.01:
		direccion_mirada = direccion_mirada.slerp(deseo_dir, minf(1.0, dt * 12.0)).normalized()
	elif dir_mov.length_squared() > 0.04:
		direccion_mirada = direccion_mirada.slerp(dir_mov.normalized(), minf(1.0, dt * 10.0)).normalized()


func _aplicar_altura_capsula(p_agachado: bool) -> void:
	if _capsula == null or _colision == null:
		return
	var h := ALTURA_AGACHADO if p_agachado else ALTURA_PIE
	_capsula.height = h
	_colision.position = Vector3(0.0, h * 0.5, 0.0)


func _hay_espacio_para_levantarse() -> bool:
	var w3d := get_world_3d()
	if w3d == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, ALTURA_AGACHADO * 0.6, 0.0),
		global_position + Vector3(0.0, ALTURA_PIE + 0.06, 0.0),
		1
	)
	return w3d.direct_space_state.intersect_ray(q).is_empty()


func _hay_espacio_salto() -> bool:
	var w3d := get_world_3d()
	if w3d == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, ALTURA_PIE * 0.7, 0.0),
		global_position + Vector3(0.0, ALTURA_PIE + 0.45, 0.0),
		1
	)
	return w3d.direct_space_state.intersect_ray(q).is_empty()


func _intentar_subir_escalon(dir_xz: Vector3, dist_paso: float) -> void:
	# Nunca tratar una pared alta como escalón: verificar que arriba esté despejado.
	var paso_adelante := dir_xz * maxf(0.16, dist_paso + 0.06)
	var xf_actual := global_transform
	if test_move(xf_actual, Vector3(0.0, ALTURA_PASO_MAX, 0.0)):
		return
	var xf_arriba := xf_actual.translated(Vector3(0.0, ALTURA_PASO_MAX, 0.0))
	if test_move(xf_arriba, paso_adelante):
		return
	var xf_adelante := xf_arriba.translated(paso_adelante)
	# Verificar además que la pendiente donde aterriza no sea un muro o talud imposible.
	var w3d := get_world_3d()
	if w3d != null:
		var origen_r := xf_adelante.origin + Vector3(0.0, 0.10, 0.0)
		var fin_r := xf_adelante.origin - Vector3(0.0, ALTURA_PASO_MAX + 0.15, 0.0)
		var q := PhysicsRayQueryParameters3D.create(origen_r, fin_r, 1)
		var hit := w3d.direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return
		var normal_hit: Vector3 = hit.get("normal", Vector3.UP)
		if normal_hit.angle_to(Vector3.UP) > floor_max_angle:
			return
		var nueva_y := float((hit.get("position", xf_adelante.origin) as Vector3).y)
		var subida := nueva_y - global_position.y
		if subida > 0.01 and subida <= ALTURA_PASO_MAX + 0.02:
			global_position = Vector3(xf_adelante.origin.x, nueva_y + 0.01, xf_adelante.origin.z)


func _ajustar_cota_terreno() -> void:
	_en_terreno = false
	if rural == null or not ("mapa" in rural) or rural.mapa == null:
		return

	var info_losa := {"sobre_losa": false, "cota_min": -9999.0}
	if gestor_interiores != null and gestor_interiores.has_method("consultar_soporte_interior"):
		info_losa = gestor_interiores.call("consultar_soporte_interior", global_position)

	if bool(info_losa.get("sobre_losa", false)):
		var cota_min := float(info_losa.get("cota_min", -9999.0))
		if global_position.y < cota_min - 0.05:
			global_position.y = cota_min
			if velocity.y < 0.0:
				velocity.y = 0.0
			_en_terreno = true
		return

	var h_terr := float(rural.mapa.altura(global_position.x, global_position.z))
	if global_position.y <= h_terr + 0.03 and velocity.y <= 0.05:
		global_position.y = h_terr
		velocity.y = 0.0
		_en_terreno = true


func _inicializar_pool_proxies() -> void:
	_contenedor_proxies = Node3D.new()
	_contenedor_proxies.name = "ColisionesEntornoPersonaje03D"
	for i in POOL_PROXIES_ENTORNO:
		var sb := StaticBody3D.new()
		sb.name = "ProxyEntorno_%d" % i
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3.ONE
		cs.shape = box
		cs.disabled = true
		sb.add_child(cs)
		_contenedor_proxies.add_child(sb)
		_proxies.append(sb)
		_formas_proxies.append(box)


func _desactivar_proxies() -> void:
	for sb: StaticBody3D in _proxies:
		if is_instance_valid(sb) and sb.get_child_count() > 0:
			var cs := sb.get_child(0) as CollisionShape3D
			if cs != null:
				cs.disabled = true


func _sincronizar_proxies_entorno() -> void:
	_desactivar_proxies()
	if not activo or rural == null:
		return
	if _contenedor_proxies != null and _contenedor_proxies.get_parent() == null:
		var vp: Node = rural.get("mundo") if "mundo" in rural else get_parent()
		if vp != null:
			vp.add_child(_contenedor_proxies)

	var candidatos: Array[Dictionary] = []
	var p2 := Vector2(global_position.x, global_position.z)
	var ciudad: Variant = rural.editor.ciudad if ("editor" in rural and rural.editor != null and "ciudad" in rural.editor) else null

	# 1. Edificios procedurales CERRADOS (cuyo interior 3D detallado no está activo).
	if ciudad != null and "objetos" in ciudad:
		for o_v: Variant in (ciudad.objetos as Dictionary).values():
			if not (o_v is Dictionary):
				continue
			var o: Dictionary = o_v
			if str(o.get("clase", "")) != "obra":
				continue
			var oid := int(o.get("id", -1))
			if gestor_interiores != null and gestor_interiores.has_method("esta_interior_activo"):
				if bool(gestor_interiores.call("esta_interior_activo", oid)):
					continue
			var op: Vector2 = o.get("p", Vector2.ZERO)
			var dist := op.distance_to(p2)
			if dist > RADIO_PROXIES_M + 10.0:
				continue
			var tipo := str(o.get("tipo", "R01"))
			var def := CatalogoEdificios.obtener(tipo)
			if def.is_empty():
				continue
			var tam: Vector2 = def.get("tam", Vector2(8.0, 7.0))
			var pisos := maxi(1, int(def.get("pisos", 1)))
			var alto := float(pisos) * 2.8 + 1.2
			var cota := float(o.get("cota", 0.0))
			var giro := float(o.get("giro", 0.0))
			candidatos.append({
				"dist": dist,
				"pos": Vector3(op.x, cota + alto * 0.5, op.y),
				"giro": -giro,
				"tam": Vector3(tam.x, alto, tam.y),
			})

	# 2. Cercos residenciales y muros perimetrales (`ciudad.cajas_cierres` sin edificios cuyos interiores ya incluyen cerco+portón).
	if ciudad != null and ciudad.has_method("cajas_cierres"):
		var cajas: Array = ciudad.call("cajas_cierres", true)
		for cj_v: Variant in cajas:
			if not (cj_v is Dictionary):
				continue
			var cj: Dictionary = cj_v
			var eid_c := int(cj.get("edificio_id", -1))
			if eid_c > 0 and gestor_interiores != null and gestor_interiores.has_method("esta_interior_activo"):
				if bool(gestor_interiores.call("esta_interior_activo", eid_c)):
					continue
			var cp: Vector2 = cj.get("p", Vector2.ZERO)
			var dist_c := cp.distance_to(p2)
			if dist_c > RADIO_PROXIES_M:
				continue
			var tam_c: Vector2 = cj.get("tam", Vector2(2.0, 0.35))
			var alto_c := maxf(1.2, float(cj.get("alto", 1.7)))
			var h_c := float(rural.mapa.altura(cp.x, cp.y)) if ("mapa" in rural and rural.mapa != null) else global_position.y
			candidatos.append({
				"dist": dist_c,
				"pos": Vector3(cp.x, h_c + alto_c * 0.5, cp.y),
				"giro": -float(cj.get("giro", 0.0)),
				"tam": Vector3(maxf(0.18, tam_c.x), alto_c, maxf(0.18, tam_c.y)),
			})

	# 3. Cierres del constructor 02E (`constructor_cierres`) si existen tramos cerrados adicionales.
	var cc: Variant = rural.get("constructor_cierres") if "constructor_cierres" in rural else null
	if cc != null and cc.has_method("cajas_colision"):
		var cajas_cc: Variant = cc.call("cajas_colision")
		if cajas_cc is Array:
			for c2_v: Variant in (cajas_cc as Array):
				if not (c2_v is Dictionary):
					continue
				var c2: Dictionary = c2_v
				if bool(c2.get("abierta", false)):
					continue
				var cp2: Vector2 = c2.get("p", c2.get("centro", Vector2.ZERO))
				var d2 := cp2.distance_to(p2)
				if d2 > RADIO_PROXIES_M:
					continue
				var t2: Vector2 = c2.get("tam", Vector2(1.5, 0.25))
				var a2 := maxf(1.2, float(c2.get("alto", 1.7)))
				var h2 := float(rural.mapa.altura(cp2.x, cp2.y)) if ("mapa" in rural and rural.mapa != null) else global_position.y
				candidatos.append({
					"dist": d2,
					"pos": Vector3(cp2.x, h2 + a2 * 0.5, cp2.y),
					"giro": -float(c2.get("giro", 0.0)),
					"tam": Vector3(maxf(0.18, t2.x), a2, maxf(0.18, t2.y)),
				})

	# 4. Vehículos estacionados o detenidos cercanos (`rural.flota.coches`).
	var flota_vis: Variant = rural.get("flota") if "flota" in rural else null
	if flota_vis != null and "coches" in flota_vis:
		for nodo_c: Variant in flota_vis.coches:
			if not (nodo_c is Node3D) or not is_instance_valid(nodo_c) or not (nodo_c as Node3D).visible:
				continue
			var n3 := nodo_c as Node3D
			var dc := Vector2(n3.global_position.x, n3.global_position.z).distance_to(p2)
			if dc > RADIO_PROXIES_M:
				continue
			candidatos.append({
				"dist": dc,
				"pos": n3.global_position + Vector3(0.0, 0.85, 0.0),
				"basis": n3.global_transform.basis.orthonormalized(),
				"tam": Vector3(1.92, 1.65, 4.45),
			})

	candidatos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.dist) < float(b.dist)
	)

	var limite := mini(candidatos.size(), _proxies.size())
	for i in limite:
		var cd: Dictionary = candidatos[i]
		var sb := _proxies[i]
		var cs := sb.get_child(0) as CollisionShape3D
		var bx := _formas_proxies[i]
		bx.size = cd.get("tam", Vector3.ONE)
		if cd.has("basis"):
			sb.global_transform = Transform3D(cd["basis"] as Basis, cd["pos"] as Vector3)
		else:
			sb.global_transform = Transform3D(Basis(Vector3.UP, float(cd.get("giro", 0.0))), cd["pos"] as Vector3)
		cs.disabled = false
