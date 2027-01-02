extends Node
class_name GestorInteriores
## Gestor de generación, streaming bajo demanda, visibilidad isométrica y persistencia de interiores (Sprint 03D).
## - Mantiene representación exterior económica en edificios lejanos (`editor.modelos[id].visible = true`).
## - Prepara y activa progresivamente los interiores cercanos, inspeccionados u ocupados con presupuesto
##   por cuadro para evitar tirones al acercarse o abrir puertas.
## - Conserva estados modificados por el jugador (puertas, ventanas, luces, muebles) al descargar/recargar.

signal interior_activado(edificio_id: int, nodo_interior: Node3D)
signal interior_desactivado(edificio_id: int)
signal vivienda_inspeccionada_cambiada(edificio_id: int, pisos: int, piso_visible: int)

const CatalogoEdificios := preload("res://simulation/urbanismo/catalogo_edificios.gd")
const GeneradorScript := preload("res://world/interiores_v1/generador_distribucion_interior.gd")
const Vivienda3DScript := preload("res://world/interiores_v1/vivienda_interior_3d.gd")
const AdaptadorMobScript := preload("res://world/interiores_v1/adaptador_mobiliario.gd")
const AdaptadorCustomScript := preload("res://world/interiores_v1/adaptador_vivienda_personalizada.gd")
const VisibilidadScript := preload("res://rendering/interiores/visibilidad_interior.gd")
const PersistenciaScript := preload("res://world/interiores_v1/persistencia_interiores.gd")

@export var radio_activacion_m: float = 28.0
@export var radio_descarga_m: float = 42.0
@export var max_activos_simultaneos: int = 8
@export var presupuesto_activacion_ms: float = 4.0
@export var descarga_automatica: bool = true

const GRACIA_DESCARGA_MS := 8000

var rural: Node = null
var contenedor_interiores: Node3D = null

var generador := GeneradorScript.new()
var adaptador_mobiliario := AdaptadorMobScript.new()
var adaptador_personalizadas := AdaptadorCustomScript.new()
var visibilidad := VisibilidadScript.new()
var persistencia := PersistenciaScript.new()

## Caché lógica liviana: edificio_id (int) -> Dictionary (distribución generada)
var cache_distribuciones: Dictionary = {}
## Estado persistente en memoria: edificio_id (int) -> Dictionary (puertas, luces, ventanas, muebles)
var estados_edificios: Dictionary = {}
## Interiores 3D instanciados actualmente: edificio_id (int) -> ViviendaInterior3D
var activos: Dictionary = {}
var _marca_activacion_ms: Dictionary = {}

var edificio_ocupado_id: int = -1
var edificio_inspeccionado_id: int = -1

# Métricas de rendimiento (Sección 18)
var ultimo_tiempo_generacion_ms: float = 0.0
var ultimo_tiempo_activacion_ms: float = 0.0
var peor_cuadro_entrada_ms: float = 0.0
var total_activaciones: int = 0
var total_descargas: int = 0

var _punto_foco: Vector3 = Vector3.ZERO
var _es_camara_isometrica: bool = true
var _personaje_activo: bool = false
var _cola_activacion: Array[int] = []
var _acum_streaming: float = 0.0
var _ciudad_vinculada: Variant = null


func vincular_mundo(p_rural: Node) -> bool:
	if p_rural == null:
		return false
	rural = p_rural
	var mundo_vp: Node = rural.get("mundo") if "mundo" in rural else rural
	if mundo_vp == null:
		mundo_vp = rural

	if contenedor_interiores == null:
		contenedor_interiores = Node3D.new()
		contenedor_interiores.name = "InterioresActivos03D"
		mundo_vp.add_child(contenedor_interiores)

	adaptador_personalizadas.vincular(rural, adaptador_mobiliario)
	_conectar_senales_ciudad()
	return true


func limpiar_todo() -> void:
	for eid: int in activos.keys():
		desactivar_edificio(eid)
	_cola_activacion.clear()
	cache_distribuciones.clear()


