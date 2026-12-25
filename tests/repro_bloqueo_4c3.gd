extends SceneTree
## Reproducción instrumentada de los bloqueos urbanos (Fase 4C.3).
## Demuestra los mecanismos de ca3a0bd donde un vehículo detenido indefinidamente
## se libera al construir una calle desconectada cercana que nunca utiliza.

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Desvio = preload("res://simulation/urbanismo/desvio.gd")
const Viaje = preload("res://simulation/urbanismo/viaje.gd")

func _initialize() -> void:
	_ejecutar.call_deferred()

func _nuevo_escenario(semilla: int = 37127) -> Dictionary:
	var mapa := Ciudad.Mapa.new(semilla, Ciudad.Mapa.HISTORICO)
	var c := Ciudad.new(mapa)
	var t := Transito.new(mapa, 6, 64.0, Transito.CANTIDAD_TIPOS)
	t.desvio = Desvio.new(c)
	return {"mapa": mapa, "ciudad": c, "trafico": t, "desvio": t.desvio}

func _construir_calle_desconectada(c: Ciudad) -> int:
	# Calle totalmente aislada lejos de cualquier ruta de los vehículos del caso.
	var rev_antes: int = c.red.revision
	var o: Dictionary = c.trazar(Vector2(-190, -170), Vector2(-130, -170), "Calle")
	if not c.confirmar(o):
		push_error("No se pudo construir calle desconectada: " + str(o.error))
	return c.red.revision - rev_antes

func _confirmar_via(c: Ciudad, a: Vector2, b: Vector2, etiq: String) -> bool:
	var o: Dictionary = c.trazar(a, b, "Ruta")
	if not c.confirmar(o):
		print("SETUP_FAIL %s: %s -> %s error=%s" % [etiq, str(a), str(b), str(o.error)])
		return false
	return true

func _buscar_rutas(c: Ciudad, tipo: int) -> Array:
	for n: Vector2i in c.red.accesos.keys():
		for signo: int in [1, -1]:
			var eid: String = c.red.rural(n, true, signo)
			if eid == "":
				continue
			var r: Array = c.red.caminos(eid, tipo, signo)
			if not r.is_empty():
				return r
	return []

