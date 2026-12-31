extends Node3D
class_name GestorMultitudes
## Gestor de multitudes peatonales (Sprint 03A.1).
## - Instancia Humanos V1 reales (H01..H05 + variaciones deterministas por semilla).
## - Alterna en caliente entre Humanos V1 y cápsulas de diagnóstico económicas.
## - Movimiento natural: aceleración/desaceleración, giro suavizado, desplazamiento
##   lateral en vereda, adaptación a curvas y pendientes, velocidades individuales.
## - Evitación local O(n) con rejilla espacial (`EvitacionLocal`).
## - Cola incremental de rutas con presupuesto por cuadro (`ColaRutas`).
## - Actividades: vivienda -> vereda -> cruce -> paradero (fila / sentado) -> regreso.
## - LOD consciente de distancia 3D y cámara ortográfica (size) con histéresis.
## - Proveedor de ciudadanos reemplazable para conectar el núcleo 02F de Codex.

const HumanoEscena := preload("res://rendering/humanos_v1/humano_v1.tscn")
const PerfilHumano := preload("res://rendering/humanos_v1/perfil_humano.gd")
const EvitacionLocal := preload("res://simulation/peatones/evitacion_local.gd")
const ColaRutas := preload("res://simulation/peatones/cola_rutas.gd")
const SeguridadVial := preload("res://simulation/peatones/seguridad_vial_peatonal.gd")

const ARQUETIPOS := ["H01", "H02", "H03", "H04", "H05"]
const ALTURAS_BASE := {"H01": 1.74, "H02": 1.65, "H03": 1.78, "H04": 1.58, "H05": 1.85}

const ACEL_M_S2 := 2.4
const DECEL_M_S2 := 3.2
const LOTE_SPAWN_POR_CUADRO := 8

## Proveedor opcional para futura integración 02F (Codex):
## func(indice: int, semilla: int) -> Dictionary {id, semilla, arquetipo, altura_m, velocidad_base}
var proveedor_ciudadanos: Callable = Callable()

var navegacion: Node = null
var evitacion := EvitacionLocal.new()
var cola_rutas := ColaRutas.new()

var semilla_base: int = 37127
var poblacion_objetivo: int = 50
var usar_humanos_v1: bool = true
var pausado_peatones: bool = false

## Ciudadanos activos: Array[Dictionary]
var ciudadanos: Array[Dictionary] = []
var _nodos_humano: Dictionary = {} # ciudadano_id (int) -> Node3D (HumanoV1)
var _contenedor_humanos := Node3D.new()
var _mmi_capsulas := MultiMeshInstance3D.new()
var _reservas_paradero: Dictionary = {} # "paradero_id|slot" -> ciudadano_id (int)
var _pendientes_spawn: int = 0
var _siguiente_id: int = 1
var _rng := RandomNumberGenerator.new()
var _puntos_spawn: Array[Dictionary] = []
var _viviendas_disponibles: Array[Dictionary] = []
var _paraderos_disponibles: Array[Dictionary] = []
var _acum_lod: float = 0.0
var _tiempo_sim_local: float = 0.0

# Métricas de rendimiento y calidad
var tiempo_paso_ms: float = 0.0
var tiempo_anim_lod_ms: float = 0.0
var conteo_lods := [0, 0, 0]
var bloqueados_sin_causa: int = 0
var replanificaciones_totales: int = 0


func _ready() -> void:
	_contenedor_humanos.name = "HumanosV1"
	add_child(_contenedor_humanos)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.68
	cap.radial_segments = 8
	cap.rings = 4
	mm.mesh = cap
	_mmi_capsulas.name = "CapsulasDiagnostico"
	_mmi_capsulas.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	_mmi_capsulas.material_override = mat
	_mmi_capsulas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi_capsulas.visible = not usar_humanos_v1
	add_child(_mmi_capsulas)


func configurar(nav: Node, p_semilla: int = 37127) -> void:
	navegacion = nav
	semilla_base = p_semilla
	_rng.seed = semilla_base
	_recolectar_puntos_mundo()


