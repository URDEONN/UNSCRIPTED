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
# Estilos del catálogo 02E (constructor interactivo).
const PANDERETA_PREFAB := 10   ## Pandereta chilena: placas horizontales sobre pilares.
const REJA_ORNAMENTAL := 11    ## Reja vertical con ornamentación superior.
const LISTONES := 12           ## Madera: listones horizontales.
const CERCO_BAJO := 13         ## Cerco bajo decorativo de tablas.

const ESTILOS := {
	"reja": REJA, "madera": MADERA, "murete_reja": MURETE_REJA, "seto": SETO,
	"reja_horizontal": REJA_HORIZONTAL, "malla": MALLA, "rural": RURAL,
	"pandereta": PANDERETA, "muro_ladrillo": MURO_LADRILLO, "muro_bajo_reja": MURO_BAJO_REJA,
	"pandereta_prefab": PANDERETA_PREFAB, "reja_ornamental": REJA_ORNAMENTAL,
	"listones": LISTONES, "cerco_bajo": CERCO_BAJO,
}

# Longitud útil nominal del módulo (entrepilar) y altura por defecto.
const MODULO := {
	REJA: 2.40, MADERA: 2.20, MURETE_REJA: 2.40, SETO: 1.50,
	REJA_HORIZONTAL: 2.20, MALLA: 2.60, RURAL: 2.10, PANDERETA: 1.70,
	MURO_LADRILLO: 2.00, MURO_BAJO_REJA: 2.40,
	PANDERETA_PREFAB: 2.00, REJA_ORNAMENTAL: 2.20, LISTONES: 2.40, CERCO_BAJO: 1.80,
}
const ALTURA := {
	REJA: 1.00, MADERA: 1.00, MURETE_REJA: 1.00, SETO: 0.85,
	REJA_HORIZONTAL: 1.00, MALLA: 1.00, RURAL: 1.10, PANDERETA: 0.98,
	MURO_LADRILLO: 1.50, MURO_BAJO_REJA: 1.00,
	PANDERETA_PREFAB: 1.90, REJA_ORNAMENTAL: 1.30, LISTONES: 1.00, CERCO_BAJO: 0.80,
}

# Modos de adaptación al terreno (ver terreno_cierres.gd).
const TERRENO_PLANO := "plano"
const TERRENO_PENDIENTE := "pendiente"
const TERRENO_ESCALONADO := "escalonado"
const TERRENO_NIVELACION := "nivelacion"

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
	# Esquina de cierre: la polilínea vuelve a su punto inicial.
	if pts.size() > 3 and pts[0].distance_to(pts[pts.size() - 1]) < 0.05:
		var clave0 := Vector3i(int(round(pts[0].x * 100)), int(round(pts[0].y * 100)), int(round(pts[0].z * 100)))
		if not esquinas_dichas.has(clave0):
			esquinas_dichas[clave0] = true
			plan.append({"tipo": "esquina", "a": pts[0], "b": pts[0]})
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

## Paleta por opciones: {"colores": {"principal": Color, ...}}.
static func _col(opciones: Dictionary, clave: String, defecto: Color) -> Color:
	var cols: Variant = opciones.get("colores")
	if cols is Dictionary and cols.has(clave):
		return cols[clave]
	return defecto

