extends RefCounted
## Cierres modulares continuos (complemento Sprint 02D-B).
##
## API desacoplada para colocación por arrastre (editor urbano) y para los
## cierres residenciales generados por arquitectura.gd. Cada tramo se define
## por puntos explícitos; los módulos tienen longitud útil nominal fija, se
## conectan sin separación, comparten pilares en las juntas, se adaptan a
## pendiente (cada pieza se dibuja entre dos puntos 3D), resuelven esquinas
## con pilares propios, reparten el resto en el último módulo de cada tramo
## sin deformar pilares ni barrotes, admiten perímetros cerrados y aberturas
## peatonales/vehiculares. La polilínea acepta puntos arbitrarios, por lo que
## futuras curvas se aproximan con más puntos sin cambiar la API.
##
## Uso:
##   var g := Geo.new()
##   var res := Cierres.trazar(g, puntos, Cierres.REJA, {"aberturas": [...]})
##   var malla := g.malla()
##   # res.rangos -> intervalos de vértices para marcado de obra.
##   # Cierres.planificar(...) -> previsualización sin geometría.

const Geo = preload("res://rendering/geometria.gd")

# Estilos de cierre (compatibles con los cierres residenciales de perfil.gd).
const REJA := 0                ## Reja metálica vertical con zócalo.
const MADERA := 1              ## Cerco de madera de listones.
const MURETE_REJA := 2         ## Murete bajo de ladrillo/piedra + reja.
const SETO := 3                ## Seto vivo ornamental.
const REJA_HORIZONTAL := 4     ## Reja de barrotes horizontales.
const MALLA := 5               ## Malla soldada con postes.
const RURAL := 6               ## Cerco rural de postes y alambres.
const PANDERETA := 7           ## Paneles de hormigón/juntas.
const MURO_LADRILLO := 8       ## Muro continuo de ladrillo.
const MURO_BAJO_REJA := 9      ## Muro bajo + reja superior.

const ESTILOS := {
	"reja": REJA, "madera": MADERA, "murete_reja": MURETE_REJA, "seto": SETO,
	"reja_horizontal": REJA_HORIZONTAL, "malla": MALLA, "rural": RURAL,
	"pandereta": PANDERETA, "muro_ladrillo": MURO_LADRILLO, "muro_bajo_reja": MURO_BAJO_REJA,
}

# Longitud útil nominal del módulo (entrepilar) y altura por defecto.
const MODULO := {
	REJA: 2.40, MADERA: 2.20, MURETE_REJA: 2.40, SETO: 1.50,
	REJA_HORIZONTAL: 2.20, MALLA: 2.60, RURAL: 2.10, PANDERETA: 1.70,
	MURO_LADRILLO: 2.00, MURO_BAJO_REJA: 2.40,
}
const ALTURA := {
	REJA: 1.00, MADERA: 1.00, MURETE_REJA: 1.00, SETO: 0.85,
	REJA_HORIZONTAL: 1.00, MALLA: 1.00, RURAL: 1.10, PANDERETA: 0.98,
	MURO_LADRILLO: 1.50, MURO_BAJO_REJA: 1.00,
}

# Paleta de materiales (mismos flags de alfa que arquitectura.gd).
const HIERRO := Color("404745")
const ACERO := Color(.23, .26, .25, .8)
const MADERA_C := Color(.42, .30, .21, .1)
const MADERA_CLARA := Color(.58, .44, .30, .1)
const MADERA_OSC := Color(.26, .21, .17, .1)
const LADRILLO := Color(.58, .35, .25, .2)
const LADRILLO_CLARO := Color(.66, .44, .32, .2)
const PIEDRA := Color(.48, .445, .39, .3)
const BASE := Color(.53, .51, .46, .7)
const MARCO := Color("d6ccb0")
const HORMIGON := Color(.62, .60, .55, .7)

static func es_estilo(v: int) -> bool:
	return MODULO.has(v)

static func nombre_estilo(v: int) -> String:
	for k: String in ESTILOS:
		if int(ESTILOS[k]) == v:
			return k
	return "desconocido"

static func longitud_modulo(estilo: int, opciones: Dictionary = {}) -> float:
	var m: float = float(MODULO.get(estilo, 2.2))
	return float(opciones.get("modulo", m))

static func altura_estilo(estilo: int, opciones: Dictionary = {}) -> float:
	return float(opciones.get("altura", float(ALTURA.get(estilo, 1.0))))

