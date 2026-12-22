extends SceneTree
## Prueba de gestión autocontenida. Cada sesión usa un almacén nuevo sin partidas personales.
const Rural = preload("res://scenes/main/rural.gd")
const Catalogo = preload("res://ui/catalogo_partidas.gd")
const Almacen = preload("res://core/persistence/partidas.gd")
const DIR := "res://.local/sprint_02b1/gestion/"
var j: Rural
var fallos := 0

func _initialize() -> void:
	probar.call_deferred()

func exigir(ok: bool,detalle: String) -> void:
	if not ok:
		push_error(detalle)
		fallos += 1
	else:
		print("GESTION ",detalle)

func foto(nombre: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	for _i in 5:
		await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	var ruta := DIR+nombre+"_"+str(root.size.x)+".png"
	exigir(Rect2(Vector2.ZERO,root.size).encloses(j.menu.get_global_rect()),"menú visible "+nombre+" "+str(j.menu.get_global_rect()))
	exigir(not imagen.is_empty() and imagen.save_png(ruta)==OK,ruta)

func tecla(k: Key,ctrl := false,mayus := false) -> void:
	var evento := InputEventKey.new()
	evento.keycode = k
	evento.pressed = true
	evento.ctrl_pressed = ctrl
	evento.shift_pressed = mayus
	j._unhandled_input(evento)

func _horas() -> void:
	var marcas := [1797912737340,1782892800000,1767225600000]
	var fechas := Almacen.Fechas.convertir(marcas)
	var zona := Time.get_time_zone_from_system()
	print("GESTION zona ",zona," fechas ",fechas)
	if OS.get_name()=="Windows":
		for ms: int in marcas:
			exigir(fechas[ms].length()==16,"G20 hora local histórica "+fechas[ms])
		if "Pacífico" in zona.name and "Sudamérica" in zona.name:
			exigir(fechas[marcas[0]]=="22/12/2026 01:12","G20 Santiago verano")
			exigir(fechas[marcas[1]]=="01/07/2026 04:00","G20 Santiago invierno")
			exigir(fechas[marcas[2]]=="31/12/2025 21:00","G22 cambio de año")

func _esperar_catalogo() -> void:
	for _i in 2000:
		if not j.menu.lector.is_started():
			return
		await process_frame
	exigir(false,"Tiempo agotado al cargar el listado")

func probar() -> void:
	_horas()
	j = load("res://scenes/main/rural.tscn").instantiate()
	var menu := j.menu
	var a := menu.almacen
	var ensayo := DIR+a.identificador()+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ensayo))
	a.raiz = ensayo
	menu.preferencias = ensayo+"opciones.cfg"
	j.lab.archivo = ensayo+"comparaciones.cfg"
	root.add_child(j)
	current_scene = j
	j.controlado = true
	await process_frame
	var original := j.semilla
	var id_original := menu.id
	tecla(KEY_F3)
	exigir(j.semilla==original+1 and menu.id!=id_original,"H09 F3 sin construcciones")
	menu.nuevo_mundo()
	menu.semilla.text = "0"
	menu.crear_mundo()
	exigir(menu.pagina=="nuevo" and j.semilla==original+1,"H01 rechazar semilla fuera de rango")
	menu.aleatoria()
	exigir(menu._semilla_valida(),"H02 semilla aleatoria")
	var aleatoria := menu.semilla.text.to_int()
	menu.reanudar()
	exigir(j.semilla==original+1,"H06 cancelar")
	menu.nuevo_mundo()
	menu.semilla.text = str(aleatoria)
	menu.crear_mundo()
	exigir(menu.pagina=="cambios","H05 advertencia antes de cambiar de mundo")
	menu._continuar(false)
	exigir(j.mapa.semilla==aleatoria,"H02 crear mundo aleatorio")
	menu.nuevo_mundo()
	menu.aviso.hide()
	menu.entrada.text = "Los Robles"
	menu.semilla.text = "37129"
	menu._previsualizar()
	exigir(menu.previa.visible and menu.previa.texture and j.semilla==aleatoria,"H01 previsualización aislada")
	await foto("nuevo")
	menu.crear_mundo()
	menu._continuar(false)
	var id_a := menu.id
	exigir(j.semilla==37129 and menu.nombre=="Los Robles" and menu.sucio(),"H01 mundo con nombre y semilla")
	var c := j.editor.ciudad
	exigir(c.confirmar(c.trazar(Vector2(-80,-190),Vector2(60,-190))),"H08 construcción")
	j.editor.obras.refrescar()
	var trafico := j.trafico
	tecla(KEY_F3)
	exigir(j.semilla==37129 and menu.aviso.text==j.AVISO_SEMILLA,"H08 F3 protegido")
	j.alternar_lab()
	var v := j.lab.valores()
	v.semilla += 1
	j.aplicar(v)
	exigir(j.semilla==37129 and j.trafico==trafico and menu.id==id_a and j.editor.ciudad==c,"H10 F8 conserva la ciudad")
	v.semilla = j.semilla
	v.kmh = 80.
	j.aplicar(v)
	exigir(j.trafico==trafico and is_equal_approx(trafico.limite,80./3.6),"G26 F8 conserva vehículos al cambiar velocidad")
	j.alternar_lab()
	await process_frame
	menu.nuevo_mundo()
	menu.entrada.text = "Los Robles"
	menu.semilla.text = "37129"
	menu.crear_mundo()
	exigir(menu.pagina=="cambios","G24 confirmar cambios")
	menu._continuar(true)
	var primero := a.ultimo
	var id_b := menu.id
	exigir(id_a!=id_b and j.semilla==37129 and menu.nombre=="Los Robles","H03 H04 mundos independientes")
	exigir(j.editor.ciudad.historial.is_empty() and j.editor.ciudad.objetos.is_empty(),"H12 historial independiente")
	exigir(a._leer(primero).id==id_a,"H05 guardado antes del cambio")
	await process_frame
	tecla(KEY_S,true)
	exigir(not menu.sucio() and a._leer(a.ultimo).id==id_b,"G16 guardado rápido")
	var respaldo := a.ultimo
	tecla(KEY_S,true)
	for i in 4:
		menu.cambios = true
		menu.intervalo = 5
		menu.reloj(301.)
	exigir(a.listar(false).size()==6,"G14 rotación de autoguardados")
	exigir(menu.cargar(primero) and j.editor.ciudad.objetos.size()==1 and menu.id==id_a,"H07 H11 recuperar mundo anterior")
	tecla(KEY_S,true,true)
	exigir(menu.pagina=="como","G17 guardar como")
	menu.entrada.text = "Valle de Ñuble"
	menu._crear()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
	var ultima := a.ultimo
	exigir(a._leer(ultima).nombre=="Valle de Ñuble" and menu.cargar(ultima) and menu.nombre=="Valle de Ñuble","G17 nombre personalizado")
	var antiguo := a._leer(primero)
	antiguo.fecha = 1797912737340
	exigir(a.guardar(antiguo),"G21 copia con fecha anterior")
	var dir := ProjectSettings.globalize_path(a.raiz)
	exigir(DirAccess.rename_absolute(dir+a.ultimo,dir+"zzz.uns")==OK,"G21 renombrar archivo de prueba")
	var filas := a.listar(false)
	exigir(filas.back().archivo=="zzz.uns" and a.ultima().datos.nombre=="Valle de Ñuble","G21 ordenar por fecha interna")
	exigir(Almacen.agrupar(filas).size()==3,"G19 agrupar por ID, no por nombre ni semilla")
	var b := Almacen.agrupar(filas,id_b)
	exigir(b.size()==5 and b.back().clase=="Respaldo" and b.back().archivo==respaldo,"G15 respaldo y copias accesibles")
	var suma := FileAccess.get_sha256(a.raiz+respaldo)
	exigir(a.renombrar(b.back(),"Antes de las obras"),"G18 renombrar copia")
	exigir(Almacen.agrupar(a.listar(false),id_b).back().etiqueta=="Antes de las obras" and suma==FileAccess.get_sha256(a.raiz+respaldo),"G18 contenido intacto")
	menu.aviso.hide()
	tecla(KEY_O,true)
	await _esperar_catalogo()
	exigir(menu.pagina=="carga","G19 Ctrl O")
	var catalogo := menu.lista.get_child(-1) as Catalogo
	exigir(catalogo.vista.item_count==3,"G19 tres mundos")
	if DisplayServer.get_name()!="headless":
		exigir(catalogo.foto.visible and catalogo.foto.texture.get_size()==Vector2(256,144),"G23 miniatura real")
		for tam: Vector2i in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
			root.size = tam
			await foto("partidas")
	menu.mostrar_catalogo(filas,id_a)
	catalogo = menu.lista.get_child(-1)
	catalogo.seleccionar(1)
	exigir(not catalogo.foto.visible and "Sin miniatura" in catalogo.datos.text,"G23 copia sin miniatura")
	menu.mostrar_catalogo(a.listar(),id_b)
	catalogo = menu.lista.get_child(-1)
	catalogo.seleccionar(4)
	await foto("versiones")
	catalogo.eliminar.pressed.emit()
	exigir(menu.pagina=="eliminar" and FileAccess.file_exists(a.raiz+respaldo),"G25 no retirar antes de confirmar")
	var confirmar := menu.lista.get_child(-1) as Button
	confirmar.pressed.emit()
	await _esperar_catalogo()
	exigir(Almacen.agrupar(a.listar(false),id_b).size()==4 and not FileAccess.file_exists(a.raiz+respaldo),"G25 retirar solo la copia confirmada")
	var restantes := Almacen.agrupar(a.listar(false),id_b)
	exigir(a.retirar(restantes) and Almacen.agrupar(a.listar(false),id_b).is_empty() and FileAccess.file_exists(a.raiz+primero),"G25 retirar un mundo conserva los demás")
	var f := FileAccess.open(a.raiz+"xxx.uns",FileAccess.WRITE)
	f.store_string("incompleta")
	f.close()
	exigir(a.ultima().datos.nombre=="Valle de Ñuble" and not a.listar(false).back().valido,"G29 saltar archivo dañado")
	exigir(not FileAccess.file_exists(j.lab.archivo),"G26 no crear ensayos F8")
	menu.reanudar()
	if not fallos:
		print("GESTION_02B1_OK ",ensayo)
	quit(int(fallos>0))
