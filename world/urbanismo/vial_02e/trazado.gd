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
	var tangente := curva.sample_baked(clampf(s - 0.24, 0.0, largo)).direction_to(curva.sample_baked(clampf(s + 0.24, 0.0, largo)))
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
	var extension := 0.0
	if tiene_lado(cfg, lado):
		extension = float(cfg.ancho) + (FRANJA if cfg.franja_verde else 0.0)
	var exterior := borde + normal * extension
	return {
		eje = m[0], dir = m[1], normal = normal, borde_calzada = borde,
		borde_vereda = exterior, ancho_vereda = extension, altura_via = float(altura.call(borde)),
	}
