extends "res://tests/carga_02b1.gd"
const Auditor = preload("res://tests/auditor_02b2.gd")

# Construir la condición inicial antes del primer paso. Cada vehículo
# ya urbano tiene un recorrido legal, no se crean ni reubican durante el ensayo.
func demanda(t: Trafico,c: Ciudad) -> int:
	var d := t.desvio
	var usados := {}
	for u in t.flota:
		if u.id==0 or Trafico.es_pesado(u.tipo):
			continue
		for n: Vector2i in c.red.accesos:
			var entrada := c.red.rural(n,true,u.sentido)
			for ids in c.red.caminos(entrada,u.tipo,u.sentido):
				var v := d.nuevo(u.id,ids)
				for tramo in v.tramos:
					if not tramo.g.is_empty() or usados.has(tramo.id) or tramo.hasta-tramo.desde<15.:
						continue
					v.distancia = (tramo.desde+tramo.hasta)*.5
					v.actualizar()
					usados[tramo.id] = true
					d.urbanos[u.id] = v
					d.viajes += 1
					u.orientacion = -v.pose(t.mapa).basis.z
					u.velocidad = minf(u.velocidad,tramo.vel)
					break
				if d.urbanos.has(u.id):
					break
			if d.urbanos.has(u.id):
				break
		if usados.size()>=12 or u.id>48:
			break
	t.ordenar()
	return usados.size()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var tipo := args[0]
	var duracion := int(args[1])
	var cantidad := int(args[2])
	var kmh := float(args[3])
	var m := Ciudad.Mapa.new(int(args[4]))
	circuito(m)
	var c := Ciudad.new(m)
	var puntos := [-112,-36,32,111]
	for x: int in puntos:
		if not c.confirmar(c.trazar(Vector2(x,-195),Vector2(x,-222))):
			push_error("No se creó el acceso %d"%x)
			quit(1)
			return
	for i in 3:
		var plano := c.trazar(Vector2(puntos[i],-222),Vector2(puntos[i+1],-222),["Ruta","Calle","Tierra"][i],Vector2.INF,false,["doble","par","doble"][i])
		if not c.confirmar(plano):
			push_error(plano.error)
			quit(1)
			return
	if not c.confirmar(c.trazar(Vector2(-75,-222),Vector2(-75,-243))):
		push_error("Fondo de saco")
		quit(1)
		return
	var t := Trafico.new(m,cantidad/2,kmh)
	t.desvio = Trafico.Desvio.new(c)
	var d := t.desvio
	if tipo in ["estres","demanda"]:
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
	if tipo=="demanda":
		var inicial := demanda(t,c)
		print("URBANOS iniciales ",inicial)
		if inicial<8:
			push_error("Demanda urbana insuficiente")
			quit(1)
			return
	var a := Auditor.new(t)
	a.comprobar()
	var muestras := PackedInt64Array()
	var total := 0
	print("CARGA ",tipo," kmh ",kmh," vehículos ",cantidad," longitud ",m.longitud," accesos ",c.red.accesos.size()," cruces ",c.red.cruces.size()," carriles ",c.red.carriles.size()," giros ",c.red.conectores.size())
	var max_urbanos := 0
	for i in duracion:
		for paso in 30:
			var inicio := Time.get_ticks_usec()
			t.avanzar(1./30.)
			var coste := Time.get_ticks_usec()-inicio
			total += coste
			muestras.append(coste)
			max_urbanos = maxi(max_urbanos,d.urbanos.size())
			a.comprobar()
		a.muestra(i+1)
	muestras.sort()
	var progreso := 0
	for u in t.flota:
		progreso += int(u.recorrido-a.inicial[u.id][3]>1.)
	print("FINAL ",cantidad," pasos ",muestras.size()," ms ",total*.001/muestras.size()," p95 ",muestras[int(muestras.size()*.95)]*.001," arbitraje ms ",d.arbitraje_us*.001/muestras.size()," urbanos max ",max_urbanos," avance ",progreso," contactos ",a.contactos," saltos ",a.saltos," retornos ",d.completos)
	if progreso!=cantidad or not c.red.errores.is_empty() or d.viajes==0 or a.contactos or a.saltos or a.infracciones or a.sin_ruta or t.minima<=0.:
		push_error("Carga con incidencias")
		quit(1)
		return
	print("ESTRES_02B2_OK")
	quit()
