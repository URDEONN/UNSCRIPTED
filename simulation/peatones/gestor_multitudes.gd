extends Node3D
class_name GestorMultitudes
## Gestor de multitudes peatonales (Sprint 03A.2).
## - Instancia Humanos V1.1 reales (Codex, H01..H05 + variaciones deterministas por semilla).
## - Alterna en caliente entre Humanos V1.1 y cápsulas de diagnóstico económicas.
## - Movimiento natural sobre corredores transitables con anchura real + evitación O(n).
## - Cola incremental de rutas (`ColaRutas`) + invalidación por revisión y expansión urbana (F05).
## - Cola presupuestada de cambios de LOD sin congelaciones al hacer zoom (F03).
## - Detector de progreso individual y recuperación escalonada de bloqueos sin teletransporte (F01/F02).
## - Coordinación con `CoordinadorCruces`: evita atravesar vehículos y rodea autos detenidos (F07/F08).
## - Sincronización de escala temporal con el reloj autoritativo del mundo (F04).

const Inteligencia := preload("res://simulation/ciudadanos_ia/inteligencia_ciudadana.gd")
const HumanoEscena := preload("res://rendering/humanos_v1/humano_v1.tscn")
const PerfilHumano := preload("res://rendering/humanos_v1/perfil_humano.gd")
const EvitacionLocal := preload("res://simulation/peatones/evitacion_local.gd")
const DesvioLocal := preload("res://simulation/peatones/desvio_local_03f.gd")
const ColaRutas := preload("res://simulation/peatones/cola_rutas.gd")
const SeguridadVial := preload("res://simulation/peatones/seguridad_vial_peatonal.gd")
const CoordinadorCruces := preload("res://simulation/peatones/coordinador_cruces.gd")

const ARQUETIPOS := ["H01", "H02", "H03", "H04", "H05"]
const ALTURAS_BASE := {"H01": 1.74, "H02": 1.65, "H03": 1.78, "H04": 1.58, "H05": 1.85}

const ACEL_M_S2 := 2.6
const DECEL_M_S2 := 3.4
const LOTE_SPAWN_POR_CUADRO := 8
const PRESUPUESTO_LOD_MS := 1.5
const MAX_CAMBIOS_LOD_CUADRO := 6

## Proveedor opcional para futura integración 02F (Codex):
## func(indice: int, semilla: int) -> Dictionary {id, semilla, arquetipo, altura_m, velocidad_base}
var proveedor_ciudadanos: Callable = Callable()
var proveedor_objetivos_ia: Callable = Callable()
signal objetivo_ia_alcanzado(id: int, objetivo: Dictionary)

var activar_inteligencia := true
var hora_simulada := 12.0
var tiempo_inteligencia_ms := 0.0
var _inteligencia := Inteligencia.new()

var navegacion: Node = null
var evitacion := EvitacionLocal.new()
var cola_rutas := ColaRutas.new()

var semilla_base: int = 37127
var poblacion_objetivo: int = 50
var usar_humanos_v1: bool = true
var pausado_peatones: bool = false
var escala_tiempo_actual: float = 1.0

## Ciudadanos activos: Array[Dictionary]
var ciudadanos: Array[Dictionary] = []
var _ciudadanos_por_id: Dictionary = {}
var _nodos_humano: Dictionary = {} # ciudadano_id (int) -> Node3D (HumanoV1)
var _contenedor_humanos := Node3D.new()
var _mmi_capsulas := MultiMeshInstance3D.new()
var _reservas_paradero: Dictionary = {} # "paradero_id|slot" -> ciudadano_id (int)
var _pendientes_spawn: int = 0
var _siguiente_id: int = 1
var _rng := RandomNumberGenerator.new()
var _puntos_spawn: Array[Dictionary] = []
var _puntos_nuevos: Array[Dictionary] = []
var _claves_nodos_previas: Dictionary = {}
var _viviendas_disponibles: Array[Dictionary] = []
var _paraderos_disponibles: Array[Dictionary] = []
var _acum_lod: float = 0.0
var _tiempo_sim_local: float = 0.0
var _consultas_desvio_restantes := 0
var umbrales_recuperacion := Vector4(2.25, 5.0, 10.0, 20.0)
var destinos_alcanzados := 0
var _atascos_resueltos := 0
var _tiempo_recuperacion_total := 0.0
var _cola_lod: Array[Dictionary] = [] # [{cid: int, lod: int, prio: float}]
var _pendientes_lod_map: Dictionary = {} # cid -> int (lod deseado)

# Métricas de rendimiento y calidad
var tiempo_paso_ms: float = 0.0
var tiempo_anim_lod_ms: float = 0.0
var tiempo_construccion_modelos_ms: float = 0.0
var cambios_lod_ultimo_cuadro: int = 0
var conteo_lods := [0, 0, 0]
var bloqueados_sin_causa: int = 0
var recuperaciones_atasco_totales: int = 0
var tiempo_max_espera_s: float = 0.0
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
	if activar_inteligencia:
		activar_inteligencia = _inteligencia.inicializar(self)
	semilla_base = p_semilla
	_rng.seed = semilla_base
	_claves_nodos_previas.clear()
	_puntos_nuevos.clear()
	_recolectar_puntos_mundo(false)


func establecer_escala_tiempo(escala: float) -> void:
	var nueva := clampf(escala, 0.0, 10.0)
	if is_equal_approx(nueva, escala_tiempo_actual):
		return
	escala_tiempo_actual = nueva
	for cid: Variant in _nodos_humano:
		var nodo: Node3D = _nodos_humano[cid]
		if nodo != null and is_instance_valid(nodo) and nodo.has_method("establecer_escala_tiempo"):
			nodo.call("establecer_escala_tiempo", escala_tiempo_actual)


func establecer_poblacion(cantidad: int, inmediato: bool = false) -> void:
	poblacion_objetivo = clampi(cantidad, 0, 1000)
	_recolectar_puntos_mundo(false)

	for i in range(ciudadanos.size() - 1, -1, -1):
		if ciudadanos.size() <= poblacion_objetivo:
			break
		var c := ciudadanos[i]
		if str(c.estado) != "CONTROL_MANUAL":
			ciudadanos.remove_at(i)
			_liberar_ciudadano(c)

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
	_cola_lod.clear()
	_pendientes_lod_map.clear()
	for c: Dictionary in ciudadanos:
		_liberar_nodo_humano(int(c.id))
	ciudadanos.clear()
	_ciudadanos_por_id.clear()
	_reservas_paradero.clear()
	_pendientes_spawn = 0
	if _mmi_capsulas.multimesh != null:
		_mmi_capsulas.multimesh.instance_count = 0


func alternar_representacion(humanos: bool) -> void:
	if usar_humanos_v1 == humanos:
		return
	usar_humanos_v1 = humanos
	_mmi_capsulas.visible = not usar_humanos_v1
	for c: Dictionary in ciudadanos:
		if str(c.estado) == "CONTROL_MANUAL":
			continue
		var visual := obtener_visual_ciudadano(int(c.id))
		if visual != null:
			visual.visible = usar_humanos_v1
		elif usar_humanos_v1:
			_crear_nodo_humano(c)
	if not usar_humanos_v1:
		_actualizar_capsulas()


func provocar_replanificacion_masiva() -> int:
	if navegacion == null:
		return 0
	var count := 0
	for c: Dictionary in ciudadanos:
		if str(c.estado) in ["CRUZANDO", "CONTROL_MANUAL"]:
			continue
		var dest := _elegir_destino_para(c)
		c.destino = dest.pos
		c.destino_tipo = dest.tipo
		c.destino_explicito = false
		c.paradero_objetivo = dest.get("paradero_id", "")
		c.slot_objetivo = int(dest.get("slot", -1))
		_solicitar_ruta(c, ColaRutas.PRIO_ALTA)
		count += 1
	return count


