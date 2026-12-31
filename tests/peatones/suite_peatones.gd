extends SceneTree
## Suite funcional obligatoria Sprint 03A (P01..P20).
## Ejecutar: godot --headless --path . --script res://tests/peatones/suite_peatones.gd

const Comarca = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const AdaptadorPeatonal = preload("res://world/accesibilidad/adaptador_peatonal.gd")
const NavegacionPeatonal = preload("res://simulation/peatones/navegacion_peatonal.gd")
const AgentePeatonal = preload("res://simulation/peatones/agente_peatonal.gd")
const SeguridadVial = preload("res://simulation/peatones/seguridad_vial_peatonal.gd")

var resultados: Array[Dictionary] = []
var adaptador := AdaptadorPeatonal.new()


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	_correr("P01", "Vereda recta", _p01_vereda_recta)
	_correr("P02", "Vereda curva", _p02_vereda_curva)
	_correr("P03", "Esquina cerrada", _p03_esquina_cerrada)
	_correr("P04", "Intersección", _p04_interseccion)
	_correr("P05", "Paso de cebra", _p05_paso_cebra)
	_correr("P06", "Semáforo peatonal", _p06_semaforo_peatonal)
	_correr("P07", "Rotonda", _p07_rotonda)
	_correr("P08", "Vivienda procedural", _p08_vivienda_procedural)
	_correr("P09", "Vivienda personalizada", _p09_vivienda_personalizada)
	_correr("P10", "Cerco y portón cerrado", _p10_cerco_porton_cerrado)
	_correr("P11", "Portón abierto", _p11_porton_abierto)
	_correr("P12", "Paradero", _p12_paradero)
	_correr("P13", "Calle eliminada", _p13_calle_eliminada)
	_correr("P14", "Obstáculo temporal", _p14_obstaculo_temporal)
	_correr("P15", "Destino inaccesible", _p15_destino_inaccesible)
	_correr("P16", "Pendiente del terreno", _p16_pendiente_terreno)
	_correr("P17", "Reconstrucción de red", _p17_reconstruccion_red)
	_correr("P18", "Mundo recargado", _p18_mundo_recargado)
	_correr("P19", "Agentes simultáneos", _p19_agentes_simultaneos)
	_correr("P20", "Trayecto vivienda a paradero y regreso", _p20_vivienda_paradero_regreso)

	var pass_c := 0
	var fail_c := 0
	var blocked_c := 0
	print("=========================================================")
	print("RESULTADOS SUITE PEATONAL SPRINT 03A (P01..P20)")
	print("=========================================================")
	for r: Dictionary in resultados:
		var est := str(r.estado)
		if est == "PASS":
			pass_c += 1
		elif est == "BLOCKED":
			blocked_c += 1
		else:
			fail_c += 1
		print("%s [%s] %s — %s" % [r.id, est, r.nombre, r.detalle])
	print("---------------------------------------------------------")
	print("RESUMEN: PASS=%d FAIL=%d BLOCKED=%d TOTAL=%d" % [pass_c, fail_c, blocked_c, resultados.size()])
	print("=========================================================")
	quit(0 if fail_c == 0 else 1)


func _correr(id: String, nombre: String, fn: Callable) -> void:
	var res: Dictionary = fn.call()
	resultados.append({
		"id": id,
		"nombre": nombre,
		"estado": str(res.get("estado", "FAIL")),
		"detalle": str(res.get("detalle", "")),
	})


func _crear_ciudad_base() -> Ciudad:
	var mapa := Comarca.new(37127)
	return Ciudad.new(mapa)


func _crear_nav(ciudad: Ciudad, datos_extra: Dictionary = {}) -> NavegacionPeatonal:
	var nav := NavegacionPeatonal.new()
	var datos := adaptador.extraer_desde_ciudad(ciudad)
	for k: Variant in datos_extra:
		datos[k] = datos_extra[k]
	nav.reconstruir(datos)
	return nav


func _punto_sobre_calzada(ciudad: Ciudad, p: Vector3, vid: int) -> bool:
	if not ciudad.vias.has(vid):
		return false
	var v: Dictionary = ciudad.vias[vid]
	var p2 := Vector2(p.x, p.z)
	var q: Vector2 = (v.curva as Curve2D).get_closest_point(p2)
	return p2.distance_to(q) < float(v.calzada) * 0.5 - 0.15


