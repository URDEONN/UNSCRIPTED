extends RefCounted
## Generador modular de superestructuras y cargas para camiones, buses y servicios.
## Todas las formas son mate, optimizadas y legibles desde cámara aérea de 50°.

const C = preload("res://rendering/vehiculos/componentes.gd")
const Geo = preload("res://rendering/geometria.gd")

static func construir(g: Geo,def: Dictionary,v: Dictionary,l: float,a: float,w: float,h: float,techo: float,color_alto: Color,color_bajo: Color) -> void:
	var forma: String = def.forma
	var var_c: int = v.variante_carga
	match forma:
		"camion_caja":
			_caja_cerrada(g,a,l,w,3.34,Color("c6c7c8"),false)
		"refrigerado":
			_caja_cerrada(g,a,l,w,3.18,Color("e9ebe6"),true)
		"camion_plat":
			_plataforma(g,a,l,w,var_c)
		"contenedor":
			var colores_cont := [Color("2f5a78"),Color("8c382f"),Color("3d6148"),Color("b87b35")]
			_contenedor(g,a,l,w,3.55,colores_cont[var_c%colores_cont.size()])
		"cisterna":
			_cisterna(g,a,l,w,3.15,var_c)
		"tolva":
			_tolva(g,a,l,w,2.85,color_alto,var_c)
		"hormigonera":
			_hormigonera(g,a,l,w,3.35,color_alto)
		"forestal":
			_forestal(g,a,l,w,var_c)
		"basura":
			_basura(g,a,l,w,3.05,color_alto)
		"grua":
			_grua(g,a,l,w,color_alto)
		"portavehiculos":
			_portavehiculos(g,a,l,w,color_bajo)
		"bomberos":
			_bomberos(g,a,l,w,3.05,color_alto)
		"electrico":
			_electrico(g,a,l,w,color_alto)
		"barredora":
			_barredora(g,a,l,w,color_alto)
		"seguridad":
			_seguridad_box(g,a,l,w,h,techo,color_alto)
		_:
			_caja_cerrada(g,a,l,w,techo,color_alto,false)

static func _chasis(g: Geo,a: float,l: float,w: float) -> void:
	C.pieza(g,Vector3(0,.68,(a+l)*.5),Vector3(w*1.48,.42,l-a+.1),C.JUNTA)
	# Depósito lateral de combustible.
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*w*.76,.62,a+.85),Vector3(.38,.36,1.10),C.ALUMINIO)

static func _caja_cerrada(g: Geo,a: float,l: float,w: float,superior: float,pintura: Color,frigo: bool) -> void:
	_chasis(g,a,l,w)
	C.chapa(g,C.perfil(w,1.05,a,l,.09),C.perfil(w,superior-.08,a,l,.10),pintura.darkened(.12))
	C.chapa(g,C.perfil(w,superior-.08,a,l,.10),C.perfil(w-.08,superior,a+.08,l-.08,.10),pintura)
	# Puerta trasera y costillas de techo.
	C.pieza(g,Vector3(0,superior*.5+.52,l+.025),Vector3(.05,superior-1.08,.035),C.CROMO)
	for i in [-2,-1,1,2]:
		C.pieza(g,Vector3(i*.34,superior+.014,(a+l)*.5),Vector3(.044,.022,l-a-.44),pintura.lightened(.12))
	if frigo:
		# Equipo de frío frontal sobre la cabina.
		C.pieza(g,Vector3(0,superior-.42,a-.18),Vector3(w*.82,.64,.36),Color("d2d5d0"))
		C.pieza(g,Vector3(0,superior-.42,a-.36),Vector3(w*.58,.42,.04),C.JUNTA)