## Notifica cambios dinámicos en la red (construcción/demolición de calles, viviendas, cierres).
## Resuelve F05: descarta solicitudes obsoletas, detecta nuevos sectores transitables y
## actualiza destinos de antiguos extremos conservando objetivos residenciales legítimos.
func notificar_cambio_red(limites: AABB = AABB()) -> void:
	_recolectar_puntos_mundo(true)
	if navegacion == null:
		return
	var rev: int = int(navegacion.call("obtener_revision"))
	cola_rutas.invalidar_revision(rev)
	if limites.has_volume():
		_invalidar_rutas_en_region(limites, rev)
		return

	var hay_nuevos := not _puntos_nuevos.is_empty()
	var idx_nuevo := 0
	for c: Dictionary in ciudadanos:
		if str(c.estado) in ["CRUZANDO", "CONTROL_MANUAL"]:
			continue
		var es_explicito := bool(c.get("destino_explicito", false))
		var es_vivienda := str(c.get("destino_tipo", "")) == "vivienda"
		var destino_invalido := false
		var proy: Dictionary = navegacion.call("proyectar_punto", c.destino)
		if not bool(proy.get("ok", false)) or (proy.get("posicion", c.destino) as Vector3).distance_to(c.destino) > 4.5:
			destino_invalido = true

		# Si aparecieron calles nuevas, redirigir una fracción de peatones autónomos de vereda
		# (sin pisar destinos explícitos ni visitas legítimas a viviendas existentes).
		if destino_invalido or (hay_nuevos and not es_explicito and not es_vivienda and (idx_nuevo % 2 == 0)):
			if hay_nuevos and not destino_invalido:
				var pn: Dictionary = _puntos_nuevos[idx_nuevo % _puntos_nuevos.size()]
				c.destino = pn.pos
				c.destino_tipo = str(pn.tipo)
				c.paradero_objetivo = ""
				c.slot_objetivo = -1
			else:
				var dest := _elegir_destino_para(c, false, hay_nuevos)
				c.destino = dest.pos
				c.destino_tipo = dest.tipo
				c.paradero_objetivo = dest.get("paradero_id", "")
				c.slot_objetivo = int(dest.get("slot", -1))
			idx_nuevo += 1

		if int(c.revision_ruta) != rev or destino_invalido or hay_nuevos:
			replanificaciones_totales += 1
			_solicitar_ruta(c, ColaRutas.PRIO_ALTA)


func _invalidar_rutas_en_region(limites: AABB, revision: int) -> void:
	var area := limites.grow(0.5)
	var percepcion := area.grow(12.0)
	for c: Dictionary in ciudadanos:
		if str(c.estado) == "CONTROL_MANUAL":
			continue
		var ruta: PackedVector3Array = c.ruta
		var pendiente := bool(c.ruta_en_cola)
		c.ruta_en_cola = false
		c.revision_ruta = revision
		var afectado := area.has_point(c.destino)
		for i in range(int(c.indice_tramo), ruta.size() - 1):
			if area.intersects_segment(ruta[i], ruta[i + 1]) != null:
				afectado = true
				break
		if afectado and (not percepcion.has_point(c.posicion) or str(c.estado) == "CRUZANDO"):
			var anterior: AABB = c.get("cambio_por_percibir", AABB())
			c.cambio_por_percibir = percepcion.merge(anterior) if anterior.has_volume() else percepcion
			continue
		if afectado or pendiente:
			c.vence_bloqueo = 0.0
			replanificaciones_totales += 1
			_solicitar_ruta(c, ColaRutas.PRIO_ALTA)


## Asigna un destino explícito a un ciudadano concreto (conservado ante ampliaciones de red).
func asignar_destino_explicito(cid: int, destino: Vector3, tipo: String = "explicito") -> bool:
	for c: Dictionary in ciudadanos:
		if int(c.id) == cid and str(c.estado) != "CONTROL_MANUAL":
			_liberar_reserva_paradero(c)
			c.destino = destino
			c.destino_tipo = tipo
			c.destino_explicito = true
			c.objetivo_ia = {}
			c.accion_limbo = ""
			c.indice_desvio = 0
			c.salida_03d = false
			c.paradero_objetivo = ""
			c.slot_objetivo = -1
			c.estado = "CAMINANDO"
			c.tiempo_espera = 0.0
			c.ruta = PackedVector3Array()
			c.indice_tramo = 0
			_solicitar_ruta(c, ColaRutas.PRIO_ALTA)
			return true
	return false


## Avanza la simulación de multitudes, cola de rutas, evitación local y cola de LOD.
func paso(
	dt_sim: float,
	camara: Camera3D = null,
	vehiculos_activos: Array = [],
	coordinador_cruces: RefCounted = null,
	dt_real: float = -1.0,
	actualizar_visual: bool = true
) -> void:
	if navegacion == null:
		return
	var dt_r := dt_sim if dt_real < 0.0 else dt_real
	if dt_r > 0.0:
		_consultas_desvio_restantes = 2
	var t0 := Time.get_ticks_usec()

	# 1. Generación escalonada y cola de rutas (presupuestados en tiempo real).
	if _pendientes_spawn > 0 and dt_r > 0.0:
		var lote := mini(_pendientes_spawn, LOTE_SPAWN_POR_CUADRO)
		var tc0 := Time.get_ticks_usec()
		_generar_lote(lote)
		tiempo_construccion_modelos_ms = float(Time.get_ticks_usec() - tc0) / 1000.0
		_pendientes_spawn -= lote
	else:
		tiempo_construccion_modelos_ms = 0.0

	if dt_r > 0.0:
		cola_rutas.procesar(navegacion)

	# 2. Actualizar LOD con cola presupuestada (tiempo real, sin tirones al hacer zoom).
	cambios_lod_ultimo_cuadro = 0
	if camara != null and usar_humanos_v1:
		_acum_lod += dt_r
		if _acum_lod >= 0.12:
			_acum_lod = 0.0
			_encolar_cambios_lod(camara)
		var tl0 := Time.get_ticks_usec()
		_procesar_cola_lod()
		tiempo_anim_lod_ms = float(Time.get_ticks_usec() - tl0) / 1000.0

	if dt_sim <= 0.0 or pausado_peatones:
		for c: Dictionary in ciudadanos:
			if str(c.estado) != "CONTROL_MANUAL":
				_sincronizar_visual(c, Vector3.ZERO, dt_r)
		tiempo_paso_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		return

	_tiempo_sim_local += dt_sim
	if dt_r > 0.0:
		tiempo_inteligencia_ms = 0.0
	var grafo: RefCounted = navegacion.call("obtener_grafo")
	var rev_actual: int = int(navegacion.call("obtener_revision"))

	# 3. Calcular velocidad deseada, arbitraje de cruces y rodeo de vehículos detenidos.
	for c: Dictionary in ciudadanos:
		if str(c.estado) != "CONTROL_MANUAL":
			_preparar_deseo(c, rev_actual, dt_sim, vehiculos_activos, coordinador_cruces)

	# 4. Evitación local en O(n) sobre corredores con anchura útil + huellas vehiculares.
	var vels_evit := evitacion.resolver_paso(ciudadanos, grafo, vehiculos_activos, _tiempo_sim_local, dt_sim)

	# 5. Integrar movimiento natural + detector de progreso y recuperación escalonada.
	bloqueados_sin_causa = 0
	tiempo_max_espera_s = 0.0
	for i in ciudadanos.size():
		var c: Dictionary = ciudadanos[i]
		if activar_inteligencia and _tiempo_sim_local >= float(c.get("proxima_percepcion", 0.0)):
			_actualizar_ia(c, grafo)
		if str(c.estado) == "CONTROL_MANUAL":
			continue
		_integrar_movimiento(c, vels_evit[i], grafo, evitacion.vehiculos_cercanos(c.posicion), dt_sim)
		if actualizar_visual:
			_sincronizar_visual(c, c.velocidad, dt_sim)
		if float(c.tiempo_espera) > tiempo_max_espera_s:
			tiempo_max_espera_s = float(c.tiempo_espera)

	if actualizar_visual and not usar_humanos_v1:
		_actualizar_capsulas()

	tiempo_paso_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func _actualizar_ia(c: Dictionary, grafo: RefCounted) -> void:
	var inicio := Time.get_ticks_usec()
	var intervalo := float([0.65, 1.4, 3.2][clampi(int(c.lod_actual), 0, 2)])
	var anterior := float(c.get("ultima_percepcion", _tiempo_sim_local))
	c.ultima_percepcion = _tiempo_sim_local
	c.proxima_percepcion = _tiempo_sim_local + intervalo
	var historial: PackedVector3Array = c.get("historial_posiciones", PackedVector3Array())
	var posicion: Vector3 = c.posicion
	if historial.is_empty() or posicion.distance_squared_to(historial[-1]) > 0.04:
		if historial.size() >= 8:
			historial.remove_at(0)
		historial.append(posicion)
		c.historial_posiciones = historial
	var asiento := str(c.estado) == "SENTADO" and _tiene_reserva_asiento(c)
	_inteligencia.actualizar_necesidades(c, _tiempo_sim_local - anterior, asiento)
	if str(c.estado) != "CONTROL_MANUAL":
		var radio := 6.0 if int(c.lod_actual) == 0 else 4.0
		c.radio_percepcion = radio
		var cerca := evitacion.percibir_dinamicos(c, ciudadanos, radio)
		if grafo != null:
			cerca.merge(grafo.percibir_entorno(c.posicion, radio), true)
		c.percepcion = cerca
		var obstaculo := str(c.get("obstaculo_detectado", ""))
		if not obstaculo.is_empty() and float(c.tiempo_sin_progreso) > 1.0:
			_inteligencia.recordar(c, "obstaculo:" + obstaculo, "obstaculo", c.posicion, _tiempo_sim_local + 24.0)
		_inteligencia.evocar(c, _tiempo_sim_local)
	tiempo_inteligencia_ms += float(Time.get_ticks_usec() - inicio) / 1000.0


