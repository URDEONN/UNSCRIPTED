extends SceneTree

func _initialize() -> void:
	call_deferred("_probar")

func _probar() -> void:
	if not ClassDB.class_exists("BTPlayer") or not ClassDB.class_exists("LimboHSM"):
		push_error("La extension no registro BTPlayer y LimboHSM")
		quit(1)
		return
	var tablero: Object = ClassDB.instantiate("Blackboard")
	tablero.call("set_var", &"destino", 42)
	var arbol: Resource = ClassDB.instantiate("BehaviorTree")
	var secuencia: Object = ClassDB.instantiate("BTSequence")
	secuencia.call("add_child", ClassDB.instantiate("BTAlwaysSucceed"))
	arbol.call("set_root_task", secuencia)
	var agente := Node.new()
	root.add_child(agente)
	var instancia: Object = arbol.call("instantiate", agente, tablero, agente, root)
	var estado: int = instancia.call("update", 0.016)
	if estado != ClassDB.class_get_integer_constant("BTTask", "SUCCESS") or tablero.call("get_var", &"destino") != 42:
		push_error("La secuencia o el blackboard no respondieron de forma esperada: %d" % estado)
		quit(1)
		return
	print("LIMBO_03F_OK estado=%d motor=%s renderer=%s" % [estado, Engine.get_version_info().string, DisplayServer.get_name()])
	quit()
