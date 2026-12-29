extends RefCounted
## Constructor de las 5 viviendas de demostración de UNSCRIPTED 02E-C.
##
## TODAS se construyen exclusivamente mediante las APIs públicas del controlador,
## por lo que son 100% editables por el jugador y reproducibles con la UI.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Controlador = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const Planos = preload("res://world/urbanismo/arquitectura_editor/planos_arq.gd")


static func _buscar_pared_en(ctrl: Controlador, nivel: int, punto_objetivo: Vector2, tolerancia := 0.8) -> String:
	var pl := Datos.obtener_planta(ctrl.doc, nivel)
	var mejor := ""
	var mejor_d := tolerancia
	for m: Dictionary in pl.get("paredes", []):
		var cp := Geometry2D.get_closest_point_to_segment(punto_objetivo, m["a"], m["b"])
		var d := cp.distance_to(punto_objetivo)
		if d < mejor_d:
			mejor_d = d
			mejor = str(m["id"])
	return mejor


static func _agregar_abertura_en(ctrl: Controlador, nivel: int, punto: Vector2, clase: String, subtipo: String, pos_t := 0.5) -> void:
	var pid := _buscar_pared_en(ctrl, nivel, punto, 1.2)
	if not pid.is_empty():
		var info := Datos.buscar_pared(ctrl.doc, pid)
		if not info.is_empty():
			var m: Dictionary = info["pared"]
			var a: Vector2 = m["a"]
			var b: Vector2 = m["b"]
			var l := a.distance_to(b)
			var ab_t := pos_t
			if pos_t < 0.0:
				var cp := Geometry2D.get_closest_point_to_segment(punto, a, b)
				ab_t = clampf(a.distance_to(cp) / maxf(0.1, l), 0.12, 0.88)
			ctrl.agregar_abertura(pid, clase, subtipo, ab_t)


static func _nombrar_hab_en(ctrl: Controlador, nivel: int, punto: Vector2, cat: String, nombre: String, mat_suelo: String) -> void:
	var pl := Datos.obtener_planta(ctrl.doc, nivel)
	for h: Dictionary in pl.get("habitaciones", []):
		if Geometry2D.is_point_in_polygon(punto, h.get("poligono", PackedVector2Array())):
			ctrl.configurar_habitacion(str(h["id"]), cat, nombre, mat_suelo)
			return


## CASA 01 — Vivienda económica (1 piso, 2 dormitorios, baño, cocina, living, patio pequeño, techo sencillo).
static func construir_casa_01_economica(ctrl: Controlador, origen := Vector3.ZERO) -> Dictionary:
	ctrl.nueva_parcela_rect(origen, 14.0, 18.0, 0.0, "Casa 01 - Económica")
	ctrl.aplicar_paleta("economica")
	ctrl.fijar_acceso_principal(Vector2(-1.0, 9.0))

	# Perímetro 9 x 7 m
	ctrl.agregar_rectangulo_paredes(Vector2(-4.5, -3.5), Vector2(4.5, 3.5), 0)
	# Divisiones: living/cocina al frente-izq, 2 dormitorios + baño a la derecha/fondo
	ctrl.agregar_pared(Vector2(0.5, -3.5), Vector2(0.5, 3.5), 0)
	ctrl.agregar_pared(Vector2(-4.5, -0.5), Vector2(0.5, -0.5), 0)
	ctrl.agregar_pared(Vector2(0.5, 0.0), Vector2(4.5, 0.0), 0)
	ctrl.agregar_pared(Vector2(2.6, -3.5), Vector2(2.6, 0.0), 0)

	_nombrar_hab_en(ctrl, 0, Vector2(-2.0, 1.5), "living", "Living", "ceramica")
	_nombrar_hab_en(ctrl, 0, Vector2(-2.0, -2.0), "cocina", "Cocina", "ceramica")
	_nombrar_hab_en(ctrl, 0, Vector2(2.5, 1.7), "dormitorio", "Dormitorio 1", "piso_flotante")
	_nombrar_hab_en(ctrl, 0, Vector2(1.5, -1.7), "bano", "Baño", "ceramica")
	_nombrar_hab_en(ctrl, 0, Vector2(3.5, -1.7), "dormitorio", "Dormitorio 2", "piso_flotante")

	# Puertas y ventanas
	_agregar_abertura_en(ctrl, 0, Vector2(-3.2, 3.5), "puerta", "principal", 0.28)
	_agregar_abertura_en(ctrl, 0, Vector2(-2.0, -0.5), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(0.5, 1.7), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(0.5, -1.7), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(2.6, -1.7), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-0.8, 3.5), "ventana", "mediana", 0.72)
	_agregar_abertura_en(ctrl, 0, Vector2(2.5, 3.5), "ventana", "mediana", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-2.0, -3.5), "ventana", "pequena", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(1.5, -3.5), "ventana", "bano", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(3.5, -3.5), "ventana", "mediana", 0.5)

	# Patio y sendero
	ctrl.agregar_superficie_exterior(Topo.rect_poligono(Vector2(0.0, 6.2), 12.6, 4.8), "cesped")
	ctrl.agregar_superficie_exterior(Topo.rect_poligono(Vector2(0.0, -6.2), 12.6, 4.8), "tierra")
	ctrl.agregar_elemento_exterior("sendero", Vector2(-2.0, 6.3), 0.0, 1.2, 5.2, 0.06, "hormigon")
	ctrl.agregar_elemento_exterior("jardinera", Vector2(2.5, 4.6), 0.0, 2.6, 0.7, 0.42)

	ctrl.generar_techo_automatico("dos_aguas", "zinc", Color(0.40, 0.42, 0.44, Materiales.TIPO_ZINC), 20.0, 0.40, 0.0, 0)
	ctrl.doc["metadatos"]["finalizada"] = true
	return Datos.clonar_doc(ctrl.doc)


