extends RefCounted
## Catálogo único de modelos base (0..58). Datos puros, sin nodos ni marcas comerciales.
## Los índices 0..13 son persistentes para mantener compatibilidad con partidas previas.

const CANTIDAD_LEGACY_6 := 6
const CANTIDAD_LEGACY_14 := 14
const CANTIDAD_TIPOS := 59

const FAMILIAS := [
	"existentes","deportivos","cotidianos","todoterrenos",
	"industriales","transporte","emergencias","clasicos"
]

const FAMILIA_ETIQUETAS := {
	"existentes":"Flota base (0–13)",
	"deportivos":"Deportivos y raros",
	"cotidianos":"Automóviles cotidianos",
	"todoterrenos":"Camionetas y todoterrenos",
	"industriales":"Camiones e industriales",
	"transporte":"Transporte público",
	"emergencias":"Emergencias y servicios",
	"clasicos":"Clásicos y de lujo",
}

# Pesos de distribución del tráfico civil (normalizados al seleccionar).
# Transporte público, emergencias y vehículos extralargos/articulados no entran al pool civil.
# Referencias reales verificables para mostrar al jugador. Sólo las entradas
# cuyo `ref` corresponde a un modelo identificable; el resto conserva su
# nombre ficticio. No altera IDs, dimensiones ni compatibilidad.
const REALES := {
	14:"Nissan Skyline GT-R R34",15:"Subaru Impreza WRX STI",16:"Mitsubishi Lancer Evolution IX",
	17:"Toyota Supra MK4",18:"Mazda RX-7 FD",19:"Ford Mustang GT",
	20:"Chevrolet Corsa",21:"Toyota Yaris",22:"Suzuki Alto",23:"Hyundai Accent",25:"Kia Morning",
	26:"Toyota Hilux",27:"Ford F-150 Raptor",28:"Suzuki Jimny",29:"Mitsubishi L200",30:"Jeep Wrangler",31:"Subaru Forester",
	53:"Volkswagen Escarabajo",54:"Volkswagen Kombi",55:"Peugeot 504",56:"Porsche 911",57:"Mercedes-Benz Clase G",58:"BMW M3 E46",
}

const CATEGORIAS := {
	"existentes":"Base","deportivos":"Deportivo","cotidianos":"Cotidiano",
	"todoterrenos":"Camioneta","industriales":"Industrial","transporte":"Transporte",
	"emergencias":"Servicio","clasicos":"Clásico",
}

const PESOS_CATEGORIA := {
	"cotidianos": 0.55,
	"todoterrenos": 0.20,
	"comerciales": 0.15,
	"gama_alta": 0.06,
	"clasicos": 0.03,
	"deportivos": 0.01,
}

# Campos de cada entrada:
# id, nombre (ficticio), ref (solo desarrollo), familia, rareza_cat,
# largo, batalla, ancho (semiancho w), cintura (h), techo, radio, ejes,
# pesado, trafico, uso, precio_ref, nivel_eco,
# forma (hatch|sedan|suv|pickup|doble_cab|van|camion_caja|camion_plat|coupe|wagon|minivan|bus|articulado|dos_pisos|escarabajo|kombi|taxi|colectivo|escolar|patrulla|ambulancia|bomberos|seguridad|barredora|electrico|contenedor|cisterna|tolva|hormigonera|refrigerado|forestal|basura|grua|portavehiculos),
# frente (horizontal|panal|vertical|deportiva|industrial|clasica|bus),
# optica (rect|redonda|fina|doble|apilada),
# llanta (acero|aleacion|deportiva|industrial),
# aleron (ninguno|lip|alto|aro|rally),
# parachoques (estandar|bicolor|deportivo|reforzado|cromo|industrial),
# paleta (civil|carga|bus|clasico|deportivo|fija|servicio|policia|bomberos|ambulancia|escolar|taxi),
# accesorios (Array de claves compatibles: barras, scoop, toma_capo, repuesto, antivuelco, baliza_rb, baliza_ambar, letrero, snorkel, faldones)
# color_base (Color por defecto sin tinte)

