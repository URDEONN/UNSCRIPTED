extends Node3D
## Representación visual procedural de señalética vial chilena (referencia CONASET)
## y semáforos sincronizados con la lógica de control_trafico.gd.
## Escala métrica realista: poste 2.05 m urbano / 1.55 m rural; semáforo 4.35 m en acera.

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
var _ciudad_id_cache := -1
var _luces: Array[Dictionary] = []
var _posiciones_postes: Array[Vector2] = []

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

func posiciones_postes() -> Array[Vector2]:
	return _posiciones_postes.duplicate()

func sincronizar_revision(rev: int) -> void:
	_revision_cache = rev

func limpiar() -> void:
	_revision_cache = -1
	_ciudad_id_cache = -1
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_luces.clear()
	_posiciones_postes.clear()

func reconstruir(ciudad: Ciudad) -> void:
	if not ciudad:
		return
	var ciudad_id := ciudad.get_instance_id()
	if _ciudad_id_cache == ciudad_id and _revision_cache == ciudad.revision:
		return
	_ciudad_id_cache = ciudad_id
	_revision_cache = ciudad.revision
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_luces.clear()
	_posiciones_postes.clear()

	# 1. Señales verticales y resaltos colocados por el jugador o generados.
	for s: Dictionary in ciudad.senales.values():
		var nodo := _crear_senal(ciudad, s)
		if nodo:
			add_child(nodo)
			if str(s.get("tipo", "")) != "resalto":
				_posiciones_postes.append(s.p)

	# 2. Controles de intersección (PARE, CEDA, SEMÁFORO): un poste por brazo entrante,
	#    ubicado estrictamente sobre la acera derecha fuera de todas las calzadas.
	for n: Vector2i in ciudad.controles_cruce:
		var ctrl: Dictionary = ciudad.controles_cruce[n]
		var tc: String = str(ctrl.get("tipo", ""))
		if tc == "ninguno":
			continue
		if not ciudad.red.cruces.has(n):
			continue
		var cr: Dictionary = ciudad.red.cruces[n]
		var brazos := Ciudad.brazos_cruce(ciudad.vias, ciudad.nodos, n)
		var idx := 0
		for brazo: Dictionary in brazos:
			if not bool(brazo.entra) or int(brazo.via_id) <= 0:
				continue
			if tc != "semaforo" and int(ctrl.get("prioritaria_via", -1)) == int(brazo.via_id):
				continue
			var carril_id := ""
			for cid_v: Variant in cr.entradas:
				var cid := str(cid_v)
				var car: Dictionary = ciudad.red.carriles[cid]
				if int(car.via) == int(brazo.via_id) and int(car.signo) == int(brazo.signo_hacia):
					carril_id = cid
					break
			if carril_id.is_empty():
				continue
			var v: Dictionary = brazo.via
			var curva: Curve2D = v.curva
			var largo: float = float(v.largo)
			var s_corte: float = float(brazo.s_corte)
			var signo_h: float = float(brazo.signo_hacia)
			var d_back: float = minf(float(brazo.d_poste), maxf(float(brazo.r_borde_cruce) + 0.8, float(brazo.largo_brazo) - 1.5))
			var lat_base: float = float(v.calzada) * 0.5 + 0.58
			var pos_poste := Vector2.ZERO
			var t_dir: Vector2 = brazo.dir_hacia
			var hallado := false
			for step in 6:
				var d_try := d_back + float(step) * 0.65
				var lat_try := lat_base + (0.25 if step >= 3 else 0.0)
				var s_try := clampf(s_corte - signo_h * d_try, 0.5, largo - 0.5)
				var c_pt := curva.sample_baked(s_try)
				var p_adel := curva.sample_baked(clampf(s_try + signo_h * 0.6, 0.0, largo))
				var p_atras := curva.sample_baked(clampf(s_try - signo_h * 0.6, 0.0, largo))
				var td := (p_adel - p_atras).normalized()
				if td.length_squared() < 0.01:
					td = brazo.dir_hacia
				var der := Ciudad.derecha_2d(td)
				var p_try := c_pt + der * lat_try
				if ciudad.punto_libre_de_calzadas(p_try, 0.45):
					pos_poste = p_try
					t_dir = td
					hallado = true
					break
			if not hallado:
				# Último recurso: proyectar hacia afuera en la esquina derecha del brazo.
				var s_fb := clampf(s_corte - signo_h * (d_back + 3.2), 0.5, largo - 0.5)
				var c_fb := curva.sample_baked(s_fb)
				var der_fb := Ciudad.derecha_2d(t_dir)
				pos_poste = c_fb + der_fb * (lat_base + 0.9)
			var h := ciudad.altura(pos_poste)
			var ang: float = Ciudad.giro_hacia(-t_dir)
			if tc == "semaforo":
				_crear_semaforo(pos_poste, h, ang, n, carril_id, idx)
				_posiciones_postes.append(pos_poste)
			else:
				var pseudo := {tipo = tc, p = pos_poste, giro = ang, via = int(brazo.via_id), valor = 30, texto = ""}
				var sn := _crear_senal(ciudad, pseudo)
				if sn:
					add_child(sn)
					_posiciones_postes.append(pos_poste)
			idx += 1

