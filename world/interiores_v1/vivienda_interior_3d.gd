extends Node3D
class_name ViviendaInterior3D
## Representación tridimensional real, hueca y transitable de una vivienda compatible (Sprint 03D).
## - Construye losas, muros subdivididos alrededor de puertas/ventanas, entrepiso recortado para
##   escaleras, puertas funcionales con bisagra, ventanas translúcidas, escaleras transitables,
##   iluminación interior local conmutable, mobiliario conectado y cerco frontal con portón.
## - Separa limpiamente mallas visuales y colisionadores físicos para permitir ocultar techo,
##   plantas superiores y muros frontales en cámara isométrica SIN alterar las colisiones.

signal estado_interior_modificado(edificio_id: int)

const PuertaScript := preload("res://world/interiores_v1/puerta_funcional.gd")
const VentanaScript := preload("res://world/interiores_v1/ventana_funcional.gd")
const EscaleraScript := preload("res://world/interiores_v1/escalera_funcional.gd")
const GeneradorScript := preload("res://world/interiores_v1/generador_distribucion_interior.gd")

var edificio_id: int = -1
var distribucion: Dictionary = {}

var nodo_techo: Node3D = null
var plantas_visuales: Dictionary = {} # nivel (int) -> Node3D
var muros_exteriores_vis: Array[Dictionary] = [] # [{nodo: MeshInstance3D, nivel: int, normal_local: Vector2}]

var puertas_por_id: Dictionary = {} # puerta_id -> PuertaFuncional
var ventanas_por_id: Dictionary = {} # ventana_id -> VentanaFuncional
var luces_por_id: Dictionary = {} # luz_id -> Dictionary {nodo: OmniLight3D, indicador: MeshInstance3D, encendida: bool, pos_sw: Vector3, nivel: int}
var muebles_instanciados: Array[Dictionary] = [] # [{instancia_id, catalogo_id, nodo, nivel}]
var escaleras_instanciadas: Array[Node3D] = []

var _limites_locales_xz: Rect2 = Rect2()


