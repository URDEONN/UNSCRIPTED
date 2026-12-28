extends RefCounted
## Generador modular V2 de superestructuras y cargas para camiones y servicios.
## Usa MallaVehiculo (una superficie opaca, normales salientes verificadas y LOD0/1/2).

const M = preload("res://rendering/vehiculos/malla_vehiculo.gd")
const C = preload("res://rendering/vehiculos/componentes.gd")


static func construir(m: M, def: Dictionary, v: Dictionary, p: Dictionary, a: float, color_alto: Color, color_bajo: Color, lod := 0) -> void:
	var forma: String = str(def.forma)
	var l: float = float(p.l)
	var w: float = float(p.w)
	var h: float = float(p.y_cintura)
	var techo: float = float(p.y_techo)
	var var_c: int = int(v.get("variante_carga", 0))
	match forma:
		"camion_caja":
			_caja_cerrada(m, a, l, w, 3.36, Color(0.84, 0.85, 0.84, 0.92), false, lod)
		"refrigerado":
			_caja_cerrada(m, a, l, w, 3.18, Color(0.92, 0.93, 0.91, 0.92), true, lod)
		"camion_plat":
			_plataforma(m, a, l, w, var_c, lod)
		"contenedor":
			var cols := [Color(0.18, 0.35, 0.48, 0.92), Color(0.55, 0.22, 0.18, 0.92), Color(0.24, 0.38, 0.28, 0.92), Color(0.72, 0.48, 0.21, 0.92)]
			_contenedor(m, a, l, w, 3.55, cols[var_c % cols.size()], lod)
		"cisterna":
			_cisterna(m, a, l, w, var_c, lod)
		"tolva":
			_tolva(m, a, l, w, 2.86, color_alto, var_c, lod)
		"hormigonera":
			_hormigonera(m, a, l, w, color_alto, lod)
		"forestal":
			_forestal(m, a, l, w, var_c, lod)
		"basura":
			_basura(m, a, l, w, 3.06, color_alto, lod)
		"grua":
			_grua(m, a, l, w, color_alto, lod)
		"portavehiculos":
			_portavehiculos(m, a, l, w, color_bajo, lod)
		"bomberos":
			_bomberos(m, a, l, w, 3.06, color_alto, lod)
		"electrico":
			_electrico(m, a, l, w, color_alto, lod)
		"barredora":
			_barredora(m, a, l, w, color_alto, lod)
		"seguridad":
			_seguridad_box(m, a, l, w, h, techo, color_alto, lod)
		_:
			_caja_cerrada(m, a, l, w, techo, color_alto, false, lod)


static func _chasis(m: M, a: float, l: float, w: float, lod := 0) -> void:
	var largo_ch := maxf(0.5, l - a)
	var zc := (a + l) * 0.5
	# Largueros gemelos de chasis (acero oscuro)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * w * 0.36, 0.70, zc), Vector3(0.16, 0.28, largo_ch + 0.1), C.PLASTICO)
	m.caja(Vector3(0.0, 0.66, zc), Vector3(w * 1.15, 0.18, largo_ch), C.ARCO)
	if lod <= 1:
		# Estanques de combustible / baterías laterales y barra antiempotramiento lateral
		for lado: int in [-1, 1]:
			var sx := float(lado)
			m.caja(Vector3(sx * w * 0.74, 0.62, minf(a + 1.0, l - 1.2)), Vector3(0.38, 0.34, 1.05), C.ALUMINIO)
			if lod == 0:
				m.caja(Vector3(sx * w * 0.88, 0.56, zc), Vector3(0.05, 0.06, largo_ch * 0.42), C.MOLDURA)
				m.caja(Vector3(sx * w * 0.88, 0.42, zc), Vector3(0.05, 0.06, largo_ch * 0.42), C.MOLDURA)
	# Barra antiempotramiento trasera
	m.caja(Vector3(0.0, 0.44, l - 0.06), Vector3(w * 1.76, 0.12, 0.10), C.JUNTA)
	m.caja(Vector3(-w * 0.70, 0.44, l - 0.005), Vector3(0.28, 0.08, 0.02), C.REFLECTOR)
	m.caja(Vector3(w * 0.70, 0.44, l - 0.005), Vector3(0.28, 0.08, 0.02), C.REFLECTOR)


