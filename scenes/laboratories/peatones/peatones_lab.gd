extends Node3D
## Laboratorio Peatonal interactivo (Sprint 03A).
## Permite probar navegación peatonal sobre:
## 1) Barrio real 02E.4 (`Barrio.integrar`) sin modificar `scenes/main/`.
## 2) Escenario de laboratorio con curvas, cruces, semáforo, portón y paradero.
## Soporta argumentos CLI para capturas gráficas reales automatizadas.

const Comarca = preload("res://world/generation/comarca.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const AdaptadorPeatonal = preload("res://world/accesibilidad/adaptador_peatonal.gd")
const NavegacionPeatonal = preload("res://simulation/peatones/navegacion_peatonal.gd")
const AgentePeatonal = preload("res://simulation/peatones/agente_peatonal.gd")
const VisualizadorPeatonal = preload("res://rendering/diagnostico_peatonal/visualizador_peatonal.gd")
const Veredas = preload("res://world/urbanismo/veredas.gd")
const Demarcaciones = preload("res://world/urbanismo/demarcaciones.gd")
const Terreno = preload("res://world/terrain/superficie.gd")
const Obras = preload("res://world/urbanismo/obras.gd")

var mapa: Comarca
var ciudad: Ciudad
var adaptador: AdaptadorPeatonal = AdaptadorPeatonal.new()
var navegacion: NavegacionPeatonal
var visualizador: VisualizadorPeatonal

var terreno: Terreno
var veredas: Veredas
var demarcaciones: Demarcaciones
var _malla_edificios := MeshInstance3D.new()
var _malla_vias := ImmediateMesh.new()
var _mi_vias := MeshInstance3D.new()

var camara := Camera3D.new()
var _foco := Vector3(10.0, 0.0, 55.0)
var _distancia_cam := 78.0
var _yaw := -0.45
var _pitch := -0.78

var agentes: Array[AgentePeatonal] = []
var origen_sel := Vector3.INF
var destino_sel := Vector3.INF
var ruta_destacada := PackedVector3Array()
var modo_barrio := true
var obstaculo_temp_activo := false
var semaforo_verde_peatonal := true
var _rng := RandomNumberGenerator.new()

# HUD
var _capa_ui := CanvasLayer.new()
var _lbl_metricas := Label.new()
var _lbl_estado := Label.new()

# Soporte de capturas automatizadas
var _captura_salida := ""
var _captura_frames := 0
var _frames_transcurridos := 0
var _cerrar_tras_captura := false


func _ready() -> void:
	_rng.seed = 30301
	_leer_args_cli()
	_montar_escena_base()
	_montar_ui()
	_cargar_escenario(modo_barrio)
	_generar_agentes(25)


func _leer_args_cli() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg == "--modo-barrio" or arg == "--barrio":
			modo_barrio = true
		elif arg == "--modo-lab" or arg == "--lab":
			modo_barrio = false
		elif arg.begins_with("--captura-salida="):
			_captura_salida = arg.substr("--captura-salida=".length())
			_cerrar_tras_captura = true
			_captura_frames = 16
		elif arg.begins_with("--cerrar-tras="):
			_captura_frames = maxi(4, int(arg.substr("--cerrar-tras=".length())))
			_cerrar_tras_captura = true
		elif arg.begins_with("--vista="):
			var v := arg.substr("--vista=".length())
			if v == "cruce":
				_foco = Vector3(2.0, 0.0, 55.0)
				_distancia_cam = 34.0
				_yaw = -0.55
				_pitch = -0.68
			elif v == "panoramica":
				_foco = Vector3(10.0, 0.0, 58.0)
				_distancia_cam = 92.0
				_yaw = -0.35
				_pitch = -0.82


func _montar_escena_base() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.21, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.ambient_light_energy = 0.7
	we.environment = env
	add_child(we)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sol.light_energy = 1.25
	add_child(sol)

	camara.fov = 48.0
	camara.near = 0.3
	camara.far = 600.0
	add_child(camara)
	camara.make_current()
	_actualizar_camara()

	navegacion = NavegacionPeatonal.new()
	navegacion.name = "NavegacionPeatonal"
	add_child(navegacion)

	visualizador = VisualizadorPeatonal.new()
	visualizador.name = "VisualizadorPeatonal"
	add_child(visualizador)

	terreno = Terreno.new()
	add_child(terreno)

	veredas = Veredas.new()
	add_child(veredas)

	demarcaciones = Demarcaciones.new()
	add_child(demarcaciones)

	var mat_v := StandardMaterial3D.new()
	mat_v.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_v.vertex_color_use_as_albedo = true
	_mi_vias.mesh = _malla_vias
	_mi_vias.material_override = mat_v
	add_child(_mi_vias)

	var mat_e := StandardMaterial3D.new()
	mat_e.albedo_color = Color(0.74, 0.70, 0.64)
	_malla_edificios.material_override = mat_e
	add_child(_malla_edificios)


func _cargar_escenario(es_barrio: bool) -> void:
	modo_barrio = es_barrio
	mapa = Comarca.new(37127)
	ciudad = Ciudad.new(mapa)

	if es_barrio:
		Barrio.integrar(ciudad)
		# Equipar calle principal con paradero y semáforo en intersección principal para pruebas reales.
		if ciudad.vias.has(2):
			var v2: Dictionary = ciudad.vias[2]
			var eje: Curve2D = v2.curva
			var p_c := eje.sample_baked(minf(48.0, float(v2.largo) * 0.45))
			var dir := p_c.direction_to(eje.sample_baked(minf(49.0, float(v2.largo) * 0.45 + 1.0)))
			var lat := dir.orthogonal()
			ciudad.colocar_mobiliario("paradero", p_c + lat * (float(v2.calzada) * 0.5 + 1.8), ciudad.giro_hacia(-lat), 2, false)
		for n: Vector2i in ciudad.nodos:
			if (ciudad.nodos[n] as Dictionary).size() >= 2:
				ciudad.configurar_cruce(n, {"tipo": "semaforo", "fase_offset": 0.0})
				break
	else:
		# Escenario controlado de laboratorio (alejado de la ruta rural): recta + curva + intersección + paradero + viviendas.
		var v1 := ciudad.trazar(Vector2(-55, 55), Vector2(55, 55), "Calle")
		ciudad.confirmar(v1)
		var v2 := ciudad.trazar(Vector2(0, 22), Vector2(0, 100), "Calle")
		ciudad.confirmar(v2)
		var v3 := ciudad.trazar(Vector2(55, 55), Vector2(55, 100), "Calle", Vector2(85, 77))
		ciudad.confirmar(v3)
		for n: Vector2i in ciudad.nodos:
			ciudad.configurar_cruce(n, {"tipo": "semaforo", "fase_offset": 0.0})
		Barrio.repartir(ciudad, v1.id, ["R01", "R02", "C01", "R03"], 6)
		Barrio.repartir(ciudad, v2.id, ["R02", "R04"], 4)
		ciudad.colocar_mobiliario("paradero", Vector2(28, 60.2), ciudad.giro_hacia(Vector2(0, -1)), v1.id, false)
		_foco = Vector3(14.0, 0.0, 62.0)
		_distancia_cam = 78.0
		_actualizar_camara()

	terreno.construir(mapa)
	veredas.reconstruir(ciudad)
	demarcaciones.reconstruir(ciudad)
	_reconstruir_referencias_visuales()
	_reconstruir_navegacion()


func _reconstruir_referencias_visuales() -> void:
	# Dibujar siluetas ligeras de edificios para inspección visual clara de no-atravesamiento.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for o: Dictionary in ciudad.objetos.values():
		if str(o.get("clase", "")) != "obra":
			continue
		var p2: Vector2 = o.p
		var tam: Vector2 = o.tam
		var giro := float(o.giro)
		var y0 := ciudad.altura(p2)
		var h := 4.2
		var hx := tam.x * 0.5
		var hz := tam.y * 0.5
		var cs := [
			Vector2(-hx, -hz), Vector2(hx, -hz),
			Vector2(hx, hz), Vector2(-hx, hz),
		]
		var pts_b: Array[Vector3] = []
		var pts_t: Array[Vector3] = []
		for c_l: Vector2 in cs:
			var w := p2 + c_l.rotated(giro)
			pts_b.append(Vector3(w.x, y0, w.y))
			pts_t.append(Vector3(w.x, y0 + h, w.y))
		# Techo y paredes.
		_quad(st, pts_t[0], pts_t[1], pts_t[2], pts_t[3])
		for i in 4:
			var j := (i + 1) % 4
			_quad(st, pts_b[i], pts_b[j], pts_t[j], pts_t[i])
	st.generate_normals()
	_malla_edificios.mesh = st.commit()

	_malla_vias.clear_surfaces()
	_malla_vias.surface_begin(Mesh.PRIMITIVE_LINES)
	for vid: int in ciudad.vias:
		if vid <= 0:
			continue
		var v: Dictionary = ciudad.vias[vid]
		var c: Curve2D = v.curva
		var pts := c.get_baked_points()
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			_malla_vias.surface_set_color(Color(0.32, 0.34, 0.38))
			_malla_vias.surface_add_vertex(Vector3(a.x, ciudad.altura(a) + 0.08, a.y))
			_malla_vias.surface_set_color(Color(0.32, 0.34, 0.38))
			_malla_vias.surface_add_vertex(Vector3(b.x, ciudad.altura(b) + 0.08, b.y))
	_malla_vias.surface_end()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)