func construir(p_distribucion: Dictionary, adaptador_mobiliario: RefCounted, estado_guardado: Dictionary = {}) -> void:
	distribucion = p_distribucion
	edificio_id = int(distribucion.get("edificio_id", -1))
	name = "ViviendaInterior_%d" % edificio_id

	for ch: Node in get_children():
		ch.queue_free()
	plantas_visuales.clear()
	muros_exteriores_vis.clear()
	puertas_por_id.clear()
	ventanas_por_id.clear()
	luces_por_id.clear()
	muebles_instanciados.clear()
	escaleras_instanciadas.clear()

	var perfil: Dictionary = distribucion.get("perfil", {})
	var col_muro_ext: Color = perfil.get("muro", Color(0.84, 0.80, 0.73))
	var col_muro_int := Color(0.91, 0.89, 0.85)
	var col_techo: Color = perfil.get("techo_color", Color(0.46, 0.25, 0.20))
	var col_puerta: Color = perfil.get("puerta", Color(0.38, 0.25, 0.16))
	var col_marco: Color = perfil.get("marco", Color(0.88, 0.86, 0.82))
	var col_vidrio: Color = perfil.get("vidrio", Color(0.70, 0.85, 0.94, 0.24))

	var mat_muro_ext := _mat(col_muro_ext, 0.84)
	var mat_muro_int := _mat(col_muro_int, 0.88)
	var mat_losa_inf := _mat(Color(0.76, 0.74, 0.70), 0.90)

	var tam: Vector2 = distribucion.get("tam", Vector2(8.0, 7.0))
	_limites_locales_xz = Rect2(-tam * 0.5 - Vector2(3.5, 1.0), tam + Vector2(7.0, 4.5))

	var hueco_entrepiso: Rect2 = distribucion.get("hueco_entrepiso", Rect2())
	var estados_puertas: Dictionary = estado_guardado.get("puertas", {})
	var estados_ventanas: Dictionary = estado_guardado.get("ventanas", {})
	var estados_luces: Dictionary = estado_guardado.get("luces", {})
	var estados_muebles: Dictionary = estado_guardado.get("muebles_estado", {})

	for pl_v: Variant in distribucion.get("plantas", []):
		if not (pl_v is Dictionary):
			continue
		var pl: Dictionary = pl_v
		var nivel := int(pl.get("nivel", 0))
		var y_piso := float(pl.get("y_piso", GeneradorScript.ALTURA_LOSA_PB))
		var h_muro := float(pl.get("altura_muro", GeneradorScript.ALTURA_MURO_PB))

		var raiz_pl := Node3D.new()
		raiz_pl.name = "Planta_%d" % nivel
		add_child(raiz_pl)

		var capa_vis := Node3D.new()
		capa_vis.name = "VisualPlanta"
		raiz_pl.add_child(capa_vis)
		plantas_visuales[nivel] = capa_vis

		var capa_col := StaticBody3D.new()
		capa_col.name = "ColisionPlanta_%d" % nivel
		capa_col.collision_layer = 1
		capa_col.collision_mask = 0
		raiz_pl.add_child(capa_col)

		# 1. Losas transitables (en nivel 0 con cimentación sólida de 0.60 m para evitar túnel físico;
		# en nivel 1 recortando exactamente el hueco de escalera).
		if nivel == 0:
			for hab: Dictionary in pl.get("habitaciones", []):
				var r_hab: Rect2 = hab["rect"]
				_construir_losa_rect(capa_vis, capa_col, r_hab, -0.52, y_piso, _mat_suelo(str(hab.get("material_suelo", "madera"))))
				_limites_locales_xz = _limites_locales_xz.merge(r_hab)
			# Plataforma exterior continua a nivel en el antejardín y acceso de garaje
			var z_fr := float(distribucion.get("z_frente", tam.y * 0.5))
			var z_cerco_p := maxf(tam.y * 0.5 + 1.2, float(distribucion.get("cerco_z", tam.y * 0.5 + 2.5)))
			var x_min_aj := minf(-tam.x * 0.5 - 0.5, _limites_locales_xz.position.x)
			var x_max_aj := maxf(tam.x * 0.5 + 0.5, _limites_locales_xz.end.x)
			var r_antejardin := Rect2(Vector2(x_min_aj, z_fr), Vector2(x_max_aj - x_min_aj, (z_cerco_p + 1.35) - z_fr))
			_construir_solo_colision_losa(capa_col, r_antejardin, -0.52, y_piso)
			if z_fr < tam.y * 0.5 - 0.05:
				var r_porche := Rect2(Vector2(-tam.x * 0.5, z_fr), Vector2(tam.x, tam.y * 0.5 - z_fr))
				_construir_acabado_fino(capa_vis, r_porche, y_piso + 0.004, _mat_suelo("hormigon"))
		else:
			var r_losa1: Rect2 = pl.get("rect_losa", Rect2(-tam * 0.5, tam))
			var piezas_losa := _restar_rect(r_losa1, hueco_entrepiso)
			for pr: Rect2 in piezas_losa:
				_construir_losa_rect(capa_vis, capa_col, pr, y_piso - GeneradorScript.ESPESOR_ENTREPISO, y_piso, mat_losa_inf)
			for hab1: Dictionary in pl.get("habitaciones", []):
				var r_h1: Rect2 = hab1["rect"]
				for pr_ac: Rect2 in _restar_rect(r_h1, hueco_entrepiso):
					_construir_acabado_fino(capa_vis, pr_ac, y_piso + 0.004, _mat_suelo(str(hab1.get("material_suelo", "madera"))))
			if hueco_entrepiso.size.x > 0.2:
				_construir_baranda_hueco(capa_vis, capa_col, hueco_entrepiso, y_piso)

		# 2. Indexar aberturas por pared para subdividir muros limpiamente.
		var aberturas_por_pared: Dictionary = {}
		for pt: Dictionary in pl.get("puertas", []):
			var pid := str(pt.get("pared_id", ""))
			if not aberturas_por_pared.has(pid):
				aberturas_por_pared[pid] = []
			(aberturas_por_pared[pid] as Array).append({
				"pos": pt["pos"],
				"ancho": float(pt["ancho"]),
				"y0": 0.0,
				"y1": float(pt["alto"]),
			})
		for vt: Dictionary in pl.get("ventanas", []):
			var pid_v := str(vt.get("pared_id", ""))
			if not aberturas_por_pared.has(pid_v):
				aberturas_por_pared[pid_v] = []
			var sill := float(vt["antepecho"])
			(aberturas_por_pared[pid_v] as Array).append({
				"pos": vt["pos"],
				"ancho": float(vt["ancho"]),
				"y0": sill,
				"y1": sill + float(vt["alto"]),
			})

		# 3. Construir muros con vanos reales para puertas y ventanas.
		for muro: Dictionary in pl.get("paredes", []):
			var mid := str(muro["id"])
			var es_ext := bool(muro.get("es_exterior", false))
			var mat_m := mat_muro_ext if es_ext else mat_muro_int
			_construir_muro_con_vanos(
				capa_vis,
				capa_col,
				muro,
				y_piso,
				h_muro,
				aberturas_por_pared.get(mid, []),
				mat_m,
				nivel
			)

		# 4. Instanciar puertas funcionales.
		for pt_cfg: Dictionary in pl.get("puertas", []):
			var id_p := "%d_p%d_%s" % [edificio_id, nivel, str(pt_cfg["id"])]
			var p_nodo := PuertaScript.new()
			p_nodo.name = "Puerta_" + str(pt_cfg["id"])
			var p_pos: Vector2 = pt_cfg["pos"]
			p_nodo.position = Vector3(p_pos.x, y_piso, p_pos.y)
			p_nodo.rotation.y = float(pt_cfg.get("rot_y", 0.0))
			capa_vis.add_child(p_nodo)
			p_nodo.configurar({
				"id": id_p,
				"edificio_id": edificio_id,
				"nivel": nivel,
				"es_exterior": bool(pt_cfg.get("es_exterior", false)),
				"es_porton": bool(pt_cfg.get("es_porton", false)),
				"ancho": float(pt_cfg.get("ancho", 0.90)),
				"alto": float(pt_cfg.get("alto", 2.10)),
				"sentido": float(pt_cfg.get("sentido", 1.0)),
				"color_marco": col_marco,
				"color_hoja": col_puerta,
				"abierta": bool(estados_puertas.get(id_p, false)),
			})
			p_nodo.estado_cambiado.connect(_al_cambiar_componente)
			puertas_por_id[id_p] = p_nodo

		# 5. Instanciar ventanas funcionales con cristal translúcido.
		for vt_cfg: Dictionary in pl.get("ventanas", []):
			var id_v := "%d_p%d_%s" % [edificio_id, nivel, str(vt_cfg["id"])]
			var v_nodo := VentanaScript.new()
			v_nodo.name = "Ventana_" + str(vt_cfg["id"])
			var v_pos: Vector2 = vt_cfg["pos"]
			v_nodo.position = Vector3(v_pos.x, y_piso + float(vt_cfg.get("antepecho", 0.90)), v_pos.y)
			v_nodo.rotation.y = float(vt_cfg.get("rot_y", 0.0))
			capa_vis.add_child(v_nodo)
			v_nodo.configurar({
				"id": id_v,
				"edificio_id": edificio_id,
				"nivel": nivel,
				"ancho": float(vt_cfg.get("ancho", 1.30)),
				"alto": float(vt_cfg.get("alto", 1.15)),
				"antepecho": float(vt_cfg.get("antepecho", 0.90)),
				"color_marco": col_marco,
				"color_vidrio": col_vidrio,
				"abierta": bool(estados_ventanas.get(id_v, false)),
			})
			v_nodo.estado_cambiado.connect(_al_cambiar_componente)
			ventanas_por_id[id_v] = v_nodo

		# 6. Instanciar luces interiores locales + interruptor de pared.
		for lz_cfg: Dictionary in pl.get("luces", []):
			var id_l := "%d_%s" % [edificio_id, str(lz_cfg["id"])]
			var enc := bool(estados_luces.get(id_l, bool(lz_cfg.get("encendida", true))))
			var pl_xz: Vector2 = lz_cfg["pos_luz"]
			var psw_xz: Vector2 = lz_cfg["pos_interruptor"]

			var omni := OmniLight3D.new()
			omni.name = "Luz_" + str(lz_cfg["id"])
			omni.position = Vector3(pl_xz.x, y_piso + h_muro - 0.22, pl_xz.y)
			omni.light_color = Color(1.0, 0.93, 0.80)
			omni.light_energy = 1.25 if enc else 0.0
			omni.omni_range = 6.8
			omni.omni_attenuation = 1.25
			omni.shadow_enabled = false
			omni.visible = enc
			capa_vis.add_child(omni)

			# Plafón + placa de interruptor para lectura visual clara
			var plafon := _caja_simple(capa_vis, Vector3(0.26, 0.05, 0.26), Vector3(pl_xz.x, y_piso + h_muro - 0.03, pl_xz.y), _mat_luminaria(enc))
			var sw := _caja_simple(capa_vis, Vector3(0.08, 0.12, 0.04), Vector3(psw_xz.x, y_piso + 1.15, psw_xz.y), _mat(Color(0.92, 0.91, 0.88), 0.5))
			sw.name = "Interruptor_" + str(lz_cfg["id"])

			luces_por_id[id_l] = {
				"id": id_l,
				"edificio_id": edificio_id,
				"nivel": nivel,
				"nodo": omni,
				"plafon": plafon,
				"encendida": enc,
				"pos_interruptor_local": Vector3(psw_xz.x, y_piso + 1.15, psw_xz.y),
			}

		# 7. Instanciar mobiliario mediante AdaptadorMobiliario (Devin o provisional).
		if adaptador_mobiliario != null:
			for mb_cfg: Dictionary in pl.get("muebles", []):
				var cat_id: StringName = mb_cfg["id"]
				var inst_id := "%d_p%d_%s" % [edificio_id, nivel, str(mb_cfg["instancia_id"])]
				var m_nodo: Node3D = adaptador_mobiliario.call("construir", cat_id, int(mb_cfg.get("variante", 0)), 0)
				if m_nodo == null:
					continue
				m_nodo.name = "Mueble_" + str(mb_cfg["instancia_id"])
				var m_pos: Vector2 = mb_cfg["pos"]
				var y_off := float(mb_cfg.get("y_offset", 0.0))
				m_nodo.position = Vector3(m_pos.x, y_piso + y_off, m_pos.y)
				m_nodo.rotation.y = float(mb_cfg.get("rot_y", 0.0))
				m_nodo.set_meta("instancia_id", inst_id)
				m_nodo.set_meta("catalogo_id", String(cat_id))
				m_nodo.set_meta("edificio_id", edificio_id)
				m_nodo.set_meta("nivel", nivel)
				capa_vis.add_child(m_nodo)
				if estados_muebles.has(inst_id):
					var act_sec := bool(estados_muebles[inst_id])
					var adapt_scr := preload("res://world/interiores_v1/adaptador_mobiliario.gd")
					adapt_scr.aplicar_estado_secundario(m_nodo, act_sec)
				muebles_instanciados.append({
					"instancia_id": inst_id,
					"catalogo_id": cat_id,
					"nodo": m_nodo,
					"nivel": nivel,
				})

	# 8. Escaleras entre pisos
	for esc_cfg: Dictionary in distribucion.get("escaleras", []):
		var niv_o := int(esc_cfg.get("nivel_origen", 0))
		var capa_esc: Node3D = plantas_visuales.get(niv_o, self)
		var esc_nodo := EscaleraScript.new()
		esc_nodo.name = str(esc_cfg.get("id", "Escalera"))
		var ep: Vector2 = esc_cfg["pos"]
		esc_nodo.position = Vector3(ep.x, GeneradorScript.ALTURA_LOSA_PB, ep.y)
		esc_nodo.rotation.y = float(esc_cfg.get("rot_y", 0.0))
		capa_esc.add_child(esc_nodo)
		esc_nodo.configurar(esc_cfg)
		escaleras_instanciadas.append(esc_nodo)

	# 9. Cerco frontal residencial con portón peatonal funcional y sendero de acceso.
	_construir_acceso_exterior(col_puerta, col_marco, estados_puertas)

	# 10. Cubierta / Techo (separado en `nodo_techo` para ocultación limpia en cámara isométrica).
	_construir_techo(col_techo, perfil)


