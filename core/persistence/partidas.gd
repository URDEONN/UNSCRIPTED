extends RefCounted
## Cada escritura produce una generación nueva. Nunca se reemplaza un archivo abierto.
const Mundo = preload("res://core/persistence/mundo.gd")
const MAX_BYTES := 16777216
const FIRMA := "UNS1"
var raiz := "user://saves/"
var mundo := Mundo.new()
var error := ""
var ultimo := ""
var escritura_ms := 0.
var carga_ms := 0.
var tamano := 0

func _init(carpeta := "user://saves/") -> void:
	raiz = carpeta

func identificador() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

func _suma(datos: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(datos)
	return hash.finish()

func _leer(nombre: String) -> Dictionary:
	error = "Archivo de partida no disponible"
	if nombre!=nombre.get_file() or nombre.contains(":") or not (nombre.ends_with(".uns") or nombre.ends_with(".tmp")):
		return {}
	var f := FileAccess.open(raiz+nombre,FileAccess.READ)
	if not f:
		return {}
	error = "Archivo incompleto o formato desconocido"
	var longitud := f.get_length()
	if longitud<40 or longitud>MAX_BYTES or f.get_buffer(4).get_string_from_ascii()!=FIRMA:
		return {}
	var suma := f.get_buffer(32)
	var bytes := f.get_buffer(longitud-36)
	f.close()
	error = "Archivo dañado. Elige otra copia en la lista."
	if bytes.size()!=longitud-36 or _suma(bytes)!=suma:
		return {}
	# La variante sin objetos conserva precisión, vectores y enteros sin instanciar scripts.
	var datos: Variant = bytes_to_var(bytes)
	if not datos is Dictionary:
		return {}
	if not mundo.cabecera(datos):
		error = mundo.error
		return {}
	error = ""
	return datos

func cargar(nombre: String) -> Dictionary:
	var t := Time.get_ticks_usec()
	var s := _leer(nombre)
	if s.is_empty():
		return {}
	var preparado := mundo.preparar(s)
	error = mundo.error
	carga_ms = (Time.get_ticks_usec()-t)*.001
	return preparado

func guardar(s: Dictionary,auto := false) -> bool:
	var t := Time.get_ticks_usec()
	if not mundo.cabecera(s):
		error = mundo.error
		return false
	var dir := ProjectSettings.globalize_path(raiz)
	error = "No se pudo crear la carpeta de partidas"
	if DirAccess.make_dir_recursive_absolute(dir)!=OK:
		return false
	var datos := var_to_bytes(s)
	tamano = datos.size()+36
	error = "La partida supera el tamaño admitido"
	if tamano>MAX_BYTES:
		return false
	var clase := "auto" if auto else "manual"
	var base := "%016d_%s_%s_%s"%[s.fecha,s.id,clase,identificador().left(8)]
	var temp := base+".tmp"
	var final := base+".uns"
	var f := FileAccess.open(raiz+temp,FileAccess.WRITE)
	error = "No se pudo escribir. Comprueba espacio y permisos."
	if not f:
		return false
	f.store_buffer(FIRMA.to_ascii_buffer())
	f.store_buffer(_suma(datos))
	f.store_buffer(datos)
	f.flush()
	var correcto := f.get_error()==OK and f.get_length()==tamano
	f.close()
	if not correcto or _leer(temp).is_empty():
		return false
	error = "No se pudo confirmar la nueva copia. Se conservó la anterior."
	if DirAccess.rename_absolute(dir.path_join(temp),dir.path_join(final))!=OK:
		return false
	if _leer(final).is_empty():
		return false
	ultimo = final
	_rotar(s.id,clase,3 if auto else 2)
	escritura_ms = (Time.get_ticks_usec()-t)*.001
	error = ""
	return true

func _archivos() -> Array:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(raiz)):
		return []
	var archivos := Array(DirAccess.get_files_at(raiz))
	archivos.sort()
	archivos.reverse()
	return archivos.filter(func(a: String) -> bool: return a.ends_with(".uns"))

func _rotar(id: String,clase: String,limite: int) -> void:
	var n := 1
	for nombre: String in _archivos():
		if nombre==ultimo or not nombre.contains("_"+id+"_"+clase+"_"):
			continue
		var s := _leer(nombre)
		if s.is_empty() or s.id!=id:
			continue
		n += 1
		if n>limite:
			var ruta := ProjectSettings.globalize_path(raiz+nombre)
			if DirAccess.remove_absolute(ruta)!=OK:
				push_warning("No se pudo rotar la copia "+nombre)

func listar() -> Array:
	var filas := []
	var manual := {}
	for archivo: String in _archivos():
		var s := _leer(archivo)
		if s.is_empty():
			filas.append({archivo=archivo,valido=false,texto="No disponible · "+archivo.left(16)+" · "+error})
			continue
		var clase := "Auto" if archivo.contains("_auto_") else "Manual"
		if clase=="Manual":
			if manual.has(s.id):
				clase = "Respaldo"
			manual[s.id] = true
		var edificios := 0
		for o in s.objetos:
			if o is Dictionary and Mundo.Ciudad.MODELOS.has(o.get("tipo")):
				edificios += 1
		var fecha := Time.get_datetime_string_from_unix_time(s.fecha/1000,true)
		var texto := "%s · %s · %s UTC · %s · %d edificios · #%d"%[s.nombre,clase,fecha,s.juego,edificios,s.mundo.semilla]
		filas.append({archivo=archivo,valido=true,texto=texto,id=s.id,clase=clase})
	error = ""
	return filas

func ultima() -> Dictionary:
	for archivo: String in _archivos():
		var candidato := cargar(archivo)
		if not candidato.is_empty():
			return candidato
	error = "No hay partidas válidas disponibles"
	return {}