static func _poste(g: Geo, p: Vector3, estilo: int, opciones: Dictionary, rng: RandomNumberGenerator, grande := false, rango: Array = []) -> void:
	var h := altura_estilo(estilo, opciones)
	# Altura de coronación forzada por el modo escalonado/nivelación.
	var pa: Variant = opciones.get("postes_altura")
	if pa is Dictionary:
		var clave_p := Vector3i(int(round(p.x * 100)), int(round(p.z * 100)), 0)
		if pa.has(clave_p):
			h = maxf(0.2, float(pa[clave_p]) - p.y)
	var estilo_poste := estilo
	var grosor := 0.11
	var color := _col(opciones, "poste", HIERRO)
	match estilo_poste:
		MADERA, RURAL:
			grosor = 0.10
			color = _col(opciones, "madera", MADERA_OSC if rng.randf() < .5 else MADERA_CLARA)
		SETO:
			return
		MURO_LADRILLO, MURO_BAJO_REJA:
			grosor = 0.16
			color = _col(opciones, "ladrillo", LADRILLO_CLARO if rng.randf() < .5 else LADRILLO)
		PANDERETA, PANDERETA_PREFAB:
			grosor = 0.16 if estilo == PANDERETA_PREFAB else 0.14
			color = _col(opciones, "hormigon", HORMIGON)
		_:
			grosor = 0.11 if not grande else 0.15
			color = _col(opciones, "metal", ACERO if estilo in [MALLA, REJA_HORIZONTAL] else HIERRO)
	var hp := h + (0.06 if estilo == RURAL else 0.0)
	if grande:
		hp += 0.06
	var primero := g.puntos.size()
	_base_vec(g, p, p + Vector3.UP * hp, grosor, grosor, color)
	# Capitel.
	_base_vec(g, p + Vector3.UP * (hp - 0.02), p + Vector3.UP * (hp + 0.05), grosor + 0.05, grosor + 0.05, color.lightened(.08), true)
	if not rango.is_empty():
		rango.append({"i0": primero, "x": p.x, "z": p.z})

