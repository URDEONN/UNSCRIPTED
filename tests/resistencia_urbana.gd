extends SceneTree
## Duración en segundos reales, muestreo cada 30 s. Usa la partida normal.
const Rural = preload("res://scenes/main/rural.gd")
var juego: Rural
var inicio: int
var muestra := 0
var segundos := 600
var datos: FileAccess
var nodos := 0
var coches := 0
var memoria := 0.
var anterior := 0.
var bloqueado := 0.

func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		segundos = maxi(1,int(OS.get_cmdline_user_args()[0]))
	montar.call_deferred()

func montar() -> void:
	juego = load("res://scenes/main/Barrio.tscn").instantiate()
	root.add_child(juego)
	juego.set_process_unhandled_input(false)
	var carpeta := "res://.local/sprint_02a/diagnostics"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(carpeta))
	datos = FileAccess.open(carpeta+"/resistencia_%d.csv"%segundos,FileAccess.WRITE)
	datos.store_line("segundos,nodos,memoria_MiB,vram_MiB,viajes,completos,distancia_urbana,vehiculos,fps")
	inicio = Time.get_ticks_msec()
	coches = juego.trafico.flota.size()

func _process(dt: float) -> bool:
	if not inicio:
		return false
	var t := (Time.get_ticks_msec()-inicio)*.001
	var d := juego.trafico.desvio
	bloqueado = bloqueado+dt if anterior==d.longitud_recorrida else 0.
	anterior = d.longitud_recorrida
	if bloqueado>90 or juego.trafico.flota.size()!=coches or not is_finite(anterior):
		push_error("Tráfico sin avance o flota dañada")
		quit(1)
	if t>=muestra or t>=segundos:
		var ram := Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.
		var gpu := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.
		var fila := "%.1f,%d,%.2f,%.2f,%d,%d,%.1f,%d,%d"%[t,get_node_count(),ram,gpu,d.viajes,d.completos,anterior,coches,Engine.get_frames_per_second()]
		print(fila)
		datos.store_line(fila)
		datos.flush()
		if muestra==30:
			nodos = get_node_count()
			memoria = ram
		if nodos and (get_node_count()>nodos+5 or ram>memoria+64):
			push_error("Crecimiento sostenido que requiere revisión")
			quit(1)
		muestra += 30
	if t>=segundos:
		datos.close()
		if segundos>=120 and d.completos<1:
			push_error("Ningún regreso a la vía rural")
			quit(1)
		else:
			print("RESISTENCIA_OK")
			quit()
	return false
