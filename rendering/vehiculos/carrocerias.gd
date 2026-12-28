extends RefCounted
## Constructores de carrocerías procedurales V2 para los 59 modelos de UNSCRIPTED.
## Incluye los 5 pilotos refinados (Sedán, Hatchback/SUV, Pickup doble cabina, R34 V3.1 y Bus/Camión)
## y extiende la misma arquitectura (pasos de rueda abiertos, pilares cónicos, interior 3D,
## cristal translúcido LOD0, ópticas y llantas V2, LOD0/LOD1/LOD2) al catálogo completo.

const M = preload("res://rendering/vehiculos/malla_vehiculo.gd")
const C = preload("res://rendering/vehiculos/componentes.gd")
const Cargas = preload("res://rendering/vehiculos/cargas.gd")
const Interior = preload("res://rendering/vehiculos/interior.gd")
const PP = preload("res://rendering/vehiculos/perfiles_parametricos.gd")


static func construir(m: M, def: Dictionary, v: Dictionary, lod: int) -> void:
	var p := PP.resolver(def, v)
	var id: int = int(def.id)
	var forma: String = str(def.forma)
	var es_lod0 := (lod == 0)
	m.en_cristal_separado = es_lod0

	if id == 14:
		_r34_v3(m, def, v, p, lod)
		return

	match forma:
		"escarabajo":
			_escarabajo(m, def, v, p, lod)
		"kombi":
			_kombi(m, def, v, p, lod)
		"bus", "articulado", "dos_pisos":
			_bus(m, def, v, p, lod)
		"ambulancia":
			_ambulancia(m, def, v, p, lod)
		"escolar":
			_escolar(m, def, v, p, lod)
		"camion_caja", "camion_plat", "contenedor", "cisterna", "tolva", "hormigonera", "refrigerado", "forestal", "basura", "grua", "portavehiculos", "bomberos", "electrico", "barredora":
			_camion(m, def, v, p, lod)
		"pickup", "doble_cab", "seguridad":
			_pickup(m, def, v, p, lod)
		"van":
			_van(m, def, v, p, lod)
		_:
			_civil_esculpido(m, def, v, p, lod)


# ─────────────────────────── Helpers comunes ───────────────────────────

static func _ejes_v2(m: M, p: Dictionary, v: Dictionary, ejes: int, doble_tras: bool, lod: int) -> void:
	var w: float = p.w
	var radio: float = p.radio
	var zd: float = p.z_del
	var zt: float = p.z_tras
	var px_base: float = p.anclajes.x_rueda
	for lado: int in [-1, 1]:
		var px := float(lado) * px_base
		C.rueda(m, Vector3(px, radio, zd), radio, lado, v.llanta, p.perfil_neumatico, false, true, lod)
		C.rueda(m, Vector3(px, radio, zt), radio, lado, v.llanta, p.perfil_neumatico, doble_tras, false, lod)
		if ejes >= 3:
			var zm := zt - radio * 2.28
			C.rueda(m, Vector3(px, radio, zm), radio, lado, v.llanta, p.perfil_neumatico, doble_tras, false, lod)
		if ejes >= 4:
			var zm2 := zd + radio * 2.34
			C.rueda(m, Vector3(px, radio, zm2), radio, lado, v.llanta, p.perfil_neumatico, false, false, lod)


static func _parachoques_esculpido(m: M, p: Dictionary, lod: int, color_alto: Color) -> void:
	var w: float = p.w
	var l: float = p.l
	var y_pd: float = p.anclajes.y_par_del
	var y_pt: float = p.anclajes.y_par_tras
	var estilo: String = p.estilo_parachoques
	var col_p := C.PLASTICO
	var col_low := C.CAUCHO
	if estilo == "cromo":
		col_p = C.CROMO
	elif estilo == "estandar":
		col_p = color_alto
	elif estilo == "bicolor":
		col_p = C.MOLDURA

	# Parachoques delantero esculpido con labio inferior
	m.prisma_perfil_x(-w * 0.99, w * 0.99,
		Vector2(-l - 0.085, maxf(0.16, y_pd - 0.14)),
		Vector2(-l + 0.04, maxf(0.16, y_pd - 0.14)),
		Vector2(-l + 0.04, y_pd + 0.10),
		Vector2(-l - 0.075, y_pd + 0.08),
		col_p)
	if estilo == "deportivo":
		m.caja(Vector3(0.0, maxf(0.14, y_pd - 0.16), -l - 0.05), Vector3(w * 1.98, 0.042, 0.18), col_low)
		if lod == 0:
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * w * 0.72, y_pd - 0.03, -l - 0.085), Vector3(0.14, 0.045, 0.025), C.FARO)
	elif estilo == "reforzado":
		m.caja(Vector3(0.0, y_pd - 0.11, -l - 0.05), Vector3(w * 1.12, 0.11, 0.14), C.ALUMINIO)
	elif estilo == "cromo":
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * w * 0.45, y_pd, -l - 0.095), Vector3(0.07, 0.16, 0.05), col_low)

	# Parachoques trasero con portamatrícula o difusor
	m.prisma_perfil_x(-w * 0.99, w * 0.99,
		Vector2(l - 0.04, maxf(0.18, y_pt - 0.14)),
		Vector2(l + 0.085, maxf(0.19, y_pt - 0.13)),
		Vector2(l + 0.080, y_pt + 0.10),
		Vector2(l - 0.04, y_pt + 0.11),
		col_p)
	if estilo == "deportivo":
		m.caja(Vector3(0.0, maxf(0.18, y_pt - 0.13), l + 0.045), Vector3(w * 1.56, 0.09, 0.10), col_low)
		C.escape(m, p.anclajes.escape, true, 0.054, lod)
	elif estilo == "reforzado":
		m.caja(Vector3(0.0, y_pt - 0.10, l + 0.06), Vector3(w * 1.10, 0.08, 0.12), C.ALUMINIO)
		C.escape(m, p.anclajes.escape, false, 0.050, lod)
	else:
		if not bool(p.get("sin_escape", false)):
			C.escape(m, p.anclajes.escape, false, 0.046, lod)
		if lod == 0:
			# Reflectores inferiores traseros (hatch/SUV/sedán)
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * w * 0.72, y_pt - 0.02, l + 0.088), Vector3(0.18, 0.042, 0.022), C.REFLECTOR)

	# Matrículas delantera y trasera procedurales
	if lod <= 1:
		C.matricula(m, Vector3(0.0, maxf(0.28, y_pd - 0.02), -l - 0.092), 0.36, 0.11, -1.0)
		C.matricula(m, Vector3(0.0, maxf(0.39, y_pt + 0.02 if p.forma == "sedan" else y_pt + 0.02), l + 0.090), 0.40, 0.12, 1.0)


static func _cabina_con_pilares(m: M, p: Dictionary, color_techo: Color, lod: int, con_pilar_c := true, con_pilar_d := false) -> void:
	var w: float = p.w
	var y_c: float = p.y_cintura
	var y_rf: float = p.y_techo
	var z_bf: float = p.z_cab_f
	var z_br: float = p.z_cab_r
	var z_rf_f: float = p.z_rf_f
	var z_rf_r: float = p.z_rf_r
	var x_b: float = p.x_cab_b
	var x_rf: float = p.x_rf
	var ct: float = p.curva_techo
	var vid_col := C.VIDRIO

	# Techo ligeramente abombado (solapa limpiamente la cabeza de los pilares A/C)
	m.loft_anillos(
		M.anillo_xz(x_rf + 0.042, y_rf - 0.040, z_rf_f - 0.025, z_rf_r + 0.025, 0.11),
		M.anillo_xz(x_rf - 0.045, y_rf + ct, z_rf_f + 0.075, z_rf_r - 0.075, 0.13),
		color_techo, true, color_techo
	)

	# Parabrisas delantero y luneta trasera inclinados
	m.quad_vidrio(
		Vector3(-x_b + 0.06, y_c, z_bf),
		Vector3(x_b - 0.06, y_c, z_bf),
		Vector3(x_rf - 0.05, y_rf - 0.015, z_rf_f),
		Vector3(-x_rf + 0.05, y_rf - 0.015, z_rf_f),
		vid_col, Vector3(0.0, 0.62, -0.78)
	)
	m.quad_vidrio(
		Vector3(-x_rf + 0.05, y_rf - 0.015, z_rf_r),
		Vector3(x_rf - 0.05, y_rf - 0.015, z_rf_r),
		Vector3(x_b - 0.06, y_c + 0.01, z_br),
		Vector3(-x_b + 0.06, y_c + 0.01, z_br),
		vid_col, Vector3(0.0, 0.56, 0.82)
	)

	# Cristales laterales + pilares cónicos perfectamente alineados
	for lado: int in [-1, 1]:
		var s := float(lado)
		var n_lat := Vector3(s, 0.28, 0.0).normalized()
		m.quad_vidrio(
			Vector3(s * (x_b - 0.01), y_c, z_bf + 0.04),
			Vector3(s * (x_rf - 0.005), y_rf - 0.015, z_rf_f + 0.02),
			Vector3(s * (x_rf - 0.005), y_rf - 0.015, z_rf_r - 0.02),
			Vector3(s * (x_b - 0.01), y_c + 0.01, z_br - 0.04),
			vid_col, n_lat
		)
		# Pilar A cónico
		m.pilar_conico(
			Vector3(s * x_b, y_c, z_bf), Vector3(s * x_b, y_c, z_bf + 0.08),
			Vector3(s * (x_b - 0.075), y_c, z_bf), Vector3(s * (x_b - 0.075), y_c, z_bf + 0.08),
			Vector3(s * (x_rf + 0.005), y_rf - 0.005, z_rf_f), Vector3(s * (x_rf + 0.005), y_rf - 0.005, z_rf_f + 0.06),
			Vector3(s * (x_rf - 0.055), y_rf - 0.005, z_rf_f), Vector3(s * (x_rf - 0.055), y_rf - 0.005, z_rf_f + 0.06),
			s, color_techo
		)
		# Pilar B oscuro (entre puertas)
		if z_br - z_bf > 1.35:
			var zb_b := lerpf(z_bf, z_br, 0.48)
			var zb_t := lerpf(z_rf_f, z_rf_r, 0.46)
			m.quad(
				Vector3(s * (x_b + 0.002), y_c + 0.005, zb_b - 0.04),
				Vector3(s * (x_b + 0.002), y_c + 0.005, zb_b + 0.04),
				Vector3(s * (x_rf + 0.004), y_rf - 0.016, zb_t + 0.035),
				Vector3(s * (x_rf + 0.004), y_rf - 0.016, zb_t - 0.035),
				C.PLASTICO, n_lat
			)
		# Pilar C cónico (o D para hatch/SUV/wagon/minivan)
		if con_pilar_c:
			var gr_b := 0.14 if con_pilar_d else 0.11
			var gr_t := 0.11 if con_pilar_d else 0.085
			m.pilar_conico(
				Vector3(s * x_b, y_c + 0.005, z_br - gr_b), Vector3(s * x_b, y_c + 0.01, z_br),
				Vector3(s * (x_b - 0.08), y_c + 0.005, z_br - gr_b), Vector3(s * (x_b - 0.08), y_c + 0.01, z_br),
				Vector3(s * (x_rf + 0.005), y_rf - 0.005, z_rf_r - gr_t), Vector3(s * (x_rf + 0.005), y_rf - 0.005, z_rf_r),
				Vector3(s * (x_rf - 0.06), y_rf - 0.005, z_rf_r - gr_t), Vector3(s * (x_rf - 0.06), y_rf - 0.005, z_rf_r),
				s, color_techo
			)
		if con_pilar_d and lod <= 1:
			var zd_b := lerpf(z_bf, z_br, 0.74)
			var zd_t := lerpf(z_rf_f, z_rf_r, 0.72)
			m.quad(
				Vector3(s * (x_b + 0.002), y_c + 0.005, zd_b - 0.032),
				Vector3(s * (x_b + 0.002), y_c + 0.005, zd_b + 0.032),
				Vector3(s * (x_rf + 0.004), y_rf - 0.016, zd_t + 0.030),
				Vector3(s * (x_rf + 0.004), y_rf - 0.016, zd_t - 0.030),
				C.PLASTICO, n_lat
			)
		if lod == 0:
			# Marco superior negro de ventanillas
			m.quad(
				Vector3(s * (x_rf + 0.004), y_rf - 0.034, z_rf_f + 0.03),
				Vector3(s * (x_rf + 0.004), y_rf - 0.034, z_rf_r - 0.03),
				Vector3(s * (x_rf + 0.002), y_rf - 0.006, z_rf_r - 0.03),
				Vector3(s * (x_rf + 0.002), y_rf - 0.006, z_rf_f + 0.03),
				C.PLASTICO, n_lat
			)

	# Interior 3D simplificado (visible en LOD0)
	Interior.construir(m, p, lod)


