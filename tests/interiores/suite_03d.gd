extends SceneTree
## Suite completa de aceptación física y funcional del Sprint 03D (34 pruebas obligatorias):
##   - C01..C14: Selección, control directo, cámaras 3ª/1ª persona, locomoción física, colisiones
##               contra paredes/cercos, recuperación de autonomía, conducción vehicular e identidad.
##   - I01..I20: Viviendas pequeña, familiar, 2 pisos, garaje y personalizada 02E, puertas con bisagra,
##               ventanas, subida/bajada física de escaleras, corte isométrico, interacciones con reservas,
##               luces, persistencia, determinismo, recorrido físico de todas las habitaciones y entradas repetidas.

const Barrio03DEscena := preload("res://scenes/laboratories/interiores/BarrioInteriores03D.tscn")
const GeneradorInteriorScript := preload("res://world/interiores_v1/generador_distribucion_interior.gd")
const PuenteConduccionScript := preload("res://simulation/control_ciudadano/puente_conduccion_npc.gd")
const CatalogoEdificios := preload("res://simulation/urbanismo/catalogo_edificios.gd")

var _resultados: Array[Dictionary] = []
var _fallos: int = 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _avanzar_cuadros(n: int) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _registrar(codigo: String, nombre: String, ok: bool, detalle: String) -> void:
	var estado := "PASS" if ok else "FAIL"
	if not ok:
		_fallos += 1
	_resultados.append({"codigo": codigo, "nombre": nombre, "estado": estado, "detalle": detalle})
	print("[%s] %s — %s | %s" % [estado, codigo, nombre, detalle])


func _caminar_hacia(ctrl: Node3D, destino_mundo: Vector3, correr: bool, max_pasos: int, tol_xz: float = 0.42) -> float:
	for _i in max_pasos:
		var delta := destino_mundo - ctrl.global_position
		var dist_xz := Vector2(delta.x, delta.z).length()
		if dist_xz <= tol_xz:
			ctrl.call("limpiar_entrada_prueba")
			await _avanzar_cuadros(2)
			return dist_xz
		var dir := Vector3(delta.x, 0.0, delta.z).normalized()
		ctrl.call("establecer_entrada_prueba", dir, correr, false, false)
		await physics_frame
		await process_frame
	ctrl.call("limpiar_entrada_prueba")
	var rem := destino_mundo - ctrl.global_position
	return Vector2(rem.x, rem.z).length()


