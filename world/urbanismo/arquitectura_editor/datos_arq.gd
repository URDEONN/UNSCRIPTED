extends RefCounted
## Documento arquitectónico versionado (desacoplado de las mallas).
##
## Escala métrica, eje Y vertical.
## Coordenadas locales XZ relativas al centro de la parcela (frente +Z, derecha +X).
## Transformación compatible con `docs/CONTRATOS_URBANISMO_V2.md`.

const VERSION := 2

const CATEGORIAS_HABITACION := [
	"dormitorio", "bano", "cocina", "living", "comedor",
	"pasillo", "garaje", "oficina", "bodega", "lavanderia", "patio_interior", "otro"
]

const NOMBRES_CATEGORIA := {
	"dormitorio": "Dormitorio",
	"bano": "Baño",
	"cocina": "Cocina",
	"living": "Living",
	"comedor": "Comedor",
	"pasillo": "Pasillo",
	"garaje": "Garaje",
	"oficina": "Oficina",
	"bodega": "Bodega",
	"lavanderia": "Lavandería",
	"patio_interior": "Patio interior",
	"otro": "Otro",
}

const TIPOS_PUERTA := {
	"principal": {"nombre": "Exterior principal", "ancho": 1.0, "alto": 2.15, "doble": false, "corredera": false, "vidrio": false, "garaje": false},
	"interior": {"nombre": "Interior", "ancho": 0.85, "alto": 2.05, "doble": false, "corredera": false, "vidrio": false, "garaje": false},
	"doble": {"nombre": "Doble hoja", "ancho": 1.60, "alto": 2.15, "doble": true, "corredera": false, "vidrio": false, "garaje": false},
	"corredera": {"nombre": "Corredera", "ancho": 1.80, "alto": 2.15, "doble": true, "corredera": true, "vidrio": true, "garaje": false},
	"vidrio": {"nombre": "Puerta de vidrio", "ancho": 1.0, "alto": 2.15, "doble": false, "corredera": false, "vidrio": true, "garaje": false},
	"garaje": {"nombre": "Portón de garaje", "ancho": 2.60, "alto": 2.25, "doble": false, "corredera": false, "vidrio": false, "garaje": true},
	"metalica": {"nombre": "Acero pintado", "ancho": 0.95, "alto": 2.10, "doble": false, "corredera": false, "vidrio": false, "garaje": false},
	"moderna": {"nombre": "Moderna", "ancho": 1.10, "alto": 2.20, "doble": false, "corredera": false, "vidrio": false, "garaje": false},
}

const TIPOS_VENTANA := {
	"pequena": {"nombre": "Pequeña", "ancho": 0.80, "alto": 0.90, "antepecho": 1.05, "corredera": false},
	"mediana": {"nombre": "Mediana", "ancho": 1.25, "alto": 1.15, "antepecho": 0.90, "corredera": false},
	"grande": {"nombre": "Grande", "ancho": 1.80, "alto": 1.30, "antepecho": 0.85, "corredera": false},
	"ventanal": {"nombre": "Ventanal", "ancho": 2.40, "alto": 2.10, "antepecho": 0.12, "corredera": true},
	"corredera": {"nombre": "Corredera", "ancho": 1.60, "alto": 1.20, "antepecho": 0.90, "corredera": true},
	"bano": {"nombre": "Ventana de baño", "ancho": 0.65, "alto": 0.55, "antepecho": 1.50, "corredera": false},
	"vertical": {"nombre": "Vertical", "ancho": 0.65, "alto": 1.85, "antepecho": 0.35, "corredera": false},
	"protegida": {"nombre": "Con protección", "ancho": 1.40, "alto": 1.15, "antepecho": 0.90, "corredera": false},
}

const TIPOS_ESCALERA := {
	"recta": {"nombre": "Recta", "ancho": 1.0},
	"en_l": {"nombre": "En L", "ancho": 1.0},
	"en_u": {"nombre": "En U", "ancho": 1.0},
}

const TIPOS_TECHO := {
	"dos_aguas": {"nombre": "Dos aguas"},
	"cuatro_aguas": {"nombre": "Cuatro aguas"},
	"plano": {"nombre": "Techo plano"},
	"una_pendiente": {"nombre": "Una pendiente"},
	"mansarda": {"nombre": "Mansarda"},
	"mariposa": {"nombre": "Mariposa (V)"},
	"fronton": {"nombre": "Hastial / Frontón"},
	"aleron_independiente": {"nombre": "Cubierta garaje/porche"},
}