func _p01_vereda_recta() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-40, 40), Vector2(40, 40), "Calle")
	if not c.confirmar(v):
		return {"estado": "FAIL", "detalle": "No se pudo trazar calle recta: " + str(v.error)}
	var nav := _crear_nav(c)
	# Mismo lado (sur de la calle: z = 40 + 4.15)
	var o := Vector3(-35.0, c.altura(Vector2(-35, 44.15)), 44.15)
	var d := Vector3(35.0, c.altura(Vector2(35, 44.15)), 44.15)
	var r := nav.calcular_ruta(o, d)
	if not bool(r.ok) or (r.puntos as PackedVector3Array).size() < 2:
		return {"estado": "FAIL", "detalle": "Ruta recta falló: " + str(r.motivo)}
	for pt: Vector3 in r.puntos:
		if _punto_sobre_calzada(c, pt, v.id):
			return {"estado": "FAIL", "detalle": "Un punto de la ruta invadió la calzada: " + str(pt)}
	# Verificar que NO conecta automáticamente vereda opuesta sin paso peatonal.
	var d_op := Vector3(35.0, c.altura(Vector2(35, 35.85)), 35.85)
	var r_op := nav.calcular_ruta(o, d_op)
	if bool(r_op.ok):
		return {"estado": "FAIL", "detalle": "Conectó veredas opuestas sin paso peatonal válido"}
	nav.free()
	return {"estado": "PASS", "detalle": "Distancia %.1fm, %d puntos sobre vereda, bloqueo cruce ilegal OK" % [float(r.distancia_m), (r.puntos as PackedVector3Array).size()]}


func _p02_vereda_curva() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-40, 40), Vector2(20, 95), "Calle", Vector2(25, 40))
	if not c.confirmar(v):
		return {"estado": "FAIL", "detalle": "No se pudo trazar curva: " + str(v.error)}
	var nav := _crear_nav(c)
	var curva: Curve2D = v.curva
	var p0 := curva.sample_baked(4.0) + Vector2(0, 4.15)
	var p1 := curva.sample_baked(float(v.largo) - 4.0) + Vector2(-4.15, 0)
	var r := nav.calcular_ruta(Vector3(p0.x, c.altura(p0), p0.y), Vector3(p1.x, c.altura(p1), p1.y))
	if not bool(r.ok) or (r.puntos as PackedVector3Array).size() < 6:
		return {"estado": "FAIL", "detalle": "Ruta curva insuficiente o fallida: " + str(r.motivo)}
	for pt: Vector3 in r.puntos:
		if _punto_sobre_calzada(c, pt, v.id):
			return {"estado": "FAIL", "detalle": "Ruta curva cortó sobre la calzada en " + str(pt)}
	nav.free()
	return {"estado": "PASS", "detalle": "Curva seguida en %d puntos (%.1fm) sin invadir calzada" % [(r.puntos as PackedVector3Array).size(), float(r.distancia_m)]}


func _p03_esquina_cerrada() -> Dictionary:
	var c := _crear_ciudad_base()
	var v1 := c.trazar(Vector2(-35, 50), Vector2(20, 50), "Calle")
	var ok1 := c.confirmar(v1)
	var v2 := c.trazar(Vector2(20, 50), Vector2(-10, 90), "Calle")
	var ok2 := c.confirmar(v2)
	if not ok1 or not ok2:
		return {"estado": "FAIL", "detalle": "No se pudo construir esquina cerrada: %s / %s" % [str(v1.error), str(v2.error)]}
	var nav := _crear_nav(c)
	var o := Vector3(-15.0, c.altura(Vector2(-15, 54.15)), 54.15)
	var c2: Curve2D = v2.curva
	var p2 := c2.sample_baked(24.0)
	var t2 := (c2.sample_baked(25.0) - c2.sample_baked(23.0)).normalized()
	var n2 := Vector2(-t2.y, t2.x)
	var d2 := p2 + n2 * 4.15
	var d := Vector3(d2.x, c.altura(d2), d2.y)
	var r := nav.calcular_ruta(o, d)
	nav.free()
	if not bool(r.ok):
		return {"estado": "FAIL", "detalle": "Sin continuidad en esquina cerrada: " + str(r.motivo)}
	return {"estado": "PASS", "detalle": "Esquina cerrada continua (%.1fm, %d puntos)" % [float(r.distancia_m), (r.puntos as PackedVector3Array).size()]}


func _p04_interseccion() -> Dictionary:
	var c := _crear_ciudad_base()
	var v1 := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	var ok1 := c.confirmar(v1)
	var v2 := c.trazar(Vector2(0, 22), Vector2(0, 95), "Calle")
	var ok2 := c.confirmar(v2)
	if not ok1 or not ok2:
		return {"estado": "FAIL", "detalle": "Fallo al crear intersección: %s / %s" % [str(v1.error), str(v2.error)]}
	var nav := _crear_nav(c)
	var o := Vector3(-30.0, c.altura(Vector2(-30, 59.15)), 59.15)
	var d := Vector3(4.15, c.altura(Vector2(4.15, 85.0)), 85.0)
	var r := nav.calcular_ruta(o, d)
	nav.free()
	if not bool(r.ok):
		return {"estado": "FAIL", "detalle": "Ruta por intersección falló: " + str(r.motivo)}
	return {"estado": "PASS", "detalle": "Intersección en cruz navegada (%.1fm, cruces=%d)" % [float(r.distancia_m), (r.get("cruces_en_ruta", []) as Array).size()]}


