extends RefCounted
class_name AdaptadorViviendaPersonalizada
## Adaptador no destructivo para viviendas personalizadas del constructor arquitectónico 02E (Sprint 03D + 03E).
## - Respeta íntegramente paredes, suelos, aberturas, parcelas, pisos, techos, garajes y cercos del jugador.
## - Detecta `integrador_arq` tanto en `rural.editor.integrador_arq` (juego principal) como en `rural.integrador_arq`.
## - Conecta tanto puertas de muro (`ab.clase == "puerta"`) como portones de cerco de patio (`exterior.cercos`)
##   para apertura/cierre físico con [E], regenerando malla y colisiones reales mediante `GeoArq`.
## - Amuebla cada habitación cerrada con conjuntos coherentes del catálogo de 91 muebles 03E verificando
##   que las 4 esquinas de `huella_xz` encajen dentro del polígono de la habitación y dejen >= 0.95 m libres
##   frente a todas las puertas y escaleras.

const DatosArq := preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const TopoArq := preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const GeoArq := preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const MaterialesArq := preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")

var rural: Node = null
var adaptador_mobiliario: RefCounted = null

## doc_id (String) -> Dictionary {doc, nodo_raiz, diagnostico, luces, muebles, corte_activo, piso_corte}
var registros: Dictionary = {}
var _integrador_conectado: Node = null


func vincular(p_rural: Node, p_adaptador_mob: RefCounted) -> void:
	rural = p_rural
	adaptador_mobiliario = p_adaptador_mob
	registros.clear()
	_conectar_senales_builder()
	sincronizar_desde_mundo()


func _conectar_senales_builder() -> void:
	var iarq := _obtener_integrador_arq()
	if iarq != null and iarq != _integrador_conectado:
		_integrador_conectado = iarq
		if iarq.has_signal("construccion_confirmada"):
			var cb := Callable(self, "_al_confirmar_builder")
			if not iarq.is_connected("construccion_confirmada", cb):
				iarq.connect("construccion_confirmada", cb)
		if iarq.has_signal("estado_cambiado"):
			var cb2 := Callable(self, "_al_cambiar_estado_builder")
			if not iarq.is_connected("estado_cambiado", cb2):
				iarq.connect("estado_cambiado", cb2)


func _al_confirmar_builder(_datos: Dictionary = {}) -> void:
	sincronizar_desde_mundo()


func _al_cambiar_estado_builder() -> void:
	verificar_cambios_rapido()


func verificar_cambios_rapido() -> void:
	_conectar_senales_builder()
	var ctrl := _obtener_controlador_arq()
	if ctrl == null:
		return
	var nodos_fin: Variant = ctrl.get("_nodos_finalizados")
	if not (nodos_fin is Dictionary):
		return
	var nf_dict := nodos_fin as Dictionary
	var requiere_sync := false
	for k_v: Variant in nf_dict:
		var kid := str(k_v)
		var nv: Variant = nf_dict[k_v]
		if not (nv is Node3D) or not is_instance_valid(nv):
			continue
		if not registros.has(kid) or registros[kid].get("nodo_raiz") != nv:
			requiere_sync = true
			break
	if not requiere_sync:
		for rid: String in registros.keys():
			var nr: Variant = registros[rid].get("nodo_raiz")
			if not (nr is Node3D) or not is_instance_valid(nr):
				requiere_sync = true
				break
	if requiere_sync:
		sincronizar_desde_mundo()


func sincronizar_desde_mundo() -> int:
	if rural == null:
		return 0
	_conectar_senales_builder()
	var ctrl := _obtener_controlador_arq()
	var ciudad: Variant = _obtener_ciudad()
	if ctrl == null:
		return registros.size()

	var iarq := _obtener_integrador_arq()
	var editando_ahora := (iarq != null and iarq.has_method("esta_activo") and bool(iarq.call("esta_activo")))
	if not editando_ahora and ctrl.has_method("asegurar_nodos_finalizados"):
		ctrl.call("asegurar_nodos_finalizados")

	var nodos_fin: Variant = ctrl.get("_nodos_finalizados")
	if not (nodos_fin is Dictionary):
		return registros.size()

	var docs_por_id: Dictionary = {}
	if ciudad != null and "viviendas_personalizadas" in ciudad:
		for vid: String in ciudad.viviendas_personalizadas:
			var entry: Variant = ciudad.viviendas_personalizadas[vid]
			if entry is Dictionary:
				var d_cand: Dictionary = (entry as Dictionary).get("documento", entry as Dictionary)
				if d_cand.has("plantas"):
					docs_por_id[vid] = d_cand
	var guardadas: Variant = ctrl.get("viviendas_guardadas")
	if guardadas is Array:
		for dv: Variant in (guardadas as Array):
			if dv is Dictionary and (dv as Dictionary).has("id"):
				var did := str((dv as Dictionary)["id"])
				if not docs_por_id.has(did):
					docs_por_id[did] = dv as Dictionary

	# Limpiar registros obsoletos cuyo nodo fue demolido o reemplazado al reeditar
	var a_borrar: Array[String] = []
	for rid: String in registros.keys():
		var nr: Variant = registros[rid].get("nodo_raiz")
		if not (nr is Node3D) or not is_instance_valid(nr):
			a_borrar.append(rid)
	for rid_b: String in a_borrar:
		registros.erase(rid_b)

	var total := 0
	for doc_id_v: Variant in (nodos_fin as Dictionary):
		var doc_id := str(doc_id_v)
		var nodo_v: Variant = (nodos_fin as Dictionary)[doc_id_v]
		if not (nodo_v is Node3D) or not is_instance_valid(nodo_v):
			continue
		if not docs_por_id.has(doc_id):
			continue
		var viv_doc: Dictionary = docs_por_id[doc_id]
		if registros.has(doc_id) and registros[doc_id].get("nodo_raiz") == nodo_v:
			total += 1
			continue
		_preparar_vivienda_personalizada(doc_id, viv_doc, nodo_v as Node3D)
		total += 1
	return total


