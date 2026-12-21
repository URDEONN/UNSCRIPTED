extends SceneTree
## Base común para capturas reales y vídeo. El reloj sólo avanza al llamar a simular.
const Rural = preload("res://scenes/main/rural.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const DIR := "res://.local/sprint_02a/"
var j: Rural
const Editor = preload("res://ui/urbanismo.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
var e: Editor
var c: Ciudad

func cargar(escena := "main/rural",tam := Vector2i(1920,1080)) -> void:
	if j:
		j.free()
	root.borderless = true
	root.size = tam
	j = load("res://scenes/"+escena+".tscn").instantiate()
	root.add_child(j)
	current_scene = j
	j.controlado = true
	j.set_process_unhandled_input(false)
	e = j.editor
	e.automatico = true
	c = e.ciudad
	for i in 5:
		await RenderingServer.frame_post_draw

func enfocar(p: Vector2,zoom: float,giro := 0.,angulo := 50.,altura := 0.) -> void:
	j.camara.foco = j.mapa.lugar(p.x,p.y)+Vector3.UP*altura
	j.camara.size = zoom
	j.camara.objetivo = zoom
	j.camara.giro = giro
	j.camara.angulo = angulo
	j.camara.actualizar()

func casa(tipo: String) -> Dictionary:
	for o: Dictionary in c.objetos.values():
		if o.tipo==tipo:
			return o
	push_error("No hay "+tipo)
	return {}

func retrato(o: Dictionary,giro := 20.,angulo := 32.,zoom := 0.) -> void:
	enfocar(o.p,zoom if zoom else maxf(12,o.tam.x*1.14),-rad_to_deg(o.giro)+giro,angulo,1.6)

func acabar() -> void:
	for o: Dictionary in c.objetos.values():
		if o.clase=="obra":
			o.tiempo = c.duracion
			c.actualizar(o)
