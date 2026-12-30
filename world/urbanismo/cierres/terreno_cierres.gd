extends RefCounted
## Adaptación de trazados de cierres al terreno real (Sprint 02E-B, fase B3).
##
## `preparar()` recibe una polilínea 2D/3D y una función de altura
## `altura_fn(x, z) -> float` (en el juego: mapa.altura) y devuelve los
## puntos 3D listos para `Cierres.trazar()` junto con las opciones extra y un
## reporte de pendientes/desniveles para la previsualización.
##
## Modos (opciones["modo"]):
##   plano        usa la Y entregada por el llamador (terreno plano).
##   pendiente    densifica el trazado y asigna Y = terreno real. Pilares
##                verticales, elementos longitudinales inclinados.
##   escalonado   igual que pendiente pero pensado para PANDERETA_PREFAB:
##                cada módulo apoya sus placas en el mínimo de terreno bajo
##                su luz (escalones progresivos) y "postes_altura" fuerza la
##                coronación de cada pilar al módulo más alto adyacente.
##   nivelacion   sube la línea de diseño por encima de los lomos cercanos y
##                activa "apoyo" (faldas de contención) en trazar(). El
##                reporte lista las celdas que requerirían relleno si se
##                nivelara el terreno de verdad.
##
## Integración pendiente (documentada en docs/SPRINT_02E_B_CIERRES.md): el
## aplanado real del terreno requiere un adaptador hacia
## world/urbanismo/obras.gd (capas de altura por vértice); este módulo opta
## por la alternativa autorizada: apoyos/zócalos + reporte de nivelación.

const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")

const MODO_PLANO := "plano"
const MODO_PENDIENTE := "pendiente"
const MODO_ESCALONADO := "escalonado"
const MODO_NIVELACION := "nivelacion"

## Punto 2D sobre la polilínea a distancia `dist` desde el inicio.
static func _punto_en(pts: Array, dist: float) -> Vector2:
	var acc := 0.0
	for i in pts.size() - 1:
		var l: float = (pts[i] as Vector2).distance_to(pts[i + 1])
		if l < 0.001:
			continue
		if acc + l >= dist - 0.0001 or i == pts.size() - 2:
			return (pts[i] as Vector2).lerp(pts[i + 1], clampf((dist - acc) / l, 0.0, 1.0))
		acc += l
	return pts[pts.size() - 1]

## Densifica la polilínea 2D con paso máximo `paso` y devuelve Vector2[] con
## los puntos originales preservados al inicio de cada segmento.
static func densificar(puntos: Variant, paso: float) -> Array:
	var src: Array = []
	for p: Variant in puntos:
		if p is Vector2:
			src.append(p)
		elif p is Vector3:
			src.append(Vector2(p.x, p.z))
	var out: Array = []
	if src.size() < 2:
		return out
	out.append(src[0])
	for i in src.size() - 1:
		var a: Vector2 = src[i]
		var b: Vector2 = src[i + 1]
		var l := a.distance_to(b)
		if l < 0.001:
			continue
		var n := maxi(1, int(ceil(l / paso)))
		for k in range(1, n + 1):
			out.append(a.lerp(b, float(k) / float(n)))
	return out

## Normaliza la entrada a Array[Vector3] (Vector3, Vector2 o [x,y,z]).
static func _normalizar(puntos: Variant) -> Array:
	var out: Array = []
	for p: Variant in puntos:
		if p is Vector3:
			out.append(p)
		elif p is Vector2:
			out.append(Vector3(p.x, 0.0, p.y))
		elif p is Array and p.size() >= 3:
			out.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	return out


## Y original del trazado bajo el punto 2D `p` (interpolación lineal sobre
## la polilínea de entrada). Se usa como respaldo en modo plano.
static func _y_linea(src: Array, p: Vector2) -> float:
	var mejor := INF
	var y := 0.0
	for i in src.size() - 1:
		var a: Vector3 = src[i]
		var b: Vector3 = src[i + 1]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var l2 := ab.length_squared()
		var t := 0.0 if l2 < 0.0001 else clampf((p - a2).dot(ab) / l2, 0.0, 1.0)
		var d := p.distance_to(a2 + ab * t)
		if d < mejor:
			mejor = d
			y = lerpf(a.y, b.y, t)
	return y


## Altura del terreno en (x,z) con muestreo del vecino si el callable falta.
static func _y(altura_fn: Callable, x: float, z: float, respaldo: float) -> float:
	if altura_fn.is_valid():
		return float(altura_fn.call(x, z))
	return respaldo

