extends RefCounted
## Generador procedural de arquitectura urbana y residencial.
## Frente local +Z, origen en cota de apoyo (Y=0).
## 12 tipologías residenciales (10 chilenas + 2 norteamericanas) + C01, P01, P02.
const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Vivero = preload("res://world/vegetation/vivero.gd")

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
var _mat_vegetacion := ShaderMaterial.new()
var _vivero_mallas: Array[ArrayMesh] = []
var cache := {}

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")
	var viv := Vivero.new()
	_mat_vegetacion.shader = preload("res://rendering/shaders/vegetacion.gdshader")
	_mat_vegetacion.set_shader_parameter("follaje", viv.textura())
	_vivero_mallas.append(viv.arbol(2, 0))
	_vivero_mallas.append(viv.arbol(0, 1))

func caja(x: float, y: float, z: float, w: float, h: float, d: float, color: Color) -> void:
	_pieza(Vector3(x, y, z), Vector3(w, h, d), color)

func _pieza(p: Vector3, tam: Vector3, color: Color) -> void:
	var x := Vector3.RIGHT * tam.x * .5
	var z := Vector3.BACK * tam.z * .5
	var y := Vector3.UP * tam.y * .5
	g.cara(p - x + y - z, p + x + y - z, p + x + y + z, p - x + y + z, color, Vector3.UP)
	for lado in [-1, 1]:
		var a: Vector3 = p + x * lado
		var b: Vector3 = p + z * lado
		g.cara(a - y - z, a + y - z, a + y + z, a - y + z, color, Vector3.RIGHT * lado)
		g.cara(b - x - y, b - x + y, b + x + y, b + x - y, color, Vector3.BACK * lado)

func techo(x: float, y: float, z: float, w: float, d: float, h: float, color: Color, frente: bool) -> void:
	var centro := Vector3(x, y, z)
	var largo := Vector3.BACK * (d * .5 + .42) if frente else Vector3.RIGHT * (w * .5 + .42)
	var ancho := Vector3.RIGHT * (w * .5 + .44) if frente else Vector3.BACK * (d * .5 + .44)
	var cima := centro + Vector3.UP * h
	for lado: int in [-1, 1]:
		var ala := centro + ancho * lado
		var normal := (Vector3.UP + ancho.normalized() * lado * h / ancho.length()).normalized()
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

## Cubierta inclinada a un agua (usada en casas contemporáneas y cobertizos laterales).
func techo_un_agua(x: float, y_bajo: float, y_alto: float, z: float, w: float, d: float, color: Color, alto_en_x_pos: bool) -> void:
	var hw := w * .5 + .35
	var hd := d * .5 + .35
	var yl := y_bajo if alto_en_x_pos else y_alto
	var yr := y_alto if alto_en_x_pos else y_bajo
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

func ventana(x: float, y: float, z: float, w: float, h: float) -> void:
	caja(x, y, z, w + .22, h + .22, .14, MARCO)
	caja(x, y, z + .08, w, h, .08, VIDRIO)
	caja(x, y, z + .14, .07, h, .07, MARCO)
	caja(x, y - h * .5 - .09, z, w + .34, .10, .38, BASE)

func ventana_lat(x: float, y: float, z: float, d: float, h: float, lado: int) -> void:
	var sx := float(lado)
	caja(x + sx * .04, y, z, .16, h + .20, d + .20, MARCO)
	caja(x + sx * .11, y, z, .08, h, d, VIDRIO)
	caja(x + sx * .15, y, z, .06, h, .06, MARCO)

func puerta(x: float, y: float, z: float, color_hoja := MADERA) -> void:
	caja(x, y, z, 1.12, 2.18, .22, MARCO)
	caja(x, y - .03, z + .11, .94, 2.08, .12, color_hoja)
	caja(x, y + .44, z + .19, .58, .64, .05, VIDRIO)