## Muro de contención entre dos aristas: base inferior (terreno) y superior
## (diseño). Cuatro caras; las cubiertas superior/inferior no se dibujan.
static func _falda(g: Geo, b0: Vector3, b1: Vector3, t0: Vector3, t1: Vector3, grosor: float, color: Color) -> void:
	var eje := b1 - b0
	eje.y = 0.0
	if eje.length() < 0.001:
		return
	eje = eje.normalized()
	var n := Vector3.UP.cross(eje).normalized() * (grosor * .5)
	# Esquinas: inferior y superior en ambos lados.
	var i0 := b0 - n
	var i1 := b1 - n
	var i2 := b1 + n
	var i3 := b0 + n
	var s0 := t0 - n
	var s1 := t1 - n
	var s2 := t1 + n
	var s3 := t0 + n
	# Caras laterales (normales ±n) y testeros.
	g.cara(i0, i1, s1, s0, color, -n)
	g.cara(i2, i3, s3, s2, color, n)
	g.cara(i0, i3, s3, s0, color, -eje)
	g.cara(i1, i2, s2, s1, color, eje)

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
			var col := _col(opciones, "madera", MADERA_CLARA if rng.randf() < .5 else MADERA_C)
			var paso_tab := float(opciones.get("tablero", .36))
			var n2 := maxi(2, int(round(largo / paso_tab)))
			for i in n2:
				var t2 := float(i + 1) / float(n2 + 1)
				_barrote(g, a, b, t2, .04, h - .04, float(opciones.get("tablero_grosor", .055)), col)
			_riel(g, a, b, .62, .68, .06, .07, _col(opciones, "madera2", MADERA_OSC))
			_riel(g, a, b, .22, .28, .06, .07, _col(opciones, "madera2", MADERA_OSC))
		MURETE_REJA:
			# Muro bajo continuo + reja superior.
			_base_vec(g, a + Vector3.UP * .26, b + Vector3.UP * .26, .22, .52, LADRILLO if rng.randf() < .5 else PIEDRA, true)
			_base_vec(g, a + Vector3.UP * .545, b + Vector3.UP * .545, .27, .07, BASE)
			var n3 := maxi(2, int(round(largo / .34)))
			for i in n3:
				_barrote(g, a, b, float(i + 1) / float(n3 + 1), .60, h - .05, .045, HIERRO)
			_riel(g, a, b, h - .04, h, .05, .05, HIERRO)
		SETO:
			# Seto vivo: base orgánica + dos cruces de follaje por módulo.
			var hh := maxf(.5, h)
			_base_vec(g, a + Vector3.UP * (hh * .26), b + Vector3.UP * (hh * .26), .55, hh * .52, _col(opciones, "seto_base", Color("3f4a2e", 1.0)), true)
			for i in 3:
				var t3 := .2 + i * .3
				var pa := a.lerp(b, t3)
				var verde := _col(opciones, "seto", Color("55703c")).lerp(_col(opciones, "seto2", Color("7d9455")), rng.randf())
				g.vara(pa + Vector3.UP * (hh * .45), pa + Vector3.UP * (hh * .45 + rng.randf_range(hh * .2, hh * .38)), .22, .16, verde.darkened(.15), 5)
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
			var mat_m := _col(opciones, "muro", LADRILLO.darkened(rng.randf_range(0.0, 0.06)))
			var grosor_m := float(opciones.get("grosor", .24))
			var medio_m := Vector3.UP * (h * .5)
			_base_vec(g, a + medio_m, b + medio_m, grosor_m, h, mat_m, true)
			_riel(g, a, b, h + .02, h + .10, grosor_m + .06, .08, _col(opciones, "coping", BASE))
			# Juntas de albañilería: 0 ninguna, 1 horizontales, 2 horizontal+vertical.
			var juntas := int(opciones.get("juntas", 0))
			if juntas > 0 and h > 0.8:
				var paso_j := float(opciones.get("junta_step", .25))
				var tono_j := mat_m.darkened(.28)
				var nj := int(h / paso_j)
				var eje_m := b - a
				eje_m.y = 0.0
				var lat_m := Vector3.ZERO
				if eje_m.length() > 0.01:
					eje_m = eje_m.normalized()
					lat_m = Vector3.UP.cross(eje_m).normalized() * (grosor_m * .5 + .004)
				for j in nj:
					var yj := .18 + j * paso_j
					if yj > h - .12:
						break
					_base_vec(g, a + Vector3.UP * yj - lat_m, b + Vector3.UP * yj - lat_m, .018, .022, tono_j)
					_base_vec(g, a + Vector3.UP * yj + lat_m, b + Vector3.UP * yj + lat_m, .018, .022, tono_j)
				if juntas == 2 and lat_m != Vector3.ZERO:
					var nv := maxi(1, int(round(largo / .5)))
					for vi in nv:
						var pj := a.lerp(b, float(vi + 1) / float(nv + 1))
						_base_vec(g, pj + Vector3.UP * .18 - lat_m, pj + Vector3.UP * (h - .1) - lat_m, .018, .022, tono_j)
						_base_vec(g, pj + Vector3.UP * .18 + lat_m, pj + Vector3.UP * (h - .1) + lat_m, .018, .022, tono_j)
		MURO_BAJO_REJA:
			_base_vec(g, a + Vector3.UP * .27, b + Vector3.UP * .27, .24, .54, _col(opciones, "ladrillo", LADRILLO), true)
			_riel(g, a, b, .57, .63, .28, .07, BASE)
			var n8 := maxi(2, int(round(largo / .34)))
			for i in n8:
				_barrote(g, a, b, float(i + 1) / float(n8 + 1), .66, h - .05, .045, HIERRO)
			_riel(g, a, b, .94, .99, .05, .05, HIERRO)
		PANDERETA_PREFAB:
			_pandereta_prefab(g, a, b, opciones, rng)
		REJA_ORNAMENTAL:
			_reja_ornamental(g, a, b, opciones, rng)
		LISTONES:
			_listones(g, a, b, opciones, rng)
		CERCO_BAJO:
			_cerco_bajo(g, a, b, opciones, rng)
	if not rango.is_empty():
		rango.append({"i0": primero, "x": (a.x + b.x) * .5, "z": (a.z + b.z) * .5})

# ---------------------------------------------------------------------------
# Estilos 02E: pandereta chilena prefabricada y variantes de madera/reja.
# ---------------------------------------------------------------------------

