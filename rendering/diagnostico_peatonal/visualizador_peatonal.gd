extends Node3D
class_name VisualizadorPeatonal
## Visualizador 3D económico para diagnóstico de la red peatonal y agentes de prueba.
## Utiliza ImmediateMesh y MultiMeshInstance3D sin mallas humanas ni sobrecarga por nodo.

const AgentePeatonal = preload("res://simulation/peatones/agente_peatonal.gd")

const COLOR_VEREDA := Color(0.18, 0.85, 0.92, 0.95)
const COLOR_ESQUINA := Color(0.32, 0.95, 0.72, 0.95)
const COLOR_CRUCE := Color(1.0, 0.86, 0.18, 1.0)
const COLOR_ACCESO := Color(0.35, 0.95, 0.35, 0.95)
const COLOR_PARADERO := Color(0.28, 0.62, 1.0, 1.0)
const COLOR_BLOQUEADO := Color(0.96, 0.22, 0.22, 0.95)
const COLOR_RUTA := Color(1.0, 0.38, 0.08, 1.0)

var mostrar_grafo := true
var mostrar_nodos := true
var mostrar_accesos := true
var mostrar_bloqueos := true
var mostrar_zonas_espera := true
var mostrar_rutas := true

var _malla_grafo := ImmediateMesh.new()
var _mi_grafo := MeshInstance3D.new()
var _malla_rutas := ImmediateMesh.new()
var _mi_rutas := MeshInstance3D.new()
var _mmi_nodos := MultiMeshInstance3D.new()
var _mmi_agentes := MultiMeshInstance3D.new()
var _mmi_espera := MultiMeshInstance3D.new()
var _mmi_bloqueos := MultiMeshInstance3D.new()

var _mat_linea := StandardMaterial3D.new()
var _mat_solido := StandardMaterial3D.new()
var _mat_bloqueo := StandardMaterial3D.new()


func _init() -> void:
	_mat_linea.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_linea.vertex_color_use_as_albedo = true
	_mat_linea.no_depth_test = false

	_mat_solido.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_solido.vertex_color_use_as_albedo = true

	_mat_bloqueo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_bloqueo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_bloqueo.albedo_color = Color(0.95, 0.18, 0.18, 0.42)
	_mat_bloqueo.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mi_grafo.mesh = _malla_grafo
	_mi_grafo.material_override = _mat_linea
	_mi_grafo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi_grafo)

	_mi_rutas.mesh = _malla_rutas
	_mi_rutas.material_override = _mat_linea
	_mi_rutas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi_rutas)

	var mm_n := MultiMesh.new()
	mm_n.transform_format = MultiMesh.TRANSFORM_3D
	mm_n.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	sph.radial_segments = 8
	sph.rings = 4
	mm_n.mesh = sph
	_mmi_nodos.multimesh = mm_n
	_mmi_nodos.material_override = _mat_solido
	_mmi_nodos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi_nodos)

	var mm_a := MultiMesh.new()
	mm_a.transform_format = MultiMesh.TRANSFORM_3D
	mm_a.use_colors = true
	var cap := CapsuleMesh.new()
	cap.radius = 0.30
	cap.height = 1.68
	cap.radial_segments = 8
	cap.rings = 4
	mm_a.mesh = cap
	_mmi_agentes.multimesh = mm_a
	_mmi_agentes.material_override = _mat_solido
	_mmi_agentes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi_agentes)

	var mm_e := MultiMesh.new()
	mm_e.transform_format = MultiMesh.TRANSFORM_3D
	mm_e.use_colors = true
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.48
	cyl.bottom_radius = 0.48
	cyl.height = 0.08
	cyl.radial_segments = 12
	mm_e.mesh = cyl
	_mmi_espera.multimesh = mm_e
	_mmi_espera.material_override = _mat_solido
	_mmi_espera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi_espera)

	var mm_b := MultiMesh.new()
	mm_b.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mm_b.mesh = box
	_mmi_bloqueos.multimesh = mm_b
	_mmi_bloqueos.material_override = _mat_bloqueo
	_mmi_bloqueos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi_bloqueos)


