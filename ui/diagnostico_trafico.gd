extends PanelContainer
## Panel técnico desplegable de la vista de diagnóstico de tráfico (capa 4).
## Dimensiones y posición estables: solo recalcula geometría ante eventos
## discretos (resolución, visibilidad de controles vecinos o plegado).
const Estilo = preload("res://ui/estilo_comarca.gd")
const Datos = preload("res://ui/diagnostico_datos.gd")
const SIN_DATOS := "Sin datos"
const ANCHO_PANEL := 364.
const ANCHO_TEXTO := 312.
const MARGEN_DER := 16.
const CABECERA_H := 64.

var juego: Node
var datos := Datos.new()
var encabezado := Button.new()
var scroll := ScrollContainer.new()
var cuerpo := VBoxContainer.new()
var secciones := {}
var _visto := -1
var _plegado := false
var _ultimo_rect := Rect2()
var _reubicacion_pendiente := false

func montar(j: Node) -> void:
	juego = j
	datos.montar(j)
	theme = Estilo.tema()
	Estilo.cristal(self,j,14,8,14)
	custom_minimum_size = Vector2(ANCHO_PANEL,0.)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_END
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation",4)
	add_child(columna)
	columna.add_child(encabezado)
	encabezado.text = "DIAGNÓSTICO  ▾"
	encabezado.alignment = HORIZONTAL_ALIGNMENT_LEFT
	encabezado.focus_mode = Control.FOCUS_NONE
	Estilo.plano(encabezado,18)
	encabezado.custom_minimum_size = Vector2(ANCHO_PANEL-28.,38.)
	encabezado.pressed.connect(_alternar)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(ANCHO_PANEL-28.,180.)
	columna.add_child(scroll)
	scroll.add_child(cuerpo)
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation",4)
	_seccion("Flota")
	_seccion("Demanda urbana")
	_seccion("Estacionamiento")
	_seccion("Red vial")
	_seccion("Tick de simulación")
	get_viewport().size_changed.connect(_programar_reubicar)
	visibility_changed.connect(_programar_reubicar)
	var acc = j.get("mando_tiempo")
	if acc and acc.get("accesos"):
		acc.accesos.visibility_changed.connect(_programar_reubicar)
	var ed = j.get("editor")
	if ed is Control:
		ed.visibility_changed.connect(_programar_reubicar)
		ed.resized.connect(_programar_reubicar)
	if acc is Control:
		acc.resized.connect(_programar_reubicar)
	var ley = j.get("leyenda")
	if ley is Control:
		ley.visibility_changed.connect(_programar_reubicar)
		ley.resized.connect(_programar_reubicar)
	_reubicar.call_deferred()

func _seccion(titulo: String) -> void:
	var b := Button.new()
	b.text = titulo+"  ▾"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	Estilo.plano(b,15)
	b.custom_minimum_size = Vector2(ANCHO_TEXTO,28.)
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(ANCHO_TEXTO,0.)
	l.add_theme_font_size_override("font_size",13)
	l.text = SIN_DATOS
	l.set_meta("abierto",true)
	b.pressed.connect(func() -> void:
		var abierto: bool = not bool(l.get_meta("abierto"))
		l.set_meta("abierto",abierto)
		l.visible = abierto
		b.text = titulo+"  "+("▾" if abierto else "▸")
		_programar_reubicar())
	cuerpo.add_child(b)
	cuerpo.add_child(l)
	secciones[titulo] = l

func _alternar() -> void:
	_plegado = not _plegado
	scroll.visible = not _plegado
	encabezado.text = "DIAGNÓSTICO  "+("▸" if _plegado else "▾")
	Estilo.aparecer(self)
	_reubicar()

func _programar_reubicar() -> void:
	if _reubicacion_pendiente:
		return
	_reubicacion_pendiente = true
	_reubicar.call_deferred()

## Recalcula posición y altura máxima exclusivamente ante eventos discretos.
## Usa coordenadas enteras para evitar oscilaciones por redondeo subpíxel.
func _reubicar() -> void:
	_reubicacion_pendiente = false
	if not is_inside_tree() or not juego:
		return
	var vis := get_viewport().get_visible_rect().size
	var margen_inf := 14.
	var acc = juego.get("mando_tiempo")
	if acc and acc.get("accesos") and acc.accesos.is_visible_in_tree():
		var ar: Rect2 = acc.accesos.get_global_rect()
		margen_inf = maxf(margen_inf,vis.y-ar.position.y+8.)
	var ed = juego.get("editor")
	if ed is Control and ed.is_visible_in_tree():
		# En modo construcción (B), situar el panel por encima de la barra inferior sin solape.
		var er: Rect2 = ed.get_global_rect()
		margen_inf = maxf(margen_inf,vis.y-er.position.y+8.)
	var tope := 16.
	var ley = juego.get("leyenda")
	if ley is Control and ley.is_visible_in_tree():
		var lr: Rect2 = ley.get_global_rect()
		if lr.end.x>=vis.x-ANCHO_PANEL-MARGEN_DER:
			tope = maxf(tope,lr.end.y+8.)
	if acc is Control and acc.is_visible_in_tree():
		var mr: Rect2 = acc.get_global_rect()
		if mr.end.x>=vis.x-ANCHO_PANEL-MARGEN_DER:
			tope = maxf(tope,mr.end.y+8.)
	var max_alto := floorf(maxf(56.,vis.y-tope-margen_inf))
	var alto_panel := 54. if _plegado else minf(max_alto,floorf(maxf(120.,minf(360.,max_alto))))
	var alto_scroll := floorf(maxf(44.,alto_panel-CABECERA_H))
	if not _plegado:
		scroll.custom_minimum_size = Vector2(ANCHO_PANEL-28.,alto_scroll)
	var nuevo_tam := Vector2(floorf(ANCHO_PANEL),floorf(alto_panel))
	var nueva_pos := Vector2(
		floorf(maxf(8.,vis.x-nuevo_tam.x-MARGEN_DER)),
		floorf(maxf(8.,vis.y-nuevo_tam.y-margen_inf))
	)
	var rect := Rect2(nueva_pos,nuevo_tam)
	if rect!=_ultimo_rect:
		_ultimo_rect = rect
		size = nuevo_tam
		position = nueva_pos

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not juego:
		return
	datos.paso(delta)
	if datos.actualizado!=_visto:
		_visto = datos.actualizado
		_pintar()