func jardin(x: float, z: float, semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4529 + semilla
	for i in 5:
		var p := Vector3(x + rng.randf_range(-.36, .36), .08, z + rng.randf_range(-.30, .30))
		var verde := Color("616838").lerp(Color("869354"), rng.randf())
		var alto := rng.randf_range(.38, .88)
		g.vara(p - Vector3.UP * .22, p + Vector3.UP * alto, .25, .15, verde.darkened(.23), 6)
		for j in 4:
			var lado := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 4.0)
			var centro := p + Vector3.UP * alto + lado * .10
			var cruz := lado.cross(Vector3.UP) * .15
			g.cara(centro - cruz - lado * .20, centro + cruz - lado * .20, centro + cruz + lado * .15 - Vector3.UP * .14, centro - cruz + lado * .15 - Vector3.UP * .14, verde, (Vector3.UP + lado * .7).normalized())
		if i % 2 == 0:
			g.vara(p + Vector3.UP * alto, p + Vector3.UP * (alto + .08), .07, .035, Color("cfba82"))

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
		caja(w * .26, y + .18, i * 2.2 - 1.2, 1.85, .22, 1.55, MARCO)
		caja(w * .26, y + .30, i * 2.2 - 1.2, 1.62, .06, 1.38, VIDRIO)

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
	match estilo % 4:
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

func _porton_peatonal(x_c: float, ancho: float, z_cerco: float, estilo: int, variante: int) -> void:
	var hw := ancho * .5
	var col_pil := (MADERA_OSC if (estilo % 4) == 1 else (LADRILLO if (estilo % 4) == 2 and variante % 2 == 0 else (PIEDRA if (estilo % 4) == 2 else HIERRO)))
	var alto_pil := 1.12
	for s: int in [-1, 1]:
		var px := x_c + float(s) * hw
		var gr := .18 if (estilo % 4) == 2 else .13
		caja(px, alto_pil * .5, z_cerco, gr, alto_pil, gr, col_pil)
		caja(px, alto_pil + .04, z_cerco, gr + .05, .08, gr + .05, BASE if (estilo % 4) == 2 else HIERRO)
	# Hoja peatonal entreabierta hacia el interior (-Z) para dar lectura clara de acceso abierto.
	var col_hoja := MADERA_CLARA if (estilo % 4) == 1 else HIERRO
	var hoja_w := maxf(.55, ancho * .68)
	var x_bis := x_c - hw + .10
	caja(x_bis + .06, .52, z_cerco - hoja_w * .5, .055, .90, hoja_w, col_hoja)
	caja(x_bis + .06, .92, z_cerco - hoja_w * .5, .07, .06, hoja_w + .02, col_hoja)
	caja(x_bis + .06, .18, z_cerco - hoja_w * .5, .07, .06, hoja_w + .02, col_hoja)

func _cerco_frente(x_ini: float, x_fin: float, z_cerco: float, estilo: int, variante: int, aberturas: Array[Vector2] = []) -> void:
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

