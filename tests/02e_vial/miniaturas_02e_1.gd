extends SceneTree

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Miniaturas = preload("res://ui/02e_vial/miniaturas.gd")

var _fallos := 0


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var mini := Miniaturas.new()
	var p := Ciudad.perfil_vial("Calle")
	var base := {lado = "ambos", ancho = 1.5, material = "hormigon", franja_verde = false}
	var colores := [Color("#c7c2b6"), Color("#d1cdc1")]
	for curva: bool in [false, true]:
		var vistas := {}
		for lado: String in ["ninguno", "izquierda", "derecha", "ambos"]:
			var cfg := base.duplicate()
			cfg.lado = lado
			var textura := mini.obtener(p, curva, cfg)
			var imagen := textura.get_image()
			vistas[lado] = _cantidad(imagen, colores)
			_exigir(textura.get_size() == Vector2(256, 192) and imagen.get_pixel(0, 0).a == 0.0,
				"tamaño y transparencia de cada variante")
			_exigir(_cantidad(imagen, [Color("#343a40")]) > 900, "asfalto oscuro legible")
			_exigir(_cantidad(imagen, [Color("#f3f0e6")]) >= 10, "demarcación blanca")
			_exigir(_cantidad(imagen, [Color("#554737"), Color("#655340")]) > 400, "volumen de terreno")
			_exigir(mini.obtener(p, curva, cfg) == textura, "clave reutilizada")
		var izquierda := mini.obtener(p, curva, {lado = "izquierda"}).get_image().get_data()
		var derecha := mini.obtener(p, curva, {lado = "derecha"}).get_image().get_data()
		_exigir(vistas.ninguno == 0 and izquierda != derecha, "lados independientes y ausencia de veredas")
		_exigir(mini.obtener(p, curva, {lado = "ninguno", franja_verde = true}) == mini.obtener(p, curva, {lado = "ninguno"}),
			"opción invisible comparte la caché")
		_exigir(vistas.izquierda > 300 and vistas.derecha > 300 and vistas.ambos > 750, "hormigón visible en ambos lados")
		var ambas := mini.obtener(p, curva, base).get_image()
		_exigir(_cantidad(ambas, [Color("#dedad0")]) > 4, "solera visible")
		_exigir(_cantidad(ambas, [Color("#74894e")]) == 0, "franja apagada por defecto")
		var ancho := mini.obtener(p, curva, {lado = "ambos", ancho = 2.5}).get_image()
		_exigir(_cantidad(ancho, colores) > vistas.ambos, "aumentar ancho añade superficie de hormigón")
		var verde := mini.obtener(p, curva, {lado = "ambos", ancho = 2.5, franja_verde = true}).get_image()
		_exigir(_cantidad(verde, [Color("#74894e")]) > 100, "franja verde visible cuando se pide")
		for material: String in ["hormigon", "adoquin", "baldosa", "tierra"]:
			var imagen := mini.obtener(p, curva, {lado = "ambos", material = material}).get_image()
			_exigir(_cantidad(imagen, [Color(Miniaturas.PALETA_ACERA[material][0])]) > 300,
				"material de acera distinguible: " + material)
	for tipo: String in ["Calle", "Tierra", "Ruta"]:
		var imagen := mini.obtener(Ciudad.perfil_vial(tipo), true).get_image()
		var paleta := {"Calle": "#343a40", "Tierra": "#9a7854", "Ruta": "#40454a"}
		_exigir(_cantidad(imagen, [Color(paleta[tipo])]) > 900, "pavimento del tipo " + tipo)
	var primera := mini.obtener(p, false, base)
	for i in 39:
		mini.obtener(p, false, {lado = "derecha", ancho = 1.51 + i * 0.018})
	_exigir(mini.obtener(p, false, base) != primera, "expulsión de la entrada antigua")
	print("MINIATURAS_02E_1_FALLOS=", _fallos)
	quit(int(_fallos != 0))


func _cantidad(imagen: Image, colores: Array) -> int:
	var paleta := {}
	for color: Color in colores:
		paleta[color.to_rgba32()] = true
	var total := 0
	for y in imagen.get_height():
		for x in imagen.get_width():
			total += int(paleta.has(imagen.get_pixel(x, y).to_rgba32()))
	return total


func _exigir(condicion: bool, mensaje: String) -> void:
	if not condicion:
		_fallos += 1
		push_error(mensaje)
