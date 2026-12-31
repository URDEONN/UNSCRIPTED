extends RefCounted
## Constructores de mallas por parte del cuerpo (humanos V1).
##
## Cada parte se construye en el espacio local de su hueso:
## origen en la articulación, +Y a lo largo del hueso (hacia la articulación
## hija), frente del personaje = -Z. El calzado usa el hueso `pie` cuyo
## +Y apunta hacia adelante (-Z mundo) y +Z hacia arriba.
##
## LOD0: perfiles facetados y detalles de vestuario.
## LOD1: conserva las siluetas con menos facetas.
## LOD2: el constructor fusiona estas partes simplificadas.

const G = preload("res://world/infraestructura_procedural/utilidades/geometria_infraestructura.gd")
const PERFIL = preload("res://rendering/humanos_v1/perfil_humano.gd")


## Devuelve el ArrayMesh de una parte. `esq` = salida de Esqueleto.construir.
static func parte(nombre: String, perfil: Dictionary, esq: Dictionary, lod: int) -> ArrayMesh:
	var g := G.new()
	var d := _dims(esq, perfil)
	match nombre:
		"cadera": _cadera(g, perfil, d, lod)
		"torso": _torso(g, perfil, d, lod)
		"cuello": _cuello(g, perfil, d, lod)
		"cabeza": _cabeza(g, perfil, d, lod)
		"brazo_izq", "brazo_der": _brazos(g, perfil, d, lod)
		"antebrazo_izq", "antebrazo_der": _antebrazos(g, perfil, d, lod)
		"mano_izq", "mano_der": _manos(g, perfil, d, lod, nombre.ends_with("izq"))
		"muslo_izq", "muslo_der": _muslos(g, perfil, d, lod)
		"pantorrilla_izq", "pantorrilla_der": _pantorrillas(g, perfil, d, lod)
		"pie_izq", "pie_der": _pies(g, perfil, d, lod)
	return g.malla()


## Dimensiones compartidas en metros (H ya incluye altura y escala).
static func _dims(esq: Dictionary, perfil: Dictionary) -> Dictionary:
	var h: float = esq.H
	var p: Dictionary = esq.pos
	var m := PERFIL.multiplicadores(perfil)
	var cabeza: float = h * m.cabeza
	return {
		"H": h, "ctx_m": m.miembro, "ctx_c": m.cadera,
		"cw": 0.107 * h * m.hombro, "ww": 0.091 * h * m.torso,
		"hw": 0.092 * h * m.cadera, "cd": 0.063 * h * m.torso,
		"brazo_len": (p.brazo_izq as Vector3).distance_to(p.antebrazo_izq),
		"ante_len": (p.antebrazo_izq as Vector3).distance_to(p.mano_izq),
		"muslo_len": (p.muslo_izq as Vector3).distance_to(p.pantorrilla_izq),
		"pant_len": (p.pantorrilla_izq as Vector3).distance_to(p.pie_izq),
		"cab_w": 0.061 * cabeza, "cab_h": 0.065 * cabeza, "cab_d": 0.061 * cabeza,
		"talon": (p.pie_izq as Vector3).y,
	}


## Anillo rectangular en XZ. El primer lado es el frente (-Z).
static func _anillo(y: float, w: float, d: float, corte: float, centro := Vector2.ZERO) -> PackedVector3Array:
	var puntos := PackedVector3Array()
	if corte > 0.0:
		puntos = PackedVector3Array([
			Vector3(-w + corte, y, -d), Vector3(w - corte, y, -d),
			Vector3(w, y, -d + corte), Vector3(w, y, d - corte),
			Vector3(w - corte, y, d), Vector3(-w + corte, y, d),
			Vector3(-w, y, d - corte), Vector3(-w, y, -d + corte),
		])
	else:
		puntos = PackedVector3Array([
			Vector3(-w, y, -d), Vector3(w, y, -d), Vector3(w, y, d), Vector3(-w, y, d),
		])
	for i in puntos.size():
		puntos[i] += Vector3(centro.x, 0, centro.y)
	return puntos


