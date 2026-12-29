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
	var centro := curva.sample_baked(s)
	var previa := clampf(s - 0.24, 0.0, largo)
	var siguiente := clampf(s + 0.24, 0.0, largo)
	if cerrada(curva):
		previa = fposmod(s - 0.24, largo)
		siguiente = fposmod(s + 0.24, largo)
	var tangente := curva.sample_baked(previa).direction_to(curva.sample_baked(siguiente))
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
	for s: float in limites:
		var a := salida.back() as float
		if s - a > 0.004:
			_subdividir(curva, a, s, altura, salida)
	return salida


static func _subdividir(curva: Curve2D, a: float, b: float, altura: Callable, salida: Array[float]) -> void:
	if b - a > 0.26:
		var medio := (a + b) * 0.5
		var p := curva.sample_baked(a)
		var q := curva.sample_baked(medio)
		var r := curva.sample_baked(b)
		var curva_visible := (q - p.lerp(r, 0.5)).length_squared() > 0.0025
		var relieve := altura.is_valid() and absf(float(altura.call(q)) - lerpf(float(altura.call(p)), float(altura.call(r)), 0.5)) > 0.045
		if curva_visible or relieve:
			_subdividir(curva, a, medio, altura, salida)
			_subdividir(curva, medio, b, altura, salida)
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
	var limite := Vector2(INF, INF)
	if recta(curva):
		return limite
	var largo := curva.get_baked_length()
	for i in range(1, maxi(1, ceili(largo * 2.0))):
		var s := i * 0.5
		var a := curva.sample_baked(maxf(0.0, s - 0.9))
		var b := curva.sample_baked(s)
		var c := curva.sample_baked(minf(largo, s + 0.9))
		var u := b - a
		var v := c - b
		if u.length_squared() < 0.0001 or v.length_squared() < 0.0001:
			continue
		var giro := u.cross(v)
		if u.dot(v) <= 0.0:
			limite = Vector2(minf(limite.x, 0.1), minf(limite.y, 0.1))
		elif absf(giro) > 0.0001:
			var radio := u.length() * v.length() * a.distance_to(c) / (2.0 * absf(giro))
			if giro > 0.0:
				limite.x = minf(limite.x, radio)
			else:
				limite.y = minf(limite.y, radio)
	return limite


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
					if Geometry2D.segment_intersects_segment(a, b, contorno[j], contorno[j + 1]) != null:
						return true
				vecinos.append(i)
				celdas[celda] = vecinos
	return false
