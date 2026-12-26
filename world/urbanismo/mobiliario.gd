extends Node3D
## Equipamiento urbano procedural instanciado con MultiMeshInstance3D:
## farol, poste_electrico, basurero, banca, paradero, bolardo, jardinera,
## arbol_urbano, reja, hidrante, letrero_calle, barrera_vial.
## Incluye alumbrado nocturno dirigido con cabezas emisivas rotadas y pools acotados:
## hasta 36 SpotLight3D (faroles, plazas y reflectores) + 12 OmniLight3D suaves de ventana.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Vivero = preload("res://world/vegetation/vivero.gd")

const MAX_LUCES_CALLE := 36
const MAX_LUCES_VENTANA := 12
const PRESUPUESTO_CALLE := [12, 24, 36]
const PRESUPUESTO_VENTANA := [0, 6, 12]
const ACERO := Color(.26, .29, .30, .8)
const GRIS := Color(.46, .48, .50, .8)
const MADERA := Color(.44, .31, .21, .1)
const VERDE := Color("4f5a33")
const ROJO := Color("8e362e")
const AZUL := Color("335066")
const AMARILLO := Color("b5923c")
const HORMIGON := Color(.55, .53, .48, .7)
const TIERRA_OSC := Color(.34, .28, .20, .9)
const TRONCO := Color(.33, .24, .17, .1)

var material := ShaderMaterial.new()
var _mat_agua := ShaderMaterial.new()
var _mat_hojas := ShaderMaterial.new()
var _vivero := Vivero.new()
var _cache_especies: Dictionary = {}
var _mallas_arbol: Array[ArrayMesh] = []
var _malla_agua_mob: ArrayMesh = null
var _mat_foco_calido_on := StandardMaterial3D.new()
var _mat_foco_frio_on := StandardMaterial3D.new()
var _mat_foco_off := StandardMaterial3D.new()
var _mallas: Dictionary = {}
var _malla_foco: BoxMesh
var _revision_cache := -1
var _ciudad_id_cache := -1
var _lum_mob: Array[Dictionary] = []
var _lum_edif: Array[Dictionary] = []
var _vent_pos: Array[Vector3] = []
var _pool_calle: Array[SpotLight3D] = []
var _pool_ventanas: Array[OmniLight3D] = []
var _focos_calidos: MultiMeshInstance3D = null
var _focos_frios: MultiMeshInstance3D = null
var _noche_actual := false
var _ultimo_foco := Vector3.INF
var _ultima_calidad := -1

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")
	_mat_agua.shader = preload("res://rendering/shaders/agua.gdshader")
	var viv := Vivero.new()
	_mat_hojas.shader = preload("res://rendering/shaders/vegetacion.gdshader")
	_mat_hojas.set_shader_parameter("follaje", viv.textura())
	_mallas_arbol.append(viv.arbol(2, 0))
	_mallas_arbol.append(viv.arbol(0, 1))
	_mat_foco_calido_on.albedo_color = Color("ffd996")
	_mat_foco_calido_on.emission_enabled = true
	_mat_foco_calido_on.emission = Color("ffbc58")
	_mat_foco_calido_on.emission_energy_multiplier = 2.6
	_mat_foco_calido_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_foco_frio_on.albedo_color = Color("eef4ff")
	_mat_foco_frio_on.emission_enabled = true
	_mat_foco_frio_on.emission = Color("cfe2ff")
	_mat_foco_frio_on.emission_energy_multiplier = 2.8
	_mat_foco_frio_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_foco_off.albedo_color = Color("8f8b80")
	_malla_foco = BoxMesh.new()
	_malla_foco.size = Vector3.ONE
	for i in MAX_LUCES_CALLE:
		var luz := SpotLight3D.new()
		luz.light_color = Color("ffca7a")
		luz.light_energy = 5.4
		luz.spot_range = 15.5
		luz.spot_angle = 62.0
		luz.spot_attenuation = 1.65
		luz.spot_angle_attenuation = 1.45
		luz.shadow_enabled = false
		luz.visible = false
		add_child(luz)
		_pool_calle.append(luz)
	for i in MAX_LUCES_VENTANA:
		var lv := OmniLight3D.new()
		lv.light_color = Color("ffc878")
		lv.light_energy = 0.65
		lv.omni_range = 6.2
		lv.omni_attenuation = 1.85
		lv.shadow_enabled = false
		lv.visible = false
		add_child(lv)
		_pool_ventanas.append(lv)

