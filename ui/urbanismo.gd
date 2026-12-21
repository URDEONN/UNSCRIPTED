extends PanelContainer

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const Obras = preload("res://world/urbanismo/obras.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Geo = preload("res://rendering/geometria.gd")
const MODOS := ["Elegir","Vías","Parcelas","Viviendas","Comercio","Servicios","Demoler"]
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
var panel := HBoxContainer.new()
var barra := HBoxContainer.new()
var modo := 0
var tipo := "Calle"
var curva := false
var giro := 0.
var ajuste := true
var inicio := Vector2.INF
var control := Vector2.INF
var propuesta := {}
var seleccion := 0
var modelos := {}
var solares := {}
var cursor := Vector2.INF
var ancho := 20.
var automatico := false

func montar(rural: Node) -> void:
	juego = rural
	juego.interfaz.add_child(self)
	juego.mundo.add_child(grupo)
	grupo.add_child(marcas)
	grupo.add_child(fantasma)
	tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
	tinta.no_depth_test = true
	tinta.render_priority = 2
	marcas.material_override = tinta
	fantasma.material_override = fabrica.material
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(.065,.096,.10,.96)
	fondo.border_color = Color("557773")
	fondo.set_border_width_all(1)
	fondo.set_content_margin_all(8)
	add_theme_stylebox_override("panel",fondo)
	add_theme_font_size_override("font_size",14)
	var columna := VBoxContainer.new()
	add_child(columna)
	for nodo: Control in [estado,detalle,panel,barra]:
		columna.add_child(nodo)
	estado.modulate = Color("94cab7")
	for i in MODOS.size():
		boton(barra,MODOS[i],elegir.bind(i))
	boton(barra,"Deshacer",historia.bind(false))
	boton(barra,"Rehacer",historia.bind(true))
	boton(barra,"G · Ajuste",alternar)
	boton(barra,"Cerrar",abrir)
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	resized.connect(centrar)
	reiniciar()
	hide()

func centrar() -> void:
	position = Vector2((get_viewport_rect().size.x-size.x)*.5,get_viewport_rect().size.y-size.y-10)

func reiniciar() -> void:
	ciudad = Ciudad.new(juego.mapa)
	juego.trafico.desvio = preload("res://simulation/urbanismo/desvio.gd").new(ciudad)
	obras = Obras.new(ciudad,juego.terreno,juego.bosque)
	ciudad.cambio.connect(cambio)
	ciudad.etapa.connect(mostrar)
	ciudad.acceso_modificado.connect(_actualizar_acceso)
	seleccion = 0
	limpiar()

func boton(fila: HBoxContainer,texto: String,accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",14)
	b.pressed.connect(accion)
	fila.add_child(b)
	return b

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
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 17
	vista.add_child(cam)
	cam.look_at_from_position(Vector3(12,16,23),Vector3(0,2,0))
	b.icon = vista.get_texture()

func abrir() -> void:
	visible = not visible
	elegir(0)
	for m: Node3D in solares.values():
		m.visible = visible
	if visible:
		juego.camara.seguimiento = -1
		juego.panel.hide()

func limpiar() -> void:
	inicio = Vector2.INF
	control = Vector2.INF
	cursor = Vector2.INF
	propuesta = {}
	marcas.hide()
	fantasma.hide()
	detalle.text = ""

func elegir(i: int) -> void:
	limpiar()
	modo = i
	giro = 0
	for b in panel.get_children():
		panel.remove_child(b)
		b.queue_free()
	for j in MODOS.size():
		barra.get_child(j).modulate = Color("78cdb7") if i==j else Color.WHITE
	if i==1:
		tipo = "Calle"
		curva = false
		for nombre: String in ["Calle","Ruta","Tierra"]:
			for curva_activa: bool in [false,true]:
				boton(panel,nombre+(" curva" if curva_activa else " recta"),vial.bind(nombre,curva_activa))
	elif i==2:
		tipo = "Solar"
		for metros: int in [14,20,25]:
			boton(panel,"%d × 20 m"%metros,dimension.bind(metros))
		boton(panel,"Parcelar vía",distribuir.bind(false))
		boton(panel,"Poblar vía",distribuir.bind(true))
	elif i in [3,4,5]:
		var tipos: Array = [["R01","R02","R03","R04"],["C01"],["P01"]][i-3]
		tipo = tipos[0]
		for codigo: String in tipos:
			var info: Array = ciudad.MODELOS[codigo]
			var b := boton(panel,"%s · %s\n%d × %d m"%[codigo,info[0],info[1].x,info[1].y],modelo.bind(codigo))
			b.tooltip_text = "%s · %d planta(s) · requiere acceso vial"%[info[5],info[2]]
			miniatura(b,codigo)
	elif i==0:
		boton(panel,"Terminar obra",terminar)
		boton(panel,"Demoler selección",borrar)
	reset_size.call_deferred()

func modelo(codigo: String) -> void:
	limpiar()
	tipo = codigo

func dimension(m: int) -> void:
	limpiar()
	ancho = m

func vial(nombre: String,activa: bool) -> void:
	modelo(nombre)
	curva = activa

func alternar() -> void:
	ajuste = not ajuste
	cursor = Vector2.INF

func distribuir(casas: bool) -> void:
	if ciudad.vias.has(seleccion):
		var n := Barrio.repartir(ciudad,seleccion,["R01","R02","R03","R04"] if casas else ["Solar"])
		detalle.text = "%d parcelas nuevas"%n
	else:
		detalle.text = "Selecciona primero una vía"

func terminar() -> void:
	var o: Dictionary = ciudad.objetos.get(seleccion,{})
	if o.get("clase")=="obra":
		o.tiempo = ciudad.duracion
		ciudad.actualizar(o)

func borrar() -> void:
	ciudad.demoler(seleccion)
	seleccion = 0
	limpiar()

func historia(rehacer: bool) -> void:
	limpiar()
	ciudad.revertir(rehacer)

func entrada(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_B:
		abrir()
		return true
	if not is_visible_in_tree():
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_1 and e.keycode<=KEY_6:
			elegir(e.keycode-KEY_1)
		elif e.keycode==KEY_G:
			alternar()
		elif e.keycode==KEY_R and modo in [2,3,4,5]:
			giro += deg_to_rad(5 if e.shift_pressed else 45)
			cursor = Vector2.INF
		elif e.keycode==KEY_DELETE:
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
		if e.button_index==MOUSE_BUTTON_LEFT:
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
	var p := a
	for i in 8:
		p = a+r*((juego.mapa.altura(p.x,p.z)-a.y)/r.y)
	return Vector2(p.x,p.z)

func confirmar(p: Vector2) -> void:
	if modo==0 or modo==6:
		seleccion = ciudad.seleccionar(p)
		if modo==6:
			borrar()
		return
	cursor = Vector2.INF
	prever(p)
	if modo==1:
		if not inicio.is_finite():
			inicio = cursor
			return
		if curva and not control.is_finite():
			control = cursor
			return
	if ciudad.confirmar(propuesta):
		seleccion = propuesta.id
		limpiar()
		if modo==1:
			inicio = ciudad.vias[seleccion].curva.sample_baked(ciudad.vias[seleccion].largo)

func _process(_dt: float) -> void:
	if not obras.regiones.is_empty():
		obras.refrescar()
	if not is_visible_in_tree() or juego.menu.visible or juego.lab.visible:
		marcas.hide()
		fantasma.hide()
		cursor = Vector2.INF
		return
	resumen()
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
	estado.text = "SANDBOX   %s   /   %d viviendas · %d en obra · %d solares   /   Capacidad %d · Población 0   /   G %s"%[
		"PAUSA" if juego.pausado else "1×",listas,curso,vacias,plazas,"asistido" if ajuste else "libre"]
	if modo==0:
		var o: Dictionary = ciudad.objetos.get(seleccion,ciudad.vias[0])
		if o.clase=="via":
			detalle.text = "%s · %.1f m × %.1f m · 2 carriles · %d cruces · %.1f %% pendiente"%[o.tipo,o.largo,o.ancho,o.cortes.size(),100*o.pendiente]
		elif o.clase=="solar":
			detalle.text = "Solar · %.0f m² · %s · %s"%[o.tam.x*o.tam.y,"Reservado" if o.edificio else "Disponible","Sin acceso" if o.via<0 else "Vía %d"%o.via]
		else:
			var m: Array = ciudad.MODELOS[o.tipo]
			detalle.text = "%s %s · %d m² · %d plantas · %s · %s · %d plazas"%[o.tipo,m[0],o.tam.x*o.tam.y*m[2],m[2],
				"Terminado" if o.etapa==5 else "Obra %d %%"%(100*o.tiempo/ciudad.duracion),"Sin acceso" if o.via<0 else "Vía %d"%o.via,m[3]+m[4]]

func prever(p: Vector2) -> void:
	if cursor.distance_to(p)<.035:
		return
	cursor = p
	var g := Geo.new()
	var aviso := ""
	var error := ""
	if modo==6:
		var id := ciudad.seleccionar(p)
		detalle.text = "Demoler #%d"%id if id else "Selecciona una construcción"
		return
	if modo==1:
		var r := ciudad.cerca(p)
		if ajuste and r.d<4:
			cursor = r.p
			var v: Dictionary = ciudad.vias[r.id]
			if r.s<3 or r.s>v.largo-3:
				cursor = v.curva.sample_baked(0 if r.s<3 else v.largo)
		elif inicio.is_finite() and Input.is_key_pressed(KEY_SHIFT):
			cursor = inicio+Vector2.RIGHT.rotated(snappedf((p-inicio).angle(),PI/12))*p.distance_to(inicio)
		linea(g,cursor-Vector2.RIGHT,cursor+Vector2.RIGHT,.15)
		linea(g,cursor-Vector2.DOWN,cursor+Vector2.DOWN,.15)
		detalle.text = tipo+" · Inicio"
		if inicio.is_finite():
			propuesta = ciudad.trazar(inicio,cursor,tipo,control)
			error = propuesta.error
			var c: Curve2D = propuesta.curva
			for i in ceili(propuesta.largo):
				var a := c.sample_baked(i)
				var b := c.sample_baked(i+1)
				for lado: int in [-1,1]:
					var n := (b-a).normalized().orthogonal()*lado*float(propuesta.ancho)*.5
					linea(g,a+n,b+n,.11)
			detalle.text = "%s · %s · %.1f m · %.1f %%"%[tipo,"Control" if curva and not control.is_finite() else "Final",propuesta.largo,100*propuesta.pendiente]
	else:
		propuesta = ciudad.proponer(tipo,p,giro,ajuste,Vector2(ancho,20))
		error = propuesta.error
		contorno(g,propuesta)
		linea(g,propuesta.acceso,propuesta.frente,.19)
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
		detalle.text += "   /   "+error
	marcas.mesh = g.malla()
	marcas.show()

func linea(g: Geo,a: Vector2,b: Vector2,r: float) -> void:
	var n := (b-a).normalized().orthogonal()*r
	var v: Array[Vector3] = []
	for p: Vector2 in [a-n,a+n,b+n,b-n]:
		v.append(juego.mapa.lugar(p.x,p.y)+Vector3.UP*.07)
	g.cara(v[0],v[1],v[2],v[3],Color.WHITE,Vector3.UP)

func contorno(g: Geo,o: Dictionary) -> void:
	for i in 4:
		var a: Vector2 = o.pol[i]
		var b: Vector2 = o.pol[(i+1)%4]
		for j in 20:
			linea(g,a.lerp(b,j*.05),a.lerp(b,(j+1)*.05),.073)

func cambio(o: Dictionary,alta: bool) -> void:
	if o.clase=="via":
		var transito = juego.trafico
		if not alta and transito.desvio.activo and o.id in transito.desvio.usados:
			transito.desvio.reincorporar(transito.flota,true)
			transito.ordenar()
			juego.flota.actualizar(transito)
		return
	if not alta:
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
		if x>0 and o.tipo not in ["R02","R03","R04","P01"]:
			continue
		var a: Vector2 = o.acceso+Vector2(x,0).rotated(o.giro)
		var b: Vector2 = ciudad.vias[o.via].curva.get_closest_point(a)
		var largo := a.distance_to(b)-3.5
		var dir := a.direction_to(b)
		for i in ceili(largo*2):
			linea(g,a+dir*i*.5,a+dir*minf(largo,(i+1)*.5),1.7 if x else .72)
	if not g.puntos.is_empty():
		var camino := MeshInstance3D.new()
		camino.mesh = g.malla()
		camino.material_override = camino_mat
		camino.material_override.albedo_color = Color("998d78")
		camino.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		edificio.add_child(camino)
		camino.global_transform = Transform3D.IDENTITY