func establecer_poblacion(cantidad: int, inmediato: bool = false) -> void:
	poblacion_objetivo = clampi(cantidad, 0, 500)
	_recolectar_puntos_mundo()

	# Reducir si sobran ciudadanos.
	while ciudadanos.size() > poblacion_objetivo:
		var ult: Dictionary = ciudadanos.pop_back()
		_liberar_ciudadano(ult)

	_pendientes_spawn = maxi(0, poblacion_objetivo - ciudadanos.size())
	if inmediato and _pendientes_spawn > 0:
		_generar_lote(_pendientes_spawn)
		_pendientes_spawn = 0


func reiniciar_poblacion(cantidad: int = -1, inmediato: bool = false) -> void:
	var objetivo := poblacion_objetivo if cantidad < 0 else cantidad
	limpiar_todo()
	_rng.seed = semilla_base
	_siguiente_id = 1
	establecer_poblacion(objetivo, inmediato)


func limpiar_todo() -> void:
	cola_rutas.limpiar()
	for c: Dictionary in ciudadanos:
		_liberar_nodo_humano(int(c.id))
	ciudadanos.clear()
	_reservas_paradero.clear()
	_pendientes_spawn = 0
	if _mmi_capsulas.multimesh != null:
		_mmi_capsulas.multimesh.instance_count = 0


func alternar_representacion(humanos: bool) -> void:
	if usar_humanos_v1 == humanos:
		return
	usar_humanos_v1 = humanos
	_contenedor_humanos.visible = usar_humanos_v1
	_mmi_capsulas.visible = not usar_humanos_v1
	if usar_humanos_v1:
		for c: Dictionary in ciudadanos:
			if not _nodos_humano.has(int(c.id)):
				_crear_nodo_humano(c)
	else:
		_actualizar_capsulas()


func provocar_replanificacion_masiva() -> int:
	if navegacion == null:
		return 0
	var count := 0
	for c: Dictionary in ciudadanos:
		if str(c.estado) == "CRUZANDO":
			continue
		var dest := _elegir_destino_para(c)
		c.destino = dest.pos
		c.destino_tipo = dest.tipo
		c.paradero_objetivo = dest.get("paradero_id", "")
		c.slot_objetivo = int(dest.get("slot", -1))
		_solicitar_ruta(c, ColaRutas.PRIO_ALTA)
		count += 1
	return count


func notificar_cambio_red() -> void:
	_recolectar_puntos_mundo()
	if navegacion == null:
		return
	var rev: int = int(navegacion.call("obtener_revision"))
	for c: Dictionary in ciudadanos:
		if int(c.revision_ruta) != rev and str(c.estado) != "CRUZANDO":
			replanificaciones_totales += 1
			_solicitar_ruta(c, ColaRutas.PRIO_ALTA)


## Avanza la simulación de multitudes, cola de rutas, evitación local y LOD.
func paso(dt: float, camara: Camera3D = null) -> void:
	if navegacion == null or dt <= 0.0:
		return
	var t0 := Time.get_ticks_usec()
	_tiempo_sim_local += dt

	# 1. Generación escalonada para evitar picos de frame.
	if _pendientes_spawn > 0:
		var lote := mini(_pendientes_spawn, LOTE_SPAWN_POR_CUADRO)
		_generar_lote(lote)
		_pendientes_spawn -= lote

	# 2. Procesar cola de rutas dentro del presupuesto por cuadro.
	cola_rutas.procesar(navegacion)

	if pausado_peatones:
		for c: Dictionary in ciudadanos:
			_sincronizar_visual(c, Vector3.ZERO, dt)
		tiempo_paso_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		return

	var grafo: RefCounted = navegacion.call("obtener_grafo")
	var rev_actual: int = int(navegacion.call("obtener_revision"))

	# 3. Calcular velocidad deseada y estado lógico de cada ciudadano.
	for c: Dictionary in ciudadanos:
		_preparar_deseo(c, rev_actual, dt)

	# 4. Evitación local en O(n) con rejilla espacial.
	var vels_evit := evitacion.resolver_paso(ciudadanos, grafo)

	# 5. Integrar movimiento natural (aceleración, pendiente, altura del terreno).
	bloqueados_sin_causa = 0
	for i in ciudadanos.size():
		var c: Dictionary = ciudadanos[i]
		_integrar_movimiento(c, vels_evit[i], grafo, dt)
		_sincronizar_visual(c, c.velocidad, dt)

	if not usar_humanos_v1:
		_actualizar_capsulas()

	tiempo_paso_ms = float(Time.get_ticks_usec() - t0) / 1000.0

	# 6. Actualizar LOD (consciente de cámara ortográfica y distancia) a ~4 Hz.
	_acum_lod += dt
	if camara != null and _acum_lod >= 0.25:
		_acum_lod = 0.0
		var tl0 := Time.get_ticks_usec()
		_actualizar_lods(camara)
		tiempo_anim_lod_ms = float(Time.get_ticks_usec() - tl0) / 1000.0