func obtener_malla_arbol(especie: String, copa := "estandar", edad := "maduro", semilla := 0) -> ArrayMesh:
	var esp_k := especie if Vivero.ESPECIES.has(especie) else "quillay"
	var cop_k := copa if copa in Vivero.COPAS_ORDEN else "estandar"
	var ed_k := edad if edad in Vivero.EDADES_ORDEN else "maduro"
	var var_s := posmod(semilla, 3)
	var clave := "%s|%s|%s|%d" % [esp_k, cop_k, ed_k, var_s]
	if not _cache_especies.has(clave):
		_cache_especies[clave] = _vivero.arbol_especie(esp_k, var_s, cop_k, ed_k)
	return _cache_especies[clave]

func sincronizar_revision(rev: int) -> void:
	_revision_cache = rev

func forzar_reconstruccion() -> void:
	_revision_cache = -1
	_ciudad_id_cache = -1

func limpiar() -> void:
	_revision_cache = -1
	_ciudad_id_cache = -1
	for c in get_children():
		if c is MultiMeshInstance3D:
			remove_child(c)
			c.queue_free()
	_lum_mob.clear()
	_lum_edif.clear()
	_vent_pos.clear()
	_focos_calidos = null
	_focos_frios = null
	_ultimo_foco = Vector3.INF
	for l: SpotLight3D in _pool_calle:
		l.visible = false
	for lv: OmniLight3D in _pool_ventanas:
		lv.visible = false

