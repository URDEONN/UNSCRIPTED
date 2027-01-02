extends Node
class_name SistemaInteraccion
## Sistema contextual reutilizable de interacciones interiores y exteriores (Sprint 03D + 03E).
## Prioridades obligatorias:
##   1. Puertas y portones (viviendas prehechas, viviendas del builder 02E, cercos de patio y cierres modulares).
##   2. Sentarse en silla / taburete / silla de oficina.
##   3. Sentarse en sofá / sillón / futón / butaca.
##   4. Levantarse (máxima prioridad cuando el personaje ya ocupa asiento o cama).
##   5. Acostarse en cama (simple, doble, madera, nido, camarote).
##   6. Encender y apagar iluminación interior local.
##   7. Interacciones secundarias (refrigeradores, televisores, lámparas, armarios, ventanas, sanitarios).
## Gestiona reservas individuales de anclajes para impedir que dos ciudadanos ocupen el mismo asiento.

signal foco_interaccion_cambiado(prompt_texto: String, candidato: Dictionary)
signal interaccion_ejecutada(ciudadano_id: int, tipo: String, resultado: Dictionary)

const AdaptadorMobScript := preload("res://world/interiores_v1/adaptador_mobiliario.gd")

const RADIO_BUSQUEDA_M := 2.40

const ANCLAJES_ASIENTO := [
	"asiento",
	"asiento_1",
	"asiento_2",
	"asiento_3",
	"asiento_4",
	"asiento_izq",
	"asiento_der",
]

const ANCLAJES_CAMA := [
	"acostarse",
	"acostarse_izq",
	"acostarse_der",
	"acostarse_inf",
	"acostarse_sup",
	"acostarse_1",
	"acostarse_2",
]

var gestor_interiores: Node = null
var adaptador_poblacion: RefCounted = null

## "instancia_id|anclaje" -> ciudadano_id (int)
var _reservas_anclajes: Dictionary = {}
## ciudadano_id (int) -> Dictionary {clave_reserva, pos_previa, dir_previa, tipo_postura, instancia_id}
var _sesiones_postura: Dictionary = {}

var _candidato_actual: Dictionary = {}
var _prompt_actual: String = ""


func vincular(p_gestor_interiores: Node, p_adaptador_poblacion: RefCounted = null) -> void:
	gestor_interiores = p_gestor_interiores
	adaptador_poblacion = p_adaptador_poblacion


func obtener_prompt_actual() -> String:
	return _prompt_actual


func obtener_candidato_actual() -> Dictionary:
	return _candidato_actual


func tiene_postura_activa(ciudadano_id: int) -> bool:
	return _sesiones_postura.has(ciudadano_id)


func obtener_sesion_postura(ciudadano_id: int) -> Dictionary:
	return _sesiones_postura.get(ciudadano_id, {})


func esta_anclaje_reservado(instancia_id: String, nombre_anclaje: String = "asiento") -> bool:
	return _reservas_anclajes.has("%s|%s" % [instancia_id, nombre_anclaje])


func limpiar_foco() -> void:
	if not _prompt_actual.is_empty():
		_prompt_actual = ""
		_candidato_actual = {}
		foco_interaccion_cambiado.emit("", {})


func actualizar_foco(pos_actor: Vector3, dir_mirada: Vector3, en_postura: bool) -> Dictionary:
	if en_postura:
		_candidato_actual = {"categoria": "levantarse", "etiqueta": "Levantarse", "prioridad": 1}
		var nuevo_p := "[E] Levantarse"
		if nuevo_p != _prompt_actual:
			_prompt_actual = nuevo_p
			foco_interaccion_cambiado.emit(_prompt_actual, _candidato_actual)
		return _candidato_actual

	var mejor := buscar_mejor_candidato(pos_actor, dir_mirada)
	_candidato_actual = mejor
	var texto := ("[E] " + str(mejor.get("etiqueta", ""))) if not mejor.is_empty() else ""
	if texto != _prompt_actual:
		_prompt_actual = texto
		foco_interaccion_cambiado.emit(_prompt_actual, _candidato_actual)
	return _candidato_actual