func _caso_a_sobrescritura_zona() -> void:
	var esc := _nuevo_escenario(37127)
	var c: Ciudad = esc.ciudad
	var t: Transito = esc.trafico
	var d: Desvio = esc.desvio

	# Construir 2 zonas compartidas (tramo interno 7.2 m < 10.0 m) separadas por 20.7 m entre ejes.
	# Para tramos entre 6 y 9 m, ciudad.gd exige unir dos ejes existentes (patrón Barrio.integrar).
	var a1: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-68, 7))
	var a2: Vector2 = c.vias[0].curva.get_closest_point(Vector2(60, 7))
	var p1 := Vector2(-68, 40)
	var p2 := Vector2(-68, 47.2)
	var p3 := Vector2(-68, 67.9)
	var p4 := Vector2(-68, 75.1)
	var p5 := Vector2(60, 75.1)

	var ok := true
	ok = ok and _confirmar_via(c, a1, p1, "A_a1_p1")
	ok = ok and _confirmar_via(c, p2, p3, "A_p2_p3")
	ok = ok and _confirmar_via(c, p1, p2, "A_p1_p2")
	ok = ok and _confirmar_via(c, p4, p5, "A_p4_p5")
	ok = ok and _confirmar_via(c, p3, p4, "A_p3_p4")
	ok = ok and _confirmar_via(c, p5, a2, "A_p5_a2")
	# Ramales laterales en p1, p2, p3, p4 para convertirlos en cruces
	ok = ok and _confirmar_via(c, p1, Vector2(-105, 40), "A_ram1")
	ok = ok and _confirmar_via(c, p2, Vector2(-105, 47.2), "A_ram2")
	ok = ok and _confirmar_via(c, p3, Vector2(-105, 67.9), "A_ram3")
	ok = ok and _confirmar_via(c, p4, Vector2(-105, 75.1), "A_ram4")
	if not ok:
		print("CASO_A setup_error")
		return

	d.revisar()
	var rutas: Array = _buscar_rutas(c, 4) # Furgoneta 5.88m (no pesada, cruza zonas con d_entre < 11.15m)
	if rutas.is_empty():
		rutas = _buscar_rutas(c, 3) # Pickup 5.36m
	var ruta_doble: Array = []
	for ids: Array in rutas:
		var z_cnt := 0
		var z_prev := Vector2i(99999, 99999)
		for i in ids.size() - 1:
			var g: Dictionary = c.red.conectores.get(ids[i] + ">" + ids[i + 1], {})
			if not g.is_empty() and d.zonas.has(g.nodo):
				var z: Vector2i = d.zonas[g.nodo]
				if z != z_prev:
					z_cnt += 1
					z_prev = z
		if z_cnt >= 2:
			ruta_doble = ids
			break
	if ruta_doble.is_empty() and not rutas.is_empty():
		ruta_doble = rutas[0]
	if ruta_doble.is_empty():
		print("CASO_A sin_ruta accesos=%d zonas=%d" % [c.red.accesos.size(), d.zonas.size()])
		return

	# Colocar vehículo A (camión largo tipo 5, 8.64 m) cerca de Z2 habiendo salido de Z1,
	# y vehículo B (compacto tipo 0) aproximándose a Z1.
	var u_a := t.flota[0]
	var u_b := t.flota[1]
	u_a.tipo = 4
	u_b.tipo = 0
	t.desvio.largos = Transito.LARGOS
	t.desvio.batallas = Transito.BATALLAS
	var va := d.nuevo(u_a.id, ruta_doble)
	var vb := d.nuevo(u_b.id, ruta_doble)
	# Determinar primera y segunda zona en la ruta
	var z_list: Array = []
	for k in va.tramos.size():
		var tg: Dictionary = va.tramos[k].g
		if not tg.is_empty() and d.zonas.has(tg.nodo):
			var z: Vector2i = d.zonas[tg.nodo]
			if z_list.is_empty() or z_list.back().zona != z:
				z_list.append({"k": k, "zona": z, "desde": va.tramos[k].desde, "hasta": va.tramos[k].hasta})
	if z_list.size() < 2:
		print("CASO_A zonas_insuficientes=%d" % z_list.size())
		return

	var z1: Vector2i = z_list[0].zona
	var z2: Vector2i = z_list[1].zona
	var k1: int = z_list[0].k
	var k2: int = z_list[1].k
	var k1_fin: int = d._fin_zona(va, k1, z1)
	var d_entre: float = float(va.tramos[k2].desde) - float(va.tramos[k1_fin].hasta)

	# Simular avance real de A tomando Z1, luego entrando en alcance de Z2 mientras aún ocupa Z1
	# Forzar largo de A a 12.0 m si d_entre > 10.5 m para probar la condición exacta de sobrescritura en ca3a0bd
	va.largo = maxf(va.largo, d_entre + 2.0)
	va.distancia = maxf(0.0, float(va.tramos[k1_fin].hasta) + 0.2)
	va.actualizar()
	d._tomar_zona(va, k1, z1)
	d.urbanos[u_a.id] = va

	vb.distancia = maxf(0.0, float(va.tramos[k1].desde) - 6.0)
	vb.actualizar()
	d.urbanos[u_b.id] = vb

	# Avanzar 60 s simulados
	for _i in int(60.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
		t.flota[u_a.id].espera = 0.0 if t.flota[u_a.id].velocidad >= 0.1 else t.flota[u_a.id].espera + Transito.PASO
		t.flota[u_b.id].espera = 0.0 if t.flota[u_b.id].velocidad >= 0.1 else t.flota[u_b.id].espera + Transito.PASO
		if d.urbanos.has(u_b.id) and u_b.recorrido - u_b.referencia >= 0.25:
			u_b.referencia = u_b.recorrido
			u_b.espera = 0.0

	var fuga_antes: bool = d.ocupantes.get(z1, -1) == u_a.id and not d.urbanos.has(u_a.id)
	var b_en_espera: float = u_b.espera
	var b_motivo: String = u_b.motivo
	var b_bloq: int = u_b.bloqueador
	var b_vel_antes: float = u_b.velocidad
	var b_rec_antes: float = u_b.recorrido

	# Ahora construir una calle totalmente desconectada que B nunca usa
	var drev := _construir_calle_desconectada(c)
	var fuga_despues: bool = d.ocupantes.has(z1)
	for _i in int(10.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
	var b_rec_despues: float = u_b.recorrido
	print("CASO_A d_entre=%.2f z1=%s z2=%s fuga_antes=%s b_esp=%.1f b_vel_antes=%.2f b_motivo='%s' b_bloq=%d drev=%d fuga_despues=%s b_avanzo=%.2f" % [
		d_entre, str(z1), str(z2), str(fuga_antes), b_en_espera, b_vel_antes, b_motivo, b_bloq, drev, str(fuga_despues), b_rec_despues - b_rec_antes
	])

func _caso_b_inversion_lider_seguidor() -> void:
	var esc := _nuevo_escenario(555)
	var c: Ciudad = esc.ciudad
	var t: Transito = esc.trafico
	var d: Desvio = esc.desvio

	# Zona compartida con tramo de entrada largo (>= 17.64 m)
	var a1: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-68, 7))
	var a2: Vector2 = c.vias[0].curva.get_closest_point(Vector2(50, 7))
	var p1 := Vector2(-68, 55)
	var p2 := Vector2(-68, 62.2)
	var p3 := Vector2(50, 62.2)
	var ok := true
	ok = ok and _confirmar_via(c, a1, p1, "B_a1_p1")
	ok = ok and _confirmar_via(c, p2, p3, "B_p2_p3")
	ok = ok and _confirmar_via(c, p1, p2, "B_p1_p2")
	ok = ok and _confirmar_via(c, p3, a2, "B_p3_a2")
	ok = ok and _confirmar_via(c, p1, Vector2(-105, 55), "B_ram1")
	ok = ok and _confirmar_via(c, p2, Vector2(-105, 62.2), "B_ram2")
	if not ok:
		print("CASO_B setup_error")
		return

	d.revisar()
	var rutas_largo: Array = _buscar_rutas(c, 4) # Furgoneta 5.88m (se puede forzar bus 43 si Ruta permite)
	var rutas_corto: Array = _buscar_rutas(c, 22)
	if rutas_largo.is_empty() or rutas_corto.is_empty():
		print("CASO_B sin_ruta accesos=%d zonas=%d largo=%d corto=%d" % [c.red.accesos.size(), d.zonas.size(), rutas_largo.size(), rutas_corto.size()])
		return

	# A = bus articulado (14.20 m) o furgoneta (5.88 m) DETRÁS de B = Pichón City (3.50 m), pero A se inserta primero en urbanos!
	var u_a := t.flota[0]
	var u_b := t.flota[1]
	u_a.tipo = 43
	u_b.tipo = 22
	var va := d.nuevo(u_a.id, rutas_largo[0])
	var vb := d.nuevo(u_b.id, rutas_corto[0])
	var z_nodo := Vector2i.ZERO
	var k_z := -1
	for k in va.tramos.size():
		if not va.tramos[k].g.is_empty() and d.zonas.has(va.tramos[k].g.nodo):
			z_nodo = d.zonas[va.tramos[k].g.nodo]
			k_z = k
			break
	if k_z < 0:
		print("CASO_B sin_zona")
		return

	# Posicionar A para que al avanzar hacia la zona su frente quede a <= parada_A + 3.5 detrás de B
	var d_zona: float = float(va.tramos[k_z].desde)
	vb.distancia = maxf(0.0, d_zona - (vb.largo * 0.5 + 0.45 + 0.3))
	vb.actualizar()
	va.distancia = maxf(0.0, vb.distancia - (vb.largo * 0.5 + 1.6 + va.largo * 0.5))
	va.actualizar()
	# Orden en Dictionary: A primero, B segundo (reproduce inversión exacto en ca3a0bd)
	d.urbanos[u_a.id] = va
	d.urbanos[u_b.id] = vb

	for _i in int(45.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
		for u in [u_a, u_b]:
			if u.recorrido - u.referencia >= 0.25:
				u.referencia = u.recorrido
				u.espera = 0.0
			elif u.velocidad < 0.1:
				u.espera += Transito.PASO

	var bloqueado_antes: bool = d.urbanos.has(u_b.id) and u_b.velocidad < 0.1 and d.urbanos.has(u_a.id) and u_a.velocidad < 0.1
	var b_esp := u_b.espera
	var a_esp := u_a.espera
	var a_ret := bool(va.retenido)
	var rec_b_antes := u_b.recorrido

	var drev := _construir_calle_desconectada(c)
	for _i in int(10.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
	var b_avanzo := u_b.recorrido - rec_b_antes
	print("CASO_B bloqueado_antes=%s a_ret=%s a_esp=%.1f b_esp=%.1f a_mot='%s' b_mot='%s' drev=%d b_avanzo=%.2f" % [
		str(bloqueado_antes), str(a_ret), a_esp, b_esp, u_a.motivo, u_b.motivo, drev, b_avanzo
	])

func _caso_c_fuga_fin_viaje() -> void:
	var esc := _nuevo_escenario(90210)
	var c: Ciudad = esc.ciudad
	var t: Transito = esc.trafico
	var d: Desvio = esc.desvio

	var a1: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-40, 7))
	var p1 := Vector2(-40, 35)
	var p2 := Vector2(-40, 42.2)
	var ok := true
	ok = ok and _confirmar_via(c, a1, p1, "C_a1_p1")
	ok = ok and _confirmar_via(c, p2, Vector2(-75, 42.2), "C_ram2")
	ok = ok and _confirmar_via(c, p1, p2, "C_p1_p2")
	ok = ok and _confirmar_via(c, p1, Vector2(-75, 35), "C_ram1")
	if not ok:
		print("CASO_C setup_error")
		return
	d.revisar()
	var rutas: Array = _buscar_rutas(c, 5)
	if rutas.is_empty():
		rutas = _buscar_rutas(c, 4) # Furgoneta 5.88 m
	if rutas.is_empty():
		print("CASO_C sin_ruta accesos=%d zonas=%d" % [c.red.accesos.size(), d.zonas.size()])
		return
	var u_a := t.flota[0]
	var u_b := t.flota[1]
	u_a.tipo = 4
	u_b.tipo = 0
	var va := d.nuevo(u_a.id, rutas[0])
	var vb := d.nuevo(u_b.id, rutas[0])
	var z_c := Vector2i.ZERO
	var k_c := -1
	for k in va.tramos.size():
		if not va.tramos[k].g.is_empty() and d.zonas.has(va.tramos[k].g.nodo):
			z_c = d.zonas[va.tramos[k].g.nodo]
			k_c = k
			break
	if k_c < 0:
		print("CASO_C sin_zona")
		return
	# Simular salida de A aún con fin_zona > longitud de ruta
	va.distancia = maxf(0.0, va.ruta.get_baked_length() - 0.1)
	va.actualizar()
	d._tomar_zona(va, k_c, z_c)
	# Forzar fin_zona ligeramente mayor que el final de la ruta (condición de salida corta con bus/camión)
	va.fin_zona = va.ruta.get_baked_length() + 1.0
	d.urbanos[u_a.id] = va
	vb.distancia = maxf(0.0, float(vb.tramos[k_c].desde) - 5.0)
	vb.actualizar()
	d.urbanos[u_b.id] = vb

	for _i in int(45.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
		if u_b.recorrido - u_b.referencia >= 0.25:
			u_b.referencia = u_b.recorrido
			u_b.espera = 0.0
		elif u_b.velocidad < 0.1:
			u_b.espera += Transito.PASO
	var fuga_antes: bool = d.ocupantes.get(z_c, -1) == u_a.id and not d.urbanos.has(u_a.id)
	var b_esp := u_b.espera
	var rec_b_antes := u_b.recorrido
	var drev := _construir_calle_desconectada(c)
	var fuga_despues: bool = d.ocupantes.has(z_c)
	for _i in int(10.0 / Transito.PASO):
		d.paso(t.flota, Transito.PASO)
	print("CASO_C fuga_antes=%s b_esp=%.1f b_mot='%s' b_bloq=%d drev=%d fuga_despues=%s b_avanzo=%.2f" % [
		str(fuga_antes), b_esp, u_b.motivo, u_b.bloqueador, drev, str(fuga_despues), u_b.recorrido - rec_b_antes
	])

func _ejecutar() -> void:
	_caso_a_sobrescritura_zona()
	_caso_b_inversion_lider_seguidor()
	_caso_c_fuga_fin_viaje()
	quit(0)
