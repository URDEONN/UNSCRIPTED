extends SceneTree
## Batería de regresiones Sprint 03A.2 (R01..R35) con Humanos V1.1 de Codex.
## Verifica comportamiento real de multitudes, expansión dinámica, escala temporal x5,
## zoom sin congelaciones y arbitraje anti-interbloqueo en cruces vehiculares.

const RuralEscena := preload("res://scenes/main/rural.tscn")
const IntegradorMultitudes := preload("res://simulation/peatones/integrador_multitudes.gd")
const GestorMultitudes := preload("res://simulation/peatones/gestor_multitudes.gd")
const EvitacionLocal := preload("res://simulation/peatones/evitacion_local.gd")
const CoordinadorCruces := preload("res://simulation/peatones/coordinador_cruces.gd")
const ColaRutas := preload("res://simulation/peatones/cola_rutas.gd")

var _resultados: Array[Dictionary] = []
var _fallos: int = 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _registrar(codigo: String, estado: String, detalle: String) -> void:
	_resultados.append({"codigo": codigo, "estado": estado, "detalle": detalle})
	if estado == "FAIL":
		_fallos += 1
	print("REG_03A2 %s %s :: %s" % [codigo, estado, detalle])


func _ejecutar() -> void:
	# --- BLOQUE 1: MULTITUDES (R01..R10) ---
	_test_r01_a_r10_multitudes()

	# --- BLOQUE 2: BARRIO REAL, EXPANSIÓN, TIEMPO Y ZOOM (R11..R25) ---
	var rural: Node = RuralEscena.instantiate()
	rural.set("barrio", true)
	rural.set("integracion", true)
	root.add_child(rural)
	await process_frame
	await process_frame

	var ciudad: Variant = rural.editor.ciudad
	if ciudad != null and ciudad.mobiliario.is_empty() and rural.has_method("_equipar_recorrido"):
		rural.call("_equipar_recorrido")
		if "obras" in rural.editor and rural.editor.obras != null:
			rural.editor.obras.refrescar()

	var integ := IntegradorMultitudes.new()
	root.add_child(integ)
	integ.vincular_mundo(rural, 50)
	integ.gestor.establecer_poblacion(50, true)
	await process_frame

	# R19, R20, R21, R22 — Pausa, x1, x5 y cruces a x5
	await _test_r19_a_r22_tiempo(rural, integ)

	# R23, R24, R25 — Zoom repetido con 50, 100 y 250 Humanos V1.1
	await _test_r23_a_r25_zoom(rural, integ)

	# R11..R18 — Expansión dinámica, vivienda nueva, llegada física, demolición, undo/redo, obsoletas
	await _test_r11_a_r18_expansion(rural, integ)

	# --- BLOQUE 3: CRUCES VEHICULARES E INTERBLOQUEOS (R26..R35) ---
	_test_r26_a_r35_cruces(rural, integ)

	integ.queue_free()
	rural.queue_free()
	await process_frame

	var pasadas := 0
	var bloqueadas := 0
	for r: Dictionary in _resultados:
		if r.estado == "PASS":
			pasadas += 1
		elif r.estado == "BLOCKED":
			bloqueadas += 1
	print("SUITE_03A2_RESUMEN total=%d pass=%d fail=%d blocked=%d" % [_resultados.size(), pasadas, _fallos, bloqueadas])
	quit(0 if _fallos == 0 else 1)