func buscar_mejor_candidato(pos_actor: Vector3, dir_mirada: Vector3) -> Dictionary:
	if gestor_interiores == null or not gestor_interiores.has_method("recolectar_interactuables_cercanos"):
		return {}

	var cercanos: Dictionary = gestor_interiores.call("recolectar_interactuables_cercanos", pos_actor, RADIO_BUSQUEDA_M)
	var dir_xz := Vector3(dir_mirada.x, 0.0, dir_mirada.z)
	if dir_xz.length_squared() > 0.0001:
		dir_xz = dir_xz.normalized()
	else:
		dir_xz = Vector3(0.0, 0.0, -1.0)

	var ojos := pos_actor + Vector3(0.0, 1.15, 0.0)
	var candidatos: Array[Dictionary] = []

	# 1. Puertas y portones de casas prehechas (Prioridad 1)
	for pn_v: Variant in cercanos.get("puertas", []):
		var pn := pn_v as Node3D
		if pn == null or not is_instance_valid(pn):
			continue
		var cp: Vector3 = pn.call("centro_interaccion_mundo")
		var d := Vector2(cp.x - pos_actor.x, cp.z - pos_actor.z).length()
		var dy := absf(cp.y - ojos.y)
		if d <= 2.25 and dy <= 1.70:
			candidatos.append(_evaluar_candidato({
				"categoria": "puerta",
				"prioridad": 1,
				"nodo": pn,
				"posicion": cp,
				"etiqueta": str(pn.call("obtener_etiqueta_accion")),
			}, pos_actor, dir_xz))

	# 1b. Puertas y portones de viviendas personalizadas del builder 02E (Prioridad 1)
	for pp: Dictionary in cercanos.get("puertas_personalizadas", []):
		var cp2: Vector3 = pp["posicion"]
		var d2 := Vector2(cp2.x - pos_actor.x, cp2.z - pos_actor.z).length()
		if d2 <= 2.30 and absf(cp2.y - ojos.y) <= 1.80:
			candidatos.append(_evaluar_candidato({
				"categoria": "puerta_personalizada",
				"prioridad": 1,
				"doc_id": str(pp["doc_id"]),
				"abertura_id": str(pp["abertura_id"]),
				"posicion": cp2,
				"etiqueta": str(pp["etiqueta"]),
			}, pos_actor, dir_xz))

	# 1c. Puertas y portones del constructor modular de cierres 02E (Prioridad 1)
	for pc: Dictionary in cercanos.get("puertas_cierres", []):
		var pn_c: Node3D = pc.get("nodo")
		if pn_c == null or not is_instance_valid(pn_c):
			continue
		var cp3: Vector3 = pc["posicion"]
		var d3 := Vector2(cp3.x - pos_actor.x, cp3.z - pos_actor.z).length()
		if d3 <= 2.40 and absf(cp3.y - ojos.y) <= 1.85:
			candidatos.append(_evaluar_candidato({
				"categoria": "puerta_cierre_02e",
				"prioridad": 1,
				"nodo": pn_c,
				"posicion": cp3,
				"etiqueta": str(pc["etiqueta"]),
			}, pos_actor, dir_xz))

	# 2, 3, 5, 7. Mobiliario 03E (91 objetos: sillas, sofás, camas, refrigeradores, TV, lámparas, piezas móviles)
	var adapt_mob: RefCounted = gestor_interiores.get("adaptador_mobiliario")
	for mb: Dictionary in cercanos.get("muebles", []):
		var mn: Node3D = mb.get("nodo")
		if mn == null or not is_instance_valid(mn) or adapt_mob == null:
			continue
		var cat_id: StringName = mb["catalogo_id"]
		var cat_str := String(cat_id)
		var inst_id := str(mb["instancia_id"])
		var desc: Dictionary = adapt_mob.call("descriptor", cat_id)
		if desc.is_empty():
			continue
		var interacciones: Array = desc.get("interacciones", [])
		var anclajes_d: Dictionary = desc.get("anclajes", {})
		var cat_familia := str(desc.get("categoria", ""))
		var cm := mn.global_position + Vector3(0.0, 0.55, 0.0)
		var dm := Vector2(cm.x - pos_actor.x, cm.z - pos_actor.z).length()
		if absf(mn.global_position.y - pos_actor.y) > 1.35:
			continue

		var ya_sentarse := false
		var ya_acostarse := false
		var ya_secundario := false

		for acc_v: Variant in interacciones:
			var acc := str(acc_v).strip_edges()
			if acc == "sentarse" and not ya_sentarse:
				ya_sentarse = true
				var anclaje_libre := _buscar_anclaje_libre_mas_cercano(inst_id, mn, anclajes_d, ANCLAJES_ASIENTO, pos_actor)
				if anclaje_libre.is_empty():
					continue
				var es_silla := (cat_familia in ["silla", "asiento"]) or cat_str.begins_with("silla") or cat_str.begins_with("taburete") or cat_str.begins_with("piso_bar")
				var es_sofa := (cat_familia == "sofa") or cat_str.begins_with("sofa") or cat_str.begins_with("sillon") or cat_str.begins_with("futon") or cat_str.begins_with("butaca")
				var prio_s := 2 if es_silla else (3 if es_sofa else 7)
				var lim_d := 1.90 if prio_s == 2 else 2.25
				var p_anclaje: Vector3 = (mn.global_transform * (anclaje_libre["xf"] as Transform3D)).origin
				var d_anc := Vector2(p_anclaje.x - pos_actor.x, p_anclaje.z - pos_actor.z).length()
				if minf(dm, d_anc) <= lim_d:
					candidatos.append(_evaluar_candidato({
						"categoria": "sentarse",
						"prioridad": prio_s,
						"nodo": mn,
						"instancia_id": inst_id,
						"catalogo_id": cat_id,
						"anclaje_nombre": str(anclaje_libre["nombre"]),
						"anclaje_local": anclaje_libre["xf"],
						"posicion": p_anclaje,
						"etiqueta": "Sentarse",
					}, pos_actor, dir_xz))

			elif (acc == "acostarse" or acc == "dormir") and not ya_acostarse:
				ya_acostarse = true
				var anclaje_cama := _buscar_anclaje_libre_mas_cercano(inst_id, mn, anclajes_d, ANCLAJES_CAMA, pos_actor)
				if anclaje_cama.is_empty():
					continue
				var p_cama: Vector3 = (mn.global_transform * (anclaje_cama["xf"] as Transform3D)).origin
				var d_cama := Vector2(p_cama.x - pos_actor.x, p_cama.z - pos_actor.z).length()
				if minf(dm, d_cama) <= 2.35:
					candidatos.append(_evaluar_candidato({
						"categoria": "acostarse",
						"prioridad": 5,
						"nodo": mn,
						"instancia_id": inst_id,
						"catalogo_id": cat_id,
						"anclaje_nombre": str(anclaje_cama["nombre"]),
						"anclaje_local": anclaje_cama["xf"],
						"posicion": p_cama,
						"etiqueta": "Acostarse",
					}, pos_actor, dir_xz))

			elif not ya_secundario and (acc in ["abrir_refrigerador", "abrir_puerta", "abrir"] or _tiene_pieza_movil(mn)) and dm <= 1.95:
				if cat_str.begins_with("refrigerador_"):
					ya_secundario = true
					var ab_r := bool(mn.get_meta("estado_secundario", false))
					candidatos.append(_evaluar_candidato({
						"categoria": "mueble_secundario",
						"subaccion": "refrigerador",
						"prioridad": 7,
						"nodo": mn,
						"instancia_id": inst_id,
						"posicion": cm,
						"etiqueta": "Cerrar refrigerador" if ab_r else "Abrir refrigerador",
					}, pos_actor, dir_xz))
				elif _tiene_pieza_movil(mn):
					ya_secundario = true
					var ab_p := bool(mn.get_meta("estado_secundario", false))
					var nom_obj := str(desc.get("nombre", "mueble")).to_lower()
					candidatos.append(_evaluar_candidato({
						"categoria": "mueble_secundario",
						"subaccion": "pieza_movil",
						"prioridad": 7,
						"nodo": mn,
						"instancia_id": inst_id,
						"posicion": cm,
						"etiqueta": ("Cerrar " if ab_p else "Abrir ") + nom_obj,
					}, pos_actor, dir_xz))

			elif not ya_secundario and (acc in ["encender_televisor", "encender", "ver"]) and cat_str.begins_with("televisor_") and dm <= 2.15:
				ya_secundario = true
				var enc_tv := bool(mn.get_meta("estado_secundario", false))
				candidatos.append(_evaluar_candidato({
					"categoria": "mueble_secundario",
					"subaccion": "televisor",
					"prioridad": 7,
					"nodo": mn,
					"instancia_id": inst_id,
					"posicion": cm,
					"etiqueta": "Apagar televisor" if enc_tv else "Encender televisor",
				}, pos_actor, dir_xz))

			elif not ya_secundario and (acc in ["iluminar", "encender"]) and (cat_str.begins_with("lampara_pie_") or cat_str.begins_with("lampara_mesa_")) and dm <= 1.90:
				ya_secundario = true
				var enc_lp := bool(mn.get_meta("estado_secundario", false))
				candidatos.append(_evaluar_candidato({
					"categoria": "mueble_secundario",
					"subaccion": "lampara",
					"prioridad": 7,
					"nodo": mn,
					"instancia_id": inst_id,
					"posicion": cm,
					"etiqueta": "Apagar lámpara" if enc_lp else "Encender lámpara",
				}, pos_actor, dir_xz))

	# 6. Iluminación interior local (Prioridad 6)
	for lz: Dictionary in cercanos.get("luces", []):
		var pl: Vector3 = lz["posicion"]
		var dl := Vector2(pl.x - pos_actor.x, pl.z - pos_actor.z).length()
		if dl <= 2.10 and absf(pl.y - ojos.y) <= 1.40:
			candidatos.append(_evaluar_candidato({
				"categoria": "luz",
				"prioridad": 6,
				"edificio_id": int(lz["edificio_id"]),
				"luz_id": str(lz["luz_id"]),
				"posicion": pl,
				"etiqueta": str(lz["etiqueta"]),
			}, pos_actor, dir_xz))

	for lzp: Dictionary in cercanos.get("luces_personalizadas", []):
		var pl2: Vector3 = lzp["posicion"]
		var dl2 := Vector2(pl2.x - pos_actor.x, pl2.z - pos_actor.z).length()
		if dl2 <= 2.20 and absf(pl2.y - ojos.y) <= 1.45:
			candidatos.append(_evaluar_candidato({
				"categoria": "luz_personalizada",
				"prioridad": 6,
				"doc_id": str(lzp["doc_id"]),
				"luz_id": str(lzp["luz_id"]),
				"posicion": pl2,
				"etiqueta": str(lzp["etiqueta"]),
			}, pos_actor, dir_xz))

	# 7b. Ventanas compatibles (Prioridad 7)
	for vn_v: Variant in cercanos.get("ventanas", []):
		var vn := vn_v as Node3D
		if vn == null or not is_instance_valid(vn) or not bool(vn.get("abrible")):
			continue
		var cv: Vector3 = vn.call("centro_interaccion_mundo")
		var dv := Vector2(cv.x - pos_actor.x, cv.z - pos_actor.z).length()
		if dv <= 1.95 and absf(cv.y - ojos.y) <= 1.40:
			candidatos.append(_evaluar_candidato({
				"categoria": "ventana",
				"prioridad": 7,
				"nodo": vn,
				"posicion": cv,
				"etiqueta": str(vn.call("obtener_etiqueta_accion")),
			}, pos_actor, dir_xz))

	var validos: Array[Dictionary] = []
	for cd: Dictionary in candidatos:
		if bool(cd.get("en_cono", false)):
			validos.append(cd)
	if validos.is_empty():
		return {}

	validos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.puntaje) < float(b.puntaje)
	)
	return validos[0]


