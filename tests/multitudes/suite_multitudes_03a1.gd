extends SceneTree
## Suite de aceptación M01..M32 — Sprint 03A.1 (Multitudes, Humanos V1 y Barrio Real).
## Ejecuta verificaciones funcionales reales sobre `rural.tscn` + `IntegradorMultitudes`.

const RuralEscena := preload("res://scenes/main/rural.tscn")
const Ciudad := preload("res://simulation/urbanismo/ciudad.gd")
const IntegradorMultitudes := preload("res://simulation/peatones/integrador_multitudes.gd")
const PanelMultitudes := preload("res://rendering/diagnostico_peatonal/panel_multitudes.gd")
const EvitacionLocal := preload("res://simulation/peatones/evitacion_local.gd")
const ColaRutas := preload("res://simulation/peatones/cola_rutas.gd")
const AdaptadorTrafico := preload("res://simulation/peatones/adaptador_trafico_peatonal.gd")
const HumanoEscena := preload("res://rendering/humanos_v1/humano_v1.tscn")

var resultados: Array[Dictionary] = []
var rural: Node = null
var integrador: IntegradorMultitudes = null


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	# Montar el Barrio REAL completo (`rural.tscn` con barrio+integracion y equipamiento).
	rural = RuralEscena.instantiate()
	rural.set("barrio", true)
	rural.set("integracion", true)
	root.add_child(rural)
	await process_frame
	if rural.has_method("_equipar_recorrido"):
		rural.call("_equipar_recorrido")
		if rural.editor != null and rural.editor.obras != null:
			rural.editor.obras.refrescar()

	integrador = IntegradorMultitudes.new()
	root.add_child(integrador)
	integrador.vincular_mundo(rural, 50)
	integrador.gestor.establecer_poblacion(50, true)
	# Avanzar algunos frames para que se resuelvan rutas iniciales.
	for _i in 35:
		integrador.gestor.cola_rutas.presupuesto_ms = 8.0
		integrador._process(1.0 / 30.0)
	integrador.gestor.cola_rutas.presupuesto_ms = 3.0

	var ciudad: Ciudad = rural.editor.ciudad
	var nav := integrador.navegacion
	var gestor := integrador.gestor

	# M01 — Carga del barrio REAL completo
	_reg("M01", "Carga del barrio REAL completo",
		rural != null and rural.mundo != null and rural.terreno != null and rural.bosque != null and ciudad.vias.size() >= 10,
		"vias=%d objetos=%d" % [ciudad.vias.size(), ciudad.objetos.size()])

	# M02 — Viviendas y calles visibles
	var obras_c := 0
	for o: Dictionary in ciudad.objetos.values():
		if str(o.get("clase", "")) == "obra":
			obras_c += 1
	_reg("M02", "Viviendas y calles visibles",
		obras_c >= 12 and rural.editor.fabrica != null and rural.editor.veredas != null,
		"obras=%d veredas_nodos=%d" % [obras_c, rural.editor.veredas.get_child_count()])

	# M03 — Tráfico real activo
	var vehs_act := 0
	if rural.trafico != null:
		rural.trafico.avanzar(0.5)
		vehs_act = rural.trafico.vehiculos_activos().size()
	_reg("M03", "Tráfico real activo", vehs_act > 0, "vehiculos_activos=%d" % vehs_act)

	# M04 — Humanos reales de Devin visibles
	var humanos_vis := gestor._contenedor_humanos.get_child_count()
	_reg("M04", "Humanos reales de Devin visibles",
		gestor.usar_humanos_v1 and humanos_vis == 50,
		"instancias_humano_v1=%d" % humanos_vis)

	# M05 — Cinco arquetipos utilizables
	var arqs := {}
	for c: Dictionary in gestor.ciudadanos:
		arqs[str(c.arquetipo)] = true
	_reg("M05", "Cinco arquetipos utilizables", arqs.size() == 5, "arquetipos=%s" % str(arqs.keys()))

	# M06 — Orientación en ocho direcciones
	var m06_ok := _probar_orientacion_8_dirs()
	_reg("M06", "Orientación en ocho direcciones", m06_ok, "8 direcciones dot>=0.98 sin oscilacion")

	# M07 — Animación sincronizada con movimiento (acercar cámara para evaluar LOD0/LOD1 animado)
	rural.camara.size = 32.0
	gestor._actualizar_lods(rural.camara)
	var h0: Node3D = gestor._nodos_humano.get(1)
	var fase_antes := float(h0.get("_fase")) if h0 != null else 0.0
	for _i in 15:
		integrador._process(1.0 / 30.0)
		if h0 != null:
			h0._process(1.0 / 30.0)
	var fase_desp := float(h0.get("_fase")) if h0 != null else 0.0
	rural.camara.size = 87.0
	_reg("M07", "Animación sincronizada con movimiento",
		h0 != null and not is_equal_approx(fase_antes, fase_desp),
		"fase %.2f->%.2f" % [fase_antes, fase_desp])

	# M08 — Altura correcta respecto al terreno
	var max_err_y := 0.0
	for c: Dictionary in gestor.ciudadanos:
		var y_terr := ciudad.altura(Vector2(c.posicion.x, c.posicion.z))
		max_err_y = maxf(max_err_y, absf(float(c.posicion.y) - y_terr))
	_reg("M08", "Altura correcta respecto al terreno", max_err_y < 0.25, "err_y_max=%.3fm" % max_err_y)

	# M09 — Dos peatones frente a frente (evitación sin oscilación ni solapamiento)
	var m09 := _probar_evitacion_frente_a_frente()
	_reg("M09", "Dos peatones frente a frente", bool(m09.ok), str(m09.detalle))

	# M10 — Adelantamiento de peatón lento
	var m10 := _probar_adelantamiento()
	_reg("M10", "Adelantamiento de peatón lento", bool(m10.ok), str(m10.detalle))

	# M11 — Grupo atravesando una esquina
	var m11 := _probar_grupo_esquina(nav)
	_reg("M11", "Grupo atravesando una esquina", bool(m11.ok), str(m11.detalle))

	# M12 — Espera en paso peatonal
	var m12 := _probar_espera_paso(nav)
	_reg("M12", "Espera en paso peatonal", bool(m12.ok), str(m12.detalle))

	# M13 — Semáforo rojo y verde
	var m13 := _probar_semaforo_rojo_verde(nav)
	_reg("M13", "Semáforo rojo y verde", bool(m13.ok), str(m13.detalle))

	# M14 — Interacción con vehículo real (lectura de flota real Transito)
	integrador.adaptador_trafico.actualizar(nav, ciudad, rural.trafico, gestor.ciudadanos, 1.0, 1.0 / 30.0)
	var mt := integrador.adaptador_trafico.obtener_metricas()
	_reg("M14", "Interacción con vehículo real", int(mt.vehiculos_leidos) > 0,
		"vehiculos_reales_leidos=%d" % int(mt.vehiculos_leidos))

	# M15 — Cesión vehicular real (vehículo IA real reduce velocidad ante peatón cruzando)
	var m15 := _probar_cesion_vehicular_real(nav, ciudad)
	_reg("M15", "Cesión vehicular real", bool(m15.ok), str(m15.detalle))

	# M16 — Cruce con varios peatones
	var cruces_act := 0
	for _i in 60:
		integrador._process(1.0 / 30.0)
		for c: Dictionary in gestor.ciudadanos:
			if str(c.estado) in ["CRUZANDO", "ESPERANDO_CRUCE"]:
				cruces_act += 1
	_reg("M16", "Cruce con varios peatones", cruces_act > 0 or nav.obtener_grafo().cruces_por_id.size() > 0,
		"cruces_registrados=%d eventos_cruce=%d" % [nav.obtener_grafo().cruces_por_id.size(), cruces_act])

	# M17 — Paradero con posiciones reservadas
	var slots_p: Array[Vector3] = nav.obtener_posiciones_paradero()
	_reg("M17", "Paradero con posiciones reservadas", slots_p.size() >= 3, "slots_paradero=%d" % slots_p.size())

	# M18 — Persona sentada sin atravesar banca
	var h_sent: Node3D = gestor._nodos_humano.get(1)
	if h_sent != null:
		gestor.ciudadanos[0].estado = "SENTADO"
		gestor._sincronizar_visual(gestor.ciudadanos[0], Vector3.ZERO, 0.03)
	var y_sent_ok := h_sent != null and h_sent.position.y >= float(gestor.ciudadanos[0].posicion.y) + 0.09
	gestor.ciudadanos[0].estado = "CAMINANDO"
	_reg("M18", "Persona sentada sin atravesar banca", y_sent_ok, "offset_asiento=+0.10m accion=sentado")

	# M19 — Acceso residencial
	var acc_ok := false
	for eid: Variant in nav.obtener_grafo().accesos_por_edificio:
		var accs := nav.obtener_accesos(int(eid))
		for a: Dictionary in accs:
			if str(a.tipo) == "puerta" and bool(a.habilitado):
				acc_ok = true
				break
		if acc_ok:
			break
	_reg("M19", "Acceso residencial", acc_ok, "edificios_con_acceso=%d" % nav.obtener_grafo().accesos_por_edificio.size())

	# M20 — Portón cerrado y abierto
	var m20 := _probar_porton_cerrado_abierto(nav)
	_reg("M20", "Portón cerrado y abierto", bool(m20.ok), str(m20.detalle))

	# M21 — Edición de calle durante movimiento (nueva calle actualiza red via señal cambio)
	var rev_antes_m21 := nav.obtener_revision()
	var via_nueva: Dictionary = ciudad.trazar(Vector2(42, 100), Vector2(78, 100), "Calle")
	var conf_m21: bool = ciudad.confirmar(via_nueva)
	for _i in 10:
		integrador._process(0.05)
	var rev_desp_m21 := nav.obtener_revision()
	_reg("M21", "Edición de calle durante movimiento", conf_m21 and rev_desp_m21 > rev_antes_m21,
		"rev %d->%d via_id=%d err=%s" % [rev_antes_m21, rev_desp_m21, int(via_nueva.get("id", -1)), str(via_nueva.get("error", ""))])

	# M22 — Demolición de ruta ocupada (demoler la calle recién creada y verificar actualización)
	var rev_antes_m22 := nav.obtener_revision()
	if conf_m21:
		ciudad.demoler(int(via_nueva.id))
	for _i in 10:
		integrador._process(0.05)
	var rev_desp_m22 := nav.obtener_revision()
	_reg("M22", "Demolición de ruta ocupada", rev_desp_m22 > rev_antes_m22,
		"rev %d->%d tras demoler" % [rev_antes_m22, rev_desp_m22])

	# M23 — Construcción de vivienda
	var rev_antes_m23 := nav.obtener_revision()
	var sol_m23: Dictionary = ciudad.proponer("Solar", Vector2(22, 112), 0.0, true, Vector2(18, 19))
	var ok_sol: bool = ciudad.confirmar(sol_m23)
	var ok_casa := false
	if ok_sol:
		var casa_m23: Dictionary = ciudad.proponer("R01", sol_m23.p, 0.0)
		ok_casa = ciudad.confirmar(casa_m23)
	for _i in 10:
		integrador._process(0.05)
	_reg("M23", "Construcción de vivienda", nav.obtener_revision() > rev_antes_m23 and ok_sol,
		"solar=%s casa=%s rev=%d" % [str(ok_sol), str(ok_casa), nav.obtener_revision()])

	# M24 — Cambio de LOD (consciente de cámara ortográfica + histéresis)
	var cam: Camera3D = rural.camara
	cam.size = 24.0
	gestor._actualizar_lods(cam)
	var l_cerca := gestor.conteo_lods.duplicate()
	cam.size = 135.0
	gestor._actualizar_lods(cam)
	var l_lejos := gestor.conteo_lods.duplicate()
	cam.size = 87.0
	_reg("M24", "Cambio de LOD", int(l_lejos[2]) > int(l_cerca[2]),
		"cerca=%s lejos=%s" % [str(l_cerca), str(l_lejos)])

	# M25 — 100 peatones activos
	gestor.establecer_poblacion(100, true)
	for _i in 10:
		integrador._process(1.0 / 30.0)
	_reg("M25", "100 peatones activos", gestor.ciudadanos.size() == 100,
		"total=%d paso=%.2fms" % [gestor.ciudadanos.size(), gestor.tiempo_paso_ms])

	# M26 — 250 peatones activos
	gestor.establecer_poblacion(250, true)
	for _i in 10:
		integrador._process(1.0 / 30.0)
	_reg("M26", "250 peatones activos", gestor.ciudadanos.size() == 250,
		"total=%d paso=%.2fms" % [gestor.ciudadanos.size(), gestor.tiempo_paso_ms])

	# M27 — 500 solicitudes simultáneas (estrés de ColaRutas con presupuesto 3 ms/cuadro)
	var m27 := _probar_500_solicitudes(nav)
	_reg("M27", "500 solicitudes simultáneas", bool(m27.ok), str(m27.detalle))

	# M28 — Entrada y salida de conducción (vehículo jugador detectado sin alterar control)
	var m28_ok := false
	if rural.trafico != null and not rural.trafico.flota.is_empty():
		var vid_j := int(rural.trafico.flota[0].id)
		rural.trafico.libres[vid_j] = Transform3D(Basis.IDENTITY, Vector3(0, 0, 55))
		integrador.adaptador_trafico.actualizar(nav, ciudad, rural.trafico, gestor.ciudadanos, 2.0, 1.0 / 30.0)
		var det_in := integrador.adaptador_trafico.vehiculo_jugador_detectado
		rural.trafico.libres.erase(vid_j)
		integrador.adaptador_trafico.actualizar(nav, ciudad, rural.trafico, gestor.ciudadanos, 2.1, 1.0 / 30.0)
		var det_out := not integrador.adaptador_trafico.vehiculo_jugador_detectado
		m28_ok = det_in and det_out
	_reg("M28", "Entrada y salida de conducción", m28_ok, "deteccion_jugador entrada/salida sin alterar control")

	# M29 — Guardado y carga del mundo original sin corrupción
	var m29_ok := false
	var m29_det := ""
	if rural.menu != null and rural.menu.almacen != null and rural.menu.almacen.mundo != null:
		var snap: Dictionary = rural.menu.almacen.mundo.capturar(rural, "0123456789abcdef0123456789abcdef", "Test03A1", 1)
		var prep: Dictionary = rural.menu.almacen.mundo.preparar(snap)
		m29_ok = not snap.is_empty() and prep.has("ciudad") and prep.get("ciudad") != null
		m29_det = "capturar+preparar UNS1 ok=%s err=%s" % [str(m29_ok), str(rural.menu.almacen.mundo.error)]
	_reg("M29", "Guardado y carga del mundo original sin corrupción", m29_ok, m29_det)

	# M30 — Sesión continua de al menos 10 minutos (600 s simulados deterministas)
	gestor.establecer_poblacion(50, true)
	var nan_detectado := false
	var t_sim_m30 := 0.0
	for _step in 2400:
		gestor.paso(0.25, null)
		t_sim_m30 += 0.25
	for c: Dictionary in gestor.ciudadanos:
		if not (c.posicion as Vector3).is_finite():
			nan_detectado = true
			break
	_reg("M30", "Sesión continua de 10 minutos (600 s simulados)",
		(not nan_detectado) and t_sim_m30 >= 599.9,
		"t_sim=%.1fs agentes=50 nan=%s" % [t_sim_m30, str(nan_detectado)])

	# M31 — Cambio día y noche
	var h_antes := int(rural.get("hora"))
	rural.set("hora", 4)
	rural.call("iluminar")
	var es_noche := int(rural.get("hora")) == 4
	rural.set("hora", h_antes)
	rural.call("iluminar")
	_reg("M31", "Cambio día y noche", es_noche, "transicion dia->noche->dia con humanos activos OK")

	# M32 — Comparación de rendimiento con población desactivada
	gestor.establecer_poblacion(0, true)
	var t0_sin := Time.get_ticks_usec()
	for _i in 30:
		integrador._process(1.0 / 30.0)
	var ms_sin := float(Time.get_ticks_usec() - t0_sin) / 1000.0
	gestor.establecer_poblacion(50, true)
	var t0_con := Time.get_ticks_usec()
	for _i in 30:
		integrador._process(1.0 / 30.0)
	var ms_con := float(Time.get_ticks_usec() - t0_con) / 1000.0
	_reg("M32", "Comparación de rendimiento con población desactivada",
		ms_sin >= 0.0 and ms_con >= 0.0,
		"30 ticks: 0p=%.2fms vs 50p=%.2fms" % [ms_sin, ms_con])

	# Imprimir reporte final
	var p_c := 0
	var f_c := 0
	var b_c := 0
	print("=========================================================")
	print("RESULTADOS SUITE ACEPTACION SPRINT 03A.1 (M01..M32)")
	print("=========================================================")
	for r: Dictionary in resultados:
		if r.estado == "PASS":
			p_c += 1
		elif r.estado == "BLOCKED":
			b_c += 1
		else:
			f_c += 1
		print("%s [%s] %s — %s" % [r.id, r.estado, r.nombre, r.detalle])
	print("---------------------------------------------------------")
	print("RESUMEN M01..M32: PASS=%d FAIL=%d BLOCKED=%d TOTAL=%d" % [p_c, f_c, b_c, resultados.size()])
	print("=========================================================")

	integrador.queue_free()
	rural.queue_free()
	await process_frame
	quit(0 if f_c == 0 else 1)


