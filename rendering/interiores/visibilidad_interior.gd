extends RefCounted
class_name VisibilidadInterior
## Controlador de visibilidad isométrica de interiores por vivienda (Sprint 03D — Sección 14).
## - Permite observar interiores desde la cámara ortográfica del Sandbox (`Aerea`):
##     * Ocultación automática o manual del techo.
##     * Selector de piso (0, 1, o seguimiento automático del personaje).
##     * Ocultación visual de plantas superiores SIN eliminar colisiones ni datos.
##     * Atenuación/ocultación de las paredes exteriores frontales que obstruyen la cámara.
##     * Restauración completa al cambiar de edificio o al pasar a 3ª/1ª persona.
## - Afecta exclusivamente al edificio inspeccionado/ocupado (nunca vuelve transparente toda la ciudad).

enum Modo {
	EXTERIOR_COMPLETO,
	INTERIOR_CORTE,
	AUTOMATICO,
}

var modo: Modo = Modo.AUTOMATICO
var piso_seleccionado: int = -1 # -1 = automático según altura del foco/personaje
var atenuar_paredes_frontales: bool = true

var _mat_pared_atenuada: StandardMaterial3D = null
var _edificio_aplicado_id: int = -1


func _init() -> void:
	_mat_pared_atenuada = StandardMaterial3D.new()
	_mat_pared_atenuada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_pared_atenuada.albedo_color = Color(0.82, 0.80, 0.76, 0.14)
	_mat_pared_atenuada.roughness = 0.85
	_mat_pared_atenuada.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED


func establecer_modo(nuevo_modo: Modo) -> void:
	modo = nuevo_modo


func seleccionar_piso(piso: int) -> void:
	piso_seleccionado = piso


func aplicar_a_vivienda_procedural(
	viv_3d: Node3D,
	activar_corte: bool,
	piso_efectivo: int,
	dir_hacia_camara_mundo: Vector3
) -> void:
	if viv_3d == null or not is_instance_valid(viv_3d):
		return

	var techo: Variant = viv_3d.get("nodo_techo")
	if techo is Node3D and is_instance_valid(techo):
		(techo as Node3D).visible = not activar_corte

	var plantas_vis: Variant = viv_3d.get("plantas_visuales")
	if plantas_vis is Dictionary:
		for niv_v: Variant in (plantas_vis as Dictionary):
			var niv := int(niv_v)
			var nodo_pl: Variant = (plantas_vis as Dictionary)[niv_v]
			if nodo_pl is Node3D and is_instance_valid(nodo_pl):
				(nodo_pl as Node3D).visible = (not activar_corte) or (niv <= piso_efectivo)

	var muros_ext: Variant = viv_3d.get("muros_exteriores_vis")
	if muros_ext is Array:
		var dir_cam_xz := Vector2(dir_hacia_camara_mundo.x, dir_hacia_camara_mundo.z)
		if dir_cam_xz.length_squared() > 0.0001:
			dir_cam_xz = dir_cam_xz.normalized()
		else:
			dir_cam_xz = Vector2(0.0, 1.0)

		var rot_y := viv_3d.global_rotation.y
		for info_v: Variant in (muros_ext as Array):
			if not (info_v is Dictionary):
				continue
			var info: Dictionary = info_v
			var mi: Variant = info.get("nodo")
			if not (mi is MeshInstance3D) or not is_instance_valid(mi):
				continue
			var mesh_i := mi as MeshInstance3D
			var mat_base: Material = info.get("mat_base")
			if not activar_corte or not atenuar_paredes_frontales:
				mesh_i.material_override = mat_base
				continue
			var n_loc: Vector2 = info.get("normal_local", Vector2.ZERO)
			# Rotar normal local XZ por global_rotation.y de Node3D (en Godot +rot_y rota +Z hacia +X).
			var c_r := cos(rot_y)
			var s_r := sin(rot_y)
			var n_mundo := Vector2(n_loc.x * c_r + n_loc.y * s_r, -n_loc.x * s_r + n_loc.y * c_r)
			if n_mundo.dot(dir_cam_xz) > 0.24:
				mesh_i.material_override = _mat_pared_atenuada
			else:
				mesh_i.material_override = mat_base


func restaurar_vivienda_procedural(viv_3d: Node3D) -> void:
	aplicar_a_vivienda_procedural(viv_3d, false, 99, Vector3(0.0, 0.0, 1.0))


func aplicar_a_vivienda_personalizada(nodo_arq: Node3D, activar_corte: bool, piso_efectivo: int) -> void:
	if nodo_arq == null or not is_instance_valid(nodo_arq):
		return
	for ch: Node in nodo_arq.get_children():
		if not (ch is Node3D):
			continue
		var n3 := ch as Node3D
		if n3.name.begins_with("Techos") or n3.name.begins_with("Techo"):
			n3.visible = not activar_corte
		elif n3.name.begins_with("Planta_"):
			var partes := n3.name.split("_")
			var niv := int(partes[1]) if partes.size() > 1 else 0
			# Ocultar solo hijos MeshInstance3D de plantas superiores para conservar StaticBody3D intactos.
			var mostrar_pl := (not activar_corte) or (niv <= piso_efectivo)
			for sub: Node in n3.get_children():
				if sub is MeshInstance3D:
					(sub as MeshInstance3D).visible = mostrar_pl
				elif sub is Node3D and not (sub is StaticBody3D):
					(sub as Node3D).visible = mostrar_pl