static func _e(
	id: int, nombre: String, ref_dev: String, familia: String, rareza_cat: String,
	largo: float, batalla: float, w: float, h: float, techo: float, radio: float,
	ejes: int, pesado: bool, trafico: bool, uso: String, precio_ref: int, nivel_eco: int,
	forma: String, frente: String, optica: String, llanta: String, aleron: String,
	parachoques: String, paleta: String, accesorios: Array, color_base: Color,
	opciones := {}
) -> Dictionary:
	var d := {
		"id": id,
		"nombre": nombre,
		"ref": ref_dev,
		"real": "",
		"familia": familia,
		"rareza_cat": rareza_cat,
		"largo": largo,
		"batalla": batalla,
		"w": w,
		"h": h,
		"techo": techo,
		"radio": radio,
		"ejes": ejes,
		"pesado": pesado,
		"trafico": trafico,
		"uso": uso,
		"precio_ref": precio_ref,
		"nivel_eco": nivel_eco,
		"forma": forma,
		"frente": frente,
		"optica": optica,
		"llanta": llanta,
		"aleron": aleron,
		"parachoques": parachoques,
		"paleta": paleta,
		"accesorios": accesorios,
		"color_base": color_base,
		"frente_z": opciones.get("frente_z", -largo*.32),
		"atras_z": opciones.get("atras_z", largo*.38),
		"suspension": opciones.get("suspension", 0.0),
		"cabina": opciones.get("cabina", "frontal"),
		"servicio": opciones.get("servicio", ""),
		"peso_modelo": opciones.get("peso_modelo", 1.0),
		"max_vel_factor": opciones.get("vel", 0.79 if pesado else 1.0),
		"freno_base": opciones.get("freno", 3.4 if pesado else 4.4),
		"acel_base": opciones.get("acel", 1.18 if pesado else 2.1),
		"anio_min": opciones.get("anio_min", 2002),
		"anio_max": opciones.get("anio_max", 2024),
	}
	return d

const PESOS_MODELO := {
	# Particulares cotidianos chilenos (predominan claramente)
	0: 3.2, 1: 3.6, 2: 2.8, 6: 3.4, 7: 1.4, 9: 1.2,
	20: 2.8, 21: 4.5, 22: 2.6, 23: 4.2, 24: 3.5, 25: 3.2,
	28: 0.9, 30: 0.4, 31: 1.5,
	# Clásicos y lujo (poco frecuentes)
	53: 0.45, 54: 0.35, 55: 0.40, 57: 0.18,
	# Deportivos (raros)
	8: 1.2, 14: 0.35, 15: 0.65, 16: 0.45, 17: 0.25, 18: 0.22, 19: 0.40, 56: 0.18, 58: 0.45,
	# Pickups y comerciales
	3: 2.0, 4: 2.8, 10: 2.6, 26: 4.2, 27: 0.45, 29: 3.6,
	# Camiones
	5: 2.8, 12: 2.2, 32: 0.6, 33: 1.4, 34: 2.0, 35: 1.1, 36: 2.6, 37: 0.7, 39: 0.8, 40: 0.4,
	# Buses
	13: 2.4, 41: 3.2, 42: 1.8, 43: 0.8, 44: 1.0,
}

static var _cache: Array[Dictionary] = []

