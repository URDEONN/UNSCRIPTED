extends RefCounted
class_name RegistroUrbanoArq
## Registro urbano y extractor de colisiones orientadas para viviendas personalizadas (02E.2-C).
##
## Integra cada vivienda con `ciudad.viviendas_personalizadas` y el sistema real de
## colisión vehicular (`conduccion.gd`) sin bloquear patios, porches abiertos ni cobertizos.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
## Prolongación inferior de las cajas de planta baja (zócalo macizo hasta el terreno).
const PROFUNDIDAD_ZOCALO := 12.0


## Extrae cajas orientadas en coordenadas globales XZ + Y base/alto:
##  - Paredes divididas por vanos (puertas abiertas y portones abiertos son transitables).
##  - Portones cerrados de garaje bloquean el paso.
##  - Pilares de porches/cobertizos bloquean solo su sección (el vano queda transitable).
##  - Plantas superiores conservan `base = y_piso(nivel)` para permitir paso inferior.
static func extraer_cajas_colision(doc: Dictionary) -> Array[Dictionary]:
	var cajas: Array[Dictionary] = []
	var cota_base := float(doc.get("parcela", {}).get("cota_base", 0.0))

	for pl: Dictionary in doc.get("plantas", []):
		var nivel := int(pl.get("nivel", 0))
		var y_base := cota_base + Datos.y_piso(doc, nivel)
		# En planta baja el muro descansa sobre zócalo/cimiento macizo hasta el terreno:
		# la caja se prolonga hacia abajo para que ningún vehículo pase bajo una casa
		# con cimiento elevado o construida en pendiente.
		var extension_inf := PROFUNDIDAD_ZOCALO if nivel == 0 else 0.0
		var aberturas: Array = pl.get("aberturas", [])
		for pared: Dictionary in pl.get("paredes", []):
			var pid := str(pared.get("id", ""))
			var a_l: Vector2 = pared["a"]
			var b_l: Vector2 = pared["b"]
			var largo := a_l.distance_to(b_l)
			if largo < 0.08:
				continue
			var grosor := maxf(0.10, float(pared.get("grosor", 0.18)))
			var alto := maxf(0.5, float(pared.get("altura", 2.7)))
			var abs_p: Array[Dictionary] = []
			for ab: Dictionary in aberturas:
				if str(ab.get("pared_id", "")) == pid:
					abs_p.append(ab)
			# Dividir pared en tramos sólidos alrededor de puertas/portones abiertos.
			var cortes: Array[Vector2] = []
			for ab: Dictionary in abs_p:
				var clase := str(ab.get("clase", ""))
				if clase != "puerta":
					continue
				var abierta := bool(ab.get("abierta", false))
				if not abierta:
					continue
				var w := maxf(0.4, float(ab.get("ancho", 0.9)))
				var t := clampf(float(ab.get("pos_t", 0.5)), 0.0, 1.0)
				var s_c := t * largo
				cortes.append(Vector2(maxf(0.0, s_c - w * 0.5), minf(largo, s_c + w * 0.5)))
			cortes.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x)
			var tramos: Array[Vector2] = []
			var cursor := 0.0
			for co: Vector2 in cortes:
				if co.x > cursor + 0.08:
					tramos.append(Vector2(cursor, co.x))
				cursor = maxf(cursor, co.y)
			if largo > cursor + 0.08:
				tramos.append(Vector2(cursor, largo))
			var dir_l := (b_l - a_l) / largo
			var mitad_grosor := maxf(grosor * 0.5, 0.19)
			for tr: Vector2 in tramos:
				var s0 := tr.x
				var s1 := tr.y
				# Cerrar esquinas sólidas sin invadir vanos abiertos.
				var ext0 := minf(grosor * 0.45, 0.10) if s0 <= 0.001 else 0.0
				var ext1 := minf(grosor * 0.45, 0.10) if s1 >= largo - 0.001 else 0.0
				var p0_l := a_l + dir_l * (s0 - ext0)
				var p1_l := a_l + dir_l * (s1 + ext1)
				var cen_w := Datos.local_a_mundo_2d(doc, (p0_l + p1_l) * 0.5)
				var p0_w := Datos.local_a_mundo_2d(doc, p0_l)
				var p1_w := Datos.local_a_mundo_2d(doc, p1_l)
				var eje_w := p0_w.direction_to(p1_w)
				var len_t := maxf(0.08, p0_w.distance_to(p1_w))
				cajas.append({
					"centro": cen_w,
					"eje": eje_w,
					"mitad": Vector2(len_t * 0.5, mitad_grosor),
					"base": y_base - extension_inf,
					"alto": alto + extension_inf,
					"tipo": "pared",
					"nivel": nivel,
				})

		# Núcleo anti-túnel para recintos cerrados en planta baja sin puertas abiertas.
		if nivel == 0:
			var paredes_con_vano_abierto: Dictionary = {}
			for ab_v: Dictionary in aberturas:
				if str(ab_v.get("clase", "")) == "puerta" and bool(ab_v.get("abierta", false)):
					paredes_con_vano_abierto[str(ab_v.get("pared_id", ""))] = true
			for hab: Dictionary in pl.get("habitaciones", []):
				if not Topo.es_habitacion_interior(hab):
					continue
				var tiene_vano_abierto := false
				for pid_h: Variant in hab.get("pared_ids", []):
					if paredes_con_vano_abierto.has(str(pid_h)):
						tiene_vano_abierto = true
						break
				if tiene_vano_abierto:
					continue
				var ph: PackedVector2Array = hab.get("poligono", PackedVector2Array())
				if ph.size() < 3:
					continue
				var box_h := Topo.aabb_poligono(ph)
				if box_h.size.x < 1.4 or box_h.size.y < 1.4:
					continue
				var ratio_h := Topo.area_poligono(ph) / maxf(0.01, box_h.size.x * box_h.size.y)
				if ratio_h < 0.92:
					continue
				var cen_h := Datos.local_a_mundo_2d(doc, box_h.get_center())
				var giro_doc := float(doc.get("parcela", {}).get("giro", 0.0))
				var alt_pl := maxf(2.2, float(pl.get("altura_muro", 2.7)))
				cajas.append({
					"centro": cen_h,
					"eje": Vector2.from_angle(giro_doc),
					"mitad": Vector2(maxf(0.35, box_h.size.x * 0.5 - 0.22), maxf(0.35, box_h.size.y * 0.5 - 0.22)),
					"base": y_base - PROFUNDIDAD_ZOCALO,
					"alto": alt_pl + PROFUNDIDAD_ZOCALO,
					"tipo": "nucleo_habitacion",
					"nivel": 0,
				})

	# Elementos y decoraciones exteriores (pilares transitables vs obstáculos sólidos).
	var giro_base := float(doc.get("parcela", {}).get("giro", 0.0))
	for el: Dictionary in doc.get("exterior", {}).get("elementos", []):
		var tipo_e := str(el.get("tipo", ""))
		if tipo_e in ["sendero", "entrada_vehicular", "estacionamiento"]:
			continue
		var c_l: Vector2 = el.get("centro", Vector2.ZERO)
		var rot := float(el.get("rotacion", 0.0))
		var w_e := maxf(0.32, float(el.get("ancho", 1.2)))
		var l_e := maxf(0.32, float(el.get("largo", 1.2)))
		var h_e := maxf(0.18, float(el.get("alto", 0.8)))
		var eje_el := Vector2.from_angle(giro_base + rot)

		if tipo_e == "terraza" and h_e <= 0.35:
			continue

		if tipo_e in ["porche", "cobertizo", "quincho"]:
			var hw := maxf(0.45, w_e * 0.5) - 0.14
			var hd := maxf(0.45, l_e * 0.5) - 0.14
			var alto_p := maxf(2.0, h_e)
			for loc_p: Vector2 in [
				Vector2(-hw, hd), Vector2(hw, hd),
				Vector2(-hw, -hd), Vector2(hw, -hd),
			]:
				var p_w := Datos.local_a_mundo_2d(doc, c_l + loc_p.rotated(rot))
				cajas.append({
					"centro": p_w,
					"eje": eje_el,
					"mitad": Vector2(0.15, 0.15),
					"base": cota_base - PROFUNDIDAD_ZOCALO,
					"alto": alto_p + PROFUNDIDAD_ZOCALO,
					"tipo": "pilar",
					"nivel": 0,
				})
			if tipo_e == "quincho":
				# Bloque trasero macizo de parrilla y mesón.
				var p_parr := Datos.local_a_mundo_2d(doc, c_l + Vector2(0.0, -hd + 0.28).rotated(rot))
				cajas.append({
					"centro": p_parr,
					"eje": eje_el,
					"mitad": Vector2(maxf(0.4, w_e * 0.44), 0.38),
					"base": cota_base - PROFUNDIDAD_ZOCALO,
					"alto": 2.2 + PROFUNDIDAD_ZOCALO,
					"tipo": "elemento_ext",
					"nivel": 0,
				})
		elif tipo_e == "tendedero":
			var hw_t := maxf(0.4, w_e * 0.5 - 0.12)
			for sx_t: float in [-hw_t, hw_t]:
				var pt_w := Datos.local_a_mundo_2d(doc, c_l + Vector2(sx_t, 0.0).rotated(rot))
				cajas.append({
					"centro": pt_w,
					"eje": eje_el,
					"mitad": Vector2(0.14, 0.14),
					"base": cota_base - PROFUNDIDAD_ZOCALO,
					"alto": maxf(1.8, h_e) + PROFUNDIDAD_ZOCALO,
					"tipo": "poste_ext",
					"nivel": 0,
				})
		elif tipo_e in ["arbol_nativo", "arbol_frutal"]:
			var pa_w := Datos.local_a_mundo_2d(doc, c_l)
			cajas.append({
				"centro": pa_w,
				"eje": eje_el,
				"mitad": Vector2(0.28, 0.28),
				"base": cota_base - PROFUNDIDAD_ZOCALO,
				"alto": maxf(2.4, h_e) + PROFUNDIDAD_ZOCALO,
				"tipo": "tronco_jardin",
				"nivel": 0,
			})
		else:
			# Jardinera, piscina, arbusto, maceta, banca, farol, buzón o terraza elevada.
			var pe_w := Datos.local_a_mundo_2d(doc, c_l)
			var alto_obs := maxf(0.85, h_e)
			cajas.append({
				"centro": pe_w,
				"eje": eje_el,
				"mitad": Vector2(maxf(0.22, w_e * 0.5), maxf(0.22, l_e * 0.5)),
				"base": cota_base - PROFUNDIDAD_ZOCALO,
				"alto": alto_obs + PROFUNDIDAD_ZOCALO,
				"tipo": "elemento_ext",
				"nivel": 0,
			})
	return cajas