## CASA 02 — Vivienda familiar (2 pisos, 3 dormitorios, 2 baños, escalera L, cocina, living, comedor, garaje lateral, patio).
static func construir_casa_02_familiar(ctrl: Controlador, origen := Vector3.ZERO) -> Dictionary:
	ctrl.nueva_parcela_rect(origen, 20.0, 22.0, 0.0, "Casa 02 - Familiar")
	ctrl.aplicar_paleta("familiar")
	ctrl.fijar_acceso_principal(Vector2(-2.0, 11.0))
	ctrl.fijar_acceso_vehicular(Vector2(5.2, 11.0), true)

	# Piso 1: cuerpo principal + garaje lateral derecho
	ctrl.agregar_rectangulo_paredes(Vector2(-6.5, -4.5), Vector2(2.5, 3.5), 0)
	ctrl.agregar_rectangulo_paredes(Vector2(2.5, -3.5), Vector2(6.5, 3.5), 0) # Garaje
	ctrl.agregar_pared(Vector2(-1.5, -4.5), Vector2(-1.5, 3.5), 0)
	ctrl.agregar_pared(Vector2(-6.5, -0.5), Vector2(-1.5, -0.5), 0)
	ctrl.agregar_pared(Vector2(-1.5, -1.0), Vector2(2.5, -1.0), 0)

	_nombrar_hab_en(ctrl, 0, Vector2(-4.0, 1.5), "living", "Living", "madera")
	_nombrar_hab_en(ctrl, 0, Vector2(-4.0, -2.5), "comedor", "Comedor", "madera")
	_nombrar_hab_en(ctrl, 0, Vector2(0.5, -2.8), "cocina", "Cocina", "ceramica")
	_nombrar_hab_en(ctrl, 0, Vector2(0.5, 1.2), "pasillo", "Hall / Escalera", "baldosas")
	_nombrar_hab_en(ctrl, 0, Vector2(4.5, 0.0), "garaje", "Garaje", "hormigon")

	# Puertas P1
	_agregar_abertura_en(ctrl, 0, Vector2(0.5, 3.5), "puerta", "principal", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(4.5, 3.5), "puerta", "garaje", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-1.5, 1.5), "puerta", "doble", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-4.0, -0.5), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(0.5, -1.0), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(2.5, 0.5), "puerta", "interior", 0.4)
	_agregar_abertura_en(ctrl, 0, Vector2(-4.0, 3.5), "ventana", "grande", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-4.0, -4.5), "ventana", "ventanal", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(0.5, -4.5), "ventana", "mediana", 0.5)

	# Escalera en L desde Hall
	ctrl.agregar_escalera("en_l", Vector2(0.5, 0.2), 0.0, 0, 0.95, 2.6)

	# Piso 2 (solo sobre el cuerpo principal)
	ctrl.agregar_planta(false)
	ctrl.agregar_rectangulo_paredes(Vector2(-6.5, -4.5), Vector2(2.5, 3.5), 1)
	ctrl.agregar_pared(Vector2(-2.0, -4.5), Vector2(-2.0, 3.5), 1)
	ctrl.agregar_pared(Vector2(-6.5, -0.2), Vector2(-2.0, -0.2), 1)
	ctrl.agregar_pared(Vector2(-2.0, -0.5), Vector2(2.5, -0.5), 1)

	_nombrar_hab_en(ctrl, 1, Vector2(-4.2, 1.6), "dormitorio", "Dormitorio Principal", "piso_flotante")
	_nombrar_hab_en(ctrl, 1, Vector2(-4.2, -2.3), "dormitorio", "Dormitorio 2", "piso_flotante")
	_nombrar_hab_en(ctrl, 1, Vector2(0.2, -2.5), "bano", "Baño 2", "ceramica")
	_nombrar_hab_en(ctrl, 1, Vector2(0.2, 1.5), "dormitorio", "Dormitorio 3", "piso_flotante")

	_agregar_abertura_en(ctrl, 1, Vector2(-4.2, 3.5), "ventana", "grande", 0.5)
	_agregar_abertura_en(ctrl, 1, Vector2(-4.2, -4.5), "ventana", "mediana", 0.5)
	_agregar_abertura_en(ctrl, 1, Vector2(0.2, -4.5), "ventana", "bano", 0.5)
	_agregar_abertura_en(ctrl, 1, Vector2(0.2, 3.5), "ventana", "mediana", 0.5)
	_agregar_abertura_en(ctrl, 1, Vector2(-2.0, 1.5), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 1, Vector2(-2.0, -2.3), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 1, Vector2(0.2, -0.5), "puerta", "interior", 0.5)

	# Patio posterior, entrada vehicular y sendero
	ctrl.agregar_superficie_exterior(Topo.rect_poligono(Vector2(0.0, 7.2), 18.0, 6.8), "cesped")
	ctrl.agregar_superficie_exterior(Topo.rect_poligono(Vector2(0.0, -7.6), 18.0, 5.8), "cesped")
	ctrl.agregar_elemento_exterior("entrada_vehicular", Vector2(4.5, 7.2), 0.0, 3.6, 7.0, 0.06, "adoquines")
	ctrl.agregar_elemento_exterior("sendero", Vector2(0.5, 7.1), 0.0, 1.3, 6.8, 0.06, "hormigon")
	ctrl.agregar_elemento_exterior("terraza", Vector2(-3.5, -6.2), 0.0, 5.0, 3.0, 0.16, "ceramica_ext")

	ctrl.generar_techo_automatico("cuatro_aguas", "teja", Color(0.48, 0.28, 0.20, Materiales.TIPO_TEJA), 25.0, 0.50, 0.0, 1)
	ctrl.doc["metadatos"]["finalizada"] = true
	return Datos.clonar_doc(ctrl.doc)