static func _cuerpo_con_pasos_abiertos(m: M, p: Dictionary, color_bajo: Color, color_alto: Color, lod: int, flare := false) -> void:
	var w: float = p.w
	var l: float = p.l
	var ys: float = p.y_suelo
	var yc: float = p.y_cintura
	var ym: float = p.y_morro
	var zd: float = p.z_del
	var zt: float = p.z_tras
	var r_a: float = p.r_arco
	var w_well: float = maxf(0.45, w - 0.30)
	var z_f0 := maxf(-l + 0.20, zd - r_a)
	var z_f1 := zd + r_a
	var z_r0 := zt - r_a
	var z_r1 := minf(l - 0.16, zt + r_a)
	var seg_arco := 8 if lod == 0 else (4 if lod == 1 else 3)

	# Piso / chasis oscuro
	m.caja(Vector3(0.0, ys + 0.03, 0.0), Vector3(w_well * 2.0, 0.08, l * 1.92), C.ARCO)

	if lod == 2:
		# Silueta económica LOD2 (conserva forma exacta)
		m.prisma_perfil_x(-w, w, Vector2(-l, ys), Vector2(l, ys), Vector2(l, yc), Vector2(-l, ym), color_alto)
		return

	# Sección delantera (morro con bisel superior y caída de capó)
	m.prisma_perfil_x(-w, w, Vector2(-l, ys), Vector2(z_f0, ys), Vector2(z_f0, lerpf(ym, yc, 0.42)), Vector2(-l, ym), color_alto)
	m.caja(Vector3(0.0, lerpf(ys, ym, 0.5), zd), Vector3(w_well * 2.0, yc - ys - 0.10, (z_f1 - z_f0) * 0.96), color_bajo)
	# Capó inclinado
	var y_h0 := lerpf(ym, yc, 0.42)
	m.quad(Vector3(-w, ym, -l), Vector3(w, ym, -l), Vector3(w, yc, p.z_cab_f), Vector3(-w, yc, p.z_cab_f), color_alto, Vector3.UP)
	# Nervaduras del capó sobre la pendiente exacta
	if lod == 0 and p.z_cab_f - (-l) > 0.55:
		for sx: float in [-1.0, 1.0]:
			m.caja_ab(
				Vector3(sx * w * 0.44, ym + 0.015, -l + 0.12),
				Vector3(sx * w * 0.48, yc + 0.015, p.z_cab_f - 0.06),
				0.034, 0.014, color_bajo, Vector3.UP
			)

	# Sección central entre pasos de rueda
	if z_r0 > z_f1 + 0.04:
		var yf1 := lerpf(ym, yc, clampf((z_f1 + l) / maxf(0.1, p.z_cab_f + l), 0.0, 1.0))
		m.prisma_perfil_x(-w, w, Vector2(z_f1, ys), Vector2(z_r0, ys), Vector2(z_r0, yc), Vector2(z_f1, maxf(yf1, yc - 0.025)), color_alto)
		# Franja de sombra/pliegue inferior en paneles laterales
		for sx: float in [-1.0, 1.0]:
			m.cinta_lateral(sx * w, sx, z_f1 + 0.02, ys, ys + 0.13, z_r0 - 0.02, ys, ys + 0.13, color_bajo, 0.006)

	# Sección trasera hasta la cola
	m.prisma_perfil_x(-w, w, Vector2(z_r1, ys), Vector2(l, ys), Vector2(l, yc - 0.015), Vector2(z_r1, yc), color_alto)
	m.caja(Vector3(0.0, lerpf(ys, yc, 0.5), zt), Vector3(w_well * 2.0, yc - ys - 0.08, (z_r1 - z_r0) * 0.96), color_bajo)
	# Tapa superior de maletero o base de portalón
	if p.z_cab_r < l - 0.08:
		m.quad(Vector3(-w, yc, p.z_cab_r), Vector3(w, yc, p.z_cab_r), Vector3(w, yc - 0.02, l), Vector3(-w, yc - 0.02, l), color_alto, Vector3.UP)

	# Pasos de rueda abiertos con liners oscuros (+ flare en SUV/4x4/deportivos anchos)
	var y_cf := lerpf(ym, yc, clampf((z_f0 + l) / maxf(0.1, p.z_cab_f + l), 0.0, 1.0))
	for lado: int in [-1, 1]:
		var s := float(lado)
		m.arco_rueda_abierto(s, zd, p.radio, ys, y_cf, yc, s * w, s * w_well, r_a, color_alto, C.ARCO, seg_arco, flare, C.PLASTICO)
		m.arco_rueda_abierto(s, zt, p.radio, ys, yc, yc, s * w, s * w_well, r_a, color_alto, C.ARCO, seg_arco, flare, C.PLASTICO)
	var _unused := y_h0


# ─────────────────── Pilotos 1, 2 y Familia Civil Esculpida ───────────────────