func _exit_tree() -> void:
	if adaptador_mobiliario != null and adaptador_mobiliario.has_method("limpiar_caches"):
		adaptador_mobiliario.call("limpiar_caches")


func actualizar_contexto_camara(punto_foco: Vector3, es_isometrica: bool, personaje_activo: bool) -> void:
	var recien_activado := (personaje_activo and not _personaje_activo)
	_punto_foco = punto_foco
	_es_camara_isometrica = es_isometrica
	_personaje_activo = personaje_activo
	if recien_activado:
		_evaluar_streaming_cercania()
		_procesar_cola_activacion()


func esta_interior_activo(edificio_id: int) -> bool:
	return activos.has(edificio_id) and is_instance_valid(activos[edificio_id])


func obtener_interior_activo(edificio_id: int) -> Node3D:
	if esta_interior_activo(edificio_id):
		return activos[edificio_id] as Node3D
	return null


func obtener_distribucion(edificio_id: int) -> Dictionary:
	if cache_distribuciones.has(edificio_id):
		return cache_distribuciones[edificio_id] as Dictionary
	var obra := _buscar_obra_edificio(edificio_id)
	if obra.is_empty() or not GeneradorScript.es_compatible(str(obra.get("tipo", ""))):
		return {}
	var t0 := Time.get_ticks_usec()
	var dist := generador.generar(obra)
	ultimo_tiempo_generacion_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	cache_distribuciones[edificio_id] = dist
	return dist


func activar_edificio_inmediato(edificio_id: int) -> Node3D:
	if esta_interior_activo(edificio_id):
		return activos[edificio_id] as Node3D
	var obra := _buscar_obra_edificio(edificio_id)
	if obra.is_empty() or not GeneradorScript.es_compatible(str(obra.get("tipo", ""))):
		return null

	var dist := obtener_distribucion(edificio_id)
	if dist.is_empty():
		return null

	var t0 := Time.get_ticks_usec()
	var viv := Vivienda3DScript.new()
	var op: Vector2 = obra.get("p", Vector2.ZERO)
	var cota := float(obra.get("cota", 0.0))
	var giro := float(obra.get("giro", 0.0))
	viv.transform = Transform3D(Basis(Vector3.UP, -giro), Vector3(op.x, cota, op.y))
	contenedor_interiores.add_child(viv)

	var est_prev: Dictionary = estados_edificios.get(edificio_id, {})
	viv.construir(dist, adaptador_mobiliario, est_prev)
	viv.estado_interior_modificado.connect(_al_modificar_estado_interior)

	_ocultar_cascaron_exterior(edificio_id, true)
	activos[edificio_id] = viv
	_marca_activacion_ms[edificio_id] = Time.get_ticks_msec()
	_cola_activacion.erase(edificio_id)

	ultimo_tiempo_activacion_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	peor_cuadro_entrada_ms = maxf(peor_cuadro_entrada_ms, ultimo_tiempo_activacion_ms)
	total_activaciones += 1

	_actualizar_visibilidad_edificio(edificio_id)
	interior_activado.emit(edificio_id, viv)
	return viv


func desactivar_edificio(edificio_id: int) -> void:
	if not activos.has(edificio_id):
		return
	var viv: Node3D = activos[edificio_id]
	if viv != null and is_instance_valid(viv) and viv.has_method("exportar_estado"):
		estados_edificios[edificio_id] = viv.call("exportar_estado")
		viv.queue_free()
	activos.erase(edificio_id)
	_marca_activacion_ms.erase(edificio_id)
	_ocultar_cascaron_exterior(edificio_id, false)
	total_descargas += 1
	if edificio_ocupado_id == edificio_id:
		edificio_ocupado_id = -1
	interior_desactivado.emit(edificio_id)


