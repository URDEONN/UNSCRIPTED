extends RefCounted
## Cada escritura produce una generación nueva. Nunca se reemplaza un archivo abierto.
const Mundo = preload("res://core/persistence/mundo.gd")
const Fechas = preload("res://core/persistence/fechas_locales.gd")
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
		if s.is_empty() or s.id!=id or not nombre.begins_with("%016d_"%s.fecha):
			continue
		n += 1
		if n>limite:
			var ruta := ProjectSettings.globalize_path(raiz+nombre)
			if DirAccess.remove_absolute(ruta)!=OK:
				push_warning("No se pudo rotar la copia "+nombre)
				continue
			for ext: String in [".png",".nombre"]:
				if FileAccess.file_exists(ruta+ext):
					DirAccess.remove_absolute(ruta+ext)

# Los nombres de archivo no son autoritativos. Una copia renombrada en Windows
# sigue agrupada con su mundo y conserva la fecha y el nombre de origen.
func listar(con_hora := true) -> Array:
	var filas := []
	var marcas := []
	var cantidades := {}
	for archivo: String in _archivos():
		var s := _leer(archivo)
		if s.is_empty():
			filas.append({archivo=archivo,valido=false,fecha=0,texto="No disponible · "+archivo.left(16)+" · "+error})
			continue
		var edificios := 0
		for o in s.objetos:
			if o is Dictionary and Mundo.Ciudad.MODELOS.has(o.get("tipo")):
				edificios += 1
		var etiqueta := ""
		var ruta := raiz+archivo+".nombre"
		if FileAccess.file_exists(ruta):
			var f := FileAccess.open(ruta,FileAccess.READ)
			if f and f.get_length()<=256:
				etiqueta = f.get_line().strip_edges().left(64)
		marcas.append(s.fecha)
		cantidades[s.id] = cantidades.get(s.id,0)+1
		filas.append({archivo=archivo,valido=true,id=s.id,nombre=s.nombre,etiqueta=etiqueta,fecha=s.fecha,
			edificios=edificios,semilla=s.mundo.semilla,version=s.juego,solar=s.get("solar",{}),auto=archivo.contains("_auto_")})
	filas.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.valido!=b.valido:
			return a.valido
		return a.fecha>b.fecha if a.fecha!=b.fecha else a.archivo>b.archivo
	)
	var horas := Fechas.convertir(marcas) if con_hora else {}
	var manual := {}
	for i in filas.size():
		var fila: Dictionary = filas[i]
		if not fila.valido:
			continue
		fila.ultima = i==0
		fila.copias = cantidades[fila.id]
		fila.clase = "Auto" if fila.auto else ("Respaldo" if manual.has(fila.id) else "Manual")
		if not fila.auto:
			manual[fila.id] = true
		fila.hora = horas.get(fila.fecha,"")
		fila.texto = "%s · %s · %s"%[fila.nombre,fila.clase,fila.hora]
	error = ""
	return filas

static func agrupar(filas: Array,grupo := "") -> Array:
	var visibles := []
	var vistos := {}
	for f: Dictionary in filas:
		if grupo:
			if f.valido and f.id==grupo:
				visibles.append(f)
		elif not f.valido or not vistos.has(f.id):
			visibles.append(f)
			if f.valido:
				vistos[f.id] = true
	return visibles

func ultima() -> Dictionary:
	for fila: Dictionary in listar(false):
		if fila.valido:
			var candidato := cargar(fila.archivo)
			if not candidato.is_empty():
				return candidato
	error = "No hay partidas válidas disponibles"
	return {}

func _vigente(fila: Dictionary) -> bool:
	var datos := _leer(fila.archivo)
	if datos.is_empty() or datos.id!=fila.id or datos.fecha!=fila.fecha:
		error = "La copia cambió. Abre el listado de nuevo."
		return false
	return true

# La etiqueta de una generación es local. No reescribe el mundo ni su fecha.
func renombrar(fila: Dictionary,etiqueta: String) -> bool:
	if not _vigente(fila):
		return false
	etiqueta = etiqueta.strip_edges()
	error = "Usa entre 1 y 64 caracteres para el nombre."
	if etiqueta.is_empty() or etiqueta.length()>64 or etiqueta.contains("\n") or etiqueta.contains("\r"):
		return false
	error = "No se pudo escribir el nombre de la copia."
	var ruta := ProjectSettings.globalize_path(raiz+fila.archivo+".nombre")
	var f := FileAccess.open(ruta+".tmp",FileAccess.WRITE)
	if not f:
		return false
	f.store_string(etiqueta)
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	if not ok or DirAccess.rename_absolute(ruta+".tmp",ruta)!=OK:
		return false
	error = ""
	return true

# Solo se retiran las generaciones visibles en la confirmación y sus adjuntos.
# Ante un fallo se intenta restaurar el grupo. Nunca se borra definitivamente.
func retirar(seleccion: Array) -> bool:
	if seleccion.is_empty():
		return false
	for fila: Dictionary in seleccion:
		if not fila.valido or fila.id!=seleccion[0].id or not _vigente(fila):
			return false
	var dir := ProjectSettings.globalize_path(raiz)
	var papelera := dir.path_join("papelera").path_join(identificador())
	error = "No se pudo crear la papelera local."
	if DirAccess.make_dir_recursive_absolute(papelera)!=OK:
		return false
	var movidos := []
	for fila: Dictionary in seleccion:
		for ext: String in ["",".png",".nombre"]:
			var archivo: String = fila.archivo+ext
			if ext and not FileAccess.file_exists(dir.path_join(archivo)):
				continue
			if DirAccess.rename_absolute(dir.path_join(archivo),papelera.path_join(archivo))!=OK:
				error = "No se pudo retirar la selección."
				for n: String in movidos:
					if DirAccess.rename_absolute(papelera.path_join(n),dir.path_join(n))!=OK:
						error = "Retirada parcial. Revisa "+papelera
				return false
			movidos.append(archivo)
	if ultimo in movidos:
		ultimo = ""
	error = ""
	return true