func alternar_luz(luz_id: String) -> bool:
	if not luces_por_id.has(luz_id):
		return false
	var info: Dictionary = luces_por_id[luz_id]
	var nuevo := not bool(info["encendida"])
	establecer_luz(luz_id, nuevo)
	return nuevo


func establecer_luz(luz_id: String, encendida: bool) -> void:
	if not luces_por_id.has(luz_id):
		return
	var info: Dictionary = luces_por_id[luz_id]
	info["encendida"] = encendida
	var omni: OmniLight3D = info["nodo"]
	if omni != null and is_instance_valid(omni):
		omni.visible = encendida
		omni.light_energy = 1.25 if encendida else 0.0
	var plaf: MeshInstance3D = info["plafon"]
	if plaf != null and is_instance_valid(plaf):
		plaf.material_override = _mat_luminaria(encendida)
	estado_interior_modificado.emit(edificio_id)


func exportar_estado() -> Dictionary:
	var d_puertas: Dictionary = {}
	for pid: String in puertas_por_id:
		var pn: PuertaScript = puertas_por_id[pid]
		if pn != null and is_instance_valid(pn):
			d_puertas[pid] = pn.abierta

	var d_ventanas: Dictionary = {}
	for vid: String in ventanas_por_id:
		var vn: VentanaScript = ventanas_por_id[vid]
		if vn != null and is_instance_valid(vn):
			d_ventanas[vid] = vn.abierta

	var d_luces: Dictionary = {}
	for lid: String in luces_por_id:
		d_luces[lid] = bool((luces_por_id[lid] as Dictionary).get("encendida", false))

	var d_muebles: Dictionary = {}
	for mb: Dictionary in muebles_instanciados:
		var mn: Node3D = mb["nodo"]
		if mn != null and is_instance_valid(mn) and mn.has_meta("estado_secundario"):
			d_muebles[str(mb["instancia_id"])] = bool(mn.get_meta("estado_secundario"))

	return {
		"edificio_id": edificio_id,
		"semilla": int(distribucion.get("semilla", 0)),
		"tipologia": str(distribucion.get("tipologia", "")),
		"puertas": d_puertas,
		"ventanas": d_ventanas,
		"luces": d_luces,
		"muebles_estado": d_muebles,
	}