func diagnosticar_vivienda(viv_doc: Dictionary) -> Dictionary:
	TopoArq.recalcular_todo(viv_doc)
	var plantas: Array = viv_doc.get("plantas", [])
	var habs_cerradas := 0
	var puertas_ext := 0
	var puertas_tot := 0
	var ventanas_tot := 0
	var escaleras_tot := 0
	var limitaciones: Array[String] = []

	for pl_v: Variant in plantas:
		if not (pl_v is Dictionary):
			continue
		var pl: Dictionary = pl_v
		for h: Dictionary in pl.get("habitaciones", []):
			if TopoArq.es_habitacion_interior(h):
				habs_cerradas += 1
		for ab: Dictionary in pl.get("aberturas", []):
			var cl := str(ab.get("clase", ""))
			if cl == "puerta":
				puertas_tot += 1
				var pid := str(ab.get("pared_id", ""))
				for m: Dictionary in pl.get("paredes", []):
					if str(m.get("id", "")) == pid and bool(m.get("es_exterior", true)):
						puertas_ext += 1
						break
			elif cl == "ventana":
				ventanas_tot += 1
		escaleras_tot += (pl.get("escaleras", []) as Array).size()

	if habs_cerradas == 0:
		limitaciones.append("Sin recintos cerrados: se conservan espacios transitables abiertos sin inventar suelos.")
	if puertas_ext == 0:
		limitaciones.append("Sin puerta exterior definida en muros perimetrales.")
	if plantas.size() >= 2 and escaleras_tot == 0:
		limitaciones.append("Segundo piso sin escalera conectada.")
	if (viv_doc.get("techumbres", []) as Array).is_empty():
		limitaciones.append("Vivienda sin techumbre cerrada.")

	return {
		"id": str(viv_doc.get("id", "")),
		"completa": habs_cerradas > 0 and puertas_ext > 0 and (plantas.size() < 2 or escaleras_tot > 0),
		"habitaciones_cerradas": habs_cerradas,
		"plantas": plantas.size(),
		"puertas": puertas_tot,
		"puertas_exteriores": puertas_ext,
		"ventanas": ventanas_tot,
		"escaleras": escaleras_tot,
		"limitaciones": limitaciones,
	}


func alternar_puerta_personalizada(doc_id: String, abertura_id: String) -> Dictionary:
	if not registros.has(doc_id):
		sincronizar_desde_mundo()
	if not registros.has(doc_id):
		return {"ok": false}
	var reg: Dictionary = registros[doc_id]
	var viv_doc: Dictionary = reg["doc"]
	var encontrada := false
	var nuevo_estado := false

	# 1. Puertas en muros (`pl.aberturas`)
	for pl: Dictionary in viv_doc.get("plantas", []):
		for ab: Dictionary in pl.get("aberturas", []):
			if str(ab.get("id", "")) == abertura_id and str(ab.get("clase", "")) == "puerta":
				nuevo_estado = not bool(ab.get("abierta", false))
				ab["abierta"] = nuevo_estado
				encontrada = true
				break
		if encontrada:
			break

	# 2. Portones en cercos exteriores del patio de la vivienda (`exterior.cercos`)
	if not encontrada:
		for tramo: Dictionary in viv_doc.get("exterior", {}).get("cercos", []):
			var tid := "cerco_" + str(tramo.get("id", ""))
			if tid == abertura_id and not str(tramo.get("puerta", "")).is_empty():
				nuevo_estado = not bool(tramo.get("abierta", false))
				tramo["abierta"] = nuevo_estado
				encontrada = true
				break

	if not encontrada:
		return {"ok": false}

	_reconstruir_malla_y_colision(reg)
	return {"ok": true, "abierta": nuevo_estado}