func actualizar_grafo(nav: Node) -> void:
	_malla_grafo.clear_surfaces()
	if nav == null or not nav.has_method("obtener_grafo"):
		return
	var grafo: RefCounted = nav.call("obtener_grafo")
	if grafo == null:
		return

	# 1. Aristas del grafo.
	_mi_grafo.visible = mostrar_grafo
	if mostrar_grafo and grafo.nodos.size() > 0:
		var hay_lineas := false
		for u in grafo.adyacencia.size():
			for ar: Dictionary in grafo.adyacencia[u]:
				var v := int(ar.destino)
				if v <= u:
					continue
				var hab := bool(ar.habilitada)
				if not hab and not mostrar_bloqueos:
					continue
				if not hay_lineas:
					_malla_grafo.surface_begin(Mesh.PRIMITIVE_LINES)
					hay_lineas = true
				var col := _color_arista(str(ar.tipo), hab)
				var pa: Vector3 = grafo.nodos[u].pos + Vector3(0.0, 0.22, 0.0)
				var pb: Vector3 = grafo.nodos[v].pos + Vector3(0.0, 0.22, 0.0)
				_malla_grafo.surface_set_color(col)
				_malla_grafo.surface_add_vertex(pa)
				_malla_grafo.surface_set_color(col)
				_malla_grafo.surface_add_vertex(pb)
		if hay_lineas:
			_malla_grafo.surface_end()

	# 2. Nodos y accesos.
	var puntos_nodos: Array[Dictionary] = []
	var puntos_espera: Array[Dictionary] = []
	for nd: Dictionary in grafo.nodos:
		var tipo := str(nd.tipo)
		if tipo in ["cruce_espera", "paradero_espera"]:
			if mostrar_zonas_espera:
				var col_e := COLOR_PARADERO if tipo == "paradero_espera" else COLOR_CRUCE
				puntos_espera.append({"pos": nd.pos, "color": col_e})
		if tipo in ["acceso_edificio", "acceso_terreno", "porton"]:
			if mostrar_accesos:
				puntos_nodos.append({"pos": nd.pos, "color": COLOR_ACCESO, "escala": 1.35})
		elif mostrar_nodos:
			var col_n := COLOR_ESQUINA if tipo == "esquina" else COLOR_VEREDA
			puntos_nodos.append({"pos": nd.pos, "color": col_n, "escala": 0.9})

	_mmi_nodos.visible = not puntos_nodos.is_empty()
	_mmi_nodos.multimesh.instance_count = puntos_nodos.size()
	for i in puntos_nodos.size():
		var item := puntos_nodos[i]
		var t := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(item.escala)), (item.pos as Vector3) + Vector3(0.0, 0.28, 0.0))
		_mmi_nodos.multimesh.set_instance_transform(i, t)
		_mmi_nodos.multimesh.set_instance_color(i, item.color)

	_mmi_espera.visible = not puntos_espera.is_empty()
	_mmi_espera.multimesh.instance_count = puntos_espera.size()
	for i in puntos_espera.size():
		var item := puntos_espera[i]
		var t := Transform3D(Basis.IDENTITY, (item.pos as Vector3) + Vector3(0.0, 0.14, 0.0))
		_mmi_espera.multimesh.set_instance_transform(i, t)
		_mmi_espera.multimesh.set_instance_color(i, item.color)

	# 3. Cajas de bloqueos dinámicos AABB.
	var bloqueos: Dictionary = grafo.bloqueos_dinamicos
	_mmi_bloqueos.visible = mostrar_bloqueos and not bloqueos.is_empty()
	_mmi_bloqueos.multimesh.instance_count = bloqueos.size() if mostrar_bloqueos else 0
	if mostrar_bloqueos:
		var idx := 0
		for box_v: Variant in bloqueos.values():
			var box: AABB = box_v
			var sz := box.size.max(Vector3(0.3, 0.3, 0.3))
			var center := box.position + box.size * 0.5
			var t := Transform3D(Basis.IDENTITY.scaled(sz), center)
			_mmi_bloqueos.multimesh.set_instance_transform(idx, t)
			idx += 1


func actualizar_agentes_y_rutas(agentes: Array, ruta_destacada: PackedVector3Array = PackedVector3Array()) -> void:
	_mmi_agentes.multimesh.instance_count = agentes.size()
	for i in agentes.size():
		var ag: AgentePeatonal = agentes[i]
		var t := Transform3D(Basis.IDENTITY, ag.posicion + Vector3(0.0, 0.88, 0.0))
		_mmi_agentes.multimesh.set_instance_transform(i, t)
		_mmi_agentes.multimesh.set_instance_color(i, _color_estado_agente(ag.estado))

	_malla_rutas.clear_surfaces()
	_mi_rutas.visible = mostrar_rutas
	if not mostrar_rutas:
		return

	var rutas_dibujar: Array[PackedVector3Array] = []
	if ruta_destacada.size() >= 2:
		rutas_dibujar.append(ruta_destacada)
	var limite := mini(agentes.size(), 40)
	for i in limite:
		var ag: AgentePeatonal = agentes[i]
		if ag.ruta.size() >= 2:
			rutas_dibujar.append(ag.ruta)

	if rutas_dibujar.is_empty():
		return

	_malla_rutas.surface_begin(Mesh.PRIMITIVE_LINES)
	for r_idx in rutas_dibujar.size():
		var pts := rutas_dibujar[r_idx]
		var col := COLOR_RUTA if (r_idx == 0 and ruta_destacada.size() >= 2) else Color(1.0, 0.72, 0.15, 0.9)
		var y_off := 0.42 if (r_idx == 0 and ruta_destacada.size() >= 2) else 0.34
		for j in range(pts.size() - 1):
			_malla_rutas.surface_set_color(col)
			_malla_rutas.surface_add_vertex(pts[j] + Vector3(0.0, y_off, 0.0))
			_malla_rutas.surface_set_color(col)
			_malla_rutas.surface_add_vertex(pts[j + 1] + Vector3(0.0, y_off, 0.0))
	_malla_rutas.surface_end()


static func _color_arista(tipo: String, habilitada: bool) -> Color:
	if not habilitada:
		return COLOR_BLOQUEADO
	match tipo:
		"cruce":
			return COLOR_CRUCE
		"esquina":
			return COLOR_ESQUINA
		"acceso", "porton":
			return COLOR_ACCESO
		"paradero":
			return COLOR_PARADERO
		_:
			return COLOR_VEREDA


static func _color_estado_agente(estado: String) -> Color:
	match estado:
		AgentePeatonal.ESTADO_CAMINANDO:
			return Color(0.22, 0.95, 0.38, 1.0)
		AgentePeatonal.ESTADO_ESPERANDO_CRUCE:
			return Color(1.0, 0.76, 0.12, 1.0)
		AgentePeatonal.ESTADO_CRUZANDO:
			return Color(0.18, 0.92, 1.0, 1.0)
		AgentePeatonal.ESTADO_ESPERANDO_PARADERO:
			return Color(0.32, 0.56, 1.0, 1.0)
		AgentePeatonal.ESTADO_BLOQUEADO:
			return Color(0.98, 0.22, 0.22, 1.0)
		AgentePeatonal.ESTADO_LLEGADO:
			return Color(0.86, 0.86, 0.92, 1.0)
		_:
			return Color(0.62, 0.62, 0.66, 1.0)
