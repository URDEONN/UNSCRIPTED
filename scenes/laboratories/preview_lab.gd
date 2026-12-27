extends Node
## Herramienta de producción. No se instancia en el juego.
const Catalogo = preload("res://ui/previews/catalogo.gd")
const Ciudad = Catalogo.Ciudad
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Superficie = preload("res://world/terrain/superficie.gd")
const Obras = preload("res://world/urbanismo/obras.gd")
const Arq = preload("res://world/urbanismo/arquitectura.gd")
const Senaletica = preload("res://world/urbanismo/senaletica.gd")
const Mobiliario = preload("res://world/urbanismo/mobiliario.gd")
const Pavimentos = preload("res://world/urbanismo/pavimentos.gd")
const Geo = preload("res://rendering/geometria.gd")
const Bosque = preload("res://world/vegetation/bosque.gd")
const CENTRO := Vector2(80,80)
const REGISTRO := Catalogo.DIR+"inventario.json"
@onready var vista: SubViewport = $Estudio
@onready var cam: Camera3D = $Estudio/Camara
var ciudad: Ciudad
var arq := Arq.new()
var sen := Senaletica.new()
var mob := Mobiliario.new()
var pav := Pavimentos.new()

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit(2)
		return
	var luz := Environment.new()
	luz.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	luz.ambient_light_color = Color("e5e4da")
	luz.ambient_light_energy = .59
	vista.find_world_3d().environment = luz
	var mapa := Ciudad.Mapa.new(37127)
	mapa.altitudes.fill(0.)
	mapa.distancias.fill(50.)
	ciudad = Ciudad.new(mapa)
	generar.call_deferred()

func firma(categoria: String) -> String:
	var fuentes := ["scenes/laboratories/PreviewLab.tscn","scenes/laboratories/preview_lab.gd","ui/previews/catalogo.gd",
		"simulation/urbanismo/ciudad.gd","simulation/urbanismo/catalogo_edificios.gd","rendering/geometria.gd","world/generation/comarca.gd","rendering/shaders/suelo.gdshader"]
	if categoria == "edif":
		fuentes.append_array(["world/urbanismo/arquitectura.gd","rendering/shaders/arquitectura.gdshader","rendering/shaders/agua.gdshader","world/vegetation/vivero.gd"])
	elif categoria == "sig":
		fuentes.append_array(["world/urbanismo/senaletica.gd","world/infraestructura_procedural/catalogo.gd","rendering/shaders/arquitectura.gdshader"])
	elif categoria == "mob":
		fuentes.append_array(["world/urbanismo/mobiliario.gd","world/infraestructura_procedural/catalogo.gd","rendering/shaders/arquitectura.gdshader","rendering/shaders/agua.gdshader","world/vegetation/vivero.gd"])
	elif categoria == "pav":
		fuentes.append_array(["world/urbanismo/pavimentos.gd","rendering/shaders/arquitectura.gdshader"])
	else:
		fuentes.append_array(["world/urbanismo/obras.gd","world/terrain/superficie.gd"])
	var suma := ""
	for f: String in fuentes:
		if FileAccess.file_exists("res://"+f):
			suma += FileAccess.get_sha256("res://"+f)
	return suma.sha256_text()

func generar() -> void:
	var anterior := {}
	if FileAccess.file_exists(REGISTRO) and not "forzar" in OS.get_cmdline_user_args():
		var lectura = JSON.parse_string(FileAccess.get_file_as_string(REGISTRO))
		if lectura is Dictionary:
			anterior = lectura
	var marcas := {
		"via": firma("via"),
		"edif": firma("edif"),
		"sig": firma("sig"),
		"mob": firma("mob"),
		"pav": firma("pav"),
	}
	var lista := Catalogo.entradas()
	var salida := {}
	var hechos := 0
	for clave: String in lista:
		var ruta := Catalogo.DIR+clave+".png"
		var datos: Dictionary = lista[clave]
		var cat := "edif" if datos.has("id") else (str(datos.get("clase", "via")))
		if cat == "ctrl":
			cat = "sig"
		var hash_fuente: String = marcas[cat]
		if anterior.get(clave,{}).get("fuente")==hash_fuente and FileAccess.file_exists(ruta) and anterior[clave].archivo==FileAccess.get_sha256(ruta):
			salida[clave] = anterior[clave]
			continue
		if not await renderizar(datos,ruta):
			push_error("No se pudo generar "+clave)
			get_tree().quit(1)
			return
		salida[clave] = {fuente=hash_fuente,archivo=FileAccess.get_sha256(ruta)}
		hechos += 1
	var archivo := FileAccess.open(REGISTRO,FileAccess.WRITE)
	if archivo==null or salida.size()!=lista.size() or salida.is_empty():
		get_tree().quit(1)
		return
	archivo.store_line(JSON.stringify(salida,"\t"))
	archivo.close()
	print("PREVIEWLAB_02B3_OK total ",lista.size()," regeneradas ",hechos)
	sen.free()
	mob.free()
	pav.free()
	get_tree().quit()