static func _civil_esculpido(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var id: int = int(def.id)
	var forma: String = str(def.forma)
	var w: float = p.w
	var l: float = p.l
	var yc: float = p.y_cintura
	var yr: float = p.y_techo
	var taxi := forma in ["taxi", "colectivo"]
	var patrulla := (forma == "patrulla")
	var alfa_b := 0.92 if (taxi or patrulla) else 0.74
	var alfa_a := 0.92 if (taxi or patrulla) else 0.84
	var col_base: Color = C.VERDE_CARAB if patrulla else (Color(0.11, 0.12, 0.14) if taxi else def.color_base)
	var color_bajo := C.pintar(col_base.darkened(0.16), alfa_b)
	var color_alto := C.pintar(col_base, alfa_a)
	var color_techo := C.AMARILLO_TAXI if taxi else (C.CREMA if patrulla else color_alto)

	_cuerpo_con_pasos_abiertos(m, p, color_bajo, color_alto, lod, p.flare)

	# Rasgos propios por modelo emblemático
	if id == 17: # Supra MK4
		m.caja(Vector3(0.0, p.y_morro + 0.04, -l + 0.62), Vector3(w * 1.48, 0.08, 0.95), color_alto)
	elif id == 18: # RX-7 FD
		m.caja(Vector3(0.0, p.y_morro + 0.02, -l + 0.48), Vector3(w * 1.40, 0.06, 0.76), color_alto)
	elif id == 19: # Mustang GT powerdome
		m.caja(Vector3(0.0, lerp(p.y_morro, yc, 0.5) + 0.04, -l + 0.82), Vector3(w * 0.84, 0.075, 1.18), color_alto)
	elif id == 58: # BMW M3 E46
		m.caja(Vector3(0.0, lerp(p.y_morro, yc, 0.5) + 0.032, -l + 0.74), Vector3(w * 0.70, 0.06, 1.02), color_alto)
	elif id == 56: # Porsche 911 aletas elevadas
		for sx: float in [-1.0, 1.0]:
			m.cilindro(Vector3(sx * w * 0.70, p.y_morro + 0.04, -l + 0.14), Vector3(sx * w * 0.70, yc + 0.02, -l + 0.82), 0.17, 0.22, color_alto, 8)

	# Franjas institucionales
	if patrulla:
		for lado: int in [-1, 1]:
			var sx := float(lado)
			m.cinta_lateral(sx * w, sx, -0.78, p.y_suelo + 0.08, yc - 0.03, 1.05, p.y_suelo + 0.08, yc - 0.03, C.CREMA, 0.010)
			m.cinta_lateral(sx * w, sx, -0.78, p.y_suelo + 0.24, p.y_suelo + 0.34, 1.05, p.y_suelo + 0.24, p.y_suelo + 0.34, C.JUNTA, 0.012)

	# Cabina y pilares
	var es_hatch_suv := forma in ["hatch", "suv", "wagon", "minivan"]
	var con_pilar_d := forma in ["suv", "wagon", "minivan"]
	_cabina_con_pilares(m, p, color_techo, lod, true, con_pilar_d)

	# Ruedas con 9 estilos y 5 perfiles
	_ejes_v2(m, p, v, 2, false, lod)

	# Frente: parrilla + ópticas
	C.parrilla(m, p.estilo_parrilla, w, p.anclajes.y_parrilla, -l, color_alto, lod)
	C.opticas_delanteras(m, p.estilo_optica, w, p.anclajes.y_faro_del, -l, lod)

	# Zaga: portalón refinado en hatch/SUV/wagon/minivan o maletero en sedán/coupé
	var est_tras := "apilada" if (forma in ["suv", "minivan"] or id in [22, 25]) else str(p.estilo_optica)
	C.opticas_traseras(m, est_tras, w, p.anclajes.y_faro_tras, l, lod)
	if es_hatch_suv:
		# Visera / spoiler superior de portalón + limpialuneta trasero
		m.caja(Vector3(0.0, yr + 0.01, p.z_rf_r + 0.05), Vector3(p.x_rf * 1.92, 0.055, 0.14), color_techo)
		if lod == 0:
			m.caja(Vector3(0.0, yr - 0.005, p.z_rf_r + 0.125), Vector3(0.46, 0.025, 0.020), C.FRENO)
		if lod <= 1:
			C.limpialuneta(m, p)
			# Moldura / manilla de portalón sobre la matrícula
			m.caja(Vector3(0.0, yc - 0.16, l + 0.012), Vector3(0.62, 0.042, 0.028), C.MOLDURA)
	elif lod <= 1:
		# Moldura cromada / reborde de maletero en sedanes y coupés
		m.caja(Vector3(0.0, yc - 0.03, l - 0.01), Vector3(w * 1.62, 0.035, 0.04), color_alto)
		m.caja(Vector3(0.0, yc - 0.15, l + 0.012), Vector3(0.56, 0.032, 0.024), C.CROMO)

	_parachoques_esculpido(m, p, lod, color_alto)
	C.detalles_laterales(m, p, color_bajo, 2 if forma == "coupe" else 4, v.antena, lod)

	# Accesorios compatibles
	if "scoop" in v.accesorios:
		m.caja(Vector3(0.0, lerp(p.y_morro, yc, 0.5) + 0.07, -l + 0.72), Vector3(w * 0.56, 0.095, 0.48), color_alto)
		m.caja(Vector3(0.0, lerp(p.y_morro, yc, 0.5) + 0.08, -l + 0.48), Vector3(w * 0.44, 0.06, 0.05), C.CAUCHO)
	if "toma_capo" in v.accesorios:
		m.caja(Vector3(0.0, lerp(p.y_morro, yc, 0.5) + 0.03, -l + 0.72), Vector3(w * 0.60, 0.036, 0.42), C.PLASTICO)
	if "faldones" in v.accesorios:
		var z_m0: float = p.z_del + p.r_arco + 0.04
		var z_m1: float = p.z_tras - p.r_arco - 0.04
		if z_m1 > z_m0 + 0.2:
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * (w + 0.018), p.y_suelo + 0.03, (z_m0 + z_m1) * 0.5), Vector3(0.06, 0.08, z_m1 - z_m0), C.PLASTICO)
	if "estribos" in v.accesorios:
		var z_e0: float = p.z_del + p.r_arco + 0.08
		var z_e1: float = p.z_tras - p.r_arco - 0.08
		if z_e1 > z_e0 + 0.2:
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * (w + 0.055), p.y_suelo + 0.02, (z_e0 + z_e1) * 0.5), Vector3(0.11, 0.05, z_e1 - z_e0), C.ALUMINIO)
	if "barras" in v.accesorios:
		C.barras_techo(m, w, yr + p.curva_techo, p.anclajes.techo_centro_z, p.anclajes.techo_largo * 0.86)
	if "repuesto" in v.accesorios:
		C.rueda_repuesto(m, yc + 0.14, l + 0.13, p.radio)
	if "snorkel" in v.accesorios:
		m.cilindro(Vector3(w + 0.03, yc, p.z_cab_f - 0.08), Vector3(w + 0.03, yr - 0.02, p.z_rf_f + 0.06), 0.046, 0.046, C.CAUCHO, 6)
	if "baliza_rb" in v.accesorios:
		C.baliza(m, yr + p.curva_techo, p.anclajes.techo_centro_z, w * 0.90, "baliza_rb")
	elif "baliza_ambar" in v.accesorios:
		C.baliza(m, yr + p.curva_techo, p.anclajes.techo_centro_z, w * 0.90, "baliza_ambar")
	if "letrero" in v.accesorios and taxi:
		m.caja(Vector3(0.0, yr + p.curva_techo + 0.05, p.anclajes.techo_centro_z), Vector3(0.54, 0.095, 0.22), C.JUNTA)
		m.caja(Vector3(0.0, yr + p.curva_techo + 0.085, p.anclajes.techo_centro_z), Vector3(0.46, 0.075, 0.17), C.FARO if forma == "taxi" else C.AMBAR)
	if def.aleron != "ninguno":
		var pa: Vector3 = p.anclajes.aleron
		C.aleron(m, def.aleron, w, pa.y, pa.z, color_alto if def.aleron != "lip" else C.JUNTA)
	if patrulla:
		for sx: int in [-1, 1]:
			m.caja(Vector3(sx * w * 0.44, 0.56, -l - 0.12), Vector3(0.075, 0.48, 0.075), C.CAUCHO)
		m.caja(Vector3(0.0, 0.68, -l - 0.12), Vector3(w * 0.96, 0.075, 0.075), C.CAUCHO)


# ─────────────────── Piloto 3: Pickup Doble Cabina / Simple ───────────────────

static func _pickup(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var w: float = p.w
	var l: float = p.l
	var ys: float = p.y_suelo
	var yc: float = p.y_cintura
	var yr: float = p.y_techo
	var z_bed_0: float = p.z_cab_r + 0.06
	var z_bed_1: float = l - 0.06
	var largo_bed := maxf(0.8, z_bed_1 - z_bed_0)
	var z_bed_c := (z_bed_0 + z_bed_1) * 0.5
	var seguridad: bool = (str(def.forma) == "seguridad")
	var col_base: Color = def.color_base
	var color_bajo := C.pintar(col_base.darkened(0.16), 0.74 if not seguridad else 0.92)
	var color_alto := C.pintar(col_base, 0.84 if not seguridad else 0.92)
	var w_well: float = maxf(0.48, w - 0.32)
	var r_a: float = p.r_arco
	var seg_arco := 8 if lod == 0 else (4 if lod == 1 else 3)

	# Chasis / piso
	m.caja(Vector3(0.0, ys + 0.06, 0.0), Vector3(w_well * 1.95, 0.14, l * 1.90), C.ARCO)

	if lod == 2:
		m.prisma_perfil_x(-w, w, Vector2(-l, ys), Vector2(z_bed_0, ys), Vector2(z_bed_0, yc), Vector2(-l, p.y_morro), color_alto)
		m.prisma_perfil_x(-w, w, Vector2(z_bed_0, ys), Vector2(l, ys), Vector2(l, yc), Vector2(z_bed_0, yc), color_alto)
		_cabina_con_pilares(m, p, color_alto, 2, true, false)
		_ejes_v2(m, p, v, 2, false, 2)
		C.opticas_delanteras(m, p.estilo_optica, w, p.anclajes.y_faro_del, -l, 2)
		C.opticas_traseras(m, "apilada", w, p.anclajes.y_faro_tras, l, 2)
		return

	# Morro y cabina hasta z_cab_r
	var z_f0 := maxf(-l + 0.22, p.z_del - r_a)
	var z_f1: float = float(p.z_del) + r_a
	m.prisma_perfil_x(-w, w, Vector2(-l, ys), Vector2(z_f0, ys), Vector2(z_f0, lerp(p.y_morro, yc, 0.5)), Vector2(-l, p.y_morro), color_alto)
	m.caja(Vector3(0.0, lerpf(ys, p.y_morro, 0.5), p.z_del), Vector3(w_well * 2.0, yc - ys - 0.10, (z_f1 - z_f0) * 0.96), color_bajo)
	m.quad(Vector3(-w, p.y_morro, -l), Vector3(w, p.y_morro, -l), Vector3(w, yc, p.z_cab_f), Vector3(-w, yc, p.z_cab_f), color_alto, Vector3.UP)
	if lod == 0:
		for sx: float in [-1.0, 1.0]:
			m.caja_ab(Vector3(sx * w * 0.45, p.y_morro + 0.015, -l + 0.12), Vector3(sx * w * 0.50, yc + 0.015, p.z_cab_f - 0.06), 0.04, 0.018, color_bajo, Vector3.UP)
	m.prisma_perfil_x(-w, w, Vector2(z_f1, ys), Vector2(z_bed_0, ys), Vector2(z_bed_0, yc), Vector2(z_f1, yc), color_alto)

	# CAJA DE CARGA CON PROFUNDIDAD REAL (piso hundido, paredes laterales, bulkhead y portalón)
	var y_bed_floor := maxf(ys + 0.34, yc - 0.38)
	var h_wall := yc - y_bed_floor
	var t_wall := 0.12
	var z_r0: float = float(p.z_tras) - r_a
	var z_r1 := minf(l - 0.14, p.z_tras + r_a)
	# Piso de caja (bedliner oscuro con nervaduras)
	m.caja(Vector3(0.0, y_bed_floor - 0.04, z_bed_c), Vector3((w - 0.04) * 2.0, 0.08, largo_bed), C.PLASTICO)
	if lod == 0:
		for i in range(-3, 4):
			m.caja(Vector3(i * 0.21, y_bed_floor + 0.01, z_bed_c), Vector3(0.045, 0.024, largo_bed - 0.12), C.CAUCHO)
	# Pared delantera (bulkhead)
	m.caja(Vector3(0.0, y_bed_floor + h_wall * 0.5, z_bed_0 + 0.06), Vector3(w * 2.0, h_wall, 0.12), color_alto)
	# Paredes laterales exteriores + tapa superior negra (rail protector)
	for sx: float in [-1.0, 1.0]:
		var x_w := sx * (w - t_wall * 0.5)
		m.caja(Vector3(x_w, y_bed_floor + h_wall * 0.5, z_bed_c), Vector3(t_wall, h_wall, largo_bed), color_alto)
		m.caja(Vector3(x_w, yc + 0.016, z_bed_c), Vector3(t_wall + 0.016, 0.032, largo_bed + 0.02), C.PLASTICO)
		# Joroba interior del paso de rueda dentro de la caja
		m.caja(Vector3(sx * (w - t_wall - 0.13), y_bed_floor + 0.16, p.z_tras), Vector3(0.24, 0.28, r_a * 1.75), C.PLASTICO)
		# Falda inferior bajo la caja delante y detrás de la rueda (cerrada hasta la cola)
		if z_r0 > z_bed_0:
			m.caja(Vector3(sx * (w - 0.04), lerpf(ys, y_bed_floor, 0.5), (z_bed_0 + z_r0) * 0.5), Vector3(0.08, y_bed_floor - ys, z_r0 - z_bed_0), color_bajo)
		if l > z_r1:
			m.caja(Vector3(sx * (w - 0.04), lerpf(ys, y_bed_floor, 0.5), (z_r1 + l) * 0.5), Vector3(0.08, y_bed_floor - ys, l - z_r1), color_bajo)
		# Cierre vertical trasero bajo los focos
		m.caja(Vector3(sx * (w - 0.06), lerpf(y_bed_floor, yc, 0.5), l - 0.08), Vector3(0.12, yc - y_bed_floor, 0.14), color_alto)
	# Portalón trasero con manilla y borde negro
	m.caja(Vector3(0.0, y_bed_floor + h_wall * 0.5, z_bed_1), Vector3(w * 2.0, h_wall, 0.12), color_alto)
	m.caja(Vector3(0.0, yc + 0.016, z_bed_1), Vector3(w * 2.0 + 0.01, 0.032, 0.135), C.PLASTICO)
	m.caja(Vector3(0.0, yc - 0.12, z_bed_1 + 0.068), Vector3(0.24, 0.065, 0.028), C.JUNTA)

	# Pasos de rueda abiertos con flares
	for lado: int in [-1, 1]:
		var s := float(lado)
		m.arco_rueda_abierto(s, p.z_del, p.radio, ys, lerp(p.y_morro, yc, 0.5), yc, s * w, s * w_well, r_a, color_alto, C.ARCO, seg_arco, true, C.PLASTICO)
		m.arco_rueda_abierto(s, p.z_tras, p.radio, ys, yc, yc, s * w, s * w_well, r_a, color_alto, C.ARCO, seg_arco, true, C.PLASTICO)

	# Cabina
	_cabina_con_pilares(m, p, color_alto, lod, true, false)

	# Ruedas y accesorios
	_ejes_v2(m, p, v, 2, false, lod)
	C.parrilla(m, p.estilo_parrilla, w, p.anclajes.y_parrilla, -l, color_alto, lod)
	C.opticas_delanteras(m, p.estilo_optica, w, p.anclajes.y_faro_del, -l, lod)
	C.opticas_traseras(m, "apilada", w, p.anclajes.y_faro_tras - 0.06, l, lod)
	_parachoques_esculpido(m, p, lod, color_alto)
	C.detalles_laterales(m, p, color_bajo, 4 if def.forma in ["doble_cab", "seguridad"] else 2, v.antena, lod)

	if seguridad:
		Cargas.construir(m, def, v, p, z_bed_0, color_alto, color_bajo, lod)
	else:
		if "estribos" in v.accesorios:
			var z_e0: float = float(p.z_del) + r_a + 0.06
			var z_e1: float = float(p.z_tras) - r_a - 0.06
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * (w + 0.065), ys + 0.04, (z_e0 + z_e1) * 0.5), Vector3(0.13, 0.052, maxf(0.4, z_e1 - z_e0)), C.ALUMINIO)
		if "antivuelco" in v.accesorios:
			var zb := z_bed_0 + 0.20
			for sx: float in [-1.0, 1.0]:
				m.cilindro(Vector3(sx * (w - 0.14), yc + 0.02, zb), Vector3(sx * (w - 0.22), yr - 0.06, zb), 0.044, 0.040, C.JUNTA, 8)
				m.cilindro(Vector3(sx * (w - 0.22), yr - 0.06, zb), Vector3(sx * (w - 0.14), yc + 0.02, zb + 0.62), 0.038, 0.036, C.JUNTA, 8)
			m.cilindro(Vector3(-(w - 0.22), yr - 0.06, zb), Vector3(w - 0.22, yr - 0.06, zb), 0.044, 0.044, C.JUNTA, 8)
		if "caja_herr" in v.accesorios:
			m.caja(Vector3(0.0, y_bed_floor + 0.24, z_bed_0 + 0.36), Vector3(w * 1.62, 0.42, 0.48), C.ALUMINIO)
		elif int(v.variante_carga) == 1:
			m.caja(Vector3(-0.34, y_bed_floor + 0.24, z_bed_c + 0.12), Vector3(0.68, 0.40, 0.72), C.CAJA_MADERA)
			m.caja(Vector3(0.36, y_bed_floor + 0.18, z_bed_c + 0.25), Vector3(0.56, 0.30, 0.56), C.LONA)
	if "baliza_ambar" in v.accesorios:
		C.baliza(m, yr + p.curva_techo, p.anclajes.techo_centro_z, w * 0.85, "baliza_ambar")


