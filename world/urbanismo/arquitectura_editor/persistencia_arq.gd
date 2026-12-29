extends RefCounted
## Persistencia independiente versionada del constructor arquitectónico 02E-C.
##
## Ruta temporal aislada: `user://02e_arquitectura/` (no modifica la persistencia central).
## Guarda únicamente datos estructurados JSON (nunca mallas completas).

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")

const DIR_BASE := "user://02e_arquitectura"
const DIR_ESCENAS := "user://02e_arquitectura/escenas"
const DIR_PLANOS := "user://02e_arquitectura/planos"


static func asegurar_directorios() -> void:
	for d: String in [DIR_BASE, DIR_ESCENAS, DIR_PLANOS]:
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
	var ruta := ruta_override if not ruta_override.is_empty() else DIR_ESCENAS.path_join(archivo)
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
	var ruta := DIR_ESCENAS.path_join(archivo)
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "No se pudo guardar estado", "ruta": ruta}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return {"ok": true, "ruta": ruta, "cantidad": lista.size()}


static func cargar_estado_completo(archivo := "estado_editor.json") -> Dictionary:
	var ruta := DIR_ESCENAS.path_join(archivo)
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


static func listar_archivos(dir := DIR_ESCENAS) -> Array[String]:
	asegurar_directorios()
	var out: Array[String] = []
	for n: String in DirAccess.get_files_at(dir):
		if n.ends_with(".json"):
			out.append(dir.path_join(n))
	out.sort()
	return out
