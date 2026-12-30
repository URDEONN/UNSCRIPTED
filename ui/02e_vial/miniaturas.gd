extends RefCounted
## Una imagen por configuración visible. Se rasteriza al incorporarla a la caché.
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
const MAX_TEXTURAS := 32
const SEMILARGO := 10.0
const RADIO_CURVA := 19.5
const PROFUNDIDAD := 1.8
const ALTURA_ACERA := 0.14
const ANCHO_SOLERA := 0.20 # La cresta de la solera conserva un p?xel visible en la ficha.
const PALETA_ACERA := {
	"hormigon": ["#c7c2b6", "#a49f94", "#d1cdc1"],
	"adoquin": ["#9c9184", "#716b63", "#a59a8d"],
	"baldosa": ["#bbb0a0", "#8e8172", "#c6bba9"],
	"tierra": ["#a18b64", "#8f7957", "#aa966d"],
}
const VERDES := ["#7e875f", "#747e54", "#89916a", "#818a64"]

var _cache: Dictionary[String, Texture2D] = {}


func obtener(perfil: Dictionary, curva: bool, acera: Dictionary = {}) -> Texture2D:
	var tipo := str(perfil.tipo)
	var calzada := float(perfil.calzada)
	var berma := float(perfil.get("berma", 0.0))
	var sentidos: Array = perfil.sentidos
	var laterales: Array = perfil.laterales
	var cfg := Trazado.acera({acera_cfg = {
		lado = "ambos" if tipo == "Calle" else "ninguno",
		ancho = perfil.get("vereda", 0.0),
	}}, acera)
	if cfg.lado == "ninguno":
		cfg.material = "hormigon"
		cfg.franja_verde = false
	var clave := var_to_str([tipo, curva, calzada, berma, sentidos, laterales, cfg])
	if _cache.has(clave):
		var guardada := _cache[clave]
		_cache.erase(clave)
		_cache[clave] = guardada
		return guardada
	var imagen := _dibujar(tipo, curva, calzada, berma, sentidos, laterales, cfg)
	var textura := ImageTexture.create_from_image(imagen)
	if _cache.size() >= MAX_TEXTURAS:
		_cache.erase(_cache.keys()[0])
	_cache[clave] = textura
	return textura


static func _dibujar(tipo: String, curva: bool, calzada: float, berma: float, sentidos: Array,
		laterales: Array, acera: Dictionary) -> Image:
	var svg: PackedStringArray = ['<svg xmlns="http://www.w3.org/2000/svg" width="256" height="192">']
	var semi := calzada * 0.5
	# El eje avanza hacia +Z y el costado derecho mira a -X.
	var acera_der := Trazado.ancho_lado(acera, 1.0)
	var acera_izq := Trazado.ancho_lado(acera, -1.0)
	# Mantener el encuadre de cada lado cuando se activa/desactiva una vereda.
	var margen := maxf(1.35, maxf(acera_izq, acera_der) + 0.56)
	var bloque := semi + berma + margen
	var escala := minf(7.0, 119.0 / (bloque + SEMILARGO))
	_terreno(svg, bloque, curva, escala)
	var tierra := tipo == "Tierra"
	var pavimento := "#9a7854" if tierra else ("#40454a" if tipo == "Ruta" else "#343a40")
	svg.append(_banda(-semi, semi, curva, escala, pavimento))
	for signo: float in [-1.0, 1.0]:
		var borde := semi * signo
		if berma > 0.0:
			svg.append(_banda(borde, borde + berma * signo, curva, escala, "#797970"))
		var franja := 0.18 * signo
		svg.append(_banda(borde - franja, borde, curva, escala, "#7d654b" if tierra else "#45494b"))
		if tipo == "Ruta":
			svg.append(_banda(borde - 0.27 * signo, borde - 0.13 * signo, curva, escala, "#e2dfd2"))
		if not tierra:
			var rodadura := signo * semi * 0.52
			svg.append(_banda(rodadura - 0.28, rodadura + 0.28, curva, escala, "#3b4145" if tipo == "Calle" else "#454a4e"))
	if tierra:
		_grano(svg, -semi + 0.14, semi - 0.14, curva, escala, ["#a3825c", "#896b4a"], 52)
	else:
		if sentidos.size() > 1:
			for s: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
				svg.append(_banda(-0.11, 0.11, curva, escala, "#f3f0e6", 0.0, s - 0.83, s + 0.83))
		if sentidos.front() == sentidos.back():
			for i in sentidos.size():
				var sentido := float(sentidos[i])
				var lateral := -sentido * float(laterales[i])
				_flecha(svg, curva, escala, 2.0 if i % 2 else -2.0, lateral, sentido, minf(0.53, semi * 0.23))
	var franja_verde := Trazado.FRANJA if acera.franja_verde else 0.0
	_acera(svg, semi + berma, -1.0, curva, escala, acera_der, acera.material, franja_verde)
	_acera(svg, semi + berma, 1.0, curva, escala, acera_izq, acera.material, franja_verde)
	svg.append("</svg>")
	var imagen := Image.new()
	imagen.load_svg_from_string("".join(svg))
	return imagen


