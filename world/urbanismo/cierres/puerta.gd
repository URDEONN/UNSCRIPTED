extends Node3D
## Puerta/portón funcional del constructor 02E (fase B6).
##
## La hoja pivota en sus bisagras (batientes) o se desliza (corredor).
## Estado abierto/cerrado persistible; `colision()` expone la caja para el
## adaptador de vehículos/peatones. No usa física del motor.

signal estado_cambiado(abierta: bool)

const Geo = preload("res://rendering/geometria.gd")
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const HIERRO := Color("3a4140")
const ACERO := Color(.23, .26, .25, .8)
const MADERA := Color(.48, .35, .24, .1)
const MADERA_OSC := Color(.30, .225, .155, .1)

var tipo := "peatonal"           ## peatonal | porton_doble | porton_corredera | porton_madera | vehicular
var ancho := 1.0
var alto := 1.0
var abierta := false
var material: Material

var _apertura := 0.0
var _dir := Vector3.RIGHT
var _largo := 1.0
var _bisagra := Node3D.new()
var _hoja2 := Node3D.new()
var _corredor := Node3D.new()
var _a := Vector3.ZERO
var _b := Vector3.ZERO


func _init() -> void:
	add_child(_bisagra)
	add_child(_hoja2)
	add_child(_corredor)
	_hoja2.visible = false
	_corredor.visible = false


## Construye la puerta entre `a` y `b` (Vector3 sobre el terreno).
func configurar(a: Vector3, b: Vector3, p_tipo: String, p_ancho: float, p_alto: float, p_material: Material = null) -> void:
	tipo = p_tipo
	material = p_material
	_a = a
	_b = b
	ancho = maxf(0.6, p_ancho)
	alto = maxf(1.2, p_alto)
	var d := b - a
	d.y = 0.0
	_dir = d.normalized() if d.length() > 0.01 else Vector3.RIGHT
	_largo = maxf(ancho, d.length() * 0.98)
	position = Vector3((a.x + b.x) * .5, minf(a.y, b.y), (a.z + b.z) * .5)
	# La hoja crece a lo largo del +X local: orientar el nodo al tramo.
	rotation.y = atan2(-_dir.z, _dir.x)
	_construir()
	_cerrado_forzado()


func _limpiar(piv: Node3D) -> void:
	for c: Node in piv.get_children():
		c.queue_free()


func _malla_en(piv: Node3D, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	piv.add_child(mi)


## Viga vertical de la hoja en coordenadas locales del pivote.
func _viga(g: Geo, x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, grosor: float, color: Color) -> void:
	Cierres._base_vec(g, Vector3(x0, y0, z0), Vector3(x1, y1, z1), grosor, grosor, color)


func _construir() -> void:
	for piv: Node3D in [_bisagra, _hoja2, _corredor]:
		_limpiar(piv)
	_bisagra.visible = true
	_hoja2.visible = false
	_corredor.visible = false
	_bisagra.position = Vector3.ZERO
	_hoja2.position = Vector3.ZERO
	_corredor.position = Vector3.ZERO
	_bisagra.rotation = Vector3.ZERO
	_hoja2.rotation = Vector3.ZERO
	var madera := tipo.contains("madera")
	var color := MADERA if madera else ACERO
	var oscuro := MADERA_OSC if madera else HIERRO
	var h := alto * (0.88 if tipo.begins_with("peatonal") else 0.94)
	match tipo:
		"porton_doble":
			_hoja2.visible = true
			# Bisagra izquierda en -X local, segunda en +X; hojas hacia el centro.
			_bisagra.position = Vector3(-_largo * .5, 0, 0)
			_hoja2.position = Vector3(_largo * .5, 0, 0)
			var mitad := _largo * .5 - 0.05
			_malla_en(_bisagra, _hoja_mitad(mitad, h, madera, 1.0))
			_malla_en(_hoja2, _hoja_mitad(mitad, h, madera, -1.0))
		"porton_corredera":
			_bisagra.visible = false
			_corredor.visible = true
			_malla_en(_corredor, _panel_pano(_largo * .82, h, madera))
		_:
			# Batiente simple: bisagra en el extremo -X del vano, hoja hacia +X.
			_bisagra.position = Vector3(-_largo * .5, 0, 0)
			_malla_en(_bisagra, _hoja_mitad(_largo * .94, h, madera, 1.0))


## Hoja que cuelga del pivote: `signo` define hacia dónde crece (±X local).
func _hoja_mitad(largo: float, h: float, madera: bool, signo: float) -> ArrayMesh:
	var g := Geo.new()
	var color := MADERA if madera else ACERO
	var oscuro := MADERA_OSC if madera else HIERRO
	var x0 := 0.0
	var x1 := signo * largo
	# Marco perimetral.
	_viga(g, x0, 0, x1, 0, 0.06, 0.10, 0.05, oscuro)
	_viga(g, x0, 0, x1, 0, h - 0.08, h - 0.04, 0.05, oscuro)
	_viga(g, x0, 0, x0, 0, 0.06, h - 0.04, 0.05, oscuro)
	_viga(g, x1, 0, x1, 0, 0.06, h - 0.04, 0.05, oscuro)
	# Relleno.
	if madera:
		var n := maxi(3, int(largo / .24))
		for i in n + 1:
			var x := lerpf(x0, x1, float(i) / float(n))
			_viga(g, x, 0, x, 0, 0.12, h - 0.10, 0.045, color)
	else:
		var n := maxi(3, int(largo / .26))
		for i in n + 1:
			var x := lerpf(x0, x1, float(i) / float(n))
			_viga(g, x, 0, x, 0, 0.14, h - 0.10, 0.04, color)
		for ry: float in [.32, .58, .84]:
			_viga(g, x0, 0, x1, 0, h * ry, h * ry + .04, .04, color)
	return g.malla()


## Panel corredero centrado en el origen del nodo.
func _panel_pano(largo: float, h: float, madera: bool) -> ArrayMesh:
	var g := Geo.new()
	var color := MADERA if madera else ACERO
	var oscuro := MADERA_OSC if madera else HIERRO
	var x0 := -largo * .5
	var x1 := largo * .5
	_viga(g, x0, 0, x1, 0, 0.06, 0.11, 0.06, oscuro)
	_viga(g, x0, 0, x1, 0, h - 0.10, h - 0.05, 0.06, oscuro)
	_viga(g, x0, 0, x0, 0, 0.06, h - 0.05, 0.05, oscuro)
	_viga(g, x1, 0, x1, 0, 0.06, h - 0.05, 0.05, oscuro)
	var n := maxi(3, int(largo / (.24 if madera else .27)))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / float(n))
		_viga(g, x, 0, x, 0, 0.12, h - 0.12, 0.04, color)
	for ry: float in [.35, .68]:
		_viga(g, x0, 0, x1, 0, h * ry, h * ry + .04, .04, color)
	return g.malla()