# ─────────── Piloto 4: Nissan Skyline GT-R R34 V3.1 (ID 14) ───────────

static func _r34_v3(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var livery: String = str(v.get("livery", "plateado_franjas"))
	var usar_tinte: bool = bool(v.get("usar_tinte", false))
	var col_body := C.pintar(Color("c8ced4") if livery == "plateado_franjas" else (Color("1f549e") if livery == "azul" else Color("22272e")), 0.84 if usar_tinte else 0.92)
	if not usar_tinte and livery == "plateado_franjas":
		col_body = Color(0.78, 0.81, 0.84, 0.86)
	elif not usar_tinte and livery == "azul":
		col_body = Color(0.12, 0.33, 0.62, 0.86)
	elif not usar_tinte and livery == "negro":
		col_body = Color(0.14, 0.16, 0.19, 0.86)
	var col_franja := C.FRANJA_AZUL_R34
	var x_lat := 0.93
	var w_well := 0.62
	var z_ax_f := -1.32
	var z_ax_r := 1.35
	var r_arch := 0.382
	var seg_arco := 8 if lod == 0 else (4 if lod == 1 else 3)
	var seg_foco := 14 if lod == 0 else 8
	var y_rf := 1.32
	var z_rf_f := -0.22
	var z_rf_r := 0.56
	var x_rf := 0.68
	var z_ba_f := -0.78
	var z_ba_r := 1.34
	var x_ba := 0.85

	if lod == 2:
		m.prisma_perfil_x(-x_lat, x_lat, Vector2(-2.28, 0.19), Vector2(2.24, 0.19), Vector2(2.24, 0.88), Vector2(-2.28, 0.65), col_body)
		m.caja(Vector3(0.0, 1.30, 0.17), Vector3(1.36, 0.04, 0.78), col_body)
		m.quad_vidrio(Vector3(-0.78, 0.86, -0.78), Vector3(0.78, 0.86, -0.78), Vector3(0.64, 1.30, -0.22), Vector3(-0.64, 1.30, -0.22), C.VIDRIO, Vector3(0.0, 0.65, -0.76))
		m.quad_vidrio(Vector3(-0.64, 1.30, 0.56), Vector3(0.64, 1.30, 0.56), Vector3(0.78, 0.89, 1.32), Vector3(-0.78, 0.89, 1.32), C.VIDRIO, Vector3(0.0, 0.56, 0.82))
		for lado: int in [-1, 1]:
			var s := float(lado)
			m.quad_vidrio(Vector3(s * 0.78, 0.86, -0.78), Vector3(s * 0.64, 1.30, -0.22), Vector3(s * 0.64, 1.30, 0.56), Vector3(s * 0.78, 0.89, 1.32), C.VIDRIO, Vector3(s, 0.30, 0.0).normalized())
		# Alerón + luces + 4 ruedas octogonales
		for sx: float in [-0.48, 0.48]:
			m.caja(Vector3(sx, 1.03, 2.08), Vector3(0.06, 0.28, 0.12), C.PLASTICO)
		m.caja(Vector3(0.0, 1.19, 2.10), Vector3(1.62, 0.05, 0.23), col_body)
		for fx: float in [-0.68, -0.45, 0.45, 0.68]:
			m.disco_z(Vector3(fx, 0.72, 2.26), 0.08, 0.03, C.FRENO, 1.0, 8)
		for sx: float in [-0.64, 0.64]:
			m.caja(Vector3(sx, 0.56, -2.29), Vector3(0.36, 0.11, 0.03), C.FARO)
		for rd: Array in [[Vector3(-0.82, 0.335, z_ax_f), -1, true], [Vector3(0.82, 0.335, z_ax_f), 1, true], [Vector3(-0.82, 0.335, z_ax_r), -1, false], [Vector3(0.82, 0.335, z_ax_r), 1, false]]:
			C.rueda(m, rd[0], 0.335, rd[1], "seis_radios", "bajo", false, rd[2], 2)
		if livery == "plateado_franjas":
			_r34_franjas(m, x_lat, y_rf, z_rf_f, z_rf_r, col_franja, true)
		return

	# 1. Piso oscuro
	m.caja(Vector3(0.0, 0.19, 0.0), Vector3(1.24, 0.08, 4.44), C.ARCO)
	# 2. Morro con bisel superior y capó largo con nervaduras exactas
	m.prisma_perfil_x(-x_lat, x_lat, Vector2(-2.28, 0.19), Vector2(-1.71, 0.19), Vector2(-1.71, 0.77), Vector2(-2.28, 0.65), col_body)
	m.prisma_perfil_x(-0.92, 0.92, Vector2(-2.31, 0.19), Vector2(-2.26, 0.19), Vector2(-2.26, 0.50), Vector2(-2.31, 0.48), col_body)
	m.caja(Vector3(0.0, 0.48, -1.32), Vector3(1.24, 0.56, 0.78), col_body)
	m.quad(Vector3(-x_lat, 0.77, -1.71), Vector3(x_lat, 0.77, -1.71), Vector3(x_lat, 0.86, -0.78), Vector3(-x_lat, 0.86, -0.78), col_body, Vector3.UP)
	if lod == 0:
		for sx: float in [-1.0, 1.0]:
			m.caja_ab(Vector3(sx * 0.40, 0.785, -1.66), Vector3(sx * 0.42, 0.872, -0.84), 0.036, 0.012, col_body, Vector3.UP)
	# 3. Sección central entre pasos de rueda (nunca cruza los bujes)
	m.prisma_perfil_x(-x_lat, x_lat, Vector2(-0.93, 0.19), Vector2(0.96, 0.19), Vector2(0.96, 0.885), Vector2(-0.93, 0.855), col_body)
	for lado: int in [-1, 1]:
		var s := float(lado)
		m.caja(Vector3(s * 0.955, 0.21, 0.015), Vector3(0.055, 0.14, 1.85), col_body)
		m.caja(Vector3(s * 0.96, 0.135, 0.015), Vector3(0.06, 0.03, 1.85), C.PLASTICO)
	# 4. Sección trasera con bisel y difusor
	m.prisma_perfil_x(-x_lat, x_lat, Vector2(1.74, 0.19), Vector2(2.24, 0.19), Vector2(2.24, 0.885), Vector2(1.74, 0.90), col_body)
	m.quad(Vector3(-x_lat, 0.905, 1.34), Vector3(x_lat, 0.905, 1.34), Vector3(x_lat, 0.885, 2.24), Vector3(-x_lat, 0.885, 2.24), col_body, Vector3.UP)
	m.caja(Vector3(0.0, 0.54, 1.35), Vector3(1.24, 0.68, 0.78), col_body)
	m.prisma_perfil_x(-x_lat, x_lat, Vector2(2.22, 0.21), Vector2(2.315, 0.23), Vector2(2.315, 0.50), Vector2(2.22, 0.52), col_body)
	m.caja(Vector3(0.0, 0.20, 2.285), Vector3(1.52, 0.11, 0.10), C.PLASTICO)
	# 5. Pasos de rueda abiertos
	for lado: int in [-1, 1]:
		var s := float(lado)
		m.arco_rueda_abierto(s, z_ax_f, 0.335, 0.19, 0.77, 0.855, s * x_lat, s * w_well, r_arch, col_body, C.ARCO, seg_arco)
		m.arco_rueda_abierto(s, z_ax_r, 0.335, 0.19, 0.885, 0.90, s * x_lat, s * w_well, r_arch, col_body, C.ARCO, seg_arco)
	# 6. Cabina coupé con pilares A y C cónicos alineados + interior 3D
	m.caja(Vector3(0.0, y_rf - 0.02, (z_rf_f + z_rf_r) * 0.5), Vector3(x_rf * 2.0, 0.04, z_rf_r - z_rf_f), col_body)
	Interior.construir(m, p, lod)
	m.quad_vidrio(Vector3(-x_ba + 0.06, 0.86, z_ba_f), Vector3(x_ba - 0.06, 0.86, z_ba_f), Vector3(x_rf - 0.05, y_rf - 0.015, z_rf_f), Vector3(-x_rf + 0.05, y_rf - 0.015, z_rf_f), C.VIDRIO, Vector3(0.0, 0.65, -0.76))
	m.quad_vidrio(Vector3(-x_rf + 0.05, y_rf - 0.015, z_rf_r), Vector3(x_rf - 0.05, y_rf - 0.015, z_rf_r), Vector3(x_ba - 0.06, 0.905, z_ba_r), Vector3(-x_ba + 0.06, 0.905, z_ba_r), C.VIDRIO, Vector3(0.0, 0.56, 0.82))
	for lado: int in [-1, 1]:
		var s := float(lado)
		var n_lat := Vector3(s, 0.30, 0.0).normalized()
		m.quad_vidrio(Vector3(s * 0.84, 0.86, -0.72), Vector3(s * 0.675, y_rf - 0.015, -0.20), Vector3(s * 0.675, y_rf - 0.015, 0.54), Vector3(s * 0.84, 0.90, 1.24), C.VIDRIO, n_lat)
		m.pilar_conico(Vector3(s * 0.85, 0.86, z_ba_f), Vector3(s * 0.85, 0.86, z_ba_f + 0.075), Vector3(s * 0.77, 0.86, z_ba_f), Vector3(s * 0.77, 0.86, z_ba_f + 0.075), Vector3(s * 0.685, y_rf - 0.005, z_rf_f), Vector3(s * 0.685, y_rf - 0.005, z_rf_f + 0.055), Vector3(s * 0.625, y_rf - 0.005, z_rf_f), Vector3(s * 0.625, y_rf - 0.005, z_rf_f + 0.055), s, col_body)
		m.quad(Vector3(s * 0.845, 0.875, 0.36), Vector3(s * 0.845, 0.875, 0.43), Vector3(s * 0.682, y_rf - 0.012, 0.36), Vector3(s * 0.682, y_rf - 0.012, 0.29), C.PLASTICO, n_lat)
		m.pilar_conico(Vector3(s * 0.85, 0.90, 1.16), Vector3(s * 0.85, 0.905, z_ba_r), Vector3(s * 0.76, 0.90, 1.16), Vector3(s * 0.76, 0.905, z_ba_r), Vector3(s * 0.685, y_rf - 0.005, z_rf_r - 0.085), Vector3(s * 0.685, y_rf - 0.005, z_rf_r), Vector3(s * 0.615, y_rf - 0.005, z_rf_r - 0.085), Vector3(s * 0.615, y_rf - 0.005, z_rf_r), s, col_body)
		m.quad(Vector3(s * 0.682, y_rf - 0.025, z_rf_f), Vector3(s * 0.682, y_rf - 0.025, z_rf_r), Vector3(s * 0.678, y_rf - 0.002, z_rf_r), Vector3(s * 0.678, y_rf - 0.002, z_rf_f), C.PLASTICO, n_lat)
		# Puerta, manilla, retrovisor ahusado e intermitente lateral
		var xd := s * (x_lat + 0.004)
		m.caja(Vector3(xd, 0.56, -0.76), Vector3(0.010, 0.52, 0.012), C.JUNTA)
		m.caja(Vector3(xd, 0.57, 0.42), Vector3(0.010, 0.54, 0.012), C.JUNTA)
		m.caja(Vector3(xd + s * 0.012, 0.76, 0.24), Vector3(0.026, 0.038, 0.115), col_body)
		C.retrovisor(m, s * 0.92, 0.88, -0.57, lado, col_body, false)
		m.caja(Vector3(xd + s * 0.006, 0.63, -0.96), Vector3(0.014, 0.030, 0.072), C.AMBAR)
	if lod == 0:
		m.caja_ab(Vector3(-0.56, 0.875, -0.77), Vector3(-0.08, 0.89, -0.75), 0.024, 0.018, C.CAUCHO, Vector3.UP)
		m.caja_ab(Vector3(0.06, 0.875, -0.77), Vector3(0.56, 0.89, -0.75), 0.024, 0.018, C.CAUCHO, Vector3.UP)
	# 7. Frente GT-R (splitter, parrilla, intercooler, ópticas divididas y matrícula)
	m.caja(Vector3(0.0, 0.145, -2.30), Vector3(1.88, 0.05, 0.17), C.PLASTICO)
	m.caja(Vector3(0.0, 0.560, -2.285), Vector3(0.78, 0.095, 0.04), C.PLASTICO)
	m.caja(Vector3(0.0, 0.560, -2.308), Vector3(0.11, 0.052, 0.02), C.ALUMINIO)
	m.caja(Vector3(0.0, 0.285, -2.295), Vector3(0.92, 0.205, 0.05), C.PLASTICO)
	for k in (3 if lod == 0 else 2):
		m.caja(Vector3(0.0, 0.22 + float(k) * 0.064, -2.322), Vector3(0.84, 0.017, 0.015), C.ALUMINIO)
	for lado: int in [-1, 1]:
		var s := float(lado)
		m.caja(Vector3(s * 0.68, 0.285, -2.295), Vector3(0.28, 0.165, 0.05), C.PLASTICO)
		m.caja(Vector3(s * 0.64, 0.568, -2.282), Vector3(0.43, 0.120, 0.045), C.PLASTICO)
		m.caja(Vector3(s * 0.565, 0.568, -2.306), Vector3(0.185, 0.086, 0.02), C.FARO)
		m.caja(Vector3(s * 0.735, 0.568, -2.306), Vector3(0.115, 0.080, 0.02), C.FARO)
		m.caja(Vector3(s * 0.668, 0.568, -2.310), Vector3(0.018, 0.092, 0.018), C.JUNTA)
		m.caja(Vector3(s * 0.83, 0.568, -2.300), Vector3(0.055, 0.086, 0.025), C.AMBAR)
		m.caja(Vector3(s * 0.68, 0.42, -2.310), Vector3(0.14, 0.042, 0.02), C.FARO)
	C.matricula(m, Vector3(0.0, 0.415, -2.318), 0.34, 0.105, -1.0)
	# 8. Trasera icónica GT-R (4 focos circulares + matrícula + escape hueco)
	m.caja(Vector3(0.0, 0.725, 2.242), Vector3(1.76, 0.215, 0.02), C.JUNTA)
	for fi: Array in [[-0.68, 0.095], [-0.45, 0.072], [0.45, 0.072], [0.68, 0.095]]:
		var fx: float = fi[0]
		var fr: float = fi[1]
		m.disco_z(Vector3(fx, 0.725, 2.256), fr + 0.016, 0.024, C.PLASTICO, 1.0, seg_foco)
		m.disco_z(Vector3(fx, 0.725, 2.272), fr, 0.026, C.FRENO, 1.0, seg_foco)
		if lod == 0:
			m.disco_z(Vector3(fx, 0.725, 2.288), fr * 0.36, 0.012, C.AMBAR if absf(fx) < 0.55 else C.CALIPER, 1.0, 10)
	m.caja(Vector3(0.0, 0.79, 2.258), Vector3(0.10, 0.052, 0.018), C.ALUMINIO)
	C.matricula(m, Vector3(0.0, 0.41, 2.330), 0.38, 0.12, 1.0)
	m.caja(Vector3(-0.30, 0.46, 2.322), Vector3(0.10, 0.045, 0.02), C.REVERSA)
	m.caja(Vector3(0.30, 0.46, 2.322), Vector3(0.10, 0.045, 0.02), C.FRENO)
	m.tubo_z(Vector3(0.55, 0.22, 2.30), 0.078, 0.056, 0.16, C.ALUMINIO, 12 if lod == 0 else 8, 0.015)
	# 9. Alerón GT-R con endplates trapezoidales
	for lado: int in [-1, 1]:
		var s := float(lado)
		m.caja_ab(Vector3(s * 0.48, 0.89, 1.97), Vector3(s * 0.48, 1.18, 2.08), 0.045, 0.085, C.PLASTICO, Vector3.RIGHT)
		m.caja_ab(Vector3(s * 0.48, 0.89, 2.12), Vector3(s * 0.48, 1.18, 2.11), 0.040, 0.058, C.PLASTICO, Vector3.RIGHT)
		var col_ep := col_franja if livery == "plateado_franjas" else col_body
		m.prisma_perfil_x(s * 0.805, s * 0.835, Vector2(1.94, 1.24), Vector2(2.24, 1.25), Vector2(2.20, 1.09), Vector2(2.01, 1.12), col_ep)
	m.caja_rot(Vector3(0.0, 1.195, 2.10), Vector3(1.62, 0.042, 0.23), Vector3(0.08, 0.0, 0.0), col_body)
	# 10. 4 ruedas 6 radios con disco y cáliper rojo
	for rd: Array in [[Vector3(-0.82, 0.335, z_ax_f), -1, true], [Vector3(0.82, 0.335, z_ax_f), 1, true], [Vector3(-0.82, 0.335, z_ax_r), -1, false], [Vector3(0.82, 0.335, z_ax_r), 1, false]]:
		C.rueda(m, rd[0], 0.335, rd[1], "seis_radios", "bajo", false, rd[2], lod)
	# 11. Franjas paralelas V3.1
	if livery == "plateado_franjas":
		_r34_franjas(m, x_lat, y_rf, z_rf_f, z_rf_r, col_franja, false)


static func _r34_franjas(m: M, x_lat: float, y_rf: float, z_rf_f: float, z_rf_r: float, col: Color, simp: bool) -> void:
	for sx: float in [-0.20, 0.20]:
		var hw := 0.105
		m.caja(Vector3(sx, 0.43, -2.292), Vector3(hw * 2.0, 0.44, 0.016), col)
		m.quad(Vector3(sx - hw, 0.658, -2.28), Vector3(sx + hw, 0.658, -2.28), Vector3(sx + hw, 0.778, -1.71), Vector3(sx - hw, 0.778, -1.71), col, Vector3.UP)
		m.quad(Vector3(sx - hw, 0.778, -1.71), Vector3(sx + hw, 0.778, -1.71), Vector3(sx + hw, 0.868, -0.78), Vector3(sx - hw, 0.868, -0.78), col, Vector3.UP)
		m.quad(Vector3(sx - hw, y_rf + 0.008, z_rf_f), Vector3(sx + hw, y_rf + 0.008, z_rf_f), Vector3(sx + hw, y_rf + 0.008, z_rf_r), Vector3(sx - hw, y_rf + 0.008, z_rf_r), col, Vector3.UP)
		m.quad(Vector3(sx - hw, 0.913, 1.34), Vector3(sx + hw, 0.913, 1.34), Vector3(sx + hw, 0.893, 2.24), Vector3(sx - hw, 0.893, 2.24), col, Vector3.UP)
	for lado: int in [-1, 1]:
		var s := float(lado)
		var xb := x_lat * s
		m.cinta_lateral(s * 0.986, s, -0.90, 0.155, 0.240, 0.94, 0.155, 0.240, col, 0.006)
		if simp:
			m.cinta_lateral(xb, s, -0.88, 0.24, 0.34, 0.95, 0.62, 0.72, col, 0.011)
			m.cinta_lateral(xb, s, 0.97, 0.72, 0.82, 2.23, 0.62, 0.74, col, 0.011)
		else:
			for bi in 4:
				var y_off := 0.245 + float(bi) * 0.125
				var z_s := -0.89 + float(bi) * 0.08
				var z0 := maxf(-0.90, z_s)
				var z1 := 0.94
				var y1 := y_off + (z1 - z_s) * 0.23
				if y1 > 0.76:
					z1 = minf(0.94, z_s + (0.76 - y_off) / 0.23)
					y1 = 0.76
				if z1 > z0 + 0.03:
					var y0 := y_off + (z0 - z_s) * 0.23
					m.cinta_lateral(xb, s, z0, y0, y0 + 0.058, z1, y1, y1 + 0.058, col, 0.010)
			m.cinta_lateral(xb, s, 0.97, 0.73, 0.82, 1.73, 0.80, 0.87, col, 0.011)
			m.cinta_lateral(xb, s, 1.74, 0.56, 0.66, 2.23, 0.63, 0.73, col, 0.011)
			m.cinta_lateral(xb, s, 1.74, 0.25, 0.35, 2.23, 0.31, 0.41, col, 0.011)
			m.cinta_lateral(xb, s, -2.27, 0.20, 0.30, -1.72, 0.23, 0.33, col, 0.011)


# ─────────────────── Piloto 5: Buses y Camiones Pesados ───────────────────

static func _bus(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var articulado: bool = (def.forma == "articulado")
	var dos_pisos: bool = (def.forma == "dos_pisos")
	var l: float = p.l
	var w: float = p.w
	var h: float = p.y_cintura
	var yr: float = p.y_techo
	var radio: float = p.radio
	var franja := C.pintar(def.color_base, 0.84)
	var franja_baja := C.pintar(def.color_base.darkened(0.18), 0.74)

	if articulado:
		var zj := 1.15
		_bus_seccion(m, -l, zj - 0.48, w, h, yr, franja, franja_baja, C.CREMA, false, lod)
		_bus_seccion(m, zj + 0.48, l, w, h, yr, franja, franja_baja, C.CREMA, false, lod)
		m.loft_anillos(M.anillo_xz(w * 0.94, 0.42, zj - 0.50, zj + 0.50, 0.06), M.anillo_xz(w * 0.92, yr - 0.14, zj - 0.50, zj + 0.50, 0.06), C.CAUCHO)
		for zf: float in [-0.24, 0.0, 0.24]:
			m.caja(Vector3(0.0, (h + yr) * 0.45, zj + zf), Vector3(w * 1.92, yr - 0.58, 0.06), C.JUNTA)
		for lado: int in [-1, 1]:
			var px := float(lado) * (w - 0.13)
			for z: float in [-l + 1.95, 0.15, l - 1.95]:
				C.rueda(m, Vector3(px, radio, z), radio, lado, v.llanta, "comercial", z > 0.0, z < 0.0, lod)
	else:
		_bus_seccion(m, -l, l, w, h, yr, franja, franja_baja, C.CREMA, dos_pisos, lod)
		_ejes_v2(m, p, v, int(def.ejes), true, lod)

	# Interior visible en LOD0
	Interior.construir(m, p, lod)

	# Letrero frontal de ruta ámbar, luces de gálibo y equipos de AC en techo
	m.caja(Vector3(0.0, yr - 0.24, -l + 0.08), Vector3(w * 1.18, 0.20, 0.08), C.PLASTICO)
	m.caja(Vector3(0.0, yr - 0.24, -l + 0.03), Vector3(w * 1.06, 0.13, 0.03), C.AMBAR)
	for sx: float in [-w + 0.34, w - 0.34]:
		m.caja(Vector3(sx, yr - 0.16, -l + 0.26), Vector3(0.10, 0.05, 0.05), C.AMBAR)
		m.caja(Vector3(sx, yr - 0.16, l - 0.26), Vector3(0.10, 0.05, 0.05), C.FRENO)
	# Equipos AC sobre techo (sin barras atravesándolos)
	m.caja(Vector3(0.0, yr + 0.10, -l * 0.24), Vector3(w * 0.90, 0.19, 1.65), Color(0.82, 0.84, 0.81, 0.92))
	m.caja(Vector3(0.0, yr + 0.19, -l * 0.24), Vector3(w * 0.68, 0.04, 1.25), C.JUNTA)
	m.caja(Vector3(0.0, yr + 0.07, l * 0.45), Vector3(w * 0.62, 0.12, 0.96), Color(0.74, 0.76, 0.74, 0.92))

	# Puertas de pasajeros en lado derecho (+X, entre ejes sin pisar ruedas) + retrovisores largos tubulares
	for zd: float in [-l + 3.05, l - 3.15]:
		m.caja(Vector3(w + 0.008, h + 0.42, zd), Vector3(0.035, 1.04, 0.86), C.JUNTA)
		m.caja(Vector3(w + 0.008, h * 0.74, zd), Vector3(0.032, h * 0.56, 0.82), C.JUNTA)
		m.quad_vidrio(Vector3(w + 0.028, h + 0.06, zd - 0.34), Vector3(w + 0.028, yr - 0.44, zd - 0.34), Vector3(w + 0.028, yr - 0.44, zd + 0.34), Vector3(w + 0.028, h + 0.06, zd + 0.34), C.VIDRIO, Vector3.RIGHT)
	for lado: int in [-1, 1]:
		C.retrovisor(m, float(lado) * (w - 0.02), h + 0.22, -l + 0.28, lado, C.PLASTICO, true)
		m.caja(Vector3(float(lado) * (w + 0.006), h * 0.96, 0.0), Vector3(0.025, 0.07, l * 1.90), C.CREMA)
	# Limpiaparabrisas dobles
	if lod == 0:
		for sx: float in [-0.45, 0.45]:
			m.caja_ab(Vector3(sx, h + 0.02, -l + 0.04), Vector3(sx + 0.35, h + 0.22, -l + 0.02), 0.026, 0.020, C.CAUCHO)
	C.parrilla(m, "bus", w, h * 0.50, -l, franja, lod)
	C.opticas_delanteras(m, def.optica, w, h * 0.58, -l, lod)
	C.opticas_traseras(m, "apilada", w, 0.78, l, lod)
	m.caja(Vector3(0.0, 0.42, -l - 0.04), Vector3(w * 1.94, 0.22, 0.14), C.PLASTICO)
	m.caja(Vector3(0.0, 0.44, l + 0.04), Vector3(w * 1.94, 0.22, 0.14), C.PLASTICO)
	if lod <= 1:
		C.matricula(m, Vector3(0.0, 0.38, -l - 0.115), 0.42, 0.12, -1.0)
		C.matricula(m, Vector3(0.0, 0.44, l + 0.115), 0.44, 0.13, 1.0)


static func _bus_seccion(m: M, z0: float, z1: float, w: float, h: float, yr: float, franja: Color, franja_baja: Color, sup: Color, dos_pisos: bool, lod: int) -> void:
	m.loft_anillos(M.anillo_xz(w * 0.96, 0.28, z0 + 0.03, z1 - 0.03, 0.16), M.anillo_xz(w, h * 0.62, z0, z1, 0.20), franja_baja, false)
	m.loft_anillos(M.anillo_xz(w, h * 0.62, z0, z1, 0.20), M.anillo_xz(w * 0.99, h, z0 + 0.02, z1 - 0.02, 0.18), franja, false)
	var z_vf := z0 + 0.06
	var z_vr := z1 - 0.06
	if dos_pisos:
		_banda_ventanas_bus(m, z_vf, z_vr, w * 0.98, h, 2.26, lod)
		m.loft_anillos(M.anillo_xz(w * 0.98, 2.26, z_vf, z_vr, 0.14), M.anillo_xz(w * 0.97, 2.60, z_vf, z_vr, 0.14), franja, false)
		_banda_ventanas_bus(m, z_vf + 0.05, z_vr - 0.02, w * 0.96, 2.60, yr - 0.36, lod)
		m.loft_anillos(M.anillo_xz(w * 0.96, yr - 0.36, z_vf + 0.08, z_vr - 0.04, 0.14), M.anillo_xz(w * 0.90, yr, z_vf + 0.22, z_vr - 0.16, 0.16), sup)
	else:
		_banda_ventanas_bus(m, z_vf, z_vr, w * 0.98, h, yr - 0.36, lod)
		m.loft_anillos(M.anillo_xz(w * 0.96, yr - 0.36, z_vf + 0.08, z_vr - 0.04, 0.14), M.anillo_xz(w * 0.89, yr, z_vf + 0.22, z_vr - 0.16, 0.16), sup)
	# Pilares laterales de ventanas
	var pasos := maxi(2, int((z1 - z0) / 1.65))
	for i in range(1, pasos):
		var zp := lerpf(z0 + 0.35, z1 - 0.35, float(i) / float(pasos))
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * w * 0.975, (h + yr - 0.36) * 0.5, zp), Vector3(0.055, yr - h - 0.36, 0.12), C.PLASTICO)
	# Esquinas delanteras y traseras pintadas (enrasadas bajo el techo y con el borde de ventana)
	for sx: float in [-1.0, 1.0]:
		m.pilar_conico(
			Vector3(sx * (w - 0.02), h, z_vf + 0.04), Vector3(sx * (w - 0.02), h, z_vf + 0.20),
			Vector3(sx * (w - 0.16), h, z_vf + 0.04), Vector3(sx * (w - 0.16), h, z_vf + 0.20),
			Vector3(sx * (w - 0.04), yr - 0.34, z_vf + 0.10), Vector3(sx * (w - 0.04), yr - 0.34, z_vf + 0.24),
			Vector3(sx * (w - 0.17), yr - 0.34, z_vf + 0.10), Vector3(sx * (w - 0.17), yr - 0.34, z_vf + 0.24),
			sx, sup
		)
		m.pilar_conico(
			Vector3(sx * (w - 0.02), h, z_vr - 0.20), Vector3(sx * (w - 0.02), h, z_vr - 0.04),
			Vector3(sx * (w - 0.16), h, z_vr - 0.20), Vector3(sx * (w - 0.16), h, z_vr - 0.04),
			Vector3(sx * (w - 0.04), yr - 0.34, z_vr - 0.22), Vector3(sx * (w - 0.04), yr - 0.34, z_vr - 0.06),
			Vector3(sx * (w - 0.17), yr - 0.34, z_vr - 0.22), Vector3(sx * (w - 0.17), yr - 0.34, z_vr - 0.06),
			sx, sup
		)