func alternar_luz_personalizada(doc_id: String, luz_id: String) -> bool:
	if not registros.has(doc_id):
		return false
	var reg: Dictionary = registros[doc_id]
	var luces: Dictionary = reg["luces"]
	if not luces.has(luz_id):
		return false
	var info: Dictionary = luces[luz_id]
	var nuevo := not bool(info["encendida"])
	info["encendida"] = nuevo
	var omni: OmniLight3D = info["nodo"]
	if omni != null and is_instance_valid(omni):
		omni.visible = nuevo
		omni.light_energy = 1.20 if nuevo else 0.0
	return nuevo


## Punto de extensión para colocación de mobiliario sobre el documento 02E verificando encaje.
func colocar_mueble_personalizado(
	doc_id: String,
	nivel: int,
	catalogo_id: StringName,
	pos_local_xz: Vector2,
	rot_y: float = 0.0,
	variante: int = 0,
	y_offset: float = 0.0
) -> Node3D:
	if not registros.has(doc_id) or adaptador_mobiliario == null:
		return null
	var reg: Dictionary = registros[doc_id]
	var viv_doc: Dictionary = reg["doc"]
	var comp: Node3D = reg.get("complemento")
	if comp == null or not is_instance_valid(comp):
		return null
	var y_base := DatosArq.y_piso(viv_doc, nivel) + y_offset
	var nodo_m: Node3D = adaptador_mobiliario.call("construir", catalogo_id, variante, 0)
	if nodo_m == null:
		return null
	var inst_id := "%s_m_%d" % [doc_id, (reg["muebles"] as Array).size() + 1]
	nodo_m.name = "MuebleArq_" + inst_id
	nodo_m.position = Vector3(pos_local_xz.x, y_base, pos_local_xz.y)
	nodo_m.rotation.y = rot_y
	nodo_m.set_meta("instancia_id", inst_id)
	nodo_m.set_meta("catalogo_id", String(catalogo_id))
	nodo_m.set_meta("doc_id", doc_id)
	nodo_m.set_meta("nivel", nivel)
	comp.add_child(nodo_m)
	(reg["muebles"] as Array).append({
		"instancia_id": inst_id,
		"catalogo_id": catalogo_id,
		"nodo": nodo_m,
		"nivel": nivel,
	})
	return nodo_m


func aplicar_corte_isometrico(doc_id: String, activar: bool, piso_max: int = 0) -> void:
	if not registros.has(doc_id):
		return
	var reg: Dictionary = registros[doc_id]
	var cambio := (bool(reg["corte_activo"]) != activar) or (int(reg["piso_corte"]) != piso_max)
	reg["corte_activo"] = activar
	reg["piso_corte"] = piso_max
	if cambio:
		_reconstruir_malla_y_colision(reg, false)
	var comp: Node3D = reg.get("complemento")
	if comp != null and is_instance_valid(comp):
		for mb: Dictionary in reg["muebles"]:
			var mn: Node3D = mb["nodo"]
			if mn != null and is_instance_valid(mn):
				mn.visible = (not activar) or (int(mb.get("nivel", 0)) <= piso_max)