func _preparar_deseo(c: Dictionary, rev_actual: int, dt: float) -> void:
	var est := str(c.estado)

	# Comprobar si la revisión de red cambió (sin interrumpir cruce ya iniciado).
	if int(c.revision_ruta) != rev_actual and not bool(c.ruta_en_cola) and est not in ["CRUZANDO", "ESPERANDO_PARADERO", "SENTADO"]:
		replanificaciones_totales += 1
		_solicitar_ruta(c, ColaRutas.PRIO_ALTA)

	if est in ["ESPERANDO_PARADERO", "SENTADO"]:
		c.vel_deseada = Vector3.ZERO
		c.tiempo_espera = float(c.tiempo_espera) + dt
		if float(c.tiempo_espera) >= float(c.duracion_espera):
			_liberar_reserva_paradero(c)
			# Levantarse y regresar a su vivienda o elegir nuevo destino.
			var dest := _elegir_destino_para(c, true)
			c.destino = dest.pos
			c.destino_tipo = dest.tipo
			c.paradero_objetivo = dest.get("paradero_id", "")
			c.slot_objetivo = int(dest.get("slot", -1))
			c.estado = "CAMINANDO"
			c.tiempo_espera = 0.0
			_solicitar_ruta(c, ColaRutas.PRIO_NORMAL)
		return

	if est == "BLOQUEADO":
		c.vel_deseada = Vector3.ZERO
		c.tiempo_espera = float(c.tiempo_espera) + dt
		if float(c.tiempo_espera) > 3.5 and not bool(c.ruta_en_cola):
			c.tiempo_espera = 0.0
			var dest := _elegir_destino_para(c)
			c.destino = dest.pos
			c.destino_tipo = dest.tipo
			_solicitar_ruta(c, ColaRutas.PRIO_BAJA)
		return

	var ruta: PackedVector3Array = c.ruta
	var idx := int(c.indice_tramo)
	if ruta.size() < 2 or idx >= ruta.size() - 1:
		c.vel_deseada = Vector3.ZERO
		if not bool(c.ruta_en_cola):
			var dest := _elegir_destino_para(c)
			c.destino = dest.pos
			c.destino_tipo = dest.tipo
			c.paradero_objetivo = dest.get("paradero_id", "")
			c.slot_objetivo = int(dest.get("slot", -1))
			_solicitar_ruta(c, ColaRutas.PRIO_NORMAL)
		return

	# Evaluar seguridad vial antes de ingresar a un tramo de cruce.
	var cruces: Dictionary = c.cruces_por_tramo
	if cruces.has(idx) and est != "CRUZANDO":
		var cid := str(cruces[idx])
		var ev: Dictionary = navegacion.call("evaluar_cruce", cid, float(c.velocidad_base))
		if not bool(ev.get("seguro", true)):
			c.estado = "ESPERANDO_CRUCE"
			c.cruce_actual_id = cid
			c.motivo_estado = str(ev.get("motivo", "esperando_cruce"))
			c.tiempo_espera = float(c.tiempo_espera) + dt
			c.vel_deseada = Vector3.ZERO
			return
		c.estado = "CRUZANDO"
		c.cruce_actual_id = cid
		c.motivo_estado = "cruzando_calzada"

	# Calcular objetivo con desplazamiento lateral en vereda (evita fila de hormigas).
	var p_actual: Vector3 = c.posicion
	var objetivo: Vector3 = ruta[idx + 1]
	if str(c.estado) != "CRUZANDO" and idx < ruta.size() - 2:
		var seg := Vector2(objetivo.x - ruta[idx].x, objetivo.z - ruta[idx].z)
		if seg.length_squared() > 0.04:
			var lat := Vector2(-seg.y, seg.x).normalized() * float(c.offset_lateral)
			objetivo += Vector3(lat.x, 0.0, lat.y)

	var delta := objetivo - p_actual
	var dist_xz := Vector2(delta.x, delta.z).length()

	if dist_xz < 0.42:
		c.indice_tramo = idx + 1
		if str(c.estado) == "CRUZANDO":
			c.cruce_actual_id = ""
			c.estado = "CAMINANDO"
			c.motivo_estado = ""
		if int(c.indice_tramo) >= ruta.size() - 1:
			_al_llegar_destino(c)
			return
		objetivo = ruta[int(c.indice_tramo) + 1]
		delta = objetivo - p_actual
		dist_xz = maxf(0.01, Vector2(delta.x, delta.z).length())

	var dir_xz := Vector3(delta.x / maxf(0.001, dist_xz), 0.0, delta.z / maxf(0.001, dist_xz))
	var vel_obj := float(c.velocidad_base)

	# Adaptación a curvas (reducir ligeramente velocidad en giros cerrados).
	if idx + 2 < ruta.size():
		var seg_sig := (ruta[idx + 2] - ruta[idx + 1])
		seg_sig.y = 0.0
		if seg_sig.length_squared() > 0.04:
			var dot_curva := clampf(dir_xz.dot(seg_sig.normalized()), -1.0, 1.0)
			if dot_curva < 0.75 and dist_xz < 2.2:
				vel_obj *= lerpf(0.68, 1.0, maxf(0.0, dot_curva))

	# Desaceleración progresiva al acercarse al destino final o a un cruce.
	if int(c.indice_tramo) == ruta.size() - 2 and dist_xz < 1.8:
		vel_obj *= clampf(dist_xz / 1.8, 0.35, 1.0)

	# Ajuste de velocidad por pendiente del tramo.
	var pend := absf(delta.y) / maxf(0.25, dist_xz)
	if pend > 0.05:
		vel_obj *= clampf(1.0 - pend * 0.65, 0.65, 1.0)

	c.vel_deseada = dir_xz * vel_obj
	if str(c.estado) != "CRUZANDO":
		c.estado = "CAMINANDO"