func contiene_punto_mundo(punto_mundo: Vector3, margen_xz: float = 0.25) -> bool:
	var p_loc := global_transform.affine_inverse() * punto_mundo
	var r := _limites_locales_xz.grow(margen_xz)
	if not r.has_point(Vector2(p_loc.x, p_loc.z)):
		return false
	var h_max := float(int(distribucion.get("pisos", 1))) * 3.0 + 1.8
	return p_loc.y >= -0.45 and p_loc.y <= h_max


func nivel_en_punto_mundo(punto_mundo: Vector3) -> int:
	var p_loc := global_transform.affine_inverse() * punto_mundo
	if int(distribucion.get("pisos", 1)) >= 2 and p_loc.y >= GeneradorScript.ALTURA_PISO_1 - 0.45:
		return 1
	return 0


func _al_cambiar_componente(_id: String, _estado: bool) -> void:
	estado_interior_modificado.emit(edificio_id)


func _construir_acceso_exterior(col_puerta: Color, col_marco: Color, estados_puertas: Dictionary) -> void:
	var ext := Node3D.new()
	ext.name = "ExteriorParcela"
	add_child(ext)

	var sb_ext := StaticBody3D.new()
	sb_ext.name = "ColisionExteriorParcela"
	sb_ext.collision_layer = 1
	sb_ext.collision_mask = 0
	ext.add_child(sb_ext)

	var z_cerco := float(distribucion.get("cerco_z", 0.0))
	var z_frente := float(distribucion.get("z_frente", 0.0))
	var p_princ: Vector2 = distribucion.get("puerta_principal_pos", Vector2(0.0, z_frente))

	# Sendero peatonal desde la vereda/portón hasta la puerta principal (y peldaño suave de entrada).
	if z_cerco > z_frente + 0.25:
		var largo_send := z_cerco - z_frente + 0.45
		var r_send := Rect2(Vector2(p_princ.x - 0.62, z_frente - 0.05), Vector2(1.24, largo_send))
		_construir_losa_rect(ext, sb_ext, r_send, -0.02, 0.04, _mat_suelo("hormigon"))

	var tramos_cerco: Array = distribucion.get("cerco_tramos", [])
	if tramos_cerco.is_empty():
		return

	var mat_cerco := _mat(Color(0.32, 0.30, 0.28), 0.75)
	var ancho_porton := 1.16
	for tr_v: Variant in tramos_cerco:
		if not (tr_v is Dictionary):
			continue
		var tr: Dictionary = tr_v
		var c_tr: Vector2 = tr.get("centro", Vector2(0.0, z_cerco))
		var t_tr: Vector2 = tr.get("tam", Vector2(6.0, 0.16))
		var h_tr := minf(1.45, float(tr.get("alto", 1.45)))
		var xa := c_tr.x - t_tr.x * 0.5
		var xb := c_tr.x + t_tr.x * 0.5
		var xp := clampf(p_princ.x, xa + ancho_porton * 0.5 + 0.2, xb - ancho_porton * 0.5 - 0.2)

		var izq_fin := xp - ancho_porton * 0.5
		var der_ini := xp + ancho_porton * 0.5
		if izq_fin - xa > 0.15:
			_muro_simple_rect(ext, sb_ext, Vector2(xa, c_tr.y), Vector2(izq_fin, c_tr.y), 0.0, h_tr, 0.14, mat_cerco)
		if xb - der_ini > 0.15:
			_muro_simple_rect(ext, sb_ext, Vector2(der_ini, c_tr.y), Vector2(xb, c_tr.y), 0.0, h_tr, 0.14, mat_cerco)

		var id_porton := "%d_porton_acceso" % edificio_id
		var porton := PuertaScript.new()
		porton.name = "PortonAccesoPeatonal"
		porton.position = Vector3(xp, 0.02, c_tr.y)
		ext.add_child(porton)
		porton.configurar({
			"id": id_porton,
			"edificio_id": edificio_id,
			"nivel": 0,
			"es_exterior": true,
			"es_porton": true,
			"ancho": ancho_porton,
			"alto": h_tr,
			"sentido": 1.0,
			"color_marco": col_marco.darkened(0.25),
			"color_hoja": col_puerta.darkened(0.15),
			"abierta": bool(estados_puertas.get(id_porton, false)),
		})
		porton.estado_cambiado.connect(_al_cambiar_componente)
		puertas_por_id[id_porton] = porton


