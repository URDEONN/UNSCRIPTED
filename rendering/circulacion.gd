extends Node3D

const Transito = preload("res://simulation/vehicles/transito.gd")
const Taller = preload("res://rendering/taller.gd")
var coches: Array[MeshInstance3D] = []
var modelos: Array[ArrayMesh] = []
var material := ShaderMaterial.new()
var previas: Array[Transform3D] = []
var actuales: Array[Transform3D] = []
var instante := -1.


func _init() -> void:
	var taller := Taller.new()
	material.shader = preload("res://rendering/shaders/chapa.gdshader")
	for i in 6:
		modelos.append(taller.modelo(i))


func montar(datos: Transito) -> void:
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
		var coche := MeshInstance3D.new()
		coche.mesh = modelos[v.tipo]
		coche.material_override = material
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


func actualizar(datos: Transito) -> void:
	# Interpolar dos poses confirmadas evita extrapolar un paso al frenar.
	# Si se recorrieron varios pasos en bloque, no cortar una curva larga.
	var cambio := instante!=datos.reloj
	var consecutivo := is_equal_approx(datos.reloj-instante,Transito.PASO)
	var fraccion := clampf(datos.resto/Transito.PASO,0.,1.)
	for v in datos.flota:
		var coche := coches[v.id]
		if cambio:
			var pose := datos.pose(v,false)
			previas[v.id] = actuales[v.id] if consecutivo else pose
			actuales[v.id] = pose
		coche.set_instance_shader_parameter("freno",1. if v.frenando else 0.)
		coche.transform = previas[v.id].interpolate_with(actuales[v.id],fraccion)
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
	for v in datos.flota:
		var p := vista*coches[v.id].global_position
		var margen: float = ALCANCE+Transito.LARGOS[v.tipo]*.5+1.
		if absf(p.x)>mitad.x+margen or absf(p.y)>mitad.y+margen:
			continue
		if -p.z<camara.near-margen or -p.z>camara.far+margen:
			continue
		cercanos.append(v.id)
		if cercanos.size()>=LIMITE_FAROS:
			break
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
			var origen := Vector3(0,[.91,.92,1.08,1.12,1.17,1.45][tipo]*.78,-Transito.LARGOS[tipo]*.5-.14)
			luz.transform = coches[id].transform*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-6.)),origen)
