extends Node3D
## Renderizado agrupado de cables aéreos con curvatura catenaria parabólica (U18).
## Usa una sola malla ArrayMesh (sin sombras) que solo se reconstruye cuando cambia red.revision.

const Geo = preload("res://rendering/geometria.gd")
const RedElectrica = preload("res://simulation/infrastructure/red_electrica.gd")
const CatInfra = preload("res://world/infraestructura_procedural/catalogo.gd")

const COLOR_CABLE := Color("202224")
const SOMBREADOR_CABLE := preload("res://rendering/shaders/cable.gdshader")

var red: RedElectrica = null
var altura_fn: Callable = Callable()
var _malla_inst: MeshInstance3D = null
var _mat := ShaderMaterial.new()
var _rev_cache := -1
var _cache_altura_d3: Dictionary = {}


func _altura_d3_poste(id_d3: String) -> float:
	if id_d3.is_empty() or id_d3 == "clasico":
		return -1.0
	if _cache_altura_d3.has(id_d3):
		return float(_cache_altura_d3[id_d3])
	var info := CatInfra.info(id_d3)
	if info.is_empty():
		_cache_altura_d3[id_d3] = -1.0
		return -1.0
	var res := CatInfra.construir(id_d3, 1, 2, false, 4000)
	var h := float((res.get("meta", {}) as Dictionary).get("altura", 0.0))
	var alt := -1.0
	if h > 0.0:
		var cat := str(info.get("categoria", ""))
		alt = maxf(4.5, h - 0.65) if cat == "postes" else (maxf(2.8, h - 0.45) if cat == "alumbrado" else maxf(1.2, h - 0.25))
	_cache_altura_d3[id_d3] = alt
	return alt

func _init() -> void:
	_mat.shader = SOMBREADOR_CABLE
	_malla_inst = MeshInstance3D.new()
	_malla_inst.material_override = _mat
	_malla_inst.extra_cull_margin = 1.0
	_malla_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_malla_inst)

func configurar(red_ref: RedElectrica, fn_altura: Callable) -> void:
	red = red_ref
	altura_fn = fn_altura
	_rev_cache = -1

func forzar_reconstruccion() -> void:
	_rev_cache = -1

static func agregar_catenaria(g: Geo, pts_a: Array[Vector3], pts_b: Array[Vector3], color: Color, radio := 0.022, proyectar := false) -> void:
	if pts_a.is_empty() or pts_b.is_empty():
		return
	var pares_n := mini(pts_a.size(), pts_b.size())
	var a_list: Array[Vector3] = []
	var b_list: Array[Vector3] = []
	if pts_a.size() == pts_b.size():
		a_list = pts_a.duplicate()
		b_list = pts_b.duplicate()
	elif pts_a.size() == 1:
		a_list = [pts_a[0]]
		b_list = [pts_b[pts_b.size() / 2]]
	elif pts_b.size() == 1:
		a_list = [pts_a[pts_a.size() / 2]]
		b_list = [pts_b[0]]
	else:
		for k in pares_n:
			a_list.append(pts_a[k])
			b_list.append(pts_b[k])
	# Evitar cruce visual entre crucetas si los extremos están invertidos.
	if a_list.size() >= 2:
		var va := a_list[a_list.size() - 1] - a_list[0]
		var vb := b_list[b_list.size() - 1] - b_list[0]
		if va.dot(vb) < 0.0:
			b_list.reverse()
	for i in a_list.size():
		var p_ini := a_list[i]
		var p_fin := b_list[i]
		var dist := Vector2(p_ini.x, p_ini.z).distance_to(Vector2(p_fin.x, p_fin.z))
		if dist < 0.1:
			continue
		var sag := clampf(dist * 0.032, 0.25, 1.45)
		var segs := clampi(ceili(dist / 3.2), 6, 14)
		if proyectar:
			_agregar_franja(g, p_ini, p_fin, segs, sag, radio, color)
		else:
			var previo := p_ini
			for si in range(1, segs + 1):
				var t := float(si) / float(segs)
				var punto := p_ini.lerp(p_fin, t)
				punto.y -= 4.0 * sag * t * (1.0 - t)
				g.vara(previo, punto, radio, radio, color, 4)
				previo = punto

static func _agregar_franja(g: Geo, inicio: Vector3, fin: Vector3, segmentos: int, panza: float,
		radio: float, color: Color) -> void:
	var base := g.puntos.size()
	for i in range(segmentos + 1):
		var t := float(i) / float(segmentos)
		var punto := inicio.lerp(fin, t) - Vector3.UP * (4.0 * panza * t * (1.0 - t))
		var tangente := (fin - inicio - Vector3.UP * (4.0 * panza * (1.0 - 2.0 * t))).normalized()
		for lado: float in [-1.0, 1.0]:
			g.puntos.append(punto)
			g.tonos.append(color)
			g.normales.append(tangente)
			g.uv.append(Vector2(lado, radio))
		if i > 0:
			var k := base + i * 2
			g.indices.append_array(PackedInt32Array([k-2,k-1,k,k,k-1,k+1]))


static func construir_malla_catenaria(pts_a: Array[Vector3], pts_b: Array[Vector3], color: Color, radio := 0.026) -> ArrayMesh:
	var g := Geo.new()
	agregar_catenaria(g, pts_a, pts_b, color, radio)
	return g.malla() if not g.puntos.is_empty() else null

func actualizar() -> void:
	if not red or _rev_cache == red.revision:
		return
	_rev_cache = red.revision
	if red.cables.is_empty():
		_malla_inst.mesh = null
		return
	var g := Geo.new()
	for cb: Dictionary in red.cables.values():
		var pts_a: Array[Vector3] = red.puntos_anclaje_mundo(int(cb.a_id), altura_fn)
		var pts_b: Array[Vector3] = red.puntos_anclaje_mundo(int(cb.b_id), altura_fn)
		if red.nodos.has(int(cb.a_id)):
			var na: Dictionary = red.nodos[int(cb.a_id)]
			var hda := _altura_d3_poste(str((na.get("meta", {}) as Dictionary).get("modelo_d3", "")))
			if hda > 0.0 and float(na.get("altura_anclaje", -1.0)) <= 7.25:
				var ba := float(altura_fn.call(na.p)) if altura_fn.is_valid() else 0.0
				for i in pts_a.size():
					pts_a[i].y = ba + hda
		if red.nodos.has(int(cb.b_id)):
			var nb: Dictionary = red.nodos[int(cb.b_id)]
			var hdb := _altura_d3_poste(str((nb.get("meta", {}) as Dictionary).get("modelo_d3", "")))
			if hdb > 0.0 and float(nb.get("altura_anclaje", -1.0)) <= 7.25:
				var bb := float(altura_fn.call(nb.p)) if altura_fn.is_valid() else 0.0
				for i in pts_b.size():
					pts_b[i].y = bb + hdb
		var es_trif := (pts_a.size() >= 3 and pts_b.size() >= 3)
		agregar_catenaria(g, pts_a, pts_b, COLOR_CABLE, 0.022 if es_trif else 0.017, true)
	_malla_inst.mesh = g.malla() if not g.puntos.is_empty() else null
