extends SceneTree
## Pruebas automatizadas P0-01 (preview única de señales/resaltos) y P0-02
## (selección/borrado, historial cronológico Ctrl+Z/Y y aislamiento entre 10 mundos).

const Mundo = preload("res://core/persistence/mundo.gd")

func _esperar(n := 4) -> void:
	for i in n:
		await process_frame

func _fallo(msg: String) -> void:
	printerr("FALLO P0_SENALES: ", msg)
	quit(1)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(6)

	var ed = juego.editor
	var c = ed.ciudad
	var pm: Vector3 = juego.mapa.eje(juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0)))
	var yb: float = pm.z + 40.0
	var v1: Dictionary = c.trazar(Vector2(-60.0, yb), Vector2(60.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v1)
	var vid := int(v1.id)

	# --- P0-01: 300 muestras de cursor (equivalente a 60 s) sin clic ---
	ed.abrir()
	ed.sub_trafico = 1
	ed.elegir(8)
	ed._elegir_extra("sig_vel_max_30")
	var hijos_ini: int = ed.grupo.get_child_count()
	var sen_ini: int = c.senales.size()
	for i in 150:
		ed.cursor = Vector2.INF
		ed.prever(Vector2(-50.0 + float(i % 40) * 2.5, yb + 4.0))
	ed._elegir_extra("sig_resalto")
	for i in 150:
		ed.cursor = Vector2.INF
		ed.prever(Vector2(-50.0 + float(i % 40) * 2.5, yb))
	var hijos_dur: int = ed.grupo.get_child_count()
	if c.senales.size() != sen_ini:
		_fallo("Mover cursor creó señales reales: %d vs %d" % [c.senales.size(), sen_ini])
		return
	if hijos_dur - hijos_ini > 1:
		_fallo("Quedaron previews huérfanas: delta=%d" % (hijos_dur - hijos_ini))
		return
	ed.limpiar()
	var n_prev_res := 0
	for ch: Node in ed.grupo.get_children():
		if ch.has_meta("_preview_extra"):
			n_prev_res += 1
	if n_prev_res != 0:
		_fallo("Quedaron %d previews residuales tras limpiar" % n_prev_res)
		return
	print("OK P0-01: 300 movimientos -> 0 señales creadas, <=1 preview, 0 al cancelar")

	# --- P0-02A: Colocar 100 señales y verificar borrado individual (incluye resalto) ---
	ed.sub_trafico = 1
	ed.elegir(8)
	ed._elegir_extra("sig_vel_max_30")
	for i in 98:
		var px := -52.0 + float(i) * 1.05
		var pos_s := Vector2(px, yb + 4.5)
		var r_s: Dictionary = c.colocar_senal("vel_max", pos_s, 0.0, vid, 30)
		if not r_s.is_empty():
			ed._registrar_hist_extra("alta", [{"clase": "senal", "id": int(r_s.id), "id_actual": int(r_s.id), "datos": r_s.duplicate(true)}])
	# Colocar un resalto y una señal con texto.
	var res_r: Dictionary = c.colocar_senal("resalto", Vector2(0.0, yb), 0.0, vid, 30)
	ed._registrar_hist_extra("alta", [{"clase": "senal", "id": int(res_r.id), "id_actual": int(res_r.id), "datos": res_r.duplicate(true)}])
	var res_txt: Dictionary = c.colocar_senal("nombre_calle", Vector2(20.0, yb + 4.5), 0.25, vid, 30)
	res_txt["texto"] = "Av. Chile"
	ed._registrar_hist_extra("alta", [{"clase": "senal", "id": int(res_txt.id), "id_actual": int(res_txt.id), "datos": res_txt.duplicate(true)}])
	if c.senales.size() != 100:
		_fallo("Se esperaban 100 señales, hay %d" % c.senales.size())
		return
	# Seleccionar resalto por su extremo lateral (x=+2.2 m).
	var ent_res: Dictionary = ed._buscar_entidad_en(Vector2(2.2, yb))
	if str(ent_res.get("clase", "")) != "senal" or int(ent_res.get("id", -1)) != int(res_r.id):
		_fallo("No se pudo seleccionar el resalto desde su extremo: %s" % str(ent_res))
		return
	if not ed._ejecutar_borrado_entidad(ent_res, true):
		_fallo("No se pudo borrar resalto seleccionado")
		return
	if c.senales.size() != 99:
		_fallo("Tras borrar resalto quedan %d señales" % c.senales.size())
		return
	# Deshacer borrado de resalto y rehacer.
	ed.historia(false)
	if c.senales.size() != 100:
		_fallo("Ctrl+Z no restauró el resalto: %d" % c.senales.size())
		return
	ed.historia(true)
	if c.senales.size() != 99:
		_fallo("Ctrl+Y no volvió a borrar el resalto: %d" % c.senales.size())
		return
	# Deshacer de nuevo y deshacer colocación de res_txt (verificar orden y texto).
	ed.historia(false)
	ed.historia(false)
	if c.senales.size() != 99:
		_fallo("Ctrl+Z no deshizo señal con texto: %d" % c.senales.size())
		return
	ed.historia(true)
	var hallada_txt := false
	for s_it: Dictionary in c.senales.values():
		if str(s_it.get("texto", "")) == "Av. Chile":
			hallada_txt = true
	if not hallada_txt:
		_fallo("Ctrl+Y no preservó texto de señal")
		return
	print("OK P0-02A: 100 señales, selección de resalto, borrado y Ctrl+Z/Y con propiedades")

	# --- P0-02B: Orden cronológico alternando vía + mobiliario + señal ---
	var n_vias_a: int = c.vias.size()
	var n_mob_a: int = c.mobiliario.size()
	var n_sen_a: int = c.senales.size()
	var v2: Dictionary = c.trazar(Vector2(-20.0, yb), Vector2(-20.0, yb + 30.0), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v2)
	var m1: Dictionary = c.colocar_mobiliario("farol", Vector2(-15.0, yb + 4.4), 0.0, vid, false)
	ed._registrar_hist_extra("alta", [{"clase": "mobiliario", "id": int(m1.id), "id_actual": int(m1.id), "datos": m1.duplicate(true)}])
	var s1: Dictionary = c.colocar_senal("pare", Vector2(-10.0, yb + 4.4), 0.0, vid, 30)
	ed._registrar_hist_extra("alta", [{"clase": "senal", "id": int(s1.id), "id_actual": int(s1.id), "datos": s1.duplicate(true)}])
	# Deshacer en orden estricto: señal -> mobiliario -> vía.
	ed.historia(false)
	if c.senales.size() != n_sen_a or c.mobiliario.size() != n_mob_a + 1 or c.vias.size() != n_vias_a + 1:
		_fallo("Orden cronológico undo paso 1 incorrecto")
		return
	ed.historia(false)
	if c.mobiliario.size() != n_mob_a or c.vias.size() != n_vias_a + 1:
		_fallo("Orden cronológico undo paso 2 incorrecto")
		return
	ed.historia(false)
	if c.vias.size() != n_vias_a:
		_fallo("Orden cronológico undo paso 3 incorrecto")
		return
	print("OK P0-02B: Orden cronológico exacto vía -> mobiliario -> señal")

	# --- P0-02C: Guardado/carga + 10 mundos nuevos consecutivos ---
	var mundo := Mundo.new()
	var saved_dict: Dictionary = mundo.capturar(juego, "0123456789abcdef0123456789abcdef", "Prueba V2.1", 1)
	var c_orig_sen: int = c.senales.size()
	for wi in 10:
		ed.reiniciar()
		if ed.ciudad.senales.size() != 0:
			_fallo("Mundo nuevo %d heredó señales en datos" % wi)
			return
		if ed.senaletica.get_child_count() != 0:
			_fallo("Mundo nuevo %d heredó nodos visuales en senaletica (%d)" % [wi, ed.senaletica.get_child_count()])
			return
		if ed.mobiliario.get_child_count() > 48:
			_fallo("Mundo nuevo %d heredó mallas de mobiliario" % wi)
			return
		# Colocar una señal propia en el mundo nuevo y comprobar que no se mezcla con el siguiente.
		var v_tmp: Dictionary = ed.ciudad.trazar(Vector2(-30.0, yb), Vector2(30.0, yb), "Calle", Vector2.INF, false, "doble")
		ed.ciudad.confirmar(v_tmp)
		ed.ciudad.colocar_senal("pare", Vector2(0.0, yb + 4.4), 0.0, int(v_tmp.id), 30)
		ed.refrescar_capas_urbanas()
		if ed.senaletica.get_child_count() != 1:
			_fallo("Mundo nuevo %d no actualizó caché de senaletica (%d)" % [wi, ed.senaletica.get_child_count()])
			return
	# Volver al mundo original desde preparar().
	var prep: Dictionary = mundo.preparar(saved_dict)
	if prep.is_empty() or not prep.has("ciudad"):
		_fallo("mundo.preparar() falló: %s" % mundo.error)
		return
	ed.reiniciar(prep.ciudad)
	ed.reconstruir()
	if ed.ciudad.senales.size() != c_orig_sen:
		_fallo("Recarga perdió/duplicó señales: %d vs %d" % [ed.ciudad.senales.size(), c_orig_sen])
		return
	print("OK P0-02C: guardado/carga exacto (%d señales), 10 mundos aislados y cachés invalidadas" % c_orig_sen)
	print("TEST_P0_SENALES_HISTORIAL_OK")
	quit(0)
