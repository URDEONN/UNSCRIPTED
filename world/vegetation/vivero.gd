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
	imagen.generate_mipmaps()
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
		var tono := color * rng.randf_range(.82, 1.16)
		var n := (Vector3.UP - lado * t * .89).normalized()
		_follaje_curvo(g, c, v, u, n, tam, tono)


func _follaje_curvo(g: Geo, centro: Vector3, ancho: Vector3, alto: Vector3,
		normal: Vector3, tam: float, tono: Color) -> void:
	# Cuatro facetas mantienen la silueta de cada ramillete y difuminan el plano al acercarse.
	var base := g.puntos.size()
	var bordes := [-ancho-alto, ancho-alto*.90, ancho*.91+alto, -ancho*.86+alto*.94]
	var uvs := [Vector2(0,1), Vector2.ONE, Vector2(1,0), Vector2.ZERO]
	for j in 4:
		var borde: Vector3 = bordes[j]
		g.puntos.append(centro + borde)
		g.tonos.append(tono * (.87 if j < 2 else 1.02))
		g.normales.append((normal + borde.normalized() * .38).normalized())
		g.uv.append(uvs[j])
	g.puntos.append(centro + normal * (tam * .22))
	g.tonos.append(tono)
	g.normales.append(normal)
	g.uv.append(Vector2(.5,.5))
	for j in 4:
		g.indices.append_array(PackedInt32Array([base+j, base+(j+1)%4, base+4]))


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

const ESPECIES_ORDEN: Array[String] = [
	"quillay", "peumo", "boldo", "maiten", "espino", "alamo",
	"sauce", "pino", "cipres", "arrayan", "canelo", "araucaria"
]
const COPAS_ORDEN: Array[String] = ["estandar", "abierta", "columnar", "llorona", "compacta"]
const EDADES_ORDEN: Array[String] = ["joven", "maduro", "viejo"]

const ESPECIES: Dictionary = {
	"quillay": {"nombre": "Quillay", "h": 8.4, "r": 3.3, "grosor": 0.28, "copa": Color("546336"), "madera": Color("544334"), "forma": "redonda", "ramas": 14},
	"peumo": {"nombre": "Peumo", "h": 7.8, "r": 3.5, "grosor": 0.30, "copa": Color("3f532c"), "madera": Color("4a3c2f"), "forma": "amplia", "ramas": 15},
	"boldo": {"nombre": "Boldo", "h": 6.2, "r": 2.8, "grosor": 0.24, "copa": Color("5d6945"), "madera": Color("5a4a3a"), "forma": "bifurcada", "ramas": 12},
	"maiten": {"nombre": "Maitén", "h": 8.8, "r": 3.1, "grosor": 0.24, "copa": Color("647341"), "madera": Color("5e5140"), "forma": "semicolgante", "ramas": 14},
	"espino": {"nombre": "Espino", "h": 5.5, "r": 3.6, "grosor": 0.25, "copa": Color("6b6339"), "madera": Color("46372a"), "forma": "parasol", "ramas": 11},
	"alamo": {"nombre": "Álamo", "h": 12.6, "r": 1.65, "grosor": 0.22, "copa": Color("6c7c42"), "madera": Color("827564"), "forma": "columnar", "ramas": 16},
	"sauce": {"nombre": "Sauce", "h": 8.2, "r": 3.4, "grosor": 0.28, "copa": Color("728246"), "madera": Color("5c4b39"), "forma": "llorona", "ramas": 14},
	"pino": {"nombre": "Pino", "h": 12.0, "r": 2.9, "grosor": 0.26, "copa": Color("364a2e"), "madera": Color("634332"), "forma": "pisos", "ramas": 16},
	"cipres": {"nombre": "Ciprés", "h": 11.4, "r": 1.35, "grosor": 0.20, "copa": Color("34462f"), "madera": Color("524234"), "forma": "llama", "ramas": 18},
	"arrayan": {"nombre": "Arrayán", "h": 6.6, "r": 2.7, "grosor": 0.17, "copa": Color("4f6a34"), "madera": Color("a85c38"), "forma": "multitronco", "ramas": 11},
	"canelo": {"nombre": "Canelo", "h": 9.4, "r": 2.9, "grosor": 0.24, "copa": Color("476233"), "madera": Color("6c6356"), "forma": "piramidal", "ramas": 15},
	"araucaria": {"nombre": "Araucaria", "h": 13.0, "r": 3.2, "grosor": 0.34, "copa": Color("364c30"), "madera": Color("4d433b"), "forma": "candelabro", "ramas": 12},
}

static func nombre_especie(especie: String) -> String:
	if ESPECIES.has(especie):
		return str(ESPECIES[especie].nombre)
	return "Quillay"