func _merge_aabb(nodo: Node, xform: Transform3D, caja: AABB) -> AABB:
	var xf := xform
	if nodo is Node3D:
		xf = xform * (nodo as Node3D).transform
	if nodo is MeshInstance3D:
		var mi := nodo as MeshInstance3D
		if mi.mesh:
			caja = caja.merge(xf * mi.get_aabb())
	for hijo: Node in nodo.get_children():
		caja = _merge_aabb(hijo, xf, caja)
	return caja

func renderizar(datos: Dictionary,ruta: String) -> bool:
	var modelo := Node3D.new()
	var r := 8
	var clase := str(datos.get("clase", ""))
	if datos.has("id"):
		var tam: Vector2 = Ciudad.MODELOS[datos.tipo][1] if Ciudad.MODELOS.has(datos.tipo) else CatEdif.TIPOS[datos.tipo].tam
		var ala := float(CatEdif.obtener(datos.tipo).get("ala_garaje", 0.0))
		r = maxi(ceili(maxf(tam.x, tam.y) * 0.5) + 3, ceili(tam.x * 0.5 + ala + 1.5))
		modelo.add_child(arq.instancia({tipo=datos.tipo,etapa=5,id=datos.id,variante=datos.id,tam=tam,p=Vector2.ZERO,giro=0.,cota=0.}))
	elif clase in ["ctrl", "sig"]:
		r = 3
		var np := sen.crear_preview(datos.tipo)
		if np:
			modelo.add_child(np)
	elif clase == "mob":
		r = 4 if datos.tipo in ["paradero", "arbol_urbano", "poste_electrico", "juegos_plaza", "bandera", "reloj_plaza"] else 3
		var nm := mob.crear_preview(datos.tipo)
		if nm:
			modelo.add_child(nm)
	elif clase == "pav" and datos.tipo == "quitar":
		r = 3
		var npv := pav.crear_preview(datos.tipo)
		if npv:
			npv.position.y = 0.02
			modelo.add_child(npv)
	elif clase == "pav":
		r = 3
	bloque(modelo,r,datos)
	vista.add_child(modelo)
	# Encuadre adaptado de ProtoForge Systems, thumbnailer.gd (MIT).
	var caja := AABB(Vector3(-r,-1,-r),Vector3(r*2,1,r*2))
	caja = _merge_aabb(modelo, Transform3D.IDENTITY, caja)
	var dir := Vector3(-1,1.08,1).normalized()
	if clase in ["ctrl", "sig"] and datos.tipo != "resalto":
		dir = Vector3(0.42, 0.58, 1.0).normalized()
	elif clase == "mob":
		dir = Vector3(-0.78, 0.88, 1.0).normalized()
	var base := Basis.looking_at(-dir,Vector3.UP)
	var centro := caja.get_center()
	var limite := 0.
	for i in 8:
		var esquina := caja.get_endpoint(i)-centro
		limite = maxf(limite,maxf(absf(esquina.dot(base.x)),absf(esquina.dot(base.y))))
	cam.size = limite*2.08
	cam.look_at_from_position(centro+dir*55.,centro)
	vista.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var imagen := vista.get_texture().get_image()
	modelo.free()
	if imagen.is_empty() or imagen.get_used_rect().size.x<220 or imagen.get_pixel(0,0).a>.01:
		return false
	imagen.fix_alpha_edges()
	imagen.resize(256,256,Image.INTERPOLATE_LANCZOS)
	return imagen.get_region(Rect2i(0,24,256,208)).save_png(ruta)==OK