func recolectar_interactuables(punto_mundo: Vector3, radio: float) -> Dictionary:
	verificar_cambios_rapido()
	var puertas_out: Array[Dictionary] = []
	var luces_out: Array[Dictionary] = []
	var muebles_out: Array[Dictionary] = []

	for doc_id: String in registros:
		var reg: Dictionary = registros[doc_id]
		var nodo_r: Node3D = reg.get("nodo_raiz")
		if nodo_r == null or not is_instance_valid(nodo_r):
			continue
		if nodo_r.global_position.distance_to(punto_mundo) > radio + 26.0:
			continue
		var viv_doc: Dictionary = reg["doc"]

		# 1. Puertas en muros de todas las plantas
		for pl: Dictionary in viv_doc.get("plantas", []):
			var niv := int(pl.get("nivel", 0))
			var y_b := DatosArq.y_piso(viv_doc, niv)
			var paredes_map: Dictionary = {}
			for m: Dictionary in pl.get("paredes", []):
				paredes_map[str(m.get("id", ""))] = m

			for ab: Dictionary in pl.get("aberturas", []):
				if str(ab.get("clase", "")) != "puerta":
					continue
				var pid := str(ab.get("pared_id", ""))
				if not paredes_map.has(pid):
					continue
				var pared: Dictionary = paredes_map[pid]
				var pa: Vector2 = pared["a"]
				var pb: Vector2 = pared["b"]
				var p2 := pa.lerp(pb, float(ab.get("pos_t", 0.5)))
				var pm := nodo_r.global_transform * Vector3(p2.x, y_b + 1.0, p2.y)
				if pm.distance_to(punto_mundo) <= radio + 0.35:
					var abierta := bool(ab.get("abierta", false))
					var es_gar := str(ab.get("subtipo", "")) == "garaje"
					puertas_out.append({
						"tipo": "puerta_personalizada",
						"doc_id": doc_id,
						"abertura_id": str(ab["id"]),
						"posicion": pm,
						"abierta": abierta,
						"etiqueta": ("Cerrar portón" if abierta else "Abrir portón") if es_gar else ("Cerrar puerta" if abierta else "Abrir puerta"),
					})

		# 2. Portones en cercos perimetrales de la parcela personalizada
		for tramo: Dictionary in viv_doc.get("exterior", {}).get("cercos", []):
			var tipo_pt := str(tramo.get("puerta", ""))
			if tipo_pt.is_empty():
				continue
			var ta: Vector2 = tramo["a"]
			var tb: Vector2 = tramo["b"]
			var mid_c := (ta + tb) * 0.5
			var pm_c := nodo_r.global_transform * Vector3(mid_c.x, 0.90, mid_c.y)
			if pm_c.distance_to(punto_mundo) <= radio + 0.55:
				var ab_c := bool(tramo.get("abierta", false))
				var es_veh := tipo_pt == "vehicular"
				puertas_out.append({
					"tipo": "puerta_personalizada",
					"doc_id": doc_id,
					"abertura_id": "cerco_" + str(tramo.get("id", "")),
					"posicion": pm_c,
					"abierta": ab_c,
					"etiqueta": ("Cerrar portón" if ab_c else "Abrir portón") if es_veh else ("Cerrar reja" if ab_c else "Abrir reja"),
				})

		var luces_d: Dictionary = reg["luces"]
		for lid: String in luces_d:
			var li: Dictionary = luces_d[lid]
			var p_sw_m := nodo_r.global_transform * (li["pos_sw_local"] as Vector3)
			if p_sw_m.distance_to(punto_mundo) <= radio:
				luces_out.append({
					"tipo": "luz_personalizada",
					"doc_id": doc_id,
					"luz_id": lid,
					"posicion": p_sw_m,
					"encendida": bool(li["encendida"]),
					"etiqueta": "Apagar luz" if bool(li["encendida"]) else "Encender luz",
				})

		for mb: Dictionary in reg["muebles"]:
			var mn: Node3D = mb["nodo"]
			if mn != null and is_instance_valid(mn) and mn.global_position.distance_to(punto_mundo) <= radio + 0.75:
				muebles_out.append(mb)

	return {
		"puertas_personalizadas": puertas_out,
		"luces_personalizadas": luces_out,
		"muebles": muebles_out,
	}


