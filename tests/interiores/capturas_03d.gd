extends SceneTree
## Generador de las 13 capturas reales del motor Godot (Vulkan Forward+ 1280x720) + galería offline HTML
## para el Sprint 03D (Sección 22):
##   01. NPC controlado en tercera persona
##   02. NPC controlado en primera persona
##   03. Persona entrando en vivienda
##   04. Living
##   05. Cocina
##   06. Dormitorio
##   07. Baño
##   08. Segundo piso
##   09. Escalera
##   10. Vista isométrica interior
##   11. Persona sentada
##   12. Persona conduciendo
##   13. Interiores de noche

const Barrio03DEscena := preload("res://scenes/laboratories/interiores/BarrioInteriores03D.tscn")
const GeneradorInteriorScript := preload("res://world/interiores_v1/generador_distribucion_interior.gd")
const DIR_CAPTURAS := "res://captures/03d_interiores"


func _initialize() -> void:
	call_deferred("_ejecutar")


func _esperar_render(cuadros: int = 14) -> void:
	for _i in cuadros:
		await physics_frame
		await process_frame
	await RenderingServer.frame_post_draw


func _guardar_png(archivo: String) -> String:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var ruta_abs := ProjectSettings.globalize_path(DIR_CAPTURAS + "/" + archivo)
	img.save_png(ruta_abs)
	print("CAPTURA_03D_OK -> %s (%dx%d)" % [archivo, img.get_width(), img.get_height()])
	return archivo


func _posicionar_personaje_y_camara(
	gestor_ctrl: Node,
	cid: int,
	pos_mundo: Vector3,
	dir_mundo: Vector3,
	pitch_rad: float = -0.18,
	dist_cam: float = 3.2
) -> void:
	var ctrl: CharacterBody3D = gestor_ctrl.get("controlador")
	var cam_p: Node3D = gestor_ctrl.get("camara_personaje")
	var adapt: RefCounted = gestor_ctrl.get("adaptador")
	var d_xz := Vector3(dir_mundo.x, 0.0, dir_mundo.z)
	if d_xz.length_squared() < 0.001:
		d_xz = Vector3(0.0, 0.0, -1.0)
	d_xz = d_xz.normalized()

	ctrl.call("establecer_activo", true, pos_mundo, d_xz, float(ctrl.get("altura_personaje")))
	adapt.call("actualizar_control_manual", cid, pos_mundo, Vector3.ZERO, d_xz, &"quieto")
	var vis: Node3D = adapt.call("obtener_visual_ciudadano", cid)
	if vis != null:
		var dir_l := vis.global_transform.basis.inverse() * d_xz
		var yaw_v := atan2(-dir_l.x, -dir_l.z)
		vis.set("_yaw_actual", yaw_v)
		vis.set("_giro_inicializado", true)
		var hv: Variant = vis.get("_visual")
		if hv is Node3D:
			(hv as Node3D).rotation.y = yaw_v

	cam_p.set("distancia_deseada", dist_cam)
	cam_p.set("_distancia_efectiva", dist_cam)
	cam_p.set("yaw", atan2(-d_xz.x, -d_xz.z))
	cam_p.set("pitch", pitch_rad)


func _apuntar_camara_libre_en_habitacion(cam_p: Node3D, desde_mundo: Vector3, mirar_a_mundo: Vector3, fov_deg: float = 68.0) -> void:
	var cam3d: Camera3D = cam_p.get("camara")
	cam_p.set("modo", 0) # Modo.INACTIVA para que no sobrescriba la pose fotográfica del cuarto
	cam3d.fov = fov_deg
	cam3d.make_current()
	cam3d.look_at_from_position(desde_mundo, mirar_a_mundo, Vector3.UP)


