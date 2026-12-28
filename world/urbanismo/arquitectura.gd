extends RefCounted
## Generador procedural de arquitectura urbana y residencial.
## Frente local +Z, origen en cota de apoyo (Y=0).
## 12 tipologías residenciales (10 chilenas + 2 norteamericanas) + C01, P01, P02.
const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Vivero = preload("res://world/vegetation/vivero.gd")
const Perfil = preload("res://world/urbanismo/viviendas/perfil.gd")

const MARCO := Color("d6ccb0")
const VIDRIO := Color(.22, .29, .30, .6)
const BASE := Color(.53, .51, .46, .7)
const PIEDRA := Color(.48, .445, .39, .3)
const ACERO := Color(.23, .26, .25, .8)
const MADERA := Color(.42, .30, .21, .1)
const MADERA_CLARA := Color(.58, .44, .30, .1)
const MADERA_OSC := Color(.26, .21, .17, .1)
const HIERRO := Color("404745")
const LADRILLO := Color(.58, .35, .25, .2)
const ESTUCO_BLANCO := Color(.75, .73, .67, .9)
const ESTUCO_CREMA := Color(.72, .66, .56, .9)
const ESTUCO_ARENA := Color(.65, .59, .48, .9)
const SETO := Color("4f5932")
const ASFALTO_PAD := Color(.28, .29, .29, .92)
const CONCRETO_PAD := Color(.55, .535, .49, .85)

var g: Geo
var material := ShaderMaterial.new()
var _mat_agua := ShaderMaterial.new()
var _mat_vegetacion := ShaderMaterial.new()
var _vivero_mallas: Array[ArrayMesh] = []
var _malla_agua_p06: ArrayMesh = null
var _win_seq: int = 0
var _colocar_piezas := false
var cache := {}
# Estado de la vivienda en generación (Sprint 02D-B): receta, nivel y marcas.
var _residencial := false
var _nivel_actual := 0
var _rec: Dictionary = {}
var _marca_nivel := 0
var _vidrio := VIDRIO
var _muro2 := Color.TRANSPARENT
var _sendero_col := CONCRETO_PAD

## En viviendas residenciales las etapas 1–4 construyen solo lo estructural
## (muros, zócalos, estructura de cobertizos); techumbre, vanos, puertas,
## cercos, jardín y accesorios son «terminaciones» de la etapa 5.
func _omitir_terminaciones() -> bool:
	return _residencial and _nivel_actual < 5

## Regla de marcado por vértice: en etapa 4 residencial todo lo dibujado es
## estructura; en etapa 5 solo se animan las terminaciones (_marcar_activo).
func _debe_marca() -> bool:
	return _colocar_piezas and (_marca_nivel > 0 or _nivel_actual != 5 or not _residencial)

## Marcas anidables: los helpers de terminación habilitan el marcado solo
## dentro de su cuerpo sin apagar las marcas del contexto que los invoca.
func _marcar(on: bool) -> void:
	if on:
		_marca_nivel += 1
	else:
		_marca_nivel = maxi(0, _marca_nivel - 1)

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")
	_mat_agua.shader = preload("res://rendering/shaders/agua.gdshader")
	var viv := Vivero.new()
	_mat_vegetacion.shader = preload("res://rendering/shaders/vegetacion.gdshader")
	_mat_vegetacion.set_shader_parameter("follaje", viv.textura())
	_vivero_mallas.append(viv.arbol(2, 0))
	_vivero_mallas.append(viv.arbol(0, 1))

func caja(x: float, y: float, z: float, w: float, h: float, d: float, color: Color) -> void:
	_pieza(Vector3(x, y, z), Vector3(w, h, d), color)

func _pieza(p: Vector3, tam: Vector3, color: Color) -> void:
	var primero := g.puntos.size()
	var x := Vector3.RIGHT * tam.x * .5
	var z := Vector3.BACK * tam.z * .5
	var y := Vector3.UP * tam.y * .5
	g.cara(p - x + y - z, p + x + y - z, p + x + y + z, p - x + y + z, color, Vector3.UP)
	for lado in [-1, 1]:
		var a: Vector3 = p + x * lado
		var b: Vector3 = p + z * lado
		g.cara(a - y - z, a + y - z, a + y + z, a - y + z, color, Vector3.RIGHT * lado)
		g.cara(b - x - y, b - x + y, b + x + y, b + x - y, color, Vector3.BACK * lado)

	if _debe_marca():
		_marcar_colocacion(primero,p.y-y.y,p.x,p.z)


func _marcar_colocacion(primero: int, base: float, x: float, z: float, techo_tardio := false) -> void:
	var variante := fposmod(x*.184+z*.27,1.)*.34
	var demora := minf(.72,maxf(base,0.)*.095)+variante
	if techo_tardio:
		demora += .60
	for i in range(primero,g.uv.size()):
		g.uv[i] = Vector2(-16.-base,demora)


func techo(x: float, y: float, z: float, w: float, d: float, h: float, color: Color, frente: bool) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	var h_ef := h
	var forma := 0
	if _residencial and not _rec.is_empty():
		h_ef = h * float(_rec.get("techo_pendiente", 1.0))
		forma = int(_rec.get("techo_forma", 0))
	if forma == 1 and w > 3.2 and d > 3.2:
		_techo_cuatro_aguas(x, y, z, w, d, h_ef, color)
		_marcar(false)
		return
	var primero := g.puntos.size()
	var centro := Vector3(x, y, z)
	var largo := Vector3.BACK * (d * .5 + .42) if frente else Vector3.RIGHT * (w * .5 + .42)
	var ancho := Vector3.RIGHT * (w * .5 + .44) if frente else Vector3.BACK * (d * .5 + .44)
	var cima := centro + Vector3.UP * h_ef
	for lado: int in [-1, 1]:
		var ala := centro + ancho * lado
		var normal := (Vector3.UP + ancho.normalized() * lado * h_ef / ancho.length()).normalized()
		g.cara(ala - largo, ala + largo, cima + largo, cima - largo, color, normal)
		g.vara(ala - largo, ala + largo, .10, .10, HIERRO, 6)
		var filo := Vector3.DOWN * .15
		g.cara(ala - largo, ala + largo, ala + largo + filo, ala - largo + filo, ACERO, ancho.normalized() * lado)
		var extremo := largo * lado
		g.cara(centro + extremo - ancho, centro + extremo + ancho, cima + extremo, cima + extremo,
			color.darkened(.22), extremo.normalized())
		for borde: int in [-1, 1]:
			g.vara(cima + extremo, centro + ancho * borde + extremo, .085, .085, MARCO)
	g.vara(cima - largo, cima + largo, .13, .13, color.lightened(.12), 7)
	if _debe_marca():
		_marcar_colocacion(primero,y-.15,x,z,true)
	_marcar(false)

## Cubierta a cuatro aguas (hip roof) para viviendas con pendiente de dos aguas
## reemplazada por la receta. Cumbrera corta sobre el eje mayor.
func _techo_cuatro_aguas(x: float, y: float, z: float, w: float, d: float, h: float, color: Color) -> void:
	var primero := g.puntos.size()
	var hw := w * .5 + .40
	var hd := d * .5 + .40
	var ala_mayor_x := w >= d
	var largo_e := (w if ala_mayor_x else d)
	var corto_e := (d if ala_mayor_x else w)
	var rx := maxf(0.0, (largo_e - corto_e) * .5 - .30)
	var e0 := Vector3(-hw, y, -hd)
	var e1 := Vector3(hw, y, -hd)
	var e2 := Vector3(hw, y, hd)
	var e3 := Vector3(-hw, y, hd)
	var r0 := Vector3(-rx, y + h, 0) if ala_mayor_x else Vector3(0, y + h, -rx)
	var r1 := Vector3(rx, y + h, 0) if ala_mayor_x else Vector3(0, y + h, rx)
	if ala_mayor_x:
		# Dos aguas laterales trapezoidales y dos hastiales triangulares.
		g.cara(e3, e2, r1, r0, color, (Vector3.UP + Vector3.BACK * (h / maxf(1.0, hd))).normalized())
		g.cara(e1, e0, r0, r1, color, (Vector3.UP + Vector3.FORWARD * (h / maxf(1.0, hd))).normalized())
		g.cara(e0, e3, r0, r0, color.darkened(.18), Vector3.LEFT)
		g.cara(e2, e1, r1, r1, color.darkened(.18), Vector3.RIGHT)
	else:
		# Cumbrera a lo largo de Z: aguas hacia ±X y hastiales triangulares en ±Z.
		g.cara(e2, e1, r1, r0, color, (Vector3.UP + Vector3.RIGHT * (h / maxf(1.0, hw))).normalized())
		g.cara(e0, e3, r0, r1, color, (Vector3.UP + Vector3.LEFT * (h / maxf(1.0, hw))).normalized())
		g.cara(e3, e2, r1, r1, color.darkened(.18), Vector3.BACK)
		g.cara(e1, e0, r0, r0, color.darkened(.18), Vector3.FORWARD)
	if r0.distance_to(r1) > .05:
		g.vara(r0, r1, .11, .11, color.lightened(.12), 7)
	# Canaleta perimetral disimulada bajo el alero.
	var borde := Vector3.DOWN * .14
	for i in 4:
		var a: Vector3 = [e0, e1, e2, e3][i]
		var b: Vector3 = [e1, e2, e3, e0][i]
		g.cara(a, b, b + borde, a + borde, ACERO, Vector3.UP)
	if _debe_marca():
		_marcar_colocacion(primero,y-.15,x,z,true)

## Cubierta inclinada a un agua (usada en casas contemporáneas y cobertizos laterales).
func techo_un_agua(x: float, y_bajo: float, y_alto: float, z: float, w: float, d: float, color: Color, alto_en_x_pos: bool) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	var y_alto_ef := y_alto
	if _residencial and not _rec.is_empty():
		var dy := y_alto - y_bajo
		y_alto_ef = y_bajo + dy * float(_rec.get("techo_pendiente", 1.0))
	var primero := g.puntos.size()
	var hw := w * .5 + .35
	var hd := d * .5 + .35
	var yl := y_bajo if alto_en_x_pos else y_alto_ef
	var yr := y_alto_ef if alto_en_x_pos else y_bajo
	var p0 := Vector3(x - hw, yl, z - hd)
	var p1 := Vector3(x - hw, yl, z + hd)
	var p2 := Vector3(x + hw, yr, z + hd)
	var p3 := Vector3(x + hw, yr, z - hd)
	var norm := Vector3(-(yr - yl) / maxf(.1, w), 1.0, 0.0).normalized()
	g.cara(p0, p1, p2, p3, color, norm)
	var esp := Vector3.DOWN * .16
	g.cara(p1, p2, p2 + esp, p1 + esp, ACERO, Vector3.BACK)
	g.cara(p3, p0, p0 + esp, p3 + esp, ACERO, Vector3.FORWARD)
	g.cara(p0, p1, p1 + esp, p0 + esp, ACERO, Vector3.LEFT)
	g.cara(p2, p3, p3 + esp, p2 + esp, ACERO, Vector3.RIGHT)
	if _debe_marca():
		_marcar_colocacion(primero,y_bajo-.16,x,z,true)
	_marcar(false)

func _cara_vidrio(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, win_id: int, room_id: int, u0 := 0.0, v0 := 0.0, u1 := 1.0, v1 := 1.0, u2 := 1.0, v2 := 1.0, u3 := 0.0, v3 := 0.0) -> void:
	var idx := g.puntos.size()
	var n_eff := n if n != Vector3.ZERO else (c - a).cross(b - a).normalized()
	for p: Vector3 in [a, b, c, d]:
		g.puntos.append(p)
		g.tonos.append(_vidrio)
		g.normales.append(n_eff)
	var wx := float(maxi(0, win_id))
	var ry := float(maxi(0, room_id))
	g.uv.append(Vector2(wx + u0 * 0.996 + 0.002, ry + v0 * 0.996 + 0.002))
	g.uv.append(Vector2(wx + u1 * 0.996 + 0.002, ry + v1 * 0.996 + 0.002))
	g.uv.append(Vector2(wx + u2 * 0.996 + 0.002, ry + v2 * 0.996 + 0.002))
	g.uv.append(Vector2(wx + u3 * 0.996 + 0.002, ry + v3 * 0.996 + 0.002))
	g.indices.append_array(PackedInt32Array([idx, idx + 1, idx + 2, idx, idx + 2, idx + 3]))

func _caja_vidrio(x: float, y: float, z: float, w: float, h: float, d: float, win_id: int, room_id: int) -> void:
	var p := Vector3(x, y, z)
	var vx := Vector3.RIGHT * w * .5
	var vy := Vector3.UP * h * .5
	var vz := Vector3.BACK * d * .5
	_cara_vidrio(p - vx + vy - vz, p + vx + vy - vz, p + vx + vy + vz, p - vx + vy + vz, Vector3.UP, win_id, room_id, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0)
	for lado in [-1, 1]:
		var a: Vector3 = p + vx * lado
		var b: Vector3 = p + vz * lado
		_cara_vidrio(a - vy - vz, a + vy - vz, a + vy + vz, a - vy + vz, Vector3.RIGHT * lado, win_id, room_id, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0)
		_cara_vidrio(b - vx - vy, b - vx + vy, b + vx + vy, b + vx - vy, Vector3.BACK * lado, win_id, room_id, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0)

func ventana(x: float, y: float, z: float, w: float, h: float) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	_win_seq += 1
	var room_id := maxi(0, int(floor(y / 2.9)))
	var est := int(_rec.get("ventana_estilo", 0)) if _residencial else 0
	var marco := MARCO
	var zocalo := BASE
	if _residencial and not _rec.is_empty():
		marco = Perfil.MARCOS_VENTANA[int(_rec.get("ventana_marco_i", 0)) % Perfil.MARCOS_VENTANA.size()]
		zocalo = _rec.get("zocalo", BASE)
	caja(x, y, z, w + .22, h + .22, .14, marco)
	_caja_vidrio(x, y, z + .08, w, h, .08, _win_seq, room_id)
	var div := int(_rec.get("ventana_div", 0)) if _residencial else 0
	caja(x, y, z + .14, .07, h, .07, marco)
	if div == 1:
		caja(x, y, z + .15, w, .055, .06, marco)
	elif div == 2:
		for i in 2:
			var mx := x + (w * .25 if i == 0 else -w * .25)
			caja(mx, y, z + .15, .055, h, .06, marco)
	elif div == 3:
		caja(x, y, z + .15, w, .055, .06, marco)
		for i in 2:
			var mx2 := x + (w * .25 if i == 0 else -w * .25)
			caja(mx2, y, z + .15, .055, h, .06, marco)
	if est == 5: # protección de fierro en viviendas sociales
		for i in 3:
			var bx := x + (i - 1) * w * .30
			caja(bx, y, z + .17, .045, h * .96, .05, HIERRO)
		caja(x, y + h * .48, z + .18, w * .86, .05, .05, HIERRO)
		caja(x, y - h * .48, z + .18, w * .86, .05, .05, HIERRO)
	# Alféizar con profundidad.
	caja(x, y - h * .5 - .09, z, w + .34, .10, .38, zocalo)
	_marcar(false)

func ventana_lat(x: float, y: float, z: float, d: float, h: float, lado: int) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	_win_seq += 1
	var room_id := maxi(0, int(floor(y / 2.9)))
	var sx := float(lado)
	var est := int(_rec.get("ventana_estilo", 0)) if _residencial else 0
	var marco := MARCO
	if _residencial and not _rec.is_empty():
		marco = Perfil.MARCOS_VENTANA[int(_rec.get("ventana_marco_i", 0)) % Perfil.MARCOS_VENTANA.size()]
	# Marco con profundidad + hoja de vidrio + montante central.
	caja(x + sx * .04, y, z, .16, h + .20, d + .20, marco)
	_caja_vidrio(x + sx * .11, y, z, .08, h, d, _win_seq, room_id)
	caja(x + sx * .15, y, z, .06, h * .92, .06, marco)
	if est == 3 or est == 5: # corredera/protección: líneas divisorias
		caja(x + sx * .15, y + h * .18, z, .06, .05, d * .9, marco)
		caja(x + sx * .15, y - h * .18, z, .06, .05, d * .9, marco)
	# Alféizar lateral.
	caja(x + sx * .10, y - h * .5 - .08, z, .30, .09, d + .30, MARCO.darkened(.08))
	_marcar(false)

func puerta(x: float, y: float, z: float, color_hoja := MADERA) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	_win_seq += 1
	var room_id := maxi(0, int(floor(y / 2.9)))
	var est := 0
	var hoja := color_hoja
	if _residencial and not _rec.is_empty():
		est = int(_rec.get("puerta_estilo", 0))
		var pi := int(_rec.get("puerta_i", 0)) % Perfil.PUERTAS.size()
		hoja = Perfil.PUERTAS[pi]
		if est == 0 or est == 3:
			hoja = hoja if hoja.a < .5 else MADERA
	caja(x, y, z, 1.12, 2.18, .22, MARCO)
	caja(x, y - .03, z + .11, .94, 2.08, .12, hoja)
	var alto_vidrio := .64
	var ancho_vidrio := .58
	if est == 1: # metálica: vidrio reducido
		alto_vidrio = .42
		ancho_vidrio = .50
	elif est == 3: # reforzada: marco exterior adicional
		caja(x, y, z + .02, 1.20, 2.26, .12, HIERRO)
	_caja_vidrio(x, y + (2.02 - alto_vidrio) * .5 + .10, z + .19, ancho_vidrio, alto_vidrio, .05, _win_seq, room_id)
	# Umbral escalonado.
	caja(x, y - 1.10, z + .22, 1.30, .10, .42, BASE.lightened(.10))
	_marcar(false)

func jardin(x: float, z: float, semilla: int) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4529 + semilla
	# Densidad y estado del jardín según la receta residencial.
	var dens := 1.0
	var tono := 1.0
	if _residencial and not _rec.is_empty():
		match int(_rec.get("jardin_nivel", 2)):
			0: dens = 0.4
			1: dens = 0.7
			3: dens = 1.25
			4: dens = 0.9; tono = 0.82
	var n_plantas := maxi(1, int(round(5.0 * dens)))
	for i in n_plantas:
		var p := Vector3(x + rng.randf_range(-.36, .36), .08, z + rng.randf_range(-.30, .30))
		var verde := Color("616838").lerp(Color("869354"), rng.randf())
		if tono < 1.0:
			verde = Color(verde.r * tono, verde.g * tono, verde.b * tono, 1.0)
		var alto := rng.randf_range(.38, .88) * dens
		g.vara(p - Vector3.UP * .22, p + Vector3.UP * alto, .25, .15, verde.darkened(.23), 6)
		for j in 4:
			var lado := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 4.0)
			var centro := p + Vector3.UP * alto + lado * .10
			var cruz := lado.cross(Vector3.UP) * .15
			g.cara(centro - cruz - lado * .20, centro + cruz - lado * .20, centro + cruz + lado * .15 - Vector3.UP * .14, centro - cruz + lado * .15 - Vector3.UP * .14, verde, (Vector3.UP + lado * .7).normalized())
		if i % 2 == 0:
			g.vara(p + Vector3.UP * alto, p + Vector3.UP * (alto + .08), .07, .035, Color("cfba82"))
	_marcar(false)