static func todos() -> Array[Dictionary]:
	if not _cache.is_empty():
		return _cache
	var c: Array[Dictionary] = []
	# ── 0..13 · Modelos persistentes existentes (mejorados en geometría) ──
	c.append(_e(0,"Compacto","Compacto base","existentes","cotidianos",
		3.96,2.48,.86,.91,1.47,.32,2,false,true,"particular",9500,1,"hatch","horizontal","rect","acero","ninguno","bicolor","civil",[],Color("922c29"),{"frente_z":-1.04,"atras_z":1.75}))
	c.append(_e(1,"Sedán","Sedán base","existentes","cotidianos",
		4.68,2.76,.92,.92,1.49,.33,2,false,true,"particular",14500,2,"sedan","horizontal","rect","aleacion","ninguno","estandar","civil",[],Color("d8d8d3"),{"frente_z":-1.25,"atras_z":1.66}))
	c.append(_e(2,"SUV","SUV base","existentes","todoterrenos",
		4.75,2.81,.98,1.08,1.78,.37,2,false,true,"particular",26000,3,"suv","panal","rect","aleacion","ninguno","bicolor","civil",["barras"],Color("505762"),{"frente_z":-1.33,"atras_z":2.09,"suspension":0.04}))
	c.append(_e(3,"Pickup","Pickup base","existentes","todoterrenos",
		5.36,3.21,1.00,1.12,1.80,.39,2,false,true,"utilitario",23000,2,"pickup","horizontal","rect","acero","ninguno","bicolor","civil",[],Color("93492f"),{"frente_z":-1.38,"atras_z":.72,"suspension":0.05}))
	c.append(_e(4,"Furgoneta","Furgoneta base","existentes","comerciales",
		5.88,3.45,1.04,1.17,2.28,.39,2,false,true,"comercial",24000,2,"van","industrial","rect","acero","ninguno","industrial","carga",[],Color("dad9ce"),{"frente_z":-2.21,"atras_z":-.42}))
	c.append(_e(5,"Camión","Camión caja base","existentes","comerciales",
		8.64,5.15,1.19,1.45,2.68,.51,3,true,true,"comercial",68000,3,"camion_caja","industrial","rect","industrial","ninguno","industrial","carga",[],Color("edede9"),{"frente_z":-4.13,"atras_z":-2.18,"cabina":"frontal"}))
	c.append(_e(6,"Hatchback","Hatchback 5p","existentes","cotidianos",
		4.22,2.58,.88,.93,1.50,.32,2,false,true,"particular",11500,1,"hatch","panal","fina","aleacion","lip","bicolor","civil",[],Color("476478"),{"frente_z":-1.08,"atras_z":1.92}))
	c.append(_e(7,"Familiar","Station wagon","existentes","cotidianos",
		4.86,2.82,.92,.94,1.54,.33,2,false,true,"particular",16500,2,"wagon","horizontal","rect","aleacion","ninguno","estandar","civil",["barras"],Color("556756"),{"frente_z":-1.22,"atras_z":2.14}))
	c.append(_e(8,"Coupé","Coupé compacto","existentes","gama_alta",
		4.48,2.68,.94,.84,1.32,.34,2,false,true,"particular",29000,3,"coupe","deportiva","fina","deportiva","lip","deportivo","deportivo",[],Color("8b322e"),{"frente_z":-1.10,"atras_z":1.64,"vel":1.04,"freno":4.7,"acel":2.45}))
	c.append(_e(9,"Minivan","Monovolumen familiar","existentes","cotidianos",
		5.08,3.05,.99,1.04,1.84,.35,2,false,true,"particular",22000,2,"minivan","horizontal","rect","aleacion","ninguno","estandar","civil",["barras"],Color("c4b9a4"),{"frente_z":-1.88,"atras_z":2.26}))
	c.append(_e(10,"Pickup doble cabina","Pickup 4p base","existentes","todoterrenos",
		5.64,3.42,1.02,1.14,1.84,.40,2,false,true,"utilitario",28500,3,"doble_cab","horizontal","rect","aleacion","ninguno","bicolor","civil",["antivuelco"],Color("6f4834"),{"frente_z":-1.35,"atras_z":1.12,"suspension":0.05}))
	c.append(_e(11,"Taxi","Taxi básico","existentes","comerciales",
		4.68,2.76,.92,.92,1.49,.33,2,false,false,"publico",14000,2,"taxi","horizontal","rect","acero","ninguno","estandar","taxi",["letrero"],Color("1f2226"),{"frente_z":-1.25,"atras_z":1.66,"servicio":"taxi"}))
	c.append(_e(12,"Camión plataforma","Plataforma base","existentes","comerciales",
		8.40,4.95,1.19,1.42,2.64,.50,3,true,true,"comercial",64000,3,"camion_plat","industrial","rect","industrial","ninguno","industrial","carga",[],Color("d5d6d0"),{"frente_z":-4.02,"atras_z":-2.06,"cabina":"frontal"}))
	c.append(_e(13,"Microbús urbano","Microbús regional","existentes","comerciales",
		8.60,4.85,1.16,1.24,2.82,.47,2,true,false,"publico",95000,3,"bus","bus","rect","industrial","ninguno","industrial","bus",["letrero"],Color("a63632"),{"servicio":"bus_urbano"}))

	# ── A. Deportivos y vehículos raros (14..19) ──
	c.append(_e(14,"Kurogane R-34","ref. Skyline GT-R R34","deportivos","deportivos",
		4.60,2.67,.95,.84,1.34,.34,2,false,true,"particular",58000,4,"coupe","deportiva","rect","deportiva","alto","deportivo","deportivo",["faldones"],Color("2e527a"),{"frente_z":-1.02,"atras_z":1.58,"vel":1.08,"freno":5.0,"acel":2.75,"anio_min":1998,"anio_max":2002}))
	c.append(_e(15,"Boreas ST-05","ref. Impreza WRX STI 2005","deportivos","deportivos",
		4.46,2.54,.92,.88,1.42,.33,2,false,true,"particular",42000,3,"sedan","deportiva","rect","deportiva","rally","deportivo","deportivo",["scoop","faldones"],Color("2d4f82"),{"frente_z":-1.08,"atras_z":1.55,"vel":1.07,"freno":4.9,"acel":2.70,"anio_min":2004,"anio_max":2007}))
	c.append(_e(16,"Kestrel IX","ref. Lancer Evolution IX","deportivos","deportivos",
		4.49,2.62,.93,.87,1.43,.33,2,false,true,"particular",44000,3,"sedan","panal","fina","deportiva","alto","deportivo","deportivo",["toma_capo","faldones"],Color("8f302c"),{"frente_z":-1.10,"atras_z":1.58,"vel":1.07,"freno":4.9,"acel":2.70,"anio_min":2005,"anio_max":2007}))
	c.append(_e(17,"Solstice MK4","ref. Supra MK4","deportivos","deportivos",
		4.52,2.55,.97,.80,1.27,.34,2,false,true,"particular",66000,4,"coupe","deportiva","fina","deportiva","aro","deportivo","deportivo",["faldones"],Color("a8432b"),{"frente_z":-.90,"atras_z":1.72,"vel":1.09,"freno":5.0,"acel":2.80,"anio_min":1994,"anio_max":2002}))
	c.append(_e(18,"Kaze RX","ref. RX-7 FD","deportivos","deportivos",
		4.29,2.43,.94,.77,1.23,.33,2,false,true,"particular",54000,4,"coupe","deportiva","fina","deportiva","lip","deportivo","deportivo",["faldones"],Color("c29736"),{"frente_z":-.86,"atras_z":1.52,"vel":1.08,"freno":5.0,"acel":2.72,"anio_min":1993,"anio_max":2002}))
	c.append(_e(19,"Stallion GT","ref. Mustang GT 2015","deportivos","deportivos",
		4.78,2.72,.98,.86,1.38,.36,2,false,true,"particular",49000,4,"coupe","panal","fina","deportiva","lip","deportivo","deportivo",["faldones"],Color("7a292a"),{"frente_z":-.96,"atras_z":1.78,"vel":1.07,"freno":4.8,"acel":2.68,"anio_min":2015,"anio_max":2022}))

	# ── B. Automóviles cotidianos (20..25) ──
	c.append(_e(20,"Brisa Compact","ref. Chevrolet Corsa","cotidianos","cotidianos",
		3.84,2.45,.85,.90,1.44,.30,2,false,true,"particular",6200,1,"hatch","horizontal","rect","acero","ninguno","bicolor","civil",[],Color("c7cbd0"),{"frente_z":-.98,"atras_z":1.68,"anio_min":1999,"anio_max":2010}))
	c.append(_e(21,"Lumen Sedán","ref. Toyota Yaris sedán","cotidianos","cotidianos",
		4.42,2.55,.88,.92,1.48,.31,2,false,true,"particular",11800,2,"sedan","horizontal","fina","aleacion","ninguno","estandar","civil",[],Color("d4d6d2"),{"frente_z":-1.18,"atras_z":1.54,"anio_min":2007,"anio_max":2020}))
	c.append(_e(22,"Pichón City","ref. Suzuki Alto","cotidianos","cotidianos",
		3.50,2.36,.80,.95,1.50,.28,2,false,true,"particular",5900,1,"hatch","horizontal","apilada","acero","ninguno","bicolor","civil",[],Color("a8b1b5"),{"frente_z":-.88,"atras_z":1.58,"anio_min":2008,"anio_max":2022}))
	c.append(_e(23,"Alba Compact","ref. Hyundai Accent","cotidianos","cotidianos",
		4.37,2.57,.88,.91,1.46,.31,2,false,true,"particular",10800,1,"sedan","panal","rect","aleacion","ninguno","estandar","civil",[],Color("5c6873"),{"frente_z":-1.16,"atras_z":1.52,"anio_min":2006,"anio_max":2021}))
	c.append(_e(24,"Clásico V-16","ref. Nissan V16","cotidianos","cotidianos",
		4.36,2.43,.86,.86,1.39,.30,2,false,true,"particular",4200,1,"sedan","clasica","rect","acero","ninguno","bicolor","civil",[],Color("9e3d36"),{"frente_z":-1.12,"atras_z":1.48,"anio_min":1992,"anio_max":2009}))
	c.append(_e(25,"Chispa Mini","ref. Kia Morning","cotidianos","cotidianos",
		3.60,2.40,.82,.96,1.52,.29,2,false,true,"particular",8400,1,"hatch","panal","apilada","aleacion","lip","bicolor","civil",[],Color("b98948"),{"frente_z":-.94,"atras_z":1.62,"anio_min":2011,"anio_max":2023}))

	# ── C. Camionetas y todoterrenos (26..31) ──
	c.append(_e(26,"Cordillera HT","ref. Toyota Hilux","todoterrenos","todoterrenos",
		5.32,3.09,.98,1.10,1.81,.40,2,false,true,"utilitario",27500,3,"doble_cab","horizontal","rect","aleacion","ninguno","bicolor","civil",["antivuelco","barras"],Color("d6d5cf"),{"frente_z":-1.30,"atras_z":1.05,"suspension":0.06}))
	c.append(_e(27,"Toro Wide","ref. Ford F-150 Raptor","todoterrenos","gama_alta",
		5.89,3.70,1.12,1.24,1.98,.46,2,false,true,"utilitario",58000,4,"doble_cab","panal","doble","deportiva","ninguno","reforzado","civil",["antivuelco","faldones"],Color("4b5158"),{"frente_z":-1.38,"atras_z":1.18,"suspension":0.10,"vel":1.02}))
	c.append(_e(28,"Sendero Mini 4x4","ref. Suzuki Jimny","todoterrenos","todoterrenos",
		3.65,2.25,.88,1.08,1.74,.37,2,false,true,"particular",17500,2,"suv","vertical","redonda","acero","ninguno","reforzado","civil",["repuesto","barras"],Color("5b6b4d"),{"frente_z":-.72,"atras_z":1.58,"suspension":0.08}))
	c.append(_e(29,"Cañón L2","ref. Mitsubishi L200","todoterrenos","todoterrenos",
		5.28,3.00,.97,1.09,1.78,.39,2,false,true,"utilitario",25500,2,"doble_cab","panal","fina","aleacion","ninguno","reforzado","civil",["antivuelco"],Color("7f4438"),{"frente_z":-1.28,"atras_z":1.02,"suspension":0.05}))
	c.append(_e(30,"Roca 4x4","ref. Jeep Wrangler","todoterrenos","gama_alta",
		4.33,2.46,.99,1.14,1.86,.43,2,false,true,"particular",41000,3,"suv","vertical","redonda","deportiva","ninguno","reforzado","civil",["repuesto","snorkel"],Color("6b624b"),{"frente_z":-.86,"atras_z":1.88,"suspension":0.10}))
	c.append(_e(31,"Bosque AWD","ref. Subaru Forester","todoterrenos","todoterrenos",
		4.64,2.67,.94,1.02,1.73,.36,2,false,true,"particular",25000,3,"wagon","horizontal","rect","aleacion","ninguno","bicolor","civil",["barras"],Color("355344"),{"frente_z":-1.24,"atras_z":2.05,"suspension":0.04}))

	# ── D. Camiones y vehículos industriales (32..40) ──
	c.append(_e(32,"Portacontenedor","Cabina frontal + contenedor","industriales","comerciales",
		10.80,6.40,1.22,1.46,2.85,.51,3,true,false,"comercial",112000,4,"contenedor","industrial","rect","industrial","ninguno","industrial","carga",[],Color("dce0df"),{"cabina":"frontal"}))
	c.append(_e(33,"Camión cisterna","Cabina + tanque cilíndrico","industriales","comerciales",
		8.50,4.95,1.20,1.44,2.72,.50,3,true,true,"comercial",92000,4,"cisterna","industrial","rect","industrial","ninguno","industrial","carga",[],Color("e3e5e2"),{"cabina":"frontal"}))
	c.append(_e(34,"Camión tolva","Tolva de áridos 3 ejes","industriales","comerciales",
		8.30,4.70,1.22,1.46,2.76,.52,3,true,true,"comercial",88000,3,"tolva","industrial","rect","industrial","ninguno","industrial","carga",[],Color("9e5430"),{"cabina":"frontal"}))
	c.append(_e(35,"Camión hormigonera","Trompo mezclador 3 ejes","industriales","comerciales",
		8.40,4.80,1.21,1.44,2.72,.51,3,true,true,"comercial",104000,4,"hormigonera","industrial","rect","industrial","ninguno","industrial","carga",[],Color("dcd9cc"),{"cabina":"frontal"}))
	c.append(_e(36,"Reparto refrigerado","Furgón térmico compacto","industriales","comerciales",
		7.40,4.35,1.14,1.34,2.52,.44,2,true,true,"comercial",58000,3,"refrigerado","industrial","rect","industrial","ninguno","industrial","carga",[],Color("ebece8"),{"cabina":"compacta"}))
	c.append(_e(37,"Camión forestal","Atriles y troncos de pino","industriales","comerciales",
		9.60,5.60,1.24,1.50,2.86,.53,4,true,false,"comercial",118000,4,"forestal","industrial","rect","industrial","ninguno","industrial","carga",[],Color("8e4830"),{"cabina":"convencional"}))
	c.append(_e(38,"Recolector de basura","Compactador municipal","industriales","comerciales",
		8.55,4.90,1.22,1.44,2.74,.50,3,true,false,"municipal",125000,4,"basura","industrial","rect","industrial","ninguno","industrial","servicio",["baliza_ambar"],Color("d98c2e"),{"cabina":"frontal","servicio":"aseo"}))
	c.append(_e(39,"Grúa de remolque","Plataforma con pluma y baliza","industriales","comerciales",
		7.80,4.55,1.16,1.36,2.56,.46,2,true,false,"comercial",76000,3,"grua","industrial","rect","industrial","ninguno","industrial","servicio",["baliza_ambar"],Color("c88f2d"),{"cabina":"compacta","servicio":"grua"}))
	c.append(_e(40,"Portavehículos","Camión porta-autos 2 niveles","industriales","comerciales",
		11.60,6.80,1.24,1.46,2.86,.51,4,true,false,"comercial",138000,4,"portavehiculos","industrial","rect","industrial","ninguno","industrial","carga",[],Color("4a6278"),{"cabina":"frontal"}))

	# ── E. Transporte público (41..46) ──
	c.append(_e(41,"Bus rural chileno","Bus regional interurbano","transporte","comerciales",
		9.60,5.30,1.20,1.30,3.02,.48,2,true,false,"publico",125000,3,"bus","bus","rect","industrial","ninguno","industrial","bus",["letrero","barras"],Color("2d5a82"),{"servicio":"bus_rural"}))
	c.append(_e(42,"Bus urbano eléctrico","Bus eléctrico piso bajo","transporte","comerciales",
		10.80,5.80,1.22,1.28,3.12,.48,2,true,false,"publico",240000,4,"bus","bus","fina","industrial","ninguno","industrial","bus",["letrero"],Color("b33430"),{"servicio":"bus_electrico"}))
	c.append(_e(43,"Bus urbano articulado","Articulado con fuelle","transporte","comerciales",
		14.20,8.20,1.22,1.28,3.10,.48,3,true,false,"publico",340000,4,"articulado","bus","fina","industrial","ninguno","industrial","bus",["letrero"],Color("356b58"),{"servicio":"bus_articulado"}))
	c.append(_e(44,"Bus dos pisos","Interurbano doble altura","transporte","comerciales",
		11.40,6.20,1.24,1.32,4.10,.50,3,true,false,"publico",290000,4,"dos_pisos","bus","fina","industrial","ninguno","industrial","bus",["letrero"],Color("2d4b73"),{"servicio":"bus_dos_pisos"}))
	c.append(_e(45,"Furgón escolar","Transporte escolar amarillo","transporte","comerciales",
		5.75,3.35,1.04,1.16,2.24,.38,2,false,false,"publico",26000,2,"escolar","industrial","rect","acero","ninguno","industrial","escolar",["letrero","baliza_ambar"],Color("dfa82f"),{"servicio":"escolar"}))
	c.append(_e(46,"Taxi colectivo","Colectivo chileno negro/amarillo","transporte","comerciales",
		4.62,2.72,.91,.91,1.48,.32,2,false,false,"publico",13500,2,"colectivo","horizontal","rect","acero","ninguno","estandar","taxi",["letrero"],Color("1d2024"),{"servicio":"colectivo"}))

	# ── F. Emergencias y servicios (47..52) ──
	c.append(_e(47,"Patrulla policial","Radiopatrulla ficticia","emergencias","comerciales",
		4.78,2.82,.95,.95,1.52,.35,2,false,false,"emergencia",34000,3,"patrulla","panal","fina","acero","ninguno","reforzado","policia",["baliza_rb"],Color("2d4838"),{"servicio":"policia","vel":1.06}))
	c.append(_e(48,"Ambulancia","Furgón médico alta visibilidad","emergencias","comerciales",
		6.10,3.62,1.08,1.22,2.48,.40,2,false,false,"emergencia",62000,3,"ambulancia","industrial","rect","acero","ninguno","industrial","ambulancia",["baliza_rb"],Color("f0efe9"),{"servicio":"ambulancia","vel":1.04}))
	c.append(_e(49,"Carro de bomberos","Bomba con escala y cajones","emergencias","comerciales",
		8.50,4.85,1.22,1.46,2.88,.50,3,true,false,"emergencia",180000,4,"bomberos","industrial","rect","industrial","ninguno","reforzado","bomberos",["baliza_rb"],Color("a32824"),{"cabina":"frontal","servicio":"bomberos"}))
	c.append(_e(50,"Seguridad municipal","Camioneta patrulla municipal","emergencias","comerciales",
		5.42,3.18,.99,1.10,1.82,.40,2,false,false,"municipal",32000,2,"seguridad","horizontal","rect","aleacion","ninguno","reforzado","servicio",["baliza_ambar","antivuelco"],Color("e8e7e1"),{"servicio":"seguridad"}))
	c.append(_e(51,"Barredora urbana","Compacta con cepillos frontales","emergencias","comerciales",
		4.95,2.70,1.06,1.18,2.35,.34,2,false,false,"municipal",86000,3,"barredora","industrial","rect","industrial","ninguno","industrial","servicio",["baliza_ambar"],Color("d9a336"),{"servicio":"aseo"}))
	c.append(_e(52,"Mantenimiento eléctrico","Camión canasta aérea","emergencias","comerciales",
		7.60,4.45,1.14,1.34,2.54,.44,2,true,false,"municipal",96000,3,"electrico","industrial","rect","industrial","ninguno","industrial","servicio",["baliza_ambar"],Color("e2e1da"),{"cabina":"compacta","servicio":"electrico"}))

	# ── G. Clásicos y de lujo (53..58) ──
	c.append(_e(53,"Escarabajo clásico","ref. VW Escarabajo","clasicos","clasicos",
		4.06,2.40,.84,.88,1.50,.32,2,false,true,"particular",12000,2,"escarabajo","clasica","redonda","acero","ninguno","cromo","clasico",[],Color("7a9488"),{"anio_min":1964,"anio_max":1982}))
	c.append(_e(54,"Furgón clásico","ref. VW Kombi","clasicos","clasicos",
		4.32,2.40,.92,1.12,1.96,.34,2,false,true,"particular",16000,2,"kombi","clasica","redonda","acero","ninguno","cromo","clasico",["barras"],Color("5c7c87"),{"anio_min":1965,"anio_max":1985}))
	c.append(_e(55,"Berlina 504","ref. Peugeot 504","clasicos","clasicos",
		4.49,2.74,.89,.89,1.46,.32,2,false,true,"particular",9500,2,"sedan","clasica","doble","acero","ninguno","cromo","clasico",[],Color("b9aa8d"),{"frente_z":-1.18,"atras_z":1.58,"anio_min":1972,"anio_max":1986}))
	c.append(_e(56,"Carrera 91","ref. Porsche 911","clasicos","gama_alta",
		4.42,2.35,.94,.80,1.30,.34,2,false,true,"particular",78000,5,"coupe","clasica","redonda","deportiva","lip","deportivo","deportivo",[],Color("9e342d"),{"frente_z":-.88,"atras_z":1.56,"vel":1.08,"freno":5.0,"acel":2.75,"anio_min":1989,"anio_max":2018}))
	c.append(_e(57,"Monarca G","ref. Mercedes Clase G","clasicos","gama_alta",
		4.72,2.85,1.04,1.22,1.96,.42,2,false,true,"particular",96000,5,"suv","vertical","redonda","deportiva","ninguno","reforzado","civil",["repuesto"],Color("2e3338"),{"frente_z":-.96,"atras_z":2.12,"suspension":0.08,"anio_min":1998,"anio_max":2024}))
	c.append(_e(58,"Bávaro M3","ref. BMW M3 E46","clasicos","gama_alta",
		4.49,2.73,.94,.84,1.37,.34,2,false,true,"particular",46000,4,"coupe","doble","doble","deportiva","lip","deportivo","deportivo",["faldones"],Color("6b7c8a"),{"frente_z":-1.06,"atras_z":1.58,"vel":1.07,"freno":4.9,"acel":2.65,"anio_min":2001,"anio_max":2006}))

	for d: Dictionary in c:
		d["real"] = str(REALES.get(d.id,""))
		if PESOS_MODELO.has(d.id):
			d["peso_modelo"] = float(PESOS_MODELO[d.id])
	_cache = c
	return _cache