func _tiene_reserva_asiento(c: Dictionary) -> bool:
	if int(c.slot_objetivo) != 1:
		return false
	var clave := "%s|%d" % [str(c.paradero_objetivo), int(c.slot_objetivo)]
	return int(_reservas_paradero.get(clave, -1)) == int(c.id)


func _preparar_deseo(
	c: Dictionary,
	rev_actual: int,
	dt: float,
	vehiculos_activos: Array,
	coordinador_cruces: RefCounted
) -> void:
	var est := str(c.estado)
	if est == "ESPERANDO_SALIDA_INTERIOR":
		c.vel_deseada = Vector3.ZERO
		return
	var cambio: AABB = c.get("cambio_por_percibir", AABB())
	if cambio.has_volume() and est != "CRUZANDO" and cambio.has_point(c.posicion):
		c.cambio_por_percibir = AABB()
		c.vence_bloqueo = 0.0
		replanificaciones_totales += 1
		_solicitar_ruta(c, ColaRutas.PRIO_ALTA)

	# Comprobar si la revisión de red cambió (sin interrumpir cruce ya iniciado).
	if int(c.revision_ruta) != rev_actual and not bool(c.ruta_en_cola) and est not in ["CRUZANDO", "ESPERANDO_PARADERO", "SENTADO"]:
		replanificaciones_totales += 1
		_solicitar_ruta(c, ColaRutas.PRIO_ALTA)

	if est in ["ESPERANDO_PARADERO", "SENTADO"]:
		c.vel_deseada = Vector3.ZERO
		c.tiempo_espera = float(c.tiempo_espera) + dt
		if float(c.tiempo_espera) >= float(c.duracion_espera):
			_liberar_reserva_paradero(c)
			var dest := _elegir_destino_para(c, true)
			c.destino = dest.pos
			c.destino_tipo = dest.tipo
			c.destino_explicito = false
			c.paradero_objetivo = dest.get("paradero_id", "")
			c.slot_objetivo = int(dest.get("slot", -1))
			c.estado = "CAMINANDO"
			c.tiempo_espera = 0.0
			_solicitar_ruta(c, ColaRutas.PRIO_NORMAL)
		return

	if est == "BLOQUEADO":
		c.vel_deseada = Vector3.ZERO
		c.tiempo_espera = float(c.tiempo_espera) + dt
		var espera := 6.0 + float(int(c.id) % 7)
		if float(c.tiempo_espera) > espera and not bool(c.ruta_en_cola):
			c.tiempo_espera = 0.0
			if not bool(c.destino_explicito) and float(c.tiempo_sin_progreso) >= umbrales_recuperacion.w:
				_reemplazar_destino_bloqueado(c)
			else:
				c.tiempo_sin_progreso = float(c.tiempo_sin_progreso) + espera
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
			c.destino_explicito = false
			c.paradero_objetivo = dest.get("paradero_id", "")
			c.slot_objetivo = int(dest.get("slot", -1))
			_solicitar_ruta(c, ColaRutas.PRIO_NORMAL)
		return

	if _seguir_desvio(c):
		return

	# Evaluar seguridad vial y arbitraje antes de ingresar a un tramo de cruce.
	var cruces: Dictionary = c.cruces_por_tramo
	if cruces.has(idx) and est != "CRUZANDO":
		var cid := str(cruces[idx])
		var ev: Dictionary = navegacion.call("evaluar_cruce", cid, float(c.velocidad_base))
		var puede_coord := true
		if coordinador_cruces != null and coordinador_cruces.has_method("puede_iniciar_cruce_peaton"):
			puede_coord = bool(coordinador_cruces.call("puede_iniciar_cruce_peaton", cid))

		# Comprobar huella real de vehículos sobre el segmento de cruce (F07).
		var p_a := Vector2(c.posicion.x, c.posicion.z)
		var p_b := Vector2(ruta[idx + 1].x, ruta[idx + 1].z)
		var veh_bloqueando := CoordinadorCruces.segmento_cruza_vehiculo(p_a, p_b, vehiculos_activos, 0.35)

		if not veh_bloqueando.is_empty():
			# F08: Si el vehículo está detenido sobre el paso, intentar rodeo seguro.
			var grafo_c: RefCounted = navegacion.call("obtener_grafo")
			var cruce_info: Dictionary = grafo_c.cruces_por_id.get(cid, {}) if grafo_c != null else {}
			var rodeo := CoordinadorCruces.evaluar_rodeo_vehiculo(
				cruce_info, veh_bloqueando, c.posicion, ruta[idx + 1], vehiculos_activos
			)
			if (
				bool(ev.get("semaforo_ok", true)) and puede_coord
				and bool(rodeo.get("ok", false)) and not bool(c.get("rodeo_insertado", false))
			):
				var p_rodeo: Vector3 = rodeo.punto_rodeo
				var nueva_ruta := PackedVector3Array()
				for k in range(idx + 1):
					nueva_ruta.append(ruta[k])
				nueva_ruta.append(p_rodeo)
				for k in range(idx + 1, ruta.size()):
					nueva_ruta.append(ruta[k])
				var indices_reubicados := {}
				for anterior: int in cruces:
					var reubicado := anterior + 1 if anterior > idx else anterior
					indices_reubicados[reubicado] = cruces[anterior]
				indices_reubicados[idx + 1] = cid
				cruces = indices_reubicados
				c.cruces_por_tramo = cruces
				c.ruta = nueva_ruta
				c.rodeo_insertado = true
				c.estado = "CRUZANDO"
				c.cruce_actual_id = cid
				c.motivo_estado = "rodeando_vehiculo_detenido"
				ruta = nueva_ruta
			else:
				c.estado = "ESPERANDO_CRUCE"
				c.cruce_actual_id = cid
				c.motivo_estado = "vehiculo_ocupa_paso"
				c.tiempo_espera = float(c.tiempo_espera) + dt
				c.vel_deseada = Vector3.ZERO
				_reconsiderar_cruce(c, cid)
				return
		elif not bool(ev.get("seguro", true)) or not puede_coord:
			c.estado = "ESPERANDO_CRUCE"
			c.cruce_actual_id = cid
			c.motivo_estado = str(ev.get("motivo", "esperando_turno_cruce"))
			c.tiempo_espera = float(c.tiempo_espera) + dt
			c.vel_deseada = Vector3.ZERO
			_reconsiderar_cruce(c, cid)
			return
		else:
			c.estado = "CRUZANDO"
			c.cruce_actual_id = cid
			c.rodeo_insertado = false
			c.motivo_estado = "cruzando_calzada"

	# Calcular objetivo con desplazamiento lateral en vereda (evita fila de hormigas).
	var p_actual: Vector3 = c.posicion
	var objetivo: Vector3 = ruta[idx + 1]
	var salida_interior := bool(c.get("salida_03d", false))
	if str(c.estado) != "CRUZANDO" and idx < ruta.size() - 2 and not salida_interior:
		var seg := Vector2(objetivo.x - ruta[idx].x, objetivo.z - ruta[idx].z)
		if seg.length_squared() > 0.04:
			var lat := Vector2(-seg.y, seg.x).normalized() * float(c.offset_lateral)
			objetivo += Vector3(lat.x, 0.0, lat.y)

	var delta := objetivo - p_actual
	var dist_xz := Vector2(delta.x, delta.z).length()

	var umbral := 0.16 if salida_interior else 0.48
	if dist_xz < umbral and (not salida_interior or absf(delta.y) <= 0.18):
		c.indice_tramo = idx + 1
		c.tiempo_sin_progreso = 0.0
		c.nivel_recuperacion = 0
		if str(c.estado) == "CRUZANDO":
			if str(cruces.get(int(c.indice_tramo), "")) != str(c.cruce_actual_id):
				c.cruce_actual_id = ""
				c.rodeo_insertado = false
				c.estado = "CAMINANDO"
				c.motivo_estado = ""
		if int(c.indice_tramo) >= ruta.size() - 1:
			if bool(c.get("salida_03d", false)):
				c.salida_03d = false
				c.vel_deseada = Vector3.ZERO
				_solicitar_salida_a_red(c)
			else:
				_al_llegar_destino(c)
			return
		if cruces.has(int(c.indice_tramo)) and str(c.estado) != "CRUZANDO":
			c.vel_deseada = Vector3.ZERO
			c.velocidad = Vector3.ZERO
			return
		objetivo = ruta[int(c.indice_tramo) + 1]
		delta = objetivo - p_actual
		dist_xz = maxf(0.01, Vector2(delta.x, delta.z).length())

	var dir_xz := Vector3(delta.x / maxf(0.001, dist_xz), 0.0, delta.z / maxf(0.001, dist_xz))
	var vel_obj := float(c.velocidad_base)

	# Adaptación a curvas.
	if idx + 2 < ruta.size():
		var seg_sig := (ruta[idx + 2] - ruta[idx + 1])
		seg_sig.y = 0.0
		if seg_sig.length_squared() > 0.04:
			var dot_curva := clampf(dir_xz.dot(seg_sig.normalized()), -1.0, 1.0)
			if dot_curva < 0.75 and dist_xz < 2.2:
				vel_obj *= lerpf(0.68, 1.0, maxf(0.0, dot_curva))

	# Desaceleración progresiva al llegar al destino final.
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
	var distancia := (c.posicion as Vector3).distance_to(c.destino)
	if distancia > 0.95:
		c.vel_deseada = Vector3.ZERO
		c.estado = "BLOQUEADO"
		c.motivo_estado = "destino_fuera_del_final_transitable"
		c.tiempo_espera = 0.0
		if activar_inteligencia:
			var objetivo: Dictionary = c.get("objetivo_ia", {})
			if not objetivo.is_empty():
				_inteligencia.recordar(
					c, str(objetivo.get("id", c.destino_tipo)), "ruta_fallida",
					c.destino, _tiempo_sim_local + 30.0
				)
		return
	destinos_alcanzados += 1
	if activar_inteligencia:
		var objetivo: Dictionary = c.get("objetivo_ia", {})
		if not objetivo.is_empty():
			objetivo_ia_alcanzado.emit(int(c.id), objetivo.duplicate(true))
			_inteligencia.finalizar_objetivo(c, _tiempo_sim_local)
	c.vel_deseada = Vector3.ZERO
	c.tiempo_espera = 0.0
	c.tiempo_sin_progreso = 0.0
	c.nivel_recuperacion = 0
	c.destino_explicito = false
	if str(c.destino_tipo) == "paradero":
		var es_asiento := _tiene_reserva_asiento(c)
		c.estado = "SENTADO" if es_asiento else "ESPERANDO_PARADERO"
		c.duracion_espera = _rng.randf_range(5.0, 11.0)
		c.motivo_estado = "sentado_en_paradero" if es_asiento else "esperando_en_paradero"
		for pa: Dictionary in _paraderos_disponibles:
			if str(pa.get("id", "")) == str(c.paradero_objetivo):
				var fr: Vector2 = pa.get("frente", Vector2(0, 1))
				c.direccion = Vector3(fr.x, 0.0, fr.y).normalized()
				break
	else:
		c.estado = "ESPERANDO_PARADERO"
		c.duracion_espera = _rng.randf_range(2.5, 6.0)
		c.motivo_estado = "pausa_en_destino"