# =========================================================================
# R01..R10 — MULTITUDES Y EVITACIÓN LOCAL
# =========================================================================
func _simular_corredor(agentes: Array, pasos: int, dt: float, ancho_vereda: float = 2.6, vehs: Array = []) -> Dictionary:
	var evit := EvitacionLocal.new()
	var t := 0.0
	var min_sep := INF
	var cambios_signo := 0
	var signos_prev := {}
	for _s in pasos:
		t += dt
		for a: Dictionary in agentes:
			if bool(a.get("estatico", false)):
				a.vel_deseada = Vector3.ZERO
				continue
			var d: Vector3 = (a.destino as Vector3) - (a.posicion as Vector3)
			d.y = 0.0
			if d.length() < 0.55:
				a.vel_deseada = Vector3.ZERO
				a.llegado = true
			else:
				a.vel_deseada = d.normalized() * float(a.velocidad_base)
		var vels := evit.resolver_paso(agentes, null, vehs, t)
		if evit.separacion_minima_m < min_sep:
			min_sep = evit.separacion_minima_m
		for i in agentes.size():
			var a: Dictionary = agentes[i]
			if bool(a.get("estatico", false)):
				continue
			var v: Vector3 = vels[i]
			a.velocidad = (a.velocidad as Vector3).move_toward(v, 5.0 * dt)
			var np: Vector3 = (a.posicion as Vector3) + (a.velocidad as Vector3) * dt
			np.z = clampf(np.z, -ancho_vereda * 0.5, ancho_vereda * 0.5)
			a.posicion = np
			var sgn := 1 if v.z > 0.12 else (-1 if v.z < -0.12 else 0)
			if sgn != 0 and signos_prev.has(i) and int(signos_prev[i]) != 0 and int(signos_prev[i]) != sgn:
				cambios_signo += 1
			if sgn != 0:
				signos_prev[i] = sgn
	var llegados := 0
	var totales := 0
	for a: Dictionary in agentes:
		if not bool(a.get("estatico", false)):
			totales += 1
			if bool(a.get("llegado", false)):
				llegados += 1
	return {"llegados": llegados, "totales": totales, "min_sep": min_sep, "cambios_signo": cambios_signo}


func _mk_ag(id: int, pos: Vector3, dest: Vector3, vel: float = 1.4, estatico: bool = false) -> Dictionary:
	return {
		"id": id,
		"posicion": pos,
		"destino": dest,
		"velocidad": Vector3.ZERO,
		"vel_deseada": Vector3.ZERO,
		"velocidad_base": vel,
		"radio": 0.30,
		"dist_personal": 0.90,
		"estado": "CAMINANDO",
		"estatico": estatico,
		"llegado": false,
		"offset_lateral": 0.0,
	}


