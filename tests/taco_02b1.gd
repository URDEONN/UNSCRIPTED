extends SceneTree
const Partidas = preload("res://core/persistence/partidas.gd")
var t: RefCounted
var d: RefCounted
var inicial := {}
var pruebas := []
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var p := Partidas.new(args[0].get_base_dir()+"/")
	var mundo := p.cargar(args[0].get_file())
	if mundo.is_empty():
		push_error(p.error)
		quit(1)
		return
	t = mundo.trafico
	d = t.desvio
	var s: Dictionary = mundo.datos
	print("MUNDO ",s.mundo," objetos ",s.objetos.size()," accesos ",mundo.ciudad.red.accesos," carga_ms ",p.carga_ms)
	for u in t.flota:
		inicial[u.id] = u.recorrido
	pruebas = d.urbanos.keys()
	var inicio := Time.get_ticks_usec()
	var duracion := int(args[1])
	for i in duracion+1:
		if i>0:
			t.avanzar(1.)
		if i in [0,1,5,10,30,60,120,duracion] or i%600==0:
			medir(i)
	print("PASO_US ",(Time.get_ticks_usec()-inicio)/float(duracion*30))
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