const TIPOS_ELEMENTO_EXT := {
	"sendero": {"nombre": "Sendero", "ancho": 1.2, "largo": 4.0, "alto": 0.06, "material": "hormigon"},
	"terraza": {"nombre": "Terraza", "ancho": 4.0, "largo": 3.0, "alto": 0.18, "material": "madera"},
	"entrada_vehicular": {"nombre": "Entrada vehicular", "ancho": 3.2, "largo": 5.5, "alto": 0.06, "material": "adoquines"},
	"estacionamiento": {"nombre": "Estacionamiento", "ancho": 3.0, "largo": 5.2, "alto": 0.06, "material": "hormigon"},
	"jardinera": {"nombre": "Jardinera", "ancho": 2.2, "largo": 0.8, "alto": 0.45, "material": "piedra"},
	"cobertizo": {"nombre": "Cobertizo", "ancho": 3.4, "largo": 5.0, "alto": 2.6, "material": "madera"},
	"porche": {"nombre": "Porche", "ancho": 3.2, "largo": 1.8, "alto": 2.6, "material": "madera"},
	"quincho": {"nombre": "Quincho con parrilla", "ancho": 3.8, "largo": 2.6, "alto": 2.75, "material": "madera"},
	"piscina": {"nombre": "Piscina residencial", "ancho": 5.6, "largo": 3.2, "alto": 0.28, "material": "ceramica_ext"},
	"arbol_nativo": {"nombre": "Árbol de jardín", "ancho": 2.4, "largo": 2.4, "alto": 4.2, "material": "madera"},
	"arbol_frutal": {"nombre": "Árbol frutal", "ancho": 1.9, "largo": 1.9, "alto": 2.9, "material": "madera"},
	"arbusto": {"nombre": "Arbusto ornamental", "ancho": 1.6, "largo": 0.9, "alto": 1.05, "material": "cesped"},
	"maceta": {"nombre": "Macetero de greda", "ancho": 0.72, "largo": 0.72, "alto": 0.95, "material": "ceramica_ext"},
	"banca": {"nombre": "Banca de jardín", "ancho": 1.65, "largo": 0.64, "alto": 0.86, "material": "madera"},
	"farol_jardin": {"nombre": "Farol exterior", "ancho": 0.46, "largo": 0.46, "alto": 2.35, "material": "hormigon"},
	"buzon": {"nombre": "Buzón residencial", "ancho": 0.44, "largo": 0.50, "alto": 1.18, "material": "hormigon"},
	"tendedero": {"nombre": "Tendedero de patio", "ancho": 2.6, "largo": 1.6, "alto": 1.95, "material": "hormigon"},
}


