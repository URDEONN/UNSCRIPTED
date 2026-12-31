extends SceneTree
## Sonda headless rápida: instancia humano_v1.tscn, configura H01, ejercita
## contrato (movimiento, acciones, LODs) y reporta triángulos/errores.

func _initialize() -> void:
	var escena := load("res://rendering/humanos_v1/humano_v1.tscn")
	var h: Node3D = escena.instantiate()
	root.add_child(h)
	var errores := 0

	# Configuración mínima del contrato.
	h.configurar({"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74})
	var perfil: Dictionary = h.obtener_perfil()
	print("SONDA perfil arquetipo=", perfil.get("arquetipo"), " altura=", perfil.get("altura_m"))

	# LODs.
	for lod in [0, 1, 2]:
		h.establecer_lod(lod)
		await process_frame
		var st: Dictionary = h.estadisticas()
		print("SONDA lod=", lod, " mallas=", st.mallas, " tris=", st.triangulos, " ms=", st.generado_ms)

	# Acciones + movimiento.
	h.establecer_lod(0)
	for acc in [&"quieto", &"caminar", &"correr", &"esperar", &"sentado", &"conducir", &"panico", &"caido"]:
		h.establecer_accion(acc)
		h.establecer_movimiento(Vector3(1.4, 0, 0.6), Vector3(1, 0, 0.4))
		for i in 10:
			await process_frame
		await process_frame
	print("SONDA acciones OK")

	# Determinismo: mismo perfil dos veces.
	var h2: Node3D = escena.instantiate()
	root.add_child(h2)
	h2.configurar({"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74})
	print("SONDA determinismo perfil1=", str(h.obtener_perfil()) == str(h2.obtener_perfil()))

	# Ciclo crear/liberar.
	for i in 20:
		var tmp: Node3D = escena.instantiate()
		root.add_child(tmp)
		tmp.configurar({"id": i, "semilla": 1000 + i, "arquetipo": "H0%d" % (i % 5 + 1), "altura_m": 1.7})
		tmp.queue_free()
	await process_frame
	await process_frame
	print("SONDA ciclos OK errores=", errores)
	print("SONDA_FIN")
	quit()