func azotea(w: float, d: float, y: float) -> void:
	caja(0, y, 0, w + .45, .24, d + .45, Color(.355, .375, .35, .7))
	for lado: int in [-1, 1]:
		caja(lado * (w * .5 + .11), y + .18, 0, .22, .36, d + .45, BASE)
		caja(0, y + .18, lado * (d * .5 + .11), w, .36, .22, BASE)
	for i in 2:
		var x := i * 2.1 - 2.6
		caja(x, y + .45, -1.4, 1.48, .66, 1.62, ACERO)
		g.vara(Vector3(x, y + .22, -.5), Vector3(x, y + .22, d * .32), .08, .08, ACERO)
	for i in 2:
		_win_seq += 1
		caja(w * .26, y + .18, i * 2.2 - 1.2, 1.85, .22, 1.55, MARCO)
		_caja_vidrio(w * .26, y + .30, i * 2.2 - 1.2, 1.62, .06, 1.38, _win_seq, 9)

## Cobertizo/garaje lateral conectado coherentemente con el costado de la vivienda.
func _carport_lateral(gx: float, gz: float, pw: float, pd: float, techo_c: Color, lado: int, alto_union: float, con_muro_fondo := false) -> void:
	caja(gx, .035, gz, pw, .07, pd, CONCRETO_PAD)
	caja(gx, .08, gz - pd * .36, pw * .68, .09, .18, HIERRO)
	var hw := pw * .44
	var hd := pd * .42
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			caja(gx + sx * hw, 1.22, gz + sz * hd, .13, 2.38, .13, MADERA)
	if con_muro_fondo:
		caja(gx, 1.22, gz - hd, pw * .92, 2.32, .18, BASE)
	var y_int := alto_union
	var y_ext := 2.32
	techo_un_agua(gx, y_ext, y_int, gz, pw + .15, pd + .2, techo_c, lado < 0)

## Helper para convertir puertas del descriptor en aberturas de cerco (x_centro, ancho_libre).
func _aberturas_de_puertas(puertas: Array[Dictionary], ancho_porton := 1.44) -> Array[Vector2]:
	var ab: Array[Vector2] = []
	for pt: Dictionary in puertas:
		if bool(pt.get("abrir_porton", true)):
			ab.append(Vector2(float((pt.pos as Vector2).x), maxf(ancho_porton, float(pt.get("ancho", 1.12)) + 0.30)))
	return ab

## Cierros residenciales chilenos con aberturas reales y portones peatonales alineados a cada puerta.
func _tramo_cerco(xa: float, xb: float, z_cerco: float, estilo: int, variante: int) -> void:
	var largo := xb - xa
	if largo < 0.35:
		return
	var cx := (xa + xb) * .5
	match estilo % 8:
		0: # Reja fierro negra con zócalo bajo y pilares
			caja(cx, .09, z_cerco, largo, .18, .18, BASE)
			var n_pil := maxi(2, int(ceil(largo / 2.4)) + 1)
			for i in n_pil:
				var px := lerpf(xa, xb, float(i) / maxf(1.0, float(n_pil - 1)))
				caja(px, .56, z_cerco, .10, .92, .10, HIERRO)
			var n_bar := maxi(2, int(round(largo / .32)))
			for i in n_bar:
				var bx := lerpf(xa + .08, xb - .08, float(i) / maxf(1.0, float(n_bar - 1)))
				caja(bx, .58, z_cerco, .042, .80, .042, HIERRO)
			caja(cx, .90, z_cerco, largo, .05, .06, HIERRO)
			caja(cx, .30, z_cerco, largo, .05, .06, HIERRO)
		1: # Cerco de madera sureña con postes oscuros y listones espaciados
			var col := MADERA_CLARA if variante % 2 == 0 else MARCO
			var n_p := maxi(2, int(round(largo / .36)))
			for i in n_p:
				var px := lerpf(xa + .06, xb - .06, float(i) / maxf(1.0, float(n_p - 1)))
				caja(px, .46, z_cerco, .10, .92, .045, col)
			caja(cx, .66, z_cerco - .04, largo, .07, .05, MADERA_OSC)
			caja(cx, .28, z_cerco - .04, largo, .07, .05, MADERA_OSC)
			for sx: float in [xa, xb]:
				caja(sx, .52, z_cerco, .11, 1.04, .11, MADERA_OSC)
		2: # Murete bajo de ladrillo/piedra + reja metálica superior
			var mat_m := LADRILLO if variante % 2 == 0 else PIEDRA
			caja(cx, .26, z_cerco, largo, .52, .22, mat_m)
			caja(cx, .54, z_cerco, largo + .04, .06, .27, BASE)
			var n_b2 := maxi(2, int(round(largo / .34)))
			for i in n_b2:
				var bx2 := lerpf(xa + .08, xb - .08, float(i) / maxf(1.0, float(n_b2 - 1)))
				caja(bx2, .77, z_cerco, .042, .42, .042, HIERRO)
			caja(cx, .96, z_cerco, largo, .05, .06, HIERRO)
		3: # Seto vivo ornamental (matas orgánicas paleta oliva UNSCRIPTED)
			var n_s := maxi(2, int(round(largo / 0.90)))
			for i in n_s:
				var px := lerpf(xa + 0.25, xb - 0.25, float(i) / maxf(1.0, float(n_s - 1)))
				jardin(px, z_cerco, variante * 31 + i * 17 + int(absf(px) * 5.0))
		4: # Reja horizontal sobre zócalo (pandereta metálica liviana)
			caja(cx, .10, z_cerco, largo, .20, .20, BASE)
			var n_p4 := maxi(2, int(ceil(largo / 2.2)) + 1)
			for i in n_p4:
				var px4 := lerpf(xa, xb, float(i) / maxf(1.0, float(n_p4 - 1)))
				caja(px4, .56, z_cerco, .09, 1.0, .09, HIERRO)
			for ry: float in [.34, .58, .82]:
				caja(cx, ry, z_cerco, largo, .045, .05, HIERRO)
			caja(cx, .98, z_cerco, largo, .06, .07, ACERO)
		5: # Malla soldada con postes (cierre liviano urbano)
			caja(cx, .08, z_cerco, largo, .16, .16, BASE)
			var n_p5 := maxi(2, int(ceil(largo / 2.6)) + 1)
			for i in n_p5:
				var px5 := lerpf(xa, xb, float(i) / maxf(1.0, float(n_p5 - 1)))
				caja(px5, .52, z_cerco, .07, 1.04, .07, ACERO)
			for ry5: float in [.30, .56, .82]:
				caja(cx, ry5, z_cerco, largo, .04, .045, ACERO)
			var n_v5 := maxi(2, int(round(largo / .45)))
			for i in n_v5:
				var vx5 := lerpf(xa + .10, xb - .10, float(i) / maxf(1.0, float(n_v5 - 1)))
				caja(vx5, .56, z_cerco, .035, .88, .035, ACERO)
		6: # Cerco rural: postes de madera con dos líneas de alambre
			var col_r := MADERA_OSC if variante % 2 == 0 else MADERA_CLARA
			var n_p6 := maxi(2, int(round(largo / 2.1)))
			for i in n_p6:
				var px6 := lerpf(xa + .08, xb - .08, float(i) / maxf(1.0, float(n_p6 - 1)))
				g.vara(Vector3(px6, -.05, z_cerco), Vector3(px6, 1.10, z_cerco), .09, .09, col_r, 5)
			for ry6: float in [.45, .88]:
				g.vara(Vector3(xa, ry6, z_cerco), Vector3(xb, ry6, z_cerco), .022, .022, ACERO, 4)
			if largo > 3.0:
				g.vara(Vector3((xa + xb) * .5, .66, z_cerco), Vector3((xa + xb) * .5 + .9, .95, z_cerco), .022, .022, ACERO, 4)
		7: # Pandereta: paneles de hormigón con juntas y moldura
			var mat_p7 := LADRILLO.lightened(.18) if variante % 2 == 0 else PIEDRA.lightened(.12)
			caja(cx, .48, z_cerco, largo, .96, .20, mat_p7)
			caja(cx, .98, z_cerco, largo + .06, .07, .24, BASE)
			caja(cx, .05, z_cerco, largo, .10, .22, BASE)
			var n_j7 := maxi(1, int(round(largo / 1.7)))
			for i in n_j7 + 1:
				var jx := lerpf(xa + .15, xb - .15, float(i) / maxf(1.0, float(n_j7)))
				caja(jx, .48, z_cerco + .11, .05, .92, .03, mat_p7.darkened(.22))

func _porton_peatonal(x_c: float, ancho: float, z_cerco: float, estilo: int, variante: int) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	var hw := ancho * .5
	var estilo_p := int(_rec.get("porton", 0)) if _residencial and not _rec.is_empty() else 0
	var col_pil := (MADERA_OSC if (estilo % 4) == 1 else (LADRILLO if (estilo % 4) == 2 and variante % 2 == 0 else (PIEDRA if (estilo % 4) == 2 else HIERRO)))
	var alto_pil := 1.12
	for s: int in [-1, 1]:
		var px := x_c + float(s) * hw
		var gr := .18 if (estilo % 4) == 2 else .13
		caja(px, alto_pil * .5, z_cerco, gr, alto_pil, gr, col_pil)
		caja(px, alto_pil + .04, z_cerco, gr + .05, .08, gr + .05, BASE if (estilo % 4) == 2 else HIERRO)
	var col_hoja := MADERA_CLARA if (estilo % 4) == 1 else HIERRO
	var hoja_w := maxf(.55, ancho * .68)
	if estilo_p == 1: # portón peatonal metálico con barrotes
		var x_met := x_c - hw + .08
		caja(x_met, .50, z_cerco, .06, .92, hoja_w * .9, ACERO)
		var n_bar_p := maxi(2, int(round(hoja_w * .9 / .22)))
		for i in n_bar_p:
			var bz := z_cerco - hoja_w * .45 + hoja_w * .9 * float(i) / float(n_bar_p - 1)
			caja(x_met, .50, bz, .045, .86, .045, ACERO)
		caja(x_met, .94, z_cerco - hoja_w * .5, .07, .07, hoja_w + .04, HIERRO)
	elif estilo_p == 2: # doble hoja de madera
		for s2: int in [-1, 1]:
			var hw2 := hoja_w * .48
			var x2 := x_c - hw + hw2 + hw2 * s2
			caja(x2, .52, z_cerco, hw2 * 2.0, .92, .05, MADERA_CLARA)
			caja(x2, .90, z_cerco - (hw2 if s2 < 0 else -hw2), .04, .05, hw2 * 2.0, MADERA_OSC)
	else: # hoja única entreabierta hacia el interior (-Z)
		var x_bis := x_c - hw + .10
		caja(x_bis + .06, .52, z_cerco - hoja_w * .5, .055, .90, hoja_w, col_hoja)
		caja(x_bis + .06, .92, z_cerco - hoja_w * .5, .07, .06, hoja_w + .02, col_hoja)
		caja(x_bis + .06, .18, z_cerco - hoja_w * .5, .07, .06, hoja_w + .02, col_hoja)
	_marcar(false)

func _cerco_frente(x_ini: float, x_fin: float, z_cerco: float, estilo: int, variante: int, aberturas: Array[Vector2] = []) -> void:
	if _omitir_terminaciones():
		return
	_marcar(true)
	var xa := minf(x_ini, x_fin)
	var xb := maxf(x_ini, x_fin)
	if xb - xa < 0.8:
		return
	var cortes: Array[Vector2] = []
	for ab: Vector2 in aberturas:
		var l_ab := ab.x - ab.y * .5
		var r_ab := ab.x + ab.y * .5
		if r_ab <= xa + .1 or l_ab >= xb - .1:
			continue
		cortes.append(Vector2(maxf(xa, l_ab), minf(xb, r_ab)))
	cortes.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor := xa
	for c_ab: Vector2 in cortes:
		if c_ab.x - cursor >= .35:
			_tramo_cerco(cursor, c_ab.x, z_cerco, estilo, variante)
		_porton_peatonal((c_ab.x + c_ab.y) * .5, maxf(.95, c_ab.y - c_ab.x), z_cerco, estilo, variante)
		cursor = maxf(cursor, c_ab.y)
	if xb - cursor >= .35:
		_tramo_cerco(cursor, xb, z_cerco, estilo, variante)
	_marcar(false)

func _paleta_muro(tipo: String, variante: int) -> Color:
	var v := variante % 3
	match tipo:
		"R01": return [Color(.54, .58, .50, .1), Color(.60, .35, .25, .1), Color(.46, .37, .28, .1)][v]
		"R02": return [Color(.62, .36, .26, .2), Color(.68, .62, .53, .9), Color(.58, .38, .28, .2)][v]
		"R03": return [Color(.38, .44, .42, .1), Color(.34, .36, .30, .1), Color(.48, .43, .36, .1)][v]
		"R04": return [ESTUCO_CREMA, ESTUCO_BLANCO, ESTUCO_ARENA][v]
		"R05": return [Color(.76, .69, .54, .9), Color(.72, .62, .48, .9), Color(.78, .73, .63, .9)][v]
		"R06": return [Color(.68, .66, .60, .9), Color(.61, .64, .61, .9), Color(.68, .61, .53, .9)][v]
		"R07": return [Color(.64, .66, .59, .9), Color(.66, .60, .53, .9), Color(.59, .62, .64, .9)][v]
		"R08": return [ESTUCO_BLANCO, Color(.68, .66, .61, .9), Color(.72, .69, .62, .9)][v]
		"R09": return [ESTUCO_CREMA, Color(.66, .65, .61, .9), Color(.71, .66, .58, .9)][v]
		"R10": return [Color(.71, .66, .57, .9), Color(.63, .57, .49, .1), Color(.73, .69, .62, .9)][v]
		"R11": return [Color(.46, .51, .43, .1), Color(.51, .46, .38, .1), Color(.42, .46, .49, .1)][v]
		"R12": return [Color(.67, .64, .55, .9), Color(.56, .59, .52, .1), Color(.63, .58, .49, .9)][v]
		"C01": return Color("cfbd95")
		"C02": return Color(.74, .69, .58, .9)
		"C03": return Color(.75, .74, .70, .9)
		"C04": return Color(.76, .74, .69, .9)
		"C05": return Color(.72, .71, .67, .9)
		"C06": return Color(.50, .51, .51, .8)
		"C07": return Color(.59, .34, .26, .2)
		"C08": return Color(.71, .66, .56, .9)
		"P01": return Color(.72, .68, .59, .9)
		"P02": return Color(.60, .63, .60, .7)
		"P03": return Color(.58, .30, .23, .2)
		"P04": return Color(.77, .77, .73, .9)
		"P05": return Color(.73, .68, .57, .9)
		"P06", "P07", "P10": return Color(.55, .53, .48, .7)
		"P08": return Color(.64, .50, .36, .1)
		"P09": return Color(.72, .68, .60, .1)
	return ESTUCO_CREMA

func _paleta_techo(tipo: String, variante: int) -> Color:
	var v := variante % 3
	match tipo:
		"R01", "R03", "R06", "R08":
			return [Color(.38, .40, .40, .4), Color(.32, .35, .36, .4), Color(.45, .32, .27, .4)][v]
		"R02", "R05", "R09", "R10":
			return [Color(.58, .30, .21, .5), Color(.50, .28, .22, .5), Color(.40, .33, .29, .5)][v]
		"R04":
			return [Color(.35, .33, .31, .7), Color(.38, .36, .34, .7), Color(.33, .32, .31, .7)][v]
		"R07":
			return [Color(.42, .42, .40, .4), Color(.52, .32, .24, .4), Color(.35, .37, .38, .4)][v]
		"R11", "R12":
			return [Color(.31, .30, .29, .5), Color(.36, .32, .27, .5), Color(.28, .31, .32, .5)][v]
		"C06", "C07": return Color(.34, .37, .39, .4)
		"C08", "P05": return Color(.58, .30, .21, .5)
		"P03": return Color(.32, .32, .34, .4)
		"P08": return Color(.28, .30, .32, .4)
		"P09": return Color(.36, .31, .27, .5)
	return Color(.36, .4, .41, .4)


func _replanteo_obra(w: float, d: float) -> void:
	var hx := w * .5 - .24
	var hz := d * .5 - .24
	var hilo := Color(.83, .59, .19, .8)
	caja(0, .021, 0, w, .04, d, Color(.46, .34, .22, .7))
	for sx: float in [-1, 1]:
		caja(hx * sx, .046, 0, .38, .035, d - .4, MADERA_OSC)
		caja(hx * sx, .28, 0, .038, .035, hz * 2.0, hilo)
		for sz: float in [-1, 1]:
			caja(hx * sx, .27, hz * sz, .11, .54, .11, MADERA_CLARA)
			caja(hx * sx, .49, hz * sz, .12, .10, .12, hilo)
	for sz: float in [-1, 1]:
		caja(0, .046, hz * sz, w - .8, .035, .38, MADERA_OSC)
		caja(0, .28, hz * sz, hx * 2.0, .035, .038, hilo)

func _encofrado_obra(w: float, d: float, y: float) -> void:
	for s: float in [-1, 1]:
		caja(s * (w * .5 - .10), y, 0, .14, .31, d - .12, MADERA_CLARA)
		caja(0, y, s * (d * .5 - .10), w - .32, .31, .14, MADERA_CLARA)
		for i in 4:
			var x := lerpf(-w * .44, w * .44, float(i) / 3.0)
			caja(x, y + .12, s * (d * .5 - .50), .07, .48, .07, ACERO)

func _entramado_obra(w: float, d: float, z: float, pisos: int, tipo_techo: String) -> void:
	var hx := w * .5 - .15
	var hz := d * .5 - .15
	var modulos := clampi(ceili(w / 2.0), 3, 9)
	var y := .36
	for piso in pisos:
		var h := 2.88
		for s: float in [-1, 1]:
			for i in modulos + 1:
				var x := lerpf(-hx, hx, float(i) / float(modulos))
				caja(x, y + h * .5, z + s * hz, .16, h, .17, MADERA_CLARA)
			caja(0, y + h - .09, z + s * hz, w, .18, .18, MADERA)
			caja(s * hx, y + h - .09, z, .18, .18, d, MADERA)
		# Dos paños instalados al fondo y en un lateral dejan visible el entramado frontal.
		caja(-hx * .48, y + h * .44, z - hz + .06, hx, h * .88, .11, LADRILLO)
		caja(-hx + .06, y + h * .41, z - hz * .43, .11, h * .82, hz, LADRILLO)
		y += h
		if piso + 1 < pisos:
			caja(0, y, z, w, .20, d, BASE)
	var pendiente := 1.26 if not tipo_techo.contains("azotea") and tipo_techo != "terraza_plana" else 0.0
	for i in 4:
		var pz := z + lerpf(-hz, hz, float(i) / 3.0)
		caja(0, y, pz, w, .14, .16, MADERA_CLARA)
		if pendiente > 0.0:
			var cima := Vector3(0, y + pendiente, pz)
			for s: float in [-1, 1]:
				var primero := g.puntos.size()
				g.vara(Vector3(s * hx, y, pz), cima, .076, .076, MADERA_CLARA, 4)
				_marcar_colocacion(primero,y-.08,0.,pz,true)
	if pendiente > 0.0:
		caja(0, y + pendiente, z, .14, .14, d, MADERA)