func inspeccionar_edificio(edificio_id: int) -> bool:
	if edificio_id <= 0:
		limpiar_inspeccion()
		return false
	var viv := activar_edificio_inmediato(edificio_id)
	if viv == null:
		return false
	if edificio_inspeccionado_id > 0 and edificio_inspeccionado_id != edificio_id and esta_interior_activo(edificio_inspeccionado_id):
		visibilidad.restaurar_vivienda_procedural(activos[edificio_inspeccionado_id])
	edificio_inspeccionado_id = edificio_id
	if visibilidad.modo == VisibilidadScript.Modo.EXTERIOR_COMPLETO:
		visibilidad.establecer_modo(VisibilidadScript.Modo.INTERIOR_CORTE)
	_actualizar_visibilidad_todos()
	var pisos := int((viv.get("distribucion") as Dictionary).get("pisos", 1))
	vivienda_inspeccionada_cambiada.emit(edificio_id, pisos, obtener_piso_efectivo(edificio_id))
	return true


func limpiar_inspeccion() -> void:
	edificio_inspeccionado_id = -1
	_actualizar_ocupacion_y_visibilidad()
	vivienda_inspeccionada_cambiada.emit(-1, 1, 0)


func establecer_modo_visibilidad(modo_nuevo: int) -> void:
	visibilidad.establecer_modo(modo_nuevo as VisibilidadScript.Modo)
	_actualizar_visibilidad_todos()


func seleccionar_piso_vista(piso: int) -> void:
	visibilidad.seleccionar_piso(piso)
	_actualizar_visibilidad_todos()
	var eid_ref := edificio_inspeccionado_id if edificio_inspeccionado_id > 0 else edificio_ocupado_id
	if eid_ref > 0 and esta_interior_activo(eid_ref):
		var viv: Node3D = activos[eid_ref]
		var pisos := int((viv.get("distribucion") as Dictionary).get("pisos", 1))
		vivienda_inspeccionada_cambiada.emit(eid_ref, pisos, obtener_piso_efectivo(eid_ref))


func obtener_piso_efectivo(edificio_id: int) -> int:
	if visibilidad.piso_seleccionado >= 0:
		return visibilidad.piso_seleccionado
	if esta_interior_activo(edificio_id):
		var viv: Node3D = activos[edificio_id]
		if viv.has_method("nivel_en_punto_mundo") and viv.call("contiene_punto_mundo", _punto_foco, 0.4):
			return int(viv.call("nivel_en_punto_mundo", _punto_foco))
	return 0


func consultar_soporte_interior(punto_mundo: Vector3) -> Dictionary:
	for eid: int in activos:
		var viv: Node3D = activos[eid]
		if viv != null and is_instance_valid(viv) and bool(viv.call("contiene_punto_mundo", punto_mundo, 0.15)):
			var niv := int(viv.call("nivel_en_punto_mundo", punto_mundo))
			return {
				"sobre_losa": true,
				"cota_min": viv.global_position.y - 0.02,
				"edificio_id": eid,
				"nivel": niv,
			}
	# Viviendas personalizadas 02E
	for doc_id: String in adaptador_personalizadas.registros:
		var reg: Dictionary = adaptador_personalizadas.registros[doc_id]
		var nr: Node3D = reg.get("nodo_raiz")
		if nr != null and is_instance_valid(nr):
			var p_loc := nr.global_transform.affine_inverse() * punto_mundo
			var doc_c: Dictionary = reg["doc"]
			var poli: PackedVector2Array = doc_c.get("parcela", {}).get("poligono", PackedVector2Array())
			if poli.size() >= 3 and Geometry2D.is_point_in_polygon(Vector2(p_loc.x, p_loc.z), poli):
				return {
					"sobre_losa": true,
					"cota_min": nr.global_position.y - 0.05,
					"edificio_id": -1,
					"nivel": 0,
				}
	return {"sobre_losa": false, "cota_min": -9999.0, "edificio_id": -1, "nivel": 0}


