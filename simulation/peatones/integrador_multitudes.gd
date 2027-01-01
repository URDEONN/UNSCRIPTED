extends Node
class_name IntegradorMultitudes
## Integrador modular y desactivable que monta la navegación peatonal (03A) y las
## multitudes de Humanos V1.1 (03B.1) sobre la escena real `res://scenes/main/rural.tscn`
## SIN modificar `rural.gd`, `transito.gd` ni `desvio.gd`.
## Sprint 03A.2:
## - Sincronización autoritativa con `rural.reloj` (Pausa, x1, x2, x3, x5) mediante
##   subpasos estables <= 1/30 s sin multiplicar dos veces el delta (F04).
## - Separación de tiempo de simulación (movimiento/decisiones/animación) y tiempo real
##   (UI, cámara, debounce y presupuestos de rutas/LOD).
## - Capas de diagnóstico avanzadas (anchura de veredas, radios, huellas vehiculares,
##   líneas de detención y zonas de conflicto), todas ocultas por defecto.

const InspectorIA := preload("res://ui/inspector_ia_03f.gd")
const AdaptadorPeatonal := preload("res://world/accesibilidad/adaptador_peatonal.gd")
const NavegacionPeatonal := preload("res://simulation/peatones/navegacion_peatonal.gd")
const GestorMultitudes := preload("res://simulation/peatones/gestor_multitudes.gd")
const AdaptadorTrafico := preload("res://simulation/peatones/adaptador_trafico_peatonal.gd")
const VisualizadorPeatonal := preload("res://rendering/diagnostico_peatonal/visualizador_peatonal.gd")
const CoordinadorCruces := preload("res://simulation/peatones/coordinador_cruces.gd")

const PASO_MAX_SIM_S := 1.0 / 30.0

var raiz_mundo: Node = null
var adaptador := AdaptadorPeatonal.new()
var navegacion: NavegacionPeatonal = null
var gestor: GestorMultitudes = null
var adaptador_trafico := AdaptadorTrafico.new()
var visualizador: VisualizadorPeatonal = null
var inspector_ia: InspectorIA

var poblacion_inicial: int = 50
var diagnostico_visible: bool = false
var siguiendo_idx: int = -1

# Opciones de visualización avanzada (ocultas por defecto)
var mostrar_radios_personales: bool = false
var mostrar_huellas_vehiculos: bool = false
var mostrar_zonas_conflicto: bool = false

# Métricas temporales y de cuadro
var escala_tiempo_efectiva: float = 1.0
var tiempo_ultimo_cuadro_ms: float = 0.0
var peor_cuadro_ms: float = 0.0
var _acum_reset_peor: float = 0.0

var _ciudad_vinculada: RefCounted = null
var _cierres_vinculados: Node = null
var _debounce_reconstruccion: float = -1.0
var _region_sucia: AABB = AABB()
var _tiene_region_sucia: bool = false
var _activo: bool = false
var _malla_extra := ImmediateMesh.new()
var _mi_extra := MeshInstance3D.new()


func _init() -> void:
	# Ejecutar después de rural.gd para leer poses vehiculares frescas y aplicar arbitraje.
	process_priority = 5


func vincular_mundo(raiz_rural: Node, p_poblacion: int = 50) -> bool:
	if raiz_rural == null:
		return false
	raiz_mundo = raiz_rural
	poblacion_inicial = p_poblacion

	var viewport_mundo: Node = raiz_rural.get("mundo") if "mundo" in raiz_rural else raiz_rural
	if viewport_mundo == null:
		viewport_mundo = raiz_rural

	if navegacion == null:
		navegacion = NavegacionPeatonal.new()
		navegacion.name = "NavegacionPeatonal03A2"
		add_child(navegacion)

	if gestor == null:
		gestor = GestorMultitudes.new()
		gestor.name = "GestorMultitudes03A2"
		viewport_mundo.add_child(gestor)

	if visualizador == null:
		visualizador = VisualizadorPeatonal.new()
		visualizador.name = "VisualizadorPeatonal03A2"
		visualizador.visible = false
		viewport_mundo.add_child(visualizador)

	if _mi_extra.get_parent() == null:
		_mi_extra.name = "OverlayDiagnostico03A2"
		_mi_extra.mesh = _malla_extra
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.no_depth_test = false
		_mi_extra.material_override = mat
		_mi_extra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mi_extra.visible = false
		viewport_mundo.add_child(_mi_extra)

	_conectar_senales_mundo()
	reconstruir_completo()
	gestor.configurar(navegacion, 37127)
	gestor.establecer_poblacion(poblacion_inicial, false)
	if "integrador_ciudadano" in raiz_rural:
		raiz_rural.set("integrador_ciudadano", self)
	_consumir_estado_ciudadano()
	if inspector_ia == null and DisplayServer.get_name() != "headless":
		inspector_ia = InspectorIA.new()
		inspector_ia.vincular(gestor, raiz_rural)
		add_child(inspector_ia)
	_activo = true
	return true


