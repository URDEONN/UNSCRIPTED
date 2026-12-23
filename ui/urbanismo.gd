extends PanelContainer

const Estilo = preload("res://ui/estilo_comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Obras = preload("res://world/urbanismo/obras.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Geo = preload("res://rendering/geometria.gd")
const MODOS := ["Elegir","Vías","Parcelas","Viviendas","Comercio","Servicios","Demoler","Tala"]
const TALA := 7
var radio_tala := 0.
var elegidos := []
var confirmar_tala: Button
var juego: Node
var ciudad: Ciudad
var obras: Obras
var fabrica := Arq.new()
var grupo := Node3D.new()
var marcas := MeshInstance3D.new()
var fantasma := MeshInstance3D.new()
var camino_mat := StandardMaterial3D.new()
var tinta := StandardMaterial3D.new()
var estado := Label.new()
var detalle := Label.new()
var panel := HFlowContainer.new()
var barra := HBoxContainer.new()
var modo := 0
var tipo := "Calle"
var curva := false
var unica := false
var estrecha := false
var inversa := false
var conversion := false
var aplicar_perfil: Button
var resumen_perfil := ""
var revision_ocupacion := 0
var giro := 0.
var ajuste := true
var reticula := false
var inicio := Vector2.INF
var control := Vector2.INF
var propuesta := {}
var seleccion := -1
var modelos := {}
var solares := {}
var cursor := Vector2.INF
var revision_previa := -1
var ultimo_ajuste := Vector2.INF
var previa_shift := false
var ancho := 20.
var automatico := false
var guias := MeshInstance3D.new()
var miniaturas := {}
var prolongacion := Vector2.INF
var candidato := -1
var cierre: Button
var resultado := ""
var mostrar_hasta := 0
const ICONOS := [
	[3,2,14,9,9,10,13,15,10,16,7,11,3,15,3,2],
	[2,16,6,2,12,2,16,16,-1,-1,9,4,9,7,-1,-1,9,11,9,15],
	[2,6,10,2,16,6,8,10,2,6,2,12,8,16,16,12,16,6,-1,-1,8,10,8,16],
	[1,9,9,2,17,9,15,9,15,16,11,16,11,11,7,11,7,16,3,16,3,9,1,9],
	[3,9,3,16,15,16,15,9,-1,-1,1,8,4,3,14,3,17,8,1,8,-1,-1,8,9,8,16],
	[1,7,9,2,17,7,1,7,-1,-1,4,8,4,14,-1,-1,9,8,9,14,-1,-1,14,8,14,14,-1,-1,1,16,17,16],
	[2,5,16,5,-1,-1,6,3,12,3,-1,-1,4,6,5,16,14,16,14,6,-1,-1,9,8,9,13],
	[9,1,3,9,6,9,2,13,8,13,8,17,10,17,10,13,16,13,12,9,15,9,9,1,-1,-1,3,17,15,5]
]

func icono(indice: int) -> ImageTexture:
	var im := Image.create(19,19,false,Image.FORMAT_RGBA8)
	var puntos: Array = ICONOS[indice]
	for i in range(2,puntos.size(),2):
		var a := Vector2(puntos[i-2],puntos[i-1])
		var b := Vector2(puntos[i],puntos[i+1])
		if a.x>=0 and b.x>=0:
			for j in 41:
				im.set_pixelv(Vector2i(a.lerp(b,j/40.).round()),Color.WHITE)
	return ImageTexture.create_from_image(im)

func montar(rural: Node) -> void:
	juego = rural
	juego.interfaz.add_child(self)
	juego.mundo.add_child(grupo)
	grupo.add_child(marcas)
	grupo.add_child(guias)
	guias.material_override = tinta.duplicate()
	guias.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guias.material_override.vertex_color_use_as_albedo = true
	guias.material_override.no_depth_test = true
	guias.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	guias.hide()
	grupo.add_child(fantasma)
	tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
	tinta.no_depth_test = true
	tinta.render_priority = 2
	marcas.material_override = tinta
	fantasma.material_override = fabrica.material
	theme = Estilo.tema(true)
	add_theme_stylebox_override("panel",Estilo.panel(11,9))
	for etiqueta: Label in [estado,detalle]:
		etiqueta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		etiqueta.add_theme_font_size_override("font_size",14)
		etiqueta.mouse_filter = Control.MOUSE_FILTER_STOP
		etiqueta.mouse_entered.connect(func() -> void: etiqueta.tooltip_text = etiqueta.text)
	estado.add_theme_color_override("font_color",Estilo.SALVIA)
	detalle.add_theme_color_override("font_color",Estilo.NIEBLA)
	panel.add_theme_constant_override("h_separation",5)
	panel.add_theme_constant_override("v_separation",5)
	barra.add_theme_constant_override("separation",4)
	var columna := VBoxContainer.new()
	add_child(columna)
	for nodo: Control in [estado,detalle,panel,barra]:
		columna.add_child(nodo)
	columna.add_theme_constant_override("separation",5)
	for i in MODOS.size():
		var b := boton(barra,MODOS[i],elegir.bind(i))
		b.icon = icono(i)
		b.tooltip_text = ("%s · %d"%[MODOS[i],i+1]) if i<6 else ("Retirar obra o vía" if i==6 else "Talar árboles individuales o por área · confirmar antes de cortar")
	for item: Array in [
		["deshacer","Deshacer · Ctrl + Z",historia.bind(false)],
		["rehacer","Rehacer · Ctrl + Y",historia.bind(true)],
		["ajuste","Ajuste magnético · G",alternar],
		["cerrar","Cerrar construcción · B",abrir]]:
		var accion := boton(barra,"",item[2])
		accion.icon = Estilo.icono(item[0])
		accion.tooltip_text = item[1]
		accion.accessibility_name = item[1]
	barra.get_child(MODOS.size()+2).toggle_mode = true
	barra.get_child(MODOS.size()+2).set_pressed_no_signal(ajuste)
	get_viewport().size_changed.connect(adaptar)
	adaptar()
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	resized.connect(centrar)
	get_viewport().size_changed.connect(centrar)
	reiniciar()
	hide()

func adaptar() -> void:
	var w := get_viewport_rect().size.x
	custom_minimum_size.x = minf(1120.,w-28.)
	for i in MODOS.size():
		var b := barra.get_child(i) as Button
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.accessibility_name = MODOS[i]
		b.text = MODOS[i] if w>=1040. or i==modo else ""
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if b.text else HORIZONTAL_ALIGNMENT_CENTER
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for b: Button in panel.get_children():
		_adaptar_muestra(b,w)
	reset_size.call_deferred()

func _adaptar_muestra(b: Button,w: float) -> void:
	if not b.icon is ViewportTexture:
		return
	b.add_theme_constant_override("icon_max_width",52 if w<1040. else 96)
	b.add_theme_font_size_override("font_size",13 if w<1040. else 14)

func centrar() -> void:
	position = Vector2((get_viewport_rect().size.x-size.x)*.5,get_viewport_rect().size.y-size.y-10)

func reiniciar(preparada: Ciudad = null) -> void:
	for nodo: Node in modelos.values():
		nodo.free()
	modelos.clear()
	solares.clear()
	guias.hide()
	ciudad = preparada if preparada else Ciudad.new(juego.mapa)
	if not preparada:
		juego.trafico.desvio = preload("res://simulation/urbanismo/desvio.gd").new(ciudad)
	obras = Obras.new(ciudad,juego.terreno,juego.bosque)
	juego.bosque.talados = ciudad.talados
	ciudad.tala_modificada.connect(juego.bosque.actualizar_tala)
	ciudad.cambio.connect(cambio)
	ciudad.etapa.connect(mostrar)
	ciudad.acceso_modificado.connect(_actualizar_acceso)
	seleccion = -1
	limpiar()
	if is_inside_tree() and visible:
		elegir(0)

func reconstruir() -> void:
	for o: Dictionary in ciudad.objetos.values():
		obras.aplicar(o,true)
	obras.refrescar()
	for o: Dictionary in ciudad.objetos.values():
		if o.clase!="via":
			cambio(o,true)

func boton(fila: Container,texto: String,accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 36
	# Las miniaturas ya tienen color propio. Sólo teñir los pictogramas.
	if fila==panel:
		b.add_theme_color_override("icon_pressed_color",Color.WHITE)
		b.add_theme_color_override("icon_hover_pressed_color",Color.WHITE)
	if texto in ["Aplicar","Confirmar tala"]:
		Estilo.principal(b)
	if texto.begins_with("Demoler"):
		b.add_theme_color_override("font_color",Color("efb898"))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",14)
	b.pressed.connect(accion)
	fila.add_child(b)
	return b

func muestra_vial(nombre: String,arqueada: bool,modelo_vial := "doble",invertida := false) -> ImageTexture:
	var clave := nombre+str(arqueada)+modelo_vial+str(invertida)
	if miniaturas.has(clave):
		return miniaturas[clave]
	var datos := Ciudad.perfil_vial(nombre,modelo_vial,invertida)
	var im := Image.create(64,38,false,Image.FORMAT_RGB8)
	var eje := Curve2D.new()
	eje.add_point(Vector2(-3,30),Vector2.ZERO,Vector2(45,0) if arqueada else Vector2.ZERO)
	eje.add_point(Vector2(68,7),Vector2(-21,2) if arqueada else Vector2.ZERO)
	var central: float = datos.calzada*.5
	var dirigida := modelo_vial in ["unica","par"]
	for y in 38:
		for x in 64:
			var p := Vector2(x,y)
			var s := eje.get_closest_offset(p)
			var d := p.distance_to(eje.sample_baked(s))*.39
			var color := Color("61683d")
			if d<datos.ancho*.5:
				color = Color("555353")
				if nombre=="Tierra":
					var rodadura: float = absf(absf(d-absf(datos.laterales[0]))-.8)
					color = Color("977447") if rodadura<.44 else Color("bb996a")
				elif d>central:
					color = Color("c1bbae") if datos.vereda>0 else Color("807363")
				elif datos.berma>0 and d>central-.45:
					color = Color("d4d1bf")
				elif datos.carriles==2 and (nombre=="Ruta" or dirigida) and d<.25 and fmod(s,11.)<6.:
					color = Color("ddd6b8")
				if dirigida:
					var u := (s-eje.get_baked_length()*.5)*(-1. if invertida else 1.)
					var v: float = absf(d-absf(datos.laterales[0]))
					if (u>0 and u<6 and v<(6.-u)*.21) or (u>=-6 and u<=0 and v<.45):
						color = Color("afffea")
			im.set_pixel(x,y,color.lightened((hash(Vector2i(x,y))%9)*.009))
	miniaturas[clave] = ImageTexture.create_from_image(im)
	return miniaturas[clave]

func miniatura(b: Button,codigo: String) -> void:
	var vista := SubViewport.new()
	vista.size = Vector2i(96,64)
	vista.transparent_bg = true
	vista.own_world_3d = true
	vista.render_target_update_mode = SubViewport.UPDATE_ONCE
	b.add_child(vista)
	vista.add_child(fabrica.instancia({p=Vector2.ZERO,cota=0,giro=0,id=1,tipo=codigo,etapa=5,tam=ciudad.MODELOS[codigo][1]}))
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-54,28,0)
	luz.light_energy = 2
	vista.add_child(luz)
	var cielo := WorldEnvironment.new()
	cielo.environment = Environment.new()
	cielo.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cielo.environment.ambient_light_color = Color("d7d8d4")
	cielo.environment.ambient_light_energy = .68
	vista.add_child(cielo)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 19
	vista.add_child(cam)
	cam.look_at_from_position(Vector3(12,16,23),Vector3(0,2,0))
	b.icon = vista.get_texture()
	_adaptar_muestra(b,get_viewport_rect().size.x)

func abrir() -> void:
	visible = not visible
	if visible:
		juego.visibilidad(true)
	elegir(0)
	guias.hide()
	for m: Node3D in solares.values():
		m.visible = visible
	if visible:
		juego.camara.seguimiento = -1
		juego.panel.hide()

func limpiar() -> void:
	elegidos.clear()
	if is_instance_valid(confirmar_tala):
		confirmar_tala.disabled = true
	inicio = Vector2.INF
	candidato = -1
	control = Vector2.INF
	cursor = Vector2.INF
	propuesta = {}
	marcas.hide()
	fantasma.hide()
	detalle.text = ""

func _perfil() -> String:
	return "doble" if not unica else ("unica" if estrecha else "par")

func _vaciar_panel() -> void:
	for b in panel.get_children():
		panel.remove_child(b)
		b.queue_free()

func _selector() -> void:
	_vaciar_panel()
	resumen_perfil = _descripcion(Ciudad.perfil_vial(tipo,_perfil(),inversa))
	for nombre: String in ["Calle","Ruta","Tierra"]:
		var b := boton(panel,"Carretera" if nombre=="Ruta" else nombre,_superficie.bind(nombre))
		var codigo := "par" if estrecha and nombre=="Ruta" else _perfil()
		b.icon = muestra_vial(nombre,curva,codigo,inversa)
		b.toggle_mode = true
		b.set_pressed_no_signal(nombre==tipo)
		b.tooltip_text = "Carretera de dos carriles con bermas" if nombre=="Ruta" else nombre
	if not conversion:
		var trazado := boton(panel,"Curvo" if curva else "Recto",_trazado)
		trazado.tooltip_text = "Trazado · la curva requiere un punto de control intermedio"
	boton(panel,"Sentido único" if unica else "Doble sentido",_circulacion).tooltip_text = "Alternar circulación"
	var carriles := boton(panel,"1 carril" if estrecha else "2 carriles",_carriles)
	carriles.disabled = not unica or tipo=="Ruta"
	carriles.tooltip_text = "Una pista requiere sentido único en calle o tierra" if carriles.disabled else "Alternar ancho y número de carriles"
	if unica:
		var teclas := InputMap.action_get_events("invertir_via")
		var atajo := teclas[0].as_text() if not teclas.is_empty() else ""
		boton(panel,atajo+" · Invertir",invertir)
	if conversion:
		aplicar_perfil = boton(panel,"Aplicar",_aceptar_conversion)
		boton(panel,"Cancelar",elegir.bind(0))
		_prever_conversion()
	else:
		detalle.text = "Inicio → control → final   ·   Mayús ajusta el ángulo" if curva else "Inicio → final   ·   Mayús ajusta el ángulo"
		marcas.hide()
		cursor = Vector2.INF
	reset_size.call_deferred()

func _superficie(nombre: String) -> void:
	tipo = nombre
	if nombre=="Ruta":
		estrecha = false
	_selector()

func _trazado() -> void:
	curva = not curva
	control = Vector2.INF
	_selector()

func _circulacion() -> void:
	unica = not unica
	inversa = false
	estrecha = false
	_selector()

func _carriles() -> void:
	if unica and tipo!="Ruta":
		estrecha = not estrecha
		_selector()

func invertir() -> void:
	if unica and modo==1:
		inversa = not inversa
		_selector()

func convertir(invertir_actual := false) -> void:
	if seleccion<=0 or not ciudad.vias.has(seleccion):
		return
	var v: Dictionary = ciudad.vias[seleccion]
	elegir(1)
	conversion = true
	tipo = v.tipo
	curva = v.control.is_finite()
	unica = v.perfil in ["par","unica"]
	estrecha = v.carriles==1
	inversa = not v.inversa if invertir_actual and unica else v.inversa
	_selector()

func _prever_conversion() -> void:
	propuesta = ciudad.convertir(seleccion,tipo,_perfil(),inversa)
	if not propuesta.has("curva"):
		elegir(0)
		return
	var g := Geo.new()
	dibujar_via(g,propuesta)
	aplicar_perfil.disabled = not propuesta.error.is_empty()
	var mensaje: String = propuesta.error if propuesta.error else propuesta.aviso
	detalle.text = mensaje if mensaje else "Vista previa · Aplicar para confirmar o Esc para cancelar"
	tinta.albedo_color = Color("da7666") if propuesta.error else (Color("e2b564") if propuesta.aviso else Color("6bb695"))
	marcas.mesh = g.malla()
	marcas.show()

func _aceptar_conversion() -> void:
	if ciudad.confirmar(propuesta):
		juego.menu.cambios = true
		elegir(0)
	else:
		_prever_conversion()

func _descripcion(v: Dictionary) -> String:
	var sentido := "Doble sentido"
	if v.perfil in ["par","unica"]:
		sentido = "Final → inicio" if v.inversa else "Inicio → final"
	var borde := "Borde natural"
	if v.vereda>0:
		borde = "Veredas"
	elif v.tipo=="Ruta":
		borde = "Bermas" if v.berma>0 else "Sin bermas"
	return "%s · %d %s · Calzada %.1f m · Total %.1f m · %s · %d km/h · %s"%[
		sentido,v.carriles,"carril" if v.carriles==1 else "carriles",v.calzada,v.ancho,borde,v.kmh,
		"Admite camiones" if v.camiones else "Sin camiones"]

func elegir(i: int) -> void:
	limpiar()
	modo = i
	actualizar_reticula()
	giro = 0
	conversion = false
	mostrar_hasta = 0
	_vaciar_panel()
	for j in MODOS.size():
		var tab := barra.get_child(j) as Button
		tab.toggle_mode = true
		tab.set_pressed_no_signal(i==j)
	adaptar()
	if i==1:
		tipo = "Calle"
		curva = false
		unica = false
		estrecha = false
		inversa = false
		_selector()
	elif i==2:
		detalle.text = "Selecciona una vía con 1 antes de parcelar o poblar"
		tipo = "Solar"
		for metros: int in [14,20,25]:
			boton(panel,"%d × 20 m"%metros,dimension.bind(metros))
		acciones_solar()
		boton(panel,"M · Cuadrícula",cuadricula)
	elif i in [3,4,5]:
		var tipos: Array = [["R01","R02","R03","R04"],["C01"],["P01","P02"]][i-3]
		tipo = tipos[0]
		detalle.text = "R para girar   ·   G para ajuste   ·   Se requiere un acceso a la calle"
		for codigo: String in tipos:
			var info: Array = ciudad.MODELOS[codigo]
			var b := boton(panel,"%s · %s\n%d × %d m"%[codigo,info[0],info[1].x,info[1].y],modelo.bind(codigo))
			b.tooltip_text = "%s · %s · %d m² · %d planta(s) · requiere acceso vial"%[ciudad.CLASES[codigo],info[5],ciudad.AREAS[codigo],info[2]]
			miniatura(b,codigo)
	elif i==TALA:
		for radio: int in [0,6,14,24]:
			boton(panel,"Individual" if not radio else "Radio %d m"%radio,_radio_tala.bind(radio))
		confirmar_tala = boton(panel,"Confirmar tala",_talar)
		boton(panel,"Cancelar",cancelar)
		_radio_tala(0)
	elif i==0:
		if seleccion>0 and ciudad.vias.has(seleccion):
			acciones_solar()
			boton(panel,"Prolongar vía",prolongar)
			boton(panel,"Convertir",convertir)
			if ciudad.vias[seleccion].perfil in ["par","unica"]:
				boton(panel,"Invertir sentido",convertir.bind(true))
			boton(panel,"Inspeccionar",inspeccionar)
			cierre = boton(panel,"Cerrar al tráfico",cerrar_via)
		else:
			boton(panel,"Terminar obra",terminar)
		boton(panel,"Demoler selección",borrar)
	indicar()
	reset_size.call_deferred()

func _radio_tala(radio: int) -> void:
	limpiar()
	radio_tala = radio
	detalle.text = "Haz clic en la base del árbol" if not radio else "Marca el centro del área"
	for i in 4:
		panel.get_child(i).toggle_mode = true
		panel.get_child(i).set_pressed_no_signal(radio==[0,6,14,24][i])

func _prever_tala(p: Vector2,g: Geo) -> void:
	var puntos: Array = juego.bosque.seleccionar(p,radio_tala)
	var radio := maxf(2.5,radio_tala)
	for i in 48:
		linea(g,p+Vector2.from_angle(TAU*i/48.)*radio,p+Vector2.from_angle(TAU*(i+1)/48.)*radio,.075)
	for q: Vector2 in puntos:
		for d: Vector2 in [Vector2(.65,.65),Vector2(.65,-.65)]:
			linea(g,q-d,q+d,.16)
	tinta.albedo_color = Color("ffe0a2") if not puntos.is_empty() else Color("d97065")
	marcas.mesh = g.malla()
	marcas.show()
	detalle.text = "%d árboles · clic para seleccionar"%puntos.size() if puntos else "No hay árboles disponibles aquí"
	propuesta = {puntos=puntos}

func _talar() -> void:
	if modo!=TALA or elegidos.is_empty():
		return
	var puntos: Array = juego.bosque.seleccionar(inicio,radio_tala)
	if puntos!=elegidos:
		limpiar()
		detalle.text = "La selección cambió. Vuelve a marcar los árboles."
		return
	if ciudad.talar(puntos):
		juego.menu.cambios = true
		limpiar()
		detalle.text = "Tala realizada · Ctrl + Z para deshacer"

func acciones_solar() -> void:
	boton(panel,"Parcelar vía",distribuir.bind(false)).tooltip_text = "Divide los terrenos disponibles junto a esta vía en parcelas vacías."
	boton(panel,"Poblar vía",distribuir.bind(true)).tooltip_text = "Genera parcelas y construye viviendas automáticamente."

func prolongar() -> void:
	if not ciudad.vias.has(seleccion):
		return
	var v: Dictionary = ciudad.vias[seleccion]
	elegir(1)
	tipo = v.tipo
	unica = v.perfil in ["par","unica"]
	estrecha = v.carriles==1
	inicio = prolongacion if prolongacion.is_finite() else v.curva.sample_baked(v.largo)
	inversa = unica and (v.inversa!=inicio.is_equal_approx(v.curva.sample_baked(0)))
	_selector()

func inspeccionar() -> void:
	juego.capa(0 if juego.guias.modo==4 else 4)

func cerrar_via() -> void:
	var d = juego.trafico.desvio
	if not ciudad.vias.has(seleccion):
		return
	d.cerrar(seleccion,not d.cierres.has(seleccion))
	juego.menu.cambios = true

func indicar() -> void:
	if modo not in [2,3,4,5]:
		return
	for b: Button in panel.get_children():
		var activa := b.text.begins_with(tipo+" · ")
		if modo==2:
			if "×" not in b.text:
				continue
			activa = b.text.begins_with("%d ×"%ancho)
		b.toggle_mode = true
		b.set_pressed_no_signal(activa)

func modelo(codigo: String) -> void:
	limpiar()
	tipo = codigo
	if ciudad.MODELOS.has(codigo):
		detalle.text = "%s   ·   %d m²   ·   R para girar   ·   G para ajuste"%[ciudad.CLASES[codigo],ciudad.AREAS[codigo]]
	indicar()

func dimension(m: int) -> void:
	limpiar()
	ancho = m
	indicar()

func vial(nombre: String,activa: bool) -> void:
	limpiar()
	curva = activa
	_superficie(nombre)

func actualizar_reticula() -> void:
	juego.terreno.material.set_shader_parameter("reticula",reticula and is_visible_in_tree() and modo in [1,2,3,4,5])

func alternar() -> void:
	ajuste = not ajuste
	barra.get_child(MODOS.size()+2).set_pressed_no_signal(ajuste)
	cursor = Vector2.INF

func cuadricula() -> void:
	reticula = not reticula
	actualizar_reticula()
	cursor = Vector2.INF

func distribuir(casas: bool) -> void:
	if ciudad.vias.has(seleccion):
		var tipos := ["R01","R02","R03","R04"]
		var n := Barrio.ocupar(ciudad,seleccion,tipos) if casas else 0
		if n==0:
			n = Barrio.repartir(ciudad,seleccion,tipos if casas else ["Solar"])
		resultado = ("%d viviendas en obra" if casas else "%d parcelas nuevas")%n
		mostrar_hasta = Time.get_ticks_msec()+2500
		detalle.text = resultado
	else:
		detalle.text = "Selecciona una vía con 1 y vuelve a Parcelas"

func terminar() -> void:
	var o: Dictionary = ciudad.objetos.get(seleccion,{})
	if o.get("clase")=="obra":
		o.tiempo = ciudad.duracion
		ciudad.actualizar(o)

var aviso_vial_hasta := 0

func via_ocupada(id: int) -> bool:
	if juego.trafico.desvio.ocupada(id):
		aviso_vial_hasta = Time.get_ticks_msec()+3000
		return true
	return false

func borrar() -> void:
	if via_ocupada(seleccion):
		return
	aviso_vial_hasta = 0
	ciudad.demoler(seleccion)
	seleccion = -1
	limpiar()

func historia(rehacer: bool) -> void:
	var pila: Array = ciudad.futuros if rehacer else ciudad.historial
	if not pila.is_empty():
		var paso: Array = pila.back()
		var elimina: bool = bool(paso[1]) != rehacer
		if paso.size()==3 and juego.trafico.desvio.ocupada(paso[0].id):
			resultado = Ciudad.OCUPADA
			mostrar_hasta = Time.get_ticks_msec()+3000
			return
		if elimina and via_ocupada(paso[0].id):
			return
	aviso_vial_hasta = 0
	limpiar()
	ciudad.revertir(rehacer)
	if ciudad.rechazo:
		resultado = ciudad.rechazo
		mostrar_hasta = Time.get_ticks_msec()+3000
		return
	if not ciudad.objetos.has(seleccion):
		seleccion = -1
	if conversion or modo==0:
		elegir(0)

func entrada(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_B:
		abrir()
		return true
	if not is_visible_in_tree():
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_V and juego.urbano:
			guias.visible = not guias.visible
			red()
		elif e.keycode>=KEY_1 and e.keycode<=KEY_6:
			elegir(e.keycode-KEY_1)
		elif e.is_action_pressed("invertir_via") and modo==1:
			invertir()
		elif e.keycode==KEY_G:
			alternar()
		elif e.keycode==KEY_M:
			cuadricula()
		elif e.keycode==KEY_R and modo in [2,3,4,5]:
			giro += deg_to_rad(5 if e.shift_pressed else 45)
			cursor = Vector2.INF
		elif e.keycode==KEY_DELETE and not conversion:
			borrar()
		elif e.ctrl_pressed and e.keycode in [KEY_Z,KEY_Y]:
			historia(e.keycode==KEY_Y)
		elif e.keycode==KEY_ESCAPE:
			cancelar()
		else:
			return false
		return true
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			cancelar()
			return true
		if e.button_index==MOUSE_BUTTON_LEFT and not e.double_click:
			if get_global_rect().has_point(e.position):
				return true
			var p := punto(e.position)
			if p.is_finite():
				confirmar(p)
			return true
	return false

func cancelar() -> void:
	if inicio.is_finite():
		limpiar()
	elif modo:
		elegir(0)
	else:
		abrir()

func punto(pos: Vector2) -> Vector2:
	var rect: Rect2 = juego.lienzo.get_global_rect()
	if not rect.has_point(pos):
		return Vector2.INF
	var uv := (pos-rect.position)/rect.size*Vector2(juego.mundo.size)
	var a: Vector3 = juego.camara.project_ray_origin(uv)
	var r: Vector3 = juego.camara.project_ray_normal(uv)
	# Intersección analítica con el volumen de la obra para seleccionar también por el techo.
	if modo in [0,6]:
		var distancia := INF
		var elegida := Vector2.INF
		for o: Dictionary in ciudad.objetos.values():
			if o.clase!="obra" or o.etapa<2:
				continue
			var altura := .36 if o.etapa==2 else 3.1*float(ciudad.MODELOS[o.tipo][2])
			var inversa := Basis(Vector3.UP,o.giro)
			var origen := inversa*(a-Vector3(o.p.x,o.cota,o.p.y))
			var caja := AABB(Vector3(-o.tam.x*.5,0,-o.tam.y*.5),Vector3(o.tam.x,altura,o.tam.y))
			var impacto: Variant = caja.intersects_ray(origen,inversa*r)
			if impacto!=null and origen.distance_to(impacto)<distancia:
				distancia = origen.distance_to(impacto)
				elegida = o.p
		if elegida.is_finite():
			return elegida
	var p := a
	for i in 8:
		p = a+r*((juego.mapa.altura(p.x,p.z)-a.y)/r.y)
	return Vector2(p.x,p.z)

func confirmar(p: Vector2) -> void:
	if conversion:
		return
	if modo==TALA:
		limpiar()
		prever(p)
		elegidos = propuesta.get("puntos",[]).duplicate()
		if not elegidos.is_empty():
			inicio = p
			confirmar_tala.disabled = false
			detalle.text = "Selección de %d árboles · confirma la tala o pulsa Esc"%elegidos.size()
		return
	if modo==0 or modo==6:
		seleccion = ciudad.seleccionar(p)
		if modo==6:
			borrar()
		else:
			prolongacion = Vector2.INF
			if seleccion>0 and ciudad.vias.has(seleccion):
				var v: Dictionary = ciudad.vias[seleccion]
				var a: Vector2 = v.curva.sample_baked(0)
				var b: Vector2 = v.curva.sample_baked(v.largo)
				prolongacion = a if p.distance_to(a)<p.distance_to(b) else b
			elegir(0)
		return
	cursor = Vector2.INF
	prever(p)
	if modo==1:
		if not inicio.is_finite():
			inicio = cursor
			return
		if curva and not control.is_finite():
			if inicio.distance_to(cursor)<.05:
				return
			control = cursor
			return
	if ciudad.confirmar(propuesta):
		seleccion = propuesta.id
		limpiar()
		if modo==1:
			inicio = ciudad.vias[seleccion].curva.sample_baked(ciudad.vias[seleccion].largo)
			if ciudad.red.avisos.has(seleccion):
				resultado = ciudad.red.avisos[seleccion]
				mostrar_hasta = Time.get_ticks_msec()+2500
	elif modo==1 and propuesta.get("error",""):
		resultado = propuesta.error
		mostrar_hasta = Time.get_ticks_msec()+3000
		cursor = Vector2.INF

func _process(_dt: float) -> void:
	if not obras.regiones.is_empty():
		obras.refrescar()
	if not is_visible_in_tree() or juego.menu.visible or juego.lab.visible:
		marcas.hide()
		fantasma.hide()
		cursor = Vector2.INF
		return
	resumen()
	if Time.get_ticks_msec()<mostrar_hasta:
		detalle.text = resultado
	if Time.get_ticks_msec() < aviso_vial_hasta:
		estado.text = "No se puede demoler. Hay un vehículo circulando por esta vía. Espera a que quede libre."
	if conversion:
		if Time.get_ticks_msec()>=revision_ocupacion:
			revision_ocupacion = Time.get_ticks_msec()+300
			if propuesta.error==Ciudad.OCUPADA and not juego.trafico.desvio.ocupada(seleccion):
				_prever_conversion()
		marcas.show()
		return
	if modo==TALA and inicio.is_finite():
		marcas.show()
		return
	if automatico:
		return
	var p := punto(get_viewport().get_mouse_position())
	if not p.is_finite() or get_viewport().gui_get_hovered_control()!=null:
		marcas.hide()
		fantasma.hide()
		cursor = Vector2.INF
	elif modo!=0:
		prever(p)

func resumen() -> void:
	if modo==TALA:
		estado.text = "TALA   /   %s   ·   %d talados"%["Individual" if not radio_tala else "Radio %d m"%radio_tala,ciudad.talados.size()]
		return
	if modo==1:
		estado.text = resumen_perfil
		return
	var listas := 0
	var plazas := 0
	var vacias := 0
	var curso := 0
	for o: Dictionary in ciudad.objetos.values():
		if o.clase=="solar" and not o.edificio:
			vacias += 1
		if o.tipo.begins_with("R") and o.clase=="obra":
			if o.etapa==5:
				listas += 1
				plazas += ciudad.MODELOS[o.tipo][3]
			else:
				curso += 1
	estado.text = "%s   /   %d %s · %d en obra · %d %s   /   Capacidad %d · Población 0   /   G %s"%[
		MODOS[modo],listas,"vivienda" if listas==1 else "viviendas",curso,vacias,
		"solar" if vacias==1 else "solares",plazas,("asistido" if ajuste else "libre")+(" · M 1 m" if reticula else "")]
	if modo==0:
		if seleccion<0:
			detalle.text = "1–6 herramientas   ·   Clic para inspeccionar   ·   Esc para salir"
			if juego.urbano:
				detalle.text = "UrbanLab   ·   F10 escala   ·   F11 etapa   ·   F12 reinicio   ·   V red y huellas"
			return
		var o: Dictionary = ciudad.objetos.get(seleccion,ciudad.vias[0])
		if o.clase=="via":
			estado.text = _descripcion(o)
			detalle.text = "%s #%d · %.1f m · %d cruces · máx. 5 m %.1f %%"%[o.tipo,o.id,o.largo,o.cortes.size(),100*o.pendiente]
			if ciudad.red.avisos.has(o.id):
				detalle.text += " · "+ciudad.red.avisos[o.id]
			if is_instance_valid(cierre) and cierre.is_inside_tree():
				var d = juego.trafico.desvio
				cierre.text = "Reabrir" if d.cierres.has(o.id) else "Cerrar al tráfico"
				if d.cierres.has(o.id):
					detalle.text += " · Cerrada, en uso" if d.ocupada(o.id) else " · Cerrada, despejada"
		elif o.clase=="solar":
			var estado_solar := "Disponible" if not o.edificio else ("Construida" if ciudad.objetos[o.edificio].etapa==5 else "En construcción")
			var disponibles := PackedStringArray()
			if not o.edificio and o.via>=0:
				for codigo: String in ciudad.MODELOS:
					var tam: Vector2 = ciudad.MODELOS[codigo][1]
					if tam.x<o.tam.x-.7 and tam.y<o.tam.y-.7:
						disponibles.append(codigo)
			detalle.text = "Solar %d · %.0f m² · %s · %s · %s"%[o.id,o.superficie,o.uso,estado_solar,"Sin acceso" if o.via<0 else "Vía %d"%o.via]
			if not disponibles.is_empty():
				detalle.text += " · Por tamaño "+", ".join(disponibles)
		else:
			var m: Array = ciudad.MODELOS[o.tipo]
			detalle.text = "%s %s · %d m² · %d plantas · %s · %s · %d plazas"%[o.tipo,m[0]+" · "+o.uso,o.superficie,m[2],
				"Terminado" if o.etapa==5 else "Obra %d %%"%(100*o.tiempo/ciudad.duracion),"Sin acceso" if o.via<0 else "Vía %d"%o.via,m[3]+m[4]]

func prever(p: Vector2) -> void:
	if reticula and modo in [1,2,3,4,5]:
		p = p.round()
	if not p.is_finite():
		limpiar()
		return
	var shift := Input.is_key_pressed(KEY_SHIFT)
	if cursor.is_finite() and ciudad.revision==revision_previa and previa_shift==shift and ultimo_ajuste.distance_to(p)<.035:
		return
	var anterior_cursor := cursor
	var misma_red := revision_previa==ciudad.revision
	revision_previa = ciudad.revision
	ultimo_ajuste = p
	previa_shift = shift
	cursor = p
	var g := Geo.new()
	var aviso := ""
	var error := ""
	if modo==TALA:
		_prever_tala(p,g)
		return
	if modo==6:
		var id := ciudad.seleccionar(p)
		detalle.text = "Demoler #%d"%id if id>0 else ("Circuito rural protegido" if id==0 else "Selecciona una construcción")
		marcas.hide()
		if id>0:
			var elegido: Dictionary = ciudad.objetos[id]
			if elegido.clase=="via":
				dibujar_via(g,elegido)
			else:
				contorno(g,elegido)
			tinta.albedo_color = Color("da7666")
			marcas.mesh = g.malla()
			marcas.show()
		return
	if modo==1:
		var r := ciudad.cerca(p)
		if ajuste and ciudad.vias.has(candidato) and candidato!=r.id:
			var anterior: Curve2D = ciudad.vias[candidato].curva
			var q := anterior.get_closest_point(p)
			if q.distance_to(p)<minf(4,r.d+.42):
				r = {id=candidato,p=q,d=q.distance_to(p),s=anterior.get_closest_offset(p)}
		candidato = r.id if ajuste and r.d<4 else -1
		if ajuste and r.d<4:
			cursor = r.p
			var v: Dictionary = ciudad.vias[r.id]
			if r.s<3 or r.s>v.largo-3:
				cursor = v.curva.sample_baked(0 if r.s<3 else v.largo)
		elif inicio.is_finite() and Input.is_key_pressed(KEY_SHIFT):
			cursor = inicio+Vector2.RIGHT.rotated(snappedf((p-inicio).angle(),PI/12))*p.distance_to(inicio)
		if misma_red and anterior_cursor.is_finite() and anterior_cursor.is_equal_approx(cursor) and not propuesta.is_empty():
			return
		linea(g,cursor-Vector2.RIGHT,cursor+Vector2.RIGHT,.15)
		linea(g,cursor-Vector2.DOWN,cursor+Vector2.DOWN,.15)
		detalle.text = tipo+" · Inicio"
		if inicio.is_finite():
			propuesta = ciudad.trazar(inicio,cursor,tipo,control,false,_perfil(),inversa)
			error = propuesta.error
			if not error:
				dibujar_via(g,propuesta)
			else:
				if inicio.distance_squared_to(cursor)>.01:
					linea(g,inicio,cursor,.12)
				detalle.text = error
				tinta.albedo_color = Color("da7666")
				marcas.mesh = g.malla()
				marcas.show()
				return
			detalle.text = "%s · %s · %.1f m · máx. %.1f %% · media %.1f %% · ajuste vertical ≈ %.2f m · %d enlaces"%[tipo,"Control" if curva and not control.is_finite() else ("tierra" if tipo=="Tierra" else "asfalto"),propuesta.largo,100*propuesta.pendiente,100*propuesta.media,propuesta.nivelacion,propuesta.conexiones]
	else:
		propuesta = ciudad.proponer(tipo,p,giro,ajuste,Vector2(ancho,20))
		error = propuesta.error
		contorno(g,propuesta)
		linea(g,propuesta.acceso,propuesta.frente,.19)
		if propuesta.garaje:
			linea(g,propuesta.entrada,propuesta.salida,.34)
		var h: float = propuesta.maximo-propuesta.minimo
		if h>1:
			aviso = " · Nivelación"
		detalle.text = "%s · R girar · Desnivel %.2f m%s"%[tipo,h,aviso]
		if modo!=2:
			fantasma.mesh = fabrica.modelo(tipo,5,propuesta.id%3)
			fantasma.position = Vector3(propuesta.p.x,propuesta.cota,propuesta.p.y)
			fantasma.rotation.y = -propuesta.giro
			fantasma.show()
	tinta.albedo_color = Color("da7666") if error else (Color("e2b564") if aviso else Color("6bb695"))
	if error:
		detalle.text = error+"   /   "+detalle.text if modo!=1 else "%s · %.1f m   /   %s"%[tipo,propuesta.largo,error]
	marcas.mesh = g.malla()
	marcas.show()

func dibujar_via(g: Geo,v: Dictionary) -> void:
	var c: Curve2D = v.get("curva")
	if not c or c.point_count<2 or not is_finite(c.get_baked_length()) or c.get_baked_length()<.05:
		return
	for i in ceili(v.largo):
		var a := c.sample_baked(i)
		var b := c.sample_baked(i+1)
		for lado: int in [-1,1]:
			var n := (b-a).normalized().orthogonal()*lado*float(v.ancho)*.5
			linea(g,a+n,b+n,.11,Color("7fd2c4"))
	# Cada flecha sigue la tangente y el mismo desplazamiento que su carril.
	var cantidad := maxi(1,ceili(v.largo/17.))
	for i in cantidad:
		var s: float = v.largo*(i+.5)/cantidad
		var t := c.sample_baked(s-.5).direction_to(c.sample_baked(s+.5))
		for j in v.carriles:
			var dir: Vector2 = t*v.sentidos[j]
			var p: Vector2 = c.sample_baked(s)-dir.orthogonal()*v.laterales[j]
			var r := minf(1.65,v.largo*.21)
			linea(g,p-dir*r,p+dir*r,.14)
			for lado: int in [-1,1]:
				linea(g,p+dir*r,p+dir*r-dir.rotated(.57*lado)*r,.15)

func red() -> void:
	if not guias.visible:
		return
	var g := Geo.new()
	for o: Dictionary in ciudad.objetos.values():
		if o.clase=="via":
			dibujar_via(g,o)
		else:
			contorno(g,o)
			linea(g,o.acceso,o.frente,.14,Color("d5af62"))
	for k: Vector2i in ciudad.nodos:
		linea(g,Vector2(k)-Vector2.ONE,Vector2(k)+Vector2.ONE,.65,Color("df8551"))
	if g.puntos.is_empty():
		guias.hide()
	else:
		guias.mesh = g.malla()

func linea(g: Geo,a: Vector2,b: Vector2,r: float,color := Color.WHITE) -> void:
	var n := (b-a).normalized().orthogonal()*r
	var v: Array[Vector3] = []
	for p: Vector2 in [a-n,a+n,b+n,b-n]:
		v.append(juego.mapa.lugar(p.x,p.y)+Vector3.UP*.07)
	g.cara(v[0],v[1],v[2],v[3],color,Vector3.UP)

func contorno(g: Geo,o: Dictionary) -> void:
	for i in 4:
		var a: Vector2 = o.pol[i]
		var b: Vector2 = o.pol[(i+1)%4]
		for j in 20:
			linea(g,a.lerp(b,j*.05),a.lerp(b,(j+1)*.05),.073)

func cambio(o: Dictionary,alta: bool) -> void:
	if guias.visible:
		red()
	if o.clase=="via":
		if not alta and seleccion==o.id and not ciudad.vias.has(o.id):
			seleccion = -1
		return
	if not alta:
		if seleccion==o.id:
			seleccion = -1
		modelos[o.id].free()
		modelos.erase(o.id)
		solares.erase(o.id)
	elif o.clase=="obra":
		mostrar(o)
	else:
		var m := MeshInstance3D.new()
		var g := Geo.new()
		contorno(g,o)
		m.mesh = g.malla()
		m.material_override = StandardMaterial3D.new()
		m.material_override.albedo_color = Color("dfcf93")
		m.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.visible = is_visible_in_tree()
		grupo.add_child(m)
		modelos[o.id] = m
		solares[o.id] = m

func _actualizar_acceso(o: Dictionary) -> void:
	if o.clase=="obra":
		mostrar(o)

func mostrar(o: Dictionary) -> void:
	if modelos.has(o.id):
		modelos[o.id].free()
	var edificio := fabrica.instancia(o)
	modelos[o.id] = edificio
	grupo.add_child(edificio)
	if o.etapa>=2:
		var cuerpo := StaticBody3D.new()
		var forma := CollisionShape3D.new()
		forma.shape = BoxShape3D.new()
		var alto: float = 3.1*ciudad.MODELOS[o.tipo][2] if o.etapa>2 else .35
		forma.shape.size = Vector3(o.tam.x,alto,o.tam.y)
		forma.position.y = alto*.5
		cuerpo.add_child(forma)
		edificio.add_child(cuerpo)
	if o.etapa<5 or o.via<0:
		return
	var g := Geo.new()
	for x: float in [0.,o.tam.x*.5-2.3]:
		if x>0 and o.tipo not in ["R02","R03","R04","P01","P02"]:
			continue
		var a: Vector2 = o.acceso+Vector2(x,0).rotated(o.giro)
		var b: Vector2 = o.salida if x else o.frente
		var largo := a.distance_to(b)-float(ciudad.vias[o.via].ancho)*.5+.05
		var dir := a.direction_to(b)
		for i in ceili(largo*2):
			linea(g,a+dir*i*.5,a+dir*minf(largo,(i+1)*.5),1.7 if x else .72,Color.WHITE.darkened(.15 if i%4==0 else .045))
	if not g.puntos.is_empty():
		var camino := MeshInstance3D.new()
		camino.mesh = g.malla()
		camino.material_override = camino_mat
		camino_mat.albedo_color = Color("aa9e86")
		camino_mat.vertex_color_use_as_albedo = true
		camino.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		edificio.add_child(camino)
		camino.global_transform = Transform3D.IDENTITY
