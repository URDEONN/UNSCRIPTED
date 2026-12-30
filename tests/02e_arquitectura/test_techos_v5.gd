extends SceneTree

const Geo = preload("res://world/urbanismo/arquitectura_editor/geometria_arq.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")

var fallos := 0


func _verificar(doc: Dictionary, poli: PackedVector2Array, tipo: String, hueco: Vector2, interior: Vector2, ori: float) -> void:
	doc.techumbres = [Datos.crear_techo(doc, 0, tipo, poli, true, "teja", Color.BROWN, 21.0, 0.3, ori)]
	var malla := Geo.construir_techos_malla(doc)
	var revision := Geo.verificar_malla_valida(malla)
	var caras := malla.get_faces()
	var tapa_hueco := false
	var cubre_interior := false
	for k in range(0, caras.size(), 3):
		var tri := PackedVector2Array()
		for j in 3:
			var pt := caras[k+j]
			tri.append(Vector2(pt.x, pt.z))
		if Topo.area_poligono(tri) > 0.0001:
			tapa_hueco = tapa_hueco or Geometry2D.is_point_in_polygon(hueco, tri)
			cubre_interior = cubre_interior or Geometry2D.is_point_in_polygon(interior, tri)
	var ok := bool(revision.ok) and not tapa_hueco and cubre_interior
	print("V5 ", tipo, " valido=", ok, " patio cubierto=", tapa_hueco, " interior=", cubre_interior, " ", revision)
	if not ok:
		fallos += 1


func _initialize() -> void:
	var doc := Datos.crear_documento()
	var en_l := PackedVector2Array([Vector2.ZERO, Vector2(8,0), Vector2(8,3), Vector2(3,3), Vector2(3,8), Vector2(0,8)])
	for tipo: String in Datos.TIPOS_TECHO:
		_verificar(doc, en_l, tipo, Vector2(5.5,5.2), Vector2(1,6), 0.37)
	var en_t := PackedVector2Array([Vector2(0,0),Vector2(9,0),Vector2(9,3),Vector2(6,3),Vector2(6,9),Vector2(3,9),Vector2(3,3),Vector2(0,3)])
	var en_u := PackedVector2Array([Vector2(0,0),Vector2(9,0),Vector2(9,9),Vector2(6,9),Vector2(6,3),Vector2(3,3),Vector2(3,9),Vector2(0,9)])
	for tipo: String in Datos.TIPOS_TECHO:
		_verificar(doc, en_t, tipo, Vector2(1,7), Vector2(4,6), 0.0)
		_verificar(doc, en_u, tipo, Vector2(4,7), Vector2(1,6), 0.0)
	var arriba := Datos.crear_planta(doc, 1)
	arriba.habitaciones = [{"poligono": Topo.rect_poligono(Vector2.ZERO, 4, 4)}]
	doc.plantas.append(arriba)
	for tipo: String in Datos.TIPOS_TECHO:
		_verificar(doc, Topo.rect_poligono(Vector2.ZERO, 9, 10), tipo, Vector2(1,0.5), Vector2(3.7,0.9), 0.0)
	print("TEST_TECHOS_V5_FIN fallos=", fallos)
	quit(1 if fallos else 0)