static func obtener(id: int) -> Dictionary:
	var lista := todos()
	return lista[clampi(id,0,lista.size()-1)]

static func por_familia(familia: String) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	for d: Dictionary in todos():
		if familia=="todos" or d.familia==familia:
			r.append(d)
	return r

static func pool_civil() -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	for d: Dictionary in todos():
		if d.trafico:
			r.append(d)
	return r

static func es_pesado(tipo: int) -> bool:
	return bool(obtener(tipo).pesado)

static func nombres() -> Array[String]:
	var r: Array[String] = []
	for d: Dictionary in todos():
		r.append(d.nombre)
	return r

## Nombre mostrable: la referencia real cuando existe, si no el ficticio.
static func nombre_visible(d: Dictionary) -> String:
	return str(d.get("real","")) if str(d.get("real","")).length()>0 else str(d.nombre)

static func categoria(d: Dictionary) -> String:
	return str(CATEGORIAS.get(d.familia,"Otros"))

## "Nombre · Categoría" para HUD, informes y taller.
static func etiqueta(id: int) -> String:
	var d := obtener(id)
	return "%s · %s"%[nombre_visible(d),categoria(d)]

static func largos() -> Array[float]:
	var r: Array[float] = []
	for d: Dictionary in todos():
		r.append(d.largo)
	return r

