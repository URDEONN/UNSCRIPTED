extends RefCounted
## Taller modular de generación vehicular para los 59 modelos de UNSCRIPTED.
## Una sola superficie ArrayMesh y un solo ShaderMaterial compartido (chapa.gdshader).
## Morro en -Z, apoyo de ruedas en Y=0.

const Geo = preload("res://rendering/geometria.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const C = preload("res://rendering/vehiculos/componentes.gd")
const Cargas = preload("res://rendering/vehiculos/cargas.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

const CACHE_LIMIT := 256
static var _cache: Dictionary = {}

static func limpiar_cache() -> void:
	_cache.clear()

static func tamano_cache() -> int:
	return _cache.size()

func modelo(tipo: int, semilla := 0, overrides := {}) -> ArrayMesh:
	var def := Cat.obtener(tipo)
	var v := Var.resolver(def, semilla, overrides)
	var clave := Var.clave_cache(def, v)
	if _cache.has(clave):
		return _cache[clave]
	var g := Geo.new()
	var l: float = def.largo*.5
	var eje: float = def.batalla*.5
	var w: float = def.w
	var h: float = def.h
	var techo: float = def.techo
	var radio: float = def.radio
	var susp: float = def.suspension
	var color: Color = def.color_base
	var forma: String = def.forma
	var vidrio: Color = C.VIDRIO_OSC if v.cristal_oscuro else C.VIDRIO

	match forma:
		"escarabajo":
			_escarabajo(g,def,v,l,eje,w,h,techo,radio,color,vidrio)
		"kombi":
			_kombi(g,def,v,l,eje,w,h,techo,radio,color,vidrio)
		"bus","articulado","dos_pisos":
			_bus(g,def,v,l,eje,w,h,techo,radio,color,vidrio)
		"ambulancia":
			_ambulancia(g,def,v,l,eje,w,h,techo,radio,vidrio)
		"escolar":
			_escolar(g,def,v,l,eje,w,h,techo,radio,vidrio)
		"camion_caja","camion_plat","contenedor","cisterna","tolva","hormigonera","refrigerado","forestal","basura","grua","portavehiculos","bomberos","electrico","barredora":
			_camion_modular(g,def,v,l,eje,w,h,techo,radio,color,vidrio)
		_:
			_civil(g,def,v,l,eje,w,h,techo,radio,susp,color,vidrio)

	var mesh := g.malla()
	if _cache.size()>=CACHE_LIMIT:
		_cache.clear()
	_cache[clave] = mesh
	return mesh

func _ejes(g: Geo,eje: float,w: float,radio: float,ejes: int,llanta: String,doble_tras := false,resaltar := false,z_tras := 0.0,z_del := 0.0) -> void:
	var zd := z_del if z_del!=0.0 else -eje
	var zt := z_tras if z_tras!=0.0 else eje
	for lado: int in [-1,1]:
		var px := lado*(w-.09)
		C.rueda(g,Vector3(px,radio,zd),radio,lado,llanta,false,true)
		C.arco_rueda(g,Vector3(px,radio,zd),radio,lado,resaltar)
		C.rueda(g,Vector3(px,radio,zt),radio,lado,llanta,doble_tras)
		C.arco_rueda(g,Vector3(px,radio,zt),radio,lado,resaltar)
		if ejes>=3:
			var zm := zt-radio*2.22
			C.rueda(g,Vector3(px,radio,zm),radio,lado,llanta,doble_tras)
			C.arco_rueda(g,Vector3(px,radio,zm),radio,lado,resaltar)
		if ejes>=4:
			var zm2 := zd+radio*2.32
			C.rueda(g,Vector3(px,radio,zm2),radio,lado,llanta,false)
			C.arco_rueda(g,Vector3(px,radio,zm2),radio,lado,resaltar)

func _civil(g: Geo,def: Dictionary,v: Dictionary,l: float,eje: float,w: float,h: float,techo: float,radio: float,susp: float,color: Color,vidrio: Color) -> void:
	var forma: String = def.forma
	var id: int = def.id
	var taxi := forma in ["taxi","colectivo"]
	var patrulla := forma=="patrulla"
	var seguridad := forma=="seguridad"
	var pickup := forma in ["pickup","doble_cab","seguridad"]
	var van := forma=="van"
	var alto := van
	var frente: float = def.frente_z
	var atras: float = def.atras_z
	var alfa_b := 1.0 if taxi or patrulla else .74
	var alfa_a := 1.0 if taxi or patrulla else .84
	var color_bajo := C.pintar(color.darkened(.18),alfa_b)
	var color_alto := C.pintar(color,alfa_a)
	var color_techo := C.AMARILLO_TAXI if taxi else (C.CREMA if patrulla else color_alto)
	var y_base := .25+susp

	# Casco principal esculpido en 3 anillos (más perfilado en deportivos).
	var deportivo: bool = def.familia=="deportivos" or id in [8,56,58]
	var r_morro := .26 if deportivo else .20
	var casco := C.perfil(w*.93,y_base,-l+.05,l-.06,.18)
	var cintura_baja := C.perfil(w,h*.68,-l,l,r_morro)
	var hombro := C.perfil(w*.96,h,-l+.09,l-.06,.21)
	C.chapa(g,casco,cintura_baja,color_bajo)
	C.chapa(g,cintura_baja,hombro,color_alto)

	# Franja blanca de puertas en patrulla policial ficticia.
	if patrulla:
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w+.012),h*.66,.12),Vector3(.03,h*.54,2.15),C.CREMA)
			C.pieza(g,Vector3(lado*(w+.014),h*.54,.12),Vector3(.03,.12,2.15),C.JUNTA)
	elif seguridad:
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w+.012),h*.64,.05),Vector3(.03,.18,l*1.55),Color("2f7d86"))

	# Caída de capó / morro distintivo en deportivos y sedanes clásicos.
	if id==17: # Solstice MK4 (Supra) — morro bajo curvado
		C.pieza(g,Vector3(0,h-.04,-l+.55),Vector3(w*1.65,.12,.95),color_alto)
	elif id==18: # Kaze RX — cuña muy baja
		C.pieza(g,Vector3(0,h-.03,-l+.45),Vector3(w*1.55,.08,.75),color_alto)
	elif id==19: # Stallion GT — powerdome
		C.pieza(g,Vector3(0,h+.045,-l+.78),Vector3(w*.92,.09,1.25),color_alto)
	elif id==58: # Bávaro M3 — bulto de capó y aletas anchas
		C.pieza(g,Vector3(0,h+.035,-l+.72),Vector3(w*.74,.07,1.05),color_alto)
	elif id==56: # Carrera 91 — aletas delanteras redondeadas con faros elevados
		for lado: int in [-1,1]:
			g.vara(Vector3(lado*w*.70,h-.03,-l+.12),Vector3(lado*w*.70,h+.04,-l+.78),.20,.26,color_alto,8)

	# Tomas de aire / scoop en capó.
	if "scoop" in v.accesorios:
		C.pieza(g,Vector3(0,h+.065,-l+.72),Vector3(w*.58,.11,.56),color_alto)
		C.pieza(g,Vector3(0,h+.075,-l+.45),Vector3(w*.46,.07,.06),C.CAUCHO)
	if "toma_capo" in v.accesorios:
		C.pieza(g,Vector3(0,h+.025,-l+.72),Vector3(w*.62,.04,.46),C.JUNTA)

	# Faldones laterales deportivos / todoterreno.
	if "faldones" in v.accesorios:
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w+.02),y_base+.05,0),Vector3(.08,.12,l*1.12),C.JUNTA)

	# Cabina y cristales.
	var rec_f := .26 if alto else (.42 if forma=="minivan" else (.72 if forma=="coupe" else (.56 if forma=="hatch" else .62)))
	var rec_a := .18
	if forma in ["sedan","taxi","colectivo","patrulla"]:
		rec_a = .59
	elif forma=="coupe":
		rec_a = .78
		if id in [17,18,56]:
			rec_a = .92 # fastback pronunciado
	elif forma=="hatch":
		rec_a = .30
	elif forma in ["wagon","minivan"]:
		rec_a = .16
	elif forma=="suv" and id in [28,30,57]:
		rec_a = .12 # parabrisas/portón muy verticales
		rec_f = .24

	var cristal := C.perfil(w*.955,h+.004,frente,atras,.12)
	var marco := C.perfil(w*.845,techo-.085,frente+rec_f,atras-rec_a,.14)
	C.chapa(g,cristal,marco,color_techo,true,vidrio)
	var ultima := C.perfil(w*.812,techo,marco[0].z+.04,marco[4].z-.04,.14)
	C.chapa(g,marco,ultima,color_techo)

	# Pilar C discreto en sedanes/wagons/doble cabina para mayor lectura.
	if forma in ["sedan","wagon","minivan","doble_cab","taxi","colectivo","patrulla"]:
		for lado: int in [-1,1]:
			var pc := Vector3(lado*w*.94,h,atras-.42)
			g.vara(pc,pc+Vector3(-lado*w*.11,techo-h-.07,-.14),.062,.058,color_techo if taxi else C.JUNTA)

	# Ejes, ruedas y pasos de rueda.
	var resaltar_arco: bool = forma in ["suv","pickup","doble_cab","seguridad"] or id in [27,28,30,57]
	_ejes(g,eje,w,radio,2,v.llanta,false,resaltar_arco)

	# Parrilla, ópticas, parachoques y detalles laterales.
	C.parrilla(g,def.frente,w,h,-l,color_alto)
	C.opticas(g,def.optica,w,h,l)
	C.parachoques(g,def.parachoques,w,l,.41+susp*.5,.40+susp*.5)
	C.detalles_laterales(g,w,h,frente,techo,atras,color_bajo,l,not van,v.antena)

	# Accesorios específicos.
	if "barras" in v.accesorios:
		C.barras_techo(g,w,techo,(marco[0].z+marco[4].z)*.5,maxf(1.2,(marco[4].z-marco[0].z)*.82))
	if "repuesto" in v.accesorios:
		C.rueda_repuesto(g,h+.08,l+.14,radio)
	if "snorkel" in v.accesorios:
		g.vara(Vector3(w+.02,h,frente-.12),Vector3(w+.02,techo-.04,frente+.18),.055,.055,C.CAUCHO,6)
	if "baliza_rb" in v.accesorios:
		C.baliza(g,techo,(marco[0].z+marco[4].z)*.45,w,"baliza_rb")
	elif "baliza_ambar" in v.accesorios:
		C.baliza(g,techo,(marco[0].z+marco[4].z)*.45,w,"baliza_ambar")
	if "letrero" in v.accesorios and taxi:
		C.pieza(g,Vector3(0,techo+.075,.05),Vector3(.56,.12,.24),C.JUNTA)
		C.pieza(g,Vector3(0,techo+.115,.05),Vector3(.48,.09,.18),C.FARO if forma=="taxi" else C.AMBAR)
	if def.aleron!="ninguno":
		var z_al := l-.18 if forma in ["coupe","sedan","patrulla"] else marco[4].z+.08
		var y_al := h if forma in ["coupe","sedan","patrulla"] else techo-.08
		C.aleron(g,def.aleron,w,y_al,z_al)
	# Defensa delantera tubular opcional en patrulla.
	if patrulla:
		for sx: int in [-1,1]:
			C.pieza(g,Vector3(sx*w*.46,.54,-l-.14),Vector3(.08,.48,.08),C.CAUCHO)
		C.pieza(g,Vector3(0,.66,-l-.14),Vector3(w*.98,.08,.08),C.CAUCHO)

	# Tolvas de pickup y caja de seguridad municipal.
	if seguridad:
		Cargas.construir(g,def,v,l,atras+.12,w,h,techo,color_alto,color_bajo)
	elif pickup:
		var doble := forma=="doble_cab"
		var z_a := atras+.12
		var largo_t := l-z_a-.08
		var z_c := z_a+largo_t*.5
		C.pieza(g,Vector3(0,h+.012,z_c),Vector3(w*1.63,.03,largo_t-.08),C.JUNTA)
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*(w-.107),h+.11,z_c),Vector3(.136,.24,largo_t+.06),color_alto)
		C.pieza(g,Vector3(0,h+.11,l-.116),Vector3(w*1.75,.21,.12),color_alto)
		for i in range(-3,4):
			C.pieza(g,Vector3(i*.19,h+.04,z_c),Vector3(.06,.035,largo_t-.14),C.CAUCHO)
		if "antivuelco" in v.accesorios:
			var zb := atras+.24
			for lado: int in [-1,1]:
				g.vara(Vector3(lado*(w-.16),h+.18,zb),Vector3(lado*(w-.22),techo-.05,zb),.055,.05,C.JUNTA,8)
				g.vara(Vector3(lado*(w-.22),techo-.05,zb),Vector3(lado*(w-.16),h+.18,zb+.58),.048,.045,C.JUNTA,8)
			g.vara(Vector3(-(w-.22),techo-.05,zb),Vector3(w-.22,techo-.05,zb),.055,.055,C.JUNTA,8)
	elif van:
		# Chasis corregido de Furgoneta (sin voladizo trasero).
		var a_caja := atras-.16
		C.pieza(g,Vector3(0,.65,(l-.08-eje)*.5),Vector3(w*1.52,.46,l-.08+eje),C.JUNTA)
		C.chapa(g,C.perfil(w,1.05,a_caja,l,.092),C.perfil(w,techo-.08,a_caja,l,.105),C.pintar(color.darkened(.135),.74))
		C.chapa(g,C.perfil(w,techo-.08,a_caja,l,.105),C.perfil(w-.09,techo,a_caja+.08,l-.08,.105),color_alto)
		C.pieza(g,Vector3(0,techo*.5+.54,l+.024),Vector3(.052,techo-1.1,.035),C.CROMO)
		for i in [-2,-1,1,2]:
			C.pieza(g,Vector3(i*.34,techo+.014,(a_caja+l)*.5),Vector3(.046,.024,l-a_caja-.44),C.pintar(color.lightened(.16),.88))

