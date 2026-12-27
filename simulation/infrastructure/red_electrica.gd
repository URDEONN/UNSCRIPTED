extends RefCounted
## Módulo lógico puro de red eléctrica de distribución urbana (U18).
## Sin dependencias de nodos 3D, render, UI ni VFX.
## Contrato 5 de docs/CONTRATOS_URBANISMO_V2.md.

const DIST_MAX_CABLE := 48.0
const DIST_MIN_CABLE := 3.0
const DIST_AUTO_CABLE := 42.0
const ALTURA_LIBRE_MIN := 4.6
const RADIO_SUBESTACION := 140.0
const RADIO_POSTE := 36.0

const ALTURA_ANCLAJE := {
	"subestacion": 6.2,
	"poste_electrico": 7.22,
	"farol": 5.05,
}

const VARIANTES_BASE := {
	"subestacion": {"altura_anclaje": 6.2, "anclajes_locales": [Vector3(-0.72, 0.0, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.72, 0.0, 0.0)], "radio_servicio": 140.0, "trifasico": true},
	"poste_electrico": {"altura_anclaje": 7.22, "anclajes_locales": [Vector3(-0.72, 0.0, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.72, 0.0, 0.0)], "radio_servicio": 36.0, "trifasico": true},
	"farol": {"altura_anclaje": 5.05, "anclajes_locales": [Vector3(0.0, 0.0, 0.0)], "radio_servicio": 0.0, "trifasico": false},
}

var modo_transicion := "legacy_activo" # "legacy_activo" | "estricto"
var nodos: Dictionary = {} # id(int) -> {id, tipo, p: Vector2, altura_anclaje, giro, via, radio_servicio, edificio_id, mob_id, variante, anclajes_locales, meta}
var cables: Dictionary = {} # id(int) -> {id, a_id, b_id, auto: bool}
var energizados: Dictionary = {} # id(int) -> bool
var pares_bloqueados: Dictionary = {} # "min:max" -> true (desconexiones manuales que no deben autoreconectarse)
var revision := 0
var _sig_nodo := 1
var _sig_cable := 1

static func _clave_par(a_id: int, b_id: int) -> String:
	return "%d:%d" % [mini(a_id, b_id), maxi(a_id, b_id)]

static func configuracion_variante(tipo: String, variante := "estandar") -> Dictionary:
	var base: Dictionary = (VARIANTES_BASE.get(tipo, VARIANTES_BASE["farol"]) as Dictionary).duplicate(true)
	base["variante"] = variante if not variante.is_empty() else "estandar"
	return base

func limpiar() -> void:
	nodos.clear()
	cables.clear()
	energizados.clear()
	pares_bloqueados.clear()
	modo_transicion = "legacy_activo"
	_sig_nodo = 1
	_sig_cable = 1
	revision += 1

func registrar_nodo(tipo: String, p: Vector2, altura_anclaje := -1.0, via := -1, edificio_id := -1, mob_id := -1, id_fijo := -1, giro := 0.0, variante := "estandar", anclajes_locales: Array = [], meta: Dictionary = {}) -> Dictionary:
	if tipo not in ["subestacion", "poste_electrico", "farol"] or not p.is_finite():
		return {}
	var nid := id_fijo if id_fijo > 0 else _sig_nodo
	if id_fijo >= _sig_nodo:
		_sig_nodo = id_fijo + 1
	elif id_fijo <= 0:
		_sig_nodo += 1
	var cfg := configuracion_variante(tipo, variante)
	var alt := altura_anclaje if altura_anclaje > 0.0 else float(cfg.get("altura_anclaje", ALTURA_ANCLAJE.get(tipo, 5.05)))
	var rad := float(meta.get("radio_servicio", cfg.get("radio_servicio", 0.0)))
	var anclajes: Array = anclajes_locales.duplicate(true) if not anclajes_locales.is_empty() else (cfg.get("anclajes_locales", [Vector3.ZERO]) as Array).duplicate(true)
	var n := {
		"id": nid,
		"tipo": tipo,
		"p": p,
		"altura_anclaje": alt,
		"giro": giro,
		"via": via,
		"radio_servicio": rad,
		"edificio_id": edificio_id,
		"mob_id": mob_id,
		"variante": str(cfg.variante),
		"anclajes_locales": anclajes,
		"meta": meta.duplicate(true),
	}
	nodos[nid] = n
	if tipo == "subestacion" and modo_transicion == "legacy_activo":
		modo_transicion = "estricto"
	recalcular_energia()
	revision += 1
	return n

