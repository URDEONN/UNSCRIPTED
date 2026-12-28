extends Node3D

const Transito = preload("res://simulation/vehicles/transito.gd")
const Taller = preload("res://rendering/taller.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")
const PALETA := [
	Color("e4e3dc"),Color("b5babd"),Color("4b5158"),Color("68707a"),
	Color("2f3338"),Color("b9aa8d"),Color("8e312e"),Color("9a4e33"),
	Color("b88948"),Color("2d4661"),Color("3b5d6c"),Color("355344"),
	Color("5b6446"),Color("8a5437")
]
const PALETA_CARGA := [Color("e6e5df"),Color("cfd2d0"),Color("c4b79e"),Color("839099"),Color("7f4438")]
const PALETA_BUS := [Color("a63632"),Color("2f6069"),Color("355278"),Color("b07a32")]
var coches: Array[MeshInstance3D] = []
var modelos: Array[ArrayMesh] = []
var taller := Taller.new()
var material := ShaderMaterial.new()
var previas: Array[Transform3D] = []
var actuales: Array[Transform3D] = []
var jugador_anterior := -1
var frenos_cache: PackedByteArray = PackedByteArray()
var instante := -1.


func _init() -> void:
	material.shader = preload("res://rendering/shaders/chapa.gdshader")
	# Mantener modelos base pregenerados para escenas de calibración/inspección.
	for i in Transito.CANTIDAD_TIPOS:
		modelos.append(taller.modelo(i,0))


static func color_para(semilla: int,id: int,tipo: int) -> Variant:
	var def := Cat.obtener(tipo)
	var v := Var.resolver(def,semilla+id*31)
	if not v.usar_tinte:
		return null
	return v.pintura


func montar(datos: Transito) -> void:
	jugador_anterior = -1
	for coche in coches:
		coche.free()
	coches.clear()
	cercanos.clear()
	for luz in proyectores:
		luz.hide()
	previas.clear()
	actuales.clear()
	instante = -1.
	for v in datos.flota:
		var def := Cat.obtener(v.tipo)
		var sem_var: int = v.variante if v.variante>0 else datos.mapa.semilla+v.id*31
		var var_info := Var.resolver(def,sem_var)
		var coche := MeshInstance3D.new()
		coche.mesh = taller.modelo(v.tipo,sem_var)
		coche.material_override = material
		if var_info.usar_tinte:
			coche.set_instance_shader_parameter("usar_tinte",1.)
			coche.set_instance_shader_parameter("tinte_chapa",var_info.pintura)
			coche.set_instance_shader_parameter("desgaste",var_info.desgaste)
		else:
			coche.set_instance_shader_parameter("usar_tinte",0.)
			coche.set_instance_shader_parameter("desgaste",0.)
		add_child(coche)
		coches.append(coche)
		actuales.append(datos.pose(v,false))
		previas.append(actuales.back())
	actualizar(datos)


func registrar_penultima(datos: Transito) -> void:
	# En un cuadro acelerado sólo se necesitan las dos últimas poses.
	# El bucle lógico conserva todos los pasos intermedios.
	for v in datos.flota:
		actuales[v.id] = datos.pose(v,false)
	instante = datos.reloj


func elegir(camara: Camera3D,uv: Vector2) -> int:
	var origen := camara.project_ray_origin(uv)
	var direccion := camara.project_ray_normal(uv)
	var elegido := -1
	var distancia := INF
	for id in coches.size():
		var coche := coches[id]
		if not coche.is_visible_in_tree():
			continue
		var inversa := coche.global_transform.affine_inverse()
		var a := inversa*origen
		var impacto: Variant = coche.get_aabb().grow(.12).intersects_ray(a,inversa.basis*direccion)
		if impacto!=null and a.distance_squared_to(impacto)<distancia:
			distancia = a.distance_squared_to(impacto)
			elegido = id
	return elegido


# Al cambiar de mando no interpolar con el último paso de la IA ni con un salto de R.
func sincronizar(id: int,t: Transform3D) -> void:
	previas[id] = t
	actuales[id] = t
	coches[id].transform = t