func calcular_ruta_salida_edificio(punto_mundo: Vector3) -> PackedVector3Array:
	for eid: int in activos:
		var viv: Node3D = activos[eid]
		if viv == null or not is_instance_valid(viv):
			continue
		if not bool(viv.call("contiene_punto_mundo", punto_mundo, 0.10)):
			continue
		var dist: Dictionary = viv.get("distribucion")
		var p_puerta: Vector2 = dist.get("puerta_principal_pos", Vector2(0.0, 3.5))
		var z_cerco := float(dist.get("cerco_z", p_puerta.y + 2.6))
		# Asegurar puerta principal y portón abiertos si el ciudadano autónomo sale desde el interior.
		for pid: String in (viv.get("puertas_por_id") as Dictionary):
			var pn: Node3D = (viv.get("puertas_por_id") as Dictionary)[pid]
			if pn != null and is_instance_valid(pn) and bool(pn.get("es_exterior")):
				pn.call("establecer_abierta", true, false, punto_mundo)
		var pt_umbral := viv.global_transform * Vector3(p_puerta.x, GeneradorScript.ALTURA_LOSA_PB, p_puerta.y - 0.45)
		var pt_afuera := viv.global_transform * Vector3(p_puerta.x, 0.04, z_cerco + 0.85)
		if rural != null and "mapa" in rural and rural.mapa != null:
			pt_afuera.y = float(rural.mapa.altura(pt_afuera.x, pt_afuera.z))
		return PackedVector3Array([punto_mundo, pt_umbral, pt_afuera])
	return PackedVector3Array()


func recolectar_interactuables_cercanos(punto_mundo: Vector3, radio: float = 2.6) -> Dictionary:
	var puertas: Array[Node3D] = []
	var ventanas: Array[Node3D] = []
	var luces: Array[Dictionary] = []
	var muebles: Array[Dictionary] = []

	for eid: int in activos:
		var viv: Node3D = activos[eid]
		if viv == null or not is_instance_valid(viv):
			continue
		if viv.global_position.distance_to(punto_mundo) > radio + 24.0:
			continue

		var d_pt: Dictionary = viv.get("puertas_por_id")
		for pid: String in d_pt:
			var pn: Node3D = d_pt[pid]
			if pn != null and is_instance_valid(pn):
				var c_p: Vector3 = pn.call("centro_interaccion_mundo")
				if c_p.distance_to(punto_mundo) <= radio + float(pn.get("ancho")) * 0.5:
					puertas.append(pn)

		var d_vt: Dictionary = viv.get("ventanas_por_id")
		for vid: String in d_vt:
			var vn: Node3D = d_vt[vid]
			if vn != null and is_instance_valid(vn):
				var c_v: Vector3 = vn.call("centro_interaccion_mundo")
				if c_v.distance_to(punto_mundo) <= radio:
					ventanas.append(vn)

		var d_lz: Dictionary = viv.get("luces_por_id")
		for lid: String in d_lz:
			var info_l: Dictionary = d_lz[lid]
			var p_sw := viv.global_transform * (info_l["pos_interruptor_local"] as Vector3)
			if p_sw.distance_to(punto_mundo) <= radio:
				luces.append({
					"tipo": "luz_procedural",
					"edificio_id": eid,
					"luz_id": lid,
					"posicion": p_sw,
					"encendida": bool(info_l["encendida"]),
					"etiqueta": "Apagar luz" if bool(info_l["encendida"]) else "Encender luz",
				})

		var arr_mb: Array = viv.get("muebles_instanciados")
		for mb: Dictionary in arr_mb:
			var mn: Node3D = mb["nodo"]
			if mn != null and is_instance_valid(mn) and mn.global_position.distance_to(punto_mundo) <= radio + 0.75:
				muebles.append(mb)

	var custom_int := adaptador_personalizadas.recolectar_interactuables(punto_mundo, radio)
	for mb_c: Dictionary in custom_int.get("muebles", []):
		muebles.append(mb_c)

	var puertas_cierres := _recolectar_puertas_cierres_02e(punto_mundo, radio)

	return {
		"puertas": puertas,
		"ventanas": ventanas,
		"luces": luces,
		"muebles": muebles,
		"puertas_personalizadas": custom_int.get("puertas_personalizadas", []),
		"luces_personalizadas": custom_int.get("luces_personalizadas", []),
		"puertas_cierres": puertas_cierres,
	}