func _crear_resalto_malla(ancho_r: float) -> ArrayMesh:
	var g_r := Geo.new()
	var prof_base := 1.5
	var prof_cima := 0.7
	var alto := 0.095
	var n_franjas := maxi(4, int(round(ancho_r / 0.85)))
	var hw_base := prof_base * 0.5
	var hw_cima := prof_cima * 0.5
	for k in n_franjas:
		var x0 := lerpf(-ancho_r * 0.5, ancho_r * 0.5, float(k) / float(n_franjas))
		var x1 := lerpf(-ancho_r * 0.5, ancho_r * 0.5, float(k + 1) / float(n_franjas))
		var col := AMARILLO if k % 2 == 0 else NEGRO
		# Rampa trasera (-Z)
		g_r.cara(Vector3(x0, 0.01, -hw_base), Vector3(x1, 0.01, -hw_base), Vector3(x1, alto, -hw_cima), Vector3(x0, alto, -hw_cima), col, Vector3(0.0, 0.96, -0.26).normalized())
		# Meseta superior
		g_r.cara(Vector3(x0, alto, -hw_cima), Vector3(x1, alto, -hw_cima), Vector3(x1, alto, hw_cima), Vector3(x0, alto, hw_cima), col, Vector3.UP)
		# Rampa delantera (+Z)
		g_r.cara(Vector3(x0, alto, hw_cima), Vector3(x1, alto, hw_cima), Vector3(x1, 0.01, hw_base), Vector3(x0, 0.01, hw_base), col, Vector3(0.0, 0.96, 0.26).normalized())
	# Tapas laterales
	g_r.cara(Vector3(-ancho_r * 0.5, 0.01, -hw_base), Vector3(-ancho_r * 0.5, alto, -hw_cima), Vector3(-ancho_r * 0.5, alto, hw_cima), Vector3(-ancho_r * 0.5, 0.01, hw_base), NEGRO, Vector3.LEFT)
	g_r.cara(Vector3(ancho_r * 0.5, 0.01, hw_base), Vector3(ancho_r * 0.5, alto, hw_cima), Vector3(ancho_r * 0.5, alto, -hw_cima), Vector3(ancho_r * 0.5, 0.01, -hw_base), NEGRO, Vector3.RIGHT)
	return g_r.malla()

func _crear_senal(ciudad: Ciudad, s: Dictionary) -> Node3D:
	var tipo_s: String = str(s.get("tipo", "pare"))
	if tipo_s == "resalto":
		var pr: Vector2 = s.p
		var hr := ciudad.altura(pr)
		var v_r: Dictionary = ciudad.vias.get(int(s.get("via", -1)), {})
		var ancho_r := (float(v_r.calzada) - 0.14) if not v_r.is_empty() else 6.2
		var mi_r := MeshInstance3D.new()
		mi_r.mesh = _crear_resalto_malla(ancho_r)
		mi_r.material_override = material
		mi_r.position = Vector3(pr.x, hr, pr.y)
		mi_r.rotation.y = -float(s.get("giro", 0.0))
		return mi_r

	var p: Vector2 = s.p
	var h := ciudad.altura(p)
	var es_urbana: bool = int(s.get("via", -1)) > 0
	var alt_poste := 2.05 if es_urbana else 1.55
	var root_s := _construir_nodo_senal(tipo_s, alt_poste, int(s.get("valor", 40)), str(s.get("texto", "")))
	if not root_s:
		return null
	root_s.position = Vector3(p.x, h, p.y)
	root_s.rotation.y = -float(s.get("giro", 0.0))
	return root_s