func _estructura_exterior_obra(tipo: String, w: float, d: float) -> void:
	match tipo:
		"P05":
			_entramado_obra(w - .8, 5.0, -4.2, 2, "dos_aguas")
		"P11":
			for x: float in [-2.8, 2.8]:
				caja(x, .17, 1.8, .62, .34, .62, BASE)
				caja(x, 3.15, 1.8, .34, 6.0, .34, ACERO)
			caja(0, 6.18, 1.8, 6.2, .28, .32, ACERO)
		"P06":
			caja(0, .15, 0, 4.6, .28, 4.6, BASE)
			caja(0, .27, 0, 3.6, .10, 3.6, PIEDRA)
		"P07", "P10":
			for x: float in [-1, 1]:
				for z: float in [-1, 1]:
					caja(x * (w * .5 - .5), .83, z * (d * .5 - .5), .15, 1.66, .15, ACERO)

func _acopio_obra(x: float, z: float, nivel: int) -> void:
	var naranja := Color(.78, .30, .10, .8)
	for i in 3:
		var y := .08 + float(i) * .12
		caja(x, y, z, 1.05, .10, .68, MADERA_CLARA.lightened(float(i) * .07))
	if nivel == 1:
		return
	for s: float in [-1, 1]:
		var cx := x + s * .82
		caja(cx, .036, z + .22, .31, .07, .31, ACERO)
		g.vara(Vector3(cx, .07, z + .22), Vector3(cx, .47, z + .22), .13, .025, naranja, 6)
		g.vara(Vector3(cx, .24, z + .22), Vector3(cx, .31, z + .22), .087, .069, MARCO, 6)



func modelo(tipo: String, nivel: int, variante := 0, semilla := -1) -> ArrayMesh:
	# Estado por llamada: la instancia Arq se reutiliza entre edificios.
	_residencial = Perfil.es_residencial(tipo)
	_nivel_actual = nivel
	_rec = {}
	_marca_nivel = 0
	_vidrio = VIDRIO
	_muro2 = Color.TRANSPARENT
	_sendero_col = CONCRETO_PAD
	var sufijo := ""
	if _residencial:
		var sid := semilla if semilla >= 0 else (variante * 7919 + 13)
		_rec = Perfil.resolver(tipo, variante, sid)
		if not _rec.is_empty():
			sufijo = "/r%s" % str(_rec.get("clave", 0))
	var clave := "%s/%s/%s%s" % [tipo, nivel, variante % 6, sufijo]
	if cache.has(clave):
		return cache[clave]
	g = Geo.new()
	_win_seq = 0
	var tam: Vector2 = Ciudad.MODELOS[tipo][1] if Ciudad.MODELOS.has(tipo) else CatEdif.TIPOS[tipo].tam
	var w := tam.x
	var d := tam.y
	var z := d * .5
	var v := variante % 6
	var lado := CatEdif.lado_garaje(tipo, v)
	var muro := _paleta_muro(tipo, v)
	var cubierta := _paleta_techo(tipo, v)
	if _residencial and not _rec.is_empty():
		muro = _rec.get("muro", muro)
		cubierta = _rec.get("techo_color", cubierta)
		_vidrio = _rec.get("ventana_vidrio", VIDRIO)
		var m2: Color = _rec.get("muro2", muro)
		_muro2 = m2 if m2.a > 0.01 else muro
		_sendero_col = Perfil.SENDEROS[int(_rec.get("sendero", 0)) % Perfil.SENDEROS.size()]

	var abierto := tipo in ["P05", "P06", "P07", "P10", "P11"]
	if nivel == 1:
		_replanteo_obra(w, d)
	elif nivel >= 2 and not abierto:
		caja(0, -.475, 0, w + .24, 1.15, d + .24, BASE.darkened(.32))
		caja(0, .23, 0, w + .16, .26, d + .16, PIEDRA if tipo in ["R01", "R02", "R03", "R04", "R09", "R11", "P09"] else BASE)
	elif nivel in [2, 3]:
		caja(0, .055, 0, w - .08, .10, d - .08, CONCRETO_PAD)

	_colocar_piezas = nivel in [2,3]
	if nivel == 2:
		_encofrado_obra(w, d, .16 if abierto else .35)
	elif nivel == 3:
		if abierto:
			_estructura_exterior_obra(tipo, w, d)
		else:
			var def: Dictionary = CatEdif.TIPOS[tipo]
			_entramado_obra(w, d, 0.0, int(def.pisos), str(def.techo))
	_colocar_piezas = false
	if nivel >= 1 and nivel < 5:
		var x := -float(lado) * (w * .5 - .75)
		_acopio_obra(x, z + (.78 if nivel == 4 and not abierto else -.78), nivel)

	# En viviendas la etapa 5 también genera la malla terminada (muros + terminaciones);
	# el marcado por vértice separa estructura (instantánea) de terminaciones (animadas).
	_colocar_piezas = nivel == 4 or (_residencial and nivel == 5)
	if nivel >= 4:
		if _residencial and not _rec.is_empty():
			_ampliacion_si_corresponde(tipo, w, d, z, lado)
		match tipo:
			"R01": _gen_r01(w, d, z, muro, cubierta, lado, v, nivel)
			"R02": _gen_r02(w, d, z, muro, cubierta, lado, v, nivel)
			"R03": _gen_r03(w, d, z, muro, cubierta, lado, v, nivel)
			"R04": _gen_r04(w, d, z, muro, cubierta, lado, v, nivel)
			"R05": _gen_r05(w, d, z, muro, cubierta, lado, v, nivel)
			"R06": _gen_r06(w, d, z, muro, cubierta, lado, v, nivel)
			"R07": _gen_r07(w, d, z, muro, cubierta, v, nivel)
			"R08": _gen_r08(w, d, z, muro, cubierta, lado, v, nivel)
			"R09": _gen_r09(w, d, z, muro, cubierta, lado, v, nivel)
			"R10": _gen_r10(w, d, z, muro, cubierta, lado, v, nivel)
			"R11": _gen_r11(w, d, z, muro, cubierta, lado, v, nivel)
			"R12": _gen_r12(w, d, z, muro, cubierta, lado, v, nivel)
			"C01": _gen_c01(w, d, z, muro, nivel)
			"C02": _gen_c02(w, d, z, muro, nivel)
			"C03": _gen_c03(w, d, z, muro, nivel)
			"C04": _gen_c04(w, d, z, muro, nivel)
			"C05": _gen_c05(w, d, z, muro, nivel)
			"C06": _gen_c06(w, d, z, muro, cubierta, nivel)
			"C07": _gen_c07(w, d, z, muro, cubierta, nivel)
			"C08": _gen_c08(w, d, z, muro, cubierta, nivel)
			"P01": _gen_p01(w, d, z, muro, cubierta, nivel)
			"P02": _gen_p02(w, d, z, muro, nivel)
			"P03": _gen_p03(w, d, z, muro, cubierta, nivel)
			"P04": _gen_p04(w, d, z, muro, nivel)
			"P05": _gen_p05(w, d, z, muro, cubierta, nivel)
			"P06": _gen_p06(w, d, z, nivel)
			"P07": _gen_p07(w, d, z, nivel)
			"P08": _gen_p08(w, d, z, muro, cubierta, nivel)
			"P09": _gen_p09(w, d, z, muro, cubierta, nivel)
			"P10": _gen_p10(w, d, z, nivel)
			"P11": _gen_p11(w, d, z, nivel)
		if _residencial and nivel == 5 and not _rec.is_empty():
			_dotar_patio(w, d, z, tipo, v, lado)

	_colocar_piezas = false
	cache[clave] = g.malla()
	return cache[clave]

