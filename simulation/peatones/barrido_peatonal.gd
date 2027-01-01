extends RefCounted
## Geometr?a de barrido de una huella circular conservadora en el plano XZ.
## Se proyecta a una OBB dilatada y se recorta el segmento en ambos ejes.

static func intersecta(
	a: Vector2,
	b: Vector2,
	centro: Vector2,
	eje: Vector2,
	mitad: Vector2,
	radio: float,
	permitir_salida: bool = false
) -> bool:
	var normal := Vector2(-eje.y, eje.x)
	var relativo := a - centro
	var paso := b - a
	var origen := Vector2(relativo.dot(eje), relativo.dot(normal))
	var avance := Vector2(paso.dot(eje), paso.dot(normal))
	var limites := mitad + Vector2.ONE * radio
	if permitir_salida and puede_salir_de_solape(origen, avance, limites):
		return false

	var entrada := 0.0
	var salida := 1.0
	for componente in 2:
		if absf(avance[componente]) <= 0.000001:
			if absf(origen[componente]) > limites[componente]:
				return false
			continue
		var uno := (-limites[componente] - origen[componente]) / avance[componente]
		var dos := (limites[componente] - origen[componente]) / avance[componente]
		entrada = maxf(entrada, minf(uno, dos))
		salida = minf(salida, maxf(uno, dos))
		if entrada > salida:
			return false
	return true


static func puede_salir_de_solape(origen: Vector2, avance: Vector2, limites: Vector2) -> bool:
	var margen := limites - origen.abs()
	if margen.x < 0.0 or margen.y < 0.0:
		return false
	# Una edici?n puede dejar el cuerpo solapado. Solo permitir huir hacia
	# una cara cercana del s?lido, sin cruzar su centro ni entrar m?s.
	var menor := minf(margen.x, margen.y)
	for componente in 2:
		if margen[componente] > menor + 0.00001:
			continue
		var hacia_fuera := origen[componente] * avance[componente] > 0.0
		if hacia_fuera or (is_zero_approx(origen[componente]) and not is_zero_approx(avance[componente])):
			return true
	return false
