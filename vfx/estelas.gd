extends Node3D
## Se reserva un máximo de ocho estelas en el entorno inmediato de la cámara.

const Datos = preload("res://simulation/vehicles/transito.gd")
var cupos: Array[MeshInstance3D] = []
var material := ShaderMaterial.new()
const MARCAS := 48
const DURACION_MARCA := 12.
var _marcas := MultiMeshInstance3D.new()
var _edades := PackedFloat32Array()
var _indice_marca := 0
var _ultima_marca := Vector3.INF
var _hay_marcas := false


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
	var pisada := PlaneMesh.new()
	pisada.size = Vector2(.17,1.2)
	var goma := StandardMaterial3D.new()
	goma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	goma.vertex_color_use_as_albedo = true
	goma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pisada.material = goma
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_colors = true
	lote.mesh = pisada
	lote.instance_count = MARCAS
	_marcas.multimesh = lote
	_marcas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marcas)
	limpiar()


func limpiar() -> void:
	_ultima_marca = Vector3.INF
	_indice_marca = 0
	_hay_marcas = false
	_marcas.hide()
	if not _marcas.multimesh:
		return
	_edades.resize(MARCAS)
	_edades.fill(-1.)
	for i in MARCAS:
		_marcas.multimesh.set_instance_color(i,Color.TRANSPARENT)


func _marcar(trafico: Datos,t: float) -> void:
	var motor := trafico.conductor
	if motor and motor.firme and motor.apoyado and motor.velocidad.length_squared()>25.:
		var deriva := absf(motor.velocidad.cross(motor.coche.eje))
		var desliza := deriva>1.8 or motor.mano
		var pose := motor.pose
		var trasera := pose.origin+pose.basis.z*motor.batalla*.5
		if desliza and trasera.distance_squared_to(_ultima_marca)>.95:
			for lado: float in [-1.,1.]:
				var p := trasera+pose.basis.x*lado*(motor.coche.mitad.y-.15)
				p.y = trafico.mapa.altura(p.x,p.z)+.026
				var direccion := Vector3(motor.velocidad.x,0.,motor.velocidad.y).normalized()
				var eje := Basis.looking_at(direccion,Vector3.UP)
				_edades[_indice_marca] = t
				_marcas.multimesh.set_instance_transform(_indice_marca,Transform3D(eje,p))
				_marcas.multimesh.set_instance_color(_indice_marca,Color(.10,.09,.084,.22))
				_indice_marca = (_indice_marca+1)%MARCAS
			_ultima_marca = trasera
			_hay_marcas = true
			_marcas.show()
	if not _hay_marcas:
		return
	_hay_marcas = false
	for i in MARCAS:
		if _edades[i]<0.:
			continue
		var edad := t-_edades[i]
		var opacidad := .22*(1.-smoothstep(2.,DURACION_MARCA,edad))
		_marcas.multimesh.set_instance_color(i,Color(.10,.09,.084,opacidad))
		if edad>=DURACION_MARCA:
			_edades[i] = -1.
		else:
			_hay_marcas = true
	_marcas.visible = _hay_marcas


func actualizar(trafico: Datos,coches: Array[MeshInstance3D],foco: Vector3,t: float,viento: Vector2) -> void:
	_marcar(trafico,t)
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
			polvo = r.id<0 or ciudad.vias[r.id].tipo=="Tierra" or r.d>3.48
		var motor := trafico.conductor
		var humo := motor!=null and motor.coche.id==v.id and motor.apoyado and (
			absf(motor.velocidad.cross(motor.coche.eje))>2. or motor.mano or motor.impacto>.28)
		if not polvo and not humo and (not Datos.es_pesado(v.tipo) or v.aceleracion<.42):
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