static func _terreno(svg: PackedStringArray, bloque: float, curva: bool, escala: float) -> void:
	svg.append(_pared(bloque, curva, escala, -PROFUNDIDAD, 0.0, "#554737"))
	svg.append(_pared(bloque, curva, escala, -0.23, 0.0, "#655542"))
	svg.append(_tapa(-bloque, bloque, curva, escala, -PROFUNDIDAD, 0.0, "#655340"))
	svg.append(_tapa(-bloque, bloque, curva, escala, -0.26, 0.0, "#746044"))
	svg.append(_banda(-bloque, bloque, curva, escala, VERDES[0]))
	_grano(svg, -bloque + 0.15, bloque - 0.15, curva, escala, VERDES, 98)


static func _grano(svg: PackedStringArray, desde: float, hasta: float, curva: bool, escala: float,
		colores: Array, cantidad: int) -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = 271
	for i in cantidad:
		var x := azar.randf_range(desde, hasta)
		var s := azar.randf_range(-SEMILARGO + 0.35, SEMILARGO - 0.35)
		var radio := azar.randf_range(0.04, 0.16)
		svg.append(_banda(x - radio, x + radio, curva, escala,
			colores[i % colores.size()], 0.0, s - radio * 2.0, s + radio * 2.0))


static func _acera(svg: PackedStringArray, semi: float, signo: float, curva: bool, escala: float,
		ancho: float, material: String, franja: float) -> void:
	if ancho <= 0.0:
		return
	var interior := semi * signo
	var exterior := (semi + ancho) * signo
	var solera := interior + minf(ANCHO_SOLERA, (ancho - franja) * 0.2) * signo
	var losa := solera + franja * signo
	var colores: Array = PALETA_ACERA[material]
	svg.append(_pared(interior if signo < 0.0 else exterior, curva, escala,
		0.0, ALTURA_ACERA, "#827e75"))
	svg.append(_tapa(interior, exterior, curva, escala, 0.0, ALTURA_ACERA, "#8e8577"))
	svg.append(_banda(losa, exterior, curva, escala, colores[0], ALTURA_ACERA))
	svg.append(_banda(interior, solera, curva, escala, "#dedad0", ALTURA_ACERA))
	if franja > 0.0:
		svg.append(_banda(solera, losa, curva, escala, "#74894e", ALTURA_ACERA))
		var medio := (losa + solera) * 0.5
		for s in range(-9, 10, 2):
			svg.append(_banda(medio - 0.12, medio + 0.12, curva, escala, "#809558", ALTURA_ACERA, s - 0.23, s + 0.23))
	if material != "tierra":
		_juntas(svg, losa, exterior, curva, escala, colores, material)