func alternar_puerta_cierre_02e(puerta_nodo: Node3D) -> Dictionary:
	if puerta_nodo == null or not is_instance_valid(puerta_nodo) or not puerta_nodo.has_method("alternar"):
		return {"ok": false}
	puerta_nodo.call("alternar")
	var ab := bool(puerta_nodo.get("abierta"))
	_sincronizar_colision_puerta_cierre_02e(puerta_nodo)
	return {"ok": true, "abierta": ab}


func _recolectar_puertas_cierres_02e(punto_mundo: Vector3, radio: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rural == null or not ("constructor_cierres" in rural) or rural.constructor_cierres == null:
		return out
	var cc: Variant = rural.constructor_cierres
	var lista_p: Variant = cc.get("_puertas") if "_puertas" in cc else null
	if not (lista_p is Array):
		return out
	for p_v: Variant in (lista_p as Array):
		if not (p_v is Node3D) or not is_instance_valid(p_v):
			continue
		var pn := p_v as Node3D
		_sincronizar_colision_puerta_cierre_02e(pn)
		var cp := pn.global_position + Vector3(0.0, 0.95, 0.0)
		var ancho_p := float(pn.get("ancho")) if "ancho" in pn else 1.2
		if cp.distance_to(punto_mundo) <= radio + ancho_p * 0.5:
			var ab := bool(pn.get("abierta"))
			var tp := str(pn.get("tipo"))
			var es_porton := not tp.begins_with("peatonal")
			out.append({
				"nodo": pn,
				"posicion": cp,
				"abierta": ab,
				"etiqueta": ("Cerrar portón" if ab else "Abrir portón") if es_porton else ("Cerrar puerta" if ab else "Abrir puerta"),
			})
	return out


static func _sincronizar_colision_puerta_cierre_02e(pn: Node3D) -> void:
	var sb := pn.get_node_or_null("ColisionPuertaCierre03D") as StaticBody3D
	var ancho_p := maxf(0.7, float(pn.get("ancho")) if "ancho" in pn else 1.0)
	var alto_p := maxf(1.2, float(pn.get("alto")) if "alto" in pn else 1.8)
	if sb == null:
		sb = StaticBody3D.new()
		sb.name = "ColisionPuertaCierre03D"
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.name = "Forma"
		var box := BoxShape3D.new()
		box.size = Vector3(ancho_p * 0.94, alto_p, 0.16)
		cs.shape = box
		cs.position = Vector3(0.0, alto_p * 0.5, 0.0)
		sb.add_child(cs)
		pn.add_child(sb)
	var abierta := bool(pn.get("abierta"))
	sb.collision_layer = 0 if abierta else 1
	var cs_f := sb.get_node_or_null("Forma") as CollisionShape3D
	if cs_f != null:
		cs_f.disabled = abierta


func guardar_persistencia(interaccion_activa: Dictionary = {}, ruta: String = "") -> bool:
	# Refrescar estados de edificios activos antes de guardar
	for eid: int in activos:
		var viv: Node3D = activos[eid]
		if viv != null and is_instance_valid(viv) and viv.has_method("exportar_estado"):
			estados_edificios[eid] = viv.call("exportar_estado")
	return persistencia.guardar_en_disco(
		estados_edificios,
		visibilidad.piso_seleccionado,
		int(visibilidad.modo),
		interaccion_activa,
		ruta
	)


func cargar_persistencia(ruta: String = "") -> Dictionary:
	var res := persistencia.cargar_de_disco(ruta)
	if not bool(res.get("ok", false)):
		return res
	estados_edificios = (res.get("edificios", {}) as Dictionary).duplicate(true)
	visibilidad.seleccionar_piso(int(res.get("piso_actual", -1)))
	visibilidad.establecer_modo(int(res.get("modo_visibilidad", int(VisibilidadScript.Modo.AUTOMATICO))) as VisibilidadScript.Modo)

	# Reaplicar estados a viviendas actualmente activas
	var ids_activos: Array[int] = []
	for eid: int in activos.keys():
		ids_activos.append(eid)
	for eid2: int in ids_activos:
		desactivar_edificio(eid2)
		activar_edificio_inmediato(eid2)
	return res


func obtener_metricas() -> Dictionary:
	var nodos_int := 0
	if contenedor_interiores != null and is_instance_valid(contenedor_interiores):
		nodos_int = _contar_nodos(contenedor_interiores)
	var mem_est_kb := float(cache_distribuciones.size() * 6 + estados_edificios.size() * 2 + nodos_int) * 0.45
	return {
		"activos": activos.size(),
		"cola_pendiente": _cola_activacion.size(),
		"distribuciones_cacheadas": cache_distribuciones.size(),
		"estados_guardados": estados_edificios.size(),
		"personalizadas_registradas": adaptador_personalizadas.registros.size(),
		"edificio_ocupado_id": edificio_ocupado_id,
		"edificio_inspeccionado_id": edificio_inspeccionado_id,
		"nodos_interiores": nodos_int,
		"ultimo_generacion_ms": snappedf(ultimo_tiempo_generacion_ms, 0.01),
		"ultimo_activacion_ms": snappedf(ultimo_tiempo_activacion_ms, 0.01),
		"peor_cuadro_entrada_ms": snappedf(peor_cuadro_entrada_ms, 0.01),
		"total_activaciones": total_activaciones,
		"total_descargas": total_descargas,
		"memoria_estimada_kb": snappedf(mem_est_kb, 0.1),
		"usando_mobiliario_devin": adaptador_mobiliario.usando_catalogo_devin,
		"objetos_catalogo_03e": adaptador_mobiliario.cantidad_catalogo_principal(),
	}


func _process(dt: float) -> void:
	if rural == null:
		return

	var ciudad_act: Variant = _obtener_ciudad()
	if ciudad_act != null and ciudad_act != _ciudad_vinculada:
		limpiar_todo()
		_conectar_senales_ciudad()
		adaptador_personalizadas.sincronizar_desde_mundo()

	_acum_streaming += dt
	if _acum_streaming >= 0.22:
		_acum_streaming = 0.0
		_evaluar_streaming_cercania()
		adaptador_personalizadas.verificar_cambios_rapido()
		_recolectar_puertas_cierres_02e(_punto_foco, 12.0)

	_procesar_cola_activacion()
	_actualizar_ocupacion_y_visibilidad()


func _evaluar_streaming_cercania() -> void:
	var ciudad: Variant = _obtener_ciudad()
	if ciudad == null or not ("objetos" in ciudad):
		return
	var p2 := Vector2(_punto_foco.x, _punto_foco.z)
	var dur_obra := float(ciudad.get("duracion")) if "duracion" in ciudad else 0.0

	# 1. Descargar edificios lejanos que no estén ocupados ni inspeccionados.
	var ahora_ms := Time.get_ticks_msec()
	var a_descargar: Array[int] = []
	if descarga_automatica:
		for eid: int in activos:
			if eid == edificio_ocupado_id or eid == edificio_inspeccionado_id:
				continue
			if ahora_ms - int(_marca_activacion_ms.get(eid, 0)) < GRACIA_DESCARGA_MS:
				continue
			var viv: Node3D = activos[eid]
			if viv == null or not is_instance_valid(viv):
				a_descargar.append(eid)
				continue
			var d_v := Vector2(viv.global_position.x, viv.global_position.z).distance_to(p2)
			if d_v > radio_descarga_m:
				a_descargar.append(eid)
	for eid_d: int in a_descargar:
		desactivar_edificio(eid_d)

	# 2. Encolar edificios compatibles cercanos (solo cuando el personaje está activo o la cámara hace zoom cercano).
	var zoom_cercano := true
	if _es_camara_isometrica and not _personaje_activo:
		var cam_a: Variant = rural.get("camara") if "camara" in rural else null
		if cam_a != null and "size" in cam_a and float(cam_a.size) > 54.0:
			zoom_cercano = false

	if not zoom_cercano and edificio_inspeccionado_id <= 0:
		return

	var candidatos: Array[Dictionary] = []
	for o_v: Variant in (ciudad.objetos as Dictionary).values():
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		if str(o.get("clase", "")) != "obra":
			continue
		if dur_obra > 0.0 and float(o.get("tiempo", dur_obra)) < dur_obra - 0.01:
			continue
		var oid := int(o.get("id", -1))
		if oid <= 0 or esta_interior_activo(oid):
			continue
		var tipo := str(o.get("tipo", ""))
		if not GeneradorScript.es_compatible(tipo):
			continue
		var op: Vector2 = o.get("p", Vector2.ZERO)
		var d := op.distance_to(p2)
		if d <= radio_activacion_m:
			candidatos.append({"id": oid, "dist": d})

	candidatos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.dist) < float(b.dist)
	)

	_cola_activacion.clear()
	var cupos := maxi(0, max_activos_simultaneos - activos.size())
	for i in mini(candidatos.size(), cupos):
		_cola_activacion.append(int(candidatos[i]["id"]))


