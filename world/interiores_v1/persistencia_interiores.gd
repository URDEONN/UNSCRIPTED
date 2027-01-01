extends RefCounted
class_name PersistenciaInteriores
## Módulo independiente y versionado de persistencia experimental de interiores (Sprint 03D — Sección 19).
## - NO modifica `core/persistence/` ni el formato principal de guardado de Codex 02F.
## - Utiliza un directorio aislado bajo `user://interiores_03d/` para no sobrescribir partidas personales.
## - Conserva: ID de edificio, semilla de interior, tipología/distribución, estado de puertas,
##   ventanas, luces, mobiliario interactivo, piso seleccionado y estado de interacción compatible.

const VERSION_FORMATO := 1
const RUTA_POR_DEFECTO := "user://interiores_03d/estado_interiores_v1.json"


func serializar(
	estados_edificios: Dictionary,
	piso_seleccionado: int,
	modo_visibilidad: int,
	interaccion_activa: Dictionary = {}
) -> Dictionary:
	var edificios_out: Dictionary = {}
	for eid_v: Variant in estados_edificios:
		var clave := str(eid_v)
		var est: Variant = estados_edificios[eid_v]
		if est is Dictionary:
			edificios_out[clave] = (est as Dictionary).duplicate(true)

	return {
		"formato": "UNSCRIPTED_INTERIORES_03D",
		"version": VERSION_FORMATO,
		"guardado_unix": Time.get_unix_time_from_system(),
		"piso_actual": piso_seleccionado,
		"modo_visibilidad": modo_visibilidad,
		"interaccion_compatible": interaccion_activa.duplicate(true),
		"edificios": edificios_out,
	}


func guardar_en_disco(
	estados_edificios: Dictionary,
	piso_seleccionado: int,
	modo_visibilidad: int,
	interaccion_activa: Dictionary = {},
	ruta: String = RUTA_POR_DEFECTO
) -> bool:
	var ruta_eff := RUTA_POR_DEFECTO if ruta.is_empty() else ruta
	var dir_padre := ruta_eff.get_base_dir()
	if not dir_padre.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_padre))

	var payload := serializar(estados_edificios, piso_seleccionado, modo_visibilidad, interaccion_activa)
	var texto := JSON.stringify(payload, "\t")
	var f := FileAccess.open(ruta_eff, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(texto)
	f.close()
	return true


func cargar_de_disco(ruta: String = RUTA_POR_DEFECTO) -> Dictionary:
	var ruta_eff := RUTA_POR_DEFECTO if ruta.is_empty() else ruta
	if not FileAccess.file_exists(ruta_eff):
		return {"ok": false, "motivo": "archivo_inexistente"}
	var f := FileAccess.open(ruta_eff, FileAccess.READ)
	if f == null:
		return {"ok": false, "motivo": "error_lectura"}
	var texto := f.get_as_text()
	f.close()

	var json := JSON.new()
	if json.parse(texto) != OK or not (json.data is Dictionary):
		return {"ok": false, "motivo": "json_invalido"}

	var datos: Dictionary = json.data
	if str(datos.get("formato", "")) != "UNSCRIPTED_INTERIORES_03D":
		return {"ok": false, "motivo": "formato_desconocido"}
	if int(datos.get("version", 0)) > VERSION_FORMATO:
		return {"ok": false, "motivo": "version_futura"}

	var edificios_in: Dictionary = {}
	var raw_ed: Variant = datos.get("edificios", {})
	if raw_ed is Dictionary:
		for k_v: Variant in (raw_ed as Dictionary):
			var eid := int(str(k_v))
			var val: Variant = (raw_ed as Dictionary)[k_v]
			if eid > 0 and val is Dictionary:
				edificios_in[eid] = val as Dictionary

	return {
		"ok": true,
		"version": int(datos.get("version", VERSION_FORMATO)),
		"piso_actual": int(datos.get("piso_actual", -1)),
		"modo_visibilidad": int(datos.get("modo_visibilidad", 2)),
		"interaccion_compatible": datos.get("interaccion_compatible", {}),
		"edificios": edificios_in,
	}
