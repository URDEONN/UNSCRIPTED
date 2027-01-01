extends Node
## Envoltorio jugable del Barrio REAL de UNSCRIPTED para el Sprint 03D:
## Control Directo de Ciudadanos e Interiores Funcionales.
## Instancia `res://scenes/main/rural.tscn` intacta (terreno, vegetación, vías, veredas, semáforos,
## viviendas procedurales, viviendas personalizadas 02E, vehículos reales, conducción, ciclo día/noche,
## constructor B y persistencia) y compone encima:
##   1. `IntegradorMultitudes` + `PanelMultitudes` (Humanos V1.1 de Codex caminando en vivo).
##   2. `GestorInteriores` (interiores 3D bajo demanda, puertas, ventanas, escaleras, visibilidad y 02E).
##   3. `SistemaInteraccion` (interacciones contextuales `[E]` con prioridades y reservas).
##   4. `GestorControlCiudadano` (selección, ficha, transición V, 3ª/1ª persona y conducción F).
##   5. `HudControlCiudadano` (interfaz discreta coherente con UNSCRIPTED).

const RuralEscena := preload("res://scenes/main/rural.tscn")
const IntegradorMultitudesScript := preload("res://simulation/peatones/integrador_multitudes.gd")
const PanelMultitudesScript := preload("res://rendering/diagnostico_peatonal/panel_multitudes.gd")
const GestorInterioresScript := preload("res://world/interiores_v1/gestor_interiores.gd")
const SistemaInteraccionScript := preload("res://simulation/interacciones/sistema_interaccion.gd")
const GestorControlScript := preload("res://simulation/control_ciudadano/gestor_control_ciudadano.gd")
const HudControlScript := preload("res://ui/control_ciudadano/hud_control_ciudadano.gd")
const GeneradorInteriorScript := preload("res://world/interiores_v1/generador_distribucion_interior.gd")
const CatalogoEdificios := preload("res://simulation/urbanismo/catalogo_edificios.gd")

var rural: Node = null
var integrador_multitudes: Node = null
var panel_multitudes: Node = null
var gestor_interiores: Node = null
var sistema_interaccion: Node = null
var gestor_control: Node = null
var hud_control: CanvasLayer = null

var poblacion_inicial: int = 50
var modo_03d: String = "barrio"
var spawn_inmediato: bool = false
var noche_inicial: bool = false
var listo_03d: bool = false


func _ready() -> void:
	_leer_args_cli()
	rural = RuralEscena.instantiate()
	rural.set("barrio", true)
	rural.set("integracion", true)
	add_child(rural)

	call_deferred("_montar_sistemas_03d")


func _montar_sistemas_03d() -> void:
	if rural == null:
		return

	var ciudad: Variant = rural.editor.ciudad if ("editor" in rural and rural.editor != null) else null
	if ciudad != null and ciudad.mobiliario.is_empty() and rural.has_method("_equipar_recorrido"):
		rural.call("_equipar_recorrido")
		if "obras" in rural.editor and rural.editor.obras != null:
			rural.editor.obras.refrescar()

	if noche_inicial and rural.has_method("iluminar"):
		rural.set("hora", 4)
		rural.call("iluminar")

	# 1. Multitudes de Humanos V1.1
	integrador_multitudes = IntegradorMultitudesScript.new()
	integrador_multitudes.name = "IntegradorMultitudes03D"
	add_child(integrador_multitudes)
	integrador_multitudes.call("vincular_mundo", rural, poblacion_inicial)
	if spawn_inmediato or modo_03d != "barrio":
		var gm: Node = integrador_multitudes.get("gestor")
		if gm != null:
			gm.call("establecer_poblacion", maxi(10, poblacion_inicial), true)

	panel_multitudes = PanelMultitudesScript.new()
	panel_multitudes.name = "PanelMultitudes03D"
	var capa_ui: Node = rural.get("interfaz") if "interfaz" in rural else self
	capa_ui.add_child(panel_multitudes)
	panel_multitudes.call("vincular", integrador_multitudes)

	# 2. Interiores funcionales bajo demanda
	gestor_interiores = GestorInterioresScript.new()
	gestor_interiores.name = "GestorInteriores03D"
	add_child(gestor_interiores)
	gestor_interiores.call("vincular_mundo", rural)

	# 3. Interacciones contextuales
	sistema_interaccion = SistemaInteraccionScript.new()
	sistema_interaccion.name = "SistemaInteraccion03D"
	add_child(sistema_interaccion)

	# 4. Control directo de ciudadanos
	gestor_control = GestorControlScript.new()
	gestor_control.name = "GestorControlCiudadano03D"
	add_child(gestor_control)
	gestor_control.call("vincular", rural, integrador_multitudes, gestor_interiores, sistema_interaccion)
	sistema_interaccion.call("vincular", gestor_interiores, gestor_control.get("adaptador"))

	# 5. HUD contextual 03D
	hud_control = HudControlScript.new()
	hud_control.name = "HudControlCiudadano03D"
	add_child(hud_control)
	hud_control.call("vincular", gestor_control, gestor_interiores, sistema_interaccion)

	_aplicar_modo_inicio()
	listo_03d = true
	print("BARRIO_03D_OK modo=%s poblacion=%d" % [modo_03d, poblacion_inicial])