func arbol_especie(especie: String, semilla: int = 0, copa_modo: String = "estandar", edad: String = "maduro") -> ArrayMesh:
	var esp_k := especie if ESPECIES.has(especie) else "quillay"
	var cfg: Dictionary = ESPECIES[esp_k]
	var c_modo := copa_modo if copa_modo in COPAS_ORDEN else "estandar"
	var ed := edad if edad in EDADES_ORDEN else "maduro"
	rng.seed = absi(esp_k.hash()) + semilla * 97 + c_modo.hash() % 31 + 13
	var g := Geo.new()
	var esc_h := 0.65 if ed == "joven" else (1.14 if ed == "viejo" else 1.0)
	var esc_r := 0.72 if ed == "joven" else (1.22 if ed == "viejo" else 1.0)
	var esc_g := 0.68 if ed == "joven" else (1.28 if ed == "viejo" else 1.0)
	var mult_copa_r := 1.0
	match c_modo:
		"abierta": mult_copa_r = 1.24
		"columnar": mult_copa_r = 0.62
		"compacta": mult_copa_r = 0.80
		"llorona": mult_copa_r = 1.12
	var h: float = float(cfg.h) * esc_h
	var r: float = float(cfg.r) * esc_r * mult_copa_r
	var grosor: float = float(cfg.grosor) * esc_g
	var copa_col: Color = cfg.copa
	var madera: Color = cfg.madera
	var forma: String = str(cfg.forma)
	var cant_base: int = int(cfg.ramas)
	var cantidad: int = maxi(6, int(round(float(cant_base) * (0.72 if ed == "joven" else (1.18 if ed == "viejo" else 1.0)))))
	if forma == "multitronco":
		var n_tr := 3
		for ti in n_tr:
			var ang_t := TAU * float(ti) / float(n_tr) + rng.randf_range(-0.35, 0.35)
			var inclin := Vector3.RIGHT.rotated(Vector3.UP, ang_t) * rng.randf_range(0.55, 1.05)
			var ht := h * rng.randf_range(0.76, 1.02)
			var a_t := Vector3.DOWN * 0.18 + Vector3.RIGHT.rotated(Vector3.UP, ang_t) * 0.14
			for si in 4:
				var tf := float(si + 1) / 4.0
				var b_t := Vector3.UP * ht * tf + inclin * sin(tf * 1.4) + Vector3.RIGHT.rotated(Vector3.UP, ang_t + 1.2) * (0.18 * sin(tf * PI))
				g.vara(a_t, b_t, grosor * (1.15 - tf * 0.65), grosor * (0.95 - tf * 0.65), madera, 6)
				a_t = b_t
			for ri in 4:
				var dir_r := Vector3.RIGHT.rotated(Vector3.UP, ang_t + ri * 1.55 + rng.randf_range(-0.3, 0.3))
				var pie_r := a_t - Vector3.UP * rng.randf_range(0.2, 1.4)
				var punta_r := pie_r + dir_r * r * rng.randf_range(0.42, 0.72) + Vector3.UP * rng.randf_range(0.45, 1.1)
				g.vara(pie_r, punta_r, grosor * 0.38, 0.02, madera, 5)
				_ramillete(g, punta_r, r * rng.randf_range(0.32, 0.46), copa_col * rng.randf_range(0.82, 1.12))
		return g.malla()
	var desvio_mag := 0.16 if forma in ["columnar", "llama", "pino", "araucaria"] else 0.65
	var desvio := Vector3.RIGHT.rotated(Vector3.UP, TAU * rng.randf()) * rng.randf_range(0.08, desvio_mag)
	var alto_tronco := h * (0.92 if forma == "araucaria" else (0.78 if forma in ["pino", "alamo", "llama"] else 0.72))
	var a := Vector3.DOWN * 0.24
	for i in 4:
		var tf := float(i + 1) / 4.0
		var b := Vector3.UP * (alto_tronco * tf) + desvio * tf
		g.vara(a, b, grosor * (1.28 - i * 0.26), grosor * (1.02 - i * 0.26), madera, 7)
		a = b
	if forma == "candelabro":
		# Araucaria: tronco desnudo en 65% inferior y brazos curvados hacia arriba en pisos.
		for piso in 3:
			var t_p := float(piso) / 2.0
			var y_p := h * (0.64 + t_p * 0.26)
			var n_br := 6 - piso
			var rad_p := r * (1.0 - t_p * 0.28)
			for bi in n_br:
				var ang_b := TAU * float(bi) / float(n_br) + float(piso) * 0.55 + rng.randf_range(-0.14, 0.14)
				var dir_b := Vector3.RIGHT.rotated(Vector3.UP, ang_b)
				var pie_b := Vector3.UP * y_p + desvio * (y_p / maxf(1.0, alto_tronco))
				var codo_b := pie_b + dir_b * (rad_p * 0.68) - Vector3.UP * (0.28 - t_p * 0.18)
				var punta_b := pie_b + dir_b * rad_p + Vector3.UP * (0.75 + t_p * 0.25)
				g.vara(pie_b, codo_b, grosor * 0.30, grosor * 0.18, madera, 5)
				g.vara(codo_b, punta_b, grosor * 0.18, 0.04, madera, 4)
				_ramillete(g, punta_b, rad_p * rng.randf_range(0.32, 0.42), copa_col * (0.76 + t_p * 0.26))
		_ramillete(g, Vector3.UP * (h * 0.96) + desvio, r * 0.42, copa_col * 1.06)
		return g.malla()
	if forma in ["pisos", "piramidal"]:
		var n_pisos := 5 if forma == "pisos" else 4
		for p_i in n_pisos:
			var t_p := float(p_i) / maxf(1.0, float(n_pisos - 1))
			var y_p := h * (0.28 + t_p * 0.60)
			var n_br := maxi(3, 5 - int(p_i / 2))
			var rad_p := r * (1.08 - t_p * 0.72)
			for bi in n_br:
				var ang_b := TAU * float(bi) / float(n_br) + float(p_i) * 0.68 + rng.randf_range(-0.22, 0.22)
				var dir_b := Vector3.RIGHT.rotated(Vector3.UP, ang_b)
				var pie_b := Vector3.UP * y_p + desvio * (y_p / maxf(1.0, alto_tronco))
				var caida := -0.35 if (forma == "pisos" or c_modo == "llorona") else 0.15
				var punta_b := pie_b + dir_b * rad_p + Vector3.UP * caida
				g.vara(pie_b, punta_b, grosor * 0.26 * (1.0 - t_p * 0.4), 0.025, madera, 4)
				_ramillete(g, punta_b, maxf(0.68, rad_p * rng.randf_range(0.45, 0.62)), copa_col * (0.70 + t_p * 0.44))
		_ramillete(g, Vector3.UP * (h * 0.94) + desvio, maxf(0.75, r * 0.34), copa_col * 1.08)
		return g.malla()
	for i in cantidad:
		var t := float(i) / float(cantidad)
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + rng.randf_range(-0.32, 0.32))
		var t_pie := 0.24 + t * 0.54
		if forma == "parasol":
			t_pie = 0.48 + t * 0.22
		elif forma in ["columnar", "llama"]:
			t_pie = 0.16 + t * 0.68
		var pie := (Vector3.UP * h + desvio) * t_pie
		var perfil_r := sqrt(maxf(0.08, 1.0 - t))
		if forma == "llama":
			perfil_r = sin(clampf(t, 0.06, 0.96) * PI) * 0.85 + 0.15
		elif forma == "columnar":
			perfil_r = 0.65 + 0.35 * sin(clampf(t, 0.08, 0.94) * PI)
		var ramal := dir * r * perfil_r * rng.randf_range(0.64, 1.12)
		var elev := h * rng.randf_range(0.10, 0.24)
		if forma == "llorona" or c_modo == "llorona":
			var medio_l := pie + ramal * 0.62 + Vector3.UP * h * 0.09
			var punta_l := medio_l + ramal * 0.38 - Vector3.UP * h * rng.randf_range(0.24, 0.36)
			g.vara(pie, medio_l, grosor * 0.34, grosor * 0.16, madera, 4)
			g.vara(medio_l, punta_l, grosor * 0.16, 0.016, madera, 4)
			_ramillete(g, medio_l, r * rng.randf_range(0.30, 0.42), copa_col * (0.72 + t * 0.40))
			_ramillete(g, punta_l, r * rng.randf_range(0.28, 0.42), copa_col * (0.78 + t * 0.38))
			continue
		if forma == "semicolgante":
			elev = h * rng.randf_range(-0.04, 0.14)
		elif forma == "parasol":
			elev = h * rng.randf_range(0.08, 0.18)
		elif forma in ["columnar", "llama"]:
			elev = h * rng.randf_range(0.16, 0.28)
		var punta := pie + ramal + Vector3.UP * elev
		var medio := pie.lerp(punta, 0.56) - Vector3.UP * (0.18 if forma != "columnar" else 0.0)
		g.vara(pie, medio, grosor * 0.38, grosor * 0.22, madera, 5)
		g.vara(medio, punta, grosor * 0.22, 0.018, madera, 4)
		var color := copa_col * (0.68 + t * 0.48)
		var tam_ram := r * (rng.randf_range(0.45, 0.68) if forma in ["columnar", "llama"] else rng.randf_range(0.34, 0.52))
		_ramillete(g, punta, tam_ram, color)
	return g.malla()