func puntos_anclaje_mundo(nodo_id: int, altura_fn: Callable = Callable()) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not nodos.has(nodo_id):
		return out
	var n: Dictionary = nodos[nodo_id]
	var p2: Vector2 = n.p
	var h_base := float(n.altura_anclaje) + (float(altura_fn.call(p2)) if altura_fn.is_valid() else 0.0)
	var g_n := float(n.get("giro", 0.0))
	var anclajes: Array = n.get("anclajes_locales", [])
	if anclajes.is_empty():
		var cfg := configuracion_variante(str(n.tipo), str(n.get("variante", "estandar")))
		anclajes = cfg.get("anclajes_locales", [Vector3.ZERO])
	for al_v: Variant in anclajes:
		var lv := al_v as Vector3 if al_v is Vector3 else Vector3.ZERO
		var rot2 := Vector2(lv.x, lv.z).rotated(g_n)
		out.append(Vector3(p2.x + rot2.x, h_base + lv.y, p2.y + rot2.y))
	return out

func buscar_cable_cerca(p: Vector2, radio := 2.6) -> int:
	var best_id := -1
	var best_d := radio
	for cid_v: Variant in cables:
		var cid := int(cid_v)
		var cb: Dictionary = cables[cid]
		var na: Dictionary = nodos.get(int(cb.a_id), {})
		var nb: Dictionary = nodos.get(int(cb.b_id), {})
		if na.is_empty() or nb.is_empty():
			continue
		var q := Geometry2D.get_closest_point_to_segment(p, na.p as Vector2, nb.p as Vector2)
		var d := p.distance_to(q)
		if d < best_d:
			best_d = d
			best_id = cid
	return best_id

func quitar_nodo(id: int) -> bool:
	if not nodos.erase(id):
		return false
	var borrar_c: Array[int] = []
	for cid_v: Variant in cables:
		var cid := int(cid_v)
		var cb: Dictionary = cables[cid]
		if int(cb.a_id) == id or int(cb.b_id) == id:
			borrar_c.append(cid)
	for cid: int in borrar_c:
		cables.erase(cid)
	var pb_rm: Array[String] = []
	var pref_a := "%d:" % id
	var suf_b := ":%d" % id
	for kp: Variant in pares_bloqueados:
		var ks := str(kp)
		if ks.begins_with(pref_a) or ks.ends_with(suf_b):
			pb_rm.append(ks)
	for kp_r: String in pb_rm:
		pares_bloqueados.erase(kp_r)
	energizados.erase(id)
	recalcular_energia()
	revision += 1
	return true

func _existe_cable(a_id: int, b_id: int) -> bool:
	for cb: Dictionary in cables.values():
		var ca := int(cb.a_id)
		var cb_id := int(cb.b_id)
		if (ca == a_id and cb_id == b_id) or (ca == b_id and cb_id == a_id):
			return true
	return false

static func _seg_intersecta_obb(a: Vector2, b: Vector2, centro: Vector2, tam: Vector2, giro: float, margen := 0.25) -> bool:
	var a_l := (a - centro).rotated(-giro)
	var b_l := (b - centro).rotated(-giro)
	var hw := tam.x * 0.5 + margen
	var hd := tam.y * 0.5 + margen
	# Recorte Liang-Barsky de segmento en rectángulo [-hw, hw] x [-hd, hd].
	var d := b_l - a_l
	var t0 := 0.0
	var t1 := 1.0
	var checks := [
		[-d.x, a_l.x + hw],
		[d.x, hw - a_l.x],
		[-d.y, a_l.y + hd],
		[d.y, hd - a_l.y],
	]
	for ch: Array in checks:
		var pp := float(ch[0])
		var qq := float(ch[1])
		if absf(pp) < 0.00001:
			if qq < 0.0:
				return false
		else:
			var r := qq / pp
			if pp < 0.0:
				if r > t1:
					return false
				if r > t0:
					t0 = r
			else:
				if r < t0:
					return false
				if r < t1:
					t1 = r
	return t0 <= t1