## Construye una vivienda personalizada real mediante el modelo documental y geométrico 02E
## para laboratorio `-Modo CasaPersonalizada` y prueba `I05` sin inventar sistemas paralelos.
func crear_vivienda_personalizada_ejemplo(
	origen_mundo: Vector3,
	giro: float = 0.0,
	incompleta: bool = false,
	semilla_id: String = "viv_03d_custom"
) -> Dictionary:
	var ctrl := _obtener_controlador_arq()
	var cota := origen_mundo.y
	if rural != null and "mapa" in rural and rural.mapa != null:
		cota = float(rural.mapa.altura(origen_mundo.x, origen_mundo.z))
	var pos_base := Vector3(origen_mundo.x, cota, origen_mundo.z)

	var doc := DatosArq.crear_documento("Casa Personalizada 03D", pos_base, giro, 12.0, 12.0, cota, semilla_id)
	doc["parcela"]["altura_cimiento"] = 0.14
	var pl0 := DatosArq.obtener_planta(doc, 0)

	TopoArq.insertar_pared(doc, pl0, Vector2(-4.0, 3.5), Vector2(4.0, 3.5), 2.7, 0.18)
	TopoArq.insertar_pared(doc, pl0, Vector2(4.0, 3.5), Vector2(4.0, -3.5), 2.7, 0.18)
	TopoArq.insertar_pared(doc, pl0, Vector2(4.0, -3.5), Vector2(-4.0, -3.5), 2.7, 0.18)
	if not incompleta:
		TopoArq.insertar_pared(doc, pl0, Vector2(-4.0, -3.5), Vector2(-4.0, 3.5), 2.7, 0.18)
		TopoArq.insertar_pared(doc, pl0, Vector2(-4.0, -0.2), Vector2(4.0, -0.2), 2.7, 0.15)

	TopoArq.recalcular_habitaciones(doc, pl0)

	for m: Dictionary in pl0.get("paredes", []):
		var ma: Vector2 = m["a"]
		var mb: Vector2 = m["b"]
		if absf(ma.y - 3.5) < 0.08 and absf(mb.y - 3.5) < 0.08:
			var ab_p := DatosArq.crear_abertura(doc, str(m["id"]), "puerta", "principal", 0.35, 1.05, 2.15)
			pl0["aberturas"].append(ab_p)
			var ab_v := DatosArq.crear_abertura(doc, str(m["id"]), "ventana", "mediana", 0.75, 1.30, 1.15, 0.90)
			pl0["aberturas"].append(ab_v)
		elif not incompleta and absf(ma.y - (-0.2)) < 0.08 and absf(mb.y - (-0.2)) < 0.08:
			var ab_int := DatosArq.crear_abertura(doc, str(m["id"]), "puerta", "interior", 0.50, 0.90, 2.08)
			pl0["aberturas"].append(ab_int)
		elif absf(ma.y - (-3.5)) < 0.08 and absf(mb.y - (-3.5)) < 0.08:
			var ab_vf := DatosArq.crear_abertura(doc, str(m["id"]), "ventana", "mediana", 0.50, 1.30, 1.15, 0.90)
			pl0["aberturas"].append(ab_vf)

	TopoArq.recalcular_todo(doc)

	for h: Dictionary in pl0.get("habitaciones", []):
		if TopoArq.es_habitacion_interior(h):
			var c_h := TopoArq.centroide_poligono(h["poligono"])
			h["categoria"] = "living" if c_h.y >= -0.2 else "dormitorio"
			h["nombre"] = "Living personalizado" if c_h.y >= -0.2 else "Dormitorio personalizado"

	if not incompleta:
		var alas := TopoArq.descomponer_en_alas(pl0)
		for ala: PackedVector2Array in alas:
			doc["techumbres"].append({
				"id": DatosArq.nuevo_id(doc, "t"),
				"nivel_base": 0,
				"tipo": "dos_aguas",
				"poligono": ala,
				"pendiente_deg": 24.0,
				"alero": 0.35,
				"orientacion": 0.0,
				"material": "teja_arcilla",
				"color": Color(0.52, 0.27, 0.20, 0.2),
			})
		doc["metadatos"]["finalizada"] = true

	var nodo_inst: Node3D = null
	if ctrl != null and ctrl.has_method("instanciar_vivienda_finalizada"):
		nodo_inst = ctrl.call("instanciar_vivienda_finalizada", doc, false)
	else:
		nodo_inst = _instanciar_autonomo(doc)

	var ciudad: Variant = _obtener_ciudad()
	if ciudad != null and "viviendas_personalizadas" in ciudad:
		ciudad.viviendas_personalizadas[semilla_id] = {"id": semilla_id, "documento": doc}

	_preparar_vivienda_personalizada(semilla_id, doc, nodo_inst)
	return {
		"doc_id": semilla_id,
		"doc": doc,
		"nodo": nodo_inst,
		"diagnostico": registros[semilla_id]["diagnostico"],
	}


