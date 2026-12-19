extends RefCounted
## Constructor de superficies con color por vértice. Coordenadas en metros.

var puntos := PackedVector3Array()
var tonos := PackedColorArray()
var normales := PackedVector3Array()
var uv := PackedVector2Array()
var indices := PackedInt32Array()


func cara(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tinte: Color,n := Vector3.ZERO,hoja := false) -> void:
	var i := puntos.size()
	if n == Vector3.ZERO:
		n = (c-a).cross(b-a).normalized()
	for p: Vector3 in [a,b,c,d]:
		puntos.append(p)
		tonos.append(tinte)
		normales.append(n)
	uv.append(Vector2(0,1))
	uv.append(Vector2(1,1))
	uv.append(Vector2(1,0))
	uv.append(Vector2.ZERO)
	if not hoja:
		for j in 4:
			uv[i+j].x -= 2
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))


func vara(a: Vector3,b: Vector3,r: float,punta: float,color: Color,lados := 5) -> void:
	var eje := (b-a).normalized()
	var lado := eje.cross(Vector3.FORWARD if absf(eje.z)<0.95 else Vector3.RIGHT).normalized()
	for i in lados:
		var otro := lado.rotated(eje,TAU/lados)
		cara(a+otro*r,a+lado*r,b+lado*punta,b+otro*punta,color,(lado+otro).normalized())
		lado = otro


func malla() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = puntos
	arrays[Mesh.ARRAY_COLOR] = tonos
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
