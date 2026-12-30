extends RefCounted
## Persistencia independiente versionada del constructor arquitectónico 02E.1-C.
##
## Ruta del jugador: `user://02e_arquitectura/` (nunca toca la persistencia central).
## Las pruebas automatizadas pueden redirigir `dir_base_override = "user://02e_arquitectura_tests"`
## para no leer ni sobrescribir jamás los planos personales del usuario.

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")

const DIR_BASE := "user://02e_arquitectura"
const DIR_ESCENAS := "user://02e_arquitectura/escenas"
const DIR_PLANOS := "user://02e_arquitectura/planos"

static var dir_base_override := ""


static func dir_base() -> String:
	return dir_base_override if not dir_base_override.is_empty() else DIR_BASE


static func dir_escenas() -> String:
	return dir_base().path_join("escenas")


static func dir_planos() -> String:
	return dir_base().path_join("planos")


static func asegurar_directorios() -> void:
	for d: String in [dir_base(), dir_escenas(), dir_planos()]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))


static func _nombre_seguro(nombre: String) -> String:
	var out := nombre.strip_edges().to_lower()
	var limpio := ""
	for i in out.length():
		var ch := out.unicode_at(i)
		if (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch == 95 or ch == 45:
			limpio += String.chr(ch)
		elif ch == 32:
			limpio += "_"
	return limpio if not limpio.is_empty() else "vivienda"


static func guardar_documento(doc: Dictionary, nombre_archivo := "", ruta_override := "") -> Dictionary:
	asegurar_directorios()
	var val := Datos.validar_documento(doc)
	if not bool(val["ok"]):
		return {"ok": false, "error": ", ".join(val["errores"]), "ruta": ""}
	var archivo := nombre_archivo if not nombre_archivo.is_empty() else (_nombre_seguro(str(doc.get("id", "vivienda"))) + ".json")
	if not archivo.ends_with(".json"):
		archivo += ".json"
	var ruta := ruta_override if not ruta_override.is_empty() else dir_escenas().path_join(archivo)
	var payload := {
		"formato": "unscripted_arq_02e",
		"version": Datos.VERSION,
		"documento": Datos.a_json_dict(doc),
	}
	var texto := JSON.stringify(payload, "\t")
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "No se pudo abrir archivo para escritura: " + ruta, "ruta": ruta}
	f.store_string(texto)
	f.close()
	return {"ok": true, "ruta": ruta, "bytes": texto.length()}


static func cargar_documento(ruta: String) -> Dictionary:
	if not FileAccess.file_exists(ruta):
		return {"ok": false, "error": "Archivo no encontrado: " + ruta, "documento": {}}
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "No se pudo leer: " + ruta, "documento": {}}
	var texto := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(texto)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "JSON inválido", "documento": {}}
	var d_raiz: Dictionary = parsed
	if str(d_raiz.get("formato", "")) != "unscripted_arq_02e":
		return {"ok": false, "error": "Formato incompatible", "documento": {}}
	if not d_raiz.has("documento") or not (d_raiz["documento"] is Dictionary):
		return {"ok": false, "error": "Falta el campo documento", "documento": {}}
	var doc := Datos.desde_json_dict(d_raiz["documento"])
	var val := Datos.validar_documento(doc)
	if not bool(val["ok"]):
		return {"ok": false, "error": ", ".join(val["errores"]), "documento": {}}
	return {"ok": true, "documento": doc, "ruta": ruta}


static func guardar_estado_completo(docs: Array, archivo := "estado_editor.json") -> Dictionary:
	asegurar_directorios()
	var lista: Array = []
	for d: Variant in docs:
		if d is Dictionary:
			lista.append(Datos.a_json_dict(d))
	var payload := {
		"formato": "unscripted_arq_02e_estado",
		"version": Datos.VERSION,
		"viviendas": lista,
	}
	var ruta := dir_escenas().path_join(archivo)
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "No se pudo guardar estado", "ruta": ruta}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return {"ok": true, "ruta": ruta, "cantidad": lista.size()}


static func cargar_estado_completo(archivo := "estado_editor.json") -> Dictionary:
	var ruta := dir_escenas().path_join(archivo)
	if not FileAccess.file_exists(ruta):
		return {"ok": false, "error": "No existe estado guardado", "viviendas": []}
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Error al leer estado", "viviendas": []}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary) or str(parsed.get("formato", "")) != "unscripted_arq_02e_estado":
		return {"ok": false, "error": "Formato de estado inválido", "viviendas": []}
	var out: Array = []
	for item: Variant in parsed.get("viviendas", []):
		if item is Dictionary:
			var doc := Datos.desde_json_dict(item)
			if bool(Datos.validar_documento(doc)["ok"]):
				out.append(doc)
	return {"ok": true, "viviendas": out, "ruta": ruta}


static func guardar_viviendas_mundo(docs: Array, archivo := "mundo_viviendas.json") -> Dictionary:
	return guardar_estado_completo(docs, archivo)


static func cargar_viviendas_mundo(archivo := "mundo_viviendas.json") -> Dictionary:
	return cargar_estado_completo(archivo)


static func listar_archivos(dir := "") -> Array[String]:
	asegurar_directorios()
	var objetivo := dir if not dir.is_empty() else dir_escenas()
	var out: Array[String] = []
	for n: String in DirAccess.get_files_at(objetivo):
		if n.ends_with(".json"):
			out.append(objetivo.path_join(n))
	out.sort()
	return out