static func _caja_cerrada(m: M, a: float, l: float, w: float, sup: float, col: Color, frigo: bool, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	var zc := (a + l) * 0.5
	var lg := maxf(0.8, l - a)
	var col_osc := C.pintar(col.darkened(0.09), 0.92)
	# Caja principal con techo ligeramente biselado
	var alto_c := sup - 1.02
	m.caja(Vector3(0.0, 1.02 + alto_c * 0.5, zc), Vector3(w * 2.0, alto_c - 0.08, lg), col_osc)
	m.loft_anillos(
		M.anillo_xz(w, sup - 0.08, a, l, 0.08),
		M.anillo_xz(w - 0.08, sup, a + 0.06, l - 0.06, 0.08),
		col, true, col
	)
	if lod <= 1:
		# Marco perimetral metálico de aluminio
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * (w + 0.01), sup - 0.10, zc), Vector3(0.04, 0.08, lg + 0.02), C.ALUMINIO)
			m.caja(Vector3(sx * (w + 0.01), 1.06, zc), Vector3(0.04, 0.09, lg + 0.02), C.ALUMINIO)
		# Puertas traseras con junta central y barras de cierre cromadas
		m.caja(Vector3(0.0, 1.02 + alto_c * 0.5, l + 0.012), Vector3(0.035, alto_c - 0.14, 0.025), C.JUNTA)
		for sx: float in [-0.26, 0.26]:
			m.cilindro(Vector3(sx, 1.14, l + 0.032), Vector3(sx, sup - 0.18, l + 0.032), 0.020, 0.020, C.CROMO, 6)
		# Luces de gálibo superiores
		for sx: float in [-w + 0.16, w - 0.16]:
			m.caja(Vector3(sx, sup - 0.08, l + 0.01), Vector3(0.11, 0.05, 0.03), C.FRENO)
			m.caja(Vector3(sx, sup - 0.08, a - 0.01), Vector3(0.11, 0.05, 0.03), C.AMBAR)
		if lod == 0:
			# Costillas laterales y de techo + topes de goma traseros
			for i in 5:
				var zr := lerpf(a + 0.65, l - 0.65, float(i) / 4.0)
				for sx: float in [-1.0, 1.0]:
					m.caja(Vector3(sx * (w + 0.008), 1.02 + alto_c * 0.48, zr), Vector3(0.018, alto_c - 0.24, 0.05), col_osc.darkened(0.08))
			for sx: float in [-0.72, 0.72]:
				m.caja(Vector3(sx, 0.98, l + 0.04), Vector3(0.12, 0.16, 0.08), C.CAUCHO)
			# Cinta reflectante roja/blanca lateral
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * (w + 0.014), 1.18, zc), Vector3(0.018, 0.06, lg - 0.25), C.NARANJA_REF)
	if frigo:
		m.caja(Vector3(0.0, sup - 0.42, a - 0.20), Vector3(w * 0.86, 0.66, 0.38), Color(0.86, 0.87, 0.84, 0.92))
		m.caja(Vector3(0.0, sup - 0.42, a - 0.40), Vector3(w * 0.56, 0.44, 0.04), C.PLASTICO)


