extends RefCounted
## Geometría métrica compartida por la vista previa, las veredas y las consultas viales.

const FRANJA := 0.55
const MATERIALES := ["hormigon", "adoquin", "baldosa", "tierra"]
const LADOS := ["ambos", "izquierda", "derecha", "ninguno"]


static func acera(via: Dictionary, opciones := {}) -> Dictionary:
	var base: Dictionary = via.get("acera_cfg", {})
	var lado: String = str(opciones.get("lado", base.get("lado", "ninguno")))
	var ancho := float(opciones.get("ancho", base.get("ancho", 0.0)))
	var material := str(opciones.get("material", base.get("material", "hormigon")))
	if lado not in LADOS:
		lado = "ninguno"
	if lado == "ninguno" or not is_finite(ancho) or ancho < 0.05:
		lado = "ninguno"
		ancho = 0.0
	return {
		lado = lado, ancho = clampf(ancho, 0.0, 3.0),
		franja_verde = bool(opciones.get("franja_verde", base.get("franja_verde", false))),
		material = material if material in MATERIALES else "hormigon",
	}


static func tiene_lado(cfg: Dictionary, lado: float) -> bool:
	return cfg.lado == "ambos" or cfg.lado == ("derecha" if lado > 0.0 else "izquierda")


static func marco(curva: Curve2D, s: float) -> Array[Vector2]:
	var largo := curva.get_baked_length()
	var centro := curva.sample_baked(s, true)
	var delta := minf(0.18, largo * 0.25)
	var previa := clampf(s - delta, 0.0, largo)
	var siguiente := clampf(s + delta, 0.0, largo)
	if cerrada(curva):
		previa = fposmod(s - delta, largo)
		siguiente = fposmod(s + delta, largo)
	var tangente := curva.sample_baked(previa, true).direction_to(curva.sample_baked(siguiente, true))
	if s <= 0.0001 and not cerrada(curva) and not curva.get_point_out(0).is_zero_approx():
		tangente = curva.get_point_out(0).normalized()
	elif s >= largo - 0.0001 and not cerrada(curva) and not curva.get_point_in(curva.point_count - 1).is_zero_approx():
		tangente = -curva.get_point_in(curva.point_count - 1).normalized()
	return [centro, tangente, Vector2(-tangente.y, tangente.x)]


static func estaciones(curva: Curve2D, extras: Array[float] = [], altura := Callable()) -> Array[float]:
	var largo := curva.get_baked_length()
	if largo < 0.001:
		return []
	var limites: Array[float] = [0.0, largo]
	for s: float in extras:
		if s > 0.005 and s < largo - 0.005:
			limites.append(s)
	var bloques := ceili(largo / 3.0)
	for i in range(1, bloques):
		limites.append(largo * float(i) / bloques)
	limites.sort()
	var salida: Array[float] = [0.0]
	var es_curva := not recta(curva)
	for s: float in limites:
		var a := salida.back() as float
		if s - a > 0.004:
			_subdividir(curva, a, s, altura, es_curva, salida)
	return salida


static func _subdividir(curva: Curve2D, a: float, b: float, altura: Callable, es_curva: bool, salida: Array[float]) -> void:
	if b - a > 0.24 and (es_curva or altura.is_valid()):
		var medio := (a + b) * 0.5
		var p := curva.sample_baked(a, true)
		var q := curva.sample_baked(medio, true)
		var r := curva.sample_baked(b, true)
		# Una inflexi?n puede tener error nulo en el punto medio. Los
		# cuartos detectan la S y el giro restringe el error en el offset.
		var giro := false
		if es_curva:
			var u := curva.sample_baked(lerpf(a, b, 0.25), true)
			var v := curva.sample_baked(lerpf(a, b, 0.75), true)
			giro = absf((u - p).angle_to(v - q)) > 0.075 or absf((q - u).angle_to(r - v)) > 0.075
			giro = giro or u.distance_squared_to(p.lerp(r, 0.25)) > 0.000625
			giro = giro or v.distance_squared_to(p.lerp(r, 0.75)) > 0.000625
		var relieve := altura.is_valid() and absf(float(altura.call(q)) - lerpf(float(altura.call(p)), float(altura.call(r)), 0.5)) > 0.042
		if giro or relieve:
			_subdividir(curva, a, medio, altura, es_curva, salida)
			_subdividir(curva, medio, b, altura, es_curva, salida)
			return
	salida.append(b)


static func seccion(via: Dictionary, s: float, lado: float, altura: Callable, opciones := {}) -> Dictionary:
	var m := marco(via.curva, s)
	var cfg := acera(via, opciones)
	var normal := m[2] * (1.0 if lado >= 0.0 else -1.0)
	var borde := m[0] + normal * float(via.calzada) * 0.5
	var extension := ancho_efectivo(via, cfg, lado)
	var exterior := borde + normal * extension
	return {
		eje = m[0], dir = m[1], normal = normal, borde_calzada = borde,
		borde_vereda = exterior, ancho_vereda = extension, altura_via = float(altura.call(borde)),
	}

static func cerrada(curva: Curve2D) -> bool:
	return curva.point_count > 2 and curva.get_point_position(0).is_equal_approx(curva.get_point_position(curva.point_count - 1))