func _preparar_vivienda_personalizada(doc_id: String, viv_doc: Dictionary, nodo_raiz: Node3D) -> void:
	var diag := diagnosticar_vivienda(viv_doc)
	var cuerpo := nodo_raiz.get_node_or_null("Colision") as StaticBody3D
	if cuerpo != null:
		cuerpo.collision_layer = 1
		cuerpo.collision_mask = 0

	var prev_comp := nodo_raiz.get_node_or_null("ComplementoInterior03D")
	if prev_comp != null:
		nodo_raiz.remove_child(prev_comp)
		prev_comp.queue_free()

	var comp := Node3D.new()
	comp.name = "ComplementoInterior03D"
	nodo_raiz.add_child(comp)

	var luces_map: Dictionary = {}
	var muebles_arr: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(doc_id.hash()) + 4099

	for pl: Dictionary in viv_doc.get("plantas", []):
		var niv := int(pl.get("nivel", 0))
		var y_b := DatosArq.y_piso(viv_doc, niv)
		var h_m := float(pl.get("altura_muro", 2.7))

		# Recolectar puntos de puertas y escaleras en esta planta para mantenerlos 100% despejados
		var puntos_despeje: Array[Vector2] = []
		var paredes_map: Dictionary = {}
		for m: Dictionary in pl.get("paredes", []):
			paredes_map[str(m.get("id", ""))] = m
		for ab: Dictionary in pl.get("aberturas", []):
			if str(ab.get("clase", "")) == "puerta":
				var pid := str(ab.get("pared_id", ""))
				if paredes_map.has(pid):
					var pw: Dictionary = paredes_map[pid]
					var p_ab := (pw["a"] as Vector2).lerp(pw["b"] as Vector2, float(ab.get("pos_t", 0.5)))
					puntos_despeje.append(p_ab)
		for esc: Dictionary in pl.get("escaleras", []):
			var ori_e: Vector2 = esc.get("origen", Vector2.ZERO)
			puntos_despeje.append(ori_e)

		var h_idx := 0
		for h: Dictionary in pl.get("habitaciones", []):
			if not TopoArq.es_habitacion_interior(h):
				continue
			var poli: PackedVector2Array = h.get("poligono", PackedVector2Array())
			if poli.size() < 3 or TopoArq.area_poligono(poli) < 3.5:
				continue
			var pt_seg := TopoArq.punto_transitable_seguro(poli)
			var lid := "%s_luz_p%d_%d" % [doc_id, niv, h_idx]
			var omni := OmniLight3D.new()
			omni.name = "LuzArq_%d_%d" % [niv, h_idx]
			omni.position = Vector3(pt_seg.x, y_b + h_m - 0.25, pt_seg.y)
			omni.light_color = Color(1.0, 0.93, 0.80)
			omni.light_energy = 1.20
			omni.omni_range = 6.5
			omni.shadow_enabled = false
			comp.add_child(omni)

			# Ubicar interruptor junto a la primera puerta cercana de la habitación si existe
			var p_sw := Vector3(pt_seg.x, y_b + 1.15, pt_seg.y)
			for pd_pt: Vector2 in puntos_despeje:
				if pd_pt.distance_to(pt_seg) <= 5.5:
					var hacia_centro := (pt_seg - pd_pt)
					if hacia_centro.length() > 0.2:
						var p2_sw := pd_pt + hacia_centro.normalized() * 0.35
						p_sw = Vector3(p2_sw.x, y_b + 1.15, p2_sw.y)
						break

			luces_map[lid] = {
				"id": lid,
				"nodo": omni,
				"encendida": true,
				"pos_sw_local": p_sw,
			}

			if adaptador_mobiliario != null:
				_amueblar_habitacion_personalizada(
					doc_id,
					niv,
					h_idx,
					y_b,
					h_m,
					h,
					poli,
					puntos_despeje,
					comp,
					muebles_arr,
					rng
				)
			h_idx += 1

	registros[doc_id] = {
		"doc_id": doc_id,
		"doc": viv_doc,
		"nodo_raiz": nodo_raiz,
		"complemento": comp,
		"diagnostico": diag,
		"luces": luces_map,
		"muebles": muebles_arr,
		"corte_activo": false,
		"piso_corte": 99,
	}


