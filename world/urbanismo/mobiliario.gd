extends Node3D
## Equipamiento urbano procedural instanciado con MultiMeshInstance3D:
## integra los 40 modelos chilenos del catalogo D3 (postes, luminarias, paraderos,
## bancas, basureros, bolardo, jardinera, fuente con agua, barreras viales,
## totem informativo y semaforos colocables) mas los elementos nativos existentes
## (arbol_urbano con especies, reja, hidrante, juegos_plaza, kiosco, reloj_plaza,
## bandera, bicicletero).
## Incluye alumbrado nocturno dirigido con cabezas emisivas y pools acotados.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
const Vivero = preload("res://world/vegetation/vivero.gd")
const CatInfra = preload("res://world/infraestructura_procedural/catalogo.gd")
const MatInfra = preload("res://world/infraestructura_procedural/materiales/materiales_infraestructura.gd")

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

## Mapeo completo de los 40 modelos procedurales D3 sobre TIPOS_MOBILIARIO existentes.
const VARIANTES_D3 := {
	"poste_electrico": [
		"poste_hormigon_cl_01",
		"poste_madera_cl_01",
		"poste_transformador_cl_01",
		"poste_hormigon_cruceta_cl_01",
		"poste_madera_rural_cl_01",
		"poste_hormigon_compacto_cl_01",
		"gabinete_electrico_cl_01",
		"transformador_caja_cl_01",
		"fusible_cutout_cl_01",
		"seccionador_cl_01",
		"pararrayos_cl_01",
	],
	"farol": [
		"luminaria_residencial_cl_01",
		"luminaria_vial_alta_cl_01",
		"luminaria_doble_brazo_cl_01",
		"luminaria_peatonal_cl_01",
		"luminaria_parque_cl_01",
		"luminaria_columna_cl_01",
	],
	"paradero": [
		"paradero_urbano_cl_01",
		"paradero_urbano_simple_cl_01",
		"paradero_bidireccional_cl_01",
		"paradero_rural_cl_01",
	],
	"banca": [
		"banca_urbana_cl_01",
		"escano_plazoleta_cl_01",
	],
	"basurero": [
		"basurero_urbano_cl_01",
		"basurero_reciclaje_cl_01",
	],
	"bolardo": ["bolardo_acero_cl_01"],
	"jardinera": ["jardinera_urbana_cl_01"],
	"fuente_agua": ["fuente_plaza_cl_01"],
	"barrera_vial": [
		"barrera_hormigon_jerson_cl_01",
		"defensa_metalica_cl_01",
		"separador_carril_cl_01",
		"delineador_vial_cl_01",
		"poste_guia_vial_cl_01",
		"barrera_peatonal_cl_01",
	],
	"letrero_calle": [
		"clasico",
		"totem_informativo_cl_01",
		"semaforo_vehicular_vertical_cl_01",
		"semaforo_vehicular_horizontal_cl_01",
		"semaforo_peatonal_cl_01",
		"semaforo_combinado_cl_01",
		"semaforo_carretel_cl_01",
	],
}

const ROT_D3 := PI ## Alinea frente -Z de D3 con frente +Z del sistema urbano.

var material := ShaderMaterial.new()
var _mat_agua := ShaderMaterial.new()
var _mat_hojas := ShaderMaterial.new()
var _vivero := Vivero.new()
var _cache_especies: Dictionary = {}
var _cache_d3: Dictionary = {}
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
var _emisivas_farol: Array[Dictionary] = [] # {mmi, mat_on, mat_off}
var _noche_actual := false
var _ultimo_foco := Vector3.INF
var _ultima_calidad := -1


static func variantes_d3(tipo: String) -> Array:
	return VARIANTES_D3.get(tipo, [])


static func modelo_d3_defecto(tipo: String) -> String:
	var vs := variantes_d3(tipo)
	return str(vs[0]) if not vs.is_empty() else ""


static func resolver_modelo_d3(tipo: String, pedido: String) -> String:
	var vs := variantes_d3(tipo)
	if vs.is_empty():
		return ""
	if not pedido.is_empty() and pedido in vs:
		return pedido
	return str(vs[0])


static func nombre_variante_d3(id_d3: String) -> String:
	if id_d3 == "clasico":
		return "Nombre calle"
	var info := CatInfra.info(id_d3)
	return str(info.get("nombre", id_d3))