func validar_cable(a_id: int, b_id: int, obstaculos: Array = [], altura_fn: Callable = Callable()) -> String:
	if not nodos.has(a_id) or not nodos.has(b_id):
		return "Extremo inexistente"
	if a_id == b_id:
		return "No se puede conectar un nodo consigo mismo"
	if _existe_cable(a_id, b_id):
		return "Conexión duplicada"
	var na: Dictionary = nodos[a_id]
	var nb: Dictionary = nodos[b_id]
	var pa: Vector2 = na.p
	var pb: Vector2 = nb.p
	var dist := pa.distance_to(pb)
	if dist < DIST_MIN_CABLE:
		return "Postes demasiado cercanos (< %.1f m)" % DIST_MIN_CABLE
	if dist > DIST_MAX_CABLE:
		return "Distancia excesiva (> %.1f m)" % DIST_MAX_CABLE
	# Altura libre mínima considerando flecha parabólica aproximada.
	var sag := clampf(dist * 0.032, 0.25, 1.45)
	var ha := float(na.altura_anclaje)
	var hb := float(nb.altura_anclaje)
	var h_suelo_a := float(altura_fn.call(pa)) if altura_fn.is_valid() else 0.0
	var h_suelo_b := float(altura_fn.call(pb)) if altura_fn.is_valid() else 0.0
	var h_suelo_mid := float(altura_fn.call((pa + pb) * 0.5)) if altura_fn.is_valid() else 0.0
	var y_mid := (ha + h_suelo_a + hb + h_suelo_b) * 0.5 - sag
	if y_mid - h_suelo_mid < ALTURA_LIBRE_MIN:
		return "Altura libre insuficiente sobre el terreno (%.1f m)" % (y_mid - h_suelo_mid)
	# Comprobar colisión horizontal contra edificios sólidos (nunca omitir casas de 1 piso)
	# y contra los 3 conductores paralelos del tendido trifásico (±0.72 m).
	var id_ed_a := int(na.get("edificio_id", -1))
	var id_ed_b := int(nb.get("edificio_id", -1))
	var dir_ab := (pb - pa).normalized()
	var perp_ab := Vector2(-dir_ab.y, dir_ab.x)
	var es_trif := (str(na.tipo) != "farol" and str(nb.tipo) != "farol")
	var offsets_c: Array = [-0.72, 0.0, 0.72] if es_trif else [0.0]
	for obs: Dictionary in obstaculos:
		var obs_id := int(obs.get("id", -999))
		if obs_id >= 0 and (obs_id == id_ed_a or obs_id == id_ed_b):
			continue
		var es_edificio := bool(obs.get("es_edificio", true))
		var obs_alt := float(obs.get("alto", 6.0))
		if not es_edificio and obs_alt < minf(ha, hb) - 0.8:
			continue
		var tam_o: Vector2 = obs.get("tam", Vector2(2.0, 2.0))
		var p_o: Vector2 = obs.get("p", Vector2.ZERO)
		var g_o := float(obs.get("giro", 0.0))
		var margen_o := 0.85 if es_edificio else 0.30
		for off_c: float in offsets_c:
			var shift := perp_ab * off_c
			if _seg_intersecta_obb(pa + shift, pb + shift, p_o, tam_o, g_o, margen_o):
				return "Cable obstruido por %s" % str(obs.get("nombre", "edificio/árbol"))
	return ""

func conectar(a_id: int, b_id: int, es_auto := false, obstaculos: Array = [], altura_fn: Callable = Callable()) -> Dictionary:
	var k_par := _clave_par(a_id, b_id)
	if es_auto and pares_bloqueados.has(k_par):
		return {"error": "Conexión desconectada manualmente"}
	var err := validar_cable(a_id, b_id, obstaculos, altura_fn)
	if not err.is_empty():
		return {"error": err}
	if not es_auto:
		pares_bloqueados.erase(k_par)
	var cid := _sig_cable
	_sig_cable += 1
	var cb := {"id": cid, "a_id": a_id, "b_id": b_id, "auto": es_auto}
	cables[cid] = cb
	recalcular_energia()
	revision += 1
	return cb

func desconectar(cable_id: int, manual := true) -> bool:
	if not cables.has(cable_id):
		return false
	var cb: Dictionary = cables[cable_id]
	if manual:
		pares_bloqueados[_clave_par(int(cb.a_id), int(cb.b_id))] = true
	cables.erase(cable_id)
	recalcular_energia()
	revision += 1
	return true