## Altura de terreno real en (x,z) si el llamador proveyó "terreno_fn";
## si no, interpola linealmente entre a.y y b.y.
static func _terreno_y(opciones: Dictionary, a: Vector3, b: Vector3, t: float) -> float:
	var fn: Variant = opciones.get("terreno_fn")
	if fn is Callable and (fn as Callable).is_valid():
		var p := a.lerp(b, t)
		return float(fn.call(p.x, p.z))
	return lerpf(a.y, b.y, t)

## Pandereta chilena prefabricada: zócalo de hormigón, placas horizontales
## apiladas con juntas, remate y encuentro de esquina. En modo escalonado la
## base de cada módulo sigue el mínimo de terreno bajo su luz (escalones
## progresivos); los pilares los emite trazar() con "postes_altura".
static func _pandereta_prefab(g: Geo, a: Vector3, b: Vector3, opciones: Dictionary, rng: RandomNumberGenerator) -> void:
	var h := altura_estilo(PANDERETA_PREFAB, opciones)
	var horm := _col(opciones, "hormigon", HORMIGON)
	var horm2 := _col(opciones, "hormigon2", horm.lightened(.06) if rng.randf() < .5 else horm.darkened(.05))
	var junta := _col(opciones, "junta", horm.darkened(.3))
	var escalonado := str(opciones.get("modo_terreno", TERRENO_PLANO)) == TERRENO_ESCALONADO
	var gmin := minf(a.y, b.y)
	var gmax := maxf(a.y, b.y)
	if escalonado or opciones.has("terreno_fn"):
		for k in 5:
			var sy := _terreno_y(opciones, a, b, k / 4.0)
			gmin = minf(gmin, sy)
			gmax = maxf(gmax, sy)
	var base := gmin - 0.05
	var top := base + h
	var grosor := float(opciones.get("grosor", .16))
	var ancho_placa := float(opciones.get("ancho_placa", .30))
	var y := base + 0.30
	var primera := true
	while y + ancho_placa * 0.5 < top - 0.06:
		var yc := y + ancho_placa * 0.5
		var mat := horm if not primera or rng.randf() < .7 else horm2
		if opciones.get("desgaste", false) and rng.randf() < .3:
			mat = mat.darkened(.12)
		_base_vec(g, Vector3(a.x, yc, a.z), Vector3(b.x, yc, b.z), grosor, ancho_placa * 0.94, mat, true)
		# Junta visible bajo cada placa.
		_base_vec(g, Vector3(a.x, yc - ancho_placa * 0.47, a.z), Vector3(b.x, yc - ancho_placa * 0.47, b.z), grosor + 0.012, 0.018, junta)
		y += ancho_placa + 0.018
		primera = false
	# Remate superior (coping) y zócalo de arranque.
	_base_vec(g, Vector3(a.x, top + 0.035, a.z), Vector3(b.x, top + 0.035, b.z), grosor + 0.07, 0.10, _col(opciones, "coping", BASE))
	_base_vec(g, Vector3(a.x, base + 0.10, a.z), Vector3(b.x, base + 0.10, b.z), grosor + 0.04, 0.20, junta)
	# Apoyo relleno cuando el terreno bajo la luz supera la base del módulo
	# (pendiente ascendente dentro del módulo): falda hasta el punto más alto.
	if gmax > base + 0.25:
		var n_sub := maxi(2, int(ceil((gmax - base) / 0.4)))
		for i in n_sub:
			var t0 := float(i) / n_sub
			var t1 := float(i + 1) / n_sub
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var gy0 := _terreno_y(opciones, p0, p1, 0.0)
			var gy1 := _terreno_y(opciones, p0, p1, 1.0)
			var hi := maxf(gy0, gy1)
			if hi > base + 0.22:
				var lo := minf(gy0, gy1) - 0.04
				_base_vec(g, Vector3(p0.x, (hi + lo) * 0.5, p0.z), Vector3(p1.x, (hi + lo) * 0.5, p1.z), grosor - 0.02, hi - lo, horm2.darkened(.06))