func reconstruir_completo() -> void:
	if raiz_mundo == null or navegacion == null:
		return
	var datos := adaptador.extraer(raiz_mundo)
	navegacion.reconstruir(datos)
	if gestor != null:
		gestor.notificar_cambio_red()
	if visualizador != null and visualizador.visible:
		visualizador.actualizar_grafo(navegacion)


func _consumir_estado_ciudadano() -> bool:
	if not ("estado_ciudadanos_03f_pendiente" in raiz_mundo):
		return false
	var datos: Dictionary = raiz_mundo.get("estado_ciudadanos_03f_pendiente")
	if datos.is_empty():
		return false
	raiz_mundo.set("estado_ciudadanos_03f_pendiente", {})
	return gestor.restaurar_ciudadanos_03f(datos)


func mostrar_inspector_ia(id: int = -1) -> void:
	if inspector_ia == null:
		return
	if id > 0:
		inspector_ia.seleccionar(id)
	inspector_ia.establecer_visible(true)


func establecer_diagnostico_visible(vis: bool) -> void:
	diagnostico_visible = vis
	if visualizador != null:
		visualizador.visible = vis
		if vis:
			visualizador.actualizar_grafo(navegacion)
	if not vis:
		_mi_extra.visible = false


func alternar_seguir_peaton() -> int:
	if gestor == null or gestor.ciudadanos.is_empty():
		siguiendo_idx = -1
		return -1
	if siguiendo_idx < 0:
		siguiendo_idx = 0
	else:
		siguiendo_idx += 1
		if siguiendo_idx >= gestor.ciudadanos.size():
			siguiendo_idx = -1
	return siguiendo_idx


