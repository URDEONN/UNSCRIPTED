extends SceneTree
## Prueba unitaria pura de simulation/infrastructure/red_electrica.gd (U18).
## Verifica transición legacy_activo, BFS desde subestación P11, autoconexión,
## conexión manual, duplicados, obstáculos, borrado en cascada y serialización.

const RedElectrica = preload("res://simulation/infrastructure/red_electrica.gd")

func _fail(msg: String) -> void:
	push_error("FALLO RED_ELECTRICA_V2: " + msg)
	quit(1)

func _initialize() -> void:
	var r := RedElectrica.new()
	# 1. Sin subestación -> legacy_activo energiza todo para no apagar partidas previas.
	var p1 := r.registrar_nodo("poste_electrico", Vector2(0, 0))
	var p2 := r.registrar_nodo("poste_electrico", Vector2(18, 0))
	if r.modo_transicion != "legacy_activo":
		_fail("Debia iniciar en legacy_activo")
		return
	if not r.nodo_energizado(p1.id) or not r.punto_energizado(Vector2(100, 100)):
		_fail("legacy_activo debia mantener energizado el mapa")
		return

	# 2. Al agregar subestación, conmuta a estricto y calcula por BFS.
	var sub := r.registrar_nodo("subestacion", Vector2(-20, 0))
	if r.modo_transicion != "estricto":
		_fail("Debia conmutar a estricto al crear subestacion")
		return
	if r.nodo_energizado(p1.id) or not r.nodo_energizado(sub.id):
		_fail("p1 no debia estar energizado sin cable desde subestacion")
		return

	# 3. Conexión manual, duplicados y alcance.
	var c1 := r.conectar(sub.id, p1.id)
	if c1.has("error"):
		_fail("Conexion valida sub->p1 fallo: " + str(c1.error))
		return
	var c_dup := r.conectar(p1.id, sub.id)
	if not c_dup.has("error"):
		_fail("No rechazo cable duplicado")
		return
	if not r.nodo_energizado(p1.id) or r.nodo_energizado(p2.id):
		_fail("BFS incorrecto tras conectar sub->p1")
		return

	# 4. Rechazo por edificio bloqueando la trayectoria (incluye casa de 1 piso alto=4.7 m!).
	var obs := [{"id": 99, "p": Vector2(9, 0), "tam": Vector2(6, 6), "giro": 0.0, "alto": 4.7, "es_edificio": true, "nombre": "Casa1P"}]
	var err_obs := r.validar_cable(p1.id, p2.id, obs)
	if err_obs.is_empty():
		_fail("No rechazo cable atravesando casa de 1 piso (4.7 m)")
		return

	# 4b. Límite máximo de 2 conexiones troncales automáticas entre postes cercanos.
	var rg := RedElectrica.new()
	var n_cluster: Array[int] = []
	for pt: Vector2 in [Vector2(0, 0), Vector2(12, 0), Vector2(6, 10), Vector2(18, 10)]:
		n_cluster.append(int(rg.registrar_nodo("poste_electrico", pt).id))
	for nid_c: int in n_cluster:
		rg.autoconectar_nodo(nid_c, [], 2)
	for nid_c: int in n_cluster:
		if rg._contar_enlaces_postes(nid_c) > 2:
			_fail("Poste %d supero 2 conexiones automaticas (%d)" % [nid_c, rg._contar_enlaces_postes(nid_c)])
			return
	# Conexión manual sí puede agregar un 3er enlace sobre un poste que ya tiene 2.
	var poste_full := -1
	var poste_libre := -1
	for i_c in n_cluster.size():
		if rg._contar_enlaces_postes(n_cluster[i_c]) == 2 and poste_full < 0:
			poste_full = n_cluster[i_c]
	for i_c in n_cluster.size():
		var cand := n_cluster[i_c]
		if cand != poste_full and not rg._existe_cable(poste_full, cand):
			poste_libre = cand
			break
	if poste_full >= 0 and poste_libre >= 0:
		var c_man := rg.conectar(poste_full, poste_libre, false)
		if c_man.has("error"):
			_fail("Conexion manual adicional fallo: " + str(c_man.error))
			return
		if rg._contar_enlaces_postes(poste_full) < 3:
			_fail("Conexion manual no incremento grado del poste")
			return

	# 5. Autoconexión sin obstáculos energiza p2 y farol.
	var f1 := r.registrar_nodo("farol", Vector2(30, 4))
	r.autoconectar_nodo(p2.id, [], 2)
	r.autoconectar_nodo(f1.id, [], 1)
	if not r.nodo_energizado(p2.id) or not r.nodo_energizado(f1.id):
		_fail("Autoconexion no energizo p2 y farol")
		return
	if not r.punto_energizado(Vector2(20, 10)) or r.punto_energizado(Vector2(250, 250)):
		_fail("punto_energizado incorrecto en modo estricto")
		return

	# 6. Serialización exacta exportar/importar.
	var snap := r.exportar()
	var r2 := RedElectrica.new()
	r2.importar(snap)
	if r2.nodos.size() != r.nodos.size() or r2.cables.size() != r.cables.size() or not r2.nodo_energizado(f1.id):
		_fail("exportar/importar inconsistente")
		return

	# 7. Borrado en cascada de cables al retirar poste intermedio.
	if not r.quitar_nodo(p2.id):
		_fail("No pudo quitar poste p2")
		return
	if r.nodo_energizado(f1.id):
		_fail("Farol debio quedar sin energia tras quitar p2")
		return
	for cb: Dictionary in r.cables.values():
		if int(cb.a_id) == int(p2.id) or int(cb.b_id) == int(p2.id):
			_fail("Quedo cable huerfano referenciando p2")
			return

	print("RED_ELECTRICA_V2_OK ", r.resumen())
	quit(0)
