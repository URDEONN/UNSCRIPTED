extends SceneTree
const M = preload("res://scenes/02e_arquitectura/muestrario.gd")
const P = M.C.Persistencia
var docs := []
var fallos := 0

func _initialize() -> void:
	run.call_deferred()

func medir(lista: Array) -> Array:
	var tris := 0
	var cajas := 0
	var inicio := Time.get_ticks_usec()
	for d: Dictionary in lista:
		var mesh: ArrayMesh = M.C.Geo.construir_vivienda_combinada(d).mesh
		tris += mesh.get_faces().size()/3
		cajas += M.C.RegUrbano.extraer_cajas_colision(d).size()
	return [tris,cajas,(Time.get_ticks_usec()-inicio)/1000.0]

func run() -> void:
	P.dir_base_override = "user://02e3_test"
	var c := M.C.new()
	root.add_child(c)
	for i in 10:
		var d := M.casa(c,i,Vector3.ZERO,0.0,"bench" not in OS.get_cmdline_user_args())
		docs.append(d)
		print(d.id," ",d.plantas[0].aberturas.size()," ",d.techumbres.size()," ",medir([d]))
		if d.plantas[0].aberturas.size()<3 or d.techumbres.is_empty():
			fallos += 1
	c.free()
	if "bench" in OS.get_cmdline_user_args():
		for n: int in [1,10,50,100,250]:
			var lote := []
			for i in n:
				lote.append(docs[i%10])
			var tiempos := []
			var r: Array
			for j in 3:
				r = medir(lote)
				tiempos.append(r[2])
			tiempos.sort()
			print("BENCH ",[n,r[0],r[1],tiempos,Performance.get_monitor(Performance.MEMORY_STATIC)])
	else:
		var base := medir(docs).slice(0,2)
		for j in 10:
			if not P.guardar_viviendas_mundo(docs).ok:
				quit(1)
				return
			docs = P.cargar_viviendas_mundo().viviendas
			var r := medir(docs)
			print("CICLO ",j+1," ",r," nodos ",get_node_count()," objetos ",Performance.get_monitor(Performance.OBJECT_COUNT)," bytes ",Performance.get_monitor(Performance.MEMORY_STATIC))
			if docs.size()!=10 or r.slice(0,2)!=base:
				fallos += 1
	quit(int(fallos>0))