static func _plataforma(g: Geo,a: float,l: float,w: float,var_c: int) -> void:
	_chasis(g,a,l,w)
	C.pieza(g,Vector3(0,1.04,(a+l)*.5),Vector3(w*2.02,.18,l-a),C.MADERA)
	# Cabecera protectora.
	C.pieza(g,Vector3(0,1.88,a+.07),Vector3(w*1.98,1.52,.10),C.JUNTA)
	for i in [-2,-1,0,1,2]:
		C.pieza(g,Vector3(i*.42,1.88,a+.12),Vector3(.05,1.46,.04),C.CROMO)
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w-.04),1.42,(a+l)*.5),Vector3(.08,.62,l-a),C.MADERA.darkened(.16))
		var n_est := 4
		for i in n_est:
			var zs := lerpf(a+.55,l-.55,float(i)/maxf(1,n_est-1))
			C.pieza(g,Vector3(lado*(w-.03),1.42,zs),Vector3(.10,.68,.10),C.JUNTA)
	C.pieza(g,Vector3(0,1.42,l-.05),Vector3(w*1.98,.62,.10),C.MADERA.darkened(.16))
	if var_c%2==0:
		C.pieza(g,Vector3(-.38,1.48,(a+l)*.46),Vector3(.96,.72,(l-a)*.56),C.LONA)
		C.pieza(g,Vector3(.42,1.38,(a+l)*.52),Vector3(.78,.54,(l-a)*.74),C.CAJA_MADERA)
	else:
		C.pieza(g,Vector3(0,1.52,(a+l)*.50),Vector3(w*1.65,.78,(l-a)*.78),C.LONA.darkened(.08))
	for frac: float in [.25,.52,.78]:
		C.pieza(g,Vector3(0,1.56,lerpf(a,l,frac)),Vector3(w*1.96,.05,.09),C.CAUCHO)

static func _contenedor(g: Geo,a: float,l: float,w: float,superior: float,col: Color) -> void:
	_chasis(g,a,l,w)
	var b := C.perfil(w,1.02,a,l,.05)
	var t := C.perfil(w,superior,a,l,.05)
	C.chapa(g,b,t,col)
	# Costillas verticales corrugadas características.
	var pasos := 7
	for i in pasos:
		var z := lerpf(a+.55,l-.55,float(i)/maxf(1,pasos-1))
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w+.018),(1.02+superior)*.5,z),Vector3(.04,superior-1.22,.16),col.darkened(.16))
	# Barras de puerta trasera.
	for sx: float in [-.32,.32]:
		C.pieza(g,Vector3(sx,(1.02+superior)*.5,l+.03),Vector3(.05,superior-1.20,.04),C.CROMO)

static func _cisterna(g: Geo,a: float,l: float,w: float,superior: float,var_c: int) -> void:
	_chasis(g,a,l,w)
	var col: Color = [Color("d8dad6"),Color("c8ccd0"),Color("d4c49c"),Color("7f8d96")][var_c%4]
	var r := w*.86
	var cy := 1.05+r*.92
	# Tanque cilíndrico horizontal con tapas.
	g.vara(Vector3(0,cy,a+.25),Vector3(0,cy,l-.25),r,r,col,12)
	g.vara(Vector3(0,cy,a+.25),Vector3(0,cy,a+.08),r,r*.66,col.darkened(.10),12)
	g.vara(Vector3(0,cy,l-.25),Vector3(0,cy,l-.08),r,r*.66,col.darkened(.10),12)
	# Franja de refuerzo / banda reflectante.
	for zf: float in [.25,.75]:
		var zr := lerpf(a+.35,l-.35,zf)
		g.vara(Vector3(0,cy,zr-.08),Vector3(0,cy,zr+.08),r+.03,r+.03,C.NARANJA_REF,12)
	# Pasarela y escotillas superiores.
	C.pieza(g,Vector3(0,cy+r+.04,(a+l)*.5),Vector3(.62,.06,l-a-1.1),C.JUNTA)
	for zf: float in [.30,.52,.74]:
		g.vara(Vector3(0,cy+r+.05,lerpf(a+.4,l-.4,zf)),Vector3(0,cy+r+.16,lerpf(a+.4,l-.4,zf)),.22,.20,C.CROMO,8)
	# Escalera trasera.
	for sx: float in [-.22,.22]:
		C.pieza(g,Vector3(sx,1.95,l-.02),Vector3(.04,1.95,.05),C.CROMO)