func _construir_techo(col_techo: Color, perfil: Dictionary) -> void:
	nodo_techo = Node3D.new()
	nodo_techo.name = "Techo"
	add_child(nodo_techo)

	var pisos := maxi(1, int(distribucion.get("pisos", 1)))
	var y_base_techo := (GeneradorScript.ALTURA_LOSA_PB + GeneradorScript.ALTURA_MURO_PB) if pisos == 1 else (GeneradorScript.ALTURA_PISO_1 + GeneradorScript.ALTURA_MURO_PA)
	var tam: Vector2 = distribucion.get("tam", Vector2(8.0, 7.0))
	var alero := 0.36
	var mat_techo := _mat(col_techo, 0.76)
	var mat_cielo := _mat(Color(0.93, 0.92, 0.89), 0.90)

	# Cielo raso + cubierta superior con pendiente suave o losa mediterránea según perfil
	_caja_simple(nodo_techo, Vector3(tam.x + alero * 2.0, 0.14, tam.y + alero * 2.0), Vector3(0.0, y_base_techo + 0.07, 0.0), mat_cielo)
	var forma := int(perfil.get("techo_forma", 0))
	if forma == 2:
		# Terraza plana con parapeto
		_caja_simple(nodo_techo, Vector3(tam.x + 0.24, 0.18, tam.y + 0.24), Vector3(0.0, y_base_techo + 0.22, 0.0), mat_techo)
	else:
		# Cubierta a dos aguas coherente con la arquitectura chilena del barrio
		var pm := PrismMesh.new()
		pm.size = Vector3(tam.x + alero * 2.0, 1.15, tam.y + alero * 2.0)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.position = Vector3(0.0, y_base_techo + 0.14 + 1.15 * 0.5, 0.0)
		mi.material_override = mat_techo
		nodo_techo.add_child(mi)

	# Cubierta de garaje lateral adosado si sobresale de `tam.x`
	for pl_v: Variant in distribucion.get("plantas", []):
		if pl_v is Dictionary and int((pl_v as Dictionary).get("nivel", 0)) == 0:
			for hab: Dictionary in (pl_v as Dictionary).get("habitaciones", []):
				if str(hab.get("id", "")) == "p0_garaje":
					var rg: Rect2 = hab["rect"]
					if rg.position.x < -tam.x * 0.5 - 0.2 or rg.end.x > tam.x * 0.5 + 0.2:
						var y_gar := GeneradorScript.ALTURA_LOSA_PB + GeneradorScript.ALTURA_MURO_PB
						_caja_simple(
							nodo_techo,
							Vector3(rg.size.x + 0.30, 0.16, rg.size.y + 0.30),
							Vector3(rg.get_center().x, y_gar + 0.08, rg.get_center().y),
							mat_techo
						)