# ---------------------------------------------------------------------------
# Planificación en seco (para editor/ghost): devuelve módulos, esquinas y
# aberturas con puntos 3D exactos, sin generar geometría.
# ---------------------------------------------------------------------------

static func _puntos(puntos: Variant) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Variant in puntos:
		if p is Vector3:
			out.append(p)
		elif p is Vector2:
			out.append(Vector3(p.x, 0.0, p.y))
		elif p is Array and p.size() >= 3:
			out.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	return out

static func _largos_aristas(pts: Array[Vector3]) -> Array:
	var ls: Array[float] = []
	var cum: Array[float] = [0.0]
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		ls.append(l)
		cum.append(cum[i] + l)
	return [ls, cum]

## Punto sobre la polilínea a distancia `dist` desde el inicio.
static func punto_en_distancia(pts: Array[Vector3], dist: float) -> Vector3:
	var acc := 0.0
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if l < 0.001:
			continue
		if acc + l >= dist - 0.0001 or i == pts.size() - 2:
			var t := clampf((dist - acc) / l, 0.0, 1.0)
			return pts[i].lerp(pts[i + 1], t)
		acc += l
	return pts[pts.size() - 1]

static func _aberturas_opc(opciones: Dictionary, pts: Array[Vector3]) -> Array:
	var ops: Array = opciones.get("aberturas", [])
	var out: Array = []
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	for ab: Variant in ops:
		if not (ab is Dictionary):
			continue
		var d := {
			"dist": clampf(float(ab.get("dist", ab.get("s", 0.0))), 0.0, total),
			"ancho": maxf(0.6, float(ab.get("ancho", 1.1))),
			"tipo": str(ab.get("tipo", "peatonal")),
		}
		d["fin"] = minf(total, d.dist + d.ancho)
		out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dist < b.dist)
	return out

## Planifica el trazado: módulos continuos por arista, último módulo
## paramétrico por arista, pilares en juntas/esquinas/aberturas.
## Devuelve [{tipo, a, b, s0, s1, largo, datos}...]
static func planificar(puntos: Variant, estilo: int, opciones: Dictionary = {}) -> Array:
	var pts := _puntos(puntos)
	var plan: Array = []
	if pts.size() < 2:
		return plan
	var nom := longitud_modulo(estilo, opciones)
	var aberturas := _aberturas_opc(opciones, pts)
	var ls_cum := _largos_aristas(pts)
	var ls: Array = ls_cum[0]
	var cum: Array = ls_cum[1]
	var total: float = cum[cum.size() - 1]
	var s_global := 0.0
	var esquinas_dichas := {}
	for i in pts.size() - 1:
		var le: float = ls[i]
		if le < 0.05:
			continue
		var a := pts[i]
		var b := pts[i + 1]
		# Intervalos de abertura que caen dentro de esta arista (distancias locales).
		var cortes: Array = []
		for ab: Dictionary in aberturas:
			var o0 := maxf(0.0, ab.dist - cum[i])
			var o1 := minf(le, ab.fin - cum[i])
			if o1 > o0 + 0.05:
				cortes.append([o0, o1, ab])
		cortes.sort_custom(func(x, y) -> bool: return x[0] < y[0])
		var pos := 0.0
		var idx_c := 0
		while pos < le - 0.02:
			# Saltar aberturas que empiezan antes que pos.
			while idx_c < cortes.size() and float(cortes[idx_c][1]) <= pos + 0.02:
				idx_c += 1
			if idx_c < cortes.size() and float(cortes[idx_c][0]) <= pos + 0.02 and float(cortes[idx_c][0]) < le:
				pos = float(cortes[idx_c][1])
				idx_c += 1
				continue
			var next := minf(nom, le - pos)
			# No cruzar una abertura: el módulo termina en su borde.
			if idx_c < cortes.size():
				var o0: float = cortes[idx_c][0]
				if o0 > pos + 0.05 and o0 - pos < next:
					next = o0 - pos
			if next <= 0.05:
				pos += next
				continue
			var t0 := pos / le
			var t1 := (pos + next) / le
			var pa := a.lerp(b, t0)
			var pb := a.lerp(b, t1)
			plan.append({"tipo": "modulo", "a": pa, "b": pb,
				"s0": s_global + pos, "s1": s_global + pos + next, "largo": next})
			pos += next
		# Aberturas que caen dentro de esta arista.
		for ab: Dictionary in aberturas:
			var o0 := maxf(0.0, ab.dist - cum[i])
			var o1 := minf(le, ab.fin - cum[i])
			if o1 > o0 + 0.05:
				plan.append({"tipo": "abertura", "a": a.lerp(b, o0 / le), "b": a.lerp(b, o1 / le),
				"largo": o1 - o0, "datos": ab})
		s_global += le
		# Esquina al final de la arista (punto compartido con la siguiente).
		var clave_p := Vector3i(int(round(b.x * 100)), int(round(b.y * 100)), int(round(b.z * 100)))
		if not esquinas_dichas.has(clave_p) and i < pts.size() - 2:
			esquinas_dichas[clave_p] = true
			plan.append({"tipo": "esquina", "a": b, "b": b})
	# Primer pilar del trazado.
	plan.push_front({"tipo": "poste", "a": pts[0], "b": pts[0]})
	# Pilares de abertura (ambos bordes).
	for it: Dictionary in plan.duplicate():
		if it.tipo == "abertura":
			plan.append({"tipo": "poste", "a": it.a, "b": it.a, "grande": true})
			plan.append({"tipo": "poste", "a": it.b, "b": it.b, "grande": true})
	return plan