func _al_llegar_destino(c: Dictionary) -> void:
	c.vel_deseada = Vector3.ZERO
	c.tiempo_espera = 0.0
	if str(c.destino_tipo) == "paradero":
		var es_asiento := int(c.slot_objetivo) == 1
		c.estado = "SENTADO" if es_asiento else "ESPERANDO_PARADERO"
		c.duracion_espera = _rng.randf_range(5.0, 11.0)
		c.motivo_estado = "sentado_en_paradero" if es_asiento else "esperando_en_paradero"
		# Orientar hacia la calle (frente del paradero).
		for pa: Dictionary in _paraderos_disponibles:
			if str(pa.get("id", "")) == str(c.paradero_objetivo):
				var fr: Vector2 = pa.get("frente", Vector2(0, 1))
				c.direccion = Vector3(fr.x, 0.0, fr.y).normalized()
				break
	else:
		c.estado = "ESPERANDO_PARADERO"
		c.duracion_espera = _rng.randf_range(2.5, 6.0)
		c.motivo_estado = "pausa_en_destino"


func _integrar_movimiento(c: Dictionary, vel_objetivo: Vector3, grafo: RefCounted, dt: float) -> void:
	var v_act: Vector3 = c.velocidad
	var tasa := ACEL_M_S2 if vel_objetivo.length_squared() > v_act.length_squared() else DECEL_M_S2
	v_act = v_act.move_toward(vel_objetivo, tasa * dt)
	c.velocidad = v_act

	var pos: Vector3 = c.posicion
	var rapidez := Vector2(v_act.x, v_act.z).length()
	if rapidez > 0.03:
		var cand := pos + Vector3(v_act.x, 0.0, v_act.z) * dt
		# Verificar altura real del terreno (sin flotar ni atravesar vereda).
		if grafo != null:
			cand.y = grafo._altura(cand.x, cand.z)
		c.posicion = cand
		c.distancia_recorrida = float(c.distancia_recorrida) + rapidez * dt
		var dir_n := Vector3(v_act.x, 0.0, v_act.z).normalized()
		c.direccion = (c.direccion as Vector3).lerp(dir_n, minf(1.0, dt * 8.0)).normalized()
		c.tiempo_inmovil = 0.0
	else:
		if str(c.estado) == "CAMINANDO":
			c.tiempo_inmovil = float(c.tiempo_inmovil) + dt
			if float(c.tiempo_inmovil) > 4.0:
				bloqueados_sin_causa += 1