func _reconstruir_navegacion() -> void:
	var datos := adaptador.extraer_desde_ciudad(ciudad, null, null, demarcaciones, 0.0)
	navegacion.reconstruir(datos)
	visualizador.actualizar_grafo(navegacion)
	_probar_ruta_ejemplo()
	_actualizar_hud()


func _probar_ruta_ejemplo() -> void:
	var paraderos := navegacion.obtener_posiciones_paradero()
	var grafo := navegacion.obtener_grafo()
	var origen_acc := Vector3.INF
	for lista: Array in grafo.accesos_por_edificio.values():
		for acc: Dictionary in lista:
			if bool(acc.get("habilitado", false)):
				origen_acc = acc.posicion
				break
		if origen_acc.is_finite():
			break
	if origen_acc.is_finite() and not paraderos.is_empty():
		origen_sel = origen_acc
		destino_sel = paraderos[0]
		var r := navegacion.calcular_ruta(origen_sel, destino_sel)
		ruta_destacada = r.get("puntos", PackedVector3Array())
		_lbl_estado.text = "Ruta vivienda->paradero: %s (%.1f m, %.2f ms)" % [
			"OK" if bool(r.ok) else "FALLO: " + str(r.motivo),
			float(r.distancia_m),
			float(r.get("tiempo_ms", 0.0)),
		]


