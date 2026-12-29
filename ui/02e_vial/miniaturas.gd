extends RefCounted
## Una imagen por configuración visible. El SVG se rasteriza al incorporarla a la caché.
const MAX_TEXTURAS := 32
const SEMILARGO := 11.0
const SEMIBLOQUE := 9.6
const SOLERA := 0.15
const PALETA_ACERA := {
	"hormigon": ["#b9b3a5", "#938e82"],
	"adoquin": ["#958980", "#6d6159"],
	"baldosa": ["#c6a889", "#937966"],
	"tierra": ["#a28c60", "#7e6c4a"],
}
const TERRENO := ["#667645", "#758653", "#617445", "#80905b", "#526541"]

var _cache: Dictionary[String, Texture2D] = {}

func obtener(perfil: Dictionary, curva: bool, acera: Dictionary = {}) -> Texture2D:
	var tipo := str(perfil.tipo)
	var calzada := float(perfil.calzada)
	var berma := float(perfil.get("berma", 0.0))
	var sentidos: Array = perfil.sentidos
	var laterales: Array = perfil.laterales
	var lado := str(acera.get("lado", "ambos")) if tipo == "Calle" else "ninguno"
	var ancho := maxf(0.0, float(acera.get("ancho", perfil.get("vereda", 0.0))))
	if lado == "ninguno":
		ancho = 0.0
	var material := str(acera.get("material", "hormigon"))
	if ancho == 0.0 or not PALETA_ACERA.has(material):
		material = "hormigon"
	var franja := 0.55 if ancho >= 1.1 and acera.get("franja_verde", false) else 0.0
	var clave := var_to_str([tipo, curva, calzada, berma, sentidos, laterales, lado, ancho, material, franja])
	if _cache.has(clave):
		var guardada := _cache[clave]
		_cache.erase(clave)
		_cache[clave] = guardada
		return guardada
	var imagen := _dibujar(tipo, curva, calzada, berma, sentidos, laterales, lado, ancho, material, franja)
	var textura := ImageTexture.create_from_image(imagen)
	if _cache.size() >= MAX_TEXTURAS:
		_cache.erase(_cache.keys()[0])
	_cache[clave] = textura
	return textura

static func _dibujar(tipo: String, curva: bool, calzada: float, berma: float, sentidos: Array,
		laterales: Array, lado: String, ancho: float, material: String, franja: float) -> Image:
	var svg: PackedStringArray = ['<svg xmlns="http://www.w3.org/2000/svg" width="256" height="192">']
	var a := Vector2(-SEMIBLOQUE, -SEMILARGO)
	var b := Vector2(SEMIBLOQUE, -SEMILARGO)
	var c := Vector2(SEMIBLOQUE, SEMILARGO)
	var d := Vector2(-SEMIBLOQUE, SEMILARGO)
	svg.append(_poligono([_proyectar(b), _proyectar(c), _proyectar(c, -2.3), _proyectar(b, -2.3)], "#4e4233"))
	svg.append(_poligono([_proyectar(c), _proyectar(d), _proyectar(d, -2.3), _proyectar(c, -2.3)], "#5f503b"))
	svg.append(_poligono([_proyectar(a), _proyectar(b), _proyectar(c), _proyectar(d)], TERRENO[1]))
	var azar := RandomNumberGenerator.new()
	azar.seed = 271
	for i in 185:
		var centro := Vector2(azar.randf_range(-9.15, 9.15), azar.randf_range(-10.55, 10.55))
		var radio := Vector2(azar.randf_range(0.09, 0.42), azar.randf_range(0.09, 0.42))
		svg.append(_poligono([
			_proyectar(centro - radio), _proyectar(centro + Vector2(radio.x, -radio.y)),
			_proyectar(centro + radio), _proyectar(centro + Vector2(-radio.x, radio.y)),
		], TERRENO[azar.randi_range(0, TERRENO.size() - 1)]))
	var semi := calzada * 0.5
	var tierra := tipo == "Tierra"
	for signo: float in [-1.0, 1.0]:
		var borde := (semi + berma) * signo
		svg.append(_banda(semi * signo, borde + 0.28 * signo, curva, "#807857" if tierra else "#8a8971"))
		if berma > 0.0:
			svg.append(_banda(semi * signo, borde, curva, "#868981"))
		match signo:
			-1.0:
				if lado in ["ambos", "derecha"]:
					_acera(svg, semi, signo, curva, ancho, material, franja)
			1.0:
				if lado in ["ambos", "izquierda"]:
					_acera(svg, semi, signo, curva, ancho, material, franja)
	var pavimento := "#9b7951" if tierra else ("#424951" if tipo == "Ruta" else "#51585d")
	svg.append(_banda(-semi, semi, curva, pavimento))
	if tierra:
		for i in 84:
			var lateral := azar.randf_range(-semi + 0.13, semi - 0.13)
			var estacion := azar.randf_range(-10.7, 10.45)
			svg.append(_banda(lateral - 0.06, lateral + 0.06, curva,
				"#aa8b60" if i % 3 else "#896b46", 0.016, estacion, estacion + 0.25))
	elif tipo == "Ruta":
		for signo: float in [-1.0, 1.0]:
			var borde := (semi - 0.18) * signo
			svg.append(_banda(borde - 0.06, borde + 0.06, curva, "#bebeb0"))
	if sentidos.size() > 1 and not tierra:
		var doble: bool = sentidos.front() != sentidos.back()
		for s: float in [-9.4, -5.7, -2.0, 1.7, 5.4, 9.1]:
			svg.append(_banda(-0.075, 0.075, curva, "#dbc17c" if doble else "#b6b8af", 0.02, s - 0.63, s + 0.63))
	for i in sentidos.size():
		var sentido := float(sentidos[i])
		var lateral := -sentido * float(laterales[i])
		var estacion := -2.4 if i % 2 == 0 else 2.4
		_flecha(svg, curva, estacion, lateral, sentido, minf(0.53, semi * 0.23), "#f4e5bb" if tierra else "#edebe0")
	svg.append("</svg>")
	var imagen := Image.new()
	imagen.load_svg_from_string("".join(svg))
	return imagen