func _procesar_cola_activacion() -> void:
	if _cola_activacion.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	while not _cola_activacion.is_empty() and activos.size() < max_activos_simultaneos:
		var eid: int = _cola_activacion.pop_front()
		activar_edificio_inmediato(eid)
		var trans_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if trans_ms >= presupuesto_activacion_ms:
			break


func _actualizar_ocupacion_y_visibilidad() -> void:
	var nuevo_ocupado := -1
	if _personaje_activo:
		for eid: int in activos:
			var viv: Node3D = activos[eid]
			if viv != null and is_instance_valid(viv) and bool(viv.call("contiene_punto_mundo", _punto_foco, -0.05)):
				nuevo_ocupado = eid
				break

	var cambio_ocup := (nuevo_ocupado != edificio_ocupado_id)
	edificio_ocupado_id = nuevo_ocupado
	if cambio_ocup and edificio_ocupado_id > 0 and esta_interior_activo(edificio_ocupado_id):
		var viv_o: Node3D = activos[edificio_ocupado_id]
		var pisos := int((viv_o.get("distribucion") as Dictionary).get("pisos", 1))
		vivienda_inspeccionada_cambiada.emit(edificio_ocupado_id, pisos, obtener_piso_efectivo(edificio_ocupado_id))

	_actualizar_visibilidad_todos()


