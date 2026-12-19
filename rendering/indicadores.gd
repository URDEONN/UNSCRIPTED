extends MeshInstance3D

const Mapa = preload("res://world/generation/comarca.gd")
const Datos = preload("res://simulation/vehicles/transito.gd")
var dibujo := ImmediateMesh.new()
var material := StandardMaterial3D.new()
var modo := 0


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
	if modo<4 or (modo==5 and arboles.is_empty()) or (modo==6 and trafico.flota.is_empty()):
		return
	dibujo.surface_begin(Mesh.PRIMITIVE_LINES,material)
	if modo==4:
		for signo: int in [-1,0,1]:
			var c := Color("ffe885") if signo==0 else (Color("6df8ce") if signo>0 else Color("ff8b71"))
			for i in ceili(mapa.longitud):
				_linea(mapa.carril(i,signo),mapa.carril(i+1,signo),c)
	elif modo==5:
		for p in arboles:
			_linea(p,p+Vector3.UP*3,Color("fbd268"))
	else:
		for v in trafico.flota:
			var p := mapa.carril(v.s,v.sentido)
			var seguro := v.velocidad*v.margen+2.7
			var fin := mapa.carril(v.s+v.sentido*minf(v.separacion,seguro),v.sentido)
			_linea(p,fin,Color.ORANGE_RED if v.separacion<seguro else Color.AQUAMARINE)
	dibujo.surface_end()