func ejecutar_mejor_interaccion(
	ciudadano_id: int,
	controlador: CharacterBody3D,
	dir_mirada: Vector3
) -> Dictionary:
	if controlador == null:
		return {"ok": false, "motivo": "sin_controlador"}
	if _sesiones_postura.has(ciudadano_id):
		var ok_l := levantarse(ciudadano_id, controlador)
		return {"ok": ok_l, "accion": "levantarse", "ocupa_postura": false}

	var cand := buscar_mejor_candidato(controlador.global_position, dir_mirada)
	if cand.is_empty():
		return {"ok": false, "motivo": "sin_candidato"}
	return ejecutar_candidato(ciudadano_id, controlador, cand)


func ejecutar_candidato(
	ciudadano_id: int,
	controlador: CharacterBody3D,
	cand: Dictionary
) -> Dictionary:
	var cat := str(cand.get("categoria", ""))
	match cat:
		"puerta":
			var pn: Node3D = cand["nodo"]
			var nuevo_ab := bool(pn.call("alternar", controlador.global_position, false))
			var res_p := {"ok": true, "accion": "puerta", "abierta": nuevo_ab, "puerta_id": str(pn.get("puerta_id")), "ocupa_postura": false}
			interaccion_ejecutada.emit(ciudadano_id, "puerta", res_p)
			return res_p

		"puerta_personalizada":
			var adapt_c: RefCounted = gestor_interiores.get("adaptador_personalizadas")
			var r_cp: Dictionary = adapt_c.call("alternar_puerta_personalizada", str(cand["doc_id"]), str(cand["abertura_id"]))
			var res_cp := {"ok": bool(r_cp.get("ok", false)), "accion": "puerta_personalizada", "abierta": bool(r_cp.get("abierta", false)), "ocupa_postura": false}
			interaccion_ejecutada.emit(ciudadano_id, "puerta_personalizada", res_cp)
			return res_cp

		"puerta_cierre_02e":
			var pn_c: Node3D = cand["nodo"]
			var r_pc: Dictionary = gestor_interiores.call("alternar_puerta_cierre_02e", pn_c)
			var res_pc := {"ok": bool(r_pc.get("ok", false)), "accion": "puerta_cierre_02e", "abierta": bool(r_pc.get("abierta", false)), "ocupa_postura": false}
			interaccion_ejecutada.emit(ciudadano_id, "puerta_cierre_02e", res_pc)
			return res_pc

		"sentarse", "acostarse":
			return _ocupar_mueble(ciudadano_id, controlador, cand, cat == "acostarse")

		"luz":
			var eid := int(cand["edificio_id"])
			var lid := str(cand["luz_id"])
			var viv: Node3D = gestor_interiores.call("obtener_interior_activo", eid)
			if viv == null:
				return {"ok": false, "motivo": "vivienda_inactiva"}
			var enc := bool(viv.call("alternar_luz", lid))
			var res_l := {"ok": true, "accion": "luz", "encendida": enc, "luz_id": lid, "ocupa_postura": false}
			interaccion_ejecutada.emit(ciudadano_id, "luz", res_l)
			return res_l

		"luz_personalizada":
			var adapt_c2: RefCounted = gestor_interiores.get("adaptador_personalizadas")
			var enc2 := bool(adapt_c2.call("alternar_luz_personalizada", str(cand["doc_id"]), str(cand["luz_id"])))
			var res_l2 := {"ok": true, "accion": "luz_personalizada", "encendida": enc2, "ocupa_postura": false}
			interaccion_ejecutada.emit(ciudadano_id, "luz_personalizada", res_l2)
			return res_l2

		"ventana":
			var vn: Node3D = cand["nodo"]
			var ab_v := bool(vn.call("alternar", false))
			var res_v := {"ok": true, "accion": "ventana", "abierta": ab_v, "ventana_id": str(vn.get("ventana_id")), "ocupa_postura": false}
			interaccion_ejecutada.emit(ciudadano_id, "ventana", res_v)
			return res_v

		"mueble_secundario":
			var mn: Node3D = cand["nodo"]
			var nuevo_s := not bool(mn.get_meta("estado_secundario", false))
			AdaptadorMobScript.aplicar_estado_secundario(mn, nuevo_s)
			var eid_m := int(mn.get_meta("edificio_id", -1))
			if eid_m > 0 and gestor_interiores != null:
				var viv_m: Node3D = gestor_interiores.call("obtener_interior_activo", eid_m)
				if viv_m != null:
					viv_m.emit_signal("estado_interior_modificado", eid_m)
			var res_ms := {"ok": true, "accion": str(cand.get("subaccion", "mueble")), "activo": nuevo_s, "ocupa_postura": false}
			interaccion_ejecutada.emit(ciudadano_id, "mueble_secundario", res_ms)
			return res_ms

	return {"ok": false, "motivo": "categoria_desconocida"}


