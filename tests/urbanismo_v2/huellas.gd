extends SceneTree
const Huellas = preload("res://simulation/vehicles/huellas.gd")
const Est = preload("res://simulation/urbanismo/estacionamiento.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
var fallos := 0

func exigir(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		fallos += 1

func _initialize() -> void:
	var c := Ciudad.new(Ciudad.Mapa.new(37127))
	var est := Est.new()
	for id in [1,2]:
		c.objetos[id] = {id=id,clase="obra",tipo="R01",p=Vector2(25*id,10),tam=Vector2(8,7),via=0,giro=0.,etapa=5}
	var plaza := est.reservar_plaza(c,1,7,0)
	exigir(not plaza.is_empty() and est.reservar_plaza(c,1,8,0).is_empty(),"doble titular")
	exigir(est.reservar_plaza(c,2,7,0).is_empty(),"dos plazas por coche")
	est.fases[7] = "saliendo"
	est.liberar_plaza(1,0,8)
	exigir(est.estado_plaza(plaza).estado=="saliendo" and est.reservar_plaza(c,1,8,0).is_empty(),"liberación prematura")
	est.liberar_vehiculo(7)
	exigir(not est.reservar_plaza(c,1,8,0).is_empty(),"liberación efectiva")
	est.limpiar_inexistentes(c,{})
	exigir(est.ocupadas.is_empty() and est.por_vehiculo.is_empty(),"reservas huérfanas")
	exigir(not est.es_compatible_con_plaza(0,{ancho_max=1.}),"ancho")
	var h := Huellas.new()
	c.mobiliario[1] = {id=1,p=Vector2(5,0),giro=PI*.5,tipo="reja"}
	h.iniciar(c)
	h.insertar(Huellas.auto(7,0,Vector2.ZERO,Vector2.RIGHT))
	h.insertar(Huellas.auto(8,0,Vector2(0,3),Vector2.RIGHT))
	exigir(not h.avanzar(7,Vector2(11,0),Vector2.RIGHT) and h.bloqueador==-2,"barrido frente a reja")
	exigir(not h.avanzar(7,Vector2(0,8),Vector2.DOWN) and h.bloqueador==8,"plaza contigua ocupada")
	var curva := Curve2D.new()
	curva.add_point(Vector2.ZERO)
	curva.add_point(Vector2(-8,0))
	exigir(h.reservar(7,curva,true),"reversa libre")
	exigir(not h.libre(Huellas.auto(8,0,Vector2(-7,0),Vector2.DOWN)),"trayectoria exclusiva")
	exigir(h.avanzar(7,Vector2(-.05,0),Vector2.RIGHT),"reversa del titular")
	if not fallos:
		print("HUELLAS_V2_OK")
	quit(int(fallos>0))
