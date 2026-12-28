extends RefCounted
## Componentes geométricos reutilizables para vehículos (estilo mate pixel-art 3D).
## Morro en -Z, apoyo de ruedas en Y=0. Una sola superficie con color por vértice.
## Bandas alfa para chapa.gdshader:
##   <0.15 freno | <0.35 faro | <0.66 vidrio | 0.70..0.89 pintura variable | >=0.90 fija

const Geo = preload("res://rendering/geometria.gd")

const CAUCHO := Color("191a1e")
const ARCO := Color("23252a")
const JUNTA := Color("2b2d32")
const MOLDURA := Color("2e3136")
const CROMO := Color("a2a49c")
const ALUMINIO := Color("b8bab4")
const DORADO := Color("b89644")
const MADERA := Color("8b6a43")
const LONA := Color("6d7c84")
const CAJA_MADERA := Color("a58454")
const CREMA := Color("ece9df")
const AMARILLO_TAXI := Color("e4b438")
const AMBAR := Color("e8a136")
const ROJO_BALIZA := Color("c9302c")
const AZUL_BALIZA := Color("2e62b8")
const NARANJA_REF := Color("d9762e")
const VIDRIO := Color(.115,.165,.212,.52)
const VIDRIO_OSC := Color(.07,.095,.12,.52)
const FRENO := Color(.58,.083,.04,.08)
const REVERSA := Color(.63,.61,.55,.40)
const FARO := Color(.82,.79,.64,.29)

static func pintar(c: Color, alfa := .84) -> Color:
	return Color(c.r,c.g,c.b,alfa)

static func perfil(w: float,y: float,a: float,b: float,r: float) -> PackedVector3Array:
	r = minf(r,minf(w*.85,(b-a)*.45))
	return PackedVector3Array([
		Vector3(-w+r,y,a),Vector3(w-r,y,a),Vector3(w,y,a+r),
		Vector3(w,y,b-r),Vector3(w-r,y,b),Vector3(-w+r,y,b),
		Vector3(-w,y,b-r),Vector3(-w,y,a+r)
	])

static func chapa(g: Geo,base: PackedVector3Array,tapa: PackedVector3Array,color: Color,cristal := false,vidrio := VIDRIO) -> void:
	for i in 8:
		var j := (i+1)%8
		var tono := vidrio if cristal and i%2==0 else color
		g.cara(base[i],base[j],tapa[j],tapa[i],tono)
	g.cara(tapa[0],tapa[1],tapa[4],tapa[5],color,Vector3.UP)
	g.cara(tapa[1],tapa[2],tapa[3],tapa[4],color,Vector3.UP)
	g.cara(tapa[5],tapa[6],tapa[7],tapa[0],color,Vector3.UP)

static func pieza(g: Geo,p: Vector3,tam: Vector3,color: Color) -> void:
	var x := Vector3.RIGHT*tam.x*.5
	var z := Vector3.BACK*tam.z*.5
	var y := Vector3.UP*tam.y*.5
	g.cara(p-x+y-z,p+x+y-z,p+x+y+z,p-x+y+z,color,Vector3.UP)
	g.cara(p-x-y+z,p+x-y+z,p+x-y-z,p-x-y-z,color,Vector3.DOWN)
	for lado: int in [-1,1]:
		var a: Vector3 = p+x*lado
		var b: Vector3 = p+z*lado
		g.cara(a-y-z,a+y-z,a+y+z,a-y+z,color,Vector3.RIGHT*lado)
		g.cara(b-x-y,b-x+y,b+x+y,b+x-y,color,Vector3.BACK*lado)

static func caja_inclinada(g: Geo,z0: float,z1: float,y0: float,y1: float,w0: float,w1: float,h_grosor: float,color: Color) -> void:
	var a0 := perfil(w0,y0,z0,z0+.02,.04)
	var a1 := perfil(w1,y1,z1-.02,z1,.04)
	var t := PackedVector3Array([
		Vector3(-w0,y0,z0),Vector3(w0,y0,z0),Vector3(w1,y1,z1),Vector3(-w1,y1,z1)
	])
	var b := PackedVector3Array([
		Vector3(-w0,y0+h_grosor,z0),Vector3(w0,y0+h_grosor,z0),Vector3(w1,y1+h_grosor,z1),Vector3(-w1,y1+h_grosor,z1)
	])
	g.cara(b[0],b[1],b[2],b[3],color)
	g.cara(t[3],t[2],t[1],t[0],color)
	for i in 4:
		var j := (i+1)%4
		g.cara(t[i],t[j],b[j],b[i],color)
	var _unused := a0.size()+a1.size()

