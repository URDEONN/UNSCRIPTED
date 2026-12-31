extends Node
class_name IntegradorMultitudes
## Integrador modular y desactivable que monta la navegación peatonal (03A) y las
## multitudes de Humanos V1 (03B) sobre la escena real `res://scenes/main/rural.tscn`
## SIN modificar `rural.gd`, `transito.gd` ni `desvio.gd`.

const AdaptadorPeatonal := preload("res://world/accesibilidad/adaptador_peatonal.gd")
const NavegacionPeatonal := preload("res://simulation/peatones/navegacion_peatonal.gd")
const GestorMultitudes := preload("res://simulation/peatones/gestor_multitudes.gd")
const AdaptadorTrafico := preload("res://simulation/peatones/adaptador_trafico_peatonal.gd")
const VisualizadorPeatonal := preload("res://rendering/diagnostico_peatonal/visualizador_peatonal.gd")

var raiz_mundo: Node = null
var adaptador := AdaptadorPeatonal.new()
var navegacion: NavegacionPeatonal = null
var gestor: GestorMultitudes = null
var adaptador_trafico := AdaptadorTrafico.new()
var visualizador: VisualizadorPeatonal = null

var poblacion_inicial: int = 50
var diagnostico_visible: bool = false
var siguiendo_idx: int = -1

var _ciudad_vinculada: RefCounted = null
var _cierres_vinculados: Node = null
var _debounce_reconstruccion: float = -1.0
var _region_sucia: AABB = AABB()
var _tiene_region_sucia: bool = false
var _activo: bool = false


func _init() -> void:
	# Ejecutar después de rural.gd para leer poses vehiculares frescas y aplicar cesión.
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
		navegacion.name = "NavegacionPeatonal03A1"
		add_child(navegacion)

	if gestor == null:
		gestor = GestorMultitudes.new()
		gestor.name = "GestorMultitudes03A1"
		viewport_mundo.add_child(gestor)

	if visualizador == null:
		visualizador = VisualizadorPeatonal.new()
		visualizador.name = "VisualizadorPeatonal03A1"
		visualizador.visible = false
		viewport_mundo.add_child(visualizador)

	_conectar_senales_mundo()
	reconstruir_completo()
	gestor.configurar(navegacion, 37127)
	gestor.establecer_poblacion(poblacion_inicial, false)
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


func establecer_diagnostico_visible(vis: bool) -> void:
	diagnostico_visible = vis
	if visualizador != null:
		visualizador.visible = vis
		if vis:
			visualizador.actualizar_grafo(navegacion)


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


func _process(dt: float) -> void:
	if not _activo or raiz_mundo == null or gestor == null or navegacion == null:
		return

	# Detectar recarga de partida (cambio de instancia de Ciudad) y reconectar sin duplicados.
	var ciudad_actual := _obtener_ciudad()
	if ciudad_actual != null and ciudad_actual != _ciudad_vinculada:
		_conectar_senales_mundo()
		reconstruir_completo()
		gestor.reiniciar_poblacion(gestor.poblacion_objetivo, false)

	# Debounce para cambios del constructor (evita reconstruir al mover el cursor).
	if _debounce_reconstruccion >= 0.0:
		_debounce_reconstruccion -= dt
		if _debounce_reconstruccion < 0.0:
			_aplicar_actualizacion_diferida()

	# Respetar pausa global del mundo si rural.gd está pausado.
	var mundo_pausado := bool(raiz_mundo.get("pausado")) if "pausado" in raiz_mundo else false
	var dt_eff := 0.0 if mundo_pausado else dt

	var trafico: RefCounted = raiz_mundo.get("trafico") if "trafico" in raiz_mundo else null
	var tiempo_sim := float(raiz_mundo.get("tiempo")) if "tiempo" in raiz_mundo else 0.0
	if dt_eff > 0.0:
		adaptador_trafico.actualizar(navegacion, ciudad_actual, trafico, gestor.ciudadanos, tiempo_sim, dt_eff)

	var camara := _obtener_camara_activa()
	gestor.paso(dt_eff, camara)

	# Seguimiento de cámara opcional sobre un peatón seleccionado.
	if siguiendo_idx >= 0 and siguiendo_idx < gestor.ciudadanos.size():
		var c: Dictionary = gestor.ciudadanos[siguiendo_idx]
		var cam_aerea: Variant = raiz_mundo.get("camara") if "camara" in raiz_mundo else null
		if cam_aerea != null and "foco" in cam_aerea:
			cam_aerea.foco = (cam_aerea.foco as Vector3).lerp(c.posicion, minf(1.0, dt * 6.0))
			if cam_aerea.has_method("actualizar"):
				cam_aerea.call("actualizar")

	if visualizador != null and visualizador.visible:
		_actualizar_diagnostico_rutas()


func _actualizar_diagnostico_rutas() -> void:
	# Reutilizar la malla de rutas del visualizador 03A sin duplicar nodos.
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
		gestor.notificar_cambio_red()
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
		"siguiendo_idx": siguiendo_idx,
		"diagnostico_visible": diagnostico_visible,
	}