func _p05_paso_cebra() -> Dictionary:
	var c := _crear_ciudad_base()
	var v1 := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v1)
	var v2 := c.trazar(Vector2(0, 22), Vector2(0, 95), "Calle")
	c.confirmar(v2)
	c.colocar_senal("paso_peatonal", Vector2(10, 55), 0.0, v1.id)
	var nav := _crear_nav(c)
	var o := Vector3(-20.0, c.altura(Vector2(-20, 59.15)), 59.15)
	var d := Vector3(-20.0, c.altura(Vector2(-20, 50.85)), 50.85)
	var r := nav.calcular_ruta(o, d, {"solo_cebra": true})
	var cruces: Array = r.get("cruces_en_ruta", [])
	if not bool(r.ok) or cruces.is_empty():
		nav.free()
		return {"estado": "FAIL", "detalle": "No usó paso de cebra: ok=%s cruces=%d motivo=%s" % [str(r.ok), cruces.size(), str(r.motivo)]}

	# Probar espera ante vehículo ocupando el paso, cancelación previa y finalización segura.
	var c_info: Dictionary = cruces[0].cruce
	var cid := str(cruces[0].cruce_id)
	var ag := AgentePeatonal.new(1, o, 1.4)
	ag.asignar_destino(nav, d, {"solo_cebra": true})
	# Colocar vehículo controlado justo en el paso de cebra.
	nav.actualizar_vehiculos_activos([{
		"id": 99,
		"posicion": c_info.centro,
		"velocidad": Vector3.ZERO,
		"rapidez": 0.0,
		"largo": 4.8,
		"ancho": 2.0,
	}])
	var espero := false
	for _i in 300:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_ESPERANDO_CRUCE:
			espero = true
			break
	if not espero:
		nav.free()
		return {"estado": "FAIL", "detalle": "Agente no esperó ante vehículo en paso de cebra (estado=%s)" % ag.estado}

	# Verificar cancelación permitida antes de iniciar cruce.
	if not SeguridadVial.puede_cancelar_cruce(ag.estado):
		nav.free()
		return {"estado": "FAIL", "detalle": "No permitió cancelar cruce aún no iniciado"}

	# Despejar vehículo y permitir inicio de cruce.
	nav.actualizar_vehiculos_activos([])
	var inicio_cruce := false
	for _i in 40:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_CRUZANDO:
			inicio_cruce = true
			break
	if not inicio_cruce:
		nav.free()
		return {"estado": "FAIL", "detalle": "Agente no inició cruce al despejarse el paso"}
	# Una vez iniciado, NO debe cancelar a mitad de calzada y debe completarlo.
	if ag.cancelar_cruce_pendiente():
		nav.free()
		return {"estado": "FAIL", "detalle": "Canceló indebidamente un cruce ya iniciado"}
	for _i in 600:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_LLEGADO:
			break
	if ag.estado != AgentePeatonal.ESTADO_LLEGADO:
		nav.free()
		return {"estado": "FAIL", "detalle": "Agente no completó el cruce hasta el destino (estado=%s)" % ag.estado}
	nav.free()
	return {"estado": "PASS", "detalle": "Cebra usado (%s), espera ante vehículo, cancelación previa y cruce completo OK" % cid}


func _p06_semaforo_peatonal() -> Dictionary:
	var c := _crear_ciudad_base()
	var v1 := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v1)
	var v2 := c.trazar(Vector2(0, 22), Vector2(0, 95), "Calle")
	c.confirmar(v2)
	for n: Vector2i in c.nodos:
		c.configurar_cruce(n, {"tipo": "semaforo", "fase_offset": 0.0})
	var nav := _crear_nav(c)
	var o := Vector3(-16.0, c.altura(Vector2(-16, 59.15)), 59.15)
	var d := Vector3(-16.0, c.altura(Vector2(-16, 50.85)), 50.85)
	var r := nav.calcular_ruta(o, d)
	var cruces: Array = r.get("cruces_en_ruta", [])
	if not bool(r.ok) or cruces.is_empty():
		nav.free()
		return {"estado": "FAIL", "detalle": "Sin cruce semaforizado en ruta"}
	var cid := str(cruces[0].cruce_id)
	# Forzar rojo peatonal (vehicular verde).
	nav.actualizar_fase_cruce(cid, false, "verde")
	var ag := AgentePeatonal.new(2, o, 1.4)
	ag.asignar_destino(nav, d)
	var detuvo_rojo := false
	for _i in 300:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_ESPERANDO_CRUCE and ag.motivo_estado == "semaforo_rojo_peatonal":
			detuvo_rojo = true
			break
	if not detuvo_rojo:
		nav.free()
		return {"estado": "FAIL", "detalle": "No respetó semáforo peatonal en rojo (estado=%s, motivo=%s)" % [ag.estado, ag.motivo_estado]}
	# Cambiar a verde peatonal y comprobar cruce exitoso.
	nav.actualizar_fase_cruce(cid, true, "rojo")
	for _i in 600:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_LLEGADO:
			break
	var ok := ag.estado == AgentePeatonal.ESTADO_LLEGADO
	nav.free()
	return {"estado": "PASS" if ok else "FAIL", "detalle": "Detención en rojo peatonal y cruce al pasar a verde OK" if ok else "No completó tras luz verde"}