func _ocupar_mueble(
	ciudadano_id: int,
	controlador: CharacterBody3D,
	cand: Dictionary,
	es_cama: bool
) -> Dictionary:
	var mn: Node3D = cand.get("nodo")
	if mn == null or not is_instance_valid(mn):
		return {"ok": false, "motivo": "mueble_invalido"}

	var inst_id := str(cand["instancia_id"])
	var nom_anclaje := str(cand["anclaje_nombre"])
	var clave_res := "%s|%s" % [inst_id, nom_anclaje]
	if _reservas_anclajes.has(clave_res) and int(_reservas_anclajes[clave_res]) != ciudadano_id:
		return {"ok": false, "motivo": "asiento_ocupado"}

	_reservas_anclajes[clave_res] = ciudadano_id
	var xf_loc: Transform3D = cand["anclaje_local"]
	var xf_mundo := mn.global_transform * xf_loc

	# Frente local del mueble es -Z según contrato de Sección 15.
	var dir_frente := (-xf_mundo.basis.z)
	dir_frente.y = 0.0
	if dir_frente.length_squared() < 0.001:
		dir_frente = Vector3(0.0, 0.0, -1.0)
	dir_frente = dir_frente.normalized()

	var elev_asiento := maxf(0.0, xf_loc.origin.y - 0.50)
	var pos_postura := Vector3(xf_mundo.origin.x, mn.global_position.y + elev_asiento, xf_mundo.origin.z) + dir_frente * 0.05
	var accion_vis := &"sentado"
	if es_cama:
		# En `caido` de HumanoV1 la cabeza se inclina hacia `dir_frente` y las piernas hacia `-dir_frente`.
		# En las camas 03E la cabecera/almohadas están en +Z local (`-dir_frente`), por lo que invertimos
		# `dir_frente` para apoyar la cabeza sobre la almohada y los pies hacia el pie de cama.
		dir_frente = -dir_frente
		var y_colchon := maxf(0.35, xf_loc.origin.y - 0.12)
		pos_postura = Vector3(xf_mundo.origin.x, mn.global_position.y + y_colchon, xf_mundo.origin.z) - dir_frente * 0.14
		accion_vis = &"caido"

	_sesiones_postura[ciudadano_id] = {
		"clave_reserva": clave_res,
		"instancia_id": inst_id,
		"anclaje": nom_anclaje,
		"nodo_mueble": mn,
		"pos_previa": controlador.global_position,
		"dir_previa": -dir_frente if es_cama else dir_frente,
		"tipo_postura": "acostado" if es_cama else "sentado",
	}

	# Desactivar cápsula física del personaje mientras ocupa el mueble para no colisionar con el respaldo/cama.
	if controlador.has_method("establecer_activo"):
		controlador.call("establecer_activo", false)
	controlador.global_position = pos_postura

	_alinear_yaw_visual(ciudadano_id, dir_frente)

	var res := {
		"ok": true,
		"accion": "acostarse" if es_cama else "sentarse",
		"ocupa_postura": true,
		"posicion": pos_postura,
		"direccion": dir_frente,
		"accion_visual": accion_vis,
		"clave_reserva": clave_res,
	}
	interaccion_ejecutada.emit(ciudadano_id, str(res["accion"]), res)
	return res


