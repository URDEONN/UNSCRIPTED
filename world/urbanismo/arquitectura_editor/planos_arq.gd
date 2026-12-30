extends RefCounted
## Sistema de planos arquitectónicos reutilizables 02E-C.
##
## Permite guardar, nombrar, duplicar, rotar, validar compatibilidad con parcela,
## instanciar copias independientes editables, exportar/importar, eliminar,
## crear variantes y exportar descriptores compatibles con `catalogo_edificios.gd`.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Topo = preload("res://world/urbanismo/arquitectura_editor/topologia_arq.gd")
const Persistencia = preload("res://world/urbanismo/arquitectura_editor/persistencia_arq.gd")

const DIR_PLANOS := Persistencia.DIR_PLANOS


static func _clave_segura(nombre: String) -> String:
	var s := nombre.strip_edges().to_lower()
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95 or c == 45:
			out += String.chr(c)
		elif c == 32:
			out += "_"
		elif c == 241: out += "n"
		elif c == 225: out += "a"
		elif c == 233: out += "e"
		elif c == 237: out += "i"
		elif c == 243: out += "o"
		elif c == 250: out += "u"
	return out if not out.is_empty() else "plano"


static func calcular_metadatos_plano(doc: Dictionary) -> Dictionary:
	Topo.recalcular_todo(doc)
	var sup := 0.0
	var conteo_cat: Dictionary = {}
	var n_habs := 0
	for pl: Dictionary in doc.get("plantas", []):
		for h: Dictionary in pl.get("habitaciones", []):
			sup += float(h.get("area", 0.0))
			var cat := str(h.get("categoria", "otro"))
			conteo_cat[cat] = int(conteo_cat.get(cat, 0)) + 1
			n_habs += 1
	var p0 := Datos.obtener_planta(doc, 0)
	var hull := Topo.envolvente_planta(p0) if not p0.is_empty() else PackedVector2Array()
	var dims_edif := Topo.dimensiones_poligono(hull)
	var dims_par := Topo.dimensiones_poligono(doc.get("parcela", {}).get("poligono", PackedVector2Array()))
	return {
		"superficie_m2": snappedf(sup, 0.1),
		"n_plantas": doc.get("plantas", []).size(),
		"n_habitaciones": n_habs,
		"tipos_habitacion": conteo_cat,
		"dimensiones_vivienda": dims_edif,
		"dimensiones_parcela_min": dims_par,
		"paleta": str(doc.get("paleta", "suburbana")),
	}


static func guardar_plano(doc: Dictionary, nombre: String, miniatura_img: Image = null, ruta_override := "") -> Dictionary:
	Persistencia.asegurar_directorios()
	var copia := Datos.clonar_doc(doc)
	copia["nombre"] = nombre
	# Guardar en coordenadas locales neutras (origen 0,0,0, giro 0) para reutilización universal.
	copia["parcela"]["origen_mundo"] = Vector3.ZERO
	copia["parcela"]["giro"] = 0.0
	copia["parcela"]["parcela_mundo_id"] = -1

	var meta := calcular_metadatos_plano(copia)
	var plano_id := _clave_segura(nombre)
	var ruta_json := ruta_override if not ruta_override.is_empty() else Persistencia.dir_planos().path_join(plano_id + ".plano.json")
	var ruta_png := ruta_json.replace(".plano.json", ".png")
	if miniatura_img != null and not miniatura_img.is_empty():
		miniatura_img.save_png(ProjectSettings.globalize_path(ruta_png))

	var payload := {
		"formato": "unscripted_plano_02e",
		"version": Datos.VERSION,
		"id": plano_id,
		"nombre": nombre,
		"metadatos": Datos._ser_valor(meta),
		"tiene_miniatura": FileAccess.file_exists(ruta_png),
		"ruta_miniatura": ruta_png if FileAccess.file_exists(ruta_png) else "",
		"documento": Datos.a_json_dict(copia),
	}
	var f := FileAccess.open(ruta_json, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "No se pudo escribir el plano: " + ruta_json}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return {"ok": true, "id": plano_id, "ruta": ruta_json, "ruta_miniatura": payload["ruta_miniatura"], "metadatos": meta}


static func cargar_plano(ruta: String) -> Dictionary:
	if not FileAccess.file_exists(ruta):
		return {"ok": false, "error": "Plano inexistente: " + ruta}
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "No se pudo leer el plano"}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary) or str(parsed.get("formato", "")) != "unscripted_plano_02e":
		return {"ok": false, "error": "Formato de plano inválido"}
	var doc := Datos.desde_json_dict(parsed["documento"])
	var val := Datos.validar_documento(doc)
	if not bool(val["ok"]):
		return {"ok": false, "error": ", ".join(val["errores"])}
	Topo.recalcular_todo(doc)
	var meta: Dictionary = Datos._deser_valor(parsed.get("metadatos", {}))
	return {
		"ok": true,
		"id": str(parsed.get("id", "")),
		"nombre": str(parsed.get("nombre", doc.get("nombre", "Plano"))),
		"ruta": ruta,
		"ruta_miniatura": str(parsed.get("ruta_miniatura", "")),
		"metadatos": meta,
		"documento": doc,
	}