static func _tolva(g: Geo,a: float,l: float,w: float,superior: float,col: Color,var_c: int) -> void:
	_chasis(g,a,l,w)
	# Base gruesa y caja inclinada atrás.
	C.chapa(g,C.perfil(w,1.02,a,l,.06),C.perfil(w+.02,superior-.05,a+.12,l,.06),col.darkened(.16))
	# Costillas laterales externas de acero.
	for i in 5:
		var z := lerpf(a+.6,l-.5,float(i)/4.0)
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w+.03),1.88,z),Vector3(.07,1.45,.12),col.darkened(.26))
	# Visera protectora sobre cabina.
	C.pieza(g,Vector3(0,superior+.06,a-.22),Vector3(w*1.92,.14,.85),col.darkened(.20))
	# Carga interior de áridos / ripio.
	var col_arido: Color = [Color("7e786e"),Color("8c7456"),Color("66696c"),Color("9a8868")][var_c%4]
	C.chapa(g,C.perfil(w*.88,superior-.32,a+.3,l-.25,.12),C.perfil(w*.58,superior+.20,a+.9,l-.7,.18),col_arido)

static func _hormigonera(g: Geo,a: float,l: float,w: float,superior: float,col: Color) -> void:
	_chasis(g,a,l,w)
	# Pedestal delantero y trasero.
	C.pieza(g,Vector3(0,1.65,a+.55),Vector3(w*1.12,1.25,.65),C.JUNTA)
	C.pieza(g,Vector3(0,1.50,l-.75),Vector3(w*1.32,1.05,.62),C.JUNTA)
	# Trompo mezclador inclinado en 3 tramos.
	var p0 := Vector3(0,1.72,a+.65)
	var p1 := Vector3(0,2.28,(a+l)*.48)
	var p2 := Vector3(0,2.78,l-1.05)
	var p3 := Vector3(0,2.95,l-.45)
	g.vara(p0,p1,.58,w*.94,C.CREMA,10)
	g.vara(p1,p2,w*.94,w*.78,col,10)
	g.vara(p2,p3,w*.78,.42,C.CREMA,10)
	# Tolva/canaleta trasera y estanque de agua.
	C.pieza(g,Vector3(0,2.60,l-.12),Vector3(.62,.42,.52),C.JUNTA)
	C.pieza(g,Vector3(0,1.42,l-.05),Vector3(.42,.18,.88),C.ALUMINIO)
	g.vara(Vector3(0,2.25,a+.25),Vector3(0,2.85,a+.25),.28,.28,C.ALUMINIO,8)

static func _forestal(g: Geo,a: float,l: float,w: float,var_c: int) -> void:
	_chasis(g,a,l,w)
	# Cabecera protectora robusta.
	C.pieza(g,Vector3(0,2.05,a+.08),Vector3(w*2.02,1.95,.14),C.JUNTA)
	# Atriles de acero (4 pares).
	for i in 4:
		var z := lerpf(a+.9,l-.7,float(i)/3.0)
		C.pieza(g,Vector3(0,1.02,z),Vector3(w*2.04,.18,.18),C.JUNTA)
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w-.04),2.15,z),Vector3(.12,2.20,.14),Color("c29332") if var_c%2==0 else C.JUNTA)
	# Troncos apilados de pino/eucalipto.
	var col_tronco := Color("7c5737")
	var col_corte := Color("b89668")
	var filas := [[0,.26,5],[.38,.24,4],[.74,.22,3]]
	for fila: Array in filas:
		var dy: float = fila[0]
		var r: float = fila[1]
		var n: int = fila[2]
		for k in n:
			var x := (k-(n-1)*.5)*(r*2.02)
			var y := 1.38+dy
			var largo_z := (l-a-.45)-float((k+int(dy*5))%2)*.35
			var z0 := a+.28
			var z1 := z0+largo_z
			g.vara(Vector3(x,y,z0),Vector3(x,y,z1),r,r*.94,col_tronco,7)
			g.vara(Vector3(x,y,z1),Vector3(x,y,z1+.04),r*.9,0,col_corte,7)

