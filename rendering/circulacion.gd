extends Node3D

const Transito = preload("res://simulation/vehicles/transito.gd")
const Taller = preload("res://rendering/taller.gd")
var coches: Array[MeshInstance3D] = []
var modelos: Array[ArrayMesh] = []
var material := ShaderMaterial.new()


func _init() -> void:
	var taller := Taller.new()
	material.shader = preload("res://rendering/shaders/chapa.gdshader")
	for i in 6:
		modelos.append(taller.modelo(i))


func montar(datos: Transito) -> void:
	for coche in coches:
		coche.free()
	coches.clear()
	for v in datos.flota:
		var coche := MeshInstance3D.new()
		coche.mesh = modelos[v.tipo]
		coche.material_override = material
		add_child(coche)
		coches.append(coche)
	actualizar(datos)


func actualizar(datos: Transito) -> void:
	for v in datos.flota:
		var coche := coches[v.id]
		coche.transform = datos.pose(v)
		coche.set_instance_shader_parameter("freno",1. if v.frenando else 0.)