func _p07_rotonda() -> Dictionary:
	# Construir rotonda como curva cerrada con vereda exterior (geometría compatible con 02E.4).
	var curva := Curve2D.new()
	curva.bake_interval = 0.5
	var radio := 16.0
	var centro := Vector2(0.0, 60.0)
	var n_pts := 12
	for i in n_pts + 1:
		var ang := TAU * float(i % n_pts) / float(n_pts)
		curva.add_point(centro + Vector2(cos(ang), sin(ang)) * radio)
	var via_rot := {
		"id": 70,
		"tipo": "Calle",
		"perfil": "unica",
		"inversa": false,
		"curva": curva,
		"cerrada": true,
		"largo": curva.get_baked_length(),
		"calzada": 5.0,
		"ancho": 8.0,
		"acera_cfg": {"lado": "izquierda", "ancho": 1.6, "franja_verde": false, "material": "hormigon"},
		"cortes": {},
		"tramos": [],
		"radios_borde": Vector2(radio, radio),
		"caja": Rect2(centro - Vector2(24, 24), Vector2(48, 48)),
		"estado": "Abierta",
	}
	var datos := AdaptadorPeatonal.esquema_vacio()
	datos["vias"] = [via_rot]
	var nav := NavegacionPeatonal.new()
	nav.reconstruir(datos)
	var o := Vector3(centro.x + radio + 3.3, 0.0, centro.y)
	var d := Vector3(centro.x - radio - 3.3, 0.0, centro.y)
	var r := nav.calcular_ruta(o, d)
	if not bool(r.ok) or (r.puntos as PackedVector3Array).size() < 6:
		nav.free()
		return {"estado": "FAIL", "detalle": "No navegó anillo exterior de rotonda: " + str(r.motivo)}
	for pt: Vector3 in r.puntos:
		var dist_c := Vector2(pt.x, pt.z).distance_to(centro)
		if dist_c < radio + 1.5:
			nav.free()
			return {"estado": "FAIL", "detalle": "Ruta de rotonda invadió la calzada circular (r=%.2f)" % dist_c}
	nav.free()
	return {"estado": "PASS", "detalle": "Anillo peatonal de rotonda rodeado en %d puntos (%.1fm)" % [(r.puntos as PackedVector3Array).size(), float(r.distancia_m)]}


func _p08_vivienda_procedural() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v)
	var sol := c.proponer("Solar", Vector2(0, 68), 0.0, true, Vector2(18, 19))
	c.confirmar(sol)
	var casa := c.proponer("R02", sol.p, 0.0)
	if not c.confirmar(casa):
		return {"estado": "FAIL", "detalle": "No se pudo crear vivienda R02: " + str(casa.error)}
	var nav := _crear_nav(c)
	var accesos := nav.obtener_accesos(int(casa.id))
	var puerta_ok := Vector3.INF
	var hay_vehicular := false
	for acc: Dictionary in accesos:
		if str(acc.tipo) == "puerta" and bool(acc.habilitado):
			puerta_ok = acc.posicion
		if str(acc.tipo) == "vehicular":
			hay_vehicular = true
	if not puerta_ok.is_finite():
		nav.free()
		return {"estado": "FAIL", "detalle": "Vivienda procedural sin puerta peatonal habilitada: " + str(accesos)}
	var dest_vereda := Vector3(32.0, c.altura(Vector2(32, 59.15)), 59.15)
	var r := nav.calcular_ruta(puerta_ok, dest_vereda)
	nav.free()
	if not bool(r.ok):
		return {"estado": "FAIL", "detalle": "No conectó puerta de R02 a vereda: " + str(r.motivo)}
	return {"estado": "PASS", "detalle": "Puerta R02 conectada a vereda (%.1fm, vehicular_separado=%s)" % [float(r.distancia_m), str(hay_vehicular)]}


