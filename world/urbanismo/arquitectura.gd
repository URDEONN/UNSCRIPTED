extends RefCounted
## Malla única por etapa. Frente local +Z, origen en la cota de apoyo.
const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const MARCO := Color("ded3b8")
const VIDRIO := Color(.22,.29,.30,.6)
const BASE := Color(.53,.51,.46,.7)
const PIEDRA := Color(.48,.445,.39,.3)
const ACERO := Color(.23,.26,.25,.8)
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
		var filo := Vector3.DOWN*.16
		g.cara(ala-largo,ala+largo,ala+largo+filo,ala-largo+filo,ACERO,ancho.normalized()*lado)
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

func jardin(x: float,z: float,semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4529+semilla
	for i in 6:
		var p := Vector3(x+rng.randf_range(-.38,.38),.08,z+rng.randf_range(-.32,.32))
		var verde := Color("616838").lerp(Color("869354"),rng.randf())
		var alto := rng.randf_range(.4,.94)
		g.vara(p-Vector3.UP*.28,p+Vector3.UP*alto,.27,.17,verde.darkened(.23),6)
		for j in 5:
			var lado := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/5)
			var centro := p+Vector3.UP*alto+lado*.11
			var cruz := lado.cross(Vector3.UP)*.16
			g.cara(centro-cruz-lado*.23,centro+cruz-lado*.23,centro+cruz+lado*.16-Vector3.UP*.15,centro-cruz+lado*.16-Vector3.UP*.15,verde,(Vector3.UP+lado*.7).normalized())
		if i%2==0:
			g.vara(p+Vector3.UP*alto,p+Vector3.UP*(alto+.085),.08,.04,Color("cfba82"))

