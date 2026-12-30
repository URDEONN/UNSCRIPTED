extends Node3D
## Generador procedural de veredas 3D con soleras, franja verde opcional,
## muestreo adaptativo por curvatura, winding coherente en ambos costados,
## esquinas redondeadas en cruces, rebajes vehiculares y soporte de 4 materiales.
## No se genera automáticamente en caminos de tierra ni rutas rurales.

const Cruces = preload("res://world/urbanismo/vial_02e/cruces.gd")
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
const Recorte = preload("res://world/urbanismo/vial_02e/recorte.gd")
const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")

const MATERIALES_VALIDOS := ["hormigon", "adoquin", "baldosa", "tierra"]
const ALFA_MATERIAL := {"hormigon": 0.1, "adoquin": 0.2, "baldosa": 0.3, "tierra": 0.4}
const COLOR_MATERIAL := {
	"hormigon": Color(0.66, 0.64, 0.59, 0.1),
	"adoquin": Color(0.52, 0.48, 0.43, 0.2),
	"baldosa": Color(0.66, 0.63, 0.56, 0.3),
	"tierra": Color(0.58, 0.51, 0.38, 0.4),
}
const COLOR_SOLERA := Color(0.52, 0.50, 0.46, 0.5)
const COLOR_RAMPA := Color(0.63, 0.61, 0.55, 0.6)
const COLOR_VERDE := Color(0.40, 0.47, 0.26, 0.7)
const ANCHO_SOLERA := 0.12
const ALTO_SOLERA := 0.14
const ALTO_REBAJE := 0.035

var material := ShaderMaterial.new()
var _por_via := {}
var _por_cruce := {}
var _firmas_via := {}
var _firmas_cruce := {}
var _ocultas_preview: Array[MeshInstance3D] = []
var _revision_cache := -1
var _ciudad_id_cache := -1

func _init() -> void:
	material.shader = preload("res://rendering/shaders/vereda.gdshader")

func sincronizar_revision(rev: int) -> void:
	_revision_cache = rev

func limpiar() -> void:
	restaurar_preview()
	_revision_cache = -1
	_ciudad_id_cache = -1
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_por_via.clear()
	_por_cruce.clear()
	_firmas_via.clear()
	_firmas_cruce.clear()

static func color_material(nombre: String) -> Color:
	return COLOR_MATERIAL.get(nombre if nombre in MATERIALES_VALIDOS else "hormigon", COLOR_MATERIAL["hormigon"])

func _recolectar_rebajes(ciudad: Ciudad) -> Dictionary:
	var rebajes := {}
	for o: Dictionary in ciudad.objetos.values():
		var vid := int(o.get("via", -1))
		if o.clase != "obra" or vid <= 0 or not ciudad.vias.has(vid):
			continue
		if not rebajes.has(vid):
			rebajes[vid] = []
		var curva: Curve2D = ciudad.vias[vid].curva
		var variante := int(o.get("variante", int(o.id) % 6))
		var tipo := str(o.tipo)
		if tipo == "P10":
			for x: float in [-5.6, 5.6]:
				_agregar_rebaje(rebajes[vid], curva, CatEdif.local_a_mundo_2d(o, Vector2(x, 6.92)), 1.85)
		elif CatEdif.tiene_garaje(tipo):
			_agregar_rebaje(rebajes[vid], curva, o.entrada, 1.65, o.salida)
			for plaza: Dictionary in Ciudad.plazas_edificio(o, ciudad.vias):
				_agregar_rebaje(rebajes[vid], curva, plaza.punto, 1.65, plaza.entrada_calzada)
		var puertas := CatEdif.puertas_locales(tipo, variante)
		for puerta: Dictionary in puertas:
			_agregar_rebaje(rebajes[vid], curva, CatEdif.local_a_mundo_2d(o, puerta.pos), 0.64)
		if puertas.is_empty() and tipo != "P10" and not CatEdif.tiene_garaje(tipo):
			_agregar_rebaje(rebajes[vid], curva, o.acceso, 0.64, o.frente)
	return rebajes


