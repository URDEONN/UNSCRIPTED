extends RefCounted
## Constructores de mallas por parte del cuerpo (humanos V1).
##
## Cada parte se construye en el espacio local de su hueso:
## origen en la articulación, +Y a lo largo del hueso (hacia la articulación
## hija), frente del personaje = -Z. El calzado usa el hueso `pie` cuyo
## +Y apunta hacia adelante (-Z mundo) y +Z hacia arriba.
##
## LOD0: cajas biseladas + detalles (ojos, pelo, accesorios).
## LOD1: cajas simples, menos detalles, mismas siluetas.
## LOD2 no usa estas partes: el constructor fusiona una versión mínima.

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
		"brazo_izq", "brazo_der": _brazos(g, perfil, d, lod, nombre.ends_with("izq"))
		"antebrazo_izq", "antebrazo_der": _antebrazos(g, perfil, d, lod, nombre.ends_with("izq"))
		"mano_izq", "mano_der": _manos(g, perfil, d, lod, nombre.ends_with("izq"))
		"muslo_izq", "muslo_der": _muslos(g, perfil, d, lod, nombre.ends_with("izq"))
		"pantorrilla_izq", "pantorrilla_der": _pantorrillas(g, perfil, d, lod, nombre.ends_with("izq"))
		"pie_izq", "pie_der": _pies(g, perfil, d, lod, nombre.ends_with("izq"))
	return g.malla()


## Dimensiones compartidas en metros (H ya incluye altura y escala).
static func _dims(esq: Dictionary, perfil: Dictionary) -> Dictionary:
	var H: float = float(esq.get("H", 1.75))
	var m := PERFIL.multiplicadores(perfil)
	var ctx_t := float(m.torso)
	var ctx_h := float(m.hombro)
	var ctx_m := float(m.miembro)
	var ctx_c := float(m.cadera)
	var t_cabeza := float(m.cabeza)
	return {
		"H": H, "ctx_t": ctx_t, "ctx_h": ctx_h, "ctx_m": ctx_m, "ctx_c": ctx_c, "t_cabeza": t_cabeza,
		# Torso (origen en pecho, +Y arriba; el borde inferior cae ~0.19H).
		"cw": minf(0.105 * H * ctx_t, 0.098 * H * ctx_h + 0.012 * H),
		"ww": 0.080 * H * ctx_t,
		"hw": 0.088 * H * maxf(ctx_c, ctx_t * 0.85),
		"cd": 0.082 * H * ctx_t,
		# Brazos: largo hueso = 0.148H, radio ~0.030H.
		"brazo_len": 0.148 * H * float(m.brazos),
		"ante_len": 0.150 * H * float(m.brazos),
		"brazo_r0": 0.036 * H * ctx_m, "brazo_r1": 0.031 * H * ctx_m,
		"ante_r0": 0.030 * H * ctx_m, "ante_r1": 0.026 * H * ctx_m,
		# Piernas.
		"muslo_len": 0.213 * H * float(m.piernas),
		"pant_len": 0.262 * H * float(m.piernas),
		"muslo_r0": 0.054 * H * ctx_c, "muslo_r1": 0.046 * H * ctx_c,
		"pant_r0": 0.045 * H * ctx_c, "pant_r1": 0.036 * H * ctx_c,
		# Cabeza (origen en base del cráneo).
		"cab_w": 0.048 * H * t_cabeza, "cab_h": 0.072 * H * t_cabeza,
		"cab_d": 0.050 * H * t_cabeza,
		# Calzado (hueso pie: +Y adelante, +Z arriba).
		"pie_len": 0.150 * H, "pie_w": 0.092 * H * ctx_m, "pie_h": 0.052 * H,
	}


static func _caja(g: G, c: Vector3, t: Vector3, col: Color, lod: int, bisel := 0.05) -> void:
	if lod == 0:
		# bisel = fracción de la dimensión mínima (caja_biselada lo limita a 45%).
		g.caja_biselada(c, t, bisel * minf(t.x, minf(t.y, t.z)), col)
	else:
		g.caja(c, t, col)