func _malla(tipo: String) -> ArrayMesh:
	if _mallas.has(tipo):
		return _mallas[tipo]
	var g := Geo.new()
	match tipo:
		"farol":
			g.vara(Vector3(0, 0, 0), Vector3(0, 5.2, 0), 0.085, 0.055, ACERO, 6)
			g.vara(Vector3(0, 5.1, 0), Vector3(0, 5.1, 1.05), 0.05, 0.04, ACERO, 5)
			_caja(g, 0, 5.05, 1.15, 0.52, 0.14, 0.34, ACERO)
		"poste_electrico":
			g.vara(Vector3(0, 0, 0), Vector3(0, 7.6, 0), 0.12, 0.085, HORMIGON, 6)
			_caja(g, 0, 7.1, 0, 1.85, 0.12, 0.12, MADERA)
			for x: float in [-0.75, 0.0, 0.75]:
				_caja(g, x, 7.22, 0, 0.12, 0.18, 0.12, GRIS)
		"basurero":
			g.vara(Vector3(0, 0, 0), Vector3(0, 0.92, 0), 0.24, 0.27, ACERO, 6)
			_caja(g, 0, 0.96, 0, 0.52, 0.12, 0.52, VERDE)
		"banca":
			# Banca realista con patas de acero, apoyabrazos y listones separados de madera.
			for sx: float in [-0.68, 0.68]:
				_caja(g, sx, 0.22, 0.16, 0.075, 0.44, 0.085, ACERO)
				_caja(g, sx, 0.42, -0.18, 0.075, 0.84, 0.085, ACERO)
				_caja(g, sx, 0.40, 0.0, 0.065, 0.06, 0.42, ACERO)
				_caja(g, sx, 0.62, 0.01, 0.055, 0.05, 0.44, ACERO)
				_caja(g, sx, 0.52, 0.18, 0.055, 0.20, 0.055, ACERO)
			for sz_b: float in [-0.12, 0.0, 0.12]:
				_caja(g, 0, 0.46, sz_b, 1.65, 0.05, 0.095, MADERA)
			for sy_b: float in [0.64, 0.80]:
				_caja(g, 0, sy_b, -0.22, 1.65, 0.11, 0.048, MADERA)
		"paradero":
			_caja(g, 0, 0.06, 0, 3.6, 0.12, 1.6, HORMIGON)
			for sx: float in [-1.6, 1.6]:
				_caja(g, sx, 1.25, -0.58, 0.10, 2.4, 0.10, ACERO)
			_caja(g, 0, 1.22, -0.62, 3.2, 2.1, 0.08, Color(.45, .58, .66, .6))
			_caja(g, 0, 2.48, -0.05, 3.8, 0.14, 1.75, AZUL)
			_caja(g, 0, 0.48, -0.2, 2.4, 0.08, 0.40, MADERA)
			g.vara(Vector3(1.85, 0, 0.55), Vector3(1.85, 2.55, 0.55), 0.04, 0.04, GRIS, 5)
			_caja(g, 1.85, 2.42, 0.55, 0.44, 0.56, 0.08, AZUL)
		"bolardo":
			g.vara(Vector3(0, 0, 0), Vector3(0, 0.85, 0), 0.09, 0.08, ACERO, 6)
			g.vara(Vector3(0, 0.68, 0), Vector3(0, 0.78, 0), 0.095, 0.095, AMARILLO, 6)
		"jardinera":
			_caja(g, 0, 0.28, 0, 1.48, 0.56, 0.74, HORMIGON)
			_caja(g, 0, 0.54, 0, 1.28, 0.08, 0.54, TIERRA_OSC)
			var rng_j := RandomNumberGenerator.new()
			rng_j.seed = 9183
			for i in 4:
				var px := lerpf(-0.44, 0.44, float(i) / 3.0) + rng_j.randf_range(-0.06, 0.06)
				var pz := rng_j.randf_range(-0.10, 0.10)
				var p_base := Vector3(px, 0.54, pz)
				var verde_j := Color("525c34").lerp(Color("76824b"), rng_j.randf())
				var alto_j := rng_j.randf_range(0.32, 0.58)
				g.vara(p_base - Vector3.UP * 0.06, p_base + Vector3.UP * alto_j, 0.18, 0.10, verde_j.darkened(0.24), 5)
				for j in 4:
					var lado_j := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(j) / 4.0 + rng_j.randf_range(-0.3, 0.3))
					var cen_j := p_base + Vector3.UP * alto_j + lado_j * 0.08
					var cruz_j := lado_j.cross(Vector3.UP) * 0.12
					g.cara(cen_j - cruz_j - lado_j * 0.16, cen_j + cruz_j - lado_j * 0.16, cen_j + cruz_j + lado_j * 0.14 - Vector3.UP * 0.12, cen_j - cruz_j + lado_j * 0.14 - Vector3.UP * 0.12, verde_j, (Vector3.UP + lado_j * 0.7).normalized())
				if i % 2 == 0:
					g.vara(p_base + Vector3.UP * alto_j, p_base + Vector3.UP * (alto_j + 0.06), 0.055, 0.03, Color("cfba82"), 5)
		"arbol_urbano":
			_caja(g, 0, 0.06, 0, 1.18, 0.12, 1.18, HORMIGON)
			_caja(g, 0, 0.10, 0, 0.88, 0.07, 0.88, TIERRA_OSC)
		"reja":
			# Módulo de reja residencial urbana (2.5 m) con zócalo, pilares y barrotes.
			_caja(g, 0, 0.08, 0, 2.50, 0.16, 0.16, HORMIGON)
			for sx: float in [-1.20, 1.20]:
				_caja(g, sx, 0.58, 0, 0.12, 1.00, 0.12, ACERO)
				_caja(g, sx, 1.10, 0, 0.16, 0.06, 0.16, GRIS)
			for i in 7:
				var bx := lerpf(-1.02, 1.02, float(i) / 6.0)
				_caja(g, bx, 0.60, 0, 0.045, 0.88, 0.045, ACERO)
			_caja(g, 0, 0.96, 0, 2.42, 0.055, 0.065, ACERO)
			_caja(g, 0, 0.28, 0, 2.42, 0.055, 0.065, ACERO)
		"hidrante":
			g.vara(Vector3(0, 0, 0), Vector3(0, 0.72, 0), 0.13, 0.12, ROJO, 6)
			_caja(g, 0, 0.52, 0, 0.36, 0.14, 0.14, ROJO)
			g.vara(Vector3(0, 0.72, 0), Vector3(0, 0.84, 0), 0.14, 0.06, ROJO, 6)
		"letrero_calle":
			g.vara(Vector3(0, 0, 0), Vector3(0, 2.55, 0), 0.045, 0.045, GRIS, 5)
			_caja(g, 0.28, 2.42, 0, 0.88, 0.22, 0.06, AZUL)
			_caja(g, 0, 2.22, 0.28, 0.06, 0.22, 0.88, AZUL)
		"barrera_vial":
			_caja(g, 0, 0.48, 0, 2.8, 0.34, 0.22, HORMIGON)
			_caja(g, 0, 0.68, 0, 2.8, 0.16, 0.18, AMARILLO)
		"fuente_agua":
			# Solo estructura de piedra; la superficie de agua se renderiza con agua.gdshader.
			g.vara(Vector3(0, 0, 0), Vector3(0, 0.48, 0), 1.45, 1.55, HORMIGON, 10)
			g.vara(Vector3(0, 0.46, 0), Vector3(0, 0.52, 0), 1.58, 1.58, HORMIGON.lightened(.08), 10)
			g.vara(Vector3(0, 0.08, 0), Vector3(0, 0.42, 0), 1.32, 1.32, HORMIGON.darkened(.26), 10)
			g.vara(Vector3(0, 0.42, 0), Vector3(0, 1.24, 0), 0.26, 0.19, HORMIGON, 8)
			g.vara(Vector3(0, 1.20, 0), Vector3(0, 1.42, 0), 0.62, 0.56, HORMIGON, 8)
		"juegos_plaza":
			_caja(g, -0.8, 0.04, 0.0, 3.8, 0.08, 2.6, Color(.64, .58, .44, .9))
			for sx: float in [-2.2, -0.2]:
				g.vara(Vector3(sx, 0, -0.85), Vector3(sx, 2.25, 0), 0.06, 0.055, ROJO, 5)
				g.vara(Vector3(sx, 0, 0.85), Vector3(sx, 2.25, 0), 0.06, 0.055, ROJO, 5)
			g.vara(Vector3(-2.3, 2.25, 0), Vector3(-0.1, 2.25, 0), 0.065, 0.065, AMARILLO, 5)
			for cx: float in [-1.6, -0.8]:
				g.vara(Vector3(cx - 0.14, 2.25, 0), Vector3(cx - 0.14, 0.62, 0), 0.02, 0.02, ACERO, 4)
				g.vara(Vector3(cx + 0.14, 2.25, 0), Vector3(cx + 0.14, 0.62, 0), 0.02, 0.02, ACERO, 4)
				_caja(g, cx, 0.60, 0, 0.36, 0.06, 0.22, AZUL)
			_caja(g, 0.9, 1.35, -0.2, 0.95, 0.10, 0.95, MADERA)
			for dx: float in [0.48, 1.32]:
				for dz: float in [-0.62, 0.22]:
					g.vara(Vector3(dx, 0, dz), Vector3(dx, 1.4, dz), 0.055, 0.055, AZUL, 5)
			g.cara(Vector3(0.65, 1.35, 0.28), Vector3(1.15, 1.35, 0.28), Vector3(1.15, 0.14, 1.65), Vector3(0.65, 0.14, 1.65), AMARILLO, Vector3(0, 0.72, 0.70).normalized())
		"kiosco":
			_caja(g, 0, 0.06, 0, 2.5, 0.12, 2.1, HORMIGON)
			_caja(g, 0, 1.22, -0.05, 2.1, 2.2, 1.65, VERDE)
			_caja(g, 0, 0.96, 0.80, 2.0, 0.12, 0.42, MADERA)
			_caja(g, 0, 1.48, 0.79, 1.75, 0.88, 0.08, Color(.26, .34, .36, .6))
			_caja(g, 0, 2.42, 0.08, 2.65, 0.18, 2.25, Color("874032"))
			_caja(g, 0, 2.02, 1.05, 2.45, 0.42, 0.35, Color("d4ccb8"))
		"reloj_plaza":
			g.vara(Vector3(0, 0, 0), Vector3(0, 0.45, 0), 0.34, 0.26, ACERO, 8)
			g.vara(Vector3(0, 0.45, 0), Vector3(0, 3.65, 0), 0.14, 0.10, ACERO, 8)
			_caja(g, 0, 4.05, 0, 0.72, 0.72, 0.42, ACERO)
			for sz: float in [-0.22, 0.22]:
				_caja(g, 0, 4.05, sz, 0.56, 0.56, 0.04, Color("f4f1e6"))
				_caja(g, 0, 4.14, sz * 1.08, 0.04, 0.18, 0.03, ACERO)
				_caja(g, 0.08, 4.05, sz * 1.08, 0.16, 0.04, 0.03, ACERO)
			g.vara(Vector3(0, 4.41, 0), Vector3(0, 4.78, 0), 0.24, 0.02, ACERO, 6)
		"bandera":
			_caja(g, 0, 0.12, 0, 0.65, 0.24, 0.65, HORMIGON)
			g.vara(Vector3(0, 0.2, 0), Vector3(0, 6.2, 0), 0.06, 0.035, GRIS, 6)
			g.vara(Vector3(0, 6.2, 0), Vector3(0, 6.36, 0), 0.09, 0.04, AMARILLO, 6)
			_caja(g, 0.34, 5.75, 0, 0.64, 0.46, 0.04, AZUL)
			_caja(g, 1.02, 5.75, 0, 0.74, 0.46, 0.04, Color("f4f3ee"))
			_caja(g, 0.71, 5.29, 0, 1.38, 0.46, 0.04, ROJO)
		"bicicletero":
			_caja(g, 0, 0.05, 0, 2.8, 0.10, 1.2, HORMIGON)
			for i in 4:
				var bx := lerpf(-1.05, 1.05, float(i) / 3.0)
				g.vara(Vector3(bx, 0.10, -0.32), Vector3(bx, 0.78, -0.32), 0.035, 0.035, ACERO, 5)
				g.vara(Vector3(bx, 0.10, 0.32), Vector3(bx, 0.78, 0.32), 0.035, 0.035, ACERO, 5)
				g.vara(Vector3(bx, 0.78, -0.32), Vector3(bx, 0.78, 0.32), 0.035, 0.035, ACERO, 5)
	_mallas[tipo] = g.malla()
	return _mallas[tipo]

