extends SceneTree
## Carga agregada de comarcas independientes. No superponer flotas en la carretera rural.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")

func _initialize() -> void:
	var mapa := Ciudad.Mapa.new(37127)
	for cantidad: int in [56,100,250,500,1000]:
		if not medir(mapa,cantidad):
			quit(1)
			return
	print("ESTRES_OK")
	quit()

func medir(mapa: RefCounted,cantidad: int) -> bool:
	var ciudades := ceili(cantidad/56.)
	var flotas: Array[Transito] = []
	var restante := cantidad/2
	var t0 := Time.get_ticks_usec()
	for i in ciudades:
		var c := Ciudad.new(mapa)
		Barrio.integrar(c)
		var n := ceili(float(restante)/(ciudades-i))
		var t := Transito.new(mapa,n)
		restante -= n
		t.desvio = Transito.Desvio.new(c)
		flotas.append(t)
	var ms := (Time.get_ticks_usec()-t0)*.001
	for t in flotas:
		t.avanzar(10.)
	var antes := OS.get_static_memory_usage()
	var tiempos: Array[float] = []
	for i in 300:
		var inicio := Time.get_ticks_usec()
		for t in flotas:
			t.avanzar(Transito.PASO)
		tiempos.append((Time.get_ticks_usec()-inicio)*.001)
	var total := 0
	var urbanos := 0
	var viajes := 0
	for t in flotas:
		total += t.flota.size()
		urbanos += t.desvio.urbanos.size()
		viajes += t.desvio.viajes
		if t.minima<=0 or t.desvio.sin_ruta>0:
			return false
	tiempos.sort()
	print("ESTRES ",total," comarcas ",ciudades," urbanos ",urbanos," viajes ",viajes," media_ms ",tiempos.reduce(func(a,b): return a+b)/300.," p95 ",tiempos[284]," max ",tiempos[-1]," generar_ms ",ms," MiB ",OS.get_static_memory_usage()/1048576.," delta_MiB ",(OS.get_static_memory_usage()-antes)/1048576.)
	return total==cantidad and viajes>0