func _agregar_rebaje(salida: Array, curva: Curve2D, acceso: Vector2, radio: float, eje := Vector2.INF) -> void:
	var s := curva.get_closest_offset(eje if eje.is_finite() else acceso)
	var marco := Trazado.marco(curva, s)
	var lado := signf((acceso - marco[0]).dot(marco[2]))
	if lado != 0.0:
		salida.append({s = s, lado = lado, radio = radio})


func crear_preview_via(ciudad: Ciudad, v: Dictionary, cfg: Dictionary, previa := {}) -> ArrayMesh:
	return _malla_preview(ciudad, v, cfg, previa, false, Callable(), null)


func presentar_preview(ciudad: Ciudad, v: Dictionary, cfg: Dictionary, previa := {},
		altura := Callable(), visual: MeshInstance3D = null) -> ArrayMesh:
	restaurar_preview()
	return _malla_preview(ciudad, v, cfg, previa, true, altura, visual)


func restaurar_preview() -> void:
	for nodo: MeshInstance3D in _ocultas_preview:
		if is_instance_valid(nodo):
			nodo.set_instance_shader_parameter(&"modo_preview", 0)
	_ocultas_preview.clear()


func _malla_preview(ciudad: Ciudad, v: Dictionary, cfg: Dictionary, previa: Dictionary,
		sustituir: bool, altura: Callable, visual: MeshInstance3D) -> ArrayMesh:
	var red := previa if not previa.is_empty() else {vias = ciudad.vias, nodos = ciudad.nodos}
	var vias: Dictionary = red.vias.duplicate()
	var vid := int(v.id)
	vias[vid] = v.duplicate()
	vias[vid].acera_cfg = Trazado.acera(v, cfg)
	var caja: Rect2 = v.caja
	if ciudad.vias.has(vid):
		caja = caja.merge(ciudad.vias[vid].caja)
	var corte := caja.grow(5.0)
	# Un margen mantiene los recortes que llegan desde la celda vecina.
	var limites: Array[Rect2] = [corte.grow(1.0)]
	var superficies := _superficies(ciudad, vias, red.nodos, limites)
	var g := Geo.new()
	if sustituir:
		for geometria: Geo in superficies.vias.values():
			_anexar(g, geometria)
		if visual:
			var zona := Vector4(corte.position.x, corte.position.y, corte.end.x, corte.end.y)
			visual.set_instance_shader_parameter(&"region_preview", zona)
			visual.set_instance_shader_parameter(&"modo_preview", 2)
			for conjunto: Dictionary in [_por_via, _por_cruce]:
				for mi: MeshInstance3D in conjunto.values():
					var caja_3d := mi.get_aabb()
					var caja_2d := Rect2(Vector2(caja_3d.position.x, caja_3d.position.z), Vector2(caja_3d.size.x, caja_3d.size.z))
					if caja_2d.intersects(corte, true):
						mi.set_instance_shader_parameter(&"region_preview", zona)
						mi.set_instance_shader_parameter(&"modo_preview", 1)
						_ocultas_preview.append(mi)
	else:
		_anexar(g, superficies.vias.get(vid))
	for datos: Dictionary in superficies.cruces.values():
		if sustituir or datos.vias.has(vid):
			_anexar(g, datos.malla)
	if altura.is_valid():
		for i in g.puntos.size():
			var p := g.puntos[i]
			var horizontal := Vector2(p.x, p.z)
			p.y += float(altura.call(horizontal)) - ciudad.altura(horizontal)
			g.puntos[i] = p
	return null if g.indices.is_empty() else g.malla()


func invalidar_area(_ciudad: Ciudad, _area: Rect2) -> void:
	_revision_cache = -1


