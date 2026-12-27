extends SceneTree
## Verificacion headless de integracion de los 40 modelos D3 en el juego UNSCRIPTED.
## Prueba: mapeo completo 40/40 en Mobiliario.VARIANTES_D3, reconstruccion MultiMesh
## (malla, vidrio, agua, emisiva), alumbrado nocturno real, semaforo D3 en Senaletica,
## alturas de anclaje D3 en RedElectrica/RedElectricaVisual y persistencia guardar/cargar.
## Uso: godot --headless --path . -s tests/infraestructura_procedural/verificar_integracion_juego.gd

const CatInfra = preload("res://world/infraestructura_procedural/catalogo.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Mobiliario = preload("res://world/urbanismo/mobiliario.gd")
const Senaletica = preload("res://world/urbanismo/senaletica.gd")
const RedElectrica = preload("res://simulation/infrastructure/red_electrica.gd")
const RedElectricaVisual = preload("res://world/urbanismo/red_electrica_visual.gd")
const Mundo = preload("res://core/persistence/mundo.gd")

var fallos := 0


func _initialize() -> void:
	print("=== VERIFICACION INTEGRACION D3 EN JUEGO ===")
	var ids_cat := CatInfra.ids()
	var cubiertos := {}
	var tipo_por_d3 := {}
	for tipo_m: String in Mobiliario.VARIANTES_D3:
		for id_d3: Variant in Mobiliario.VARIANTES_D3[tipo_m]:
			var s := str(id_d3)
			if s == "clasico":
				continue
			cubiertos[s] = true
			tipo_por_d3[s] = tipo_m
	for id: String in ids_cat:
		_ok(cubiertos.has(id), "modelo D3 %s falta en Mobiliario.VARIANTES_D3" % id)
	_ok(cubiertos.size() == 40, "modelos D3 mapeados=%d (esperado 40)" % cubiertos.size())

	var mapa := Ciudad.Mapa.new(37127)
	var ciudad := Ciudad.new(mapa)
	var mob := Mobiliario.new()
	var sen := Senaletica.new()
	var red := RedElectrica.new()
	var red_vis := RedElectricaVisual.new()
	red_vis.configurar(red, ciudad.altura)

	var colocados := {}
	var idx := 0
	for id: String in ids_cat:
		var tm := str(tipo_por_d3.get(id, ""))
		if tm.is_empty():
			continue
		var px := -35.0 + float(idx % 10) * 7.5
		var pz := -20.0 + float(int(idx / 10)) * 7.5
		var m := ciudad.colocar_mobiliario(tm, Vector2(px, pz), 0.0, -1, false)
		_ok(not m.is_empty(), "colocar %s (%s)" % [id, tm])
		if not m.is_empty():
			m["modelo_d3"] = id
			var alt := Mobiliario.altura_anclaje_d3(id)
			if alt > 0.0 and tm in ["poste_electrico", "farol"]:
				m["altura_anclaje"] = alt
			colocados[int(m.id)] = id
		idx += 1
	_ok(colocados.size() == 40, "colocados=%d (esperado 40)" % colocados.size())

	# Reconstruir capas visuales.
	mob.reconstruir(ciudad)
	var mmi_cnt := 0
	for h in mob.get_children():
		if h is MultiMeshInstance3D:
			mmi_cnt += 1
	_ok(mmi_cnt >= 40, "MultiMeshInstance3D creados=%d (esperado >= 40)" % mmi_cnt)
	_ok(mob._lum_mob.size() >= 6, "puntos de luz extraidos de faroles D3=%d" % mob._lum_mob.size())

	# Alternar iluminacion nocturna y diurna.
	mob.actualizar_iluminacion(true, Vector3.ZERO, 2)
	var luces_on := 0
	for sp: SpotLight3D in mob._pool_calle:
		if sp.visible:
			luces_on += 1
	_ok(luces_on >= 1, "luces nocturnas activadas=%d" % luces_on)
	mob.actualizar_iluminacion(false, Vector3.ZERO, 2)

	# Verificar preview de todos los 40 modelos.
	for id: String in ids_cat:
		var tm := str(tipo_por_d3.get(id, ""))
		var pv := mob.crear_preview(tm, {"modelo_d3": id})
		_ok(pv != null and pv.get_child_count() >= 1, "preview %s valida" % id)
		pv.free()

	# Verificar semaforo D3 en Senaletica.
	var sem_d3 := sen._construir_semaforo_modelo()
	_ok(sem_d3.has("root") and sem_d3.has("r") and sem_d3.has("a") and sem_d3.has("v"), "semaforo D3 en Senaletica")
	(sem_d3.root as Node).free()

	# Verificar alturas D3 en red electrica.
	red.sincronizar_desde_ciudad(ciudad.objetos, ciudad.mobiliario, [], [], ciudad.altura)
	_ok(red.nodos.size() >= 17, "nodos electricos sincronizados=%d (esperado >= 17)" % red.nodos.size())
	var vio_alto := false
	for n: Dictionary in red.nodos.values():
		if str((n.get("meta", {}) as Dictionary).get("modelo_d3", "")) == "poste_madera_rural_cl_01":
			vio_alto = float(n.get("altura_anclaje", 0.0)) > 9.0
	_ok(vio_alto, "poste_madera_rural_cl_01 conserva altura de anclaje D3 > 9.0 m")
	red_vis.actualizar()

	# Verificar persistencia guardar -> cargar de modelo_d3 en los 40 objetos.
	var mundo := Mundo.new()
	var arr_mob: Array = mundo._guardar_mobiliario(ciudad)
	_ok(arr_mob.size() == 40, "guardar_mobiliario=%d (esperado 40)" % arr_mob.size())
	var c2 := Ciudad.new(mapa)
	mundo._cargar_extras({"mobiliario": arr_mob}, c2)
	for mid: int in colocados:
		_ok(c2.mobiliario.has(mid) and str(c2.mobiliario[mid].get("modelo_d3", "")) == colocados[mid],
			"persistencia modelo_d3 fallo para id=%d (%s)" % [mid, colocados[mid]])

	# Limpieza y eliminacion de los 40 objetos.
	for mid: int in colocados:
		_ok(ciudad.quitar_mobiliario(mid), "quitar mobiliario %d" % mid)
	_ok(ciudad.mobiliario.is_empty(), "mobiliario vacio tras eliminacion")
	mob.reconstruir(ciudad)

	mob.free()
	sen.free()
	red_vis.free()
	print("=== RESULTADO INTEGRACION D3: %s (%d fallos) ===" % ["OK" if fallos == 0 else "FALLOS", fallos])
	quit(0 if fallos == 0 else 1)


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)
