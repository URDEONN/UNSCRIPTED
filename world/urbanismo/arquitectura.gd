extends RefCounted
## Malla única por etapa. Frente local +Z, origen en la cota de apoyo.
const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const MARCO := Color("ded3b8")
const VIDRIO := Color(.22,.29,.30,.6)
const BASE := Color(.53,.51,.46,.3)
const MADERA := Color(.42,.30,.21,.1)
const HIERRO := Color("404745")
var g: Geo
var material := ShaderMaterial.new()
var cache := {}

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")

func caja(x: float,y: float,z: float,w: float,h: float,d: float,color: Color) -> void:
	_pieza(Vector3(x,y,z),Vector3(w,h,d),color)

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


func techo(x: float,y: float,z: float,w: float,d: float,h: float,color: Color,frente: bool) -> void:
	var centro := Vector3(x,y,z)
	var largo := Vector3.BACK*(d*.5+.44) if frente else Vector3.RIGHT*(w*.5+.44)
	var ancho := Vector3.RIGHT*(w*.5+.46) if frente else Vector3.BACK*(d*.5+.46)
	var cima := centro+Vector3.UP*h
	for lado: int in [-1,1]:
		var ala := centro+ancho*lado
		var normal := (Vector3.UP+ancho.normalized()*lado*h/ancho.length()).normalized()
		g.cara(ala-largo,ala+largo,cima+largo,cima-largo,color,normal)
		g.vara(ala-largo,ala+largo,.105,.105,HIERRO,6)
		var extremo := largo*lado
		g.cara(centro+extremo-ancho,centro+extremo+ancho,cima+extremo,cima+extremo,
			color.darkened(.22),extremo.normalized())
		for borde: int in [-1,1]:
			g.vara(cima+extremo,centro+ancho*borde+extremo,.09,.09,MARCO)
	g.vara(cima-largo,cima+largo,.14,.14,color.lightened(.12),7)

func ventana(x: float,y: float,z: float,w: float,h: float) -> void:
	caja(x,y,z,w+.24,h+.24,.16,MARCO)
	caja(x,y,z+.09,w,h,.08,VIDRIO)
	caja(x,y,z+.15,.075,h,.08,MARCO)
	caja(x,y-h*.5-.1,z,w+.38,.11,.45,BASE)