func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR_CAPTURAS))

	var barrio := Barrio03DEscena.instantiate()
	barrio.set("poblacion_inicial", 50)
	barrio.set("spawn_inmediato", true)
	root.add_child(barrio)
	await _esperar_render(30)

	var rural: Node = barrio.get("rural")
	var gestor_ctrl: Node = barrio.get("gestor_control")
	var gestor_int: Node = barrio.get("gestor_interiores")
	var adapt_pob: RefCounted = gestor_ctrl.get("adaptador")
	var ctrl_pers: CharacterBody3D = gestor_ctrl.get("controlador")
	var cam_pers: Node3D = gestor_ctrl.get("camara_personaje")

	var lista_c: Array = adapt_pob.call("listar_ciudadanos")
	var cid := int((lista_c[0] as Dictionary)["id"])
	gestor_ctrl.call("seleccionar_ciudadano", cid)
	gestor_ctrl.call("iniciar_control", cid, true)
	await _esperar_render(10)

	gestor_int.set("descarga_automatica", false)
	var eid_fam := int(barrio.call("buscar_o_crear_vivienda_por_tipologia", "familiar_1p"))
	var eid_2p := int(barrio.call("buscar_o_crear_vivienda_por_tipologia", "dos_pisos"))
	var viv_fam: Node3D = gestor_int.call("activar_edificio_inmediato", eid_fam)
	var viv_2p: Node3D = gestor_int.call("activar_edificio_inmediato", eid_2p)
	await _esperar_render(8)

	var dist_fam: Dictionary = viv_fam.get("distribucion")
	var pp_fam: Vector2 = dist_fam.get("puerta_principal_pos", Vector2(0.0, 4.5))
	var z_cerco_fam := float(dist_fam.get("cerco_z", pp_fam.y + 2.8))

	# 01. NPC controlado en tercera persona (sobre la vereda frente a la vivienda con ciudad viva)
	var p_vereda := viv_fam.global_transform * Vector3(pp_fam.x, 0.05, z_cerco_fam + 2.2)
	p_vereda.y = float(rural.mapa.altura(p_vereda.x, p_vereda.z))
	var p_casa_frente := viv_fam.global_transform * Vector3(pp_fam.x, p_vereda.y, pp_fam.y)
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_vereda, p_casa_frente - p_vereda, -0.18, 3.8)
	await _esperar_render(12)
	await _guardar_png("01_tercera_persona.png")

	# 02. NPC controlado en primera persona
	gestor_ctrl.call("alternar_perspectiva")
	await _esperar_render(10)
	await _guardar_png("02_primera_persona.png")
	gestor_ctrl.call("alternar_perspectiva")
	await _esperar_render(6)

	# Abrir puertas de la vivienda familiar para recorrer habitaciones
	var puertas_fam: Dictionary = viv_fam.get("puertas_por_id")
	for pid: String in puertas_fam:
		(puertas_fam[pid] as Node3D).call("establecer_abierta", true, true)
	await _esperar_render(4)

	# 03. Persona entrando en vivienda
	var p_entrando := viv_fam.global_transform * Vector3(pp_fam.x, 0.08, pp_fam.y + 0.45)
	var dir_hacia_int := (-viv_fam.global_transform.basis.z).normalized()
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_entrando, dir_hacia_int, -0.14, 2.8)
	adapt_pob.call("actualizar_control_manual", cid, p_entrando, dir_hacia_int * 1.4, dir_hacia_int, &"caminar")
	await _esperar_render(10)
	await _guardar_png("03_entrando_vivienda.png")

	# Mapa de habitaciones de `viv_fam` por ID para encuadres interiores limpios
	var habs_fam_map: Dictionary = {}
	for h_f: Dictionary in (((dist_fam["plantas"] as Array)[0] as Dictionary)["habitaciones"] as Array):
		habs_fam_map[str(h_f["id"])] = h_f

	# 04. Living (encuadre desde la esquina interior trasera para que la hoja de la puerta principal no tape el sofá)
	var r_liv: Rect2 = (habs_fam_map["p0_living"] as Dictionary)["rect"]
	var c_liv := r_liv.get_center()
	var p_npc_liv := viv_fam.global_transform * Vector3(c_liv.x + 0.55, 0.09, c_liv.y + 0.25)
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_npc_liv, -viv_fam.global_transform.basis.x, -0.12, 2.2)
	_apuntar_camara_libre_en_habitacion(
		cam_pers,
		viv_fam.global_transform * Vector3(r_liv.end.x - 0.36, 1.82, r_liv.position.y + 0.42),
		viv_fam.global_transform * Vector3(r_liv.position.x + 0.85, 0.72, c_liv.y + 0.35),
		68.0
	)
	await _esperar_render(10)
	await _guardar_png("04_living.png")

	# 05. Cocina
	var r_coc: Rect2 = (habs_fam_map["p0_cocina_com"] as Dictionary)["rect"]
	var c_coc := r_coc.get_center()
	var p_npc_coc := viv_fam.global_transform * Vector3(c_coc.x - 0.25, 0.09, c_coc.y)
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_npc_coc, viv_fam.global_transform.basis.x, -0.12, 2.2)
	_apuntar_camara_libre_en_habitacion(
		cam_pers,
		viv_fam.global_transform * Vector3(r_coc.position.x + 0.35, 1.85, r_coc.position.y + 0.35),
		viv_fam.global_transform * Vector3(r_coc.end.x - 0.6, 0.85, c_coc.y + 0.3),
		68.0
	)
	await _esperar_render(10)
	await _guardar_png("05_cocina.png")

	# 06. Dormitorio
	var r_dorm: Rect2 = (habs_fam_map["p0_dorm1"] as Dictionary)["rect"]
	var c_dorm := r_dorm.get_center()
	# Encender luz del dormitorio para lectura clara
	for lid_f: String in (viv_fam.get("luces_por_id") as Dictionary):
		viv_fam.call("establecer_luz", lid_f, true)
	var p_npc_dorm := viv_fam.global_transform * Vector3(c_dorm.x + 0.55, 0.09, c_dorm.y + 0.35)
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_npc_dorm, -viv_fam.global_transform.basis.z, -0.12, 2.0)
	_apuntar_camara_libre_en_habitacion(
		cam_pers,
		viv_fam.global_transform * Vector3(r_dorm.end.x - 0.32, 1.88, r_dorm.end.y - 0.32),
		viv_fam.global_transform * Vector3(r_dorm.position.x + 0.9, 0.65, r_dorm.position.y + 0.9),
		68.0
	)
	await _esperar_render(10)
	await _guardar_png("06_dormitorio.png")

	# 07. Baño
	var r_bano: Rect2 = (habs_fam_map["p0_bano"] as Dictionary)["rect"]
	var c_bano := r_bano.get_center()
	var p_npc_bano := viv_fam.global_transform * Vector3(c_bano.x - 0.25, 0.09, c_bano.y + 0.45)
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_npc_bano, -viv_fam.global_transform.basis.z, -0.12, 1.8)
	_apuntar_camara_libre_en_habitacion(
		cam_pers,
		viv_fam.global_transform * Vector3(r_bano.position.x + 0.32, 1.92, r_bano.end.y - 0.28),
		viv_fam.global_transform * Vector3(r_bano.end.x - 0.55, 0.72, r_bano.position.y + 0.65),
		70.0
	)
	await _esperar_render(10)
	await _guardar_png("07_bano.png")

	# 11. Persona sentada (en silla de comedor/living)
	cam_pers.set("modo", 2) # Modo.TERCERA_PERSONA
	var silla_nodo: Node3D = null
	for mb_f: Dictionary in (viv_fam.get("muebles_instanciados") as Array):
		var cid_cap := String(mb_f["catalogo_id"])
		var inst_cap := String(mb_f.get("instancia_id", ""))
		if cid_cap.begins_with("silla_") or cid_cap.begins_with("sillon_") or cid_cap == "butaca_01":
			silla_nodo = mb_f["nodo"]
			if inst_cap.ends_with("silla_living"):
				break
	var dir_silla := (-silla_nodo.global_transform.basis.z).normalized()
	var pos_frente_s := silla_nodo.global_position + dir_silla * 0.58
	_posicionar_personaje_y_camara(gestor_ctrl, cid, pos_frente_s, -dir_silla, -0.15, 2.2)
	await _esperar_render(3)
	gestor_ctrl.call("intentar_interaccion")
	await _esperar_render(6)
	_apuntar_camara_libre_en_habitacion(
		cam_pers,
		silla_nodo.global_position + dir_silla * 1.95 + silla_nodo.global_transform.basis.x * 1.15 + Vector3(0.0, 1.35, 0.0),
		silla_nodo.global_position + Vector3(0.0, 0.72, 0.0),
		60.0
	)
	await _esperar_render(10)
	await _guardar_png("11_persona_sentada.png")
	gestor_ctrl.call("intentar_interaccion") # Levantarse
	cam_pers.set("modo", 2)
	await _esperar_render(4)

	# 09. Escalera y 08. Segundo piso (en `viv_2p`)
	var puertas_2p: Dictionary = viv_2p.get("puertas_por_id")
	for pid2: String in puertas_2p:
		(puertas_2p[pid2] as Node3D).call("establecer_abierta", true, true)
	for lid2: String in (viv_2p.get("luces_por_id") as Dictionary):
		viv_2p.call("establecer_luz", lid2, true)

	var esc_2p: Node3D = (viv_2p.get("escaleras_instanciadas") as Array)[0]
	var p_mitad_esc := esc_2p.global_transform * Vector3(0.0, 1.35, 0.15)
	var dir_subir := (-esc_2p.global_transform.basis.z).normalized()
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_mitad_esc, dir_subir, -0.15, 2.4)
	adapt_pob.call("actualizar_control_manual", cid, p_mitad_esc, dir_subir * 1.3, dir_subir, &"caminar")
	_apuntar_camara_libre_en_habitacion(
		cam_pers,
		esc_2p.global_transform * Vector3(-1.15, 1.95, 2.55),
		esc_2p.global_transform * Vector3(0.0, 1.55, -0.50),
		68.0
	)
	await _esperar_render(10)
	await _guardar_png("09_escalera.png")

	# 08. Segundo piso (cámara estrictamente dentro del dormitorio superior)
	var dist_2p: Dictionary = viv_2p.get("distribucion")
	var pl1_2p: Dictionary = (dist_2p["plantas"] as Array)[1]
	var r_dorm_pa: Rect2 = ((pl1_2p["habitaciones"] as Array)[1] as Dictionary)["rect"]
	var c_dpa := r_dorm_pa.get_center()
	var y_pa := GeneradorInteriorScript.ALTURA_PISO_1
	var p_npc_pa := viv_2p.global_transform * Vector3(c_dpa.x + 0.45, y_pa + 0.02, c_dpa.y + 0.30)
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_npc_pa, -viv_2p.global_transform.basis.z, -0.14, 2.3)
	_apuntar_camara_libre_en_habitacion(
		cam_pers,
		viv_2p.global_transform * Vector3(r_dorm_pa.end.x - 0.34, y_pa + 1.85, r_dorm_pa.end.y - 0.34),
		viv_2p.global_transform * Vector3(r_dorm_pa.position.x + 0.90, y_pa + 0.68, r_dorm_pa.position.y + 0.95),
		68.0
	)
	await _esperar_render(10)
	await _guardar_png("08_segundo_piso.png")

	# 12. Persona conduciendo
	cam_pers.set("modo", 2)
	var coches_vis: Array = rural.flota.coches
	var coches_sim: Array = rural.trafico.flota
	for i_c in mini(coches_vis.size(), coches_sim.size()):
		var nv: Variant = coches_vis[i_c]
		var sv: Variant = coches_sim[i_c]
		var en_res_c := bool(rural.trafico.call("esta_en_reserva", i_c)) if rural.trafico.has_method("esta_en_reserva") else false
		if nv is Node3D and is_instance_valid(nv) and (nv as Node3D).visible and sv != null and not en_res_c:
			sv.velocidad = 0.0
			var n3 := nv as Node3D
			var p_auto := n3.global_position - n3.global_transform.basis.x.normalized() * 1.8
			p_auto.y = float(rural.mapa.altura(p_auto.x, p_auto.z))
			_posicionar_personaje_y_camara(gestor_ctrl, cid, p_auto, n3.global_position - p_auto, -0.15, 3.4)
			break
	await _esperar_render(4)
	gestor_ctrl.call("intentar_conducir_o_salir")
	await _esperar_render(16)
	await _guardar_png("12_persona_conduciendo.png")
	gestor_ctrl.call("intentar_conducir_o_salir")
	await _esperar_render(6)

	# 10. Vista isométrica interior (cámara original del Sandbox con corte de techo y paredes frontales)
	_posicionar_personaje_y_camara(gestor_ctrl, cid, p_npc_liv, viv_fam.global_transform.basis.x, -0.15, 3.2)
	gestor_ctrl.call("abandonar_control", true)
	await _esperar_render(6)
	gestor_int.call("actualizar_contexto_camara", viv_fam.global_position, true, false)
	gestor_int.call("inspeccionar_edificio", eid_fam)
	barrio.call("_enfocar_camara_isometrica_en_edificio", eid_fam, 21.0)
	await _esperar_render(14)
	await _guardar_png("10_vista_isometrica_interior.png")

	# 13. Interiores de noche (hora nocturna 22:00 + iluminación interior local cálida)
	rural.set("hora_temporal", 22.0)
	rural.set("hora", 4)
	if rural.has_method("iluminar"):
		rural.call("iluminar")
	if rural.has_method("_solar"):
		rural.call("_solar")
	if rural.has_method("actualizar_faros"):
		rural.call("actualizar_faros")
	for lid_n: String in (viv_fam.get("luces_por_id") as Dictionary):
		viv_fam.call("establecer_luz", lid_n, true)
	gestor_int.call("inspeccionar_edificio", eid_fam)
	barrio.call("_enfocar_camara_isometrica_en_edificio", eid_fam, 21.0)
	await _esperar_render(18)
	await _guardar_png("13_interiores_noche.png")

	_escribir_galeria_html()
	barrio.queue_free()
	await _esperar_render(4)
	print("CAPTURAS_03D_COMPLETADAS")
	quit(0)