static func _basura(g: Geo,a: float,l: float,w: float,superior: float,col: Color) -> void:
	_chasis(g,a,l,w)
	# Cuerpo compactador principal con franja reflectante.
	C.chapa(g,C.perfil(w,1.02,a,l-1.35,.08),C.perfil(w*.98,superior,a+.05,l-1.35,.10),col)
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w+.01),1.42,(a+l-1.35)*.5),Vector3(.03,.18,l-a-1.6),C.NARANJA_REF)
		C.pieza(g,Vector3(lado*(w+.01),2.15,(a+l-1.35)*.5),Vector3(.03,.14,l-a-1.6),C.CREMA)
	# Tolva compactadora inclinada trasera.
	C.chapa(g,C.perfil(w*.96,.92,l-1.35,l,.08),C.perfil(w*.94,superior-.25,l-1.35,l-.38,.10),col.darkened(.16))
	C.pieza(g,Vector3(0,1.25,l-.05),Vector3(w*1.76,.62,.18),C.JUNTA)
	C.pieza(g,Vector3(0,superior+.08,l-1.55),Vector3(w*1.2,.12,.22),C.AMBAR)

static func _grua(g: Geo,a: float,l: float,w: float,col: Color) -> void:
	_chasis(g,a,l,w)
	# Plataforma plana baja con rampa inclinada y malacate.
	C.pieza(g,Vector3(0,1.02,(a+l)*.5),Vector3(w*2.0,.18,l-a),C.JUNTA)
	C.pieza(g,Vector3(0,1.16,(a+l)*.5),Vector3(w*1.75,.06,l-a-.25),col.darkened(.22))
	# Arco cabecera con luces de trabajo.
	for sx: int in [-1,1]:
		C.pieza(g,Vector3(sx*(w-.10),1.75,a+.12),Vector3(.12,1.35,.12),col)
	C.pieza(g,Vector3(0,2.38,a+.12),Vector3(w*1.92,.14,.14),col)
	C.baliza(g,2.45,a+.12,w*.9,"baliza_ambar")
	# Brazo trasero de pluma / arrastre.
	g.vara(Vector3(0,1.28,a+.65),Vector3(0,2.05,l-.45),.12,.09,col,6)
	C.pieza(g,Vector3(0,.90,l+.12),Vector3(w*1.32,.14,.55),C.JUNTA)

static func _portavehiculos(g: Geo,a: float,l: float,w: float,col: Color) -> void:
	_chasis(g,a,l,w)
	# Estructura de dos pisos con postes laterales.
	C.pieza(g,Vector3(0,1.00,(a+l)*.5),Vector3(w*2.0,.14,l-a),col)
	C.pieza(g,Vector3(0,2.58,(a+l)*.50),Vector3(w*2.0,.12,l-a-.15),col)
	for i in 4:
		var z := lerpf(a+.35,l-.35,float(i)/3.0)
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w-.06),1.79,z),Vector3(.10,1.56,.12),col.lightened(.08))
	# Rampa trasera inclinada.
	C.caja_inclinada(g,l-.95,l,2.58,1.28,w*.92,w*.92,.09,col)
	# Siluetas ligeras de 2 autos transportados arriba y 1 abajo (colores neutros).
	var autos := [[Vector3(0,1.08,(a+l)*.42),Color("9e3531")],[Vector3(0,2.65,a+2.25),Color("dcd9cc")],[Vector3(0,2.65,l-2.35),Color("42617d")]]
	for d: Array in autos:
		var p: Vector3 = d[0]
		var tc: Color = d[1]
		C.pieza(g,p+Vector3(0,.34,0),Vector3(w*1.46,.62,3.45),tc)
		C.pieza(g,p+Vector3(0,.80,.15),Vector3(w*1.22,.46,1.85),tc.darkened(.08))
		C.pieza(g,p+Vector3(0,.80,-1.0),Vector3(w*1.18,.38,.55),C.VIDRIO)

