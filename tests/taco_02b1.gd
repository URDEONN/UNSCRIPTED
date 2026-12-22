extends SceneTree
const Partidas = preload("res://core/persistence/partidas.gd")
var t: RefCounted
var d: RefCounted
var inicial := {}
var pruebas := []
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or not args[1].is_valid_int() or int(args[1])<1:
		push_error("Indica archivo .uns y segundos de simulación")
		quit(1)
		return
	var p := Partidas.new(args[0].get_base_dir()+"/")
	var mundo := p.cargar(args[0].get_file())
	if mundo.is_empty():
		push_error(p.error)
		quit(1)
		return
	t = mundo.trafico
	if t.flota.is_empty():
		push_error("La prueba requiere vehículos")
		quit(1)
		return
	d = t.desvio
	var s: Dictionary = mundo.datos
	print("MUNDO ",s.mundo," objetos ",s.objetos.size()," accesos ",mundo.ciudad.red.accesos," carga_ms ",p.carga_ms)
	for u in t.flota:
		inicial[u.id] = u.recorrido
	pruebas = d.urbanos.keys()
	var observar := preload("res://tests/vigilancia_02b1.gd").new(t)
	if args.size()>2 and args[2]=="B" and inicial.has(49) and not pruebas.has(49):
		pruebas.append(49)
	var duracion := int(args[1])
	for i in duracion+1:
		if i>0:
			observar.segundo()
		if i in [0,1,5,10,30,60,120,duracion] or i%600==0:
			medir(i)
	for id in pruebas:
		print("PROGRESO ",id," primer_m_s ",observar.primero.get(id,-1))
	if not observar.resultado():
		push_error("Regresión de circulación o integridad")
		quit(1)
		return
	print("RECUPERACION_OK")
	quit()

func medir(i: int) -> void:
	var estados := {}
	var quietos := 0
	var velocidad := 0.
	var avance := 0.
	var espera := 0.
	var reserva := 0
	for u in t.flota:
		estados[u.estado] = estados.get(u.estado,0)+1
		quietos += int(u.velocidad<.01)
		velocidad += u.velocidad
		avance += u.recorrido-inicial[u.id]
	for v in d.urbanos.values():
		espera = maxf(espera,v.espera)
		reserva += int(v.reservado)
	print("T ",i," quietos ",quietos," urbanos ",d.urbanos.size()," media ",velocidad/t.flota.size()," avance ",avance," espera ",espera," completos ",d.completos," permisos ",reserva," control ",d.reservas.keys()," ",estados)
	for id in pruebas:
		var u = t.flota[id]
		print("ID ",id," avance ",u.recorrido-inicial[id]," kmh ",u.velocidad*3.6)
	if i in [0,1,120]:
		for v in d.urbanos.values():
			if v.detenido:
				continue
			var g: Dictionary = v.tramos[v.siguiente_giro()]
			print("URB ",v.coche," punto ",v.punto," rumbo ",v.direccion," espera ",v.espera," permiso ",v.reservado," compromiso ",v.retenido," próximos ",g.desde-v.distancia," ",g.g.id," cedentes ",v.cedentes)
		for n in d.ciudad.red.accesos:
			for u in t.flota:
				if not d.urbanos.has(u.id):
					var dist := wrapf((d.ciudad.red.accesos[n]-u.s)*u.sentido,-t.mapa.longitud*.5,t.mapa.longitud*.5)
					if absf(dist)<25:
						print("RURAL ",u.id," sentido ",u.sentido," nodo ",n," d ",dist," líder ",u.lider," separación ",u.separacion," v ",u.velocidad," margen ",d.margen_rural(u))
