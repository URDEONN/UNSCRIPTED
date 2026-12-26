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

	# 4. Rechazo por edificio bloqueando la trayectoria.
	var obs := [{"id": 99, "p": Vector2(9, 0), "tam": Vector2(6, 6), "giro": 0.0, "alto": 7.5, "nombre": "Casa"}]
	var err_obs := r.validar_cable(p1.id, p2.id, obs)
	if err_obs.is_empty():
		_fail("No rechazo cable atravesando edificio")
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