func _construir_muro_con_vanos(
	capa_vis: Node3D,
	capa_col: StaticBody3D,
	muro: Dictionary,
	y_base: float,
	h_muro: float,
	aberturas: Array,
	mat: Material,
	nivel: int
) -> void:
	var a: Vector2 = muro["a"]
	var b: Vector2 = muro["b"]
	var vec := b - a
	var largo := vec.length()
	if largo < 0.08:
		return
	var dir := vec / largo
	var ang_y := -atan2(dir.y, dir.x)
	var grosor := float(muro.get("grosor", 0.16))
	var es_ext := bool(muro.get("es_exterior", false))
	var n_ext: Vector2 = muro.get("normal_exterior", Vector2.ZERO)

	# Ordenar aberturas proyectadas sobre [0 .. largo]
	var vanos: Array[Dictionary] = []
	for ab_v: Variant in aberturas:
		if not (ab_v is Dictionary):
			continue
		var ab: Dictionary = ab_v
		var p_ab: Vector2 = ab["pos"]
		var s_c := (p_ab - a).dot(dir)
		var half_w := float(ab["ancho"]) * 0.5
		var s0 := clampf(s_c - half_w, 0.0, largo)
		var s1 := clampf(s_c + half_w, 0.0, largo)
		if s1 - s0 > 0.08:
			vanos.append({
				"s0": s0,
				"s1": s1,
				"y0": clampf(float(ab["y0"]), 0.0, h_muro),
				"y1": clampf(float(ab["y1"]), 0.0, h_muro),
			})
	vanos.sort_custom(func(u: Dictionary, v: Dictionary) -> bool:
		return float(u.s0) < float(v.s0)
	)

	var cursor := 0.0
	for vn: Dictionary in vanos:
		var s0 := float(vn.s0)
		var s1 := float(vn.s1)
		if s0 > cursor + 0.03:
			_pieza_muro(capa_vis, capa_col, a, dir, ang_y, cursor, s0, y_base, y_base + h_muro, grosor, mat, es_ext, n_ext, nivel)
		var vy0 := float(vn.y0)
		var vy1 := float(vn.y1)
		if vy0 > 0.03:
			_pieza_muro(capa_vis, capa_col, a, dir, ang_y, s0, s1, y_base, y_base + vy0, grosor, mat, es_ext, n_ext, nivel)
		if h_muro - vy1 > 0.03:
			_pieza_muro(capa_vis, capa_col, a, dir, ang_y, s0, s1, y_base + vy1, y_base + h_muro, grosor, mat, es_ext, n_ext, nivel)
		cursor = maxf(cursor, s1)

	if largo - cursor > 0.03:
		_pieza_muro(capa_vis, capa_col, a, dir, ang_y, cursor, largo, y_base, y_base + h_muro, grosor, mat, es_ext, n_ext, nivel)


