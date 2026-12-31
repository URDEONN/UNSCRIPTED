extends SceneTree
## Reproducción y verificación de orientación de Humanos V1 (Sprint 03A.1).
## Comprueba: 8 direcciones cardinales/diagonales, giros de 90° y 180°,
## trayectoria circular y nodo padre rotado.

const HumanoEscena := preload("res://rendering/humanos_v1/humano_v1.tscn")


func _init() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var fallos := 0

	# 1. Ocho direcciones cardinales y diagonales (con padre sin rotar).
	var dirs: Array[Vector3] = [
		Vector3(0, 0, -1), Vector3(1, 0, -1).normalized(), Vector3(1, 0, 0),
		Vector3(1, 0, 1).normalized(), Vector3(0, 0, 1), Vector3(-1, 0, 1).normalized(),
		Vector3(-1, 0, 0), Vector3(-1, 0, -1).normalized(),
	]
	for idx in dirs.size():
		var d: Vector3 = dirs[idx]
		var h: Node3D = HumanoEscena.instantiate()
		root.add_child(h)
		h.configurar({"id": idx + 1, "semilla": 37127 + idx, "arquetipo": "H01", "altura_m": 1.74})
		h.establecer_accion(&"caminar")
		h.establecer_movimiento(d * 1.4, d)
		var osc := 0.0
		var prev_yaw := 0.0
		for frame in 45:
			h._process(1.0 / 30.0)
			var vis: Node3D = h.get_node("Visual")
			if frame > 15:
				osc = maxf(osc, absf(wrapf(vis.rotation.y - prev_yaw, -PI, PI)))
			prev_yaw = vis.rotation.y
		var vis_fin: Node3D = h.get_node("Visual")
		var frente_mundo := -vis_fin.global_transform.basis.z
		frente_mundo.y = 0.0
		frente_mundo = frente_mundo.normalized()
		var dot := frente_mundo.dot(d)
		if dot < 0.96 or osc > 0.08:
			fallos += 1
			print("ORIENTACION_FAIL dir[%d]=%s frente=%s dot=%.3f osc=%.3f" % [idx, str(d), str(frente_mundo), dot, osc])
		else:
			print("ORIENTACION_OK dir[%d]=%s dot=%.3f osc=%.4f" % [idx, str(d), dot, osc])
		h.queue_free()

	# 2. Giros de 90° y 180°.
	var h_giro: Node3D = HumanoEscena.instantiate()
	root.add_child(h_giro)
	h_giro.configurar({"id": 20, "semilla": 100, "arquetipo": "H02", "altura_m": 1.65})
	h_giro.establecer_accion(&"caminar")
	for d_giro: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		h_giro.establecer_movimiento(d_giro * 1.4, d_giro)
		for _f in 40:
			h_giro._process(1.0 / 30.0)
		var vis_g: Node3D = h_giro.get_node("Visual")
		var fm := -vis_g.global_transform.basis.z
		fm.y = 0.0
		var dot_g := fm.normalized().dot(d_giro)
		if dot_g < 0.95:
			fallos += 1
			print("GIRO_FAIL objetivo=%s frente=%s dot=%.3f" % [str(d_giro), str(fm.normalized()), dot_g])
		else:
			print("GIRO_OK objetivo=%s dot=%.3f" % [str(d_giro), dot_g])
	h_giro.queue_free()

	# 3. Trayectoria circular.
	var h_circ: Node3D = HumanoEscena.instantiate()
	root.add_child(h_circ)
	h_circ.configurar({"id": 30, "semilla": 200, "arquetipo": "H03", "altura_m": 1.78})
	h_circ.establecer_accion(&"caminar")
	var min_dot_circ := 1.0
	for k in 90:
		var ang := TAU * float(k) / 90.0
		var tang := Vector3(-sin(ang), 0.0, cos(ang)).normalized()
		h_circ.establecer_movimiento(tang * 1.4, tang)
		h_circ._process(1.0 / 30.0)
		if k > 12:
			var vis_c: Node3D = h_circ.get_node("Visual")
			var fm_c := -vis_c.global_transform.basis.z
			fm_c.y = 0.0
			min_dot_circ = minf(min_dot_circ, fm_c.normalized().dot(tang))
	if min_dot_circ < 0.85:
		fallos += 1
		print("CIRCULAR_FAIL min_dot=%.3f" % min_dot_circ)
	else:
		print("CIRCULAR_OK min_dot=%.3f" % min_dot_circ)
	h_circ.queue_free()

	# 4. Padre rotado 90 grados.
	var padre := Node3D.new()
	padre.rotation.y = PI * 0.5
	root.add_child(padre)
	var h_pad: Node3D = HumanoEscena.instantiate()
	padre.add_child(h_pad)
	h_pad.configurar({"id": 40, "semilla": 300, "arquetipo": "H05", "altura_m": 1.85})
	h_pad.establecer_accion(&"caminar")
	var d_mundo := Vector3(1, 0, 0)
	h_pad.establecer_movimiento(d_mundo * 1.4, d_mundo)
	for _f in 40:
		h_pad._process(1.0 / 30.0)
	var vis_p: Node3D = h_pad.get_node("Visual")
	var fm_p := -vis_p.global_transform.basis.z
	fm_p.y = 0.0
	var dot_p := fm_p.normalized().dot(d_mundo)
	if dot_p < 0.95:
		fallos += 1
		print("PADRE_ROTADO_FAIL objetivo=%s frente=%s dot=%.3f" % [str(d_mundo), str(fm_p.normalized()), dot_p])
	else:
		print("PADRE_ROTADO_OK dot=%.3f" % dot_p)
	padre.queue_free()

	print("TEST_ORIENTACION_HUMANOS_V1 fallos=%d" % fallos)
	quit(0 if fallos == 0 else 1)
