extends Node

const Comarca = preload("res://world/generation/comarca.gd")
const Terreno = preload("res://world/terrain/superficie.gd")
const Aerea = preload("res://rendering/camera/aerea.gd")
const Mandos = preload("res://core/mandos.gd")
const RES := [Vector2i(480,270),Vector2i(640,360),Vector2i(960,540),Vector2i(1920,1080),Vector2i(720,720)]
const HORAS := [
	[-36,-45,1.05,0.52,"ffdda8"],[-61,-34,1.03,0.49,"fff1d9"],
	[-27,65,1.22,0.43,"ffcb8e"],[-55,-28,0.42,0.82,"e3e6e7"]
]
const SEMILLA := 37127
var mundo := SubViewport.new()
var lienzo := TextureRect.new()
var interfaz := CanvasLayer.new()
var camara := Aerea.new()
var sol := DirectionalLight3D.new()
var ambiente := Environment.new()
var terreno := Terreno.new()
var bosque := preload("res://world/vegetation/bosque.gd").new()
var mapa: Comarca
var preset := 2
var anterior := 2
var hora := 1
var calidad := 1
var sombras := true
var pausado := false
var tiempo := 0.0
var controlado := false
var semilla := SEMILLA
var densidad := Vector3.ONE
var viento := 0.52
var direccion := Vector2(.93,.36)
var rapidez := 1.3


func _ready() -> void:
	Mandos.instalar()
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
	var cielo := WorldEnvironment.new()
	cielo.environment = ambiente
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color("949786")
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color("cbd2dd")
	mundo.add_child(cielo)
	mundo.add_child(sol)
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sol.shadow_bias = 0.045
	sol.shadow_normal_bias = 0.65
	iluminar()
	add_child(interfaz)
	generar()
	print("UNSCRIPTED_RURAL_OK ",metricas())


func generar() -> void:
	if terreno.is_inside_tree():
		terreno.free()
		terreno = Terreno.new()
	mapa = Comarca.new(semilla)
	mundo.add_child(terreno)
	terreno.construir(mapa)
	if not bosque.is_inside_tree():
		mundo.add_child(bosque)
	plantar()
	tiempo = 0.0


func plantar() -> void:
	bosque.densidad = densidad
	bosque.calidad = calidad
	if "vivero=1" in OS.get_cmdline_user_args():
		bosque.limpiar()
		bosque.muestra(mapa)
	else:
		bosque.poblar(mapa)


func iluminar() -> void:
	var h: Array = HORAS[hora]
	sol.rotation_degrees = Vector3(h[0],h[1],0)
	sol.light_energy = h[2]
	sol.light_color = Color(h[4])
	sol.shadow_enabled = sombras
	sol.shadow_opacity = 0.92 if hora!=3 else 0.48
	sol.directional_shadow_max_distance = [212,240,300][calidad]
	ambiente.ambient_light_energy = h[3]
	ambiente.ssao_enabled = calidad == 2 and RenderingServer.get_current_rendering_method()=="forward_plus"


func encuadrar() -> void:
	mundo.size = RES[preset]
	var ventana := get_viewport().get_visible_rect().size
	var factor := (ventana/Vector2(mundo.size))
	lienzo.size = Vector2(mundo.size)*minf(factor.x,factor.y)
	lienzo.position = (ventana-lienzo.size)*0.5


func _process(dt: float) -> void:
	if controlado:
		return
	if not pausado:
		tiempo += dt
		bosque.soplar(tiempo,viento,direccion,rapidez)
	camara.mover(dt)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("arrastre"):
		camara.arrastrando = true
	elif e.is_action_released("arrastre"):
		camara.arrastrando = false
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
	elif e.is_action_pressed("ocultar"):
		interfaz.visible = not interfaz.visible
	elif e.is_action_pressed("regenerar"):
		semilla += 1
		generar()
	elif e.is_action_pressed("pixel") or e.is_action_pressed("cuadrado"):
		var nuevo := 3 if e.is_action_pressed("pixel") else 4
		if preset < 3:
			anterior = preset
		preset = anterior if preset == nuevo else nuevo
		encuadrar()
	elif e.is_action_pressed("hora"):
		hora = (hora+1)%4
		iluminar()


func configurar_medicion(o: Dictionary) -> bool:
	preset = int(o.get("preset",preset))
	hora = int(o.get("hora",hora))
	calidad = int(o.get("calidad",calidad))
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
	controlado = o.get("modo","foto")=="foto"
	tiempo = 0.0
	bosque.soplar(tiempo,viento,direccion,rapidez)
	return true


func metricas() -> Dictionary:
	return {"semilla":semilla,"instancias":bosque.total,"altura":camara.size,"angulo":camara.angulo,"giro":camara.giro,
		"hora":hora,"interna":str(mundo.size),"calidad":calidad,"ruta_m":mapa.longitud}
