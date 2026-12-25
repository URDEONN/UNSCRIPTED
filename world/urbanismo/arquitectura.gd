extends RefCounted
## Generador procedural de arquitectura urbana y residencial.
## Frente local +Z, origen en cota de apoyo (Y=0).
## 12 tipologías residenciales (10 chilenas + 2 norteamericanas) + C01, P01, P02.
const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")

const MARCO := Color("ded3b8")
const VIDRIO := Color(.22, .29, .30, .6)
const BASE := Color(.53, .51, .46, .7)
const PIEDRA := Color(.48, .445, .39, .3)
const ACERO := Color(.23, .26, .25, .8)
const MADERA := Color(.42, .30, .21, .1)
const MADERA_CLARA := Color(.58, .44, .30, .1)
const MADERA_OSC := Color(.26, .21, .17, .1)
const HIERRO := Color("404745")
const LADRILLO := Color(.60, .35, .25, .2)
const ESTUCO_BLANCO := Color(.78, .75, .69, .9)
const ESTUCO_CREMA := Color(.74, .68, .57, .9)
const ESTUCO_ARENA := Color(.67, .60, .48, .9)
const SETO := Color(.30, .38, .22, .0)
const ASFALTO_PAD := Color(.28, .31, .33, .92)
const CONCRETO_PAD := Color(.56, .55, .51, .85)

var g: Geo
var material := ShaderMaterial.new()
var cache := {}

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")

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

## Cierros y vegetación de parcela diferenciados según semilla para evitar repetición.
func _cerco_frente(x_ini: float, x_fin: float, z_cerco: float, estilo: int, variante: int) -> void:
	var cx := (x_ini + x_fin) * .5
	var largo := absf(x_fin - x_ini)
	if largo < 1.0:
		return
	match estilo % 4:
		0: # Reja fierro negra
			var n := maxi(2, int(largo / .52))
			for i in n:
				var px := lerpf(x_ini, x_fin, float(i) / maxf(1, n - 1))
				caja(px, .46, z_cerco, .06, .92, .06, HIERRO)
			caja(cx, .76, z_cerco, largo, .05, .06, HIERRO)
			caja(cx, .24, z_cerco, largo, .05, .06, HIERRO)
		1: # Picket madera sureña
			var col := MADERA_CLARA if variante % 2 == 0 else MARCO
			var n := maxi(2, int(largo / .44))
			for i in n:
				var px := lerpf(x_ini, x_fin, float(i) / maxf(1, n - 1))
				caja(px, .44, z_cerco, .11, .88, .05, col)
			caja(cx, .58, z_cerco - .04, largo, .07, .05, MADERA)
		2: # Murete bajo de ladrillo/piedra
			caja(cx, .34, z_cerco, largo, .68, .22, LADRILLO if variante % 2 == 0 else PIEDRA)
			caja(cx, .70, z_cerco, largo + .06, .08, .28, BASE)
		3: # Seto vivo ornamental
			caja(cx, .42, z_cerco, largo, .84, .46, SETO.lightened((variante % 3) * .04))
			jardin(cx, z_cerco + .12, variante * 17 + int(cx * 3.0))

