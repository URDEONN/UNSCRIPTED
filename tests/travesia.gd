extends SceneTree
## Fase A: generador 3, carretera abierta de extremo a extremo con
## reciclaje lineal del tráfico. Headless valida lógica; con gráficos
## además guarda capturas en .local/travesia/.

const Comarca = preload("res://world/generation/comarca.gd")
const Datos = preload("res://simulation/vehicles/transito.gd")
const Terreno = preload("res://world/terrain/superficie.gd")
const Flota = preload("res://rendering/circulacion.gd")
const Rural = preload("res://scenes/main/rural.gd")
const SEMILLAS := [37127,90210,555]
const CARPETA := "res://.local/travesia/"
var fallos := 0


func comprobar(ok: bool,prueba: String) -> void:
	if ok:
		print("OK ",prueba)
	else:
		fallos += 1
		push_error(prueba)


func _initialize() -> void:
	_ejecutar.call_deferred()


func geometrias() -> void:
	for semilla in SEMILLAS:
		var m := Comarca.new(semilla,Comarca.TRAVESIA)
		var igual := Comarca.new(semilla,Comarca.TRAVESIA)
		comprobar(m.lineal and m.generador==Comarca.TRAVESIA,"generador 3 lineal "+str(semilla))
		comprobar(igual.altitudes==m.altitudes and is_equal_approx(igual.longitud,m.longitud) and igual.entrada==m.entrada,"determinismo "+str(semilla))
		var a := m.eje(0.)
		var b := m.eje(m.longitud)
		comprobar(m.longitud>650. and maxf(absf(a.x),absf(a.z))>256. and maxf(absf(b.x),absf(b.z))>256.,"extremos fuera del mapa "+str(semilla))
		comprobar(signf(a.x)==-signf(b.x) and signf(a.z)==-signf(b.z),"esquinas opuestas "+str(semilla))
		comprobar(m.entrada>20. and m.salida<m.longitud-20. and m.entrada<m.salida,"tramo visible "+str(semilla))
		var medio := m.eje((m.entrada+m.salida)*.5)
		comprobar(maxf(absf(medio.x),absf(medio.z))<256. and m.distancia(medio.x,medio.z)<4.,"eje central aplanado "+str(semilla))
		var otro := Comarca.new(semilla+1,Comarca.TRAVESIA)
		comprobar(otro.altitudes!=m.altitudes,"la semilla cambia el trazado "+str(semilla))
		# Los generadores 1 y 2 no se ven afectados.
		comprobar(not Comarca.new(semilla,Comarca.ACTUAL).lineal and not Comarca.new(semilla,Comarca.HISTORICO).lineal,"circuitos intactos "+str(semilla))