func _pieza_muro(
	capa_vis: Node3D,
	capa_col: StaticBody3D,
	a: Vector2,
	dir: Vector2,
	ang_y: float,
	s0: float,
	s1: float,
	y0: float,
	y1: float,
	grosor: float,
	mat: Material,
	es_ext: bool,
	n_ext: Vector2,
	nivel: int
) -> void:
	var w := s1 - s0
	var h := y1 - y0
	if w < 0.02 or h < 0.02:
		return
	var p_mid := a + dir * ((s0 + s1) * 0.5)
	var pos3 := Vector3(p_mid.x, (y0 + y1) * 0.5, p_mid.y)
	var tam3 := Vector3(w, h, grosor)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam3
	mi.mesh = bm
	mi.position = pos3
	mi.rotation.y = ang_y
	mi.material_override = mat
	capa_vis.add_child(mi)

	if es_ext and n_ext.length_squared() > 0.01:
		muros_exteriores_vis.append({
			"nodo": mi,
			"nivel": nivel,
			"normal_local": n_ext.normalized(),
			"mat_base": mat,
		})

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = tam3
	cs.shape = box
	cs.position = pos3
	cs.rotation.y = ang_y
	capa_col.add_child(cs)


static func _construir_losa_rect(capa_vis: Node3D, capa_col: StaticBody3D, r: Rect2, y0: float, y1: float, mat: Material) -> void:
	if r.size.x < 0.05 or r.size.y < 0.05 or y1 <= y0:
		return
	var h := y1 - y0
	var c := r.get_center()
	var tam := Vector3(r.size.x, h, r.size.y)
	var pos := Vector3(c.x, (y0 + y1) * 0.5, c.y)
	_caja_simple(capa_vis, tam, pos, mat)

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = tam
	cs.shape = box
	cs.position = pos
	capa_col.add_child(cs)


static func _construir_solo_colision_losa(capa_col: StaticBody3D, r: Rect2, y0: float, y1: float) -> void:
	if r.size.x < 0.05 or r.size.y < 0.05 or y1 <= y0:
		return
	var c := r.get_center()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, y1 - y0, r.size.y)
	cs.shape = box
	cs.position = Vector3(c.x, (y0 + y1) * 0.5, c.y)
	capa_col.add_child(cs)


