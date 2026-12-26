extends RefCounted
## QA09 construccion sobre objetos, QA10 eliminacion, QA11 R07,
## QA12 plazas publicas, QA13 pintura y demarcaciones.

const Base = preload("res://tests/qa_urbanismo_v2/base.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Demarcaciones = preload("res://world/urbanismo/demarcaciones.gd")


func correr(ctx: Base.Contexto) -> void:
	_qa09(ctx)
	_qa10(ctx)
	_qa11(ctx)
	_qa12(ctx)
	_qa13(ctx)


func _punto_despejado(c, intentos := 400) -> Vector2:
	## Busca un punto plano, lejos de la calzada rural y de edificios.
	var rng := RandomNumberGenerator.new()
	rng.seed = 99173
	for i in intentos:
		var p := Vector2(rng.randf_range(-200, 200), rng.randf_range(-200, 200))
		if not c.punto_libre_de_calzadas(p, 2.0):
			continue
		if c.cerca(p).d < 18.0:
			continue
		var ok := true
		for o: Dictionary in c.objetos.values():
			if o.get("clase", "") == "via":
				continue
			if Ciudad_distancia(o, p) < 6.0:
				ok = false
				break
		if ok:
			return p
	return Vector2(300, 300)


static func Ciudad_distancia(o: Dictionary, p: Vector2) -> float:
	var d: Vector2 = (p - o.p).rotated(-o.giro).abs() - o.tam * 0.5
	return maxf(d.x, d.y)


func _qa09(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 41, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	var tipos := ["poste_electrico", "farol", "paradero", "arbol_urbano", "reja", "banca"]
	var base_p := _punto_despejado(c)
	if base_p == Vector2(300, 300):
		ctx.anotar("QA09", "BLOQUEADO", "area despejada", "punto libre", "no encontrado")
		return
	var resultados := {}
	var colocados := 0
	for i in tipos.size():
		var p := base_p + Vector2(i * 7.0, (i % 2) * 5.0)
		var m: Dictionary = c.colocar_mobiliario(tipos[i], p, 0.0, -1, true)
		if m.is_empty():
			# Reintentar sin validacion para aislar el fallo de trazar.
			m = c.colocar_mobiliario(tipos[i], p, 0.0, -1, false)
		resultados[tipos[i]] = {m = m, p = p, rechazado_trazar = "", aceptado = false}
		if not m.is_empty():
			colocados += 1
	# Control: calle en zona sin obstaculos debe ser posible.
	var control_p := base_p + Vector2(0, -30)
	var oc := c.trazar(control_p - Vector2(15, 0), control_p + Vector2(15, 0),
		"Calle", Vector2.INF, false, "doble")
	var control_ok: bool = oc.error == "" and c.confirmar(oc)
	if control_ok:
		c.demoler(oc.id)
	# Por cada objeto: trazar recta y curva que lo atraviesan.
	for tipo: String in resultados:
		var dat: Dictionary = resultados[tipo]
		var m: Dictionary = dat.m
		if m.is_empty():
			continue
		var p: Vector2 = dat.p
		var recta := c.trazar(p - Vector2(14, 0), p + Vector2(14, 0), "Calle", Vector2.INF, false, "doble")
		# Curva cuadratica con punto de control sobre el objeto: pasa por p en t=0.5.
		var curva := c.trazar(p - Vector2(14, 0), p + Vector2(14, 0), "Calle",
			p, false, "doble")
		var rechazada: bool = recta.error != "" and curva.error != ""
		dat.rechazado_trazar = "recta=%s curva=%s" % [recta.error if recta.error != "" else "OK",
			curva.error if curva.error != "" else "OK"]
		dat.aceptado = recta.error == "" or curva.error == ""
		# Si se acepto, confirmar y verificar que el objeto sigue en los datos.
		if recta.error == "" and c.confirmar(recta):
			dat.sigue = c.mobiliario.has(int(m.id))
			c.demoler(recta.id)
	if colocados == 0:
		ctx.anotar("QA09", "BLOQUEADO", "mobiliario de prueba", "6 objetos colocados", "0 colocados")
		return
	var aceptados: Array[String] = []
	for tipo: String in resultados:
		if resultados[tipo].aceptado:
			aceptados.append("%s(%s)" % [tipo, str(resultados[tipo].rechazado_trazar)])
	var estado := "PASS" if aceptados.is_empty() and control_ok else "FAIL"
	if not control_ok:
		aceptados.append("control_sin_obstaculos_fallo")
	ctx.anotar("QA09", estado, "trazar calle recta y curva sobre poste/farol/paradero/arbol/reja/banca",
		"La propuesta se rechaza por geometria ocupada; calle legitima sin obstaculos construible",
		"aceptados_sobre_objeto=%s control_ok=%s" % [str(aceptados), str(control_ok)],
		"trazar() no considera c.mobiliario ni c.senales; detalle por tipo: %s" % str(resultados))


func _qa10(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 43, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	var p := _punto_despejado(c)
	var fallos: Array[String] = []
	var rev0 := c.revision
	var m: Dictionary = c.colocar_mobiliario("banca", p, 0.0, -1, true)
	if m.is_empty():
		ctx.anotar("QA10", "BLOQUEADO", "colocar banca", "mobiliario válido", "rechazado en %s" % str(p))
		return
	var rev1 := c.revision
	if rev1 <= rev0:
		fallos.append("revision no aumenta al colocar")
	var sid: Dictionary = c.colocar_senal("pare", p + Vector2(3, 0), 0.0, -1)
	var rev2 := c.revision
	var ok_quitar_m := c.quitar_mobiliario(int(m.id))
	var ok_quitar_s := c.quitar_senal(int(sid.get("id", -1)))
	if c.mobiliario.has(int(m.id)) or c.senales.has(int(sid.get("id", -1))):
		fallos.append("mobiliario/señal persiste tras quitar")
	# Huella de ocupacion: segunda banca en el mismo punto no debe validar.
	var p2 := p + Vector2(0.4, 0.0)
	var m2: Dictionary = c.colocar_mobiliario("banca", p2, 0.0, -1, true)
	if not m2.is_empty():
		fallos.append("banca duplicada a 0.4m aceptada (sin chequeo de huella)")
	# Calzada: mobiliario sobre la via rural debe rechazarse.
	var punto_calzada: Vector2 = c.cerca(p).p
	var prueba_calzada := c.colocar_mobiliario("banca", punto_calzada, 0.0, -1, true)
	if not prueba_calzada.is_empty():
		fallos.append("mobiliario aceptado sobre calzada en %s" % str(punto_calzada))
	# Deshacer/rehacer: el historial no registra mobiliario ni senales.
	var hist_antes := c.historial.size()
	var m3: Dictionary = c.colocar_mobiliario("farol", p + Vector2(-4, 0), 0.0, -1, true)
	var hist_despues := c.historial.size()
	if hist_despues != hist_antes:
		fallos.append("colocar mobiliario crea entrada de historial inesperada")
	c.revertir()
	var estado := "FAIL" if not fallos.is_empty() else "PASS"
	var obs := "fallos=%s rev %d->%d->%d quitar_m=%s quitar_s=%s hist %d->%d" % [
		str(fallos), rev0, rev1, rev2, str(ok_quitar_m), str(ok_quitar_s), hist_antes, hist_despues]
	ctx.anotar("QA10", estado, "colocar/eliminar banca y señal pare; revisar datos, revision, huella, deshacer",
		"Datos logicos y revision coherentes; huella ocupada rechazada; calzada rechazada; deshacer/rehacer cubre mobiliario",
		obs,
		"Instancias visuales: PENDIENTE VISUAL (headless). Cables electricos: QA14.")


func _qa11(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 47, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.via(c, Vector2(20, 60), Vector2(120, 60), "Calle", "doble")
	var oid := Base.edif(c, "R07", Vector2(70, 42), 0.0)
	Base.terminar(c, oid)
	var fallos: Array[String] = []
	var det := ""
	if oid < 0 or not c.objetos.has(oid):
		ctx.anotar("QA11", "BLOQUEADO", "R07", "edificio construido", "proponer rechazo")
		return
	var o: Dictionary = c.objetos[oid]
	var plazas: Array = Base.Ciudad.plazas_edificio(o, c.vias)
	if plazas.is_empty():
		fallos.append("sin plazas")
	else:
		for pl: Dictionary in plazas:
			var pp: Vector2 = pl.punto
			var fuera: float = c.distancia(o, pp)
			if fuera <= 0.2:
				fallos.append("plaza dentro de huella d=%.2f" % fuera)
			# Distancia a calzada y vereda del via mas cercano.
			var mejor := INF
			var calzada_media := 3.4
			for vid: int in c.vias:
				var v: Dictionary = c.vias[vid]
				var q: Vector2 = v.curva.get_closest_point(pp)
				var dd := pp.distance_to(q)
				if dd < mejor:
					mejor = dd
					calzada_media = float(v.calzada) * 0.5
			var vereda := 1.5
			if mejor < calzada_media + 0.4:
				fallos.append("plaza sobre calzada d=%.2f calzada=%.2f" % [mejor, calzada_media])
			elif mejor < calzada_media + vereda:
				fallos.append("plaza en zona peatonal d=%.2f calzada=%.2f" % [mejor, calzada_media])
			# Correspondencia con puerta de garaje.
			var d_entrada := pp.distance_to(o.get("entrada", pp + Vector2(999, 0)))
			var d_salida := pp.distance_to(o.get("salida", pp + Vector2(999, 0)))
			det += " plaza(%.1f,%.1f) d_ent=%.1f d_sal=%.1f" % [pp.x, pp.y, d_entrada, d_salida]
	# Plazas ficticias: comparar con plazas_locales del catalogo.
	var locales := CatEdif.plazas_locales("R07", int(o.get("variante", 0)))
	if locales.is_empty():
		fallos.append("catalogo R07 sin plazas_locales")
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	ctx.anotar("QA11", estado, "R07 vivienda social pareada, garaje lateral",
		"Sin plazas ficticias; plazas fuera de huella, calzada y zona peatonal; correspondencia con puertas/cercos",
		"fallos=%s plazas=%d%s" % [str(fallos), plazas.size(), det],
		"plazas_locales(R07)=%s entrada=%s salida=%s" % [str(locales), str(o.get("entrada", "?")), str(o.get("salida", "?"))])


func _qa12(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 53, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	var fallos: Array[String] = []
	# Solar público P06.
	var pid := Base.edif(c, "P06", Vector2(80, 80), 0.0)
	Base.terminar(c, pid)
	# Mobiliario en zona pública permitida (solar, fuera de huella).
	var p_libre := _punto_cerca_de(c, Vector2(80, 80), 14.0)
	var m_ok: Dictionary = c.colocar_mobiliario("banca", p_libre, 0.0, -1, true)
	if m_ok.is_empty():
		fallos.append("banca en zona publica rechazada")
	# Rechazo de objetos encima de fuente/banca existentes.
	var p_f := p_libre + Vector2(2.5, 0)
	var f1: Dictionary = c.colocar_mobiliario("fuente_agua", p_f, 0.0, -1, false)
	var f2: Dictionary = c.colocar_mobiliario("fuente_agua", p_f + Vector2(0.4, 0), 0.0, -1, true)
	if not f1.is_empty() and not f2.is_empty():
		fallos.append("segunda fuente a 0.4m de existente aceptada")
	var b_encima: Dictionary = c.colocar_mobiliario("banca", p_f + Vector2(0.3, 0), 0.0, -1, true)
	if not b_encima.is_empty():
		fallos.append("banca encima de fuente aceptada")
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	ctx.anotar("QA12", estado, "P06 plaza de armas; mobiliario en zona publica y rechazos por superposicion",
		"Mobiliario permitido en zona publica; rechazados objetos sobre fuente/banca existentes y zonas reservadas",
		"fallos=%s p06=%d m_ok=%s" % [str(fallos), pid, str(not m_ok.is_empty())],
		"validar_mobiliario no compara mobiliario contra mobiliario")


func _punto_cerca_de(c, centro: Vector2, radio: float) -> Vector2:
	var p := centro + Vector2(radio, 0)
	if c.validar_mobiliario(p, "banca") == "":
		return p
	for ang in 16:
		var q := centro + Vector2.from_angle(ang * TAU / 16.0) * radio
		if c.validar_mobiliario(q, "banca") == "":
			return q
	return centro + Vector2(radio * 2, 0)


func _qa13(ctx: Base.Contexto) -> void:
	var mapa := Base.Mapa.new(Base.SEMILLA + 59, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.via(c, Vector2(20, 60), Vector2(120, 60), "Calle", "doble")
	Base.via(c, Vector2(70, 20), Vector2(70, 100), "Calle", "doble")
	Base.via(c, Vector2(20, 30), Vector2(120, 30), "Calle", "doble")
	var fallos: Array[String] = []
	var carriles_antes := c.red.carriles.size()
	var revision_red_antes := c.red.revision
	# Pintar sobre la calzada.
	var centro := Vector2(45, 60)
	var n1 := c.pintar_pavimento(centro, 3.0, "asfalto", "redondo")
	if n1 <= 0:
		fallos.append("pintar no registro celdas")
	var n2 := c.pintar_pavimento(centro, 3.0, "hormigon", "redondo")
	var tipos := {}
	for k: Vector2i in c.pavimentos:
		tipos[c.pavimentos[k]] = true
	if tipos.size() != 1 or not tipos.has("hormigon"):
		fallos.append("repintado no homogenizo tipos: %s" % str(tipos))
	# Borrado.
	var n3 := c.pintar_pavimento(centro, 3.5, "quitar", "redondo")
	var restantes := 0
	for k: Vector2i in c.pavimentos:
		if Vector2(k.x + 0.5, k.y + 0.5).distance_to(centro) < 3.2:
			restantes += 1
	if restantes > 0:
		fallos.append("borrado dejo %d celdas" % restantes)
	# Las vias no se ven afectadas.
	if c.red.carriles.size() != carriles_antes or c.red.revision != revision_red_antes:
		fallos.append("pintura reconstruyo la red")
	# Pasos peatonales duplicados: cada via aporta como maximo 2 brazos
	# (signo_hacia +/-1) en un nodo; mas de 2 entradas por (nodo,via) es duplicado.
	var dem := Demarcaciones.new()
	dem.reconstruir(c)
	var cebras: Array = dem.cebras_info()
	var por_par := {}
	var duplicadas := 0
	for cb: Dictionary in cebras:
		var clave := "%s|%d" % [str(cb.get("nodo", "?")), int(cb.get("via", -1))]
		por_par[clave] = int(por_par.get(clave, 0)) + 1
	for clave: String in por_par:
		if int(por_par[clave]) > 2:
			duplicadas += int(por_par[clave]) - 2
	# Contrastar contra los brazos elegibles que reconstruir deberia cubrir.
	var esperadas := 0
	for n: Vector2i in c.nodos:
		var brazos: Array = Base.Ciudad.brazos_cruce(c.vias, c.nodos, n)
		if brazos.size() < 2:
			continue
		var tiene_ctrl: bool = c.controles_cruce.has(n)
		for brazo: Dictionary in brazos:
			var v: Dictionary = brazo.via
			if int(v.id) <= 0 or str(v.tipo) == "Tierra":
				continue
			var ac_cfg: Dictionary = v.get("acera_cfg", Base.Ciudad.acera_defecto(v.tipo, v.perfil))
			if str(ac_cfg.get("lado", "ninguno")) == "ninguno" and not tiene_ctrl:
				continue
			if float(brazo.largo_brazo) < float(brazo.d_cebra_centro) * 2.0 + 4.5:
				continue
			esperadas += 1
	if duplicadas > 0:
		fallos.append("%d pasos peatonales duplicados (por_par>2)" % duplicadas)
	if cebras.size() != esperadas:
		fallos.append("cebras=%d esperadas=%d" % [cebras.size(), esperadas])
	# Pintura persistente para la prueba de guardado.
	c.pintar_pavimento(Vector2(45, 45), 2.0, "adoquin", "cuadrado")
	# Persistencia de pavimentos via _cargar_extras (mismo camino que mundo.preparar).
	var pv: Array = []
	for k: Vector2i in c.pavimentos:
		pv.append([k.x, k.y, str(c.pavimentos[k])])
	var c2 := Base.Ciudad.new(mapa)
	Base.Mundo.new()._cargar_extras({pavimentos = pv, controles_cruce = [], senales = [],
		mobiliario = [], pavimentos_paso = 1.0}, c2)
	var persist_ok: bool = c2.pavimentos.size() == c.pavimentos.size()
	if persist_ok:
		for k: Vector2i in c.pavimentos:
			if str(c2.pavimentos.get(k, "")) != str(c.pavimentos[k]):
				persist_ok = false
				break
	if not persist_ok:
		fallos.append("pavimentos no sobreviven _cargar_extras (%d->%d)" % [
			c.pavimentos.size(), c2.pavimentos.size()])
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	ctx.anotar("QA13", estado, "pintar/repintar/borrar pavimento; demarcaciones en cruce; persistencia",
		"Pintado y borrado coherentes, vias intactas, sin pasos peatonales duplicados, persistencia de pavimentos",
		"fallos=%s celdas_pintadas=%d cebras=%d duplicadas=%d" % [
			str(fallos), c.pavimentos.size(), cebras.size(), duplicadas],
		"Calidad visual del cesped/bordes: PENDIENTE VISUAL")