static func _juntas(svg: PackedStringArray, interior: float, exterior: float, curva: bool,
		escala: float, colores: Array, material: String) -> void:
	var paso := 1.5 if material == "hormigon" else 0.7
	for j in range(1, floori(SEMILARGO * 2.0 / paso)):
		var s := -SEMILARGO + j * paso
		if j % 3 == 1:
			svg.append(_banda(interior, exterior, curva, escala, colores[2], ALTURA_ACERA, s, s + paso))
		svg.append(_banda(interior, exterior, curva, escala, colores[1], ALTURA_ACERA, s - 0.034, s + 0.034))
	if material != "hormigon":
		var junta := (interior + exterior) * 0.5
		svg.append(_banda(junta - 0.025, junta + 0.025, curva, escala, colores[1], ALTURA_ACERA))


static func _flecha(svg: PackedStringArray, curva: bool, escala: float, estacion: float,
		lateral: float, sentido: float, radio: float) -> void:
	var puntos: Array[Vector2] = []
	for p: Vector2 in [
		Vector2(0.0, 1.42), Vector2(-radio, 0.36), Vector2(-0.17, 0.36),
		Vector2(-0.17, -1.2), Vector2(0.17, -1.2), Vector2(0.17, 0.36), Vector2(radio, 0.36),
	]:
		puntos.append(_proyectar(_punto(lateral + p.x, estacion + p.y * sentido, curva), escala))
	svg.append(_poligono(puntos, "#f3f0e6"))


static func _pared(lateral: float, curva: bool, escala: float, bajo: float, alto: float, color: String) -> String:
	var puntos := _borde(lateral, curva, escala, alto, -SEMILARGO, SEMILARGO)
	puntos.append_array(_borde(lateral, curva, escala, bajo, SEMILARGO, -SEMILARGO))
	return _poligono(puntos, color)


static func _tapa(izq: float, der: float, curva: bool, escala: float, bajo: float, alto: float, color: String) -> String:
	var a := _punto(izq, SEMILARGO, curva)
	var b := _punto(der, SEMILARGO, curva)
	return _poligono([_proyectar(a, escala, alto), _proyectar(b, escala, alto),
		_proyectar(b, escala, bajo), _proyectar(a, escala, bajo)], color)


static func _banda(izq: float, der: float, curva: bool, escala: float, color: String,
		alto := 0.0, inicio := -SEMILARGO, fin := SEMILARGO) -> String:
	var puntos := _borde(izq, curva, escala, alto, inicio, fin)
	puntos.append_array(_borde(der, curva, escala, alto, fin, inicio))
	return _poligono(puntos, color)


static func _borde(lateral: float, curva: bool, escala: float, alto: float,
		inicio: float, fin: float) -> Array[Vector2]:
	var puntos: Array[Vector2] = []
	var pasos := maxi(1, ceili(absf(fin - inicio) / 0.43)) if curva else 1
	for i in range(pasos + 1):
		var p := _punto(lateral, lerpf(inicio, fin, float(i) / pasos), curva)
		puntos.append(_proyectar(p, escala, alto))
	return puntos


static func _punto(lateral: float, estacion: float, curva: bool) -> Vector2:
	if not curva:
		return Vector2(lateral, estacion)
	var fase := estacion / RADIO_CURVA
	var radial := Vector2.from_angle(fase)
	var centro := radial * RADIO_CURVA - Vector2(RADIO_CURVA - 1.25, 0.0)
	return centro + radial * lateral


static func _proyectar(p: Vector2, escala: float, alto := 0.0) -> Vector2:
	return Vector2(128.0 + (p.x - p.y) * escala, 87.0 + (p.x * 0.66 + p.y * 0.61 - alto * 1.5) * escala)


static func _poligono(puntos: Array[Vector2], color: String) -> String:
	var coords := PackedStringArray()
	for p in puntos:
		coords.append("%.2f,%.2f" % [p.x, p.y])
	return '<polygon fill="%s" points="%s"/>' % [color, " ".join(coords)]