func _aplicar_modo_inicio() -> void:
	match modo_03d:
		"barrio":
			pass
		"control":
			_iniciar_control_primer_ciudadano(false)
		"interiores":
			var eid_i := buscar_o_crear_vivienda_por_tipologia("familiar_1p")
			if eid_i > 0:
				gestor_interiores.call("inspeccionar_edificio", eid_i)
				_enfocar_camara_isometrica_en_edificio(eid_i, 23.0)
		"casa_pequena":
			var eid_p := buscar_o_crear_vivienda_por_tipologia("pequena_1p")
			_posicionar_npc_frente_a_edificio(eid_p, false)
		"casa_familiar":
			var eid_f := buscar_o_crear_vivienda_por_tipologia("familiar_1p")
			_posicionar_npc_frente_a_edificio(eid_f, false)
		"dos_pisos":
			var eid_2 := buscar_o_crear_vivienda_por_tipologia("dos_pisos")
			_posicionar_npc_frente_a_edificio(eid_2, false)
		"casa_personalizada":
			_configurar_escenario_casa_personalizada()
		"interacciones":
			var eid_int := buscar_o_crear_vivienda_por_tipologia("familiar_1p")
			_posicionar_npc_dentro_de_living(eid_int)
		"conduccion":
			_posicionar_npc_junto_a_vehiculo()


func buscar_o_crear_vivienda_por_tipologia(tipologia_deseada: String) -> int:
	if rural == null or not ("editor" in rural) or rural.editor == null:
		return -1
	var ciudad: Variant = rural.editor.ciudad
	if ciudad == null or not ("objetos" in ciudad):
		return -1
	var dur_obra := float(ciudad.get("duracion")) if "duracion" in ciudad else 0.0

	for o_v: Variant in (ciudad.objetos as Dictionary).values():
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		if str(o.get("clase", "")) != "obra":
			continue
		if dur_obra > 0.0 and float(o.get("tiempo", dur_obra)) < dur_obra - 0.01:
			continue
		var tipo := str(o.get("tipo", ""))
		if not CatalogoEdificios.es_vivienda(tipo):
			continue
		if GeneradorInteriorScript.clasificar_tipologia(tipo) == tipologia_deseada:
			return int(o.get("id", -1))

	# Si el barrio cargado no tenía esa tipología exacta, proponerla y confirmarla en un solar vacante.
	var tipo_respaldo := "R06"
	if tipologia_deseada == "familiar_1p":
		tipo_respaldo = "R02"
	elif tipologia_deseada == "dos_pisos":
		tipo_respaldo = "R04"

	for s_v: Variant in (ciudad.objetos as Dictionary).values():
		if s_v is Dictionary and str((s_v as Dictionary).get("clase", "")) == "solar" and not bool((s_v as Dictionary).get("edificio", false)):
			var prop: Dictionary = ciudad.proponer(tipo_respaldo, (s_v as Dictionary)["p"], 0.0)
			if ciudad.confirmar(prop):
				prop["tiempo"] = dur_obra
				ciudad.actualizar(prop)
				if "obras" in rural.editor and rural.editor.obras != null:
					rural.editor.obras.refrescar()
				return int(prop["id"])
	return -1