func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	var cid := ciudad.get_instance_id()
	if _ciudad_id_cache == cid and _revision_cache == ciudad.revision:
		return
	if _ciudad_id_cache != cid:
		limpiar()
	_ciudad_id_cache = cid
	_revision_cache = ciudad.revision
	var superficies := _superficies(ciudad, ciudad.vias, ciudad.nodos)
	_quitar_ausentes(_por_via, _firmas_via, superficies.vias)
	_quitar_ausentes(_por_cruce, _firmas_cruce, superficies.cruces)
	for vid: int in superficies.vias:
		_actualizar_si_cambio(_por_via, _firmas_via, vid, superficies.vias[vid])
	for n: Vector2i in superficies.cruces:
		_actualizar_si_cambio(_por_cruce, _firmas_cruce, n, superficies.cruces[n].malla)


func _superficies(ciudad: Ciudad, vias: Dictionary, nodos: Dictionary, limites: Array[Rect2] = []) -> Dictionary:
	var plan := _planificar(vias, nodos)
	var recorte := Recorte.new()
	recorte.calzadas(vias, limites)
	var salida := {vias = {}, cruces = {}}
	var recintos := {}
	for recinto: Dictionary in Cruces.recintos_residuales(vias, nodos):
		if not _recinto_libre(ciudad, recinto.contorno):
			continue
		if not recintos.has(recinto.nodo):
			recintos[recinto.nodo] = []
		recintos[recinto.nodo].append(recinto)
		if not plan.cruces.has(recinto.nodo):
			plan.cruces[recinto.nodo] = []
	var cruces: Array = plan.cruces.keys()
	cruces.sort()
	# Primero se reserva el pavimento del encuentro. Es parte de la misma
	# superficie de circulación para todos los brazos, incluso los de otro cruce.
	for n: Vector2i in cruces:
		if not Recorte.toca_limites(Rect2(Vector2(n), Vector2.ZERO).grow(20.0), limites):
			continue
		var asfalto := Geo.new()
		var relacionadas := {}
		for par: Dictionary in plan.cruces[n]:
			relacionadas[par.a.id] = true
			relacionadas[par.b.id] = true
			_construir_esquina(null, asfalto, ciudad, vias, par)
		for recinto: Dictionary in recintos.get(n, []):
			for id: int in recinto.vias:
				relacionadas[id] = true
			var puntos: PackedVector2Array = recinto.contorno
			var indices := Geometry2D.triangulate_polygon(puntos)
			for i in range(0, indices.size(), 3):
				_tri(asfalto, _vertice(ciudad, puntos[indices[i]], 0.024), _vertice(ciudad, puntos[indices[i + 1]], 0.024),
					_vertice(ciudad, puntos[indices[i + 2]], 0.024), Color(0.29, 0.29, 0.30, 0.8), Vector3.UP)
		salida.cruces[n] = {vias = relacionadas, malla = recorte.recortar(asfalto, -1, -1, limites)}
	var rebajes := _recolectar_rebajes(ciudad)
	var ids: Array = vias.keys()
	ids.sort()
	for vid: int in ids:
		if vid <= 0 or not Recorte.toca_limites(vias[vid].caja, limites):
			continue
		var g := Geo.new()
		_construir_via(g, ciudad, vias[vid], rebajes.get(vid, []), plan.vias.get(vid, []))
		salida.vias[vid] = recorte.recortar(g, vid, vid, limites)
	var siguiente := int(ids.back()) + 1 if not ids.is_empty() else 1
	for n: Vector2i in salida.cruces:
		var g := Geo.new()
		for par: Dictionary in plan.cruces[n]:
			_construir_esquina(g, null, ciudad, vias, par)
		_anexar(salida.cruces[n].malla, recorte.recortar(g, siguiente, -1, limites))
		siguiente += 1
	return salida


func _recinto_libre(ciudad: Ciudad, poligono: PackedVector2Array) -> bool:
	for objeto: Dictionary in ciudad.objetos.values():
		if objeto.clase == "via":
			continue
		for p: Vector2 in poligono:
			if ciudad.distancia(objeto, p) < 0.15:
				return false
		if Geometry2D.is_point_in_polygon(objeto.p, poligono):
			return false
	return true


