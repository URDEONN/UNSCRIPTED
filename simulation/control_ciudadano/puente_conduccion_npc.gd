extends RefCounted
class_name PuenteConduccionNpc
## Puente entre el control directo de un ciudadano y el sistema de conducción existente (`rural._conducir`).
## Garantiza:
## - No duplicar al humano al entrar o salir del vehículo.
## - No instanciar un vehículo nuevo para simular la entrada.
## - Sincronizar la posición lógica del ciudadano mientras conduce.
## - Encontrar una posición lateral/trasera despejada al salir para nunca quedar dentro de la carrocería.


const ControladorPersonajeScript := preload("res://simulation/control_ciudadano/controlador_personaje.gd")


func buscar_vehiculo_cercano(rural: Node, pos_npc: Vector3, radio_max: float = 3.8) -> Dictionary:
	if rural == null:
		return {"ok": false}
	var flota_vis: Variant = rural.get("flota") if "flota" in rural else null
	var trafico: Variant = rural.get("trafico") if "trafico" in rural else null
	if flota_vis == null or trafico == null or not ("coches" in flota_vis) or not ("flota" in trafico):
		return {"ok": false}

	var coches_vis: Array = flota_vis.coches
	var coches_sim: Array = trafico.flota
	var n := mini(coches_vis.size(), coches_sim.size())
	var mejor_idx := -1
	var mejor_d := radio_max
	var mejor_nodo: Node3D = null

	for i in n:
		var nodo_v: Variant = coches_vis[i]
		if not (nodo_v is Node3D) or not is_instance_valid(nodo_v) or not (nodo_v as Node3D).visible:
			continue
		var sim_v: Variant = coches_sim[i]
		if sim_v == null:
			continue
		var reservado := false
		if trafico.has_method("esta_en_reserva"):
			reservado = bool(trafico.call("esta_en_reserva", i))
		elif "reservado" in sim_v:
			reservado = bool(sim_v.get("reservado"))
		if reservado:
			continue
		var vel_v := absf(float(sim_v.get("velocidad"))) if "velocidad" in sim_v else 0.0
		if vel_v > 3.2:
			continue
		var n3 := nodo_v as Node3D
		var d := n3.global_position.distance_to(pos_npc)
		if d < mejor_d:
			mejor_d = d
			mejor_idx = i
			mejor_nodo = n3

	if mejor_idx < 0:
		return {"ok": false}
	return {
		"ok": true,
		"indice": mejor_idx,
		"nodo": mejor_nodo,
		"distancia_m": mejor_d,
	}


func entrar_vehiculo(
	rural: Node,
	indice_vehiculo: int,
	visual_npc: Node3D,
	controlador: ControladorPersonajeScript
) -> bool:
	if rural == null or indice_vehiculo < 0 or not rural.has_method("_conducir"):
		return false
	var trafico: Variant = rural.get("trafico") if "trafico" in rural else null
	if trafico == null or not ("flota" in trafico):
		return false
	var coches_sim: Array = trafico.flota
	if indice_vehiculo >= coches_sim.size():
		return false

	# Desactivar colisionador a pie y ocultar visual del ciudadano (sin eliminarlo ni duplicarlo).
	if controlador != null:
		controlador.establecer_activo(false)
	if visual_npc != null and is_instance_valid(visual_npc):
		visual_npc.visible = false

	# Transferir autoridad al sistema original de conducción de `rural.gd`.
	rural.set("controlado", false)
	rural.set("seleccionado", indice_vehiculo)
	rural.call("_conducir")

	var conduciendo_ahora := esta_conduciendo(rural)
	if not conduciendo_ahora:
		if visual_npc != null and is_instance_valid(visual_npc):
			visual_npc.visible = true
		return false
	return true


func esta_conduciendo(rural: Node) -> bool:
	if rural == null or not ("trafico" in rural) or rural.trafico == null:
		return false
	return rural.trafico.conductor != null


func forzar_abandono_vehiculo(rural: Node) -> void:
	if rural != null and esta_conduciendo(rural) and rural.has_method("_abandonar"):
		rural.call("_abandonar")


func obtener_transform_vehiculo(rural: Node, indice_vehiculo: int) -> Transform3D:
	if rural == null or indice_vehiculo < 0:
		return Transform3D.IDENTITY
	var flota_vis: Variant = rural.get("flota") if "flota" in rural else null
	if flota_vis != null and "coches" in flota_vis:
		var coches: Array = flota_vis.coches
		if indice_vehiculo < coches.size():
			var n_v: Variant = coches[indice_vehiculo]
			if n_v is Node3D and is_instance_valid(n_v):
				return (n_v as Node3D).global_transform
	return Transform3D.IDENTITY


func calcular_posicion_salida_segura(
	rural: Node,
	indice_vehiculo: int,
	mundo_3d: World3D
) -> Vector3:
	var xf := obtener_transform_vehiculo(rural, indice_vehiculo)
	var centro := xf.origin
	var lat := xf.basis.x.normalized()
	var frente := xf.basis.z.normalized()

	# Probar primero puerta izquierda, luego derecha, luego extremos laterales más amplios y atrás.
	var offsets: Array[Vector3] = [
		-lat * 1.65,
		lat * 1.65,
		-lat * 2.25,
		lat * 2.25,
		-frente * 3.05,
		frente * 3.05,
	]

	var mapa: Variant = rural.get("mapa") if (rural != null and "mapa" in rural) else null
	var coches_vis: Array = []
	if rural != null and "flota" in rural and rural.flota != null and "coches" in rural.flota:
		coches_vis = rural.flota.coches

	for off: Vector3 in offsets:
		var cand := centro + Vector3(off.x, 0.0, off.z)
		if mapa != null and mapa.has_method("altura"):
			cand.y = float(mapa.call("altura", cand.x, cand.z))
		else:
			cand.y = centro.y

		if _solapa_algun_vehiculo(cand, coches_vis):
			continue
		if _espacio_fisico_libre(cand, mundo_3d):
			return cand

	var respaldo := centro - lat * 2.4
	if mapa != null and mapa.has_method("altura"):
		respaldo.y = float(mapa.call("altura", respaldo.x, respaldo.z))
	return respaldo


static func _solapa_algun_vehiculo(punto: Vector3, coches_vis: Array) -> bool:
	for n_v: Variant in coches_vis:
		if not (n_v is Node3D) or not is_instance_valid(n_v) or not (n_v as Node3D).visible:
			continue
		var n3 := n_v as Node3D
		var rel := n3.global_transform.affine_inverse() * punto
		# Semidimensiones conservadoras de automóvil/camioneta/bus con margen corporal de 0.32 m.
		if absf(rel.x) < 1.32 and absf(rel.z) < 2.60 and absf(rel.y) < 2.2:
			return true
	return false


static func _espacio_fisico_libre(punto: Vector3, mundo_3d: World3D) -> bool:
	if mundo_3d == null:
		return true
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.60
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, punto + Vector3(0.0, 0.88, 0.0))
	q.collision_mask = 1
	var hits := mundo_3d.direct_space_state.intersect_shape(q, 4)
	return hits.is_empty()