func _ejecutar() -> void:
	var barrio := Barrio03DEscena.instantiate()
	barrio.set("poblacion_inicial", 25)
	barrio.set("spawn_inmediato", true)
	root.add_child(barrio)

	await _avanzar_cuadros(18)

	var rural: Node = barrio.get("rural")
	var gestor_ctrl: Node = barrio.get("gestor_control")
	var gestor_int: Node = barrio.get("gestor_interiores")
	var sis_int: Node = barrio.get("sistema_interaccion")
	var adapt_pob: RefCounted = gestor_ctrl.get("adaptador")
	var ctrl_pers: CharacterBody3D = gestor_ctrl.get("controlador")
	var cam_pers: Node3D = gestor_ctrl.get("camara_personaje")
	var selector: Node3D = gestor_ctrl.get("selector")

	var ciudadanos: Array = adapt_pob.call("listar_ciudadanos")
	var c0: Dictionary = ciudadanos[0] if ciudadanos.size() > 0 else {}
	var c1: Dictionary = ciudadanos[1] if ciudadanos.size() > 1 else {}
	var cid0 := int(c0.get("id", -1))
	var cid1 := int(c1.get("id", -1))
	var semilla0_orig := int(c0.get("semilla", -1))
	var arq0_orig := str(c0.get("arquetipo", ""))
	var alt0_orig := float(c0.get("altura_m", 0.0))
	var total_pob_orig := ciudadanos.size()
	var vis0_orig: Node3D = adapt_pob.call("obtener_visual_ciudadano", cid0)
	var perfil0_orig: Dictionary = vis0_orig.call("obtener_perfil") if vis0_orig != null else {}

	# ==================== C01: Seleccionar NPC ====================
	var cam_aerea: Camera3D = rural.get("camara")
	var pos_c0: Vector3 = c0.get("posicion", Vector3.ZERO)
	cam_aerea.set("foco", pos_c0)
	if cam_aerea.has_method("actualizar"):
		cam_aerea.call("actualizar")
	await _avanzar_cuadros(3)
	var dir_rayo_c0 := ((pos_c0 + Vector3(0.0, 0.9, 0.0)) - cam_aerea.global_position).normalized()
	var pick_id := int(selector.call("seleccionar_por_rayo", cam_aerea.global_position, dir_rayo_c0, adapt_pob))
	var sel_ok := bool(gestor_ctrl.call("seleccionar_ciudadano", pick_id))
	var ficha0: Dictionary = gestor_ctrl.call("obtener_ficha_actual")
	_registrar(
		"C01",
		"Seleccionar NPC",
		pick_id == cid0 and sel_ok and str(gestor_ctrl.call("nombre_estado")) == "SELECCIONADO" and int(ficha0.get("id", -1)) == cid0,
		"pick_id=%d estado=%s arq=%s demo=%s" % [pick_id, str(gestor_ctrl.call("nombre_estado")), str(ficha0.get("arquetipo", "")), str((ficha0.get("datos_demo", {}) as Dictionary).get("activo", false))]
	)

	# ==================== C02: Controlar y abandonar ====================
	var ctrl_ini_ok := bool(gestor_ctrl.call("iniciar_control", cid0, false))
	var vio_trans_entrada := (str(gestor_ctrl.call("nombre_estado")) == "TRANSICION_PERSONAJE")
	await _avanzar_cuadros(42)
	var llego_3p := (str(gestor_ctrl.call("nombre_estado")) == "CONTROL_TERCERA_PERSONA")
	var aband_ok := bool(gestor_ctrl.call("abandonar_control", false))
	var vio_trans_salida := (str(gestor_ctrl.call("nombre_estado")) == "RETORNO_OBSERVADOR")
	await _avanzar_cuadros(42)
	var volvio_obs := str(gestor_ctrl.call("nombre_estado")) in ["SELECCIONADO", "OBSERVADOR"]
	_registrar(
		"C02",
		"Controlar y abandonar",
		ctrl_ini_ok and vio_trans_entrada and llego_3p and aband_ok and vio_trans_salida and volvio_obs,
		"trans_in=%s 3p=%s trans_out=%s retorno=%s" % [str(vio_trans_entrada), str(llego_3p), str(vio_trans_salida), str(gestor_ctrl.call("nombre_estado"))]
	)

	# ==================== C03: Transferir control entre personajes ====================
	gestor_ctrl.call("iniciar_control", cid0, true)
	await _avanzar_cuadros(3)
	var transf_ok := bool(gestor_ctrl.call("transferir_control_a", cid1, true))
	await _avanzar_cuadros(4)
	var id_act_c03 := int(gestor_ctrl.get("ciudadano_controlado_id"))
	var c0_libre := str((adapt_pob.call("obtener_ciudadano", cid0) as Dictionary).get("estado", "")) != "CONTROL_MANUAL"
	var c1_manual := str((adapt_pob.call("obtener_ciudadano", cid1) as Dictionary).get("estado", "")) == "CONTROL_MANUAL"
	_registrar(
		"C03",
		"Transferir control entre personajes",
		transf_ok and id_act_c03 == cid1 and c0_libre and c1_manual,
		"anterior_libre=%s nuevo_id=%d estado_nuevo=%s" % [str(c0_libre), id_act_c03, str((adapt_pob.call("obtener_ciudadano", cid1) as Dictionary).get("estado", ""))]
	)
	gestor_ctrl.call("transferir_control_a", cid0, true)
	await _avanzar_cuadros(3)

	# ==================== C04: Primera persona ====================
	var fp_ok := bool(gestor_ctrl.call("alternar_perspectiva"))
	await _avanzar_cuadros(4)
	var cabeza_oculta := bool(cam_pers.call("cabeza_esta_oculta"))
	var vis_otro: Node3D = adapt_pob.call("obtener_visual_ciudadano", cid1)
	var cabeza_otro_vis := true
	if vis_otro != null:
		var esq_o: Dictionary = vis_otro.get("_esq")
		var cab_o: Variant = (esq_o.get("mallas_parte", {}) as Dictionary).get("cabeza")
		if cab_o is Node3D:
			cabeza_otro_vis = (cab_o as Node3D).visible
	var cam_3d: Camera3D = cam_pers.get("camara")
	var alt_cam_fp := cam_3d.global_position.y - ctrl_pers.global_position.y
	_registrar(
		"C04",
		"Primera persona",
		fp_ok and str(gestor_ctrl.call("nombre_estado")) == "CONTROL_PRIMERA_PERSONA" and cabeza_oculta and cabeza_otro_vis and alt_cam_fp > 1.25 and alt_cam_fp < 1.95,
		"altura_ojos=%.2f m cabeza_propia_oculta=%s otros_intactos=%s" % [alt_cam_fp, str(cabeza_oculta), str(cabeza_otro_vis)]
	)

	# ==================== C05: Tercera persona ====================
	var tp_ok := bool(gestor_ctrl.call("alternar_perspectiva"))
	await _avanzar_cuadros(4)
	var cabeza_restaurada := not bool(cam_pers.call("cabeza_esta_oculta"))
	var dist_cam_3p := cam_3d.global_position.distance_to(ctrl_pers.global_position + Vector3(0.0, 1.45, 0.0))
	_registrar(
		"C05",
		"Tercera persona",
		tp_ok and str(gestor_ctrl.call("nombre_estado")) == "CONTROL_TERCERA_PERSONA" and cabeza_restaurada and dist_cam_3p >= 1.5 and dist_cam_3p <= 5.5,
		"distancia_cam=%.2f m cabeza_restaurada=%s" % [dist_cam_3p, str(cabeza_restaurada)]
	)

	# ==================== C06: Caminar y correr ====================
	# Ubicar sobre un tramo recto y despejado de calzada/vereda en x=4, z=20..45
	var y_calle := float(rural.mapa.altura(4.0, 20.0))
	ctrl_pers.call("establecer_activo", true, Vector3(4.0, y_calle, 20.0), Vector3(0.0, 0.0, 1.0), alt0_orig)
	await _avanzar_cuadros(3)
	var p_ini_walk := ctrl_pers.global_position
	ctrl_pers.call("establecer_entrada_prueba", Vector3(0.0, 0.0, 1.0), false, false, false)
	await _avanzar_cuadros(48)
	var vel_walk := Vector2(ctrl_pers.velocidad_real.x, ctrl_pers.velocidad_real.z).length()
	var d_walk := Vector2(ctrl_pers.global_position.x - p_ini_walk.x, ctrl_pers.global_position.z - p_ini_walk.z).length()

	var p_ini_run := ctrl_pers.global_position
	ctrl_pers.call("establecer_entrada_prueba", Vector3(0.0, 0.0, 1.0), true, false, false)
	await _avanzar_cuadros(48)
	var vel_run := Vector2(ctrl_pers.velocidad_real.x, ctrl_pers.velocidad_real.z).length()
	var d_run := Vector2(ctrl_pers.global_position.x - p_ini_run.x, ctrl_pers.global_position.z - p_ini_run.z).length()
	var acc_run := String(ctrl_pers.call("obtener_accion_visual"))
	ctrl_pers.call("limpiar_entrada_prueba")
	await _avanzar_cuadros(4)
	_registrar(
		"C06",
		"Caminar y correr",
		vel_walk >= 1.25 and vel_walk <= 1.95 and vel_run >= 3.80 and vel_run <= 5.60 and d_run > d_walk * 2.1 and acc_run == "correr",
		"vel_caminar=%.2f m/s (%.2f m) vel_correr=%.2f m/s (%.2f m) accion=%s" % [vel_walk, d_walk, vel_run, d_run, acc_run]
	)

	# ==================== C07: Agacharse y saltar ====================
	ctrl_pers.call("establecer_entrada_prueba", Vector3(0.0, 0.0, 1.0), false, true, false)
	await _avanzar_cuadros(30)
	var esta_agach := bool(ctrl_pers.get("agachado"))
	var vel_agach := Vector2(ctrl_pers.velocidad_real.x, ctrl_pers.velocidad_real.z).length()
	ctrl_pers.call("establecer_entrada_prueba", Vector3.ZERO, false, false, false)
	await _avanzar_cuadros(8)
	var y_base_salto := ctrl_pers.global_position.y
	ctrl_pers.call("establecer_entrada_prueba", Vector3.ZERO, false, false, true)
	var max_altura_salto := 0.0
	for _i in 46:
		await physics_frame
		await process_frame
		max_altura_salto = maxf(max_altura_salto, ctrl_pers.global_position.y - y_base_salto)
	ctrl_pers.call("limpiar_entrada_prueba")
	await _avanzar_cuadros(12)
	var aterrizo := absf(ctrl_pers.global_position.y - float(rural.mapa.altura(ctrl_pers.global_position.x, ctrl_pers.global_position.z))) < 0.12
	_registrar(
		"C07",
		"Agacharse y saltar",
		esta_agach and vel_agach >= 0.65 and vel_agach <= 1.08 and max_altura_salto >= 0.45 and aterrizo,
		"agachado=%s vel_agach=%.2f m/s salto_max=%.2f m aterrizo=%s" % [str(esta_agach), vel_agach, max_altura_salto, str(aterrizo)]
	)

	# ==================== Preparar las 4 tipologías procedurales para C08/C09 e I01..I20 ====================
	gestor_int.set("descarga_automatica", false)
	var eid_peq := int(barrio.call("buscar_o_crear_vivienda_por_tipologia", "pequena_1p"))
	var eid_fam := int(barrio.call("buscar_o_crear_vivienda_por_tipologia", "familiar_1p"))
	var eid_2p := int(barrio.call("buscar_o_crear_vivienda_por_tipologia", "dos_pisos"))

	var viv_peq: Node3D = gestor_int.call("activar_edificio_inmediato", eid_peq)
	var viv_fam: Node3D = gestor_int.call("activar_edificio_inmediato", eid_fam)
	var viv_2p: Node3D = gestor_int.call("activar_edificio_inmediato", eid_2p)
	await _avanzar_cuadros(4)

	# ==================== C08: Colisión contra paredes ====================
	var dist_peq: Dictionary = viv_peq.get("distribucion")
	var tam_peq: Vector2 = dist_peq.get("tam", Vector2(7.0, 7.0))
	var hd_peq := tam_peq.y * 0.5
	# Empujar contra el muro lateral izquierdo sólido (-X) donde no hay puertas
	var p_afuera_muro := viv_peq.global_transform * Vector3(-tam_peq.x * 0.5 - 1.15, 0.08, 0.0)
	var p_adentro_muro := viv_peq.global_transform * Vector3(-tam_peq.x * 0.5 + 0.85, 0.08, 0.0)
	ctrl_pers.call("establecer_activo", true, p_afuera_muro, (p_adentro_muro - p_afuera_muro).normalized(), alt0_orig)
	await _avanzar_cuadros(3)
	await _caminar_hacia(ctrl_pers, p_adentro_muro, true, 48, 0.15)
	var p_loc_c08 := viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position
	_registrar(
		"C08",
		"Colisión contra paredes",
		p_loc_c08.x < -tam_peq.x * 0.5 - 0.12,
		"x_local_tras_empuje=%.2f m (muro en %.2f m, bloqueado afuera)" % [p_loc_c08.x, -tam_peq.x * 0.5]
	)

	# ==================== C09: Colisión contra cercos ====================
	var z_cerco_peq := float(dist_peq.get("cerco_z", hd_peq + 2.3))
	var p_puerta_peq: Vector2 = dist_peq.get("puerta_principal_pos", Vector2(-1.1, hd_peq))
	# Elegir un X sobre el tramo fijo del cerco (alejado del portón peatonal)
	var x_cerco_fijo := 1.65 if p_puerta_peq.x < 0.0 else -1.65
	var p_afuera_cerco := viv_peq.global_transform * Vector3(x_cerco_fijo, 0.08, z_cerco_peq + 1.15)
	p_afuera_cerco.y = float(rural.mapa.altura(p_afuera_cerco.x, p_afuera_cerco.z))
	var p_detras_cerco := viv_peq.global_transform * Vector3(x_cerco_fijo, 0.08, z_cerco_peq - 1.10)
	ctrl_pers.call("establecer_activo", true, p_afuera_cerco, (p_detras_cerco - p_afuera_cerco).normalized(), alt0_orig)
	await _avanzar_cuadros(3)
	await _caminar_hacia(ctrl_pers, p_detras_cerco, false, 45, 0.15)
	var p_loc_c09 := viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position
	_registrar(
		"C09",
		"Colisión contra cercos",
		p_loc_c09.z > z_cerco_peq + 0.12,
		"z_local_tras_empuje=%.2f m (cerco en %.2f m, bloqueado afuera)" % [p_loc_c09.z, z_cerco_peq]
	)

	# ==================== C11, C12, C13, C14 y C10 ====================
	# Buscar vehículo compatible real de la flota para probar conducción desde el ciudadano controlado
	var idx_auto := -1
	var nodo_auto: Node3D = null
	var coches_vis: Array = rural.flota.coches
	var coches_sim: Array = rural.trafico.flota
	var total_autos_antes := coches_vis.size()
	for idx_a in mini(coches_vis.size(), coches_sim.size()):
		var nv: Variant = coches_vis[idx_a]
		var sv: Variant = coches_sim[idx_a]
		var en_res := bool(rural.trafico.call("esta_en_reserva", idx_a)) if rural.trafico.has_method("esta_en_reserva") else false
		if nv is Node3D and is_instance_valid(nv) and (nv as Node3D).visible and sv != null and not en_res:
			idx_auto = idx_a
			nodo_auto = nv as Node3D
			sv.velocidad = 0.0
			break

	var pos_junto_auto := nodo_auto.global_position - nodo_auto.global_transform.basis.x.normalized() * 1.85
	pos_junto_auto.y = float(rural.mapa.altura(pos_junto_auto.x, pos_junto_auto.z))
	ctrl_pers.call("establecer_activo", true, pos_junto_auto, (nodo_auto.global_position - pos_junto_auto).normalized(), alt0_orig)
	adapt_pob.call("actualizar_control_manual", cid0, pos_junto_auto, Vector3.ZERO, Vector3.FORWARD, &"quieto")
	await _avanzar_cuadros(3)

	var entro_auto := bool(gestor_ctrl.call("intentar_conducir_o_salir"))
	await _avanzar_cuadros(10)
	var estado_cond := str(gestor_ctrl.call("nombre_estado"))
	var vis_oculto_en_auto := (vis0_orig != null and not vis0_orig.visible)
	var sin_auto_extra: bool = ((rural.flota.coches as Array).size() == total_autos_antes)
	_registrar(
		"C11",
		"Entrada a vehículo",
		entro_auto and estado_cond == "CONDUCCION" and rural.trafico.conductor != null and vis_oculto_en_auto and sin_auto_extra,
		"vehiculo_idx=%d estado=%s vis_oculto=%s flota=%d" % [idx_auto, estado_cond, str(vis_oculto_en_auto), rural.flota.coches.size()]
	)

	var salio_auto := bool(gestor_ctrl.call("intentar_conducir_o_salir"))
	await _avanzar_cuadros(6)
	var pos_tras_auto := ctrl_pers.global_position
	var fuera_carroceria := not PuenteConduccionScript._solapa_algun_vehiculo(pos_tras_auto, rural.flota.coches)
	_registrar(
		"C12",
		"Salida de vehículo",
		salio_auto and str(gestor_ctrl.call("nombre_estado")) == "CONTROL_TERCERA_PERSONA" and fuera_carroceria and vis0_orig.visible,
		"estado=%s fuera_carroceria=%s pos=(%.1f, %.1f)" % [str(gestor_ctrl.call("nombre_estado")), str(fuera_carroceria), pos_tras_auto.x, pos_tras_auto.z]
	)

	# C10: Recuperación de autonomía en nueva posición sin teletransporte
	var grafo_nav: RefCounted = barrio.get("integrador_multitudes").get("navegacion").call("obtener_grafo")
	var pos_vereda_entrega: Vector3 = grafo_nav.nodos[0].pos
	ctrl_pers.call("establecer_activo", true, pos_vereda_entrega, Vector3(0.0, 0.0, 1.0), alt0_orig)
	adapt_pob.call("actualizar_control_manual", cid0, pos_vereda_entrega, Vector3.ZERO, Vector3(0.0, 0.0, 1.0), &"quieto")
	await _avanzar_cuadros(3)
	gestor_ctrl.call("abandonar_control", true)
	await _avanzar_cuadros(3)
	var c0_justo_lib: Dictionary = adapt_pob.call("obtener_ciudadano", cid0)
	var dist_sin_tp := (c0_justo_lib.get("posicion", Vector3.INF) as Vector3).distance_to(pos_vereda_entrega)
	await _avanzar_cuadros(90)
	var c0_autonomo: Dictionary = adapt_pob.call("obtener_ciudadano", cid0)
	var avanzo_autonomo := (c0_autonomo.get("posicion", pos_vereda_entrega) as Vector3).distance_to(pos_vereda_entrega)
	_registrar(
		"C10",
		"Recuperación de autonomía",
		dist_sin_tp < 0.25 and avanzo_autonomo > 0.75 and str(c0_autonomo.get("estado", "")) != "CONTROL_MANUAL",
		"deriva_liberacion=%.3f m avance_autonomo=%.2f m estado=%s" % [dist_sin_tp, avanzo_autonomo, str(c0_autonomo.get("estado", ""))]
	)

	# C13 y C14: Conservación de identidad y ausencia de duplicaciones
	var vis0_actual: Node3D = adapt_pob.call("obtener_visual_ciudadano", cid0)
	var perfil0_act: Dictionary = vis0_actual.call("obtener_perfil") if vis0_actual != null else {}
	var identidad_ok := (
		int(c0_autonomo.get("id", -1)) == cid0
		and int(c0_autonomo.get("semilla", -2)) == semilla0_orig
		and str(c0_autonomo.get("arquetipo", "")) == arq0_orig
		and is_equal_approx(float(c0_autonomo.get("altura_m", -1.0)), alt0_orig)
		and vis0_actual == vis0_orig
		and str(perfil0_act.get("arquetipo", "")) == str(perfil0_orig.get("arquetipo", ""))
	)
	_registrar(
		"C13",
		"Conservación de identidad",
		identidad_ok,
		"id=%d semilla=%d arq=%s altura=%.2f" % [cid0, semilla0_orig, arq0_orig, alt0_orig]
	)

	var copias_vis := int(adapt_pob.call("contar_nodos_visuales_de", cid0))
	var total_pob_ahora := (adapt_pob.call("listar_ciudadanos") as Array).size()
	_registrar(
		"C14",
		"Ausencia de duplicaciones",
		copias_vis == 1 and total_pob_ahora == total_pob_orig,
		"nodos_visuales_cid0=%d poblacion_antes=%d poblacion_ahora=%d" % [copias_vis, total_pob_orig, total_pob_ahora]
	)

	# Volver a tomar control de cid0 para las pruebas físicas de interiores I01..I20
	gestor_ctrl.call("iniciar_control", cid0, true)
	await _avanzar_cuadros(3)

	# ==================== I01..I04: Tipologías procedurales ====================
	var habs_peq: Array = ((dist_peq.get("plantas", []) as Array)[0] as Dictionary).get("habitaciones", [])
	_registrar(
		"I01",
		"Vivienda pequeña",
		viv_peq != null and str(dist_peq.get("tipologia", "")) == "pequena_1p" and habs_peq.size() >= 4 and (viv_peq.get("puertas_por_id") as Dictionary).size() >= 4,
		"id=%d tipo=%s habitaciones=%d puertas=%d" % [eid_peq, str(dist_peq.get("tipo", "")), habs_peq.size(), (viv_peq.get("puertas_por_id") as Dictionary).size()]
	)

	var dist_fam: Dictionary = viv_fam.get("distribucion")
	var habs_fam: Array = ((dist_fam.get("plantas", []) as Array)[0] as Dictionary).get("habitaciones", [])
	var adapt_mob_chk: RefCounted = gestor_int.get("adaptador_mobiliario")
	var usa_03e := bool(adapt_mob_chk.get("usando_catalogo_devin"))
	var cant_03e := int(adapt_mob_chk.call("cantidad_catalogo_principal"))
	var desbordes_muros := _contar_desbordes_mobiliario([viv_peq, viv_fam, viv_2p], adapt_mob_chk)
	_registrar(
		"I02",
		"Vivienda familiar",
		viv_fam != null and str(dist_fam.get("tipologia", "")) == "familiar_1p" and habs_fam.size() >= 6 and usa_03e and cant_03e >= 91 and desbordes_muros == 0,
		"id=%d tipo=%s habs=%d muebles=%d catalogo_03e=%d encaje_sin_desborde=%s" % [eid_fam, str(dist_fam.get("tipo", "")), habs_fam.size(), (viv_fam.get("muebles_instanciados") as Array).size(), cant_03e, str(desbordes_muros == 0)]
	)

	var dist_2p: Dictionary = viv_2p.get("distribucion")
	var plantas_2p: Array = dist_2p.get("plantas", [])
	var hueco_2p: Rect2 = dist_2p.get("hueco_entrepiso", Rect2())
	var escs_2p: Array = viv_2p.get("escaleras_instanciadas")
	_registrar(
		"I03",
		"Vivienda de dos pisos",
		viv_2p != null and plantas_2p.size() == 2 and escs_2p.size() >= 1 and hueco_2p.size.x >= 1.0 and hueco_2p.size.y >= 3.0,
		"id=%d tipo=%s plantas=%d hueco=%.2fx%.2f m" % [eid_2p, str(dist_2p.get("tipo", "")), plantas_2p.size(), hueco_2p.size.x, hueco_2p.size.y]
	)

	var tiene_hab_garaje := false
	for viv_cand: Node3D in [viv_fam, viv_2p, viv_peq]:
		if viv_cand == null:
			continue
		var pl0_c: Dictionary = ((viv_cand.get("distribucion") as Dictionary).get("plantas", []) as Array)[0]
		for hc: Dictionary in pl0_c.get("habitaciones", []):
			if str(hc.get("categoria", "")) == "garaje":
				tiene_hab_garaje = true
				break
	_registrar(
		"I04",
		"Vivienda con garaje",
		tiene_hab_garaje,
		"garaje_transitable_detectado=%s" % str(tiene_hab_garaje)
	)

	# ==================== I05: Vivienda personalizada 02E ====================
	var adapt_custom: RefCounted = gestor_int.get("adaptador_personalizadas")
	var res_c_ok: Dictionary = adapt_custom.call("crear_vivienda_personalizada_ejemplo", Vector3(-56.0, 0.0, 48.0), 0.0, false, "viv_03d_test_ok")
	var res_c_inc: Dictionary = adapt_custom.call("crear_vivienda_personalizada_ejemplo", Vector3(-74.0, 0.0, 48.0), 0.0, true, "viv_03d_test_inc")
	await _avanzar_cuadros(4)
	var diag_ok: Dictionary = res_c_ok.get("diagnostico", {})
	var diag_inc: Dictionary = res_c_inc.get("diagnostico", {})
	var nodo_cust: Node3D = res_c_ok.get("nodo")
	# Acercar personaje a la puerta frontal personalizada, abrirla con [E] y entrar físicamente
	var p_afuera_cust := nodo_cust.global_transform * Vector3(-1.2, 0.16, 4.35)
	var p_adentro_cust := nodo_cust.global_transform * Vector3(-1.2, 0.16, 1.65)
	ctrl_pers.call("establecer_activo", true, p_afuera_cust, Vector3(0.0, 0.0, -1.0), alt0_orig)
	cam_pers.set("yaw", 0.0)
	await _avanzar_cuadros(3)
	var r_abrir_cust: Dictionary = gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(4)
	var rem_cust := await _caminar_hacia(ctrl_pers, p_adentro_cust, false, 135, 0.35)
	# Comprobar también apertura de puerta interior en casa del builder 02E + muebles 03E encajados
	var reg_cust_ok: Dictionary = (adapt_custom.get("registros") as Dictionary).get("viv_03d_test_ok", {})
	var muebles_cust_n := (reg_cust_ok.get("muebles", []) as Array).size()
	var p_puerta_int_cust := nodo_cust.global_transform * Vector3(0.0, 0.16, 0.65)
	await _caminar_hacia(ctrl_pers, p_puerta_int_cust, false, 95, 0.35)
	cam_pers.set("yaw", 0.0) # mirar hacia -Z (puerta interior en z=-0.2)
	await _avanzar_cuadros(2)
	var r_abrir_int_cust: Dictionary = gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(3)
	var rem_dorm_cust := await _caminar_hacia(ctrl_pers, nodo_cust.global_transform * Vector3(0.0, 0.16, -1.45), false, 95, 0.40)
	_registrar(
		"I05",
		"Vivienda personalizada",
		bool(diag_ok.get("completa", false)) and int(diag_ok.get("habitaciones_cerradas", 0)) >= 2 and not bool(diag_inc.get("completa", true)) and bool(r_abrir_cust.get("ok", false)) and rem_cust < 0.45 and bool(r_abrir_int_cust.get("ok", false)) and rem_dorm_cust < 0.55 and muebles_cust_n >= 6,
		"habs_cerradas=%d puertas_builder_ok=%s muebles_03e=%d incompleta_detectada=%s" % [int(diag_ok.get("habitaciones_cerradas", 0)), str(bool(r_abrir_cust.get("ok", false)) and bool(r_abrir_int_cust.get("ok", false)) and rem_dorm_cust < 0.55), muebles_cust_n, str(not bool(diag_inc.get("completa", true)))]
	)

	# ==================== I06 y I07: Apertura y cierre físico de puerta con bisagra ====================
	var id_puerta_princ := "%d_p0_puerta_principal" % eid_peq
	var puerta_princ: Node3D = (viv_peq.get("puertas_por_id") as Dictionary).get(id_puerta_princ)
	puerta_princ.call("establecer_abierta", false, true)
	await _avanzar_cuadros(3)

	var p_umbral_ext := viv_peq.global_transform * Vector3(p_puerta_peq.x, 0.09, hd_peq + 0.95)
	var p_umbral_int := viv_peq.global_transform * Vector3(p_puerta_peq.x, 0.09, hd_peq - 1.15)
	var dir_entrar := (p_umbral_int - p_umbral_ext).normalized()

	# Primero verificar bloqueo con puerta cerrada
	ctrl_pers.call("establecer_activo", true, p_umbral_ext, dir_entrar, alt0_orig)
	await _avanzar_cuadros(3)
	await _caminar_hacia(ctrl_pers, p_umbral_int, false, 35, 0.25)
	var bloqueado_cerrada := (viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position).z > hd_peq + 0.15

	# Ahora abrir con [E] y cruzar físicamente hacia el interior
	cam_pers.set("yaw", atan2(-dir_entrar.x, -dir_entrar.z))
	await _avanzar_cuadros(2)
	var res_i06: Dictionary = gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(20)
	var rem_i06 := await _caminar_hacia(ctrl_pers, p_umbral_int, false, 75, 0.32)
	var z_loc_adentro := (viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position).z
	_registrar(
		"I06",
		"Apertura de puerta",
		bloqueado_cerrada and bool(res_i06.get("ok", false)) and bool(puerta_princ.get("abierta")) and z_loc_adentro < hd_peq - 0.55 and rem_i06 < 0.45,
		"bloqueaba_cerrada=%s abierta=%s z_local_interior=%.2f m" % [str(bloqueado_cerrada), str(puerta_princ.get("abierta")), z_loc_adentro]
	)

	# I07: Mirar hacia la puerta desde adentro, cerrarla con [E] y comprobar colisión recuperada
	var dir_salir := -dir_entrar
	ctrl_pers.direccion_mirada = dir_salir
	cam_pers.set("yaw", atan2(-dir_salir.x, -dir_salir.z))
	await _avanzar_cuadros(2)
	var res_i07: Dictionary = gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(18)
	await _caminar_hacia(ctrl_pers, p_umbral_ext, false, 38, 0.20)
	var z_loc_bloqueado_int := (viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position).z
	_registrar(
		"I07",
		"Cierre de puerta",
		bool(res_i07.get("ok", false)) and not bool(puerta_princ.get("abierta")) and z_loc_bloqueado_int < hd_peq - 0.15,
		"cerrada=%s bloquea_desde_interior=%s (z_local=%.2f m)" % [str(not bool(puerta_princ.get("abierta"))), str(z_loc_bloqueado_int < hd_peq - 0.15), z_loc_bloqueado_int]
	)

	# ==================== I08: Ventana ====================
	var vents_peq: Dictionary = viv_peq.get("ventanas_por_id")
	var vent0: Node3D = vents_peq.values()[0] if not vents_peq.is_empty() else null
	var cristal_fijo: MeshInstance3D = vent0.get_node_or_null("MarcoVentana/CristalFijo") if vent0 != null else null
	var mat_vid: StandardMaterial3D = cristal_fijo.material_override as StandardMaterial3D if cristal_fijo != null else null
	var transp_ok := mat_vid != null and mat_vid.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and mat_vid.albedo_color.a <= 0.36
	var ab_vent_ok := bool(vent0.call("alternar", true)) if vent0 != null else false
	if vent0 != null:
		vent0.call("alternar", true)
	_registrar(
		"I08",
		"Ventana",
		vent0 != null and transp_ok and ab_vent_ok,
		"ventanas=%d translucida=%s corredera_operativa=%s" % [vents_peq.size(), str(transp_ok), str(ab_vent_ok)]
	)

	# ==================== I09 e I10: Subir y bajar escalera físicamente ====================
	var esc_nodo: Node3D = (viv_2p.get("escaleras_instanciadas") as Array)[0]
	var p_pie_esc := esc_nodo.global_transform * (esc_nodo.call("punto_entrada_inferior_local") as Vector3)
	var p_cima_esc := esc_nodo.global_transform * (esc_nodo.call("punto_salida_superior_local") as Vector3)
	var y_pb_mundo := viv_2p.global_position.y + GeneradorInteriorScript.ALTURA_LOSA_PB
	var y_pa_mundo := viv_2p.global_position.y + GeneradorInteriorScript.ALTURA_PISO_1

	ctrl_pers.call("establecer_activo", true, p_pie_esc + Vector3(0.0, 0.05, 0.0), (p_cima_esc - p_pie_esc).normalized(), alt0_orig)
	await _avanzar_cuadros(4)
	await _caminar_hacia(ctrl_pers, p_cima_esc, false, 225, 0.36)
	var y_alcanzada_arriba := ctrl_pers.global_position.y
	_registrar(
		"I09",
		"Subir escalera",
		y_alcanzada_arriba >= y_pa_mundo - 0.12,
		"y_inicial=%.2f m -> y_superior=%.2f m (objetivo=%.2f m)" % [y_pb_mundo, y_alcanzada_arriba, y_pa_mundo]
	)

	await _caminar_hacia(ctrl_pers, p_pie_esc, false, 225, 0.38)
	var y_alcanzada_abajo := ctrl_pers.global_position.y
	_registrar(
		"I10",
		"Bajar escalera",
		y_alcanzada_abajo <= y_pb_mundo + 0.18,
		"y_descenso=%.2f m (planta_baja=%.2f m)" % [y_alcanzada_abajo, y_pb_mundo]
	)

	# ==================== I11 e I12: Visibilidad isométrica (ocultar techo y cambiar piso) ====================
	gestor_ctrl.call("abandonar_control", true)
	await _avanzar_cuadros(4)
	gestor_int.call("actualizar_contexto_camara", viv_2p.global_position, true, false)
	var insp_ok := bool(gestor_int.call("inspeccionar_edificio", eid_2p))
	var techo_2p: Node3D = viv_2p.get("nodo_techo")
	var techo_peq: Node3D = viv_peq.get("nodo_techo")
	var techo_oculto_ok := insp_ok and not techo_2p.visible and techo_peq.visible
	_registrar(
		"I11",
		"Ocultar techo",
		techo_oculto_ok,
		"techo_inspeccionada_visible=%s techo_vecina_visible=%s" % [str(techo_2p.visible), str(techo_peq.visible)]
	)

	gestor_int.call("seleccionar_piso_vista", 0)
	var pl1_vis: Node3D = (viv_2p.get("plantas_visuales") as Dictionary).get(1)
	var oculto_p1 := (pl1_vis != null and not pl1_vis.visible)
	var col_p1 := viv_2p.get_node_or_null("Planta_1/ColisionPlanta_1") as StaticBody3D
	var col_p1_intacta := (col_p1 != null and col_p1.get_child_count() > 0)
	gestor_int.call("seleccionar_piso_vista", 1)
	var visible_p1 := (pl1_vis != null and pl1_vis.visible)
	# Al alejar el foco de ocupación y limpiar la inspección, se restaura el exterior completo
	gestor_int.call("actualizar_contexto_camara", viv_2p.global_position + Vector3(80.0, 0.0, 80.0), true, false)
	gestor_int.call("limpiar_inspeccion")
	await _avanzar_cuadros(2)
	_registrar(
		"I12",
		"Cambiar piso",
		oculto_p1 and col_p1_intacta and visible_p1 and techo_2p.visible,
		"piso0_oculta_p1=%s colision_intacta=%s piso1_muestra_p1=%s restaurado=%s" % [str(oculto_p1), str(col_p1_intacta), str(visible_p1), str(techo_2p.visible)]
	)

	# ==================== I13, I14, I15, I16: Interacciones y reservas ====================
	gestor_ctrl.call("iniciar_control", cid0, true)
	await _avanzar_cuadros(3)

	var silla_info: Dictionary = {}
	var cama_info: Dictionary = {}
	for mb_d: Dictionary in (viv_fam.get("muebles_instanciados") as Array):
		var cid_m := String(mb_d.get("catalogo_id", ""))
		var inst_m := String(mb_d.get("instancia_id", ""))
		if (cid_m.begins_with("silla_") or cid_m.begins_with("sillon_") or cid_m == "butaca_01") and (silla_info.is_empty() or inst_m.ends_with("silla_living")):
			silla_info = mb_d
		elif cid_m.begins_with("cama_") and cama_info.is_empty():
			cama_info = mb_d

	var nodo_silla: Node3D = silla_info["nodo"]
	var pos_frente_silla := nodo_silla.global_position + (-nodo_silla.global_transform.basis.z).normalized() * 0.62
	ctrl_pers.call("establecer_activo", true, pos_frente_silla, (nodo_silla.global_position - pos_frente_silla).normalized(), alt0_orig)
	cam_pers.set("yaw", atan2(-(nodo_silla.global_position.x - pos_frente_silla.x), -(nodo_silla.global_position.z - pos_frente_silla.z)))
	await _avanzar_cuadros(3)

	var r_sentar: Dictionary = gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(3)
	var reservado_silla := bool(sis_int.call("esta_anclaje_reservado", str(silla_info["instancia_id"]), "asiento"))
	# Verificar que un segundo individuo NO puede ocupar el mismo asiento reservado
	var cand_silla_dup := {
		"categoria": "sentarse",
		"nodo": nodo_silla,
		"instancia_id": str(silla_info["instancia_id"]),
		"catalogo_id": &"silla_01",
		"anclaje_nombre": "asiento",
		"anclaje_local": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, -0.02)),
	}
	var rechazo_segundo: Dictionary = sis_int.call("ejecutar_candidato", cid1, ctrl_pers, cand_silla_dup)
	_registrar(
		"I13",
		"Sentarse",
		bool(r_sentar.get("ok", false)) and str(gestor_ctrl.call("nombre_estado")) == "INTERACCION" and reservado_silla and not bool(rechazo_segundo.get("ok", true)),
		"estado=%s reservado=%s segundo_rechazado=%s" % [str(gestor_ctrl.call("nombre_estado")), str(reservado_silla), str(rechazo_segundo.get("motivo", ""))]
	)

	var r_levantar: Dictionary = gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(3)
	var liberado_silla := not bool(sis_int.call("esta_anclaje_reservado", str(silla_info["instancia_id"]), "asiento"))
	_registrar(
		"I14",
		"Levantarse",
		bool(r_levantar.get("ok", false)) and liberado_silla and str(gestor_ctrl.call("nombre_estado")) == "CONTROL_TERCERA_PERSONA" and ctrl_pers.activo,
		"reserva_liberada=%s estado=%s activo=%s" % [str(liberado_silla), str(gestor_ctrl.call("nombre_estado")), str(ctrl_pers.activo)]
	)

	# I15: Acostarse en cama
	var nodo_cama: Node3D = cama_info["nodo"]
	var pos_lado_cama := nodo_cama.global_position + (-nodo_cama.global_transform.basis.z).normalized() * 0.85
	ctrl_pers.call("establecer_activo", true, pos_lado_cama, (nodo_cama.global_position - pos_lado_cama).normalized(), alt0_orig)
	cam_pers.set("yaw", atan2(-(nodo_cama.global_position.x - pos_lado_cama.x), -(nodo_cama.global_position.z - pos_lado_cama.z)))
	await _avanzar_cuadros(3)
	var r_acostar: Dictionary = gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(3)
	var acostado_ok := bool(r_acostar.get("ok", false)) and str(r_acostar.get("accion", "")) == "acostarse" and str(gestor_ctrl.call("nombre_estado")) == "INTERACCION"
	gestor_ctrl.call("intentar_interaccion")
	await _avanzar_cuadros(3)
	_registrar(
		"I15",
		"Acostarse",
		acostado_ok and str(gestor_ctrl.call("nombre_estado")) == "CONTROL_TERCERA_PERSONA",
		"acostado_ok=%s recupero_pie=%s" % [str(acostado_ok), str(ctrl_pers.activo)]
	)

	# I16: Encender y apagar iluminación interior local
	var luces_fam: Dictionary = viv_fam.get("luces_por_id")
	var lid_prueba := String(luces_fam.keys()[0])
	var info_luz: Dictionary = luces_fam[lid_prueba]
	var estado_luz_antes := bool(info_luz["encendida"])
	var pos_sw_m := viv_fam.global_transform * (info_luz["pos_interruptor_local"] as Vector3)
	var pos_actor_sw := Vector3(pos_sw_m.x, viv_fam.global_position.y + GeneradorInteriorScript.ALTURA_LOSA_PB, pos_sw_m.z)
	ctrl_pers.call("establecer_activo", true, pos_actor_sw, Vector3(0.0, 0.0, -1.0), alt0_orig)
	await _avanzar_cuadros(2)
	var nuevo_luz_1 := bool(viv_fam.call("alternar_luz", lid_prueba))
	var omni_l: OmniLight3D = info_luz["nodo"]
	var cambio_1_ok := (nuevo_luz_1 != estado_luz_antes) and (omni_l.visible == nuevo_luz_1)
	var nuevo_luz_2 := bool(viv_fam.call("alternar_luz", lid_prueba))
	var cambio_2_ok := (nuevo_luz_2 == estado_luz_antes) and (omni_l.visible == nuevo_luz_2)
	_registrar(
		"I16",
		"Encender luz",
		cambio_1_ok and cambio_2_ok,
		"luz_id=%s alternancia_on_off=%s" % [lid_prueba, str(cambio_1_ok and cambio_2_ok)]
	)

	# ==================== I17: Restaurar estado tras descarga y persistencia ====================
	var pid_fam_princ := "%d_p0_puerta_principal" % eid_fam
	var pt_fam_princ: Node3D = (viv_fam.get("puertas_por_id") as Dictionary)[pid_fam_princ]
	pt_fam_princ.call("establecer_abierta", true, true)
	viv_fam.call("establecer_luz", lid_prueba, false)
	var ruta_test_json := "user://interiores_03d/test_suite_03d.json"
	var guardo_ok := bool(gestor_int.call("guardar_persistencia", {}, ruta_test_json))
	gestor_int.call("desactivar_edificio", eid_fam)
	await _avanzar_cuadros(3)
	var descargo_ok := not bool(gestor_int.call("esta_interior_activo", eid_fam))
	gestor_int.get("estados_edificios").clear()
	var cargo_res: Dictionary = gestor_int.call("cargar_persistencia", ruta_test_json)
	viv_fam = gestor_int.call("activar_edificio_inmediato", eid_fam)
	await _avanzar_cuadros(3)
	var pt_fam_rec: Node3D = (viv_fam.get("puertas_por_id") as Dictionary)[pid_fam_princ]
	var luz_fam_rec := bool(((viv_fam.get("luces_por_id") as Dictionary)[lid_prueba] as Dictionary)["encendida"])
	_registrar(
		"I17",
		"Restaurar estado",
		guardo_ok and descargo_ok and bool(cargo_res.get("ok", false)) and bool(pt_fam_rec.get("abierta")) and not luz_fam_rec,
		"guardado=%s descargado=%s puerta_restaurada=%s luz_apagada_restaurada=%s" % [str(guardo_ok), str(descargo_ok), str(pt_fam_rec.get("abierta")), str(not luz_fam_rec)]
	)

	# ==================== I18: Generación determinista ====================
	var gen := GeneradorInteriorScript.new()
	var obra_prueba := {"id": 777, "tipo": "R08", "variante": 2}
	var d_a := gen.generar(obra_prueba)
	var d_b := gen.generar(obra_prueba)
	var det_ok := (
		int(d_a["semilla"]) == int(d_b["semilla"])
		and JSON.stringify(d_a["plantas"]) == JSON.stringify(d_b["plantas"])
		and (d_a["hueco_entrepiso"] as Rect2).is_equal_approx(d_b["hueco_entrepiso"] as Rect2)
	)
	_registrar(
		"I18",
		"Generación determinista",
		det_ok,
		"semilla=%d distribuciones_identicas=%s" % [int(d_a["semilla"]), str(det_ok)]
	)

	# ==================== I19: Recorrer físicamente todas las habitaciones ====================
	# Reobtener instancia activa de `viv_peq` tras la prueba de recarga de persistencia I17
	viv_peq = gestor_int.call("activar_edificio_inmediato", eid_peq)
	# Abrir todas las puertas de `viv_peq` y caminar físicamente desde el exterior a cada habitación
	var puertas_peq_map: Dictionary = viv_peq.get("puertas_por_id")
	for pid_k: String in puertas_peq_map:
		var pn_k: Node3D = puertas_peq_map[pid_k]
		pn_k.call("establecer_abierta", true, true)
	await _avanzar_cuadros(3)

	var p_inicio_calle := viv_peq.global_transform * Vector3(p_puerta_peq.x, 0.10, z_cerco_peq + 0.90)
	ctrl_pers.call("establecer_activo", true, p_inicio_calle, dir_entrar, alt0_orig)
	await _avanzar_cuadros(3)

	# Definir ruta física continua pasando por el vano de cada puerta hacia cada habitación de `pequena_1p`
	var visitadas: Dictionary = {}
	var puertas_pl0_peq: Array = ((dist_peq["plantas"] as Array)[0] as Dictionary).get("puertas", [])
	var p_hall_peq := Vector3(p_puerta_peq.x, 0.10, 0.85)
	var waypoints_locales: Array[Vector3] = [
		Vector3(p_puerta_peq.x, 0.10, hd_peq - 0.95), # Entrada Living
		p_hall_peq, # Distribuidor central del Living
	]
	for hab_p: Dictionary in habs_peq:
		var hid_p := str(hab_p.get("id", ""))
		if hid_p == "p0_garaje" or hid_p == "p0_living":
			continue
		var r_hp: Rect2 = hab_p["rect"]
		# Buscar la puerta interior cuyo centro toca el borde de esta habitación y cruzarla perpendicularmente
		var p_vano := Vector2(p_puerta_peq.x, -0.15)
		var rot_vano := 0.0
		for pt_d: Dictionary in puertas_pl0_peq:
			if not bool(pt_d.get("es_exterior", false)):
				var pp2: Vector2 = pt_d["pos"]
				if r_hp.grow(0.25).has_point(pp2):
					p_vano = pp2
					rot_vano = absf(float(pt_d.get("rot_y", 0.0)))
					break
		if rot_vano > 0.5:
			var s_x := 1.0 if r_hp.get_center().x > p_vano.x else -1.0
			waypoints_locales.append(Vector3(p_vano.x - s_x * 0.78, 0.10, p_vano.y))
			waypoints_locales.append(Vector3(p_vano.x + s_x * 0.82, 0.10, p_vano.y))
			waypoints_locales.append(Vector3(p_vano.x - s_x * 0.78, 0.10, p_vano.y))
			waypoints_locales.append(p_hall_peq)
		else:
			var s_z := 1.0 if r_hp.get_center().y > p_vano.y else -1.0
			waypoints_locales.append(Vector3(p_vano.x, 0.10, p_vano.y - s_z * 0.78))
			waypoints_locales.append(Vector3(p_vano.x, 0.10, p_vano.y + s_z * 0.86))
			waypoints_locales.append(Vector3(p_vano.x, 0.10, p_vano.y - s_z * 0.78))
			waypoints_locales.append(p_hall_peq)

	for wp_loc: Vector3 in waypoints_locales:
		var wp_m := viv_peq.global_transform * wp_loc
		await _caminar_hacia(ctrl_pers, wp_m, false, 95, 0.42)
		var loc_act := viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position
		var p2_loc := Vector2(loc_act.x, loc_act.z)
		for hab_chk: Dictionary in habs_peq:
			if (hab_chk["rect"] as Rect2).grow(0.15).has_point(p2_loc):
				visitadas[str(hab_chk["id"])] = true

	# Recorrer también el garaje lateral si existe en `viv_peq`
	for hab_g: Dictionary in habs_peq:
		if str(hab_g.get("id", "")) == "p0_garaje":
			var cg := (hab_g["rect"] as Rect2).get_center()
			var p_afuera_g := viv_peq.global_transform * Vector3(cg.x, 0.10, hd_peq + 1.15)
			ctrl_pers.call("establecer_activo", true, p_afuera_g, dir_entrar, alt0_orig)
			await _avanzar_cuadros(2)
			await _caminar_hacia(ctrl_pers, viv_peq.global_transform * Vector3(cg.x, 0.10, cg.y), false, 95, 0.45)
			var loc_g := viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position
			if (hab_g["rect"] as Rect2).grow(0.15).has_point(Vector2(loc_g.x, loc_g.z)):
				visitadas["p0_garaje"] = true

	_registrar(
		"I19",
		"Recorrer todas las habitaciones",
		visitadas.size() == habs_peq.size(),
		"habitaciones_visitadas=%d/%d (%s)" % [visitadas.size(), habs_peq.size(), ",".join(visitadas.keys())]
	)

	# ==================== I20: Entrar y salir repetidamente ====================
	var ciclos_ok := 0
	var p_ext_ciclo := viv_peq.global_transform * Vector3(p_puerta_peq.x, 0.10, hd_peq + 1.10)
	var p_int_ciclo := viv_peq.global_transform * Vector3(p_puerta_peq.x, 0.10, hd_peq - 1.10)
	ctrl_pers.call("establecer_activo", true, p_ext_ciclo, dir_entrar, alt0_orig)
	await _avanzar_cuadros(2)

	for _ciclo in 5:
		var r_in := await _caminar_hacia(ctrl_pers, p_int_ciclo, false, 95, 0.35)
		var z_in := (viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position).z
		var r_out := await _caminar_hacia(ctrl_pers, p_ext_ciclo, false, 95, 0.35)
		var z_out := (viv_peq.global_transform.affine_inverse() * ctrl_pers.global_position).z
		if r_in < 0.45 and z_in < hd_peq - 0.55 and r_out < 0.45 and z_out > hd_peq + 0.55:
			ciclos_ok += 1

	_registrar(
		"I20",
		"Entrar y salir repetidamente",
		ciclos_ok == 5 and int(adapt_pob.call("contar_nodos_visuales_de", cid0)) == 1,
		"ciclos_completados=%d/5 sin_duplicados=%s" % [ciclos_ok, str(int(adapt_pob.call("contar_nodos_visuales_de", cid0)) == 1)]
	)

	# Liberar limpiamente antes de cerrar el árbol para verificar 0 fugas de RIDs/nodos
	gestor_ctrl.call("abandonar_control", true)
	await _avanzar_cuadros(4)
	barrio.queue_free()
	await _avanzar_cuadros(4)

	print("=========================================================")
	print("RESUMEN SUITE SPRINT 03D: %d/%d PASS (%d FAIL)" % [_resultados.size() - _fallos, _resultados.size(), _fallos])
	print("=========================================================")
	quit(1 if _fallos > 0 else 0)