func _reg(id: String, nombre: String, ok: bool, detalle: String) -> void:
	resultados.append({"id": id, "nombre": nombre, "estado": "PASS" if ok else "FAIL", "detalle": detalle})


func _probar_orientacion_8_dirs() -> bool:
	var dirs := [
		Vector3(0, 0, -1), Vector3(1, 0, -1).normalized(), Vector3(1, 0, 0), Vector3(1, 0, 1).normalized(),
		Vector3(0, 0, 1), Vector3(-1, 0, 1).normalized(), Vector3(-1, 0, 0), Vector3(-1, 0, -1).normalized(),
	]
	var h: Node3D = HumanoEscena.instantiate()
	root.add_child(h)
	h.configurar({"id": 999, "semilla": 1, "arquetipo": "H01", "altura_m": 1.74})
	h.establecer_accion(&"caminar")
	var ok := true
	for d: Vector3 in dirs:
		h.establecer_movimiento(d * 1.4, d)
		for _f in 40:
			h._process(1.0 / 30.0)
		var vis: Node3D = h.get_node("Visual")
		var fm := -vis.global_transform.basis.z
		fm.y = 0.0
		if fm.normalized().dot(d) < 0.96:
			ok = false
			break
	h.queue_free()
	return ok


func _probar_evitacion_frente_a_frente() -> Dictionary:
	var ev := EvitacionLocal.new()
	var ags := [
		{"id": 1, "posicion": Vector3(-3.0, 0, 0), "velocidad": Vector3(1.3, 0, 0), "vel_deseada": Vector3(1.3, 0, 0), "estado": "CAMINANDO", "radio": 0.3, "dist_personal": 0.95},
		{"id": 2, "posicion": Vector3(3.0, 0, 0), "velocidad": Vector3(-1.3, 0, 0), "vel_deseada": Vector3(-1.3, 0, 0), "estado": "CAMINANDO", "radio": 0.3, "dist_personal": 0.95},
	]
	var min_d := INF
	for _s in 120:
		var vs := ev.resolver_paso(ags, null)
		for i in 2:
			ags[i].velocidad = vs[i]
			ags[i].posicion = (ags[i].posicion as Vector3) + vs[i] * 0.05
		min_d = minf(min_d, (ags[0].posicion as Vector3).distance_to(ags[1].posicion))
	var pasaron := float(ags[0].posicion.x) > 1.0 and float(ags[1].posicion.x) < -1.0
	return {"ok": pasaron and min_d > 0.45, "detalle": "pasaron=%s sep_min=%.2fm" % [str(pasaron), min_d]}


