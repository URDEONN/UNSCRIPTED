extends RefCounted
## Identificadores compartidos por el editor, la galería y el generador offline.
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

static func obtener(clave: String) -> Texture2D:
	if not cache.has(clave):
		cache[clave] = load(DIR+clave+".png")
	return cache[clave]