func _contar_enlaces_postes(nodo_id: int) -> int:
	var n := 0
	for cb: Dictionary in cables.values():
		var ca := int(cb.a_id)
		var cb_id := int(cb.b_id)
		var otro := -1
		if ca == nodo_id: otro = cb_id
		elif cb_id == nodo_id: otro = ca
		if otro >= 0 and nodos.has(otro) and str(nodos[otro].tipo) in ["poste_electrico", "subestacion"]:
			n += 1
	return n

func _contar_enlaces_totales(nodo_id: int) -> int:
	var n := 0
	for cb: Dictionary in cables.values():
		if int(cb.a_id) == nodo_id or int(cb.b_id) == nodo_id:
			n += 1
	return n

func autoconectar_nodo(nodo_id: int, obstaculos: Array = [], max_enlaces := 2, altura_fn: Callable = Callable()) -> Array[int]:
	var creados: Array[int] = []
	if not nodos.has(nodo_id):
		return creados
	var n_orig: Dictionary = nodos[nodo_id]
	var p_orig: Vector2 = n_orig.p
	var es_farol := str(n_orig.tipo) == "farol"
	var limite_troncal := 1 if es_farol else mini(2, max_enlaces)
	if es_farol:
		if _contar_enlaces_totales(nodo_id) >= 1:
			return creados
	else:
		if _contar_enlaces_postes(nodo_id) >= limite_troncal:
			return creados
	var cands: Array[Dictionary] = []
	for oid_v: Variant in nodos:
		var oid := int(oid_v)
		if oid == nodo_id:
			continue
		var n_dst: Dictionary = nodos[oid]
		var dst_farol := str(n_dst.tipo) == "farol"
		if es_farol and dst_farol:
			continue
		if not es_farol and not dst_farol:
			var lim_dst := 1 if str(n_dst.tipo) == "subestacion" else 2
			if _contar_enlaces_postes(oid) >= lim_dst:
				continue
		var d := p_orig.distance_to(n_dst.p as Vector2)
		if d > DIST_AUTO_CABLE or d < DIST_MIN_CABLE:
			continue
		if pares_bloqueados.has(_clave_par(nodo_id, oid)):
			continue
		if not validar_cable(nodo_id, oid, obstaculos, altura_fn).is_empty():
			continue
		cands.append({"id": oid, "d": d, "pref": 0 if (not dst_farol) else 1})
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.pref) != int(b.pref):
			return int(a.pref) < int(b.pref)
		return float(a.d) < float(b.d))
	for c_it: Dictionary in cands:
		var dst_id := int(c_it.id)
		var dst_t := str(nodos[dst_id].tipo)
		if es_farol:
			if _contar_enlaces_totales(nodo_id) >= 1:
				break
		elif dst_t in ["poste_electrico", "subestacion"]:
			if _contar_enlaces_postes(nodo_id) >= limite_troncal:
				continue
			var lim_dst := 1 if dst_t == "subestacion" else 2
			if _contar_enlaces_postes(dst_id) >= lim_dst:
				continue
		else:
			if _contar_enlaces_totales(dst_id) >= 1:
				continue
		var res := conectar(nodo_id, dst_id, true, obstaculos, altura_fn)
		if not res.has("error"):
			creados.append(int(res.id))
	return creados

func recalcular_energia() -> void:
	energizados.clear()
	var fuentes: Array[int] = []
	for nid_v: Variant in nodos:
		var nid := int(nid_v)
		if str(nodos[nid].tipo) == "subestacion":
			fuentes.append(nid)
	if fuentes.is_empty() and modo_transicion == "legacy_activo":
		for nid_v: Variant in nodos:
			energizados[int(nid_v)] = true
		return
	var ady: Dictionary = {}
	for nid_v: Variant in nodos:
		ady[int(nid_v)] = []
	for cb: Dictionary in cables.values():
		var ca := int(cb.a_id)
		var cb_id := int(cb.b_id)
		if ady.has(ca) and ady.has(cb_id):
			ady[ca].append(cb_id)
			ady[cb_id].append(ca)
	var cola: Array[int] = []
	for fid: int in fuentes:
		energizados[fid] = true
		cola.append(fid)
	while not cola.is_empty():
		var cur: int = cola.pop_front()
		for vec_v: Variant in ady.get(cur, []):
			var vec := int(vec_v)
			if not energizados.get(vec, false):
				energizados[vec] = true
				cola.append(vec)
	for nid_v: Variant in nodos:
		var nid := int(nid_v)
		if not energizados.has(nid):
			energizados[nid] = false

