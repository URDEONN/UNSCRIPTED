extends SceneTree
## Fase 9: Validación integral de los 4 escenarios obligatorios:
## A) Barrio residencial chileno (12 tipologías, garajes laterales, veredas, señales, tráfico distribuido)
## B) Intersecciones reguladas (4 vías, T, unidireccional, PARE, CEDA, resalto, vel_max, no_virar, semáforo)
## C) Sector rural (cabañas R01, caminos de tierra sin veredas/demarcaciones, carretera principal, parcela R10)
## D) Prueba de estrés (>=100 viviendas, equipamiento, guardado/carga Formato 4, bloqueo de demolición)

const Mapa = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")
const RedPeatonal = preload("res://simulation/urbanismo/red_peatonal.gd")
const Mundo = preload("res://core/persistence/mundo.gd")

var fallos := 0

func ok(cond: bool, msg: String) -> void:
	if cond:
		print("OK ", msg)
	else:
		fallos += 1
		push_error("FALLO: " + msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _via(c: Ciudad, a: Vector2, b: Vector2, tipo := "Calle", perfil := "doble") -> int:
	var v := c.trazar(a, b, tipo, Vector2.INF, false, perfil)
	if v.get("error", "") == "" and c.confirmar(v):
		return int(v.id)
	return -1

func _edif(c: Ciudad, tipo: String, p: Vector2) -> int:
	var o := c.proponer(tipo, p, 0.0)
	if o.has("id") and o.get("error", "") == "" and c.confirmar(o):
		return int(o.id)
	return -1

func _ejecutar() -> void:
	escenario_a_barrio()
	escenario_b_intersecciones()
	escenario_c_rural()
	escenario_d_estres()
	print("URBANISMO_INTEGRAL_OK" if fallos == 0 else "URBANISMO_INTEGRAL_FALLOS %d" % fallos)
	quit(1 if fallos > 0 else 0)

func escenario_a_barrio() -> void:
	print("--- ESCENARIO A: Barrio residencial chileno ---")
	var mapa := Mapa.new(777, Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var s_l := mapa.via.get_closest_offset(Vector3(-42.0, 0.0, 120.0))
	var p_l := mapa.eje(s_l)
	var s_r := mapa.via.get_closest_offset(Vector3(42.0, 0.0, 120.0))
	var p_r := mapa.eje(s_r)
	var yb: float = maxf(p_l.z, p_r.z) + 22.0
	var v1 := _via(c, Vector2(-42.0, yb - 110.0), Vector2(-42.0, yb + 12.0))
	var v2 := _via(c, Vector2(42.0, yb - 110.0), Vector2(42.0, yb + 12.0))
	_via(c, Vector2(-42.0, yb - 110.0), Vector2(42.0, yb - 110.0))
	var v_int1 := _via(c, Vector2(-42.0, yb - 74.0), Vector2(42.0, yb - 74.0))
	var v_int2 := _via(c, Vector2(-42.0, yb - 38.0), Vector2(42.0, yb - 38.0))
	c.configurar_acera(v1, {lado = "ambos", ancho = 1.5, franja_verde = true})
	c.configurar_acera(v2, {lado = "ambos", ancho = 1.5, franja_verde = true})
	var mob_n := c.equipar_via(v1) + c.equipar_via(v_int1)
	ok(mob_n > 0, "mobiliario automático colocado en veredas (%d)" % mob_n)

	var colocadas := {}
	var tipos := CatEdif.VIVIENDAS
	var idx := 0
	for fy in [yb - 110.0, yb - 74.0, yb - 38.0]:
		for fx in [-24.0, -8.0, 8.0, 24.0]:
			var tipo: String = tipos[idx % tipos.size()]
			var eid := _edif(c, tipo, Vector2(fx, fy + 13.5))
			if eid > 0:
				colocadas[tipo] = eid
			idx += 1
	c.avanzar(21.0)
	ok(CatEdif.VIVIENDAS.size() == 12, "catálogo tiene 12 tipologías residenciales")
	# Verificar que R01 tiene garaje estrictamente lateral (|lx| > tam.x * 0.5).
	var p_r01_der := CatEdif.plazas_locales("R01", 0)
	var p_r01_izq := CatEdif.plazas_locales("R01", 1)
	ok(p_r01_der.size() == 1 and float(p_r01_der[0].lx) > 4.0, "R01 variante par tiene garaje lateral derecho")
	ok(p_r01_izq.size() == 1 and float(p_r01_izq[0].lx) < -4.0, "R01 variante impar tiene garaje lateral izquierdo")
	var rp := RedPeatonal.new()
	rp.reconstruir(c)
	var rp_res := rp.resumen()
	ok(int(rp_res.nodos) > 0 and int(rp_res.accesos_edificio) > 0, "red peatonal lista (%s)" % str(rp_res))

	var t := Transito.new(mapa, 32)
	t.desvio = Desvio.new(c)
	for i in 300 * 30:
		t.avanzar(Transito.PASO, 12.0)
	var m: Dictionary = t.desvio.metricas_demanda_trafico()
	var mr: Dictionary = t.desvio.metricas_recuperacion()
	ok(int(m.trafico_por_via.size()) >= 3, "tráfico distribuido en múltiples vías (%s)" % str(m.trafico_por_via))
	ok(int(mr.bloqueos_irrecuperables) == 0, "sin bloqueos permanentes en Escenario A")
	# Verificar límites geométricos: mobiliario fuera de todas las calzadas y lejos de cruces.
	var mob_malos := 0
	for m_item: Dictionary in c.mobiliario.values():
		if not c.punto_libre_de_calzadas(m_item.p, 0.40):
			mob_malos += 1
		if str(m_item.tipo) != "letrero_calle":
			for k: Vector2i in c.nodos:
				if (m_item.p as Vector2).distance_to(Vector2(k.x, k.y)) < 5.5:
					mob_malos += 1
					break
	ok(mob_malos == 0, "mobiliario automático fuera de calzadas y esquinas (fallos=%d)" % mob_malos)
	# Verificar que existen los PNG 3D reales generados por PreviewLab.
	var faltan_png: Array[String] = []
	for tipo_v: String in CatEdif.VIVIENDAS:
		if not FileAccess.file_exists("res://ui/previews/" + tipo_v + "_0.png"):
			faltan_png.append(tipo_v + "_0.png")
	for clave_e: String in ["ctrl_semaforo", "ctrl_pare", "sig_resalto", "mob_farol", "mob_paradero"]:
		if not FileAccess.file_exists("res://ui/previews/" + clave_e + ".png"):
			faltan_png.append(clave_e + ".png")
	ok(faltan_png.is_empty(), "miniaturas 3D PreviewLab presentes (faltan=%s)" % str(faltan_png))
	# Validar catálogo ampliado: 8 comercios, 10 servicios, 18 mobiliario y pavimentos.
	var arq_t = preload("res://world/urbanismo/arquitectura.gd").new()
	var faltan_cat: Array[String] = []
	for tc_id: String in CatEdif.COMERCIOS:
		var m_c: ArrayMesh = arq_t.modelo(tc_id, 5, 0)
		if m_c == null or m_c.get_surface_count() == 0 or not FileAccess.file_exists("res://ui/previews/" + tc_id + "_0.png"):
			faltan_cat.append(tc_id)
	for ts_id: String in CatEdif.SERVICIOS:
		var m_s: ArrayMesh = arq_t.modelo(ts_id, 5, 0)
		var falta_png := Ciudad.MODELOS.has(ts_id) and not FileAccess.file_exists("res://ui/previews/" + ts_id + "_0.png")
		if m_s == null or m_s.get_surface_count() == 0 or falta_png:
			faltan_cat.append(ts_id)
	ok(CatEdif.COMERCIOS.size() == 8 and CatEdif.SERVICIOS.size() >= 10 and faltan_cat.is_empty(), "catálogo comercio/servicios válido (faltan=%s)" % str(faltan_cat))
	var mob_t = preload("res://world/urbanismo/mobiliario.gd").new()
	var faltan_mob: Array[String] = []
	for tm_id: String in Ciudad.TIPOS_MOBILIARIO:
		var m_m: ArrayMesh = mob_t._malla(tm_id)
		if m_m == null or m_m.get_surface_count() == 0 or not FileAccess.file_exists("res://ui/previews/mob_" + tm_id + ".png"):
			faltan_mob.append(tm_id)
	mob_t.free()
	ok(Ciudad.TIPOS_MOBILIARIO.size() == 18 and faltan_mob.is_empty(), "catálogo 18 mobiliarios válido (faltan=%s)" % str(faltan_mob))
	# Validar herramienta de pavimentación real sobre terreno (redondo/cuadrado, 1 m, textura R8).
	var p_libre := Vector2(-20.0, yb - 56.0)
	var n_red := c.pintar_pavimento(p_libre, 5.0, "adoquin", "redondo")
	var n_cua := c.pintar_pavimento(p_libre + Vector2(16.0, 0.0), 5.0, "asfalto", "cuadrado")
	var sup_v = preload("res://world/terrain/superficie.gd").new()
	sup_v.construir(mapa)
	sup_v.actualizar_pavimentos(c.pavimentos)
	var usa_pav: bool = bool(sup_v.material.get_shader_parameter("usar_pavimento"))
	sup_v.free()
	var n_borrados := c.pintar_pavimento(p_libre + Vector2(16.0, 0.0), 5.0, "quitar", "cuadrado")
	ok(n_red > 0 and n_cua > n_red and n_borrados == n_cua and usa_pav, "pavimentación real 1 m redondo/cuadrado en superficie (%d/%d/%d, shader=%s)" % [n_red, n_cua, n_borrados, str(usa_pav)])
	# Validar maniobra de estacionamiento en reversa C1-continua (sin salto de 180°).
	var est_t = preload("res://simulation/urbanismo/estacionamiento.gd").new()
	var pl_t := {punto = Vector2(10.0, -5.0), dir = Vector2(0.0, -1.0)}
	var c_sal: Curve2D = est_t.construir_maniobra_salida(pl_t, Vector2(8.0, 1.5), Vector2(1.0, 0.0))
	var v_sal = preload("res://simulation/urbanismo/viaje.gd").new(0, [], c.red, mapa, 4.5, 2.7)
	v_sal.fase_est = "saliendo"
	v_sal.curva_est = c_sal
	v_sal.dist_est = 0.0
	v_sal.actualizar()
	var ang_ini := rad_to_deg(v_sal.direccion.angle_to(pl_t.dir))
	v_sal.dist_est = c_sal.get_baked_length()
	v_sal.actualizar()
	var ang_fin := rad_to_deg(v_sal.direccion.angle_to(Vector2(1.0, 0.0)))
	ok(absf(ang_ini) < 5.0 and absf(ang_fin) < 5.0, "maniobra salida en reversa continua sin salto 180° (ini=%.1f° fin=%.1f°)" % [ang_ini, ang_fin])

func escenario_b_intersecciones() -> void:
	print("--- ESCENARIO B: Intersecciones reguladas y semáforos ---")
	var mapa := Mapa.new(777, Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var va := _via(c, Vector2(0.0, 20.0), Vector2(0.0, 180.0))
	var vb := _via(c, Vector2(-70.0, 100.0), Vector2(70.0, 100.0))
	var vc := _via(c, Vector2(70.0, 100.0), Vector2(130.0, 100.0), "Calle", "unica")
	ok(va > 0 and vb > 0 and vc > 0, "red con cruce de 4 vías, T y calle unidireccional")

	var nodo_cruce := Vector2i(0, 100)
	ok(c.configurar_cruce(nodo_cruce, {tipo = "semaforo", ciclo = 37.0}), "semáforo instalado en cruce central")
	var ctrl := ControlTrafico.new()
	var cr: Dictionary = c.red.cruces.get(nodo_cruce, {})
	ok(cr.has("entradas") and cr.entradas.size() >= 2, "cruce central tiene >= 2 entradas")
	if cr.has("entradas") and cr.entradas.size() >= 2:
		var l_a := str(cr.entradas[0])
		var l_b := str(cr.entradas[1])
		# Verificar ausencia de verdes conflictivos en cualquier segundo de un ciclo completo.
		var conflicto_verde := false
		var vio_verde := false
		var vio_rojo := false
		var vio_amarillo := false
		for sec in 40:
			var ea := ctrl.estado_luz(c, nodo_cruce, l_a, float(sec))
			var eb := ctrl.estado_luz(c, nodo_cruce, l_b, float(sec))
			if ea == "verde": vio_verde = true
			if ea == "amarillo": vio_amarillo = true
			if ea == "rojo": vio_rojo = true
			# Dos carriles perpendiculares jamás pueden estar ambos en verde.
			var da: Vector2 = (c.red.carriles[l_a].eje.sample_baked(c.red.carriles[l_a].largo) - c.red.carriles[l_a].eje.sample_baked(0.0)).normalized()
			var db: Vector2 = (c.red.carriles[l_b].eje.sample_baked(c.red.carriles[l_b].largo) - c.red.carriles[l_b].eje.sample_baked(0.0)).normalized()
			if absf(da.dot(db)) < 0.72 and ea == "verde" and eb == "verde":
				conflicto_verde = true
		ok(vio_verde and vio_amarillo and vio_rojo, "semáforo cicla verde/amarillo/rojo")
		ok(not conflicto_verde, "sin fases verdes conflictivas simultáneas")

	# Verificar señales CONASET: PARE, vel_max, resalto, no_virar (ubicadas en acera x=4.0, fuera de calzada 3.4 m).
	var s_pare := c.colocar_senal("pare", Vector2(4.0, 92.0), 0.0, va)
	var s_vel := c.colocar_senal("vel_max", Vector2(4.0, 60.0), 0.0, va, 30)
	var s_res := c.colocar_senal("resalto", Vector2(0.0, 72.0), 0.0, va)
	var s_nov := c.colocar_senal("no_virar_izq", Vector2(4.0, 108.0), 0.0, va)
	ok(not s_pare.is_empty() and not s_vel.is_empty() and not s_res.is_empty() and not s_nov.is_empty(), "señales CONASET colocadas")
	var lim_r := ctrl.limite_velocidad(c, Vector2(0.0, 72.0), va, 15.0)
	var lim_v := ctrl.limite_velocidad(c, Vector2(0.0, 58.0), va, 15.0)
	ok(lim_r <= 4.3, "resalto reduce velocidad a <= 15 km/h (%.2f m/s)" % lim_r)
	ok(lim_v <= 8.5, "vel_max 30 limita velocidad a <= 30 km/h (%.2f m/s)" % lim_v)
	ok(ControlTrafico.giro_prohibido(c, Vector2(0, 1), Vector2(1, 0), nodo_cruce), "no_virar_izq detecta giro prohibido")

	# Verificar detención completa ante PARE y posterior paso.
	c.quitar_senal(int(s_nov.id))
	c.configurar_cruce(nodo_cruce, {tipo = "pare"})
	var ev_stop := ctrl.evaluar_cruce(c, 99, nodo_cruce, "", va, 2.0, 0.0, 0.5, 0.0)
	ok(bool(ev_stop.detener) and str(ev_stop.motivo) == "PARE", "PARE exige detención inicial")
	ctrl.evaluar_cruce(c, 99, nodo_cruce, "", va, 2.0, 0.0, 0.5, 0.5)
	var ev_go := ctrl.evaluar_cruce(c, 99, nodo_cruce, "", va, 2.0, 0.0, 0.5, 1.0)
	ok(not bool(ev_go.detener) or ctrl.detenciones_pare > 0, "PARE contabiliza detención real")
	# Verificar postes de semáforo/PARE estrictamente fuera de todas las calzadas y cebras de ancho completo.
	c.configurar_cruce(nodo_cruce, {tipo = "semaforo", ciclo = 37.0})
	var sen_v = preload("res://world/urbanismo/senaletica.gd").new()
	sen_v.reconstruir(c)
	var postes := sen_v.posiciones_postes()
	var postes_en_calzada := 0
	for pp: Vector2 in postes:
		if not c.punto_libre_de_calzadas(pp, 0.40):
			postes_en_calzada += 1
			push_warning("Poste en calzada: " + str(pp))
	ok(not postes.is_empty() and postes_en_calzada == 0, "postes de semáforo/señales fuera de calzadas (total=%d en_calzada=%d)" % [postes.size(), postes_en_calzada])
	sen_v.free()
	var dem_v = preload("res://world/urbanismo/demarcaciones.gd").new()
	dem_v.reconstruir(c)
	var cebras := dem_v.cebras_info()
	var cebras_angostas := 0
	for cb: Dictionary in cebras:
		var ancho_total_pintado: float = float(cb.ancho_franjas) + 0.38
		if ancho_total_pintado < float(cb.calzada) * 0.72:
			cebras_angostas += 1
			push_warning("Cebra angosta: " + str(cb))
	ok(not cebras.is_empty() and cebras_angostas == 0, "pasos de cebra de ancho completo (total=%d angostas=%d)" % [cebras.size(), cebras_angostas])
	dem_v.free()

func escenario_c_rural() -> void:
	print("--- ESCENARIO C: Sector rural ---")
	var mapa := Mapa.new(777, Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var v_tierra := _via(c, Vector2(0.0, 20.0), Vector2(95.0, 20.0), "Tierra", "doble")
	ok(v_tierra > 0, "camino de tierra creado")
	var cfg_t: Dictionary = c.vias[v_tierra].acera_cfg
	ok(str(cfg_t.lado) == "ninguno", "camino de tierra NO genera vereda automática")
	var id_r01 := _edif(c, "R01", Vector2(28.0, 6.0))
	var id_r10 := _edif(c, "R10", Vector2(62.0, 6.0))
	ok(id_r01 > 0 or id_r10 > 0, "viviendas rurales colocadas junto a camino de tierra")

func escenario_d_estres() -> void:
	print("--- ESCENARIO D: Estrés (>=100 viviendas + guardado/carga Formato 4) ---")
	var mapa := Mapa.new(37127, Mapa.TRAVESIA)
	var c := Ciudad.new(mapa)
	# Crear malla de múltiples manzanas en el sector despejado.
	var s_c := mapa.via.get_closest_offset(Vector3(0.0, 0.0, 0.0))
	var pc := mapa.eje(s_c)
	var x0: float = clampf(pc.x - 140.0, -210.0, 0.0)
	var y0: float = clampf(pc.z - 175.0, -220.0, 0.0)
	var calles_h: Array[int] = []
	for iy in 5:
		var y := y0 + float(iy) * 38.0
		var idh := _via(c, Vector2(x0, y), Vector2(x0 + 220.0, y))
		if idh > 0: calles_h.append(idh)
	var calles_v: Array[int] = []
	for ix in 4:
		var x := x0 + float(ix) * 70.0
		var idv := _via(c, Vector2(x, y0), Vector2(x, y0 + 152.0))
		if idv > 0: calles_v.append(idv)

	# Poblar viviendas variadas directamente (simulando carga de ciudad masiva >= 100 casas).
	var tipos := CatEdif.VIVIENDAS
	var vivs := 0
	for iy in 5:
		for ix in 22:
			var tipo: String = tipos[(iy * 22 + ix) % tipos.size()]
			var px := x0 + 10.0 + float(ix) * 9.5
			var py := y0 + float(iy) * 38.0 + 12.0
			var o := c.proponer(tipo, Vector2(px, py), 0.0, false)
			o.error = ""
			o.etapa = 5
			if c.confirmar(o):
				vivs += 1
	ok(vivs >= 100, "estrés: >= 100 viviendas construidas (%d)" % vivs)
	if not calles_h.is_empty():
		c.equipar_via(calles_h[0])
		c.configurar_acera(calles_h[0], {lado = "derecha", ancho = 1.8, franja_verde = true})
	c.colocar_senal("pare", Vector2(x0 + 4.0, y0 + 4.0), 0.0, calles_h[0] if not calles_h.is_empty() else -1)
	c.configurar_cruce(Vector2i(roundi(x0), roundi(y0)), {tipo = "semaforo", ciclo = 37.0})

	# Verificar persistencia Formato 4 (variante, zona, acera_cfg, controles_cruce, senales, mobiliario).
	var mundo_p := Mundo.new()
	var n_senales_antes := c.senales.size()
	var n_mob_antes := c.mobiliario.size()
	var n_ctrl_antes := c.controles_cruce.size()
	var datos_ser := {
		controles_cruce = mundo_p._guardar_controles(c),
		senales = mundo_p._guardar_senales(c),
		mobiliario = mundo_p._guardar_mobiliario(c),
		pavimentos = mundo_p._guardar_pavimentos(c),
		pavimentos_paso = Ciudad.PASO_PAVIMENTO,
	}
	var c2 := Ciudad.new(mapa)
	mundo_p._cargar_extras(datos_ser, c2)
	ok(c2.senales.size() == n_senales_antes and n_senales_antes > 0, "persistencia conserva señales CONASET (%d)" % c2.senales.size())
	ok(c2.mobiliario.size() == n_mob_antes and n_mob_antes > 0, "persistencia conserva mobiliario (%d)" % c2.mobiliario.size())
	ok(c2.controles_cruce.size() == n_ctrl_antes and n_ctrl_antes > 0, "persistencia conserva controles de cruce (%d)" % c2.controles_cruce.size())
	ok(c2.pavimentos.size() == c.pavimentos.size(), "persistencia conserva pavimentos (%d)" % c2.pavimentos.size())
	# Retrocompatibilidad: si un guardado antiguo no tiene pavimentos_paso (era 2 m), se expande a 1 m.
	var c_old := Ciudad.new(mapa)
	mundo_p._cargar_extras({pavimentos = [[1, 2, "maicillo"]]}, c_old)
	ok(c_old.pavimentos.size() == 4, "persistencia expande pavimentos antiguos 2 m -> 1 m (%d)" % c_old.pavimentos.size())

	# Verificar bloqueo de demolición de vía ocupada.
	var t := Transito.new(mapa, 32)
	var d := Desvio.new(c)
	t.desvio = d
	if not calles_v.is_empty():
		var via_id := calles_v[0]
		var v_via: Dictionary = c.vias[via_id]
		var pt_via: Vector2 = v_via.curva.sample_baked(v_via.largo * 0.5)
		var viaje_f = preload("res://simulation/urbanismo/viaje.gd").new(0, [], c.red, mapa, 4.5, 2.7)
		viaje_f.punto = pt_via
		viaje_f.direccion = Vector2.RIGHT
		d.urbanos[0] = viaje_f
		ok(d.ocupada(via_id), "detección de vía ocupada activa")
		c.demoler(via_id)
		ok(c.vias.has(via_id), "bloqueo de demolición impide borrar vía ocupada")