func levantarse(ciudadano_id: int, controlador: CharacterBody3D) -> bool:
	if not _sesiones_postura.has(ciudadano_id):
		return false
	var ses: Dictionary = _sesiones_postura[ciudadano_id]
	var clave_res := str(ses.get("clave_reserva", ""))
	_reservas_anclajes.erase(clave_res)
	_sesiones_postura.erase(ciudadano_id)

	var pos_previa: Vector3 = ses.get("pos_previa", controlador.global_position)
	var dir_previa: Vector3 = ses.get("dir_previa", Vector3.FORWARD)
	var mn: Variant = ses.get("nodo_mueble")
	var pos_segura := _buscar_salida_mueble(pos_previa, mn as Node3D if mn is Node3D else null, controlador.get_world_3d())

	controlador.global_position = pos_segura
	if adaptador_poblacion != null and adaptador_poblacion.has_method("actualizar_control_manual"):
		adaptador_poblacion.call("actualizar_control_manual", ciudadano_id, pos_segura, Vector3.ZERO, dir_previa, &"quieto")
	_alinear_yaw_visual(ciudadano_id, dir_previa)
	interaccion_ejecutada.emit(ciudadano_id, "levantarse", {"ok": true, "posicion": pos_segura})
	return true


func _alinear_yaw_visual(ciudadano_id: int, dir_frente_mundo: Vector3) -> void:
	if adaptador_poblacion == null or not adaptador_poblacion.has_method("obtener_visual_ciudadano"):
		return
	var vis: Variant = adaptador_poblacion.call("obtener_visual_ciudadano", ciudadano_id)
	if not (vis is Node3D) or not is_instance_valid(vis):
		return
	var v_nodo := vis as Node3D
	var dir_l := v_nodo.global_transform.basis.inverse() * dir_frente_mundo
	dir_l.y = 0.0
	if dir_l.length_squared() < 0.0001:
		return
	var yaw_d := atan2(-dir_l.x, -dir_l.z)
	if "_yaw_actual" in v_nodo:
		v_nodo.set("_yaw_actual", yaw_d)
	if "_giro_inicializado" in v_nodo:
		v_nodo.set("_giro_inicializado", true)
	var hijo_vis: Variant = v_nodo.get("_visual")
	if hijo_vis is Node3D and is_instance_valid(hijo_vis):
		(hijo_vis as Node3D).rotation.y = yaw_d