func _obtener_malla_agua_mob() -> ArrayMesh:
	if _malla_agua_mob != null:
		return _malla_agua_mob
	var ga := Geo.new()
	var col_a := Color.WHITE
	for i in 10:
		var a0 := TAU * float(i) / 10.0
		var a1 := TAU * float(i + 1) / 10.0
		ga.cara(Vector3(0, 0.45, 0), Vector3(cos(a0) * 1.38, 0.45, sin(a0) * 1.38), Vector3(cos(a1) * 1.38, 0.45, sin(a1) * 1.38), Vector3(cos(a1) * 1.38, 0.45, sin(a1) * 1.38), col_a, Vector3.UP)
		ga.cara(Vector3(0, 1.40, 0), Vector3(cos(a0) * 0.53, 1.40, sin(a0) * 0.53), Vector3(cos(a1) * 0.53, 1.40, sin(a1) * 0.53), Vector3(cos(a1) * 0.53, 1.40, sin(a1) * 0.53), col_a, Vector3.UP)
	ga.vara(Vector3(0, 1.38, 0), Vector3(0, 2.02, 0), 0.075, 0.03, col_a, 6)
	_malla_agua_mob = ga.malla()
	return _malla_agua_mob

func _disco(g: Geo, centro: Vector3, radio: float, col: Color, lados: int) -> void:
	for i in lados:
		var a0 := TAU * float(i) / float(lados)
		var a1 := TAU * float(i + 1) / float(lados)
		g.cara(centro, centro + Vector3(cos(a0) * radio, 0.0, sin(a0) * radio), centro + Vector3(cos(a1) * radio, 0.0, sin(a1) * radio), centro + Vector3(cos(a1) * radio, 0.0, sin(a1) * radio), col, Vector3.UP)