func _cerrado_forzado() -> void:
	abierta = false
	_apertura = 0.0


func abrir() -> void:
	if not abierta:
		abierta = true
		estado_cambiado.emit(true)


func cerrar() -> void:
	if abierta:
		abierta = false
		estado_cambiado.emit(false)


func alternar() -> void:
	if abierta:
		cerrar()
	else:
		abrir()


func _process(dt: float) -> void:
	var objetivo := 1.0 if abierta else 0.0
	if is_equal_approx(_apertura, objetivo):
		return
	_apertura = move_toward(_apertura, objetivo, 1.6 * dt)
	match tipo:
		"porton_doble":
			_bisagra.rotation.y = -deg_to_rad(100.0) * _apertura
			_hoja2.rotation.y = deg_to_rad(100.0) * _apertura
		"porton_corredera":
			_corredor.position = Vector3(_largo * .8 * _apertura, 0, 0)
		_:
			_bisagra.rotation.y = deg_to_rad(100.0) * _apertura


## Caja de colisión para el adaptador de vehículos/peatones (mundo XZ).
## null cuando la hoja está abierta por completo.
func colision() -> Variant:
	if _apertura > 0.85:
		return null
	var ancho_c := _largo * (0.8 if tipo == "porton_corredera" else 0.96)
	return {"centro": Vector2(position.x, position.z),
		"tam": Vector2(ancho_c, 0.14), "dir": _dir, "giro": rotation.y,
		"alto": alto, "abierta": abierta, "tipo": tipo}


## Datos persistibles.
func exportar() -> Dictionary:
	return {"tipo": tipo, "a": [_a.x, _a.y, _a.z], "b": [_b.x, _b.y, _b.z],
		"ancho": ancho, "alto": alto, "abierta": abierta}


static func desde(datos: Dictionary, material: Material = null) -> Node3D:
	var p := (load("res://world/urbanismo/cierres/puerta.gd") as GDScript).new() as Node3D
	var a := Vector3(float(datos.a[0]), float(datos.a[1]), float(datos.a[2]))
	var b := Vector3(float(datos.b[0]), float(datos.b[1]), float(datos.b[2]))
	p.configurar(a, b, str(datos.get("tipo", "peatonal")), float(datos.get("ancho", 1.0)),
		float(datos.get("alto", 1.9)), material)
	if bool(datos.get("abierta", false)):
		p.abrir()
	return p