static func _banda_ventanas_bus(m: M, z0: float, z1: float, w: float, y0: float, y1: float, lod: int) -> void:
	m.quad_vidrio(Vector3(-w + 0.14, y0, z0), Vector3(w - 0.14, y0, z0), Vector3(w - 0.14, y1, z0 + 0.08), Vector3(-w + 0.14, y1, z0 + 0.08), C.VIDRIO, Vector3.FORWARD)
	m.quad_vidrio(Vector3(w - 0.14, y0, z1), Vector3(-w + 0.14, y0, z1), Vector3(-w + 0.14, y1, z1 - 0.04), Vector3(w - 0.14, y1, z1 - 0.04), C.VIDRIO, Vector3.BACK)
	for lado: int in [-1, 1]:
		var s := float(lado)
		m.quad_vidrio(Vector3(s * w, y0, z0 + 0.08), Vector3(s * (w - 0.02), y1, z0 + 0.12), Vector3(s * (w - 0.02), y1, z1 - 0.08), Vector3(s * w, y0, z1 - 0.08), C.VIDRIO, Vector3(s, 0.0, 0.0))
	var _u := lod


static func _camion(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var l: float = p.l
	var w: float = p.w
	var h: float = p.y_cintura
	var yr: float = p.y_techo
	var cab_tipo: String = str(def.cabina)
	var largo_cab := 2.05 if cab_tipo == "frontal" else (1.85 if cab_tipo == "compacta" else 2.65)
	var frente := -l + 0.18
	var atras := frente + largo_cab
	var color_bajo := C.pintar(def.color_base.darkened(0.18), 0.74)
	var color_alto := C.pintar(def.color_base, 0.84)
	var z_win := frente + (0.58 if cab_tipo == "convencional" else 0.02)

	# Cabina esculpida con escalón de acceso
	m.loft_anillos(M.anillo_xz(w * 0.94, 0.34, -l + 0.04, atras + 0.02, 0.16), M.anillo_xz(w, h * 0.70, -l, atras + 0.04, 0.18), color_bajo, false)
	m.loft_anillos(M.anillo_xz(w, h * 0.70, -l, atras + 0.04, 0.18), M.anillo_xz(w * 0.97, h, -l + 0.06, atras + 0.02, 0.18), color_alto)
	# Cristales de cabina con pilares A y traseros sólidos
	var y_top_v := yr - 0.09
	m.loft_anillos(M.anillo_xz(w * 0.96, y_top_v - 0.02, z_win + 0.18, atras - 0.02, 0.12), M.anillo_xz(w * 0.87, yr, z_win + 0.28, atras - 0.08, 0.14), color_alto)
	m.quad_vidrio(Vector3(-w * 0.84, h, z_win), Vector3(w * 0.84, h, z_win), Vector3(w * 0.78, y_top_v, z_win + 0.20), Vector3(-w * 0.78, y_top_v, z_win + 0.20), C.VIDRIO, Vector3(0.0, 0.32, -0.94))
	for sx: float in [-1.0, 1.0]:
		m.quad_vidrio(Vector3(sx * w * 0.94, h, z_win + 0.08), Vector3(sx * w * 0.88, y_top_v, z_win + 0.24), Vector3(sx * w * 0.88, y_top_v, atras - 0.16), Vector3(sx * w * 0.94, h, atras - 0.14), C.VIDRIO, Vector3(sx, 0.0, 0.0))
		# Pilar A y esquina trasera sólida de cabina
		m.pilar_conico(
			Vector3(sx * (w - 0.02), h, z_win), Vector3(sx * (w - 0.02), h, z_win + 0.13),
			Vector3(sx * (w - 0.15), h, z_win), Vector3(sx * (w - 0.15), h, z_win + 0.13),
			Vector3(sx * (w - 0.06), y_top_v + 0.01, z_win + 0.18), Vector3(sx * (w - 0.06), y_top_v + 0.01, z_win + 0.29),
			Vector3(sx * (w - 0.17), y_top_v + 0.01, z_win + 0.18), Vector3(sx * (w - 0.17), y_top_v + 0.01, z_win + 0.29),
			sx, color_alto
		)
		m.caja(Vector3(sx * (w - 0.09), (h + y_top_v) * 0.5, atras - 0.09), Vector3(0.18, y_top_v - h + 0.02, 0.18), color_alto)
		m.caja(Vector3(sx * (w + 0.01), 0.56, -l + 0.82), Vector3(0.05, 0.12, 0.42), C.ALUMINIO)
		C.retrovisor(m, sx * (w - 0.02), h + 0.16, z_win + 0.16, int(sx), C.PLASTICO, true)
	# Pared trasera de cabina
	m.caja(Vector3(0.0, (h + y_top_v) * 0.5, atras - 0.05), Vector3(w * 1.88, y_top_v - h, 0.10), color_alto)
	# Interior cabina en LOD0
	if lod == 0:
		m.caja(Vector3(0.0, h - 0.04, z_win + 0.32), Vector3(w * 1.56, 0.28, 0.38), C.INTERIOR_TABLERO)
		for sx: float in [-0.45, 0.45]:
			m.caja(Vector3(sx * w, h + 0.12, z_win + 0.85), Vector3(0.46, 0.58, 0.16), C.INTERIOR_ASIENTO)

	# Ejes (ruedas traseras dobles)
	_ejes_v2(m, p, v, int(def.ejes), true, lod)
	C.parrilla(m, "industrial", w, h * 0.56, -l, color_alto, lod)
	C.opticas_delanteras(m, def.optica, w, h * 0.62, -l, lod)
	C.opticas_traseras(m, "rect", w, 0.78, l, lod)
	m.caja(Vector3(0.0, 0.42, -l - 0.04), Vector3(w * 1.92, 0.22, 0.14), C.PLASTICO)
	if lod <= 1:
		C.matricula(m, Vector3(0.0, 0.38, -l - 0.115), 0.42, 0.12, -1.0)
		C.matricula(m, Vector3(0.0, 0.46, l + 0.06), 0.44, 0.13, 1.0)
	if "baliza_rb" in v.accesorios:
		C.baliza(m, yr, (z_win + atras) * 0.5, w * 0.85, "baliza_rb")
	elif "baliza_ambar" in v.accesorios:
		C.baliza(m, yr, (z_win + atras) * 0.5, w * 0.85, "baliza_ambar")
	if def.id in [5, 12, 32, 34, 37, 49]:
		m.cilindro(Vector3(w * 0.94, 1.05, atras + 0.08), Vector3(w * 0.94, yr + 0.30, atras + 0.08), 0.050, 0.050, C.CROMO, 6)
		m.caja(Vector3(w * 0.88, yr - 0.45, atras + 0.08), Vector3(0.14, 0.06, 0.06), C.JUNTA)
	Cargas.construir(m, def, v, p, atras + 0.16, color_alto, color_bajo, lod)


# ─────────── Furgoneta, Ambulancia, Escolar y Clásicos Icónicos ───────────

static func _van(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var l: float = p.l
	var w: float = p.w
	var h: float = p.y_cintura
	var yr: float = p.y_techo
	var color_bajo := C.pintar(def.color_base.darkened(0.14), 0.74)
	var color_alto := C.pintar(def.color_base, 0.84)
	var z_sep: float = float(p.z_cab_r)
	m.loft_anillos(M.anillo_xz(w * 0.95, p.y_suelo, -l + 0.06, l - 0.04, 0.16), M.anillo_xz(w, h, -l, l, 0.18), color_bajo, false)
	m.loft_anillos(M.anillo_xz(w, h, z_sep, l, 0.14), M.anillo_xz(w * 0.92, yr, z_sep + 0.08, l - 0.08, 0.14), color_alto)
	# Cabina delantera acristalada + interior
	m.quad_vidrio(Vector3(-w * 0.88, h, p.z_cab_f), Vector3(w * 0.88, h, p.z_cab_f), Vector3(w * 0.84, yr - 0.08, p.z_rf_f), Vector3(-w * 0.84, yr - 0.08, p.z_rf_f), C.VIDRIO, Vector3(0.0, 0.45, -0.89))
	for sx: float in [-1.0, 1.0]:
		m.quad_vidrio(Vector3(sx * w * 0.96, h, p.z_cab_f + 0.08), Vector3(sx * w * 0.90, yr - 0.08, p.z_rf_f + 0.04), Vector3(sx * w * 0.90, yr - 0.08, z_sep), Vector3(sx * w * 0.96, h, z_sep), C.VIDRIO, Vector3(sx, 0.0, 0.0))
	m.loft_anillos(M.anillo_xz(w * 0.92, yr - 0.08, p.z_rf_f, z_sep + 0.12, 0.12), M.anillo_xz(w * 0.88, yr, p.z_rf_f + 0.04, z_sep + 0.12, 0.12), color_alto)
	m.caja(Vector3(0.0, (h + yr) * 0.5, l + 0.015), Vector3(0.04, yr - h - 0.10, 0.025), C.CROMO)
	Interior.construir(m, p, lod)
	_ejes_v2(m, p, v, 2, false, lod)
	C.parrilla(m, "industrial", w, p.anclajes.y_parrilla, -l, color_alto, lod)
	C.opticas_delanteras(m, "rect", w, p.anclajes.y_faro_del, -l, lod)
	C.opticas_traseras(m, "apilada", w, p.anclajes.y_faro_tras, l, lod)
	_parachoques_esculpido(m, p, lod, color_alto)
	C.detalles_laterales(m, p, color_bajo, 2, false, lod)


static func _escarabajo(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var l: float = p.l
	var w: float = p.w
	var h: float = p.y_cintura
	var yr: float = p.y_techo
	var color_bajo := C.pintar(def.color_base.darkened(0.16), 0.74)
	var color_alto := C.pintar(def.color_base, 0.84)
	m.loft_anillos(M.anillo_xz(w * 0.74, 0.24, -l + 0.14, l - 0.14, 0.28), M.anillo_xz(w * 0.80, h * 0.74, -l + 0.06, l - 0.06, 0.34), color_bajo, false)
	m.loft_anillos(M.anillo_xz(w * 0.80, h * 0.74, -l + 0.06, l - 0.06, 0.34), M.anillo_xz(w * 0.74, h, -l + 0.22, l - 0.20, 0.34), color_alto)
	for lado: int in [-1, 1]:
		var s := float(lado)
		for zf: float in [p.z_del, p.z_tras]:
			m.cilindro(Vector3(s * w * 0.70, 0.42, zf), Vector3(s * w * 0.96, 0.42, zf), p.radio + 0.14, p.radio + 0.08, color_alto, 10)
		m.caja(Vector3(s * w * 0.84, 0.26, 0.0), Vector3(0.18, 0.06, p.batalla * 0.62), C.PLASTICO)
	# Cúpula curva
	var c0 := M.anillo_xz(w * 0.73, h, -0.92, 1.24, 0.28)
	var c1 := M.anillo_xz(w * 0.66, yr - 0.15, -0.52, 0.88, 0.30)
	var c2 := M.anillo_xz(w * 0.56, yr, -0.18, 0.52, 0.28)
	for i in 8:
		var j := (i + 1) % 8
		if i % 2 == 0:
			m.quad_vidrio(c0[i], c0[j], c1[j], c1[i], C.VIDRIO, ((c0[i] + c0[j]) * 0.5 - Vector3(0, h, 0.16)).normalized())
		else:
			m.quad(c0[i], c0[j], c1[j], c1[i], color_alto)
	m.loft_anillos(c1, c2, color_alto)
	Interior.construir(m, p, lod)
	_ejes_v2(m, p, v, 2, false, lod)
	C.opticas_delanteras(m, "redonda", w * 0.90, h * 0.80, -l * 0.86, lod)
	C.opticas_traseras(m, "redonda", w * 0.90, h * 0.76, l * 0.86, lod)
	_parachoques_esculpido(m, p, lod, color_alto)
	for sx: int in [-1, 1]:
		C.retrovisor(m, float(sx) * w * 0.78, h + 0.10, -0.68, sx, C.CROMO, false)


static func _kombi(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var l: float = p.l
	var w: float = p.w
	var h: float = p.y_cintura
	var yr: float = p.y_techo
	var color_bajo := C.pintar(def.color_base.darkened(0.16), 0.74)
	var color_alto := C.pintar(def.color_base, 0.84)
	m.loft_anillos(M.anillo_xz(w * 0.94, 0.28, -l + 0.06, l - 0.06, 0.22), M.anillo_xz(w, h * 0.64, -l, l, 0.24), color_bajo, false)
	m.loft_anillos(M.anillo_xz(w, h * 0.64, -l, l, 0.24), M.anillo_xz(w * 0.99, h, -l + 0.03, l - 0.03, 0.22), color_alto)
	_banda_ventanas_bus(m, -l + 0.06, l - 0.06, w * 0.96, h, yr - 0.18, lod)
	m.loft_anillos(M.anillo_xz(w * 0.94, yr - 0.18, -l + 0.12, l - 0.10, 0.20), M.anillo_xz(w * 0.84, yr, -l + 0.26, l - 0.22, 0.22), C.CREMA)
	m.caja(Vector3(0.0, h * 0.78, -l - 0.01), Vector3(w * 0.88, 0.32, 0.04), C.CREMA)
	for z: float in [-l + 0.20, l - 0.20]:
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * (w - 0.14), (h + yr - 0.18) * 0.5, z), Vector3(0.08, yr - h - 0.16, 0.12), C.CREMA)
	for z: float in [-0.85, 0.15, 1.15]:
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * w * 0.95, (h + yr - 0.18) * 0.5, z), Vector3(0.08, yr - h - 0.16, 0.12), C.CREMA)
	Interior.construir(m, p, lod)
	_ejes_v2(m, p, v, 2, false, lod)
	C.opticas_delanteras(m, "redonda", w, h * 0.66, -l, lod, Vector2(.91, -.12))
	C.opticas_traseras(m, "rect", w, h * 0.66, l, lod)
	_parachoques_esculpido(m, p, lod, color_alto)
	if "barras" in v.accesorios:
		C.barras_techo(m, w, yr, 0.2, 2.2)