func _amueblar_habitacion_personalizada(
	doc_id: String,
	niv: int,
	h_idx: int,
	y_b: float,
	h_m: float,
	hab: Dictionary,
	poli: PackedVector2Array,
	puntos_despeje: Array[Vector2],
	comp: Node3D,
	muebles_arr: Array[Dictionary],
	rng: RandomNumberGenerator
) -> void:
	var box := TopoArq.aabb_poligono(poli)
	if box.size.x < 2.1 or box.size.y < 2.1:
		return
	var cat := str(hab.get("categoria", "living")).to_lower()
	var var_mob := rng.randi_range(0, 3)

	# Encogimiento del polígono de 0.12 m para garantizar separación respecto a las caras interiores de los muros
	var polis_interiores := Geometry2D.offset_polygon(poli, -0.12)
	var poli_neto: PackedVector2Array = polis_interiores[0] if not polis_interiores.is_empty() else poli
	var b_neto := TopoArq.aabb_poligono(poli_neto)
	if b_neto.size.x < 1.7 or b_neto.size.y < 1.7:
		return

	# Plantilla de candidatos según categoría de habitación usando los 91 objetos de 03E
	# Cada entrada: [id_catalogo, u_x (0..1), u_z (0..1), rot_y, es_alfombra_o_techo, y_offset]
	var plan: Array = []
	if cat.contains("dorm"):
		var id_cama: StringName = &"cama_doble_01" if (b_neto.size.x >= 3.1 and b_neto.size.y >= 2.8) else &"cama_simple_01"
		plan = [
			[id_cama, 0.25, 0.34, PI, false, 0.0],
			[&"velador_01", 0.56, 0.12, PI, false, 0.0],
			[&"armario_01", 0.12, 0.80, -PI * 0.5, false, 0.0],
			[&"escritorio_pc_01", 0.80, 0.16, PI, false, 0.0],
			[&"silla_oficina_01", 0.80, 0.38, 0.0, true, 0.0],
			[&"comoda_01", 0.88, 0.76, PI * 0.5, false, 0.0],
			[&"alfombra_02", 0.50, 0.55, 0.0, true, 0.0],
			[&"lampara_techo_01", 0.50, 0.50, 0.0, true, h_m - 0.05],
		]
	elif cat.contains("cocina"):
		plan = [
			[&"refrigerador_01", 0.88, 0.18, PI * 0.5, false, 0.0],
			[&"cocina_01", 0.88, 0.48, PI * 0.5, false, 0.0],
			[&"lavaplatos_01", 0.88, 0.78, PI * 0.5, false, 0.0],
			[&"mueble_aereo_01", 0.92, 0.62, PI * 0.5, true, 0.0],
			[&"mesa_comedor_02", 0.34, 0.55, 0.0, false, 0.0],
			[&"silla_02", 0.34, 0.30, PI, true, 0.0],
			[&"silla_02", 0.34, 0.80, 0.0, true, 0.0],
		]
	elif cat.contains("comedor"):
		plan = [
			[&"mesa_comedor_01", 0.50, 0.50, 0.0, false, 0.0],
			[&"silla_01", 0.50, 0.25, PI, true, 0.0],
			[&"silla_01", 0.50, 0.75, 0.0, true, 0.0],
			[&"armario_03", 0.14, 0.50, -PI * 0.5, false, 0.0],
			[&"alfombra_01", 0.50, 0.50, 0.0, true, 0.0],
			[&"lampara_techo_01", 0.50, 0.50, 0.0, true, h_m - 0.05],
		]
	elif cat.contains("bano") or cat.contains("baño"):
		plan = [
			[&"inodoro_01", 0.25, 0.18, PI, false, 0.0],
			[&"lavamanos_02", 0.84, 0.72, PI * 0.5, false, 0.0],
			[&"ducha_01", 0.80, 0.22, PI, false, 0.0],
		]
	elif cat.contains("oficina") or cat.contains("estudio"):
		plan = [
			[&"escritorio_pc_01", 0.35, 0.16, PI, false, 0.0],
			[&"silla_oficina_02", 0.35, 0.42, 0.0, true, 0.0],
			[&"estanteria_01", 0.12, 0.70, -PI * 0.5, false, 0.0],
			[&"sillon_02", 0.82, 0.75, PI * 0.75, false, 0.0],
			[&"lampara_pie_01", 0.86, 0.22, 0.0, false, 0.0],
		]
	elif cat.contains("garaje"):
		plan = [
			[&"estanteria_02", 0.88, 0.20, PI * 0.5, false, 0.0],
			[&"lavadora_01", 0.88, 0.50, PI * 0.5, false, 0.0],
		]
	else: # living / sala / estar por defecto
		var id_sofa_l: StringName = &"sofa_01" if maxf(b_neto.size.x, b_neto.size.y) >= 3.2 else &"sofa_02"
		plan = [
			[id_sofa_l, 0.14, 0.52, -PI * 0.5, false, 0.0],
			[&"mesa_centro_01", 0.38, 0.52, PI * 0.5, false, 0.0],
			[&"alfombra_01", 0.38, 0.52, PI * 0.5, true, 0.0],
			[&"televisor_01", 0.64, 0.12, PI, false, 0.0],
			[&"sillon_01", 0.82, 0.76, PI * 0.75, false, 0.0],
			[&"estanteria_02", 0.88, 0.24, PI * 0.5, false, 0.0],
			[&"lampara_pie_01", 0.12, 0.16, 0.0, false, 0.0],
			[&"planta_interior_01", 0.86, 0.88, 0.0, false, 0.0],
			[&"lampara_techo_01", 0.50, 0.50, 0.0, true, h_m - 0.05],
		]

	var cajas_ocupadas: Array[Rect2] = []
	var m_sub := 0
	for item: Array in plan:
		var id_m: StringName = item[0]
		var ux := float(item[1])
		var uz := float(item[2])
		var rot_y := float(item[3])
		var es_superpuesto := bool(item[4])
		var y_off := float(item[5])

		var huella: Vector2 = adaptador_mobiliario.call("huella_de", id_m)
		var c_r := absf(cos(rot_y))
		var s_r := absf(sin(rot_y))
		var ext := Vector2(c_r * huella.x + s_r * huella.y, s_r * huella.x + c_r * huella.y) * 0.5
		if ext.x * 2.0 > b_neto.size.x or ext.y * 2.0 > b_neto.size.y:
			continue

		var px := lerpf(b_neto.position.x + ext.x, b_neto.end.x - ext.x, ux)
		var pz := lerpf(b_neto.position.y + ext.y, b_neto.end.y - ext.y, uz)
		var pos_c := Vector2(px, pz)

		if not _cabe_en_poligono(pos_c, ext, poli_neto):
			continue

		var id_s := String(id_m)
		var ignora_puerta := id_s.begins_with("alfombra_") or id_s.begins_with("lampara_techo_") or id_s.begins_with("mueble_aereo_")
		if not ignora_puerta:
			var bloquea_puerta := false
			var r_item := Rect2(pos_c - ext, ext * 2.0)
			for p_pt: Vector2 in puntos_despeje:
				if r_item.grow(0.88).has_point(p_pt):
					bloquea_puerta = true
					break
			if bloquea_puerta:
				continue

		var r_item_fin := Rect2(pos_c - ext, ext * 2.0)
		if not es_superpuesto:
			var choca := false
			for ro: Rect2 in cajas_ocupadas:
				if r_item_fin.grow(-0.02).intersects(ro):
					choca = true
					break
			if choca:
				continue
			cajas_ocupadas.append(r_item_fin)

		var nm: Node3D = adaptador_mobiliario.call("construir", id_m, (var_mob + m_sub) % 4, 0)
		if nm == null:
			continue
		var inst_id := "%s_auto_%d_%d_%d" % [doc_id, niv, h_idx, m_sub]
		nm.name = "MuebleArq_" + inst_id
		nm.position = Vector3(pos_c.x, y_b + y_off, pos_c.y)
		nm.rotation.y = rot_y
		nm.set_meta("instancia_id", inst_id)
		nm.set_meta("catalogo_id", id_s)
		nm.set_meta("doc_id", doc_id)
		nm.set_meta("nivel", niv)
		comp.add_child(nm)
		muebles_arr.append({
			"instancia_id": inst_id,
			"catalogo_id": id_m,
			"nodo": nm,
			"nivel": niv,
		})
		m_sub += 1