# Devuelve métricas de una corrida lineal: reciclajes por sentido,
# separación mínima, vehículos que progresaron y tiempo de CPU.
func corrida(m: Comarca,densidad: float,segundos: float,etiqueta: String,exigir_reciclaje := true) -> Dictionary:
	var t := Datos.new(m,28,64.,Datos.CANTIDAD_TIPOS,densidad)
	var pedido := 2*clampi(roundi(m.longitud/1000.*densidad),1,512)
	comprobar(t.flota.size()<=pedido and t.flota.size()%2==0 and t.flota.size()>0,etiqueta+" flota "+str(t.flota.size())+" pedida "+str(pedido))
	var lideres := true
	for signo: int in [1,-1]:
		var carril: Array = t.flota.filter(func(v: Datos.Vehiculo) -> bool: return v.sentido==signo)
		if carril.is_empty():
			lideres = false
			continue
		carril.sort_custom(func(a: Datos.Vehiculo,b: Datos.Vehiculo) -> bool: return a.s*signo<b.s*signo)
		for i in carril.size()-1:
			if carril[i].lider!=carril[i+1].id:
				lideres = false
		if carril[carril.size()-1].lider!=-1:
			lideres = false
	comprobar(lideres,etiqueta+" cadena de líderes lineal")
	var prev := {}
	for v in t.flota:
		prev[v.id] = v.s
	var reciclajes := [0,0]
	var min_sep := INF
	var finitos := true
	var malas := 0
	var muestras := 0
	var pasos := int(segundos/Datos.PASO)
	var inicio := Time.get_ticks_msec()
	for i in pasos:
		t.avanzar(Datos.PASO)
		if i%30==0:
			muestras += 1
			for v in t.flota:
				if not t.pose(v).is_finite():
					finitos = false
					malas += 1
				if v.lider>=0:
					min_sep = minf(min_sep,v.separacion)
					if v.separacion<.4:
						malas += 1
				var salto: float = absf(v.s-prev[v.id])
				if salto>m.longitud*.5:
					reciclajes[0 if v.sentido==1 else 1]+=1
				prev[v.id] = v.s
	var ms := Time.get_ticks_msec()-inicio
	var rango := true
	var moviles := 0
	var parada := 0
	for v in t.flota:
		if v.s<-.01 or v.s>m.longitud+.01:
			rango = false
		if v.recorrido>1.:
			moviles += 1
		if v.velocidad<.05:
			parada += 1
	print("TRAVESIA %s mapa=%.0fm flota=%d reciclajes=%s min_sep=%.2f moviles=%d/%d parada=%d malas=%d/%d cpu=%.0fms"%[
		etiqueta,m.longitud,t.flota.size(),str(reciclajes),min_sep,moviles,t.flota.size(),parada,malas,muestras*t.flota.size(),ms])
	comprobar(finitos and rango,etiqueta+" poses finitas y abscisas en rango")
	comprobar(malas*50<=muestras*t.flota.size(),etiqueta+" separación estable (malas "+str(malas)+")")
	if exigir_reciclaje:
		comprobar(reciclajes[0]>0 and reciclajes[1]>0,etiqueta+" entrada y salida en ambos extremos")
	comprobar(moviles>t.flota.size()*.8,etiqueta+" la mayoría avanza")
	return {trafico=t,ms=ms}


func trafico() -> void:
	var m := Comarca.new(SEMILLAS[0],Comarca.TRAVESIA)
	# 56, 128 y 256 vehículos según la especificación. La demanda de 256
	# puede exceder la capacidad física del trazado y se recorta.
	for i in 3:
		var total: int = [56,128,256][i]
		var densidad := float(total)*500./m.longitud
		corrida(m,densidad,150.,"total_%d"%total,total<256)
	# Determinismo: dos corridas idénticas deben coincidir.
	var a := Datos.new(m,28,64.,Datos.CANTIDAD_TIPOS,30.)
	var b := Datos.new(m,28,64.,Datos.CANTIDAD_TIPOS,30.)
	for i in 1200:
		a.avanzar(Datos.PASO)
		b.avanzar(Datos.PASO)
	var igual := true
	for i in a.flota.size():
		var x := a.flota[i]
		var y := b.flota[i]
		if not is_equal_approx(x.s,y.s) or x.tipo!=y.tipo or x.variante!=y.variante or x.velocidad!=y.velocidad:
			igual = false
			break
	comprobar(igual,"determinismo de la flota lineal")
	# Con cantidad fija (densidad -1) también funciona: 56 vehículos.
	var fijo := Datos.new(m,28,64.)
	for i in 900:
		fijo.avanzar(Datos.PASO)
	comprobar(fijo.flota.size()==56 and fijo.minima>1.4,"cantidad fija 56 vehículos")