func _p09_vivienda_personalizada() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v)
	var y0 := c.altura(Vector2(0, 68))
	# Vivienda personalizada válida con puerta abierta y muro lateral.
	var reg_ok := {
		"id": "viv_pers_test_1",
		"nombre": "Casa Custom Test",
		"parcela_mundo_id": 501,
		"posicion": Vector3(0, y0, 68),
		"giro": 0.0,
		"cota": y0,
		"puertas": [
			{"id": "p_frente", "subtipo": "principal", "nivel": 0, "posicion": Vector3(0, y0, 64.0), "abierta": true},
			{"id": "p_garaje", "subtipo": "garaje", "nivel": 0, "posicion": Vector3(4, y0, 64.0), "abierta": false},
		],
		"acceso_peatonal": Vector2(0, 62.0),
		"cajas_colision": [
			{"centro": Vector2(-3.0, 64.0), "eje": Vector2.RIGHT, "mitad": Vector2(2.2, 0.12), "base": y0, "alto": 2.7, "tipo": "pared", "nivel": 0},
			{"centro": Vector2(3.0, 64.0), "eje": Vector2.RIGHT, "mitad": Vector2(2.2, 0.12), "base": y0, "alto": 2.7, "tipo": "pared", "nivel": 0},
		],
	}
	# Vivienda personalizada sin puertas ni acceso -> debe marcarse inaccesible.
	var reg_inacc := {
		"id": "viv_pers_sin_puerta",
		"nombre": "Casa Sin Puerta",
		"parcela_mundo_id": 502,
		"posicion": Vector3(22, y0, 68),
		"giro": 0.0,
		"cota": y0,
		"puertas": [],
		"acceso_peatonal": Vector2.ZERO,
		"cajas_colision": [],
	}
	c.registrar_vivienda_personalizada(reg_ok)
	c.registrar_vivienda_personalizada(reg_inacc)
	var nav := _crear_nav(c)
	var accs_ok := nav.obtener_accesos(501)
	var accs_inacc := nav.obtener_accesos(502)
	var p_inicio := Vector3.INF
	for a: Dictionary in accs_ok:
		if str(a.tipo) == "puerta" and bool(a.habilitado):
			p_inicio = a.posicion
	var marcada_inacc := not accs_inacc.is_empty() and not bool(accs_inacc[0].habilitado) and not str(accs_inacc[0].motivo).is_empty()
	if not p_inicio.is_finite() or not marcada_inacc:
		nav.free()
		return {"estado": "FAIL", "detalle": "Fallo accesos personalizada: ok=%s inacc=%s" % [str(accs_ok), str(accs_inacc)]}
	var dest := Vector3(28.0, c.altura(Vector2(28, 59.15)), 59.15)
	var r := nav.calcular_ruta(p_inicio, dest)
	nav.free()
	if not bool(r.ok):
		return {"estado": "FAIL", "detalle": "Ruta desde vivienda personalizada falló: " + str(r.motivo)}
	return {"estado": "PASS", "detalle": "Personalizada conectada (%.1fm) y vivienda sin puerta marcada inaccesible" % float(r.distancia_m)}


func _crear_escenario_porton(abierta: bool) -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v)
	var sol := c.proponer("Solar", Vector2(0, 68), 0.0, true, Vector2(18, 19))
	c.confirmar(sol)
	var casa := c.proponer("R01", sol.p, 0.0)
	c.confirmar(casa)
	var datos := adaptador.extraer_desde_ciudad(c)
	var y0 := c.altura(Vector2(0, 61.2))
	# Cerco perimetral completo con vano en el portón (x = -1..1, z = 61.2).
	var obs: Array = datos["obstaculos"]
	obs.append({"id": "cerco_izq", "tipo": "cerco", "centro": Vector2(-5.5, 61.2), "eje": Vector2.RIGHT, "mitad": Vector2(4.4, 0.12), "base": y0, "alto": 1.8})
	obs.append({"id": "cerco_der", "tipo": "cerco", "centro": Vector2(5.5, 61.2), "eje": Vector2.RIGHT, "mitad": Vector2(4.4, 0.12), "base": y0, "alto": 1.8})
	var portones: Array = datos["portones"]
	var pid := &"porton_casa_1"
	portones.append({
		"id": pid,
		"edificio_id": int(casa.id),
		"a": Vector3(-1.0, y0, 61.2),
		"b": Vector3(1.0, y0, 61.2),
		"centro": Vector3(0.0, y0, 61.2),
		"eje": Vector2.RIGHT,
		"normal": Vector2(0.0, -1.0),
		"ancho": 2.0,
		"alto": 1.9,
		"tipo": "peatonal",
		"abierta": abierta,
		"limites": AABB(Vector3(-1.1, y0, 61.0), Vector3(2.2, 2.0, 0.4)),
	})
	if not abierta:
		obs.append({
			"id": str(pid),
			"tipo": "porton_cerrado",
			"centro": Vector2(0.0, 61.2),
			"eje": Vector2.RIGHT,
			"mitad": Vector2(1.0, 0.14),
			"base": y0,
			"alto": 1.9,
			"bloqueo_id": pid,
		})
	var nav := NavegacionPeatonal.new()
	nav.reconstruir(datos)
	return {"ciudad": c, "casa_id": int(casa.id), "nav": nav, "porton_id": pid}


func _p10_cerco_porton_cerrado() -> Dictionary:
	var ctx := _crear_escenario_porton(false)
	var c: Ciudad = ctx.ciudad
	var nav: NavegacionPeatonal = ctx.nav
	var accs := nav.obtener_accesos(int(ctx.casa_id))
	var pos_puerta: Vector3 = accs[0].posicion if not accs.is_empty() else Vector3(0, 0, 64)
	var dest := Vector3(28.0, c.altura(Vector2(28, 59.15)), 59.15)
	var r := nav.calcular_ruta(pos_puerta, dest)
	nav.free()
	if bool(r.ok):
		return {"estado": "FAIL", "detalle": "Atravesó cerco/portón cerrado (distancia=%.1fm)" % float(r.distancia_m)}
	return {"estado": "PASS", "detalle": "Portón cerrado bloqueó la salida correctamente (motivo=%s)" % str(r.motivo)}