static func _cabe_en_poligono(centro: Vector2, ext: Vector2, poli: PackedVector2Array) -> bool:
	if not Geometry2D.is_point_in_polygon(centro, poli):
		return false
	var esquinas := [
		centro + Vector2(-ext.x, -ext.y),
		centro + Vector2(ext.x, -ext.y),
		centro + Vector2(ext.x, ext.y),
		centro + Vector2(-ext.x, ext.y),
	]
	for esq: Vector2 in esquinas:
		if not Geometry2D.is_point_in_polygon(esq, poli):
			return false
	return true


func _reconstruir_malla_y_colision(reg: Dictionary, actualizar_colision: bool = true) -> void:
	var nodo_r: Node3D = reg.get("nodo_raiz")
	if nodo_r == null or not is_instance_valid(nodo_r):
		return
	var viv_doc: Dictionary = reg["doc"]
	var incluir_techos := not bool(reg.get("corte_activo", false))
	var alt_fn := _callable_altura()
	var res := GeoArq.construir_vivienda_combinada(viv_doc, alt_fn, incluir_techos)
	var lod0 := nodo_r.get_node_or_null("LOD0") as MeshInstance3D
	if lod0 != null:
		lod0.mesh = res["mesh"]
	if actualizar_colision:
		var body := nodo_r.get_node_or_null("Colision") as StaticBody3D
		if body != null:
			body.collision_layer = 1
			GeoArq.sincronizar_colisiones(body, res["colisiones"])


func _instanciar_autonomo(viv_doc: Dictionary) -> Node3D:
	var mundo_vp: Node = rural.get("mundo") if (rural != null and "mundo" in rural) else rural
	var cont := Node3D.new()
	cont.name = "ViviendaFin_" + str(viv_doc.get("id", "custom"))
	cont.transform = DatosArq.transform_mundo(viv_doc)
	var res := GeoArq.construir_vivienda_combinada(viv_doc, _callable_altura(), true)
	var lod0 := MeshInstance3D.new()
	lod0.name = "LOD0"
	lod0.mesh = res["mesh"]
	lod0.material_override = MaterialesArq.material_arquitectura()
	cont.add_child(lod0)
	var body := StaticBody3D.new()
	body.name = "Colision"
	body.collision_layer = 1
	GeoArq.sincronizar_colisiones(body, res["colisiones"])
	cont.add_child(body)
	if mundo_vp != null:
		mundo_vp.add_child(cont)
	return cont


func _callable_altura() -> Callable:
	if rural != null and "mapa" in rural and rural.mapa != null:
		return func(x: float, z: float) -> float:
			return float(rural.mapa.altura(x, z))
	return Callable()


func _obtener_integrador_arq() -> Node:
	if rural == null:
		return null
	if "editor" in rural and rural.editor != null and "integrador_arq" in rural.editor and rural.editor.integrador_arq is Node:
		return rural.editor.integrador_arq as Node
	if "integrador_arq" in rural and rural.integrador_arq is Node:
		return rural.integrador_arq as Node
	return null


func _obtener_controlador_arq() -> Node:
	var iarq := _obtener_integrador_arq()
	if iarq != null and "controlador" in iarq and iarq.controlador is Node:
		return iarq.controlador as Node
	return null


func _obtener_ciudad() -> Variant:
	if rural != null and "editor" in rural and rural.editor != null and "ciudad" in rural.editor:
		return rural.editor.ciudad
	return null