static func _ambulancia(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var l: float = p.l
	var w: float = p.w
	var h: float = p.y_cintura
	var yr: float = p.y_techo
	var atras := -l + 2.25
	var z_f_win := -l + 0.92
	var y_cab_top := yr - 0.34
	m.loft_anillos(M.anillo_xz(w * 0.94, 0.26, -l + 0.04, atras, 0.18), M.anillo_xz(w, h, -l, atras, 0.18), C.CREMA)
	# Techo, ventanas laterales y pilares A de la cabina conectados a la caja médica
	m.loft_anillos(M.anillo_xz(w * 0.92, y_cab_top, z_f_win + 0.34, atras + 0.06, 0.12), M.anillo_xz(w * 0.86, y_cab_top + 0.16, z_f_win + 0.42, atras + 0.06, 0.12), C.CREMA)
	m.quad_vidrio(Vector3(-w * 0.84, h, z_f_win), Vector3(w * 0.84, h, z_f_win), Vector3(w * 0.78, y_cab_top, z_f_win + 0.34), Vector3(-w * 0.78, y_cab_top, z_f_win + 0.34), C.VIDRIO, Vector3(0, 0.5, -0.86))
	for sx: float in [-1.0, 1.0]:
		m.quad_vidrio(Vector3(sx * w * 0.92, h, z_f_win + 0.06), Vector3(sx * w * 0.86, y_cab_top, z_f_win + 0.36), Vector3(sx * w * 0.86, y_cab_top, atras - 0.02), Vector3(sx * w * 0.92, h, atras - 0.02), C.VIDRIO, Vector3(sx, 0.0, 0.0))
		m.pilar_conico(
			Vector3(sx * w * 0.92, h, z_f_win), Vector3(sx * w * 0.92, h, z_f_win + 0.10),
			Vector3(sx * w * 0.80, h, z_f_win), Vector3(sx * w * 0.80, h, z_f_win + 0.10),
			Vector3(sx * w * 0.88, y_cab_top + 0.01, z_f_win + 0.32), Vector3(sx * w * 0.88, y_cab_top + 0.01, z_f_win + 0.42),
			Vector3(sx * w * 0.76, y_cab_top + 0.01, z_f_win + 0.32), Vector3(sx * w * 0.76, y_cab_top + 0.01, z_f_win + 0.42),
			sx, C.CREMA
		)
	m.loft_anillos(M.anillo_xz(w, 0.96, atras, l, 0.08), M.anillo_xz(w, yr, atras, l, 0.10), C.CREMA)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * (w + 0.015), 1.28, (atras + l) * 0.5), Vector3(0.03, 0.18, l - atras - 0.16), C.ROJO_BALIZA)
		m.caja(Vector3(sx * (w + 0.016), 1.88, (atras + l) * 0.5), Vector3(0.03, 0.54, 0.16), C.ROJO_BALIZA)
		m.caja(Vector3(sx * (w + 0.016), 1.88, (atras + l) * 0.5), Vector3(0.03, 0.16, 0.54), C.ROJO_BALIZA)
		C.retrovisor(m, sx * (w - 0.01), h + 0.12, -l + 0.65, int(sx), C.PLASTICO, false)
	Interior.construir(m, p, lod)
	_ejes_v2(m, p, v, 2, false, lod)
	C.parrilla(m, "industrial", w, h * 0.56, -l, C.CREMA, lod)
	C.opticas_delanteras(m, "rect", w, h * 0.68, -l, lod)
	C.opticas_traseras(m, "apilada", w, 1.15, l, lod)
	_parachoques_esculpido(m, p, lod, C.CREMA)
	C.baliza(m, yr, atras + 0.32, w * 0.9, "baliza_rb")