func _anexar(destino: Geo, origen: Geo) -> void:
	if not origen:
		return
	var base := destino.puntos.size()
	destino.puntos.append_array(origen.puntos)
	destino.tonos.append_array(origen.tonos)
	destino.normales.append_array(origen.normales)
	destino.uv.append_array(origen.uv)
	for i: int in origen.indices:
		destino.indices.append(base + i)


func _quitar_ausentes(nodos: Dictionary, firmas: Dictionary, presentes: Dictionary) -> void:
	for k: Variant in firmas.keys():
		if not presentes.has(k):
			if nodos.has(k):
				nodos[k].free()
				nodos.erase(k)
			firmas.erase(k)


func _actualizar_si_cambio(nodos: Dictionary, firmas: Dictionary, clave: Variant, g: Geo) -> void:
	var firma := hash([g.puntos, g.indices, g.uv, g.tonos])
	if firmas.get(clave) == firma:
		return
	firmas[clave] = firma
	_actualizar_malla(nodos, clave, g)


func _actualizar_malla(nodos: Dictionary, clave: Variant, g: Geo) -> void:
	if g.puntos.is_empty():
		if nodos.has(clave):
			nodos[clave].free()
			nodos.erase(clave)
		return
	var mi: MeshInstance3D = nodos.get(clave)
	if not mi:
		mi = MeshInstance3D.new()
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodos[clave] = mi
		add_child(mi)
	mi.mesh = g.malla()


func _planificar(vias: Dictionary, nodos: Dictionary) -> Dictionary:
	var plan := {vias = {}, cruces = {}}
	for n: Vector2i in nodos:
		var pares := Cruces.planificar(Ciudad.brazos_cruce(vias, nodos, n))
		if pares.is_empty():
			continue
		plan.cruces[n] = pares
		for par: Dictionary in pares:
			for c: Dictionary in [par.a, par.b]:
				c.unida = minf(float(par.a.ancho), float(par.b.ancho)) > 0.0 and par.a.id > 0 and par.b.id > 0
				if c.id > 0 and c.ancho > 0.0:
					if not plan.vias.has(c.id):
						plan.vias[c.id] = []
					plan.vias[c.id].append(c)
	return plan


func _factor_rebaje(lado: float, rebajes: Array, s: float, largo: float, cortes: Array) -> float:
	var f := smoothstep(0.0, 0.9, minf(s, largo - s))
	for corte: Dictionary in cortes:
		if lado == float(corte.lado):
			f = minf(f, smoothstep(0.0, 0.9, absf(s - float(corte.s))))
	for rebaje: Dictionary in rebajes:
		if lado == float(rebaje.lado):
			f = minf(f, smoothstep(float(rebaje.radio), float(rebaje.radio) + 0.65, absf(s - float(rebaje.s))))
	return f


func _cara_orientada(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, normal: Vector3, metros: Array[Vector2] = []) -> void:
	var i := g.puntos.size()
	if (c - a).cross(b - a).dot(normal) >= 0.0:
		g.cara(a, b, c, d, col, normal)
	else:
		g.cara(a, d, c, b, col, normal)
		if not metros.is_empty():
			metros = [metros[0], metros[3], metros[2], metros[1]]
	for j in metros.size():
		g.uv[i + j] = metros[j]


