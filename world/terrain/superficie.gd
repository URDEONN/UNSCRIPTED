extends Node3D

const Comarca = preload("res://world/generation/comarca.gd")
const PASO := 64
var material := ShaderMaterial.new()


var urbana := {}
var pintura := {}
var piezas := {}
var pendientes := {}
var indices := PackedInt32Array()
var periodo: float

func refrescar(mapa: Comarca) -> void:
	for pos: Vector2i in pendientes:
		_parcela(mapa,pos.x,pos.y)
	pendientes.clear()

func construir(mapa: Comarca) -> void:
	material.shader = preload("res://rendering/shaders/suelo.gdshader")
	indices.clear()
	for j in PASO:
		for i in PASO:
			var a := j*(PASO+1)+i
			var b := a+PASO+1
			indices.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1]))
	periodo = mapa.longitud/roundf(mapa.longitud/6.2)
	for z in range(-256,256,PASO):
		for x in range(-256,256,PASO):
			_parcela(mapa,x,z)


func _parcela(mapa: Comarca, ox: int, oz: int) -> void:
	var puntos := PackedVector3Array()
	var normales := PackedVector3Array()
	var datos := PackedColorArray()
	var perfil := PackedVector2Array()
	var via := PackedVector2Array()
	var h := mapa.altitudes
	for z in range(oz,oz+PASO+1):
		for x in range(ox,ox+PASO+1):
			var k := (z+256)*513+x+256
			perfil.append(urbana.get(k,Vector2(8,0)))
			puntos.append(Vector3(x,h[k],z))
			var dx := h[k-int(x>-256)]-h[k+int(x<256)]
			var dz := h[k-513*int(z>-256)]-h[k+513*int(z<256)]
			normales.append(Vector3(dx,2,dz).normalized())
			var dir := mapa.eje(mapa.estaciones[k]+0.8)-mapa.eje(mapa.estaciones[k]-0.8)
			var lado := (Vector3(x,0,z)-mapa.eje(mapa.estaciones[k])).dot(dir.cross(Vector3.UP))
			var fase := TAU*mapa.estaciones[k]/periodo
			via.append(pintura.get(k,Vector2(mapa.distancias[k]*signf(lado), cos(fase))))
			datos.append(Color(mapa.bosque(x,z),0.5+0.5*mapa.humedad.get_noise_2d(x,z),
				0.5+0.5*mapa.mancha.get_noise_2d(x,z), 0. if pintura.has(k) else minf(1.0,mapa.distancias[k]/10.0)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = puntos
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_COLOR] = datos
	arrays[Mesh.ARRAY_TEX_UV] = via
	arrays[Mesh.ARRAY_TEX_UV2] = perfil
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var pos := Vector2i(ox,oz)
	if piezas.has(pos):
		piezas[pos].mesh = m
		return
	var trozo := MeshInstance3D.new()
	trozo.mesh = m
	trozo.material_override = material
	trozo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trozo)
	piezas[pos] = trozo
