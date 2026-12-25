extends RefCounted
## Identificadores compartidos por el editor, la galería y el generador offline.
## Genera tarjetas procedurales 2D para tipologías nuevas sin PNG pre-generado.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const DIR := "res://ui/previews/"
static var cache := {}

static func via(tipo: String,curva: bool,perfil: String,inversa: bool) -> String:
	return tipo.to_lower()+"_"+perfil+("_c" if curva else "_r")+("_i" if inversa else "")

static func entradas() -> Dictionary:
	var lista := {}
	for tipo: String in ["Calle","Ruta","Tierra"]:
		for perfil: String in ["doble","unica","par"]:
			for inversa: bool in [false,true]:
				if Ciudad.perfil_vial(tipo,perfil,inversa).is_empty():
					continue
				for curva: bool in [false,true]:
					lista[via(tipo,curva,perfil,inversa)] = {tipo=tipo,perfil=perfil,inversa=inversa,curva=curva}
	for codigo: String in Ciudad.MODELOS:
		for variante in 3:
			lista[codigo+"_"+str(variante)] = {tipo=codigo,id=variante}
	return lista

static func _tarjeta_procedural(clave: String) -> ImageTexture:
	var img := Image.create(128, 104, false, Image.FORMAT_RGBA8)
	var col_fondo := Color("2e3336")
	var col_techo := Color("8d5239")
	var col_muro := Color("c6baa0")
	if clave.begins_with("R05"): col_techo = Color("994f35"); col_muro = Color("cbb994")
	elif clave.begins_with("R06"): col_techo = Color("636a6b"); col_muro = Color("bab6a7")
	elif clave.begins_with("R07"): col_techo = Color("6e6d68"); col_muro = Color("aeb6a5")
	elif clave.begins_with("R08"): col_techo = Color("4f5859"); col_muro = Color("cfc9be")
	elif clave.begins_with("R09"): col_techo = Color("894734"); col_muro = Color("c9beaa")
	elif clave.begins_with("R10"): col_techo = Color("8e4d38"); col_muro = Color("bfae93")
	elif clave.begins_with("R11"): col_techo = Color("524e4b"); col_muro = Color("7b8a76")
	elif clave.begins_with("R12"): col_techo = Color("5a5147"); col_muro = Color("b6ad99")
	img.fill(col_fondo)
	# Césped base.
	img.fill_rect(Rect2i(8, 72, 112, 24), Color("5f6f44"))
	# Muro y techumbre esquemática clara y reconocible.
	img.fill_rect(Rect2i(22, 42, 60, 34), col_muro)
	img.fill_rect(Rect2i(16, 28, 72, 16), col_techo)
	# Garaje lateral diferenciado.
	img.fill_rect(Rect2i(82, 50, 26, 26), Color("9a9488"))
	img.fill_rect(Rect2i(80, 44, 30, 8), col_techo.darkened(0.15))
	# Puerta y ventana.
	img.fill_rect(Rect2i(36, 56, 12, 20), Color("5b3e28"))
	img.fill_rect(Rect2i(56, 50, 18, 12), Color("5f7d86"))
	return ImageTexture.create_from_image(img)

static func obtener(clave: String) -> Texture2D:
	if not cache.has(clave):
		var ruta := DIR + clave + ".png"
		if ResourceLoader.exists(ruta):
			cache[clave] = load(ruta)
		else:
			cache[clave] = _tarjeta_procedural(clave)
	return cache[clave]