func _iniciar_control_primer_ciudadano(inmediato: bool) -> int:
	var adapt: RefCounted = gestor_control.get("adaptador")
	var lista: Array = adapt.call("listar_ciudadanos")
	if lista.is_empty():
		return -1
	var cid := int((lista[0] as Dictionary).get("id", 1))
	gestor_control.call("seleccionar_ciudadano", cid)
	gestor_control.call("iniciar_control", cid, inmediato)
	return cid


func _posicionar_npc_frente_a_edificio(edificio_id: int, abrir_accesos: bool) -> void:
	if edificio_id <= 0:
		_iniciar_control_primer_ciudadano(true)
		return
	var viv: Node3D = gestor_interiores.call("activar_edificio_inmediato", edificio_id)
	if viv == null:
		return
	var cid := _iniciar_control_primer_ciudadano(true)
	if cid <= 0:
		return

	var dist: Dictionary = viv.get("distribucion")
	var p_puerta: Vector2 = dist.get("puerta_principal_pos", Vector2(0.0, 3.5))
	var z_cerco := float(dist.get("cerco_z", p_puerta.y + 2.6))
	if abrir_accesos:
		var d_pt: Dictionary = viv.get("puertas_por_id")
		for pid: String in d_pt:
			var pn: Node3D = d_pt[pid]
			if pn != null and bool(pn.get("es_exterior")):
				pn.call("establecer_abierta", true, true)

	var pos_entrada := viv.global_transform * Vector3(p_puerta.x, 0.05, z_cerco + 1.15)
	if "mapa" in rural and rural.mapa != null:
		pos_entrada.y = float(rural.mapa.altura(pos_entrada.x, pos_entrada.z))
	var dir_hacia_casa := (viv.global_transform * Vector3(p_puerta.x, pos_entrada.y, p_puerta.y) - pos_entrada)
	dir_hacia_casa.y = 0.0
	if dir_hacia_casa.length_squared() < 0.001:
		dir_hacia_casa = Vector3.FORWARD
	dir_hacia_casa = dir_hacia_casa.normalized()

	var ctrl: Node3D = gestor_control.get("controlador")
	var cam_p: Node3D = gestor_control.get("camara_personaje")
	ctrl.call("establecer_activo", true, pos_entrada, dir_hacia_casa, float(ctrl.get("altura_personaje")))
	gestor_control.get("adaptador").call("actualizar_control_manual", cid, pos_entrada, Vector3.ZERO, dir_hacia_casa, &"quieto")
	cam_p.call("iniciar_entrada", null, pos_entrada, dir_hacia_casa, float(ctrl.get("altura_personaje")), gestor_control.get("adaptador").call("obtener_visual_ciudadano", cid), true)


func _posicionar_npc_dentro_de_living(edificio_id: int) -> void:
	if edificio_id <= 0:
		return
	var viv: Node3D = gestor_interiores.call("activar_edificio_inmediato", edificio_id)
	if viv == null:
		return
	var cid := _iniciar_control_primer_ciudadano(true)
	if cid <= 0:
		return

	var dist: Dictionary = viv.get("distribucion")
	var p_puerta: Vector2 = dist.get("puerta_principal_pos", Vector2(0.0, 3.5))
	var pos_living := viv.global_transform * Vector3(p_puerta.x, GeneradorInteriorScript.ALTURA_LOSA_PB + 0.02, p_puerta.y - 1.35)
	var dir_int := (-viv.global_transform.basis.z).normalized()
	dir_int.y = 0.0

	var ctrl: Node3D = gestor_control.get("controlador")
	var cam_p: Node3D = gestor_control.get("camara_personaje")
	ctrl.call("establecer_activo", true, pos_living, dir_int, float(ctrl.get("altura_personaje")))
	gestor_control.get("adaptador").call("actualizar_control_manual", cid, pos_living, Vector3.ZERO, dir_int, &"quieto")
	cam_p.call("iniciar_entrada", null, pos_living, dir_int, float(ctrl.get("altura_personaje")), gestor_control.get("adaptador").call("obtener_visual_ciudadano", cid), true)


