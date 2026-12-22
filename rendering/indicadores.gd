extends MeshInstance3D

const Mapa = preload("res://world/generation/comarca.gd")
const Datos = preload("res://simulation/vehicles/transito.gd")
var dibujo := ImmediateMesh.new()
var material := StandardMaterial3D.new()
var modo := 0
var firma := 0
var revision := -1
var seleccionado := -1

func _trazo(mapa: Mapa,eje: Curve2D,color: Color,flechas: bool) -> void:
	var pasos := maxi(2,ceili(eje.get_baked_length()/(1.2 if flechas else .6)))
	var previo := eje.sample_baked(0)
	for i in range(1,pasos+1):
		var p := eje.sample_baked(eje.get_baked_length()*i/pasos)
		var b := mapa.lugar(p.x,p.y)+Vector3.UP*.14
		_linea(mapa.lugar(previo.x,previo.y)+Vector3.UP*.14,b,color)
		if flechas and (i%16==8 or (pasos<9 and i==ceili(pasos*.5))):
			for lado: int in [-1,1]:
				var q := p+p.direction_to(previo).rotated(.48*lado)*.98
				_linea(mapa.lugar(q.x,q.y)+Vector3.UP*.14,b,Color.WHITE)
		previo = p

func _red(mapa: Mapa,datos: Datos) -> void:
	var d := datos.desvio
	var red := d.ciudad.red
	revision = red.revision
	var congestion := {}
	for viaje in d.urbanos.values():
		if viaje.espera>=2:
			congestion[viaje.tramos[viaje.indice].id] = true
	for c: Dictionary in red.carriles.values():
		var color := Color("64f3ad")
		if c.via and not red.alcanzables.has(c.inicio):
			color = Color("bdc2d3")
		if congestion.has(c.id) or d.cierres.has(c.via):
			color = Color("ff812b")
		if c.salidas.is_empty():
			color = Color("fe364b")
		_trazo(mapa,c.eje,color,true)
	for g: Dictionary in red.conectores.values():
		_trazo(mapa,g.eje,Color("61baff") if not g.vuelta else Color("ced6ea"),false)
	for n: Vector2i in red.cruces:
		var nodo: Dictionary = red.cruces[n]
		var p := mapa.lugar(n.x,n.y)
		if nodo.salidas.size()==1:
			_linea(p,p+Vector3.UP*1.4,Color.WHITE)
		elif nodo.salidas.size()>2:
			var color := Color("ffd76a") if nodo.rural else Color("61baff")
			for i in 4:
				var a := Vector2.RIGHT.rotated(i*PI*.5)
				var b := a.orthogonal()
				_linea(p+Vector3(a.x,.17,a.y),p+Vector3(b.x,.17,b.y),color)
	if d.urbanos.has(seleccionado):
		_trazo(mapa,d.urbanos[seleccionado].ruta,Color("e583ff"),false)
	firma = estado(datos)

func estado(datos: Datos) -> int:
	var d := datos.desvio
	var valores := [seleccionado,d.urbanos.has(seleccionado),d.cierres]
	for v in d.urbanos.values():
		if v.espera>=2:
			valores.append(v.tramos[v.indice].id)
	return hash(valores)


func _ready() -> void:
	mesh = dibujo
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	cast_shadow = SHADOW_CASTING_SETTING_OFF


func _linea(a: Vector3,b: Vector3,color: Color) -> void:
	dibujo.surface_set_color(color)
	dibujo.surface_add_vertex(a)
	dibujo.surface_add_vertex(b)


func mostrar(indice: int,mapa: Mapa,arboles: PackedVector3Array,trafico: Datos) -> void:
	modo = indice
	dibujo.clear_surfaces()
	if modo<4 or modo>7 or (modo in [5,7] and arboles.is_empty()) or (modo==6 and trafico.flota.is_empty()):
		return
	dibujo.surface_begin(Mesh.PRIMITIVE_LINES,material)
	if modo==4:
		_red(mapa,trafico)
	elif modo in [5,7]:
		for p in arboles:
			_linea(p,p+Vector3.UP*3,Color("fbd268") if modo==5 else Color("65f5be"))
	else:
		for v in trafico.flota:
			var p := trafico.pose(v).origin
			var seguro := v.velocidad*v.margen+2.7
			var fin := p+v.orientacion*minf(v.separacion,seguro)
			_linea(p,fin,Color.ORANGE_RED if v.separacion<seguro else Color.AQUAMARINE)
	dibujo.surface_end()