func modelo(tipo: String, nivel: int, variante := 0) -> ArrayMesh:
	var clave := "%s/%s/%s" % [tipo, nivel, variante % 6]
	if cache.has(clave):
		return cache[clave]
	g = Geo.new()
	var tam: Vector2 = Ciudad.MODELOS[tipo][1]
	var w := tam.x
	var d := tam.y
	var z := d * .5
	var v := variante % 6
	var lado := CatEdif.lado_garaje(tipo, v)
	var sl := float(lado)
	var muro := _paleta_muro(tipo, v)
	var cubierta := _paleta_techo(tipo, v)

	var abierto := tipo in ["P06", "P07", "P10"]
	# Etapas 1..3: replanteo, sobrecimiento y estructura genérica de obra.
	if nivel == 1:
		caja(0, .025, 0, w, .05, d, Color("896942"))
		for i: int in [-1, 1]:
			for j: int in [-1, 1]:
				caja(i * w * .5, .36, j * z, .1, .72, .1, MARCO)
	elif nivel >= 2 and not abierto:
		caja(0, -.09, 0, w + .24, .48, d + .24, BASE.darkened(.32))
		caja(0, .23, 0, w + .16, .26, d + .16, PIEDRA if tipo in ["R01", "R02", "R03", "R04", "R09", "R11", "P09"] else BASE)
	if nivel == 3 and not abierto:
		for i in int(w) + 1:
			for j: int in [-1, 1]:
				caja(i - w * .5, 1.78, j * z, .14, 2.84, .16, MADERA)
		for j: int in [-1, 1]:
			caja(0, 3.2, j * z, w, .2, .18, MADERA)
			caja(j * w * .5, 1.05, 0, .18, 1.38, d, BASE)

	if nivel >= 4:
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
	caja(0, 1.86, -z - .08, 1.8, 1.25, .14, MARCO)
	caja(0, 1.86, -z - .14, 1.6, 1.08, .08, VIDRIO)
	# Cobertizo/garaje estrictamente AL COSTADO de la cabaña, nunca delante de la puerta.
	var gx := CatEdif.x_garaje_local("R01", v)
	_carport_lateral(gx, .35, 3.0, 5.1, cubierta.darkened(.06), lado, 2.95, true)
	if nivel == 5:
		caja(px, .12, z + .52, 1.75, .24, .65, PIEDRA)
		caja(px, .06, z + 1.05, 1.65, .12, .55, BASE)
		# Sendero peatonal desde la puerta hasta el portón en la reja.
		var z_c01 := CatEdif.cerco_z_local("R01")
		caja(px, .045, (z + z_c01) * .5, 1.12, .08, maxf(.5, z_c01 - z), CONCRETO_PAD)
		# Antejardín y cerco variado con portón peatonal alineado a la puerta.
		jardin(wx, z + 1.6, v * 13 + 3)
		jardin(px - sl * 1.6, z + 1.5, v * 19 + 7)
		_cerco_frente(-w * .48, w * .48, z_c01, v, v, _aberturas_de_puertas(puertas_r01))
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
		_cerco_frente(-w * .48, w * .48, z_c02, v + 1, v, _aberturas_de_puertas(puertas_r02))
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
	caja(x, 1.96, -z - .08, 3.2, 1.55, .14, MARCO)
	caja(x, 1.96, -z - .14, 3.0, 1.38, .08, VIDRIO)
	if nivel == 5:
		var z_c03 := CatEdif.cerco_z_local("R03")
		caja(gx, .035, z + 2.55, 3.5, .07, 4.9, CONCRETO_PAD)
		jardin(x - sl * 2.6, z + 2.4, v * 31 + 2)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c03, v + 2, v, _aberturas_de_puertas(puertas_r03))
		caja(x, .06, -z - 1.5, 5.8, .12, 2.8, MADERA)

## 4. CASA MEDITERRÁNEA DE DOS PISOS (R04) — Volúmenes escalonados, terraza y garaje lateral.
func _gen_r04(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 4.6
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.82, 0, ancho, 2.94, d, muro)
	caja(x - sl * .4, 4.68, -.7, ancho - 1.6, 2.82, d - 1.5, muro)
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
		caja(gx, .035, z + 2.65, 3.6, .07, 5.1, CONCRETO_PAD)
		for i in 14:
			caja(x - 4.2 + i * .6, 3.78, z + .05, .07, .88, .07, HIERRO)
		caja(x, 4.24, z + .05, 8.6, .08, .08, HIERRO)
		jardin(x - sl * 3.0, z + 2.1, v * 17)
		var c_izq_04 := -w * .48 if lado > 0 else (-w * .48 + ala + 0.15)
		var c_der_04 := (w * .48 - ala - 0.15) if lado > 0 else w * .48
		_cerco_frente(c_izq_04, c_der_04, z_c04, v + 3, v, _aberturas_de_puertas(puertas_r04))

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
		_cerco_frente(-w * .5, w * .5, z_c05, 1, v, _aberturas_de_puertas(puertas_r05))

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
	caja(0, 1.72, -z - .08, 1.45, 1.08, .14, MARCO)
	caja(0, 1.72, -z - .14, 1.28, .92, .08, VIDRIO)
	# Acceso vehicular lateral compacto.
	_carport_lateral(CatEdif.x_garaje_local("R06", v), .3, 2.85, 4.9, cubierta, lado, 2.68, false)
	if nivel == 5:
		var z_c06 := CatEdif.cerco_z_local("R06")
		caja(px_r06, .08, z + .45, 1.35, .16, .55, BASE)
		caja(px_r06, .045, (z + z_c06) * .5, 1.05, .08, maxf(.5, z_c06 - z), CONCRETO_PAD)
		jardin(sl * 1.45, z + 1.4, v * 11)
		_cerco_frente(-w * .48, w * .48, z_c06, v % 2, v, _aberturas_de_puertas(puertas_r06))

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
			caja(px_u, .04, z + .30 + largo_s * .5, 1.12, .08, largo_s, CONCRETO_PAD)
			# Jardinería lateral bajo las ventanas sin obstruir las puertas ni los senderos.
			jardin(float(sx) * 3.75, z + 1.35, v * 17 + sx * 5)
		# Murete divisorio central entre antejardines de ambas viviendas pareadas.
		caja(0.0, .34, (z + z_c07) * .5, .14, .68, maxf(.5, z_c07 - z - .15), BASE)
		_cerco_frente(-w * .48, w * .48, z_c07, v % 3, v, _aberturas_de_puertas(puertas_r07, 1.46))