## Rueda con 4 diseños de llanta: acero, aleacion, deportiva, industrial.
static func rueda(g: Geo,p: Vector3,radio: float,signo: int,llanta := "acero",doble := false,delantera := false) -> void:
	var primero := g.puntos.size()
	var eje := Vector3.RIGHT*signo
	var ancho := .24 if llanta=="industrial" else (.23 if llanta=="deportiva" else .19)
	var lados := 10 if llanta=="industrial" else 12
	g.vara(p-eje*ancho,p+eje*(ancho*.54),radio,radio,CAUCHO,lados)
	g.vara(p+eje*(ancho*.54),p+eje*(ancho*.58),radio,0,CAUCHO,lados)
	var col_aro := ALUMINIO
	var f_aro := .56
	match llanta:
		"acero":
			col_aro = CROMO.darkened(.12)
			f_aro = .52
		"aleacion":
			col_aro = ALUMINIO
			f_aro = .62
		"deportiva":
			col_aro = Color("c5c2b6")
			f_aro = .66
		"industrial":
			col_aro = Color("999b95")
			f_aro = .50
	g.vara(p+eje*(ancho*.59),p+eje*(ancho*.68),radio*f_aro,0,col_aro,10)
	if llanta in ["aleacion","deportiva"]:
		var rayos := 5 if llanta=="deportiva" else 4
		for k in rayos:
			var ang := k*TAU/rayos
			var dir := Vector3(0,sin(ang),cos(ang))*radio*f_aro*.72
			pieza(g,p+eje*(ancho*.69)+dir*.5,Vector3(.03,maxf(.04,absf(dir.y)+.03),maxf(.04,absf(dir.z)+.03)),JUNTA)
	g.vara(p+eje*(ancho*.70),p+eje*(ancho*.73),radio*.21,0,JUNTA,8)
	if doble:
		var p2 := p-eje*(ancho*1.12)
		g.vara(p2-eje*(ancho*.85),p2+eje*(ancho*.45),radio,radio,CAUCHO,lados)

	for i in range(primero,g.puntos.size()):
		g.uv[i] = Vector2((6. if delantera else 4.)+p.y,p.z)

## Paso de rueda / guardabarros oscuro alrededor de cada llanta.
static func arco_rueda(g: Geo,p: Vector3,radio: float,signo: int,resaltado := false) -> void:
	var gx := .10 if resaltado else .055
	var alto := radio*.55
	var l := radio*2.25
	pieza(g,Vector3(p.x+signo*(.01 if resaltado else -.02),p.y+radio*.55,p.z),Vector3(gx,alto*.38,l),ARCO)
	for sz: int in [-1,1]:
		pieza(g,Vector3(p.x+signo*(.01 if resaltado else -.02),p.y+radio*.18,p.z+sz*radio*1.04),Vector3(gx,radio*.72,.14),ARCO)