func modelo(tipo: String,nivel: int,variante := 0) -> ArrayMesh:
	var clave := "%s/%s/%s"%[tipo,nivel,variante]
	if cache.has(clave):
		return cache[clave]
	g = Geo.new()
	var tam: Vector2 = Ciudad.MODELOS[tipo][1]
	var w := tam.x
	var d := tam.y
	var z := d*.5
	var casa := tipo.begins_with("R")
	var alto := tipo=="R04" or tipo=="P01"
	var garaje := tipo in ["R03","R04"]
	var muro: Color = {"R01":Color(.55,.59,.51,.1),"R02":Color(.62,.36,.26,.2),
		"R03":Color(.43,.51,.49,.1),"R04":Color(.58,.49,.39,.1),
		"C01":Color("cfbd95"),"P01":Color("c4bda9")}[tipo]
	muro = muro.darkened(variante*.045)
	var cubierta: Color = {"R01":Color(.51,.51,.48,.4),"R02":Color(.59,.31,.22,.5),
		"R03":Color(.31,.34,.34,.5),"R04":Color(.36,.32,.30,.5)}.get(tipo,Color(.36,.4,.41,.4))
	if nivel==1:
		caja(0,.025,0,w,.05,d,Color("896942"))
		for i: int in [-1,1]:
			for j: int in [-1,1]:
				caja(i*w*.5,.36,j*z,.1,.72,.1,MARCO)
	else:
		caja(0,-.09,0,w+.26,.48,d+.26,BASE.darkened(.32))
		caja(0,.23,0,w+.18,.26,d+.18,BASE)
	if nivel==3:
		for i in int(w)+1:
			for j: int in [-1,1]:
				caja(i-w*.5,1.78,j*z,.14,2.84,.16,MADERA)
		for j: int in [-1,1]:
			caja(0,3.2,j*z,w,.2,.18,MADERA)
			caja(j*w*.5,1.05,0,.18,1.38,d,BASE)
	if nivel>=4:
		var ala := 4.6 if garaje else 0.
		var ancho := w-ala
		var x := -ala*.5
		var segundo := ancho-1.8 if tipo=="R04" else ancho
		caja(x,1.8,0,ancho,2.9,d,muro)
		if alto:
			caja(x,4.64,-.8,segundo,2.86,d-1.6,muro if casa else BASE)
			caja(x,3.26,0,ancho+.4,.2,d+.42,MARCO)
		var cima := 6.1 if alto else 3.25
		if tipo=="C01":
			caja(0,cima,0,w+.6,.24,d+.6,HIERRO)
			for i in 3:
				caja(i*1.8-3,3.62,-1,1.4,.57,1.6,BASE)
			caja(0,2.9,z+.7,w,.16,1.65,Color("386259"))
			for i in 19:
				caja(i*.51-4.6,2.72,z+1.48,.51,.32,.14,MARCO if i%2 else Color("416860"))
		else:
			techo(x,cima,-.8 if alto else 0,segundo,d-1.6 if alto else d,
				2.45 if garaje else 1.58,cubierta,tipo in ["R01","R03"])
			caja(x-ancho*.28,cima+1.4,-2,.7,3.1,.78,BASE)
			caja(x-ancho*.28,cima+2.97,-2,.87,.18,.95,HIERRO)
		if garaje:
			var gx := w*.5-ala*.5
			caja(gx,1.79,0,ala,2.88,d,BASE)
			caja(gx,1.54,z,3.68,2.38,.22,MADERA)
			for i in 4:
				caja(gx-1.26+i*.84,2.21,z+.13,.66,.36,.08,VIDRIO)
			techo(gx,3.26,0,ala,d,1.22,cubierta,tipo=="R04")
		caja(0,1.43,z,1.15,2.19,.24,MARCO)
		caja(0,1.4,z+.12,.96,2.1,.14,MADERA)
		caja(0,1.9,z+.21,.63,.68,.06,VIDRIO)
		for i: int in [-1,1]:
			if i<0 or not garaje:
				ventana(i*(2.35 if not garaje else 3.85),1.95,z,3.16 if tipo=="C01" else 1.64,1.78 if not casa else 1.27)
			for j in 3:
				caja(w*.5*i,1.9,j*2.55-2.6,.2,1.53,1.73,MARCO)
				caja((w*.5+.1)*i,1.9,j*2.55-2.6,.09,1.32,1.5,VIDRIO)
				caja((j-1)*w*.27,1.9,-z,1.55,1.3,.12,VIDRIO)
		if alto:
			for i in 4:
				ventana(x+(i-1.5)*segundo*.24,4.78,z-1.6,segundo*.18,1.6)
		if tipo not in ["R01","C01"]:
			var porche := 7.6 if tipo in ["R03","P01"] else 3.7
			caja(0,.24,z+1,porche,.25,2,MADERA if casa else BASE)
			for i: int in [-1,1]:
				caja(i*(porche*.5-.3),1.69,z+1.65,.27,2.89,.27,MARCO)
				caja(i*(porche*.5-.3),.73,z+1.65,.55,1,.55,BASE)
			techo(0,3.12,z+.9,porche,2.1,1.08,cubierta,true)
		if nivel==5:
			var borde := z if tipo in ["R01","C01"] else z+2
			caja(0,.085,borde+.57,1.85,.27,.51,BASE)
			caja(0,.17,borde+.2,1.85,.31,.4,BASE)
			if tipo=="R04":
				for i in 17:
					caja(-7.4+i*.55,3.81,z+.09,.07,.97,.07,HIERRO)
				caja(-3,4.31,z+.09,9.1,.08,.09,HIERRO)
			if tipo=="R01":
				caja(2.7,4.25,-1,.05,3.6,.05,HIERRO)
				caja(2.7,6,-1,1.3,.05,.05,HIERRO)
			for lado: int in [-1,1]:
				for i in 4:
					var p := Vector3(lado*(1.7+i*.59),-.13,z+2.54)
					if lado>0 and garaje:
						continue
					g.vara(p,p+Vector3.UP*(.95+.13*sin(i+variante)),.54,.26,Color("626e39").darkened(i*.05),7)
				if tipo in ["R01","R02"]:
					for i in 6:
						caja(lado*(1.36+i*.51),.42,z+3.4,.065,1.23,.075,HIERRO)
					for i in 3:
						caja(lado*2.62,.37+i*.29,z+3.4,2.64,.045,.065,HIERRO)
					if tipo=="R02":
						caja(lado*2.62,.19,z+3.4,2.7,.57,.23,BASE)
	cache[clave] = g.malla()
	return cache[clave]

func instancia(o: Dictionary) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.position = Vector3(o.p.x,o.cota,o.p.y)
	nodo.rotation.y = -o.giro
	nodo.mesh = modelo(o.tipo,o.etapa,o.id%3)
	nodo.material_override = material
	if o.etapa>=4 and o.tipo in ["C01","P01"]:
		var cartel := Label3D.new()
		cartel.text = "J U N C O" if o.tipo=="C01" else "MUNICIPIO"
		cartel.font_size = 56
		cartel.pixel_size = .012
		cartel.position = Vector3(0,3.42,o.tam.y*.5+(1.56 if o.tipo=="C01" else 2.5))
		nodo.add_child(cartel)
	return nodo