## CASA 03 — Vivienda moderna (distribución irregular en L, ventanales, terraza, patio, cubierta plana).
static func construir_casa_03_moderna(ctrl: Controlador, origen := Vector3.ZERO) -> Dictionary:
	ctrl.nueva_parcela_rect(origen, 20.0, 20.0, 0.0, "Casa 03 - Moderna")
	ctrl.aplicar_paleta("moderna")
	ctrl.fijar_acceso_principal(Vector2(0.0, 10.0))

	var poli_l := PackedVector2Array([
		Vector2(-6.0, 4.0), Vector2(6.0, 4.0), Vector2(6.0, -0.5),
		Vector2(0.5, -0.5), Vector2(0.5, -5.5), Vector2(-6.0, -5.5),
	])
	ctrl.agregar_poligono_paredes(poli_l, 0, true)
	ctrl.agregar_pared(Vector2(-6.0, -0.5), Vector2(0.5, -0.5), 0)
	ctrl.agregar_pared(Vector2(0.5, -0.5), Vector2(0.5, 4.0), 0)

	_nombrar_hab_en(ctrl, 0, Vector2(-2.5, 1.8), "living", "Living Moderno", "hormigon")
	_nombrar_hab_en(ctrl, 0, Vector2(3.2, 1.8), "dormitorio", "Suite Principal", "madera")
	_nombrar_hab_en(ctrl, 0, Vector2(-2.5, -3.0), "cocina", "Cocina Integrada", "hormigon")

	_agregar_abertura_en(ctrl, 0, Vector2(-2.5, 4.0), "puerta", "corredera", 0.35)
	_agregar_abertura_en(ctrl, 0, Vector2(-2.5, 4.0), "ventana", "ventanal", 0.78)
	_agregar_abertura_en(ctrl, 0, Vector2(3.2, 4.0), "ventana", "grande", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(6.0, 1.8), "ventana", "ventanal", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-6.0, -3.0), "ventana", "grande", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-2.5, -0.5), "puerta", "vidrio", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(0.5, 1.8), "puerta", "interior", 0.5)

	ctrl.agregar_superficie_exterior(Topo.rect_poligono(Vector2(0.0, 0.0), 18.0, 18.0), "gravilla")
	ctrl.agregar_elemento_exterior("terraza", Vector2(3.5, -3.5), 0.0, 5.2, 4.8, 0.22, "madera")
	ctrl.agregar_elemento_exterior("sendero", Vector2(-3.0, 7.0), 0.0, 1.8, 5.4, 0.08, "hormigon")
	ctrl.agregar_elemento_exterior("jardinera", Vector2(3.5, 6.8), 0.0, 4.0, 0.9, 0.45)

	# Cubierta plana sobre las dos alas
	var ala_sur := PackedVector2Array([Vector2(-6.2, 4.2), Vector2(6.2, 4.2), Vector2(6.2, -0.7), Vector2(-6.2, -0.7)])
	var ala_norte := PackedVector2Array([Vector2(-6.2, -0.5), Vector2(0.7, -0.5), Vector2(0.7, -5.7), Vector2(-6.2, -5.7)])
	ctrl.agregar_techo_manual(ala_sur, "plano", "hormigon", 0, 2.0, 0.0)
	ctrl.agregar_techo_manual(ala_norte, "plano", "hormigon", 0, 2.0, 0.0)
	ctrl.doc["metadatos"]["finalizada"] = true
	return Datos.clonar_doc(ctrl.doc)