func bloque(modelo: Node3D,r: int,d: Dictionary) -> void:
	var suelo := Superficie.new()
	var bosque := Bosque.new()
	if d.has("perfil"):
		var c := Curve2D.new()
		if d.curva:
			c.add_point(CENTRO+Vector2(-14,-1))
			c.add_point(CENTRO+Vector2(-8,-1),Vector2.ZERO,Vector2(4.97,0))
			c.add_point(CENTRO+Vector2(1,8),Vector2(0,-4.97))
			c.add_point(CENTRO+Vector2(1,14))
		else:
			c.add_point(CENTRO-Vector2(13,0))
			c.add_point(CENTRO+Vector2(13,0))
		var v := ciudad.dict_via(c,d.tipo,1,d.perfil,d.inversa)
		ciudad.vias[1] = v
		var obras := Obras.new(ciudad,suelo,bosque)
		obras.aplicar(v,true)
		ciudad.vias.erase(1)
	var plano := SurfaceTool.new()
	plano.begin(Mesh.PRIMITIVE_TRIANGLES)
	plano.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	plano.set_custom_format(1,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var borde := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 37127
	for z in range(-r,r+1):
		for x in range(-r,r+1):
			var k := (z+336)*513+x+336
			var p := Vector3(x,0,z)
			if absi(x)==r and absi(z)==r:
				p *= .955
			plano.set_uv(Vector2(10,0))
			plano.set_uv2(suelo.urbana.get(k,Vector2(8,8)))
			var a: Vector4 = suelo.rutas.get(k,Superficie.NATURAL)
			var b: Vector4 = suelo.pintura.get(k,Vector4.ZERO)
			plano.set_custom(0,Color(a.x,a.y,a.z,a.w))
			plano.set_custom(1,Color(b.x,b.y,b.z,b.w))
			plano.set_color(Color(.48,.35,.57+rng.randf_range(-.12,.12)))
			plano.set_normal(Vector3.UP)
			plano.add_vertex(p)
			if x<r and z<r:
				var i := (z+r)*(r*2+1)+x+r
				for indice: int in [i,i+1,i+2*r+1,i+2*r+1,i+1,i+2*r+2]:
					plano.add_index(indice)
			if maxi(absi(x),absi(z))==r-1 and not bosque.exclusion.has(k):
				for n in 3:
					var h := p+Vector3(rng.randf_range(-.25,.25),0,rng.randf_range(-.25,.25))
					borde.vara(h,h+Vector3(.08,rng.randf_range(.14,.39),.06),.065,0.,Color("97975a"),3)
	for lado in 4:
		for x in range(-r,r):
			var u := Vector3(x,0,r)*(.955 if x==-r else 1.)
			var v := Vector3(x+1,0,r)*(.955 if x==r-1 else 1.)
			u = u.rotated(Vector3.UP,PI*.5*lado)
			v = v.rotated(Vector3.UP,PI*.5*lado)
			for i in 3:
				var tinte: Color = [Color("677044"),Color("72573c"),Color("4f3b2c")][i]
				borde.cara(u-Vector3.UP*.44*i,v-Vector3.UP*.44*i,v-Vector3.UP*.44*(i+1),u-Vector3.UP*.44*(i+1),tinte.lightened(rng.randf()*.055))
	var base := MeshInstance3D.new()
	base.mesh = borde.malla()
	var mate := StandardMaterial3D.new()
	mate.vertex_color_use_as_albedo = true
	mate.vertex_color_is_srgb = true
	mate.roughness = 1.0
	mate.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mate.cull_mode = BaseMaterial3D.CULL_DISABLED
	base.material_override = mate
	modelo.add_child(base)
	var corte := MeshInstance3D.new()
	corte.mesh = plano.commit()
	suelo.material.shader = preload("res://rendering/shaders/suelo.gdshader")
	if str(d.get("clase", "")) == "pav" and str(d.get("tipo", "")) != "quitar":
		var pav_muestra := {}
		for pz in range(-r - 1, r + 2):
			for px in range(-r - 1, r + 2):
				pav_muestra[Vector2i(px, pz)] = str(d.tipo)
		suelo.actualizar_pavimentos(pav_muestra)
	corte.material_override = suelo.material
	modelo.add_child(corte)
	suelo.free()
	bosque.free()
