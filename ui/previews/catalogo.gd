extends RefCounted
## Identificadores compartidos por el editor, la galería y el generador 3D PreviewLab.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const DIR := "res://ui/previews/"
static var cache := {}

const CONTROLES_PREVIEW := ["semaforo", "pare", "ceda", "ninguno"]
const SENALES_PREVIEW := ["vel_max_30", "vel_max_50", "resalto", "no_virar_izq", "no_virar_der", "paso_peatonal", "zona_escolar"]
const MOBILIARIO_PREVIEW := Ciudad.TIPOS_MOBILIARIO
const PAVIMENTOS_PREVIEW := ["asfalto", "hormigon", "adoquin", "maicillo", "tierra", "cesped", "quitar"]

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
	if not Ciudad.MODELOS.has("P11"):
		for variante in 3:
			lista["P11_"+str(variante)] = {tipo="P11",id=variante}
	for ctrl: String in CONTROLES_PREVIEW:
		lista["ctrl_"+ctrl] = {clase="ctrl",tipo=ctrl}
	for sig: String in SENALES_PREVIEW:
		lista["sig_"+sig] = {clase="sig",tipo=sig}
	for mob: String in MOBILIARIO_PREVIEW:
		lista["mob_"+mob] = {clase="mob",tipo=mob}
	for pav: String in PAVIMENTOS_PREVIEW:
		lista["pav_"+pav] = {clase="pav",tipo=pav}
	return lista

static func _fallback(clave: String) -> ImageTexture:
	push_warning("Preview PNG faltante: " + DIR + clave + ".png — ejecuta PreviewLab.tscn")
	var img := Image.create(128, 104, false, Image.FORMAT_RGBA8)
	img.fill(Color("2e3336"))
	return ImageTexture.create_from_image(img)

static func obtener(clave: String) -> Texture2D:
	if not cache.has(clave):
		var ruta := DIR + clave + ".png"
		if ResourceLoader.exists(ruta):
			cache[clave] = load(ruta)
		else:
			cache[clave] = _fallback(clave)
	return cache[clave]
