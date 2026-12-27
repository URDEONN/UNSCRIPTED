extends SceneTree
## Benchmark D2: N instancias de infraestructura mixta en escena real.
## Mide FPS, tiempo de frame, triangulos y draw calls via monitores.
## Uso: godot --path . --resolution 1280x720 --rendering-method forward_plus \
##   --script res://tests/infraestructura_procedural/benchmark.gd -- n=100 frames=240

const Catalogo = preload("res://world/infraestructura_procedural/catalogo.gd")
const Mat = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")

var _escena: Node3D = null
var _opciones := {}


func _initialize() -> void:
	for par in OS.get_cmdline_user_args():
		var d := par.split("=", true, 1)
		if d.size() == 2:
			_opciones[d[0]] = d[1]
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Se necesita ventana con renderizado")
		quit(1)
		return
	var n := int(_opciones.get("n", "100"))
	var frames := int(_opciones.get("frames", "240"))
	var lod := int(_opciones.get("lod", "1"))
	_escena = Node3D.new()
	root.add_child(_escena)
	# Suelo.
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(200, 200)
	suelo.mesh = plano
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6f7a72")
	mat.roughness = 0.95
	suelo.material_override = mat
	_escena.add_child(suelo)
	# Luz.
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, -30, 0)
	sol.light_energy = 1.1
	_escena.add_child(sol)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("87a8c8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8c8d8")
	e.ambient_light_energy = 0.6
	env.environment = e
	_escena.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 55
	cam.look_at_from_position(Vector3(0, 18, 26), Vector3(0, 1, 0), Vector3.UP)
	_escena.add_child(cam)
	cam.current = true
	# Instancias: grilla con separacion segun tamano maximo.
	var ids := Catalogo.ids()
	var cols := ceili(sqrt(n))
	var sep := 6.0
	var tris_total := 0
	var meshes_usados := {}
	for i in n:
		var id: String = ids[i % ids.size()]
		var info := Catalogo.info(id)
		var res := Catalogo.construir(id, (i / ids.size()) % 4 + 1, lod, true, 4000)
		var holder := Node3D.new()
		var col := i % cols
		var fila := i / cols
		holder.position = Vector3((col - (cols - 1) * 0.5) * sep, 0, (fila - (cols - 1) * 0.5) * sep)
		_escena.add_child(holder)
		var m := MeshInstance3D.new()
		m.mesh = res.malla
		m.material_override = Mat.material()
		holder.add_child(m)
		if res.get("emisiva") != null and res.emisiva.get_surface_count() > 0:
			var em := MeshInstance3D.new()
			em.mesh = res.emisiva
			em.material_override = res.get("material_emisivo")
			holder.add_child(em)
		var clave := "%s:%d" % [id, lod]
		if not meshes_usados.has(clave):
			meshes_usados[clave] = true
			tris_total += Catalogo.triangulos(id, lod)
	# Calentamiento.
	for i in 30:
		await process_frame
	# Medicion.
	var t0 := Time.get_ticks_msec()
	var frames_ok := 0
	for i in frames:
		await process_frame
		frames_ok += 1
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	var fps := frames_ok / dt
	var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC)
	var line := "BENCH n=%d lod=%d frames=%d fps=%.1f ms=%.2f draw_calls=%d prims=%d mem_MB=%.0f tris_unicos=%d modelos_unicos=%d" % [
		n, lod, frames_ok, fps, dt * 1000.0 / frames_ok, draw_calls, prims, mem / 1048576.0, tris_total, meshes_usados.size()]
	print(line)
	var dir := "res://captures/infraestructura"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open("%s/benchmark_d2.txt" % dir, FileAccess.WRITE)
	f.store_string(line + "\n")
	f.close()
	quit(0)