func _test_r01_a_r10_multitudes() -> void:
	# R01 — Dos peatones enfrentados
	var ag1 := [_mk_ag(1, Vector3(-8, 0, 0), Vector3(8, 0, 0), 1.4), _mk_ag(2, Vector3(8, 0, 0), Vector3(-8, 0, 0), 1.4)]
	var r1 := _simular_corredor(ag1, 450, 1.0 / 30.0)
	_registrar("R01", "PASS" if r1.llegados == 2 else "FAIL", "llegados=%d/2 sep_min=%.2fm" % [r1.llegados, r1.min_sep])

	# R02 — Adelantamiento
	var ag2 := [_mk_ag(1, Vector3(-10, 0, 0), Vector3(14, 0, 0), 1.9), _mk_ag(2, Vector3(-6, 0, 0), Vector3(14, 0, 0), 0.8)]
	var r2 := _simular_corredor(ag2, 540, 1.0 / 30.0)
	var adelanto: bool = (ag2[0].posicion as Vector3).x > (ag2[1].posicion as Vector3).x + 0.5 or int(r2.llegados) == 2
	_registrar("R02", "PASS" if adelanto else "FAIL", "x_rapido=%.2f x_lento=%.2f llegados=%d/2" % [ag2[0].posicion.x, ag2[1].posicion.x, r2.llegados])

	# R03 — Grupo detenido (5 peatones detenidos en vereda)
	var ag3 := [_mk_ag(1, Vector3(-9, 0, 0), Vector3(9, 0, 0), 1.45)]
	for k in 5:
		ag3.append(_mk_ag(10 + k, Vector3(-2.0 + float(k) * 0.9, 0, -0.35 + float(k % 2) * 0.45), Vector3.ZERO, 0.0, true))
	var r3 := _simular_corredor(ag3, 550, 1.0 / 30.0, 3.0)
	_registrar("R03", "PASS" if r3.llegados == 1 else "FAIL", "rodeo_grupo llegados=%d/1 x_fin=%.2f" % [r3.llegados, ag3[0].posicion.x])

	# R04 — Veinte peatones en una curva (escenario análogo a captura del propietario)
	var ag4 := []
	for k in 20:
		var ang0 := -0.8 + float(k % 10) * 0.08
		var dir_inv := k >= 10
		var r_curva := 18.0 + (0.45 if (k % 2 == 0) else -0.45)
		var p_ini := Vector3(cos(ang0) * r_curva, 0, sin(ang0) * r_curva) if not dir_inv else Vector3(cos(-ang0) * r_curva, 0, sin(-ang0) * r_curva)
		var p_fin := Vector3(cos(0.9) * r_curva, 0, sin(0.9) * r_curva) if not dir_inv else Vector3(cos(-0.9) * r_curva, 0, sin(-0.9) * r_curva)
		ag4.append(_mk_ag(100 + k, p_ini, p_fin, 1.2 + float(k % 4) * 0.15))
	var evit4 := EvitacionLocal.new()
	var progreso_ok := 0
	for s in 600:
		var t4 := float(s) / 30.0
		for a: Dictionary in ag4:
			var d: Vector3 = (a.destino as Vector3) - (a.posicion as Vector3)
			a.vel_deseada = Vector3.ZERO if d.length() < 0.7 else d.normalized() * float(a.velocidad_base)
		var vs := evit4.resolver_paso(ag4, null, [], t4)
		for i in ag4.size():
			ag4[i].velocidad = (ag4[i].velocidad as Vector3).move_toward(vs[i], 5.0 / 30.0)
			ag4[i].posicion = (ag4[i].posicion as Vector3) + (ag4[i].velocidad as Vector3) / 30.0
	for a: Dictionary in ag4:
		if (a.posicion as Vector3).distance_to(a.destino as Vector3) < 3.0:
			progreso_ok += 1
	_registrar("R04", "PASS" if progreso_ok >= 18 else "FAIL", "curva_20_peatones completados=%d/20" % progreso_ok)

	# R05 — Dos grupos de diez en sentidos opuestos
	var ag5 := []
	for k in 10:
		ag5.append(_mk_ag(200 + k, Vector3(-12.0 - float(k % 5) * 1.1, 0, -0.5 + float(k / 5) * 1.0), Vector3(12.0, 0, -0.5 + float(k / 5) * 1.0), 1.35))
		ag5.append(_mk_ag(220 + k, Vector3(12.0 + float(k % 5) * 1.1, 0, -0.5 + float(k / 5) * 1.0), Vector3(-12.0, 0, -0.5 + float(k / 5) * 1.0), 1.35))
	var r5 := _simular_corredor(ag5, 900, 1.0 / 30.0, 3.2)
	_registrar("R05", "PASS" if r5.llegados >= 16 else "FAIL", "dos_grupos_10v10 llegados=%d/20" % r5.llegados)

	# R06 — Vereda estrecha (1.4 m)
	var ag6 := [_mk_ag(301, Vector3(-6, 0, 0), Vector3(6, 0, 0), 1.3), _mk_ag(302, Vector3(6, 0, 0), Vector3(-6, 0, 0), 1.3)]
	var r6 := _simular_corredor(ag6, 480, 1.0 / 30.0, 1.4)
	_registrar("R06", "PASS" if r6.llegados == 2 else "FAIL", "vereda_estrecha llegados=%d/2" % r6.llegados)

	# R07 — Acceso bloqueado por agente detenido
	var ag7 := [_mk_ag(311, Vector3(-4, 0, 0), Vector3(4, 0, 0), 1.3), _mk_ag(312, Vector3(0, 0, 0), Vector3(0, 0, 0), 0.0, true)]
	var r7 := _simular_corredor(ag7, 400, 1.0 / 30.0, 2.2)
	_registrar("R07", "PASS" if r7.llegados == 1 else "FAIL", "acceso_bloqueado rodeado=%d/1" % r7.llegados)

	# R08 — Obstáculo lateral (vehículo estacionado en borde)
	var veh_obs := [{"id": 999, "posicion": Vector3(0, 0, 0.8), "direccion": Vector3(1, 0, 0), "largo": 4.4, "ancho": 1.9, "rapidez": 0.0}]
	var ag8 := [_mk_ag(321, Vector3(-7, 0, 0.2), Vector3(7, 0, 0.2), 1.4)]
	var r8 := _simular_corredor(ag8, 450, 1.0 / 30.0, 3.4, veh_obs)
	_registrar("R08", "PASS" if r8.llegados == 1 else "FAIL", "obstaculo_lateral llegados=%d/1" % r8.llegados)

	# R09 — Recuperación escalonada de atasco sin teletransporte
	var g9 := GestorMultitudes.new()
	var c9 := {"id": 1, "offset_lateral": 0.2, "tiempo_sin_progreso": 2.5, "nivel_recuperacion": 0, "ruta_en_cola": false, "reintentos_atascado": 0, "destino_explicito": true}
	g9._aplicar_recuperacion_escalonada(c9, 0.1)
	var ok_rec := int(c9.nivel_recuperacion) == 1 and float(c9.offset_lateral) < 0.0 and g9.recuperaciones_atasco_totales == 1
	g9._contenedor_humanos.free()
	g9._mmi_capsulas.free()
	g9.free()
	_registrar("R09", "PASS" if ok_rec else "FAIL", "recuperacion_escalonada nivel=%d offset=%.2f" % [int(c9.nivel_recuperacion), float(c9.offset_lateral)])

	# R10 — Ausencia de oscilaciones sostenidas
	var ok_osc := int(r1.cambios_signo) <= 6
	_registrar("R10", "PASS" if ok_osc else "FAIL", "cambios_signo_lateral=%d (umbral <=6)" % int(r1.cambios_signo))