static func crear_documento(nombre := "Vivienda personalizada", origen_mundo := Vector3.ZERO, giro := 0.0, ancho_parcela := 16.0, fondo_parcela := 20.0, cota_base := 0.0, semilla_id := "") -> Dictionary:
	var doc_id := semilla_id if not semilla_id.is_empty() else ("viv_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999])
	var doc := {
		"version": VERSION,
		"id": doc_id,
		"nombre": nombre,
		"paleta": "suburbana",
		"seq": 1,
		"parcela": crear_parcela_rect(doc_id, origen_mundo, giro, ancho_parcela, fondo_parcela, cota_base),
		"plantas": [],
		"techumbres": [],
		"exterior": {
			"superficies": [],
			"elementos": [],
			"puntos_conexion_cierres": [],
			"cercos": [],
		},
		"metadatos": {
			"autor": "jugador",
			"creado_en": Time.get_datetime_string_from_system(false, true),
			"finalizada": false,
		},
	}
	var planta0 := crear_planta(doc, 0, 2.7, 0.22)
	doc["plantas"].append(planta0)
	return doc


static func nuevo_id(doc: Dictionary, prefijo: String) -> String:
	var s := int(doc.get("seq", 1))
	doc["seq"] = s + 1
	return "%s_%d" % [prefijo, s]


static func crear_parcela_rect(doc_id: String, origen_mundo: Vector3, giro: float, ancho: float, fondo: float, cota_base := 0.0) -> Dictionary:
	var hw := maxf(2.0, ancho * 0.5)
	var hd := maxf(2.0, fondo * 0.5)
	# CCW en XZ (Y hacia abajo en 2D -> frente +Z es indice 2->3 o 0->1)
	var poli := PackedVector2Array([
		Vector2(-hw, hd),
		Vector2(hw, hd),
		Vector2(hw, -hd),
		Vector2(-hw, -hd),
	])
	return {
		"id": "p_" + doc_id,
		"origen_mundo": origen_mundo,
		"giro": giro,
		"poligono": poli,
		"cota_base": cota_base,
		"altura_cimiento": 0.35,
		"frente_indice": 0, # Arista poli[0] -> poli[1] = frente (+Z)
		"acceso_principal": Vector2(0.0, hd),
		"acceso_vehicular": Vector2(hw - 2.2, hd),
		"tiene_acceso_vehicular": false,
		"parcela_mundo_id": -1,
		"nivelar_terreno": true,
		"modo_nivelacion": "cimientos", # "cimientos"|"aplanar"|"radier"|"parcela"
		"radier_activo": false,
		"radier_grosor": 0.28,
		"radier_margen": 1.2,
		"radier_material": "hormigon",
		"terreno_op_ids": [],
	}


static func crear_planta(doc: Dictionary, nivel: int, altura_muro := 2.7, espesor_losa := 0.22) -> Dictionary:
	return {
		"id": nuevo_id(doc, "pl"),
		"nivel": nivel,
		"altura_muro": altura_muro,
		"espesor_losa": espesor_losa,
		"doble_altura": PackedVector2Array(),
		"paredes": [],
		"aberturas": [],
		"suelos": [], # Legacy 02E-C (migrado a acabados_suelo al cargar)
		"acabados_suelo": [], # Partición estrictamente NO solapada de acabados interiores
		"habitaciones": [],
		"escaleras": [],
	}


static func crear_acabado_suelo(doc: Dictionary, poligono: PackedVector2Array, material := "madera", color := Color(0.56, 0.40, 0.26, 0.1), habitacion_id := "") -> Dictionary:
	return {
		"id": nuevo_id(doc, "af"),
		"poligono": poligono,
		"material": material,
		"color": color,
		"habitacion_id": habitacion_id,
	}


static func crear_pared(doc: Dictionary, a: Vector2, b: Vector2, altura := 2.7, grosor := 0.18, es_exterior := true, mat_ext := "estuco", color_ext := Color(0.76, 0.72, 0.64, 0.9), mat_int := "pintura_lisa", color_int := Color(0.90, 0.88, 0.84, 0.0)) -> Dictionary:
	return {
		"id": nuevo_id(doc, "m"),
		"a": a,
		"b": b,
		"altura": altura,
		"grosor": grosor,
		"es_exterior": es_exterior,
		"es_exterior_manual": false,
		"material_ext": mat_ext,
		"color_ext": color_ext,
		"material_int": mat_int,
		"color_int": color_int,
	}


static func crear_abertura(doc: Dictionary, pared_id: String, clase: String, subtipo: String, pos_t: float, ancho := -1.0, alto := -1.0, antepecho := -1.0) -> Dictionary:
	var catalogo: Dictionary = TIPOS_PUERTA if clase == "puerta" else TIPOS_VENTANA
	var def: Dictionary = catalogo.get(subtipo, catalogo.values()[0])
	var w := ancho if ancho > 0.0 else float(def["ancho"])
	var h := alto if alto > 0.0 else float(def["alto"])
	var sill := 0.0 if clase == "puerta" else (antepecho if antepecho >= 0.0 else float(def.get("antepecho", 0.9)))
	return {
		"id": nuevo_id(doc, "a"),
		"pared_id": pared_id,
		"clase": clase, # "puerta" | "ventana"
		"subtipo": subtipo,
		"pos_t": clampf(pos_t, 0.05, 0.95), # Posición normalizada sobre la pared
		"ancho": w,
		"alto": h,
		"antepecho": sill,
		"invertir_lado": false,
		"abierta": false,
		"color_marco": Color(0.88, 0.86, 0.80, 0.8),
		"color_hoja": Color(0.32, 0.21, 0.14, 0.1),
		"material_hoja": "madera",
	}


static func crear_suelo(doc: Dictionary, poligono: PackedVector2Array, material := "hormigon", color := Color(0.60, 0.58, 0.54, 0.7), habitacion_id := "") -> Dictionary:
	return {
		"id": nuevo_id(doc, "s"),
		"poligono": poligono,
		"material": material,
		"color": color,
		"habitacion_id": habitacion_id,
		"es_automatico": not habitacion_id.is_empty(),
	}


static func crear_escalera(doc: Dictionary, tipo: String, origen: Vector2, rotacion: float, nivel_origen: int, ancho := 1.0, largo := 3.2) -> Dictionary:
	return {
		"id": nuevo_id(doc, "e"),
		"tipo": tipo, # "recta" | "en_l" | "en_u"
		"origen": origen,
		"rotacion": rotacion,
		"nivel_origen": nivel_origen,
		"nivel_destino": nivel_origen + 1,
		"ancho": clampf(ancho, 0.8, 2.0),
		"largo": clampf(largo, 2.0, 5.2),
		"baranda_izq": true,
		"baranda_der": true,
		"color_peldano": Color(0.52, 0.38, 0.25, 0.1),
		"color_estructura": Color(0.30, 0.31, 0.33, 0.8),
		# Calculados por ArqTopologia
		"peldanos": 0,
		"huella": 0.26,
		"contrahuella": 0.18,
		"poligono_hueco": PackedVector2Array(),
		"entrada_local": origen,
		"salida_local": origen,
	}


static func crear_techo(doc: Dictionary, nivel_base: int, tipo: String, poligono: PackedVector2Array, automatico := true, material := "teja", color := Color(0.52, 0.30, 0.22, 0.5), pendiente_deg := 24.0, alero := 0.45, orientacion := 0.0) -> Dictionary:
	return {
		"id": nuevo_id(doc, "t"),
		"nivel_base": nivel_base,
		"tipo": tipo, # "dos_aguas" | "cuatro_aguas" | "plano" | "una_pendiente"
		"poligono": poligono,
		"automatico": automatico,
		"pendiente_deg": clampf(pendiente_deg, 2.0, 52.0),
		"altura_manual": 0.0,
		"alero": clampf(alero, 0.0, 1.4),
		"orientacion": orientacion, # radianes (0 = cumbrera sobre eje X)
		"material": material,
		"color": color,
	}


static func crear_superficie_ext(doc: Dictionary, poligono: PackedVector2Array, material := "hormigon", color := Color(0.60, 0.59, 0.55, 0.7), cota_offset := 0.02) -> Dictionary:
	return {
		"id": nuevo_id(doc, "pat"),
		"poligono": poligono,
		"material": material,
		"color": color,
		"cota_offset": cota_offset,
	}


static func crear_elemento_ext(doc: Dictionary, tipo: String, centro: Vector2, rotacion: float, ancho := -1.0, largo := -1.0, alto := -1.0, material := "", color := Color(-1, -1, -1, -1)) -> Dictionary:
	var def: Dictionary = TIPOS_ELEMENTO_EXT.get(tipo, TIPOS_ELEMENTO_EXT["terraza"])
	return {
		"id": nuevo_id(doc, "ext"),
		"tipo": tipo,
		"centro": centro,
		"rotacion": rotacion,
		"ancho": ancho if ancho > 0.0 else float(def["ancho"]),
		"largo": largo if largo > 0.0 else float(def["largo"]),
		"alto": alto if alto > 0.0 else float(def["alto"]),
		"material": material if not material.is_empty() else str(def["material"]),
		"color": color,
	}


static func obtener_planta(doc: Dictionary, nivel: int) -> Dictionary:
	for p: Dictionary in doc.get("plantas", []):
		if int(p.get("nivel", -1)) == nivel:
			return p
	return {}


static func y_piso(doc: Dictionary, nivel: int) -> float:
	var total := 0.0
	var plantas: Array = doc.get("plantas", [])
	for n in range(nivel):
		var found := false
		for p: Dictionary in plantas:
			if int(p.get("nivel", -1)) == n:
				total += float(p.get("altura_muro", 2.7)) + float(p.get("espesor_losa", 0.22))
				found = true
				break
		if not found:
			total += 2.92
	return total


static func altura_entre_plantas(doc: Dictionary, nivel_origen: int) -> float:
	var p := obtener_planta(doc, nivel_origen)
	if p.is_empty():
		return 2.92
	return float(p.get("altura_muro", 2.7)) + float(p.get("espesor_losa", 0.22))


static func buscar_pared(doc: Dictionary, pared_id: String) -> Dictionary:
	for pl: Dictionary in doc.get("plantas", []):
		for m: Dictionary in pl.get("paredes", []):
			if str(m.get("id", "")) == pared_id:
				return {"planta": pl, "pared": m}
	return {}


static func buscar_abertura(doc: Dictionary, abertura_id: String) -> Dictionary:
	for pl: Dictionary in doc.get("plantas", []):
		for a: Dictionary in pl.get("aberturas", []):
			if str(a.get("id", "")) == abertura_id:
				return {"planta": pl, "abertura": a}
	return {}


static func buscar_habitacion(doc: Dictionary, hab_id: String) -> Dictionary:
	for pl: Dictionary in doc.get("plantas", []):
		for h: Dictionary in pl.get("habitaciones", []):
			if str(h.get("id", "")) == hab_id:
				return {"planta": pl, "habitacion": h}
	return {}


# Transformaciones compatibles con docs/CONTRATOS_URBANISMO_V2.md
static func local_a_mundo_2d(doc: Dictionary, local_xz: Vector2) -> Vector2:
	var par: Dictionary = doc.get("parcela", {})
	var ori: Vector3 = par.get("origen_mundo", Vector3.ZERO)
	var giro: float = float(par.get("giro", 0.0))
	return Vector2(ori.x, ori.z) + local_xz.rotated(giro)


static func mundo_a_local_2d(doc: Dictionary, mundo_xz: Vector2) -> Vector2:
	var par: Dictionary = doc.get("parcela", {})
	var ori: Vector3 = par.get("origen_mundo", Vector3.ZERO)
	var giro: float = float(par.get("giro", 0.0))
	return (mundo_xz - Vector2(ori.x, ori.z)).rotated(-giro)


static func transform_mundo(doc: Dictionary) -> Transform3D:
	var par: Dictionary = doc.get("parcela", {})
	var ori: Vector3 = par.get("origen_mundo", Vector3.ZERO)
	var giro: float = float(par.get("giro", 0.0))
	var cota: float = float(par.get("cota_base", ori.y))
	return Transform3D(Basis(Vector3.UP, -giro), Vector3(ori.x, cota, ori.z))


static func local_a_mundo_3d(doc: Dictionary, local_v: Vector3) -> Vector3:
	return transform_mundo(doc) * local_v


static func mundo_a_local_3d(doc: Dictionary, mundo_v: Vector3) -> Vector3:
	return transform_mundo(doc).affine_inverse() * mundo_v


static func clonar_doc(doc: Dictionary) -> Dictionary:
	return desde_json_dict(a_json_dict(doc))


# Serialización JSON estricta y reversible
static func _ser_v2(v: Vector2) -> Array:
	return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001)]


