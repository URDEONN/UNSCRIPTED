extends PanelContainer
## Panel técnico desplegable de la vista de diagnóstico de tráfico (capa 4).
## Secciones plegables; las métricas sin fuente muestran «Sin datos».
const Estilo = preload("res://ui/estilo_comarca.gd")
const Datos = preload("res://ui/diagnostico_datos.gd")
const SIN_DATOS := "Sin datos"

var juego: Node
var datos := Datos.new()
var encabezado := Button.new()
var cuerpo := VBoxContainer.new()
var secciones := {}
var _visto := -1

func montar(j: Node) -> void:
	juego = j
	theme = Estilo.tema()
	Estilo.cristal(self,j,16,9,15)
	var columna := VBoxContainer.new()
	add_child(columna)
	columna.add_child(encabezado)
	encabezado.text = "DIAGNÓSTICO  ▾"
	encabezado.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Estilo.plano(encabezado,19)
	encabezado.custom_minimum_size.y = 38
	encabezado.pressed.connect(_alternar)
	columna.add_child(cuerpo)
	_seccion("Flota")
	_seccion("Demanda urbana")
	_seccion("Red vial")
	_seccion("Tick de simulación")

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
		reset_size.call_deferred())
	cuerpo.add_child(b)
	cuerpo.add_child(l)
	secciones[titulo] = l

func _alternar() -> void:
	cuerpo.visible = not cuerpo.visible
	encabezado.text = "DIAGNÓSTICO  "+("▾" if cuerpo.visible else "▸")
	Estilo.aparecer(self)
	reset_size.call_deferred()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not juego:
		return
	# Esquina inferior derecha del visor, separado de la leyenda superior.
	var vis := get_viewport().get_visible_rect().size
	var objetivo := Vector2(maxf(0.,vis.x-size.x-16.),maxf(0.,vis.y-size.y-16.))
	if position!=objetivo:
		position = objetivo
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

func _pintar() -> void:
	var d: Dictionary = datos.datos()
	var f: Dictionary = d.get("flota",{})
	secciones["Flota"].text = _flota(f)
	secciones["Demanda urbana"].text = _demanda(d.get("demanda",{}))
	secciones["Red vial"].text = _red(d.get("red",{}))
	secciones["Tick de simulación"].text = _tick(d.get("tick",{}))
	reset_size.call_deferred()

func _flota(f: Dictionary) -> String:
	if f.is_empty():
		return SIN_DATOS
	var s := "%s vehículos · %s circulando · %s detenidos"%[
		_num(f.total),_num(f.circulando),_num(f.detenidos)]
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
	var s := "Accesibles: %s viviendas · %s comercios · %s servicios"%[
		_num(a.get("residencia")),_num(a.get("comercio")),_num(a.get("servicio"))]
	s += "\nViajes: %s pendientes · atendidas %s · %s canceladas · %s rechazadas · %s descartadas"%[
		_num(d.get("pendientes")),SIN_DATOS if d.get("atendidas")==null else str(d.atendidas),
		_num(d.get("canceladas")),_num(d.get("rechazadas")),_num(d.get("descartadas"))]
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