# =========================================================================
# R19..R22 — TIEMPO DE SIMULACIÓN (PAUSA, x1, x5, CRUCES A x5)
# =========================================================================
func _test_r19_a_r22_tiempo(rural: Node, integ: IntegradorMultitudes) -> void:
	# Esperar a que las rutas iniciales se calculen.
	for _i in 20:
		await process_frame

	# R19 — Pausa global
	rural.set("pausado", true)
	var d_ini_p := _suma_distancias(integ.gestor.ciudadanos)
	for _i in 15:
		await process_frame
	var d_fin_p := _suma_distancias(integ.gestor.ciudadanos)
	var delta_pausa := d_fin_p - d_ini_p
	_registrar("R19", "PASS" if delta_pausa < 0.001 else "FAIL", "delta_distancia_pausa=%.5fm escala=%.1f" % [delta_pausa, integ.escala_tiempo_efectiva])

	# R20 — Simulación x1 (medido en pasos discretos controlados con dt_real = 1/60s)
	rural.set("pausado", false)
	rural.reloj.factor = 1
	var d_x1 := _medir_avance_controlado(rural, integ, 60, 1.0 / 60.0)
	_registrar("R20", "PASS" if d_x1 > 10.0 else "FAIL", "avance_total_x1=%.2fm (50 agentes, 1s real)" % d_x1)

	# R21 — Simulación x5 (debe progresar ~5x respecto a x1)
	rural.reloj.factor = 5
	var d_x5 := _medir_avance_controlado(rural, integ, 60, 1.0 / 60.0)
	var ratio := d_x5 / maxf(0.01, d_x1)
	var ok_x5 := ratio >= 3.6 and ratio <= 5.8
	_registrar("R21", "PASS" if ok_x5 else "FAIL", "avance_x5=%.2fm ratio_x5_x1=%.2fx" % [d_x5, ratio])

	# R22 — Cruces a x5 sin atravesar carrocerías de vehículos reales
	var penetraciones := 0
	for _f in 90:
		integ._process(1.0 / 60.0)
		var snaps := integ.adaptador_trafico.obtener_vehiculos_snapshots()
		for c: Dictionary in integ.gestor.ciudadanos:
			var p2 := Vector2(c.posicion.x, c.posicion.z)
			for s: Dictionary in snaps:
				if CoordinadorCruces.punto_en_vehiculo(p2, s, 0.05):
					penetraciones += 1
	rural.reloj.factor = 1
	_registrar("R22", "PASS" if penetraciones == 0 else "FAIL", "cruces_x5 penetraciones_veh=%d" % penetraciones)


func _medir_avance_controlado(rural: Node, integ: IntegradorMultitudes, frames: int, dt_real: float) -> float:
	var d0 := _suma_distancias(integ.gestor.ciudadanos)
	for _i in frames:
		integ._process(dt_real)
	return _suma_distancias(integ.gestor.ciudadanos) - d0


func _suma_distancias(ciudadanos: Array) -> float:
	var tot := 0.0
	for c: Dictionary in ciudadanos:
		tot += float(c.get("distancia_recorrida", 0.0))
	return tot


