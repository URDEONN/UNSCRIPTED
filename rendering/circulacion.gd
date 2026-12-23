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
