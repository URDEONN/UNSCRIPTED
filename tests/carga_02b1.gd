extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Trafico = preload("res://simulation/vehicles/transito.gd")
const Vigilancia = preload("res://tests/vigilancia_02b1.gd")

# Un solo circuito para 1.000 coches. La carretera de la prueba ocupa
# dieciséis rectas separadas 26 m, con retornos tangentes y un acceso urbano.
func circuito(m: RefCounted) -> void:
	m.via.clear_points()
	for i in 16:
		var signo := 1 if i%2==0 else -1
		var z := -195+i*26
		m._punto(-185*signo,z,17*signo,0)
		m._punto(185*signo,z,17*signo,0)
	m._punto(-229,148,0,-34)
	m._punto(-229,-148,0,-34)
	m._punto(-185,-195,17,0)
	m.longitud = m.via.get_baked_length()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var tipo := args[0]
	var duracion := int(args[1])
	var cantidad := int(args[2])
	var kmh := float(args[3])
	var m := Ciudad.Mapa.new(int(args[4]))
	if tipo=="estres":
		circuito(m)
	var c := Ciudad.new(m)
	if tipo=="estres":
		if not c.confirmar(c.trazar(Vector2(2,-195),Vector2(2,-240))):
			push_error("Acceso de estrés")
			quit(1)
			return
	elif tipo=="sintetico":
		var a: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-22,149))
		var b: Vector2 = c.vias[0].curva.get_closest_point(Vector2(-5,5))
		if not c.confirmar(c.trazar(a,b,"Calle",Vector2(-22.54,80.83))):
			push_error("Curva de prueba")
			quit(1)
			return
	else:
		Barrio.expandir(c)
	var t := Trafico.new(m,cantidad/2,kmh)
	t.desvio = Trafico.Desvio.new(c)
	var d := t.desvio
	if tipo=="estres":
		# Dejar un hueco inicial a ambos lados del acceso. A 1.000 coches
		# el reparto uniforme no contiene ni un hueco de incorporación.
		var s: float = c.red.accesos.values()[0]
		for u in t.flota:
			var orden: int = u.id%(cantidad/2)
			var offset := 30.+orden*(m.longitud-60.)/(cantidad/2)
			if u.id==0:
				offset = -4.65
			u.s = fposmod(s+u.sentido*offset,m.longitud)
			u.orientacion = t.direccion(u,u.s)
		t.ordenar()
	var auditor := Vigilancia.new(t)
	print("CARGA ",tipo," kmh ",kmh," vehículos ",cantidad," longitud ",m.longitud," accesos ",c.red.accesos)
	for i in duracion:
		auditor.segundo()
		if (i+1)%300==0 or i+1==duracion:
			var media := 0.
			var quietos := 0
			for u in t.flota:
				quietos += int(u.velocidad<.01)
				media += u.velocidad
			print("T ",i+1," quietos ",quietos," media ",media/cantidad," urbanos ",d.urbanos.size()," viajes ",d.viajes," retornos ",d.completos," reservas ",d.reservas.size()," espera ",auditor.espera_actual," ciclos ",d.ciclos)
	if not auditor.resultado() or t.flota.size()!=cantidad or not c.red.errores.is_empty() or (tipo=="estres" and d.viajes==0):
		push_error("Carga con incidencias")
		quit(1)
		return
	print("CARGA_02B1_OK")
	quit()
