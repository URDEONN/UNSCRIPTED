extends RefCounted
## Recetas comunes a la calle jugable, las pruebas y las fotografías.
const C = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const NOMBRES := ["Vivienda social", "Pareada de un piso", "Pareada de dos pisos",
	"Ampliación progresiva", "Casa de campo", "Cabaña con garaje", "Casa moderna",
	"Casa de ladrillo", "Casa en L con piscina", "Casa irregular con planta parcial"]
const TECHOS := ["dos_aguas","fronton","dos_aguas","una_pendiente","cuatro_aguas",
	"mansarda","plano","cuatro_aguas","fronton","dos_aguas"]
const MUROS := ["estuco","ladrillo","siding","madera","estuco","madera","hormigon","ladrillo","piedra","siding"]

static func casa(c: C, i: int, p := Vector3.ZERO, giro := 0.0, con_cercos := true) -> Dictionary:
	if c.has_method("agrupar_vista"):
		c.call("agrupar_vista",true)
	c.aplicar_paleta(["economica","familiar","suburbana","sur_chile","cabana_rural","cabana_rural","moderna","familiar","suburbana","moderna"][i])
	c.nueva_parcela_rect(p, 24, 24, giro, NOMBRES[i])
	c.doc.id = "calle_%02d" % (i+1)
	var x := float([3,4,4,4,6,4,5,5,4,4][i])
	var z := float([3,3,3,4,3,4,4,4,3,4][i])
	var doble := i in [2,6,9]
	var ala := i in [3,5,7,8,9]
	c.crear_habitacion_rect(Vector2(-x,-z),Vector2(x,z),"living","madera",0)
	if ala:
		c.crear_habitacion_rect(Vector2(x,-z),Vector2(x+4,z+2 if i in [7,8] else z-2),"garaje" if i == 5 else "dormitorio","hormigon",0)
	if doble:
		c.agregar_planta(false)
		c.crear_habitacion_rect(Vector2(-x,-z),Vector2(x-2 if i==6 else x,z),"dormitorio","piso_flotante",1)
		c.agregar_escalera("recta",Vector2(-1,0),0,0,1,3.2)
	if i in [1,2]:
		for nivel in c.doc.plantas.size():
			c.crear_habitacion_rect(Vector2(-9,-z),Vector2(-x,z),"living" if nivel==0 else "dormitorio","madera",nivel)
		if doble:
			c.agregar_escalera("recta",Vector2(-7,0),0,0,1,3.2)
	# Mantener libre el recorrido longitudinal de las escaleras.
	if doble:
		c.crear_habitacion_rect(Vector2(0.5,-z),Vector2(x,-0.5),"bano","ceramica",0)
		c.crear_habitacion_rect(Vector2(0.5,-z),Vector2(x-2 if i==6 else x,0),"dormitorio","piso_flotante",1)
	else:
		c.crear_habitacion_rect(Vector2(-x,-z),Vector2(x-2,-0.25),"dormitorio","piso_flotante",0)
		c.crear_habitacion_rect(Vector2(x-2,-z),Vector2(x,-0.25),"bano","ceramica",0)
	if i in [1,2]:
		c.crear_habitacion_rect(Vector2(-6,-z),Vector2(-x,-0.25),"bano","ceramica",0)
		if not doble:
			c.crear_habitacion_rect(Vector2(-9,-z),Vector2(-6,-0.25),"dormitorio","madera",0)
	for pl: Dictionary in c.doc.plantas:
		for hab: Dictionary in pl.habitaciones:
			if hab.categoria == "otro":
				c.configurar_habitacion(hab.id,"living","Estar y cocina","madera")
		for m: Dictionary in pl.paredes:
			var mid: Vector2 = (m.a+m.b)*0.5
			c.pintar_pared(m.id,true,MUROS[i])
			if not m.es_exterior:
				if is_equal_approx(m.a.y,m.b.y) or (is_equal_approx(mid.x,x) and ala and mid.y > -0.2 and pl.nivel==0):
					c.agregar_abertura(m.id,"puerta","interior",0.5)
				continue
			if mid.x < -x and is_equal_approx(mid.y,z):
				if pl.nivel == 0:
					c.agregar_abertura(m.id,"puerta","principal",0.24)
				c.agregar_abertura(m.id,"ventana","mediana",0.7)
			elif is_equal_approx(mid.y,z) and mid.x < x:
				if pl.nivel == 0:
					c.agregar_abertura(m.id,"puerta",["principal","vidrio","doble","corredera"][i%4],0.26)
				else:
					c.agregar_abertura(m.id,"ventana","mediana",0.26)
				c.agregar_abertura(m.id,"ventana",["mediana","grande","corredera","ventanal"][i%4],0.72)
			elif mid.x > x and mid.y > 0 and is_equal_approx(m.a.y,m.b.y):
				c.agregar_abertura(m.id,"puerta" if i==5 else "ventana","garaje" if i==5 else "grande",0.5)
			elif is_equal_approx(mid.x,-9 if i in [1,2] else -x) or is_equal_approx(mid.y,-z):
				c.agregar_abertura(m.id,"ventana","bano" if m.a.distance_to(m.b)<2.3 else "mediana",0.5)
			elif is_equal_approx(mid.x,x+4 if ala and pl.nivel==0 else x) and m.a.distance_to(m.b)>3:
				c.agregar_abertura(m.id,"ventana","pequena",0.5)
	c.generar_techo_automatico(TECHOS[i],"teja" if i in [1,4,7,8] else "zinc")
	c.agregar_elemento_exterior("arbol_nativo" if i%2 else "arbol_frutal",Vector2(-8,-7 if i in [1,2] else -2),i*0.4)
	c.agregar_elemento_exterior("farol_jardin",Vector2(-5.5,7))
	c.agregar_elemento_exterior("jardinera",Vector2(1.6,z+0.7))
	c.agregar_elemento_exterior("arbusto",Vector2(-6,5))
	if i in [0,2]:
		c.agregar_elemento_exterior("buzon",Vector2(-10,10))
	c.agregar_elemento_exterior("sendero",Vector2(-x*0.48,(z+11)/2),0,1.5,11-z)
	if i in [1,2]:
		c.agregar_elemento_exterior("sendero",Vector2(-7.8,7),0,1.3,8)
	if i == 8:
		c.agregar_elemento_exterior("piscina",Vector2(2,8))
		c.agregar_elemento_exterior("quincho",Vector2(-8,8))
	elif i in [0,1,2,5,6]:
		c.agregar_elemento_exterior("estacionamiento",Vector2(6,7))
	else:
		c.agregar_elemento_exterior("terraza",Vector2(1.5,7))
		c.agregar_elemento_exterior("banca",Vector2(-6,9),0.2)
	if con_cercos and c.doc.exterior.has("cercos") and i in [0,2,4,7,8,9]:
		var estilo := int([0,0,1,0,6,0,0,8,7,2][i])
		var extremos := [Vector2(-9 if i==2 else -4,11),Vector2(-11,11),Vector2(-11,-11),Vector2(11,-11),Vector2(11,11),Vector2(8 if i in [0,2] else 0,11)]
		for j in extremos.size()-1:
			tramo(c,extremos[j],extremos[j+1],estilo)
	if c.has_method("agrupar_vista"):
		c.call("agrupar_vista",false)
	return c.doc.duplicate(true)

static func tramo(c: C, a: Vector2, b: Vector2, estilo: int, puerta := "") -> void:
	c.call("agregar_cerco",a,b,estilo,puerta)