static func _acera(svg: PackedStringArray, semi: float, signo: float, curva: bool,
		ancho: float, material: String, franja: float) -> void:
	if ancho <= 0.0:
		return
	var interior := semi * signo
	var exterior := (semi + ancho) * signo
	var limite_verde := (semi + franja) * signo
	var colores: Array = PALETA_ACERA[material]
	svg.append(_banda(interior, exterior, curva, "#6b6558"))
	svg.append(_banda(limite_verde, exterior, curva, colores[0], SOLERA))
	if franja > 0.0:
		svg.append(_banda(interior, limite_verde, curva, "#809754", SOLERA + 0.01))
		var medio := (limite_verde + interior) * 0.5
		for estacion in range(-10, 11, 2):
			svg.append(_banda(medio - 0.12, medio + 0.12, curva, "#6c834b", SOLERA + 0.02, estacion, estacion + 0.48))
	if material in ["adoquin", "baldosa", "hormigon"]:
		var paso := 1 if material == "adoquin" else (2 if material == "baldosa" else 4)
		for estacion in range(-10, 11, paso):
			svg.append(_banda(limite_verde, exterior, curva, colores[1], SOLERA + 0.01, estacion, estacion + 0.065))
		if material in ["adoquin", "baldosa"]:
			var junta := (limite_verde + exterior) * 0.5
			svg.append(_banda(junta - 0.028, junta + 0.028, curva, colores[1], SOLERA + 0.01))
	svg.append(_banda(exterior - 0.085 * signo, exterior, curva, colores[1], SOLERA + 0.02))

static func _flecha(svg: PackedStringArray, curva: bool, estacion: float, lateral: float,
		sentido: float, radio: float, color: String) -> void:
	var puntos: Array[Vector2] = []
	for p: Vector2 in [
		Vector2(0.0, 1.42), Vector2(-radio, 0.36), Vector2(-0.17, 0.36),
		Vector2(-0.17, -1.2), Vector2(0.17, -1.2), Vector2(0.17, 0.36), Vector2(radio, 0.36),
	]:
		puntos.append(_proyectar(_punto(lateral + p.x, estacion + p.y * sentido, curva), 0.03))
	svg.append(_poligono(puntos, color))

static func _banda(izq: float, der: float, curva: bool, color: String, alto := 0.0,
		inicio := -SEMILARGO, fin := SEMILARGO) -> String:
	var puntos: Array[Vector2] = []
	var pasos := maxi(1, ceili((fin - inicio) / 0.65)) if curva else 1
	for i in range(pasos + 1):
		puntos.append(_proyectar(_punto(izq, lerpf(inicio, fin, float(i) / pasos), curva), alto))
	for i in range(pasos, -1, -1):
		puntos.append(_proyectar(_punto(der, lerpf(inicio, fin, float(i) / pasos), curva), alto))
	return _poligono(puntos, color)

static func _punto(lateral: float, estacion: float, curva: bool) -> Vector2:
	if not curva:
		return Vector2(lateral, estacion)
	# Los extremos llegan perpendiculares a las caras del bloque.
	var fase := PI * estacion / SEMILARGO
	var centro := 1.85 * cos(fase) + 0.35
	var pendiente := -1.85 * PI / SEMILARGO * sin(fase)
	return Vector2(centro, estacion) + Vector2(1.0, -pendiente).normalized() * lateral

static func _proyectar(p: Vector2, alto := 0.0) -> Vector2:
	return Vector2(128.0 + (p.x - p.y) * 5.4, 88.0 + (p.x + p.y) * 3.12 - alto * 6.24)

static func _poligono(puntos: Array[Vector2], color: String) -> String:
	var coords := PackedStringArray()
	for p in puntos:
		coords.append("%.2f,%.2f" % [p.x, p.y])
	return '<polygon fill="%s" points="%s"/>' % [color, " ".join(coords)]