func _caja(g: Geo, x: float, y: float, z: float, w: float, h: float, d: float, col: Color) -> void:
	var p := Vector3(x, y, z)
	var vx := Vector3.RIGHT * w * 0.5
	var vy := Vector3.UP * h * 0.5
	var vz := Vector3.BACK * d * 0.5
	g.cara(p - vx + vy - vz, p + vx + vy - vz, p + vx + vy + vz, p - vx + vy + vz, col, Vector3.UP)
	for lado in [-1, 1]:
		g.cara(p + vx * lado - vy - vz, p + vx * lado + vy - vz, p + vx * lado + vy + vz, p + vx * lado - vy + vz, col, Vector3.RIGHT * lado)
		g.cara(p + vz * lado - vx - vy, p + vz * lado - vx + vy, p + vz * lado + vx + vy, p + vz * lado + vx - vy, col, Vector3.BACK * lado)

func _orientar_spot(luz: SpotLight3D, pos: Vector3, dir: Vector3) -> void:
	var d_n := dir.normalized()
	if d_n.length_squared() < 0.001:
		d_n = Vector3.DOWN
	var up := Vector3.FORWARD if absf(d_n.y) > 0.95 else Vector3.UP
	var xf := Transform3D(Basis(), pos).looking_at(pos + d_n * 4.0, up)
	if is_inside_tree():
		luz.global_transform = xf
	else:
		luz.transform = xf