static func _unir(g: G, inferior: PackedVector3Array, superior: PackedVector3Array, col: Color) -> void:
	for i in inferior.size():
		var j := (i + 1) % inferior.size()
		g.cara(inferior[i], inferior[j], superior[j], superior[i], col)


static func _tapar(g: G, anillo: PackedVector3Array, col: Color, normal: Vector3) -> void:
	for i in range(1, anillo.size() - 1):
		g.tri_orientado(anillo[0], anillo[i], anillo[i + 1], col, normal)


static func _volumen(g: G, filas: Array[Vector3], col: Color, corte: float) -> void:
	var prev := _anillo(filas[0].x, filas[0].y, filas[0].z, corte)
	_tapar(g, prev, col, Vector3.DOWN)
	for i in range(1, filas.size()):
		var fila := filas[i]
		var siguiente := _anillo(fila.x, fila.y, fila.z, corte)
		_unir(g, prev, siguiente, col)
		prev = siguiente
	_tapar(g, prev, col, Vector3.UP)


static func _caja(g: G, c: Vector3, t: Vector3, col: Color, lod: int, bisel := 0.05) -> void:
	if lod == 0:
		# bisel = fracción de la dimensión mínima (caja_biselada lo limita a 45%).
		g.caja_biselada(c, t, bisel * minf(t.x, minf(t.y, t.z)), col)
	else:
		g.caja(c, t, col)