static func _deser_v2(arr: Variant, defecto := Vector2.ZERO) -> Vector2:
	if arr is Vector2:
		return arr
	if arr is Array and arr.size() >= 2:
		return Vector2(float(arr[0]), float(arr[1]))
	return defecto


static func _ser_v3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]


static func _deser_v3(arr: Variant, defecto := Vector3.ZERO) -> Vector3:
	if arr is Vector3:
		return arr
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return defecto


static func _ser_col(c: Color) -> Array:
	return [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001), snappedf(c.a, 0.001)]


static func _deser_col(arr: Variant, defecto := Color.WHITE) -> Color:
	if arr is Color:
		return arr
	if arr is Array and arr.size() >= 4:
		return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	if arr is Array and arr.size() >= 3:
		return Color(float(arr[0]), float(arr[1]), float(arr[2]), 1.0)
	return defecto


static func _ser_poly(p: PackedVector2Array) -> Array:
	var out: Array = []
	for v: Vector2 in p:
		out.append(_ser_v2(v))
	return out


static func _deser_poly(arr: Variant) -> PackedVector2Array:
	var out := PackedVector2Array()
	if arr is PackedVector2Array:
		return arr.duplicate()
	if arr is Array:
		for item: Variant in arr:
			out.append(_deser_v2(item))
	return out