static func _escolar(m: M, def: Dictionary, v: Dictionary, p: Dictionary, lod: int) -> void:
	var l: float = p.l
	var w: float = p.w
	var h: float = p.y_cintura
	var yr: float = p.y_techo
	var am := C.AMARILLO_TAXI
	var osc := C.pintar(am.darkened(0.16), 0.92)
	m.loft_anillos(M.anillo_xz(w * 0.94, 0.26, -l + 0.04, l - 0.04, 0.16), M.anillo_xz(w, h, -l, l, 0.18), osc, false)
	m.loft_anillos(M.anillo_xz(w, h * 0.68, -l, l, 0.18), M.anillo_xz(w * 0.98, h, -l + 0.06, l - 0.04, 0.18), am)
	_banda_ventanas_bus(m, -l + 0.68, l - 0.08, w * 0.96, h, yr - 0.22, lod)
	m.loft_anillos(M.anillo_xz(w * 0.92, yr - 0.22, -l + 1.00, l - 0.14, 0.14), M.anillo_xz(w * 0.85, yr, -l + 1.12, l - 0.20, 0.16), am)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * (w + 0.01), h * 0.68, 0.25), Vector3(0.03, 0.14, l * 1.4), C.PLASTICO)
		for z: float in [-0.5, 0.6, 1.7]:
			m.caja(Vector3(sx * w * 0.95, (h + yr - 0.22) * 0.5, z), Vector3(0.05, yr - h - 0.22, 0.10), C.PLASTICO)
		C.retrovisor(m, sx * (w - 0.01), h + 0.12, -l + 0.72, int(sx), C.PLASTICO, false)
	Interior.construir(m, p, lod)
	_ejes_v2(m, p, v, 2, false, lod)
	C.parrilla(m, "industrial", w, h * 0.56, -l, am, lod)
	C.opticas_delanteras(m, "rect", w, h * 0.68, -l, lod)
	C.opticas_traseras(m, "apilada", w, 1.08, l, lod)
	_parachoques_esculpido(m, p, lod, am)
	C.baliza(m, yr, -l + 1.45, w * 0.8, "baliza_ambar")
	m.caja(Vector3(0.0, yr + 0.09, -0.15), Vector3(0.72, 0.14, 0.28), C.JUNTA)
	m.caja(Vector3(0.0, yr + 0.11, -0.15), Vector3(0.62, 0.10, 0.22), C.AMBAR)
