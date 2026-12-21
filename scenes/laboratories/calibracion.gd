extends Node3D
## Patrón dimensional estático para UrbanLab, alejado de la partida normal.
const Geo = preload("res://rendering/geometria.gd")
var juego: Node
var casa: Dictionary
var vista := 0

func montar(r: Node) -> void:
	juego = r
	for o: Dictionary in juego.editor.ciudad.objetos.values():
		if o.tipo=="R02":
			casa = o
			break
	var g := Geo.new()
	var base: Vector2 = casa.acceso+Vector2(0.,3.25).rotated(casa.giro)
	position = r.mapa.lugar(base.x,base.y)
	rotation.y = -casa.giro
	var gris := Color("474341")
	for i: int in [-1,1]:
		g.vara(Vector3(.12*i,0,0),Vector3(.09*i,.84,0),.065,.1,gris)
		g.vara(Vector3(.25*i,.76,0),Vector3(.19*i,1.4,0),.049,.073,gris)
	g.vara(Vector3(0,.79,0),Vector3(0,1.47,0),.16,.216,gris,8)
	g.vara(Vector3(0,1.47,0),Vector3(0,1.75,0),.126,.11,gris,8)
	for i in 10:
		g.vara(Vector3(.53,i*.2,0),Vector3(.53,(i+1)*.2,0),.054,.054,Color.WHITE if i%2 else gris)
	g.vara(Vector3(5.8,0,0),Vector3(5.8,9,0),.14,.1,gris)
	g.vara(Vector3(5.8,9,0),Vector3(5.8,9,1.4),.085,.085,gris)
	var m := MeshInstance3D.new()
	m.mesh = g.malla()
	m.material_override = juego.editor.fabrica.material
	add_child(m)
	for i in 2:
		var coche := MeshInstance3D.new()
		coche.mesh = juego.flota.modelos[1+i*2]
		coche.material_override = juego.flota.material
		add_child(coche)
		var p: Vector3 = to_global(Vector3(-3.7+i*7.4,0,1.06))
		coche.global_position = juego.mapa.lugar(p.x,p.z)
		coche.rotation.y = PI*.5

func enfocar() -> void:
	vista = (vista+1)%3
	visible = vista!=0
	juego.camara.foco = position if visible else Vector3(0,0,52)
	juego.camara.giro = -rad_to_deg(casa.giro)-18 if visible else -12.
	juego.camara.angulo = 36. if vista==1 else 56.
	juego.camara.objetivo = [94.,10.,32.][vista]
	juego.camara.size = juego.camara.objetivo
	juego.camara.actualizar()

func accion(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_F10:
			enfocar()
		KEY_F11:
			var o: Dictionary = juego.editor.ciudad.objetos.get(juego.editor.seleccion,casa)
			if o.clase!="obra":
				o = casa
			if juego.editor.ciudad.objetos.has(o.id):
				o.tiempo = (o.etapa%5)*juego.editor.ciudad.duracion/4
				juego.editor.ciudad.actualizar(o)
				juego.pausado = true
		KEY_F12:
			juego.get_tree().reload_current_scene()