## CASA 04 — Cabaña rural chilena (madera, techo dos aguas, porche, garaje lateral, sendero, patio amplio).
static func construir_casa_04_cabana(ctrl: Controlador, origen := Vector3.ZERO) -> Dictionary:
	ctrl.nueva_parcela_rect(origen, 22.0, 24.0, 0.0, "Casa 04 - Cabaña Rural")
	ctrl.aplicar_paleta("cabana_rural")
	ctrl.fijar_acceso_principal(Vector2(-1.5, 12.0))
	ctrl.fijar_acceso_vehicular(Vector2(6.0, 12.0), true)

	ctrl.agregar_rectangulo_paredes(Vector2(-6.0, -3.5), Vector2(3.0, 3.5), 0)
	ctrl.agregar_pared(Vector2(-1.5, -3.5), Vector2(-1.5, 3.5), 0)
	ctrl.agregar_pared(Vector2(-1.5, 0.0), Vector2(3.0, 0.0), 0)

	_nombrar_hab_en(ctrl, 0, Vector2(-3.7, 0.0), "living", "Estar / Comedor", "madera")
	_nombrar_hab_en(ctrl, 0, Vector2(0.8, 1.7), "dormitorio", "Dormitorio Sur", "madera")
	_nombrar_hab_en(ctrl, 0, Vector2(0.8, -1.7), "cocina", "Cocina a Leña", "ceramica")

	_agregar_abertura_en(ctrl, 0, Vector2(-3.7, 3.5), "puerta", "principal", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-1.5, 1.7), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-1.5, -1.7), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(0.8, 3.5), "ventana", "mediana", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-3.7, -3.5), "ventana", "grande", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(3.0, -1.7), "ventana", "mediana", 0.5)

	# Porche frontal + cobertizo/garaje al costado derecho
	ctrl.agregar_superficie_exterior(Topo.rect_poligono(Vector2(0.0, 0.0), 20.5, 22.0), "cesped")
	ctrl.agregar_elemento_exterior("porche", Vector2(-1.5, 4.7), 0.0, 8.8, 2.2, 2.55, "madera")
	ctrl.agregar_elemento_exterior("cobertizo", Vector2(6.0, 0.0), 0.0, 3.8, 6.2, 2.65, "gravilla")
	ctrl.agregar_elemento_exterior("sendero", Vector2(-3.7, 8.7), 0.0, 1.4, 6.2, 0.06, "gravilla")
	ctrl.agregar_elemento_exterior("entrada_vehicular", Vector2(6.0, 7.6), 0.0, 3.6, 8.0, 0.06, "gravilla")

	ctrl.generar_techo_automatico("dos_aguas", "zinc", Color(0.34, 0.38, 0.40, Materiales.TIPO_ZINC), 30.0, 0.65, 0.0, 0)
	ctrl.doc["metadatos"]["finalizada"] = true
	return Datos.clonar_doc(ctrl.doc)