func _extraer_luminarias_edificios(ciudad: Ciudad) -> void:
	_lum_edif.clear()
	_vent_pos.clear()
	for o: Dictionary in ciudad.objetos.values():
		if o.get("clase", "") != "obra" or int(o.get("etapa", 0)) < 4:
			continue
		var tipo := str(o.get("tipo", ""))
		var var_o := int(o.get("variante", int(o.get("id", 0)) % 6))
		var p: Vector2 = o.p
		var cota := float(o.get("cota", ciudad.altura(p)))
		var giro := float(o.get("giro", 0.0))
		var basis_e := Basis(Vector3.UP, -giro)
		var desc := CatEdif.descriptor(tipo, var_o)
		var lums: Array = desc.get("luminarias", [])
		var o_ref := o if o.has("cota") else {"p": p, "cota": cota, "giro": giro}
		for lm: Dictionary in lums:
			var pos_m := CatEdif.local_a_mundo_3d(o_ref, lm.pos as Vector3)
			var dir_l: Vector3 = (lm.get("dir", Vector3.DOWN) as Vector3).normalized()
			var dir_m := (basis_e * dir_l).normalized()
			var tipo_l := str(lm.get("tipo", "farol_plaza"))
			var tam_f := Vector3(0.54, 0.20, 0.30) if tipo_l == "reflector" else Vector3(0.32, 0.30, 0.32)
			_lum_edif.append({
				"pos": pos_m,
				"dir": dir_m,
				"basis": basis_e,
				"tipo": tipo_l,
				"color": lm.get("color", Color("ffc87a")),
				"energia": float(lm.get("energia", 4.2)),
				"alcance": float(lm.get("alcance", 14.0)),
				"angulo": float(lm.get("angulo", 62.0)),
				"tam_foco": tam_f,
				"es_frio": tipo_l == "reflector",
			})
		if tipo.begins_with("R") and int(o.get("etapa", 0)) >= 5:
			var tam_r: Vector2 = o.get("tam", Vector2(8.0, 6.0))
			var z_frente := tam_r.y * 0.5 + 1.1
			var puertas_r: Array = desc.get("puertas", [])
			var x_puerta := 0.0
			if not puertas_r.is_empty():
				x_puerta = float(((puertas_r[0] as Dictionary).pos as Vector2).x)
			_vent_pos.append(CatEdif.local_a_mundo_3d(o_ref, Vector3(x_puerta, 2.05, z_frente)))

func _reconstruir_focos() -> void:
	if _focos_calidos:
		if _focos_calidos.get_parent() == self:
			remove_child(_focos_calidos)
		_focos_calidos.queue_free()
		_focos_calidos = null
	if _focos_frios:
		if _focos_frios.get_parent() == self:
			remove_child(_focos_frios)
		_focos_frios.queue_free()
		_focos_frios = null
	var calidos: Array[Dictionary] = []
	var frios: Array[Dictionary] = []
	for lm: Dictionary in _lum_mob:
		calidos.append(lm)
	for lm: Dictionary in _lum_edif:
		if bool(lm.get("es_frio", false)):
			frios.append(lm)
		else:
			calidos.append(lm)
	if not calidos.is_empty():
		var mm_c := MultiMesh.new()
		mm_c.transform_format = MultiMesh.TRANSFORM_3D
		mm_c.mesh = _malla_foco
		mm_c.instance_count = calidos.size()
		for i in calidos.size():
			var lc: Dictionary = calidos[i]
			var bc := (lc.basis as Basis).scaled(lc.tam_foco as Vector3)
			mm_c.set_instance_transform(i, Transform3D(bc, lc.pos as Vector3))
		_focos_calidos = MultiMeshInstance3D.new()
		_focos_calidos.multimesh = mm_c
		_focos_calidos.material_override = _mat_foco_calido_on if _noche_actual else _mat_foco_off
		_focos_calidos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_focos_calidos)
	if not frios.is_empty():
		var mm_f := MultiMesh.new()
		mm_f.transform_format = MultiMesh.TRANSFORM_3D
		mm_f.mesh = _malla_foco
		mm_f.instance_count = frios.size()
		for i in frios.size():
			var lf: Dictionary = frios[i]
			var bf := (lf.basis as Basis).scaled(lf.tam_foco as Vector3)
			mm_f.set_instance_transform(i, Transform3D(bf, lf.pos as Vector3))
		_focos_frios = MultiMeshInstance3D.new()
		_focos_frios.multimesh = mm_f
		_focos_frios.material_override = _mat_foco_frio_on if _noche_actual else _mat_foco_off
		_focos_frios.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_focos_frios)