## Preparación completa. Devuelve:
##   {"puntos": Array[Vector3], "opciones": Dictionary, "reporte": Dictionary,
##    "advertencias": PackedStringArray}
static func preparar(puntos: Variant, estilo: int, opciones: Dictionary = {}, altura_fn: Callable = Callable()) -> Dictionary:
	var advertencias := PackedStringArray()
	var modo := str(opciones.get("modo", opciones.get("modo_terreno", MODO_PLANO)))
	var out: Dictionary = {"puntos": [], "opciones": opciones.duplicate(true), "reporte": {}, "advertencias": advertencias}
	var pts2 := densificar(puntos, maxf(0.6, Cierres.longitud_modulo(estilo, opciones) * 0.45))
	if pts2.size() < 2:
		advertencias.append("trazado demasiado corto")
		return out
	var h_est := Cierres.altura_estilo(estilo, opciones)
	# El modo escalonado solo aplica a la pandereta prefabricada; el resto
	# usa seguimiento de pendiente (misma base geométrica, sin escalones).
	var escalonado := modo == MODO_ESCALONADO
	if escalonado and estilo != Cierres.PANDERETA_PREFAB:
		advertencias.append("escalonado solo aplica a panderetas; se usa pendiente")
		escalonado = false
	var nivelacion := modo == MODO_NIVELACION
	var usa_terreno := modo != MODO_PLANO
	var src3 := _normalizar(puntos)
	var pts3: Array[Vector3] = []
	var pendiente_max := 0.0
	var desnivel := 0.0
	var y_prev := 0.0
	var primero := true
	for p: Vector2 in pts2:
		var y := _y_linea(src3, p)
		if modo != MODO_PLANO:
			y = _y(altura_fn, p.x, p.y, y)
			if nivelacion:
				# Nivel de diseño: el mayor terreno en un radio de ~0.6 módulos.
				var radio := maxf(1.2, Cierres.longitud_modulo(estilo, opciones) * 0.6)
				for ox: float in [-radio, 0.0, radio]:
					for oz: float in [-radio, 0.0, radio]:
						y = maxf(y, _y(altura_fn, p.x + ox, p.y + oz, y))
		pts3.append(Vector3(p.x, y, p.y))
		if not primero:
			var d := pts3[pts3.size() - 1].distance_to(pts3[pts3.size() - 2])
			if d > 0.05:
				pendiente_max = maxf(pendiente_max, absf(y - y_prev) / d)
			desnivel = maxf(desnivel, absf(y - y_prev))
		y_prev = y
		primero = false
	# Postes de coronación para el modo escalonado: por cada junta (x,z) el
	# tope es el módulo más alto de los segmentos adyacentes.
	var postes_altura := {}
	if escalonado:
		var h_panel := h_est + 0.12
		var tops := {}
		for i in pts3.size() - 1:
			var a := pts3[i]
			var b := pts3[i + 1]
			var gmin := minf(a.y, b.y)
			gmin = minf(gmin, _y(altura_fn, (a.x + b.x) * .5, (a.z + b.z) * .5, gmin))
			var top := gmin + h_panel
			for p: Vector3 in [a, b]:
				var k := Vector3i(int(round(p.x * 100)), int(round(p.z * 100)), 0)
				tops[k] = maxf(float(tops.get(k, -INF)), top)
		postes_altura = tops
	# Opciones efectivas para trazar().
	var ops := opciones.duplicate(true)
	ops["modo_terreno"] = MODO_ESCALONADO if escalonado else (MODO_NIVELACION if nivelacion else (modo if modo != MODO_ESCALONADO else MODO_PENDIENTE))
	if usa_terreno and altura_fn.is_valid():
		ops["terreno_fn"] = altura_fn
	if escalonado:
		ops["postes_altura"] = postes_altura
	if nivelacion:
		ops["apoyo"] = true
	# Reporte para previsualización y UI.
	var celdas: Array = []
	if nivelacion:
		for p3: Vector3 in pts3:
			var fondo := _y(altura_fn, p3.x, p3.z, p3.y)
			if p3.y - fondo > 0.12 and celdas.size() < 400:
				celdas.append({"x": p3.x, "z": p3.z, "y": p3.y, "relleno": p3.y - fondo})
	out.puntos = pts3
	out.opciones = ops
	out.reporte = {
		"modo": ops["modo_terreno"], "muestras": pts3.size(),
		"largo": _largo2d(pts2), "pendiente_max": pendiente_max,
		"desnivel": desnivel, "escalonado": escalonado, "nivelacion": nivelacion,
		"celdas_nivelacion": celdas,
	}
	return out

static func _largo2d(pts: Array) -> float:
	var t := 0.0
	for i in pts.size() - 1:
		t += (pts[i] as Vector2).distance_to(pts[i + 1])
	return t

## Malla de previsualización del terreno a nivelar (modo nivelación):
## losas translúcidas sobre las celdas del reporte. Devuelve ArrayMesh o null.
static func malla_nivelacion(reporte: Dictionary, color := Color(1.0, 0.72, 0.15, 0.28)) -> ArrayMesh:
	var celdas: Array = reporte.get("celdas_nivelacion", [])
	if celdas.is_empty():
		return null
	var g := preload("res://rendering/geometria.gd").new()
	for c: Dictionary in celdas:
		var x := float(c.x)
		var z := float(c.z)
		var y := float(c.get("y", 0.0))
		var s := 1.4
		var a := Vector3(x - s, y + 0.05, z - s)
		var b := Vector3(x + s, y + 0.05, z - s)
		var cc := Vector3(x + s, y + 0.05, z + s)
		var d := Vector3(x - s, y + 0.05, z + s)
		g.cara(a, b, cc, d, color, Vector3.UP)
	return g.malla()