# =========================================================================
# R23..R25 — ZOOM REPETIDO CON 50, 100 Y 250 HUMANOS V1.1
# =========================================================================
func _test_r23_a_r25_zoom(rural: Node, integ: IntegradorMultitudes) -> void:
	var cam: Camera3D = rural.camara as Camera3D
	for par: Array in [[50, "R23"], [100, "R24"], [250, "R25"]]:
		var n_hum: int = int(par[0])
		var cod: String = str(par[1])
		integ.gestor.establecer_poblacion(n_hum, true)
		await process_frame
		var max_ms := 0.0
		var max_cambios := 0
		# 20 ciclos cruzando todos los umbrales de LOD (18 -> 55 -> 105 -> 55 -> 18)
		for ciclo in 20:
			for sz: float in [18.0, 55.0, 105.0, 55.0]:
				cam.size = sz
				var t0 := Time.get_ticks_usec()
				integ.gestor.paso(1.0 / 60.0, cam, [], integ.adaptador_trafico.coordinador, 0.15)
				var ms := float(Time.get_ticks_usec() - t0) / 1000.0
				if ms > max_ms:
					max_ms = ms
				if integ.gestor.cambios_lod_ultimo_cuadro > max_cambios:
					max_cambios = integ.gestor.cambios_lod_ultimo_cuadro
		var umbral := 33.0 if n_hum <= 100 else 50.0
		var ok_z: bool = max_ms < umbral and max_cambios <= GestorMultitudes.MAX_CAMBIOS_LOD_CUADRO
		_registrar(cod, "PASS" if ok_z else "FAIL", "humanos=%d peor_paso=%.2fms max_lod_cuadro=%d" % [n_hum, max_ms, max_cambios])
	integ.gestor.establecer_poblacion(50, true)
	cam.size = 45.0


