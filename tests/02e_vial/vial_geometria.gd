extends SceneTree

const Comarca = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Veredas = preload("res://world/urbanismo/veredas.gd")
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
const Demarcaciones = preload("res://world/urbanismo/demarcaciones.gd")
const Cruces = preload("res://world/urbanismo/vial_02e/cruces.gd")
const Casos = preload("res://scenes/02e_vial/casos.gd")
const Miniaturas = preload("res://ui/02e_vial/miniaturas.gd")

var fallos := 0
var casos := 0
var mapa: Comarca
var veredas := Veredas.new()


func _initialize() -> void:
	_ejecutar.call_deferred()


func _exigir(ok: bool, etiqueta: String) -> void:
	if not ok:
		fallos += 1
		push_error(etiqueta)


func _ejecutar() -> void:
	mapa = Comarca.new(37127, Comarca.HISTORICO)
	for z in 513:
		for x in 513:
			mapa.altitudes[z * 513 + x] = (x - z) * 0.035
	var ciudad := Ciudad.new(mapa)
	var cfg := {lado = "ambos", ancho = 2.5, material = "hormigon", franja_verde = false}
	for giro: int in [15, 30, 45, 90, 135, 180, 360]:
		var curva := _arco(16.0, deg_to_rad(giro), Vector2(125.0, 130.0))
		_forma(ciudad, curva, cfg, "arco %d grados" % giro)
	var cerrada := ciudad.dict_via(_arco(5.0, PI), "Calle", 1)
	_exigir(not Trazado.validar(cerrada, cfg).is_empty(), "debe avisar cuando el offset interior se pliega")
	var ajustable := ciudad.dict_via(_arco(6.0, PI), "Calle", 1)
	_exigir(Trazado.validar(ajustable, {lado = "ninguno"}).is_empty(), "una calzada viable permite quitar la vereda incompatible")
	var retorno := Curve2D.new()
	retorno.add_point(Vector2.ZERO, Vector2.ZERO, Vector2(35.0, 0.0))
	retorno.add_point(Vector2(11.0, 0.0), Vector2(24.0, 0.0))
	var via_retorno := ciudad.dict_via(retorno, "Calle", 1)
	_exigir(not via_retorno.error.is_empty() or not Trazado.validar(via_retorno, cfg).is_empty(),
		"un retorno colineal que pliega el borde es invalido")
	var sinuosa := Curve2D.new()
	sinuosa.bake_interval = 0.4
	sinuosa.add_point(Vector2(100, 110), Vector2.ZERO, Vector2(20, 20))
	sinuosa.add_point(Vector2(165, 110), Vector2(-20, -20))
	_forma(ciudad, sinuosa, cfg, "S con inflexion")
	var simple := Curve2D.new()
	simple.add_point(Vector2.ZERO)
	simple.add_point(Vector2(sinuosa.get_baked_length(), 0))
	_exigir(Trazado.estaciones(sinuosa).size() > Trazado.estaciones(simple).size(),
		"la inflexi?n recibe m?s resoluci?n que la recta equivalente")
	_exigir(Trazado.marco(sinuosa, 0.0)[1].dot(sinuosa.get_point_out(0).normalized()) > 0.999,
		"el marco conserva la tangente de entrada")
	for largo: float in [9.5, 92.0]:
		var recta := Curve2D.new()
		recta.add_point(Vector2(105.0, 156.0))
		recta.add_point(Vector2(105.0 + largo, 156.0))
		for lado: String in ["ambos", "izquierda", "derecha", "ninguno"]:
			for ancho: float in [1.5, 2.0, 2.5]:
				for material: String in Trazado.MATERIALES:
					_forma(ciudad, recta, {lado = lado, ancho = ancho, material = material,
						franja_verde = lado == "derecha"}, "%s %s %s %s" % [largo, lado, ancho, material])
	_cruce(Vector2(165, 155), Vector2(165, 207), "T")
	_cruce(Vector2(165, 117), Vector2(165, 207), "X")
	_cruce(Vector2(123, 143), Vector2(202, 205), "oblicuo")
	_cruces_cercanos()
	_recinto_entre_dos_curvas()
	_demarcaciones_cercanas()
	_historial()
	_miniaturas()
	veredas.free()
	print("02E_VIAL_GEOMETRIA_FALLOS=", fallos, " CASOS=", casos)
	quit(int(fallos != 0))


func _arco(radio: float, angulo: float, centro := Vector2.ZERO) -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = 0.4
	var n := ceili(angulo / (PI * 0.5))
	var paso := angulo / float(n)
	var k := 4.0 * radio / 3.0 * tan(paso * 0.25)
	for i in n + 1:
		var radial := Vector2.from_angle(i * paso)
		var tangente := Vector2(-radial.y, radial.x)
		c.add_point(centro + radial * radio, -tangente * k, tangente * k)
	return c