func _generar_agentes(cantidad: int) -> void:
	agentes.clear()
	var grafo := navegacion.obtener_grafo()
	if grafo.nodos.size() < 4:
		return
	var nodos_validos: Array[Vector3] = []
	for nd: Dictionary in grafo.nodos:
		if str(nd.tipo) in ["vereda", "esquina", "acceso_edificio", "paradero_espera"]:
			nodos_validos.append(nd.pos)
	if nodos_validos.size() < 2:
		return
	for i in cantidad:
		var p_ini := nodos_validos[_rng.randi_range(0, nodos_validos.size() - 1)]
		var p_fin := nodos_validos[_rng.randi_range(0, nodos_validos.size() - 1)]
		var ag := AgentePeatonal.new(i + 1, p_ini, _rng.randf_range(1.15, 1.55))
		ag.asignar_destino(navegacion, p_fin)
		agentes.append(ag)
	visualizador.actualizar_agentes_y_rutas(agentes, ruta_destacada)
	_actualizar_hud()


func _alternar_obstaculo_temporal() -> void:
	obstaculo_temp_activo = not obstaculo_temp_activo
	var centro := _foco
	if ruta_destacada.size() >= 3:
		centro = ruta_destacada[ruta_destacada.size() / 2]
	var lim := AABB(centro - Vector3(2.2, 1.0, 2.2), Vector3(4.4, 3.0, 4.4))
	navegacion.establecer_bloqueo(&"obstaculo_lab", lim, obstaculo_temp_activo)
	visualizador.actualizar_grafo(navegacion)
	if origen_sel.is_finite() and destino_sel.is_finite():
		var r := navegacion.calcular_ruta(origen_sel, destino_sel)
		ruta_destacada = r.get("puntos", PackedVector3Array())
		_lbl_estado.text = "Obstáculo %s · ruta: %s (%s)" % [
			"ACTIVO" if obstaculo_temp_activo else "RETIRADO",
			"OK %.1fm" % float(r.distancia_m) if bool(r.ok) else "FALLO",
			str(r.motivo),
		]
	visualizador.actualizar_agentes_y_rutas(agentes, ruta_destacada)
	_actualizar_hud()


