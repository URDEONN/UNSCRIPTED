extends Node3D
## Representación visual procedural de señalética vial chilena (referencia CONASET)
## y semáforos sincronizados con la lógica de control_trafico.gd.
## Escala métrica realista: poste 2.0 m urbano / 1.5 m rural.

const Geo = preload("res://rendering/geometria.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const ControlTrafico = preload("res://simulation/urbanismo/control_trafico.gd")

const ROJO := Color("c62828")
const AMARILLO := Color("f5b915")
const AZUL := Color("1955a6")
const VERDE := Color("1e6b43")
const BLANCO := Color("f4f3ee")
const NEGRO := Color("1c1d20")
const POSTE := Color(.46, .48, .50, .8)

var material := ShaderMaterial.new()
var _mat_verde_on := StandardMaterial3D.new()
var _mat_amarillo_on := StandardMaterial3D.new()
var _mat_rojo_on := StandardMaterial3D.new()
var _mat_off := StandardMaterial3D.new()

var _revision_cache := -1
var _luces: Array[Dictionary] = []

func _init() -> void:
	material.shader = preload("res://rendering/shaders/arquitectura.gdshader")
	for par: Array in [[_mat_verde_on, Color("20e050")], [_mat_amarillo_on, Color("ffc81c")], [_mat_rojo_on, Color("ff2e24")]]:
		var m: StandardMaterial3D = par[0]
		m.albedo_color = par[1]
		m.emission_enabled = true
		m.emission = par[1]
		m.emission_energy_multiplier = 2.6
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_off.albedo_color = Color("242628")

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad or _revision_cache == ciudad.revision:
		return
	_revision_cache = ciudad.revision
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_luces.clear()

	# 1. Señales verticales colocadas por el jugador o generadas.
	for s: Dictionary in ciudad.senales.values():
		var nodo := _crear_senal(ciudad, s)
		if nodo:
			add_child(nodo)

	# 2. Controles de intersección (PARE, CEDA, SEMÁFORO).
	for n: Vector2i in ciudad.controles_cruce:
		var ctrl: Dictionary = ciudad.controles_cruce[n]
		var tc: String = str(ctrl.get("tipo", ""))
		if tc == "ninguno":
			continue
		if not ciudad.red.cruces.has(n):
			continue
		var cr: Dictionary = ciudad.red.cruces[n]
		var idx := 0
		for cid: String in cr.entradas:
			var car: Dictionary = ciudad.red.carriles[cid]
			if int(ctrl.get("prioritaria_via", -1)) == int(car.via) and tc != "semaforo":
				continue
			var pt: Vector2 = car.eje.sample_baked(float(car.largo))
			var dir: Vector2 = (pt - car.eje.sample_baked(maxf(0.0, float(car.largo) - 0.8))).normalized()
			var der: Vector2 = dir.orthogonal()
			var pos_poste: Vector2 = pt + der * 2.15 - dir * 1.15
			var h := ciudad.altura(pos_poste)
			var ang: float = (-dir).angle() - PI * 0.5
			if tc == "semaforo":
				_crear_semaforo(pos_poste, h, ang, n, cid, idx)
			else:
				var pseudo := {tipo = tc, p = pos_poste, giro = ang, via = int(car.via), valor = 30, texto = ""}
				var sn := _crear_senal(ciudad, pseudo)
				if sn:
					add_child(sn)
			idx += 1

func _crear_senal(ciudad: Ciudad, s: Dictionary) -> Node3D:
	var tipo_s: String = str(s.get("tipo", "pare"))
	if tipo_s == "resalto":
		var g_r := Geo.new()
		var pr: Vector2 = s.p
		var hr := ciudad.altura(pr)
		var mi_r := MeshInstance3D.new()
		var ancho_r := 6.6
		var prof_r := 1.4
		for k in 5:
			var xr := lerpf(-ancho_r * 0.42, ancho_r * 0.42, float(k) / 4.0)
			g_r.cara(Vector3(xr - 0.55, 0.08, -prof_r * 0.5), Vector3(xr + 0.55, 0.08, -prof_r * 0.5),
				Vector3(xr + 0.55, 0.08, prof_r * 0.5), Vector3(xr - 0.55, 0.08, prof_r * 0.5),
				AMARILLO if k % 2 == 0 else NEGRO, Vector3.UP)
		mi_r.mesh = g_r.malla()
		mi_r.material_override = material
		mi_r.position = Vector3(pr.x, hr, pr.y)
		mi_r.rotation.y = -float(s.get("giro", 0.0))
		return mi_r

	var p: Vector2 = s.p
	var h := ciudad.altura(p)
	var es_urbana: bool = int(s.get("via", -1)) > 0
	var alt_poste := 2.05 if es_urbana else 1.55
	var g := Geo.new()
	# Poste galvanizado.
	g.vara(Vector3(0, 0, 0), Vector3(0, alt_poste + 0.45, 0), 0.045, 0.045, POSTE, 6)
	var y_pl := alt_poste + 0.35
	match tipo_s:
		"pare":
			_placa_poligono(g, 8, 0.38, y_pl, ROJO, BLANCO)
		"ceda":
			_placa_triangulo_inv(g, 0.42, y_pl, BLANCO, ROJO)
		"vel_max", "no_entrar", "no_virar_izq", "no_virar_der", "no_estacionar":
			var fondo := ROJO if tipo_s == "no_entrar" else (AZUL if tipo_s == "no_estacionar" else BLANCO)
			_placa_poligono(g, 12, 0.34, y_pl, fondo, ROJO)
			if tipo_s == "no_entrar":
				_rect_frente(g, 0.0, y_pl, 0.055, 0.44, 0.10, BLANCO)
			elif tipo_s != "vel_max":
				g.vara(Vector3(-0.20, y_pl + 0.20, 0.06), Vector3(0.20, y_pl - 0.20, 0.06), 0.03, 0.03, ROJO, 4)
		"dir_obligatoria":
			_placa_poligono(g, 12, 0.33, y_pl, AZUL, BLANCO)
			_rect_frente(g, 0.0, y_pl, 0.055, 0.32, 0.09, BLANCO)
		"sentido_unico":
			_rect_frente(g, 0.0, y_pl, 0.02, 0.72, 0.34, AZUL)
			_rect_frente(g, 0.0, y_pl, 0.045, 0.46, 0.10, BLANCO)
		"paso_peatonal", "zona_escolar", "curva_peligrosa":
			_placa_rombo(g, 0.36, y_pl, AMARILLO, NEGRO)
		"nombre_calle":
			_rect_frente(g, 0.0, y_pl, 0.02, 0.96, 0.26, AZUL)
		"destino":
			_rect_frente(g, 0.0, y_pl, 0.02, 1.15, 0.44, VERDE)
	var root_s := Node3D.new()
	root_s.position = Vector3(p.x, h, p.y)
	root_s.rotation.y = -float(s.get("giro", 0.0))
	if g.puntos.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = g.malla()
	mi.material_override = material
	root_s.add_child(mi)
	if tipo_s in ["pare", "vel_max", "nombre_calle", "destino"]:
		var lbl := Label3D.new()
		match tipo_s:
			"pare": lbl.text = "PARE"
			"vel_max": lbl.text = str(int(s.get("valor", 40)))
			"nombre_calle": lbl.text = str(s.get("texto", "Calle"))
			"destino": lbl.text = str(s.get("texto", "Centro →"))
		lbl.font_size = 44 if tipo_s != "vel_max" else 56
		lbl.pixel_size = 0.0045 if tipo_s in ["pare", "vel_max"] else 0.0052
		lbl.modulate = NEGRO if tipo_s == "vel_max" else BLANCO
		lbl.position = Vector3(0.0, y_pl, 0.068)
		root_s.add_child(lbl)
	return root_s

func _crear_semaforo(p: Vector2, h: float, ang: float, nodo: Vector2i, carril_id: String, idx: int) -> void:
	var root_l := Node3D.new()
	root_l.position = Vector3(p.x, h, p.y)
	root_l.rotation.y = -ang
	var g := Geo.new()
	g.vara(Vector3(0, 0, 0), Vector3(0, 3.85, 0), 0.075, 0.065, POSTE, 6)
	g.vara(Vector3(0, 3.65, 0), Vector3(0, 3.65, -0.35), 0.05, 0.05, POSTE, 5)
	# Carcasa negra del cabezal.
	_rect_frente(g, 0.0, 3.25, 0.02, 0.36, 0.96, NEGRO)
	var mi := MeshInstance3D.new()
	mi.mesh = g.malla()
	mi.material_override = material
	root_l.add_child(mi)
	var sph := SphereMesh.new()
	sph.radius = 0.105
	sph.height = 0.21
	sph.radial_segments = 8
	sph.rings = 4
	var m_r := MeshInstance3D.new()
	m_r.mesh = sph
	m_r.position = Vector3(0.0, 3.52, 0.10)
	var m_a := MeshInstance3D.new()
	m_a.mesh = sph
	m_a.position = Vector3(0.0, 3.25, 0.10)
	var m_v := MeshInstance3D.new()
	m_v.mesh = sph
	m_v.position = Vector3(0.0, 2.98, 0.10)
	root_l.add_child(m_r)
	root_l.add_child(m_a)
	root_l.add_child(m_v)
	add_child(root_l)
	_luces.append({nodo = nodo, carril = carril_id, r = m_r, a = m_a, v = m_v, idx = idx})

func actualizar_luces(ciudad: Ciudad, control: ControlTrafico, tiempo_sim: float) -> void:
	if _luces.is_empty() or not ciudad or not control:
		return
	for item: Dictionary in _luces:
		var estado := control.estado_luz(ciudad, item.nodo, item.carril, tiempo_sim)
		item.r.material_override = _mat_rojo_on if estado == "rojo" else _mat_off
		item.a.material_override = _mat_amarillo_on if estado == "amarillo" else _mat_off
		item.v.material_override = _mat_verde_on if estado == "verde" else _mat_off

func _placa_poligono(g: Geo, lados: int, radio: float, y: float, fondo: Color, orla: Color) -> void:
	for i in lados:
		var a0 := TAU * float(i) / float(lados) + PI / float(lados)
		var a1 := TAU * float(i + 1) / float(lados) + PI / float(lados)
		var p0 := Vector3(cos(a0) * radio, y + sin(a0) * radio, 0.03)
		var p1 := Vector3(cos(a1) * radio, y + sin(a1) * radio, 0.03)
		g.cara(Vector3(0, y, 0.03), p0, p1, p1, orla, Vector3.BACK)
		var ri := radio * 0.84
		var q0 := Vector3(cos(a0) * ri, y + sin(a0) * ri, 0.048)
		var q1 := Vector3(cos(a1) * ri, y + sin(a1) * ri, 0.048)
		g.cara(Vector3(0, y, 0.048), q0, q1, q1, fondo, Vector3.BACK)

func _placa_triangulo_inv(g: Geo, radio: float, y: float, fondo: Color, orla: Color) -> void:
	var pts := [
		Vector3(0, y - radio, 0.03),
		Vector3(radio * 0.95, y + radio * 0.65, 0.03),
		Vector3(-radio * 0.95, y + radio * 0.65, 0.03),
	]
	g.cara(pts[0], pts[1], pts[2], pts[2], orla, Vector3.BACK)
	var ri := radio * 0.72
	var pts_i := [
		Vector3(0, y - ri, 0.048),
		Vector3(ri * 0.95, y + ri * 0.65, 0.048),
		Vector3(-ri * 0.95, y + ri * 0.65, 0.048),
	]
	g.cara(pts_i[0], pts_i[1], pts_i[2], pts_i[2], fondo, Vector3.BACK)

func _placa_rombo(g: Geo, radio: float, y: float, fondo: Color, orla: Color) -> void:
	g.cara(Vector3(0, y - radio, 0.03), Vector3(radio, y, 0.03), Vector3(0, y + radio, 0.03), Vector3(-radio, y, 0.03), orla, Vector3.BACK)
	var ri := radio * 0.86
	g.cara(Vector3(0, y - ri, 0.048), Vector3(ri, y, 0.048), Vector3(0, y + ri, 0.048), Vector3(-ri, y, 0.048), fondo, Vector3.BACK)

func _rect_frente(g: Geo, x: float, y: float, z: float, w: float, h: float, col: Color) -> void:
	var hw := w * 0.5
	var hh := h * 0.5
	g.cara(Vector3(x - hw, y - hh, z), Vector3(x + hw, y - hh, z), Vector3(x + hw, y + hh, z), Vector3(x - hw, y + hh, z), col, Vector3.BACK)
