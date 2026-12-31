extends RefCounted
## Esqueleto procedural de humanos V1 (Godot 4.8 Skeleton3D).
##
## Convenciones:
##   - Personaje frente a -Z, Y arriba, origen entre los pies (suelo).
##   - 19 huesos con jerarquía estable y nombres en español:
##     cadera, columna, pecho, cuello, cabeza,
##     hombro_izq/der, brazo_izq/der, antebrazo_izq/der, mano_izq/der,
##     muslo_izq/der, pantorrilla_izq/der, pie_izq/der.
##   - Cada hueso apunta con su +Y local hacia la articulación hija
##     (huesos de extremidad) o hacia arriba (columna/cabeza).
##   - El hueso `pie` apunta +Y hacia adelante (-Z mundo): las mallas de
##     calzado se construyen con Y = largo del pie y Z = altura.
##
## Puntos de conexión para accesorios (hueso => uso):
##   pecho      => mochila, chaleco, objetos torso
##   cabeza     => sombreros, pelo, lentes
##   mano_izq   => objetos en mano izquierda, bolsos
##   mano_der   => objetos en mano derecha
##   cadera     => herramientas, fundas
##   pie_izq/der=> nada (empuñadura futura)
##
## Migración a GLB: los nombres de hueso son estables; basta re-exportar
## con la misma jerarquía y nombres para reutilizar las animaciones.

const PERFIL = preload("res://rendering/humanos_v1/perfil_humano.gd")

# Fracciones de la altura total (H = altura_m) para cada articulación.
# Formato: nombre => {"padre": nombre|"", "pos": Vector3 en fracciones de H,
#                     "dir": Vector3 opcional para huesos hoja}
const JOINTS := {
	"cadera":      {"padre": "",          "pos": Vector3(0.0, 0.500, 0.0)},
	"columna":     {"padre": "cadera",    "pos": Vector3(0.0, 0.570, 0.0)},
	"pecho":       {"padre": "columna",   "pos": Vector3(0.0, 0.660, 0.0)},
	"cuello":      {"padre": "pecho",     "pos": Vector3(0.0, 0.802, 0.0)},
	"cabeza":      {"padre": "cuello",    "pos": Vector3(0.0, 0.836, 0.0)},
	"hombro_izq":  {"padre": "pecho",     "pos": Vector3(0.103, 0.777, 0.0)},
	"hombro_der":  {"padre": "pecho",     "pos": Vector3(-0.103, 0.777, 0.0)},
	"brazo_izq":   {"padre": "hombro_izq","pos": Vector3(0.112, 0.768, 0.0)},
	"brazo_der":   {"padre": "hombro_der","pos": Vector3(-0.112, 0.768, 0.0)},
	"antebrazo_izq":{"padre": "brazo_izq", "pos": Vector3(0.136, 0.62, 0.006)},
	"antebrazo_der":{"padre": "brazo_der", "pos": Vector3(-0.136, 0.62, 0.006)},
	"mano_izq":    {"padre": "antebrazo_izq","pos": Vector3(0.14, 0.484, -0.013)},
	"mano_der":    {"padre": "antebrazo_der","pos": Vector3(-0.14, 0.484, -0.013)},
	"muslo_izq":   {"padre": "cadera",    "pos": Vector3(0.05, 0.49, 0.0)},
	"muslo_der":   {"padre": "cadera",    "pos": Vector3(-0.05, 0.49, 0.0)},
	"pantorrilla_izq":{"padre": "muslo_izq","pos": Vector3(0.054, 0.269, -0.005)},
	"pantorrilla_der":{"padre": "muslo_der","pos": Vector3(-0.054, 0.269, -0.005)},
	"pie_izq":     {"padre": "pantorrilla_izq","pos": Vector3(0.055, 0.066, 0.004)},
	"pie_der":     {"padre": "pantorrilla_der","pos": Vector3(-0.055, 0.066, 0.004)},
}

## Hijos de cada hueso (para orientar +Y hacia la articulación siguiente).
const HIJOS := {
	"cadera": ["columna", "muslo_izq", "muslo_der"],
	"columna": ["pecho"],
	"pecho": ["cuello", "hombro_izq", "hombro_der"],
	"cuello": ["cabeza"],
	"cabeza": [],
	"hombro_izq": ["brazo_izq"], "hombro_der": ["brazo_der"],
	"brazo_izq": ["antebrazo_izq"], "brazo_der": ["antebrazo_der"],
	"antebrazo_izq": ["mano_izq"], "antebrazo_der": ["mano_der"],
	"mano_izq": [], "mano_der": [],
	"muslo_izq": ["pantorrilla_izq"], "muslo_der": ["pantorrilla_der"],
	"pantorrilla_izq": ["pie_izq"], "pantorrilla_der": ["pie_der"],
	"pie_izq": [], "pie_der": [],
}

## Dirección +Y para huesos hoja (sin hijos).
const DIR_HOJA := {
	"cabeza": Vector3(0, 1, 0),
	"mano_izq": Vector3(0, -1, 0), "mano_der": Vector3(0, -1, 0),
	"pie_izq": Vector3(0, 0, -1), "pie_der": Vector3(0, 0, -1),
}