func _configurar_escenario_casa_personalizada() -> void:
	var adapt_c: RefCounted = gestor_interiores.get("adaptador_personalizadas")
	var pos_solar := Vector3(-54.0, 0.0, 48.0)
	var info_c: Dictionary = adapt_c.call("crear_vivienda_personalizada_ejemplo", pos_solar, 0.0, false, "viv_03d_demo")
	var nodo_v: Node3D = info_c.get("nodo")
	var cid := _iniciar_control_primer_ciudadano(true)
	if cid <= 0 or nodo_v == null:
		return
	var pos_frente := nodo_v.global_transform * Vector3(-1.1, 0.14, 5.1)
	if "mapa" in rural and rural.mapa != null:
		pos_frente.y = float(rural.mapa.altura(pos_frente.x, pos_frente.z))
	var dir_c := Vector3(0.0, 0.0, -1.0)
	var ctrl: Node3D = gestor_control.get("controlador")
	var cam_p: Node3D = gestor_control.get("camara_personaje")
	ctrl.call("establecer_activo", true, pos_frente, dir_c, float(ctrl.get("altura_personaje")))
	gestor_control.get("adaptador").call("actualizar_control_manual", cid, pos_frente, Vector3.ZERO, dir_c, &"quieto")
	cam_p.call("iniciar_entrada", null, pos_frente, dir_c, float(ctrl.get("altura_personaje")), gestor_control.get("adaptador").call("obtener_visual_ciudadano", cid), true)


func _posicionar_npc_junto_a_vehiculo() -> void:
	var cid := _iniciar_control_primer_ciudadano(true)
	if cid <= 0 or not ("flota" in rural) or rural.flota == null:
		return
	var coches: Array = rural.flota.coches
	var sims: Array = rural.trafico.flota if ("trafico" in rural and rural.trafico != null) else []
	for i in mini(coches.size(), sims.size()):
		var n_v: Variant = coches[i]
		var s_v: Variant = sims[i]
		if not (n_v is Node3D) or not is_instance_valid(n_v) or not (n_v as Node3D).visible:
			continue
		if rural.trafico != null and rural.trafico.has_method("esta_en_reserva") and bool(rural.trafico.call("esta_en_reserva", i)):
			continue
		if s_v != null and "velocidad" in s_v:
			s_v.velocidad = 0.0
		var n3 := n_v as Node3D
		var pos_lado := n3.global_position - n3.global_transform.basis.x.normalized() * 1.85
		if "mapa" in rural and rural.mapa != null:
			pos_lado.y = float(rural.mapa.altura(pos_lado.x, pos_lado.z))
		var dir_hacia_auto := (n3.global_position - pos_lado)
		dir_hacia_auto.y = 0.0
		dir_hacia_auto = dir_hacia_auto.normalized()
		var ctrl: Node3D = gestor_control.get("controlador")
		var cam_p: Node3D = gestor_control.get("camara_personaje")
		ctrl.call("establecer_activo", true, pos_lado, dir_hacia_auto, float(ctrl.get("altura_personaje")))
		gestor_control.get("adaptador").call("actualizar_control_manual", cid, pos_lado, Vector3.ZERO, dir_hacia_auto, &"quieto")
		cam_p.call("iniciar_entrada", null, pos_lado, dir_hacia_auto, float(ctrl.get("altura_personaje")), gestor_control.get("adaptador").call("obtener_visual_ciudadano", cid), true)
		return


func _enfocar_camara_isometrica_en_edificio(edificio_id: int, zoom_size: float) -> void:
	var viv: Node3D = gestor_interiores.call("obtener_interior_activo", edificio_id)
	if viv == null or not ("camara" in rural) or rural.camara == null:
		return
	rural.camara.set("foco", viv.global_position)
	if "size" in rural.camara:
		rural.camara.set("size", zoom_size)
	if "objetivo" in rural.camara:
		rural.camara.set("objetivo", zoom_size)
	if rural.camara.has_method("actualizar"):
		rural.camara.call("actualizar")


func _leer_args_cli() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--poblacion="):
			poblacion_inicial = clampi(int(arg.substr("--poblacion=".length())), 0, 500)
		elif arg.begins_with("--modo-03d="):
			modo_03d = arg.substr("--modo-03d=".length()).strip_edges().to_lower()
		elif arg == "--spawn-inmediato":
			spawn_inmediato = true
		elif arg == "--noche":
			noche_inicial = true