# =========================================================================
# R11..R18 — EXPANSIÓN DINÁMICA DE CALLES (F05)
# =========================================================================
func _test_r11_a_r18_expansion(rural: Node, integ: IntegradorMultitudes) -> void:
	var ciudad: Variant = rural.editor.ciudad
	var nodos_antes := int(integ.navegacion.obtener_metricas().get("nodos", 0))
	var rev_antes := int(integ.navegacion.obtener_revision())

	# R11 — Extensión de calle > 100m desde el extremo sur real de Calle 1 (4, 118) -> (4, 232)
	var via_ext: Dictionary = ciudad.trazar(Vector2(4.0, 118.0), Vector2(4.0, 232.0), "Calle")
	if via_ext.get("error", "") == "":
		ciudad.confirmar(via_ext)
	integ.reconstruir_completo()
	var nodos_ext := int(integ.navegacion.obtener_metricas().get("nodos", 0))
	_registrar("R11", "PASS" if nodos_ext > nodos_antes else "FAIL", "nodos %d -> %d (err=%s)" % [nodos_antes, nodos_ext, str(via_ext.get("error", ""))])

	# R12 — Calle perpendicular nueva conectada en T al eje de la ampliación
	var via_perp: Dictionary = ciudad.trazar(Vector2(4.0, 175.0), Vector2(72.0, 175.0), "Calle")
	if via_perp.get("error", "") == "":
		ciudad.confirmar(via_perp)
	integ.reconstruir_completo()
	var nodos_perp := int(integ.navegacion.obtener_metricas().get("nodos", 0))
	_registrar("R12", "PASS" if nodos_perp > nodos_ext else "FAIL", "nodos_con_perp=%d (err=%s)" % [nodos_perp, str(via_perp.get("error", ""))])

	# R15 (medido tras las ampliaciones viales) — Selección autónoma de destinos en sector nuevo
	var en_nuevo := 0
	for c: Dictionary in integ.gestor.ciudadanos:
		if float((c.destino as Vector3).z) > 122.0:
			en_nuevo += 1

	# R13 — Incorporación de nueva vivienda en la ampliación
	var acc_antes: int = (integ.navegacion.obtener_grafo().accesos_por_edificio as Dictionary).size()
	var prop_casa: Dictionary = ciudad.proponer("R02", Vector2(20.0, 155.0), 0.0, true)
	if not prop_casa.is_empty() and str(prop_casa.get("error", "")) == "":
		ciudad.confirmar(prop_casa)
		ciudad.avanzar(25.0)
	integ.reconstruir_completo()
	var acc_desp: int = (integ.navegacion.obtener_grafo().accesos_por_edificio as Dictionary).size()
	_registrar("R13", "PASS" if acc_desp > acc_antes else "FAIL", "edificios_con_acceso %d -> %d" % [acc_antes, acc_desp])

	# R14 — Ruta desde la calle existente cruzando el antiguo extremo (z=118) hasta la ampliación (>100m)
	var grafo_r14: RefCounted = integ.navegacion.obtener_grafo()
	var orig_amp := Vector3(-0.15, float(grafo_r14._altura(-0.15, 106.0)), 106.0)
	var dest_amp := Vector3(-0.15, float(grafo_r14._altura(-0.15, 222.0)), 222.0)
	var r_chk: Dictionary = integ.navegacion.calcular_ruta(orig_amp, dest_amp)
	integ.navegacion.actualizar_vehiculos_activos([])
	integ.adaptador_trafico.coordinador.limpiar()
	var cid0 := int(integ.gestor.ciudadanos[0].id)
	integ.gestor.ciudadanos[0].posicion = orig_amp
	integ.gestor.asignar_destino_explicito(cid0, dest_amp, "explicito")
	for _s in 3200:
		integ.gestor.paso(0.05, null, [], integ.adaptador_trafico.coordinador, 0.05)
		if (integ.gestor.ciudadanos[0].posicion as Vector3).z > 205.0:
			break
	var z_final := float((integ.gestor.ciudadanos[0].posicion as Vector3).z)
	_registrar("R14", "PASS" if z_final > 200.0 else "FAIL", "llegada_fisica_ampliacion z_final=%.1fm ruta_ok=%s pts=%d mot=%s" % [z_final, str(r_chk.get("ok", false)), (r_chk.get("puntos", PackedVector3Array()) as PackedVector3Array).size(), str(r_chk.get("motivo", ""))])

	# R15 — Selección autónoma de destinos en sector nuevo
	for c: Dictionary in integ.gestor.ciudadanos:
		if float((c.destino as Vector3).z) > 122.0:
			en_nuevo += 1
	_registrar("R15", "PASS" if en_nuevo > 0 else "FAIL", "destinos_autonomos_en_ampliacion=%d" % en_nuevo)

	# R16 — Demolición de tramo y desvío / invalidación
	var rev_pre_dem := int(integ.navegacion.obtener_revision())
	if via_perp.has("id"):
		ciudad.demoler(int(via_perp.id))
	integ.reconstruir_completo()
	var rev_post_dem := int(integ.navegacion.obtener_revision())
	_registrar("R16", "PASS" if rev_post_dem > rev_pre_dem else "FAIL", "demolicion rev %d -> %d" % [rev_pre_dem, rev_post_dem])

	# R17 — Deshacer y rehacer
	ciudad.revertir(false)
	integ.reconstruir_completo()
	var n_undo := int(integ.navegacion.obtener_metricas().get("nodos", 0))
	ciudad.revertir(true)
	integ.reconstruir_completo()
	var n_redo := int(integ.navegacion.obtener_metricas().get("nodos", 0))
	_registrar("R17", "PASS" if n_undo != n_redo else "FAIL", "undo_nodos=%d redo_nodos=%d" % [n_undo, n_redo])

	# R18 — Rechazo de rutas obsoletas en cola tras cambio de revisión
	var cola := ColaRutas.new()
	var stats_obs := {"aplicadas": 0}
	cola.encolar(901, Vector3(0, 0, 0), Vector3(20, 0, 0), func(_r: Dictionary) -> void:
		stats_obs.aplicadas = int(stats_obs.aplicadas) + 1
	, ColaRutas.PRIO_NORMAL, {"revision_solicitada": rev_antes})
	var desc := cola.invalidar_revision(rev_antes + 5)
	_registrar("R18", "PASS" if desc == 1 and int(cola.rutas_obsoletas_descartadas) == 1 else "FAIL", "obsoletas_descartadas=%d" % desc)