func _p11_porton_abierto() -> Dictionary:
	var ctx := _crear_escenario_porton(false)
	var c: Ciudad = ctx.ciudad
	var nav: NavegacionPeatonal = ctx.nav
	var accs := nav.obtener_accesos(int(ctx.casa_id))
	var pos_puerta: Vector3 = accs[0].posicion
	var dest := Vector3(28.0, c.altura(Vector2(28, 59.15)), 59.15)
	var r_cerrado := nav.calcular_ruta(pos_puerta, dest)
	var rev_antes := nav.obtener_revision()
	nav.establecer_estado_porton(ctx.porton_id, true)
	var rev_despues := nav.obtener_revision()
	var r_abierto := nav.calcular_ruta(pos_puerta, dest)
	nav.free()
	if bool(r_cerrado.ok) or not bool(r_abierto.ok) or rev_despues <= rev_antes:
		return {"estado": "FAIL", "detalle": "Transición cerrado->abierto falló (cerrado=%s abierto=%s rev %d->%d)" % [str(r_cerrado.ok), str(r_abierto.ok), rev_antes, rev_despues]}
	return {"estado": "PASS", "detalle": "Al abrir portón se recuperó ruta (%.1fm, rev %d->%d)" % [float(r_abierto.distancia_m), rev_antes, rev_despues]}


func _p12_paradero() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v)
	c.colocar_mobiliario("paradero", Vector2(12, 60.5), c.giro_hacia(Vector2(0, -1)), v.id, false)
	var nav := _crear_nav(c)
	var slots := nav.obtener_posiciones_paradero()
	if slots.is_empty():
		nav.free()
		return {"estado": "FAIL", "detalle": "No se extrajeron posiciones de espera del paradero"}
	var origen := Vector3(-25.0, c.altura(Vector2(-25, 59.15)), 59.15)
	var ag := AgentePeatonal.new(12, origen, 1.5)
	if not ag.asignar_destino(nav, slots[0], {}, 2.0):
		nav.free()
		return {"estado": "FAIL", "detalle": "No pudo calcular ruta al paradero: " + ag.motivo_estado}
	var espero_paradero := false
	for _i in 400:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_ESPERANDO_PARADERO:
			espero_paradero = true
			break
	nav.free()
	return {"estado": "PASS" if espero_paradero else "FAIL", "detalle": "Agente llegó al paradero (%d slots) y entró en espera válida" % slots.size() if espero_paradero else "No alcanzó espera en paradero (%s)" % ag.estado}


func _p13_calle_eliminada() -> Dictionary:
	var c := _crear_ciudad_base()
	var v1 := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v1)
	var v2 := c.trazar(Vector2(0, 55), Vector2(0, 105), "Calle")
	c.confirmar(v2)
	var nav := _crear_nav(c)
	var o := Vector3(-25.0, c.altura(Vector2(-25, 59.15)), 59.15)
	var d := Vector3(4.15, c.altura(Vector2(4.15, 95.0)), 95.0)
	var r1 := nav.calcular_ruta(o, d)
	if not bool(r1.ok):
		nav.free()
		return {"estado": "FAIL", "detalle": "Ruta inicial antes de demoler falló"}
	c.demoler(v2.id)
	var datos_post := adaptador.extraer_desde_ciudad(c)
	nav.actualizar_region(AABB(Vector3(-20, -10, 50), Vector3(40, 40, 65)), datos_post)
	var r2 := nav.calcular_ruta(o, d)
	nav.free()
	if bool(r2.ok):
		return {"estado": "FAIL", "detalle": "Siguió devolviendo ruta sobre calle eliminada"}
	return {"estado": "PASS", "detalle": "Ruta invalidada tras eliminar calle (rev %d->%d, motivo=%s)" % [int(r1.revision), int(r2.revision), str(r2.motivo)]}


func _p14_obstaculo_temporal() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v)
	var nav := _crear_nav(c)
	var o := Vector3(-30.0, c.altura(Vector2(-30, 59.15)), 59.15)
	var d := Vector3(30.0, c.altura(Vector2(30, 59.15)), 59.15)
	var r_ini := nav.calcular_ruta(o, d)
	var y0 := c.altura(Vector2(0, 59.15))
	var box := AABB(Vector3(-3.0, y0 - 2.0, 56.5), Vector3(6.0, 5.0, 6.0))
	nav.establecer_bloqueo(&"obra_calle", box, true)
	var r_bloq := nav.calcular_ruta(o, d)
	nav.establecer_bloqueo(&"obra_calle", box, false)
	var r_rec := nav.calcular_ruta(o, d)
	nav.free()
	if not bool(r_ini.ok) or bool(r_bloq.ok) or not bool(r_rec.ok):
		return {"estado": "FAIL", "detalle": "Bloqueo temporal inconsistente: ini=%s bloq=%s rec=%s" % [str(r_ini.ok), str(r_bloq.ok), str(r_rec.ok)]}
	return {"estado": "PASS", "detalle": "Obstáculo temporal bloqueó tramo y se recuperó al retirarlo"}