func _camion_modular(g: Geo,def: Dictionary,v: Dictionary,l: float,eje: float,w: float,h: float,techo: float,radio: float,color: Color,vidrio: Color) -> void:
	var cabina_tipo: String = def.cabina
	var largo_cab := 2.05 if cabina_tipo=="frontal" else (1.85 if cabina_tipo=="compacta" else 2.65)
	var frente := -l+.19
	var atras := frente+largo_cab
	var color_bajo := C.pintar(color.darkened(.18),.74)
	var color_alto := C.pintar(color,.84)
	var fin := atras+.06
	# Cabina adelantada o convencional.
	var casco := C.perfil(w*.94,.27,-l+.04,fin-.05,.17)
	var centro := C.perfil(w,h*.72,-l,fin,.2)
	C.chapa(g,casco,centro,color_bajo)
	C.chapa(g,centro,C.perfil(w*.96,h,-l+.08,fin-.05,.21),color_alto)
	var f_win := frente+(.55 if cabina_tipo=="convencional" else 0.0)
	var cristal := C.perfil(w*.958,h+.004,f_win,atras,.12)
	var marco := C.perfil(w*.85,techo-.087,f_win+.26,atras-.18,.14)
	C.chapa(g,cristal,marco,color_alto,true,vidrio)
	var ultima := C.perfil(w*.817,techo,marco[0].z+.04,marco[4].z-.042,.14)
	C.chapa(g,marco,ultima,color_alto)
	# Ejes (2, 3 o 4) con ruedas traseras dobles.
	_ejes(g,eje,w,radio,int(def.ejes),v.llanta,true,false,l-1.45,-l+1.45)
	C.parrilla(g,def.frente,w,h,-l,color_alto)
	C.opticas(g,def.optica,w,h,l)
	C.parachoques(g,def.parachoques,w,l,.42,.40)
	C.detalles_laterales(g,w,h,f_win,techo,atras,color_bajo,l,true,false)
	if "baliza_rb" in v.accesorios:
		C.baliza(g,techo,(marco[0].z+marco[4].z)*.5,w*.88,"baliza_rb")
	elif "baliza_ambar" in v.accesorios:
		C.baliza(g,techo,(marco[0].z+marco[4].z)*.5,w*.88,"baliza_ambar")
	# Escape vertical en pesados grandes.
	if def.id in [5,12,32,34,37,49]:
		g.vara(Vector3(w*.86,1.15,atras+.05),Vector3(w*.86,techo+.25,atras+.05),.055,.055,C.CROMO,6)
	Cargas.construir(g,def,v,l,atras+.16,w,h,techo,color_alto,color_bajo)

