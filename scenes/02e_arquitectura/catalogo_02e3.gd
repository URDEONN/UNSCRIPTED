extends Node3D
const M = preload("res://scenes/02e_arquitectura/muestrario.gd")
const Datos = M.C.Datos
const Mat = M.C.Materiales
const DIR := "res://captures/02e3_arquitectura/"
var c := M.C.new()
var cam := Camera3D.new()
var modelo := MeshInstance3D.new()
var sol := DirectionalLight3D.new()
var titulo := Label.new()
var fichas := []
var indice := 0
var args := OS.get_cmdline_user_args()

func _ready() -> void:
	add_child(c)
	c.visible = false
	add_child(cam)
	add_child(modelo)
	add_child(sol)
	add_child(titulo)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("c6d8e3")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("c9d8ed")
	sol.rotation_degrees = Vector3(-48,32,0)
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 55.0
	sol.shadow_bias = 0.04
	var suelo := MeshInstance3D.new()
	suelo.mesh = PlaneMesh.new()
	suelo.scale = Vector3(50,1,50)
	suelo.position.y = -0.325
	var pasto := StandardMaterial3D.new()
	pasto.albedo_color = Color("819464")
	suelo.material_override = pasto
	add_child(suelo)
	modelo.material_override = Mat.material_arquitectura()
	for i in 10:
		fichas.append(["Casas",str(i),M.NOMBRES[i],M.MUROS[i]+" / "+M.TECHOS[i]])
	for par: Array in [["Exteriores",Datos.TIPOS_ELEMENTO_EXT],["Techos",Datos.TIPOS_TECHO],["Puertas",Datos.TIPOS_PUERTA],["Ventanas",Datos.TIPOS_VENTANA],["Muros",Mat.MATERIALES_MURO],
			["Suelos",Mat.MATERIALES_SUELO],["Patios",Mat.MATERIALES_EXTERIOR],
			["Cubiertas",Mat.MATERIALES_TECHO],["Escaleras",Datos.TIPOS_ESCALERA]]:
		for clave: String in par[1]:
			fichas.append([par[0],clave,par[1][clave].nombre,par[1][clave].get("material",clave)])
	if c.has_method("agregar_cerco") or Datos.VERSION >= 2:
		for estilo: String in preload("res://world/urbanismo/cierres/cierres_modulares.gd").ESTILOS:
			fichas.append(["Cercos",estilo,estilo.capitalize(),estilo])
		for acceso: String in ["peatonal","vehicular"]:
			for estado: String in ["cerrado","abierto"]:
				fichas.append(["Accesos",acceso+"_"+estado,"Acceso "+acceso+" "+estado,"Metal pintado"])
	fichas.append(["Noche","6","Casa moderna al anochecer","hormigon"])
	if "capturar" in args:
		titulo.hide()
		capturar()
		return
	for categoria: String in ["Techos","Exteriores","Noche"]:
		if categoria in args:
			fichas = fichas.filter(func(f: Array) -> bool: return f[0]==categoria)
	mostrar()

func _unhandled_key_input(e: InputEvent) -> void:
	if "capturar" in args or not e.is_pressed():
		return
	if e.keycode in [KEY_LEFT,KEY_RIGHT]:
		indice = posmod(indice+(1 if e.keycode==KEY_RIGHT else -1),fichas.size())
		mostrar()

func mostrar() -> Dictionary:
	var f: Array = fichas[indice]
	var k: String = f[1]
	var escala := 10.0
	var foco := Vector3(0,1.5,0)
	var noche: bool = f[0]=="Noche"
	sol.light_energy = 0.06 if noche else 1.1
	cam.environment.ambient_light_energy = 0.18 if noche else 0.68
	modelo.material_override.set_shader_parameter("noche",float(noche))
	modelo.material_override.set_shader_parameter("hora_solar",21 if noche else 13)
	titulo.text = "  ◀  %s   ·   %s  ▶" % [f[0],f[2]]
	c.nueva_parcela_rect(Vector3.ZERO,24,24)
	match f[0]:
		"Casas","Noche":
			M.casa(c,int(k))
			escala = 18.5
			foco = Vector3(0,1.7,1.5)
		"Exteriores":
			c.agregar_elemento_exterior(k,Vector2.ZERO)
			var def: Dictionary = Datos.TIPOS_ELEMENTO_EXT[k]
			escala = maxf(1.6,maxf(def.ancho,maxf(def.largo,def.alto))*1.45)
			foco.y = def.alto*0.45-0.32
		"Cercos":
			M.tramo(c,Vector2(-4,0),Vector2(4,0),preload("res://world/urbanismo/cierres/cierres_modulares.gd").ESTILOS[k])
			foco.y = 0.6
			escala = 6
		"Accesos":
			var puerta := k.get_slice("_",0)
			var semiancho := 1.9 if puerta == "vehicular" else 0.6
			M.tramo(c,Vector2(-semiancho,1),Vector2(semiancho,1),0,puerta)
			if k.ends_with("abierto"):
				c.call("alternar_porton",c.doc.exterior.cercos.back().id)
			escala = 4.0
			foco = Vector3(0,0.6,0.6)
		"Suelos","Patios":
			var muestra := M.C.Topo.rect_poligono(Vector2.ZERO,4,4)
			if f[0]=="Suelos":
				c.agregar_suelo_poligono(muestra,k)
			else:
				c.agregar_superficie_exterior(muestra,k)
			foco = Vector3.ZERO
			escala = 4.3
		"Escaleras":
			c.agregar_escalera(k,Vector2.ZERO)
			escala = 5.6
		"Cubiertas":
			c.crear_habitacion_rect(Vector2(-4,-3),Vector2(4,3))
			c.generar_techo_automatico("dos_aguas",k)
			escala = 12
		"Techos":
			c.crear_habitacion_rect(Vector2(-4,-3),Vector2(4,3))
			c.generar_techo_automatico(k,"teja")
			escala = 14
		_:
			c.crear_habitacion_rect(Vector2(-2.5,-1),Vector2(2.5,0))
			for m: Dictionary in c.doc.plantas[0].paredes:
				if f[0]=="Muros":
					c.pintar_pared(m.id,true,k)
				elif m.a.y==0 and m.b.y==0:
					c.agregar_abertura(m.id,"puerta" if f[0]=="Puertas" else "ventana",k)
			escala = 5.1
	modelo.mesh = M.C.Geo.construir_vivienda_combinada(c.doc).mesh
	cam.size = escala
	cam.position = foco + (Vector3(13,13,24) if escala>7 or f[0] in ["Exteriores","Accesos","Suelos","Patios","Escaleras"] else Vector3(7,5,24))
	cam.look_at(foco)
	return {"tipo":f[0],"id":k,"nombre":f[2],"material":f[3],"triangulos":modelo.mesh.get_faces().size()/3,"archivo":f[0]+"_"+k+".png"}

func capturar() -> void:
	var ruta := DIR+("antes/" if "antes" in args else "despues/")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ruta))
	var lista := []
	for i in fichas.size():
		indice = i
		var ficha := mostrar()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.save_png(ruta+ficha.archivo)!=OK:
			get_tree().quit(1)
			return
		lista.append(ficha)
		print("PNG ",ficha.archivo)
	var salida := FileAccess.open(ruta+"catalogo.json",FileAccess.WRITE)
	salida.store_string(JSON.stringify(lista,"  "))
	salida.close()
	get_tree().quit()
