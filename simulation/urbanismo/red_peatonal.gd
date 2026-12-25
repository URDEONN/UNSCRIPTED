extends RefCounted
## Grafo peatonal lógico preparado para futuros peatones (sin NPCs ficticios).
## Registra nodos de vereda, cruces peatonales, accesos a edificios y paraderos.

const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")

var nodos: Dictionary = {}
var aristas: Array[Dictionary] = []
var accesos_edificio: Dictionary = {}
var puntos_paradero: Array[Dictionary] = []
var cruces_peatonales: Array[Dictionary] = []
var _revision := -1

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad or _revision == ciudad.revision:
		return
	_revision = ciudad.revision
	nodos.clear()
	aristas.clear()
	accesos_edificio.clear()
	puntos_paradero.clear()
	cruces_peatonales.clear()

	# 1. Nodos de vereda en tramos de vías con acera activa.
	for vid: int in ciudad.vias:
		if vid <= 0:
			continue
		var v: Dictionary = ciudad.vias[vid]
		var cfg: Dictionary = v.get("acera_cfg", Ciudad.acera_defecto(v.tipo, v.perfil))
		var lado_cfg: String = str(cfg.get("lado", "ninguno"))
		if lado_cfg == "ninguno":
			continue
		var lados: Array[float] = []
		if lado_cfg in ["ambos", "derecha"]:
			lados.append(1.0)
		if lado_cfg in ["ambos", "izquierda"]:
			lados.append(-1.0)
		var b := float(v.calzada) * 0.5 + float(cfg.get("ancho", 1.5)) * 0.5
		for tr: Dictionary in v.tramos:
			for lado: float in lados:
				var p_a: Vector2 = v.curva.sample_baked(float(tr.desde))
				var d_a: Vector2 = (v.curva.sample_baked(minf(v.largo, float(tr.desde) + 0.5)) - v.curva.sample_baked(maxf(0.0, float(tr.desde) - 0.5))).normalized()
				var p_b: Vector2 = v.curva.sample_baked(float(tr.hasta))
				var d_b: Vector2 = (v.curva.sample_baked(minf(v.largo, float(tr.hasta) + 0.5)) - v.curva.sample_baked(maxf(0.0, float(tr.hasta) - 0.5))).normalized()
				var qa: Vector2 = p_a + d_a.orthogonal() * lado * b
				var qb: Vector2 = p_b + d_b.orthogonal() * lado * b
				var ka := "p/%d/%d/%d" % [vid, int(round(qa.x)), int(round(qa.y))]
				var kb := "p/%d/%d/%d" % [vid, int(round(qb.x)), int(round(qb.y))]
				nodos[ka] = {p = qa, via = vid, tipo = "vereda"}
				nodos[kb] = {p = qb, via = vid, tipo = "vereda"}
				aristas.append({a = ka, b = kb, largo = qa.distance_to(qb), tipo = "vereda"})

	# 2. Accesos peatonales a viviendas, comercios y edificios públicos.
	for o: Dictionary in ciudad.objetos.values():
		if o.clase != "obra" or int(o.via) <= 0:
			continue
		var ke := "e/%d" % int(o.id)
		nodos[ke] = {p = o.acceso, via = int(o.via), tipo = "acceso_edificio", edificio = int(o.id)}
		accesos_edificio[int(o.id)] = {nodo = ke, acceso = o.acceso, frente = o.frente, tipo = o.tipo}

	# 3. Cruces peatonales en intersecciones.
	for n: Vector2i in ciudad.nodos:
		var pt := Vector2(n.x, n.y)
		cruces_peatonales.append({nodo = n, p = pt, brazos = ciudad.nodos[n].size()})

	# 4. Puntos de espera en paraderos de mobiliario urbano.
	for m: Dictionary in ciudad.mobiliario.values():
		if str(m.get("tipo", "")) == "paradero":
			var kp := "b/%d" % int(m.id)
			nodos[kp] = {p = m.p, via = int(m.via), tipo = "paradero"}
			puntos_paradero.append({id = int(m.id), p = m.p, via = int(m.via)})

func resumen() -> Dictionary:
	return {
		"nodos": nodos.size(),
		"aristas": aristas.size(),
		"accesos_edificio": accesos_edificio.size(),
		"cruces_peatonales": cruces_peatonales.size(),
		"paraderos": puntos_paradero.size(),
	}