static func recta(curva: Curve2D) -> bool:
	return curva.point_count == 2 and curva.get_point_out(0).is_zero_approx() and curva.get_point_in(1).is_zero_approx()


static func radios_interiores(curva: Curve2D) -> Vector2:
	var radio := Vector2(INF, INF)
	if recta(curva):
		return radio
	for i in curva.point_count - 1:
		var a := curva.get_point_position(i)
		var d := curva.get_point_position(i + 1)
		var b := a + curva.get_point_out(i)
		var c := d + curva.get_point_in(i + 1)
		var u := b - a
		var v := c - b
		var w := d - c
		var pasos := maxi(16, ceili((u.length() + v.length() + w.length()) / 0.65))
		# Usar la derivada de la B?zier. En la polil?nea horneada la
		# curvatura se concentra en los v?rtices y falsea el radio m?nimo.
		var direccion_previa := Vector2.ZERO
		for j in pasos + 1:
			var t := float(j) / pasos
			var q := 1.0 - t
			var primera := 3.0 * (u * q * q + 2.0 * v * q * t + w * t * t)
			if not direccion_previa.is_zero_approx() and primera.dot(direccion_previa) < 0.0:
				radio = Vector2.ZERO
			if not primera.is_zero_approx():
				direccion_previa = primera
			var segunda := 6.0 * ((v - u) * q + (w - v) * t)
			var cruz := primera.cross(segunda)
			if primera.length_squared() < 0.000001 and j > 0 and j < pasos:
				radio = Vector2.ZERO
			elif absf(cruz) > 0.0001:
				var r := pow(primera.length(), 3.0) / absf(cruz)
				if cruz > 0.0:
					radio.x = minf(radio.x, r)
				else:
					radio.y = minf(radio.y, r)
		if i > 0:
			var previo := -curva.get_point_in(i)
			if previo.is_zero_approx():
				previo = a - curva.get_point_position(i - 1)
			var siguiente := u if not u.is_zero_approx() else d - a
			var giro := previo.angle_to(siguiente)
			if giro > 0.22:
				radio.x = 0.0
			elif giro < -0.22:
				radio.y = 0.0
	return radio


static func ancho_lado(cfg: Dictionary, lado: float) -> float:
	return (float(cfg.ancho) + (FRANJA if cfg.franja_verde else 0.0)) if tiene_lado(cfg, lado) else 0.0


static func ancho_efectivo(via: Dictionary, cfg: Dictionary, lado: float) -> float:
	var radios: Vector2 = via.get("radios_borde", Vector2(INF, INF))
	var radio := radios.x if lado > 0.0 else radios.y
	return minf(ancho_lado(cfg, lado), maxf(0.08, radio - float(via.calzada) * 0.5 - 0.14))


static func validar(via: Dictionary, opciones := {}) -> String:
	var curva: Curve2D = via.curva
	if recta(curva):
		return ""
	var cfg := acera(via, opciones)
	var radio: Vector2 = via.get("radios_borde", Vector2(INF, INF))
	var mitad := float(via.calzada) * 0.5
	var derecha := mitad + ancho_lado(cfg, 1.0)
	var izquierda := mitad + ancho_lado(cfg, -1.0)
	if radio.x < derecha + 0.32 or radio.y < izquierda + 0.32:
		return "Radio insuficiente para la calzada y las veredas. Abre la curva o reduce el ancho."
	var estaciones_ext := estaciones(curva)
	var contorno := PackedVector2Array()
	if cerrada(curva):
		estaciones_ext.pop_back()
		for lado: float in [-izquierda, derecha]:
			contorno.clear()
			for s: float in estaciones_ext:
				var m := marco(curva, s)
				contorno.append(m[0] + m[2] * lado)
			if _contorno_cruzado(contorno):
				return "Los bordes del circuito se cruzan. Aumenta la separacion."
		return ""
	for s: float in estaciones_ext:
		var m := marco(curva, s)
		contorno.append(m[0] + m[2] * derecha)
	estaciones_ext.reverse()
	for s: float in estaciones_ext:
		var m := marco(curva, s)
		contorno.append(m[0] - m[2] * izquierda)
	if _contorno_cruzado(contorno):
		return "Los bordes viales se cruzan. Separa los sectores de la curva."
	return ""


static func _contorno_cruzado(contorno: PackedVector2Array) -> bool:
	var celdas := {}
	var n := contorno.size()
	for i in n:
		var a := contorno[i]
		var b := contorno[(i + 1) % n]
		var bajo := Vector2i((a.min(b) / 6.0).floor())
		var alto := Vector2i((a.max(b) / 6.0).floor())
		for z in range(bajo.y, alto.y + 1):
			for x in range(bajo.x, alto.x + 1):
				var celda := Vector2i(x, z)
				var vecinos: Array = celdas.get(celda, [])
				for j: int in vecinos:
					if i - j <= 1 or (i == n - 1 and j == 0):
						continue
					var c := contorno[j]
					var d := contorno[j + 1]
					if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
						return true
					if absf((b - a).cross(d - c)) < 0.00001 and absf((b - a).cross(c - a)) < 0.00001:
						if Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c) < 0.000001:
							return true
						if Geometry2D.get_closest_point_to_segment(a, c, d).distance_squared_to(a) < 0.000001:
							return true
				vecinos.append(i)
				celdas[celda] = vecinos
	return false