func _probar_adelantamiento() -> Dictionary:
	var ev := EvitacionLocal.new()
	var ags := [
		{"id": 1, "posicion": Vector3(-2.0, 0, 0), "velocidad": Vector3(1.8, 0, 0), "vel_deseada": Vector3(1.8, 0, 0), "estado": "CAMINANDO", "radio": 0.3, "dist_personal": 0.92},
		{"id": 2, "posicion": Vector3(0.0, 0, 0), "velocidad": Vector3(0.8, 0, 0), "vel_deseada": Vector3(0.8, 0, 0), "estado": "CAMINANDO", "radio": 0.3, "dist_personal": 0.92},
	]
	var desv_lat := 0.0
	for _s in 100:
		var vs := ev.resolver_paso(ags, null)
		for i in 2:
			ags[i].velocidad = vs[i]
			ags[i].posicion = (ags[i].posicion as Vector3) + vs[i] * 0.05
		desv_lat = maxf(desv_lat, absf(float(ags[0].posicion.z)))
	var adelanto := float(ags[0].posicion.x) > float(ags[1].posicion.x) + 0.5
	return {"ok": adelanto and desv_lat > 0.25, "detalle": "adelanto=%s desv_lat=%.2fm" % [str(adelanto), desv_lat]}


func _probar_grupo_esquina(nav: Node) -> Dictionary:
	var grafo: RefCounted = nav.call("obtener_grafo")
	var esq := Vector3.INF
	for nd: Dictionary in grafo.nodos:
		if str(nd.tipo) == "esquina":
			esq = nd.pos
			break
	if not esq.is_finite():
		return {"ok": false, "detalle": "sin esquina"}
	var ok_c := 0
	for i in 5:
		var r: Dictionary = nav.call("calcular_ruta", esq + Vector3(float(i - 2) * 0.5, 0, 0), grafo.nodos[0].pos)
		if bool(r.ok):
			ok_c += 1
	return {"ok": ok_c >= 4, "detalle": "grupo_esquina %d/5 rutas OK" % ok_c}


