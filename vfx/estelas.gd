extends Node3D
## Se reserva un máximo de ocho estelas en el entorno inmediato de la cámara.

const Datos = preload("res://simulation/vehicles/transito.gd")
var cupos: Array[MeshInstance3D] = []
var material := ShaderMaterial.new()


func _ready() -> void:
	material.shader = preload("res://rendering/shaders/estela.gdshader")
	var plano := QuadMesh.new()
	plano.size = Vector2(1.2,1.2)
	for i in 8:
		var nodo := MeshInstance3D.new()
		nodo.mesh = plano
		nodo.material_override = material
		nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo.visible = false
		add_child(nodo)
		cupos.append(nodo)


func actualizar(trafico: Datos,coches: Array[MeshInstance3D],foco: Vector3,t: float,viento: Vector2) -> void:
	var usados := 0
	for v in trafico.flota:
		if v.en_reserva or not coches[v.id].visible:
			continue
		var pose := coches[v.id].transform
		if pose.origin.distance_squared_to(foco)>6400. or v.velocidad<2.:
			continue
		var p: Vector3 = pose.origin+pose.basis.z*(Datos.LARGOS[v.tipo]*.51)
		var polvo := trafico.mapa.distancia(p.x,p.z)>3.48
		if polvo and trafico.desvio and (trafico.libres.has(v.id) or trafico.desvio.coche==v.id):
			var ciudad := trafico.desvio.ciudad
			var r := ciudad.cerca(Vector2(p.x,p.z))
			polvo = ciudad.vias[r.id].tipo=="Tierra" or r.d>3.48
		if not polvo and (not Datos.es_pesado(v.tipo) or v.aceleracion<.42):
			continue
		var fase := fposmod(t*1.8+v.id*.61,1.)
		var nodo := cupos[usados]
		nodo.position = p+Vector3(viento.x,.76,viento.y)*fase+Vector3.UP*.39+pose.basis.z*fase
		nodo.scale = Vector3.ONE*(.28+fase)
		nodo.set_instance_shader_parameter("fase",fase)
		nodo.set_instance_shader_parameter("polvo",float(polvo))
		nodo.show()
		usados += 1
		if usados==cupos.size():
			break
	for i in range(usados,cupos.size()):
		cupos[i].hide()