func _escribir_galeria_html() -> void:
	var items := [
		["01_tercera_persona.png", "01 · NPC controlado en tercera persona"],
		["02_primera_persona.png", "02 · NPC controlado en primera persona"],
		["03_entrando_vivienda.png", "03 · Persona entrando en vivienda"],
		["04_living.png", "04 · Living amueblado"],
		["05_cocina.png", "05 · Cocina y comedor"],
		["06_dormitorio.png", "06 · Dormitorio principal"],
		["07_bano.png", "07 · Baño equipado"],
		["08_segundo_piso.png", "08 · Segundo piso"],
		["09_escalera.png", "09 · Escalera funcional y hueco de entrepiso"],
		["10_vista_isometrica_interior.png", "10 · Vista isométrica interior (corte de techo y muros)"],
		["11_persona_sentada.png", "11 · Persona sentada con reserva de asiento"],
		["12_persona_conduciendo.png", "12 · Conducción vehicular desde NPC"],
		["13_interiores_noche.png", "13 · Interiores iluminados de noche"],
	]
	var tarjetas := ""
	for it: Array in items:
		tarjetas += "<div class='card'><img src='%s' alt='%s'/><div class='cap'>%s</div></div>\n" % [it[0], it[1], it[1]]

	var html := """<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8"/>
<title>UNSCRIPTED · Sprint 03D — Galería de Capturas Reales</title>
<style>
body { background:#111317; color:#e7ecf2; font-family:Segoe UI,system-ui,sans-serif; margin:24px; }
h1 { font-size:22px; color:#63e2f7; margin-bottom:6px; }
p { color:#9aa4b2; font-size:14px; margin-top:0; }
.grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(420px,1fr)); gap:18px; margin-top:18px; }
.card { background:#1a1e24; border:1px solid #2b323d; border-radius:8px; overflow:hidden; }
.card img { width:100%%; display:block; }
.cap { padding:10px 14px; font-size:13px; color:#dce3ec; }
</style>
</head>
<body>
<h1>UNSCRIPTED · Sprint 03D — Control Directo de Ciudadanos e Interiores Funcionales</h1>
<p>Capturas reales generadas directamente desde Godot 4.8 (Vulkan Forward+ 1280x720) sobre el Barrio Real con Humanos V1.1.</p>
<div class="grid">
%s
</div>
</body>
</html>
""" % tarjetas

	var ruta_html := ProjectSettings.globalize_path(DIR_CAPTURAS + "/galeria.html")
	var f := FileAccess.open(ruta_html, FileAccess.WRITE)
	if f != null:
		f.store_string(html)
		f.close()