func _process(dt_real: float) -> void:
	if not _activo or raiz_mundo == null or gestor == null or navegacion == null:
		return
	var t_cuadro0 := Time.get_ticks_usec()

	# 1. Detectar recarga de partida (cambio de instancia de Ciudad) y reconectar sin duplicados.
	var ciudad_actual := _obtener_ciudad()
	if ciudad_actual != null and ciudad_actual != _ciudad_vinculada:
		_conectar_senales_mundo()
		reconstruir_completo()
		if not _consumir_estado_ciudadano():
			gestor.reiniciar_poblacion(gestor.poblacion_objetivo, false)

	# 2. Debounce en tiempo real para cambios del constructor.
	if _debounce_reconstruccion >= 0.0:
		_debounce_reconstruccion -= dt_real
		if _debounce_reconstruccion < 0.0:
			_aplicar_actualizacion_diferida()

	# 3. Leer fuente autoritativa de tiempo de simulación (`rural.reloj` + `rural.pausado`).
	var dt_clamped := minf(dt_real, 0.05)
	var mundo_pausado := bool(raiz_mundo.get("pausado")) if "pausado" in raiz_mundo else false
	var reloj: Variant = raiz_mundo.get("reloj") if "reloj" in raiz_mundo else null
	var factor_reloj := 1.0
	var dt_sim_total := 0.0
	if not mundo_pausado:
		if reloj != null and "factor" in reloj:
			factor_reloj = float(reloj.factor)
		if reloj != null and reloj.has_method("intervalo"):
			dt_sim_total = float(reloj.call("intervalo", dt_clamped, PASO_MAX_SIM_S))
		else:
			dt_sim_total = minf(dt_clamped * factor_reloj, PASO_MAX_SIM_S * 6.0)
	escala_tiempo_efectiva = 0.0 if (mundo_pausado or gestor.pausado_peatones) else factor_reloj
	gestor.establecer_escala_tiempo(escala_tiempo_efectiva)
	if reloj != null and reloj.has_method("hora"):
		gestor.hora_simulada = float(reloj.call("hora"))

	var trafico: RefCounted = raiz_mundo.get("trafico") if "trafico" in raiz_mundo else null
	var tiempo_sim := float(raiz_mundo.get("tiempo")) if "tiempo" in raiz_mundo else 0.0
	var camara := _obtener_camara_activa()

	# 4. Actualizar tráfico/arbitraje una vez por cuadro y avanzar peatones en subpasos estables <= 1/30 s.
	if dt_sim_total > 0.0:
		adaptador_trafico.actualizar(navegacion, ciudad_actual, trafico, gestor.ciudadanos, tiempo_sim, dt_sim_total)
		var snaps_veh := adaptador_trafico.obtener_vehiculos_snapshots()
		var max_sub := 1 if factor_reloj <= 1.0 else 6
		var pasos := clampi(ceili(dt_sim_total / PASO_MAX_SIM_S), 1, max_sub)
		var dt_sub := dt_sim_total / float(pasos)
		for s_i in pasos:
			gestor.paso(
				dt_sub,
				camara if s_i == 0 else null,
				snaps_veh,
				adaptador_trafico.coordinador,
				dt_real if s_i == 0 else 0.0,
				s_i == pasos - 1
			)
	else:
		gestor.paso(0.0, camara, adaptador_trafico.obtener_vehiculos_snapshots(), adaptador_trafico.coordinador, dt_real)

	# 5. Seguimiento de cámara opcional (siempre en tiempo real).
	if siguiendo_idx >= 0 and siguiendo_idx < gestor.ciudadanos.size():
		var c: Dictionary = gestor.ciudadanos[siguiendo_idx]
		var cam_aerea: Variant = raiz_mundo.get("camara") if "camara" in raiz_mundo else null
		if cam_aerea != null and "foco" in cam_aerea:
			cam_aerea.foco = (cam_aerea.foco as Vector3).lerp(c.posicion, minf(1.0, dt_real * 6.0))
			if cam_aerea.has_method("actualizar"):
				cam_aerea.call("actualizar")

	if visualizador != null and visualizador.visible:
		_actualizar_diagnostico_rutas()

	_actualizar_overlay_avanzado()

	tiempo_ultimo_cuadro_ms = float(Time.get_ticks_usec() - t_cuadro0) / 1000.0
	if tiempo_ultimo_cuadro_ms > peor_cuadro_ms:
		peor_cuadro_ms = tiempo_ultimo_cuadro_ms
	_acum_reset_peor += dt_real
	if _acum_reset_peor >= 5.0:
		_acum_reset_peor = 0.0
		peor_cuadro_ms = tiempo_ultimo_cuadro_ms


func _actualizar_diagnostico_rutas() -> void:
	var rutas_ag: Array = []
	var lim := mini(gestor.ciudadanos.size(), 30)
	for i in lim:
		var c: Dictionary = gestor.ciudadanos[i]
		if (c.ruta as PackedVector3Array).size() >= 2:
			rutas_ag.append(c)
	visualizador._malla_rutas.clear_surfaces()
	visualizador._mi_rutas.visible = visualizador.mostrar_rutas
	if not visualizador.mostrar_rutas or rutas_ag.is_empty():
		return
	visualizador._malla_rutas.surface_begin(Mesh.PRIMITIVE_LINES)
	for c: Dictionary in rutas_ag:
		var pts: PackedVector3Array = c.ruta
		var col := Color(1.0, 0.72, 0.15, 0.9)
		for j in range(pts.size() - 1):
			visualizador._malla_rutas.surface_set_color(col)
			visualizador._malla_rutas.surface_add_vertex(pts[j] + Vector3(0.0, 0.35, 0.0))
			visualizador._malla_rutas.surface_set_color(col)
			visualizador._malla_rutas.surface_add_vertex(pts[j + 1] + Vector3(0.0, 0.35, 0.0))
	visualizador._malla_rutas.surface_end()