## CASA 05 — Vivienda en pendiente (cimientos adaptados, escalones de acceso, patio con solución de desniveles).
static func construir_casa_05_pendiente(ctrl: Controlador, origen := Vector3.ZERO) -> Dictionary:
	ctrl.nueva_parcela_rect(origen, 18.0, 22.0, 0.0, "Casa 05 - En Pendiente")
	ctrl.aplicar_paleta("sur_chile")
	ctrl.fijar_cota_base(origen.y + 0.85, 0.80)
	ctrl.fijar_acceso_principal(Vector2(0.0, 4.0))

	ctrl.agregar_rectangulo_paredes(Vector2(-5.5, -3.5), Vector2(5.5, 3.5), 0)
	ctrl.agregar_pared(Vector2(-0.5, -3.5), Vector2(-0.5, 3.5), 0)
	ctrl.agregar_pared(Vector2(-0.5, 0.0), Vector2(5.5, 0.0), 0)

	_nombrar_hab_en(ctrl, 0, Vector2(-3.0, 0.0), "living", "Living Mirador", "madera")
	_nombrar_hab_en(ctrl, 0, Vector2(2.5, 1.7), "dormitorio", "Dormitorio Vista", "madera")
	_nombrar_hab_en(ctrl, 0, Vector2(2.5, -1.7), "cocina", "Cocina", "ceramica")

	_agregar_abertura_en(ctrl, 0, Vector2(-3.0, 3.5), "puerta", "principal", 0.35)
	_agregar_abertura_en(ctrl, 0, Vector2(-3.0, 3.5), "ventana", "ventanal", 0.72)
	_agregar_abertura_en(ctrl, 0, Vector2(2.5, 3.5), "ventana", "grande", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-0.5, 1.7), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(-0.5, -1.7), "puerta", "interior", 0.5)
	_agregar_abertura_en(ctrl, 0, Vector2(2.5, -3.5), "ventana", "mediana", 0.5)

	ctrl.agregar_elemento_exterior("terraza", Vector2(-3.0, 5.2), 0.0, 5.0, 2.8, 0.65, "madera")
	ctrl.agregar_elemento_exterior("sendero", Vector2(0.0, 8.2), 0.0, 1.5, 4.8, 0.08, "adoquines")

	ctrl.generar_techo_automatico("una_pendiente", "teja_asfaltica", Color(0.26, 0.27, 0.29, Materiales.TIPO_TEJA), 16.0, 0.55, 0.0, 0)
	ctrl.doc["metadatos"]["finalizada"] = true
	return Datos.clonar_doc(ctrl.doc)


static func construir_y_guardar_todas(ctrl: Controlador, guardar_planos := true) -> Array[Dictionary]:
	var docs: Array[Dictionary] = [
		construir_casa_01_economica(ctrl, Vector3.ZERO),
		construir_casa_02_familiar(ctrl, Vector3.ZERO),
		construir_casa_03_moderna(ctrl, Vector3.ZERO),
		construir_casa_04_cabana(ctrl, Vector3.ZERO),
		construir_casa_05_pendiente(ctrl, Vector3.ZERO),
	]
	if guardar_planos:
		for d: Dictionary in docs:
			Planos.guardar_plano(d, str(d["nombre"]))
	return docs