func _integrar_movimiento(
	c: Dictionary,
	vel_objetivo: Vector3,
	grafo: RefCounted,
	vehiculos_activos: Array,
	dt: float
) -> void:
	var v_act: Vector3 = c.velocidad
	if str(c.estado) == "ESPERANDO_CRUCE":
		v_act = Vector3.ZERO
	var tasa := ACEL_M_S2 if vel_objetivo.length_squared() > v_act.length_squared() else DECEL_M_S2
	v_act = v_act.move_toward(vel_objetivo, tasa * dt)

	var pos: Vector3 = c.posicion
	var rapidez := Vector2(v_act.x, v_act.z).length()
	var paso_aplicado := false
	c.obstaculo_detectado = ""
	if rapidez > 0.03:
		var cand := pos + Vector3(v_act.x, 0.0, v_act.z) * dt
		var altura_cuerpo := float(c.get("altura_m", 1.7))
		var radio_cuerpo := float(c.get("radio", 0.30))
		var motivo := ""
		if grafo != null:
			var salida_interior := bool(c.get("salida_03d", false))
			var cota_origen: float = grafo._altura(pos.x, pos.z)
			var pendiente_max := 0.47
			if salida_interior:
				cota_origen = pos.y
				pendiente_max = 0.85
				cand.y = _cota_tramo_salida(c, cand)
			else:
				cand.y = grafo._altura(cand.x, cand.z)
			if absf(cand.y - cota_origen) > maxf(0.025, rapidez * dt * pendiente_max):
				motivo = "desnivel_salida_interior" if salida_interior else "pendiente"
			else:
				motivo = grafo.detectar_solido_en_paso(pos, cand, altura_cuerpo, radio_cuerpo)
				if motivo.is_empty() and int(c.get("indice_desvio", 0)) > 0:
					if not grafo.transitable_desvio(pos, cand, altura_cuerpo, radio_cuerpo):
						motivo = "corredor_local_invalido"
		if (
			motivo.is_empty() and bool(c.get("salida_03d", false))
			and not _salida_interior_libre(pos, cand, altura_cuerpo, radio_cuerpo)
		):
			motivo = "colision_salida_interior"
		if motivo.is_empty():
			var vehiculo := CoordinadorCruces.segmento_cruza_vehiculo(
				Vector2(pos.x, pos.z), Vector2(cand.x, cand.z),
				vehiculos_activos, radio_cuerpo, dt
			)
			if not vehiculo.is_empty():
				motivo = "vehiculo_%s" % str(vehiculo.get("id", "?"))
		if not motivo.is_empty():
			c.obstaculo_detectado = motivo
			v_act = Vector3.ZERO
		else:
			c.posicion = cand
			c.distancia_recorrida = float(c.distancia_recorrida) + rapidez * dt
			var dir_n := Vector3(v_act.x, 0.0, v_act.z).normalized()
			c.direccion = (c.direccion as Vector3).lerp(dir_n, minf(1.0, dt * 8.5)).normalized()
			paso_aplicado = true

	c.velocidad = v_act

	if bool(c.get("salida_03d", false)):
		c.tiempo_inmovil = 0.0 if paso_aplicado else float(c.tiempo_inmovil) + dt
		if float(c.tiempo_inmovil) > 2.0:
			c.motivo_estado = "salida_interior_obstruida"
		return
	_observar_progreso(c, paso_aplicado, grafo, vehiculos_activos, dt)


func _salida_interior_libre(a: Vector3, b: Vector3, alto: float, radio: float) -> bool:
	var mundo := get_world_3d()
	if mundo == null:
		return false
	var espacio := mundo.direct_space_state
	if espacio == null:
		return false
	var capsula := CapsuleShape3D.new()
	capsula.height = alto - 0.04
	capsula.radius = radio
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = capsula
	consulta.collision_mask = 1
	var centro := Vector3.UP * (alto * 0.5 + 0.025)
	consulta.transform = Transform3D(Basis.IDENTITY, a + centro)
	consulta.motion = b - a
	var barrido := espacio.cast_motion(consulta)
	if barrido.size() != 2 or barrido[0] < 0.999:
		return false
	consulta.transform.origin = b + centro
	consulta.motion = Vector3.ZERO
	return espacio.intersect_shape(consulta, 1).is_empty()


