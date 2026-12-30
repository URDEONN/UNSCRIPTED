extends SceneTree
const C = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")

func _initialize() -> void:
	probar.call_deferred()

func altura(x: float, z: float) -> float:
	var rayo := PhysicsRayQueryParameters3D.create(Vector3(x,4,z),Vector3(x,0,z))
	var res := root.world_3d.direct_space_state.intersect_ray(rayo)
	return res.position.y if not res.is_empty() else -1.0

func probar() -> void:
	var c := C.new()
	root.add_child(c)
	c.nueva_parcela_rect(Vector3.ZERO,20,20)
	c.crear_habitacion_rect(Vector2(-4,-4),Vector2(1,4))
	c.crear_habitacion_rect(Vector2(1,0),Vector2(4,4))
	c.agregar_planta_perimetro()
	c.agregar_escalera("recta",Vector2(-1,0),0,0)
	var res := C.Geo.construir_vivienda_combinada(c.doc)
	var body := StaticBody3D.new()
	root.add_child(body)
	C.Geo.sincronizar_colisiones(body,res.colisiones)
	await physics_frame
	await physics_frame
	var piso := C.Datos.y_piso(c.doc,1)
	var descanso := altura(-2.5,0)
	var pel := altura(-1,0)
	var patio := altura(3,-2)
	print("LOSA_02E3 piso=",piso," descanso=",descanso," escalera=",pel," patio=",patio)
	quit(0 if absf(descanso-piso)<0.02 and pel>0.5 and pel<piso-0.5 and patio<0 else 1)