static func altura_anclaje_d3(id_d3: String) -> float:
	if id_d3.is_empty() or id_d3 == "clasico":
		return -1.0
	var info := CatInfra.info(id_d3)
	if info.is_empty():
		return -1.0
	var res := CatInfra.construir(id_d3, 1, 2, false, 4000)
	var meta: Dictionary = res.get("meta", {})
	var h := float(meta.get("altura", 0.0))
	if h <= 0.0:
		return -1.0
	var cat := str(info.get("categoria", ""))
	if cat == "postes":
		return maxf(4.5, h - 0.65)
	if cat == "alumbrado":
		return maxf(2.8, h - 0.45)
	return maxf(1.2, h - 0.25)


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


func _obtener_d3(id_d3: String, lod := 0) -> Dictionary:
	var temp := 2700 if (id_d3.contains("parque") or id_d3.contains("peatonal")) else 4000
	var key := "%s|%d" % [id_d3, lod]
	if not _cache_d3.has(key):
		_cache_d3[key] = CatInfra.construir(id_d3, 1, lod, true, temp)
	return _cache_d3[key]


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
	_emisivas_farol.clear()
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
		"arbol_urbano":
			_caja(g, 0, 0.06, 0, 1.18, 0.12, 1.18, HORMIGON)
			_caja(g, 0, 0.10, 0, 0.88, 0.07, 0.88, TIERRA_OSC)
		"reja":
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
		_:
			var d3 := modelo_d3_defecto(tipo)
			if not d3.is_empty() and d3 != "clasico":
				var res := _obtener_d3(d3, 0)
				var mm: ArrayMesh = res.get("malla")
				if mm != null:
					_mallas[tipo] = mm
					return mm
	_mallas[tipo] = g.malla()
	return _mallas[tipo]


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