# =========================================================================
# R26..R35 — CRUCES VEHICULARES, HUELLA REAL E INTERBLOQUEOS (F06..F10)
# =========================================================================
func _test_r26_a_r35_cruces(_rural: Node, _integ: IntegradorMultitudes) -> void:
	var cruce := {
		"centro": Vector3(0.0, 0.0, 0.0),
		"dir_calzada": Vector2(1.0, 0.0),
		"ancho_paso": 2.6,
		"calzada": 6.8,
		"tiene_cebra": true,
		"fase_verde_peatonal": true,
	}
	var cruces_map := {"c1": cruce}

	# R26 — Vehículo que frena antes de la línea de detención, peatón cruza y vehículo reanuda
	var coord26 := CoordinadorCruces.new()
	var veh26 := {"id": 1, "velocidad": 8.0, "freno": 6.0, "limite_manual": INF}
	var x_v26 := -16.0
	var z_p26 := -4.0
	var estado_p26 := "ESPERANDO_CRUCE"
	var min_dist_parachoques := INF
	var peaton_termino := false
	var veh_reanudo := false
	for _s in 360:
		var dt := 1.0 / 30.0
		var snap26 := {"id": 1, "posicion": Vector3(x_v26, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": veh26.velocidad, "largo": 4.8, "ancho": 2.05, "es_jugador": false}
		var ag26 := [{"id": 1, "estado": estado_p26, "cruce_actual_id": "c1" if not peaton_termino else "", "posicion": Vector3(0, 0, z_p26)}]
		var decs := coord26.arbitrar(cruces_map, [{"veh": veh26, "snap": snap26}], [snap26], ag26, dt)
		var dec: Dictionary = decs[1]
		if dec.accion == "CEDER":
			veh26.velocidad = move_toward(float(veh26.velocidad), float(dec.vel_objetivo), 6.0 * dt)
		else:
			veh26.velocidad = move_toward(float(veh26.velocidad), 8.0, 4.0 * dt)
		x_v26 += float(veh26.velocidad) * dt
		var parachoques_del := x_v26 + 2.4
		if estado_p26 != "CAMINANDO" and not peaton_termino:
			if parachoques_del < -1.3:
				min_dist_parachoques = minf(min_dist_parachoques, -1.3 - parachoques_del)
		if estado_p26 == "ESPERANDO_CRUCE" and float(veh26.velocidad) < 0.4:
			estado_p26 = "CRUZANDO"
		elif estado_p26 == "CRUZANDO":
			z_p26 += 1.4 * dt
			if z_p26 >= 4.0:
				peaton_termino = true
				estado_p26 = "CAMINANDO"
		if peaton_termino and x_v26 > 6.0:
			veh_reanudo = true
			break
	_registrar("R26", "PASS" if peaton_termino and veh_reanudo else "FAIL", "peaton_cruzo=%s veh_reanudo=%s x_fin=%.1f" % [str(peaton_termino), str(veh_reanudo), x_v26])

	# R27 — Vehículo detenido parcialmente encima -> pasa a DESPEJAR (Regla B)
	var coord27 := CoordinadorCruces.new()
	var snap27 := {"id": 2, "posicion": Vector3(-1.0, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": 0.0, "largo": 4.8, "ancho": 2.05, "es_jugador": false}
	var ag27 := [{"id": 1, "estado": "ESPERANDO_CRUCE", "cruce_actual_id": "c1", "posicion": Vector3(0, 0, -4.0)}]
	var dec27: Dictionary = coord27.arbitrar(cruces_map, [{"veh": {"freno": 6.0}, "snap": snap27}], [snap27], ag27, 0.1)[2]
	_registrar("R27", "PASS" if str(dec27.accion) == "DESPEJAR" else "FAIL", "accion_parcial_encima=%s" % str(dec27.accion))

	# R28 — Vehículo bloqueando completamente el paso: barrera física impide atravesar carrocería
	var snap28 := {"id": 3, "posicion": Vector3(0.0, 0, 0.0), "direccion": Vector3(1, 0, 0), "rapidez": 0.0, "largo": 5.0, "ancho": 2.1, "es_jugador": false}
	var hit28 := CoordinadorCruces.segmento_cruza_vehiculo(Vector2(0, -4), Vector2(0, 4), [snap28])
	_registrar("R28", "PASS" if not hit28.is_empty() else "FAIL", "bloqueo_fisico_detectado=%s" % str(not hit28.is_empty()))

	# R29 — Autobús (11.5m) atravesando un paso: huella OBB cubre extremos delantero y trasero
	var bus29 := {"id": 4, "posicion": Vector3(4.5, 0, 0.0), "direccion": Vector3(1, 0, 0), "rapidez": 3.0, "largo": 11.5, "ancho": 2.5, "es_jugador": false}
	var ocupa_bus := CoordinadorCruces.vehiculo_ocupa_cruce(cruce, bus29)
	_registrar("R29", "PASS" if ocupa_bus else "FAIL", "autobus_11.5m_ocupa_paso=%s" % str(ocupa_bus))

	# R30 — Peatón rodeando vehículo detenido en paso de cebra
	var rodeo30 := CoordinadorCruces.evaluar_rodeo_vehiculo(cruce, snap28, Vector3(0, 0, -4.0), Vector3(0, 0, 4.0), [snap28])
	var ok30 := bool(rodeo30.get("ok", false)) and not CoordinadorCruces.punto_en_vehiculo(Vector2(rodeo30.punto_rodeo.x, rodeo30.punto_rodeo.z), snap28, 0.2)
	_registrar("R30", "PASS" if ok30 else "FAIL", "rodeo_ok=%s lado=%s" % [str(rodeo30.get("ok", false)), str(rodeo30.get("lado", ""))])

	# R31 — Bloqueo mutuo vehículo-peatón detectado y resuelto
	var coord31 := CoordinadorCruces.new()
	for _k in 15:
		coord31.arbitrar(cruces_map, [{"veh": {"freno": 6.0}, "snap": snap28}], [snap28], ag27, 0.1)
	var ok31 := coord31.interbloqueos_detectados > 0 and coord31.interbloqueos_resueltos > 0 and not coord31.puede_iniciar_cruce_peaton("c1")
	_registrar("R31", "PASS" if ok31 else "FAIL", "det=%d res=%d" % [coord31.interbloqueos_detectados, coord31.interbloqueos_resueltos])

	# R32 — Bloqueo múltiple (2 vehículos + 4 peatones esperando)
	var coord32 := CoordinadorCruces.new()
	var s32a := {"id": 10, "posicion": Vector3(0.0, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": 0.0, "largo": 4.8, "ancho": 2.05, "es_jugador": false}
	var s32b := {"id": 11, "posicion": Vector3(-7.0, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": 0.0, "largo": 4.8, "ancho": 2.05, "es_jugador": false}
	var ags32 := []
	for k in 4:
		ags32.append({"id": 50 + k, "estado": "ESPERANDO_CRUCE", "cruce_actual_id": "c1", "posicion": Vector3(0, 0, -4.0)})
	var decs32 := coord32.arbitrar(cruces_map, [{"veh": {"freno": 6.0}, "snap": s32a}, {"veh": {"freno": 6.0}, "snap": s32b}], [s32a, s32b], ags32, 0.2)
	_registrar("R32", "PASS" if str(decs32[10].accion) == "DESPEJAR" and str(decs32[11].accion) == "CEDER" else "FAIL", "v_encima=%s v_detras=%s" % [str(decs32[10].accion), str(decs32[11].accion)])

	# R33 — Congestión aguas abajo: vehículo que se aproxima NO ingresa al paso (Regla G)
	var coord33 := CoordinadorCruces.new()
	var s_adel := {"id": 20, "posicion": Vector3(5.0, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": 0.0, "largo": 4.8, "ancho": 2.05, "es_jugador": false}
	var s_aprox := {"id": 21, "posicion": Vector3(-9.0, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": 5.0, "largo": 4.8, "ancho": 2.05, "es_jugador": false}
	var dec33: Dictionary = coord33.arbitrar(cruces_map, [{"veh": {"freno": 6.0}, "snap": s_aprox}], [s_adel, s_aprox], [], 0.1)[21]
	_registrar("R33", "PASS" if str(dec33.accion) == "CEDER" else "FAIL", "congestion_aguas_abajo accion=%s" % str(dec33.accion))

	# R34 — Recuperación del flujo tras despejar paso
	var s_desp := {"id": 2, "posicion": Vector3(15.0, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": 7.0, "largo": 4.8, "ancho": 2.05, "es_jugador": false}
	coord27.arbitrar(cruces_map, [{"veh": {"freno": 6.0}, "snap": s_desp}], [s_desp], ag27, 0.1)
	_registrar("R34", "PASS" if coord27.puede_iniciar_cruce_peaton("c1") else "FAIL", "flujo_recuperado=%s" % str(coord27.puede_iniciar_cruce_peaton("c1")))

	# R35 — Vehículo controlado por jugador nunca recibe orden de cesión IA (Regla I)
	var coord35 := CoordinadorCruces.new()
	var s_jug := {"id": 99, "posicion": Vector3(-8.0, 0, 1.5), "direccion": Vector3(1, 0, 0), "rapidez": 7.0, "largo": 4.8, "ancho": 2.05, "es_jugador": true}
	var decs35 := coord35.arbitrar(cruces_map, [], [s_jug], ag27, 0.1)
	_registrar("R35", "PASS" if not decs35.has(99) else "FAIL", "jugador_sin_frenado_automatico=%s" % str(not decs35.has(99)))