func persistencia() -> void:
	var j: Rural = load("res://scenes/main/rural.tscn").instantiate()
	j.generador = Comarca.TRAVESIA
	j.densidad_transito = 24.
	j.menu.almacen.raiz = CARPETA+"partidas/"
	j.menu.preferencias = CARPETA+"partidas/opciones.cfg"
	j.lab.archivo = CARPETA+"partidas/comparaciones.cfg"
	root.add_child(j)
	current_scene = j
	await process_frame
	comprobar(j.mapa.lineal and j.mapa.generador==Comarca.TRAVESIA,"escena generador 3")
	j.simular(30.)
	j.pausado = true
	var antes: Array = []
	for v in j.trafico.flota:
		antes.append([v.id,v.s,v.velocidad,v.tipo,v.variante,v.sentido,v.recorrido])
	comprobar(j.menu.guardar("Travesía"),"guardar travesía "+j.menu.almacen.error)
	var ruta := j.menu.almacen.ultimo
	j.trafico.avanzar(8.)
	comprobar(j.menu.cargar(ruta),"cargar travesía "+j.menu.almacen.error)
	var despues: Array = []
	for v in j.trafico.flota:
		despues.append([v.id,v.s,v.velocidad,v.tipo,v.variante,v.sentido,v.recorrido])
	comprobar(antes==despues,"flota idéntica tras recargar")
	comprobar(j.mapa.lineal and j.mapa.generador==Comarca.TRAVESIA,"generador persistido")
	comprobar(j.trafico.desvio.urbanos.is_empty(),"sin viajes urbanos en travesía")
	comprobar(j.trafico.flota.size()==antes.size(),"misma cantidad de vehículos")
	j.queue_free()
	await process_frame


func capturas() -> void:
	if DisplayServer.get_name()=="headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	root.size = Vector2i(1280,720)
	for semilla in SEMILLAS:
		var m := Comarca.new(semilla,Comarca.TRAVESIA)
		var t := Datos.new(m,28,64.,Datos.CANTIDAD_TIPOS,30.)
		for i in 1200:
			t.avanzar(Datos.PASO)
		var escena := Node3D.new()
		root.add_child(escena)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color("9db3c8")
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color("dfe6ee")
		env.environment.ambient_light_energy = .62
		escena.add_child(env)
		var sol := DirectionalLight3D.new()
		sol.rotation_degrees = Vector3(-52,-38,0)
		sol.light_energy = 1.1
		sol.shadow_enabled = true
		escena.add_child(sol)
		var terreno := Terreno.new()
		escena.add_child(terreno)
		terreno.construir(m)
		var flota := Flota.new()
		escena.add_child(flota)
		flota.montar(t)
		var medio := m.eje((m.entrada+m.salida)*.5)
		var centro := m.lugar(medio.x,medio.z)
		var cam := Camera3D.new()
		cam.fov = 55.
		cam.far = 900.
		escena.add_child(cam)
		cam.current = true
		# Vista aérea a 50°, equivalente a la cámara de juego.
		cam.position = centro+Vector3(0,120,86)
		cam.look_at(centro-Vector3(0,2,0))
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		comprobar(img.save_png(CARPETA+"travesia_%d_aerea.png"%semilla)==OK,"captura aérea "+str(semilla))
		# Vista lateral baja a lo largo de la vía.
		var dir := (m.eje(m.entrada+30.)-m.eje(m.entrada)).normalized()
		var lado := dir.cross(Vector3.UP).normalized()
		var cerca := m.lugar(m.eje(m.entrada+30.).x,m.eje(m.entrada+30.).z)
		cam.position = cerca+lado*26.+Vector3(0,9,0)-dir*14.
		cam.look_at(cerca+Vector3(0,1.2,0))
		await process_frame
		await RenderingServer.frame_post_draw
		img = root.get_texture().get_image()
		comprobar(img.save_png(CARPETA+"travesia_%d_lateral.png"%semilla)==OK,"captura lateral "+str(semilla))
		escena.queue_free()
		await process_frame


func _ejecutar() -> void:
	geometrias()
	trafico()
	await persistencia()
	await capturas()
	if fallos==0:
		print("TRAVESIA_OK")
	quit(fallos)