static func batallas() -> Array[float]:
	var r: Array[float] = []
	for d: Dictionary in todos():
		r.append(d.batalla)
	return r

static func alturas_cintura() -> Array[float]:
	var r: Array[float] = []
	for d: Dictionary in todos():
		r.append(d.h)
	return r

## Selección ponderada determinista usando PESOS_CATEGORIA.
## Solo incluye vehículos marcados con trafico == true.
static func elegir_ponderado(rng: RandomNumberGenerator) -> int:
	var buckets := {}
	for d: Dictionary in todos():
		if not d.trafico:
			continue
		var cat: String = d.rareza_cat
		if not buckets.has(cat):
			buckets[cat] = []
		buckets[cat].append(d.id)
	var peso_total := 0.0
	var claves: Array[String] = []
	for cat: String in PESOS_CATEGORIA:
		if buckets.has(cat) and not buckets[cat].is_empty():
			peso_total += float(PESOS_CATEGORIA[cat])
			claves.append(cat)
	if claves.is_empty():
		return 0
	var x := rng.randf()*peso_total
	var elegida: String = claves.back()
	for cat: String in claves:
		x -= float(PESOS_CATEGORIA[cat])
		if x<=0.0:
			elegida = cat
			break
	var lista: Array = buckets[elegida]
	return int(lista[rng.randi_range(0,lista.size()-1)])
