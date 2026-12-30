extends RefCounted
class_name RegistroUrbanoArq
## Registro urbano y extractor de colisiones orientadas para viviendas personalizadas (02E.2-C).
##
## Integra cada vivienda con `ciudad.viviendas_personalizadas` y el sistema real de
## colisión vehicular (`conduccion.gd`) sin bloquear patios, porches abiertos ni cobertizos.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Cercos = preload("res://world/urbanismo/arquitectura_editor/cercos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
## Extrae cajas orientadas en coordenadas globales XZ + Y base/alto:
##  - Paredes divididas por vanos (puertas abiertas y portones abiertos son transitables).
##  - Portones cerrados de garaje bloquean el paso.
##  - Pilares de porches/cobertizos bloquean solo su sección (el vano queda transitable).
##  - Plantas superiores conservan `base = y_piso(nivel)` para permitir paso inferior.
static func extraer_cajas_colision(doc: Dictionary, altura_fn := Callable()) -> Array[Dictionary]:
	var cajas: Array[Dictionary] = []
	var cota_base := float(doc.get("parcela", {}).get("cota_base", 0.0))

	for pl: Dictionary in doc.get("plantas", []):
		var nivel := int(pl.get("nivel", 0))
		var y_base := cota_base + Datos.y_piso(doc, nivel)
		# Sólo la huella de habitaciones interiores recibe cimentación en la malla.
		var cimentadas := {}
		if nivel == 0:
			for hab: Dictionary in pl.get("habitaciones", []):
				if Topo.es_habitacion_interior(hab):
					for id: String in hab.get("pared_ids", []):
						cimentadas[id] = true
		var espesor := maxf(0.12, float(doc["parcela"].get("altura_cimiento", 0.35)))
		# La plataforma visual baja hasta 65 cm por debajo del vértice más bajo.
		if nivel == 0 and not cimentadas.is_empty() and altura_fn.is_valid():
			for huella: PackedVector2Array in Topo.huella_real_planta(pl, false):
				for local: Vector2 in huella:
					var mundo := Datos.local_a_mundo_2d(doc, local)
					espesor = maxf(espesor, cota_base - float(altura_fn.call(mundo.x, mundo.y)) + 0.65)
		var aberturas: Array = pl.get("aberturas", [])
		for pared: Dictionary in pl.get("paredes", []):
			var pid := str(pared.get("id", ""))
			var extension_inf := espesor if cimentadas.has(pid) else 0.0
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
			var dir_l := (b_l - a_l) / largo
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
				var corte := Vector2(maxf(0.0, s_c - w * 0.5), minf(largo, s_c + w * 0.5))
				cortes.append(corte)
				var altura_libre := float(ab.get("alto", 2.1))
				if alto > altura_libre:
					var centro := a_l + dir_l * (corte.x + corte.y) * 0.5
					cajas.append({
						"centro": Datos.local_a_mundo_2d(doc, centro),
						"eje": dir_l.rotated(float(doc["parcela"]["giro"])),
						"mitad": Vector2((corte.y - corte.x) * 0.5, grosor * 0.5),
						"base": y_base + altura_libre, "alto": alto - altura_libre,
						"tipo": "dintel", "nivel": nivel,
					})
			cortes.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x)
			var tramos: Array[Vector2] = []
			var cursor := 0.0
			for co: Vector2 in cortes:
				if co.x > cursor + 0.08:
					tramos.append(Vector2(cursor, co.x))
				cursor = maxf(cursor, co.y)
			if largo > cursor + 0.08:
				tramos.append(Vector2(cursor, largo))
			var mitad_grosor := grosor * 0.5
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
		var centro_ext := Datos.local_a_mundo_2d(doc, c_l)
		var suelo_ext := float(altura_fn.call(centro_ext.x, centro_ext.y)) if altura_fn.is_valid() else cota_base - 0.32

		if tipo_e == "terraza" and h_e <= 0.35:
			continue

		if tipo_e in ["porche", "cobertizo", "quincho"]:
			var hw := w_e * (0.44 if tipo_e == "quincho" else 0.45)
			var hd := l_e * (0.42 if tipo_e == "quincho" else 0.45)
			var alto_p := maxf(2.0, h_e)
			for loc_p: Vector2 in [
				Vector2(-hw, hd), Vector2(hw, hd),
				Vector2(-hw, -hd), Vector2(hw, -hd),
			]:
				var p_w := Datos.local_a_mundo_2d(doc, c_l + loc_p.rotated(rot))
				cajas.append({
					"centro": p_w,
					"eje": eje_el,
					"mitad": Vector2(0.12, 0.12),
					"base": suelo_ext,
					"alto": alto_p,
					"tipo": "pilar",
					"nivel": 0,
				})
			if tipo_e == "quincho":
				# Bloque trasero macizo de parrilla y mesón.
				var p_parr := Datos.local_a_mundo_2d(doc, c_l + Vector2(0.0, -0.24 * l_e).rotated(rot))
				cajas.append({
					"centro": p_parr,
					"eje": eje_el,
					"mitad": Vector2(w_e * 0.42, 0.39),
					"base": suelo_ext,
					"alto": 1.9,
					"tipo": "elemento_ext",
					"nivel": 0,
				})
		elif tipo_e == "tendedero":
			var hw_t := maxf(0.5, w_e * 0.46)
			for sx_t: float in [-hw_t, hw_t]:
				var pt_w := Datos.local_a_mundo_2d(doc, c_l + Vector2(sx_t, 0.0).rotated(rot))
				cajas.append({
					"centro": pt_w,
					"eje": eje_el,
					"mitad": Vector2(0.14, 0.14),
					"base": suelo_ext,
					"alto": maxf(1.8, h_e),
					"tipo": "poste_ext",
					"nivel": 0,
				})
		elif tipo_e in ["arbol_nativo", "arbol_frutal"]:
			cajas.append({
				"centro": centro_ext,
				"eje": eje_el,
				"mitad": Vector2(0.28, 0.28),
				"base": suelo_ext,
				"alto": maxf(2.4, h_e),
				"tipo": "tronco_jardin",
				"nivel": 0,
			})
		else:
			# Jardinera, piscina, arbusto, maceta, banca, farol, buzón o terraza elevada.
			var alto_obs := maxf(0.85, h_e)
			cajas.append({
				"centro": centro_ext,
				"eje": eje_el,
				"mitad": Vector2(maxf(0.22, w_e * 0.5), maxf(0.22, l_e * 0.5)),
				"base": suelo_ext,
				"alto": alto_obs,
				"tipo": "elemento_ext",
				"nivel": 0,
			})
	# Mismo despiece modular que la malla. Medir ambos extremos de cada panel
	# evita proyectar la altura del poste más alto a lo largo del cerco completo.
	for tramo: Dictionary in doc.get("exterior", {}).get("cercos", []):
		if not Cercos.Cierres.es_estilo(int(tramo.estilo)) or (tramo.a as Vector2).distance_to(tramo.b) < 0.1:
			continue
		for pieza: Dictionary in Cercos.planificar(tramo):
			if pieza.tipo not in ["modulo", "abertura"]:
				continue
			var pa := Datos.local_a_mundo_2d(doc, Vector2(pieza.a.x, pieza.a.z))
			var pb := Datos.local_a_mundo_2d(doc, Vector2(pieza.b.x, pieza.b.z))
			var ya := float(altura_fn.call(pa.x, pa.y)) if altura_fn.is_valid() else cota_base
			var yb := float(altura_fn.call(pb.x, pb.y)) if altura_fn.is_valid() else cota_base
			cajas.append({
				"centro": (pa + pb) * 0.5, "eje": pa.direction_to(pb),
				"mitad": Vector2(pa.distance_to(pb) * 0.5, 0.07),
				"base": minf(ya, yb), "alto": absf(ya - yb) + float(tramo.altura),
				"tipo": "cerco", "nivel": 0,
			})
	return cajas


## Construye el registro urbano completo y serializable para `ciudad.viviendas_personalizadas`.
static func construir_registro_urbano(doc: Dictionary, altura_fn := Callable()) -> Dictionary:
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
		"cajas_colision": extraer_cajas_colision(doc, altura_fn),
		"doc_json": Datos.a_json_dict(doc),
	}


static func sincronizar_en_ciudad(ciudad: RefCounted, doc: Dictionary) -> Dictionary:
	var altura_fn := Callable()
	if ciudad != null and "mapa" in ciudad and ciudad.mapa != null:
		altura_fn = Callable(ciudad.mapa, "altura")
	var reg := construir_registro_urbano(doc, altura_fn)
	if ciudad != null and ciudad.has_method("registrar_vivienda_personalizada"):
		ciudad.call("registrar_vivienda_personalizada", reg)
	return reg


static func eliminar_de_ciudad(ciudad: RefCounted, doc_id: String) -> void:
	if ciudad != null and ciudad.has_method("quitar_vivienda_personalizada"):
		ciudad.call("quitar_vivienda_personalizada", doc_id)