## Construye el registro urbano completo y serializable para `ciudad.viviendas_personalizadas`.
static func construir_registro_urbano(doc: Dictionary) -> Dictionary:
	var par: Dictionary = doc.get("parcela", {})
	var doc_id := str(doc.get("id", "viv"))
	var ori: Vector3 = par.get("origen_mundo", Vector3.ZERO)
	var giro := float(par.get("giro", 0.0))
	var cota := float(par.get("cota_base", ori.y))

	var p0 := Datos.obtener_planta(doc, 0)
	var huella := PackedVector2Array()
	if not p0.is_empty():
		var hs := Topo.huella_real_planta(p0, false)
		if not hs.is_empty():
			for v: Vector2 in hs[0]:
				huella.append(Datos.local_a_mundo_2d(doc, v))
	if huella.is_empty():
		for vp: Vector2 in par.get("poligono", PackedVector2Array()):
			huella.append(Datos.local_a_mundo_2d(doc, vp))

	var habitaciones: Array[Dictionary] = []
	var puertas: Array[Dictionary] = []
	var ventanas: Array[Dictionary] = []
	var tiene_garaje := false
	for pl: Dictionary in doc.get("plantas", []):
		var niv := int(pl.get("nivel", 0))
		for h: Dictionary in pl.get("habitaciones", []):
			if str(h.get("categoria", "")) == "garaje":
				tiene_garaje = true
			habitaciones.append({
				"id": str(h.get("id", "")),
				"nombre": str(h.get("nombre", "")),
				"categoria": str(h.get("categoria", "otro")),
				"nivel": niv,
				"area": float(h.get("area", 0.0)),
				"centro": Datos.local_a_mundo_2d(doc, h.get("centroide", Vector2.ZERO)),
			})
		for ab: Dictionary in pl.get("aberturas", []):
			var info_p := Datos.buscar_pared(doc, str(ab.get("pared_id", "")))
			var pos_w := Vector3(ori.x, cota + Datos.y_piso(doc, niv), ori.z)
			if not info_p.is_empty():
				var m: Dictionary = info_p["pared"]
				var pl_ab := (m["a"] as Vector2).lerp(m["b"], float(ab.get("pos_t", 0.5)))
				pos_w = Datos.local_a_mundo_3d(doc, Vector3(pl_ab.x, Datos.y_piso(doc, niv) + float(ab.get("antepecho", 0.0)), pl_ab.y))
			var rec := {
				"id": str(ab.get("id", "")),
				"subtipo": str(ab.get("subtipo", "")),
				"nivel": niv,
				"posicion": pos_w,
				"abierta": bool(ab.get("abierta", false)),
			}
			if str(ab.get("clase", "")) == "puerta":
				if str(ab.get("subtipo", "")) == "garaje":
					tiene_garaje = true
				puertas.append(rec)
			else:
				ventanas.append(rec)

	var acc_p_l: Vector2 = par.get("acceso_principal", Vector2.ZERO)
	var acc_v_l: Vector2 = par.get("acceso_vehicular", Vector2.ZERO)
	return {
		"id": doc_id,
		"nombre": str(doc.get("nombre", "Vivienda personalizada")),
		"parcela_mundo_id": int(par.get("parcela_mundo_id", -1)),
		"posicion": Vector3(ori.x, cota, ori.z),
		"giro": giro,
		"cota": cota,
		"huella": huella,
		"plantas": doc.get("plantas", []).size(),
		"habitaciones": habitaciones,
		"puertas": puertas,
		"ventanas": ventanas,
		"acceso_peatonal": Datos.local_a_mundo_2d(doc, acc_p_l),
		"acceso_vehicular": Datos.local_a_mundo_2d(doc, acc_v_l),
		"tiene_garaje": tiene_garaje,
		"estado": "finalizada",
		"modo_nivelacion": str(par.get("modo_nivelacion", "cimientos")),
		"radier_activo": bool(par.get("radier_activo", false)),
		"terreno_op_ids": (par.get("terreno_op_ids", []) as Array).duplicate(),
		"cajas_colision": extraer_cajas_colision(doc),
		"doc_json": Datos.a_json_dict(doc),
	}


static func sincronizar_en_ciudad(ciudad: RefCounted, doc: Dictionary) -> Dictionary:
	var reg := construir_registro_urbano(doc)
	if ciudad != null and ciudad.has_method("registrar_vivienda_personalizada"):
		ciudad.call("registrar_vivienda_personalizada", reg)
	return reg


static func eliminar_de_ciudad(ciudad: RefCounted, doc_id: String) -> void:
	if ciudad != null and ciudad.has_method("quitar_vivienda_personalizada"):
		ciudad.call("quitar_vivienda_personalizada", doc_id)
