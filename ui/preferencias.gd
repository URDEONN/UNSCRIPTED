extends RefCounted
## Preferencias del equipo. Nunca se incluyen en los mundos ni en los ensayos.
const Estilo = preload("res://ui/estilo_comarca.gd")
const Mandos = preload("res://core/mandos.gd")
const TAM := [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]
const ESCALAS := [.85,1.,1.15,1.3]
const LIMITES := [0,60,90,120,144]
const VALORES := ["monitor","escala","barra","miniaturas","vidrio","movimiento","animar","contraste","ayuda","teclas","pantalla","preset","calidad","sombras"]
var ruta := "user://interfaz.cfg"
var monitor := 0
var escala := 1
var barra := 80
var miniaturas := 60
var vidrio := 2
var movimiento := false
var animar := true
var contraste := false
var ayuda := true
var teclas := {}
var pantalla := {}
var preset := 2
var calidad := 1
var sombras := true

func cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ruta)!=OK:
		return
	for clave: String in VALORES:
		var valor = cfg.get_value("ui",clave,get(clave))
		if typeof(valor)==typeof(get(clave)):
			set(clave,valor)
	monitor = clampi(monitor,0,2)
	escala = clampi(escala,0,3)
	barra = clampi(barra,40,150)
	miniaturas = clampi(miniaturas,40,150)
	vidrio = clampi(vidrio,0,2)
	preset = clampi(preset,0,4)
	calidad = clampi(calidad,0,2)

func guardar() -> void:
	var cfg := ConfigFile.new()
	for clave: String in VALORES:
		cfg.set_value("ui",clave,get(clave))
	if cfg.save(ruta)!=OK:
		push_warning("No se pudo guardar interfaz.cfg")

func aplicar(j: Node) -> void:
	Estilo.animar = animar and not movimiento
	Estilo.ayuda = ayuda
	Estilo.contraste = contraste
	Estilo.vidrio = vidrio
	for fondo in j.get_tree().get_nodes_in_group("vidrios"):
		Estilo.refrescar(fondo)
	for control in j.get_tree().get_nodes_in_group("ayuda_ui"):
		control.tooltip_text = control.get_meta("pista") if ayuda else ""
	j.panel.compacto = monitor==1
	j.panel.visible = monitor!=0 and not j.menu.visible and not j.lab.visible
	j.panel.actualizar()
	escalar(j.get_window())
	for clave: String in Mandos.TECLAS:
		var tecla := InputEventKey.new()
		tecla.keycode = teclas.get(clave,Mandos.TECLAS[clave])
		InputMap.action_erase_events(clave)
		InputMap.action_add_event(clave,tecla)

func escalar(w: Window) -> void:
	var factor := minf(ESCALAS[escala],minf(w.size.x/950.,w.size.y/536.))
	if not is_equal_approx(w.content_scale_factor,factor):
		w.content_scale_factor = maxf(.5,factor)

func estado(w: Window) -> Dictionary:
	return {modo=2 if w.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else int(w.borderless),
		tam=w.size,pos=w.position,vsync=DisplayServer.window_get_vsync_mode(),fps=Engine.max_fps}

func mostrar(w: Window,p: Dictionary) -> void:
	if p.is_empty() or DisplayServer.get_name()=="headless":
		return
	if p.get("modo")==2:
		w.mode = Window.MODE_FULLSCREEN
	else:
		w.mode = Window.MODE_WINDOWED
		w.borderless = p.get("modo")==1
		var area := DisplayServer.screen_get_usable_rect(w.current_screen)
		w.size = Vector2i(p.get("tam",TAM[0])).clamp(Vector2i(960,540),area.size)
		w.position = p.get("pos",area.position+(area.size-w.size)/2)
	DisplayServer.window_set_vsync_mode(p.get("vsync",DisplayServer.VSYNC_ENABLED))
	Engine.max_fps = p.get("fps",0)