static func _plataforma(m: M, a: float, l: float, w: float, var_c: int, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	var zc := (a + l) * 0.5
	var lg := maxf(0.8, l - a)
	m.caja(Vector3(0.0, 1.04, zc), Vector3(w * 2.02, 0.18, lg), C.MADERA)
	m.caja(Vector3(0.0, 1.90, a + 0.07), Vector3(w * 1.98, 1.54, 0.10), C.JUNTA)
	if lod <= 1:
		for i in [-2, -1, 0, 1, 2]:
			m.caja(Vector3(i * 0.42, 1.90, a + 0.12), Vector3(0.05, 1.48, 0.04), C.CROMO)
	for lado: int in [-1, 1]:
		m.caja(Vector3(lado * (w - 0.04), 1.42, zc), Vector3(0.08, 0.60, lg), C.pintar(C.MADERA.darkened(0.16), 0.92))
		for i in 4:
			var zs := lerpf(a + 0.55, l - 0.55, float(i) / 3.0)
			m.caja(Vector3(lado * (w - 0.03), 1.42, zs), Vector3(0.10, 0.66, 0.10), C.JUNTA)
	m.caja(Vector3(0.0, 1.42, l - 0.05), Vector3(w * 1.98, 0.60, 0.10), C.pintar(C.MADERA.darkened(0.16), 0.92))
	if var_c % 2 == 0:
		m.caja(Vector3(-0.38, 1.48, (a + l) * 0.46), Vector3(0.96, 0.72, lg * 0.56), C.LONA)
		m.caja(Vector3(0.42, 1.38, (a + l) * 0.52), Vector3(0.78, 0.54, lg * 0.74), C.CAJA_MADERA)
	else:
		m.caja(Vector3(0.0, 1.52, zc), Vector3(w * 1.65, 0.78, lg * 0.78), C.pintar(C.LONA.darkened(0.08), 0.92))
	for frac: float in [0.25, 0.52, 0.78]:
		m.caja(Vector3(0.0, 1.56, lerpf(a, l, frac)), Vector3(w * 1.96, 0.05, 0.09), C.CAUCHO)


static func _contenedor(m: M, a: float, l: float, w: float, sup: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	var zc := (a + l) * 0.5
	var lg := maxf(0.8, l - a)
	m.caja(Vector3(0.0, (1.02 + sup) * 0.5, zc), Vector3(w * 2.0, sup - 1.02, lg), col)
	if lod <= 1:
		var pasos := 9 if lod == 0 else 5
		for i in pasos:
			var z := lerpf(a + 0.55, l - 0.55, float(i) / maxf(1.0, pasos - 1.0))
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * (w + 0.020), (1.02 + sup) * 0.5, z), Vector3(0.04, sup - 1.22, 0.14), C.pintar(col.darkened(0.16), 0.92))
		for sx: float in [-0.34, 0.34]:
			m.cilindro(Vector3(sx, 1.12, l + 0.03), Vector3(sx, sup - 0.12, l + 0.03), 0.024, 0.024, C.CROMO, 6)