func azotea(w: float,d: float,y: float) -> void:
	caja(0,y,0,w+.5,.24,d+.5,Color(.355,.375,.35,.7))
	for lado: int in [-1,1]:
		caja(lado*(w*.5+.12),y+.18,0,.23,.36,d+.5,BASE)
		caja(0,y+.18,lado*(d*.5+.12),w,.36,.23,BASE)
	for i in 2:
		var x := i*2.12-2.7
		caja(x,y+.47,-1.5,1.52,.7,1.7,ACERO)
		for j in 6:
			caja(x,y+.84,-2.13+j*.24,1.42,.045,.1,BASE)
		g.vara(Vector3(x,y+.23,-.6),Vector3(x,y+.23,d*.35),.085,.085,ACERO)
	for i in 2:
		caja(w*.28,y+.18,i*2.4-1.4,1.93,.24,1.65,MARCO)
		caja(w*.28,y+.313,i*2.4-1.4,1.68,.06,1.46,VIDRIO)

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
		"C01":Color("cfbd95"),"P01":Color(.74,.70,.61,.9),"P02":Color(.62,.65,.62,.7)}[tipo]
	if tipo=="R01" and variante==1:
		muro = Color(.62,.34,.25,.1)
	if tipo=="R03" and variante==2:
		muro = Color(.43,.475,.34,.1)
	muro = muro.darkened(variante*.033)
	var cubierta: Color = {"R01":Color(.51,.51,.48,.4),"R02":Color(.59,.31,.22,.5),
		"R03":Color(.31,.34,.34,.5),"R04":Color(.36,.32,.30,.5)}.get(tipo,Color(.36,.4,.41,.4))
	cubierta = cubierta.lightened(variante*.035)
	if nivel==1:
		caja(0,.025,0,w,.05,d,Color("896942"))
		for i: int in [-1,1]:
			for j: int in [-1,1]:
				caja(i*w*.5,.36,j*z,.1,.72,.1,MARCO)
	else:
		caja(0,-.09,0,w+.26,.48,d+.26,BASE.darkened(.32))
		caja(0,.23,0,w+.18,.26,d+.18,PIEDRA if tipo in ["R02","R03","R04"] else BASE)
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
		if tipo=="P02":
			azotea(w,d,cima)
			caja(0,2.68,z+.23,w+.15,.47,.54,Color("334952"))
			caja(0,3.41,z+1.72,5.74,.84,.24,Color("314450"))
			caja(0,2.96,z+1.14,6.28,.18,2.18,ACERO)
			for lado: int in [-1,1]:
				caja(lado*2.82,1.61,z+1.97,.21,2.55,.21,PIEDRA)
				ventana(lado*5.37,1.78,z,2.45,1.23)
			caja(-5.,3.94,-1,1.87,1.18,2.32,BASE)
			g.vara(Vector3(-5,4,-1),Vector3(-5,8,-1),.072,.041,ACERO)
			for i in 3:
				caja(-5.,7.+.35*i,-1,1.2-.2*i,.055,.05,ACERO)
		elif tipo=="C01":
			azotea(w,d,cima)
			caja(0,3.39,z+1.45,5.1,.82,.2,Color("314b44"))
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
			if (i<0 or not garaje) and not (tipo=="R02" and i<0):
				ventana(i*(2.35 if not garaje else 3.85),1.95,z,3.16 if tipo=="C01" else 1.64,1.78 if not casa else 1.27)
			for j in 3:
				caja(w*.5*i,1.9,j*2.55-2.6,.2,1.53,1.73,MARCO)
				caja((w*.5+.1)*i,1.9,j*2.55-2.6,.09,1.32,1.5,VIDRIO)
				if i<0:
					caja((j-1)*w*.27,1.9,-z,1.55,1.3,.12,VIDRIO)
		if alto:
			for i in 4:
				ventana(x+(i-1.5)*segundo*.24,4.78,z-1.6,segundo*.18,1.6)
		# Zócalos y carpinterías laterales. El lado trasero se ve al girar la cámara.
		for lado: int in [-1,1]:
			caja(lado*(w*.5+.045),.61,0,.14,.51,d,PIEDRA)
			caja(lado*(w*.5+.16),1.84,z-.38,.12,3.09,.13,ACERO)
			caja(lado*(w*.5+.04),1.78,-z,.17,2.9,.18,MARCO)
			if alto:
				for i in 3:
					var zz := (i-1)*2.5-.8
					caja(x+lado*(segundo*.5+.04),4.66,zz,.17,1.52,1.82,MARCO)
					caja(x+lado*(segundo*.5+.14),4.66,zz,.07,1.33,1.57,VIDRIO)
		for i in 3:
			var xx := (i-1)*w*.27
			caja(xx,1.9,-z-.085,.074,1.36,.1,MARCO)
			caja(xx,1.19,-z-.03,1.82,.14,.29,BASE)
			if alto:
				caja(x+(i-1)*segundo*.29,4.62,-z-.06,1.97,1.43,.13,MARCO)
				caja(x+(i-1)*segundo*.29,4.62,-z-.15,1.8,1.29,.06,VIDRIO)
		if tipo=="R02":
			caja(-3.13,1.77,z+.08,3.37,2.76,.18,Color(.74,.675,.55,.9))
			ventana(-3.1,1.89,z+.21,2.2,1.33)
			techo(-3.06,3.18,z-1.31,3.89,3.37,1.14,cubierta,true)
		if tipo=="P01":
			caja(0,3.46,z+2.4,5.5,.9,.2,Color("404e49"))
			for lado: int in [-1,1]:
				ventana(lado*5.65,1.92,z,2.34,1.9)
				caja(lado*4.08,1.82,z+.05,.48,2.92,.25,PIEDRA)
		if tipo not in ["R01","C01","P02"]:
			var porche := 7.6 if tipo in ["R03","P01"] else 3.7
			if tipo=="R03":
				porche = 6.7
			caja(0,.24,z+1,porche,.25,2,MADERA if casa else BASE)
			for i: int in [-1,1]:
				caja(i*(porche*.5-.3),1.69,z+1.65,.27,2.89,.27,MARCO)
				caja(i*(porche*.5-.3),.8,z+1.65,.55,1.15,.55,PIEDRA)
				caja(i*(porche*.5-.3),1.41,z+1.65,.64,.11,.64,MARCO)
				if tipo=="R03":
					g.vara(Vector3(i*3,2.24,z+1.65),Vector3(i*2.17,3.1,z+1.65),.096,.096,MARCO)
					caja(i*2.12,.98,z+1.65,1.84,.1,.14,MADERA)
			techo(0,3.12,z+.9,porche,2.1,1.08,cubierta,true)
			if tipo=="R03":
				caja(0,3.33,z+2.41,1.36,.18,.08,MARCO)
		if nivel==5:
			var borde := z if tipo in ["R01","C01","P02"] else z+2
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
				if lado<0 or tipo not in ["R01","R02","R03","R04","P01","P02"]:
					for i in 3:
						jardin(lado*(1.78+i*.79),z+2.48,variante*40+i+lado*9)
				if tipo in ["R01","R02"] and lado>0:
					continue
				if tipo in ["R01","R02"]:
					for i in 6:
						caja(lado*(1.36+i*.51),.42,z+3.4,.065,1.23,.075,HIERRO)
					for i in 3:
						caja(lado*2.62,.37+i*.29,z+3.4,2.64,.045,.065,HIERRO)
					if tipo=="R02":
						caja(lado*2.62,.19,z+3.4,2.7,.57,.23,BASE)
			# Huella visual de garajes residenciales (R01..R04) y estacionamiento policial (P02).
			if tipo in ["R01","R02","R03","R04"]:
				var gx_pad: float = w*.5 - (2.1 if tipo=="R01" else 2.3)
				var pw := 3.1 if tipo=="R01" else 3.4
				caja(gx_pad,.03,z+2.65,pw,.06,5.2,Color(.56,.55,.51,.85))
				caja(gx_pad,.065,z+0.55,pw*.72,.08,.18,HIERRO)
				if tipo in ["R01","R02"]:
					for sx: int in [-1,1]:
						var px: float = gx_pad + sx*(pw*.46)
						caja(px,1.25,z+0.45,.13,2.5,.13,MADERA)
						caja(px,1.25,z+4.15,.13,2.5,.13,MADERA)
					caja(gx_pad,2.52,z+2.3,pw+.18,.12,4.1,cubierta.darkened(.08))
			if tipo=="P02":
				for bx: float in [-5.2, 5.2]:
					caja(bx,.03,z+2.35,3.2,.06,4.6,Color(.28,.31,.33,.92))
					caja(bx,.065,z+0.35,2.2,.11,.18,Color(.82,.78,.28,.9))
					for s_l: int in [-1,1]:
						caja(bx+s_l*1.42,.068,z+2.35,.11,.02,4.35,Color(.90,.92,.95,.9))
					caja(bx,.068,z+4.55,2.95,.02,.12,Color(.24,.46,.76,.92))
	cache[clave] = g.malla()
	return cache[clave]

func instancia(o: Dictionary) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.position = Vector3(o.p.x,o.cota,o.p.y)
	nodo.rotation.y = -o.giro
	nodo.mesh = modelo(o.tipo,o.etapa,o.id%3)
	nodo.material_override = material
	if o.etapa>=4 and o.tipo in ["C01","P01","P02"]:
		var cartel := Label3D.new()
		cartel.text = {"C01":"J U N C O","P01":"MUNICIPIO","P02":"COMISARÍA"}[o.tipo]
		cartel.double_sided = false
		cartel.font_size = 56
		cartel.pixel_size = .012
		cartel.position = Vector3(0,3.42,o.tam.y*.5+float({"C01":1.56,"P01":2.545,"P02":1.87}[o.tipo]))
		nodo.add_child(cartel)
	return nodo