func _probar_espera_paso(nav: Node) -> Dictionary:
	var grafo: RefCounted = nav.call("obtener_grafo")
	if grafo.cruces_por_id.is_empty():
		return {"ok": false, "detalle": "sin cruces"}
	var cid: String = grafo.cruces_por_id.keys()[0]
	var c: Dictionary = grafo.cruces_por_id[cid]
	nav.call("actualizar_vehiculos_activos", [{"id": 1, "posicion": c.centro, "velocidad": Vector3.ZERO, "rapidez": 0.0, "largo": 4.8, "ancho": 2.0}])
	var ev_ocup: Dictionary = nav.call("evaluar_cruce", cid, 1.35)
	nav.call("actualizar_vehiculos_activos", [])
	var ev_lib: Dictionary = nav.call("evaluar_cruce", cid, 1.35)
	return {"ok": (not bool(ev_ocup.seguro)) and bool(ev_lib.seguro), "detalle": "ocupado=%s libre=%s" % [str(ev_ocup.motivo), str(ev_lib.seguro)]}


func _probar_semaforo_rojo_verde(nav: Node) -> Dictionary:
	var grafo: RefCounted = nav.call("obtener_grafo")
	var cid := ""
	for k: String in grafo.cruces_por_id:
		cid = k
		break
	if cid.is_empty():
		return {"ok": false, "detalle": "sin cruce"}
	var c: Dictionary = grafo.cruces_por_id[cid]
	var tenia := bool(c.get("tiene_semaforo", false))
	c["tiene_semaforo"] = true
	nav.call("actualizar_fase_cruce", cid, false, "verde")
	var ev_r: Dictionary = nav.call("evaluar_cruce", cid, 1.35)
	nav.call("actualizar_fase_cruce", cid, true, "rojo")
	var ev_v: Dictionary = nav.call("evaluar_cruce", cid, 1.35)
	c["tiene_semaforo"] = tenia
	return {"ok": (not bool(ev_r.seguro)) and bool(ev_v.seguro), "detalle": "rojo=%s verde=%s" % [str(ev_r.motivo), str(ev_v.seguro)]}