static func _cisterna(m: M, a: float, l: float, w: float, var_c: int, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	var cols := [Color(0.86, 0.87, 0.85, 0.58), Color(0.80, 0.82, 0.84, 0.58), Color(0.84, 0.78, 0.62, 0.92), Color(0.52, 0.58, 0.62, 0.92)]
	var col: Color = cols[var_c % cols.size()]
	var r := w * 0.86
	var cy := 1.05 + r * 0.92
	var segs := 14 if lod == 0 else (10 if lod == 1 else 8)
	m.cilindro(Vector3(0.0, cy, a + 0.25), Vector3(0.0, cy, l - 0.25), r, r, col, segs)
	m.cilindro(Vector3(0.0, cy, a + 0.25), Vector3(0.0, cy, a + 0.08), r, r * 0.66, col.darkened(0.10), segs)
	m.cilindro(Vector3(0.0, cy, l - 0.25), Vector3(0.0, cy, l - 0.08), r, r * 0.66, col.darkened(0.10), segs)
	for zf: float in [0.25, 0.75]:
		var zr := lerpf(a + 0.35, l - 0.35, zf)
		m.cilindro(Vector3(0.0, cy, zr - 0.08), Vector3(0.0, cy, zr + 0.08), r + 0.025, r + 0.025, C.NARANJA_REF, segs)
	m.caja(Vector3(0.0, cy + r + 0.04, (a + l) * 0.5), Vector3(0.62, 0.06, l - a - 1.1), C.JUNTA)
	if lod <= 1:
		for zf: float in [0.30, 0.52, 0.74]:
			var ze := lerpf(a + 0.4, l - 0.4, zf)
			m.cilindro(Vector3(0.0, cy + r + 0.05, ze), Vector3(0.0, cy + r + 0.16, ze), 0.22, 0.20, C.CROMO, 8)
		for sx: float in [-0.22, 0.22]:
			m.caja(Vector3(sx, 1.95, l - 0.01), Vector3(0.04, 1.90, 0.05), C.CROMO)


static func _tolva(m: M, a: float, l: float, w: float, sup: float, col: Color, var_c: int, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	var c_tol := C.pintar(col.darkened(0.14), 0.84)
	m.loft_anillos(M.anillo_xz(w, 1.02, a, l, 0.06), M.anillo_xz(w + 0.02, sup - 0.05, a + 0.12, l, 0.06), c_tol, false)
	if lod <= 1:
		for i in 5:
			var z := lerpf(a + 0.6, l - 0.5, float(i) / 4.0)
			for sx: float in [-1.0, 1.0]:
				m.caja(Vector3(sx * (w + 0.03), 1.88, z), Vector3(0.07, 1.45, 0.12), C.pintar(col.darkened(0.24), 0.84))
	m.caja(Vector3(0.0, sup + 0.06, a - 0.22), Vector3(w * 1.92, 0.14, 0.85), C.pintar(col.darkened(0.18), 0.84))
	var cols_ar := [Color(0.50, 0.48, 0.44, 0.92), Color(0.55, 0.46, 0.34, 0.92), Color(0.40, 0.42, 0.44, 0.92), Color(0.60, 0.53, 0.41, 0.92)]
	m.loft_anillos(M.anillo_xz(w * 0.90, sup - 0.32, a + 0.3, l - 0.25, 0.12), M.anillo_xz(w * 0.58, sup + 0.20, a + 0.9, l - 0.7, 0.18), cols_ar[var_c % cols_ar.size()])


static func _hormigonera(m: M, a: float, l: float, w: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	m.caja(Vector3(0.0, 1.65, a + 0.55), Vector3(w * 1.12, 1.25, 0.65), C.JUNTA)
	m.caja(Vector3(0.0, 1.50, l - 0.75), Vector3(w * 1.32, 1.05, 0.62), C.JUNTA)
	var segs := 12 if lod == 0 else 8
	var p0 := Vector3(0.0, 1.72, a + 0.65)
	var p1 := Vector3(0.0, 2.28, (a + l) * 0.48)
	var p2 := Vector3(0.0, 2.78, l - 1.05)
	var p3 := Vector3(0.0, 2.95, l - 0.45)
	m.cilindro(p0, p1, 0.58, w * 0.94, C.CREMA, segs)
	m.cilindro(p1, p2, w * 0.94, w * 0.78, col, segs)
	m.cilindro(p2, p3, w * 0.78, 0.42, C.CREMA, segs)
	m.caja(Vector3(0.0, 2.60, l - 0.12), Vector3(0.62, 0.42, 0.52), C.JUNTA)
	m.caja(Vector3(0.0, 1.42, l - 0.05), Vector3(0.42, 0.18, 0.88), C.ALUMINIO)
	m.cilindro(Vector3(0.0, 2.25, a + 0.25), Vector3(0.0, 2.85, a + 0.25), 0.28, 0.28, C.ALUMINIO, 8)


static func _forestal(m: M, a: float, l: float, w: float, var_c: int, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	m.caja(Vector3(0.0, 2.05, a + 0.08), Vector3(w * 2.02, 1.95, 0.14), C.JUNTA)
	var col_at := Color(0.76, 0.58, 0.20, 0.92) if var_c % 2 == 0 else C.JUNTA
	for i in 4:
		var z := lerpf(a + 0.9, l - 0.7, float(i) / 3.0)
		m.caja(Vector3(0.0, 1.02, z), Vector3(w * 2.04, 0.18, 0.18), C.JUNTA)
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * (w - 0.04), 2.15, z), Vector3(0.12, 2.20, 0.14), col_at)
	var col_t := Color(0.49, 0.34, 0.22, 0.92)
	var col_c := Color(0.72, 0.59, 0.41, 0.92)
	var segs := 8 if lod == 0 else 6
	for fila: Array in [[0.0, 0.25, 5], [0.38, 0.23, 4], [0.74, 0.21, 3]]:
		var dy: float = fila[0]
		var r: float = fila[1]
		var n: int = fila[2]
		for k in n:
			var x := (k - (n - 1) * 0.5) * (r * 2.02)
			var y := 1.38 + dy
			var largo_z := (l - a - 0.45) - float((k + int(dy * 5.0)) % 2) * 0.35
			var z0 := a + 0.28
			var z1 := z0 + largo_z
			m.cilindro(Vector3(x, y, z0), Vector3(x, y, z1), r, r * 0.94, col_t, segs)
			m.disco_z(Vector3(x, y, z1 + 0.01), r * 0.90, 0.02, col_c, 1.0, segs)


static func _basura(m: M, a: float, l: float, w: float, sup: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	m.loft_anillos(M.anillo_xz(w, 1.02, a, l - 1.35, 0.08), M.anillo_xz(w * 0.98, sup, a + 0.05, l - 1.35, 0.10), col)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * (w + 0.01), 1.42, (a + l - 1.35) * 0.5), Vector3(0.03, 0.18, l - a - 1.6), C.NARANJA_REF)
		m.caja(Vector3(sx * (w + 0.01), 2.15, (a + l - 1.35) * 0.5), Vector3(0.03, 0.14, l - a - 1.6), C.CREMA)
	m.loft_anillos(M.anillo_xz(w * 0.96, 0.92, l - 1.35, l, 0.08), M.anillo_xz(w * 0.94, sup - 0.25, l - 1.35, l - 0.38, 0.10), C.pintar(col.darkened(0.16), 0.84))
	m.caja(Vector3(0.0, 1.25, l - 0.05), Vector3(w * 1.76, 0.62, 0.18), C.JUNTA)
	m.caja(Vector3(0.0, sup + 0.08, l - 1.55), Vector3(w * 1.2, 0.12, 0.22), C.AMBAR)


static func _grua(m: M, a: float, l: float, w: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	m.caja(Vector3(0.0, 1.02, (a + l) * 0.5), Vector3(w * 2.0, 0.18, l - a), C.JUNTA)
	m.caja(Vector3(0.0, 1.16, (a + l) * 0.5), Vector3(w * 1.75, 0.06, l - a - 0.25), C.pintar(col.darkened(0.22), 0.84))
	for sx: int in [-1, 1]:
		m.caja(Vector3(sx * (w - 0.10), 1.75, a + 0.12), Vector3(0.12, 1.35, 0.12), col)
	m.caja(Vector3(0.0, 2.38, a + 0.12), Vector3(w * 1.92, 0.14, 0.14), col)
	C.baliza(m, 2.45, a + 0.12, w * 0.9, "baliza_ambar")
	m.cilindro(Vector3(0.0, 1.28, a + 0.65), Vector3(0.0, 2.05, l - 0.45), 0.12, 0.09, col, 6)
	m.caja(Vector3(0.0, 0.90, l + 0.12), Vector3(w * 1.32, 0.14, 0.55), C.JUNTA)


static func _portavehiculos(m: M, a: float, l: float, w: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	var zc := (a + l) * 0.5
	var lg := maxf(1.0, l - a)
	m.caja(Vector3(0.0, 1.00, zc), Vector3(w * 2.0, 0.14, lg), col)
	m.caja(Vector3(0.0, 2.58, zc), Vector3(w * 2.0, 0.12, lg - 0.15), col)
	for i in 4:
		var z := lerpf(a + 0.35, l - 0.35, float(i) / 3.0)
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * (w - 0.06), 1.79, z), Vector3(0.10, 1.56, 0.12), C.pintar(col.lightened(0.08), 0.84))
	m.caja_ab(Vector3(0.0, 2.58, l - 0.95), Vector3(0.0, 1.28, l), w * 1.84, 0.09, col, Vector3.UP)
	var autos := [[Vector3(0.0, 1.08, (a + l) * 0.42), Color(0.62, 0.21, 0.19, 0.92)], [Vector3(0.0, 2.65, a + 2.25), Color(0.86, 0.85, 0.80, 0.92)], [Vector3(0.0, 2.65, l - 2.35), Color(0.26, 0.38, 0.49, 0.92)]]
	for d: Array in autos:
		var pos: Vector3 = d[0]
		var tc: Color = d[1]
		m.caja(pos + Vector3(0.0, 0.34, 0.0), Vector3(w * 1.46, 0.62, 3.45), tc)
		m.caja(pos + Vector3(0.0, 0.80, 0.15), Vector3(w * 1.22, 0.46, 1.85), tc.darkened(0.08))
		m.caja(pos + Vector3(0.0, 0.80, -1.0), Vector3(w * 1.18, 0.38, 0.55), C.VIDRIO)


static func _bomberos(m: M, a: float, l: float, w: float, sup: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	m.loft_anillos(M.anillo_xz(w, 1.00, a, l, 0.06), M.anillo_xz(w * 0.98, sup, a, l, 0.08), col)
	for i in 3:
		var z := lerpf(a + 0.95, l - 0.95, float(i) / 2.0)
		for sx: float in [-1.0, 1.0]:
			m.caja(Vector3(sx * (w + 0.01), 1.82, z), Vector3(0.03, 1.28, 1.18), C.ALUMINIO)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * (w + 0.015), 1.16, (a + l) * 0.5), Vector3(0.03, 0.16, l - a - 0.2), C.CREMA)
	for sx: float in [-0.38, 0.38]:
		m.caja(Vector3(sx, sup + 0.12, (a + l) * 0.52), Vector3(0.08, 0.16, l - a + 0.15), C.ALUMINIO)
	if lod <= 1:
		for i in 8:
			m.caja(Vector3(0.0, sup + 0.12, lerpf(a + 0.4, l - 0.2, float(i) / 7.0)), Vector3(0.76, 0.05, 0.06), C.CROMO)
	C.baliza(m, sup, l - 0.45, w * 0.6, "baliza_rb")