func _paleta_muro(tipo: String, variante: int) -> Color:
	var v := variante % 3
	match tipo:
		"R01": return [Color(.54, .58, .50, .1), Color(.60, .35, .25, .1), Color(.46, .37, .28, .1)][v]
		"R02": return [Color(.62, .36, .26, .2), Color(.68, .62, .53, .9), Color(.58, .38, .28, .2)][v]
		"R03": return [Color(.38, .44, .42, .1), Color(.34, .36, .30, .1), Color(.48, .43, .36, .1)][v]
		"R04": return [ESTUCO_CREMA, ESTUCO_BLANCO, ESTUCO_ARENA][v]
		"R05": return [Color(.76, .69, .54, .9), Color(.72, .62, .48, .9), Color(.78, .73, .63, .9)][v]
		"R06": return [Color(.70, .68, .61, .9), Color(.62, .68, .66, .9), Color(.72, .63, .54, .9)][v]
		"R07": return [Color(.66, .69, .62, .9), Color(.70, .62, .55, .9), Color(.62, .65, .70, .9)][v]
		"R08": return [ESTUCO_BLANCO, Color(.70, .68, .63, .9), Color(.75, .72, .65, .9)][v]
		"R09": return [ESTUCO_CREMA, Color(.68, .67, .64, .9), Color(.74, .69, .60, .9)][v]
		"R10": return [Color(.73, .68, .58, .9), Color(.64, .58, .49, .1), Color(.76, .72, .65, .9)][v]
		"R11": return [Color(.46, .52, .44, .1), Color(.52, .47, .38, .1), Color(.42, .46, .50, .1)][v]
		"R12": return [Color(.69, .65, .56, .9), Color(.57, .60, .53, .1), Color(.65, .59, .50, .9)][v]
		"C01": return Color("cfbd95")
		"P01": return Color(.74, .70, .61, .9)
		"P02": return Color(.62, .65, .62, .7)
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

	# Etapas 1..3: replanteo, sobrecimiento y estructura genérica de obra.
	if nivel == 1:
		caja(0, .025, 0, w, .05, d, Color("896942"))
		for i: int in [-1, 1]:
			for j: int in [-1, 1]:
				caja(i * w * .5, .36, j * z, .1, .72, .1, MARCO)
	elif nivel >= 2:
		caja(0, -.09, 0, w + .24, .48, d + .24, BASE.darkened(.32))
		caja(0, .23, 0, w + .16, .26, d + .16, PIEDRA if tipo in ["R01", "R02", "R03", "R04", "R09", "R11"] else BASE)
	if nivel == 3:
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
			"P01": _gen_p01(w, d, z, muro, cubierta, nivel)
			"P02": _gen_p02(w, d, z, muro, nivel)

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
	# Fachada principal (+Z) totalmente despejada: puerta + pequeño alero + ventanal.
	var px := -sl * 1.1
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
	var gx := sl * (w * .5 + 1.55)
	_carport_lateral(gx, .35, 3.0, 5.1, cubierta.darkened(.06), lado, 2.95, true)
	if nivel == 5:
		caja(px, .12, z + .52, 1.75, .24, .65, PIEDRA)
		caja(px, .06, z + 1.05, 1.65, .12, .55, BASE)
		# Antejardín y cerco variado solo en el lado despejado de la cabaña.
		jardin(wx, z + 1.6, v * 13 + 3)
		jardin(px - sl * 1.6, z + 1.5, v * 19 + 7)
		_cerco_frente(-w * .48, w * .48, z + 2.55, v, v)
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
	puerta(sl * .4, 1.44, z)
	caja(sl * .4, .22, z + 1.0, 3.2, .24, 2.0, MADERA)
	techo(sl * .4, 3.08, z + .9, 3.4, 2.1, 1.0, cubierta, true)
	for sx: int in [-1, 1]:
		caja(sl * .4 + sx * 1.35, 1.65, z + 1.7, .24, 2.7, .24, MARCO)
	ventana(sl * 3.1, 1.88, z, 1.8, 1.3)
	for sx: int in [-1, 1]:
		ventana_lat(sx * w * .5, 1.86, 0.0, 1.6, 1.25, sx)
	# Garaje/cobertizo lateral fuera de la fachada principal.
	_carport_lateral(sl * (w * .5 + 1.55), .35, 3.1, 5.4, cubierta.darkened(.05), lado, 3.05, true)
	if nivel == 5:
		caja(sl * .4, .09, z + 2.25, 1.8, .18, .55, BASE)
		jardin(bx, z + 1.8, v * 23 + 5)
		_cerco_frente(-w * .48, w * .48, z + 2.8, v + 1, v)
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
	puerta(x - sl * .8, 1.44, z, MADERA_CLARA)
	ventana(x + sl * 1.9, 1.96, z, 2.4, 1.65)
	ventana_lat(x - sl * ancho * .5, 1.96, 0.0, 2.2, 1.55, -lado)
	caja(x, 1.96, -z - .08, 3.2, 1.55, .14, MARCO)
	caja(x, 1.96, -z - .14, 3.0, 1.38, .08, VIDRIO)
	if nivel == 5:
		caja(gx, .035, z + 2.55, 3.5, .07, 4.9, CONCRETO_PAD)
		jardin(x - sl * 2.6, z + 2.4, v * 31 + 2)
		_cerco_frente(minf(x - ancho * .48, x + ancho * .48), maxf(x - ancho * .48, x + ancho * .48), z + 3.2, v + 2, v)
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
	puerta(x - sl * 1.2, 1.44, z)
	ventana(x + sl * 2.2, 1.92, z, 2.9, 1.72)
	for i in 3:
		ventana(x - sl * .4 + (i - 1) * 2.8, 4.78, z - 1.45, 2.0, 1.6)
	for sx: int in [-1, 1]:
		ventana_lat(x + sx * ancho * .5, 1.90, 0.0, 2.0, 1.45, sx)
	if nivel == 5:
		caja(gx, .035, z + 2.65, 3.6, .07, 5.1, CONCRETO_PAD)
		for i in 14:
			caja(x - 4.2 + i * .6, 3.78, z + .05, .07, .88, .07, HIERRO)
		caja(x, 4.24, z + .05, 8.6, .08, .08, HIERRO)
		jardin(x - sl * 3.0, z + 2.1, v * 17)
		_cerco_frente(-w * .48, w * .48 - sl * ala * .9, z + 3.0, v + 3, v)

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
	puerta(0, 1.44, z - 1.1, MADERA)
	ventana(-3.2, 1.86, z - 1.1, 1.8, 1.32)
	ventana(3.2, 1.86, z - 1.1, 1.8, 1.32)
	for sx: int in [-1, 1]:
		ventana_lat(sx * w * .5, 1.86, -.5, 1.8, 1.25, sx)
	# Estacionamiento lateral techado tipo ramada.
	_carport_lateral(sl * (w * .5 + 1.55), .35, 3.1, 5.2, cubierta.darkened(.08), lado, 2.85, false)
	if nivel == 5:
		jardin(-3.4, z + 2.6, v * 29)
		jardin(3.4, z + 2.6, v * 37)
		_cerco_frente(-w * .5, w * .5, z + 3.1, 1, v)

