extends SceneTree
## Verificación headless Sprint 02D-B: modelos residenciales por etapa,
## determinismo de receta y variedad entre ids vecinos.

const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Perfil = preload("res://world/urbanismo/viviendas/perfil.gd")

var _fallos := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("OK  ", msg)
	else:
		_fallos += 1
		push_error("FALLO " + msg)

func _initialize() -> void:
	var tipos := ["R01", "R02", "R03", "R04", "R05", "R06", "R07", "R08", "R09", "R10", "R11", "R12"]
	var arq := Arq.new()
	for t: String in tipos:
		# Receta estable por id.
		var r1: Dictionary = Perfil.resolver(t, 2, 101)
		var r2: Dictionary = Perfil.resolver(t, 2, 101)
		var r3: Dictionary = Perfil.resolver(t, 2, 102)
		_check(not r1.is_empty() and r1.get("clave") == r2.get("clave"), "%s receta determinista" % t)
		_check(r1.get("familia", "") != "", "%s familia asignada" % t)
		var claves := {}
		for id in range(1, 9):
			claves[int(Perfil.resolver(t, id % 6, id * 37 + 5).get("clave", -1))] = true
		_check(claves.size() >= 4, "%s variedad de recetas ids 1..8 -> %d" % [t, claves.size()])
		# Mallas por etapa: etapa 5 debe tener mas geometria que etapa 4 (terminaciones).
		var m4: ArrayMesh = arq.modelo(t, 4, 1, 777)
		var m5: ArrayMesh = arq.modelo(t, 5, 1, 777)
		var v4: int = m4.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
		var v5: int = m5.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
		_check(v4 > 0 and v5 > v4, "%s etapa4=%d etapa5=%d" % [t, v4, v5])
		# Etapas 1..3 no vacias.
		for n in [1, 2, 3]:
			var mn: ArrayMesh = arq.modelo(t, n, 1, 777)
			_check(mn.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 0, "%s etapa%d no vacia" % [t, n])
	# Mismas mallas compartidas para misma receta (caché).
	var a1: ArrayMesh = arq.modelo("R02", 5, 1, 777)
	var a2: ArrayMesh = arq.modelo("R02", 5, 1, 777)
	_check(a1 == a2, "cache comparte malla identica")
	print("VIVIENDAS_02D_CHECK_FALLOS=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)