## Parrilla delantera diferenciada según familia.
static func parrilla(g: Geo,estilo: String,w: float,h: float,z_frente: float,color_base: Color) -> void:
	var yf := h*.69
	var z := z_frente-.026
	match estilo:
		"panal":
			pieza(g,Vector3(0,yf,z),Vector3(w*.96,.24,.08),JUNTA)
			for row in [-.06,.0,.06]:
				pieza(g,Vector3(0,yf+row,z-.045),Vector3(w*.84,.025,.018),MOLDURA.lightened(.12))
		"vertical":
			# Estilo todoterreno clásico de ranuras verticales.
			pieza(g,Vector3(0,yf+.02,z),Vector3(w*.94,.30,.09),color_base)
			for i in range(-3,4):
				pieza(g,Vector3(i*(w*.115),yf+.02,z-.048),Vector3(.06,.22,.02),CAUCHO)
		"deportiva":
			pieza(g,Vector3(0,.44,z-.01),Vector3(w*1.12,.22,.09),CAUCHO)
			pieza(g,Vector3(0,.44,z-.056),Vector3(w*.92,.04,.02),ALUMINIO)
			pieza(g,Vector3(0,yf+.01,z),Vector3(w*.74,.14,.08),JUNTA)
			pieza(g,Vector3(0,yf+.01,z-.044),Vector3(w*.58,.032,.02),CROMO)
		"doble":
			# Parrilla gemela dividida.
			for s: int in [-1,1]:
				pieza(g,Vector3(s*w*.23,yf,z),Vector3(w*.34,.21,.085),CAUCHO)
				pieza(g,Vector3(s*w*.23,yf,z-.045),Vector3(w*.36,.23,.016),CROMO)
				pieza(g,Vector3(s*w*.23,yf,z-.050),Vector3(w*.28,.17,.014),JUNTA)
		"clasica":
			pieza(g,Vector3(0,yf,z),Vector3(w*.86,.18,.08),JUNTA)
			pieza(g,Vector3(0,yf,z-.044),Vector3(w*.88,.045,.02),CROMO)
			pieza(g,Vector3(0,yf+.06,z-.044),Vector3(w*.84,.022,.015),CROMO)
		"industrial":
			pieza(g,Vector3(0,h*.60,z),Vector3(w*1.28,.40,.08),JUNTA)
			for ry: float in [-.12,-.02,.08]:
				pieza(g,Vector3(0,h*.60+ry,z-.045),Vector3(w*1.12,.038,.02),ALUMINIO)
		"bus":
			pieza(g,Vector3(0,h*.52,z),Vector3(w*1.08,.28,.08),JUNTA)
			for ry: float in [-.06,.06]:
				pieza(g,Vector3(0,h*.52+ry,z-.044),Vector3(w*.92,.028,.018),CROMO)
		_:
			pieza(g,Vector3(0,yf,z),Vector3(w*.82,.20,.085),JUNTA)
			pieza(g,Vector3(0,yf+.025,z-.045),Vector3(w*.64,.044,.018),CROMO)

## Ópticas delanteras y traseras con intermitentes ámbar discretos.
static func opticas(g: Geo,estilo: String,w: float,h: float,l: float,yf_mod := 0.0) -> void:
	var yf := h*.76+yf_mod
	var yt := h*.68+yf_mod
	for lado: int in [-1,1]:
		match estilo:
			"redonda":
				var c := Vector3(lado*w*.66,yf,-l-.02)
				g.vara(c+Vector3(0,0,.04),c-Vector3(0,0,.05),.14,.14,FARO,10)
				g.vara(c+Vector3(0,0,.035),c-Vector3(0,0,.04),.165,.165,CROMO,10)
				pieza(g,Vector3(lado*w*.84,yf-.09,-l-.01),Vector3(.12,.09,.08),AMBAR)
				pieza(g,Vector3(lado*w*.70,yt,l+.024),Vector3(.30,.18,.12),FRENO)
			"fina":
				pieza(g,Vector3(lado*w*.66,yf,-l-.018),Vector3(.42,.11,.095),FARO)
				pieza(g,Vector3(lado*w*.89,yf,-l-.006),Vector3(.11,.095,.09),AMBAR)
				pieza(g,Vector3(lado*w*.68,yt,l+.024),Vector3(.42,.14,.13),FRENO)
				pieza(g,Vector3(lado*w*.88,yt+.08,l+.02),Vector3(.12,.06,.11),AMBAR)
			"doble":
				for dx: float in [-.11,.10]:
					var c2 := Vector3(lado*(w*.64+dx),yf,-l-.02)
					g.vara(c2+Vector3(0,0,.04),c2-Vector3(0,0,.05),.095,.095,FARO,8)
				pieza(g,Vector3(lado*w*.68,yt,l+.024),Vector3(.38,.20,.12),FRENO)
				pieza(g,Vector3(lado*w*.86,yt+.02,l+.02),Vector3(.12,.14,.11),AMBAR)
			"apilada":
				pieza(g,Vector3(lado*w*.68,yf+.03,-l-.018),Vector3(.30,.24,.095),FARO)
				pieza(g,Vector3(lado*w*.85,yf-.02,-l-.01),Vector3(.10,.12,.09),AMBAR)
				pieza(g,Vector3(lado*w*.80,yt+.28,l+.02),Vector3(.20,.46,.11),FRENO)
				pieza(g,Vector3(lado*w*.80,yt+.56,l+.02),Vector3(.18,.10,.10),AMBAR)
			_:
				pieza(g,Vector3(lado*w*.66,yf,-l-.018),Vector3(.38,.18,.095),FARO)
				pieza(g,Vector3(lado*w*.86,yf,-l-.008),Vector3(.09,.15,.085),AMBAR)
				pieza(g,Vector3(lado*w*.70,yt,l+.024),Vector3(.36,.24,.13),FRENO)
				pieza(g,Vector3(lado*w*.87,yt+.05,l+.02),Vector3(.10,.12,.11),AMBAR)

		pieza(g,Vector3(lado*w*.38,yt,l+.023),Vector3(.095,.055,.08),REVERSA)

