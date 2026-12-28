extends SceneTree
## Captura los 5 vehículos piloto (+ camión ID 5) dentro de la escena jugable rural.tscn
## usando la cámara perseguidora real en tercera persona (Vulkan Forward+).

const Rural = preload("res://scenes/main/rural.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

const OUT_DIR := "captures/vehiculos_v2/rural"
const PILOTOS := [0, 5, 14, 21, 24, 26, 41]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("ERROR: capturar_rural_pilotos.gd requiere Vulkan real")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	var juego: Rural = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	current_scene = juego
	juego.set_process(false)
	await process_frame
	await process_frame

	# Ocultar UI de menú si está abierta
	juego.visibilidad(false)

	var t := juego.trafico
	var fl := juego.flota
	var base_v := t.flota[0]
	var base_pose := t.pose(base_v, false)

	for pid: int in PILOTOS:
		# Cambiar temporalmente el tipo/variante visual del vehículo 0 en una copia de prueba
		var def := Cat.obtener(pid)
		var sem := 101 if pid != 14 else 101
		var ov := {"livery": "plateado_franjas"} if pid == 14 else {}
		var vi := Var.resolver(def, sem, ov)
		var viejo_tipo := base_v.tipo
		base_v.tipo = pid
		base_v.variante = sem
		# Regenerar solo la representación del coche 0 para esta prueba en rural.tscn
		var c0 := fl.coches[0]
		for ch in c0.get_children():
			ch.free()
		var n0 := MeshInstance3D.new()
		n0.name = "LOD0"
		n0.mesh = fl.taller.modelo(pid, sem, ov, 0)
		n0.material_override = fl.material
		fl._aplicar_params(n0, vi, 0)
		c0.layers = 0
		c0.add_child(n0)
		var cr := fl.taller.malla_cristal(pid, sem, ov)
		if cr != null:
			var cg := MeshInstance3D.new()
			cg.name = "Cristal0"
			cg.mesh = cr
			cg.material_override = fl.material_vidrio
			cg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cg.set_instance_shader_parameter("polarizado", float(vi.polarizado))
			n0.add_child(cg)
		c0.transform = base_pose
		c0.visible = true

		# Colocar cámara perseguidora real detrás del vehículo
		var aabb := n0.mesh.get_aabb()
		var cam := juego.perseguidora
		cam.iniciar(base_pose, aabb)
		var foco := base_pose.origin + Vector3.UP * cam.altura
		var dist := cam.distancia * 0.88
		var dir := (base_pose.basis.z * 0.94 + Vector3.UP * 0.34).normalized()
		cam.look_at_from_position(foco + dir * dist, foco, Vector3.UP)
		cam.make_current()
		juego.entorno.ajustar_camara(juego.ambiente, juego.mundo)

		for _i in 6:
			await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var fn := "rural_id%02d_%s.png" % [pid, str(def.forma)]
		img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + fn))
		print("RURAL_CAPTURA ", fn)
		base_v.tipo = viejo_tipo

	print("CAPTURA_RURAL_PILOTOS_OK")
	quit(0)