# ---------------------------------------------------------------------------
# Geometría auxiliar: vigas orientadas 3D (railes, barrotes, muros en pendiente).
# ---------------------------------------------------------------------------

static func _base_vec(g: Geo, a: Vector3, b: Vector3, ancho: float, alto: float, color: Color, cerrar := false) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var eje := d / l
	var ref := Vector3.UP if absf(eje.y) < 0.94 else Vector3.RIGHT
	var n1 := eje.cross(ref)
	if n1.length() < 0.001:
		n1 = Vector3.RIGHT
	n1 = n1.normalized()
	var n2 := n1.cross(eje).normalized()
	var hw := ancho * .5
	var hh := alto * .5
	# Esquinas en orden perimetral: (-n1-n2), (+n1-n2), (+n1+n2), (-n1+n2).
	var offs := [
		-n1 * hw - n2 * hh, n1 * hw - n2 * hh,
		n1 * hw + n2 * hh, -n1 * hw + n2 * hh,
	]
	var c := []
	for o: Vector3 in offs:
		c.append([a + o, b + o])
	# Caras laterales con normal saliente aproximada.
	var normales := [-n2, n1, n2, -n1]
	for i: int in 4:
		var j := (i + 1) % 4
		g.cara(c[i][0], c[j][0], c[j][1], c[i][1], color, normales[i])
	if cerrar:
		g.cara(c[0][0], c[3][0], c[2][0], c[1][0], color, -eje)
		g.cara(c[0][1], c[1][1], c[2][1], c[3][1], color, eje)

static func _poste(g: Geo, p: Vector3, estilo: int, opciones: Dictionary, rng: RandomNumberGenerator, grande := false, rango: Array = []) -> void:
	var h := altura_estilo(estilo, opciones)
	var estilo_poste := estilo
	var grosor := 0.11
	var color := HIERRO
	match estilo_poste:
		MADERA, RURAL:
			grosor = 0.10
			color = MADERA_OSC if rng.randf() < .5 else MADERA_CLARA
		SETO:
			return
		MURO_LADRILLO, MURO_BAJO_REJA:
			grosor = 0.16
			color = LADRILLO_CLARO if rng.randf() < .5 else LADRILLO
		PANDERETA:
			grosor = 0.14
			color = HORMIGON
		_:
			grosor = 0.11 if not grande else 0.15
			color = ACERO if estilo in [MALLA, REJA_HORIZONTAL] else HIERRO
	var hp := h + (0.06 if estilo == RURAL else 0.0)
	if grande:
		hp += 0.06
	var primero := g.puntos.size()
	_base_vec(g, p, p + Vector3.UP * hp, grosor, grosor, color)
	# Capitel.
	_base_vec(g, p + Vector3.UP * (hp - 0.02), p + Vector3.UP * (hp + 0.05), grosor + 0.05, grosor + 0.05, color.lightened(.08), true)
	if not rango.is_empty():
		rango.append({"i0": primero, "x": p.x, "z": p.z})