func _sincronizar_visual(c: Dictionary, vel: Vector3, _dt: float) -> void:
	if not usar_humanos_v1:
		return
	var cid := int(c.id)
	var nodo: Node3D = _nodos_humano.get(cid)
	if nodo == null or not is_instance_valid(nodo):
		return

	var pos_vis: Vector3 = c.posicion
	var est := str(c.estado)
	# Ajuste vertical al sentarse para evitar atravesar la banca del paradero.
	if est == "SENTADO":
		pos_vis.y += 0.10
	nodo.position = pos_vis

	var dir: Vector3 = c.direccion
	var rapidez := Vector2(vel.x, vel.z).length()
	var accion := &"quieto"
	if est == "SENTADO":
		accion = &"sentado"
	elif est in ["ESPERANDO_CRUCE", "ESPERANDO_PARADERO"]:
		accion = &"esperar"
	elif rapidez > 2.3:
		accion = &"correr"
	elif rapidez > 0.08:
		accion = &"caminar"
	else:
		accion = &"esperar" if est == "BLOQUEADO" else &"quieto"

	nodo.call("establecer_accion", accion)
	nodo.call("establecer_movimiento", vel, dir)


func _actualizar_lods(camara: Camera3D) -> void:
	conteo_lods = [0, 0, 0]
	if not usar_humanos_v1:
		return
	var es_orto := camara.projection == Camera3D.PROJECTION_ORTHOGONAL
	var cam_pos := camara.global_position
	var orto_size := camara.size if es_orto else 0.0

	for c: Dictionary in ciudadanos:
		var cid := int(c.id)
		var nodo: Node3D = _nodos_humano.get(cid)
		if nodo == null or not is_instance_valid(nodo):
			continue
		var lod_act := int(c.lod_actual)
		# Para cámara ortográfica el tamaño proyectado depende de `size`, no de la distancia 3D.
		var metrica := orto_size if es_orto else cam_pos.distance_to(c.posicion)

		var nuevo_lod := lod_act
		if lod_act == 0:
			if metrica > 38.0:
				nuevo_lod = 1
		elif lod_act == 1:
			if metrica < 30.0:
				nuevo_lod = 0
			elif metrica > 82.0:
				nuevo_lod = 2
		else:
			if metrica < 70.0:
				nuevo_lod = 1

		if nuevo_lod != lod_act:
			c.lod_actual = nuevo_lod
			nodo.call("establecer_lod", nuevo_lod)
		conteo_lods[nuevo_lod] += 1


func _actualizar_capsulas() -> void:
	if _mmi_capsulas.multimesh == null:
		return
	_mmi_capsulas.multimesh.instance_count = ciudadanos.size()
	for i in ciudadanos.size():
		var c: Dictionary = ciudadanos[i]
		var pos: Vector3 = c.posicion
		var t := Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 0.85, 0.0))
		_mmi_capsulas.multimesh.set_instance_transform(i, t)
		_mmi_capsulas.multimesh.set_instance_color(i, _color_estado(str(c.estado)))