func _actualizar_visibilidad_todos() -> void:
	for eid: int in activos:
		_actualizar_visibilidad_edificio(eid)


func _actualizar_visibilidad_edificio(eid: int) -> void:
	if not esta_interior_activo(eid):
		return
	var viv: Node3D = activos[eid]
	var dir_cam := _direccion_hacia_camara(viv.global_position)

	var activar_corte := false
	if _es_camara_isometrica:
		if visibilidad.modo == VisibilidadScript.Modo.INTERIOR_CORTE:
			activar_corte = (eid == edificio_inspeccionado_id or eid == edificio_ocupado_id)
		elif visibilidad.modo == VisibilidadScript.Modo.AUTOMATICO:
			activar_corte = (eid == edificio_ocupado_id or eid == edificio_inspeccionado_id)

	# En 3ª o 1ª persona restaurar siempre techos, entrepisos y paredes completas.
	if not _es_camara_isometrica:
		activar_corte = false

	var piso_eff := obtener_piso_efectivo(eid)
	visibilidad.aplicar_a_vivienda_procedural(viv, activar_corte, piso_eff, dir_cam)


func _direccion_hacia_camara(desde: Vector3) -> Vector3:
	if rural != null and "camara" in rural and rural.camara is Camera3D:
		var cam := rural.camara as Camera3D
		return (cam.global_position - desde).normalized()
	return Vector3(0.5, 0.7, 0.5).normalized()