# ---------------------------------------------------------------- cadera
static func _cadera(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	var col: Color = perfil.get("inferior", {}).get("color", Color("2e3440"))
	_volumen(g, [
		Vector3(-0.027 * h, d.hw, d.cd * 0.75),
		Vector3(-0.008 * h, d.hw * 1.02, d.cd * 0.80),
		Vector3(0.048 * h, d.hw * 0.95, d.cd * 0.92),
	], col, 0.005 * h if lod == 0 else 0.0)


static func _torso(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	var at: Dictionary = perfil.get("atuendo", {})
	var estilo := str(at.get("estilo", "polera"))
	var col: Color = at.get("color", Color("344831"))
	var acento: Color = at.get("acento", col)
	var banda: Color = at.get("banda", Color.TRANSPARENT)
	var corte := 0.011 * h if lod == 0 else 0.0
	var profundidad: float = d.cd
	var ancho: float = d.cw
	var hombros := _anillo(0.110 * h, ancho, profundidad, corte)
	var cuello := _anillo(0.147 * h, 0.049 * h, profundidad * 0.68, corte)
	var pecho := _anillo(0.061 * h, ancho * 0.98, profundidad, corte)
	var pretina := _anillo(-0.118 * h, d.ww, profundidad, corte)
	var borde := _anillo(-0.150 * h, d.ww * 0.98, profundidad * 0.94, corte)
	_tapar(g, borde, col, Vector3.DOWN)
	_unir(g, borde, pretina, col.darkened(0.12))
	if estilo == "chaleco" and banda.a > 0:
		var banda_abajo := _anillo(-0.061 * h, lerpf(d.ww, ancho * 0.98, 0.318), profundidad, corte)
		var banda_arriba := _anillo(-0.020 * h, lerpf(d.ww, ancho * 0.98, 0.547), profundidad, corte)
		_unir(g, pretina, banda_abajo, col)
		_unir(g, banda_abajo, banda_arriba, banda)
		_unir(g, banda_arriba, pecho, col)
	else:
		_unir(g, pretina, pecho, col)
	_unir(g, pecho, hombros, col)
	_unir(g, hombros, cuello, col)
	_tapar(g, cuello, col, Vector3.UP)

	# Inserciones muy delgadas sobre el paño, con el mismo material de vértices.
	var frente := -profundidad - 0.001 * h
	if estilo == "chaqueta":
		g.cara_orientada(Vector3(-0.031 * h, -0.114 * h, frente),
			Vector3(0.031 * h, -0.114 * h, frente), Vector3(0.039 * h, 0.110 * h, frente),
			Vector3(-0.039 * h, 0.110 * h, frente), acento, Vector3.FORWARD)
		g.cara_orientada(Vector3(-0.039 * h, 0.110 * h, frente),
			Vector3(0.039 * h, 0.110 * h, frente), Vector3(0.028 * h, 0.146 * h, cuello[0].z - 0.001 * h),
			Vector3(-0.028 * h, 0.146 * h, cuello[0].z - 0.001 * h), acento, Vector3.FORWARD)
	elif estilo == "chaleco":
		var base_escote := Vector3(0, 0.050 * h, frente)
		g.tri_orientado(base_escote, Vector3(-0.044 * h, 0.110 * h, frente),
			Vector3(0.044 * h, 0.110 * h, frente), acento, Vector3.FORWARD)
		g.cara_orientada(Vector3(-0.044 * h, 0.110 * h, frente),
			Vector3(0.044 * h, 0.110 * h, frente), Vector3(0.034 * h, 0.144 * h, cuello[0].z - 0.002 * h),
			Vector3(-0.034 * h, 0.144 * h, cuello[0].z - 0.002 * h), acento, Vector3.FORWARD)
		_caja(g, Vector3(0, -0.035 * h, frente), Vector3(0.004 * h, 0.166 * h, 0.001 * h), col.darkened(0.25), 1)

	var acc: Array = perfil.get("accesorios", [])
	if lod < 2 and bool(at.get("capucha", false)):
		_caja(g, Vector3(0, 0.099 * h, profundidad * 0.75),
			Vector3(ancho * 0.94, 0.074 * h, 0.070 * h), col.darkened(0.20), lod, 0.22)
	if acc.has("mochila_negra") or acc.has("mochila_color"):
		var mochila := Color("282426") if acc.has("mochila_negra") else Color("5a4a6a")
		_caja(g, Vector3(0, -0.012 * h, profundidad + 0.041 * h),
			Vector3(ancho * 1.65, 0.280 * h, 0.105 * h), mochila, lod, 0.13)
		for lado in [-1.0, 1.0]:
			_tirante(g, lado * ancho * 0.66, h, profundidad, mochila)
	if acc.has("bolso_beige"):
		var bolsa := Color("dbbb91")
		_tirante(g, ancho * 0.79, h, profundidad, bolsa)
		_caja(g, Vector3(ancho * 1.22, -0.146 * h, -profundidad * 0.52),
			Vector3(0.081 * h, 0.141 * h, 0.051 * h), bolsa, lod, 0.15)


static func _tirante(g: G, x: float, h: float, d: float, col: Color) -> void:
	var z_frente := -d - 0.006 * h
	var x_abajo := x * 1.13
	var ancho := 0.010 * h
	g.cara_orientada(Vector3(x_abajo - ancho, -0.100 * h, z_frente),
		Vector3(x_abajo + ancho, -0.100 * h, z_frente), Vector3(x + ancho, 0.110 * h, z_frente),
		Vector3(x - ancho, 0.110 * h, z_frente), col, Vector3.FORWARD)
	var dorso := Vector3(x, 0.126 * h, d + 0.020 * h)
	var hombro := Vector3(x, 0.147 * h, -d * 0.64)
	g.cara_orientada(Vector3(x - ancho, 0.110 * h, z_frente),
		Vector3(x + ancho, 0.110 * h, z_frente), hombro + Vector3(ancho, 0, 0),
		hombro - Vector3(ancho, 0, 0), col, Vector3.UP)
	g.cara_orientada(hombro - Vector3(ancho, 0, 0),
		hombro + Vector3(ancho, 0, 0), dorso + Vector3(ancho, 0, 0),
		dorso - Vector3(ancho, 0, 0), col, Vector3.UP)


static func _cuello(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	_caja(g, Vector3(0, 0.017 * h, 0), Vector3(0.071 * h, 0.048 * h, 0.064 * h),
		PERFIL.color_piel(perfil), lod, 0.11)


static func _cabeza(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var H: float = d.H
	var piel := PERFIL.color_piel(perfil)
	var pelo := PERFIL.color_pelo(perfil)
	var pelo_d: Dictionary = perfil.get("pelo", {})
	var estilo_pelo := str(pelo_d.get("estilo", "corto"))
	var cw: float = d.cab_w
	var ch: float = d.cab_h
	var cd: float = d.cab_d
	var y_cab: float = 0.068 * H  # centro del cráneo sobre la base del hueso

	var corte := 0.013 * H if lod == 0 else 0.0
	_volumen(g, [
		Vector3(y_cab - ch, cw * 0.83, cd * 0.88),
		Vector3(y_cab - ch * 0.71, cw, cd),
		Vector3(y_cab + ch * 0.56, cw * 0.98, cd),
		Vector3(y_cab + ch, cw * 0.84, cd * 0.86),
	], piel, corte)
	if lod < 2:
		for lado in [-1.0, 1.0]:
			var ojo := Vector3(lado * cw * 0.44, y_cab + ch * 0.075, -cd - 0.001 * H)
			g.disco(ojo, Vector3.FORWARD, 0.0058 * H, 0.001 * H, 7 if lod == 0 else 4, Color("211913"))

	# --- Cabello según estilo ---
	_pelo(g, estilo_pelo, pelo, cw, ch, cd, y_cab, lod, perfil.get("postura") == "mayor")

	# --- Barba ---
	var barba := str(perfil.get("barba", "ninguna"))
	if barba != "ninguna":
		var altura := 0.034 * H if barba == "corta" else 0.057 * H
		_caja(g, Vector3(0, y_cab - ch * 0.82, -cd * 0.62),
			Vector3(cw * 1.84, altura, cd * 0.92), pelo.darkened(0.22), lod, 0.24)

	# --- Accesorios de cabeza ---
	var accs: Array = perfil.get("accesorios", [])
	if accs.has("gorro_trabajo"):
		_caja(g, Vector3(0, y_cab + ch * 0.72, 0), Vector3(cw * 2.15, 0.055 * H, cd * 2.15), Color("d9702c"), lod)
		_caja(g, Vector3(0, y_cab + ch * 0.45, 0), Vector3(cw * 2.05, 0.03 * H, cd * 2.05), Color("d9702c"), lod)
	if accs.has("gorra"):
		_caja(g, Vector3(0, y_cab + ch * 0.78, 0.004 * H), Vector3(cw * 2.1, 0.045 * H, cd * 2.1), Color("3a4140"), lod)
		_caja(g, Vector3(0, y_cab + ch * 0.55, -cd * 1.15), Vector3(cw * 1.7, 0.018 * H, 0.05 * H), Color("3a4140"), lod)
	if accs.has("bandana"):
		_caja(g, Vector3(0, y_cab + ch * 0.35, 0), Vector3(cw * 2.05, 0.035 * H, cd * 2.05), Color("b62c28"), lod)
	if accs.has("lentes"):
		var armazón := Color("26221e")
		_caja(g, Vector3(cw * 0.45, y_cab + ch * 0.08, -cd - 0.004 * H), Vector3(0.034 * H, 0.026 * H, 0.004 * H), armazón, lod)
		_caja(g, Vector3(-cw * 0.45, y_cab + ch * 0.08, -cd - 0.004 * H), Vector3(0.034 * H, 0.026 * H, 0.004 * H), armazón, lod)
		_caja(g, Vector3(0, y_cab + ch * 0.08, -cd - 0.004 * H), Vector3(0.02 * H, 0.008 * H, 0.004 * H), armazón, lod)


static func _pelo(g: G, estilo: String, color: Color, cw: float, ch: float, cd: float, y: float, lod: int, recogido_corto: bool) -> void:
	var ancho := cw * (1.22 if estilo in ["voluminoso", "afro"] else 1.04)
	var alto := ch * (1.46 if estilo in ["voluminoso", "afro"] else 1.37)
	if estilo == "rapado":
		alto = ch * 1.07
	var corte := cw * 0.28 if lod == 0 else 0.0
	var borde := _anillo(y + ch * 0.46, ancho, cd * 1.03, corte, Vector2(0, cd * 0.07))
	for i in borde.size():
		var v := borde[i]
		# Flequillo diagonal y nuca baja: una sola masa de cabello.
		v.y += v.x * 0.31 - maxf(0, v.z) * (0.68 if estilo != "rapado" else 0.18)
		borde[i] = v
	var corona := _anillo(y + alto * 0.82, ancho * 0.98, cd * 1.17, corte)
	var tapa := _anillo(y + alto, ancho * 0.72, cd * 0.81, corte, Vector2(-cw * 0.12, cd * 0.06))
	_unir(g, borde, corona, color)
	_unir(g, corona, tapa, color)
	_tapar(g, tapa, color, Vector3.UP)
	# La base irregular invade el craneo para evitar una franja de cuero cabelludo.
	var interior := _anillo(y + ch * 0.53, cw * 0.59, cd * 0.63, corte)
	_unir(g, interior, borde, color)
	if estilo in ["recogido", "largo"]:
		var largo := ch * (1.12 if recogido_corto or estilo == "largo" else 2.04)
		var centro := Vector2(-cw * 0.57, cd * 1.27)
		var punta := _anillo(y - largo, cw * 0.48, cd * 0.47, corte, centro + Vector2(-cw * 0.15, cd * 0.81))
		var medio := _anillo(y + ch * 0.21, cw * 0.67, cd * 0.70, corte, centro + Vector2(-cw * 0.10, cd * 0.38))
		var raiz := _anillo(y + ch * 1.03, cw * 0.45, cd * 0.51, corte, centro)
		_tapar(g, punta, color, Vector3.DOWN)
		_unir(g, punta, medio, color)
		_unir(g, medio, raiz, color)
		_tapar(g, raiz, color, Vector3.UP)
	elif estilo in ["voluminoso", "afro", "despeinado"]:
		_caja(g, Vector3(-cw * 0.79, y + ch * 0.21, cd * 0.66),
			Vector3(cw * 1.04, ch * 1.74, cd * 1.83), color, lod, 0.22)


# ------------------------------------------------------------------- brazos
static func _color_manga(perfil: Dictionary, brazo_superior: bool) -> Color:
	var at: Dictionary = perfil.get("atuendo", {})
	var col: Color = at.get("color", Color("344831"))
	if at.get("manga", "corta") == "larga":
		return at.get("acento", col) if at.get("estilo") == "chaleco" else col
	return col if brazo_superior else PERFIL.color_piel(perfil)


static func _brazos(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	var largo: float = d.brazo_len
	var corto: bool = perfil.get("atuendo", {}).get("manga", "corta") == "corta"
	var col := _color_manga(perfil, true)
	var w: float = 0.040 * h * d.ctx_m
	var corte := w * 0.17 if lod == 0 else 0.0
	var dobladillo := largo * 0.62 if corto else largo + 0.003 * h
	_volumen(g, [
		Vector3(-0.005 * h, w * 0.67, w * 0.73),
		Vector3(0.028 * h, w, w * 0.88),
		Vector3(dobladillo, w * (0.89 if corto else 0.78), w * 0.74),
	], col, corte)
	if corto:
		_segmento(g, dobladillo - 0.004 * h, largo + 0.003 * h,
			w * 0.68, w * 0.66, 0.84, PERFIL.color_piel(perfil), corte)


static func _antebrazos(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	var w: float = 0.031 * h * d.ctx_m
	_segmento(g, -0.003 * h, d.ante_len + 0.008 * h, w, w * 0.84, 0.91,
		_color_manga(perfil, false), w * 0.17 if lod == 0 else 0.0)


static func _manos(g: G, perfil: Dictionary, d: Dictionary, lod: int, es_izq: bool) -> void:
	var h: float = d.H
	var w: float = 0.030 * h * d.ctx_m
	var piel := PERFIL.color_piel(perfil)
	_volumen(g, [
		Vector3(0.0, w * 0.77, w * 0.72),
		Vector3(0.020 * h, w, w * 0.82),
		Vector3(0.064 * h, w * 0.71, w * 0.75),
	], piel, w * 0.17 if lod == 0 else 0.0)
	if es_izq and perfil.get("accesorios", []).has("bolsa_compras"):
		var bolsa := Color("e0bf93")
		_caja(g, Vector3(0, 0.179 * h, 0), Vector3(0.113 * h, 0.116 * h, 0.074 * h), bolsa, lod, 0.15)
		for lado in [-1.0, 1.0]:
			var a := Vector3(lado * 0.013 * h, 0.048 * h, 0)
			var b := Vector3(lado * 0.038 * h, 0.129 * h, 0)
			g.prisma_entre(a, b, 0.014 * h, 0.014 * h, bolsa.lightened(0.13))


static func _muslos(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	var inf: Dictionary = perfil.get("inferior", {})
	var col: Color = inf.get("color", Color("2e3440"))
	var corto: bool = inf.get("estilo") == "bermuda"
	var ancho: float = 0.047 * h * d.ctx_c
	var rodilla := ancho * 0.84
	var corte := 0.005 * h if lod == 0 else 0.0
	var dobladillo: float = d.muslo_len * 0.57 if corto else d.muslo_len + 0.004 * h
	_segmento(g, -0.026 * h, dobladillo, ancho, rodilla, 1.05, col, corte)
	if corto:
		_segmento(g, dobladillo - 0.003 * h, d.muslo_len + 0.004 * h,
			rodilla * 0.82, rodilla * 0.77, 0.95, PERFIL.color_piel(perfil), corte)


static func _pantorrillas(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	var inf: Dictionary = perfil.get("inferior", {})
	var corto: bool = inf.get("estilo") == "bermuda"
	var col: Color = PERFIL.color_piel(perfil) if corto else inf.get("color", Color("2e3440"))
	var ancho: float = 0.0395 * h * d.ctx_c * (0.77 if corto else 1.0)
	_segmento(g, -0.004 * h, d.pant_len + 0.003 * h, ancho, ancho * 0.82, 1.03,
		col, 0.005 * h if lod == 0 else 0.0)


static func _pies(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var h: float = d.H
	var cal := PERFIL.color_calzado(perfil)
	var tela: Color = cal.get("tela", Color("e8e6df"))
	var suela: Color = cal.get("suela", tela)
	var bota: bool = perfil.get("calzado") == "bota_trabajo"
	var w: float = (0.045 if bota else 0.041) * h * d.ctx_m
	var suelo: float = -d.talon
	var costura := suelo + 0.010 * h
	var z := -0.035 * h
	var corte := 0.007 * h if lod == 0 else 0.0
	# El pie apunta por +Y. Construir los anillos en el eje vertical y
	# rotarlos al espacio del hueso mantiene la suela en el plano del suelo.
	var base := _anillo(suelo, w, 0.068 * h, corte, Vector2(0, z))
	var borde := _anillo(costura, w * 0.99, 0.068 * h, corte, Vector2(0, z))
	var empeine := _anillo(0.007 * h, w * 0.80, 0.046 * h, corte, Vector2(0, -0.010 * h))
	for i in base.size():
		var v := empeine[i]
		v.y -= maxf(0.0, -v.z) * 0.47
		empeine[i] = v
	var giro := Basis(Vector3.RIGHT, PI * 0.5)
	for i in base.size():
		base[i] = giro * base[i]
		borde[i] = giro * borde[i]
		empeine[i] = giro * empeine[i]
	_tapar(g, base, suela, Vector3.FORWARD)
	if lod < 2:
		_unir(g, base, borde, suela)
		_unir(g, borde, empeine, tela)
	else:
		_unir(g, base, empeine, tela)
	_tapar(g, empeine, tela, Vector3.BACK)


static func _segmento(g: G, y0: float, y1: float, w0: float, w1: float,
		profundidad: float, col: Color, corte: float) -> void:
	_volumen(g, [Vector3(y0, w0, w0 * profundidad), Vector3(y1, w1, w1 * profundidad)], col, corte)
