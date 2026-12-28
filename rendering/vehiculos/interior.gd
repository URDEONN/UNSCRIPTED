extends RefCounted
## Interior 3D simplificado visible a través de cristales translúcidos en LOD0.
## Volante a la izquierda (norma chilena). Todo bajo la banda alfa plástico (0.92).

const M = preload("res://rendering/vehiculos/malla_vehiculo.gd")
const C = preload("res://rendering/vehiculos/componentes.gd")


static func construir(m: M, p: Dictionary, lod := 0) -> void:
	if lod >= 2:
		return
	var forma: String = str(p.forma)
	var x_in: float = float(p.w) * 0.78
	var y_piso: float = float(p.y_suelo) + 0.16
	var y_c: float = float(p.y_cintura)
	var zf: float = float(p.z_cab_f) + 0.08
	var zr: float = float(p.z_cab_r) - 0.12
	if forma == "escarabajo":
		zf = -0.62
		zr = 0.82
	elif forma == "ambulancia":
		zf = -float(p.l) + 0.65
		zr = -float(p.l) + 2.15

	if lod == 1:
		# Silueta interior mínima económica para LOD1
		m.caja(Vector3(0.0, y_c - 0.08, (zf + zr) * 0.5), Vector3(x_in * 1.65, 0.28, maxf(0.5, zr - zf)), C.INTERIOR_TABLERO)
		return

	if forma in ["bus", "articulado", "dos_pisos"]:
		_interior_bus(m, p)
		return

	# Piso de cabina
	var z_mid := (zf + zr) * 0.5
	var largo_cab := maxf(0.9, zr - zf)
	m.caja(Vector3(0.0, y_piso, z_mid), Vector3(x_in * 1.80, 0.08, largo_cab), C.INTERIOR_TABLERO)

	# Tablero delantero + visera de instrumentos
	var z_tab := zf + 0.22
	var y_tab := y_c - 0.06
	m.caja(Vector3(0.0, y_tab, z_tab), Vector3(x_in * 1.76, 0.26, 0.34), C.INTERIOR_TABLERO)
	m.caja(Vector3(-x_in * 0.44, y_tab + 0.14, z_tab - 0.02), Vector3(0.40, 0.09, 0.22), C.PLASTICO)

	# Volante a la izquierda (-X visto mirando hacia -Z)
	var x_vol := -x_in * 0.44
	var p_vol := Vector3(x_vol, y_tab + 0.14, z_tab + 0.26)
	m.cilindro(Vector3(x_vol, y_tab + 0.04, z_tab + 0.06), p_vol, 0.026, 0.024, C.JUNTA, 6)
	m.disco_z(p_vol, 0.155, 0.026, C.CAUCHO, 1.0, 10)
	m.disco_z(p_vol + Vector3(0.0, 0.0, 0.015), 0.075, 0.018, C.JUNTA, 1.0, 6)

	# Consola central
	m.caja(Vector3(0.0, y_piso + 0.18, z_tab + 0.42), Vector3(0.22, 0.28, 0.72), C.INTERIOR_TABLERO)

	# Asientos delanteros con respaldo inclinado y apoyacabezas
	var z_as_f := minf(z_tab + 0.56, zr - 0.35)
	var y_banq := y_piso + 0.18
	for sx: float in [-1.0, 1.0]:
		var xs := sx * x_in * 0.44
		_asiento(m, Vector3(xs, y_banq, z_as_f), 0.44, 0.52, C.INTERIOR_ASIENTO)

	# Banca trasera en vehículos con segunda fila
	if not forma in ["pickup", "van", "camion_caja", "camion_plat", "contenedor", "cisterna", "tolva", "hormigonera", "refrigerado", "forestal", "basura", "grua", "portavehiculos", "bomberos", "electrico", "barredora", "ambulancia"]:
		var z_as_r := z_as_f + 0.72
		if z_as_r < zr - 0.12:
			m.caja(Vector3(0.0, y_banq, z_as_r), Vector3(x_in * 1.56, 0.14, 0.42), C.INTERIOR_ASIENTO)
			m.caja_rot(Vector3(0.0, y_banq + 0.28, z_as_r + 0.18), Vector3(x_in * 1.52, 0.48, 0.13), Vector3(-0.18, 0.0, 0.0), C.INTERIOR_ASIENTO)
			for hx: float in [-x_in * 0.46, x_in * 0.46]:
				m.caja(Vector3(hx, y_banq + 0.58, z_as_r + 0.21), Vector3(0.22, 0.14, 0.10), C.INTERIOR)


static func _asiento(m: M, pos: Vector3, ancho: float, alto_resp: float, color: Color) -> void:
	m.caja(pos, Vector3(ancho, 0.12, 0.44), color)
	m.caja_rot(pos + Vector3(0.0, alto_resp * 0.5 + 0.02, 0.18), Vector3(ancho * 0.94, alto_resp, 0.12), Vector3(-0.18, 0.0, 0.0), color)
	m.caja(pos + Vector3(0.0, alto_resp + 0.13, 0.22), Vector3(ancho * 0.50, 0.15, 0.09), C.INTERIOR)


static func _interior_bus(m: M, p: Dictionary) -> void:
	var w: float = float(p.w)
	var l: float = float(p.l)
	var h: float = float(p.y_cintura)
	var y_piso := h + 0.02
	# Piso opaco elevado sobre los pasos de rueda para que las ruedas nunca se vean dentro
	m.caja(Vector3(0.0, y_piso - 0.08, 0.0), Vector3(w * 1.88, 0.14, l * 1.88), C.INTERIOR_TABLERO)
	# Tablero y asiento de chofer al frente (-Z)
	m.caja(Vector3(0.0, h + 0.12, -l + 0.48), Vector3(w * 1.78, 0.30, 0.42), C.INTERIOR_TABLERO)
	m.disco_z(Vector3(-w * 0.52, h + 0.36, -l + 0.72), 0.18, 0.03, C.CAUCHO, 1.0, 8)
	_asiento(m, Vector3(-w * 0.52, y_piso + 0.10, -l + 1.05), 0.48, 0.54, C.INTERIOR_ASIENTO)
	# Filas simplificadas de asientos de pasajeros
	var z_ini := -l + 2.25
	var z_fin := l - 1.05
	var paso := 0.98
	var z := z_ini
	while z < z_fin:
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * w * 0.52, y_piso + 0.18, z), Vector3(w * 0.58, 0.12, 0.42), C.INTERIOR_ASIENTO)
			m.caja(Vector3(sx * w * 0.52, y_piso + 0.48, z + 0.16), Vector3(w * 0.56, 0.50, 0.10), Color(0.20, 0.30, 0.42, 0.92))
		z += paso
	# Pasamanos central vertical
	for zp: float in [z_ini + 0.8, (z_ini + z_fin) * 0.5, z_fin - 0.8]:
		m.cilindro(Vector3(0.0, y_piso + 0.1, zp), Vector3(0.0, float(p.y_techo) - 0.28, zp), 0.025, 0.025, C.AMARILLO_TAXI, 5)