func _generar_lote(cantidad: int) -> void:
	if _puntos_spawn.is_empty():
		return
	for _i in cantidad:
		var idx_id := _siguiente_id
		_siguiente_id += 1
		var c := _crear_registro_ciudadano(idx_id)
		ciudadanos.append(c)
		if usar_humanos_v1:
			_crear_nodo_humano(c)
		_solicitar_ruta(c, ColaRutas.PRIO_BAJA)


func _crear_registro_ciudadano(cid: int) -> Dictionary:
	var semilla := semilla_base + cid * 97
	var arq := ""
	var altura := 1.72
	var vel_base := 1.35

	if proveedor_ciudadanos.is_valid():
		var ext: Dictionary = proveedor_ciudadanos.call(cid, semilla)
		arq = str(ext.get("arquetipo", ARQUETIPOS[(cid - 1) % ARQUETIPOS.size()]))
		altura = float(ext.get("altura_m", ALTURAS_BASE.get(arq, 1.72)))
		vel_base = float(ext.get("velocidad_base", 1.35))
	else:
		arq = ARQUETIPOS[(cid - 1) % ARQUETIPOS.size()]
		var rng_c := RandomNumberGenerator.new()
		rng_c.seed = semilla
		altura = float(ALTURAS_BASE.get(arq, 1.72)) + rng_c.randf_range(-0.04, 0.04)
		if arq == "H04":
			vel_base = rng_c.randf_range(0.75, 1.12)
		elif rng_c.randf() < 0.18:
			vel_base = rng_c.randf_range(1.62, 1.95)
		else:
			vel_base = rng_c.randf_range(1.12, 1.58)

	# Distribuir el spawn entre distintos nodos (evita aglomeración en un punto).
	var pt_idx := (cid * 7 + _rng.randi_range(0, 3)) % _puntos_spawn.size()
	var sp: Dictionary = _puntos_spawn[pt_idx]
	var pos_ini: Vector3 = sp.pos
	var offset_lat := _rng.randf_range(-0.28, 0.28)

	var viv_id := -1
	if not _viviendas_disponibles.is_empty():
		var viv: Dictionary = _viviendas_disponibles[(cid - 1) % _viviendas_disponibles.size()]
		viv_id = int(viv.edificio_id)

	var reg := {
		"id": cid,
		"semilla": semilla,
		"arquetipo": arq,
		"altura_m": snappedf(altura, 0.01),
		"velocidad_base": snappedf(vel_base, 0.02),
		"offset_lateral": offset_lat,
		"radio": 0.30,
		"dist_personal": 0.92,
		"posicion": pos_ini,
		"velocidad": Vector3.ZERO,
		"vel_deseada": Vector3.ZERO,
		"direccion": Vector3(0, 0, -1),
		"estado": "CAMINANDO",
		"motivo_estado": "",
		"vivienda_id": viv_id,
		"destino": pos_ini,
		"destino_tipo": "vereda",
		"paradero_objetivo": "",
		"slot_objetivo": -1,
		"ruta": PackedVector3Array(),
		"cruces_por_tramo": {},
		"indice_tramo": 0,
		"revision_ruta": -1,
		"ruta_en_cola": false,
		"cruce_actual_id": "",
		"tiempo_espera": 0.0,
		"duracion_espera": 0.0,
		"tiempo_inmovil": 0.0,
		"distancia_recorrida": 0.0,
		"lod_actual": 0,
	}
	var dest := _elegir_destino_para(reg)
	reg.destino = dest.pos
	reg.destino_tipo = dest.tipo
	reg.paradero_objetivo = dest.get("paradero_id", "")
	reg.slot_objetivo = int(dest.get("slot", -1))
	return reg


func _crear_nodo_humano(c: Dictionary) -> void:
	var h: Node3D = HumanoEscena.instantiate()
	h.name = "Humano_%d" % int(c.id)
	_contenedor_humanos.add_child(h)
	# Mantener los primeros 5 con sus arquetipos canónicos; el resto añade variedad procedural.
	var cfg := {
		"id": int(c.id),
		"semilla": int(c.semilla),
		"arquetipo": str(c.arquetipo),
		"altura_m": float(c.altura_m),
		"lod": int(c.lod_actual),
	}
	if int(c.id) > 5:
		var rng_v := RandomNumberGenerator.new()
		rng_v.seed = int(c.semilla) * 31
		cfg["piel"] = rng_v.randi_range(0, PerfilHumano.PIELES.size() - 1)
	h.call("configurar", cfg)
	h.position = c.posicion
	# Desfasar fase inicial de caminata para que no marchen sincronizados.
	if "_fase" in h:
		h.set("_fase", fmod(float(int(c.id)) * 1.37, TAU))
	_nodos_humano[int(c.id)] = h