static func _ser_valor(v: Variant) -> Variant:
	if v is Vector2:
		return {"__t": "v2", "v": _ser_v2(v)}
	if v is Vector3:
		return {"__t": "v3", "v": _ser_v3(v)}
	if v is Color:
		return {"__t": "col", "v": _ser_col(v)}
	if v is PackedVector2Array:
		return {"__t": "poly", "v": _ser_poly(v)}
	if v is PackedStringArray:
		var arr: Array = []
		for s: String in v:
			arr.append(s)
		return arr
	if v is Dictionary:
		var d: Dictionary = {}
		for k: Variant in v:
			d[str(k)] = _ser_valor(v[k])
		return d
	if v is Array:
		var a: Array = []
		for item: Variant in v:
			a.append(_ser_valor(item))
		return a
	return v


static func _deser_valor(v: Variant) -> Variant:
	if v is Dictionary:
		if v.has("__t") and v.has("v"):
			match str(v["__t"]):
				"v2": return _deser_v2(v["v"])
				"v3": return _deser_v3(v["v"])
				"col": return _deser_col(v["v"])
				"poly": return _deser_poly(v["v"])
		var d: Dictionary = {}
		for k: Variant in v:
			d[str(k)] = _deser_valor(v[k])
		return d
	if v is Array:
		var a: Array = []
		for item: Variant in v:
			a.append(_deser_valor(item))
		return a
	return v