func _actualizar_overlay_avanzado() -> void:
	var hay_extra := mostrar_radios_personales or mostrar_huellas_vehiculos or mostrar_zonas_conflicto
	_mi_extra.visible = hay_extra
	_malla_extra.clear_surfaces()
	if not hay_extra:
		return

	_malla_extra.surface_begin(Mesh.PRIMITIVE_LINES)
	var vertices := 0

	if mostrar_radios_personales and gestor != null:
		var lim := mini(gestor.ciudadanos.size(), 80)
		for i in lim:
			var c: Dictionary = gestor.ciudadanos[i]
			var p: Vector3 = c.posicion + Vector3(0, 0.18, 0)
			var r := float(c.get("dist_personal", 0.9))
			var col := Color(0.25, 0.92, 0.55) if int(c.get("nivel_recuperacion", 0)) == 0 else Color(1.0, 0.35, 0.25)
			for s in 12:
				var a0 := TAU * float(s) / 12.0
				var a1 := TAU * float(s + 1) / 12.0
				_malla_extra.surface_set_color(col)
				_malla_extra.surface_add_vertex(p + Vector3(cos(a0) * r, 0.0, sin(a0) * r))
				_malla_extra.surface_set_color(col)
				_malla_extra.surface_add_vertex(p + Vector3(cos(a1) * r, 0.0, sin(a1) * r))
				vertices += 2

	if mostrar_huellas_vehiculos:
		for snap: Dictionary in adaptador_trafico.obtener_vehiculos_snapshots():
			var vp: Vector3 = snap.posicion + Vector3(0, 0.25, 0)
			var vf: Vector3 = snap.direccion
			var vl := Vector3(-vf.z, 0.0, vf.x)
			var hl := float(snap.largo) * 0.5 + CoordinadorCruces.MARGEN_CARROCERIA_M
			var hw := float(snap.ancho) * 0.5 + CoordinadorCruces.MARGEN_CARROCERIA_M
			var esq := [
				vp + vf * hl + vl * hw,
				vp + vf * hl - vl * hw,
				vp - vf * hl - vl * hw,
				vp - vf * hl + vl * hw,
			]
			var col_v := Color(0.25, 0.65, 1.0) if bool(snap.es_jugador) else Color(1.0, 0.42, 0.18)
			for k in 4:
				_malla_extra.surface_set_color(col_v)
				_malla_extra.surface_add_vertex(esq[k])
				_malla_extra.surface_set_color(col_v)
				_malla_extra.surface_add_vertex(esq[(k + 1) % 4])
				vertices += 2

	if mostrar_zonas_conflicto and navegacion != null:
		var grafo: RefCounted = navegacion.call("obtener_grafo")
		if grafo != null:
			for cid: String in grafo.cruces_por_id:
				var c: Dictionary = grafo.cruces_por_id[cid]
				var st: Dictionary = adaptador_trafico.coordinador.estados_cruce.get(cid, {})
				var est_c := str(st.get("estado", CoordinadorCruces.EST_LIBRE))
				var col_c := Color(0.3, 0.85, 0.4)
				if est_c == CoordinadorCruces.EST_BLOQUEADO:
					col_c = Color(1.0, 0.15, 0.15)
				elif est_c in [CoordinadorCruces.EST_PASO_ACTIVO, CoordinadorCruces.EST_VEH_DESPEJANDO]:
					col_c = Color(1.0, 0.78, 0.15)
				var cc: Vector3 = c.get("centro", Vector3.ZERO) + Vector3(0, 0.22, 0)
				var dc2: Vector2 = c.get("dir_calzada", Vector2.RIGHT).normalized()
				var dc := Vector3(dc2.x, 0.0, dc2.y)
				var nc := Vector3(-dc.z, 0.0, dc.x)
				var hl := float(c.get("ancho_paso", 2.4)) * 0.5
				var hw := float(c.get("calzada", 6.8)) * 0.5
				var esq := [
					cc + dc * hl + nc * hw,
					cc + dc * hl - nc * hw,
					cc - dc * hl - nc * hw,
					cc - dc * hl + nc * hw,
				]
				for k in 4:
					_malla_extra.surface_set_color(col_c)
					_malla_extra.surface_add_vertex(esq[k])
					_malla_extra.surface_set_color(col_c)
					_malla_extra.surface_add_vertex(esq[(k + 1) % 4])
					vertices += 2

	if vertices == 0:
		_malla_extra.surface_set_color(Color.TRANSPARENT)
		_malla_extra.surface_add_vertex(Vector3.ZERO)
		_malla_extra.surface_set_color(Color.TRANSPARENT)
		_malla_extra.surface_add_vertex(Vector3.ZERO)
	_malla_extra.surface_end()


