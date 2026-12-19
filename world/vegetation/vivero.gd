extends RefCounted

const Geo = preload("res://rendering/geometria.gd")
var rng := RandomNumberGenerator.new()


func textura() -> ImageTexture:
	rng.seed = 417
	var imagen := Image.create(64,64,false,Image.FORMAT_RGBA8)
	for j in 49:
		var radio := sqrt(rng.randf())*26
		var centro := Vector2(32,32) + Vector2.RIGHT.rotated(rng.randf()*TAU)*radio
		var luz := rng.randf_range(0.2,0.78)
		for k in 29:
			var p := Vector2i(centro+Vector2(rng.randfn(0,4.4),rng.randfn(0,3.6)))
			if p.x<1 or p.y<1 or p.x>61 or p.y>61:
				continue
			var c := Color(clampf(luz+rng.randfn(0,0.19),0,1),0,0)
			imagen.set_pixelv(p,c)
			imagen.set_pixelv(p+Vector2i.RIGHT,c)
			if k%2:
				imagen.set_pixelv(p+Vector2i.DOWN,c)
	return ImageTexture.create_from_image(imagen)


func _ramillete(g: Geo,pos: Vector3,tam: float,color: Color) -> void:
	var a := rng.randf()*TAU
	for i in 4:
		var eje := Vector3.RIGHT.rotated(Vector3.UP,a+i*1.62)
		var lado := eje.cross(Vector3.UP)
		var v := eje*tam*rng.randf_range(0.75,1.27)
		var t := rng.randf_range(0.38,1.06)
		var u := (lado*cos(t)+Vector3.UP*sin(t))*tam
		var c := pos - lado*tam*.36 + Vector3.UP*rng.randf_range(-.28,.26)*tam
		var tono := color * rng.randf_range(.83,1.14)
		g.cara(c-v-u,c+v-u,c+v+u,c-v+u,tono,(Vector3.UP-lado*t*.89).normalized(),true)


func arbol(familia: int, variante: int) -> ArrayMesh:
	rng.seed = 501+variante*31+familia
	var g := Geo.new()
	var h: float = [8.1,11.5,5.6,8.6,1.65][familia]
	var r: float = [3.68,2.49,2.13,3.24,1.26][familia]
	var grosor: float = [.29,.19,.145,.32,.065][familia]
	var copa: Color = [Color("4c5833"),Color("475333"),Color("5c6b3c"),Color("665d3e"),Color("566634")][familia]
	var madera := Color("554638") if familia!=1 else Color("796958")
	var desvio := Vector3.RIGHT.rotated(Vector3.UP,TAU*rng.randf())*rng.randf_range(.15,.92)
	var a := Vector3.DOWN*.24
	for i in 4:
		var b := Vector3.UP*(h*(i+1)*.235)+desvio*(i+1)*.25
		g.vara(a,b,grosor*(1.28-i*.29),grosor*(.99-i*.29),madera,7)
		a = b
	var cantidad: int = [15,13,9,12,6][familia]
	for i in cantidad:
		var t := float(i)/cantidad
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4+rng.randf_range(-.32,.32))
		var pie := (Vector3.UP*h+desvio)*(.32+t*.48)
		var ramal := dir*r*sqrt(1.0-t)*rng.randf_range(.56,1.14)
		var punta := pie+ramal+Vector3.UP*h*rng.randf_range(.14,.265)
		var medio := pie.lerp(punta,.58)-Vector3.UP*.23
		g.vara(pie,medio,grosor*.42,grosor*.25,madera)
		g.vara(medio,punta,grosor*.25,.018,madera)
		g.vara(medio,punta+dir.rotated(Vector3.UP,1.42)*r*.25,grosor*.17,.012,madera,4)
		if familia==3 and rng.randf()<.61:
			continue
		var color := copa * (.66+t*.52)
		_ramillete(g,punta,r*rng.randf_range(.33,.59),color)
	return g.malla()


func sotobosque(tipo: int) -> ArrayMesh:
	var g := Geo.new()
	rng.seed = tipo+32
	if tipo==4:
		for i in 3:
			var p := Vector3(rng.randf_range(-.28,.28),-.12,rng.randf_range(-.28,.28))
			var radio := rng.randf_range(.15,.39)
			var cima := p+Vector3(.056,radio,.04)
			g.vara(p,cima,radio,radio*.58,Color("71695b"),6)
			g.vara(cima,cima+Vector3.UP*.065,radio*.58,0,Color("91886d"),6)
	elif tipo==5:
		g.vara(Vector3(-.45,0,0),Vector3(.4,.05,.14),.04,.016,Color("665138"))
		for i in 12:
			var p := Vector3(rng.randfn(0,.4),.035,rng.randfn(0,.33))
			var v := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*.11
			var w := v.cross(Vector3.UP)*.55
			g.cara(p-v,p-w,p+v,p+w,Color("94763d")*rng.randf_range(.6,1.3),Vector3.UP)
	else:
		for i in (28 if tipo<2 else 11):
			var p := Vector3(rng.randfn(0,.26),-.07,rng.randfn(0,.26))
			var v := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
			var ancho := v.cross(Vector3.UP)*rng.randf_range(.036,.097)
			var alto := rng.randf_range(.21,.5)*(1.5 if tipo==1 else 1.)
			var cima := p+Vector3.UP*alto+v*.17
			var color := Color("747f45") if tipo==0 else Color("9a9458")
			if tipo==2:
				color = Color("56652f")
			if tipo==3:
				p = Vector3.DOWN*.06
				cima = v*.6+Vector3.UP*rng.randf_range(.24,.5)
				color = Color("506330")
				for j in range(2,7):
					var centro := p.lerp(cima,j*.14)
					g.cara(centro,centro-ancho*2.,centro+v*.13,centro+ancho*2.,color,Vector3.UP)
			g.cara(p-ancho,p+ancho,cima,cima,color*rng.randf_range(.67,1.28),Vector3.UP)
			if tipo==2:
				var flor := Color("e0dabb") if i%4 else Color("dfb73e")
				var w := .069
				g.cara(cima-Vector3.RIGHT*w,cima-Vector3.BACK*w,cima+Vector3.RIGHT*w,cima+Vector3.BACK*w,flor,Vector3.UP)
	return g.malla()