func _ocultar_cascaron_exterior(edificio_id: int, ocultar: bool) -> void:
	if rural == null or not ("editor" in rural) or rural.editor == null:
		return
	if "modelos" in rural.editor and (rural.editor.modelos is Dictionary):
		var mods: Dictionary = rural.editor.modelos
		if mods.has(edificio_id):
			var n_v: Variant = mods[edificio_id]
			if n_v is Node3D and is_instance_valid(n_v):
				var nodo_m := n_v as Node3D
				nodo_m.visible = not ocultar
				_alternar_colisiones_recursivo(nodo_m, not ocultar)


static func _alternar_colisiones_recursivo(raiz: Node, habilitar: bool) -> void:
	if raiz is CollisionObject3D:
		var co := raiz as CollisionObject3D
		if not habilitar:
			if not co.has_meta("_capa_orig_03d"):
				co.set_meta("_capa_orig_03d", co.collision_layer)
			co.collision_layer = 0
		else:
			co.collision_layer = int(co.get_meta("_capa_orig_03d", 1))
	elif raiz is CollisionShape3D:
		(raiz as CollisionShape3D).disabled = not habilitar
	for ch: Node in raiz.get_children():
		_alternar_colisiones_recursivo(ch, habilitar)


func _buscar_obra_edificio(edificio_id: int) -> Dictionary:
	var ciudad: Variant = _obtener_ciudad()
	if ciudad == null or not ("objetos" in ciudad):
		return {}
	var objs: Dictionary = ciudad.objetos
	if objs.has(edificio_id):
		var o_d: Variant = objs[edificio_id]
		if o_d is Dictionary and str((o_d as Dictionary).get("clase", "")) == "obra":
			return o_d as Dictionary
	for o_v: Variant in objs.values():
		if o_v is Dictionary:
			var od := o_v as Dictionary
			if str(od.get("clase", "")) == "obra" and int(od.get("id", -1)) == edificio_id:
				return od
	return {}


func _obtener_ciudad() -> Variant:
	if rural != null and "editor" in rural and rural.editor != null and "ciudad" in rural.editor:
		return rural.editor.ciudad
	return null


func _conectar_senales_ciudad() -> void:
	var ciudad: Variant = _obtener_ciudad()
	_ciudad_vinculada = ciudad
	if ciudad != null and ciudad.has_signal("cambio"):
		var cb := Callable(self, "_al_cambiar_ciudad")
		if not ciudad.is_connected("cambio", cb):
			ciudad.connect("cambio", cb)


func _al_cambiar_ciudad(_obra: Variant = null, _alta: Variant = null) -> void:
	# Si un edificio activo fue demolido en el constructor B, liberar su interior limpiamente.
	var a_quitar: Array[int] = []
	for eid: int in activos:
		if _buscar_obra_edificio(eid).is_empty():
			a_quitar.append(eid)
	for eid_q: int in a_quitar:
		desactivar_edificio(eid_q)
		cache_distribuciones.erase(eid_q)
		estados_edificios.erase(eid_q)
	adaptador_personalizadas.sincronizar_desde_mundo()


func _al_modificar_estado_interior(edificio_id: int) -> void:
	if esta_interior_activo(edificio_id):
		var viv: Node3D = activos[edificio_id]
		estados_edificios[edificio_id] = viv.call("exportar_estado")


static func _contar_nodos(raiz: Node) -> int:
	var total := 1
	for ch: Node in raiz.get_children():
		if not ch.is_queued_for_deletion():
			total += _contar_nodos(ch)
	return total