static func _riel(g: Geo, a: Vector3, b: Vector3, y0: float, y1: float, ancho: float, alto: float, color: Color) -> void:
	_base_vec(g, Vector3(a.x, a.y + y0, a.z), Vector3(b.x, b.y + y1, b.z), ancho, alto, color)

static func _barrote(g: Geo, a: Vector3, b: Vector3, t: float, y_inf: float, y_sup: float, grosor: float, color: Color) -> void:
	var p := a.lerp(b, t)
	var gy := p.y
	_base_vec(g, Vector3(p.x, gy + y_inf, p.z), Vector3(p.x, gy + y_sup, p.z), grosor, grosor, color)

# ---------------------------------------------------------------------------
# Infill por estilo entre dos puntos base (a y b sobre el suelo/polilínea).
# ---------------------------------------------------------------------------

static func _infill(g: Geo, estilo: int, a: Vector3, b: Vector3, opciones: Dictionary, rng: RandomNumberGenerator, rango: Array) -> void:
	var primero := g.puntos.size()
	var h := altura_estilo(estilo, opciones)
	var largo := a.distance_to(b)
	if largo < 0.08:
		return
	match estilo:
		REJA:
			# Zócalo + barrotes verticales + dos líneas.
			_base_vec(g, a + Vector3.UP * .09, b + Vector3.UP * .09, .16, .18, BASE, true)
			var n := maxi(2, int(round(largo / .32)))
			for i in n:
				var t := float(i + 1) / float(n + 1)
				_barrote(g, a, b, t, .20, h - .06, .045, HIERRO)
			_riel(g, a, b, .58, .62, .05, .05, HIERRO)
			_riel(g, a, b, .90, .94, .05, .06, HIERRO)
		MADERA:
			var col := MADERA_CLARA if rng.randf() < .5 else MADERA_C
			var n2 := maxi(2, int(round(largo / .36)))
			for i in n2:
				var t2 := float(i + 1) / float(n2 + 1)
				_barrote(g, a, b, t2, .04, h - .04, .055, col)
			_riel(g, a, b, .62, .68, .06, .07, MADERA_OSC)
			_riel(g, a, b, .22, .28, .06, .07, MADERA_OSC)
		MURETE_REJA:
			# Muro bajo continuo + reja superior.
			_base_vec(g, a + Vector3.UP * .26, b + Vector3.UP * .26, .22, .52, LADRILLO if rng.randf() < .5 else PIEDRA, true)
			_base_vec(g, a + Vector3.UP * .545, b + Vector3.UP * .545, .27, .07, BASE)
			var n3 := maxi(2, int(round(largo / .34)))
			for i in n3:
				_barrote(g, a, b, float(i + 1) / float(n3 + 1), .60, h - .05, .045, HIERRO)
			_riel(g, a, b, h - .04, h, .05, .05, HIERRO)
		SETO:
			# Seto bajo: una caja orgánica + dos cruces de follaje por módulo.
			_base_vec(g, a + Vector3.UP * .30, b + Vector3.UP * .30, .55, .60, Color("3f4a2e", 1.0), true)
			for i in 3:
				var t3 := .2 + i * .3
				var pa := a.lerp(b, t3)
				var verde := Color("55703c").lerp(Color("7d9455"), rng.randf())
				g.vara(pa + Vector3.UP * .55, pa + Vector3.UP * (0.55 + rng.randf_range(.25, .45)), .22, .16, verde.darkened(.15), 5)
		REJA_HORIZONTAL:
			_base_vec(g, a + Vector3.UP * .10, b + Vector3.UP * .10, .20, .20, BASE, true)
			for ry: float in [.34, .58, .82]:
				_riel(g, a, b, ry, ry + .045, .05, .05, HIERRO)
			_riel(g, a, b, .98, 1.04, .07, .07, ACERO)
		MALLA:
			_base_vec(g, a + Vector3.UP * .08, b + Vector3.UP * .08, .16, .16, BASE, true)
			var n5 := maxi(2, int(round(largo / .45)))
			for i in n5:
				_barrote(g, a, b, float(i + 1) / float(n5 + 1), .16, h - .04, .035, ACERO)
			var n6 := maxi(2, int(round(largo / .30)))
			for i in n6:
				_riel(g, a, b, .30 + i * .11, .335 + i * .11, .04, .04, ACERO)
		RURAL:
			var col_r := MADERA_OSC if rng.randf() < .5 else MADERA_CLARA
			for ry6: float in [.45, .88]:
				_riel(g, a, b, ry6, ry6 + .025, .03, .03, ACERO)
			# Cruceta central.
			var mid := (a + b) * .5
			_base_vec(g, mid + Vector3.UP * .66, mid + Vector3.UP * .95, .03, .03, ACERO)
		PANDERETA:
			# Placas prefabricadas entre postes. En pendiente el panel queda
			# horizontal y su pie alcanza el extremo más bajo del módulo.
			var panel := HORMIGON.darkened(rng.randf_range(0.0, 0.045))
			var pie := minf(a.y, b.y) - 0.055
			var corona := pie + h - 0.025
			var cant := maxi(2, roundi(h / 0.45))
			var paso := (corona - pie) / cant
			for fila in cant:
				var cy := pie + (fila + 0.5) * paso
				var grosor := 0.109 if fila % 2 == 0 else 0.10
				_base_vec(g, Vector3(a.x, cy, a.z), Vector3(b.x, cy, b.z), grosor, paso, panel.darkened(0.035 * (fila % 2)), true)
			_base_vec(g, Vector3(a.x, corona, a.z), Vector3(b.x, corona, b.z), 0.135, 0.066, BASE, true)
		MURO_LADRILLO:
			var mat_m := LADRILLO.darkened(rng.randf_range(0.0, 0.06))
			_base_vec(g, a + Vector3.UP * .75, b + Vector3.UP * .75, .24, 1.50, mat_m, true)
			_riel(g, a, b, 1.52, 1.60, .30, .08, BASE)
		MURO_BAJO_REJA:
			_base_vec(g, a + Vector3.UP * .27, b + Vector3.UP * .27, .24, .54, LADRILLO, true)
			_riel(g, a, b, .57, .63, .28, .07, BASE)
			var n8 := maxi(2, int(round(largo / .34)))
			for i in n8:
				_barrote(g, a, b, float(i + 1) / float(n8 + 1), .66, h - .05, .045, HIERRO)
			_riel(g, a, b, .94, .99, .05, .05, HIERRO)
	if not rango.is_empty():
		rango.append({"i0": primero, "x": (a.x + b.x) * .5, "z": (a.z + b.z) * .5})

