extends RefCounted
## Intersección con el terreno de Comarca. Sus celdas de un metro tienen
## dos caras planas, separadas por la diagonal x + z = entero.

static func coordenadas_mundo(posicion: Vector2, lienzo: Control, vista: Viewport) -> Vector2:
	if not is_instance_valid(lienzo) or not is_instance_valid(vista):
		return Vector2.INF
	var local := lienzo.get_global_transform_with_canvas().affine_inverse() * posicion
	if not Rect2(Vector2.ZERO, lienzo.size).has_point(local):
		return Vector2.INF
	return local / lienzo.size * vista.get_visible_rect().size


static func proyectar(posicion: Vector2, lienzo: Control, vista: Viewport, altura: Callable, limites: Rect2) -> Dictionary:
	var uv := coordenadas_mundo(posicion, lienzo, vista)
	var camara := vista.get_camera_3d() if is_instance_valid(vista) else null
	if not uv.is_finite() or not is_instance_valid(camara) or not altura.is_valid():
		return _invalido()
	var origen := camara.project_ray_origin(uv)
	var direccion := camara.project_ray_normal(uv)
	return intersectar(origen, direccion, camara.far, altura, limites)


static func intersectar(origen: Vector3, direccion: Vector3, alcance: float, altura: Callable, limites: Rect2) -> Dictionary:
	if not altura.is_valid() or not origen.is_finite() or not direccion.is_finite() or direccion.is_zero_approx() or not is_finite(alcance):
		return _invalido()
	var intervalo := Vector2(0.0, alcance)
	for eje in 2:
		var componente := eje * 2
		var valor := origen[componente]
		var delta := direccion[componente]
		var minimo := limites.position[eje]
		var maximo := limites.end[eje]
		if absf(delta) < 0.0000001:
			if valor < minimo or valor > maximo:
				return _invalido()
			continue
		var a := (minimo - valor) / delta
		var b := (maximo - valor) / delta
		intervalo.x = maxf(intervalo.x, minf(a, b))
		intervalo.y = minf(intervalo.y, maxf(a, b))
	if intervalo.x > intervalo.y:
		return _invalido()

	var t := intervalo.x
	var inicio := origen + direccion * t
	var anterior := _diferencia(inicio, altura)
	if not is_finite(anterior):
		return _invalido()
	while t < intervalo.y:
		var fin := minf(intervalo.y, minf(
			_siguiente(origen.x, direccion.x, t),
			minf(_siguiente(origen.z, direccion.z, t), _siguiente(origen.x + origen.z, direccion.x + direccion.z, t))))
		var extremo := origen + direccion * fin
		var posterior := _diferencia(extremo, altura)
		if absf(anterior) < 0.00001 or (anterior > 0.0 and posterior <= 0.0) or (anterior < 0.0 and posterior >= 0.0):
			var fraccion := 0.0 if absf(anterior) < 0.00001 else anterior / (anterior - posterior)
			var impacto := inicio.lerp(extremo, fraccion)
			impacto.y = float(altura.call(Vector2(impacto.x, impacto.z)))
			# El interior identifica la cara alcanzada si el impacto cae en una arista.
			var muestra := inicio.lerp(extremo, clampf(fraccion, 0.0001, 0.9999))
			return {valido = true, posicion = impacto, normal = _normal(Vector2(muestra.x, muestra.z), altura, limites)}
		t = fin
		inicio = extremo
		anterior = posterior
	return _invalido()


static func _diferencia(punto: Vector3, altura: Callable) -> float:
	return punto.y - float(altura.call(Vector2(punto.x, punto.z)))


static func _siguiente(origen: float, delta: float, t: float) -> float:
	if absf(delta) < 0.0000001:
		return INF
	var valor := origen + delta * t
	var borde := floorf(valor + 0.000001) + 1.0 if delta > 0.0 else ceilf(valor - 0.000001) - 1.0
	return (borde - origen) / delta


static func _normal(punto: Vector2, altura: Callable, limites: Rect2) -> Vector3:
	var interior := punto.clamp(limites.position, limites.end - Vector2.ONE * 0.0001)
	var esquina := interior.floor()
	var local := interior - esquina
	var p := esquina if local.x + local.y <= 1.0 else esquina + Vector2.ONE
	var signo := 1.0 if p == esquina else -1.0
	var base := float(altura.call(p))
	var dx := (float(altura.call(p + Vector2(signo, 0))) - base) * signo
	var dz := (float(altura.call(p + Vector2(0, signo))) - base) * signo
	return Vector3(-dx, 1.0, -dz).normalized()


static func _invalido() -> Dictionary:
	return {valido = false, posicion = Vector3.ZERO, normal = Vector3.UP}
