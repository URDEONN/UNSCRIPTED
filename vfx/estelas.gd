extends Node3D
## Se reserva un máximo de ocho estelas en el entorno inmediato de la cámara.

const Datos = preload("res://simulation/vehicles/transito.gd")
const Motor = preload("res://simulation/vehicles/conduccion.gd")
const CUPOS_JUGADOR := 4

class Bocanada:
	var inicio := -INF
	var origen := Vector3.ZERO
	var deriva := Vector3.ZERO
	var tipo := 0.
	var fuerza := 0.

var cupos: Array[MeshInstance3D] = []
var _bocanadas: Array[Bocanada] = []
var _proximo_humo := 0.
var _bocanada := 0
var _efecto_jugador := false
var material := ShaderMaterial.new()
const MARCAS := 48
const DURACION_MARCA := 12.
var _marcas := MultiMeshInstance3D.new()
var _edades := PackedFloat32Array()
var _opacidades := PackedFloat32Array()
var _indice_marca := 0
var _ultima_marca := Vector3.INF
var _hay_marcas := false


func _ready() -> void:
	material.shader = preload("res://rendering/shaders/estela.gdshader")
	var plano := QuadMesh.new()
	plano.size = Vector2(1.2,1.2)
	for i in CUPOS_JUGADOR:
		_bocanadas.append(Bocanada.new())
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
	_bocanada = 0
	_proximo_humo = 0.
	_efecto_jugador = false
	for bocanada in _bocanadas:
		bocanada.inicio = -INF
	for cupo in cupos:
		cupo.hide()
	_hay_marcas = false
	_marcas.hide()
	if not _marcas.multimesh:
		return
	_edades.resize(MARCAS)
	_edades.fill(-1.)
	_opacidades.resize(MARCAS)
	for i in MARCAS:
		_marcas.multimesh.set_instance_color(i,Color.TRANSPARENT)


func _marcar(trafico: Datos,t: float) -> void:
	var motor := trafico.conductor
	if motor and motor.firme and motor.apoyado and motor.velocidad.length_squared()>25.:
		var deriva := absf(motor.velocidad.cross(motor.coche.eje))
		var desliza := deriva > 1.75 or motor.mano
		var opacidad := lerpf(.14, .23, smoothstep(1., 5., deriva))
		var pose := motor.pose
		var trasera := pose.origin+pose.basis.z*motor.batalla*.5
		if desliza and trasera.distance_squared_to(_ultima_marca)>.95:
			for lado: float in [-1.,1.]:
				var p := trasera+pose.basis.x*lado*(motor.coche.mitad.y-.15)
				p.y = trafico.mapa.altura(p.x,p.z)+.026
				var direccion := Vector3(motor.velocidad.x,0.,motor.velocidad.y).normalized()
				var eje := Basis.looking_at(direccion,Vector3.UP)
				_edades[_indice_marca] = t
				_opacidades[_indice_marca] = opacidad
				_marcas.multimesh.set_instance_transform(_indice_marca,Transform3D(eje,p))
				_marcas.multimesh.set_instance_color(_indice_marca,Color(.05,.045,.04,opacidad))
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
		var opacidad := _opacidades[i] * (1. - smoothstep(2., DURACION_MARCA, edad))
		_marcas.multimesh.set_instance_color(i,Color(.05,.045,.04,opacidad))
		if edad>=DURACION_MARCA:
			_edades[i] = -1.
		else:
			_hay_marcas = true
	_marcas.visible = _hay_marcas


func _huella(nodo: MeshInstance3D, p: Vector3, escala: float, fase: float, tipo: float, fuerza: float, forma: float) -> void:
	nodo.position = p
	nodo.scale = Vector3.ONE * escala
	nodo.set_instance_shader_parameter("fase", fase)
	nodo.set_instance_shader_parameter("polvo", tipo)
	nodo.set_instance_shader_parameter("fuerza", fuerza)
	nodo.set_instance_shader_parameter("forma", forma)
	nodo.show()


func _rastro_jugador(motor: Motor, t: float, viento: Vector2) -> int:
	if motor and motor.apoyado and t >= _proximo_humo:
		var rapidez := motor.velocidad.length()
		var deriva := absf(motor.velocidad.cross(motor.coche.eje))
		var impacto := motor.impacto > .46
		var derrape := rapidez > 5.1 and (deriva > 1.75 or motor.mano)
		if impacto or derrape or (rapidez > 2.6 and not motor.firme):
			var bocanada := _bocanadas[_bocanada]
			var pose := motor.pose
			var lado := -1. if _bocanada % 2 else 1.
			var longitudinal := motor.batalla * (.51 if not impacto else -.58)
			bocanada.inicio = t
			bocanada.origen = pose.origin + pose.basis.z * longitudinal
			bocanada.origen += pose.basis.x * (motor.coche.mitad.y - .11) * lado + Vector3.UP * .18
			bocanada.deriva = Vector3(viento.x, .68, viento.y) - pose.basis.z * rapidez * .045
			bocanada.tipo = float(motor.superficie)
			bocanada.fuerza = clampf(.32 + rapidez * .036 + deriva * .11 + motor.impacto * .40, .34, 1.)
			if motor.superficie == Motor.Superficie.HIERBA:
				bocanada.fuerza *= .58
			_bocanada = (_bocanada + 1) % CUPOS_JUGADOR
			_proximo_humo = t + lerpf(.24, .12, smoothstep(2., 18., rapidez))
	var hay_efecto := false
	for i in CUPOS_JUGADOR:
		var bocanada := _bocanadas[i]
		var edad := t - bocanada.inicio
		var fase := edad / (.70 if bocanada.tipo == 0. else .93)
		if fase < 1.:
			hay_efecto = true
			var p := bocanada.origen + bocanada.deriva * edad
			_huella(cupos[i], p, .26 + fase * .83 * bocanada.fuerza, fase, bocanada.tipo, bocanada.fuerza, float(i))
		elif motor or _efecto_jugador:
			cupos[i].hide()
	_efecto_jugador = hay_efecto
	return CUPOS_JUGADOR if motor or hay_efecto else 0


func actualizar(trafico: Datos,coches: Array[MeshInstance3D],foco: Vector3,t: float,viento: Vector2) -> void:
	_marcar(trafico,t)
	var motor := trafico.conductor
	var usados := _rastro_jugador(motor, t, viento)
	for v in trafico.flota:
		if (motor and v.id == motor.coche.id) or v.en_reserva or not coches[v.id].visible:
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
		if not polvo and (not Datos.es_pesado(v.tipo) or v.aceleracion < .42):
			continue
		var fase := fposmod(t * 1.8 + v.id * .61, 1.)
		var posicion := p + Vector3(viento.x, .76, viento.y) * fase + Vector3.UP * .39 + pose.basis.z * fase
		_huella(cupos[usados], posicion, .28 + fase, fase, float(polvo), .72, float(v.id % 7))
		usados += 1
		if usados==cupos.size():
			break
	for i in range(usados,cupos.size()):
		cupos[i].hide()
