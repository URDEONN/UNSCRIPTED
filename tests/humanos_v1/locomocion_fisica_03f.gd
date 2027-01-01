extends SceneTree

## Verifica articulaciones y apoyo sobre un plano recorrido por la escena real.
## Ejecutar en Godot 4.8 con --headless --script res://tests/humanos_v1/locomocion_fisica_03f.gd.

const HUMANO := preload("res://rendering/humanos_v1/humano_v1.tscn")


func _initialize() -> void:
	call_deferred("_probar")


func _probar() -> void:
	var fallos := 0
	for variante in [1, 2, 3, 4, 5]:
		for pendiente in [0.0, 0.23, -0.23]:
			for rapidez in [0.55, 1.4, 2.10, 3.4]:
				fallos += _ciclo(variante, pendiente, rapidez)
		for escala in [1.0, 2.0, 5.0]:
			fallos += _transiciones(variante, escala)
	print("LOCOMOCION_FISICA_03F_FALLOS=", fallos)
	quit(1 if fallos else 0)


func _ciclo(variante: int, pendiente: float, rapidez: float) -> int:
	var h := HUMANO.instantiate()
	root.add_child(h)
	h.set_process(false)
	h.configurar({"id": variante, "arquetipo": "H0%d" % variante, "lod": 0})
	var skel := h.get_node("Visual/Esqueleto") as Skeleton3D
	h.establecer_accion(&"correr" if rapidez > 2.3 else &"caminar")
	h.establecer_movimiento(Vector3(0.0, -rapidez * pendiente, -rapidez), Vector3.FORWARD)
	var rodilla_min := INF
	var error_largo := 0.0
	var suelo_error := 0.0
	var paso_deslizamiento := 0.0
	var apoyos := 0
	var prev_contacto := [false, false]
	var prev_z := [0.0, 0.0]
	for i in 140:
		h.position += Vector3(0.0, -rapidez * pendiente, -rapidez) / 30.0
		h._process(1.0 / 30.0)
		if i < 30:
			continue
		for pie_idx in 2:
			var lado := "izq" if pie_idx == 0 else "der"
			var femur_idx := skel.find_bone("muslo_" + lado)
			var tibia_idx := skel.find_bone("pantorrilla_" + lado)
			var tob_idx := skel.find_bone("pie_" + lado)
			var pelvis := skel.get_bone_global_pose(femur_idx).origin
			var rodilla := skel.get_bone_global_pose(tibia_idx).origin
			var tobillo := skel.get_bone_global_pose(tob_idx)
			var eje := (tobillo.origin - pelvis).normalized()
			var polo := (Vector3.FORWARD - eje * Vector3.FORWARD.dot(eje)).normalized()
			rodilla_min = minf(rodilla_min, polo.dot(rodilla - pelvis))
			error_largo = maxf(error_largo, absf(rodilla.distance_to(pelvis) - skel.get_bone_rest(tibia_idx).origin.length()))
			error_largo = maxf(error_largo, absf(tobillo.origin.distance_to(rodilla) - skel.get_bone_rest(tob_idx).origin.length()))
			var fase := fposmod(h._fase + 0.5 * pie_idx, 1.0)
			var contacto := fase < lerpf(0.64, 0.42, h._carrera)
			if contacto:
				var altura_talon := skel.get_bone_global_rest(tob_idx).origin.y
				var punto: Vector3 = h.position + tobillo * Vector3(0.0, 0.0, -altura_talon)
				suelo_error = maxf(suelo_error, absf(punto.y - punto.z * pendiente))
				if prev_contacto[pie_idx] and fase > 0.10:
					paso_deslizamiento = maxf(paso_deslizamiento, absf(punto.z - prev_z[pie_idx]))
				prev_z[pie_idx] = punto.z
				apoyos += 1
			prev_contacto[pie_idx] = contacto
	h.free()
	var ok := rodilla_min > 0.0 and error_largo < 0.0002 and suelo_error < 0.002 and paso_deslizamiento < 0.002 and apoyos > 60
	print("H0%d v=%.2f p=%.2f rodilla_min=%.5f segmento_err=%.6f suelo_err=%.6f deriva=%.6f contacto=%d ok=%s" % [
		variante, rapidez, pendiente, rodilla_min, error_largo, suelo_error, paso_deslizamiento, apoyos, ok])
	return 0 if ok else 1


func _transiciones(variante: int, escala: float) -> int:
	var h := HUMANO.instantiate()
	root.add_child(h)
	h.set_process(false)
	h.configurar({"id": variante, "arquetipo": "H0%d" % variante, "lod": 0})
	h.establecer_escala_tiempo(escala)
	var skel := h.get_node("Visual/Esqueleto") as Skeleton3D
	var pose_antes := Vector3.ZERO
	var salto_max := 0.0
	var diferencia_angulo_max := 0.0
	var angulo_anterior := 0.0
	var zancada_animada := false
	for i in 120:
		var accion := &"correr" if i < 30 or i >= 60 else &"quieto"
		var direccion := Vector3.FORWARD if i < 60 else Vector3.BACK
		var velocidad := direccion * 3.4 if accion == &"correr" else Vector3.ZERO
		h.establecer_accion(accion)
		h.establecer_movimiento(velocidad, direccion)
		h.position += velocidad * escala / 30.0
		h._process(1.0 / 30.0)
		var pose := skel.get_bone_global_pose(skel.find_bone("pie_izq")).origin
		var angulo: float = h.get_node("Visual").rotation.y
		if i == 0:
			pose_antes = pose
		if i > 0:
			salto_max = maxf(salto_max, pose.distance_to(pose_antes))
			diferencia_angulo_max = maxf(diferencia_angulo_max, absf(wrapf(angulo - angulo_anterior, -PI, PI)))
			zancada_animada = zancada_animada or pose.distance_to(pose_antes) > 0.06
		pose_antes = pose
		angulo_anterior = angulo
		if i == 55:
			for lado in ["izq", "der"]:
				var tobillo := skel.find_bone("pie_" + lado)
				if skel.get_bone_global_pose(tobillo).origin.distance_to(skel.get_bone_global_rest(tobillo).origin) > 0.005:
					h.free()
					printerr("H0%d x%d conserva un pie alzado o adelantado despu?s de detenerse" % [variante, escala])
					return 1
	var dot: float = (-h.get_node("Visual").global_basis.z).dot(Vector3.BACK)
	h.free()
	# Una muestra gr?fica a x5 cubre 167 ms simulados. Acotar el avance
	# por tiempo simulado y por la extensi?n de la zancada evita confundir
	# una pose de vuelo completa con un salto discontinuo del esqueleto.
	var limite_pie := minf(0.90, 7.5 * escala / 30.0)
	var ok := (dot > 0.99 and zancada_animada and salto_max < limite_pie
		and diferencia_angulo_max <= 5.6 * escala / 30.0 + 0.0001)
	print("H0%d x%d giro_tope=%.3f pie_tope=%.3f dot=%.3f ok=%s" % [
		variante, escala, diferencia_angulo_max, salto_max, dot, ok])
	return 0 if ok else 1
