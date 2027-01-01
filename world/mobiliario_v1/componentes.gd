extends RefCounted
## Componentes reutilizables de mobiliario sobre el builder G
## (geometria_infraestructura.gd). Todas las funciones agregan geometría
## a un builder existente; el color viaja por vértice.
##
## Convenciones: origen en el centro de la base del mueble, Y arriba,
## frente local -Z. Las dimensiones son metros.

const GINFRA = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")


static func osc(c: Color, f := 0.78) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)


static func cla(c: Color, f := 0.18) -> Color:
	return Color(minf(1.0, c.r + (1.0 - c.r) * f), minf(1.0, c.g + (1.0 - c.g) * f),
		minf(1.0, c.b + (1.0 - c.b) * f), c.a)


## Caja con bisel proporcional en LOD0, plana en LOD1/2.
static func caja(g, centro: Vector3, tam: Vector3, color: Color, lod := 0, bisel := 0.012) -> void:
	if lod == 0 and bisel > 0.002:
		g.caja_biselada(centro, tam, bisel, color)
	else:
		g.caja(centro, tam, color)


## Pata cuadrada desde `y0` (suelo) hasta `y1` (borde inferior de la pieza).
static func pata_cuadrada(g, x: float, z: float, y0: float, y1: float, seccion: float, color: Color, lod := 0) -> void:
	var h := y1 - y0
	if h <= 0.005:
		return
	var c := Vector3(x, (y0 + y1) * 0.5, z)
	caja(g, c, Vector3(seccion, h, seccion), color, lod, minf(0.006, seccion * 0.18))


## Pata redonda (cilindro) con leve chaflán visual por radio constante.
static func pata_redonda(g, x: float, z: float, y0: float, y1: float, radio: float, color: Color, lod := 0) -> void:
	var h := y1 - y0
	if h <= 0.005:
		return
	var lados := 8 if lod == 0 else (6 if lod == 1 else 5)
	g.cilindro_eje(Vector3(x, y0, z), Vector3.UP, radio, h, lados, color)


## Pata torneada estilo silla (cuello + pie) en una sola pieza por lado.
static func pata_torneada(g, x: float, z: float, y0: float, y1: float, color: Color, lod := 0) -> void:
	var h := y1 - y0
	if h <= 0.005:
		return
	var lados := 8 if lod == 0 else 6
	# Pie: cilindro corto más ancho abajo, cuello más fino arriba.
	var r_inf := 0.021
	var r_sup := 0.016
	if lod >= 2:
		g.cilindro_eje(Vector3(x, y0, z), Vector3.UP, r_inf * 1.15, h, 5, color)
		return
	var h_pie := minf(0.06, h * 0.3)
	g.cilindro_eje(Vector3(x, y0, z), Vector3.UP, r_inf, h_pie, lados, color)
	var resto := h - h_pie
	g.cilindro_eje(Vector3(x, y0 + h_pie, z), Vector3.UP, r_sup, resto, lados, color)
	# Torus visual simplificado: disco en la unión.
	g.disco(Vector3(x, y0 + h_pie, z), Vector3.UP, r_inf * 1.05, 0.008, lados, osc(color, 1.12))


## Traversa horizontal entre dos puntos (zanfos, largueros, barandas).
static func travesaño(g, a: Vector3, b: Vector3, seccion: float, color: Color, lod := 0) -> void:
	if lod >= 2:
		seccion *= 0.8
	g.prisma_entre(a, b, seccion, seccion, color)


## Asiento tapizado: caja biselada con corona superior y costuras sugeridas por tono.
static func cojín(g, centro: Vector3, tam: Vector3, color: Color, lod := 0, redondez := 0.35) -> void:
	if lod == 0:
		g.caja_biselada(centro, tam, minf(tam.x, minf(tam.y, tam.z)) * redondez * 0.5, color)
		# Corona: panel superior ligeramente más claro que sugiere la costura de la tapa.
		if tam.y >= 0.09:
			caja(g, centro + Vector3(0, tam.y * 0.5 - 0.004, 0), Vector3(tam.x * 0.84, 0.010, tam.z * 0.84), cla(color, 0.12), lod, minf(0.008, tam.x * 0.06))
	else:
		g.caja(centro, tam, color)


## Respaldo inclinado: caja orientada por Basis (rotación sobre X).
static func respaldo_inclinado(g, centro: Vector3, tam: Vector3, angulo_x: float, color: Color, lod := 0) -> void:
	var b := Basis(Vector3.RIGHT, angulo_x)
	g.caja_orientada(centro, tam, b, color)


## Tirador tipo barra (dos soportes + barra) sobre una puerta/cajón.
## `eje` = dirección de la barra en espacio local (ej. Vector3.RIGHT horizontal,
## Vector3.FORWARD para una barra vertical en un frente -Z).
static func tirador_barra(g, centro: Vector3, eje: Vector3, largo: float, color: Color, lod := 0) -> void:
	var z := eje.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x).normalized()
	var basis := Basis(x, y, z)
	var sep := largo * 0.32
	for s in [-1.0, 1.0]:
		var p: Vector3 = centro + z * (s * sep)
		g.caja_orientada(p + y * 0.012, Vector3(0.012, 0.024, 0.012), basis, color)
	# Barra principal (su eje largo sigue `eje` gracias a la base orientada).
	g.caja_orientada(centro + y * 0.028, Vector3(0.010, 0.010, largo), basis, color)