func nodo_energizado(id: int) -> bool:
	return bool(energizados.get(id, modo_transicion == "legacy_activo"))

func punto_energizado(p: Vector2) -> bool:
	var hay_sub := false
	for n: Dictionary in nodos.values():
		if str(n.tipo) == "subestacion":
			hay_sub = true
			break
	if not hay_sub and modo_transicion == "legacy_activo":
		return true
	for nid_v: Variant in nodos:
		var nid := int(nid_v)
		if not energizados.get(nid, false):
			continue
		var n: Dictionary = nodos[nid]
		var rad := float(n.get("radio_servicio", 0.0))
		if rad > 0.0 and p.distance_to(n.p as Vector2) <= rad:
			return true
	return false

func sincronizar_desde_ciudad(objetos: Dictionary, mobiliario: Dictionary, subestaciones_extra: Array = [], obstaculos: Array = [], altura_fn: Callable = Callable()) -> void:
	var vivos_mob: Dictionary = {}
	var vivos_edif: Dictionary = {}
	var sub_extra_ids: Dictionary = {}
	var nuevos: Array[int] = []
	# Detectar nodos existentes por mob_id / edificio_id.
	var por_mob: Dictionary = {}
	var por_edif: Dictionary = {}
	for nid_v: Variant in nodos:
		var n: Dictionary = nodos[int(nid_v)]
		if int(n.get("mob_id", -1)) >= 0:
			por_mob[int(n.mob_id)] = int(nid_v)
		elif int(n.get("edificio_id", -1)) >= 0:
			por_edif[int(n.edificio_id)] = int(nid_v)
	# Subestaciones reales P11 en ciudad.objetos.
	var hay_sub := false
	for o: Dictionary in objetos.values():
		if str(o.get("clase", "")) == "obra" and str(o.get("tipo", "")) == "P11":
			var oid := int(o.id)
			vivos_edif[oid] = true
			hay_sub = true
			var anclaje_p := (o.p as Vector2) + Vector2(0.0, 1.8).rotated(float(o.get("giro", 0.0)))
			if por_edif.has(oid):
				var nid := int(por_edif[oid])
				nodos[nid].p = anclaje_p
				nodos[nid].giro = float(o.get("giro", 0.0))
			else:
				var nn := registrar_nodo("subestacion", anclaje_p, 6.2, int(o.get("via", -1)), oid, -1, -1, float(o.get("giro", 0.0)))
				if not nn.is_empty():
					nuevos.append(int(nn.id))
	# Subestaciones adaptador local (mientras Codex integra P11 en ciudad.gd).
	for se: Dictionary in subestaciones_extra:
		var sid := int(se.get("id", -1))
		if sid <= 0:
			continue
		sub_extra_ids[sid] = true
		vivos_edif[sid] = true
		hay_sub = true
		var anclaje_se := (se.p as Vector2) + Vector2(0.0, 1.8).rotated(float(se.get("giro", 0.0)))
		if por_edif.has(sid):
			var nid_s := int(por_edif[sid])
			nodos[nid_s].p = anclaje_se
			nodos[nid_s].giro = float(se.get("giro", 0.0))
		else:
			var nns := registrar_nodo("subestacion", anclaje_se, 6.2, int(se.get("via", -1)), sid, -1, -1, float(se.get("giro", 0.0)))
			if not nns.is_empty():
				nuevos.append(int(nns.id))
	# Mobiliario eléctrico (poste_electrico y farol).
	for m: Dictionary in mobiliario.values():
		var t := str(m.get("tipo", ""))
		if t not in ["poste_electrico", "farol"]:
			continue
		var mid := int(m.id)
		vivos_mob[mid] = true
		var mp: Vector2 = m.p
		var mg := float(m.get("giro", 0.0))
		if por_mob.has(mid):
			var nid_m := int(por_mob[mid])
			nodos[nid_m].p = mp
			nodos[nid_m].giro = mg
			if m.has("altura_anclaje") and float(m.get("altura_anclaje", -1.0)) > 0.0:
				nodos[nid_m]["altura_anclaje"] = float(m.get("altura_anclaje"))
			if m.has("variante"):
				nodos[nid_m]["variante"] = str(m.get("variante", "estandar"))
			if m.has("anclajes_locales") and m.get("anclajes_locales") is Array:
				nodos[nid_m]["anclajes_locales"] = (m.get("anclajes_locales") as Array).duplicate(true)
			if m.has("modelo_d3"):
				nodos[nid_m]["meta"]["modelo_d3"] = str(m.get("modelo_d3"))
		else:
			var var_m := str(m.get("variante", "estandar"))
			var anc_m: Array = m.get("anclajes_locales", []) if m.get("anclajes_locales") is Array else []
			var meta_m: Dictionary = (m.get("meta_electrica", {}) as Dictionary).duplicate(true) if m.get("meta_electrica") is Dictionary else {}
			if m.has("modelo_d3"):
				meta_m["modelo_d3"] = str(m.get("modelo_d3"))
			var alt_m := float(m.get("altura_anclaje", -1.0))
			var nm := registrar_nodo(t, mp, alt_m, int(m.get("via", -1)), -1, mid, -1, mg, var_m, anc_m, meta_m)
			if not nm.is_empty():
				nuevos.append(int(nm.id))
	# Retirar nodos y cables asociados de objetos eliminados.
	var a_quitar: Array[int] = []
	for nid_v: Variant in nodos:
		var nid := int(nid_v)
		var n: Dictionary = nodos[nid]
		var mid := int(n.get("mob_id", -1))
		var eid := int(n.get("edificio_id", -1))
		if mid >= 0 and not vivos_mob.has(mid):
			a_quitar.append(nid)
		elif eid >= 0 and not vivos_edif.has(eid):
			a_quitar.append(nid)
	for nid: int in a_quitar:
		quitar_nodo(nid)
	modo_transicion = "estricto" if hay_sub else "legacy_activo"
	# Autoconectar nuevos postes/subestaciones hacia vecinos viables.
	for nid: int in nuevos:
		var n_chk: Dictionary = nodos.get(nid, {})
		if n_chk.is_empty():
			continue
		var max_e := 1 if (str(n_chk.tipo) in ["subestacion", "farol"]) else 2
		autoconectar_nodo(nid, obstaculos, max_e, altura_fn)
	recalcular_energia()
	revision += 1