## Parachoques según estilo de vehículo.
static func parachoques(g: Geo,estilo: String,w: float,l: float,h_del := .41,h_tra := .40) -> void:
	match estilo:
		"deportivo":
			pieza(g,Vector3(0,.34,-l-.055),Vector3(w*1.88,.14,.17),JUNTA)
			pieza(g,Vector3(0,.25,-l-.08),Vector3(w*1.92,.05,.12),CAUCHO)
			pieza(g,Vector3(0,h_tra,l+.03),Vector3(w*1.88,.17,.15),JUNTA)
			# Difusor y doble escape cromado.
			for sx: int in [-1,1]:
				g.vara(Vector3(sx*w*.52,.29,l+.03),Vector3(sx*w*.52,.29,l+.12),.055,.055,CROMO,8)
		"reforzado":
			pieza(g,Vector3(0,h_del+.03,-l-.06),Vector3(w*1.92,.22,.19),CAUCHO)
			pieza(g,Vector3(0,.28,-l-.06),Vector3(w*1.12,.12,.16),ALUMINIO)
			pieza(g,Vector3(0,h_tra+.03,l+.04),Vector3(w*1.90,.21,.18),CAUCHO)
		"cromo":
			pieza(g,Vector3(0,h_del,-l-.055),Vector3(w*1.86,.12,.14),CROMO)
			pieza(g,Vector3(0,h_tra,l+.035),Vector3(w*1.86,.12,.14),CROMO)
			for s: int in [-1,1]:
				pieza(g,Vector3(s*w*.45,h_del,-l-.11),Vector3(.08,.18,.07),CAUCHO)
				pieza(g,Vector3(s*w*.45,h_tra,l+.09),Vector3(.08,.18,.07),CAUCHO)
		"industrial":
			pieza(g,Vector3(0,.42,-l-.045),Vector3(w*1.88,.22,.16),JUNTA)
			pieza(g,Vector3(0,.40,l+.03),Vector3(w*1.88,.20,.15),JUNTA)
			pieza(g,Vector3(0,.786,l-.08),Vector3(w*1.80,.30,.12),CAUCHO)
		"bicolor":
			pieza(g,Vector3(0,h_del,-l-.045),Vector3(w*1.84,.16,.15),MOLDURA)
			pieza(g,Vector3(0,h_tra,l+.025),Vector3(w*1.84,.17,.14),MOLDURA)
		_:
			pieza(g,Vector3(0,h_del,-l-.042),Vector3(w*1.82,.15,.145),JUNTA)
			pieza(g,Vector3(0,h_tra,l+.022),Vector3(w*1.83,.165,.13),JUNTA)
	# Matrículas simplificadas.
	pieza(g,Vector3(0,.34,-l-.118),Vector3(.44,.11,.03),CROMO)
	pieza(g,Vector3(0,.515,l+.066),Vector3(.50,.135,.03),CROMO)

## Alerones diferenciados para deportivos y compactos.
static func aleron(g: Geo,estilo: String,w: float,h: float,z_cola: float) -> void:
	match estilo:
		"lip":
			pieza(g,Vector3(0,h+.075,z_cola),Vector3(w*1.66,.075,.22),JUNTA)
		"alto":
			for sx: int in [-1,1]:
				pieza(g,Vector3(sx*w*.58,h+.19,z_cola),Vector3(.08,.30,.18),JUNTA)
				pieza(g,Vector3(sx*w*.82,h+.33,z_cola),Vector3(.05,.18,.32),JUNTA)
			pieza(g,Vector3(0,h+.35,z_cola+.02),Vector3(w*1.68,.06,.30),JUNTA)
		"aro":
			# Arco aerodinámico clásico tipo deportivo japonés.
			for sx: int in [-1,1]:
				g.vara(Vector3(sx*w*.76,h+.04,z_cola),Vector3(sx*w*.62,h+.44,z_cola+.04),.065,.055,JUNTA,8)
			pieza(g,Vector3(0,h+.45,z_cola+.05),Vector3(w*1.36,.07,.28),JUNTA)
		"rally":
			for sx: int in [-1,1]:
				pieza(g,Vector3(sx*w*.74,h+.24,z_cola),Vector3(.07,.40,.28),JUNTA)
			pieza(g,Vector3(0,h+.41,z_cola+.02),Vector3(w*1.58,.065,.30),JUNTA)
			pieza(g,Vector3(0,h+.23,z_cola+.04),Vector3(w*1.46,.04,.22),JUNTA)