## Tirador tipo perilla: cilindro + vástago.
static func tirador_perilla(g, centro: Vector3, normal: Vector3, color: Color, lod := 0) -> void:
	var n := normal.normalized()
	var lados := 8 if lod == 0 else 6
	g.cilindro_eje(centro - n * 0.012, n, 0.007, 0.014, lados, color)
	g.disco(centro + n * 0.004, n, 0.013, 0.008, lados, color)


## Panel de puerta: marco + panel + tirador. `tam` total, frente hacia -Z local.
## Devuelve nada; agrega a g. El grosor va en Z.
static func puerta_mueble(g, centro: Vector3, tam: Vector3, color_madera: Color, color_panel: Color,
		lod := 0, con_vidrio := false) -> void:
	var marco := osc(color_madera, 0.85)
	var grosor := minf(0.018, tam.z * 0.5)
	var d := tam.z * 0.5 - grosor * 0.5
	# Marco: 4 piezas.
	var mw := 0.045
	caja(g, centro + Vector3(-tam.x * 0.5 + mw * 0.5, 0, d), Vector3(mw, tam.y, grosor), marco, lod, 0.004)
	caja(g, centro + Vector3(tam.x * 0.5 - mw * 0.5, 0, d), Vector3(mw, tam.y, grosor), marco, lod, 0.004)
	caja(g, centro + Vector3(0, tam.y * 0.5 - mw * 0.5, d), Vector3(tam.x - mw * 2.0, mw, grosor), marco, lod, 0.004)
	caja(g, centro + Vector3(0, -tam.y * 0.5 + mw * 0.5, d), Vector3(tam.x - mw * 2.0, mw, grosor), marco, lod, 0.004)
	# Panel.
	var pw := tam.x - mw * 2.2
	var ph := tam.y - mw * 2.2
	var pc := centro + Vector3(0, 0, d)
	if con_vidrio and lod == 0:
		# Panel de vidrio con marco interior fino.
		caja(g, pc, Vector3(pw, ph, grosor * 0.6), Color("b8d0d8"), lod, 0.002)
	else:
		caja(g, pc, Vector3(pw, ph, grosor), color_panel, lod, minf(0.006, grosor * 0.3))
	tirador_perilla(g, centro + Vector3(tam.x * 0.5 - mw * 0.7, 0, -tam.z * 0.5 - 0.02), Vector3.FORWARD, osc(color_madera, 0.7), lod)


## Cajón frontal: panel + tirador. `facing` = -1 si el frente mira a -Z,
## +1 si mira a +Z (cajones en el dorso de una isla, por ejemplo).
static func cajón(g, centro: Vector3, ancho: float, alto: float, fondo: float, color: Color, color_tirador: Color, lod := 0, facing := -1.0) -> void:
	caja(g, centro, Vector3(ancho - 0.02, alto - 0.015, fondo), color, lod, minf(0.005, fondo * 0.3))
	var eje := Vector3.RIGHT if facing < 0.0 else Vector3.LEFT
	tirador_barra(g, centro + Vector3(0, 0, facing * (fondo * 0.5 + 0.015)), eje, minf(0.12, ancho * 0.4), color_tirador, lod)


## Estante horizontal dentro de un mueble (tablero fino).
static func estante(g, centro: Vector3, ancho: float, fondo: float, grosor: float, color: Color, lod := 0) -> void:
	caja(g, centro, Vector3(ancho, grosor, fondo), color, lod, minf(0.004, grosor * 0.4))


## Patas de mesa: 4 puntos dados (x,z) con sección y altura.
static func cuatro_patas(g, puntos: Array, y0: float, y1: float, seccion: float, color: Color, lod := 0) -> void:
	for p in puntos:
		pata_cuadrada(g, p.x, p.y, y0, y1, seccion, color, lod)


## Puntos estándar de 4 patas para huella w x d.
static func puntos_patas(w: float, d: float, inset := 0.06) -> Array:
	return [Vector2(-w * 0.5 + inset, -d * 0.5 + inset), Vector2(w * 0.5 - inset, -d * 0.5 + inset),
		Vector2(-w * 0.5 + inset, d * 0.5 - inset), Vector2(w * 0.5 - inset, d * 0.5 - inset)]


## Pantalla/monitor: marco + panel + base. `centro` = centro de la pantalla.
static func pantalla(g, centro: Vector3, ancho: float, alto: float, color_mueble: Color, color_pantalla: Color, lod := 0) -> void:
	var grosor := 0.035 if lod == 0 else 0.05
	caja(g, centro, Vector3(ancho, alto, grosor), color_mueble, lod, minf(0.008, grosor * 0.25))
	var pw := ancho - 0.05
	var ph := alto - 0.05
	caja(g, centro + Vector3(0, 0, -grosor * 0.5 - 0.001), Vector3(pw, ph, 0.006), color_pantalla, lod, 0.001)


## Patas metálicas tipo tubo con zapata.
static func pata_tubo(g, x: float, z: float, y0: float, y1: float, radio: float, color: Color, lod := 0) -> void:
	pata_redonda(g, x, z, y0, y1, radio, color, lod)
	# Zapata.
	g.cilindro_eje(Vector3(x, y0, z), Vector3.UP, radio * 2.2, 0.008, 8 if lod == 0 else 6, osc(color, 0.7))


## Ruedas pequeñas para muebles con ruedas (silenciadas a distancia).
static func rueda(g, centro: Vector3, radio: float, color: Color, lod := 0) -> void:
	var lados := 8 if lod == 0 else 6
	g.disco(centro, Vector3.RIGHT, radio, radio * 0.4, lados, osc(color, 0.6))
	g.cilindro_eje(centro - Vector3.RIGHT * radio * 0.2, Vector3.RIGHT, radio * 0.3, radio * 0.4, 6, color)
