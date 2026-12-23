extends SceneTree
## Ejecutar escribir y leer en dos procesos sobre una carpeta de ensayo única.
const Vigilancia = preload("res://tests/vigilancia_02b1.gd")
const Rural = preload("res://scenes/main/rural.gd")
var j: Rural
var raiz: String
var fallos := 0

func exigir(ok: bool,mensaje: String) -> bool:
	if not ok:
		fallos += 1
		push_error(mensaje)
	return ok

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3 or args[0] not in ["escribir","leer"] or args[1].length()!=32 or not args[1].is_valid_hex_number():
		quit(2)
		return
	raiz = "res://.local/sprint_02b1/pruebas/"+args[1]+"/"
	probar.call_deferred(args[0],args[2])

func firma() -> Array:
	var menu := j.menu
	var s := menu.almacen.mundo.capturar(j,menu.id,menu.nombre,menu.creado)
	s.erase("fecha")
	var c := j.editor.ciudad
	return [hash(s),hash(c.nodos),hash(c.red.carriles.keys()),hash(j.mapa.altitudes),
		hash(j.bosque.posiciones),hash(j.bosque.exclusion),hash(j.bosque.efectivas()),hash(j.mapa.via.get_baked_points()),hash(j.terreno.urbana),j.bosque.total]

func probar(fase: String,archivo: String) -> void:
	j = load("res://scenes/main/rural.tscn").instantiate()
	var menu := j.menu
	var p := menu.almacen
	p.raiz = raiz
	menu.preferencias = raiz+"opciones.cfg"
	j.lab.archivo = raiz+"lab.cfg"
	root.add_child(j)
	current_scene = j
	j.controlado = true
	await process_frame
	var referencia := raiz+"firma.bin"
	if fase=="escribir":
		if archivo=="noche":
			j.generador = j.Comarca.ACTUAL
			j.semilla = 42
			j.generar()
			j.reloj.segundos = j.reloj.SEGUNDOS_DIA*21./24.
			j.reloj.factor = 3
			j.modo_faros = 1
			j.ciclo()
			var arbol := j.bosque.posiciones[0]
			var puntos: Array = j.bosque.seleccionar(Vector2(arbol.x,arbol.z),14.)
			exigir(j.editor.ciudad.talar(puntos),"Talar antes de guardar")
			var c := j.editor.ciudad
			var inicio := j.mapa.eje(0.)
			var extremo := Vector2(inicio.x,inicio.z)
			var obra := c.trazar(extremo,extremo.move_toward(Vector2.ZERO,65.))
			exigir(c.confirmar(obra),"Acceso generado "+obra.error)
			j.editor.obras.refrescar()
			menu.nombre = "Noche en el bosque"
		elif archivo=="barrio":
			j.Barrio.expandir(j.editor.ciudad)
			j.editor.obras.refrescar()
			menu.nombre = "Prueba de sentido único"
		else:
			var origen := preload("res://core/persistence/partidas.gd").new(archivo.get_base_dir()+"/")
			var mundo := origen.cargar(archivo.get_file())
			if not exigir(not mundo.is_empty(),origen.error):
				quit(1)
				return
			menu._aplicar(mundo)
			var datos: Dictionary = mundo.datos
			exigir(j.trafico.flota.size()==datos.vehiculos.size() and j.editor.ciudad.objetos.size()==datos.objetos.size(),"Entidades")
			var copia := p.mundo.capturar(j,menu.id,menu.nombre,menu.creado)
			exigir(datos.camara==copia.camara and datos.mundo==copia.mundo and datos.id==copia.id,"Cámara e identidad")
			for i in datos.objetos.size():
				var original: Dictionary = datos.objetos[i]
				var actual: Dictionary = copia.objetos[i].duplicate()
				if datos.formato==1:
					actual.erase("vial")
				exigir(actual==original,"Construcción "+str(original.id))
			for u: Dictionary in datos.vehiculos:
				var actual: Dictionary = copia.vehiculos[u.id]
				for k: String in p.mundo.MOVIL:
					exigir(u[k]==actual[k],"Estado inicial "+str(u.id)+" "+k)
				if u.has("urbano"):
					exigir(actual.urbano.ids==u.urbano.ids and actual.urbano.distancia==u.urbano.distancia,"Ruta y posición "+str(u.id))
		var antes := j.trafico.desvio.completos
		j.simular(120.)
		exigir(j.trafico.desvio.completos>antes,"Progreso antes de guardar")
		if not exigir(menu.guardar(),"Guardar copia "+p.error):
			quit(1)
			return
		var f := FileAccess.open(referencia,FileAccess.WRITE)
		f.store_var([p.ultimo,firma(),OS.get_process_id()])
		f.close()
		print("GUARDAR ",p.escritura_ms," ms ",p.tamano," bytes")
	else:
		var f := FileAccess.open(referencia,FileAccess.READ)
		if not f:
			quit(2)
			return
		var anterior: Array = f.get_var()
		f.close()
		if not exigir(menu.cargar(anterior[0]),"Cargar copia "+p.error):
			quit(1)
			return
		if archivo=="noche":
			exigir(j.reloj.factor==3 and j.faros and j.modo_faros==1 and is_equal_approx(j.reloj.hora(),23.),"Estado nocturno")
			exigir(j.generador==j.Comarca.ACTUAL and j.semilla==42 and not j.editor.ciudad.talados.is_empty(),"Generador y tala")
		exigir(anterior[1]==firma(),"Mundo idéntico entre procesos "+str(anterior[1])+" / "+str(firma()))
		print("LEER ",p.carga_ms," ms procesos ",anterior[2]," ",OS.get_process_id())
		var auditor := Vigilancia.new(j.trafico)
		for i in 120:
			auditor.segundo()
		exigir(auditor.resultado(),"Progreso tras recarga")
	if not fallos:
		print("CONTINUIDAD_02B1_OK ",fase)
	quit(int(fallos>0))