func _cota_tramo_salida(c: Dictionary, posicion: Vector3) -> float:
	var salida: PackedVector3Array = c.ruta
	var indice := int(c.indice_tramo)
	var a := salida[indice]
	var b := salida[mini(indice + 1, salida.size() - 1)]
	var direccion := Vector2(b.x - a.x, b.z - a.z)
	if direccion.length_squared() < 0.0001:
		return float((c.posicion as Vector3).y)
	var relativo := Vector2(posicion.x - a.x, posicion.z - a.z)
	var avance := clampf(relativo.dot(direccion) / direccion.length_squared(), 0.0, 1.0)
	return lerpf(a.y, b.y, avance)


func _observar_progreso(
	c: Dictionary, paso_aplicado: bool, grafo: RefCounted, vehiculos: Array, dt: float
) -> void:
	if str(c.estado) != "CAMINANDO" or bool(c.get("salida_03d", false)):
		return
	var ruta: PackedVector3Array = c.ruta
	var siguiente := int(c.indice_tramo) + 1
	var desvio: PackedVector3Array = c.get("desvio_local", PackedVector3Array())
	var indice_desvio := int(c.get("indice_desvio", 0))
	if siguiente >= ruta.size() or (c.vel_deseada as Vector3).length_squared() < 0.01:
		return
	var objetivo := desvio[indice_desvio] if indice_desvio < desvio.size() else ruta[siguiente]
	var delta := objetivo - (c.posicion as Vector3)
	var distancia := Vector2(delta.x, delta.z).length()
	var anterior := float(c.progreso_dist)
	if paso_aplicado and distancia < anterior - 0.04:
		if float(c.tiempo_sin_progreso) >= umbrales_recuperacion.x:
			_atascos_resueltos += 1
			_tiempo_recuperacion_total += float(c.tiempo_sin_progreso)
		c.progreso_dist = distancia
		c.tiempo_sin_progreso = 0.0
		c.tiempo_inmovil = 0.0
		c.nivel_recuperacion = 0
		return
	if is_inf(anterior):
		c.progreso_dist = distancia
	c.tiempo_sin_progreso = float(c.tiempo_sin_progreso) + dt
	c.tiempo_inmovil = 0.0 if paso_aplicado else float(c.tiempo_inmovil) + dt
	if float(c.tiempo_sin_progreso) < umbrales_recuperacion.x:
		return
	_aplicar_recuperacion_escalonada(c, dt, grafo, vehiculos)


func _aplicar_recuperacion_escalonada(
	c: Dictionary, _dt: float, grafo: RefCounted = null, vehiculos: Array = []
) -> void:
	var paciencia := lerpf(0.85, 1.2, clampf(float(c.get("paciencia", 0.5)), 0.0, 1.0))
	var duracion := float(c.tiempo_sin_progreso) / paciencia
	var nivel := int(c.nivel_recuperacion)
	if duracion >= umbrales_recuperacion.w:
		bloqueados_sin_causa += 1
		if nivel < 4 and not bool(c.ruta_en_cola):
			c.nivel_recuperacion = 4
			_reemplazar_destino_bloqueado(c)
	elif duracion >= umbrales_recuperacion.z and nivel < 3 and not bool(c.ruta_en_cola):
		c.nivel_recuperacion = 3
		var ruta: PackedVector3Array = c.ruta
		var indice := int(c.indice_tramo)
		if indice + 1 < ruta.size():
			if activar_inteligencia:
				var objetivo: Dictionary = c.get("objetivo_ia", {})
				_inteligencia.recordar(
					c, str(objetivo.get("id", c.destino_tipo)), "bloqueo",
					ruta[indice + 1], _tiempo_sim_local + 30.0
				)
			c.tramo_evitado = PackedVector3Array([ruta[indice], ruta[indice + 1]])
			c.vence_bloqueo = _tiempo_sim_local + 30.0
		c.reintentos_atascado = int(c.reintentos_atascado) + 1
		replanificaciones_totales += 1
		recuperaciones_atasco_totales += 1
		_solicitar_ruta(c, ColaRutas.PRIO_ALTA)
	elif duracion >= umbrales_recuperacion.y and nivel < 2 and _consultas_desvio_restantes > 0:
		_consultas_desvio_restantes -= 1
		c.nivel_recuperacion = 2
		_buscar_desvio(c, grafo, vehiculos)
	elif duracion >= umbrales_recuperacion.x and nivel < 1:
		c.nivel_recuperacion = 1
		var lado := 1.0 if int(c.id) % 2 == 0 else -1.0
		c.offset_lateral = lado * 0.48
		recuperaciones_atasco_totales += 1


func _buscar_desvio(c: Dictionary, grafo: RefCounted, vehiculos: Array) -> void:
	if grafo == null:
		return
	var ruta: PackedVector3Array = c.ruta
	var tramo := int(c.indice_tramo)
	var cruces: Dictionary = c.cruces_por_tramo
	var final := mini(ruta.size() - 1, tramo + 3)
	for t in range(tramo, final):
		if cruces.has(t):
			final = t
			break
	if final <= tramo:
		return
	var radio := float(c.get("radio", 0.30))
	var alto := float(c.get("altura_m", 1.7))
	var lado := 1.0 if int(c.id) % 2 == 0 else -1.0
	var desvio := DesvioLocal.buscar(grafo, c.posicion, ruta[final], alto, radio, vehiculos, lado)
	if desvio.size() >= 2:
		c.desvio_local = desvio
		c.indice_desvio = 1
		c.tramo_retorno = final
		c.progreso_dist = INF
		recuperaciones_atasco_totales += 1


func _seguir_desvio(c: Dictionary) -> bool:
	var indice := int(c.get("indice_desvio", 0))
	if indice <= 0:
		return false
	var desvio: PackedVector3Array = c.desvio_local
	var delta := desvio[indice] - (c.posicion as Vector3)
	delta.y = 0.0
	if delta.length_squared() < 0.0144:
		indice += 1
		c.progreso_dist = INF
		if indice >= desvio.size():
			c.indice_tramo = int(c.tramo_retorno)
			c.indice_desvio = 0
			c.vel_deseada = Vector3.ZERO
			var ruta: PackedVector3Array = c.ruta
			if int(c.indice_tramo) >= ruta.size() - 1:
				_al_llegar_destino(c)
			return true
		c.indice_desvio = indice
		delta = desvio[indice] - (c.posicion as Vector3)
		delta.y = 0.0
	c.vel_deseada = delta.normalized() * minf(float(c.velocidad_base), maxf(0.32, delta.length() * 3.0))
	return true


func _reconsiderar_cruce(c: Dictionary, cruce_id: String) -> void:
	if float(c.tiempo_espera) < umbrales_recuperacion.w or bool(c.ruta_en_cola):
		return
	if str(c.motivo_estado) == "semaforo_rojo_peatonal":
		return
	c.cruce_evitado = cruce_id
	c.vence_bloqueo = _tiempo_sim_local + 30.0
	c.tiempo_espera = 0.0
	replanificaciones_totales += 1
	_solicitar_ruta(c, ColaRutas.PRIO_NORMAL)


func _reemplazar_destino_bloqueado(c: Dictionary) -> void:
	if not bool(c.destino_explicito):
		_liberar_reserva_paradero(c)
		var dest := _elegir_destino_para(c)
		c.destino = dest.pos
		c.destino_tipo = dest.tipo
		c.paradero_objetivo = dest.get("paradero_id", "")
		c.slot_objetivo = int(dest.get("slot", -1))
		c.tiempo_sin_progreso = 0.0
	c.estado = "BLOQUEADO"
	c.tiempo_espera = 0.0
	c.vel_deseada = Vector3.ZERO
	c.indice_desvio = 0
	c.motivo_estado = "destino_temporalmente_bloqueado"


func _sincronizar_visual(c: Dictionary, vel: Vector3, _dt: float) -> void:
	if not usar_humanos_v1:
		return
	var cid := int(c.id)
	var nodo: Node3D = _nodos_humano.get(cid)
	if nodo == null or not is_instance_valid(nodo):
		return

	var pos_vis: Vector3 = c.posicion
	var est := str(c.estado)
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


## Compatibilidad con tests de 03A.1 que invocan actualización directa de LOD.
func _actualizar_lods(camara: Camera3D) -> void:
	if camara == null or not usar_humanos_v1:
		return
	_encolar_cambios_lod(camara)
	while not _cola_lod.is_empty():
		_procesar_cola_lod()
	conteo_lods = [0, 0, 0]
	for c: Dictionary in ciudadanos:
		conteo_lods[clampi(int(c.lod_actual), 0, 2)] += 1