func _p15_destino_inaccesible() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-45, 55), Vector2(45, 55), "Calle")
	c.confirmar(v)
	var nav := _crear_nav(c)
	var o := Vector3(-20.0, c.altura(Vector2(-20, 59.15)), 59.15)
	var d_lejos := Vector3(220.0, 0.0, -210.0)
	var r := nav.calcular_ruta(o, d_lejos)
	nav.free()
	if bool(r.ok) or not (r.puntos as PackedVector3Array).is_empty() or str(r.motivo).is_empty():
		return {"estado": "FAIL", "detalle": "No rechazó destino inaccesible limpiamente: " + str(r)}
	return {"estado": "PASS", "detalle": "Destino inaccesible rechazado sin teletransporte (motivo=%s)" % str(r.motivo)}


func _p16_pendiente_terreno() -> Dictionary:
	var c := _crear_ciudad_base()
	var v := c.trazar(Vector2(-30, 55), Vector2(30, 55), "Calle")
	c.confirmar(v)
	# 1. Pendiente suave (12%) -> debe ser transitable y reflejar Y del terreno.
	var datos_suave := adaptador.extraer_desde_ciudad(c)
	datos_suave["altura_fn"] = func(x: float, _z: float) -> float: return x * 0.12
	var nav := NavegacionPeatonal.new()
	nav.reconstruir(datos_suave)
	var r_suave := nav.calcular_ruta(Vector3(-25.0, -3.0, 59.15), Vector3(25.0, 3.0, 59.15))
	var pts_s: PackedVector3Array = r_suave.get("puntos", PackedVector3Array())
	var y_ok := bool(r_suave.ok) and pts_s.size() >= 2 and pts_s[pts_s.size() - 1].y > pts_s[0].y + 3.0

	# 2. Acantilado/pendiente excesiva (70% > 38%) -> debe rechazar conexión.
	var datos_fuerte := adaptador.extraer_desde_ciudad(c)
	datos_fuerte["altura_fn"] = func(x: float, _z: float) -> float: return 0.0 if x < 0.0 else x * 0.70
	nav.reconstruir(datos_fuerte)
	var r_fuerte := nav.calcular_ruta(Vector3(-25.0, 0.0, 59.15), Vector3(25.0, 17.5, 59.15))
	nav.free()
	if not y_ok or bool(r_fuerte.ok):
		return {"estado": "FAIL", "detalle": "Pendiente suave=%s fuerte=%s" % [str(y_ok), str(r_fuerte.ok)]}
	return {"estado": "PASS", "detalle": "Pendiente suave 12%% transitable (ΔY=%.1fm) y pendiente 70%% bloqueada" % (pts_s[pts_s.size() - 1].y - pts_s[0].y)}


func _p17_reconstruccion_red() -> Dictionary:
	var c := _crear_ciudad_base()
	Barrio.calles(c)
	Barrio.poblar(c)
	var nav := _crear_nav(c)
	var m1 := nav.obtener_metricas()
	nav.reconstruir(adaptador.extraer_desde_ciudad(c))
	var m2 := nav.obtener_metricas()
	nav.reconstruir(adaptador.extraer_desde_ciudad(c))
	var m3 := nav.obtener_metricas()
	nav.free()
	var ok := int(m1.nodos) == int(m2.nodos) and int(m2.nodos) == int(m3.nodos) and int(m3.revision) == int(m1.revision) + 2 and int(m1.nodos) > 50
	return {"estado": "PASS" if ok else "FAIL", "detalle": "Reconstrucción idempotente: nodos=%d aristas=%d rev %d->%d" % [int(m3.nodos), int(m3.aristas), int(m1.revision), int(m3.revision)]}


func _p18_mundo_recargado() -> Dictionary:
	var c1 := _crear_ciudad_base()
	Barrio.integrar(c1)
	var nav := _crear_nav(c1)
	var m1 := nav.obtener_metricas()
	# Simular recarga limpia de mundo desde cero.
	var c2 := _crear_ciudad_base()
	Barrio.integrar(c2)
	nav.reconstruir(adaptador.extraer_desde_ciudad(c2))
	var m2 := nav.obtener_metricas()
	var grafo := nav.obtener_grafo()
	var r := nav.calcular_ruta(grafo.nodos[0].pos, grafo.nodos[grafo.nodos.size() - 1].pos)
	nav.free()
	var ok := int(m1.nodos) == int(m2.nodos) and int(m1.edificios_registrados) == int(m2.edificios_registrados) and int(m2.nodos) > 100
	return {"estado": "PASS" if ok else "FAIL", "detalle": "Mundo recargado consistente (nodos=%d, edificios=%d, ruta_ok=%s)" % [int(m2.nodos), int(m2.edificios_registrados), str(r.ok)]}


