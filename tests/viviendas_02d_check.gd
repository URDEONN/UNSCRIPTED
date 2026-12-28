extends SceneTree
## Verificación headless Sprint 02D-B: modelos residenciales por etapa,
## determinismo de receta y variedad entre ids vecinos.

const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Perfil = preload("res://world/urbanismo/viviendas/perfil.gd")
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Geo = preload("res://rendering/geometria.gd")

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
	# --- Cierres modulares continuos ---
	# Tramo recto 10 m con módulo nominal 2.4 -> 5 módulos (4x2.4 + paramétrico).
	var plan: Array = Cierres.planificar([Vector3(0, 0, 0), Vector3(10, 0, 0)], Cierres.REJA)
	var mods := 0
	for it: Dictionary in plan:
		if it.tipo == "modulo":
			mods += 1
	_check(mods == 5, "cierres: 10 m REJA -> 5 módulos (ultimos %d)" % mods)
	# Con abertura peatonal el conteo de módulos baja y la abertura existe.
	var plan_ab: Array = Cierres.planificar([Vector3(0, 0, 0), Vector3(10, 0, 0)], Cierres.REJA,
		{"aberturas": [{"dist": 4.0, "ancho": 1.2, "tipo": "peatonal"}]})
	var mods_ab := 0
	var hay_ab := false
	for it2: Dictionary in plan_ab:
		if it2.tipo == "modulo":
			mods_ab += 1
		elif it2.tipo == "abertura":
			hay_ab = true
	_check(hay_ab and mods_ab < mods, "cierres: abertura reduce módulos (%d<%d)" % [mods_ab, mods])
	# Esquina + perímetro cerrado generan postes en vértices.
	var plan_l: Array = Cierres.planificar(
		[Vector3(0, 0, 0), Vector3(0, 0, 6), Vector3(6, 0, 6), Vector3(6, 0, 0), Vector3(0, 0, 0)],
		Cierres.MURO_LADRILLO)
	var esquinas := 0
	for it3: Dictionary in plan_l:
		if it3.tipo == "esquina":
			esquinas += 1
	_check(esquinas == 3, "cierres: perímetro cerrado -> 3 esquinas internas")
	# Trazo real genera geometría en todos los estilos.
	for est: int in range(10):
		var gg := Geo.new()
		var res := Cierres.trazar(gg, [Vector3(0, 0, 0), Vector3(7.3, 0.4, 0), Vector3(9.0, 0.9, 4.0)], est, {"semilla": est})
		_check(gg.puntos.size() > 0, "cierres: estilo %d (%s) genera geometría" % [est, Cierres.nombre_estilo(est)])
	# Mismos puntos -> misma malla (determinismo).
	var m1 := Cierres.malla([Vector3(0, 0, 0), Vector3(5, 0, 0)], Cierres.PANDERETA, {"semilla": 5})
	var m2 := Cierres.malla([Vector3(0, 0, 0), Vector3(5, 0, 0)], Cierres.PANDERETA, {"semilla": 5})
	_check(m1.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == m2.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(),
		"cierres: malla determinista")
	# Regresión R07: el muro cortafuegos es interior y no debe asomar por el alero.
	var m7: ArrayMesh = arq.modelo("R07", 5, 1, 777)
	var vv7: PackedVector3Array = m7.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var tope_muro := 0.0
	for v7: Vector3 in vv7:
		if absf(v7.x) < 0.2 and absf(v7.z) < 4.2:
			tope_muro = maxf(tope_muro, v7.y)
	_check(tope_muro < 5.56, "R07 muro cortafuegos bajo el alero (%.2f)" % tope_muro)
	# Colisión del cerco frontal: huella sólida cubre la línea del cerco en los 12 tipos.
	for t2: String in tipos:
		var desc: Dictionary = CatEdif.descriptor(t2, 1)
		var hay_cerco := false
		for hs: Dictionary in desc.get("huella_solida", []):
			if str(hs.get("id", "")) == "cerco_frente":
				hay_cerco = true
				var cz := CatEdif.cerco_z_local(t2)
				_check(absf(float((hs.centro as Vector2).y) - cz) < 0.01,
					"%s cerco_solido en z=%.2f" % [t2, cz])
		_check(hay_cerco, "%s huella incluye cerco_frente" % t2)
	# Sin garaje lateral el rango del cerco no debe invadir la acera: R07 simétrico.
	var r07s: Array = CatEdif.cerco_solido_local("R07", 0)
	_check(r07s.size() == 1 and absf(float((r07s[0].centro as Vector2).x)) < 0.01,
		"R07 cerco centrado")
	# Mismas mallas compartidas para misma receta (caché).
	var a1: ArrayMesh = arq.modelo("R02", 5, 1, 777)
	var a2: ArrayMesh = arq.modelo("R02", 5, 1, 777)
	_check(a1 == a2, "cache comparte malla identica")
	print("VIVIENDAS_02D_CHECK_FALLOS=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)