func sincronizar_luminarias_edificios(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	_extraer_luminarias_edificios(ciudad)
	_reconstruir_focos()
	_ultimo_foco = Vector3.INF

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	var cid := ciudad.get_instance_id()
	if _ciudad_id_cache == cid and _revision_cache == ciudad.revision:
		return
	_ciudad_id_cache = cid
	_revision_cache = ciudad.revision
	for c in get_children():
		if c is MultiMeshInstance3D:
			remove_child(c)
			c.queue_free()
	_lum_mob.clear()
	_focos_calidos = null
	_focos_frios = null
	var por_tipo := {}
	for m: Dictionary in ciudad.mobiliario.values():
		var t: String = str(m.get("tipo", ""))
		if not por_tipo.has(t):
			por_tipo[t] = []
		por_tipo[t].append(m)
	for t: String in por_tipo:
		var lista: Array = por_tipo[t]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _malla(t)
		mm.instance_count = lista.size()
		for i in lista.size():
			var item: Dictionary = lista[i]
			var p: Vector2 = item.p
			var h := ciudad.altura(p)
			var basis_i := Basis(Vector3.UP, -float(item.get("giro", 0.0)))
			var xf := Transform3D(basis_i, Vector3(p.x, h, p.y))
			mm.set_instance_transform(i, xf)
			if t == "farol":
				var pos_f := xf * Vector3(0.0, 4.94, 1.15)
				var dir_f := (basis_i * Vector3(0.0, -0.94, 0.34)).normalized()
				_lum_mob.append({
					"pos": pos_f,
					"dir": dir_f,
					"basis": basis_i,
					"tipo": "farol",
					"color": Color("ffc87a"),
					"energia": 5.4,
					"alcance": 15.5,
					"angulo": 62.0,
					"tam_foco": Vector3(0.46, 0.14, 0.28),
					"es_frio": false,
				})
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if t in ["bolardo", "basurero", "hidrante"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mmi)
		if t == "fuente_agua":
			var mm_ag := MultiMesh.new()
			mm_ag.transform_format = MultiMesh.TRANSFORM_3D
			mm_ag.mesh = _obtener_malla_agua_mob()
			mm_ag.instance_count = lista.size()
			for i in lista.size():
				var item_ag: Dictionary = lista[i]
				var pag: Vector2 = item_ag.p
				var hag := ciudad.altura(pag)
				mm_ag.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -float(item_ag.get("giro", 0.0))), Vector3(pag.x, hag, pag.y)))
			var mmi_ag := MultiMeshInstance3D.new()
			mmi_ag.multimesh = mm_ag
			mmi_ag.material_override = _mat_agua
			mmi_ag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi_ag)
		if t == "arbol_urbano":
			var grupos_arb: Dictionary = {}
			var esp_def: Array[String] = ["quillay", "peumo", "maiten", "canelo"]
			for idx in lista.size():
				var item_a: Dictionary = lista[idx]
				var id_a := int(item_a.get("id", idx))
				var esp_a := str(item_a.get("especie", esp_def[posmod(id_a, esp_def.size())]))
				if not Vivero.ESPECIES.has(esp_a):
					esp_a = esp_def[posmod(id_a, esp_def.size())]
				var cop_a := str(item_a.get("copa", "estandar"))
				var ed_a := str(item_a.get("edad", "maduro"))
				var sem_a := int(item_a.get("semilla", id_a))
				var clave_a := "%s|%s|%s|%d" % [esp_a, cop_a, ed_a, posmod(sem_a, 3)]
				if not grupos_arb.has(clave_a):
					grupos_arb[clave_a] = []
				grupos_arb[clave_a].append(item_a)
			for clave_a: String in grupos_arb:
				var partes := clave_a.split("|")
				var sub: Array = grupos_arb[clave_a]
				var mm_a := MultiMesh.new()
				mm_a.transform_format = MultiMesh.TRANSFORM_3D
				mm_a.use_custom_data = true
				mm_a.mesh = obtener_malla_arbol(partes[0], partes[1], partes[2], int(partes[3]))
				mm_a.instance_count = sub.size()
				for i in sub.size():
					var item_a: Dictionary = sub[i]
					var pa: Vector2 = item_a.p
					var ha := ciudad.altura(pa) + 0.08
					var id_a := int(item_a.get("id", i))
					var h_var := float(((id_a * 2654435761) & 255)) / 255.0
					var tam_a := clampf(float(item_a.get("tamano", 1.0)), 0.6, 1.5)
					var esc := tam_a * 0.78
					var ang_a := -float(item_a.get("giro", 0.0))
					if not item_a.has("especie"):
						ang_a += h_var * TAU
					mm_a.set_instance_transform(i, Transform3D(Basis(Vector3.UP, ang_a).scaled(Vector3.ONE * esc), Vector3(pa.x, ha, pa.y)))
					mm_a.set_instance_custom_data(i, Color(0.92 + h_var * 0.11, 0.94 + h_var * 0.09, 0.88 + h_var * 0.10, 1.0))
				var mmi_a := MultiMeshInstance3D.new()
				mmi_a.multimesh = mm_a
				mmi_a.material_override = _mat_hojas
				mmi_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				add_child(mmi_a)
	_extraer_luminarias_edificios(ciudad)
	_reconstruir_focos()
	_ultimo_foco = Vector3.INF