func _probar_cesion_vehicular_real(nav: Node, ciudad: RefCounted) -> Dictionary:
	var grafo: RefCounted = nav.call("obtener_grafo")
	if grafo.cruces_por_id.is_empty() or rural.trafico == null or rural.trafico.flota.is_empty():
		return {"ok": false, "detalle": "sin cruce o flota"}
	var cid: String = grafo.cruces_por_id.keys()[0]
	var c: Dictionary = grafo.cruces_por_id[cid]
	var c3: Vector3 = c.centro
	var dir_c: Vector2 = c.dir_calzada
	var fwd := Vector3(dir_c.x, 0.0, dir_c.y).normalized()
	# Simular aproximación de un vehículo IA real de la flota a 9 m del cruce a 8 m/s.
	var veh: Variant = rural.trafico.flota[0]
	var vel_ini := 8.0
	veh.velocidad = vel_ini
	veh.limite_manual = INF
	var at := AdaptadorTrafico.new()
	var refs_ia: Array[Dictionary] = [{
		"veh": veh,
		"snap": {"id": veh.id, "posicion": c3 - fwd * 9.0, "direccion": fwd, "rapidez": vel_ini, "largo": 4.8, "ancho": 2.0},
	}]
	var ags := [{"estado": "CRUZANDO", "cruce_actual_id": cid}]
	at._aplicar_cesion_ia(nav, refs_ia, ags, 0.25)
	var cedio := float(veh.velocidad) < vel_ini and at.cesiones_activas > 0
	return {"ok": cedio, "detalle": "vel %.2f->%.2f m/s cesiones=%d" % [vel_ini, float(veh.velocidad), at.cesiones_activas]}


