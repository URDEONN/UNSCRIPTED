extends SceneTree
const Rural = preload("res://scenes/main/rural.gd")
var j: Rural
var fallos := 0
var raiz: String

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args==PackedStringArray(["ruta"]):
		print("RUTA ",ProjectSettings.globalize_path("user://saves/"))
		quit()
		return
	if args.size()!=2 or args[1].length()!=32 or not args[1].is_valid_hex_number():
		quit(2)
		return
	raiz = "res://.local/pruebas_02b/"+args[1]+"/"
	probar.call_deferred(args[0])

func exigir(ok: bool,etiqueta: String) -> void:
	if not ok:
		push_error(etiqueta)
		fallos += 1

func firma() -> Array:
	var c := j.editor.ciudad
	var instantanea := j.menu.almacen.mundo.capturar(j,j.menu.id,j.menu.nombre,j.menu.creado)
	instantanea.erase("fecha")
	# La flota crea y retiene mallas LOD y proyectores al renderizar.
	# La prueba compara las entidades base aunque difiera el historial de la vista.
	var nodos := j.mundo.find_children("*","",true,false).size()
	nodos -= j.flota.find_children("*","",true,false).size()
	nodos += j.flota.find_children("*","MeshInstance3D",false,false).size()
	return [hash(instantanea),hash(c.nodos),hash(c.red.carriles.keys()),hash(c.red.conectores.keys()),
		hash(j.mapa.altitudes),hash(j.bosque.posiciones),j.bosque.total,hash(j.bosque.exclusion),hash(j.terreno.urbana),
		j.trafico.desvio.urbanos.size(),nodos]

func probar(fase: String) -> void:
	j = load("res://scenes/main/rural.tscn").instantiate()
	j.menu.almacen.raiz = raiz
	j.menu.preferencias = raiz+"opciones.cfg"
	j.lab.archivo = raiz+"comparaciones.cfg"
	root.add_child(j)
	current_scene = j
	j.controlado = true
	j.pausado = true
	await process_frame
	var menu := j.menu
	var almacen := menu.almacen
	if fase=="escribir":
		exigir(menu.guardar("Valle vacío"),"mundo vacío "+almacen.error)
		exigir(menu.cargar(almacen.ultimo),"recuperar vacío "+almacen.error)
		perfil_vertical()
		j.Barrio.integrar(j.editor.ciudad)
		j.editor.obras.refrescar()
		var c := j.editor.ciudad
		for paso in 120:
			j.trafico.avanzar(1.)
			if j.trafico.desvio.urbanos.size()>=5:
				break
		j.flota.actualizar(j.trafico)
		j.camara.foco = Vector3(10,1,32)
		j.camara.giro = 27.
		j.camara.seguimiento = 2
		j.camara.actualizar()
		exigir(menu.sucio(),"cambios")
		menu.solicitar("salir")
		exigir(menu.visible and menu.pagina=="cambios","aviso")
		menu.reanudar()
		exigir(menu.guardar("Ñuble · Río de los árboles"),"guardar barrio "+almacen.error)
		exigir(not menu.sucio() and almacen.listar().size()==2,"dos mundos")
		var tipos := {}
		for o: Dictionary in c.objetos.values():
			if o.clase=="obra":
				tipos[o.tipo] = true
		exigir(tipos.size()==7,"modelos públicos y privados "+str(tipos))
		exigir(j.trafico.desvio.urbanos.size()>=5,"flota mixta")
		var f := FileAccess.open(raiz+"firma.bin",FileAccess.WRITE)
		f.store_var([almacen.ultimo,firma()])
		f.close()
		print("MUNDO proceso ",OS.get_process_id()," objetos ",c.objetos.size()," urbanos ",j.trafico.desvio.urbanos.size()," bytes ",almacen.tamano," escritura_ms ",almacen.escritura_ms)
	else:
		var f := FileAccess.open(raiz+"firma.bin",FileAccess.READ)
		if not f:
			quit(2)
			return
		var anterior: Array = f.get_var()
		f.close()
		var inicio := Time.get_ticks_usec()
		if not menu.cargar(anterior[0]):
			push_error(almacen.error)
			quit(1)
			return
		print("MUNDO proceso ",OS.get_process_id()," logica_ms ",almacen.carga_ms," total_ms ",(Time.get_ticks_usec()-inicio)*.001)
		var actual := firma()
		exigir(anterior[1]==actual,"entidades, red, alturas, vegetación, flota y cámara %s / %s"%[anterior[1],actual])
		var c := j.editor.ciudad
		exigir(c.historial.is_empty() and c.futuros.is_empty(),"historial reiniciado")
		var parcial := false
		for o: Dictionary in c.objetos.values():
			if o.clase=="obra" and o.etapa==3:
				var tiempo: float = o.tiempo
				c.avanzar(.5)
				parcial = o.tiempo>tiempo
				break
		exigir(parcial,"obra al 55 % en marcha")
		for i in 2:
			exigir(menu.cargar(anterior[0]) and firma()==actual,"recarga sin duplicar")
		await recuperacion(anterior[0])
	if not fallos:
		print("MUNDO_OK ",fase)
	quit(int(fallos>0))