# ---------------------------------------------------------------- cadera
static func _cadera(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var H: float = d.H
	var inf: Dictionary = perfil.get("inferior", {})
	var col: Color = inf.get("color", Color("2e3440"))
	# Pelvis: bloque bajo el torso que cubre la cadera (shorts/pantalón).
	_caja(g, Vector3(0, -0.015 * H, 0), Vector3(d.hw * 2.0 * 1.02, 0.10 * H, d.cd * 2.0 * 1.02), col, lod)
	# Bolsillo lateral del bolso (accesorio bolso_beige).
	if perfil.get("accesorios", []).has("bolso_beige"):
		var beige := Color("c9b98f")
		_caja(g, Vector3(0.105 * H, -0.03 * H, 0.01 * H), Vector3(0.075 * H, 0.10 * H, 0.05 * H), beige, lod)
		_caja(g, Vector3(0.105 * H, 0.02 * H, 0.01 * H), Vector3(0.08 * H, 0.02 * H, 0.055 * H), beige.lightened(0.12), lod)


# ----------------------------------------------------------------- torso
static func _torso(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var H: float = d.H
	var at: Dictionary = perfil.get("atuendo", {})
	var estilo := str(at.get("estilo", "polera"))
	var manga := str(at.get("manga", "corta"))
	var col_prenda: Color = at.get("color", Color("4a7a4f"))
	var col_acento: Color = at.get("acento", col_prenda)
	var piel := PERFIL.color_piel(perfil)

	# --- Bloques base del torso (trapezoide: pecho ancho, cintura, cadera) ---
	var y_pecho := 0.045 * H
	var y_cint := -0.062 * H
	var y_cad := -0.150 * H
	var bloque := func(c: Vector3, w: float, h: float, dep: float, col: Color) -> void:
		_caja(g, c, Vector3(w * 2.0, h, dep * 2.0), col, lod)

	var usa_dos_telas := estilo in ["chaqueta", "chaleco"]
	var col_base := col_acento if usa_dos_telas else col_prenda
	var col_exterior := col_prenda if usa_dos_telas else col_base

	# Polera/camisa interior.
	bloque.call(Vector3(0, y_pecho, 0), d.cw * 0.97, 0.150 * H, d.cd * 0.97, col_base)
	bloque.call(Vector3(0, y_cint, 0), d.ww * 0.97, 0.135 * H, d.cd * 0.90, col_base)
	bloque.call(Vector3(0, y_cad, 0), d.hw * 0.95, 0.095 * H, d.cd * 0.90, col_base)

	if usa_dos_telas:
		# Chaqueta/chaleco:Shell exterior que deja ver la base en cuello y dobladillo.
		var grosor := 0.012 * H
		bloque.call(Vector3(0, y_pecho + grosor * 0.4, 0), d.cw, 0.150 * H, d.cd, col_exterior)
		bloque.call(Vector3(0, y_cint, 0), d.ww, 0.135 * H, d.cd * 1.04, col_exterior)
		bloque.call(Vector3(0, y_cad, 0), d.hw, 0.095 * H, d.cd * 1.04, col_exterior)
		if estilo == "chaleco":
			# Escote y dobladillo de la camisa interior.
			_caja(g, Vector3(0, 0.115 * H, -0.005 * H), Vector3(0.055 * H, 0.028 * H, 0.01 * H), col_base.lightened(0.15), lod)
			_caja(g, Vector3(0, -0.155 * H, -0.005 * H), Vector3(d.hw * 1.1, 0.02 * H, 0.01 * H), col_base, lod)
		else:
			# Cuello de la chaqueta + solapa.
			_caja(g, Vector3(0, 0.118 * H, -0.01 * H), Vector3(0.075 * H, 0.035 * H, 0.075 * H), col_exterior, lod)
			_caja(g, Vector3(0, 0.095 * H, -d.cd - 0.004 * H), Vector3(0.02 * H, 0.10 * H, 0.008 * H), col_exterior.darkened(0.15), lod)
		# Banda reflectante (chaleco reflectante del trabajador).
		var banda: Color = at.get("banda", Color.TRANSPARENT)
		if banda.a > 0.0:
			_caja(g, Vector3(0, -0.01 * H, -d.cd - 0.006 * H), Vector3(d.ww * 1.7, 0.028 * H, 0.008 * H), banda, lod)
			_caja(g, Vector3(0, -0.01 * H, d.cd + 0.006 * H), Vector3(d.ww * 1.7, 0.028 * H, 0.008 * H), banda, lod)
	else:
		# Cuello de polera/polo/polerón.
		var collar_h := 0.035 * H if estilo == "polo" else 0.022 * H
		_caja(g, Vector3(0, 0.115 * H, -0.005 * H), Vector3(0.070 * H, collar_h, 0.070 * H), col_prenda.darkened(0.08), lod)

	# Detalles del polerón: capucha a la espalda y bolsillo.
	if estilo == "poleron":
		# Capucha recogida visible sobre la espalda.
		_caja(g, Vector3(0, 0.125 * H, d.cd * 0.55), Vector3(d.cw * 0.72, 0.085 * H, 0.075 * H), col_prenda.darkened(0.12), lod)
		_caja(g, Vector3(0, 0.095 * H, d.cd * 0.62), Vector3(d.cw * 0.5, 0.05 * H, 0.06 * H), col_prenda.darkened(0.2), lod)
		if bool(at.get("bolsillo", false)):
			_caja(g, Vector3(0, -0.095 * H, -d.cd * 0.75), Vector3(d.ww * 1.1, 0.075 * H, 0.018 * H), col_prenda.lightened(0.08), lod)
		# Cordones de la capucha a los lados del cuello.
		_caja(g, Vector3(d.cw * 0.42, 0.075 * H, -d.cd * 0.8), Vector3(0.012 * H, 0.09 * H, 0.012 * H), col_acento, lod)
		_caja(g, Vector3(-d.cw * 0.42, 0.075 * H, -d.cd * 0.8), Vector3(0.012 * H, 0.09 * H, 0.012 * H), col_acento, lod)

	# Tirantes de la mochila (dos bandas sobre los hombros al pecho).
	if perfil.get("accesorios", []).has("mochila_negra"):
		var negro := Color("232323")
		for lado in [-1.0, 1.0]:
			var bx: float = lado * d.cw * 0.55
			_caja_orientada(g, Vector3(bx, 0.095 * H, -d.cd * 0.85), Vector3(0.028 * H, 0.125 * H, 0.012 * H),
				Basis.from_euler(Vector3(0.18 * lado, 0, 0.10 * lado)), negro, lod)
	# Mochila en la espalda.
	if perfil.get("accesorios", []).has("mochila_negra") or perfil.get("accesorios", []).has("mochila_color"):
		var mc := Color("232323") if perfil.get("accesorios", []).has("mochila_negra") else Color("5a4a6a")
		_caja(g, Vector3(0, -0.01 * H, d.cd * 1.25 + 0.045 * H), Vector3(d.cw * 1.05, 0.30 * H, 0.10 * H), mc, lod)
		_caja(g, Vector3(0, 0.10 * H, d.cd * 1.25 + 0.045 * H), Vector3(d.cw * 0.8, 0.09 * H, 0.105 * H), mc.darkened(0.15), lod)
		_caja(g, Vector3(0, -0.145 * H, d.cd * 1.25 + 0.045 * H), Vector3(d.cw * 0.7, 0.05 * H, 0.10 * H), mc.lightened(0.1), lod)


static func _caja_orientada(g: G, c: Vector3, t: Vector3, basis: Basis, col: Color, lod: int) -> void:
	if lod == 0:
		g.caja_orientada(c, t, basis, col)
	else:
		g.caja_orientada(c, t, basis, col)


# ---------------------------------------------------------------- cuello
static func _cuello(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var H: float = d.H
	var piel := PERFIL.color_piel(perfil)
	# El cuello asciende (+Y) desde el pecho hasta la base del cráneo para evitar cabeza flotante.
	g.cilindro_eje(Vector3(0, -0.02 * H, 0), Vector3(0, 1, 0), 0.038 * H, 0.090 * H, 6 if lod == 0 else 5, piel)
	# Cuello de la prenda (puede sobresalir del cuello).
	var at: Dictionary = perfil.get("atuendo", {})
	var estilo := str(at.get("estilo", "polera"))
	if estilo in ["poleron", "chaqueta", "chaleco"]:
		var col: Color = at.get("color", Color("4a7a4f"))
		_caja(g, Vector3(0, 0.015 * H, 0), Vector3(0.085 * H, 0.045 * H, 0.085 * H), col.darkened(0.06), lod)


# ---------------------------------------------------------------- cabeza
static func _cabeza(g: G, perfil: Dictionary, d: Dictionary, lod: int) -> void:
	var H: float = d.H
	var piel := PERFIL.color_piel(perfil)
	var pelo := PERFIL.color_pelo(perfil)
	var pelo_d: Dictionary = perfil.get("pelo", {})
	var estilo_pelo := str(pelo_d.get("estilo", "corto"))
	var cw: float = d.cab_w
	var ch: float = d.cab_h
	var cd: float = d.cab_d
	var y_cab: float = 0.082 * H  # centro del cráneo sobre la base del hueso

	# Cráneo: caja biselada (bordes suavizados, silueta cúbica estilizada).
	_caja(g, Vector3(0, y_cab, 0.004 * H), Vector3(cw * 2.0, ch * 2.0, cd * 2.0), piel, lod, 0.18)
	# Mandíbula / mentón: bloque inferior ligeramente más estrecho.
	_caja(g, Vector3(0, y_cab - ch * 0.72, -0.002 * H), Vector3(cw * 1.7, ch * 0.55, cd * 1.55), piel, lod, 0.14)
	# Orejas.
	_caja(g, Vector3(cw * 1.02, y_cab - ch * 0.05, 0), Vector3(0.012 * H, 0.035 * H, 0.03 * H), piel.darkened(0.04), lod)
	_caja(g, Vector3(-cw * 1.02, y_cab - ch * 0.05, 0), Vector3(0.012 * H, 0.035 * H, 0.03 * H), piel.darkened(0.04), lod)
	# Ojos pequeños y oscuros al frente (-Z).
	if lod <= 1:
		var ojo := Color("1c1a18")
		var ey: float = y_cab + ch * 0.08
		_caja(g, Vector3(cw * 0.45, ey, -cd - 0.002 * H), Vector3(0.016 * H, 0.020 * H, 0.006 * H), ojo, lod)
		_caja(g, Vector3(-cw * 0.45, ey, -cd - 0.002 * H), Vector3(0.016 * H, 0.020 * H, 0.006 * H), ojo, lod)

	# --- Cabello según estilo ---
	_pelo(g, estilo_pelo, pelo, cw, ch, cd, y_cab, lod)

	# --- Barba ---
	var barba := str(perfil.get("barba", "ninguna"))
	if barba != "ninguna":
		var largo := 0.030 * H if barba == "corta" else 0.055 * H
		_caja(g, Vector3(0, y_cab - ch * 0.62, -cd * 0.82), Vector3(cw * 1.55, largo, 0.020 * H), pelo.darkened(0.15), lod)
		if barba == "larga":
			_caja(g, Vector3(0, y_cab - ch * 0.85, -cd * 0.6), Vector3(cw * 1.2, 0.05 * H, 0.03 * H), pelo.darkened(0.15), lod)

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


static func _pelo(g: G, estilo: String, color: Color, cw: float, ch: float, cd: float, y: float, lod: int) -> void:
	var H: float = ch / 0.072  # approx; solo para proporciones internas
	match estilo:
		"rapado":
			_capa_pelo(g, color, cw, ch, cd, y, 0.92, 0.016, lod)
		"corto":
			_capa_pelo(g, color, cw, ch, cd, y, 0.62, 0.030, lod)
		"corto_volumen":
			_capa_pelo(g, color, cw, ch, cd, y, 0.70, 0.048, lod)
			# Laterales y patillas.
			_caja(g, Vector3(cw * 0.95, y + ch * 0.25, -cd * 0.1), Vector3(0.018 * H, 0.05 * H, 0.05 * H), color, lod)
			_caja(g, Vector3(-cw * 0.95, y + ch * 0.25, -cd * 0.1), Vector3(0.018 * H, 0.05 * H, 0.05 * H), color, lod)
		"voluminoso":
			_capa_pelo(g, color, cw, ch, cd, y, 0.78, 0.065, lod)
			# Copete superior.
			_caja(g, Vector3(0, y + ch * 1.02, -cd * 0.15), Vector3(cw * 1.7, 0.05 * H, cd * 1.5), color.lightened(0.05), lod)
		"recogido":
			_capa_pelo(g, color, cw, ch, cd, y, 0.55, 0.028, lod)
			# Moño en la parte trasera superior.
			_esfera(g, Vector3(0, y + ch * 0.95, cd * 0.85), 0.036 * H, 0.030 * H, color, lod)
		"largo":
			_capa_pelo(g, color, cw, ch, cd, y, 0.60, 0.030, lod)
			# Caída trasera hasta la nuca.
			_caja(g, Vector3(0, y - ch * 0.55, cd * 0.95), Vector3(cw * 1.9, 0.16 * H, 0.035 * H), color, lod)
			_caja(g, Vector3(0, y - ch * 0.9, cd * 0.8), Vector3(cw * 1.5, 0.06 * H, 0.03 * H), color, lod)
		"despeinado":
			_capa_pelo(g, color, cw, ch, cd, y, 0.66, 0.045, lod)
			# Mechones asimétricos.
			_caja_orientada(g, Vector3(cw * 0.4, y + ch * 1.05, -cd * 0.3), Vector3(0.03 * H, 0.06 * H, 0.03 * H), Basis.from_euler(Vector3(0.4, 0, -0.5)), color, lod)
			_caja_orientada(g, Vector3(-cw * 0.5, y + ch * 1.0, cd * 0.2), Vector3(0.035 * H, 0.05 * H, 0.03 * H), Basis.from_euler(Vector3(-0.3, 0, 0.6)), color, lod)
		"afro":
			_esfera(g, Vector3(0, y + ch * 0.75, 0), cw * 1.35, ch * 1.15, color, lod)


## Capa de pelo: cubre completamente la coronilla (+ch) sin dejar calva superior.
static func _capa_pelo(g: G, color: Color, cw: float, ch: float, cd: float, y: float, frac: float, alto: float, lod: int) -> void:
	var H: float = ch / 0.072
	var y_techo := y + ch * maxf(0.96, frac + 0.25)
	# Techo sobre la parte superior del cráneo.
	_caja(g, Vector3(0, y_techo, cd * 0.06), Vector3(cw * 2.12, maxf(alto, 0.038 * H), cd * 2.12), color, lod)
	# Panel trasero (nuca).
	_caja(g, Vector3(0, y_techo - alto * 0.85, cd * 0.98), Vector3(cw * 2.08, alto * 2.2, 0.032 * H), color, lod)
	# Laterales.
	_caja(g, Vector3(cw * 1.02, y_techo - alto * 0.55, cd * 0.12), Vector3(0.028 * H, alto * 1.6, cd * 1.85), color, lod)
	_caja(g, Vector3(-cw * 1.02, y_techo - alto * 0.55, cd * 0.12), Vector3(0.028 * H, alto * 1.6, cd * 1.85), color, lod)
	# Flequillo sobre la frente.
	_caja(g, Vector3(0, y_techo - alto * 0.25, -cd * 0.96), Vector3(cw * 2.02, alto * 1.0, 0.032 * H), color, lod)


## Esfera low-poly (lathe) centrada, radios rx/ry en metros.
static func _esfera(g: G, centro: Vector3, rx: float, ry: float, color: Color, lod: int) -> void:
	var lados := 8 if lod == 0 else 6
	var perfil := [Vector2(0.001, -ry), Vector2(rx * 0.55, -ry * 0.82), Vector2(rx * 0.92, -ry * 0.35),
		Vector2(rx, 0.0), Vector2(rx * 0.92, ry * 0.35), Vector2(rx * 0.55, ry * 0.82), Vector2(0.001, ry)]
	g.lathe(centro, perfil, lados, color)


# ------------------------------------------------------------------- brazos
static func _color_manga(perfil: Dictionary, brazo_superior: bool) -> Color:
	var at: Dictionary = perfil.get("atuendo", {})
	var estilo := str(at.get("estilo", "polera"))
	var manga := str(at.get("manga", "corta"))
	var piel := PERFIL.color_piel(perfil)
	if manga == "larga":
		return at.get("color", Color("4a7a4f")) if estilo != "chaleco" else at.get("acento", Color("d9d2c2"))
	# Manga corta: solo el tercio superior del brazo lleva tela.
	return at.get("color", Color("4a7a4f")) if brazo_superior else piel


static func _brazos(g: G, perfil: Dictionary, d: Dictionary, lod: int, es_izq: bool) -> void:
	var H: float = d.H
	var manga := str(perfil.get("atuendo", {}).get("manga", "corta"))
	var piel := PERFIL.color_piel(perfil)
	var col := _color_manga(perfil, true)
	var largo: float = d.brazo_len
	# Manguita de manga corta (30% superior).
	var cubre := manga == "larga"
	var y0 := 0.0
	var y1: float = largo * (1.0 if cubre else 0.38)
	_limb(g, y0, y1, d.brazo_r0, d.brazo_r1, col if cubre or manga == "corta" else piel, lod, 7 if lod == 0 else 5)
	if not cubre:
		_limb(g, y1, largo, d.brazo_r1 * 0.92, d.brazo_r1 * 0.8, piel, lod, 7 if lod == 0 else 5)
	# Hombrera/deltoide: pequeña esfera en el hombro.
	if lod == 0:
		_esfera(g, Vector3(0, 0.005 * H, 0), d.brazo_r0 * 1.25, d.brazo_r0 * 1.15, col if cubre else piel, lod)


static func _antebrazos(g: G, perfil: Dictionary, d: Dictionary, lod: int, es_izq: bool) -> void:
	var manga := str(perfil.get("atuendo", {}).get("manga", "corta"))
	var piel := PERFIL.color_piel(perfil)
	var col := _color_manga(perfil, false)
	var largo: float = d.ante_len
	var cubre := manga == "larga"
	var y0 := 0.0
	var y1: float = largo * (1.0 if cubre else 0.15)
	_limb(g, y0, y1, d.ante_r0, d.ante_r1, col if cubre else piel, lod, 7 if lod == 0 else 5)
	if not cubre:
		_limb(g, y1, largo, d.ante_r1 * 0.95, d.ante_r1 * 0.85, piel, lod, 7 if lod == 0 else 5)
	# Puño de la manga larga.
	if cubre and lod == 0:
		_caja(g, Vector3(0, largo - 0.015 * d.H, 0), Vector3(d.ante_r0 * 2.15, 0.028 * d.H, d.ante_r0 * 2.15), col.darkened(0.12), lod)


static func _manos(g: G, perfil: Dictionary, d: Dictionary, lod: int, es_izq: bool) -> void:
	var H: float = d.H
	var piel := PERFIL.color_piel(perfil)
	var largo := 0.072 * H
	# Mano geométrica simplificada: palma + pulgar.
	_caja(g, Vector3(0, largo * 0.45, -0.004 * H), Vector3(0.055 * H * d.ctx_m, largo * 0.8, 0.034 * H * d.ctx_m), piel, lod, 0.3)
	if lod == 0:
		_caja(g, Vector3(0.028 * H * (1.0 if es_izq else -1.0), largo * 0.3, -0.008 * H), Vector3(0.018 * H, 0.03 * H, 0.022 * H), piel, lod)
	# Bolsa de compras en la mano izquierda (accesorio H04).
	if es_izq and perfil.get("accesorios", []).has("bolsa_compras"):
		var bag := Color("8a6a4a")
		_caja(g, Vector3(0, largo + 0.05 * H, 0.03 * H), Vector3(0.09 * H, 0.11 * H, 0.06 * H), bag, lod)
		_caja(g, Vector3(0, largo + 0.005 * H, 0.03 * H), Vector3(0.095 * H, 0.02 * H, 0.065 * H), bag.darkened(0.15), lod)


# ------------------------------------------------------------------- piernas
static func _muslos(g: G, perfil: Dictionary, d: Dictionary, lod: int, es_izq: bool) -> void:
	var H: float = d.H
	var inf: Dictionary = perfil.get("inferior", {})
	var col_pant: Color = inf.get("color", Color("2e3440"))
	var piel := PERFIL.color_piel(perfil)
	var estilo := str(inf.get("estilo", "pantalon"))
	var largo: float = d.muslo_len
	if estilo == "bermuda":
		# Shorts: tela en la mitad superior, piel abajo.
		_limb(g, 0.0, largo * 0.55, d.muslo_r0, d.muslo_r1, col_pant, lod, 7 if lod == 0 else 5)
		_limb(g, largo * 0.55, largo, d.muslo_r1 * 0.95, d.muslo_r1 * 0.85, piel, lod, 7 if lod == 0 else 5)
	else:
		_limb(g, 0.0, largo, d.muslo_r0, d.muslo_r1, col_pant, lod, 7 if lod == 0 else 5)


static func _pantorrillas(g: G, perfil: Dictionary, d: Dictionary, lod: int, es_izq: bool) -> void:
	var inf: Dictionary = perfil.get("inferior", {})
	var col_pant: Color = inf.get("color", Color("2e3440"))
	var piel := PERFIL.color_piel(perfil)
	var estilo := str(inf.get("estilo", "pantalon"))
	var largo: float = d.pant_len
	var col := piel if estilo == "bermuda" else col_pant
	_limb(g, -0.012 * d.H, largo, d.pant_r0, d.pant_r1, col, lod, 7 if lod == 0 else 5)


static func _pies(g: G, perfil: Dictionary, d: Dictionary, lod: int, es_izq: bool) -> void:
	var H: float = d.H
	var cal := PERFIL.color_calzado(perfil)
	var tela: Color = cal.get("tela", Color("e8e6df"))
	var suela: Color = cal.get("suela", Color("b9b4a8"))
	var detalle: Color = cal.get("detalle", Color("9a948a"))
	var len_pie: float = d.pie_len
	var ancho: float = d.pie_w
	var alto: float = d.pie_h
	# Eje del hueso pie: +Y = largo del pie (adelante), +Z = arriba.
	var y_tacon := 0.012 * H
	var y_punta: float = len_pie * 0.92
	# Suela.
	_caja(g, Vector3(0, (y_tacon + y_punta) * 0.5, 0.008 * H), Vector3(ancho, len_pie * 1.02, 0.022 * H), suela, lod)
	# Empeine.
	_caja(g, Vector3(0, len_pie * 0.42, alto * 0.55), Vector3(ancho * 0.92, len_pie * 0.72, alto * 0.8), tela, lod, 0.3)
	# Taco/contrafuerte.
	_caja(g, Vector3(0, y_tacon + 0.02 * H, alto * 0.5), Vector3(ancho * 0.9, 0.05 * H, alto * 0.9), detalle, lod)
	# Punta.
	_caja(g, Vector3(0, y_punta - 0.015 * H, alto * 0.5), Vector3(ancho * 0.86, 0.05 * H, alto * 0.75), tela, lod)
	# Botas: caña que sube por la pantorrilla.
	if str(perfil.get("calzado", "")) == "bota_trabajo":
		_caja(g, Vector3(0, 0.02 * H, alto * 1.6), Vector3(ancho * 1.02, 0.16 * H, alto * 1.1), tela.darkened(0.05), lod)
		_caja(g, Vector3(0, 0.02 * H, alto * 2.1), Vector3(ancho * 1.04, 0.03 * H, alto * 0.4), suela, lod)
	elif str(perfil.get("calzado", "")) == "zapato_mayor":
		_caja(g, Vector3(0, 0.015 * H, alto * 1.4), Vector3(ancho * 0.95, 0.07 * H, alto * 0.8), tela.darkened(0.1), lod)


# ------------------------------------------------------------- utilidades
## Miembro cilíndrico levemente ahusado a lo largo de +Y local (lathe 7 lados).
static func _limb(g: G, y0: float, y1: float, r0: float, r1: float, color: Color, lod: int, lados: int) -> void:
	if y1 <= y0 + 0.001:
		return
	# Perfil de lathe: (radio, y). El hueso crece hacia +Y.
	var perfil := [Vector2(r0, y0), Vector2(lerpf(r0, r1, 0.5), (y0 + y1) * 0.5), Vector2(r1, y1)]
	# lathe gira alrededor del eje Y pasando por `centro`; centramos en el hueso.
	g.lathe(Vector3.ZERO, perfil, lados, color)


## Pantorrilla con vientre (3 perfiles: rodilla, panza, tobillo).
static func _gemelo(g: G, y0: float, y1: float, r0: float, r1: float, color: Color, lod: int) -> void:
	var mid := (y0 + y1) * 0.5
	var panza := r0 * 1.22
	var perfil := [
		Vector2(r1 * 0.9, y0),
		Vector2(panza, y0 + (y1 - y0) * 0.38),
		Vector2(r0 * 0.96, mid),
		Vector2(r1 * 0.92, y1),
	]
	g.lathe(Vector3.ZERO, perfil, 7 if lod == 0 else 5, color)