static func listar_planos(dir := "") -> Array[Dictionary]:
	Persistencia.asegurar_directorios()
	var objetivo := dir if not dir.is_empty() else Persistencia.dir_planos()
	var out: Array[Dictionary] = []
	for n: String in DirAccess.get_files_at(objetivo):
		if not n.ends_with(".plano.json"):
			continue
		var ruta := objetivo.path_join(n)
		var res := cargar_plano(ruta)
		if bool(res["ok"]):
			var meta: Dictionary = res["metadatos"]
			var entry := {
				"id": res["id"],
				"nombre": res["nombre"],
				"ruta": ruta,
				"superficie_m2": float(meta.get("superficie_m2", 0.0)),
				"n_plantas": int(meta.get("n_plantas", 1)),
				"n_habitaciones": int(meta.get("n_habitaciones", 0)),
				"tipos_habitacion": meta.get("tipos_habitacion", {}),
				"ruta_miniatura": res["ruta_miniatura"],
			}
			if not str(entry["ruta_miniatura"]).is_empty() and FileAccess.file_exists(str(entry["ruta_miniatura"])):
				var img := Image.load_from_file(ProjectSettings.globalize_path(str(entry["ruta_miniatura"])))
				if img != null and not img.is_empty():
					entry["miniatura"] = ImageTexture.create_from_image(img)
			out.append(entry)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["nombre"]) < str(b["nombre"]))
	return out


static func eliminar_plano(ruta: String) -> bool:
	if not FileAccess.file_exists(ruta):
		return false
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	var png := ruta.replace(".plano.json", ".png")
	if FileAccess.file_exists(png):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(png))
	return err == OK


## Comprueba si una vivienda/plano cabe dentro de una parcela destino.
static func validar_compatibilidad(doc_plano: Dictionary, poli_parcela_destino: PackedVector2Array, rotacion := 0.0) -> Dictionary:
	var p0 := Datos.obtener_planta(doc_plano, 0)
	if p0.is_empty():
		return {"ok": false, "error": "El plano no tiene planta baja"}
	var hull := Topo.envolvente_planta(p0)
	if hull.size() < 3:
		return {"ok": true, "error": ""}
	for v: Vector2 in hull:
		var vr := v.rotated(rotacion)
		if not Geometry2D.is_point_in_polygon(vr, poli_parcela_destino):
			# Permitir tolerancia en el borde.
			var cerca := false
			for i in poli_parcela_destino.size():
				var cp := Geometry2D.get_closest_point_to_segment(vr, poli_parcela_destino[i], poli_parcela_destino[(i + 1) % poli_parcela_destino.size()])
				if cp.distance_to(vr) <= 0.25:
					cerca = true
					break
			if not cerca:
				return {"ok": false, "error": "La vivienda excede los límites de la parcela destino"}
	return {"ok": true, "error": ""}


## Crea una copia independiente editable ubicada en otra parcela y rotada.
static func instanciar_copia(doc_plano: Dictionary, origen_mundo: Vector3, giro: float, poli_parcela_destino := PackedVector2Array(), nuevo_nombre := "") -> Dictionary:
	if poli_parcela_destino.size() >= 3:
		var compat := validar_compatibilidad(doc_plano, poli_parcela_destino, 0.0)
		if not bool(compat["ok"]):
			return {"ok": false, "error": compat["error"], "documento": {}}

	var copia := Datos.clonar_doc(doc_plano)
	var nuevo_id := "viv_%d_%d" % [Time.get_unix_time_from_system(), randi() % 999999]
	copia["id"] = nuevo_id
	if not nuevo_nombre.is_empty():
		copia["nombre"] = nuevo_nombre
	copia["parcela"]["id"] = "p_" + nuevo_id
	copia["parcela"]["origen_mundo"] = origen_mundo
	copia["parcela"]["cota_base"] = origen_mundo.y
	copia["parcela"]["giro"] = giro
	copia["parcela"]["parcela_mundo_id"] = -1
	if poli_parcela_destino.size() >= 3:
		copia["parcela"]["poligono"] = Topo.asegurar_ccw(poli_parcela_destino)
	Topo.recalcular_todo(copia)
	return {"ok": true, "documento": copia}


## Duplica un plano en coordenadas locales con un nuevo nombre y variante independiente.
static func crear_variante(doc_origen: Dictionary, nombre_variante: String, nueva_paleta := "") -> Dictionary:
	var var_doc := Datos.clonar_doc(doc_origen)
	var nuevo_id := "var_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999]
	var_doc["id"] = nuevo_id
	var_doc["nombre"] = nombre_variante
	var_doc["parcela"]["id"] = "p_" + nuevo_id
	if not nueva_paleta.is_empty():
		var_doc["paleta"] = nueva_paleta
	Topo.recalcular_todo(var_doc)
	return var_doc


## Exporta un descriptor compatible con `docs/CONTRATOS_URBANISMO_V2.md` para futura integración
## con `simulation/urbanismo/catalogo_edificios.gd` (sin modificarlo ahora).
static func exportar_descriptor_catalogo(doc: Dictionary) -> Dictionary:
	var meta := calcular_metadatos_plano(doc)
	var dims: Vector2 = meta["dimensiones_parcela_min"]
	var accesos_p: Array = []
	var accesos_v: Array = []
	var par: Dictionary = doc.get("parcela", {})
	if par.has("acceso_principal"):
		var ap: Vector2 = par["acceso_principal"]
		accesos_p.append({"pos": Vector3(ap.x, 0.0, ap.y), "tipo": "principal"})
	if bool(par.get("tiene_acceso_vehicular", false)) and par.has("acceso_vehicular"):
		var av: Vector2 = par["acceso_vehicular"]
		accesos_v.append({"pos": Vector3(av.x, 0.0, av.y), "tipo": "garaje"})
	return {
		"version": 1,
		"id": "custom_" + str(doc.get("id", "plano")),
		"nombre": str(doc.get("nombre", "Vivienda personalizada")),
		"origen": "arquitectura_editor_02e",
		"tam": dims,
		"pisos": int(meta["n_plantas"]),
		"superficie_m2": float(meta["superficie_m2"]),
		"habitaciones": meta["tipos_habitacion"],
		"accesos_peatonales": accesos_p,
		"accesos_vehiculares": accesos_v,
	}