func actualizar(datos: Transito) -> void:
	# Interpolar dos poses confirmadas evita extrapolar un paso al frenar.
	# Si se recorrieron varios pasos en bloque, no cortar una curva larga.
	var motor := datos.conductor
	var id_jugador := motor.coche.id if motor else -1
	if id_jugador!=jugador_anterior:
		if jugador_anterior>=0:
			coches[jugador_anterior].set_instance_shader_parameter("ruedas",Vector2.ZERO)
		if id_jugador>=0:
			coches[id_jugador].set_instance_shader_parameter("ancho_eje",motor.coche.mitad.y-.09)
		jugador_anterior = id_jugador
	var cambio := instante!=datos.reloj
	var consecutivo := is_equal_approx(datos.reloj-instante,Transito.PASO)
	var fraccion := clampf(datos.resto/Transito.PASO,0.,1.)
	for v in datos.flota:
		var coche := coches[v.id]
		if v.en_reserva:
			coche.visible = false
			continue
		if cambio:
			var pose := datos.pose(v,false)
			# En vías abiertas el reciclaje teletransporta fuera del mapa:
			# no interpolar el salto ni mostrar el vehículo en el vacío.
			var salto := pose.origin.distance_to(actuales[v.id].origin)>24.
			previas[v.id] = actuales[v.id] if consecutivo and not salto else pose
			actuales[v.id] = pose
		var jugador := id_jugador==v.id
		var f_val := int(v.frenando)+2*int(jugador and motor.retroceso)
		if frenos_cache.size()<=v.id:
			frenos_cache.resize(datos.flota.size())
			frenos_cache.fill(255)
		if frenos_cache[v.id]!=f_val:
			frenos_cache[v.id] = f_val
			coche.set_instance_shader_parameter("freno",float(f_val & 1))
			coche.set_instance_shader_parameter("reversa",float(f_val >> 1))
		var t := previas[v.id].interpolate_with(actuales[v.id],fraccion)
		if jugador:
			coche.set_instance_shader_parameter("ruedas",Vector2(motor.rueda_giro,-motor.volante*.39))
			t.basis *= Basis(Vector3.RIGHT,motor.cabeceo)*Basis(Vector3.BACK,motor.balanceo)
		coche.transform = t
		if datos.mapa.lineal:
			var p := coche.transform.origin
			coche.visible = absf(p.x)<=256.25 and absf(p.z)<=256.25
		else:
			coche.visible = true
	instante = datos.reloj


# La cámara ortográfica puede mostrar vehículos muy lejos del foco.
# Incluir también el margen que alcanza el haz fuera del encuadre.
const ALCANCE := 21.
const LIMITE_FAROS := 128 # Flota máxima jugable, un proyector sin sombras por coche visible.
var proyectores: Array[SpotLight3D] = []
var cercanos: Array[int] = []

func proyectar(datos: Transito,camara: Camera3D,encendidos: bool) -> void:
	cercanos.clear()
	if not encendidos:
		for luz in proyectores:
			if luz.visible:
				luz.hide()
		return
	var pantalla := camara.get_viewport().get_visible_rect().size
	var escala := pantalla.y if camara.keep_aspect==Camera3D.KEEP_HEIGHT else pantalla.x
	var mitad := pantalla*(camara.size*.5/maxf(1.,escala))
	var vista := camara.get_camera_transform().affine_inverse()
	var candidatos: Array = []
	for v in datos.flota:
		if v.en_reserva or not coches[v.id].visible:
			continue
		var p := vista*coches[v.id].global_position
		var margen: float = ALCANCE+Transito.LARGOS[v.tipo]*.5+1.
		var borde := mitad
		if camara.projection==Camera3D.PROJECTION_PERSPECTIVE:
			borde = pantalla*(maxf(0.,-p.z)*tan(deg_to_rad(camara.fov)*.5)/escala)
		if absf(p.x)>borde.x+margen or absf(p.y)>borde.y+margen:
			continue
		if -p.z<camara.near-margen or -p.z>camara.far+margen:
			continue
		candidatos.append([-p.z,v.id])
	candidatos.sort_custom(func(a: Array,b: Array) -> bool: return a[0]<b[0])
	for c: Array in candidatos:
		if cercanos.size()>=LIMITE_FAROS:
			break
		cercanos.append(c[1])
	while proyectores.size()<cercanos.size():
		var luz := SpotLight3D.new()
		luz.light_color = Color("ffe0b2")
		luz.light_energy = 18.
		luz.spot_angle = 26.
		luz.spot_attenuation = .82
		luz.spot_range = ALCANCE
		luz.spot_angle_attenuation = 1.5
		luz.shadow_enabled = false
		add_child(luz)
		proyectores.append(luz)
	for i in proyectores.size():
		var luz := proyectores[i]
		luz.visible = i<cercanos.size()
		if luz.visible:
			var id := cercanos[i]
			var tipo := datos.flota[id].tipo
			var origen := Vector3(0,Transito.ALTURA_CINTURA[tipo]*.78,-Transito.LARGOS[tipo]*.5-.14)
			luz.transform = coches[id].transform*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-6.)),origen)
