extends RefCounted
## Parejas de bordes contiguos en el orden angular alrededor de un cruce.
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")


static func planificar(brazos: Array[Dictionary]) -> Array[Dictionary]:
	var orden: Array[Dictionary] = []
	for brazo: Dictionary in brazos:
		var b := brazo.duplicate()
		b.saliente = -(b.dir_hacia as Vector2)
		b.angulo = (b.saliente as Vector2).angle()
		orden.append(b)
	orden.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.angulo) < float(b.angulo))
	var resultado: Array[Dictionary] = []
	if orden.size() < 2:
		return resultado
	for i in orden.size():
		var a := orden[i]
		var b := orden[(i + 1) % orden.size()]
		var angulo := fposmod(float(b.angulo) - float(a.angulo), TAU)
		if a.via_id == b.via_id and absf(angulo - PI) < 0.17:
			continue
		var lado_a := -float(a.signo_hacia)
		var lado_b := float(b.signo_hacia)
		var ancho_a := Trazado.ancho_efectivo(a.via, Trazado.acera(a.via), lado_a)
		var ancho_b := Trazado.ancho_efectivo(b.via, Trazado.acera(b.via), lado_b)
		if ancho_a + ancho_b <= 0.0:
			continue
		var da: Vector2 = a.saliente
		var db: Vector2 = b.saliente
		var pa := Trazado.marco(a.via.curva, float(a.s_corte))[0]
		var pb := Trazado.marco(b.via.curva, float(b.s_corte))[0]
		var na := Vector2(-da.y, da.x)
		var nb := Vector2(db.y, -db.x)
		var ea := pa + na * (float(a.via.calzada) * 0.5 - 0.08)
		var eb := pb + nb * (float(b.via.calzada) * 0.5 - 0.08)
		var corte_a := 0.3
		var corte_b := 0.3
		if angulo < PI - 0.14:
			var inter: Variant = Geometry2D.line_intersects_line(ea, da, eb, db)
			# El ancho interior y exterior usan la misma boca. Limitar el inglete
			# deja un tramo positivo incluso entre cruces cercanos.
			var margen := clampf((maxf(ancho_a, ancho_b) + 0.45) / maxf(0.35, tan(angulo * 0.5)), 0.55, 5.0)
			if inter != null:
				corte_a = maxf(0.3, (inter - ea).dot(da) + margen)
				corte_b = maxf(0.3, (inter - eb).dot(db) + margen)
		var extremo_a := _corte(a, lado_a, ancho_a, corte_a)
		var extremo_b := _corte(b, lado_b, ancho_b, corte_b)
		resultado.append({a = extremo_a, b = extremo_b, angulo = angulo})
	return resultado


static func _corte(brazo: Dictionary, lado: float, ancho: float, distancia: float) -> Dictionary:
	var s := float(brazo.s_corte)
	var boca := clampf(s - float(brazo.signo_hacia) * minf(distancia, float(brazo.largo_brazo) * 0.48),
		0.0, float(brazo.via.largo))
	return {
		id = int(brazo.via_id), s = boca, lado = lado, ancho = ancho,
		desde = minf(s, boca), hasta = maxf(s, boca),
	}