func _alternar_semaforos() -> void:
	semaforo_verde_peatonal = not semaforo_verde_peatonal
	var grafo := navegacion.obtener_grafo()
	for cid: String in grafo.cruces_por_id:
		navegacion.actualizar_fase_cruce(cid, semaforo_verde_peatonal, "rojo" if semaforo_verde_peatonal else "verde")
	_lbl_estado.text = "Semáforos peatonales: %s" % ("VERDE (cruce seguro)" if semaforo_verde_peatonal else "ROJO (esperar)")


func _process(dt: float) -> void:
	_procesar_camara(dt)
	for ag: AgentePeatonal in agentes:
		ag.paso(navegacion, dt)
		if ag.estado == AgentePeatonal.ESTADO_LLEGADO:
			var grafo := navegacion.obtener_grafo()
			if grafo.nodos.size() > 2:
				var dest: Vector3 = grafo.nodos[_rng.randi_range(0, grafo.nodos.size() - 1)].pos
				ag.asignar_destino(navegacion, dest)
	visualizador.actualizar_agentes_y_rutas(agentes, ruta_destacada)
	_actualizar_hud()

	_frames_transcurridos += 1
	if not _captura_salida.is_empty() and _frames_transcurridos == _captura_frames:
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var err := img.save_png(_captura_salida)
			print("CAPTURA_PEATONES_OK ", _captura_salida, " err=", err)
		if _cerrar_tras_captura:
			get_tree().quit(0)
	elif _cerrar_tras_captura and _captura_salida.is_empty() and _frames_transcurridos >= _captura_frames:
		get_tree().quit(0)


func _procesar_camara(dt: float) -> void:
	var vel := 35.0 * dt
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	if Input.is_key_pressed(KEY_W):
		_foco += fwd * vel
	if Input.is_key_pressed(KEY_S):
		_foco -= fwd * vel
	if Input.is_key_pressed(KEY_D):
		_foco += right * vel
	if Input.is_key_pressed(KEY_A):
		_foco -= right * vel
	if Input.is_key_pressed(KEY_Q):
		_yaw -= 1.2 * dt
	if Input.is_key_pressed(KEY_E):
		_yaw += 1.2 * dt
	_actualizar_camara()