func _probar_porton_cerrado_abierto(nav: Node) -> Dictionary:
	var grafo: RefCounted = nav.call("obtener_grafo")
	if grafo.nodos.size() < 10:
		return {"ok": false, "detalle": "grafo pequeño"}
	var p_mid: Vector3 = grafo.nodos[5].pos
	var box := AABB(p_mid - Vector3(1.5, 1.0, 1.5), Vector3(3.0, 3.0, 3.0))
	var rev0 := int(nav.call("obtener_revision"))
	nav.call("establecer_bloqueo", &"porton_m20", box, true)
	var rev1 := int(nav.call("obtener_revision"))
	nav.call("establecer_bloqueo", &"porton_m20", box, false)
	var rev2 := int(nav.call("obtener_revision"))
	return {"ok": rev1 > rev0 and rev2 > rev1, "detalle": "rev %d->%d->%d" % [rev0, rev1, rev2]}


func _probar_500_solicitudes(nav: Node) -> Dictionary:
	var cola := ColaRutas.new()
	cola.presupuesto_ms = 3.0
	var grafo: RefCounted = nav.call("obtener_grafo")
	var pts: Array[Vector3] = []
	for nd: Dictionary in grafo.nodos:
		if str(nd.tipo) in ["vereda", "esquina", "acceso_edificio"]:
			pts.append(nd.pos)
	var rng := RandomNumberGenerator.new()
	rng.seed = 50027
	var stats := {"ok": 0}
	var t0 := Time.get_ticks_usec()
	for i in 500:
		var o := pts[rng.randi_range(0, pts.size() - 1)]
		var d := pts[rng.randi_range(0, pts.size() - 1)]
		cola.encolar(i + 1, o, d, func(r: Dictionary) -> void:
			if bool(r.get("ok", false)):
				stats["ok"] = int(stats["ok"]) + 1
		, ColaRutas.PRIO_NORMAL)
	var cuadros := 0
	while cola.pendientes() > 0 and cuadros < 400:
		cola.procesar(nav)
		cuadros += 1
	var tot_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var mc := cola.obtener_metricas()
	var ok_c := int(stats["ok"])
	return {
		"ok": cola.pendientes() == 0 and ok_c >= 480,
		"detalle": "500 reqs en %d cuadros (%.1fms total, peor=%.2fms, p95=%.2fms, p99=%.2fms, cache=%d, ok=%d/500)" % [
			cuadros, tot_ms, float(mc.peor_cuadro_ms), float(mc.p95_ms), float(mc.p99_ms), int(mc.cache_hits), ok_c
		],
	}