## Baliza de emergencia o servicio (dos tonos o ámbar).
static func baliza(g: Geo,y: float,z: float,w: float,tipo: String) -> void:
	pieza(g,Vector3(0,y+.05,z),Vector3(w*1.12,.06,.24),JUNTA)
	if tipo=="baliza_rb":
		pieza(g,Vector3(-w*.34,y+.11,z),Vector3(w*.44,.11,.22),ROJO_BALIZA)
		pieza(g,Vector3(w*.34,y+.11,z),Vector3(w*.44,.11,.22),AZUL_BALIZA)
		pieza(g,Vector3(0,y+.11,z),Vector3(w*.22,.11,.22),CREMA)
	else:
		pieza(g,Vector3(0,y+.11,z),Vector3(w*.96,.11,.22),AMBAR)

## Rueda de repuesto montada en portón trasero (SUV / 4x4).
static func rueda_repuesto(g: Geo,y: float,z: float,radio: float) -> void:
	var c := Vector3(0,y,z)
	g.vara(c-Vector3(0,0,.12),c+Vector3(0,0,.12),radio*.88,radio*.88,CAUCHO,10)
	g.vara(c+Vector3(0,0,.12),c+Vector3(0,0,.15),radio*.52,0,JUNTA,8)

## Detalles de carrocería lateral: moldura, manillas, espejos y limpiaparabrisas.
static func detalles_laterales(g: Geo,w: float,h: float,frente: float,techo: float,atras: float,color_bajo: Color,l: float,con_pilares := true,con_antena := false) -> void:
	var z_mid := (frente+atras)*.5
	var largo_mold := maxf(1.2,l*1.45)
	for lado: int in [-1,1]:
		# Moldura lateral protectora.
		pieza(g,Vector3(lado*(w+.006),h*.54,z_mid*.25),Vector3(.03,.065,largo_mold),MOLDURA)
		# Manillas de puerta.
		pieza(g,Vector3(lado*w,h*.85,frente+.93),Vector3(.048,.055,.20),CROMO)
		if atras-frente>2.4:
			pieza(g,Vector3(lado*w,h*.85,atras-.72),Vector3(.048,.055,.20),CROMO)
		# Espejo retrovisor.
		pieza(g,Vector3(lado*(w+.09),h+.09,frente+.42),Vector3(.21,.12,.19),JUNTA)
		# Pilar B y marcos sutiles.
		if con_pilares:
			var p := Vector3(lado*w*.952,h,z_mid+.12)
			g.vara(p,p+Vector3(-lado*w*.104,techo-h-.06,.09),.068,.062,JUNTA)
		# Nervadura de capó.
		if frente>-l+.35:
			pieza(g,Vector3(lado*w*.67,h+.014,(frente-l)*.5),Vector3(.037,.02,maxf(.2,l+frente-.25)),color_bajo)
	# Limpiaparabrisas simplificados.
	for sx: float in [-.28,.18]:
		pieza(g,Vector3(sx*w,h+.025,frente+.05),Vector3(w*.58,.025,.04),CAUCHO)
	if con_antena:
		g.vara(Vector3(0,techo,atras-.42),Vector3(0,techo+.28,atras-.22),.018,.012,JUNTA,5)

## Barras portaequipaje de techo.
static func barras_techo(g: Geo,w: float,techo: float,z_centro: float,largo: float) -> void:
	for lado: int in [-1,1]:
		pieza(g,Vector3(lado*w*.70,techo+.05,z_centro),Vector3(.065,.085,largo),JUNTA)
	for dz: float in [-largo*.36,largo*.36]:
		pieza(g,Vector3(0,techo+.075,z_centro+dz),Vector3(w*1.38,.03,.06),MOLDURA)