func _actualizar_camara() -> void:
	var offset := Vector3(
		sin(_yaw) * cos(_pitch),
		-sin(_pitch),
		cos(_yaw) * cos(_pitch)
	) * _distancia_cam
	camara.position = _foco + offset
	camara.look_at(_foco, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_distancia_cam = maxf(14.0, _distancia_cam * 0.88)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_distancia_cam = minf(180.0, _distancia_cam * 1.12)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var hit := _proyectar_clic(mb.position)
			if hit.is_finite():
				if mb.shift_pressed or not origen_sel.is_finite():
					origen_sel = hit
					_lbl_estado.text = "Origen fijado: (%.1f, %.1f)" % [hit.x, hit.z]
				else:
					destino_sel = hit
					var r := navegacion.calcular_ruta(origen_sel, destino_sel)
					ruta_destacada = r.get("puntos", PackedVector3Array())
					_lbl_estado.text = "Ruta manual: %s (%.1f m, %.2f ms)" % [
						"OK" if bool(r.ok) else "FALLO: " + str(r.motivo),
						float(r.distancia_m),
						float(r.get("tiempo_ms", 0.0)),
					]
					visualizador.actualizar_agentes_y_rutas(agentes, ruta_destacada)


func _proyectar_clic(pos_vp: Vector2) -> Vector3:
	var ori := camara.project_ray_origin(pos_vp)
	var dir := camara.project_ray_normal(pos_vp)
	if absf(dir.y) < 0.001:
		return Vector3.INF
	var t := -ori.y / dir.y
	if t < 0.0:
		return Vector3.INF
	var p := ori + dir * t
	var y := ciudad.altura(Vector2(p.x, p.z)) if ciudad != null else 0.0
	return Vector3(p.x, y, p.z)


func _montar_ui() -> void:
	add_child(_capa_ui)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	panel.custom_minimum_size = Vector2(360, 0)
	_capa_ui.add_child(panel)

	var vb := VBoxContainer.new()
	panel.add_child(vb)

	var titulo := Label.new()
	titulo.text = "UNSCRIPTED · Laboratorio Peatonal 03A"
	vb.add_child(titulo)

	_lbl_estado.text = "Clic izq: destino · Shift+Clic: origen"
	_lbl_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_lbl_estado)

	_lbl_metricas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_lbl_metricas)

	var hb1 := HBoxContainer.new()
	vb.add_child(hb1)
	_agregar_boton(hb1, "Barrio 02E.4", func() -> void: _cargar_escenario(true); _generar_agentes(25))
	_agregar_boton(hb1, "Escenario Lab", func() -> void: _cargar_escenario(false); _generar_agentes(25))
	_agregar_boton(hb1, "Recalcular", func() -> void: _reconstruir_navegacion())

	var hb2 := HBoxContainer.new()
	vb.add_child(hb2)
	_agregar_boton(hb2, "Obstáculo Temp", func() -> void: _alternar_obstaculo_temporal())
	_agregar_boton(hb2, "Semáforos", func() -> void: _alternar_semaforos())

	var hb3 := HBoxContainer.new()
	vb.add_child(hb3)
	_agregar_boton(hb3, "25 Agentes", func() -> void: _generar_agentes(25))
	_agregar_boton(hb3, "50 Agentes", func() -> void: _generar_agentes(50))
	_agregar_boton(hb3, "100 Agentes", func() -> void: _generar_agentes(100))

	var hb4 := HBoxContainer.new()
	vb.add_child(hb4)
	_agregar_boton(hb4, "Grafo", func() -> void: visualizador.mostrar_grafo = not visualizador.mostrar_grafo; visualizador.actualizar_grafo(navegacion))
	_agregar_boton(hb4, "Nodos", func() -> void: visualizador.mostrar_nodos = not visualizador.mostrar_nodos; visualizador.actualizar_grafo(navegacion))
	_agregar_boton(hb4, "Accesos", func() -> void: visualizador.mostrar_accesos = not visualizador.mostrar_accesos; visualizador.actualizar_grafo(navegacion))
	_agregar_boton(hb4, "Espera", func() -> void: visualizador.mostrar_zonas_espera = not visualizador.mostrar_zonas_espera; visualizador.actualizar_grafo(navegacion))


static func _agregar_boton(padre: Container, texto: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(fn)
	padre.add_child(b)


func _actualizar_hud() -> void:
	if navegacion == null:
		return
	var m := navegacion.obtener_metricas()
	var est := {}
	for ag: AgentePeatonal in agentes:
		est[ag.estado] = int(est.get(ag.estado, 0)) + 1
	_lbl_metricas.text = (
		"Rev: %d | Nodos: %d | Aristas: %d (bloq: %d)\n" +
		"Cruces: %d | Accesos: %d/%d | Paraderos: %d\n" +
		"Build: %.2f ms | Consultas: %d (fallos: %d) | Prom: %.3f ms\n" +
		"Agentes (%d): %s\n" +
		"Motivos fallo: %s"
	) % [
		int(m.revision), int(m.nodos), int(m.aristas), int(m.aristas_bloqueadas),
		int(m.cruces), int(m.accesos_habilitados), int(m.accesos_totales), int(m.paraderos),
		float(m.tiempo_reconstruccion_ms), int(m.consultas_totales), int(m.consultas_fallidas), float(m.tiempo_consulta_prom_ms),
		agentes.size(), str(est),
		str(m.motivos_fallo),
	]
