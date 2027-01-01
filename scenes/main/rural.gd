extends Node

const Comarca = preload("res://world/generation/comarca.gd")
const Terreno = preload("res://world/terrain/superficie.gd")
const Aerea = preload("res://rendering/camera/aerea.gd")
const Mandos = preload("res://core/mandos.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Lab = preload("res://ui/environment_lab.gd")
const Captura = preload("res://core/persistence/captura.gd")
const Barrio = preload("res://simulation/urbanismo/barrio.gd")
const GestorHerramientasConstruccion = preload("res://world/urbanismo/herramientas/gestor_herramientas_construccion.gd")
const ProyeccionTerreno = preload("res://world/urbanismo/herramientas/proyeccion_terreno.gd")
const EditorOriginal = preload("res://world/urbanismo/herramientas/editor_original.gd")
const ConstructorCierres = preload("res://world/urbanismo/cierres/controlador.gd")
var editor := preload("res://ui/urbanismo.gd").new()
var gestor_herramientas := GestorHerramientasConstruccion.new()
var constructor_cierres := ConstructorCierres.new()
var _herramientas_iniciales: Dictionary = {}
@export var barrio := false
@export var integracion := false
@export var expansion := false
@export var urbano := false
@export var escala := false
var patron: Node3D
@export var abrir_lab := false
var lab := Lab.new()
var ensayo := preload("res://ui/comparacion.gd").new()
var hora_temporal := -1.
var panel := preload("res://ui/monitor.gd").new()
var diagnostico := preload("res://ui/diagnostico_trafico.gd").new()
var preferencias := preload("res://ui/preferencias.gd").new()
var hud := {}
var desde_pausa := false
var leyenda := Label.new()
var cambios_capa := -1
var menu := preload("res://ui/partidas.gd").new()
var guias := preload("res://rendering/indicadores.gd").new()
var estelas := preload("res://vfx/estelas.gd").new()
var intervalo := 0.0
var saturacion := 1.0
var contraste := 1.0
const Reloj = preload("res://core/reloj.gd")
var reloj := Reloj.new()
var mando_tiempo := preload("res://ui/tiempo.gd").new()
var modo_faros := 2
var ensayo_faros := -1
var ensayo_luz := false
var ultima_luz := -1.
var faros := true
var paso_fijo := false
var anterior_pausa := false
var trafico: Transito
var flota := preload("res://rendering/circulacion.gd").new()
var cantidad := 28
var kmh := 64.0
# Densidad de la travesía en vehículos por kilómetro y carril.
var densidad_transito := 32.0
const RES := [Vector2i(480,270),Vector2i(640,360),Vector2i(960,540),Vector2i(1920,1080),Vector2i(720,720)]
const SEMILLA := 37127
const AVISO_SEMILLA := "Este mundo contiene construcciones. Utiliza Nuevo mundo para generar otro terreno sin sobrescribir tu partida."
var mundo := SubViewport.new()
var lienzo := TextureRect.new()
var interfaz := CanvasLayer.new()
var camara := Aerea.new()
var perseguidora := preload("res://rendering/camera/conduccion.gd").new()
var seleccionado := -1
var interfaz_previa := true
var pausa_previa := false
var raton_previo := Input.MOUSE_MODE_VISIBLE
var cursor_previo := Vector2.ZERO
var soltar_teclas := false
var sol := DirectionalLight3D.new()
var ambiente := Environment.new()
var entorno := preload("res://rendering/ambiente_rural.gd").new()
const EstiloConduccion = preload("res://ui/estilo_comarca.gd")
var hud_conduccion := PanelContainer.new()
var velocimetro := Label.new()
var ayuda_conduccion := Label.new()
var _salida_hud: Tween
var _aviso_camara := ""
var _aviso_camara_restante := 0.
var aviso_conduccion := Label.new()
var _velocidad_hud := 0.
var _ayuda_restante := 0.
var _actualizar_hud := 0.
var _foco_altura := INF
var terreno := Terreno.new()
var bosque := preload("res://world/vegetation/bosque.gd").new()
var mapa: Comarca
var preset := 2
var anterior := 2
const NOCHE := 4
var hora := 1
# Preset histórico de la partida, separado de la comparación F6/F8.
var hora_guardada := 1
var calidad := 1
var sombras := true
var pausado := false
var tiempo := 0.0
var controlado := false
var integrador_ciudadano: Node
var estado_ciudadanos_03f_pendiente: Dictionary = {}
var semilla := SEMILLA
var generador := Comarca.HISTORICO
var densidad := Vector3.ONE
var viento := 0.52
var direccion := Vector2(.93,.36)
var rapidez := 1.3


func _ready() -> void:
	Mandos.instalar()
	if DisplayServer.get_name()!="headless" and "--script" not in OS.get_cmdline_args():
		preferencias.cargar()
		preset = preferencias.preset
		calidad = preferencias.calidad
		sombras = preferencias.sombras
		preferencias.mostrar(get_window(),preferencias.pantalla)
	else:
		preferencias.ruta = "res://.local/preferencias_prueba.cfg"
	mundo.own_world_3d = true
	mundo.size = RES[preset]
	mundo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(mundo)
	var fondo := ColorRect.new()
	fondo.color = Color("15191a")
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	lienzo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lienzo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lienzo.texture = mundo.get_texture()
	lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lienzo.material = ShaderMaterial.new()
	lienzo.material.shader = preload("res://rendering/shaders/componer.gdshader")
	add_child(lienzo)
	get_viewport().size_changed.connect(encuadrar)
	encuadrar()
	mundo.add_child(camara)
	camara.restaurar()
	mundo.add_child(perseguidora)
	var cielo := WorldEnvironment.new()
	cielo.environment = ambiente
	mundo.add_child(cielo)
	mundo.add_child(sol)
	entorno.configurar(ambiente,sol,mundo)
	entorno.conectar_receptores(editor.fabrica.material,editor.mobiliario.material,flota.material,flota.material_vidrio)
	iluminar()
	_montar_hud_conduccion()
	add_child(interfaz)
	mundo.add_child(flota)
	mundo.add_child(guias)
	mundo.add_child(estelas)
	generar()
	_herramientas()
	editor.montar(self)
	mando_tiempo.montar(self)
	menu.montar(self)
	add_child(gestor_herramientas)
	gestor_herramientas.configurar(_contexto_construccion)
	gestor_herramientas.registrar(GestorHerramientasConstruccion.VIAL, EditorOriginal.new(editor))
	gestor_herramientas.registrar(GestorHerramientasConstruccion.ARQUITECTURA, editor.integrador_arq)
	add_child(constructor_cierres)
	constructor_cierres.configurar_contexto(_contexto_construccion())
	constructor_cierres.colisiones_cambiadas.connect(_sincronizar_colisiones_cierres)
	constructor_cierres.partida_cambiada.connect(func() -> void: menu.cambios = true)
	gestor_herramientas.registrar(GestorHerramientasConstruccion.CIERRES, constructor_cierres)
	_herramientas_iniciales = gestor_herramientas.exportar_estado()
	gestor_herramientas.mensaje_estado.connect(_mensaje_construccion)
	gestor_herramientas.herramienta_cambiada.connect(editor.sincronizar_barra_construccion)
	menu.visibility_changed.connect(_sincronizar_herramientas)
	lab.visibility_changed.connect(_sincronizar_herramientas)
	preferencias.aplicar(self)
	get_viewport().size_changed.connect(preferencias.escalar.bind(get_window()))
	if abrir_lab:
		alternar_lab()
	var recorrido_02c := "barrio-02c" in OS.get_cmdline_user_args()
	if barrio or urbano or recorrido_02c:
		if recorrido_02c:
			Barrio.integrar(editor.ciudad)
			_equipar_recorrido()
		elif expansion:
			Barrio.expandir(editor.ciudad)
		elif integracion:
			Barrio.integrar(editor.ciudad)
		else:
			Barrio.calles(editor.ciudad)
			Barrio.poblar(editor.ciudad)
		editor.obras.refrescar()
		camara.foco = Vector3(-75,0,-80) if expansion else Vector3(1,0,51)
		camara.giro = -12
		camara.size = 87
		camara.objetivo = 87
		camara.nivel = 0
		camara.actualizar()
		print("BARRIO ",editor.ciudad.objetos.size()," ",editor.ciudad.nodos)
	if urbano:
		patron = preload("res://scenes/laboratories/calibracion.gd").new()
		mundo.add_child(patron)
		patron.montar(self)
		patron.hide()
		if escala:
			patron.enfocar()
	if (urbano and not escala) or "editor" in OS.get_cmdline_user_args():
		editor.abrir()
	print("UNSCRIPTED_RURAL_OK ",metricas())
	call_deferred("_montar_simulacion_ciudadana")


func _montar_simulacion_ciudadana() -> void:
	if get_tree().current_scene != self or integrador_ciudadano != null:
		return
	var simulacion := preload("res://simulation/peatones/integrador_multitudes.gd").new()
	add_child(simulacion)
	simulacion.vincular_mundo(self, 50)


# Recorrido opcional de la escena principal desde el lanzador, con la semilla rural.
func _equipar_recorrido() -> void:
	var ciudad := editor.ciudad
	if not ciudad.vias.has(2):
		return
	ciudad.equipar_via(2)
	var via: Dictionary = ciudad.vias[2]
	var eje: Curve2D = via.curva
	for estacion: float in [29.,67.,104.]:
		if estacion>=eje.get_baked_length()-7.:
			continue
		var centro := eje.sample_baked(estacion)
		var dir := centro.direction_to(eje.sample_baked(estacion+.8))
		for lado: float in [-1.,1.]:
			var lateral := dir.orthogonal()*lado
			var pos := centro+lateral*(float(via.calzada)*.5+2.)
			var m := ciudad.colocar_mobiliario("paradero",pos,ciudad.giro_hacia(-lateral),2)
			if not m.is_empty():
				return


func restaurar(preparado: Dictionary) -> void:
	var s: Dictionary = preparado.datos
	var ciudadanos_03f: Variant = s.get("ciudadanos_03f", {})
	estado_ciudadanos_03f_pendiente = ciudadanos_03f if ciudadanos_03f is Dictionary else {}
	reloj = Reloj.new()
	modo_faros = 2
	ensayo_luz = false
	ensayo_faros = -1
	if s.formato>=3:
		reloj.segundos = s.solar.segundos
		reloj.factor = s.solar.factor
		modo_faros = s.solar.faros
	for campo: String in menu.almacen.mundo.AMBIENTE:
		set(campo,s.mundo[campo])
	hora_guardada = hora
	generar(preparado)
	densidad_transito = s.mundo.get("densidad_transito",clampf(roundf(cantidad*1000./mapa.longitud),4.,200.) if mapa.lineal else 32.)
	cantidad = mini(cantidad,64)
	camara.velocidad = Vector2.ZERO
	camara.arrastrando = false
	for campo: String in menu.almacen.mundo.CAMARA:
		camara.set(campo,s.camara[campo])
	camara.actualizar()
	iluminar()
	anterior_pausa = s.pausa
	pausado = s.pausa
	mando_tiempo.actualizar()
	bosque.soplar(tiempo,viento,direccion,rapidez)
	estelas.hide()
	estadisticas()

func generar(preparado := {}) -> void:
	gestor_herramientas.suspender(&"cambio_mundo", true)
	seleccionado = -1
	_foco_altura = INF
	if terreno.is_inside_tree():
		terreno.free()
		terreno = Terreno.new()
	mapa = Comarca.new(semilla,generador) if preparado.is_empty() else preparado.ciudad.mapa
	generador = mapa.generador
	if preparado.is_empty() and generador!=Comarca.HISTORICO:
		var p := mapa.eje((mapa.entrada+mapa.salida)*.5 if mapa.lineal else 0.)
		camara.foco = mapa.lugar(p.x,p.z)
		camara.actualizar()
	bosque.exclusion.clear()
	if estelas.is_inside_tree():
		estelas.limpiar()
	if editor.is_inside_tree():
		editor.reiniciar(preparado.get("ciudad"),preparado.get("obras"))
	mundo.add_child(terreno)
	terreno.construir(mapa)
	if not bosque.is_inside_tree():
		mundo.add_child(bosque)
	plantar()
	if preparado.is_empty():
		hora_guardada = 1
		reloj = Reloj.new()
		modo_faros = 2
		ensayo_luz = false
		ensayo_faros = -1
		reiniciar()
		iluminar()
	else:
		trafico = preparado.trafico
		editor.reconstruir()
		flota.montar(trafico)
	editor.fabrica.material.set_shader_parameter("reloj_obra",tiempo)
	if trafico and trafico.desvio and diagnostico:
		diagnostico.datos.compartir(trafico.desvio.demanda)
	capa(guias.modo)
	if constructor_cierres.is_inside_tree():
		constructor_cierres.configurar_contexto(_contexto_construccion())
		gestor_herramientas.importar_estado(_herramientas_iniciales)
		var datos: Dictionary = preparado.get("datos", {})
		if datos.get("herramientas_construccion") is Dictionary:
			gestor_herramientas.importar_estado(datos.herramientas_construccion)
		_sincronizar_colisiones_cierres()
	gestor_herramientas.suspender(&"cambio_mundo", false)


func reiniciar() -> void:
	seleccionado = -1
	trafico = Transito.new(mapa,cantidad,kmh,Transito.CANTIDAD_TIPOS,densidad_transito if mapa.lineal else -1.)
	if editor.ciudad:
		trafico.desvio = preload("res://simulation/urbanismo/desvio.gd").new(editor.ciudad)
		if diagnostico:
			diagnostico.datos.compartir(trafico.desvio.demanda)
	flota.montar(trafico)
	camara.seguimiento = -1
	if estelas.is_inside_tree():
		estelas.limpiar()
	tiempo = 0.0


func plantar() -> void:
	bosque.densidad = densidad
	bosque.calidad = calidad
	if "vivero=1" in OS.get_cmdline_user_args():
		bosque.limpiar()
		bosque.muestra(mapa)
	else:
		if editor.is_inside_tree() and not bosque.exclusion.is_empty():
			var modificada := mapa.altitudes
			mapa.altitudes = editor.obras.original
			bosque.poblar(mapa)
			mapa.altitudes = modificada
		else:
			bosque.poblar(mapa)
		if not bosque.exclusion.is_empty():
			for pos: Vector2i in bosque.regiones:
				bosque.restaurar_region(pos)
		if editor.is_inside_tree() and editor.obras != null and not editor.obras.capa_terraformacion.is_empty():
			editor.obras.refrescar()


func iluminar() -> void:
	entorno.ajustar_calidad(ambiente,sol,mundo,calidad,sombras)
	if not ensayo_luz or hora_temporal>=0.:
		_solar()
	else:
		entorno.actualizar_preset(ambiente,sol,terreno.material,bosque,hora)
	actualizar_faros()


func ciclo() -> void:
	hora_temporal = -1.
	ensayo_luz = false
	ensayo_faros = -1
	iluminar()
	mando_tiempo.actualizar()

func _solar() -> void:
	ultima_luz = reloj.segundos
	var h := reloj.hora() if hora_temporal<0. else hora_temporal
	entorno.actualizar(ambiente,sol,terreno.material,bosque,h)


func actualizar_faros() -> void:
	var modo := ensayo_faros if ensayo_faros>=0 else modo_faros
	var oscuro := hora==NOCHE if ensayo_luz else reloj.altura_solar()<.16
	if hora_temporal>=0.:
		oscuro = -cos(TAU*hora_temporal/24.)<.16
	faros = modo==1 or (modo==2 and oscuro)
	flota.material.set_shader_parameter("faros",faros)
	if editor and editor.is_inside_tree():
		var nivel_noche := 1.0 if oscuro else 0.0
		editor.fabrica.material.set_shader_parameter("noche",nivel_noche)
		var foco_luces := trafico.conductor.pose.origin if trafico and trafico.conductor else camara.foco
		editor.actualizar_energia_visual()
		editor.mobiliario.actualizar_iluminacion(oscuro,foco_luces,calidad)
	if trafico:
		flota.proyectar(trafico,mundo.get_camera_3d(),faros)

func encuadrar() -> void:
	mundo.size = RES[preset]
	var ventana := get_viewport().get_visible_rect().size
	var factor := (ventana/Vector2(mundo.size))
	lienzo.size = Vector2(mundo.size)*minf(factor.x,factor.y)
	lienzo.position = (ventana-lienzo.size)*0.5


func _process(dt: float) -> void:
	if controlado:
		return
	menu.reloj(dt)
	if trafico.conductor:
		var motor := trafico.conductor
		motor.gas = Input.get_axis("sur","norte")
		motor.giro = Input.get_axis("oeste","este")
		motor.mano = Input.is_action_pressed("pausa")
		simular(minf(dt,.12))
		perseguidora.seguir(flota.coches[motor.coche.id].transform,motor,dt)
		editor.mobiliario.actualizar_lod_d3(motor.pose.origin,0.)
		_mostrar_conduccion(motor,dt)
		return
	avanzar_cuadro(dt)
	intervalo += dt
	if intervalo>.25:
		intervalo = 0.
		mando_tiempo.actualizar()
		if panel.is_visible_in_tree():
			estadisticas()
		if interfaz.visible and guias.modo:
			var modo := guias.modo
			if modo==6 or (modo==7 and cambios_capa!=editor.ciudad.revision) or (modo==4 and (guias.revision!=editor.ciudad.red.revision or guias.seleccionado!=camara.seguimiento or guias.firma!=guias.estado(trafico))):
				capa(modo)
			else:
				explicar()
	if paso_fijo or menu.visible or lab.visible or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if camara.seguimiento>=0 and trafico and trafico.esta_en_reserva(camara.seguimiento):
		camara.seguimiento = -1
	if soltar_teclas:
		soltar_teclas = Input.get_vector("oeste","este","norte","sur")!=Vector2.ZERO
		if soltar_teclas:
			return
	if camara.seguimiento>=0 and flota.coches[camara.seguimiento].visible:
		camara.foco = flota.coches[camara.seguimiento].position
	if camara.seguimiento<0 and mapa:
		var altura := mapa.altura(camara.foco.x,camara.foco.z)
		_foco_altura = altura if is_inf(_foco_altura) else lerpf(_foco_altura,altura,1.-exp(-8.*dt))
		camara.foco.y = _foco_altura
	camara.mover(dt)
	editor.mobiliario.actualizar_lod_d3(camara.foco,camara.size)
	if pausado and faros:
		flota.proyectar(trafico,camara,true)


func avanzar_cuadro(dt: float) -> void:
	if not pausado:
		# Tráfico y construcción conservan sus acumuladores de 30 Hz.
		simular(1./60. if paso_fijo else reloj.intervalo(dt,Transito.PASO))

func simular(dt: float) -> void:
	tiempo += dt
	entorno.viento_nubes += direccion * dt * (.24 + .43 * viento)
	reloj.segundos += dt
	if absf(reloj.segundos-ultima_luz)>=.10:
		if ensayo_luz and hora_temporal<0.:
			ultima_luz = reloj.segundos
			entorno.actualizar_preset(ambiente,sol,terreno.material,bosque,hora)
		else:
			_solar()
		if not ensayo_luz:
			actualizar_faros()
	if editor.ciudad:
		var avance := editor.ciudad.avance_obras
		editor.ciudad.avanzar(dt)
		if avance!=editor.ciudad.avance_obras:
			editor.fabrica.material.set_shader_parameter("reloj_obra",tiempo)
	if trafico.resto+dt+1e-10>=2.*Transito.PASO:
		trafico.avanzar(dt-Transito.PASO,reloj.hora())
		flota.registrar_penultima(trafico)
		trafico.avanzar(Transito.PASO,reloj.hora())
	else:
		trafico.avanzar(dt,reloj.hora())
	flota.actualizar(trafico)
	if faros:
		flota.proyectar(trafico,mundo.get_camera_3d(),true)
	if editor and editor.is_inside_tree() and trafico and trafico.desvio:
		editor.senaletica.actualizar_luces(editor.ciudad,trafico.desvio.control_trafico,float(trafico.desvio.pasos)/30.0)
	estelas.visible = calidad>0
	if estelas.visible:
		var foco := trafico.conductor.pose.origin if trafico.conductor else camara.foco
		estelas.actualizar(trafico,flota.coches,foco,tiempo,direccion*viento)
	bosque.soplar(tiempo,viento,direccion,rapidez)


func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		if trafico.conductor:
			_abandonar()
		if lab.visible:
			alternar_lab()
		menu.solicitar("salir")


func _seleccionar(pos: Vector2) -> bool:
	var uv := ProyeccionTerreno.coordenadas_mundo(pos, lienzo, mundo)
	if not uv.is_finite():
		return false
	var previa := seleccionado
	seleccionado = flota.elegir(camara,uv)
	if seleccionado<0:
		if previa>=0 and menu.aviso.text.ends_with("F para conducir"):
			menu.aviso.hide()
		return false
	menu.notificar("%s   ·   F para conducir"%Transito.NOMBRES[trafico.flota[seleccionado].tipo])
	return true


func _montar_hud_conduccion() -> void:
	var capa_hud := CanvasLayer.new()
	capa_hud.layer = 5
	add_child(capa_hud)
	capa_hud.add_child(hud_conduccion)
	hud_conduccion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_conduccion.theme = EstiloConduccion.tema(true)
	hud_conduccion.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hud_conduccion.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud_conduccion.position.x = 22.
	hud_conduccion.offset_bottom = -22.
	hud_conduccion.offset_top = -22.
	EstiloConduccion.cristal(hud_conduccion,self,13,8,10,.74)
	var textos := VBoxContainer.new()
	textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_conduccion.add_child(textos)
	for texto: Label in [velocimetro,aviso_conduccion,ayuda_conduccion]:
		texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		textos.add_child(texto)
	velocimetro.add_theme_font_size_override("font_size", 24)
	ayuda_conduccion.add_theme_font_size_override("font_size", 13)
	ayuda_conduccion.modulate = Color(.84, .88, .93)
	hud_conduccion.hide()


func _mostrar_conduccion(motor: RefCounted,dt: float) -> void:
	_velocidad_hud = lerpf(_velocidad_hud,motor.velocidad.length()*3.6,1.-exp(-12.*dt))
	_ayuda_restante = maxf(0.,_ayuda_restante-dt)
	var opacidad := smoothstep(0.,.75,_ayuda_restante)
	_aviso_camara_restante = maxf(0., _aviso_camara_restante - dt)
	ayuda_conduccion.modulate.a = 1. if _aviso_camara_restante > 0. else opacidad
	ayuda_conduccion.visible = ayuda_conduccion.modulate.a > 0.
	_actualizar_hud -= dt
	if _actualizar_hud>0.:
		return
	_actualizar_hud = .095
	var estado := "  ·  Freno de mano" if motor.mano else ("  ·  Reversa" if motor.retroceso else "")
	velocimetro.text = "%d km/h%s" % [roundi(_velocidad_hud), estado]
	velocimetro.modulate = Color("ffd79d") if motor.mano else Color.WHITE
	if _aviso_camara_restante > 0.:
		ayuda_conduccion.text = _aviso_camara


func _atajo_conduccion(accion: String) -> String:
	var eventos := InputMap.action_get_events(accion)
	if eventos.is_empty() or not eventos[0] is InputEventKey:
		return "—"
	return OS.get_keycode_string((eventos[0] as InputEventKey).keycode)


func _conducir() -> void:
	var coche := flota.coches[seleccionado]
	if not coche.visible or trafico.esta_en_reserva(seleccionado):
		seleccionado = -1
		menu.notificar("El vehículo salió del mapa")
		return
	camara.arrastrando = false
	camara.velocidad = Vector2.ZERO
	pausa_previa = pausado
	pausado = false
	interfaz_previa = interfaz.visible
	gestor_herramientas.suspender(&"conduccion", true)
	visibilidad(false)
	menu.aviso.hide()
	cursor_previo = get_viewport().get_mouse_position()
	raton_previo = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	trafico.tomar(seleccionado,coche.transform,bosque.seleccionar)
	trafico.conductor.usar_postes(editor.senaletica.posiciones_postes())
	flota.sincronizar(seleccionado,coche.transform)
	perseguidora.iniciar(coche.transform,coche.get_aabb())
	perseguidora.descender(camara)
	perseguidora.seguir(coche.transform,trafico.conductor,0.)
	perseguidora.make_current()
	entorno.ajustar_camara(ambiente,mundo)
	_velocidad_hud = trafico.conductor.velocidad.length()*3.6
	_ayuda_restante = 5.
	_aviso_camara_restante = 0.
	_actualizar_hud = 0.
	aviso_conduccion.text = Transito.NOMBRES[trafico.flota[seleccionado].tipo]
	ayuda_conduccion.text = "%s Cámara   %s Salir   %s Recuperar   G Acceso" % [
		_atajo_conduccion("camara_conduccion"), _atajo_conduccion("conducir"), _atajo_conduccion("restaurar")]
	if _salida_hud:
		_salida_hud.kill()
	hud_conduccion.modulate.a = 1.
	hud_conduccion.show()
	_mostrar_conduccion(trafico.conductor,0.)
	actualizar_faros()


func _seguir_coche(coche: MeshInstance3D) -> void:
	perseguidora.iniciar(coche.transform, coche.get_aabb(), false)
	perseguidora.seguir(coche.transform,trafico.conductor,0.)
	perseguidora.make_current()
	actualizar_faros()


func _abandonar() -> void:
	var t := flota.coches[seleccionado].transform
	trafico.soltar(t)
	if EstiloConduccion.animar:
		_salida_hud = create_tween()
		_salida_hud.tween_property(hud_conduccion, "modulate:a", 0., .17)
		_salida_hud.tween_callback(hud_conduccion.hide)
	else:
		hud_conduccion.hide()
	flota.sincronizar(seleccionado,t)
	seleccionado = -1
	camara.make_current()
	camara.regreso()
	entorno.ajustar_camara(ambiente,mundo)
	Input.mouse_mode = raton_previo
	soltar_teclas = Input.get_vector("oeste","este","norte","sur")!=Vector2.ZERO
	if raton_previo==Input.MOUSE_MODE_VISIBLE:
		get_viewport().warp_mouse(cursor_previo)
	visibilidad(interfaz_previa)
	gestor_herramientas.suspender(&"conduccion", false)
	pausado = pausa_previa
	mando_tiempo.actualizar()
	menu.cambios = true
	menu.notificar("Control devuelto al mundo")
	actualizar_faros()


# Capturar antes de la GUI para que Espacio, R y los clics nunca lleguen al editor.
func _input(e: InputEvent) -> void:
	if not trafico or not trafico.conductor:
		# También llega si la liberación la recibe un panel.
		if e.is_action_released("arrastre"):
			camara.arrastrando = false
		return
	get_viewport().set_input_as_handled()
	if e.is_action_pressed("conducir") or e.is_action_pressed("salir"):
		_abandonar()
		if e.is_action_pressed("salir"):
			alternar_menu()
	elif e is InputEventMouseMotion:
		perseguidora.girar(e.relative)
	elif e.is_action_pressed("camara_conduccion"):
		_aviso_camara = "Cámara " + perseguidora.cambiar_distancia().to_lower()
		_aviso_camara_restante = 1.5
		_ayuda_restante = 0.
		_actualizar_hud = 0.
	elif e.is_action_pressed("restaurar"):
		trafico.reposicionar()
		flota.sincronizar(seleccionado,trafico.conductor.pose)
		_seguir_coche(flota.coches[seleccionado])
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_G:
		var origen: Vector3 = trafico.conductor.pose.origin
		constructor_cierres.alternar_acceso_cercano(Vector2(origen.x, origen.z), 4.0)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.ctrl_pressed and e.keycode==KEY_F7 and not menu.visible and trafico.desvio:
		var archivo := trafico.desvio.exportar()
		menu.notificar("Diagnóstico guardado en "+archivo if archivo else "No se pudo guardar el diagnóstico")
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("laboratorio"):
		alternar_lab()
		return
	if lab.visible and e.is_action_pressed("salir"):
		alternar_lab()
		return
	if lab.visible and e is InputEventKey and not (e.keycode in [KEY_F7,KEY_F5,KEY_F6,KEY_F2]):
		return
	if not lab.visible and menu.atajo(e):
		get_viewport().set_input_as_handled()
		return
	if menu.visible and not e.is_action_pressed("salir"):
		return
	if not menu.visible and not lab.visible:
		var foco_gui := get_viewport().gui_get_focus_owner()
		if e is InputEventKey and (foco_gui is LineEdit or foco_gui is TextEdit):
			return
		if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_B:
			match gestor_herramientas.herramienta_activa():
				GestorHerramientasConstruccion.ARQUITECTURA:
					editor.integrador_arq.cerrar_todo()
				GestorHerramientasConstruccion.CIERRES:
					constructor_cierres.cerrar()
				_:
					editor.abrir()
			get_viewport().set_input_as_handled()
			return
		if gestor_herramientas.procesar_evento(e):
			var inspeccion_original := gestor_herramientas.herramienta_activa() == GestorHerramientasConstruccion.VIAL and editor.modo == 0
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and seleccionado >= 0 and not inspeccion_original:
				seleccionado = -1
				if menu.aviso.text.ends_with("F para conducir"):
					menu.aviso.hide()
			get_viewport().set_input_as_handled()
			return
	if not menu.visible and not lab.visible and not get_viewport().gui_get_focus_owner() is LineEdit:
		if e.is_action_pressed("conducir") and seleccionado>=0:
			_conducir()
			get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton and e.pressed and not e.double_click and e.button_index==MOUSE_BUTTON_LEFT:
			if _seleccionar(e.position):
				get_viewport().set_input_as_handled()
				return
	if urbano and e is InputEventKey and e.keycode in [KEY_F10,KEY_F11,KEY_F12]:
		patron.accion(e)
		return
	if lab.visible and e is InputEventMouse and lab.get_global_rect().has_point(e.position):
		return
	if e.is_action_pressed("arrastre"):
		camara.arrastrando = true
	elif e is InputEventMouseMotion and camara.arrastrando:
		camara.arrastrar(e.relative,lienzo.size.y)
	elif e.is_action_pressed("acercar"):
		camara.acercar(1)
	elif e.is_action_pressed("alejar"):
		camara.acercar(-1)
	elif e.is_action_pressed("restaurar"):
		camara.restaurar()
	elif e.is_action_pressed("pausa"):
		pausado = not pausado
	elif e.is_action_pressed("seguir") and not flota.coches.is_empty():
		var intentos := 0
		while intentos <= flota.coches.size():
			camara.seguimiento = (camara.seguimiento+2)%(flota.coches.size()+1)-1
			intentos += 1
			if camara.seguimiento<0 or not trafico.esta_en_reserva(camara.seguimiento):
				break
		if camara.seguimiento>=0:
			camara.nivel = 2
			camara.velocidad = Vector2.ZERO
			camara.objetivo = 26.
	elif e.is_action_pressed("ocultar"):
		visibilidad(not interfaz.visible)
	elif e.is_action_pressed("datos"):
		panel.visible = not panel.visible
		preferencias.monitor = (1 if panel.compacto else 2) if panel.visible else 0
		preferencias.guardar()
		estadisticas()
	elif e.is_action_pressed("foto"):
		guardar()
	elif e.is_action_pressed("rutas"):
		capa(0 if guias.modo==4 else 4)
	elif e.is_action_pressed("salir"):
		if lab.visible:
			alternar_lab()
		else:
			alternar_menu()
	elif e.is_action_pressed("regenerar"):
		if ensayo.mantenido:
			menu.notificar("F8 · Restaura el ensayo antes de cambiar de mundo")
			return
		if mundo_construido():
			_proteger_semilla()
			return
		semilla = semilla%99999999+1
		if generador!=Comarca.TRAVESIA:
			generador = Comarca.ACTUAL
		menu.nueva_identidad()
		menu.cambios = true
		generar()
	elif e.is_action_pressed("pixel") or e.is_action_pressed("cuadrado"):
		var nuevo := 3 if e.is_action_pressed("pixel") else 4
		if preset < 3:
			anterior = preset
		preset = anterior if preset == nuevo else nuevo
		encuadrar()
	elif e.is_action_pressed("hora"):
		hora = (hora+1)%entorno.HORAS_PRESET.size()
		hora_temporal = -1.
		if lab.visible:
			lab.campos.hora.select(hora)
			lab._hora(hora)
		ensayo_luz = true
		iluminar()


func configurar_medicion(o: Dictionary) -> bool:
	var previa := calidad
	ensayo_luz = true
	preset = int(o.get("preset",preset))
	hora = clampi(int(o.get("hora",hora)),0,entorno.HORAS_PRESET.size()-1)
	calidad = int(o.get("calidad",calidad))
	cantidad = int(o.get("cantidad",cantidad))
	if o.has("densidad_transito"):
		densidad_transito = float(o.densidad_transito)
	if o.has("estres"):
		densidad = Vector3(1.5,1.6,1.6)
	if previa!=calidad or o.has("estres"):
		plantar()
	if o.has("escenario"):
		var deseado := Comarca.TRAVESIA if int(o.escenario)==1 else (Comarca.HISTORICO if semilla==SEMILLA else Comarca.ACTUAL)
		if deseado!=generador:
			generador = deseado
			generar()
	encuadrar()
	iluminar()
	if o.has("luz"):
		sol.light_energy = float(o.luz)
	if o.has("pos"):
		var p: PackedFloat64Array = o.pos.split_floats(",")
		camara.foco = Vector3(p[0],p[1],p[2])
	camara.size = float(o.get("zoom",camara.size))
	camara.objetivo = camara.size
	camara.giro = float(o.get("giro",camara.giro))
	camara.angulo = float(o.get("angulo",camara.angulo))
	camara.actualizar()
	interfaz.visible = not o.has("sin_ui")
	if o.get("modo")!="lab":
		controlado = o.get("modo","foto")=="foto"
	paso_fijo = not controlado
	if o.get("modo")!="lab":
		reiniciar()
		simular(float(o.get("instante",0)))
	return true


func metricas() -> Dictionary:
	return {"semilla":semilla,"instancias":bosque.total,"altura":camara.size,"angulo":camara.angulo,"giro":camara.giro,
		"hora":hora,"interna":str(mundo.size),"calidad":calidad,"ruta_m":mapa.longitud,"vehiculos":flota.coches.size()}


func _herramientas() -> void:
	interfaz.add_child(leyenda)
	leyenda.add_theme_stylebox_override("normal",preload("res://ui/estilo_comarca.gd").panel(12,9))
	leyenda.add_theme_constant_override("line_spacing",1)
	leyenda.add_theme_font_size_override("font_size",16)
	leyenda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leyenda.hide()
	interfaz.add_child(panel)
	panel.montar(self)
	panel.hide()
	interfaz.add_child(diagnostico)
	diagnostico.montar(self)
	if trafico and trafico.desvio:
		diagnostico.datos.compartir(trafico.desvio.demanda)
	diagnostico.hide()
	interfaz.add_child(lab)
	lab.montar(self)
	lab.aplicar.connect(func(v: Dictionary) -> void: ensayo.aplicar(self,v))
	lab.capa.connect(capa)
	lab.restaurar.connect(ensayo.restaurar.bind(self))
	lab.hide()
	interfaz.add_child(menu)
	menu.hide()


func alternar_menu() -> void:
	if menu.visible:
		if menu.pagina=="pausa" or menu.pagina=="cambios":
			menu.reanudar()
		else:
			menu.principal()
	else:
		menu.principal()

func alternar_lab() -> void:
	visibilidad(true)
	if not lab.visible:
		if menu.visible and menu.pagina!="pausa":
			return
		desde_pausa = menu.visible
		if desde_pausa:
			menu.hide()
			mundo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		else:
			ocultar_hud()
		ensayo.iniciar(self)
		lab.show()
		lab.sincronizar(ajustes())
		lab.seleccionar(0)
		preload("res://ui/estilo_comarca.gd").aparecer(lab)
	else:
		lab.hide()
		if not ensayo.mantenido:
			ensayo.restaurar(self)
		if desde_pausa:
			var previa := anterior_pausa
			menu.principal()
			anterior_pausa = previa
		else:
			restaurar_hud()
		desde_pausa = false
		if ensayo.mantenido:
			menu.notificar("Ensayo activo · F8 para restaurar")
	mando_tiempo.actualizar()

func visibilidad(activa: bool) -> void:
	interfaz.visible = activa
	_sincronizar_herramientas()
	guias.visible = activa
	if editor.is_inside_tree():
		editor.actualizar_reticula()
		for m: Node3D in editor.solares.values():
			m.visible = activa and editor.visible
		if not activa:
			editor.guias.hide()
			editor.marcas.hide()
			editor.fantasma.hide()
	terreno.material.set_shader_parameter("depurar",guias.modo if activa else 0)


func _sincronizar_herramientas() -> void:
	gestor_herramientas.suspender(&"interfaz", not interfaz.visible or menu.visible or lab.visible)


func _contexto_construccion() -> Dictionary:
	return {
		juego = self, mundo = mundo, camara = mundo.get_camera_3d(), terreno = terreno, interfaz = interfaz,
		gestor_herramientas = gestor_herramientas, material = editor.fabrica.material,
		proyectar_cursor = proyectar_cursor_construccion, altura_terreno = _altura_construccion,
		proveedor_parcelas = _parcelas_construccion, proveedor_accesos = _accesos_construccion,
		proveedor_obstaculos = _obstaculos_construccion
	}


func abrir_cierres() -> void:
	gestor_herramientas.activar(GestorHerramientasConstruccion.CIERRES)


func _sincronizar_colisiones_cierres() -> void:
	var ciudad := editor.ciudad
	var cajas: Array = constructor_cierres.colisiones_solidas()
	if ciudad.cajas_cierres != cajas:
		ciudad.cajas_cierres = cajas
		ciudad.revision += 1


func proyectar_cursor_construccion(posicion: Vector2) -> Dictionary:
	var radio := float(Comarca.RADIO)
	return ProyeccionTerreno.proyectar(posicion, lienzo, mundo, _altura_construccion, Rect2(-radio, -radio, radio * 2.0, radio * 2.0))


func _altura_construccion(posicion: Vector2) -> float:
	return mapa.altura(posicion.x, posicion.y) if mapa != null else NAN


func _parcelas_construccion() -> Array[Dictionary]:
	var parcelas: Array[Dictionary] = []
	for objeto: Dictionary in editor.ciudad.objetos.values():
		if objeto.clase != "solar":
			continue
		var medio: Vector2 = objeto.tam * 0.5
		var perimetro := PackedVector3Array()
		for esquina: Vector2 in [-medio, Vector2(medio.x, -medio.y), medio, Vector2(-medio.x, medio.y)]:
			var p: Vector2 = objeto.p + esquina.rotated(float(objeto.giro))
			perimetro.append(Vector3(p.x, _altura_construccion(p), p.y))
		parcelas.append({id = int(objeto.id), perimetro = perimetro,
			p = objeto.p, tam = objeto.tam, giro = objeto.giro})
	return parcelas


func _obstaculos_construccion() -> Array[Dictionary]:
	var obstaculos: Array[Dictionary] = []
	for objeto: Dictionary in editor.ciudad.objetos.values():
		if objeto.clase == "obra":
			obstaculos.append({centro = objeto.p, tam = objeto.tam, giro = objeto.giro})
	for vivienda: Dictionary in editor.ciudad.viviendas_personalizadas.values():
		for caja: Dictionary in vivienda.get("cajas_colision", []):
			obstaculos.append({centro = caja.centro, tam = caja.mitad * 2.0, giro = caja.eje.angle()})
	return obstaculos


func _accesos_construccion() -> Array[Dictionary]:
	var accesos: Array[Dictionary] = []
	for objeto: Dictionary in editor.ciudad.objetos.values():
		if not objeto.get("acceso") is Vector2 or not objeto.get("frente") is Vector2:
			continue
		var acceso: Vector2 = objeto.acceso
		var frente: Vector2 = objeto.frente
		accesos.append({
			id = int(objeto.id), via = int(objeto.get("via", -1)),
			posicion = Vector3(acceso.x, _altura_construccion(acceso), acceso.y),
			frente = Vector3(frente.x, _altura_construccion(frente), frente.y)
		})
	return accesos


func _mensaje_construccion(id: StringName, texto: String, _nivel: String) -> void:
	if id != GestorHerramientasConstruccion.VIAL:
		menu.notificar(texto)


func guardar() -> void:
	var dir := "res://captures/sprint_01/final"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var nombre := Time.get_datetime_string_from_system().replace(":","-")
	var salida := dir+"/F5_"+nombre+"_"+str(Time.get_ticks_msec())+".png"
	var vista := mundo if preset==4 else get_viewport()
	if await Captura.guardar(vista,salida)!=OK:
		push_error("No se pudo guardar la captura")


func estadisticas() -> void:
	panel.actualizar()

func ajustar_vidrio(i: int) -> void:
	preferencias.vidrio = i
	preferencias.aplicar(self)

func ocultar_hud() -> void:
	if not hud.is_empty():
		return
	for nodo: Control in [editor,panel,leyenda,diagnostico]:
		hud[nodo] = nodo.visible
		nodo.hide()

func restaurar_hud() -> void:
	for nodo: Control in hud:
		nodo.visible = hud[nodo]
	hud.clear()
	if guias.modo:
		explicar()
	if editor.visible:
		editor.actualizar_reticula()

func capa(i: int) -> void:
	guias.seleccionado = camara.seguimiento
	if editor.ciudad:
		cambios_capa = editor.ciudad.revision
	guias.mostrar(i,mapa,bosque.efectivas() if i==7 else bosque.posiciones,trafico)
	diagnostico.visible = i==4 and not lab.visible and not menu.visible and interfaz.visible
	if leyenda.is_inside_tree():
		explicar()
	terreno.material.set_shader_parameter("depurar",i if interfaz.visible else 0)


func ubicar_leyenda() -> void:
	if not leyenda.visible:
		return
	var vis := get_viewport().get_visible_rect().size
	var lx := floorf(maxf(8.,vis.x-leyenda.size.x-16.))
	var ly := 16.
	if mando_tiempo and mando_tiempo.is_visible_in_tree():
		var mr := mando_tiempo.get_global_rect()
		if mr.end.x+10.>lx:
			ly = floorf(mr.end.y+8.)
	var objetivo := Vector2(lx,ly)
	if leyenda.position!=objetivo:
		leyenda.position = objetivo


func explicar() -> void:
	var i := guias.modo
	leyenda.visible = i>0
	if not i:
		return
	var texto: String = Lab.LEYENDAS[i]
	var compacto := get_viewport().get_visible_rect().size.y<700.
	var tam := 13 if compacto and i==4 else 15
	if leyenda.get_theme_font_size("font_size")!=tam:
		leyenda.add_theme_font_size_override("font_size",tam)
	if i==4 and trafico.desvio:
		if compacto and camara.seguimiento>=0:
			texto = "Red vial   /   Tab para seguir"
		texto += preload("res://ui/informe_trafico.gd").resumen(trafico,camara.seguimiento)
	elif i in [2,8,9] and editor.is_inside_tree():
		var p := editor.punto(get_viewport().get_mouse_position())
		if p.is_finite() and p.abs().x<=255 and p.abs().y<=255:
			var agua := .5+.5*mapa.humedad.get_noise_2d(p.x,p.y)
			if i==8:
				var dx := mapa.altura(p.x+1,p.y)-mapa.altura(p.x-1,p.y)
				var dz := mapa.altura(p.x,p.y+1)-mapa.altura(p.x,p.y-1)
				texto += "\nCursor · %.1f %%"%(Vector2(dx,dz).length()*50)
			else:
				texto += "\nCursor · humedad %.2f"%agua
				if i==2:
					texto += " · bosque %.2f · mancha %.2f"%[mapa.bosque(p.x,p.y),.5+.5*mapa.mancha.get_noise_2d(p.x,p.y)]
	var texto_nuevo := texto
	if leyenda.text!=texto_nuevo:
		leyenda.text = texto_nuevo
		leyenda.reset_size()
	ubicar_leyenda()

func ajustes() -> Dictionary:
	var valores := {"foco":camara.foco,"preset":preset,"hora":hora,"calidad":calidad,"capa":guias.modo,"semilla":semilla,
		"zoom":camara.objetivo,"giro":wrapf(camara.giro,-180,180),"angulo":camara.angulo,
		"sombras":int(sombras),"faros":modo_faros,"contraste":contraste,"saturacion":saturacion,
		"arboles":densidad.x,"pasto":densidad.y,"flores":densidad.z,"viento":viento,"cantidad":cantidad,"kmh":kmh,
		"escenario":1 if generador==Comarca.TRAVESIA else 0,"densidad_transito":densidad_transito}
	valores.merge(entorno.controles)
	return valores


func _proteger_semilla() -> void:
	menu.notificar(AVISO_SEMILLA)
	if lab.visible:
		lab.campos.semilla.value = semilla
		lab.mensaje.text = "Semilla protegida · Esc → Nuevo mundo"


func mundo_construido() -> bool:
	if not editor.ciudad:
		return false
	var cierres: Dictionary = constructor_cierres.info()
	return (editor.ciudad.siguiente != 1 or not editor.ciudad.talados.is_empty()
		or not editor.ciudad.viviendas_personalizadas.is_empty() or not editor.ciudad.terreno_mods.is_empty()
		or int(cierres.cierres) > 0 or int(cierres.puertas) > 0)


func aplicar(v: Dictionary) -> void:
	var cambia_mapa := semilla!=int(v.semilla) or int(v.get("escenario",int(mapa.lineal)))!=int(mapa.lineal)
	if cambia_mapa and mundo_construido():
		_proteger_semilla()
		return
	var cantidad_previa := cantidad
	var densidad_previa := densidad_transito
	menu.cambios = true
	camara.foco = v.get("foco",Vector3.ZERO)
	camara.velocidad = Vector2.ZERO
	var nuevo := Vector3(v.arboles,v.pasto,v.flores)
	var repoblar: bool = nuevo!=densidad or calidad!=v.calidad
	densidad = nuevo
	calidad = v.calidad
	cantidad = int(v.cantidad)
	kmh = v.kmh
	densidad_transito = float(v.get("densidad_transito",densidad_transito))
	var travesia := int(v.get("escenario",1 if generador==Comarca.TRAVESIA else 0))==1
	if semilla!=int(v.semilla) or travesia!=(generador==Comarca.TRAVESIA):
		semilla = int(v.semilla)
		generador = Comarca.TRAVESIA if travesia else (Comarca.HISTORICO if semilla==SEMILLA else Comarca.ACTUAL)
		if not lab.visible:
			menu.nueva_identidad()
			menu.cambios = true
		generar()
	else:
		# Aplicar otro ensayo de luz, cámara o velocidad conserva los viajes.
		if (densidad_transito!=densidad_previa if mapa.lineal else cantidad!=cantidad_previa):
			reiniciar()
		elif not is_equal_approx(trafico.limite,kmh/3.6):
			for u in trafico.flota:
				u.deseada *= (kmh/3.6)/trafico.limite
			trafico.limite = kmh/3.6
		if repoblar:
			plantar()
	sombras = bool(v.sombras)
	ensayo_faros = int(v.faros)
	viento = v.viento
	saturacion = v.saturacion
	contraste = v.contraste
	lienzo.material.set_shader_parameter("saturacion",saturacion)
	lienzo.material.set_shader_parameter("contraste",contraste)
	hora_temporal = -1.
	entorno.configurar_ensayo(v)
	configurar_medicion({"modo":"lab","hora":v.hora,"preset":v.preset,"zoom":v.zoom,"angulo":v.angulo,"giro":v.giro})
	paso_fijo = false
	capa(v.capa)
	lab.mensaje.text = "Comparación aplicada"


func predeterminado() -> void:
	camara.restaurar()
	anterior = 2
	aplicar({"preset":2,"hora":1,"calidad":1,"capa":0,"semilla":semilla if mundo_construido() else SEMILLA,"zoom":54,"giro":0,"angulo":50,
		"sombras":1,"faros":1,"contraste":1.,"saturacion":1.,"arboles":1.,"pasto":1.,"flores":1.,
		"viento":.52,"cantidad":28,"kmh":64.,"escenario":1 if generador==Comarca.TRAVESIA else 0,"densidad_transito":densidad_transito})
	lab.sincronizar(ajustes())