static func _bomberos(g: Geo,a: float,l: float,w: float,superior: float,col: Color) -> void:
	_chasis(g,a,l,w)
	C.chapa(g,C.perfil(w,1.00,a,l,.06),C.perfil(w*.98,superior,a,l,.08),col)
	# Persianas metálicas laterales de compartimentos.
	for i in 3:
		var z := lerpf(a+.95,l-.95,float(i)/2.0)
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w+.01),1.82,z),Vector3(.03,1.28,1.18),C.ALUMINIO)
	# Franja reflectante blanca.
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w+.015),1.16,(a+l)*.5),Vector3(.03,.16,l-a-.2),C.CREMA)
	# Escalera de aluminio en el techo y carretes.
	for sx: float in [-.38,.38]:
		C.pieza(g,Vector3(sx,superior+.12,(a+l)*.52),Vector3(.08,.16,l-a+.15),C.ALUMINIO)
	for i in 8:
		C.pieza(g,Vector3(0,superior+.12,lerpf(a+.4,l-.2,float(i)/7.0)),Vector3(.76,.05,.06),C.CROMO)
	C.baliza(g,superior,l-.45,w*.6,"baliza_rb")

static func _electrico(g: Geo,a: float,l: float,w: float,col: Color) -> void:
	_chasis(g,a,l,w)
	# Cajones laterales de herramientas.
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w-.24),1.46,(a+l)*.5),Vector3(.48,.94,l-a-.2),col)
		C.pieza(g,Vector3(lado*(w+.01),1.46,(a+l)*.5),Vector3(.03,.12,l-a-.3),C.AMBAR)
	# Base giratoria, brazo plegado y canasta aérea blanca.
	C.pieza(g,Vector3(0,1.45,a+.85),Vector3(.95,1.05,.95),C.JUNTA)
	g.vara(Vector3(0,1.98,a+.85),Vector3(0,2.72,l-1.35),.14,.12,Color("d98c2e"),6)
	C.pieza(g,Vector3(0,2.35,l-.52),Vector3(.96,.88,.96),C.CREMA)
	C.pieza(g,Vector3(0,2.80,l-.52),Vector3(1.02,.08,1.02),C.JUNTA)

static func _barredora(g: Geo,a: float,l: float,w: float,col: Color) -> void:
	_chasis(g,a,l,w)
	# Tolva recolectora compacta trasera.
	C.chapa(g,C.perfil(w*.98,1.00,a,l,.09),C.perfil(w*.94,2.32,a+.15,l-.12,.12),col)
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w+.01),1.28,(a+l)*.5),Vector3(.03,.14,l-a-.4),C.CREMA)
		# Cepillos circulares frontales.
		g.vara(Vector3(lado*(w*.68),.12,-l+.22),Vector3(lado*(w*.68),.26,-l+.22),.34,.34,C.CAUCHO,8)
		g.vara(Vector3(lado*(w*.68),.26,-l+.22),Vector3(lado*(w*.68),.30,-l+.22),.22,.22,C.AMBAR,8)

static func _seguridad_box(g: Geo,a: float,l: float,w: float,h: float,techo: float,col: Color) -> void:
	# Tolva utilitaria de patrulla municipal.
	C.pieza(g,Vector3(0,h+.012,(a+l)*.5),Vector3(w*1.63,.04,l-a-.1),C.JUNTA)
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w-.10),h+.18,(a+l)*.5),Vector3(.14,.38,l-a),col)
		C.pieza(g,Vector3(lado*(w-.01),h+.18,(a+l)*.5),Vector3(.03,.14,l-a-.1),Color("2f7d86"))
	C.pieza(g,Vector3(0,h+.18,l-.10),Vector3(w*1.76,.36,.12),col)
	C.pieza(g,Vector3(0,techo-.35,a+.26),Vector3(w*1.78,.58,.14),C.JUNTA)
