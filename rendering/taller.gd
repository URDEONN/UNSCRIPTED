extends RefCounted
## Anillos con esquinas achaflanadas. Morro en -Z, centro a la altura de la calzada.

const Geo = preload("res://rendering/geometria.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const CAUCHO := Color("18191c")
const JUNTA := Color("292930")
const CROMO := Color("95968d")
const VIDRIO := Color(.115,.165,.212,.52)
const FRENO := Color(.58,.083,.04,.08)
const FARO := Color(.79,.76,.61,.29)
var g: Geo


func _perfil(w: float,y: float,a: float,b: float,r: float) -> PackedVector3Array:
	r = minf(r,minf(w,(b-a)*.45))
	return PackedVector3Array([Vector3(-w+r,y,a),Vector3(w-r,y,a),Vector3(w,y,a+r),
		Vector3(w,y,b-r),Vector3(w-r,y,b),Vector3(-w+r,y,b),Vector3(-w,y,b-r),Vector3(-w,y,a+r)])


func _chapa(base: PackedVector3Array,tapa: PackedVector3Array,color: Color, cristal := false) -> void:
	for i in 8:
		var j := (i+1)%8
		var tono := VIDRIO if cristal and i%2==0 else color
		g.cara(base[i],base[j],tapa[j],tapa[i],tono)
	g.cara(tapa[0],tapa[1],tapa[4],tapa[5],color,Vector3.UP)
	g.cara(tapa[1],tapa[2],tapa[3],tapa[4],color,Vector3.UP)
	g.cara(tapa[5],tapa[6],tapa[7],tapa[0],color,Vector3.UP)


func _pieza(p: Vector3, tam: Vector3,color: Color) -> void:
	var x := Vector3.RIGHT*tam.x*.5
	var z := Vector3.BACK*tam.z*.5
	var y := Vector3.UP*tam.y*.5
	g.cara(p-x+y-z,p+x+y-z,p+x+y+z,p-x+y+z,color,Vector3.UP)
	for lado in [-1,1]:
		var a: Vector3 = p+x*lado
		var b: Vector3 = p+z*lado
		g.cara(a-y-z,a+y-z,a+y+z,a-y+z,color,Vector3.RIGHT*lado)
		g.cara(b-x-y,b-x+y,b+x+y,b+x-y,color,Vector3.BACK*lado)


func _rueda(p: Vector3,radio: float,signo: int) -> void:
	var eje := Vector3.RIGHT*signo
	g.vara(p-eje*.19,p+eje*.105,radio,radio,CAUCHO,12)
	g.vara(p+eje*.105,p+eje*.111,radio,0,CAUCHO,12)
	g.vara(p+eje*.112,p+eje*.129,radio*.56,0,CROMO,10)
	g.vara(p+eje*.13,p+eje*.135,radio*.23,0,JUNTA,8)


func modelo(tipo: int) -> ArrayMesh:
	g = Geo.new()
	var l: float = Transito.LARGOS[tipo]*.5
	var eje: float = Transito.BATALLAS[tipo]*.5
	var w: float = [.86,.92,.98,1.0,1.04,1.19][tipo]
	var color: Color = [Color("922c29"),Color("d8d8d3"),Color("505762"),Color("93492f"),
		Color("dad9ce"),Color("edede9")][tipo]
	var h: float = [.91,.92,1.08,1.12,1.17,1.45][tipo]
	var techo: float = [1.47,1.49,1.78,1.8,2.28,2.68][tipo]
	var frente: float = [-1.04,-1.25,-1.33,-1.38,-2.21,-4.13][tipo]
	var atras: float = [1.75,1.66,2.09,.72,-.42,-2.18][tipo]
	var alto := tipo>3
	var camion := tipo==5
	var radio: float = [.32,.33,.37,.39,.39,.51][tipo]
	var fin := atras+.05 if camion else l
	var casco := _perfil(w*.94,.27,-l+.04,fin-.06,.17)
	var centro := _perfil(w,h*.72,-l,fin,.2)
	_chapa(casco,centro,color.darkened(.18))
	_chapa(centro,_perfil(w*.96,h,-l+.08,fin-.06,.21),color)
	var cristal := _perfil(w*.958,h+.004,frente,atras,.12)
	var marco := _perfil(w*.85,techo-.087,frente+(.26 if alto else .62),
		atras-(.18 if tipo!=1 else .59),.14)
	_chapa(cristal,marco,color,true)
	var ultima := _perfil(w*.817,techo,marco[0].z+.04,marco[4].z-.042,.14)
	_chapa(marco,ultima,color)
	for lado: int in [-1,1]:
		for z: float in [-eje,eje]:
			_rueda(Vector3(lado*(w-.09),radio,z),radio,lado)
		if camion:
			_rueda(Vector3(lado*(w-.09),radio,eje-1.11),radio,lado)
		var p := Vector3(lado*w*.954,h,(frente+atras)*.5+.12)
		g.vara(p,p+Vector3(-lado*w*.106,techo-h-.061,.09),.069,.063,JUNTA)
		_pieza(Vector3(lado*(w+.08),h+.1,frente+.42),Vector3(.21,.13,.19),JUNTA)
		_pieza(Vector3(lado*w,h*.85,frente+.93),Vector3(.045,.055,.19),CROMO)
		_pieza(Vector3(lado*w*.66,h*.78,-l-.018),Vector3(.387,.19,.095),FARO)
		_pieza(Vector3(lado*w*.7,h*.67,l+.024),Vector3(.36,.25,.137),FRENO)
		if tipo==2:
			_pieza(Vector3(lado*w*.72,techo+.05,.45),Vector3(.07,.1,2.37),JUNTA)
	_pieza(Vector3(0,.41,-l-.042),Vector3(w*1.82,.147,.145),JUNTA)
	_pieza(Vector3(0,h*.72,-l-.029),Vector3(w*.81,.21,.092),JUNTA)
	_pieza(Vector3(0,h*.75,-l-.082),Vector3(w*.62,.048,.018),CROMO)
	_pieza(Vector3(0,.34,-l-.12),Vector3(.45,.115,.035),CROMO)
	for lado: int in [-1,1]:
		_pieza(Vector3(lado*w*.67,h+.014,(frente-l)*.5),Vector3(.037,.02,l+frente-.25),color.darkened(.16))
	_pieza(Vector3(0,.395,l+.022),Vector3(w*1.83,.165,.13),JUNTA)
	_pieza(Vector3(0,.518,l+.068),Vector3(.51,.14,.033),CROMO)
	if tipo==3:
		_pieza(Vector3(0,h+.012,1.65),Vector3(1.63,.03,1.63),JUNTA)
		for lado: int in [-1,1]:
			_pieza(Vector3(lado*.893,h+.11,1.67),Vector3(.136,.24,1.8),color)
		_pieza(Vector3(0,h+.11,l-.116),Vector3(1.75,.21,.12),color)
		for i in range(-3,4):
			_pieza(Vector3(i*.19,h+.04,1.67),Vector3(.06,.035,1.54),CAUCHO)
	elif alto:
		var superior := 3.34 if camion else techo
		var a := atras+.12 if camion else atras-.16
		var pintura := Color("c6c7c8") if camion else color
		_pieza(Vector3(0,.65,1.04),Vector3(w*1.52,.46,l+2.),JUNTA)
		_chapa(_perfil(w,1.05,a,l,.092),_perfil(w,superior-.08,a,l,.105),pintura.darkened(.135))
		_chapa(_perfil(w,superior-.08,a,l,.105),_perfil(w-.09,superior,a+.08,l-.08,.105),pintura)
		_pieza(Vector3(0,superior*.5+.54,l+.024),Vector3(.052,superior-1.1,.035),CROMO)
		for i in [-2,-1,1,2]:
			_pieza(Vector3(i*.34,superior+.014,(a+l)*.5),Vector3(.046,.024,l-a-.44),pintura.lightened(.16))
		if camion:
			_pieza(Vector3(0,.786,l-.082),Vector3(2.12,.356,.139),CAUCHO)
	return g.malla()