func _bus(g: Geo,def: Dictionary,v: Dictionary,l: float,eje: float,w: float,h: float,techo: float,radio: float,color: Color,vidrio: Color) -> void:
	var articulado: bool = def.forma=="articulado"
	var dos_pisos: bool = def.forma=="dos_pisos"
	var franja := C.pintar(color,.84)
	var franja_baja := C.pintar(color.darkened(.18),.74)
	if articulado:
		# Dos secciones unidas por fuelle flexible oscuro.
		var z_junta := 1.15
		_bus_cuerpo(g,-l,z_junta-.45,w,h,techo,franja,franja_baja,C.CREMA,vidrio,false)
		_bus_cuerpo(g,z_junta+.45,l,w,h,techo,franja,franja_baja,C.CREMA,vidrio,false)
		C.chapa(g,C.perfil(w*.92,.48,z_junta-.48,z_junta+.48,.06),C.perfil(w*.90,techo-.18,z_junta-.48,z_junta+.48,.06),C.CAUCHO)
		for zf: float in [-.22,0.,.22]:
			C.pieza(g,Vector3(0,(h+techo)*.45,z_junta+zf),Vector3(w*1.86,techo-.62,.06),C.JUNTA)
		# Tres ejes: delantero, tractor, trasero.
		for lado: int in [-1,1]:
			var px := lado*(w-.10)
			for z: float in [-eje+.9,.15,l-1.95]:
				C.rueda(g,Vector3(px,radio,z),radio,lado,v.llanta,z>.0,z== -eje+.9)
				C.arco_rueda(g,Vector3(px,radio,z),radio,lado,false)
	else:
		_bus_cuerpo(g,-l,l,w,h,techo,franja,franja_baja,C.CREMA,vidrio,dos_pisos)
		_ejes(g,eje,w,radio,int(def.ejes),v.llanta,false,false,l-2.0,-l+1.9)
	# Letrero frontal de ruta ámbar y equipos de techo.
	C.pieza(g,Vector3(0,techo-.25,-l+.08),Vector3(w*1.12,.19,.08),C.AMBAR)
	C.pieza(g,Vector3(0,techo+.10,-l*.25),Vector3(w*.92,.18,1.55),Color("cfd1cc"))
	C.pieza(g,Vector3(0,techo+.14,-l*.25),Vector3(w*.74,.05,1.22),C.JUNTA)
	C.pieza(g,Vector3(0,techo+.06,l*.48),Vector3(w*.62,.10,.92),Color("b4b7b2"))
	if "barras" in v.accesorios:
		C.barras_techo(g,w,techo,0.,l*1.1)
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w+.09),h+.22,-l+.38),Vector3(.18,.28,.16),C.JUNTA)
		if lado==1:
			for zd: float in [-l+2.2,l-2.6]:
				C.pieza(g,Vector3(lado*w*.995,h*.62,zd),Vector3(.04,.82,.78),C.JUNTA)
		C.pieza(g,Vector3(lado*w*.99,h*.98,0),Vector3(.04,.07,l*1.86),C.CREMA)
	C.parrilla(g,"bus",w,h,-l,franja)
	C.opticas(g,def.optica,w,h,l,-.10)
	C.parachoques(g,"industrial",w,l,.42,.42)

