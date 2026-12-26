extends RefCounted
## QA01 reserva simultanea, QA02 entrada/salida de garaje, QA04 estacionamiento publico.

const Base = preload("res://tests/qa_urbanismo_v2/base.gd")
const Estacionamiento = preload("res://simulation/urbanismo/estacionamiento.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")


func correr(ctx: Base.Contexto) -> void:
	_qa01(ctx)
	_qa04(ctx)
	_qa02(ctx)


func _escenario_básico() -> Dictionary:
	## Una calle con un R01 (1 plaza) y un P10 (6 plazas) terminados.
	var mapa := Base.Mapa.new(Base.SEMILLA, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.via(c, Vector2(20, 60), Vector2(120, 60), "Calle", "doble")
	Base.via(c, Vector2(20, 30), Vector2(120, 30), "Calle", "doble")
	var r01 := Base.edif(c, "R01", Vector2(70, 40), 0.0)
	var p10 := Base.edif(c, "P10", Vector2(70, 85), 0.0)
	for id in [r01, p10]:
		if id >= 0:
			Base.terminar(c, id)
	return {ciudad = c, mapa = mapa, r01 = r01, p10 = p10}


func _qa01(ctx: Base.Contexto) -> void:
	var esc := _escenario_básico()
	var c = esc.ciudad
	var est := Estacionamiento.new()
	var rid: int = esc.r01
	var plazas := est.plazas_de(c, rid)
	if rid < 0 or plazas.size() != 1:
		ctx.anotar("QA01", "BLOQUEADO", "escenario R01",
			"1 plaza disponible", "r01=%d plazas=%d" % [rid, plazas.size()])
		return
	var tipo_civil := 0
	# 1) Primera reserva OK.
	var p1: Dictionary = est.reservar_plaza(c, rid, 101, tipo_civil)
	var ok1: bool = not p1.is_empty() and int(p1.get("plaza_idx", -1)) == 0
	# 2) Segunda solicitud "en el mismo paso" (sin liberar entre medias) debe fallar.
	var p2: Dictionary = est.reservar_plaza(c, rid, 102, tipo_civil)
	var rech_cap := int(est.rechazos_capacidad)
	# 3) Re-reserva del mismo vehiculo debe ser idempotente (misma plaza).
	var p1b: Dictionary = est.reservar_plaza(c, rid, 101, tipo_civil)
	var ok_idem: bool = not p1b.is_empty() and int(p1b.get("plaza_idx", -1)) == 0
	# 4) Liberar y reintentar con el segundo vehiculo.
	est.liberar_plaza(rid, 0, 101)
	var p3: Dictionary = est.reservar_plaza(c, rid, 102, tipo_civil)
	var ok3: bool = not p3.is_empty() and int(p3.get("plaza_idx", -1)) == 0
	# 5) Nunca dos vehiculos en la misma clave.
	var duplicados := 0
	var vistos := {}
	for k: String in est.ocupadas:
		if vistos.has(k):
			duplicados += 1
		vistos[k] = true
	# 6) Vehiculo pesado/incompatible no puede tomar la plaza.
	est.liberar_vehiculo(102)
	var antes_cat := int(est.rechazos_categoria)
	var p_pesado: Dictionary = est.reservar_plaza(c, rid, 103, 5)
	var pesado_rechazado: bool = p_pesado.is_empty() and int(est.rechazos_categoria) > antes_cat
	var p_libre: Dictionary = est.reservar_plaza(c, rid, 104, tipo_civil)
	var ok_liberado: bool = not p_libre.is_empty()
	var estado := "PASS"
	var observado := "p1=%s p2_vacio=%s rech_cap=%d idem=%s tras_liberar=%s pesado_rech=%s" % [
		str(ok1), str(p2.is_empty()), rech_cap, str(ok_idem), str(ok3), str(pesado_rechazado)]
	if not (ok1 and p2.is_empty() and rech_cap >= 1 and ok_idem and ok3 and duplicados == 0 and pesado_rechazado and ok_liberado):
		estado = "FAIL"
	ctx.anotar("QA01", estado, "R01 con 1 plaza; dos vehiculos reservan en el mismo paso",
		"Exclusividad: 1 sola reserva, 2a rechazada, re-reserva idempotente, liberacion permite nuevo ingreso, pesado rechazado",
		observado,
		"Estacionamiento.reservar_plaza/liberar_plaza; plaza_idx=%s ocupadas=%s" % [
			str(p1.get("plaza_idx", "?")), str(est.ocupadas)])


func _qa04(ctx: Base.Contexto) -> void:
	var esc := _escenario_básico()
	var c = esc.ciudad
	var est := Estacionamiento.new()
	var pid: int = esc.p10
	var plazas := est.plazas_de(c, pid)
	var fallos: Array[String] = []
	if pid < 0 or plazas.size() != 6:
		ctx.anotar("QA04", "BLOQUEADO", "escenario P10",
			"6 plazas disponibles", "p10=%d plazas=%d" % [pid, plazas.size()])
		return
	# Capacidad: 6 reservas simultaneas (mismo paso) con plazas distintas.
	var idx_usados := {}
	var logros := 0
	for i in 6:
		var p: Dictionary = est.reservar_plaza(c, pid, 200 + i, 0)
		if not p.is_empty():
			logros += 1
			var ix := int(p.get("plaza_idx", -1))
			if idx_usados.has(ix):
				fallos.append("plaza_idx duplicado %d" % ix)
			idx_usados[ix] = true
	if logros != 6 or idx_usados.size() != 6:
		fallos.append("capacidad: logros=%d unicos=%d" % [logros, idx_usados.size()])
	# Septimo intento simultaneo: debe fallar por capacidad.
	var p7: Dictionary = est.reservar_plaza(c, pid, 210, 0)
	if not p7.is_empty():
		fallos.append("7a reserva aceptada con capacidad llena")
	# Salida: liberar una plaza y reutilizarla.
	est.liberar_plaza(pid, 0, 200)
	var p8: Dictionary = est.reservar_plaza(c, pid, 211, 0)
	if p8.is_empty() or int(p8.get("plaza_idx", -1)) != 0:
		fallos.append("plaza liberada no reutilizable: %s" % str(p8))
	# Cambio de destino: el vehiculo 211 deja P10 y reserva en R01.
	est.liberar_vehiculo(211)
	var rid: int = esc.r01
	var pr01: Dictionary = est.reservar_plaza(c, rid, 211, 0)
	if pr01.is_empty():
		fallos.append("cambio de destino a R01 fallo")
	# Incompatibles: bus (41) y camion (5) no deben tomar plazas civiles.
	var antes := int(est.rechazos_categoria) + int(est.rechazos_capacidad)
	var pb: Dictionary = est.reservar_plaza(c, pid, 212, 41)
	var pc: Dictionary = est.reservar_plaza(c, pid, 213, 5)
	if not pb.is_empty() or not pc.is_empty():
		fallos.append("bus/camion aceptados en P10")
	# Coherencia del mapa de ocupacion: sin claves invalidas ni doble uso.
	var claves_ok := true
	for k: String in est.ocupadas:
		var partes := k.split(":")
		var idx_ok := false
		if partes.size() == 2:
			var ix := int(partes[1])
			var eid := int(partes[0])
			var n_plazas := plazas.size() if eid == pid else est.plazas_de(c, eid).size()
			idx_ok = ix >= 0 and ix < n_plazas and (eid == pid or eid == esc.r01)
		if not idx_ok:
			claves_ok = false
	if not claves_ok:
		fallos.append("ocupadas con clave invalida: %s" % str(est.ocupadas))
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	ctx.anotar("QA04", estado, "P10 estacionamiento publico, 6 plazas",
		"6 reservas simultaneas en plazas distintas, 7a rechazada, salida reutiliza plaza, cambio de destino, incompatibles rechazados",
		"fallos=%s ocupadas=%s rechazos(cap=%d,cat=%d)" % [
			str(fallos), str(est.ocupadas), est.rechazos_capacidad, est.rechazos_categoria],
		"Estacionamiento.reservar_plaza; plazas=%d" % plazas.size())


func _qa02(ctx: Base.Contexto) -> void:
	## Escenario integral: vehiculo sale de garaje mientras otro solicita la misma plaza.
	## Todas las viviendas tienen exactamente 1 plaza -> maxima contencion.
	var mapa := Base.Mapa.new(Base.SEMILLA + 7, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	var b := Base.barrio_3_manzanas(c, 1)
	var foco: int = b.viviendas[0] if not b.viviendas.is_empty() else -1
	var est := Estacionamiento.new()
	if foco < 0 or est.plazas_de(c, foco).size() != 1:
		ctx.anotar("QA02", "BLOQUEADO", "escenario garaje",
			"vivienda con 1 plaza", "foco=%d plazas=%d" % [foco,
			est.plazas_de(c, foco).size() if foco >= 0 else -1])
		return
	var t = Base.transito_con_desvio(mapa, c, 12)
	var mon := Base.MonitorChoques.new()
	var ticks := 24000 ## ~13 min simulados
	var dobles := 0
	var primer_doble := {}
	var maniobras := 0
	var choques_en_man := 0
	for i in ticks:
		t.avanzar(Base.PASO, fposmod(9.5 + float(i) * Base.PASO / 3600.0, 24.0))
		var d = t.desvio
		for v in d.urbanos.values():
			if v.fase_est == "entrando" or v.fase_est == "saliendo":
				maniobras += 1
		# Deteccion de doble ocupacion fisica de la misma plaza.
		var por_plaza := {}
		for v in d.urbanos.values():
			if v.fase_est == "" or v.plaza_idx < 0:
				continue
			var clave := "%d:%d" % [v.plaza_edificio, v.plaza_idx]
			if por_plaza.has(clave):
				dobles += 1
				if primer_doble.is_empty():
					primer_doble = {tick = i, a = por_plaza[clave], b = v.coche,
						plaza = clave, fase_a = str(por_plaza[clave + "#f"]), fase_b = v.fase_est}
			por_plaza[clave] = v.coche
			por_plaza[clave + "#f"] = v.fase_est
		mon.registrar(t, mapa, i)
	# Colisiones durante maniobras de salida: filtrar muestra por fase.
	for m in mon.muestra:
		var fa := str(m.a.get("fase", ""))
		var fb := str(m.b.get("fase", ""))
		if fa.contains("sal") or fb.contains("sal") or fa == "entrando" or fb == "entrando":
			choques_en_man += 1
	var met: Dictionary = t.desvio.estacionamiento.metricas()
	var estado := "PASS"
	var observado := "foco=%d ingresos=%d salidas=%d pasos_man=%d dobles=%d choques_man=%d conflictos=%d viajes=%d" % [
		foco, int(met.get("total_ingresos", 0)), int(met.get("total_salidas", 0)),
		maniobras, dobles, choques_en_man, mon.total, int(t.desvio.viajes)]
	if int(met.get("total_ingresos", 0)) == 0:
		estado = "BLOQUEADO"
		observado += " (sin ingresos a garaje: escenario no ejercito el ciclo)"
	elif dobles > 0 or choques_en_man > 0 or mon.total > 0:
		estado = "FAIL"
	var ev := mon.resumen()
	if not primer_doble.is_empty():
		ev += " | doble_plaza=%s" % str(primer_doble)
	ctx.anotar("QA02", estado, "vivienda de 1 plaza en barrio conectado; salida de garaje vs nueva reserva",
		"La plaza y el espacio de maniobra no se liberan prematuramente; sin doble ocupacion ni colisiones",
		observado, ev)