func _piso(g: Geo, interior: Array[Vector3], exterior: Array[Vector3], i: int, col: Color, ancho: float, s: float, t: float) -> void:
	var a := interior[i]
	var b := exterior[i]
	var c := exterior[i + 1]
	var d := interior[i + 1]
	var normal := (b - a).cross(d - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	_cara_orientada(g, a, b, c, d, col, normal, [Vector2(0, s), Vector2(ancho, s), Vector2(ancho, t), Vector2(0, t)])


func _construir_via(g: Geo, ciudad: Ciudad, v: Dictionary, lista_rebajes: Array, cortes: Array) -> void:
	var cfg := Trazado.acera(v)
	if cfg.lado == "ninguno":
		return
	var curva: Curve2D = v.curva
	var largo := float(v.largo)
	var col_base := color_material(cfg.material)
	var est: Array[float] = []
	for corte: Dictionary in cortes:
		var inicio := float(corte.desde)
		var fin := float(corte.hasta)
		est.append_array([maxf(0.0, inicio - 0.9), inicio, fin, minf(largo, fin + 0.9)])
	for rb_it: Dictionary in lista_rebajes:
		var s_rb := float(rb_it.s)
		var r_rb := float(rb_it.get("radio", 2.0))
		for d_off: float in [-r_rb - 0.65, -r_rb, r_rb, r_rb + 0.65]:
			var s_e := clampf(s_rb + d_off, 0.05, largo - 0.05)
			est.append(s_e)
	var estaciones := Trazado.estaciones(curva, est, ciudad.altura)

	var b_calzada := float(v.calzada) * 0.5
	for lado: float in [-1.0, 1.0]:
		if not Trazado.tiene_lado(cfg, lado):
			continue
		var extension := Trazado.ancho_efectivo(v, cfg, lado)
		var ancho_verde := minf(Trazado.FRANJA, maxf(0.0, extension - float(cfg.ancho))) if cfg.franja_verde else 0.0
		var ancho_solera := minf(ANCHO_SOLERA, (extension - ancho_verde) * 0.2)
		var ancho_piso := extension - ancho_verde - ancho_solera
		var puntos_in: Array[Vector3] = []
		var puntos_solera: Array[Vector3] = []
		var puntos_v_end: Array[Vector3] = []
		var puntos_out: Array[Vector3] = []
		var puntos_suelo: Array[Vector3] = []
		var puntos_faldon: Array[Vector3] = []
		var normales_n: Array[Vector3] = []
		var factores: Array[float] = []
		for s: float in estaciones:
			var m := Trazado.marco(curva, s)
			var c_pt := m[0]
			var n := m[2] * lado
			var p_in := c_pt + n * (b_calzada - 0.08)
			var p_sol := c_pt + n * (b_calzada + ancho_solera)
			var p_ve := p_sol + n * ancho_verde
			var p_out := p_ve + n * ancho_piso
			var h_in := ciudad.altura(p_in)
			var h_ve := ciudad.altura(p_ve)
			var h_out := ciudad.altura(p_out)
			var f := _factor_rebaje(lado, lista_rebajes, s, largo, cortes)
			var dy := lerpf(ALTO_REBAJE, ALTO_SOLERA, f)
			puntos_in.append(Vector3(p_in.x, h_in + dy, p_in.y))
			puntos_solera.append(Vector3(p_sol.x, ciudad.altura(p_sol) + dy, p_sol.y))
			puntos_v_end.append(Vector3(p_ve.x, h_ve + dy, p_ve.y))
			puntos_out.append(Vector3(p_out.x, h_out + dy, p_out.y))
			puntos_suelo.append(Vector3(p_in.x, h_in - 0.02, p_in.y))
			puntos_faldon.append(Vector3(p_out.x, h_out - 0.22, p_out.y))
			normales_n.append(Vector3(n.x, 0.0, n.y))
			factores.append(f)

		for i in estaciones.size() - 1:
			var media := (estaciones[i] + estaciones[i + 1]) * 0.5
			var dentro := false
			for corte: Dictionary in cortes:
				if lado == float(corte.lado) and media > float(corte.desde) and media < float(corte.hasta):
					dentro = true
					break
			if dentro:
				continue
			var f_med := (factores[i] + factores[i + 1]) * 0.5
			var es_rebaje := f_med < 0.5
			var col_sol := COLOR_RAMPA if es_rebaje else COLOR_SOLERA
			var col_piso := COLOR_RAMPA if es_rebaje else col_base
			var n_avg := (normales_n[i] + normales_n[i + 1]).normalized()
			# Cara vertical de la solera hacia la calzada (-n_avg).
			_cara_orientada(g, puntos_suelo[i], puntos_in[i], puntos_in[i + 1], puntos_suelo[i + 1], col_sol, -n_avg)
			var desde := estaciones[i]
			var hasta := estaciones[i + 1]
			_piso(g, puntos_in, puntos_solera, i, col_sol, ancho_solera, desde, hasta)
			if ancho_verde > 0.0:
				var verde := COLOR_VERDE if not es_rebaje else col_piso
				_piso(g, puntos_solera, puntos_v_end, i, verde, ancho_verde, desde, hasta)
			_piso(g, puntos_v_end, puntos_out, i, col_piso, ancho_piso, desde, hasta)
			# Faldón exterior asentado al terreno (+n_avg).
			_cara_orientada(g, puntos_out[i], puntos_faldon[i], puntos_faldon[i + 1], puntos_out[i + 1], COLOR_SOLERA, n_avg)


		if not Trazado.cerrada(curva):
			for corte: Dictionary in cortes:
				if lado != float(corte.lado) or bool(corte.unida):
					continue
				for i in estaciones.size():
					if absf(estaciones[i] - float(corte.s)) < 0.005:
						_tapa(g, ciudad, curva, estaciones[i], puntos_in[i], puntos_out[i], float(corte.hacia))
						break
			for indice: int in [0, estaciones.size() - 1]:
				var s := estaciones[indice]
				var libre := true
				for corte: Dictionary in cortes:
					if lado == float(corte.lado) and s >= float(corte.desde) - 0.005 and s <= float(corte.hasta) + 0.005:
						libre = false
						break
				if libre:
					_tapa(g, ciudad, curva, s, puntos_in[indice], puntos_out[indice], -1.0 if indice == 0 else 1.0)


func _tapa(g: Geo, ciudad: Ciudad, curva: Curve2D, s: float, interior: Vector3, exterior: Vector3, signo: float) -> void:
	var tangente := Trazado.marco(curva, s)[1] * signo
	var pi := _vertice(ciudad, Vector2(interior.x, interior.z), -0.055)
	var pe := _vertice(ciudad, Vector2(exterior.x, exterior.z), -0.055)
	_cara_orientada(g, interior, exterior, pe, pi, COLOR_SOLERA, Vector3(tangente.x, 0.0, tangente.y))


func _arco(a: Vector2, b: Vector2, da: Vector2, db: Vector2, t: float) -> Vector2:
	var cuerda := a.direction_to(b)
	var asa := a.distance_to(b) * 0.36
	# Las asas apuntan a la esquina y quedan acotadas por la longitud
	# disponible entre bocas. El recorte com?n resuelve encuentros oblicuos.
	var entrada := a + da * asa * smoothstep(-0.15, 0.2, da.dot(cuerda))
	var salida := b - db * asa * smoothstep(-0.15, 0.2, db.dot(cuerda))
	return a.bezier_interpolate(entrada, salida, b, t)


func _control(a: Vector2, da: Vector2, b: Vector2, db: Vector2, angulo: float) -> Vector2:
	if angulo < PI - 0.14:
		var cruce: Variant = Geometry2D.line_intersects_line(a, da, b, db)
		if cruce != null and a.distance_to(cruce) + b.distance_to(cruce) < 2.2 * a.distance_to(b):
			return cruce
	return a.lerp(b, 0.5)


func _vertice(ciudad: Ciudad, p: Vector2, elevacion: float) -> Vector3:
	return Vector3(p.x, ciudad.altura(p) + elevacion, p.y)


func _tri(g: Geo, a: Vector3, b: Vector3, c: Vector3, col: Color, deseada: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.00000001:
		return
	var i := g.puntos.size()
	if n.dot(deseada) < 0.0:
		n = -n
		var anterior := b
		b = c
		c = anterior
	for p: Vector3 in [a, b, c]:
		g.puntos.append(p)
		g.tonos.append(col)
		g.normales.append(n.normalized())
		g.uv.append(Vector2(-1, 0))
	g.indices.append_array(PackedInt32Array([i, i + 1, i + 2]))


func _construir_esquina(g: Geo, asfalto: Geo, ciudad: Ciudad, vias: Dictionary, par: Dictionary) -> void:
	var a: Dictionary = par.a
	var b: Dictionary = par.b
	if a.id <= 0 or b.id <= 0 or minf(float(a.ancho), float(b.ancho)) <= 0.0:
		return
	var va: Dictionary = vias[a.id]
	var vb: Dictionary = vias[b.id]
	var sa := Trazado.seccion(va, float(a.s), float(a.lado), ciudad.altura)
	var sb := Trazado.seccion(vb, float(b.s), float(b.lado), ciudad.altura)
	var ai: Vector2 = sa.borde_calzada - sa.normal * 0.08
	var bi: Vector2 = sb.borde_calzada - sb.normal * 0.08
	var ao: Vector2 = sa.borde_vereda
	var bo: Vector2 = sb.borde_vereda
	var ci := _control(ai, sa.dir, bi, sb.dir, float(par.angulo))
	var da: Vector2 = sa.dir * float(a.hacia)
	var db: Vector2 = -sb.dir * float(b.hacia)
	var material_a := color_material(Trazado.acera(va).material)
	var material_b := color_material(Trazado.acera(vb).material)
	var angulo := float(par.angulo)
	var uv_s := float(a.s)
	var segmentos := clampi(ceili(maxf(absf(PI - angulo) / 0.11, ai.distance_to(bi) * 2.0)), 2, 28)
	for i in segmentos:
		var t := float(i) / segmentos
		var u := float(i + 1) / segmentos
		var p := _arco(ai, bi, da, db, t)
		var q := _arco(ai, bi, da, db, u)
		var r := _arco(ao, bo, da, db, t)
		var s := _arco(ao, bo, da, db, u)
		if g:
			var pi := _vertice(ciudad, p, ALTO_REBAJE)
			var qi := _vertice(ciudad, q, ALTO_REBAJE)
			var ri := _vertice(ciudad, r, ALTO_REBAJE)
			var si := _vertice(ciudad, s, ALTO_REBAJE)
			var col := material_a if t < 0.5 else material_b
			var metros := p.distance_to(q)
			var uv_fin := uv_s + metros * float(a.hacia)
			var ci_a := p.lerp(r, minf(0.45, (ANCHO_SOLERA + Recorte.BORDE) / maxf(0.001, p.distance_to(r))))
			var ci_b := q.lerp(s, minf(0.45, (ANCHO_SOLERA + Recorte.BORDE) / maxf(0.001, q.distance_to(s))))
			var solera_a := _vertice(ciudad, ci_a, ALTO_REBAJE)
			var solera_b := _vertice(ciudad, ci_b, ALTO_REBAJE)
			_piso(g, [pi, qi], [solera_a, solera_b], 0, COLOR_SOLERA, pi.distance_to(solera_a), uv_s, uv_fin)
			_piso(g, [solera_a, solera_b], [ri, si], 0, col, solera_a.distance_to(ri), uv_s, uv_fin)
			uv_s = uv_fin
			var normal := Vector3(p.x - r.x, 0.0, p.y - r.y)
			var suelo_p := _vertice(ciudad, p, -0.03)
			var suelo_q := _vertice(ciudad, q, -0.03)
			_tri(g, suelo_p, pi, qi, COLOR_SOLERA, normal)
			_tri(g, suelo_p, qi, suelo_q, COLOR_SOLERA, normal)
			var suelo_r := _vertice(ciudad, r, -0.22)
			var suelo_s := _vertice(ciudad, s, -0.22)
			_tri(g, ri, suelo_r, si, COLOR_SOLERA, -normal)
			_tri(g, suelo_r, suelo_s, si, COLOR_SOLERA, -normal)
		if asfalto and angulo < PI - 0.14:
			var color_asfalto := Color(0.29, 0.29, 0.30, 0.8)
			_tri(asfalto, _vertice(ciudad, ci, 0.018), _vertice(ciudad, p, 0.018), _vertice(ciudad, q, 0.018), color_asfalto, Vector3.UP)