# ---------------------------------------------------------------------------
# Aberturas: puerta peatonal y portón vehicular con pilares reforzados.
# ---------------------------------------------------------------------------

static func _abertura(g: Geo, estilo: int, a: Vector3, b: Vector3, datos: Dictionary, opciones: Dictionary, rng: RandomNumberGenerator, rango: Array) -> void:
	var primero := g.puntos.size()
	var tipo := str(datos.get("tipo", "peatonal"))
	var largo := a.distance_to(b)
	var dir := (b - a)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.RIGHT
	var interior := Vector3.UP.cross(dir).normalized()
	var h := altura_estilo(estilo, opciones)
	# Dintel superior.
	if tipo == "vehicular":
		_base_vec(g, a + Vector3.UP * (h - .04), b + Vector3.UP * (h - .04), .14, .10, ACERO)
		# Barrotes del portón (hoja visual entreabierta hacia el interior).
		var n_bar := maxi(3, int(round(largo / .28)))
		for i in n_bar:
			var t := float(i) / float(n_bar - 1)
			var p := a.lerp(b, t)
			_base_vec(g, p + Vector3.UP * .12, p + Vector3.UP * (h - .12), .045, .045, HIERRO)
		_riel(g, a, b, .30, .35, .05, .05, HIERRO)
		_riel(g, a, b, .62, .67, .05, .05, HIERRO)
	else:
		# Peatonal: marco + hoja según estilo de portón de la receta
		# (0 hoja única ajar, 1 metálica con barrotes, 2 doble hoja de madera).
		var porton := int(datos.get("porton", opciones.get("porton", 0)))
		var off := interior * .06
		var ga := a + off
		var gb := b + off
		_base_vec(g, ga + Vector3.UP * (h - .05), gb + Vector3.UP * (h - .05), .07, .08, HIERRO)
		_base_vec(g, ga + Vector3.UP * .05, gb + Vector3.UP * .05, .05, .06, HIERRO)
		if porton == 1:
			# Hoja metálica con barrotes, entreabierta hacia el interior.
			var hw_g := minf(.58, largo * .44)
			var hinge := a + off + dir * .05
			var leaf_end := hinge + dir * hw_g + interior * .30
			_riel(g, hinge, leaf_end, .22, .27, .04, .04, ACERO)
			_riel(g, hinge, leaf_end, .68, .73, .04, .04, ACERO)
			var n_bar := maxi(3, int(round(leaf_end.distance_to(hinge) / .20)))
			for i in n_bar:
				_barrote(g, hinge, leaf_end, float(i) / float(n_bar - 1), .10, .86, .035, ACERO)
		elif porton == 2:
			# Doble hoja de madera, cada una abierta hacia su lado.
			var hoja_w := minf(.62, largo * .46)
			for s2: int in [-1, 1]:
				var hinge2 := (a if s2 < 0 else b) + off + dir * (.05 if s2 < 0 else -.05)
				var leaf2 := hinge2 + dir * (hoja_w * (.55 if s2 < 0 else -.55)) + interior * (.26 * s2)
				_base_vec(g, hinge2 + Vector3.UP * .10, leaf2 + Vector3.UP * .10, .05, .80, MADERA_CLARA)
				_base_vec(g, hinge2 + Vector3.UP * .86, leaf2 + Vector3.UP * .86, .06, .05, MADERA_OSC)
		else:
			# Hoja única entreabierta hacia el interior.
			var hw_g := minf(.60, largo * .46)
			var hinge := a + off + dir * .05
			var leaf_end := hinge + dir * hw_g + interior * .28
			_base_vec(g, hinge + Vector3.UP * .10, leaf_end + Vector3.UP * .10, .04, .80, HIERRO)
			_base_vec(g, hinge + Vector3.UP * .86, leaf_end + Vector3.UP * .86, .05, .05, HIERRO)
			_base_vec(g, hinge + Vector3.UP * .14, leaf_end + Vector3.UP * .14, .05, .05, HIERRO)
	# Los pilares de borde los emite trazar() de forma unificada.
	if not rango.is_empty():
		rango.append({"i0": primero, "x": (a.x + b.x) * .5, "z": (a.z + b.z) * .5})