func _bus_cuerpo(g: Geo,z0: float,z1: float,w: float,h: float,techo: float,franja: Color,franja_baja: Color,sup: Color,vidrio: Color,dos_pisos: bool) -> void:
	C.chapa(g,C.perfil(w*.95,.28,z0+.03,z1-.03,.18),C.perfil(w,h*.64,z0,z1,.22),franja_baja)
	C.chapa(g,C.perfil(w,h*.64,z0,z1,.22),C.perfil(w*.99,h,z0+.02,z1-.02,.20),franja)
	if dos_pisos:
		# Piso inferior acristalado.
		C.chapa(g,C.perfil(w*.975,h+.005,z0+.06,z1-.06,.16),C.perfil(w*.97,2.32,z0+.10,z1-.08,.15),sup,true,vidrio)
		C.chapa(g,C.perfil(w*.97,2.32,z0+.10,z1-.08,.15),C.perfil(w*.965,2.62,z0+.10,z1-.08,.15),franja)
		# Piso superior panorámico.
		C.chapa(g,C.perfil(w*.965,2.62,z0+.10,z1-.08,.15),C.perfil(w*.95,techo-.36,z0+.16,z1-.10,.15),sup,true,vidrio)
		C.chapa(g,C.perfil(w*.95,techo-.36,z0+.16,z1-.10,.15),C.perfil(w*.89,techo,z0+.28,z1-.20,.16),sup)
	else:
		C.chapa(g,C.perfil(w*.975,h+.005,z0+.06,z1-.06,.16),C.perfil(w*.95,techo-.38,z0+.14,z1-.09,.15),sup,true,vidrio)
		C.chapa(g,C.perfil(w*.95,techo-.38,z0+.14,z1-.09,.15),C.perfil(w*.88,techo,z0+.28,z1-.20,.16),sup)
	# Pilares laterales.
	var pasos := maxi(2,int((z1-z0)/1.65))
	for i in range(1,pasos):
		var zp := lerpf(z0+.3,z1-.3,float(i)/pasos)
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*w*.97,(h+techo-.36)*.5,zp),Vector3(.055,techo-h-.40,.13),C.JUNTA)

