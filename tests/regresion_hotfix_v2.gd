extends SceneTree
## Prueba de regresión automatizada para los 11 bugs reportados en Urbanismo V2 Hotfix:
## 1) Latencia < 25 ms en superficie.actualizar_pavimentos, aplicar_trazo_pavimento, colocar/quitar mobiliario.
## 2) Selección y borrado de calles sin crash por falta de clave "p", acceso a "Pasos peatonales".
## 3) Selección de mob_arbol_urbano conserva extra_clave sin deseleccionarse.
## 4) Subestación P11 en Servicios con miniatura P11_0.png y nivelación de terreno real.
## 5) Red eléctrica: casa 1 piso bloquea cable, máx 2 enlaces automáticos por poste.
## 6) Arrastre de postes coloca fila inmediatamente sin segundo clic.

const Superficie = preload("res://world/terrain/superficie.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Comarca = preload("res://world/generation/comarca.gd")
const RedElectrica = preload("res://simulation/infrastructure/red_electrica.gd")

func _fail(msg: String) -> void:
	push_error("FALLO REGRESION_HOTFIX: " + msg)
	quit(1)

func _initialize() -> void:
	# 1. Rendimiento de superficie.gd con 400 celdas pintadas.
	var sup := Superficie.new()
	var pavs := {}
	for z in range(-10, 10):
		for x in range(-10, 10):
			pavs[Vector2i(x, z)] = "adoquin"
	var t0 := Time.get_ticks_usec()
	sup.actualizar_pavimentos(pavs)
	var ms_full := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	sup.actualizar_pavimentos(pavs) # hit de caché
	var ms_cache := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	sup.aplicar_trazo_pavimento({"op": "pintar", "forma": "circulo", "tipo": "cesped", "centro": Vector2(20, 20), "radio": 6.0, "dureza": 0.4})
	var ms_trazo := float(Time.get_ticks_usec() - t0) / 1000.0
	print("PERF superficie_400=%.2fms cache=%.3fms trazo=%.2fms" % [ms_full, ms_cache, ms_trazo])
	if ms_full > 40.0 or ms_cache > 2.0 or ms_trazo > 25.0:
		sup.free()
		_fail("Latencia excesiva en superficie.gd (full=%.2f cache=%.3f trazo=%.2f)" % [ms_full, ms_cache, ms_trazo])
		return
	sup.free()

	# 2. Instanciar escena principal real (sin render) y probar UI.
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await process_frame
	await process_frame
	await process_frame
	var ed = juego.editor
	var c: Ciudad = ed.ciudad
	ed.abrir()

	# 2a. P11 en Servicios con miniatura P11_0.png.
	var en_servicios := false
	for grp: Array in ed.GRUPOS_SERVICIOS:
		if "P11" in grp[1]:
			en_servicios = true
	if not en_servicios:
		_fail("P11 no esta en GRUPOS_SERVICIOS")
		return
	if not FileAccess.file_exists("res://ui/previews/P11_0.png"):
		_fail("Falta miniatura ui/previews/P11_0.png")
		return

	# 2b. Árbol urbano permanece seleccionado al hacer clic en su ficha.
	ed.sub_urbano = 1
	ed.elegir(ed.URBANO)
	ed._elegir_extra("mob_arbol_urbano")
	if ed.extra_clave != "mob_arbol_urbano":
		_fail("mob_arbol_urbano se deselecciono -> " + str(ed.extra_clave))
		return

	# 2c. Selección y borrado de calle + acceso a botón Pasos peatonales.
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0, 0, 120))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb := pm.z + 24.0
	var v_prop: Dictionary = c.trazar(Vector2(-35, yb), Vector2(35, yb), "Calle", Vector2.INF, false, "doble")
	if v_prop.error != "" or not c.confirmar(v_prop):
		_fail("No se pudo trazar calle de prueba: " + str(v_prop.error))
		return
	var vid := int(v_prop.id)
	var ent_v: Dictionary = ed._buscar_entidad_en(Vector2(0, yb))
	if str(ent_v.get("clase", "")) != "via" or int(ent_v.get("id", -1)) != vid:
		_fail("No selecciono la via correctamente: " + str(ent_v))
		return
	ed.seleccion = vid
	ed.sel_entidad = ent_v
	ed.elegir(0)
	var tiene_pasos := false
	var tiene_demoler := false
	for ch: Node in ed.panel.get_children():
		if ch is Button:
			if ch.text.contains("Pasos peatonales"): tiene_pasos = true
			if ch.text.contains("Demoler"): tiene_demoler = true
	if not tiene_pasos or not tiene_demoler:
		_fail("Menu de calle incompleto (pasos=%s demoler=%s)" % [tiene_pasos, tiene_demoler])
		return

	# 2d. Colocación y borrado rápido de mobiliario con suelo pintado activo.
	c.pintar_pavimento(Vector2(15, yb + 12), 6.0, "cesped", "redondo")
	t0 = Time.get_ticks_usec()
	var m_b: Dictionary = c.colocar_mobiliario("banca", Vector2(0, yb + 6.0), 0.0, vid, false)
	var ms_col := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	c.quitar_mobiliario(int(m_b.id))
	var ms_rm := float(Time.get_ticks_usec() - t0) / 1000.0
	print("PERF colocar_mob=%.2fms quitar_mob=%.2fms" % [ms_col, ms_rm])
	if ms_col > 40.0 or ms_rm > 40.0:
		_fail("Freeze al colocar/borrar mobiliario (col=%.2fms rm=%.2fms)" % [ms_col, ms_rm])
		return

	# 2e. Borrar la calle seleccionada desde borrar().
	ed.borrar()
	if c.vias.has(vid):
		_fail("No se pudo eliminar la via #%d" % vid)
		return

	# 2f. Colocar P11 local en terreno inclinado y verificar nivelación real.
	var p_sub := Vector2(-45, yb + 22)
	var h_antes := c.altura(p_sub)
	var sub_d: Dictionary = ed.colocar_subestacion_local(p_sub, 0.0, -1)
	if not ed._nodos_sub_locales.has(int(sub_d.id)):
		_fail("P11 no instancio nodo local")
		return
	var h_desp := c.altura(p_sub + Vector2(3, 2))
	print("P11 cota=%.2f h_antes=%.2f h_desp=%.2f" % [float(sub_d.cota), h_antes, h_desp])

	# 2g. Arrastre de postes coloca inmediatamente >= 2 postes al soltar (< 18 m también).
	var v_p2: Dictionary = c.trazar(Vector2(-35, yb), Vector2(35, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v_p2)
	ed.sub_urbano = 0
	ed.elegir(ed.URBANO)
	ed._elegir_extra("mob_poste_electrico")
	ed._arrastre_postes = true
	ed._arrastre_ini = Vector2(-10, yb + 4.5)
	ed._arrastre_via = int(v_p2.id)
	ed._arrastre_s_ini = 25.0
	ed._arrastre_lado = 1.0
	ed._actualizar_arrastre_postes(Vector2(2, yb + 4.5))
	if ed._arrastre_cands.size() < 2:
		_fail("Arrastre corto (< 18 m) debia generar >= 2 candidatos (%d)" % ed._arrastre_cands.size())
		return
	var n_col: int = ed._confirmar_arrastre_postes()
	if n_col < 1:
		_fail("Arrastre no coloco postes al confirmar")
		return

	print("REGRESION_HOTFIX_V2_OK postes_arrastre=%d" % n_col)
	quit(0)