# ---------------------------------------------------------------------------
# API principal.
# ---------------------------------------------------------------------------

## Traza el cierre sobre la polilínea `puntos` (Array[Vector3] o Vector2).
## `opciones`: modulo, altura, semilla, aberturas [{dist, ancho, tipo}].
## Devuelve {"rangos": [...], "modulos": int, "largo": float}.
static func trazar(g: Geo, puntos: Variant, estilo: int, opciones: Dictionary = {}) -> Dictionary:
	var pts := _puntos(puntos)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opciones.get("semilla", 1234)) & 0x7FFFFFFF
	var plan := planificar(pts, estilo, opciones)
	var rangos: Array = []
	var n_mod := 0
	var largo_total := 0.0
	for i in pts.size() - 1:
		largo_total += pts[i].distance_to(pts[i + 1])
	# Pilares unificados: inicio, juntas de módulo, vértices y bordes de
	# abertura. Se deduplican por posición para no duplicar en las conexiones.
	var postes := {}
	var marca := func(p: Vector3, grande: bool) -> void:
		var k := Vector3i(int(round(p.x * 100)), int(round(p.y * 100)), int(round(p.z * 100)))
		if postes.has(k):
			postes[k][1] = bool(postes[k][1]) or grande
		else:
			postes[k] = [p, grande]
	marca.call(pts[0], false)
	for it: Dictionary in plan:
		match str(it.tipo):
			"modulo":
				_infill(g, estilo, it.a, it.b, opciones, rng, rangos)
				n_mod += 1
				marca.call(it.b, false)
			"abertura":
				_abertura(g, estilo, it.a, it.b, it.datos, opciones, rng, rangos)
				marca.call(it.a, true)
				marca.call(it.b, true)
			"esquina":
				marca.call(it.a, true)
	for k: Vector3i in postes:
		var e: Array = postes[k]
		_poste(g, e[0], estilo, opciones, rng, e[1], rangos)
	return {"rangos": rangos, "modulos": n_mod, "largo": largo_total}

## Atajo: genera la malla completa del cierre.
static func malla(puntos: Variant, estilo: int, opciones: Dictionary = {}) -> ArrayMesh:
	var g := Geo.new()
	trazar(g, puntos, estilo, opciones)
	return g.malla()