func _escarabajo(g: Geo,def: Dictionary,v: Dictionary,l: float,eje: float,w: float,h: float,techo: float,radio: float,color: Color,vidrio: Color) -> void:
	# Silueta icónica: cuerpo estrecho, guardabarros abultados, techo en cúpula curva.
	var color_bajo := C.pintar(color.darkened(.16),.74)
	var color_alto := C.pintar(color,.84)
	C.chapa(g,C.perfil(w*.74,.26,-l+.14,l-.14,.28),C.perfil(w*.80,h*.74,-l+.06,l-.06,.34),color_bajo)
	C.chapa(g,C.perfil(w*.80,h*.74,-l+.06,l-.06,.34),C.perfil(w*.74,h,-l+.22,l-.20,.34),color_alto)
	# Guardabarros abultados separados (rasgo clásico inconfundible).
	for lado: int in [-1,1]:
		for zf: float in [-eje,eje]:
			C.pieza(g,Vector3(lado*w*.86,.52,zf),Vector3(.30,.50,1.02),color_alto)
			C.pieza(g,Vector3(lado*w*.86,.80,zf),Vector3(.26,.14,.74),color_alto)
		# Estribo lateral cromado/oscuro.
		C.pieza(g,Vector3(lado*w*.82,.27,0),Vector3(.18,.07,eje*1.35),C.JUNTA)
	# Cúpula curva de 3 anillos.
	var a0 := C.perfil(w*.73,h,-0.92,1.24,.28)
	var a1 := C.perfil(w*.66,techo-.16,-0.52,0.88,.30)
	var a2 := C.perfil(w*.56,techo,-0.18,0.52,.28)
	C.chapa(g,a0,a1,color_alto,true,vidrio)
	C.chapa(g,a1,a2,color_alto)
	_ejes(g,eje,w,radio,2,v.llanta,false,false)
	C.opticas(g,"redonda",w*.96,h,l*.95,-.08)
	C.parachoques(g,"cromo",w*.96,l,.36,.36)
	# Espejos redondos cromados.
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w*.88),h+.12,-.72),Vector3(.14,.10,.08),C.CROMO)

