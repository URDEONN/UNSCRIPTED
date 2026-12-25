extends Node3D
## El pintado real del suelo se aplica directamente sobre la malla del terreno
## mediante `superficie.gd` y `suelo.gdshader` (sin mallas flotantes ni solapes).
## Este nodo se conserva para compatibilidad de escena y para el icono "quitar".

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

var material := ShaderMaterial.new()

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	for c in get_children():
		remove_child(c)
		c.queue_free()

func crear_preview(tipo_p: String) -> Node3D:
	var root_p := Node3D.new()
	if tipo_p == "quitar":
		var g := Geo.new()
		var r := Color("a83b32")
		g.vara(Vector3(-1.45, 0.14, -1.45), Vector3(1.45, 0.14, 1.45), 0.18, 0.18, r, 5)
		g.vara(Vector3(1.45, 0.14, -1.45), Vector3(-1.45, 0.14, 1.45), 0.18, 0.18, r, 5)
		var mi := MeshInstance3D.new()
		mi.mesh = g.malla()
		mi.material_override = material
		root_p.add_child(mi)
	return root_p