func _buscar_salida_mueble(pos_previa: Vector3, nodo_mueble: Node3D, mundo_3d: World3D) -> Vector3:
	var candidatos: Array[Vector3] = [pos_previa]
	if nodo_mueble != null and is_instance_valid(nodo_mueble):
		var base_y := nodo_mueble.global_position.y
		var f := (-nodo_mueble.global_transform.basis.z).normalized()
		var r := nodo_mueble.global_transform.basis.x.normalized()
		var c := Vector3(nodo_mueble.global_position.x, base_y, nodo_mueble.global_position.z)
		candidatos.append(c + Vector3(f.x, 0.0, f.z) * 0.78)
		candidatos.append(c + Vector3(r.x, 0.0, r.z) * 0.92)
		candidatos.append(c - Vector3(r.x, 0.0, r.z) * 0.92)
		candidatos.append(c + Vector3(f.x, 0.0, f.z) * 1.15)

	if mundo_3d == null:
		return pos_previa
	var cap := CapsuleShape3D.new()
	cap.radius = 0.23
	cap.height = 1.58
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1

	for pt: Vector3 in candidatos:
		q.transform = Transform3D(Basis.IDENTITY, pt + Vector3(0.0, 0.86, 0.0))
		if mundo_3d.direct_space_state.intersect_shape(q, 2).is_empty():
			return pt
	return pos_previa