## Fase B (F03): Reconstruye la cola de cambios de LOD necesarios priorizando ciudadanos visibles
## y descartando automáticamente cualquier solicitud obsoleta si el zoom volvió atrás.
func _encolar_cambios_lod(camara: Camera3D) -> void:
	conteo_lods = [0, 0, 0]
	_cola_lod.clear()
	_pendientes_lod_map.clear()
	var es_orto := camara.projection == Camera3D.PROJECTION_ORTHOGONAL
	var cam_pos := camara.global_position
	var orto_size := camara.size if es_orto else 0.0

	for c: Dictionary in ciudadanos:
		var cid := int(c.id)
		var nodo: Node3D = _nodos_humano.get(cid)
		if nodo == null or not is_instance_valid(nodo):
			continue
		var lod_act := int(c.lod_actual)
		conteo_lods[clampi(lod_act, 0, 2)] += 1

		if str(c.estado) == "CONTROL_MANUAL":
			continue
		var metrica := orto_size if es_orto else cam_pos.distance_to(c.posicion)
		var nuevo_lod := lod_act
		if lod_act == 0:
			if metrica > 40.0:
				nuevo_lod = 1
		elif lod_act == 1:
			if metrica < 30.0:
				nuevo_lod = 0
			elif metrica > 84.0:
				nuevo_lod = 2
		else:
			if metrica < 70.0:
				nuevo_lod = 1

		if nuevo_lod == lod_act:
			continue

		_pendientes_lod_map[cid] = nuevo_lod
		var visible_cam := camara.is_position_in_frustum(c.posicion)
		var prio := (0.0 if visible_cam else 1000.0) + cam_pos.distance_to(c.posicion)
		_cola_lod.append({"cid": cid, "lod": nuevo_lod, "prio": prio})

	if _cola_lod.size() > 1:
		_cola_lod.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.prio) < float(b.prio)
		)


func _procesar_cola_lod() -> void:
	if _cola_lod.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var procesados := 0
	while not _cola_lod.is_empty() and procesados < MAX_CAMBIOS_LOD_CUADRO:
		if procesados > 0 and (float(Time.get_ticks_usec() - t0) / 1000.0) >= PRESUPUESTO_LOD_MS:
			break
		var req: Dictionary = _cola_lod.pop_front()
		var cid := int(req.cid)
		if not _pendientes_lod_map.has(cid):
			continue
		var lod_objetivo := int(_pendientes_lod_map[cid])
		_pendientes_lod_map.erase(cid)
		if lod_objetivo != int(req.lod):
			continue
		var nodo: Node3D = _nodos_humano.get(cid)
		if nodo == null or not is_instance_valid(nodo):
			continue
		var c := obtener_ciudadano(cid)
		if c.is_empty() or str(c.estado) == "CONTROL_MANUAL":
			continue
		c.lod_actual = lod_objetivo
		nodo.call("establecer_lod", lod_objetivo)
		procesados += 1
	cambios_lod_ultimo_cuadro = procesados


func _actualizar_capsulas() -> void:
	if _mmi_capsulas.multimesh == null:
		return
	_mmi_capsulas.multimesh.instance_count = ciudadanos.size()
	for i in ciudadanos.size():
		var c: Dictionary = ciudadanos[i]
		var pos: Vector3 = c.posicion
		var escala := Vector3.ZERO if str(c.estado) == "CONTROL_MANUAL" else Vector3.ONE
		var t := Transform3D(Basis.from_scale(escala), pos + Vector3(0.0, 0.85, 0.0))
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
		_ciudadanos_por_id[idx_id] = c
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

	var pt_idx := (cid * 7 + _rng.randi_range(0, 3)) % _puntos_spawn.size()
	var sp: Dictionary = _puntos_spawn[pt_idx]
	var pos_ini: Vector3 = sp.pos
	var offset_lat := _rng.randf_range(-0.42, 0.42)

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
		"dist_personal": 0.90,
		"posicion": pos_ini,
		"velocidad": Vector3.ZERO,
		"vel_deseada": Vector3.ZERO,
		"direccion": Vector3(0, 0, -1),
		"estado": "CAMINANDO",
		"motivo_estado": "",
		"vivienda_id": viv_id,
		"destino": pos_ini,
		"destino_tipo": "vereda",
		"destino_explicito": false,
		"paradero_objetivo": "",
		"slot_objetivo": -1,
		"ruta": PackedVector3Array(),
		"cruces_por_tramo": {},
		"indice_tramo": 0,
		"revision_ruta": -1,
		"ruta_en_cola": false,
		"cruce_actual_id": "",
		"rodeo_insertado": false,
		"tiempo_espera": 0.0,
		"duracion_espera": 0.0,
		"tiempo_inmovil": 0.0,
		"tiempo_sin_progreso": 0.0,
		"progreso_dist": INF,
		"nivel_recuperacion": 0,
		"reintentos_atascado": 0,
		"distancia_recorrida": 0.0,
		"lod_actual": 0,
		"proxima_percepcion": _tiempo_sim_local + float(cid % 31) * 0.04,
	}
	if activar_inteligencia:
		_inteligencia.crear_perfil(reg)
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
	if h.has_method("establecer_escala_tiempo"):
		h.call("establecer_escala_tiempo", escala_tiempo_actual)
	h.position = c.posicion
	if "_fase" in h:
		h.set("_fase", fmod(float(int(c.id)) * 1.37, TAU))
	_nodos_humano[int(c.id)] = h


func _liberar_ciudadano(c: Dictionary) -> void:
	var cid := int(c.id)
	_ciudadanos_por_id.erase(cid)
	cola_rutas.cancelar_agente(cid)
	_pendientes_lod_map.erase(cid)
	_liberar_reserva_paradero(c)
	_liberar_nodo_humano(cid)


func _liberar_nodo_humano(cid: int) -> void:
	if _nodos_humano.has(cid):
		var n: Node3D = _nodos_humano[cid]
		_nodos_humano.erase(cid)
		if is_instance_valid(n):
			n.queue_free()


func _solicitar_ruta(c: Dictionary, prioridad: int) -> void:
	if navegacion == null or str(c.estado) == "CONTROL_MANUAL" or bool(c.get("salida_03d", false)):
		return
	c.ruta_en_cola = true
	var opciones := {}
	if activar_inteligencia:
		var perfil: Dictionary = c.get("perfil_ia", {})
		var personalidad: Dictionary = perfil.get("personalidad", {})
		var prudencia := float(personalidad.get("prudencia", 0.5))
		var prisa := float(personalidad.get("puntualidad", 0.5))
		opciones["penalizacion_cruce"] = snappedf(clampf(1.0 + prudencia * 4.0 - prisa, 0.5, 5.0), 0.5)
	if _tiempo_sim_local < float(c.get("vence_bloqueo", 0.0)):
		opciones["evitar_tramo"] = c.get("tramo_evitado", PackedVector3Array())
		opciones["evitar_cruce"] = c.get("cruce_evitado", "")
	var cid := int(c.id)
	cola_rutas.encolar(cid, c.posicion, c.destino, func(res: Dictionary) -> void:
		_aplicar_resultado_ruta(cid, res)
	, prioridad, opciones)


func _aplicar_resultado_ruta(cid: int, res: Dictionary) -> void:
	var c := obtener_ciudadano(cid)
	if c.is_empty() or str(c.estado) == "CONTROL_MANUAL":
		return
	c.ruta_en_cola = false
	var rev_actual := int(navegacion.call("obtener_revision")) if navegacion != null else 0
	var rev_res := int(res.get("revision", 0))
	if rev_res < rev_actual and rev_actual > 0:
		_solicitar_ruta(c, ColaRutas.PRIO_ALTA)
		return
	c.revision_ruta = rev_res
	c.indice_desvio = 0
	var cruces_map := {}
	if bool(res.get("ok", false)):
		var ruta: PackedVector3Array = res.get("puntos", PackedVector3Array())
		var origen: Vector3 = c.posicion
		var desplazamiento := 0
		if not ruta.is_empty() and origen.distance_to(ruta[0]) > 0.4:
			ruta.insert(0, origen)
			desplazamiento = 1
		if not ruta.is_empty() and navegacion != null:
			var exacto: Vector3 = c.destino
			var ancla := ruta[ruta.size() - 1]
			var separacion := ancla.distance_to(exacto)
			if separacion > 0.35 and separacion <= 3.0:
				var grafo: RefCounted = navegacion.call("obtener_grafo")
				if grafo.transitable_desvio(ancla, exacto, float(c.altura_m), float(c.radio)):
					ruta.append(exacto)
		c.ruta = ruta
		c.indice_tramo = 0
		c.rodeo_insertado = false
		c.progreso_dist = INF
		for ci: Dictionary in res.get("cruces_en_ruta", []):
			cruces_map[int(ci.get("indice_entrada", -1)) + desplazamiento] = str(ci.get("cruce_id", ""))
		c.cruces_por_tramo = cruces_map
		if str(c.estado) != "CRUZANDO":
			c.estado = "CAMINANDO"
			c.motivo_estado = ""
	else:
		c.ruta = PackedVector3Array()
		c.cruces_por_tramo = {}
		c.estado = "BLOQUEADO"
		c.motivo_estado = str(res.get("motivo", "sin_ruta"))