static func _contar_desbordes_mobiliario(viviendas: Array, adapt_mob: RefCounted) -> int:
	var desbordes := 0
	for viv_v: Variant in viviendas:
		if not (viv_v is Node3D) or viv_v == null:
			continue
		var viv := viv_v as Node3D
		var dist: Dictionary = viv.get("distribucion")
		for pl: Dictionary in dist.get("plantas", []):
			var rect_total := Rect2()
			var primero := true
			for h: Dictionary in pl.get("habitaciones", []):
				var rh: Rect2 = h["rect"]
				if primero:
					rect_total = rh
					primero = false
				else:
					rect_total = rect_total.merge(rh)
			var limite := rect_total.grow(0.02)
			for mb: Dictionary in pl.get("muebles", []):
				var cid: StringName = mb["id"]
				var huella: Vector2 = adapt_mob.call("huella_de", cid)
				var rot := float(mb.get("rot_y", 0.0))
				var c := absf(cos(rot))
				var s := absf(sin(rot))
				var ext := Vector2(c * huella.x + s * huella.y, s * huella.x + c * huella.y) * 0.5
				var pos: Vector2 = mb["pos"]
				var caja := Rect2(pos - ext, ext * 2.0)
				if not limite.encloses(caja):
					desbordes += 1
	return desbordes