func _liberar_ciudadano(c: Dictionary) -> void:
	var cid := int(c.id)
	cola_rutas.cancelar_agente(cid)
	_liberar_reserva_paradero(c)
	_liberar_nodo_humano(cid)


func _liberar_nodo_humano(cid: int) -> void:
	if _nodos_humano.has(cid):
		var n: Node3D = _nodos_humano[cid]
		_nodos_humano.erase(cid)
		if is_instance_valid(n):
			n.queue_free()


func _solicitar_ruta(c: Dictionary, prioridad: int) -> void:
	c.ruta_en_cola = true
	var cid := int(c.id)
	cola_rutas.encolar(cid, c.posicion, c.destino, func(res: Dictionary) -> void:
		_aplicar_resultado_ruta(cid, res)
	, prioridad, {})


func _aplicar_resultado_ruta(cid: int, res: Dictionary) -> void:
	for c: Dictionary in ciudadanos:
		if int(c.id) != cid:
			continue
		c.ruta_en_cola = false
		c.revision_ruta = int(res.get("revision", 0))
		var cruces_map := {}
		if bool(res.get("ok", false)):
			c.ruta = res.get("puntos", PackedVector3Array())
			c.indice_tramo = 0
			for ci: Dictionary in res.get("cruces_en_ruta", []):
				cruces_map[int(ci.get("indice_entrada", -1))] = str(ci.get("cruce_id", ""))
			c.cruces_por_tramo = cruces_map
			if str(c.estado) != "CRUZANDO":
				c.estado = "CAMINANDO"
				c.motivo_estado = ""
		else:
			c.ruta = PackedVector3Array()
			c.cruces_por_tramo = {}
			c.estado = "BLOQUEADO"
			c.motivo_estado = str(res.get("motivo", "sin_ruta"))
		return


func _recolectar_puntos_mundo() -> void:
	_puntos_spawn.clear()
	_viviendas_disponibles.clear()
	_paraderos_disponibles.clear()
	if navegacion == null:
		return
	var grafo: RefCounted = navegacion.call("obtener_grafo")
	if grafo == null:
		return
	for nd: Dictionary in grafo.nodos:
		var t := str(nd.tipo)
		if t in ["vereda", "esquina", "acceso_edificio", "paradero_espera"]:
			# Solo incluir nodos con al menos una arista habilitada.
			var nid := int(nd.id)
			var ok := false
			for ar: Dictionary in grafo.adyacencia[nid]:
				if bool(ar.habilitada):
					ok = true
					break
			if ok:
				_puntos_spawn.append({"pos": nd.pos, "tipo": t})

	for eid: Variant in grafo.accesos_por_edificio:
		for acc: Dictionary in grafo.accesos_por_edificio[eid]:
			if bool(acc.get("habilitado", false)) and str(acc.get("tipo", "")) == "puerta":
				_viviendas_disponibles.append({"edificio_id": int(eid), "pos": acc.posicion})
				break

	_paraderos_disponibles = navegacion.call("obtener_paraderos")


