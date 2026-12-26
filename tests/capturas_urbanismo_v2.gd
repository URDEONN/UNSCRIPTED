extends SceneTree
## Script reproducible de capturas REALES (Vulkan Forward+) para Urbanismo V2.
## Acepta argumento de usuario: -- --fase=antes | --fase=despues
## Guarda las imágenes bajo res://captures/urbanismo_v2/<fase>/ (excluidas de Git).

const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Vivero = preload("res://world/vegetation/vivero.gd")

var _fase := "antes"
var _out_dir := ""
var _capturas := 0

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capturas_urbanismo_v2.gd requiere modo grafico real (no --headless).")
		quit(2)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fase="):
			_fase = arg.trim_prefix("--fase=").strip_edges()
	if _fase.is_empty():
		_fase = "antes"
	_out_dir = "res://captures/urbanismo_v2/" + _fase
	_ejecutar.call_deferred()

func _esperar(n := 10) -> void:
	for i in n:
		await process_frame

func _via(c: RefCounted, a: Vector2, b: Vector2, tipo := "Calle", perfil := "doble", ctrl := Vector2.INF) -> int:
	var v: Dictionary = c.trazar(a, b, tipo, ctrl, false, perfil)
	if v.get("error", "") == "" and c.confirmar(v):
		return int(v.id)
	push_warning("Via omitida %s->%s: %s" % [str(a), str(b), str(v.get("error", ""))])
	return -1

func _edif_forzado(c: RefCounted, tipo: String, p: Vector2, giro := 0.0, var_id := 0) -> int:
	var o: Dictionary = c.proponer(tipo, p, giro, false)
	o.variante = var_id
	o.error = ""
	o.etapa = 5
	o.cota = c.altura(p)
	var lx_g := CatEdif.x_garaje_local(tipo, var_id)
	o.entrada = o.acceso + Vector2(lx_g, 0.0).rotated(giro)
	o.garaje = CatEdif.tiene_garaje(tipo)
	var ref: Dictionary = c.cerca(p)
	o.via = ref.id
	o.frente = c.vias[ref.id].curva.get_closest_point(o.acceso) if ref.id >= 0 else o.acceso
	o.salida = c.vias[ref.id].curva.get_closest_point(o.entrada) if ref.id >= 0 else o.entrada
	if c.confirmar(o):
		return int(o.id)
	push_warning("Edificio omitido %s en %s" % [tipo, str(p)])
	return -1

func _foto(juego: Node, nombre: String, foco: Vector3, size_cam: float, angulo := 36.0, giro := -18.0) -> void:
	juego.camara.foco = foco
	juego.camara.size = size_cam
	juego.camara.objetivo = size_cam
	juego.camara.angulo = angulo
	juego.camara.giro = giro
	juego.camara.actualizar()
	await _esperar(10)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(_out_dir + "/" + nombre)
	var err := img.save_png(ruta)
	if err == OK:
		_capturas += 1
		print("CAPTURA ", nombre, " ", img.get_width(), "x", img.get_height())
	else:
		push_error("No se pudo guardar " + ruta)