func _conectar_senales_mundo() -> void:
	var ciudad := _obtener_ciudad()
	if _ciudad_vinculada != null and _ciudad_vinculada != ciudad:
		if _ciudad_vinculada.has_signal("cambio") and _ciudad_vinculada.cambio.is_connected(_al_cambiar_ciudad):
			_ciudad_vinculada.cambio.disconnect(_al_cambiar_ciudad)
		if _ciudad_vinculada.has_signal("acera_modificada") and _ciudad_vinculada.acera_modificada.is_connected(_al_cambiar_acera):
			_ciudad_vinculada.acera_modificada.disconnect(_al_cambiar_acera)

	_ciudad_vinculada = ciudad
	if ciudad != null:
		if ciudad.has_signal("cambio") and not ciudad.cambio.is_connected(_al_cambiar_ciudad):
			ciudad.cambio.connect(_al_cambiar_ciudad)
		if ciudad.has_signal("acera_modificada") and not ciudad.acera_modificada.is_connected(_al_cambiar_acera):
			ciudad.acera_modificada.connect(_al_cambiar_acera)

	var cierres: Node = raiz_mundo.get("constructor_cierres") if "constructor_cierres" in raiz_mundo else null
	if _cierres_vinculados != null and is_instance_valid(_cierres_vinculados) and _cierres_vinculados != cierres:
		if _cierres_vinculados.has_signal("colisiones_cambiadas") and _cierres_vinculados.colisiones_cambiadas.is_connected(_al_cambiar_cierres):
			_cierres_vinculados.colisiones_cambiadas.disconnect(_al_cambiar_cierres)

	_cierres_vinculados = cierres
	if cierres != null and is_instance_valid(cierres):
		if cierres.has_signal("colisiones_cambiadas") and not cierres.colisiones_cambiadas.is_connected(_al_cambiar_cierres):
			cierres.colisiones_cambiadas.connect(_al_cambiar_cierres)


func _al_cambiar_ciudad(objeto: Dictionary, _alta: bool) -> void:
	var box := _aabb_de_objeto(objeto)
	_marcar_region_sucia(box)


func _al_cambiar_acera(via: Dictionary) -> void:
	var box := _aabb_de_objeto(via)
	_marcar_region_sucia(box)


func _al_cambiar_cierres() -> void:
	_marcar_region_sucia(AABB(Vector3(-256, -32, -256), Vector3(512, 128, 512)))


func _marcar_region_sucia(box: AABB) -> void:
	if not _tiene_region_sucia:
		_region_sucia = box
		_tiene_region_sucia = true
	else:
		_region_sucia = _region_sucia.merge(box)
	_debounce_reconstruccion = 0.20


func _aplicar_actualizacion_diferida() -> void:
	if raiz_mundo == null or navegacion == null:
		return
	var datos := adaptador.extraer(raiz_mundo)
	navegacion.actualizar_region(_region_sucia, datos)
	_tiene_region_sucia = false
	if gestor != null:
		gestor.notificar_cambio_red(_region_sucia)
	if visualizador != null and visualizador.visible:
		visualizador.actualizar_grafo(navegacion)


func _obtener_ciudad() -> RefCounted:
	if raiz_mundo == null:
		return null
	if "editor" in raiz_mundo and raiz_mundo.editor != null and "ciudad" in raiz_mundo.editor:
		return raiz_mundo.editor.ciudad
	return null


func _obtener_camara_activa() -> Camera3D:
	if raiz_mundo == null:
		return null
	if "controlado" in raiz_mundo and bool(raiz_mundo.controlado) and "perseguidora" in raiz_mundo:
		return raiz_mundo.perseguidora as Camera3D
	if "camara" in raiz_mundo:
		return raiz_mundo.camara as Camera3D
	return null


static func _aabb_de_objeto(o: Dictionary) -> AABB:
	if o.has("caja") and o.caja is Rect2:
		var r: Rect2 = o.caja
		return AABB(Vector3(r.position.x, -20.0, r.position.y), Vector3(r.size.x, 60.0, r.size.y))
	if o.has("p") and o.p is Vector2:
		var p: Vector2 = o.p
		return AABB(Vector3(p.x - 16.0, -20.0, p.y - 16.0), Vector3(32.0, 60.0, 32.0))
	return AABB(Vector3(-256, -32, -256), Vector3(512, 128, 512))


func obtener_metricas_globales() -> Dictionary:
	return {
		"navegacion": navegacion.obtener_metricas() if navegacion != null else {},
		"multitudes": gestor.obtener_metricas() if gestor != null else {},
		"trafico": adaptador_trafico.obtener_metricas(),
		"fps": Engine.get_frames_per_second(),
		"escala_tiempo": escala_tiempo_efectiva,
		"tiempo_ultimo_cuadro_ms": snappedf(tiempo_ultimo_cuadro_ms, 0.01),
		"peor_cuadro_ms": snappedf(peor_cuadro_ms, 0.01),
		"siguiendo_idx": siguiendo_idx,
		"diagnostico_visible": diagnostico_visible,
	}