## 8. CASA FAMILIAR CONTEMPORÁNEA (R08) — Techo a un agua, volúmenes puros madera/estuco.
func _gen_r08(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 3.6
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.86, 0, ancho, 3.04, d, muro)
	caja(x, 4.72, -.35, ancho - .6, 2.75, d - .9, MADERA if v % 2 == 0 else muro.darkened(.08))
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
		caja(gx, .035, z + 2.5, 3.2, .07, 4.8, CONCRETO_PAD)
		jardin(x - sl * 2.0, z + 1.8, v * 41)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c08, 0, v, _aberturas_de_puertas(puertas_r08))

## 9. VIVIENDA MEDIA-ALTA GARAJE LATERAL (R09) — Piedra, estuco, cubierta quebrada 2 pisos.
func _gen_r09(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	var ala := 4.2
	var ancho := w - ala
	var x := -sl * ala * .5
	var gx := sl * (w * .5 - ala * .5)
	caja(x, 1.84, 0, ancho, 3.00, d, muro)
	caja(x, .72, 0, ancho + .14, .82, d + .14, PIEDRA)
	caja(x, 4.72, -.5, ancho - .8, 2.82, d - 1.2, muro)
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
		caja(gx, .035, z + 2.6, 3.6, .07, 5.0, CONCRETO_PAD)
		jardin(x - sl * 2.4, z + 2.2, v * 53)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c09, 2, v, _aberturas_de_puertas(puertas_r09))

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
		_cerco_frente(-w * .5, w * .5, z_c10, 1, v, _aberturas_de_puertas(puertas_r10))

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
		caja(gx, .035, z + 2.55, 3.3, .07, 4.9, CONCRETO_PAD)
		jardin(x - sl * 2.6, z + 2.5, v * 31)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c11, 1, v, _aberturas_de_puertas(puertas_r11))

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
		caja(gx, .035, z + 2.6, 4.2, .07, 5.0, CONCRETO_PAD)
		jardin(x + sl * 1.4, z + 1.5, v * 43)
		_cerco_frente(x - ancho * .48, x + ancho * .48, z_c12, 3, v, _aberturas_de_puertas(puertas_r12))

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
		for bx: float in [-5.2, 5.2]:
			caja(bx, .03, z + 2.35, 3.2, .06, 4.6, ASFALTO_PAD)
			caja(bx, .065, z + 0.35, 2.2, .11, .18, Color(.82, .78, .28, .9))
			for s_l: int in [-1, 1]:
				caja(bx + s_l * 1.42, .068, z + 2.35, .11, .02, 4.35, Color(.90, .92, .95, .9))
			caja(bx, .068, z + 4.55, 2.95, .02, .12, Color(.24, .46, .76, .92))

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
	caja(0, 1.72, z - .52, 4.2, 2.6, .16, VIDRIO)
	caja(0, 1.72, z - .48, .12, 2.6, .20, MARCO)
	azotea(w - .6, d - 1.2, 4.58)
	if nivel == 5:
		for bx: float in [-5.5, 0.0, 5.5]:
			caja(bx, .03, z + 2.4, 3.1, .06, 4.7, ASFALTO_PAD)
			caja(bx, .065, z + .45, 2.1, .10, .16, Color(.78, .65, .26, .9))
			for sl: int in [-1, 1]:
				caja(bx + sl * 1.44, .068, z + 2.4, .10, .02, 4.45, Color(.77, .75, .68, .9))
		for lx: float in [-7.6, 7.6]:
			g.vara(Vector3(lx, 0, z + 1.5), Vector3(lx, .85, z + 1.5), .09, .08, Color("9c6634"), 6)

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
			caja(ix, 1.18, iz + .28, .46, .28, .04, VIDRIO)
	# Tótem alto de precios en esquina.
	caja(-w * .44, 3.25, z - 1.2, 1.35, 6.2, .42, Color("2f4d68"))
	caja(-w * .44, 5.85, z - 1.2, 1.45, .85, .48, Color("8f3b32"))
	for iy in 3:
		caja(-w * .44, 4.5 - iy * .75, z - .97, .96, .42, .05, Color("23272a"))
	if nivel == 5:
		caja(0, .03, 2.4, w - .6, .06, 9.6, ASFALTO_PAD)
		for bx: float in [-4.0, 4.0]:
			caja(bx, .065, z + 2.2, 3.2, .02, 4.2, Color(.77, .75, .68, .85))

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
		caja(0, .03, z + 2.2, w - .4, .06, 5.2, ASFALTO_PAD)
		# Pilas de neumáticos en el costado.
		for ti in 3:
			g.vara(Vector3(w * .42, .06 + ti * .24, z + .1), Vector3(w * .42, .30 + ti * .24, z + .1), .36, .36, Color("222426"), 8)
		for bx: float in [-3.4, 3.4]:
			caja(bx, .068, z + 2.4, 3.0, .02, 4.4, Color(.77, .75, .68, .85))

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
	if nivel == 5:
		for bx: float in [-4.2, 4.2]:
			caja(bx, .03, z + 2.4, 3.6, .06, 4.8, CONCRETO_PAD)
			caja(bx, .065, z + 4.4, 3.2, .02, .16, Color("a8893a"))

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
		for sy in 3:
			caja(gx, 2.2 + sy * .35, z - .32, 3.4, .18, .06, VIDRIO)
	# Torre esquinera para secado de mangueras con baliza roja mate.
	var tx := w * .5 - 1.8
	caja(tx, 5.2, -z + 1.8, 2.8, 10.2, 2.8, muro.darkened(.08))
	caja(tx, 9.6, -z + 1.8, 2.9, .75, 2.9, Color("242729"))
	caja(tx, 10.35, -z + 1.8, 3.2, .28, 3.2, BASE)
	g.vara(Vector3(tx, 10.5, -z + 1.8), Vector3(tx, 11.4, -z + 1.8), .14, .08, Color("a63a30"), 8)
	for i in 3:
		ventana(-2.8 + i * 2.8, 5.05, z - 4.0, 1.65, 1.2)
	if nivel == 5:
		for bx: float in [-3.6, 3.6]:
			caja(bx, .03, z + 2.4, 4.0, .06, 5.0, CONCRETO_PAD)
			caja(bx, .068, z + 4.6, 3.6, .02, .24, Color("a8893a"))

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
	if nivel == 5:
		for bx: float in [-4.5, 4.5]:
			caja(bx, .03, z + 2.45, 3.4, .06, 4.9, ASFALTO_PAD)
			caja(bx, .068, z + 4.5, 3.1, .02, .16, Color("8e3632"))