static func _construir_acabado_fino(capa_vis: Node3D, r: Rect2, y_top: float, mat: Material) -> void:
	if r.size.x < 0.05 or r.size.y < 0.05:
		return
	var c := r.get_center()
	_caja_simple(capa_vis, Vector3(r.size.x, 0.008, r.size.y), Vector3(c.x, y_top, c.y), mat)


static func _construir_baranda_hueco(capa_vis: Node3D, capa_col: StaticBody3D, hueco: Rect2, y_piso: float) -> void:
	# Proteger el borde +Z del hueco en el 2° piso (el desembarco sale por -Z, y los costados X tienen muros/galería).
	var mat_b := _mat(Color(0.36, 0.27, 0.20), 0.65)
	var h_b := 0.96
	# Borde frontal (+Z) del hueco
	_muro_simple_rect(capa_vis, capa_col, Vector2(hueco.position.x, hueco.end.y + 0.03), Vector2(hueco.end.x, hueco.end.y + 0.03), y_piso, y_piso + h_b, 0.06, mat_b)
	# Bordes laterales X del hueco (sin cerrar el desembarco en -Z)
	_muro_simple_rect(capa_vis, capa_col, Vector2(hueco.position.x - 0.03, hueco.position.y + 0.08), Vector2(hueco.position.x - 0.03, hueco.end.y + 0.03), y_piso, y_piso + h_b, 0.06, mat_b)
	_muro_simple_rect(capa_vis, capa_col, Vector2(hueco.end.x + 0.03, hueco.position.y + 0.08), Vector2(hueco.end.x + 0.03, hueco.end.y + 0.03), y_piso, y_piso + h_b, 0.06, mat_b)


static func _muro_simple_rect(capa_vis: Node3D, capa_col: StaticBody3D, a: Vector2, b: Vector2, y0: float, y1: float, grosor: float, mat: Material) -> void:
	var vec := b - a
	var l := vec.length()
	if l < 0.05 or y1 <= y0:
		return
	var dir := vec / l
	var ang := -atan2(dir.y, dir.x)
	var mid := (a + b) * 0.5
	var tam := Vector3(l, y1 - y0, grosor)
	var pos := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
	var mi := _caja_simple(capa_vis, tam, pos, mat)
	mi.rotation.y = ang
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = tam
	cs.shape = box
	cs.position = pos
	cs.rotation.y = ang
	capa_col.add_child(cs)


static func _restar_rect(base: Rect2, hueco: Rect2) -> Array[Rect2]:
	if hueco.size.x <= 0.01 or hueco.size.y <= 0.01 or not base.intersects(hueco):
		return [base]
	var h := base.intersection(hueco)
	var res: Array[Rect2] = []
	# Franja izquierda
	if h.position.x - base.position.x > 0.04:
		res.append(Rect2(base.position, Vector2(h.position.x - base.position.x, base.size.y)))
	# Franja derecha
	if base.end.x - h.end.x > 0.04:
		res.append(Rect2(Vector2(h.end.x, base.position.y), Vector2(base.end.x - h.end.x, base.size.y)))
	# Franja trasera (-Z) sobre el ancho del hueco
	if h.position.y - base.position.y > 0.04:
		res.append(Rect2(Vector2(h.position.x, base.position.y), Vector2(h.size.x, h.position.y - base.position.y)))
	# Franja delantera (+Z) sobre el ancho del hueco
	if base.end.y - h.end.y > 0.04:
		res.append(Rect2(Vector2(h.position.x, h.end.y), Vector2(h.size.x, base.end.y - h.end.y)))
	return res


static func _caja_simple(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	padre.add_child(mi)
	return mi


static func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


static func _mat_suelo(tipo_s: String) -> StandardMaterial3D:
	match tipo_s:
		"madera":
			return _mat(Color(0.58, 0.43, 0.29), 0.64)
		"ceramica":
			return _mat(Color(0.76, 0.72, 0.66), 0.48)
		"ceramica_bano":
			return _mat(Color(0.78, 0.83, 0.85), 0.42)
		_:
			return _mat(Color(0.60, 0.59, 0.57), 0.85)


static func _mat_luminaria(encendida: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if encendida:
		m.albedo_color = Color(1.0, 0.96, 0.84)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.92, 0.74)
		m.emission_energy_multiplier = 1.6
	else:
		m.albedo_color = Color(0.45, 0.45, 0.48)
	return m