func crear_preview(tipo: String, cfg := {}) -> Node3D:
	var root_m := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _malla(tipo)
	mi.material_override = material
	root_m.add_child(mi)
	if tipo == "fuente_agua":
		var agua_p := MeshInstance3D.new()
		agua_p.mesh = _obtener_malla_agua_mob()
		agua_p.material_override = _mat_agua
		agua_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_m.add_child(agua_p)
	if tipo == "arbol_urbano":
		var arb := MeshInstance3D.new()
		var esp_p := str(cfg.get("especie", "quillay"))
		var cop_p := str(cfg.get("copa", "estandar"))
		var ed_p := str(cfg.get("edad", "maduro"))
		var sem_p := int(cfg.get("semilla", 0))
		var tam_p := clampf(float(cfg.get("tamano", 1.0)), 0.6, 1.5)
		arb.mesh = obtener_malla_arbol(esp_p, cop_p, ed_p, sem_p)
		arb.material_override = _mat_hojas
		arb.position = Vector3(0.0, 0.08, 0.0)
		arb.scale = Vector3.ONE * (tam_p * 0.78)
		root_m.add_child(arb)
	if tipo == "farol":
		var foco := MeshInstance3D.new()
		foco.mesh = _malla_foco
		foco.material_override = _mat_foco_calido_on
		foco.position = Vector3(0.0, 4.94, 1.15)
		foco.scale = Vector3(0.46, 0.14, 0.28)
		root_m.add_child(foco)
	return root_m

func actualizar_iluminacion(encendido: bool, foco_camara: Vector3, calidad: int = 1) -> void:
	var cal := clampi(calidad, 0, 2)
	_noche_actual = encendido
	if _focos_calidos:
		_focos_calidos.material_override = _mat_foco_calido_on if encendido else _mat_foco_off
	if _focos_frios:
		_focos_frios.material_override = _mat_foco_frio_on if encendido else _mat_foco_off
	if not encendido:
		for lc in _pool_calle:
			lc.visible = false
		for lv in _pool_ventanas:
			lv.visible = false
		_ultimo_foco = Vector3.INF
		return
	if cal == _ultima_calidad and _ultimo_foco.is_finite() and foco_camara.distance_squared_to(_ultimo_foco) < 6.25:
		return
	_ultima_calidad = cal
	_ultimo_foco = foco_camara
	var todas: Array[Dictionary] = []
	todas.append_array(_lum_mob)
	todas.append_array(_lum_edif)
	todas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.pos as Vector3).distance_squared_to(foco_camara) < (b.pos as Vector3).distance_squared_to(foco_camara))
	var max_c: int = PRESUPUESTO_CALLE[cal]
	var activos_c := mini(max_c, todas.size())
	for i in MAX_LUCES_CALLE:
		var luz := _pool_calle[i]
		if i < activos_c:
			var lm: Dictionary = todas[i]
			var pos_l: Vector3 = (lm.pos as Vector3) - Vector3(0.0, 0.12, 0.0)
			luz.light_color = lm.color
			luz.light_energy = float(lm.energia)
			luz.spot_range = float(lm.alcance)
			luz.spot_angle = float(lm.angulo)
			_orientar_spot(luz, pos_l, lm.dir as Vector3)
			luz.visible = true
		else:
			luz.visible = false
	var max_v: int = PRESUPUESTO_VENTANA[cal]
	if max_v <= 0 or _vent_pos.is_empty():
		for lv in _pool_ventanas:
			lv.visible = false
		return
	var v_ord := _vent_pos.duplicate()
	v_ord.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(foco_camara) < b.distance_squared_to(foco_camara))
	var activos_v := mini(max_v, v_ord.size())
	for i in MAX_LUCES_VENTANA:
		var lv := _pool_ventanas[i]
		if i < activos_v:
			lv.global_position = v_ord[i] if is_inside_tree() else v_ord[i]
			lv.visible = true
		else:
			lv.visible = false