func _recolectar_puntos_mundo(detectar_nuevos: bool = false) -> void:
	_puntos_spawn.clear()
	_puntos_nuevos.clear()
	_viviendas_disponibles.clear()
	_paraderos_disponibles.clear()
	if navegacion == null:
		return
	var grafo: RefCounted = navegacion.call("obtener_grafo")
	if grafo == null:
		return
	var claves_actuales := {}
	for nd: Dictionary in grafo.nodos:
		var t := str(nd.tipo)
		if t in ["vereda", "esquina", "acceso_edificio", "paradero_espera"]:
			var nid := int(nd.id)
			var ok := false
			for ar: Dictionary in grafo.adyacencia[nid]:
				if bool(ar.habilitada):
					ok = true
					break
			if ok:
				var p3: Vector3 = nd.pos
				var pt := {"pos": p3, "tipo": t}
				_puntos_spawn.append(pt)
				var k := "%d_%d" % [int(round(p3.x * 0.5)), int(round(p3.z * 0.5))]
				claves_actuales[k] = true
				if detectar_nuevos and not _claves_nodos_previas.is_empty() and not _claves_nodos_previas.has(k):
					_puntos_nuevos.append(pt)

	_claves_nodos_previas = claves_actuales

	for eid: Variant in grafo.accesos_por_edificio:
		for acc: Dictionary in grafo.accesos_por_edificio[eid]:
			if bool(acc.get("habilitado", false)) and str(acc.get("tipo", "")) == "puerta":
				_viviendas_disponibles.append({"edificio_id": int(eid), "pos": acc.posicion})
				break

	_paraderos_disponibles = navegacion.call("obtener_paraderos")


func _elegir_destino_para(
	c: Dictionary,
	priorizar_vivienda: bool = false,
	preferir_nuevos: bool = false
) -> Dictionary:
	if activar_inteligencia and not preferir_nuevos:
		return _elegir_destino_ia(c, priorizar_vivienda)
	if preferir_nuevos and not _puntos_nuevos.is_empty():
		var pn: Dictionary = _puntos_nuevos[_rng.randi_range(0, _puntos_nuevos.size() - 1)]
		return {"pos": pn.pos, "tipo": str(pn.tipo)}

	if priorizar_vivienda and int(c.vivienda_id) > 0:
		for v: Dictionary in _viviendas_disponibles:
			if int(v.edificio_id) == int(c.vivienda_id) and (v.pos as Vector3).distance_to(c.posicion) > 6.0:
				return {"pos": v.pos, "tipo": "vivienda"}

	if not _paraderos_disponibles.is_empty() and _rng.randf() < 0.25:
		var pa: Dictionary = _paraderos_disponibles[_rng.randi_range(0, _paraderos_disponibles.size() - 1)]
		var pid := str(pa.get("id", "paradero"))
		var slots: Array = pa.get("posiciones_espera", [])
		for si in slots.size():
			var k := "%s|%d" % [pid, si]
			if not _reservas_paradero.has(k):
				_reservas_paradero[k] = int(c.id)
				return {"pos": slots[si], "tipo": "paradero", "paradero_id": pid, "slot": si}

	if not _viviendas_disponibles.is_empty() and _rng.randf() < 0.35:
		var v: Dictionary = _viviendas_disponibles[_rng.randi_range(0, _viviendas_disponibles.size() - 1)]
		if (v.pos as Vector3).distance_to(c.posicion) > 6.0:
			return {"pos": v.pos, "tipo": "vivienda"}

	if not _puntos_spawn.is_empty():
		for _intento in 6:
			var p: Dictionary = _puntos_spawn[_rng.randi_range(0, _puntos_spawn.size() - 1)]
			if (p.pos as Vector3).distance_to(c.posicion) > 12.0:
				return {"pos": p.pos, "tipo": str(p.tipo)}
		return {"pos": _puntos_spawn[0].pos, "tipo": str(_puntos_spawn[0].tipo)}

	return {"pos": c.posicion, "tipo": "vereda"}


func _elegir_destino_ia(c: Dictionary, priorizar_vivienda: bool) -> Dictionary:
	var inicio := Time.get_ticks_usec()
	var candidatos: Array[Dictionary] = []
	var posicion: Vector3 = c.posicion
	var visitados := {}
	for i in mini(6, _puntos_spawn.size()):
		var p := _puntos_spawn[_rng.randi_range(0, _puntos_spawn.size() - 1)]
		var ubicacion: Vector3 = p.pos
		if ubicacion.distance_squared_to(posicion) < 36.0 or visitados.has(ubicacion):
			continue
		visitados[ubicacion] = true
		candidatos.append({"id": "paseo:%s" % str(ubicacion), "pos": ubicacion, "tipo": "vereda"})
	for v: Dictionary in _viviendas_disponibles:
		if int(v.edificio_id) == int(c.vivienda_id):
			candidatos.append({
				"id": "vivienda:%d" % int(v.edificio_id), "pos": v.pos, "tipo": "vivienda",
				"prioritario": priorizar_vivienda, "edificio_id": int(v.edificio_id),
			})
			break
	var paradero_candidato := {}
	var mejor_distancia := 32.0 * 32.0
	for pa: Dictionary in _paraderos_disponibles:
		var pid := str(pa.get("id", ""))
		var slots: Array = pa.get("posiciones_espera", [])
		if slots.size() <= 1 or _reservas_paradero.has("%s|1" % pid):
			continue
		var distancia := posicion.distance_squared_to(slots[1])
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			paradero_candidato = {
				"id": "asiento:" + pid, "pos": slots[1], "tipo": "paradero",
				"paradero_id": pid, "slot": 1, "asiento": true,
			}
	if not paradero_candidato.is_empty():
		candidatos.append(paradero_candidato)
	if proveedor_objetivos_ia.is_valid():
		var externos: Array = proveedor_objetivos_ia.call(int(c.id), posicion, c.get("necesidades", {}).duplicate())
		for externo: Variant in externos:
			if externo is Dictionary and externo.get("pos") is Vector3:
				candidatos.append(externo)
	var elegido: Dictionary = _inteligencia.elegir(c, candidatos, _tiempo_sim_local, hora_simulada)
	tiempo_inteligencia_ms += float(Time.get_ticks_usec() - inicio) / 1000.0
	if elegido.is_empty():
		c.objetivo_ia = {}
		return {"pos": posicion, "tipo": "vereda"}
	c.objetivo_ia = elegido
	if elegido.has("paradero_id") and elegido.has("slot"):
		_reservas_paradero["%s|%d" % [str(elegido.paradero_id), int(elegido.slot)]] = int(c.id)
	return elegido


func _liberar_reserva_paradero(c: Dictionary) -> void:
	var cid := int(c.id)
	for k: String in _reservas_paradero.keys():
		if int(_reservas_paradero[k]) == cid:
			_reservas_paradero.erase(k)


## Contrato 03D: las operaciones de control reciben un ID, no un indice de lista.
func obtener_ciudadano(id: int) -> Dictionary:
	return _ciudadanos_por_id.get(id, {})


func obtener_ciudadano_por_indice(indice: int) -> Dictionary:
	if indice < 0 or indice >= ciudadanos.size():
		return {}
	return ciudadanos[indice]


func esta_en_control_manual(id: int) -> bool:
	return str(obtener_ciudadano(id).get("estado", "")) == "CONTROL_MANUAL"


func obtener_visual_ciudadano(id: int) -> Node3D:
	var nodo: Node3D = _nodos_humano.get(id)
	return nodo if is_instance_valid(nodo) else null