func _p19_agentes_simultaneos() -> Dictionary:
	var c := _crear_ciudad_base()
	Barrio.integrar(c)
	var nav := _crear_nav(c)
	var grafo := nav.obtener_grafo()
	var pts: Array[Vector3] = []
	for nd: Dictionary in grafo.nodos:
		if str(nd.tipo) in ["vereda", "esquina", "acceso_edificio"]:
			pts.append(nd.pos)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9019
	var agentes: Array[AgentePeatonal] = []
	var con_ruta := 0
	for i in 50:
		var a := AgentePeatonal.new(i + 1, pts[rng.randi_range(0, pts.size() - 1)], 1.35)
		if a.asignar_destino(nav, pts[rng.randi_range(0, pts.size() - 1)]):
			con_ruta += 1
		agentes.append(a)
	var dist_total := 0.0
	for tick in 120:
		if tick == 60:
			nav.establecer_bloqueo(&"bloqueo_p19", AABB(Vector3(-4, -5, 52), Vector3(8, 12, 8)), true)
		for a: AgentePeatonal in agentes:
			a.paso(nav, 1.0 / 30.0)
	for a: AgentePeatonal in agentes:
		dist_total += a.distancia_recorrida
		if not a.posicion.is_finite():
			nav.free()
			return {"estado": "FAIL", "detalle": "Posición no finita en agente %d" % a.id}
	nav.free()
	var ok := con_ruta >= 40 and dist_total > 150.0
	return {"estado": "PASS" if ok else "FAIL", "detalle": "50 agentes simultáneos: %d/50 con ruta, %.1fm recorridos totales" % [con_ruta, dist_total]}


func _p20_vivienda_paradero_regreso() -> Dictionary:
	var c := _crear_ciudad_base()
	Barrio.integrar(c)
	# Instalar paradero real en la calle principal del barrio (vía 2).
	var v2: Dictionary = c.vias[2]
	var eje: Curve2D = v2.curva
	var p_c := eje.sample_baked(48.0)
	var dir := p_c.direction_to(eje.sample_baked(49.0))
	var lat := dir.orthogonal()
	c.colocar_mobiliario("paradero", p_c + lat * (float(v2.calzada) * 0.5 + 1.8), c.giro_hacia(-lat), 2, false)
	var nav := _crear_nav(c)
	var slots := nav.obtener_posiciones_paradero()
	if slots.is_empty():
		nav.free()
		return {"estado": "FAIL", "detalle": "Sin paradero disponible en Barrio 02E.4"}

	# Buscar una vivienda real del barrio con acceso peatonal habilitado y ruta al paradero.
	var puerta_viv := Vector3.INF
	var viv_id := -1
	for eid: Variant in nav.obtener_grafo().accesos_por_edificio:
		var accs := nav.obtener_accesos(int(eid))
		for a: Dictionary in accs:
			if str(a.tipo) == "puerta" and bool(a.habilitado):
				var test_r := nav.calcular_ruta(a.posicion, slots[0])
				if bool(test_r.ok) and float(test_r.distancia_m) > 8.0:
					puerta_viv = a.posicion
					viv_id = int(eid)
					break
		if puerta_viv.is_finite():
			break
	if not puerta_viv.is_finite():
		nav.free()
		return {"estado": "FAIL", "detalle": "No se encontró vivienda conectada al paradero en Barrio 02E.4"}

	# 1. Ida: vivienda -> paradero + espera.
	var ag := AgentePeatonal.new(20, puerta_viv, 1.5)
	if not ag.asignar_destino(nav, slots[0], {}, 2.0):
		nav.free()
		return {"estado": "FAIL", "detalle": "Fallo ruta ida vivienda->paradero: " + ag.motivo_estado}
	var espero := false
	for _i in 2000:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_ESPERANDO_PARADERO:
			espero = true
		if ag.estado == AgentePeatonal.ESTADO_LLEGADO:
			break
	if not espero or ag.estado != AgentePeatonal.ESTADO_LLEGADO:
		nav.free()
		return {"estado": "FAIL", "detalle": "No completó ida y espera en paradero (espero=%s, estado=%s)" % [str(espero), ag.estado]}

	# 2. Regreso: paradero -> vivienda.
	if not ag.asignar_destino(nav, puerta_viv):
		nav.free()
		return {"estado": "FAIL", "detalle": "Fallo ruta regreso paradero->vivienda: " + ag.motivo_estado}
	for _i in 2000:
		ag.paso(nav, 0.1)
		if ag.estado == AgentePeatonal.ESTADO_LLEGADO:
			break
	var regreso_ok := ag.estado == AgentePeatonal.ESTADO_LLEGADO and ag.posicion.distance_to(puerta_viv) < 1.5
	var dist_tot := ag.distancia_recorrida
	nav.free()
	return {"estado": "PASS" if regreso_ok else "FAIL", "detalle": "Vivienda #%d -> paradero (espera) -> regreso completado (%.1fm totales)" % [viv_id, dist_tot] if regreso_ok else "No completó regreso (estado=%s)" % ag.estado}