func _elegir_destino_para(c: Dictionary, priorizar_vivienda: bool = false) -> Dictionary:
	# 1. Regreso a su vivienda de referencia si corresponde.
	if priorizar_vivienda and int(c.vivienda_id) > 0:
		for v: Dictionary in _viviendas_disponibles:
			if int(v.edificio_id) == int(c.vivienda_id) and (v.pos as Vector3).distance_to(c.posicion) > 6.0:
				return {"pos": v.pos, "tipo": "vivienda"}

	# 2. 28% probabilidad de ir a un paradero con slot libre (reservar posición individual).
	if not _paraderos_disponibles.is_empty() and _rng.randf() < 0.28:
		var pa: Dictionary = _paraderos_disponibles[_rng.randi_range(0, _paraderos_disponibles.size() - 1)]
		var pid := str(pa.get("id", "paradero"))
		var slots: Array = pa.get("posiciones_espera", [])
		for si in slots.size():
			var k := "%s|%d" % [pid, si]
			if not _reservas_paradero.has(k):
				_reservas_paradero[k] = int(c.id)
				return {"pos": slots[si], "tipo": "paradero", "paradero_id": pid, "slot": si}

	# 3. 35% probabilidad de visitar un acceso de vivienda/comercio.
	if not _viviendas_disponibles.is_empty() and _rng.randf() < 0.35:
		var v: Dictionary = _viviendas_disponibles[_rng.randi_range(0, _viviendas_disponibles.size() - 1)]
		if (v.pos as Vector3).distance_to(c.posicion) > 6.0:
			return {"pos": v.pos, "tipo": "vivienda"}

	# 4. Cualquier punto transitable distante de la red.
	if not _puntos_spawn.is_empty():
		for _intento in 6:
			var p: Dictionary = _puntos_spawn[_rng.randi_range(0, _puntos_spawn.size() - 1)]
			if (p.pos as Vector3).distance_to(c.posicion) > 12.0:
				return {"pos": p.pos, "tipo": str(p.tipo)}
		return {"pos": _puntos_spawn[0].pos, "tipo": str(_puntos_spawn[0].tipo)}

	return {"pos": c.posicion, "tipo": "vereda"}


func _liberar_reserva_paradero(c: Dictionary) -> void:
	var cid := int(c.id)
	for k: String in _reservas_paradero.keys():
		if int(_reservas_paradero[k]) == cid:
			_reservas_paradero.erase(k)


func obtener_ciudadano(indice: int) -> Dictionary:
	if indice < 0 or indice >= ciudadanos.size():
		return {}
	return ciudadanos[indice]


func obtener_metricas() -> Dictionary:
	var caminando := 0
	var esperando := 0
	var cruzando := 0
	var sentados := 0
	var sin_ruta := 0
	var bloqueados := 0
	for c: Dictionary in ciudadanos:
		match str(c.estado):
			"CAMINANDO": caminando += 1
			"ESPERANDO_CRUCE", "ESPERANDO_PARADERO": esperando += 1
			"CRUZANDO": cruzando += 1
			"SENTADO": sentados += 1
			"BLOQUEADO":
				bloqueados += 1
				if (c.ruta as PackedVector3Array).is_empty():
					sin_ruta += 1
	return {
		"total": ciudadanos.size(),
		"objetivo": poblacion_objetivo,
		"pendientes_spawn": _pendientes_spawn,
		"caminando": caminando,
		"esperando": esperando,
		"cruzando": cruzando,
		"sentados": sentados,
		"sin_ruta": sin_ruta,
		"bloqueados": bloqueados,
		"bloqueados_sin_causa": bloqueados_sin_causa,
		"replanificaciones": replanificaciones_totales,
		"tiempo_paso_ms": snappedf(tiempo_paso_ms, 0.01),
		"tiempo_lod_ms": snappedf(tiempo_anim_lod_ms, 0.01),
		"lods": conteo_lods.duplicate(),
		"usar_humanos_v1": usar_humanos_v1,
		"pausado": pausado_peatones,
		"cola_rutas": cola_rutas.obtener_metricas(),
		"evitacion": evitacion.obtener_metricas(),
	}


static func _color_estado(est: String) -> Color:
	match est:
		"CAMINANDO": return Color(0.22, 0.95, 0.38)
		"ESPERANDO_CRUCE": return Color(1.0, 0.76, 0.12)
		"CRUZANDO": return Color(0.18, 0.92, 1.0)
		"ESPERANDO_PARADERO", "SENTADO": return Color(0.32, 0.56, 1.0)
		"BLOQUEADO": return Color(0.98, 0.22, 0.22)
		_: return Color(0.7, 0.7, 0.75)