func _kombi(g: Geo,def: Dictionary,v: Dictionary,l: float,eje: float,w: float,h: float,techo: float,radio: float,color: Color,vidrio: Color) -> void:
	# Silueta icónica: frente plano redondeado, pintura bicolor, franja acristalada panorámica.
	var color_bajo := C.pintar(color.darkened(.16),.74)
	var color_alto := C.pintar(color,.84)
	C.chapa(g,C.perfil(w*.94,.28,-l+.06,l-.06,.24),C.perfil(w,h*.64,-l,l,.26),color_bajo)
	C.chapa(g,C.perfil(w,h*.64,-l,l,.26),C.perfil(w*.99,h,-l+.03,l-.03,.24),color_alto)
	# Parte superior crema con ventanas envolventes.
	C.chapa(g,C.perfil(w*.96,h+.005,-l+.06,l-.06,.20),C.perfil(w*.93,techo-.18,-l+.14,l-.12,.22),C.CREMA,true,vidrio)
	C.chapa(g,C.perfil(w*.93,techo-.18,-l+.14,l-.12,.22),C.perfil(w*.82,techo,-l+.28,l-.24,.24),C.CREMA)
	# Nariz en V característica en el frente crema.
	C.pieza(g,Vector3(0,h*.78,-l-.01),Vector3(w*.86,.32,.05),C.CREMA)
	# Pilares laterales de ventanas.
	for z: float in [-.85,.15,1.15]:
		for lado: int in [-1,1]:
			C.pieza(g,Vector3(lado*w*.955,(h+techo-.18)*.5,z),Vector3(.05,techo-h-.20,.10),C.CREMA)
	_ejes(g,eje,w,radio,2,v.llanta,false,false)
	C.opticas(g,"redonda",w,h,l,-.12)
	C.parachoques(g,"cromo",w,l,.39,.39)
	if "barras" in v.accesorios:
		C.barras_techo(g,w,techo,.2,2.2)