static func _num(v: Variant) -> String:
	return str(v) if v!=null else "—"

static func _real(v: Variant,decimales := 1) -> String:
	if v==null:
		return SIN_DATOS
	return (("%."+str(decimales)+"f")%v).replace(".",",")

static func _lineas(mapa: Dictionary) -> String:
	var partes := []
	for f: Dictionary in Datos.conteo(mapa):
		partes.append("%s %d"%[f.clave,f.cuenta])
	return " · ".join(partes) if not partes.is_empty() else "—"

func _set_texto(clave: String,nuevo: String) -> void:
	var l: Label = secciones[clave]
	if l.text!=nuevo:
		l.text = nuevo

func _pintar() -> void:
	var prev_scroll := scroll.scroll_vertical
	var d: Dictionary = datos.datos()
	_set_texto("Flota",_flota(d.get("flota",{})))
	_set_texto("Demanda urbana",_demanda(d.get("demanda",{})))
	_set_texto("Estacionamiento",_estacionamiento(d.get("estacionamiento",{})))
	_set_texto("Red vial",_red(d.get("red",{}),d.get("recuperacion",{})))
	_set_texto("Tick de simulación",_tick(d.get("tick",{})))
	if scroll.scroll_vertical!=prev_scroll:
		scroll.scroll_vertical = prev_scroll

func _flota(f: Dictionary) -> String:
	if f.is_empty():
		return SIN_DATOS
	var s := "Activos %s · circulando %s · detenidos %s · estacionados %s"%[
		_num(f.get("activos")),_num(f.circulando),_num(f.detenidos),_num(f.get("estacionados",0))]
	s += "\nReserva externa: %s (p95 %s s · máx %s s)"%[
		_num(f.get("reserva",0)),_real(f.get("espera_reserva_p95",0.)),_real(f.get("espera_reserva_max",0.))]
	s += "\nCategorías: "+_lineas(f.get("categorias",{}))
	return s

func _demanda(d: Dictionary) -> String:
	if d.is_empty():
		return SIN_DATOS
	var a: Dictionary = d.get("accesibles",{})
	var s := "Edificios: %s viv · %s com · %s serv · %s portales"%[
		_num(a.get("residencia")),_num(a.get("comercio")),_num(a.get("servicio")),
		_num(d.get("portales"))]
	s += "\nGenerada %s · atendida %s · en curso %s · pendiente %s"%[
		_num(d.get("generadas")),_num(d.get("atendidas")),_num(d.get("en_curso")),_num(d.get("pendientes"))]
	s += "\nRechazada %s · cancelada %s · descartada %s"%[
		_num(d.get("rechazadas")),_num(d.get("canceladas")),_num(d.get("descartadas"))]
	s += "\nCobertura: %s/%s (%s%%)"%[
		_num(d.get("visitados",0)),_num(d.get("total_edificios",0)),_real(d.get("pct_cobertura",0.))]
	s += "\nMotivos: "+_lineas(d.get("motivos",{}))
	s += "\nFranja %s · espera media %s s · máx %s s"%[
		d.get("franja",SIN_DATOS),_real(d.get("espera_media")),_real(d.get("espera_max"))]
	return s

func _estacionamiento(e: Dictionary) -> String:
	if e.is_empty():
		return SIN_DATOS
	return "Ocupadas %s · ingresos %s · salidas %s\nGarajes casa %s · Comisaría P02 %s"%[
		_num(e.get("plazas_ocupadas",0)),_num(e.get("total_ingresos",0)),_num(e.get("total_salidas",0)),
		_num(e.get("estacionamientos_casa",0)),_num(e.get("estacionamientos_policia",0))]

func _red(r: Dictionary,rec: Dictionary) -> String:
	if r.is_empty():
		return SIN_DATOS
	var s := "%s carriles · %s vías activas · %s sin retorno · %s errores"%[
		_num(r.get("carriles")),_num(r.get("vias_activas",0)),_num(r.get("rechazos")),_num(r.get("errores"))]
	s += "\nRutas únicas %s · repetidas %s"%[_num(r.get("rutas_unicas",0)),_num(r.get("rutas_repetidas",0))]
	if not rec.is_empty():
		s += "\nBloqueos %s · recuperados %s · irrec %s"%[
			_num(rec.get("bloqueos_detectados",0)),
			_num(rec.get("recuperaciones_exitosas",0)),
			_num(rec.get("bloqueos_irrecuperables",0))]
	return s

func _tick(t: Dictionary) -> String:
	if t.is_empty():
		return SIN_DATOS
	return "Plan %s · arbitraje %s · diagnóstico %s µs/paso"%[
		_real(t.get("plan")),_real(t.get("arbitraje")),_real(t.get("diagnostico"))]