## 1. CABAÑA SUREÑA TRADICIONAL (R01) — FACHADA DESPEJADA + GARAJE LATERAL IZQ/DER.
func _gen_r01(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	caja(0, 1.82, 0, w, 2.94, d, muro)
	techo(0, 3.28, 0, w, d, 2.35, cubierta, true)
	# Chimenea sureña de piedra en costado opuesto al garaje.
	caja(-sl * (w * .32), 4.65, -1.2, .72, 2.9, .78, PIEDRA)
	caja(-sl * (w * .32), 6.12, -1.2, .88, .16, .94, HIERRO)
	# Zócalos laterales y cantería.
	for i: int in [-1, 1]:
		caja(i * (w * .5 + .04), .60, 0, .14, .50, d, PIEDRA)
	# Fachada principal (+Z) totalmente despejada: puerta desde descriptor + alero + ventanal.
	var puertas_r01 := CatEdif.puertas_locales("R01", v)
	var px: float = (puertas_r01[0].pos as Vector2).x
	var wx := sl * 1.55
	puerta(px, 1.44, z, MADERA_OSC)
	caja(px, 2.74, z + .58, 1.95, .14, 1.15, cubierta)
	for sx: int in [-1, 1]:
		caja(px + sx * .82, 1.45, z + 1.02, .11, 2.55, .11, MADERA)
	ventana(wx, 1.86, z, 2.05, 1.32)
	# Ventanas laterales y trasera.
	ventana_lat(-sl * w * .5, 1.86, .4, 1.65, 1.25, -lado)
	ventana_lat(sl * w * .5, 1.86, -1.6, 1.35, 1.15, lado)
	_win_seq += 1
	caja(0, 1.86, -z - .08, 1.8, 1.25, .14, MARCO)
	_caja_vidrio(0, 1.86, -z - .14, 1.6, 1.08, .08, _win_seq, 0)
	# Cobertizo/garaje estrictamente AL COSTADO de la cabaña, nunca delante de la puerta.
	var gx := CatEdif.x_garaje_local("R01", v)
	_carport_lateral(gx, .35, 3.0, 5.1, cubierta.darkened(.06), lado, 2.95, true)
	if nivel == 5:
		caja(px, .12, z + .52, 1.75, .24, .65, PIEDRA)
		caja(px, .06, z + 1.05, 1.65, .12, .55, BASE)
		# Sendero peatonal desde la puerta hasta el portón en la reja.
		var z_c01 := CatEdif.cerco_z_local("R01")
		caja(px, .045, (z + z_c01) * .5, 1.12, .08, maxf(.5, z_c01 - z), _sendero_col)
		# Antejardín y cerco variado con portón peatonal alineado a la puerta.
		jardin(wx, z + 1.6, v * 13 + 3)
		jardin(px - sl * 1.6, z + 1.5, v * 19 + 7)
		_cerco_frente(-w * .48, w * .48, z_c01, _estilo_cerco(v), v, _aberturas_de_puertas(puertas_r01))
		# Patio trasero discreto.
		caja(-sl * 1.2, .05, -z - 1.1, 3.4, .10, 2.1, MADERA_CLARA)

## 2. CASA FAMILIAR TRADICIONAL (R02) — Ladrillo, ventanal saliente, porche y garaje lateral.
func _gen_r02(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	caja(0, 1.82, 0, w, 2.96, d, muro)
	techo(0, 3.30, 0, w, d, 2.05, cubierta, false)
	caja(-sl * 2.6, 4.35, -1.5, .74, 2.2, .74, BASE)
	# Ventanal saliente (bow window) + porche acogedor.
	var bx := -sl * 2.9
	caja(bx, 1.78, z + .24, 3.3, 2.75, .48, ESTUCO_CREMA)
	ventana(bx, 1.88, z + .48, 2.2, 1.35)
	techo(bx, 3.16, z - .45, 3.7, 2.2, 1.05, cubierta, true)
	var puertas_r02 := CatEdif.puertas_locales("R02", v)
	var px_r02: float = (puertas_r02[0].pos as Vector2).x
	puerta(px_r02, 1.44, z)
	caja(px_r02, .22, z + 1.0, 3.2, .24, 2.0, MADERA)
	techo(px_r02, 3.08, z + .9, 3.4, 2.1, 1.0, cubierta, true)
	for sx: int in [-1, 1]:
		caja(px_r02 + sx * 1.35, 1.65, z + 1.7, .24, 2.7, .24, MARCO)
	ventana(sl * 3.1, 1.88, z, 1.8, 1.3)
	for sx: int in [-1, 1]:
		ventana_lat(sx * w * .5, 1.86, 0.0, 1.6, 1.25, sx)
	# Garaje/cobertizo lateral fuera de la fachada principal.
	_carport_lateral(CatEdif.x_garaje_local("R02", v), .35, 3.1, 5.4, cubierta.darkened(.05), lado, 3.05, true)
	if nivel == 5:
		var z_c02 := CatEdif.cerco_z_local("R02")
		caja(px_r02, .09, z + 2.25, 1.8, .18, .55, BASE)
		jardin(bx, z + 1.8, v * 23 + 5)
		_cerco_frente(-w * .48, w * .48, z_c02, _estilo_cerco(v + 1), v, _aberturas_de_puertas(puertas_r02))
		caja(0, .05, -z - 1.3, 4.8, .10, 2.4, CONCRETO_PAD)

## 3. CASA SUREÑA CONTEMPORÁNEA (R03) — Madera oscura, piedra, gran alero y garaje lateral integrado.
func _gen_r03(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 4.2
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.88, 0, ancho, 3.08, d, muro)
	techo(x, 3.42, 0, ancho, d, 2.25, cubierta, true)
	caja(x - sl * ancho * .28, 4.65, -2.0, .72, 2.7, .76, PIEDRA)
	# Volumen de garaje lateral integrado con portón seccional madera.
	caja(gx, 1.78, -.2, ala, 2.86, d - .4, PIEDRA)
	caja(gx, 1.48, z - .4, 3.25, 2.32, .20, MADERA_OSC)
	techo(gx, 3.22, -.2, ala, d - .4, 1.15, cubierta, true)
	# Pórtico amplio con madera y piedra.
	caja(x, .24, z + 1.05, 6.2, .24, 2.1, MADERA)
	techo(x, 3.16, z + .95, 6.5, 2.2, 1.08, cubierta, true)
	for sx: int in [-1, 1]:
		caja(x + sx * 2.7, 1.68, z + 1.75, .26, 2.85, .26, MADERA_OSC)
		caja(x + sx * 2.7, .82, z + 1.75, .56, 1.15, .56, PIEDRA)
	var puertas_r03 := CatEdif.puertas_locales("R03", v)
	puerta((puertas_r03[0].pos as Vector2).x, 1.44, z, MADERA_CLARA)
	ventana(x + sl * 1.9, 1.96, z, 2.4, 1.65)
	ventana_lat(x - sl * ancho * .5, 1.96, 0.0, 2.2, 1.55, -lado)
	_win_seq += 1
	caja(x, 1.96, -z - .08, 3.2, 1.55, .14, MARCO)
	_caja_vidrio(x, 1.96, -z - .14, 3.0, 1.38, .08, _win_seq, 0)
	if nivel == 5:
		var z_c03 := CatEdif.cerco_z_local("R03")
		jardin(x - sl * 2.6, z + 2.4, v * 31 + 2)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c03, _estilo_cerco(v + 2), v, _aberturas_de_puertas(puertas_r03))
		caja(x, .06, -z - 1.5, 5.8, .12, 2.8, MADERA)

## 4. CASA MEDITERRÁNEA DE DOS PISOS (R04) — Volúmenes escalonados, terraza y garaje lateral.
func _gen_r04(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 4.6
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.82, 0, ancho, 2.94, d, muro)
	caja(x - sl * .4, 4.68, -.7, ancho - 1.6, 2.82, d - 1.5, _muro2 if _muro2.a > 0.01 else muro)
	caja(x, 3.30, 0, ancho + .4, .22, d + .45, MARCO)
	caja(x - sl * .4, 6.12, -.7, ancho - 1.2, .22, d - 1.1, cubierta)
	# Parapeto terraza mediterránea.
	caja(x - sl * .4, 6.38, -.7 - (d - 1.1) * .5 + .11, ancho - 1.2, .34, .22, MARCO)
	# Ala de garaje lateral moderna.
	caja(gx, 1.78, 0, ala, 2.86, d, BASE)
	caja(gx, 1.48, z, 3.5, 2.34, .22, MADERA_OSC)
	caja(gx, 3.26, 0, ala + .24, .22, d + .24, cubierta)
	var puertas_r04 := CatEdif.puertas_locales("R04", v)
	puerta((puertas_r04[0].pos as Vector2).x, 1.44, z)
	ventana(x + sl * 2.2, 1.92, z, 2.9, 1.72)
	for i in 3:
		ventana(x - sl * .4 + (i - 1) * 2.8, 4.78, z - 1.45, 2.0, 1.6)
	for sx: int in [-1, 1]:
		ventana_lat(x + sx * ancho * .5, 1.90, 0.0, 2.0, 1.45, sx)
	if nivel == 5:
		var z_c04 := CatEdif.cerco_z_local("R04")
		for i in 14:
			caja(x - 4.2 + i * .6, 3.78, z + .05, .07, .88, .07, HIERRO)
		caja(x, 4.24, z + .05, 8.6, .08, .08, HIERRO)
		jardin(x - sl * 3.0, z + 2.1, v * 17)
		var c_izq_04 := -w * .48 if lado > 0 else (-w * .48 + ala + 0.15)
		var c_der_04 := (w * .48 - ala - 0.15) if lado > 0 else w * .48
		_cerco_frente(c_izq_04, c_der_04, z_c04, _estilo_cerco(v + 3), v, _aberturas_de_puertas(puertas_r04))

## 5. VIVIENDA RURAL CON CORREDOR (R05) — Estilo campo chileno, teja, pilares y galería frontal.
func _gen_r05(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	caja(0, 1.82, -.5, w, 2.94, d - 1.2, muro)
	techo(0, 3.30, -.1, w + .3, d + 1.1, 2.15, cubierta, false)
	# Corredor frontal a todo lo ancho con pilares de madera y piso de pastelón.
	caja(0, .20, z + .65, w + .2, .22, 2.5, LADRILLO.darkened(.18))
	for i in 5:
		var px := -w * .46 + float(i) * (w * .92 / 4.0)
		caja(px, 1.56, z + 1.7, .18, 2.56, .18, MADERA_OSC)
		caja(px, .46, z + 1.7, .34, .42, .34, PIEDRA)
	caja(0, 2.86, z + 1.7, w + .2, .20, .22, MADERA_OSC)
	var puertas_r05 := CatEdif.puertas_locales("R05", v)
	puerta((puertas_r05[0].pos as Vector2).x, 1.44, (puertas_r05[0].pos as Vector2).y, MADERA)
	ventana(-3.2, 1.86, z - 1.1, 1.8, 1.32)
	ventana(3.2, 1.86, z - 1.1, 1.8, 1.32)
	for sx: int in [-1, 1]:
		ventana_lat(sx * w * .5, 1.86, -.5, 1.8, 1.25, sx)
	# Estacionamiento lateral techado tipo ramada.
	_carport_lateral(CatEdif.x_garaje_local("R05", v), .35, 3.1, 5.2, cubierta.darkened(.08), lado, 2.85, false)
	if nivel == 5:
		var z_c05 := CatEdif.cerco_z_local("R05")
		jardin(-3.4, z + 2.6, v * 29)
		jardin(3.4, z + 2.6, v * 37)
		_cerco_frente(-w * .5, w * .5, z_c05, _estilo_cerco(1), v, _aberturas_de_puertas(puertas_r05))

## 6. VIVIENDA SOCIAL DE UN PISO (R06) — Compacta, funcional, dos aguas bajas y entrada lateral.
func _gen_r06(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	caja(0, 1.68, 0, w, 2.68, d, muro)
	techo(0, 3.04, 0, w, d, 1.35, cubierta, false)
	var puertas_r06 := CatEdif.puertas_locales("R06", v)
	var px_r06: float = (puertas_r06[0].pos as Vector2).x
	puerta(px_r06, 1.34, z, MADERA_OSC)
	ventana(sl * 1.45, 1.72, z, 1.55, 1.15)
	ventana_lat(-sl * w * .5, 1.72, 0.0, 1.35, 1.08, -lado)
	_win_seq += 1
	caja(0, 1.72, -z - .08, 1.45, 1.08, .14, MARCO)
	_caja_vidrio(0, 1.72, -z - .14, 1.28, .92, .08, _win_seq, 0)
	# Acceso vehicular lateral compacto.
	_carport_lateral(CatEdif.x_garaje_local("R06", v), .3, 2.85, 4.9, cubierta, lado, 2.68, false)
	if nivel == 5:
		var z_c06 := CatEdif.cerco_z_local("R06")
		caja(px_r06, .08, z + .45, 1.35, .16, .55, BASE)
		caja(px_r06, .045, (z + z_c06) * .5, 1.05, .08, maxf(.5, z_c06 - z), _sendero_col)
		jardin(sl * 1.45, z + 1.4, v * 11)
		_cerco_frente(-w * .48, w * .48, z_c06, _estilo_cerco(v % 2), v, _aberturas_de_puertas(puertas_r06))

## 7. VIVIENDA SOCIAL PAREADA DE DOS PISOS (R07) — Sin garaje, dos unidades simétricas con muro cortafuego central.
func _gen_r07(w: float, d: float, z: float, muro: Color, cubierta: Color, v: int, nivel: int) -> void:
	caja(0, 2.95, 0, w, 5.2, d, muro)
	# Muro cortafuego central característico de la vivienda pareada chilena.
	caja(0, 3.55, 0, .28, 6.2, d + .28, BASE.lightened(.08))
	techo(-w * .25, 5.56, 0, w * .49, d, 1.28, cubierta, false)
	techo(w * .25, 5.56, 0, w * .49, d, 1.28, cubierta.darkened(.06), false)
	var puertas_r07 := CatEdif.puertas_locales("R07", v)
	for i in 2:
		var sx := -1 if i == 0 else 1
		var cx := float(sx) * w * .26
		var px_u: float = (puertas_r07[i].pos as Vector2).x
		puerta(px_u, 1.38, z, MADERA if sx < 0 else MADERA_OSC)
		# Alero/marquesina peatonal sobre cada puerta independiente.
		caja(px_u, 2.66, z + .48, 1.56, .12, .86, cubierta.darkened(.08))
		for s_al: int in [-1, 1]:
			caja(px_u + float(s_al) * .68, 2.40, z + .14, .06, .48, .22, HIERRO)
		ventana(cx + float(sx) * .95, 1.76, z, 1.35, 1.18)
		ventana(cx, 4.22, z, 1.85, 1.25)
		ventana_lat(float(sx) * w * .5, 1.76, 0.0, 1.3, 1.1, sx)
		ventana_lat(float(sx) * w * .5, 4.22, 0.0, 1.3, 1.1, sx)
	if nivel == 5:
		var z_c07 := CatEdif.cerco_z_local("R07")
		# Sin losa ni acceso vehicular ficticio. Cada unidad tiene su escalón y sendero propio hacia su portón.
		for i in 2:
			var sx := -1 if i == 0 else 1
			var px_u: float = (puertas_r07[i].pos as Vector2).x
			caja(px_u, .10, z + .42, 1.48, .20, .62, BASE)
			var largo_s := maxf(.5, z_c07 - (z + .30))
			caja(px_u, .04, z + .30 + largo_s * .5, 1.12, .08, largo_s, _sendero_col)
			# Jardinería lateral bajo las ventanas sin obstruir las puertas ni los senderos.
			jardin(float(sx) * 3.75, z + 1.35, v * 17 + sx * 5)
		# Murete divisorio central entre antejardines de ambas viviendas pareadas.
		caja(0.0, .34, (z + z_c07) * .5, .14, .68, maxf(.5, z_c07 - z - .15), BASE)
		_cerco_frente(-w * .48, w * .48, z_c07, _estilo_cerco(v % 3), v, _aberturas_de_puertas(puertas_r07, 1.46))

## 8. CASA FAMILIAR CONTEMPORÁNEA (R08) — Techo a un agua, volúmenes puros madera/estuco.
func _gen_r08(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 3.6
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.86, 0, ancho, 3.04, d, muro)
	caja(x, 4.72, -.35, ancho - .6, 2.75, d - .9, _muro2 if _muro2.a > 0.01 else (MADERA if v % 2 == 0 else muro.darkened(.08)))
	techo_un_agua(x, 6.08, 6.95, -.35, ancho - .2, d - .4, cubierta, lado > 0)
	# Garaje lateral contemporáneo con alero horizontal negro/acero.
	caja(gx, 1.72, -.2, ala, 2.74, d - .8, ACERO.lightened(.18))
	caja(gx, 1.42, z - .6, 2.9, 2.22, .18, MADERA_OSC)
	caja(gx, 3.16, -.2, ala + .25, .20, d - .4, HIERRO)
	var puertas_r08 := CatEdif.puertas_locales("R08", v)
	puerta((puertas_r08[0].pos as Vector2).x, 1.44, z, MADERA_OSC)
	ventana(x + sl * 1.7, 1.92, z, 2.6, 1.75)
	ventana(x, 4.76, z - .8, ancho * .62, 1.55)
	if nivel == 5:
		var z_c08 := CatEdif.cerco_z_local("R08")
		jardin(x - sl * 2.0, z + 1.8, v * 41)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c08, _estilo_cerco(0), v, _aberturas_de_puertas(puertas_r08))

## 9. VIVIENDA MEDIA-ALTA GARAJE LATERAL (R09) — Piedra, estuco, cubierta quebrada 2 pisos.
func _gen_r09(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 4.2
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.84, 0, ancho, 3.00, d, muro)
	caja(x, .72, 0, ancho + .14, .82, d + .14, PIEDRA)
	caja(x, 4.72, -.5, ancho - .8, 2.82, d - 1.2, _muro2 if _muro2.a > 0.01 else muro)
	techo(x, 6.14, -.5, ancho - .6, d - 1.0, 1.85, cubierta, false)
	# Garaje lateral techado con portón seccional.
	caja(gx, 1.78, -.2, ala, 2.88, d - .5, muro.darkened(.06))
	caja(gx, 1.48, z - .45, 3.3, 2.34, .20, MADERA_OSC)
	techo(gx, 3.24, -.2, ala + .15, d - .3, 1.35, cubierta, true)
	var puertas_r09 := CatEdif.puertas_locales("R09", v)
	var px_r09: float = (puertas_r09[0].pos as Vector2).x
	puerta(px_r09, 1.44, z)
	caja(px_r09, 2.84, z + .85, 3.4, .18, 1.7, cubierta)
	ventana(x + sl * 2.0, 1.94, z, 2.5, 1.55)
	for i in 3:
		ventana(x + (i - 1) * 2.7, 4.78, z - 1.1, 1.9, 1.45)
	if nivel == 5:
		var z_c09 := CatEdif.cerco_z_local("R09")
		jardin(x - sl * 2.4, z + 2.2, v * 53)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c09, _estilo_cerco(2), v, _aberturas_de_puertas(puertas_r09))

## 10. CASA DE PARCELA AMPLIA (R10) — Planta en L con quincho trasero y garaje lateral separado.
func _gen_r10(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	# Cuerpo principal horizontal + ala trasera formando una L real.
	caja(0, 1.84, .8, w, 2.98, d - 2.6, muro)
	techo(0, 3.36, .8, w, d - 2.4, 2.05, cubierta, false)
	caja(-sl * (w * .30), 1.84, -2.5, w * .40, 2.98, 4.4, muro)
	techo(-sl * (w * .30), 3.36, -2.5, w * .40, 4.6, 1.85, cubierta, true)
	# Quincho/terraza abierta en el rincón interior de la L.
	caja(sl * 2.2, .16, -2.2, 6.2, .20, 4.2, LADRILLO.darkened(.16))
	caja(sl * 4.8, 1.45, -3.5, 1.2, 2.5, .9, PIEDRA)
	for px: float in [0.0, 4.6]:
		caja(sl * px, 1.52, -3.8, .18, 2.65, .18, MADERA_OSC)
	techo_un_agua(sl * 2.2, 2.75, 3.25, -2.2, 6.0, 4.2, cubierta.darkened(.08), lado < 0)
	# Fachada principal y garaje lateral separado.
	var puertas_r10 := CatEdif.puertas_locales("R10", v)
	puerta((puertas_r10[0].pos as Vector2).x, 1.44, (puertas_r10[0].pos as Vector2).y)
	ventana(sl * 3.0, 1.92, .8 + (d - 2.6) * .5, 2.8, 1.55)
	ventana(-sl * 4.8, 1.92, .8 + (d - 2.6) * .5, 2.2, 1.45)
	_carport_lateral(CatEdif.x_garaje_local("R10", v), .35, 3.2, 5.4, cubierta.darkened(.04), lado, 2.95, true)
	if nivel == 5:
		var z_c10 := CatEdif.cerco_z_local("R10")
		jardin(-sl * 3.2, z + 1.6, v * 19)
		jardin(sl * 3.2, z + 1.6, v * 47)
		_cerco_frente(-w * .5, w * .5, z_c10, _estilo_cerco(1), v, _aberturas_de_puertas(puertas_r10))

## 11. CASA SUBURBANA CRAFTSMAN (R11, Norteamérica) — Aleros profundos, pilares de piedra y gable frontal.
func _gen_r11(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 3.8
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.84, 0, ancho, 2.96, d, muro)
	caja(x, 4.62, -.4, ancho - .6, 2.58, d - 1.0, muro.darkened(.06))
	# Cubierta principal + gable frontal Craftsman con ménsulas.
	techo(x, 5.92, -.4, ancho, d - .6, 2.15, cubierta, false)
	techo(x, 3.30, z + .85, ancho - .4, 2.8, 1.45, cubierta, true)
	# Porche ancho con pilares truncados de piedra + columna madera clara.
	caja(x, .24, z + 1.0, ancho - .6, .28, 2.2, BASE)
	for sx: int in [-1, 1]:
		var px := x + sx * (ancho * .40)
		caja(px, .82, z + 1.85, .64, 1.15, .64, PIEDRA)
		caja(px, 2.08, z + 1.85, .32, 1.38, .32, MARCO)
	# Garaje lateral Craftsman.
	caja(gx, 1.72, -.3, ala, 2.74, d - .8, muro)
	caja(gx, 1.44, z - .7, 2.95, 2.24, .18, MARCO)
	techo(gx, 3.12, -.3, ala + .15, d - .5, 1.25, cubierta, true)
	var puertas_r11 := CatEdif.puertas_locales("R11", v)
	puerta((puertas_r11[0].pos as Vector2).x, 1.44, z, MADERA_OSC)
	for sx: int in [-1, 1]:
		ventana(x + sx * 2.5, 1.90, z, 1.65, 1.35)
		ventana(x + sx * 2.0, 4.66, z - .9, 1.65, 1.28)
	if nivel == 5:
		var z_c11 := CatEdif.cerco_z_local("R11")
		jardin(x - sl * 2.6, z + 2.5, v * 31)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c11, _estilo_cerco(1), v, _aberturas_de_puertas(puertas_r11))

## 12. CASA SUBURBANA RANCH (R12, Norteamérica) — Horizontal baja, gran ventanal y garaje doble lateral.
func _gen_r12(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 4.8
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.72, 0, ancho, 2.76, d, muro)
	caja(x, .68, z + .03, ancho, .76, .16, LADRILLO)
	techo(x, 3.10, 0, ancho + .2, d + .2, 1.42, cubierta, false)
	# Garaje doble lateral integrado a ras de volumen.
	caja(gx, 1.68, .2, ala, 2.68, d - .3, muro.darkened(.03))
	caja(gx, 1.38, z + .05, 4.05, 2.16, .18, MARCO)
	techo(gx, 3.04, .2, ala + .2, d + .1, 1.22, cubierta, true)
	# Gran ventanal panorámico (picture window) + acceso discreto.
	var puertas_r12 := CatEdif.puertas_locales("R12", v)
	puerta((puertas_r12[0].pos as Vector2).x, 1.36, z, MADERA)
	ventana(x + sl * 1.4, 1.76, z, 4.0, 1.45)
	caja(x - sl * 1.2, 4.05, -1.6, .88, 1.6, .82, LADRILLO)
	for sx: int in [-1, 1]:
		ventana_lat(x + sx * ancho * .5, 1.76, 0.0, 2.0, 1.22, sx)
	if nivel == 5:
		var z_c12 := CatEdif.cerco_z_local("R12")
		jardin(x + sl * 1.4, z + 1.5, v * 43)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c12, _estilo_cerco(3), v, _aberturas_de_puertas(puertas_r12))

func _gen_c01(w: float, d: float, z: float, muro: Color, nivel: int) -> void:
	caja(0, 1.8, 0, w, 2.9, d, muro)
	azotea(w, d, 3.25)
	caja(0, 3.39, z + 1.45, 5.1, .82, .2, Color("314b44"))
	caja(0, 2.9, z + .7, w, .16, 1.65, Color("386259"))
	for i in 19:
		caja(i * .51 - 4.6, 2.72, z + 1.48, .51, .32, .14, MARCO if i % 2 else Color("416860"))
	puerta(0, 1.43, z)
	for i: int in [-1, 1]:
		ventana(i * 2.35, 1.95, z, 3.16, 1.78)
		for j in 3:
			ventana_lat(w * .5 * i, 1.9, j * 2.55 - 2.6, 1.5, 1.32, i)
	if nivel == 5:
		caja(0, .085, z + .57, 1.85, .27, .51, BASE)