## 6. VIVIENDA SOCIAL DE UN PISO (R06) — Compacta, funcional, dos aguas bajas y entrada lateral.
func _gen_r06(w: float, d: float, z: float, muro: Color, cubierta: Color, lado: int, v: int, nivel: int) -> void:
	var sl := float(lado)
	caja(0, 1.68, 0, w, 2.68, d, muro)
	techo(0, 3.04, 0, w, d, 1.35, cubierta, false)
	puerta(-sl * 1.1, 1.34, z, MADERA_OSC)
	ventana(sl * 1.45, 1.72, z, 1.55, 1.15)
	ventana_lat(-sl * w * .5, 1.72, 0.0, 1.35, 1.08, -lado)
	caja(0, 1.72, -z - .08, 1.45, 1.08, .14, MARCO)
	caja(0, 1.72, -z - .14, 1.28, .92, .08, VIDRIO)
	# Acceso vehicular lateral compacto.
	_carport_lateral(sl * (w * .5 + 1.55), .3, 2.85, 4.9, cubierta, lado, 2.68, false)
	if nivel == 5:
		caja(-sl * 1.1, .08, z + .45, 1.35, .16, .55, BASE)
		jardin(sl * 1.45, z + 1.4, v * 11)
		_cerco_frente(-w * .48, w * .48, z + 2.3, v % 2, v)