## Construye el Skeleton3D en pose de reposo (A-pose suave, brazos abajo).
## Devuelve {"nodo": Skeleton3D, "huesos": {nombre: índice},
##          "pos": {nombre: Vector3 mundo}, "base": {nombre: Basis}}
static func construir(perfil: Dictionary) -> Dictionary:
	var H: float = float(perfil.get("altura_m", 1.75))
	var mult := PERFIL.multiplicadores(perfil)
	var hombro_w := float(mult.hombro)

	# Posiciones mundo por hueso (metros).
	var pos := {}
	var orden := JOINTS.keys()
	for nombre in orden:
		var j: Dictionary = JOINTS[nombre]
		var f: Vector3 = j.pos
		var p := Vector3(f.x * H, f.y * H, f.z * H)
		# Ajustes de contextura en X para hombros y caderas.
		if nombre.begins_with("hombro") or nombre.begins_with("brazo") \
				or nombre.begins_with("antebrazo") or nombre.begins_with("mano"):
			p.x *= hombro_w
		if nombre.begins_with("muslo") or nombre.begins_with("pantorrilla") or nombre.begins_with("pie"):
			p.x *= float(mult.cadera)
		pos[nombre] = p

	# Las tallas mueven las articulaciones; las mallas toman el largo resultante.
	for lado in ["izq", "der"]:
		var hombro: Vector3 = pos["brazo_" + lado]
		for parte in ["antebrazo_", "mano_"]:
			var clave: String = parte + lado
			pos[clave] = hombro + ((pos[clave] as Vector3) - hombro) * float(mult.brazos)
		var tobillo: Vector3 = pos["pie_" + lado]
		for parte in ["pantorrilla_", "muslo_"]:
			var clave: String = parte + lado
			var punto: Vector3 = pos[clave]
			punto.y = tobillo.y + (punto.y - tobillo.y) * float(mult.piernas)
			pos[clave] = punto

	# Bases mundo: +Y hacia el hijo principal (o dirección hoja).
	var base := {}
	for nombre in orden:
		var p: Vector3 = pos[nombre]
		var dir := Vector3.ZERO
		var hijos: Array = HIJOS.get(nombre, [])
		if hijos.is_empty():
			dir = DIR_HOJA.get(nombre, Vector3(0, 1, 0))
		else:
			# Hijo "principal": el primero en la lista de JOINTS por altura.
			var mejor := ""
			var mejor_y := -1e9
			for h in hijos:
				var hy: float = pos[h].y
				if hy > mejor_y or (is_equal_approx(hy, mejor_y) and h < mejor):
					mejor_y = hy
					mejor = h
			dir = (pos[mejor] - p)
			dir = dir.normalized() if dir.length_squared() > 1e-8 else Vector3(0, 1, 0)
		var y_axis := dir
		var x_axis := Vector3.RIGHT
		x_axis = (x_axis - y_axis * x_axis.dot(y_axis))
		if x_axis.length_squared() < 1e-6:
			x_axis = Vector3.FORWARD if absf(y_axis.z) < 0.9 else Vector3.RIGHT
		x_axis = x_axis.normalized()
		var z_axis := x_axis.cross(y_axis).normalized()
		base[nombre] = Basis(x_axis, y_axis, z_axis)

	# Descanso GLOBAL por hueso (hueso-local -> espacio del esqueleto):
	# base mundial del hueso + posición mundial de la articulación.
	var global := {}
	for nombre in orden:
		global[nombre] = Transform3D(base[nombre], pos[nombre])

	# Crear Skeleton3D y huesos en orden determinista. El rest que espera
	# set_bone_rest es LOCAL al hueso padre.
	var skel := Skeleton3D.new()
	skel.name = "Esqueleto"
	var huesos := {}
	for nombre in orden:
		var idx := skel.add_bone(nombre)
		huesos[nombre] = idx
		var padre: String = JOINTS[nombre].padre
		var rest_local: Transform3D
		if padre.is_empty():
			rest_local = global[nombre]
		else:
			rest_local = (global[padre] as Transform3D).affine_inverse() * (global[nombre] as Transform3D)
			# Ortonormalizar la base local por seguridad numérica.
			var b := rest_local.basis
			var bx := b.x.normalized()
			var by := b.y.normalized()
			var bz := bx.cross(by).normalized()
			by = bz.cross(bx).normalized()
			rest_local = Transform3D(Basis(bx, by, bz), rest_local.origin)
			skel.set_bone_parent(idx, huesos[padre])
		skel.set_bone_rest(idx, rest_local)

	return {"nodo": skel, "huesos": huesos, "pos": pos, "base": base, "H": H, "global": global}


## Añade un BoneAttachment3D al esqueleto para un hueso y devuelve el nodo.
static func adjuntar(skel: Skeleton3D, hueso: StringName) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.name = "Att_" + String(hueso)
	att.bone_name = hueso
	skel.add_child(att)
	return att


## Crea un MeshInstance3D hijo de un attachment con el material compartido.
static func malla_en(att: BoneAttachment3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	att.add_child(mi)
	return mi