func recuperacion(original: String) -> void:
	var menu := j.menu
	var a := menu.almacen
	var c := j.editor.ciudad
	var inicial := firma()
	var h := j.mapa.altitudes.duplicate()
	var arboles := j.bosque.total
	var via := c.trazar(Vector2(-70,-190),Vector2(63,-190))
	exigir(c.confirmar(via),"vía de prueba")
	j.editor.obras.refrescar()
	exigir(h!=j.mapa.altitudes and arboles>j.bosque.total,"exclusión")
	exigir(menu.guardar(),"segundo manual")
	var segunda := a.ultimo
	exigir(menu.cargar(segunda),"cargar vía aislada "+a.error)
	j.editor.ciudad.demoler(via.id)
	j.editor.obras.refrescar()
	exigir(h==j.mapa.altitudes and arboles==j.bosque.total,"restauración tras cargar")
	for i in 5:
		menu.cambios = true
		menu.intervalo = 5
		menu.reloj(301)
	exigir(a.listar().size()==6,"rotación 3 autos y 2 manuales más mundo inicial")
	exigir(menu.cargar() and not j.editor.ciudad.vias.has(via.id),"continuar sin vía demolida")
	var intacta := firma()
	var f := FileAccess.open(raiz+segunda,FileAccess.WRITE)
	f.store_string("incompleta")
	f.close()
	exigir(not menu.cargar(segunda) and firma()==intacta,"carga truncada conserva mundo")
	var s := a._leer(original)
	var bytes := FileAccess.get_file_as_bytes(raiz+original)
	bytes[80] = bytes[80]^1
	f = FileAccess.open(raiz+"corrupto.uns",FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	exigir(not menu.cargar("corrupto.uns") and firma()==intacta,"integridad de bytes alterados")
	exigir(not menu.cargar("../fuera.uns") and firma()==intacta,"rechazo de ruta")
	s.formato = 99
	exigir(not a.guardar(s) and firma()==intacta,"versión incompatible")
	s.formato = a.mundo.VERSION
	var camara: Vector3 = s.camara.foco
	s.camara.foco = Vector3.INF
	exigir(not a.mundo.cabecera(s),"rechazar foco no finito")
	s.camara.foco = camara
	var viaje: Dictionary = {}
	for u: Dictionary in s.vehiculos:
		if u.has("urbano"):
			viaje = u.urbano
			break
	if not viaje.is_empty():
		var carril: String = viaje.ids[1]
		viaje.ids[1] = "inexistente"
		exigir(a.mundo.preparar(s).is_empty(),"rechazar carril ausente")
		viaje.ids[1] = carril
	s.objetos.append(s.objetos[0])
	exigir(a.mundo.preparar(s).is_empty(),"identificador duplicado")
	exigir(menu.cargar(original) and firma()==inicial,"recuperar copia manual")
	for fila: Dictionary in a.listar():
		if fila.valido and fila.id!=menu.id:
			exigir(menu.cargar(fila.archivo) and j.editor.ciudad.objetos.is_empty(),"independencia")
			break
	probar_isla()
	await process_frame

func probar_isla() -> void:
	var c := j.editor.ciudad
	var t := j.trafico
	var d := t.desvio
	for i in 3:
		var a := Vector2(0,3+30*i)
		exigir(c.confirmar(c.trazar(a,a+Vector2(0,30))),"calle de aislamiento")
	var origen := c.red.rural(Vector2i(0,3),true,1)
	var opciones := c.red.caminos(origen,t.flota[0].tipo,1)
	var viaje := d.nuevo(0,opciones[0])
	d.urbanos[0] = viaje
	viaje.distancia = 66.
	viaje.actualizar()
	var pos := viaje.punto
	c.demoler(1)
	exigir(d.urbanos[0].detenido and d.urbanos[0].punto==pos,"aislamiento sin salto")
	exigir(j.menu.guardar("Camino cortado"),"guardar coche aislado")
	exigir(j.menu.cargar(j.menu.almacen.ultimo),"cargar coche aislado "+j.menu.almacen.error)
	c = j.editor.ciudad
	d = j.trafico.desvio
	exigir(d.urbanos[0].detenido and d.urbanos[0].punto==pos,"posición en espera")
	exigir(c.confirmar(c.trazar(Vector2(0,3),Vector2(0,33))),"reconexión")
	exigir(not d.urbanos[0].detenido and d.urbanos[0].punto.distance_to(pos)<.1,"recuperación tras reconstruir")
	j.trafico.avanzar(.5)
	exigir(d.urbanos[0].punto.distance_to(pos)>.01,"reanudación de la marcha")

func perfil_vertical() -> void:
	var c := j.editor.ciudad
	var h := j.mapa.altitudes.duplicate()
	var total := j.bosque.total
	var origen := Vector2(177,111)
	var destino := origen+Vector2(40.3,0)
	var perfil := []
	for i in 4:
		var alturas := PackedFloat32Array()
		var maximo := 0.
		var variacion := 0.
		for k in 41:
			alturas.append(c.altura(origen+Vector2(k,0)))
			if k:
				maximo = maxf(maximo,absf(alturas[k]-alturas[k-1]))
			if k>=2:
				var cambio := absf(alturas[k]-2*alturas[k-1]+alturas[k-2])
				variacion = maxf(variacion,cambio)
		perfil.append([maximo,variacion])
		if i%2==0:
			exigir(c.confirmar(c.trazar(origen,destino)),"perfil en pendiente")
		else:
			c.demoler(c.siguiente-1)
		j.editor.obras.refrescar()
		if i%2:
			exigir(h==j.mapa.altitudes and total==j.bosque.total,"demolición repetida")
	print("PENDIENTE max1 y variación por metro ",perfil)
	exigir(perfil[0]==perfil[2] and perfil[1]==perfil[3],"repetibilidad del perfil")
	exigir(j.menu.cargar(j.menu.almacen.ultimo),"reinicio desde mundo sin modificaciones")