func _gen_p01(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	caja(0, 1.8, 0, w, 2.9, d, muro)
	caja(0, 4.64, -.8, w - 1.8, 2.86, d - 1.6, BASE)
	caja(0, 3.26, 0, w + .4, .2, d + .42, MARCO)
	techo(0, 6.1, -.8, w - 1.8, d - 1.6, 1.58, cubierta, false)
	caja(0, 3.46, z + 2.4, 5.5, .9, .2, Color("404e49"))
	puerta(0, 1.43, z)
	for lado: int in [-1, 1]:
		ventana(lado * 5.65, 1.92, z, 2.34, 1.9)
		caja(lado * 4.08, 1.82, z + .05, .48, 2.92, .25, PIEDRA)
	for i in 4:
		ventana((i - 1.5) * (w - 1.8) * .24, 4.78, z - 1.6, (w - 1.8) * .18, 1.6)
	caja(0, .24, z + 1, 7.6, .25, 2, BASE)
	for i: int in [-1, 1]:
		caja(i * 3.5, 1.69, z + 1.65, .27, 2.89, .27, MARCO)
	techo(0, 3.12, z + .9, 7.6, 2.1, 1.08, cubierta, true)
	if nivel == 5:
		caja(0, .085, z + 2.57, 1.85, .27, .51, BASE)

func _gen_p02(w: float, d: float, z: float, muro: Color, nivel: int) -> void:
	caja(0, 1.8, 0, w, 2.9, d, muro)
	azotea(w, d, 3.25)
	caja(0, 2.68, z + .23, w + .15, .47, .54, Color("334952"))
	caja(0, 3.41, z + 1.72, 5.74, .84, .24, Color("314450"))
	caja(0, 2.96, z + 1.14, 6.28, .18, 2.18, ACERO)
	for lado: int in [-1, 1]:
		caja(lado * 2.82, 1.61, z + 1.97, .21, 2.55, .21, PIEDRA)
		ventana(lado * 5.37, 1.78, z, 2.45, 1.23)
	caja(-5., 3.94, -1, 1.87, 1.18, 2.32, BASE)
	g.vara(Vector3(-5, 4, -1), Vector3(-5, 8, -1), .072, .041, ACERO)
	for i in 3:
		caja(-5., 7. + .35 * i, -1, 1.2 - .2 * i, .055, .05, ACERO)
	puerta(0, 1.43, z)
	if nivel == 5:
		caja(0, .085, z + .57, 1.85, .27, .51, BASE)
		# Las bahías exteriores hasta la calle se dibujan adaptadas al desnivel en ui/urbanismo.gd.

## --- COMERCIOS ADICIONALES (C02..C08) ---

## C02: Panadería y Café — toldo a rayas rojo/crema, chimenea y terraza con mesas.
func _gen_c02(w: float, d: float, z: float, muro: Color, nivel: int) -> void:
	caja(0, 1.85, -.5, w, 3.0, d - 1.0, muro)
	caja(0, .75, -.5, w + .14, .88, d - .88, LADRILLO)
	techo(0, 3.36, -.5, w + .1, d - .9, 1.15, Color(.52, .26, .20, .5), false)
	caja(-3.2, 4.35, -1.8, .72, 2.1, .72, LADRILLO)
	caja(-3.2, 5.45, -1.8, .88, .18, .88, HIERRO)
	# Toldo rayado terracota/crema y letrero.
	for i in 12:
		var tx := lerpf(-w * .44, w * .44, float(i) / 11.0)
		var tc := Color("8a3f32") if i % 2 == 0 else Color("d8ceb8")
		g.cara(Vector3(tx - .42, 2.86, z - 1.0), Vector3(tx + .42, 2.86, z - 1.0),
			Vector3(tx + .42, 2.38, z + .45), Vector3(tx - .42, 2.38, z + .45), tc, Vector3(0, .94, .32).normalized())
	caja(0, 3.35, z - .92, 4.6, .72, .22, Color("5a3026"))
	puerta(0, 1.43, z - 1.0, MADERA_OSC)
	for sx: int in [-1, 1]:
		ventana(sx * 2.8, 1.88, z - 1.0, 2.3, 1.55)
	if nivel == 5:
		caja(0, .09, z + .65, w * .92, .18, 2.6, MADERA_CLARA)
		for sx: int in [-1, 1]:
			var mx := sx * 2.9
			g.vara(Vector3(mx, .18, z + .85), Vector3(mx, .86, z + .85), .06, .06, HIERRO, 6)
			g.vara(Vector3(mx, .86, z + .85), Vector3(mx, .92, z + .85), .48, .48, MARCO, 8)
			g.vara(Vector3(mx, .92, z + .85), Vector3(mx, 2.28, z + .85), .04, .04, HIERRO, 5)
			g.vara(Vector3(mx, 2.15, z + .85), Vector3(mx, 2.52, z + .85), 1.05, .04, Color("8a4434") if sx < 0 else Color("435c49"), 8)
		jardin(0, z + 1.5, 22)

## C03: Supermercado Vecinal — frontón moderno, franja pizarra/ocre y 3 estacionamientos.
func _gen_c03(w: float, d: float, z: float, muro: Color, nivel: int) -> void:
	caja(0, 2.4, -.3, w, 4.1, d - .6, muro)
	caja(0, 4.55, -.3, w + .3, .36, d - .3, BASE)
	caja(0, 4.25, z - .45, w + .2, .95, .36, Color("344f66"))
	caja(0, 3.68, z - .40, w + .2, .26, .40, Color("9c6634"))
	caja(0, 3.15, z + .55, 7.6, .22, 2.1, Color("2e3f4d"))
	for sx: int in [-1, 1]:
		caja(sx * 3.5, 1.65, z + 1.3, .24, 2.8, .24, ACERO)
		ventana(sx * 5.6, 2.0, z - .6, 3.8, 1.95)
	_win_seq += 1
	_caja_vidrio(-1.05, 1.72, z - .52, 2.05, 2.6, .16, _win_seq, 0)
	_win_seq += 1
	_caja_vidrio(1.05, 1.72, z - .52, 2.05, 2.6, .16, _win_seq, 0)
	caja(0, 1.72, z - .48, .12, 2.6, .20, MARCO)
	azotea(w - .6, d - 1.2, 4.58)
	if nivel == 5:
		# Las 3 bahías exteriores se adaptan al desnivel real en ui/urbanismo.gd.
		for lx: float in [-7.6, 7.6]:
			g.vara(Vector3(lx, 0, z - 0.15), Vector3(lx, .85, z - 0.15), .09, .08, Color("9c6634"), 6)

## C04: Estación de Servicio (Bencinera) — marquesina alta, surtidores, tienda y tótem.
func _gen_c04(w: float, d: float, z: float, muro: Color, nivel: int) -> void:
	# Tienda trasera de conveniencia.
	caja(0, 1.95, -z + 2.8, w * .72, 3.2, 5.2, muro)
	caja(0, 3.65, -z + 2.8, w * .74, .26, 5.4, Color("2f4d68"))
	caja(0, 3.84, -z + 2.8, w * .74, .14, 5.4, Color("8f3b32"))
	puerta(0, 1.43, -z + 5.4, ACERO)
	for sx: int in [-1, 1]:
		ventana(sx * 3.8, 1.9, -z + 5.4, 3.4, 1.75)
	# Marquesina alta en voladizo sobre las islas.
	caja(0, 4.65, 2.2, 13.8, .48, 7.2, Color("d2cdc0"))
	caja(0, 4.92, 2.2, 14.0, .20, 7.4, Color("8f3b32"))
	caja(0, 4.40, 2.2, 13.9, .14, 7.3, Color("b08a38"))
	for sx: float in [-5.4, 5.4]:
		for sz: float in [-0.2, 4.4]:
			caja(sx, 2.32, sz, .42, 4.6, .42, Color("c8c4b8"))
			caja(sx, .65, sz, .56, .65, .56, Color("2f4d68"))
	# 2 islas de surtidores con dispensadores.
	for ix: float in [-3.4, 3.4]:
		caja(ix, .14, 2.1, 1.25, .28, 5.2, CONCRETO_PAD)
		for iz: float in [0.8, 3.4]:
			caja(ix, 1.02, iz, .72, 1.48, .54, Color("d2cdc0"))
			caja(ix, 1.56, iz, .74, .34, .56, Color("8f3b32"))
			_win_seq += 1
			_caja_vidrio(ix, 1.18, iz + .28, .46, .28, .04, _win_seq, 0)
	# Tótem alto de precios en esquina.
	caja(-w * .44, 3.25, z - 1.2, 1.35, 6.2, .42, Color("2f4d68"))
	caja(-w * .44, 5.85, z - 1.2, 1.45, .85, .48, Color("8f3b32"))
	for iy in 3:
		caja(-w * .44, 4.5 - iy * .75, z - .97, .96, .42, .05, Color("23272a"))
	if nivel == 5:
		# Solo losa interior dentro de la huella; los accesos exteriores se adaptan en ui/urbanismo.gd.
		caja(0, .03, 0.8, w - .6, .06, d - 2.0, ASFALTO_PAD)

## C05: Farmacia y Galería — 2 pisos urbanos, toldo salvia y cruz sobria.
func _gen_c05(w: float, d: float, z: float, muro: Color, nivel: int) -> void:
	caja(0, 1.9, 0, w, 3.1, d, muro)
	caja(0, 4.85, 0, w, 2.8, d, muro.lightened(.04))
	azotea(w, d, 6.25)
	caja(0, 3.38, z + .45, w + .2, .22, 1.25, Color("3c6449"))
	caja(0, 3.72, z + .15, 5.6, .66, .22, Color("2f4f3a"))
	# Cruz verde de farmacia saliente.
	var cx := -w * .42
	caja(cx, 4.25, z + .55, .22, .95, .24, Color("4f8258"))
	caja(cx, 4.25, z + .55, .95, .22, .24, Color("4f8258"))
	puerta(0, 1.43, z, ACERO)
	for sx: int in [-1, 1]:
		ventana(sx * 3.8, 1.95, z, 3.8, 1.78)
		ventana_lat(sx * w * .5, 1.95, 0, 2.2, 1.4, sx)
	for i in 4:
		var wx := lerpf(-w * .36, w * .36, float(i) / 3.0)
		ventana(wx, 4.85, z, 1.75, 1.45)
		if nivel == 5:
			caja(wx, 4.08, z + .38, 2.05, .09, .78, BASE)
			caja(wx, 4.52, z + .74, 2.05, .06, .06, HIERRO)
			for b in 5:
				caja(wx + lerpf(-.9, .9, float(b) / 4.0), 4.30, z + .74, .05, .44, .05, HIERRO)

## C06: Taller Mecánico — galpón zinc, 2 portones, neumáticos apilados y franja ocre.
func _gen_c06(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	caja(0, 2.25, -.4, w, 3.8, d - .8, muro)
	techo(0, 4.18, -.4, w + .2, d - .6, 1.45, cubierta, false)
	caja(0, .55, z - .72, w + .08, .38, .16, Color("a8893a"))
	for gx: float in [-3.4, 3.4]:
		caja(gx, 1.75, z - .72, 4.4, 2.85, .24, Color("202528"))
		for sl in 5:
			caja(gx, 1.95 + sl * .24, z - .60, 4.1, .06, .12, ACERO)
	ventana_lat(-w * .5, 2.2, -1.0, 2.4, 1.2, -1)
	ventana_lat(w * .5, 2.2, -1.0, 2.4, 1.2, 1)
	if nivel == 5:
		# Pilas de neumáticos en el costado dentro de la huella; bahías exteriores adaptadas en ui/urbanismo.gd.
		for ti in 3:
			g.vara(Vector3(w * .42, .06 + ti * .24, z - .3), Vector3(w * .42, .30 + ti * .24, z - .3), .36, .36, Color("222426"), 8)

## C07: Ferretería y Barraca — bodega + cobertizo lateral con madera apilada.
func _gen_c07(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	caja(-2.4, 2.1, -.3, w - 4.8, 3.5, d - .6, muro)
	techo(-2.4, 3.88, -.3, w - 4.6, d - .4, 1.35, cubierta, false)
	caja(-2.4, 3.55, z - .52, w - 4.8, .72, .22, Color("96542f"))
	puerta(-4.4, 1.43, z - .6, ACERO)
	ventana(-.2, 1.92, z - .6, 2.9, 1.65)
	# Cobertizo abierto lateral con pilas de madera.
	caja(5.4, .06, -.3, 5.0, .12, d - .8, CONCRETO_PAD)
	for sx: float in [3.2, 7.6]:
		for sz: float in [-4.0, 3.4]:
			caja(sx, 1.78, sz, .22, 3.4, .22, ACERO)
	techo_un_agua(5.4, 3.2, 3.8, -.3, 5.2, d - .4, cubierta, false)
	for pz: float in [-2.6, 0.2, 2.0]:
		caja(5.4, .58, pz, 3.4, .88, 1.15, MADERA_CLARA)
		caja(5.4, 1.18, pz, 3.2, .34, 1.05, MADERA)
	# Las bahías exteriores de C07 se adaptan al desnivel real en ui/urbanismo.gd.

## C08: Mercado y Feria Techada — pabellón abierto con cerchas y 6 puestos en lona natural.
func _gen_c08(w: float, d: float, z: float, _muro: Color, cubierta: Color, nivel: int) -> void:
	caja(0, .10, 0, w, .20, d, CONCRETO_PAD)
	# Estructura de pilares y cubierta a dos aguas elevada con linterna superior.
	for sx: float in [-w * .45, 0.0, w * .45]:
		for sz: float in [-z * .82, z * .82]:
			caja(sx, 2.45, sz, .28, 4.7, .28, ACERO)
	techo(0, 4.82, 0, w + .4, d + .4, 1.65, cubierta, false)
	# Linterna de ventilación en cumbrera.
	caja(0, 6.52, 0, w * .58, .55, 2.1, Color(.58, .63, .62, .6))
	techo(0, 6.80, 0, w * .62, 2.4, .55, cubierta.lightened(.08), false)
	# 6 puestos con toldos en tonos lona natural y mesones de madera.
	var cols := [Color("8a4538"), Color("466148"), Color("9c7138"), Color("3a556b"), Color("7d4a58"), Color("5d6b3c")]
	var idx := 0
	for sz: float in [-2.6, 2.6]:
		for sx: float in [-5.2, 0.0, 5.2]:
			caja(sx, .62, sz, 3.4, 1.0, 1.5, MADERA)
			caja(sx, 1.18, sz, 3.1, .20, 1.1, cols[(idx + 2) % cols.size()].lightened(.18))
			for px: float in [-1.5, 1.5]:
				caja(sx + px, 1.45, sz, .10, 2.4, .10, ACERO)
			caja(sx, 2.68, sz, 3.6, .16, 1.9, cols[idx % cols.size()])
			idx += 1
	if nivel == 5:
		caja(0, .06, z + .8, w - 1.2, .12, 1.8, CONCRETO_PAD)

## --- SERVICIOS ADICIONALES (P03..P10) ---

## P03: Cuartel de Bomberos — ladrillo rojo mate, 2 portones de carros y torre campanario.
func _gen_p03(w: float, d: float, z: float, muro: Color, _cubierta: Color, nivel: int) -> void:
	caja(0, 2.15, -.3, w, 3.6, d - .6, muro)
	caja(0, 4.95, -2.0, w - 3.6, 2.2, d - 4.0, muro.darkened(.05))
	caja(0, 6.08, -2.0, w - 3.2, .26, d - 3.6, BASE)
	caja(0, 3.98, -.3, w + .3, .28, d - .2, BASE)
	caja(0, 4.16, -.3, w + .38, .12, d - .12, BASE.darkened(.10))
	# 2 portones rojo bombero mate para carros bomba.
	for gx: float in [-3.6, 3.6]:
		caja(gx, 1.92, z - .52, 4.4, 3.25, .28, MARCO)
		caja(gx, 1.88, z - .44, 3.95, 3.0, .20, Color("8c322b"))
		_win_seq += 1
		for sy in 3:
			_caja_vidrio(gx, 2.2 + sy * .35, z - .32, 3.4, .18, .06, _win_seq, 0)
	# Torre esquinera para secado de mangueras con baliza roja mate.
	var tx := w * .5 - 1.8
	caja(tx, 5.2, -z + 1.8, 2.8, 10.2, 2.8, muro.darkened(.08))
	caja(tx, 9.6, -z + 1.8, 2.9, .75, 2.9, Color("242729"))
	caja(tx, 10.35, -z + 1.8, 3.2, .28, 3.2, BASE)
	g.vara(Vector3(tx, 10.5, -z + 1.8), Vector3(tx, 11.4, -z + 1.8), .14, .08, Color("a63a30"), 8)
	for i in 3:
		ventana(-2.8 + i * 2.8, 5.05, z - 4.0, 1.65, 1.2)
	# Accesos de carros bomba exteriores adaptados al desnivel en ui/urbanismo.gd.

## P04: CESFAM / Posta de Salud — blanco cálido + azul institucional, marquesina y cruz roja.
func _gen_p04(w: float, d: float, z: float, muro: Color, nivel: int) -> void:
	caja(0, 1.9, -.4, w, 3.1, d - .8, muro)
	caja(0, 4.82, -.9, w - 2.4, 2.75, d - 2.2, muro)
	caja(0, 3.42, -.4, w + .3, .26, d - .4, Color("3b5d75"))
	caja(0, 6.24, -.9, w - 2.0, .24, d - 1.8, Color("3b5d75"))
	azotea(w - 2.4, d - 2.2, 6.26)
	# Marquesina frontal de ambulancias con cruz roja.
	caja(0, 3.25, z + 1.15, 7.6, .24, 3.0, Color("d4d2c8"))
	for sx: float in [-3.2, 3.2]:
		caja(sx, 1.62, z + 2.35, .28, 3.15, .28, Color("3b5d75"))
	# Cruz roja bien visible en frontis.
	caja(0, 5.0, z + .22, .42, 1.48, .18, Color("8e3632"))
	caja(0, 5.0, z + .22, 1.48, .42, .18, Color("8e3632"))
	puerta(0, 1.43, z - .8, Color("3b5d75"))
	for sx: int in [-1, 1]:
		ventana(sx * 5.2, 1.95, z - .8, 3.6, 1.65)
	for i in 4:
		ventana(lerpf(-5.4, 5.4, float(i) / 3.0), 4.82, z - 2.0, 2.1, 1.45)
	# Bahías de ambulancia exteriores adaptadas al desnivel en ui/urbanismo.gd.

## Helper de caja rotada en Y (bancas, arcos, mobiliario radial en plazas).
func _caja_rot(centro: Vector3, tam: Vector3, ang_y: float, color: Color) -> void:
	var b := Basis(Vector3.UP, ang_y)
	var vx := b * Vector3(tam.x * 0.5, 0.0, 0.0)
	var vy := Vector3.UP * (tam.y * 0.5)
	var vz := b * Vector3(0.0, 0.0, tam.z * 0.5)
	g.cara(centro - vx + vy - vz, centro + vx + vy - vz, centro + vx + vy + vz, centro - vx + vy + vz, color, Vector3.UP)
	g.cara(centro - vx - vy + vz, centro + vx - vy + vz, centro + vx - vy - vz, centro - vx - vy - vz, color, Vector3.DOWN)
	for lado: int in [-1, 1]:
		var a := centro + vx * float(lado)
		var c := centro + vz * float(lado)
		g.cara(a - vy - vz, a + vy - vz, a + vy + vz, a - vy + vz, color, (b * Vector3.RIGHT) * float(lado))
		g.cara(c - vx - vy, c - vx + vy, c + vx + vy, c + vx - vy, color, (b * Vector3.BACK) * float(lado))

## Banca chilena realista: patas de fundición, listones de asiento, respaldo inclinado y apoyabrazos.
func _banca_real(pos: Vector2, y_base: float, ang_y: float, largo := 1.65) -> void:
	var b := Basis(Vector3.UP, ang_y)
	var o := Vector3(pos.x, y_base, pos.y)
	var off_leg := largo * 0.42
	for s: float in [-off_leg, off_leg]:
		# Patas delanteras y traseras con unión horizontal y apoyabrazos.
		_caja_rot(o + b * Vector3(s, 0.22, 0.16), Vector3(0.08, 0.44, 0.09), ang_y, HIERRO)
		_caja_rot(o + b * Vector3(s, 0.42, -0.18), Vector3(0.08, 0.84, 0.09), ang_y, HIERRO)
		_caja_rot(o + b * Vector3(s, 0.40, 0.0), Vector3(0.07, 0.06, 0.42), ang_y, HIERRO)
		_caja_rot(o + b * Vector3(s, 0.62, 0.01), Vector3(0.06, 0.05, 0.44), ang_y, HIERRO)
		_caja_rot(o + b * Vector3(s, 0.52, 0.18), Vector3(0.06, 0.20, 0.06), ang_y, HIERRO)
	# 3 listones de madera para el asiento.
	for sz: float in [-0.12, 0.0, 0.12]:
		_caja_rot(o + b * Vector3(0.0, 0.46, sz), Vector3(largo, 0.05, 0.095), ang_y, MADERA_CLARA)
	# 2 listones de madera para el respaldo.
	for sy: float in [0.64, 0.80]:
		_caja_rot(o + b * Vector3(0.0, sy, -0.22), Vector3(largo, 0.11, 0.048), ang_y, MADERA)

## Helper para construir una malla de agua independiente para P06 (sin emisión nocturna).
func _obtener_malla_agua_p06() -> ArrayMesh:
	if _malla_agua_p06 != null:
		return _malla_agua_p06
	var ga := Geo.new()
	var col_a := Color(1.0, 1.0, 1.0, 1.0)
	for i in 20:
		var a0 := TAU * float(i) / 20.0
		var a1 := TAU * float(i + 1) / 20.0
		ga.cara(Vector3(0.0, 0.56, 0.0), Vector3(cos(a0) * 2.18, 0.56, sin(a0) * 2.18), Vector3(cos(a1) * 2.18, 0.56, sin(a1) * 2.18), Vector3(cos(a1) * 2.18, 0.56, sin(a1) * 2.18), col_a, Vector3.UP)
		ga.cara(Vector3(0.0, 1.74, 0.0), Vector3(cos(a0) * 0.70, 1.74, sin(a0) * 0.70), Vector3(cos(a1) * 0.70, 1.74, sin(a1) * 0.70), Vector3(cos(a1) * 0.70, 1.74, sin(a1) * 0.70), col_a, Vector3.UP)
	# Chorro central vertical y arcos de agua hacia la taza inferior.
	ga.vara(Vector3(0.0, 1.72, 0.0), Vector3(0.0, 2.58, 0.0), 0.10, 0.04, col_a, 8)
	for i in 4:
		var ang := TAU * float(i) / 4.0 + 0.35
		var p_top := Vector3(cos(ang) * 0.18, 2.38, sin(ang) * 0.18)
		var p_mid := Vector3(cos(ang) * 0.65, 1.98, sin(ang) * 0.65)
		var p_bot := Vector3(cos(ang) * 1.15, 0.58, sin(ang) * 1.15)
		ga.vara(p_top, p_mid, 0.03, 0.025, col_a, 5)
		ga.vara(p_mid, p_bot, 0.025, 0.02, col_a, 5)
	_malla_agua_p06 = ga.malla()
	return _malla_agua_p06

## P05: Escuela Básica chilena — 2 volúmenes diferenciados, corredor, patio escolar real,
## minicancha con arcos abiertos, cerco perimetral y pórtico con frontón.
func _gen_p05(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	var azul_esc := Color("2e4f6e")
	var amarillo_esc := Color("c7a457")
	# Base del patio escolar (y = 0.0..0.10) — sin losa genérica alta que entierre la cancha.
	caja(0.0, 0.04, 0.0, w - 0.1, 0.08, d - 0.1, CONCRETO_PAD)
	# Ala norte de aulas (2 pisos, z = -4.2).
	caja(0.0, 1.72, -4.2, 19.2, 3.24, 5.0, muro)
	caja(0.0, 0.42, -4.2, 19.34, 0.68, 5.14, LADRILLO)
	caja(0.0, 3.28, -4.2, 19.4, 0.22, 5.2, azul_esc)
	caja(0.0, 4.78, -4.2, 19.2, 2.76, 5.0, muro.lightened(.04))
	caja(0.0, 6.12, -4.2, 19.4, 0.22, 5.2, azul_esc)
	techo(0.0, 6.26, -4.2, 19.5, 5.3, 1.75, cubierta, false)
	# Corredor techado frontal (1er y 2do piso) mirando al patio (+Z), sólo al este del ala oeste.
	caja(2.6, 0.14, -1.05, 13.6, 0.14, 1.5, BASE)
	caja(2.6, 3.26, -1.05, 13.6, 0.16, 1.5, BASE)
	caja(2.6, 3.74, -0.35, 13.6, 0.06, 0.06, HIERRO)
	for i in 6:
		var px_c := lerpf(-4.0, 8.6, float(i) / 5.0)
		caja(px_c, 1.70, -0.38, 0.18, 3.12, 0.18, azul_esc)
		caja(px_c, 4.72, -0.38, 0.14, 2.72, 0.14, HIERRO)
	for b_i in 14:
		var bx_r := lerpf(-4.0, 8.6, float(b_i) / 13.0)
		caja(bx_r, 3.52, -0.35, 0.045, 0.44, 0.045, HIERRO)
	# Ventanas amplias de aula en ambos pisos + laterales.
	for i in 6:
		var wx := lerpf(-7.5, 7.5, float(i) / 5.0)
		ventana(wx, 1.92, -1.7, 2.1, 1.48)
		ventana(wx, 4.86, -1.7, 2.1, 1.45)
	for sx: int in [-1, 1]:
		ventana_lat(float(sx) * 9.6, 1.92, -4.2, 1.8, 1.35, sx)
		ventana_lat(float(sx) * 9.6, 4.86, -4.2, 1.8, 1.35, sx)
	# Ala oeste: administración, biblioteca y pórtico de acceso principal hacia la calle (+Z).
	caja(-7.0, 1.66, 1.8, 5.4, 3.16, 7.2, muro)
	caja(-7.0, 0.42, 1.8, 5.54, 0.68, 7.34, LADRILLO)
	techo(-7.0, 3.32, 1.8, 5.6, 7.4, 1.35, cubierta, true)
	# Frontón institucional de acceso en fachada sur (+Z), adelantado al alero del techo a dos aguas (z=5.92).
	caja(-7.0, 3.35, 5.86, 4.2, 0.68, 0.28, azul_esc)
	caja(-7.0, 2.95, 6.04, 3.8, 0.14, 1.05, cubierta.darkened(.08))
	for s_p: int in [-1, 1]:
		caja(-7.0 + float(s_p) * 1.65, 1.52, 6.38, 0.22, 2.86, 0.22, azul_esc)
	puerta(-7.0, 1.40, 5.4, azul_esc)
	ventana_lat(-4.3, 1.78, 1.4, 1.9, 1.35, 1)
	ventana_lat(-4.3, 1.78, 3.8, 1.4, 1.25, 1)
	ventana_lat(-9.7, 1.78, 1.4, 1.9, 1.35, -1)
	ventana_lat(-9.7, 1.78, 3.8, 1.4, 1.25, -1)
	# Minicancha escolar VISIBLE sobre el patio (Y = 0.11..0.13) con arcos tubulares abiertos.
	caja(3.0, 0.095, 2.45, 9.8, 0.05, 5.4, Color("375966"))
	caja(3.0, 0.125, 2.45, 0.08, 0.015, 5.1, Color("e6e2d4"))
	for sz_m: float in [-0.10, 5.00]:
		caja(3.0, 0.125, sz_m, 9.4, 0.015, 0.08, Color("e6e2d4"))
	for sx_m: float in [-1.70, 7.70]:
		caja(sx_m, 0.125, 2.45, 0.08, 0.015, 5.1, Color("e6e2d4"))
		# Mini-arco abierto (postes + travesaño + marco trasero).
		for sz_g: float in [1.60, 3.30]:
			g.vara(Vector3(sx_m, 0.10, sz_g), Vector3(sx_m, 1.22, sz_g), 0.045, 0.045, Color("f0ede4"), 6)
		g.vara(Vector3(sx_m, 1.22, 1.60), Vector3(sx_m, 1.22, 3.30), 0.045, 0.045, Color("f0ede4"), 6)
		var dx_b := -0.45 if sx_m < 3.0 else 0.45
		for sz_g: float in [1.60, 3.30]:
			g.vara(Vector3(sx_m, 1.22, sz_g), Vector3(sx_m + dx_b, 0.10, sz_g), 0.03, 0.03, ACERO, 4)
	# Mástil con bandera chilena sobre pedestal en zona de formación.
	caja(-2.6, 0.22, 5.1, 0.95, 0.28, 0.95, PIEDRA)
	g.vara(Vector3(-2.6, 0.34, 5.1), Vector3(-2.6, 6.4, 5.1), 0.065, 0.035, Color("cfd2d4"), 6)
	g.vara(Vector3(-2.6, 6.4, 5.1), Vector3(-2.6, 6.56, 5.1), 0.09, 0.03, amarillo_esc, 6)
	caja(-2.24, 5.95, 5.1, 0.65, 0.44, 0.04, Color("254a78"))
	caja(-1.54, 5.95, 5.1, 0.75, 0.44, 0.04, Color("f2f0e8"))
	caja(-1.86, 5.51, 5.1, 1.4, 0.44, 0.04, Color("a6342c"))
	# Bancas escolares y jardineras.
	if nivel >= 4:
		_banca_real(Vector2(-2.7, 1.2), 0.08, PI * 0.5, 1.5)
		_banca_real(Vector2(-2.7, 3.4), 0.08, PI * 0.5, 1.5)
		jardin(8.6, 5.6, 505)
		jardin(8.6, 0.3, 509)
	# Cerco perimetral escolar con portón principal (-7.0) y portón secundario (1.5).
	_tramo_cerco_escolar(-9.8, -8.25, z - 0.15)
	_tramo_cerco_escolar(-5.75, 0.55, z - 0.15)
	_tramo_cerco_escolar(2.45, 9.8, z - 0.15)
	# Costados laterales del patio este.
	caja(9.8, 0.25, 2.4, 0.18, 0.50, 8.6, BASE)
	for zi in 12:
		var pz_e := lerpf(-1.6, 6.6, float(zi) / 11.0)
		caja(9.8, 0.96, pz_e, 0.05, 1.05, 0.05, HIERRO)
	caja(9.8, 1.45, 2.4, 0.06, 0.06, 8.6, HIERRO)
	# 2 faroles de patio + 1 farol lateral de acceso (sin tapar la puerta).
	for fp: Vector2 in [Vector2(0.5, -0.6), Vector2(6.5, -0.6), Vector2(-4.9, 6.0)]:
		g.vara(Vector3(fp.x, 0.08, fp.y), Vector3(fp.x, 3.95 if fp.y < 0.0 else 3.25, fp.y), 0.07, 0.05, HIERRO, 6)
		caja(fp.x, 4.02 if fp.y < 0.0 else 3.32, fp.y, 0.28, 0.24, 0.28, ACERO)

func _tramo_cerco_escolar(xa: float, xb: float, zc: float) -> void:
	var largo := xb - xa
	if largo < 0.4:
		return
	var cx := (xa + xb) * 0.5
	caja(cx, 0.22, zc, largo, 0.44, 0.18, BASE)
	var n_b := maxi(2, int(round(largo / 0.34)))
	for i in n_b:
		var px := lerpf(xa + 0.08, xb - 0.08, float(i) / maxf(1.0, float(n_b - 1)))
		caja(px, 0.92, zc, 0.045, 1.02, 0.045, HIERRO)
	caja(cx, 1.40, zc, largo, 0.06, 0.06, HIERRO)
	caja(cx, 0.62, zc, largo, 0.05, 0.05, HIERRO)
	for sx: float in [xa, xb]:
		caja(sx, 0.78, zc, 0.16, 1.56, 0.16, Color("2e4f6e"))

## P06: Plaza de Armas — césped natural, senderos en cruz y anillo, fuente octogonal con shader agua,
## bancas reales con patas/respaldo, 4 alcorques con árboles Vivero y 4 faroles ornamentales.
func _gen_p06(w: float, d: float, _z: float, _nivel: int) -> void:
	# Solera perimetral de piedra y base césped oliva (alfa 0.0 -> textura natural mate).
	caja(0, .055, 0, w, .11, d, Color(.38, .44, .25, .0))
	for sz: float in [-d * 0.495, d * 0.495]:
		caja(0, .08, sz, w, .16, .20, PIEDRA)
	for sx: float in [-w * 0.495, w * 0.495]:
		caja(sx, .08, 0, .20, .16, d, PIEDRA)
	# Senderos perimetrales y cruz central en baldosa sobria.
	for sz: float in [-d * .455, 0.0, d * .455]:
		caja(0, .125, sz, w - .2, .07, 1.9, Color(.60, .57, .51, .7))
	for sx: float in [-w * .455, 0.0, w * .455]:
		caja(sx, .125, 0, 1.9, .07, d - .2, Color(.60, .57, .51, .7))
	# Rotonda central octogonal con ribete de piedra.
	g.vara(Vector3(0, .11, 0), Vector3(0, .18, 0), 4.55, 4.55, Color(.62, .59, .53, .7), 12)
	g.vara(Vector3(0, .17, 0), Vector3(0, .21, 0), 4.72, 4.72, PIEDRA, 12)
	# Fuente octogonal esculpida de 2 niveles (SIN caras alpha=0.6; el agua usa agua.gdshader en instancia()).
	g.vara(Vector3(0, .18, 0), Vector3(0, .66, 0), 2.38, 2.48, PIEDRA, 20)
	g.vara(Vector3(0, .64, 0), Vector3(0, .70, 0), 2.52, 2.52, Color(.66, .63, .57, .7), 20)
	g.vara(Vector3(0, .20, 0), Vector3(0, .54, 0), 2.15, 2.15, PIEDRA.darkened(.28), 12)
	g.vara(Vector3(0, .48, 0), Vector3(0, 1.62, 0), 0.36, 0.24, PIEDRA, 10)
	g.vara(Vector3(0, 1.58, 0), Vector3(0, 1.80, 0), 0.84, 0.78, PIEDRA, 10)
	g.vara(Vector3(0, 1.76, 0), Vector3(0, 1.88, 0), 0.22, 0.14, Color(.58, .55, .49, .7), 8)
	# 4 alcorques de piedra con tierra oscura (los árboles reales Vivero se instancian en instancia()).
	for sx: float in [-5.4, 5.4]:
		for sz: float in [-5.4, 5.4]:
			caja(sx, .16, sz, 1.62, .16, 1.62, PIEDRA)
			caja(sx, .20, sz, 1.24, .12, 1.24, Color(.34, .28, .20, .9))
			jardin(sx - 1.15, sz + 1.05, int(absf(sx * 7 + sz * 13)))
	# 4 bancas reales mirando a la fuente + 4 faroles ornamentales (cabezas emisivas gestionadas en mobiliario.gd).
	for ang_i in 4:
		var ang := PI * .25 + float(ang_i) * PI * .5
		var pos_b := Vector2(cos(ang), sin(ang)) * 3.55
		_banca_real(pos_b, 0.14, -ang - PI * 0.5, 1.55)
	for sx_f: float in [-3.9, 3.9]:
		for sz_f: float in [-3.9, 3.9]:
			g.vara(Vector3(sx_f, 0.12, sz_f), Vector3(sx_f, 0.72, sz_f), 0.14, 0.10, HIERRO, 6)
			g.vara(Vector3(sx_f, 0.72, sz_f), Vector3(sx_f, 3.60, sz_f), 0.065, 0.055, HIERRO, 6)
			caja(sx_f, 3.92, sz_f, 0.34, 0.07, 0.34, HIERRO)
			for cx_f: float in [-0.11, 0.11]:
				for cz_f: float in [-0.11, 0.11]:
					caja(sx_f + cx_f, 3.74, sz_f + cz_f, 0.03, 0.32, 0.03, HIERRO)
			caja(sx_f, 3.72, sz_f, 0.18, 0.24, 0.18, Color("d8d0bc"))

## P07: Multicancha Deportiva de barrio chileno — superficie plana demarcada, arcos tubulares abiertos,
## tableros y aros de básquetbol con soporte independiente, cierre de malla perimetral y 4 torres.
func _gen_p07(w: float, d: float, _z: float, _nivel: int) -> void:
	# Losa de hormigón con margen de seguridad alrededor de la cancha.
	caja(0, .055, 0, w, .11, d, CONCRETO_PAD)
	# Superficie deportiva plana (14.6 x 8.6 m) centrada en z = -0.30.
	var cw := 14.6
	var cd := 8.6
	var cz := -0.30
	var yc := 0.128
	caja(0, 0.115, cz, cw, 0.024, cd, Color("355762"))
	# Áreas de color contrastante en los extremos.
	for sx: int in [-1, 1]:
		caja(float(sx) * (cw * 0.5 - 1.55), 0.119, cz, 3.1, 0.018, 3.6, Color("486259"))
	# Demarcación blanca proporcionada (sin atravesar el cierre perimetral).
	var col_lin := Color("ebe7dc")
	caja(0, yc, cz, 0.09, 0.014, cd - 0.1, col_lin) # Línea media
	for sz_l: float in [cz - cd * 0.5, cz + cd * 0.5]:
		caja(0, yc, sz_l, cw, 0.014, 0.09, col_lin)
	for sx_l: float in [-cw * 0.5, cw * 0.5]:
		caja(sx_l, yc, cz, 0.09, 0.014, cd, col_lin)
	# Círculo central (16 segmentos).
	for i in 16:
		var a0 := TAU * float(i) / 16.0
		var a1 := TAU * float(i + 1) / 16.0
		var p0 := Vector2(cos(a0) * 1.45, cz + sin(a0) * 1.45)
		var p1 := Vector2(cos(a1) * 1.45, cz + sin(a1) * 1.45)
		var mid := (p0 + p1) * 0.5
		_caja_rot(Vector3(mid.x, yc, mid.y), Vector3(p0.distance_to(p1) + 0.04, 0.014, 0.08), -(p1 - p0).angle(), col_lin)
	# Líneas de áreas penales/llaves y arcos de baby-fútbol abiertos + tableros/aros de básquetbol.
	for sx: int in [-1, 1]:
		var s := float(sx)
		var x_fin := s * (cw * 0.5)
		var x_area := x_fin - s * 3.1
		caja(x_area, yc, cz, 0.08, 0.014, 3.6, col_lin)
		for sz_a: float in [cz - 1.8, cz + 1.8]:
			caja((x_fin + x_area) * 0.5, yc, sz_a, 3.1, 0.014, 0.08, col_lin)
		# Arco de baby-fútbol tubular ABIERTO (sin bloque sólido).
		var x_gol := x_fin + s * 0.12
		var x_red := x_fin + s * 0.85
		for sz_p: float in [cz - 1.35, cz + 1.35]:
			g.vara(Vector3(x_gol, 0.12, sz_p), Vector3(x_gol, 1.98, sz_p), 0.05, 0.05, col_lin, 6)
			g.vara(Vector3(x_gol, 1.98, sz_p), Vector3(x_red, 1.80, sz_p), 0.032, 0.032, ACERO, 5)
			g.vara(Vector3(x_red, 0.12, sz_p), Vector3(x_red, 1.80, sz_p), 0.032, 0.032, ACERO, 5)
		g.vara(Vector3(x_gol, 1.98, cz - 1.35), Vector3(x_gol, 1.98, cz + 1.35), 0.05, 0.05, col_lin, 6)
		g.vara(Vector3(x_red, 1.80, cz - 1.35), Vector3(x_red, 1.80, cz + 1.35), 0.032, 0.032, ACERO, 5)
		# Varillas finas simulando malla trasera del arco.
		for mi in 5:
			var mz := lerpf(cz - 1.15, cz + 1.15, float(mi) / 4.0)
			g.vara(Vector3(x_red, 0.14, mz), Vector3(x_red, 1.78, mz), 0.012, 0.012, Color("d4d6d2"), 4)
		# Tablero y aro de básquetbol con soporte independiente detrás del arco.
		var x_sop := x_fin + s * 1.15
		var x_tab := x_fin + s * 0.25
		g.vara(Vector3(x_sop, 0.11, cz), Vector3(x_sop, 3.35, cz), 0.075, 0.065, ACERO, 6)
		g.vara(Vector3(x_sop, 3.35, cz), Vector3(x_tab, 3.35, cz), 0.055, 0.055, ACERO, 5)
		caja(x_tab, 3.35, cz, 0.08, 1.02, 1.68, Color("f0efe9"))
		caja(x_tab - s * 0.045, 3.12, cz, 0.02, 0.42, 0.56, Color("c4472c"))
		caja(x_tab - s * 0.052, 3.12, cz, 0.015, 0.34, 0.48, Color("f0efe9"))
		# Aro naranja octogonal + red blanca.
		var x_aro := x_tab - s * 0.30
		var y_aro := 2.94
		for ri in 8:
			var ra0 := TAU * float(ri) / 8.0
			var ra1 := TAU * float(ri + 1) / 8.0
			var rp0 := Vector3(x_aro + cos(ra0) * 0.22, y_aro, cz + sin(ra0) * 0.22)
			var rp1 := Vector3(x_aro + cos(ra1) * 0.22, y_aro, cz + sin(ra1) * 0.22)
			g.vara(rp0, rp1, 0.022, 0.022, Color("d45d2a"), 5)
			if ri % 2 == 0:
				g.vara(rp0, Vector3(x_aro + cos(ra0) * 0.13, y_aro - 0.34, cz + sin(ra0) * 0.13), 0.012, 0.012, col_lin, 4)
	# Cerco perimetral de protección (postes + travesaños + mallas finas) con portón frontal x=0.
	var z_n := -5.85
	var z_s := 5.85
	var x_o := -8.85
	var x_e := 8.85
	_cerco_cancha_linea(Vector2(x_o, z_n), Vector2(x_e, z_n), 2.8)
	_cerco_cancha_linea(Vector2(x_o, z_s), Vector2(-1.25, z_s), 2.4)
	_cerco_cancha_linea(Vector2(1.25, z_s), Vector2(x_e, z_s), 2.4)
	_cerco_cancha_linea(Vector2(x_o, z_n), Vector2(x_o, z_s), 3.4)
	_cerco_cancha_linea(Vector2(x_e, z_n), Vector2(x_e, z_s), 3.4)
	# Graderías compactas fuera de la línea lateral sur (a ambos lados del portón de acceso).
	for sx_g: float in [-4.9, 4.9]:
		for gi in 2:
			caja(sx_g, 0.32 + float(gi) * 0.34, 4.82 + float(gi) * 0.44, 5.2, 0.30, 0.40, Color(.56, .52, .46, .7))
	# 4 torres altas de iluminación.
	for sx_t: float in [-8.4, 8.4]:
		for sz_t: float in [-5.4, 5.4]:
			g.vara(Vector3(sx_t, .11, sz_t), Vector3(sx_t, 6.7, sz_t), .095, .065, ACERO, 6)
			caja(sx_t, 6.78, sz_t, .68, .22, .38, ACERO)

func _cerco_cancha_linea(a: Vector2, b: Vector2, alto: float) -> void:
	var largo := a.distance_to(b)
	var dir := (b - a).normalized()
	var n_postes := maxi(2, int(ceil(largo / 2.9)) + 1)
	for i in n_postes:
		var pt := a.lerp(b, float(i) / maxf(1.0, float(n_postes - 1)))
		g.vara(Vector3(pt.x, 0.11, pt.y), Vector3(pt.x, alto, pt.y), 0.048, 0.045, ACERO, 5)
	for hy: float in [0.45, alto * 0.55, alto]:
		g.vara(Vector3(a.x, hy, a.y), Vector3(b.x, hy, b.y), 0.025, 0.025, ACERO, 4)
	# Varillas finas verticales dando lectura real de malla olímpica sin bloquear visibilidad.
	var n_v := maxi(3, int(round(largo / 0.85)))
	for i in range(1, n_v):
		var pt := a + dir * (largo * float(i) / float(n_v))
		g.vara(Vector3(pt.x, 0.14, pt.y), Vector3(pt.x, alto - 0.05, pt.y), 0.014, 0.014, Color("4a5458"), 4)

## P08: Biblioteca Cultural — pabellón madera/vidrio, techo a un agua y quiebravistas.
func _gen_p08(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	caja(0, 2.95, -.4, w, 5.2, d - .8, muro)
	techo_un_agua(0, 5.55, 6.85, -.4, w + .8, d + .6, cubierta, true)
	# Gran muro cortina frontal de doble altura dividido en 5 paños coherentes con quiebravistas.
	var cw_tot := w - 2.0
	var cw_seg := cw_tot / 5.0
	for bi in 5:
		_win_seq += 1
		var bx_lib := -cw_tot * 0.5 + cw_seg * (float(bi) + 0.5)
		_caja_vidrio(bx_lib, 2.95, z - .72, cw_seg - 0.08, 4.4, .18, _win_seq, bi % 2)
	for i in 11:
		var lx := lerpf(-w * .42, w * .42, float(i) / 10.0)
		caja(lx, 3.0, z - .46, .14, 4.6, .42, MADERA_CLARA)
	puerta(0, 1.43, z - .7, ACERO)
	if nivel == 5:
		caja(0, .14, z + .4, w * .85, .28, 2.4, BASE)
		caja(0, .07, z + 1.65, w * .55, .14, 1.1, BASE)
		for sx: float in [-4.8, 4.8]:
			caja(sx, .48, z + .8, 2.2, .65, .95, PIEDRA)
			jardin(sx, z + .8, 88 + int(sx))

## P09: Iglesia Sureña (estilo Chiloé) — nave alta, torre campanario con chapitel y rosetón.
func _gen_p09(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	# Nave central alargada con cubierta empinada de tejuela.
	caja(0, 2.85, -1.0, w - 1.2, 5.0, d - 3.6, muro)
	techo(0, 5.38, -1.0, w - .8, d - 3.2, 3.6, cubierta, true)
	# Pórtico frontal con columnas/arcos.
	caja(0, 2.25, z - 2.2, w - 1.6, 3.8, 2.2, muro.lightened(.05))
	for sx: float in [-3.4, -1.1, 1.1, 3.4]:
		caja(sx, 1.85, z - 1.0, .42, 3.4, .42, MARCO)
	puerta(0, 1.55, z - 2.1, MADERA_OSC)
	# Torre campanario frontal + chapitel octogonal + cruz.
	caja(0, 6.2, z - 2.5, 3.6, 4.8, 3.6, muro.darkened(.06))
	for sx: int in [-1, 1]:
		_win_seq += 1
		_caja_vidrio(sx * .9, 7.6, z - .68, .55, 1.35, .12, _win_seq, 2)
	g.vara(Vector3(0, 8.6, z - 2.5), Vector3(0, 12.6, z - 2.5), 1.95, .08, cubierta.darkened(.12), 8)
	g.vara(Vector3(0, 12.5, z - 2.5), Vector3(0, 13.7, z - 2.5), .07, .07, MARCO, 5)
	g.vara(Vector3(-.45, 13.25, z - 2.5), Vector3(.45, 13.25, z - 2.5), .06, .06, MARCO, 5)
	# Rosetón frontal y vitrales laterales.
	g.vara(Vector3(0, 4.35, z - .92), Vector3(0, 4.35, z - .72), .92, .92, Color("3e566e"), 16)
	for i in 4:
		var vz := lerpf(-z + 2.8, z - 5.2, float(i) / 3.0)
		for sx: int in [-1, 1]:
			ventana_lat(sx * (w * .5 - .6), 2.85, vz, 1.15, 2.2, sx)
	if nivel == 5:
		caja(0, .14, z + .2, w * .72, .28, 2.2, PIEDRA)

## P10: Estacionamiento Público — entrada/salida diferenciadas, carril amplio de maniobra,
## 6 plazas demarcadas, caseta de control en islote central, acceso peatonal y 4 postes LED.
func _gen_p10(w: float, d: float, z: float, _nivel: int) -> void:
	var col_lin := Color("ddd8ca")
	var col_tope := Color("b89538")
	var col_azul := Color("2e5e8a")
	# Faldón de cimentación bajo la losa para pendientes longitudinales, laterales y combinadas.
	caja(0, -0.46, 0, w + 0.10, 0.96, d + 0.10, BASE.darkened(.32))
	caja(0, .04, 0, w - 0.1, .08, d - 0.1, ASFALTO_PAD)
	# Solera perimetral baja en los tres costados cerrados + borde lateral frontal.
	caja(0, .12, -z + 0.16, w, .16, .28, BASE)
	for sx_b: float in [-w * .49, w * .49]:
		caja(sx_b, .12, 0, .28, .16, d, BASE)
		caja(sx_b, .44, -0.4, .09, .54, d - 2.6, HIERRO)
	# Sendero peatonal lateral seguro (x = +8.1).
	caja(8.1, .10, 1.0, 1.35, .12, d - 2.2, CONCRETO_PAD)
	# 6 plazas alineadas con el descriptor (lx in [-7.0..7.0], ly = -4.2).
	var plazas_x: Array[float] = [-7.0, -4.2, -1.4, 1.4, 4.2, 7.0]
	for pi in plazas_x.size():
		var lx := plazas_x[pi]
		var z_pl := -4.2
		var c_tope := col_azul if pi == 5 else col_tope
		caja(lx, .105, z_pl - 2.1, 2.0, .09, .18, c_tope)
		if pi == 5:
			caja(lx, .088, z_pl, 2.35, .016, 4.6, Color("2e5e8a"))
			caja(lx, .092, z_pl, 0.95, .016, 0.95, col_lin)
		for sl: int in [-1, 1]:
			caja(lx + float(sl) * 1.36, .090, z_pl + 0.1, .09, .018, 4.9, col_lin)
	# Línea de cierre al fondo y separación de entrada/salida.
	caja(0, .090, -6.55, 16.8, .018, .09, col_lin)
	# Flechas direccionales pintadas en acceso de entrada (x=-5.6) y salida (x=+5.6).
	for f_info: Array in [[-5.6, -1.0, Color("6ca868")], [5.6, 1.0, col_lin]]:
		var fx: float = float(f_info[0])
		var fdir: float = float(f_info[1])
		var fcol: Color = f_info[2]
		caja(fx, .090, 4.7, 0.34, .016, 1.85, fcol)
		var pz_tip := 4.7 + fdir * 1.35
		var pz_base := 4.7 + fdir * 0.72
		g.cara(Vector3(fx - 0.65, .098, pz_base), Vector3(fx + 0.65, .098, pz_base), Vector3(fx, .098, pz_tip), Vector3(fx, .098, pz_tip), fcol, Vector3.UP)
	# Islote central con caseta de control (x=-1.6, z=4.6) y barrera en carril de entrada.
	caja(-1.6, .11, 4.6, 2.8, .14, 3.6, CONCRETO_PAD)
	caja(-1.6, 1.24, 4.6, 2.2, 2.18, 2.6, Color("d4d0c4"))
	caja(-1.6, 2.40, 4.6, 2.55, .18, 2.95, Color("2e4f6e"))
	_win_seq += 1
	_caja_vidrio(-1.6, 1.48, 5.92, 1.55, .86, .06, _win_seq, 0)
	_caja_vidrio(-1.6, 1.48, 3.28, 1.55, .86, .06, _win_seq, 0)
	# Barrera vehicular hacia el carril de entrada (-3.0 -> -6.4).
	caja(-3.05, .56, 4.6, .28, 1.02, .28, col_tope)
	g.vara(Vector3(-3.05, .98, 4.6), Vector3(-6.45, .98, 4.6), .055, .055, Color("9c352d"), 6)
	# Señal azul 'P' en entrada.
	g.vara(Vector3(-7.75, .08, 6.2), Vector3(-7.75, 2.75, 6.2), .055, .055, ACERO, 6)
	caja(-7.75, 2.65, 6.2, .78, .78, .08, col_azul)
	caja(-7.75, 2.65, 6.25, .62, .62, .02, col_lin)
	caja(-7.75, 2.65, 6.27, .48, .48, .02, col_azul)
	# 4 postes de iluminación perimetrales (conectados al pool SpotLight3D en A4).
	for lp: Vector2 in [Vector2(-8.4, -6.3), Vector2(8.4, -6.3), Vector2(-8.4, 2.2), Vector2(8.4, 2.2)]:
		g.vara(Vector3(lp.x, .08, lp.y), Vector3(lp.x, 5.25, lp.y), .085, .06, ACERO, 6)
		caja(lp.x, 5.32, lp.y, .58, .18, .36, ACERO)

## P11: Subestación Eléctrica de distribución — losa industrial, cierre perimetral con portón,
## 2 transformadores con aletas y aisladores, pórtico de salida (y=6.2 m, z=1.8 m) y caseta.
func _gen_p11(w: float, d: float, z: float, _nivel: int) -> void:
	var col_galv := Color("767e82")
	var col_trafo := Color("4c5c58")
	var col_aisl := Color("b79d7c")
	var col_amar := Color("cfa138")
	# Losa de hormigón industrial con lecho de grava central.
	caja(0.0, 0.05, 0.0, w - 0.1, 0.10, d - 0.1, CONCRETO_PAD)
	caja(0.0, 0.10, -0.6, w - 1.4, 0.06, d - 2.2, Color("565955"))
	# Cierre perimetral metálico con zócalo y portón de mantenimiento frontal (x=0).
	_tramo_cerco_escolar(-w * 0.48, -1.65, z - 0.2)
	_tramo_cerco_escolar(1.65, w * 0.48, z - 0.2)
	_tramo_cerco_escolar(-w * 0.48, w * 0.48, -z + 0.2)
	for sx: float in [-w * 0.48, w * 0.48]:
		caja(sx, 0.25, 0.0, 0.18, 0.50, d - 0.4, BASE)
		for zi in 10:
			var pz := lerpf(-z + 0.4, z - 0.4, float(zi) / 9.0)
			caja(sx, 1.15, pz, 0.05, 1.35, 0.05, col_galv)
		caja(sx, 1.82, 0.0, 0.06, 0.06, d - 0.4, col_galv)
	# Señal amarilla de precaución eléctrica junto al portón.
	caja(-2.2, 1.35, z - 0.10, 0.62, 0.62, 0.06, col_amar)
	# 2 transformadores de potencia con aletas de refrigeración y aisladores cerámicos.
	for tx: float in [-2.6, 1.8]:
		caja(tx, 0.18, -1.4, 2.5, 0.22, 2.2, BASE)
		caja(tx, 1.32, -1.4, 2.0, 2.05, 1.65, col_trafo)
		for fi in 5:
			var fx := tx - 0.85 + float(fi) * 0.425
			caja(fx, 1.25, -0.45, 0.07, 1.65, 0.36, col_trafo.darkened(.14))
			caja(fx, 1.25, -2.35, 0.07, 1.65, 0.36, col_trafo.darkened(.14))
		# Estanque conservador superior.
		g.vara(Vector3(tx - 0.85, 2.68, -1.4), Vector3(tx + 0.85, 2.68, -1.4), 0.34, 0.34, col_galv, 8)
		# 3 bushings / aisladores de alta tensión.
		for ax: float in [-0.62, 0.0, 0.62]:
			g.vara(Vector3(tx + ax, 2.34, -1.4), Vector3(tx + ax, 3.62, -1.4), 0.11, 0.07, col_aisl, 6)
			g.vara(Vector3(tx + ax, 3.62, -1.4), Vector3(tx + ax, 3.92, -1.4), 0.04, 0.04, col_galv, 5)
	# Pórtico de acero galvanizado de salida (anclaje cables en y=6.2, z=1.8).
	for px_g: float in [-2.8, 2.8]:
		caja(px_g, 3.15, 1.8, 0.34, 6.2, 0.34, col_galv)
		caja(px_g, 0.25, 1.8, 0.62, 0.42, 0.62, BASE)
	caja(0.0, 6.18, 1.8, 6.2, 0.28, 0.32, col_galv)
	for ax_o: float in [-0.72, 0.0, 0.72]:
		g.vara(Vector3(ax_o, 6.05, 1.8), Vector3(ax_o, 6.52, 1.8), 0.11, 0.08, col_aisl, 6)
	# Barras aéreas internas conectando transformadores al pórtico.
	for ax_b: float in [-0.72, 0.0, 0.72]:
		g.vara(Vector3(-2.6 + ax_b * 0.85, 3.85, -1.4), Vector3(ax_b, 6.20, 1.8), 0.032, 0.032, Color("2a2d30"), 4)
		g.vara(Vector3(1.8 + ax_b * 0.85, 3.85, -1.4), Vector3(ax_b, 6.20, 1.8), 0.032, 0.032, Color("2a2d30"), 4)
	# Caseta compacta de control y tableros.
	caja(4.2, 1.38, 0.4, 2.4, 2.65, 3.2, Color("cfc9ba"))
	caja(4.2, 2.76, 0.4, 2.7, 0.18, 3.5, Color("2e4f6e"))
	puerta(4.2, 1.24, 2.0, ACERO)
	# 2 postes LED de seguridad.
	for lp11: Vector2 in [Vector2(-4.8, 3.6), Vector2(4.8, 3.6)]:
		g.vara(Vector3(lp11.x, 0.10, lp11.y), Vector3(lp11.x, 4.35, lp11.y), 0.07, 0.05, ACERO, 6)
		caja(lp11.x, 4.42, lp11.y, 0.42, 0.16, 0.28, ACERO)

## Estilo de cerco efectivo: la receta residencial manda; el argumento es respaldo.
func _estilo_cerco(respaldo: int) -> int:
	if _residencial and not _rec.is_empty():
		return int(_rec.get("cerco", 0))
	return respaldo

## Anexo posterior de vivienda ampliada/consolidada: muros de material distinto
## (etapa 4), techumbre y vanos (etapa 5). Sobresale levemente del fondo del solar,
## como los cobertizos laterales existentes.
func _ampliacion_si_corresponde(tipo: String, w: float, d: float, z: float, lado: int) -> void:
	if not bool(_rec.get("ampliacion", false)):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(_rec.get("clave", 0)) * 31 + 7) & 0x7FFFFFFF
	var an_w := minf(w * .52, rng.randf_range(3.6, 5.2))
	var an_d := rng.randf_range(2.6, 3.3)
	var dx := rng.randf_range(-w * .18, w * .18)
	match tipo:
		"R10":
			dx = rng.randf_range(w * .10, w * .30) # el ala en L ocupa el fondo izquierdo
		"R03":
			dx = (1.0 if rng.randf() < .5 else -1.0) * rng.randf_range(w * .18, w * .30)
	var x_an := dx
	var z_an := -d * .5 - an_d * .30
	var m2: Color = _rec.get("muro2", _rec.get("muro", BASE))
	var cubierta: Color = _rec.get("techo_color", Color(.4, .4, .4, .4))
	# Muros y zócalo del anexo (estructura: visibles ya en etapa 4).
	caja(x_an, 1.32, z_an, an_w, 2.64, an_d, m2)
	caja(x_an, .16, z_an, an_w + .12, .32, an_d + .12, _rec.get("zocalo", BASE))
	# Techumbre de una agua hacia el fondo (terminación: etapa 5).
	techo_un_agua(x_an, 2.70, 3.28, z_an, an_w + .5, an_d + .6, cubierta.darkened(.04), false)
	# Puerta trasera y ventanas laterales.
	puerta(x_an + rng.randf_range(-an_w * .22, an_w * .22), 1.30, z_an - an_d * .5 - .02, MADERA)
	if an_w > 3.4:
		ventana_lat(x_an - an_w * .5 - .06, 1.45, z_an, an_d * .62, 1.05, -1)
		ventana_lat(x_an + an_w * .5 + .06, 1.45, z_an, an_d * .62, 1.05, 1)

## Dotación doméstica del patio según la receta: senderos, accesorios y vida
## implícita. Solo etapa 5 residencial; todo lo dibujado se marca para animar.
func _dotar_patio(w: float, d: float, z: float, tipo: String, v: int, lado: int) -> void:
	var acc := int(_rec.get("accesorios", 0))
	var fam := str(_rec.get("familia", ""))
	var arbol := bool(_rec.get("arbol", false))
	var n_arb := int(_rec.get("arbustos", 0))
	var hay_anexo := bool(_rec.get("ampliacion", false))
	if acc == 0 and not arbol and n_arb == 0 and not bool(_rec.get("luz_acceso", false)) and not bool(_rec.get("antena", false)):
		return
	_marcar(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(_rec.get("clave", 0)) * 131 + 17) & 0x7FFFFFFF
	var zc := CatEdif.cerco_z_local(tipo)
	var puertas := CatEdif.puertas_locales(tipo, v)
	var px_p := 0.0
	if not puertas.is_empty():
		px_p = float((puertas[0].pos as Vector2).x)
	# Sendero peatonal de cada puerta hasta el portón (material de la receta).
	var z_ini := z + .55
	var z_fin := zc - .15
	if z_fin - z_ini > .6:
		for pt: Dictionary in puertas:
			var px_s := float((pt.pos as Vector2).x)
			caja(px_s, .05, (z_ini + z_fin) * .5, 1.0, .06, z_fin - z_ini, _sendero_col)
	# Ranuras candidatas para accesorios (frente, lateral libre y fondo).
	var zf := minf(z + 1.5, zc - .6)
	var slots_frente: Array[Vector2] = [
		Vector2(px_p + 1.8, zf), Vector2(px_p - 1.8, zf),
		Vector2(-w * .44, zc - .7), Vector2(w * .44, zc - .7),
		Vector2(px_p * .45, zc - .55),
	]
	var s_libre := -float(lado)
	var slots_lado: Array[Vector2] = [
		Vector2(s_libre * (w * .5 + 1.7), d * .30),
		Vector2(s_libre * (w * .5 + 1.7), -d * .12),
		Vector2(s_libre * (w * .5 + 1.7), -d * .48),
	]
	var slots_fondo: Array[Vector2] = []
	if not hay_anexo:
		slots_fondo = [Vector2(w * .26, -d * .5 - 1.2), Vector2(-w * .26, -d * .5 - 1.2)]
	else:
		slots_fondo = [Vector2(-w * .40, -d * .5 - 1.2), Vector2(w * .40, -d * .5 - 1.2)]
	var usados: Array[Vector2] = []
	if acc & (1 << 0):
		_ac_maceteros(_tomar_slot(slots_frente, usados, rng), rng)
	if acc & (1 << 1):
		_ac_plantas(_tomar_slot(slots_frente, usados, rng), px_p, z, rng)
	if acc & (1 << 2) and fam not in ["F", "G"]:
		_ac_mesa_sillas(_tomar_slot(slots_frente, usados, rng), rng)
	if acc & (1 << 3) and fam not in ["F", "G"]:
		_ac_tendedero(_tomar_slot(slots_lado, usados, rng), rng)
	if acc & (1 << 4):
		_ac_bicicleta(_tomar_slot(slots_frente, usados, rng), rng)
	if acc & (1 << 5):
		_ac_basurero(_tomar_slot(slots_frente, usados, rng))
	if acc & (1 << 6):
		_ac_medidor(px_p - 1.35, z + .16)
	if acc & (1 << 7):
		_ac_numero_y_buzon(px_p + 1.35, z + .14, px_p + .95, z + .30)
	if acc & (1 << 8):
		_ac_lenera(_tomar_slot(slots_lado, usados, rng), rng)
	if acc & (1 << 9):
		_ac_bodega(_tomar_slot(slots_lado if rng.randf() < .6 else slots_fondo, usados, rng), rng)
	if acc & (1 << 10):
		_ac_materiales(_tomar_slot(slots_fondo, usados, rng), rng)
	if acc & (1 << 11):
		_ac_arbustos(_tomar_slot(slots_frente, usados, rng), rng, 2)
	if arbol:
		_ac_arbol(_tomar_slot(slots_lado if rng.randf() < .55 else slots_fondo, usados, rng), rng)
	for i in n_arb:
		_ac_arbustos(_tomar_slot(slots_frente, usados, rng), rng, 3)
	if bool(_rec.get("luz_acceso", false)):
		_ac_farol(Vector2(px_p + 1.15, minf(z + 1.1, zc - .4)), rng)
	if bool(_rec.get("antena", false)):
		_ac_antena(w, d, z, tipo)
	_marcar(false)

func _tomar_slot(slots: Array[Vector2], usados: Array[Vector2], rng: RandomNumberGenerator) -> Vector2:
	var orden := range(slots.size())
	orden.shuffle()
	for i: int in orden:
		var p: Vector2 = slots[i]
		var libre := true
		for u: Vector2 in usados:
			if p.distance_to(u) < 1.25:
				libre = false
				break
		if libre:
			usados.append(p)
			return p
	# Sin ranura libre: devuelve la primera corrida levemente.
	var p2: Vector2 = slots[0]
	usados.append(p2)
	return p2 + Vector2(0.0, -0.5)

# --- Accesorios domésticos (todos en coordenadas locales, suelo y=0) ---

func _ac_maceteros(p: Vector2, rng: RandomNumberGenerator) -> void:
	var n := rng.randi_range(2, 3)
	for i in n:
		var mx := p.x + (i - (n - 1) * .5) * .58
		caja(mx, .15, p.y, .46, .30, .40, PIEDRA.lightened(.06))
		caja(mx, .33, p.y, .40, .08, .34, BASE.darkened(.15))
		var verde := Color("4a6b35").lerp(Color("6d8a4a"), rng.randf())
		g.vara(Vector3(mx, .35, p.y), Vector3(mx, .35 + rng.randf_range(.32, .58), p.y), .15, .13, verde, 5)
		g.vara(Vector3(mx, .35 + .18, p.y), Vector3(mx + .16, .35 + .34, p.y + .08), .05, .04, verde.lightened(.08), 4)

func _ac_plantas(p: Vector2, px_p: float, z: float, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(1, 3):
		var q := Vector2(p.x + (i - 1) * .42, p.y)
		caja(q.x, .17, q.y, .30, .34, .30, Color("8a5a3a"))
		caja(q.x, .36, q.y, .26, .06, .26, BASE.darkened(.2))
		var verde := Color("55703c").lerp(Color("7a9a55"), rng.randf())
		g.vara(Vector3(q.x, .36, q.y), Vector3(q.x, .36 + rng.randf_range(.28, .5), q.y), .10, .09, verde, 5)
		g.vara(Vector3(q.x, .5, q.y), Vector3(q.x + .10, .68, q.y - .06), .04, .03, verde.lightened(.1), 4)

func _ac_mesa_sillas(p: Vector2, rng: RandomNumberGenerator) -> void:
	caja(p.x, .40, p.y, .85, .05, .85, MADERA_CLARA)
	for sx: float in [-1, 1]:
		for sz: float in [-1, 1]:
			caja(p.x + sx * .34, .19, p.y + sz * .34, .05, .38, .05, MADERA_OSC)
	for s: int in [-1, 1]:
		var qx := p.x + s * .62
		caja(qx, .24, p.y, .36, .05, .36, MADERA_CLARA)
		for sx2: float in [-1, 1]:
			caja(qx + sx2 * .14, .11, p.y, .04, .22, .04, MADERA_OSC)
		caja(qx, .50, p.y - .16, .36, .42, .04, MADERA_CLARA)

func _ac_tendedero(p: Vector2, rng: RandomNumberGenerator) -> void:
	var ang := rng.randf_range(-.4, .4)
	var dir := Vector2(cos(ang), sin(ang))
	var a := p - dir * .85
	var b := p + dir * .85
	g.vara(Vector3(a.x, .05, a.y), Vector3(a.x, 1.75, a.y), .05, .05, MADERA_OSC, 4)
	g.vara(Vector3(b.x, .05, b.y), Vector3(b.x, 1.75, b.y), .05, .05, MADERA_OSC, 4)
	g.vara(Vector3(a.x, 1.70, a.y), Vector3(b.x, 1.70, b.y), .02, .02, ACERO, 4)
	var colores := [Color("d8d4c8"), Color("9db4c8"), Color("c8a0a0"), Color("a8c8a0")]
	for i in 3:
		var t := .18 + i * .26
		var q := a.lerp(b, t)
		var w_ro := rng.randf_range(.45, .6)
		var c: Color = colores[(i + int(p.x * 7.0)) % colores.size()]
		caja(q.x, 1.32, q.y, w_ro, .62, .03, c)
		# pinza inferior
		caja(q.x, 1.0, q.y, w_ro * .9, .04, .035, BASE)

func _rueda(cx: float, cy: float, cz: float, r: float, grosor: float, color: Color) -> void:
	var n := 8
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cx + cos(a0) * r, cy + sin(a0) * r, cz)
		var p1 := Vector3(cx + cos(a1) * r, cy + sin(a1) * r, cz)
		var mid := (p0 + p1) * .5
		var nrm := Vector3(mid.x - cx, mid.y - cy, 0).normalized()
		g.cara(p0 - Vector3.BACK * grosor, p1 - Vector3.BACK * grosor, p1 + Vector3.BACK * grosor, p0 + Vector3.BACK * grosor, color, nrm)

func _ac_bicicleta(p: Vector2, rng: RandomNumberGenerator) -> void:
	var dir := Vector2.from_angle(rng.randf() * TAU)
	var cx := p.x
	var cz := p.y
	# Ruedas en plano vertical orientado por dir (aproximación: plano XZ→ruedas en XZ rotadas).
	# Se dibujan en el plano vertical que contiene dir.
	for lado_s: float in [-0.42, 0.42]:
		var off := Vector2(-dir.y, dir.x) * lado_s
		# rueda: octógono en plano (dir, up)
		var r := .34
		for i in 8:
			var a0 := TAU * i / 8.0
			var a1 := TAU * (i + 1) / 8.0
			var c0 := Vector3(cx + off.x + dir.x * cos(a0) * r, r + sin(a0) * r, cz + off.y + dir.y * cos(a0) * r)
			var c1 := Vector3(cx + off.x + dir.x * cos(a1) * r, r + sin(a1) * r, cz + off.y + dir.y * cos(a1) * r)
			var wdir := Vector3(dir.x, 0, dir.y)
			var side := wdir.cross(Vector3.UP).normalized() * .02
			g.cara(c0 - side, c1 - side, c1 + side, c0 + side, HIERRO, side.normalized())
	# Cuadro: líneas delgadas.
	var w3 := Vector3(dir.x, 0, dir.y)
	g.vara(Vector3(cx - w3.x * .42, .34, cz - w3.z * .42), Vector3(cx, .78, cz), .03, .03, Color("b03a2e"), 4)
	g.vara(Vector3(cx, .78, cz), Vector3(cx + w3.x * .42, .34, cz + w3.z * .42), .03, .03, Color("b03a2e"), 4)
	g.vara(Vector3(cx - w3.x * .42, .34, cz - w3.z * .42), Vector3(cx + w3.x * .42, .34, cz + w3.z * .42), .03, .03, Color("b03a2e"), 4)
	g.vara(Vector3(cx, .78, cz), Vector3(cx, 1.02, cz), .03, .03, HIERRO, 4)
	g.vara(Vector3(cx - .06, 1.02, cz), Vector3(cx + .10, 1.02, cz), .03, .03, HIERRO, 4)

func _ac_basurero(p: Vector2) -> void:
	var col := Color("3f4a3a") if int(p.x * 13.0) % 2 == 0 else Color("4a4f55")
	caja(p.x, .42, p.y, .56, .84, .56, col)
	caja(p.x, .87, p.y, .60, .08, .60, col.darkened(.25))
	caja(p.x + .18, .55, p.y + .29, .10, .22, .03, MARCO)

func _ac_medidor(px: float, zz: float) -> void:
	caja(px, 1.15, zz, .34, .52, .16, HIERRO)
	caja(px, 1.22, zz + .09, .20, .24, .04, Color("cfd8dc"))
	caja(px, .82, zz + .06, .40, .10, .22, BASE)

func _ac_numero_y_buzon(px: float, zz: float, bx: float, bz: float) -> void:
	caja(px, 1.62, zz, .26, .34, .06, MARCO)
	caja(px, 1.62, zz + .04, .16, .20, .03, Color("e8e4da"))
	# Buzón sobre poste junto a la puerta.
	caja(bx, 1.02, bz, .07, 1.05, .07, MADERA_OSC)
	caja(bx, 1.28, bz, .34, .22, .26, Color("2e4f6e"))
	caja(bx, 1.42, bz, .36, .05, .28, Color("2e4f6e").darkened(.2))

func _ac_lenera(p: Vector2, rng: RandomNumberGenerator) -> void:
	var dir := Vector2.from_angle(rng.randf() * TAU)
	var per := Vector2(-dir.y, dir.x)
	var a := p - dir * .7
	var b := p + dir * .7
	for s: float in [-1, 1]:
		var q := p + per * s * .62
		g.vara(Vector3(q.x, .05, q.y), Vector3(q.x, 1.15, q.y), .06, .06, MADERA_OSC, 4)
	for fila in 2:
		for i in 4:
			var t := .12 + i * .25 + fila * .06
			var q0 := a.lerp(b, t)
			var q1 := a.lerp(b, t + .18)
			var y0 := .28 + fila * .17
			g.vara(Vector3(q0.x, y0, q0.y), Vector3(q1.x, y0 + .03, q1.y), .085, .085, MADERA.darkened(.05 + fila * .06), 5)

func _ac_bodega(p: Vector2, rng: RandomNumberGenerator) -> void:
	var bw := rng.randf_range(1.7, 2.1)
	var bd := rng.randf_range(1.5, 1.9)
	var bh := 2.0
	var mat := _muro2 if _muro2.a > 0.01 else (MADERA if str(_rec.get("familia", "")) in ["F", "G"] else ESTUCO_CREMA)
	caja(p.x, bh * .5, p.y, bw, bh, bd, mat)
	caja(p.x, .12, p.y, bw + .1, .24, bd + .1, BASE)
	techo_un_agua(p.x, bh + .02, bh + .55, p.y, bw + .4, bd + .5, _rec.get("techo_color", Color(.4, .35, .3, .4)).darkened(.08), rng.randf() < .5)
	# Puerta manual (vanos de una planta baja).
	caja(p.x, .95, p.y + bd * .5 + .02, .86, 1.8, .08, MARCO)
	caja(p.x, .92, p.y + bd * .5 + .08, .68, 1.66, .06, MADERA)

func _ac_materiales(p: Vector2, rng: RandomNumberGenerator) -> void:
	# Dos palets con sacos y una pila de ladrillos.
	for i in 2:
		var q := p + Vector2((i - .5) * 1.1, (i % 2) * .4)
		for l in 3:
			caja(q.x, .06 + l * .09, q.y, 1.0, .05, .7, MADERA_CLARA.darkened(.08))
		for s in 3:
			caja(q.x - .3 + s * .3, .30 + (s % 2) * .16, q.y, .42, .28, .5, Color("9a8a70"))
	var bx := p.x + 1.0
	for f in 3:
		for c in 4:
			caja(bx + c * .24 - .3, .12 + f * .11, p.y - .7, .22, .10, .5, LADRILLO.lightened(.05))

func _ac_arbustos(p: Vector2, rng: RandomNumberGenerator, n: int) -> void:
	for i in n:
		var q := p + Vector2(rng.randf_range(-.7, .7), rng.randf_range(-.4, .4))
		var verde := Color("4f6b34").lerp(Color("7d9455"), rng.randf())
		g.vara(Vector3(q.x, .05, q.y), Vector3(q.x, .05 + rng.randf_range(.35, .6), q.y), .18, .16, verde.darkened(.2), 5)
		g.vara(Vector3(q.x, .3, q.y), Vector3(q.x + .12, .5, q.y + .05), .08, .06, verde, 4)

func _ac_arbol(p: Vector2, rng: RandomNumberGenerator) -> void:
	var esc := rng.randf_range(.8, 1.25)
	var h_tr := rng.randf_range(1.9, 2.6) * esc
	var tronco := MADERA.darkened(.12)
	g.vara(Vector3(p.x, -.05, p.y), Vector3(p.x, h_tr, p.y), .16 * esc, .13 * esc, tronco, 5)
	var copa := Color("4a6b33").lerp(Color("6f8f4b"), rng.randf())
	for i in 4:
		var a := TAU * i / 4.0 + rng.randf() * .5
		var q := Vector3(p.x + cos(a) * .45 * esc, h_tr + .25 * esc + (i % 2) * .3 * esc, p.y + sin(a) * .45 * esc)
		var verde2 := copa.lightened(rng.randf() * .12)
		for j in 4:
			var lado2 := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 4.0)
			var centro := q + lado2 * .12 * esc
			var cruz := lado2.cross(Vector3.UP) * .16 * esc
			g.cara(centro - cruz - lado2 * .28 * esc, centro + cruz - lado2 * .28 * esc,
				centro + cruz + lado2 * .22 * esc - Vector3.UP * .18 * esc,
				centro - cruz + lado2 * .22 * esc - Vector3.UP * .18 * esc, verde2, (Vector3.UP + lado2 * .7).normalized())

func _ac_farol(p: Vector2, rng: RandomNumberGenerator) -> void:
	g.vara(Vector3(p.x, .05, p.y), Vector3(p.x, 2.25, p.y), .05, .05, HIERRO, 4)
	caja(p.x, 2.28, p.y, .30, .10, .30, HIERRO)
	_win_seq += 1
	_caja_vidrio(p.x, 2.16, p.y, .20, .20, .20, _win_seq, 0)
	caja(p.x, 2.34, p.y, .26, .05, .26, HIERRO)

func _ac_antena(w: float, d: float, z: float, tipo: String) -> void:
	var pisos := int(CatEdif.TIPOS.get(tipo, {}).get("pisos", 1))
	var y_cum := .4 + float(pisos) * 2.9 + 1.9
	var x_ant := w * .22
	var z_ant := -d * .18
	g.vara(Vector3(x_ant, y_cum - .8, z_ant), Vector3(x_ant, y_cum + 1.1, z_ant), .035, .03, HIERRO, 4)
	g.vara(Vector3(x_ant - .55, y_cum + .55, z_ant), Vector3(x_ant + .55, y_cum + .55, z_ant), .025, .025, HIERRO, 4)
	g.vara(Vector3(x_ant - .4, y_cum + .85, z_ant), Vector3(x_ant + .4, y_cum + .85, z_ant), .022, .022, HIERRO, 4)
	caja(x_ant, y_cum + 1.14, z_ant, .06, .08, .06, Color("c0392b"))

func instancia(o: Dictionary) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.position = Vector3(o.p.x, o.cota, o.p.y)
	nodo.rotation.y = -o.giro
	var var_o: int = int(o.get("variante", int(o.id) % 6))
	nodo.mesh = modelo(o.tipo, o.etapa, var_o, int(o.id))
	nodo.material_override = material
	if o.tipo == "P06" and int(o.etapa) >= 4:
		var agua_mi := MeshInstance3D.new()
		agua_mi.mesh = _obtener_malla_agua_p06()
		agua_mi.material_override = _mat_agua
		agua_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo.add_child(agua_mi)
		if not _vivero_mallas.is_empty():
			var idx_t := 0
			for sx: float in [-5.4, 5.4]:
				for sz: float in [-5.4, 5.4]:
					var arb := MeshInstance3D.new()
					arb.mesh = _vivero_mallas[idx_t % _vivero_mallas.size()]
					arb.material_override = _mat_vegetacion
					arb.position = Vector3(sx, 0.14, sz)
					arb.rotation.y = float(idx_t) * 1.35 + float(var_o) * 0.7
					arb.scale = Vector3.ONE * (0.72 + float(idx_t % 2) * 0.08)
					nodo.add_child(arb)
					idx_t += 1
	if o.etapa >= 4 and o.tipo in ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08", "P01", "P02", "P03", "P04", "P05", "P08", "P10", "P11"]:
		var textos := {
			"C01": "J U N C O", "C02": "PANADERÍA", "C03": "SUPERMERCADO", "C04": "SERVICENTRO",
			"C05": "FARMACIA", "C06": "TALLER", "C07": "FERRETERÍA", "C08": "MERCADO",
			"P01": "MUNICIPIO", "P02": "COMISARÍA", "P03": "BOMBEROS", "P04": "CESFAM",
			"P05": "ESCUELA", "P08": "BIBLIOTECA", "P10": "ESTACIONAM.", "P11": "SUBESTACIÓN"
		}
		var alturas_lbl := {
			"C01": 3.42, "C02": 3.40, "C03": 4.25, "C04": 4.68, "C05": 3.74, "C06": 3.95, "C07": 3.56, "C08": 4.88,
			"P01": 3.42, "P02": 3.42, "P03": 4.02, "P04": 3.46, "P05": 3.35, "P08": 5.32, "P10": 2.40, "P11": 2.76
		}
		var pos_lbl_custom := {
			"C07": Vector3(-2.4, 3.90, 5.58),
			"P05": Vector3(-7.0, 3.36, 6.04),
			"P10": Vector3(-1.6, 2.40, 6.13),
			"P11": Vector3(0.0, 6.48, 2.06),
		}
		var z_off := {
			"C01": 1.56, "C02": -0.78, "C03": -0.20, "C04": -1.05, "C05": 0.28, "C06": -0.52, "C07": -0.35, "C08": 0.52,
			"P01": 2.545, "P02": 1.87, "P03": 0.02, "P04": 2.72, "P05": -1.24, "P08": -0.20, "P10": -0.92, "P11": -2.8
		}
		var cartel := Label3D.new()
		cartel.text = str(textos[o.tipo])
		cartel.double_sided = false
		cartel.font_size = 52 if o.tipo == "P11" else (44 if o.tipo in ["P05", "P10"] else 54)
		cartel.pixel_size = 0.011 if o.tipo == "P11" else (0.0085 if o.tipo == "P10" else (0.011 if o.tipo == "P05" else 0.012))
		if o.tipo == "P11":
			cartel.outline_size = 10
			cartel.outline_modulate = Color("1e2428")
		if pos_lbl_custom.has(o.tipo):
			cartel.position = pos_lbl_custom[o.tipo]
		else:
			cartel.position = Vector3(0, float(alturas_lbl[o.tipo]), o.tam.y * .5 + float(z_off[o.tipo]))
		nodo.add_child(cartel)
		if o.tipo == "P10":
			var cartel_p := Label3D.new()
			cartel_p.text = "P"
			cartel_p.double_sided = true
			cartel_p.font_size = 64
			cartel_p.pixel_size = 0.0082
			cartel_p.modulate = Color("f4f2ea")
			cartel_p.position = Vector3(-7.75, 2.65, 6.29)
			nodo.add_child(cartel_p)
	return nodo