func _crear_mmi(malla: ArrayMesh, lista: Array, ciudad: Ciudad, mat: Material, rot_local: Basis, sombra: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = lista.size()
	for i in lista.size():
		var item: Dictionary = lista[i]
		var p: Vector2 = item.p
		var h := ciudad.altura(p)
		var basis_i := Basis(Vector3.UP, -float(item.get("giro", 0.0))) * rot_local
		mm.set_instance_transform(i, Transform3D(basis_i, Vector3(p.x, h, p.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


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
	_emisivas_farol.clear()
	_focos_calidos = null
	_focos_frios = null

	var grupos_d3: Dictionary = {} # "tipo|id_d3" -> Array
	var por_tipo_nativo: Dictionary = {}
	for m: Dictionary in ciudad.mobiliario.values():
		var t: String = str(m.get("tipo", ""))
		var id_d3 := resolver_modelo_d3(t, str(m.get("modelo_d3", "")))
		if not id_d3.is_empty() and id_d3 != "clasico":
			var clave_d3 := "%s|%s" % [t, id_d3]
			if not grupos_d3.has(clave_d3):
				grupos_d3[clave_d3] = []
			grupos_d3[clave_d3].append(m)
		else:
			if not por_tipo_nativo.has(t):
				por_tipo_nativo[t] = []
			por_tipo_nativo[t].append(m)

	var rot_d3 := Basis(Vector3.UP, ROT_D3)
	for clave_d3: String in grupos_d3:
		var partes := clave_d3.split("|")
		var t := partes[0]
		var id_d3 := partes[1]
		var lista: Array = grupos_d3[clave_d3]
		var res := _obtener_d3(id_d3, 0)
		if res.is_empty():
			continue
		var sin_sombra := id_d3 in ["bolardo_acero_cl_01", "delineador_vial_cl_01", "poste_guia_vial_cl_01", "separador_carril_cl_01", "basurero_urbano_cl_01"]
		var m_opaco: ArrayMesh = res.get("malla")
		if m_opaco != null and m_opaco.get_surface_count() > 0:
			_crear_mmi(m_opaco, lista, ciudad, material, rot_d3, not sin_sombra)
		var m_vidrio: ArrayMesh = res.get("vidrio")
		if m_vidrio != null and m_vidrio.get_surface_count() > 0:
			_crear_mmi(m_vidrio, lista, ciudad, MatInfra.material_vidrio_translucido(), rot_d3, false)
		var m_agua: ArrayMesh = res.get("agua")
		if m_agua != null and m_agua.get_surface_count() > 0:
			_crear_mmi(m_agua, lista, ciudad, _mat_agua, rot_d3, false)
		var m_em: ArrayMesh = res.get("emisiva")
		if m_em != null and m_em.get_surface_count() > 0:
			var mat_on: Material = res.get("material_emisivo", _mat_foco_calido_on)
			var es_farol := t == "farol"
			var mmi_e := _crear_mmi(m_em, lista, ciudad, (mat_on if _noche_actual else _mat_foco_off) if es_farol else mat_on, rot_d3, false)
			if es_farol:
				_emisivas_farol.append({"mmi": mmi_e, "mat_on": mat_on, "mat_off": _mat_foco_off})

		if t == "farol":
			var meta: Dictionary = res.get("meta", {})
			var pls: Array = meta.get("puntos_luz", [])
			var es_calido := id_d3.contains("parque") or id_d3.contains("peatonal")
			var rango := 18.0 if id_d3.contains("vial") else (12.0 if es_calido else 15.5)
			var energia := 6.0 if id_d3.contains("vial") else (3.6 if es_calido else 5.2)
			for item: Dictionary in lista:
				var p: Vector2 = item.p
				var h := ciudad.altura(p)
				var basis_i := Basis(Vector3.UP, -float(item.get("giro", 0.0))) * rot_d3
				var xf := Transform3D(basis_i, Vector3(p.x, h, p.y))
				var pl_lim := 1 if id_d3.contains("parque") else pls.size()
				for li in mini(pl_lim, pls.size()):
					var pl: Dictionary = pls[li]
					var pos_f := xf * (pl.pos as Vector3)
					var dir_f := (basis_i * (pl.get("dir", Vector3.DOWN) as Vector3)).normalized()
					_lum_mob.append({
						"pos": pos_f,
						"dir": dir_f,
						"basis": basis_i,
						"tipo": "farol",
						"color": Color("ffd08c") if es_calido else Color("e4f0ff"),
						"energia": energia,
						"alcance": rango,
						"angulo": 68.0 if es_calido else 62.0,
						"tam_foco": Vector3(0.4, 0.14, 0.28),
						"es_frio": not es_calido,
					})

	for t: String in por_tipo_nativo:
		var lista: Array = por_tipo_nativo[t]
		var sombra_n := not (t in ["bolardo", "basurero", "hidrante"])
		_crear_mmi(_malla(t), lista, ciudad, material, Basis.IDENTITY, sombra_n)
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
	var id_d3 := resolver_modelo_d3(tipo, str(cfg.get("modelo_d3", "")))
	if not id_d3.is_empty() and id_d3 != "clasico":
		var res := _obtener_d3(id_d3, 0)
		var cont := Node3D.new()
		cont.rotation.y = ROT_D3
		root_m.add_child(cont)
		var m_op: ArrayMesh = res.get("malla")
		if m_op != null and m_op.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = m_op
			mi.material_override = material
			cont.add_child(mi)
		var m_v: ArrayMesh = res.get("vidrio")
		if m_v != null and m_v.get_surface_count() > 0:
			var miv := MeshInstance3D.new()
			miv.mesh = m_v
			miv.material_override = MatInfra.material_vidrio_translucido()
			miv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cont.add_child(miv)
		var m_a: ArrayMesh = res.get("agua")
		if m_a != null and m_a.get_surface_count() > 0:
			var mia := MeshInstance3D.new()
			mia.mesh = m_a
			mia.material_override = _mat_agua
			mia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cont.add_child(mia)
		var m_e: ArrayMesh = res.get("emisiva")
		if m_e != null and m_e.get_surface_count() > 0:
			var mie := MeshInstance3D.new()
			mie.mesh = m_e
			mie.material_override = res.get("material_emisivo", _mat_foco_calido_on)
			mie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cont.add_child(mie)
		return root_m

	var mi_n := MeshInstance3D.new()
	mi_n.mesh = _malla(tipo)
	mi_n.material_override = material
	root_m.add_child(mi_n)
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
	return root_m


func actualizar_iluminacion(encendido: bool, foco_camara: Vector3, calidad: int = 1) -> void:
	var cal := clampi(calidad, 0, 2)
	_noche_actual = encendido
	for em: Dictionary in _emisivas_farol:
		var mmi: MultiMeshInstance3D = em.mmi
		if is_instance_valid(mmi):
			mmi.material_override = em.mat_on if encendido else em.mat_off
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