static func _electrico(m: M, a: float, l: float, w: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * (w - 0.24), 1.46, (a + l) * 0.5), Vector3(0.48, 0.94, l - a - 0.2), col)
		m.caja(Vector3(sx * (w + 0.01), 1.46, (a + l) * 0.5), Vector3(0.03, 0.12, l - a - 0.3), C.AMBAR)
	m.caja(Vector3(0.0, 1.45, a + 0.85), Vector3(0.95, 1.05, 0.95), C.JUNTA)
	m.cilindro(Vector3(0.0, 1.98, a + 0.85), Vector3(0.0, 2.72, l - 1.35), 0.14, 0.12, Color(0.85, 0.55, 0.18, 0.92), 6)
	m.caja(Vector3(0.0, 2.35, l - 0.52), Vector3(0.96, 0.88, 0.96), C.CREMA)
	m.caja(Vector3(0.0, 2.80, l - 0.52), Vector3(1.02, 0.08, 1.02), C.JUNTA)


static func _barredora(m: M, a: float, l: float, w: float, col: Color, lod: int) -> void:
	_chasis(m, a, l, w, lod)
	m.loft_anillos(M.anillo_xz(w * 0.98, 1.00, a, l, 0.09), M.anillo_xz(w * 0.94, 2.32, a + 0.15, l - 0.12, 0.12), col)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * (w + 0.01), 1.28, (a + l) * 0.5), Vector3(0.03, 0.14, l - a - 0.4), C.CREMA)
		m.cilindro(Vector3(sx * w * 0.68, 0.12, -l + 0.22), Vector3(sx * w * 0.68, 0.26, -l + 0.22), 0.34, 0.34, C.CAUCHO, 8)
		m.cilindro(Vector3(sx * w * 0.68, 0.26, -l + 0.22), Vector3(sx * w * 0.68, 0.30, -l + 0.22), 0.22, 0.22, C.AMBAR, 8)


static func _seguridad_box(m: M, a: float, l: float, w: float, h: float, techo: float, col: Color, lod: int) -> void:
	var zc := (a + l) * 0.5
	var lg := maxf(0.8, l - a)
	m.caja(Vector3(0.0, h - 0.28, zc), Vector3(w * 1.68, 0.08, lg - 0.1), C.JUNTA)
	for sx: float in [-1.0, 1.0]:
		m.caja(Vector3(sx * (w - 0.10), h + 0.04, zc), Vector3(0.14, 0.62, lg), col)
		m.caja(Vector3(sx * (w - 0.01), h + 0.08, zc), Vector3(0.03, 0.14, lg - 0.1), C.TEAL_SEG)
	m.caja(Vector3(0.0, h + 0.04, l - 0.09), Vector3(w * 1.76, 0.60, 0.12), col)
	if lod <= 1:
		m.caja(Vector3(0.0, techo - 0.32, a + 0.26), Vector3(w * 1.78, 0.58, 0.12), C.JUNTA)