func solicitar_control_manual(id: int) -> bool:
	var c := obtener_ciudadano(id)
	if c.is_empty() or esta_en_control_manual(id):
		return false
	cola_rutas.cancelar_agente(id)
	_pendientes_lod_map.erase(id)
	_liberar_reserva_paradero(c)
	c.paradero_objetivo = ""
	c.slot_objetivo = -1
	c.ruta_en_cola = false
	c.estado = "CONTROL_MANUAL"
	c.indice_desvio = 0
	c.salida_03d = false
	c.motivo_estado = "control_jugador"
	c.cruce_actual_id = ""
	c.velocidad = Vector3.ZERO
	c.vel_deseada = Vector3.ZERO
	c.lod_actual = 0
	var nodo := obtener_visual_ciudadano(id)
	if nodo == null:
		_crear_nodo_humano(c)
		nodo = obtener_visual_ciudadano(id)
	nodo.visible = true
	nodo.call("establecer_lod", 0)
	nodo.call("establecer_accion", &"quieto")
	nodo.call("establecer_movimiento", Vector3.ZERO, c.direccion)
	return true


func actualizar_control_manual(
	id: int, posicion: Vector3, velocidad: Vector3, direccion: Vector3, accion: StringName
) -> void:
	if not esta_en_control_manual(id):
		return
	var c := obtener_ciudadano(id)
	c.posicion = posicion
	c.velocidad = velocidad
	c.vel_deseada = velocidad
	var dir_xz := Vector3(direccion.x, 0.0, direccion.z)
	if dir_xz.length_squared() > 0.0001:
		c.direccion = dir_xz.normalized()
	var nodo := obtener_visual_ciudadano(id)
	if nodo != null:
		nodo.global_position = posicion
		nodo.call("establecer_accion", accion)
		nodo.call("establecer_movimiento", velocidad, c.direccion)


func liberar_control_manual(id: int, puntos_salida_previos: PackedVector3Array = PackedVector3Array()) -> bool:
	if not esta_en_control_manual(id):
		return false
	var c := obtener_ciudadano(id)
	c.estado = "CAMINANDO"
	c.motivo_estado = ""
	c.proxima_percepcion = _tiempo_sim_local
	c.velocidad = Vector3.ZERO
	c.vel_deseada = Vector3.ZERO
	c.tiempo_espera = 0.0
	c.progreso_dist = INF
	c.offset_lateral = 0.0
	c.nivel_recuperacion = 0
	c.tiempo_sin_progreso = 0.0
	c.tiempo_inmovil = 0.0
	c.ruta = PackedVector3Array()
	c.cruces_por_tramo = {}
	c.indice_tramo = 0
	c.revision_ruta = int(navegacion.call("obtener_revision")) if navegacion != null else 0
	var nodo := obtener_visual_ciudadano(id)
	if nodo != null:
		nodo.visible = usar_humanos_v1
		nodo.call("establecer_accion", &"quieto")
		nodo.call("establecer_movimiento", Vector3.ZERO, c.direccion)
	var dest := _elegir_destino_para(c, true)
	c.destino = dest.pos
	c.destino_tipo = dest.tipo
	c.destino_explicito = false
	c.paradero_objetivo = dest.get("paradero_id", "")
	c.slot_objetivo = int(dest.get("slot", -1))
	var posicion: Vector3 = c.posicion
	if _es_prefijo_salida_contiguo(posicion, puntos_salida_previos):
		var salida := puntos_salida_previos.duplicate()
		salida[0] = posicion
		c.ruta = salida
		c.salida_03d = true
	else:
		c.salida_03d = false
		_solicitar_salida_a_red(c)
	return true


func _es_prefijo_salida_contiguo(p: Vector3, puntos: PackedVector3Array) -> bool:
	if puntos.size() < 2 or p.distance_to(puntos[0]) >= 0.75:
		return false
	# 03D aun puede entregar una recta hasta la planta baja. No es una escalera.
	var anterior := p
	for punto: Vector3 in puntos:
		if not punto.is_finite() or absf(punto.y - anterior.y) > 0.36:
			return false
		anterior = punto
	return true


func _solicitar_salida_a_red(c: Dictionary, prioridad: int = ColaRutas.PRIO_ALTA) -> void:
	if navegacion != null:
		var grafo: RefCounted = navegacion.call("obtener_grafo")
		var p: Vector3 = c.posicion
		if grafo != null and absf(p.y - float(grafo._altura(p.x, p.z))) > 0.65:
			c.estado = "ESPERANDO_SALIDA_INTERIOR"
			c.velocidad = Vector3.ZERO
			c.motivo_estado = "sin_enlace_desde_cota_actual"
			return
	_solicitar_ruta(c, prioridad)


func exportar_ciudadanos_03f() -> Dictionary:
	if not activar_inteligencia:
		return {}
	var fichas: Array[Dictionary] = []
	for c: Dictionary in ciudadanos:
		var ficha: Dictionary = _inteligencia.serializar(c, _tiempo_sim_local)
		ficha.posicion = c.posicion
		ficha.direccion = c.direccion
		ficha.residencia = c.vivienda_id
		fichas.append(ficha)
	return {"version": 1, "siguiente": _siguiente_id, "fichas": fichas}


func restaurar_ciudadanos_03f(datos: Dictionary) -> bool:
	var fichas: Variant = datos.get("fichas")
	if (
		not activar_inteligencia or int(datos.get("version", 0)) != 1
		or not fichas is Array or fichas.size() > 1000 or _puntos_spawn.is_empty()
	):
		return false
	for valor: Variant in fichas:
		if not (valor is Dictionary and valor.get("id") is int and int(valor.id) > 0):
			return false
	limpiar_todo()
	_siguiente_id = 1
	for ficha: Dictionary in fichas:
		var id := int(ficha.id)
		if _ciudadanos_por_id.has(id):
			continue
		var c := _crear_registro_ciudadano(id)
		_liberar_reserva_paradero(c)
		_inteligencia.restaurar(c, ficha, _tiempo_sim_local)
		var posicion: Variant = ficha.get("posicion")
		if posicion is Vector3 and posicion.is_finite() and absf(posicion.x) < 256.0 and absf(posicion.z) < 256.0:
			c.posicion = posicion
		var direccion: Variant = ficha.get("direccion")
		if direccion is Vector3 and direccion.is_finite() and direccion.length_squared() > 0.01:
			c.direccion = direccion.normalized()
		c.vivienda_id = int(ficha.get("residencia", c.vivienda_id))
		var dest := _elegir_destino_para(c, true)
		c.destino = dest.pos
		c.destino_tipo = dest.tipo
		c.paradero_objetivo = dest.get("paradero_id", "")
		c.slot_objetivo = int(dest.get("slot", -1))
		ciudadanos.append(c)
		_ciudadanos_por_id[id] = c
		if usar_humanos_v1:
			_crear_nodo_humano(c)
		_solicitar_salida_a_red(c, ColaRutas.PRIO_NORMAL)
		_siguiente_id = maxi(_siguiente_id, id + 1)
	_siguiente_id = maxi(_siguiente_id, int(datos.get("siguiente", 1)))
	poblacion_objetivo = ciudadanos.size()
	return true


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
		"recuperaciones_atasco": recuperaciones_atasco_totales,
		"tiempo_max_espera_s": snappedf(tiempo_max_espera_s, 0.01),
		"replanificaciones": replanificaciones_totales,
		"destinos_alcanzados": destinos_alcanzados,
		"atascos_resueltos": _atascos_resueltos,
		"tiempo_recuperacion_prom_s": _tiempo_recuperacion_total / float(_atascos_resueltos) if _atascos_resueltos else null,
		"tiempo_paso_ms": snappedf(tiempo_paso_ms, 0.01),
		"tiempo_lod_ms": snappedf(tiempo_anim_lod_ms, 0.01),
		"tiempo_inteligencia_ms": tiempo_inteligencia_ms,
		"tiempo_construccion_modelos_ms": snappedf(tiempo_construccion_modelos_ms, 0.01),
		"cambios_lod_cuadro": cambios_lod_ultimo_cuadro,
		"cola_lod_pendiente": _cola_lod.size(),
		"lods": conteo_lods.duplicate(),
		"puntos_nuevos_detectados": _puntos_nuevos.size(),
		"usar_humanos_v1": usar_humanos_v1,
		"pausado": pausado_peatones,
		"escala_tiempo": escala_tiempo_actual,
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