func _forma(ciudad: Ciudad, c: Curve2D, cfg: Dictionary, etiqueta: String) -> void:
	casos += 1
	var v := ciudad.dict_via(c, "Calle", 1)
	_exigir(not v.error and Trazado.validar(v, cfg).is_empty(), "%s trazado %s, radios %s" % [etiqueta, Trazado.validar(v, cfg), v.radios_borde])
	var m := veredas.crear_preview_via(ciudad, v, cfg, {vias = {}, nodos = {}})
	var sin_acera := str(cfg.lado) == "ninguno"
	_exigir((m == null) == sin_acera, "%s debe generar la geometria pedida" % etiqueta)
	if not m:
		return
	_malla_valida(m, etiqueta)
	var estaciones := Trazado.estaciones(c, [], ciudad.altura)
	for lado: float in [-1.0, 1.0]:
		var seccion := Trazado.seccion(v, estaciones[estaciones.size() / 2], lado, ciudad.altura, cfg)
		if Trazado.tiene_lado(Trazado.acera(v, cfg), lado):
			_exigir(seccion.borde_calzada.distance_to(seccion.borde_vereda) > 1.45, etiqueta + " ancho")
			var mitad: Vector2 = seccion.borde_calzada.lerp(seccion.borde_vereda, 0.48)
			_exigir(_hay_piso(m, mitad), etiqueta + " continuidad en el perfil interior")


func _malla_valida(m: ArrayMesh, etiqueta: String) -> void:
	var arrays := m.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var valido := true
	for p: Vector3 in vertices:
		valido = valido and p.is_finite()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		valido = valido and (b - a).cross(c - a).length_squared() > 0.00000000001
	_exigir(valido and not indices.is_empty(), etiqueta + " triangulos finitos no degenerados")


func _hay_piso(m: ArrayMesh, punto: Vector2, solo_vereda := false) -> bool:
	var arrays := m.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colores: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		if solo_vereda and colores[indices[i]].a > 0.75:
			continue
		if (c - a).cross(b - a).y > 0.00001 and Geometry2D.is_point_in_polygon(punto,
			PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])):
			return true
	return false


func _cruce(a: Vector2, b: Vector2, nombre: String) -> void:
	casos += 1
	var ciudad := Ciudad.new(mapa)
	var via := ciudad.trazar(Vector2(112, 155), Vector2(216, 155))
	if not ciudad.confirmar(via):
		_exigir(false, nombre + " primera via " + str(via.error))
		return
	var cruce := ciudad.trazar(a, b)
	if not cruce.get("error", "").is_empty():
		_exigir(false, nombre + " segunda via " + str(cruce.error))
		return
	var previa := ciudad.red_previa(cruce)
	var m := veredas.crear_preview_via(ciudad, cruce, cruce.acera_cfg, previa)
	_exigir(m != null and ciudad.nodos.is_empty() and not previa.nodos.is_empty(), nombre + " previsualizar sin mutar")
	_exigir(ciudad.confirmar(cruce), nombre + " confirmar")
	_exigir(ciudad.nodos == previa.nodos, nombre + " contactos coinciden con previa")
	if m:
		_malla_valida(m, nombre)
		var definitiva := veredas.crear_preview_via(ciudad, ciudad.vias[cruce.id], cruce.acera_cfg)
		_exigir(definitiva != null and definitiva.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] ==
			m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], nombre + " malla previa y final con altura fija")


func _cruces_cercanos() -> void:
	casos += 1
	var ciudad := Ciudad.new(mapa)
	_exigir(Casos.encuentro(ciudad) and ciudad.nodos.size() == 4, "probetas con cruces oblicuos pr?ximos")
	_exigir(not Cruces.recintos_residuales(ciudad.vias, ciudad.nodos).is_empty(), "una isla estrecha queda dentro de la superficie conjunta")
	veredas.reconstruir(ciudad)
	var ocupaciones := 0
	var muestras := 0
	for via: Dictionary in ciudad.vias.values():
		if int(via.id) <= 0:
			continue
		for s: int in range(1, floori(via.largo)):
			var marco := Trazado.marco(via.curva, float(s))
			for lado: float in [-0.84, -0.48, 0.0, 0.48, 0.84]:
				var punto := marco[0] + marco[2] * float(via.calzada) * 0.5 * lado
				muestras += 1
				for nodo: MeshInstance3D in veredas.get_children():
					if _hay_piso(nodo.mesh, punto, true):
						ocupaciones += 1
						break
	_exigir(ocupaciones == 0, "veredas dentro de la calzada: %d de %d muestras" % [ocupaciones, muestras])
	print("02E_1_CORREDOR ocupaciones=", ocupaciones, " muestras=", muestras)