## 7. VIVIENDA SOCIAL PAREADA DE DOS PISOS (R07) — Simétrica con muro cortafuego central.
func _gen_r07(w: float, d: float, z: float, muro: Color, cubierta: Color, v: int, nivel: int) -> void:
	caja(0, 2.95, 0, w, 5.2, d, muro)
	# Muro cortafuego central característico de la vivienda pareada chilena.
	caja(0, 3.55, 0, .28, 6.2, d + .28, BASE.lightened(.08))
	techo(-w * .25, 5.56, 0, w * .49, d, 1.28, cubierta, false)
	techo(w * .25, 5.56, 0, w * .49, d, 1.28, cubierta.darkened(.06), false)
	for sx: int in [-1, 1]:
		var cx := sx * w * .26
		puerta(cx - sx * .65, 1.38, z, MADERA if sx < 0 else MADERA_OSC)
		ventana(cx + sx * .95, 1.76, z, 1.35, 1.18)
		ventana(cx, 4.22, z, 1.85, 1.25)
		ventana_lat(sx * w * .5, 1.76, 0.0, 1.3, 1.1, sx)
		ventana_lat(sx * w * .5, 4.22, 0.0, 1.3, 1.1, sx)
	if nivel == 5:
		caja(w * .5 - 1.45, .035, z + 2.6, 2.8, .07, 4.9, CONCRETO_PAD)
		for sx: int in [-1, 1]:
			jardin(sx * 2.2, z + 1.5, v * 17 + sx * 5)
		_cerco_frente(-w * .48, w * .48, z + 2.5, v, v)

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
	puerta(x - sl * 1.1, 1.44, z, MADERA_OSC)
	ventana(x + sl * 1.7, 1.92, z, 2.6, 1.75)
	ventana(x, 4.76, z - .8, ancho * .62, 1.55)
	if nivel == 5:
		caja(gx, .035, z + 2.5, 3.2, .07, 4.8, CONCRETO_PAD)
		jardin(x - sl * 2.0, z + 1.8, v * 41)
		_cerco_frente(minf(x - ancho * .48, x + ancho * .48), maxf(x - ancho * .48, x + ancho * .48), z + 2.8, 0, v)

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
	puerta(x - sl * 1.4, 1.44, z)
	caja(x - sl * 1.4, 2.84, z + .85, 3.4, .18, 1.7, cubierta)
	ventana(x + sl * 2.0, 1.94, z, 2.5, 1.55)
	for i in 3:
		ventana(x + (i - 1) * 2.7, 4.78, z - 1.1, 1.9, 1.45)
	if nivel == 5:
		caja(gx, .035, z + 2.6, 3.6, .07, 5.0, CONCRETO_PAD)
		jardin(x - sl * 2.4, z + 2.2, v * 53)
		_cerco_frente(minf(x - ancho * .48, x + ancho * .48), maxf(x - ancho * .48, x + ancho * .48), z + 3.0, 2, v)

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
	puerta(-sl * 1.2, 1.44, .8 + (d - 2.6) * .5)
	ventana(sl * 3.0, 1.92, .8 + (d - 2.6) * .5, 2.8, 1.55)
	ventana(-sl * 4.8, 1.92, .8 + (d - 2.6) * .5, 2.2, 1.45)
	_carport_lateral(sl * (w * .5 + 1.55), .35, 3.2, 5.4, cubierta.darkened(.04), lado, 2.95, true)
	if nivel == 5:
		jardin(-sl * 3.2, z + 1.6, v * 19)
		jardin(sl * 3.2, z + 1.6, v * 47)
		_cerco_frente(-w * .5, w * .5, z + 2.8, 1, v)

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
	puerta(x, 1.44, z, MADERA_OSC)
	for sx: int in [-1, 1]:
		ventana(x + sx * 2.5, 1.90, z, 1.65, 1.35)
		ventana(x + sx * 2.0, 4.66, z - .9, 1.65, 1.28)
	if nivel == 5:
		caja(gx, .035, z + 2.55, 3.3, .07, 4.9, CONCRETO_PAD)
		jardin(x - sl * 2.6, z + 2.5, v * 31)
		_cerco_frente(minf(x - ancho * .48, x + ancho * .48), maxf(x - ancho * .48, x + ancho * .48), z + 3.0, 1, v)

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
	puerta(x - sl * 2.6, 1.36, z, MADERA)
	ventana(x + sl * 1.4, 1.76, z, 4.0, 1.45)
	caja(x - sl * 1.2, 4.05, -1.6, .88, 1.6, .82, LADRILLO)
	for sx: int in [-1, 1]:
		ventana_lat(x + sx * ancho * .5, 1.76, 0.0, 2.0, 1.22, sx)
	if nivel == 5:
		caja(gx, .035, z + 2.6, 4.2, .07, 5.0, CONCRETO_PAD)
		jardin(x + sl * 1.4, z + 1.5, v * 43)
		_cerco_frente(minf(x - ancho * .48, x + ancho * .48), maxf(x - ancho * .48, x + ancho * .48), z + 2.6, 3, v)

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

func instancia(o: Dictionary) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.position = Vector3(o.p.x, o.cota, o.p.y)
	nodo.rotation.y = -o.giro
	var var_o: int = int(o.get("variante", int(o.id) % 6))
	nodo.mesh = modelo(o.tipo, o.etapa, var_o)
	nodo.material_override = material
	if o.etapa >= 4 and o.tipo in ["C01", "P01", "P02"]:
		var cartel := Label3D.new()
		cartel.text = {"C01": "J U N C O", "P01": "MUNICIPIO", "P02": "COMISARÍA"}[o.tipo]
		cartel.double_sided = false
		cartel.font_size = 56
		cartel.pixel_size = .012
		cartel.position = Vector3(0, 3.42, o.tam.y * .5 + float({"C01": 1.56, "P01": 2.545, "P02": 1.87}[o.tipo]))
		nodo.add_child(cartel)
	return nodo
