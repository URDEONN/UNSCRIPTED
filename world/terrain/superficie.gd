extends Node3D

const Comarca = preload("res://world/generation/comarca.gd")
const PASO := 64
const PAV_IDS := {"asfalto": 1, "hormigon": 2, "adoquin": 3, "maicillo": 4, "tierra": 5, "cesped": 6}
var material := ShaderMaterial.new()
var _pav_bytes := PackedByteArray()
var _pav_img: Image
var _pav_tex: ImageTexture

func _init() -> void:
	_pav_bytes.resize(513 * 513)
	_pav_bytes.fill(0)
	_pav_img = Image.create_from_data(513, 513, false, Image.FORMAT_R8, _pav_bytes)
	_pav_tex = ImageTexture.create_from_image(_pav_img)

func actualizar_pavimentos(pavs: Dictionary) -> void:
	_pav_bytes.fill(0)
	var alguno := false
	for kv: Variant in pavs:
		var k: Vector2i = kv
		if k.x < -256 or k.x > 255 or k.y < -256 or k.y > 255:
			continue
		var pid: int = int(PAV_IDS.get(str(pavs[k]), 0))
		if pid <= 0:
			continue
		_pav_bytes[(k.y + 256) * 513 + (k.x + 256)] = pid * 32
		alguno = true
	_pav_img.set_data(513, 513, false, Image.FORMAT_R8, _pav_bytes)
	_pav_tex.update(_pav_img)
	material.set_shader_parameter("pavimento_mapa", _pav_tex)
	material.set_shader_parameter("usar_pavimento", alguno)


var urbana := {}
var pintura := {}
var rutas := {}
const FORMATO := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const NATURAL := Vector4(8.,0.,0.,0.)
var piezas := {}
var superficies := {}
var rural := PackedVector2Array()
var pendientes := {}
var indices := PackedInt32Array()
var periodo: float

func marcar(x: int,z: int) -> void:
	# Ambos lados comparten los vértices del límite y necesitan su normal vecina.
	for a in range(maxi(-4,floori((x-2)/64.)),mini(3,floori((x+1)/64.))+1):
		for b in range(maxi(-4,floori((z-2)/64.)),mini(3,floori((z+1)/64.))+1):
			var key := Vector2i(a,b)*PASO
			var zona := Rect2i(x-1,z-1,3,3)
			pendientes[key] = pendientes[key].merge(zona) if pendientes.has(key) else zona

func refrescar(mapa: Comarca) -> void:
	for pos: Vector2i in pendientes:
		var rect: Rect2i = pendientes[pos].intersection(Rect2i(pos,Vector2i.ONE*(PASO+1)))
		var datos: Array = superficies[pos]
		var puntos: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
		var normales: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
		var ruta: PackedFloat32Array = datos[Mesh.ARRAY_CUSTOM0]
		var marcas: PackedFloat32Array = datos[Mesh.ARRAY_CUSTOM1]
		var perfil: PackedVector2Array = datos[Mesh.ARRAY_TEX_UV2]
		var h := mapa.altitudes
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var k := (z+256)*513+x+256
				var i := (z-pos.y)*(PASO+1)+x-pos.x
				puntos[i].y = h[k]
				var dx := h[k-int(x>-256)]-h[k+int(x<256)]
				var dz := h[k-513*int(z>-256)]-h[k+513*int(z<256)]
				normales[i] = Vector3(dx,2,dz).normalized()
				perfil[i] = urbana.get(k,Vector2(8,8))
				var seccion: Vector4 = rutas.get(k,NATURAL)
				var pintura_vial: Vector4 = pintura.get(k,Vector4.ZERO)
				for j in 4:
					ruta[4*i+j] = seccion[j]
					marcas[4*i+j] = pintura_vial[j]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,datos,[],{},FORMATO)
		piezas[pos].mesh = m
	pendientes.clear()

func construir(mapa: Comarca) -> void:
	material.shader = preload("res://rendering/shaders/suelo.gdshader")
	material.set_shader_parameter("pavimento_mapa", _pav_tex)
	material.set_shader_parameter("usar_pavimento", false)
	indices.clear()
	rural.resize(mapa.altitudes.size())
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
	var ruta := PackedFloat32Array()
	var marcas := PackedFloat32Array()
	marcas.resize((PASO+1)*(PASO+1)*4)
	var h := mapa.altitudes
	for z in range(oz,oz+PASO+1):
		for x in range(ox,ox+PASO+1):
			var k := (z+256)*513+x+256
			perfil.append(urbana.get(k,Vector2(8,8)))
			puntos.append(Vector3(x,h[k],z))
			var dx := h[k-int(x>-256)]-h[k+int(x<256)]
			var dz := h[k-513*int(z>-256)]-h[k+513*int(z<256)]
			normales.append(Vector3(dx,2,dz).normalized())
			var dir := mapa.eje(mapa.estaciones[k]+0.8)-mapa.eje(mapa.estaciones[k]-0.8)
			var lado := (Vector3(x,0,z)-mapa.eje(mapa.estaciones[k])).dot(dir.cross(Vector3.UP))
			var fase := TAU*mapa.estaciones[k]/periodo
			rural[k] = Vector2(mapa.distancias[k]*signf(lado),cos(fase))
			via.append(rural[k])
			ruta.append(NATURAL.x)
			ruta.append(NATURAL.y)
			ruta.append(NATURAL.z)
			ruta.append(NATURAL.w)
			datos.append(Color(mapa.bosque(x,z),0.5+0.5*mapa.humedad.get_noise_2d(x,z),
				0.5+0.5*mapa.mancha.get_noise_2d(x,z), minf(1.0,mapa.distancias[k]/10.0)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = puntos
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_COLOR] = datos
	arrays[Mesh.ARRAY_TEX_UV] = via
	arrays[Mesh.ARRAY_TEX_UV2] = perfil
	arrays[Mesh.ARRAY_CUSTOM0] = ruta
	arrays[Mesh.ARRAY_CUSTOM1] = marcas
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FORMATO)
	var pos := Vector2i(ox,oz)
	superficies[pos] = arrays
	var trozo := MeshInstance3D.new()
	trozo.mesh = m
	trozo.material_override = material
	trozo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trozo)
	piezas[pos] = trozo