func resumen() -> Dictionary:
	var n_sub := 0
	var n_pos := 0
	var n_far := 0
	var n_on := 0
	for nid_v: Variant in nodos:
		var nid := int(nid_v)
		var t := str(nodos[nid].tipo)
		if t == "subestacion": n_sub += 1
		elif t == "poste_electrico": n_pos += 1
		elif t == "farol": n_far += 1
		if energizados.get(nid, false): n_on += 1
	return {
		"modo": modo_transicion,
		"subestaciones": n_sub,
		"postes": n_pos,
		"faroles": n_far,
		"cables": cables.size(),
		"energizados": n_on,
		"total_nodos": nodos.size(),
	}

func exportar() -> Dictionary:
	var out_n: Array[Dictionary] = []
	for nid_v: Variant in nodos:
		var n: Dictionary = nodos[int(nid_v)]
		out_n.append(n.duplicate(true))
	var out_c: Array[Dictionary] = []
	for cid_v: Variant in cables:
		var cb: Dictionary = cables[int(cid_v)]
		out_c.append(cb.duplicate(true))
	return {
		"version": 2,
		"modo_transicion": modo_transicion,
		"nodos": out_n,
		"cables": out_c,
		"pares_bloqueados": pares_bloqueados.keys(),
	}

func importar(datos: Dictionary) -> void:
	limpiar()
	if datos.is_empty():
		return
	modo_transicion = str(datos.get("modo_transicion", "legacy_activo"))
	for n_raw: Dictionary in datos.get("nodos", []):
		var nid := int(n_raw.get("id", -1))
		if nid <= 0:
			continue
		nodos[nid] = n_raw.duplicate(true)
		if nid >= _sig_nodo:
			_sig_nodo = nid + 1
	for c_raw: Dictionary in datos.get("cables", []):
		var cid := int(c_raw.get("id", -1))
		if cid <= 0:
			continue
		if nodos.has(int(c_raw.a_id)) and nodos.has(int(c_raw.b_id)):
			cables[cid] = c_raw.duplicate(true)
			if cid >= _sig_cable:
				_sig_cable = cid + 1
	var pb_raw: Variant = datos.get("pares_bloqueados", [])
	if pb_raw is Array:
		for pk: Variant in pb_raw:
			pares_bloqueados[str(pk)] = true
	recalcular_energia()
	revision += 1