func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1280, 720)
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(15)

	var c = juego.editor.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 18.0

	# --- ZONA A: Red residencial, intersecciones, R07, viviendas nocturnas, curva y postes ---
	var v_oeste := _via(c, Vector2(-65.0, yb - 115.0), Vector2(-65.0, yb + 12.0))
	var v_mid_v := _via(c, Vector2(-5.0, yb - 115.0), Vector2(-5.0, yb - 32.0))
	var v_este := _via(c, Vector2(65.0, yb - 115.0), Vector2(65.0, yb + 12.0))
	var v_norte := _via(c, Vector2(-65.0, yb - 115.0), Vector2(65.0, yb - 115.0))
	var v_mid1 := _via(c, Vector2(-65.0, yb - 72.0), Vector2(65.0, yb - 72.0))
	var v_mid2 := _via(c, Vector2(-65.0, yb - 32.0), Vector2(65.0, yb - 32.0))

	if v_mid2 > 0:
		c.configurar_acera(v_mid2, {lado = "ambos", ancho = 1.6, franja_verde = true})
		c.equipar_via(v_mid2)
	if v_mid1 > 0:
		c.equipar_via(v_mid1)
	if v_oeste > 0:
		c.equipar_via(v_oeste)
	if v_mid_v > 0:
		c.equipar_via(v_mid_v)

	# Controles de cruce para evidenciar exceso de cebras en intersecciones.
	c.configurar_cruce(Vector2i(-5, roundi(yb - 72.0)), {tipo = "semaforo", ciclo = 37.0})
	c.configurar_cruce(Vector2i(-65, roundi(yb - 72.0)), {tipo = "pare"})

	# 5 viviendas pareadas R07 en fila (variantes 0..4) mirando hacia v_mid2 (+Z).
	var r07_xs: Array[float] = [-50.0, -35.0, -20.0, 12.0, 27.0]
	for idx in r07_xs.size():
		_edif_forzado(c, "R07", Vector2(r07_xs[idx], yb - 45.5), 0.0, idx)

	# Variedad de viviendas para inspección nocturna de ventanas (mirando +Z hacia v_mid1).
	_edif_forzado(c, "R02", Vector2(-46.0, yb - 86.0), 0.0, 0)
	_edif_forzado(c, "R04", Vector2(-24.0, yb - 86.5), 0.0, 1)
	_edif_forzado(c, "R08", Vector2(16.0, yb - 86.0), 0.0, 0)
	_edif_forzado(c, "R07", Vector2(36.0, yb - 85.5), 0.0, 2)

	# Postes eléctricos a lo largo de recta (v_mid2 este) para U18.
	for i in 4:
		var px_e := 16.0 + float(i) * 14.0
		if px_e < 60.0:
			c.colocar_mobiliario("poste_electrico", Vector2(px_e, yb - 27.5), 0.0, v_mid2, false)

	# Galería de las 12 especies de árboles urbanos en 2 filas de 6 sobre claro despejado (U13).
	var claros_viv: Array = juego.bosque.seleccionar(Vector2(-33.5, yb - 132.5), 34.0)
	if not claros_viv.is_empty():
		c.talar(claros_viv)
	if juego.terreno.has_method("aplicar_trazo_pavimento"):
		juego.terreno.aplicar_trazo_pavimento({"op": "pintar", "forma": "cuadrado", "tipo": "cesped", "centro": Vector2(-33.5, yb - 132.5), "radio": 30.0, "radio_z": 13.0, "giro": 0.0, "dureza": 0.25})
	for i in Vivero.ESPECIES_ORDEN.size():
		var fila := i / 6
		var col := i % 6
		var pos_a := Vector2(-56.0 + float(col) * 9.0, yb - 126.5 - float(fila) * 11.5)
		var m_a: Dictionary = c.colocar_mobiliario("arbol_urbano", pos_a, float(i) * 0.45, -1, false)
		if not m_a.is_empty():
			m_a["especie"] = Vivero.ESPECIES_ORDEN[i]
			m_a["copa"] = "estandar"
			m_a["edad"] = "viejo" if (i % 4 == 3) else "maduro"
			m_a["tamano"] = 1.05
			m_a["semilla"] = i + 1

	# --- ZONA B: Césped natural vs pintado y pintura circular ---
	if juego.terreno.has_method("aplicar_trazo_pavimento"):
		juego.terreno.aplicar_trazo_pavimento({"op": "pintar", "forma": "circulo", "tipo": "cesped", "centro": Vector2(20.0, yb - 12.0), "radio": 8.0, "dureza": 0.28})
		juego.terreno.aplicar_trazo_pavimento({"op": "pintar", "forma": "circulo", "tipo": "adoquin", "centro": Vector2(42.0, yb - 12.0), "radio": 6.5, "dureza": 0.90})
		juego.terreno.aplicar_trazo_pavimento({"op": "pintar", "forma": "circulo", "tipo": "maicillo", "centro": Vector2(56.0, yb - 12.0), "radio": 5.5, "dureza": 0.45})
		juego.terreno.aplicar_trazo_pavimento({"op": "pintar", "forma": "cuadrado", "tipo": "hormigon", "centro": Vector2(42.0, yb - 24.0), "radio": 4.5, "radio_z": 4.5, "giro": deg_to_rad(18.0), "dureza": 0.92})
	else:
		c.pintar_pavimento(Vector2(20.0, yb - 12.0), 8.0, "cesped", "redondo")
		c.pintar_pavimento(Vector2(42.0, yb - 12.0), 6.5, "adoquin", "redondo")
		c.pintar_pavimento(Vector2(56.0, yb - 12.0), 5.5, "maicillo", "redondo")
		c.pintar_pavimento(Vector2(42.0, yb - 24.0), 4.5, "hormigon", "cuadrado")

	# --- ZONA C: Servicios P05 Escuela, P06 Plaza, P07 Multicancha, P10 Estacionamiento ---
	var xs_d := -165.0
	var yd := yb - 220.0
	var v_serv := _via(c, Vector2(xs_d, yd), Vector2(xs_d + 160.0, yd))
	if v_serv > 0:
		c.equipar_via(v_serv)
	# Curva urbana libre hacia el NE (sin solapar el circuito rural) para U19 postes en curva.
	var v_curva := _via(c, Vector2(xs_d + 160.0, yd), Vector2(xs_d + 220.0, yd - 42.0), "Calle", "doble", Vector2(xs_d + 202.0, yd))
	if v_curva > 0 and c.vias.has(v_curva):
		c.configurar_acera(v_curva, {lado = "ambos", ancho = 1.6, franja_verde = false})
		var vc: Dictionary = c.vias[v_curva]
		var largo_c := float(vc.largo)
		var paso_p := 16.0
		var curva_c: Curve2D = vc.curva
		var s_p := 6.0
		while s_p <= largo_c - 4.0:
			var pt_c: Vector2 = curva_c.sample_baked(s_p)
			var dir_c: Vector2 = (curva_c.sample_baked(minf(largo_c, s_p + 0.6)) - curva_c.sample_baked(maxf(0.0, s_p - 0.6))).normalized()
			var der_c: Vector2 = c.derecha_2d(dir_c)
			var pos_p: Vector2 = pt_c + der_c * (float(vc.calzada) * 0.5 + 0.72)
			c.colocar_mobiliario("poste_electrico", pos_p, c.giro_hacia(-der_c), v_curva, false)
			c.colocar_mobiliario("farol", pt_c - der_c * (float(vc.calzada) * 0.5 + 0.72), c.giro_hacia(der_c), v_curva, false)
			s_p += paso_p
		var tal_curva: Array = juego.bosque.seleccionar(Vector2(xs_d + 190.0, yd - 20.0), 28.0)
		if not tal_curva.is_empty():
			c.talar(tal_curva)
	_edif_forzado(c, "P05", Vector2(xs_d + 22.0, yd - 16.5), 0.0, 0)
	_edif_forzado(c, "P06", Vector2(xs_d + 60.0, yd - 18.5), 0.0, 0)
	_edif_forzado(c, "P07", Vector2(xs_d + 98.0, yd - 15.5), 0.0, 0)
	_edif_forzado(c, "P10", Vector2(xs_d + 132.0, yd - 16.5), 0.0, 0)

	# Mobiliario de referencia junto a P06 + banca colocada DENTRO de la plaza para U11/U21.
	c.colocar_mobiliario("fuente_agua", Vector2(xs_d + 76.0, yd - 16.0), 0.0, -1, false)
	c.colocar_mobiliario("banca", Vector2(xs_d + 76.0, yd - 22.0), 0.0, -1, false)
	c.colocar_mobiliario("kiosco", Vector2(xs_d + 76.0, yd - 11.0), 0.0, -1, false)
	var banca_plaza: Dictionary = c.colocar_mobiliario("banca", Vector2(xs_d + 60.0 + 3.0, yd - 18.5 + 3.1), PI * 0.25, -1, false)
	var jardinera_plaza: Dictionary = c.colocar_mobiliario("jardinera", Vector2(xs_d + 60.0 - 3.1, yd - 18.5 + 3.1), 0.0, -1, false)

	# Subestación P11 (adaptador local) junto a la fila eléctrica de v_mid2 para U18.
	var tal_sub: Array = juego.bosque.seleccionar(Vector2(45.0, yb - 45.0), 14.0)
	if not tal_sub.is_empty():
		c.talar(tal_sub)
	c.avanzar(21.0)
	juego.editor.reconstruir()
	juego.editor.obras.refrescar()
	juego.editor.mobiliario.forzar_reconstruccion()
	juego.editor.colocar_subestacion_local(Vector2(45.0, yb - 45.0), 0.0, v_mid2)
	juego.editor.refrescar_capas_urbanas()

	# --- CAPTURAS DIURNAS ---
	juego.ensayo_luz = true
	juego.hora = 1
	juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 0.0)
	juego.editor.mobiliario.actualizar_iluminacion(false, Vector3.ZERO)
	juego.editor.senaletica.actualizar_luces(c, juego.trafico.desvio.control_trafico, 4.0)

	# U03 / U12: 5 pareadas R07 y acercamiento a puertas/senderos/cercos.
	await _foto(juego, "01_r07_cinco_pareadas.png", Vector3(-12.0, 0.0, yb - 42.0), 56.0, 34.0, -10.0)
	await _foto(juego, "02_r07_puertas_senderos_cercos.png", Vector3(-27.5, 0.0, yb - 41.0), 17.0, 26.0, -16.0)

	# U04: Estacionamiento público P10 (general y acercamiento).
	await _foto(juego, "03_p10_estacionamiento.png", Vector3(xs_d + 132.0, 0.0, yd - 16.5), 32.0, 38.0, -18.0)
	await _foto(juego, "03b_p10_cercano.png", Vector3(xs_d + 132.0, 0.0, yd - 15.0), 18.0, 28.0, 28.0)

	# U08: Intersecciones con y sin pasos peatonales (saturación actual).
	await _foto(juego, "04_intersecciones_cebras.png", Vector3(-22.0, 0.0, yb - 58.0), 68.0, 54.0, 0.0)

	# U14: Césped natural junto a césped pintado.
	await _foto(juego, "05_cesped_natural_vs_pintado.png", Vector3(22.0, 0.0, yb - 12.0), 34.0, 42.0, -8.0)
	await _foto(juego, "05b_cesped_cercano.png", Vector3(14.0, 0.0, yb - 12.0), 14.0, 46.0, 0.0)

	# U15: Pintura circular y cuadrada (escalonamiento 1 m).
	await _foto(juego, "06_pintura_circular.png", Vector3(44.0, 0.0, yb - 16.0), 38.0, 44.0, -12.0)

	# U21: Fuente de agua y bancas de día (acercamiento).
	await _foto(juego, "10_fuente_agua_cercano.png", Vector3(xs_d + 66.0, 0.5, yd - 17.5), 18.0, 28.0, -24.0)
	await _foto(juego, "11_banca_cercano.png", Vector3(xs_d + 68.0, 0.5, yd - 20.5), 16.0, 24.0, 32.0)

	# U20: Escuela P05 (general y acercamiento).
	await _foto(juego, "12_escuela_p05.png", Vector3(xs_d + 22.0, 0.0, yd - 16.5), 34.0, 34.0, -18.0)
	await _foto(juego, "12b_escuela_cercano.png", Vector3(xs_d + 22.0, 0.0, yd - 16.5), 22.0, 26.0, 26.0)

	# U22: Multicancha P07 (general y acercamiento).
	await _foto(juego, "13_multicancha_p07.png", Vector3(xs_d + 98.0, 0.0, yd - 15.5), 32.0, 36.0, -18.0)
	await _foto(juego, "13b_multicancha_cercano.png", Vector3(xs_d + 98.0, 0.0, yd - 15.5), 18.0, 26.0, 28.0)

	# U18 / U19: Red eléctrica (subestación P11 + postes + cables catenarios) y postes en curva.
	await _foto(juego, "14_red_electrica.png", Vector3(41.0, 2.5, yb - 36.0), 34.0, 30.0, -16.0)
	await _foto(juego, "16_postes_arrastre_calle.png", Vector3(xs_d + 190.0, 1.5, yd - 19.0), 44.0, 36.0, -12.0)

	# U13: Catálogo completo de 12 especies de árboles urbanos.
	await _foto(juego, "15_catalogo_arboles.png", Vector3(-33.5, 2.5, yb - 132.5), 42.0, 26.0, -4.0)

	# U11 / U21: Selección y borrado de mobiliario dentro de una plaza (con UI abierta y resaltado).
	juego.editor.abrir()
	juego.editor.elegir(0)
	if not banca_plaza.is_empty():
		var ent_sel: Dictionary = juego.editor._buscar_entidad_en(banca_plaza.p as Vector2)
		juego.editor.sel_entidad = ent_sel
		juego.editor.elegir(0)
		juego.editor.detalle.text = "Seleccionado: %s · Supr eliminar · Esc volver" % str(ent_sel.get("etiqueta", ""))
		var g_hi := preload("res://rendering/geometria.gd").new()
		juego.editor._dibujar_resaltado_entidad(g_hi, ent_sel)
		juego.editor.tinta.albedo_color = Color("e2b564")
		juego.editor.marcas.mesh = g_hi.malla()
		juego.editor.marcas.show()
	await _foto(juego, "17_plaza_seleccion_borrado.png", Vector3(xs_d + 61.5, 0.0, yd - 16.5), 26.0, 34.0, -16.0)
	juego.editor.sel_entidad.clear()
	juego.editor.abrir()

	# --- CAPTURAS NOCTURNAS ---
	juego.reloj.fijar_hora(22)
	juego.ensayo_luz = false
	juego.modo_faros = 1
	juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 1.0)
	juego.editor.fabrica.material.set_shader_parameter("hora_solar", 22.0)
	juego.editor.mobiliario.sincronizar_luminarias_edificios(c)
	juego.editor.senaletica.actualizar_luces(c, juego.trafico.desvio.control_trafico, 16.0)

	# U16: Ventanas al anochecer (media y acercamiento).
	var foco_vent := Vector3(-16.0, 1.5, yb - 84.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, foco_vent, 2)
	await _foto(juego, "07_ventanas_anochecer.png", foco_vent, 42.0, 28.0, -12.0)
	var foco_vc := Vector3(-24.0, 2.0, yb - 84.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, foco_vc, 2)
	await _foto(juego, "07b_ventanas_cercano.png", foco_vc, 15.0, 20.0, -18.0)

	# U17: Alumbrado en calle residencial.
	var foco_calle := Vector3(-15.0, 0.5, yb - 34.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, foco_calle, 2)
	await _foto(juego, "08_alumbrado_calle_residencial.png", foco_calle, 40.0, 34.0, -18.0)

	# U17 / U21: Plaza de Armas iluminada de noche (faroles encendidos y agua sin brillo artificial).
	var foco_plaza := Vector3(xs_d + 62.0, 0.5, yd - 18.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, foco_plaza, 2)
	await _foto(juego, "09_plaza_iluminada_noche.png", foco_plaza, 28.0, 34.0, -18.0)

	print("ENTORNO engine=%s renderer=%s gpu=%s fase=%s capturas=%d" % [
		Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
		_fase,
		_capturas
	])
	print("CAPTURAS_URBANISMO_V2_OK")
	quit(0 if _capturas >= 22 else 1)
