extends SceneTree
## Mismo recorrido para las comparaciones con la versión previa. El reloj avanza a 30 Hz.
const Partidas = preload("res://core/persistence/partidas.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Trafico = preload("res://simulation/vehicles/transito.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Auditor = preload("res://tests/auditor_02b2.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or int(args[1])<1:
		quit(2)
		return
	var t: RefCounted
	var caso := args[0]
	if caso.ends_with(".uns"):
		var p := Partidas.new(caso.get_base_dir()+"/")
		var m := p.cargar(caso.get_file())
		if m.is_empty():
			push_error(p.error)
			quit(1)
			return
		t = m.trafico
		print("CASO ",m.datos.juego," formato ",m.datos.formato," generador ",m.datos.generador," objetos ",m.datos.objetos.size()," tiempo ",m.datos.mundo.tiempo)
	else:
		var mapa := Ciudad.Mapa.new(int(args[4]) if args.size()>4 else 37127)
		var c := Ciudad.new(mapa)
		if caso=="barrio":
			Barrio.expandir(c)
		elif caso=="callejon":
			if not c.confirmar(c.trazar(Vector2(0,3),Vector2(0,83))):
				quit(2)
				return
		else:
			quit(2)
			return
		t = Trafico.new(mapa,int(args[2])/2 if args.size()>2 else 28,float(args[3]) if args.size()>3 else 64.)
		t.desvio = Trafico.Desvio.new(c)
	var a := Auditor.new(t)
	var ok := a.probar(int(args[1]))
	if ok:
		print("FLUJO_02B2_OK")
	else:
		push_error("Pérdida de progreso o seguridad. Consulta el registro.")
	quit(0 if ok else 1)
