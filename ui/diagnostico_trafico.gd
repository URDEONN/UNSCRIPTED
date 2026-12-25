extends PanelContainer
## Panel técnico desplegable de la vista de diagnóstico de tráfico (capa 4).
## Secciones plegables; las métricas sin fuente muestran «Sin datos».
const Estilo = preload("res://ui/estilo_comarca.gd")
const Datos = preload("res://ui/diagnostico_datos.gd")
const SIN_DATOS := "Sin datos"

var juego: Node
var datos := Datos.new()
var encabezado := Button.new()
var scroll := ScrollContainer.new()
var cuerpo := VBoxContainer.new()
var secciones := {}
var _visto := -1
var _disponible := 600.

func montar(j: Node) -> void:
	juego = j
	datos.montar(j)
	theme = Estilo.tema()
	Estilo.cristal(self,j,16,9,15)
	var columna := VBoxContainer.new()
	add_child(columna)
	columna.add_child(encabezado)
	encabezado.text = "DIAGNÓSTICO  ▾"
	encabezado.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Estilo.plano(encabezado,19)
	encabezado.custom_minimum_size = Vector2(170,44)
	encabezado.pressed.connect(_alternar)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna.add_child(scroll)
	scroll.add_child(cuerpo)
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seccion("Flota")
	_seccion("Demanda urbana")
	_seccion("Red vial")
	_seccion("Tick de simulación")
	_ajustar_scroll()

## El scroll no propaga el mínimo del contenido: se fija a partir de las
## secciones visibles, recortado al alto disponible para que el panel quepa.
func _ajustar_scroll() -> void:
	var m := cuerpo.get_combined_minimum_size()
	scroll.custom_minimum_size = Vector2(m.x,clampf(m.y,60.,maxf(60.,_disponible-72.)))

func _seccion(titulo: String) -> void:
	var b := Button.new()
	b.text = titulo+"  ▾"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Estilo.plano(b,16)
	b.custom_minimum_size.y = 32
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 340
	l.add_theme_font_size_override("font_size",14)
	l.text = SIN_DATOS
	l.set_meta("abierto",true)
	b.pressed.connect(func() -> void:
		var abierto: bool = not l.get_meta("abierto")
		l.set_meta("abierto",abierto)
		l.visible = abierto
		b.text = titulo+"  "+("▾" if abierto else "▸")
		_ajustar_scroll()
		reset_size())
	cuerpo.add_child(b)
	cuerpo.add_child(l)
	secciones[titulo] = l

func _alternar() -> void:
	scroll.visible = not scroll.visible
	encabezado.text = "DIAGNÓSTICO  "+("▾" if scroll.visible else "▸")
	Estilo.aparecer(self)
	reset_size()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not juego:
		return
	datos.paso(delta)
	if datos.actualizado!=_visto:
		_visto = datos.actualizado
		_pintar()
	var vis := get_viewport().get_visible_rect().size
	# Márgenes dinámicos: por encima de la barra de accesos (CONSTRUIR/MENÚ)
	# y por debajo de la leyenda de la capa activa cuando comparte columna.
	var margen := 16.
	var acc = juego.get("mando_tiempo")
	if acc:
		var barra = acc.get("accesos")
		if barra and barra.is_visible_in_tree():
			margen = maxf(margen,vis.y-barra.get_global_rect().position.y+8.)
	var tope := 16.
	var ley = juego.get("leyenda")
	if ley and ley.is_visible_in_tree():
		tope = maxf(tope,(ley as Control).get_global_rect().end.y+8.)
	_disponible = maxf(120.,vis.y-tope-margen)
	_ajustar_scroll()
	reset_size()
	var objetivo := Vector2(maxf(0.,vis.x-size.x-16.),maxf(0.,vis.y-size.y-margen))
	if position!=objetivo:
		position = objetivo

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

func _pintar() -> void:
	var d: Dictionary = datos.datos()
	var f: Dictionary = d.get("flota",{})
	secciones["Flota"].text = _flota(f)
	secciones["Demanda urbana"].text = _demanda(d.get("demanda",{}))
	secciones["Red vial"].text = _red(d.get("red",{}))
	secciones["Tick de simulación"].text = _tick(d.get("tick",{}))

func _flota(f: Dictionary) -> String:
	if f.is_empty():
		return SIN_DATOS
	# El total de vehículos ya lo muestra el monitor de rendimiento.
	var s := "%s circulando · %s detenidos"%[
		_num(f.circulando),_num(f.detenidos)]
	if f.get("reserva")!=null:
		s += "\nReserva externa: %s"%f.reserva
	if f.get("urbanos",-1)>=0:
		s += "\nUrbanos %s · interurbanos %s"%[f.urbanos,f.interurbanos]
	else:
		s += "\nUrbanos/interurbanos: "+SIN_DATOS
	s += "\nCategorías: "+_lineas(f.get("categorias",{}))
	return s

func _demanda(d: Dictionary) -> String:
	if d.is_empty():
		return SIN_DATOS
	var a: Dictionary = d.get("accesibles",{})
	var s := ("Estimación · demanda aún no conectada a la simulación\n" if d.get("estimada") else "")+\
		"Accesibles: %s viviendas · %s comercios · %s servicios · %s portales"%[
		_num(a.get("residencia")),_num(a.get("comercio")),_num(a.get("servicio")),
		_num(d.get("portales"))]
	s += "\nViajes: %s pendientes · atendidas %s · %s canceladas · %s rechazadas · %s descartadas"%[
		_num(d.get("pendientes")),SIN_DATOS if d.get("atendidas")==null else str(d.atendidas),
		_num(d.get("canceladas")),_num(d.get("rechazadas")),_num(d.get("descartadas"))]
	var ab: Dictionary = d.get("ambitos",{})
	if not ab.is_empty():
		s += "\nÁmbito: %s urbanos · %s interurbanos"%[
			_num(ab.get("urbano")),_num(ab.get("interurbano"))]
	s += "\nMotivos: "+_lineas(d.get("motivos",{}))
	s += "\nFranja %s · por franja: %s"%[d.get("franja",SIN_DATOS),_lineas(d.get("franjas",{}))]
	s += "\nEspera media %s s · máx %s s"%[_real(d.get("espera_media")),_real(d.get("espera_max"))]
	return s

func _red(r: Dictionary) -> String:
	if r.is_empty():
		return SIN_DATOS
	var s := "%s carriles · %s accesos sin retorno · %s errores de red"%[
		_num(r.get("carriles")),_num(r.get("rechazos")),_num(r.get("errores"))]
	s += "\nMotivos de rechazo: "+_lineas(r.get("motivos",{}))
	return s

func _tick(t: Dictionary) -> String:
	if t.is_empty():
		return SIN_DATOS
	return "Plan %s · arbitraje %s · diagnóstico %s µs/paso"%[
		_real(t.get("plan")),_real(t.get("arbitraje")),_real(t.get("diagnostico"))]