func _ambulancia(g: Geo,def: Dictionary,v: Dictionary,l: float,eje: float,w: float,h: float,techo: float,radio: float,vidrio: Color) -> void:
	var frente := -l+.45
	var atras := -l+2.25
	C.chapa(g,C.perfil(w*.94,.26,-l+.04,atras,.18),C.perfil(w,h*.72,-l,atras,.20),C.CREMA)
	C.chapa(g,C.perfil(w,h*.72,-l,atras,.20),C.perfil(w*.96,h,-l+.08,atras,.20),C.CREMA)
	C.chapa(g,C.perfil(w*.95,h+.004,frente,atras,.12),C.perfil(w*.86,techo-.34,frente+.36,atras-.10,.14),C.CREMA,true,vidrio)
	# Caja médica alta blanca con franja roja y cruz simplificada (sin logos oficiales).
	C.chapa(g,C.perfil(w,.96,atras,l,.08),C.perfil(w,techo,atras,l,.10),C.CREMA)
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w+.015),1.28,(atras+l)*.5),Vector3(.03,.18,l-atras-.16),C.ROJO_BALIZA)
		C.pieza(g,Vector3(lado*(w+.016),1.88,(atras+l)*.5),Vector3(.03,.54,.16),C.ROJO_BALIZA)
		C.pieza(g,Vector3(lado*(w+.016),1.88,(atras+l)*.5),Vector3(.03,.16,.54),C.ROJO_BALIZA)
	_ejes(g,eje,w,radio,2,v.llanta,false,false)
	C.parrilla(g,"industrial",w,h,-l,C.CREMA)
	C.opticas(g,"rect",w,h,l)
	C.parachoques(g,"industrial",w,l,.41,.40)
	C.baliza(g,techo,atras+.32,w*.9,"baliza_rb")
	C.detalles_laterales(g,w,h,frente,techo-.25,atras,C.CREMA,l,true,false)

func _escolar(g: Geo,def: Dictionary,v: Dictionary,l: float,eje: float,w: float,h: float,techo: float,radio: float,vidrio: Color) -> void:
	var amarillo := C.AMARILLO_TAXI
	var oscuro := amarillo.darkened(.16)
	C.chapa(g,C.perfil(w*.94,.26,-l+.04,l-.04,.18),C.perfil(w,h*.72,-l,l,.20),oscuro)
	C.chapa(g,C.perfil(w,h*.72,-l,l,.20),C.perfil(w*.98,h,-l+.08,l-.04,.20),amarillo)
	# Franja de ventanas escolares continua.
	C.chapa(g,C.perfil(w*.96,h+.004,-l+.68,l-.08,.14),C.perfil(w*.90,techo-.22,-l+1.06,l-.16,.15),amarillo,true,vidrio)
	C.chapa(g,C.perfil(w*.90,techo-.22,-l+1.06,l-.16,.15),C.perfil(w*.84,techo,-l+1.16,l-.22,.16),amarillo)
	for lado: int in [-1,1]:
		C.pieza(g,Vector3(lado*(w+.01),h*.68,.25),Vector3(.03,.14,l*1.4),C.JUNTA)
		for z: float in [-.5,.6,1.7]:
			C.pieza(g,Vector3(lado*w*.94,(h+techo-.22)*.5,z),Vector3(.05,techo-h-.24,.10),C.JUNTA)
	_ejes(g,eje,w,radio,2,v.llanta,false,false)
	C.parrilla(g,"industrial",w,h,-l,amarillo)
	C.opticas(g,"rect",w,h,l)
	C.parachoques(g,"industrial",w,l,.41,.40)
	C.baliza(g,techo,-l+1.45,w*.8,"baliza_ambar")
	C.pieza(g,Vector3(0,techo+.09,-.15),Vector3(.72,.14,.28),C.JUNTA)
	C.pieza(g,Vector3(0,techo+.11,-.15),Vector3(.62,.10,.22),C.AMBAR)