## Reja ornamental: barrotes verticales, dos líneas y sombrerete con punta.
static func _reja_ornamental(g: Geo, a: Vector3, b: Vector3, opciones: Dictionary, rng: RandomNumberGenerator) -> void:
	var h := altura_estilo(REJA_ORNAMENTAL, opciones)
	var hierro := _col(opciones, "metal", HIERRO)
	_base_vec(g, a + Vector3.UP * .10, b + Vector3.UP * .10, .18, .20, _col(opciones, "zocalo", BASE), true)
	var n := maxi(2, int(round(a.distance_to(b) / .30)))
	for i in n:
		_barrote(g, a, b, float(i + 1) / float(n + 1), .22, h - .10, .04, hierro)
	_riel(g, a, b, .55, .59, .05, .05, hierro)
	_riel(g, a, b, h - .16, h - .12, .06, .05, hierro)
	_riel(g, a, b, h - .05, h, .07, .06, hierro)
	# Remate: pequeña cresta cada ~1.1 m.
	var nc := maxi(1, int(round(a.distance_to(b) / 1.1)))
	for i in nc + 1:
		var p := a.lerp(b, float(i) / float(nc))
		g.vara(p + Vector3.UP * (h - .02), p + Vector3.UP * (h + .09), .035, .012, hierro.lightened(.1), 4)

## Listones horizontales de madera (cercos de pallet/trims).
static func _listones(g: Geo, a: Vector3, b: Vector3, opciones: Dictionary, rng: RandomNumberGenerator) -> void:
	var h := altura_estilo(LISTONES, opciones)
	var madera := _col(opciones, "madera", MADERA_CLARA if rng.randf() < .5 else MADERA_C)
	var oscuro := _col(opciones, "madera2", MADERA_OSC)
	var n := maxi(2, int(round(h / .11)))
	for i in n:
		var y0 := .06 + i * ((h - .12) / maxf(1.0, n - 1))
		_base_vec(g, a + Vector3.UP * y0, b + Vector3.UP * y0, .05, .085, madera if i % 3 else madera.darkened(.12))
	# Postes de madera en las juntas los dibuja trazar().
	_riel(g, a, b, h - .02, h + .03, .07, .05, oscuro)

