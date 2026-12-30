extends RefCounted
## Adaptador de cierres modulares del mundo al documento local de arquitectura.
const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Geo = preload("res://rendering/geometria.gd")


static func _punto(p: Vector2, doc: Dictionary, altura_fn: Callable) -> Vector3:
	var mundo := Datos.local_a_mundo_2d(doc, p)
	var y := float(altura_fn.call(mundo.x, mundo.y)) - float(doc.parcela.cota_base) if altura_fn.is_valid() else -0.32
	return Vector3(p.x, y, p.y)


static func planificar(tramo: Dictionary) -> Array:
	var a: Vector2 = tramo.a
	var b: Vector2 = tramo.b
	var opts := {"altura": float(tramo.altura)}
	var puerta := str(tramo.get("puerta", ""))
	if not puerta.is_empty() and tramo.get("abierta",false):
		# Dos batientes para vehículos, uno para peatones. El mismo trazado
		# alimenta la malla, las formas estáticas y las cajas de conducción.
		var dir := a.direction_to(b).orthogonal()
		if dir.dot((a+b)*0.5)>0:
			dir = -dir
		var doble := puerta == "vehicular"
		var brazo := dir * a.distance_to(b) * (0.5 if doble else 1.0)
		var piezas := []
		for pivote: Vector2 in [a,b]:
			var extremo := pivote + brazo
			if not doble and pivote == b:
				extremo = pivote + a.direction_to(b) * 0.075
			piezas.append({"tipo":"abertura", "a":Vector3(pivote.x,0,pivote.y),
				"b":Vector3(extremo.x,0,extremo.y),"datos":{"tipo":puerta},
				"solo_poste":not doble and pivote == b})
		return piezas
	if not puerta.is_empty():
		opts["aberturas"] = [{"tipo": puerta, "dist": 0.0, "ancho": a.distance_to(b)}]
	return Cierres.planificar([Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y)], int(tramo.estilo), opts)


static func agregar(buf: RefCounted, colisiones: Array, doc: Dictionary, altura_fn: Callable) -> void:
	var tramos: Array = doc.get("exterior", {}).get("cercos", [])
	if tramos.is_empty():
		return
	var g := Geo.new()
	var rng := RandomNumberGenerator.new()
	var postes: Dictionary = {}
	for tramo: Dictionary in tramos:
		var a: Vector2 = tramo.a
		var b: Vector2 = tramo.b
		var estilo := int(tramo.estilo)
		if not Cierres.es_estilo(estilo) or a.distance_to(b) < 0.1:
			continue
		rng.seed = hash(tramo.id)
		var opts := {"altura": float(tramo.altura)}
		var puerta := str(tramo.get("puerta", ""))
		for pieza: Dictionary in planificar(tramo):
			if pieza.tipo not in ["modulo", "abertura"]:
				continue
			var pa := Vector2(pieza.a.x, pieza.a.z)
			var pb := Vector2(pieza.b.x, pieza.b.z)
			var p := _punto(pa, doc, altura_fn)
			var q := _punto(pb, doc, altura_fn)
			if pieza.tipo == "abertura":
				if not pieza.get("solo_poste",false):
					Cierres._abertura(g, estilo, p, q, pieza.datos, opts, rng, [])
			else:
				Cierres._infill(g, estilo, p, q, opts, rng, [])
			for extremo: Vector3 in ([p] if tramo.get("abierta",false) else [p,q]):
				var clave := Vector3i((extremo * 100.0).round())
				if not postes.has(clave) or not puerta.is_empty():
					postes[clave] = [extremo, estilo, opts, not puerta.is_empty()]
			colisiones.append({"a": pa, "b": pb, "y0": minf(p.y, q.y), "y1": maxf(p.y, q.y) + float(tramo.altura), "grosor": 0.14})
	for poste: Array in postes.values():
		Cierres._poste(g, poste[0], poste[1], poste[2], rng, poste[3], [])
	var base: int = buf.puntos.size()
	buf.puntos.append_array(g.puntos)
	buf.normales.append_array(g.normales)
	buf.colores.append_array(g.tonos)
	buf.uvs.append_array(g.uv)
	for i: int in g.indices:
		buf.indices.append(base + i)