func _construir_nodo_senal(tipo_s: String, alt_poste: float, valor := 40, texto := "") -> Node3D:
	var g := Geo.new()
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
			elif tipo_s == "no_virar_izq":
				_rect_frente(g, 0.06, y_pl - 0.04, 0.052, 0.08, 0.28, NEGRO)
				_rect_frente(g, -0.06, y_pl + 0.08, 0.052, 0.24, 0.08, NEGRO)
				g.vara(Vector3(-0.20, y_pl + 0.20, 0.065), Vector3(0.20, y_pl - 0.20, 0.065), 0.03, 0.03, ROJO, 4)
			elif tipo_s == "no_virar_der":
				_rect_frente(g, -0.06, y_pl - 0.04, 0.052, 0.08, 0.28, NEGRO)
				_rect_frente(g, 0.06, y_pl + 0.08, 0.052, 0.24, 0.08, NEGRO)
				g.vara(Vector3(-0.20, y_pl + 0.20, 0.065), Vector3(0.20, y_pl - 0.20, 0.065), 0.03, 0.03, ROJO, 4)
			elif tipo_s != "vel_max":
				g.vara(Vector3(-0.20, y_pl + 0.20, 0.065), Vector3(0.20, y_pl - 0.20, 0.065), 0.03, 0.03, ROJO, 4)
		"dir_obligatoria":
			_placa_poligono(g, 12, 0.33, y_pl, AZUL, BLANCO)
			_rect_frente(g, 0.0, y_pl, 0.055, 0.32, 0.09, BLANCO)
		"sentido_unico":
			_rect_frente(g, 0.0, y_pl, 0.02, 0.72, 0.34, AZUL)
			_rect_frente(g, 0.0, y_pl, 0.045, 0.46, 0.10, BLANCO)
		"paso_peatonal", "zona_escolar", "curva_peligrosa":
			_placa_rombo(g, 0.36, y_pl, AMARILLO, NEGRO)
			if tipo_s == "paso_peatonal":
				for bx: float in [-0.14, 0.0, 0.14]:
					_rect_frente(g, bx, y_pl - 0.08, 0.055, 0.07, 0.16, NEGRO)
				_rect_frente(g, 0.0, y_pl + 0.10, 0.055, 0.12, 0.12, NEGRO)
			elif tipo_s == "zona_escolar":
				_rect_frente(g, -0.09, y_pl, 0.055, 0.09, 0.26, NEGRO)
				_rect_frente(g, 0.09, y_pl - 0.03, 0.055, 0.08, 0.20, NEGRO)
		"nombre_calle":
			_rect_frente(g, 0.0, y_pl, 0.02, 0.96, 0.26, AZUL)
		"destino":
			_rect_frente(g, 0.0, y_pl, 0.02, 1.15, 0.44, VERDE)
	if g.puntos.is_empty():
		return null
	var root_s := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = g.malla()
	mi.material_override = material
	root_s.add_child(mi)
	if tipo_s in ["pare", "vel_max", "nombre_calle", "destino"]:
		var lbl := Label3D.new()
		match tipo_s:
			"pare": lbl.text = "PARE"
			"vel_max": lbl.text = str(valor)
			"nombre_calle": lbl.text = texto if not texto.is_empty() else "Calle"
			"destino": lbl.text = texto if not texto.is_empty() else "Centro →"
		lbl.font_size = 44 if tipo_s != "vel_max" else 56
		lbl.pixel_size = 0.0045 if tipo_s in ["pare", "vel_max"] else 0.0052
		lbl.modulate = NEGRO if tipo_s == "vel_max" else BLANCO
		lbl.position = Vector3(0.0, y_pl, 0.068)
		root_s.add_child(lbl)
	return root_s

func _construir_semaforo_modelo() -> Dictionary:
	var root_l := Node3D.new()
	const CatInfra = preload("res://world/infraestructura_procedural/catalogo.gd")
	var data := CatInfra.construir("semaforo_vehicular_vertical_cl_01", 1, 0, false, 4000)
	var cont := Node3D.new()
	cont.rotation.y = PI # Alinea frente -Z de D3 con frente +Z del sistema vial.
	root_l.add_child(cont)
	var mi := MeshInstance3D.new()
	mi.mesh = data.get("malla")
	mi.material_override = material
	cont.add_child(mi)
	var luces: Array = (data.get("meta", {}) as Dictionary).get("luces", [])
	var sph := SphereMesh.new()
	sph.radius = 0.118
	sph.height = 0.236
	sph.radial_segments = 10
	sph.rings = 5
	var rot_p := Basis(Vector3.UP, PI)
	var pos_r := rot_p * (luces[0].pos as Vector3 if luces.size() >= 1 else Vector3(-0.62, 4.72, -0.12))
	var pos_a := rot_p * (luces[1].pos as Vector3 if luces.size() >= 2 else Vector3(-0.62, 4.30, -0.12))
	var pos_v := rot_p * (luces[2].pos as Vector3 if luces.size() >= 3 else Vector3(-0.62, 3.88, -0.12))
	var m_r := MeshInstance3D.new()
	m_r.mesh = sph
	m_r.position = pos_r
	var m_a := MeshInstance3D.new()
	m_a.mesh = sph
	m_a.position = pos_a
	var m_v := MeshInstance3D.new()
	m_v.mesh = sph
	m_v.position = pos_v
	root_l.add_child(m_r)
	root_l.add_child(m_a)
	root_l.add_child(m_v)
	return {root = root_l, r = m_r, a = m_a, v = m_v}