func _recinto_entre_dos_curvas() -> void:
	casos += 1
	var ciudad := Ciudad.new(mapa)
	var a := Vector2i(116, 176)
	var b := Vector2i(141, 176)
	var recta := Curve2D.new()
	recta.add_point(a)
	recta.add_point(b)
	var curva := Curve2D.new()
	curva.add_point(a, Vector2.ZERO, Vector2(8.33, 10.0))
	curva.add_point(b, Vector2(-8.33, 10.0))
	var directa := ciudad.dict_via(recta, "Calle", 1)
	var arqueada := ciudad.dict_via(curva, "Calle", 2)
	directa.cortes = {a: 0.0, b: directa.largo}
	arqueada.cortes = {a: 0.0, b: arqueada.largo}
	var vias := {1: directa, 2: arqueada}
	var nodos := {a: {1: 0.0, 2: 0.0}, b: {1: directa.largo, 2: arqueada.largo}}
	var recintos := Cruces.recintos_residuales(vias, nodos)
	_exigir(recintos.size() == 1, "dos calzadas entre dos cruces cierran únicamente el retazo estrecho")
	if recintos.size() == 1:
		_exigir(recintos[0].tramos.size() == 2, "los dos tramos internos comparten la exclusión de pintura")


func _demarcaciones_cercanas() -> void:
	casos += 1
	var ciudad := Ciudad.new(mapa)
	_exigir(Casos.encuentro(ciudad), "montar cruces para demarcaciones")
	var marcas := Demarcaciones.new()
	marcas.reconstruir(ciudad)
	var antes := _cantidad_marcas(marcas)
	_exigir(antes > 0, "los brazos libres conservan marcas")
	for n: Vector2i in ciudad.nodos:
		for nodo: Node in marcas.get_children():
			if nodo is MeshInstance3D:
				_exigir(not _hay_piso(nodo.mesh, Vector2(n)), "el centro del cruce queda libre de pintura")
	var v: Dictionary = ciudad.vias[1]
	ciudad.demoler(v.id)
	marcas.reconstruir(ciudad)
	var despues := _cantidad_marcas(marcas)
	ciudad.revertir()
	marcas.reconstruir(ciudad)
	_exigir(antes != despues and _cantidad_marcas(marcas) == antes, "demoler y rehacer recompone las marcas")
	marcas.free()


func _cantidad_marcas(marcas: Node) -> int:
	var cantidad := 0
	for nodo: Node in marcas.get_children():
		if nodo is MeshInstance3D and not nodo.is_queued_for_deletion():
			cantidad += nodo.mesh.surface_get_array_index_len(0)
	return cantidad


func _historial() -> void:
	casos += 1
	var ciudad := Ciudad.new(mapa)
	var cfg := {lado = "izquierda", ancho = 2.0, material = "adoquin", franja_verde = false}
	var v := ciudad.trazar(Vector2(112, 155), Vector2(171, 155), "Calle", Vector2.INF, false, "doble", false, cfg)
	if not ciudad.confirmar(v):
		_exigir(false, "edicion: inicio " + str(v.error))
		return
	var id := int(v.id)
	_exigir(ciudad.vias[id].acera_cfg == cfg, "construccion confirma exactamente el perfil elegido")
	var seccion := ciudad.seccion_vial(id, 12.0, -1.0)
	_exigir(is_equal_approx(float(seccion.ancho_vereda), 2.0), "consulta borde vial lado izquierdo")
	var otro := {lado = "derecha", ancho = 2.5, material = "baldosa", franja_verde = true}
	_exigir(ciudad.configurar_acera(id, otro) and ciudad.vias[id].acera_cfg == otro, "editar vereda sin demoler")
	ciudad.revertir()
	_exigir(ciudad.vias[id].acera_cfg == cfg, "deshacer vereda sola")
	ciudad.revertir(true)
	_exigir(ciudad.vias[id].acera_cfg == otro, "rehacer vereda sola")
	var inversion := ciudad.convertir(id, "Calle", "par", true)
	_exigir(ciudad.confirmar(inversion) and ciudad.vias[id].acera_cfg == otro, "conversion conserva configuracion de acera")
	var continuacion := ciudad.trazar(Vector2(171, 155), Vector2(218, 155))
	_exigir(ciudad.confirmar(continuacion), "prolongacion con otro tramo")
	for i in range(3):
		ciudad.demoler(continuacion.id)
		_exigir(not ciudad.vias.has(continuacion.id), "demoler extension")
		ciudad.revertir()
		_exigir(ciudad.vias.has(continuacion.id), "restaurar extension")


func _miniaturas() -> void:
	casos += 1
	var mini := Miniaturas.new()
	var perfil := Ciudad.perfil_vial("Calle", "par", false)
	var cfg_a := {lado = "izquierda", ancho = 1.5, material = "hormigon", franja_verde = false}
	var cfg_b := {lado = "derecha", ancho = 2.5, material = "baldosa", franja_verde = true}
	var a: Texture2D = mini.obtener(perfil, true, cfg_a)
	var b: Texture2D = mini.obtener(perfil, true, cfg_b)
	_exigir(a == mini.obtener(perfil, true, cfg_a), "cache por configuracion")
	_exigir(a.get_size() == b.get_size() and a.get_image().get_data() != b.get_image().get_data(),
		"la miniatura cambia de aspecto y conserva su tamano")
	_exigir(a.get_image().get_pixel(0, 0).a == 0.0, "miniatura transparente")