## Cerco bajo decorativo: tablas verticales cortas con dos largueros.
static func _cerco_bajo(g: Geo, a: Vector3, b: Vector3, opciones: Dictionary, rng: RandomNumberGenerator) -> void:
	var h := altura_estilo(CERCO_BAJO, opciones)
	var madera := _col(opciones, "madera", MADERA_CLARA if rng.randf() < .5 else MADERA_C)
	var n := maxi(3, int(round(a.distance_to(b) / .16)))
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(b, t)
		var punta := h + (0.05 if i % 2 == 0 else -0.02)
		_base_vec(g, p + Vector3.UP * .02, p + Vector3.UP * punta, .055, .05, madera if i % 4 else madera.darkened(.15))
	_riel(g, a, b, .16, .21, .06, .05, madera.darkened(.3))
	_riel(g, a, b, h - .10, h - .05, .06, .05, madera.darkened(.3))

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
	# Con "hojas": false la abertura queda solo con marco y dintel: la hoja
	# la aporta un nodo Puerta02E funcional (constructor 02E).
	var con_hojas := bool(datos.get("hojas", opciones.get("hojas", true)))
	var es_vehicular := tipo == "vehicular" or tipo.begins_with("porton")
	# Dintel superior.
	if es_vehicular:
		_base_vec(g, a + Vector3.UP * (h - .04), b + Vector3.UP * (h - .04), .14, .10, ACERO)
		if not con_hojas:
			pass
		elif tipo == "porton_corredera":
			# Corredora: panel único desplazado hacia un extremo.
			var ancho_p := largo * .82
			var base_p := a + dir * (largo - ancho_p) * .5
			var tp := base_p + dir * ancho_p
			var n_bar2 := maxi(3, int(round(ancho_p / .28)))
			for i in n_bar2:
				var p2 := base_p.lerp(tp, float(i) / float(n_bar2 - 1))
				_base_vec(g, p2 + Vector3.UP * .12, p2 + Vector3.UP * (h - .12), .045, .045, HIERRO)
			_riel(g, base_p, tp, .30, .35, .05, .05, HIERRO)
			_riel(g, base_p, tp, .62, .67, .05, .05, HIERRO)
			_riel(g, base_p, tp, h - .10, h - .05, .06, .06, ACERO)
		else:
			# Barrotes del portón (hoja visual entreabierta hacia el interior).
			var metal_p := MADERA_CLARA if tipo == "porton_madera" else HIERRO
			var n_bar := maxi(3, int(round(largo / .28)))
			for i in n_bar:
				var t := float(i) / float(n_bar - 1)
				var p := a.lerp(b, t)
				_base_vec(g, p + Vector3.UP * .12, p + Vector3.UP * (h - .12), .045, .045, metal_p)
			_riel(g, a, b, .30, .35, .05, .05, metal_p)
			_riel(g, a, b, .62, .67, .05, .05, metal_p)
	else:
		# Peatonal: marco + hoja según estilo de portón de la receta
		# (0 hoja única ajar, 1 metálica con barrotes, 2 doble hoja de madera).
		var porton := int(datos.get("porton", datos.get("hoja", opciones.get("porton", 0))))
		if tipo == "peatonal_madera":
			porton = 2
		var off := interior * .06
		var ga := a + off
		var gb := b + off
		_base_vec(g, ga + Vector3.UP * (h - .05), gb + Vector3.UP * (h - .05), .07, .08, HIERRO)
		_base_vec(g, ga + Vector3.UP * .05, gb + Vector3.UP * .05, .05, .06, HIERRO)
		if not con_hojas:
			pass
		elif porton == 1:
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
	if pts.size() < 2:
		return {"rangos": [], "modulos": 0, "largo": 0.0, "aberturas": []}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opciones.get("semilla", 1234)) & 0x7FFFFFFF
	var plan := planificar(pts, estilo, opciones)
	var rangos: Array = []
	var aberturas_out: Array = []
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
				# Falda de apoyo (modo nivelación): muro de contención desde el
				# terreno real hasta el nivel de diseño del tramo.
				if bool(opciones.get("apoyo", false)):
					var ga_y := _terreno_y(opciones, it.a, it.b, 0.0)
					var gb_y := _terreno_y(opciones, it.a, it.b, 1.0)
					var g_a := Vector3(it.a.x, ga_y, it.a.z)
					var g_b := Vector3(it.b.x, gb_y, it.b.z)
					# Falda: terreno → línea de diseño (it.a/it.b). Se omite si el
					# terreno ya supera el diseño en todo el módulo.
					if minf(it.a.y, it.b.y) > maxf(ga_y, gb_y) + 0.04:
						_falda(g, g_a, g_b, it.a, it.b, .30, _col(opciones, "apoyo", PIEDRA))
			"abertura":
				_abertura(g, estilo, it.a, it.b, it.datos, opciones, rng, rangos)
				aberturas_out.append({"a": it.a, "b": it.b, "tipo": str(it.datos.get("tipo", "peatonal")),
					"ancho": float(it.datos.get("ancho", it.largo)), "dist": float(it.datos.get("dist", 0.0))})
				marca.call(it.a, true)
				marca.call(it.b, true)
			"esquina":
				marca.call(it.a, true)
	for k: Vector3i in postes:
		var e: Array = postes[k]
		_poste(g, e[0], estilo, opciones, rng, e[1], rangos)
	return {"rangos": rangos, "modulos": n_mod, "largo": largo_total, "aberturas": aberturas_out}

## Atajo: genera la malla completa del cierre.
static func malla(puntos: Variant, estilo: int, opciones: Dictionary = {}) -> ArrayMesh:
	var g := Geo.new()
	trazar(g, puntos, estilo, opciones)
	if g.puntos.is_empty():
		return ArrayMesh.new()
	return g.malla()