func _crear_semaforo(p: Vector2, h: float, ang: float, nodo: Vector2i, carril_id: String, idx: int) -> void:
	var mod := _construir_semaforo_modelo()
	var root_l: Node3D = mod.root
	root_l.position = Vector3(p.x, h, p.y)
	root_l.rotation.y = -ang
	add_child(root_l)
	_luces.append({nodo = nodo, carril = carril_id, r = mod.r, a = mod.a, v = mod.v, idx = idx})

func crear_preview(tipo_preview: String) -> Node3D:
	if tipo_preview == "semaforo":
		var mod := _construir_semaforo_modelo()
		mod.r.material_override = _mat_rojo_on
		mod.a.material_override = _mat_amarillo_on
		mod.v.material_override = _mat_verde_on
		var root_p: Node3D = mod.root
		root_p.position = Vector3(0.35, 0.0, 0.0)
		return root_p
	if tipo_preview == "ninguno":
		var root_n := Node3D.new()
		var g := Geo.new()
		g.vara(Vector3(0, 0, 0), Vector3(0, 2.0, 0), 0.055, 0.055, POSTE, 6)
		g.vara(Vector3(-0.42, 1.85, 0.05), Vector3(0.42, 1.05, 0.05), 0.075, 0.075, ROJO, 5)
		g.vara(Vector3(0.42, 1.85, 0.05), Vector3(-0.42, 1.05, 0.05), 0.075, 0.075, ROJO, 5)
		var mi := MeshInstance3D.new()
		mi.mesh = g.malla()
		mi.material_override = material
		root_n.add_child(mi)
		return root_n
	if tipo_preview == "resalto":
		var root_rb := Node3D.new()
		var mi_rb := MeshInstance3D.new()
		mi_rb.mesh = _crear_resalto_malla(4.6)
		mi_rb.material_override = material
		root_rb.add_child(mi_rb)
		return root_rb
	if tipo_preview.begins_with("vel_max_"):
		var vel := int(tipo_preview.get_slice("_", 2))
		return _construir_nodo_senal("vel_max", 1.85, vel)
	return _construir_nodo_senal(tipo_preview, 1.85, 30)

func actualizar_luces(ciudad: Ciudad, control: ControlTrafico, tiempo_sim: float) -> void:
	if _luces.is_empty() or not ciudad or not control:
		return
	for item: Dictionary in _luces:
		var estado := control.estado_luz(ciudad, item.nodo, item.carril, tiempo_sim)
		item.r.material_override = _mat_rojo_on if estado == "rojo" else _mat_off
		item.a.material_override = _mat_amarillo_on if estado == "amarillo" else _mat_off
		item.v.material_override = _mat_verde_on if estado == "verde" else _mat_off

func _caja(g: Geo, x: float, y: float, z: float, w: float, h: float, d: float, col: Color) -> void:
	var p := Vector3(x, y, z)
	var vx := Vector3.RIGHT * w * 0.5
	var vy := Vector3.UP * h * 0.5
	var vz := Vector3.BACK * d * 0.5
	g.cara(p - vx + vy - vz, p + vx + vy - vz, p + vx + vy + vz, p - vx + vy + vz, col, Vector3.UP)
	g.cara(p - vx - vy - vz, p - vx - vy + vz, p + vx - vy + vz, p + vx - vy - vz, col, Vector3.DOWN)
	for lado in [-1, 1]:
		g.cara(p + vx * lado - vy - vz, p + vx * lado + vy - vz, p + vx * lado + vy + vz, p + vx * lado - vy + vz, col, Vector3.RIGHT * lado)
		g.cara(p + vz * lado - vx - vy, p + vz * lado - vx + vy, p + vz * lado + vx + vy, p + vz * lado + vx - vy, col, Vector3.BACK * lado)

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