func _buscar_anclaje_libre_mas_cercano(
	inst_id: String,
	nodo_mueble: Node3D,
	anclajes: Dictionary,
	orden: Array,
	pos_actor: Vector3
) -> Dictionary:
	var mejor := {}
	var mejor_d := INF
	for k_v: Variant in orden:
		var k := str(k_v)
		if not anclajes.has(k):
			continue
		var clave := "%s|%s" % [inst_id, k]
		if _reservas_anclajes.has(clave):
			continue
		var xf: Transform3D = anclajes[k]
		var pm := (nodo_mueble.global_transform * xf).origin
		var d := pm.distance_squared_to(pos_actor)
		if d < mejor_d:
			mejor_d = d
			mejor = {"nombre": k, "xf": xf}
	return mejor


static func _tiene_pieza_movil(nodo_mueble: Node3D) -> bool:
	for ch: Node in nodo_mueble.get_children():
		if ch is Node3D and ch.has_meta("pieza"):
			return true
	return false


static func _evaluar_candidato(cand: Dictionary, pos_actor: Vector3, dir_mirada_xz: Vector3) -> Dictionary:
	var p_obj: Vector3 = cand["posicion"]
	var delta_xz := Vector3(p_obj.x - pos_actor.x, 0.0, p_obj.z - pos_actor.z)
	var dist := delta_xz.length()
	var dot := 1.0
	if dist > 0.15:
		dot = (delta_xz / dist).dot(dir_mirada_xz)
	# Exigir alineación frontal razonable cuando el objeto está a distancia media, permitiendo objetos muy próximos.
	var en_cono := (dist <= 0.78 and dot >= -0.25) or (dot >= 0.18)
	var prio := float(cand.get("prioridad", 7))
	var puntaje := prio * 1.15 + dist * 1.45 - maxf(0.0, dot) * 1.75
	cand["distancia_m"] = dist
	cand["en_cono"] = en_cono
	cand["puntaje"] = puntaje
	return cand
