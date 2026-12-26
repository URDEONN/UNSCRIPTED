extends Node3D
## Equipamiento urbano procedural instanciado con MultiMeshInstance3D:
## farol, poste_electrico, basurero, banca, paradero, bolardo, jardinera,
## arbol_urbano, reja, hidrante, letrero_calle, barrera_vial.
## Incluye alumbrado nocturno eficiente con cabeza emisiva + pool acotado de 24 OmniLight3D.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Vivero = preload("res://world/vegetation/vivero.gd")

const MAX_LUCES := 24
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
var _mallas_arbol: Array[ArrayMesh] = []
var _malla_agua_mob: ArrayMesh = null
var _mat_foco_on := StandardMaterial3D.new()
var _mat_foco_off := StandardMaterial3D.new()
var _mallas: Dictionary = {}
var _malla_foco: BoxMesh
var _revision_cache := -1
var _faroles_pos: Array[Vector3] = []
var _pool_luces: Array[OmniLight3D] = []
var _faroles_focos: MultiMeshInstance3D = null
var _noche_actual := false

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")
	_mat_agua.shader = preload("res://rendering/shaders/agua.gdshader")
	var viv := Vivero.new()
	_mat_hojas.shader = preload("res://rendering/shaders/vegetacion.gdshader")
	_mat_hojas.set_shader_parameter("follaje", viv.textura())
	_mallas_arbol.append(viv.arbol(2, 0))
	_mallas_arbol.append(viv.arbol(0, 1))
	_mat_foco_on.albedo_color = Color("ffd996")
	_mat_foco_on.emission_enabled = true
	_mat_foco_on.emission = Color("ffbe63")
	_mat_foco_on.emission_energy_multiplier = 2.8
	_mat_foco_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_foco_off.albedo_color = Color("999487")
	_malla_foco = BoxMesh.new()
	_malla_foco.size = Vector3(0.46, 0.14, 0.28)
	for i in MAX_LUCES:
		var luz := OmniLight3D.new()
		luz.light_color = Color("ffca7a")
		luz.light_energy = 1.9
		luz.omni_range = 14.0
		luz.shadow_enabled = false
		luz.visible = false
		add_child(luz)
		_pool_luces.append(luz)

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

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad or _revision_cache == ciudad.revision:
		return
	_revision_cache = ciudad.revision
	for c in get_children():
		if c is MultiMeshInstance3D:
			remove_child(c)
			c.queue_free()
	_faroles_pos.clear()
	_faroles_focos = null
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
			var xf := Transform3D(Basis(Vector3.UP, -float(item.get("giro", 0.0))), Vector3(p.x, h, p.y))
			mm.set_instance_transform(i, xf)
			if t == "farol":
				_faroles_pos.append((xf * Vector3(0.0, 4.92, 1.15)))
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
		if t == "arbol_urbano" and not _mallas_arbol.is_empty():
			for var_i in _mallas_arbol.size():
				var sub: Array = []
				for idx in lista.size():
					if idx % _mallas_arbol.size() == var_i:
						sub.append(lista[idx])
				if sub.is_empty():
					continue
				var mm_a := MultiMesh.new()
				mm_a.transform_format = MultiMesh.TRANSFORM_3D
				mm_a.use_custom_data = true
				mm_a.mesh = _mallas_arbol[var_i]
				mm_a.instance_count = sub.size()
				for i in sub.size():
					var item_a: Dictionary = sub[i]
					var pa: Vector2 = item_a.p
					var ha := ciudad.altura(pa) + 0.08
					var id_a := int(item_a.get("id", i))
					var h_var := float(((id_a * 2654435761) & 255)) / 255.0
					var esc := 0.68 + h_var * 0.12
					var ang_a := -float(item_a.get("giro", 0.0)) + h_var * TAU
					mm_a.set_instance_transform(i, Transform3D(Basis(Vector3.UP, ang_a).scaled(Vector3.ONE * esc), Vector3(pa.x, ha, pa.y)))
					mm_a.set_instance_custom_data(i, Color(0.92 + h_var * 0.11, 0.94 + h_var * 0.09, 0.88 + h_var * 0.10, 1.0))
				var mmi_a := MultiMeshInstance3D.new()
				mmi_a.multimesh = mm_a
				mmi_a.material_override = _mat_hojas
				mmi_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				add_child(mmi_a)
		if t == "farol" and not _faroles_pos.is_empty():
			var mm_f := MultiMesh.new()
			mm_f.transform_format = MultiMesh.TRANSFORM_3D
			mm_f.mesh = _malla_foco
			mm_f.instance_count = _faroles_pos.size()
			for i in _faroles_pos.size():
				mm_f.set_instance_transform(i, Transform3D(Basis(), _faroles_pos[i]))
			_faroles_focos = MultiMeshInstance3D.new()
			_faroles_focos.multimesh = mm_f
			_faroles_focos.material_override = _mat_foco_on if _noche_actual else _mat_foco_off
			_faroles_focos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_faroles_focos)

func crear_preview(tipo: String) -> Node3D:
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
	if tipo == "arbol_urbano" and not _mallas_arbol.is_empty():
		var arb := MeshInstance3D.new()
		arb.mesh = _mallas_arbol[0]
		arb.material_override = _mat_hojas
		arb.position = Vector3(0.0, 0.08, 0.0)
		arb.scale = Vector3.ONE * 0.72
		root_m.add_child(arb)
	if tipo == "farol":
		var foco := MeshInstance3D.new()
		foco.mesh = _malla_foco
		foco.material_override = _mat_foco_on
		foco.position = Vector3(0.0, 4.92, 1.15)
		root_m.add_child(foco)
	return root_m

func actualizar_iluminacion(encendido: bool, foco_camara: Vector3) -> void:
	_noche_actual = encendido
	if _faroles_focos:
		_faroles_focos.material_override = _mat_foco_on if encendido else _mat_foco_off
	if not encendido or _faroles_pos.is_empty():
		for luz in _pool_luces:
			luz.visible = false
		return
	var ordenados := _faroles_pos.duplicate()
	ordenados.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(foco_camara) < b.distance_squared_to(foco_camara))
	var activos := mini(MAX_LUCES, ordenados.size())
	for i in MAX_LUCES:
		if i < activos:
			_pool_luces[i].global_position = ordenados[i] - Vector3(0.0, 0.25, 0.0)
			_pool_luces[i].visible = true
		else:
			_pool_luces[i].visible = false
