extends SceneTree
## Validación geométrica, de rareza, determinismo y galerías visuales de los 59 modelos.
const Transito = preload("res://simulation/vehicles/transito.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")
const Flota = preload("res://rendering/circulacion.gd")
const CARPETA := "res://.local/vehiculos/galerias/"
var fallos := 0

func exigir(ok: bool, msg: String) -> void:
	if not ok:
		fallos += 1
		push_error(msg)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _foto(nombre: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	exigir(img.save_png(CARPETA+nombre+".png")==OK,"No se pudo guardar "+nombre)

func _tris(m: ArrayMesh) -> int:
	if m.get_surface_count()==0:
		return 0
	var arr := m.surface_get_arrays(0)
	if arr[Mesh.ARRAY_INDEX]:
		return arr[Mesh.ARRAY_INDEX].size()/3
	return arr[Mesh.ARRAY_VERTEX].size()/3

func _ejecutar() -> void:
	var taller := Taller.new()
	var total := Cat.todos().size()
	exigir(total==Transito.CANTIDAD_TIPOS,"cantidad catalogo == CANTIDAD_TIPOS")
	var max_tris_civil := 0
	var max_tris_pesado := 0
	for i in total:
		var def := Cat.obtener(i)
		var m1 := taller.modelo(i,101)
		var m2 := taller.modelo(i,101)
		exigir(m1==m2,"determinismo cache tipo %d"%i)
		var tris := _tris(m1)
		var caja := m1.get_aabb()
		exigir(m1.get_surface_count()==1,"superficie unica tipo %d"%i)
		exigir(tris>100,"triangulos insuficientes tipo %d: %d"%[i,tris])
		exigir(absf(caja.position.y)<.055,"apoyo ruedas tipo %d y=%.4f"%[i,caja.position.y])
		exigir(caja.size.z>=def.largo-.25 and caja.size.z<=def.largo+.85,"largo tipo %d z=%.2f vs %.2f"%[i,caja.size.z,def.largo])
		if def.pesado:
			max_tris_pesado = maxi(max_tris_pesado,tris)
			exigir(tris<=4800,"presupuesto pesado tipo %d: %d"%[i,tris])
		else:
			max_tris_civil = maxi(max_tris_civil,tris)
			exigir(tris<=2800,"presupuesto civil tipo %d: %d"%[i,tris])
	print("CATALOGO_59 tris_max_civil=%d tris_max_pesado=%d cache=%d"%[max_tris_civil,max_tris_pesado,Taller.tamano_cache()])

	# Verificar distribución ponderada y exclusión de emergencias / transporte público.
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var counts := {}
	var n_muestras := 4000
	for k in n_muestras:
		var id := Cat.elegir_ponderado(rng)
		var d := Cat.obtener(id)
		exigir(d.trafico,"modelo no apto salio en trafico civil: %d %s"%[id,d.nombre])
		exigir(d.familia not in ["emergencias","transporte"],"emergencia/transporte en pool civil: %s"%d.nombre)
		counts[d.rareza_cat] = int(counts.get(d.rareza_cat,0))+1
	var pct_cot := float(counts.get("cotidianos",0))/n_muestras*100.
	var pct_tod := float(counts.get("todoterrenos",0))/n_muestras*100.
	var pct_com := float(counts.get("comerciales",0))/n_muestras*100.
	var pct_dep := float(counts.get("deportivos",0))/n_muestras*100.
	print("RAREZA cotidianos=%.1f%% todoterrenos=%.1f%% comerciales=%.1f%% deportivos=%.1f%%"%[pct_cot,pct_tod,pct_com,pct_dep])
	exigir(pct_cot>48. and pct_cot<62.,"porcentaje cotidianos")
	exigir(pct_tod>14. and pct_tod<26.,"porcentaje todoterrenos")
	exigir(pct_com>10. and pct_com<21.,"porcentaje comerciales")
	exigir(pct_dep>0.3 and pct_dep<2.5,"porcentaje deportivos")

	# Identificación: sólo las referencias verificables muestran nombre real.
	var con_real := 0
	for i in total:
		var d := Cat.obtener(i)
		exigir(Cat.nombre_visible(d).length()>0,"nombre visible tipo %d"%i)
		exigir(Cat.etiqueta(i).contains(Cat.categoria(d)),"etiqueta sin categoría %d"%i)
		if str(d.get("real","")).length()>0:
			con_real += 1
			exigir(str(d.ref).begins_with("ref."),"nombre real sin referencia %d"%i)
	exigir(con_real==Cat.REALES.size(),"referencias reales cargadas")
	exigir(Cat.etiqueta(14).begins_with("Nissan Skyline GT-R R34"),"nombre real R34")
	exigir(Cat.etiqueta(5)=="Camión · Base","etiqueta ficticia base")

	if DisplayServer.get_name()=="headless":
		if fallos==0:
			print("CATALOGO_59_OK headless")
		quit(fallos)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	root.size = Vector2i(1440,810)
	var flota_mat := ShaderMaterial.new()
	flota_mat.shader = preload("res://rendering/shaders/chapa.gdshader")
	var escena := Node3D.new()
	root.add_child(escena)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("525c53")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d8dde4")
	env.environment.ambient_light_energy = .58
	escena.add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48,-36,0)
	sol.light_energy = 1.05
	sol.shadow_enabled = true
	escena.add_child(sol)
	var suelo := MeshInstance3D.new()
	var plano := BoxMesh.new()
	plano.size = Vector3(68,.2,48)
	suelo.mesh = plano
	suelo.position.y = -.1
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("3c3d40")
	ms.roughness = .92
	suelo.material_override = ms
	escena.add_child(suelo)
	var contenedor := Node3D.new()
	escena.add_child(contenedor)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	escena.add_child(cam)
	cam.current = true

	# Galerías por cada familia (cercana 3/4 + aérea real 50°).
	for fam: String in Cat.FAMILIAS:
		for n in contenedor.get_children():
			n.free()
		var lista := Cat.por_familia(fam)
		var cols := mini(7,lista.size())
		var rows := ceili(float(lista.size())/cols)
		var sep_x := 3.9 if fam not in ["industriales","transporte"] else 4.5
		var sep_z := 11.5 if fam=="industriales" else (16.0 if fam=="transporte" else 9.0)
		for idx in lista.size():
			var d := lista[idx]
			var v := Var.resolver(d,77+idx*11)
			var nodo := MeshInstance3D.new()
			nodo.mesh = taller.modelo(d.id,77+idx*11)
			nodo.material_override = flota_mat
			if v.usar_tinte:
				nodo.set_instance_shader_parameter("usar_tinte",1.)
				nodo.set_instance_shader_parameter("tinte_chapa",v.pintura)
				nodo.set_instance_shader_parameter("desgaste",v.desgaste)
			nodo.position = Vector3(((idx%cols)-(cols-1)*.5)*sep_x,0,((idx/cols)-(rows-1)*.5)*sep_z)
			nodo.rotation.y = PI
			contenedor.add_child(nodo)
		var zoom_c := maxf(16.,cols*(2.9 if fam in ["industriales","transporte"] else 2.5))
		cam.size = zoom_c*(1.35 if rows>1 else 1.0)
		cam.look_at_from_position(Vector3(-18,16,28),Vector3(0,.9,0))
		await _foto(fam+"_cerca")
		var ang := deg_to_rad(50.)
		cam.size = zoom_c*(1.45 if rows>1 else 1.05)
		cam.look_at_from_position(Vector3(0,sin(ang)*46,cos(ang)*46),Vector3(0,.5,0))
		await _foto(fam+"_aerea_50")

	# Escena extra: desgaste/condición (0..3) en un mismo modelo clásico.
	for n in contenedor.get_children():
		n.free()
	for cond in 4:
		var ov := {"condicion":cond,"color":Color("7a9488")}
		var nodo := MeshInstance3D.new()
		nodo.mesh = taller.modelo(53,5,ov)
		nodo.material_override = flota_mat
		nodo.set_instance_shader_parameter("usar_tinte",1.)
		nodo.set_instance_shader_parameter("tinte_chapa",Color("7a9488"))
		nodo.set_instance_shader_parameter("desgaste",[0.,.16,.36,.62][cond])
		nodo.position = Vector3((cond-1.5)*3.4,0,0)
		nodo.rotation.y = PI*.85
		contenedor.add_child(nodo)
	cam.size = 9.5
	cam.look_at_from_position(Vector3(-9,7,18),Vector3(0,.8,0))
	await _foto("condiciones_desgaste")

	if fallos==0:
		print("CATALOGO_59_OK grafica")
	quit(fallos)