## P05: Escuela Básica — ala en L de 2 pisos, patio, multicancha escolar y bandera.
func _gen_p05(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	# Ala norte (2 pisos).
	caja(0, 1.88, -z + 2.6, w, 3.06, 5.0, muro)
	caja(0, 4.78, -z + 2.6, w, 2.74, 5.0, muro.lightened(.03))
	techo(0, 6.18, -z + 2.6, w + .2, 5.2, 1.65, cubierta, false)
	for i in 6:
		var wx := lerpf(-w * .40, w * .40, float(i) / 5.0)
		ventana(wx, 1.96, -z + 5.1, 2.0, 1.4)
		ventana(wx, 4.86, -z + 5.1, 2.0, 1.4)
	# Ala oeste (1 piso con corredor).
	caja(-w * .5 + 2.6, 1.88, 1.4, 4.8, 3.06, 8.6, muro)
	techo(-w * .5 + 2.6, 3.44, 1.4, 5.0, 8.8, 1.45, cubierta, true)
	puerta(-w * .5 + 5.0, 1.43, 1.6, Color("2f4d68"))
	# Patio escolar pavimentado con mini cancha.
	caja(2.6, .06, 1.8, 13.8, .12, 8.8, CONCRETO_PAD)
	caja(3.0, .13, 1.8, 9.6, .04, 5.8, Color("3e5c66"))
	caja(3.0, .155, 1.8, .09, .02, 5.4, Color("cfcbb8"))
	for sx: float in [-1.6, 7.6]:
		caja(sx, .65, 1.8, .12, 1.15, 1.8, Color("cfcbb8"))
	# Mástil con bandera chilena en tonos mate.
	g.vara(Vector3(-3.2, 0, z - .6), Vector3(-3.2, 6.2, z - .6), .06, .035, ACERO, 6)
	caja(-2.85, 5.75, z - .6, .65, .44, .05, Color("2f4d68"))
	caja(-2.15, 5.75, z - .6, .75, .44, .05, Color("dcd9cc"))
	caja(-2.47, 5.31, z - .6, 1.4, .44, .05, Color("8e3632"))

## P06: Plaza de Armas — pileta octagonal central, senderos, alcorques con árboles Vivero, bancas y faroles.
func _gen_p06(w: float, d: float, _z: float, _nivel: int) -> void:
	caja(0, .06, 0, w, .12, d, Color(.45, .49, .29, .0))
	# Senderos perimetrales y cruz central en baldosa sobria.
	for sz: float in [-w * .44, 0.0, w * .44]:
		caja(0, .125, sz, w, .08, 2.1, Color(.58, .56, .50, .7))
	for sx: float in [-w * .44, 0.0, w * .44]:
		caja(sx, .125, 0, 2.1, .08, d, Color(.58, .56, .50, .7))
	# Glorieta/rotonda central con pileta octagonal de agua pizarra natural.
	g.vara(Vector3(0, .12, 0), Vector3(0, .19, 0), 4.6, 4.6, Color(.62, .59, .53, .7), 8)
	g.vara(Vector3(0, .18, 0), Vector3(0, .62, 0), 2.35, 2.45, PIEDRA, 8)
	for i in 8:
		var a0 := TAU * float(i) / 8.0
		var a1 := TAU * float(i + 1) / 8.0
		g.cara(Vector3(0, .58, 0), Vector3(cos(a0) * 2.28, .58, sin(a0) * 2.28), Vector3(cos(a1) * 2.28, .58, sin(a1) * 2.28), Vector3(cos(a1) * 2.28, .58, sin(a1) * 2.28), Color(.25, .42, .46, .6), Vector3.UP)
		g.cara(Vector3(0, 1.82, 0), Vector3(cos(a0) * 0.72, 1.82, sin(a0) * 0.72), Vector3(cos(a1) * 0.72, 1.82, sin(a1) * 0.72), Vector3(cos(a1) * 0.72, 1.82, sin(a1) * 0.72), Color(.32, .50, .54, .6), Vector3.UP)
	g.vara(Vector3(0, .58, 0), Vector3(0, 1.65, 0), .35, .24, PIEDRA, 8)
	g.vara(Vector3(0, 1.62, 0), Vector3(0, 1.85, 0), .85, .75, PIEDRA, 8)
	g.vara(Vector3(0, 1.82, 0), Vector3(0, 2.65, 0), .12, .04, Color(.64, .74, .76, .6), 6)
	# 4 alcorques de piedra con tierra oscura (los árboles reales Vivero se instancian en instancia()).
	for sx: float in [-5.1, 5.1]:
		for sz: float in [-5.1, 5.1]:
			caja(sx, .16, sz, 1.55, .14, 1.55, PIEDRA)
			caja(sx, .19, sz, 1.18, .12, 1.18, Color(.34, .28, .20, .9))
			jardin(sx - 1.2, sz + 1.1, int(absf(sx * 7 + sz * 13)))
	# 4 bancas y 4 faroles mirando a la pileta.
	for ang_i in 4:
		var ang := PI * .25 + float(ang_i) * PI * .5
		var pos_b := Vector2(cos(ang), sin(ang)) * 3.8
		var pos_f := Vector2(cos(ang + .38), sin(ang + .38)) * 6.8
		caja(pos_b.x, .52, pos_b.y, 1.4, .12, .55, MADERA)
		g.vara(Vector3(pos_f.x, .12, pos_f.y), Vector3(pos_f.x, 3.8, pos_f.y), .08, .06, HIERRO, 6)
		caja(pos_f.x, 3.92, pos_f.y, .32, .34, .32, Color("e6c88a"))

## P07: Multicancha Deportiva — cancha pizarra, arcos, aros, graderías y 4 torres de luz.
func _gen_p07(w: float, d: float, z: float, _nivel: int) -> void:
	caja(0, .06, 0, w, .12, d, CONCRETO_PAD)
	caja(0, .13, -.8, w - 2.6, .06, d - 3.6, Color("3b5c63"))
	# Demarcación sobria.
	caja(0, .168, -.8, .12, .02, d - 3.8, Color("cfcbb8"))
	for sx: float in [-w * .5 + 1.35, w * .5 - 1.35]:
		caja(sx, .168, -.8, .12, .02, d - 3.8, Color("cfcbb8"))
		# Arco de baby fútbol + tablero de básquetbol.
		caja(sx, .95, -.8, .14, 1.75, 2.6, Color("cfcbb8"))
		caja(sx, 2.85, -.8, .14, .95, 1.45, Color("cfcbb8"))
		g.vara(Vector3(sx, .16, -.8), Vector3(sx, 2.9, -.8), .08, .08, ACERO, 6)
	for sz: float in [-.8 - (d - 3.8) * .5, -.8 + (d - 3.8) * .5]:
		caja(0, .168, sz, w - 2.6, .02, .12, Color("cfcbb8"))
	# Gradería de 3 niveles en el lado sur (+Z).
	for gi in 3:
		caja(0, .38 + gi * .38, z - .8 - gi * .52, 10.5, .36, .48, Color(.56, .52, .46, .7))
	# 4 torres altas de iluminación.
	for sx: float in [-w * .48, w * .48]:
		for sz: float in [-z * .92, z * .56]:
			g.vara(Vector3(sx, .12, sz), Vector3(sx, 7.2, sz), .10, .07, ACERO, 6)
			caja(sx, 7.25, sz, .72, .26, .42, Color("d4d6d2"))

## P08: Biblioteca Cultural — pabellón madera/vidrio, techo a un agua y quiebravistas.
func _gen_p08(w: float, d: float, z: float, muro: Color, cubierta: Color, nivel: int) -> void:
	caja(0, 2.95, -.4, w, 5.2, d - .8, muro)
	techo_un_agua(0, 5.55, 6.85, -.4, w + .8, d + .6, cubierta, true)
	# Gran muro cortina frontal de doble altura con quiebravistas verticales de madera.
	caja(0, 2.95, z - .72, w - 2.0, 4.4, .18, VIDRIO)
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
		caja(sx * .9, 7.6, z - .68, .55, 1.35, .12, VIDRIO)
	g.vara(Vector3(0, 8.6, z - 2.5), Vector3(0, 12.6, z - 2.5), 1.95, .08, cubierta.darkened(.12), 8)
	g.vara(Vector3(0, 12.5, z - 2.5), Vector3(0, 13.7, z - 2.5), .07, .07, MARCO, 5)
	g.vara(Vector3(-.45, 13.25, z - 2.5), Vector3(.45, 13.25, z - 2.5), .06, .06, MARCO, 5)
	# Rosetón frontal y vitrales laterales.
	g.vara(Vector3(0, 4.35, z - .92), Vector3(0, 4.35, z - .72), .92, .92, Color("3e566e"), 10)
	for i in 4:
		var vz := lerpf(-z + 2.8, z - 5.2, float(i) / 3.0)
		for sx: int in [-1, 1]:
			ventana_lat(sx * (w * .5 - .6), 2.85, vz, 1.15, 2.2, sx)
	if nivel == 5:
		caja(0, .14, z + .2, w * .72, .28, 2.2, PIEDRA)

## P10: Estacionamiento Público — 6 plazas demarcadas, caseta de peaje, barrera y postes.
func _gen_p10(w: float, d: float, z: float, _nivel: int) -> void:
	caja(0, .04, 0, w, .08, d, ASFALTO_PAD)
	# 5 plazas frontales + 1 interior demarcadas con tope ocre.
	for lx: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		caja(lx, .09, z - 2.5, 2.1, .09, .16, Color("a6893a"))
		for sl: int in [-1, 1]:
			caja(lx + sl * 1.38, .088, z - 0.5, .10, .02, 4.3, Color("c6c2b4"))
	caja(0, .09, -2.5, 2.1, .09, .16, Color("a6893a"))
	# Caseta de control y barrera de acceso.
	caja(-w * .36, 1.25, -z + 2.8, 2.3, 2.35, 2.3, Color("d2cec2"))
	caja(-w * .36, 2.48, -z + 2.8, 2.7, .18, 2.7, Color("344d63"))
	caja(-w * .36, 1.45, -z + 3.98, 1.5, .95, .06, VIDRIO)
	caja(-w * .36 + 1.4, .55, -z + 3.9, .32, 1.0, .32, Color("a6893a"))
	g.vara(Vector3(-w * .36 + 1.4, .95, -z + 3.9), Vector3(1.2, .95, -z + 3.9), .055, .055, Color("8e3632"), 5)
	# Baranda perimetral baja y 2 postes de luz.
	for lx: float in [-w * .47, w * .47]:
		caja(lx, .32, 0, .14, .56, d - 1.0, HIERRO)
		g.vara(Vector3(lx, .08, -2.0), Vector3(lx, 5.2, -2.0), .08, .06, ACERO, 6)
		caja(lx, 5.25, -2.0, .62, .18, .38, Color("e6c88a"))

func instancia(o: Dictionary) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.position = Vector3(o.p.x, o.cota, o.p.y)
	nodo.rotation.y = -o.giro
	var var_o: int = int(o.get("variante", int(o.id) % 6))
	nodo.mesh = modelo(o.tipo, o.etapa, var_o)
	nodo.material_override = material
	if o.tipo == "P06" and int(o.etapa) >= 4 and not _vivero_mallas.is_empty():
		var idx_t := 0
		for sx: float in [-5.1, 5.1]:
			for sz: float in [-5.1, 5.1]:
				var arb := MeshInstance3D.new()
				arb.mesh = _vivero_mallas[idx_t % _vivero_mallas.size()]
				arb.material_override = _mat_vegetacion
				arb.position = Vector3(sx, 0.14, sz)
				arb.rotation.y = float(idx_t) * 1.35 + float(var_o) * 0.7
				arb.scale = Vector3.ONE * (0.72 + float(idx_t % 2) * 0.08)
				nodo.add_child(arb)
				idx_t += 1
	if o.etapa >= 4 and o.tipo in ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08", "P01", "P02", "P03", "P04", "P05", "P08", "P10"]:
		var textos := {
			"C01": "J U N C O", "C02": "PANADERÍA", "C03": "SUPERMERCADO", "C04": "SERVICENTRO",
			"C05": "FARMACIA", "C06": "TALLER", "C07": "FERRETERÍA", "C08": "MERCADO",
			"P01": "MUNICIPIO", "P02": "COMISARÍA", "P03": "BOMBEROS", "P04": "CESFAM",
			"P05": "ESCUELA", "P08": "BIBLIOTECA", "P10": "ESTACIONAM."
		}
		var alturas_lbl := {
			"C01": 3.42, "C02": 3.40, "C03": 4.25, "C04": 4.68, "C05": 3.74, "C06": 3.95, "C07": 3.56, "C08": 4.88,
			"P01": 3.42, "P02": 3.42, "P03": 4.02, "P04": 3.46, "P05": 3.52, "P08": 5.32, "P10": 2.52
		}
		var z_off := {
			"C01": 1.56, "C02": -0.78, "C03": -0.20, "C04": -1.05, "C05": 0.28, "C06": -0.52, "C07": -0.35, "C08": 0.52,
			"P01": 2.545, "P02": 1.87, "P03": 0.02, "P04": 2.72, "P05": -1.55, "P08": -0.20, "P10": -2.75
		}
		var cartel := Label3D.new()
		cartel.text = str(textos[o.tipo])
		cartel.double_sided = false
		cartel.font_size = 54
		cartel.pixel_size = .012
		cartel.position = Vector3(0, float(alturas_lbl[o.tipo]), o.tam.y * .5 + float(z_off[o.tipo]))
		nodo.add_child(cartel)
	return nodo