static func a_json_dict(doc: Dictionary) -> Dictionary:
	return _ser_valor(doc) as Dictionary


static func desde_json_dict(datos: Dictionary) -> Dictionary:
	var doc := _deser_valor(datos) as Dictionary
	if not doc.has("version"):
		doc["version"] = VERSION
	if not doc.has("plantas"):
		doc["plantas"] = []
	if not doc.has("techumbres"):
		doc["techumbres"] = []
	if not doc.has("exterior"):
		doc["exterior"] = {"superficies": [], "elementos": [], "puntos_conexion_cierres": []}
	# Migración aditiva desde V1. No cambia las coordenadas ni los ID existentes.
	if int(doc.version) == 1:
		doc.version = VERSION
	if not doc.exterior.has("cercos"):
		doc.exterior["cercos"] = []
	if not doc.has("metadatos"):
		doc["metadatos"] = {"autor": "jugador", "finalizada": false}
	# Garantizar compatibilidad con documentos 02E-C / 02E.1-C
	var par_d: Variant = doc.get("parcela", null)
	if par_d is Dictionary:
		var pd: Dictionary = par_d
		if not pd.has("modo_nivelacion"):
			pd["modo_nivelacion"] = "cimientos"
		if not pd.has("radier_activo"):
			pd["radier_activo"] = false
		if not pd.has("radier_grosor"):
			pd["radier_grosor"] = 0.28
		if not pd.has("radier_margen"):
			pd["radier_margen"] = 1.2
		if not pd.has("radier_material"):
			pd["radier_material"] = "hormigon"
		if not pd.has("terreno_op_ids"):
			pd["terreno_op_ids"] = []
	for pl_var: Variant in doc.get("plantas", []):
		if pl_var is Dictionary:
			var pl: Dictionary = pl_var
			if not pl.has("acabados_suelo"):
				pl["acabados_suelo"] = []
			if not pl.has("suelos"):
				pl["suelos"] = []
	return doc


static func validar_documento(doc: Dictionary) -> Dictionary:
	var errores: Array[String] = []
	if not (doc is Dictionary) or doc.is_empty():
		errores.append("Documento vacío o inválido")
		return {"ok": false, "errores": errores}
	if int(doc.get("version", 0)) < 1:
		errores.append("Versión de documento no soportada")
	var par: Variant = doc.get("parcela", null)
	if not (par is Dictionary) or not (par.get("poligono", null) is PackedVector2Array):
		errores.append("Parcela inválida o sin polígono")
	elif (par["poligono"] as PackedVector2Array).size() < 3:
		errores.append("Polígono de parcela requiere al menos 3 vértices")
	var plantas: Variant = doc.get("plantas", null)
	if not (plantas is Array) or plantas.is_empty():
		errores.append("El documento requiere al menos una planta")
	else:
		for pl: Variant in plantas:
			if not (pl is Dictionary):
				errores.append("Planta con formato inválido")
				continue
			for m: Variant in pl.get("paredes", []):
				if not (m is Dictionary) or not (m.get("a", null) is Vector2) or not (m.get("b", null) is Vector2):
					errores.append("Pared con vértices inválidos")
					break
	return {"ok": errores.is_empty(), "errores": errores}
