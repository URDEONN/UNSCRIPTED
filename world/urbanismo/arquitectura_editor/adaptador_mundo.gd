extends RefCounted
## Adaptador desacoplado entre el constructor arquitectónico 02E-C y el mundo real.
##
## Acepta referencias opcionales a:
## - `mundo` (SubViewport o Node3D donde colgar las mallas)
## - `camara` (Camera3D ortográfica o perspectiva)
## - `terreno` (Comarca u objeto con método `altura(x, z) -> float`)
## - `interfaz` (CanvasLayer o Control raíz)
## - `proveedor_parcelas` (Ciudad u objeto con `objetos`)
## - `proveedor_accesos` (Ciudad u objeto con `vias`)
## - `lienzo` (TextureRect opcional cuando `mundo` es un SubViewport escalado)
## - `material_referencia` (ShaderMaterial opcional de arquitectura para sincronizar ambiente/nubes)

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")

var mundo: Node = null
var camara: Camera3D = null
var terreno: Object = null
var interfaz: Node = null
var proveedor_parcelas: Object = null
var proveedor_accesos: Object = null
var lienzo: TextureRect = null
var material_referencia: ShaderMaterial = null
var pendiente_sintetica := 0.0
var cota_sintetica := 0.0


func configurar(contexto: Dictionary) -> void:
	mundo = contexto.get("mundo", null)
	camara = contexto.get("camara", null)
	terreno = contexto.get("terreno", null)
	interfaz = contexto.get("interfaz", null)
	proveedor_parcelas = contexto.get("proveedor_parcelas", null)
	proveedor_accesos = contexto.get("proveedor_accesos", null)
	lienzo = contexto.get("lienzo", null)
	material_referencia = contexto.get("material_referencia", null)
	if contexto.has("pendiente_sintetica"):
		pendiente_sintetica = float(contexto["pendiente_sintetica"])
	if contexto.has("cota_sintetica"):
		cota_sintetica = float(contexto["cota_sintetica"])
	sincronizar_entorno()


func sincronizar_entorno() -> void:
	if material_referencia != null:
		Materiales.sincronizar_entorno(material_referencia)


func altura_en(x: float, z: float) -> float:
	if terreno != null and terreno.has_method("altura"):
		return float(terreno.call("altura", x, z))
	if absf(pendiente_sintetica) > 0.0001:
		return cota_sintetica + z * pendiente_sintetica
	return cota_sintetica


func callable_altura() -> Callable:
	return Callable(self, "altura_en")


## Proyecta la posición de pantalla del ratón a un plano horizontal XZ en Y = y_plano.
func proyectar_raton_a_plano(pos_pantalla: Vector2, y_plano: float) -> Vector3:
	if camara == null:
		return Vector3.INF
	var uv := pos_pantalla
	if lienzo != null and is_instance_valid(lienzo) and mundo is SubViewport:
		var rect := lienzo.get_global_rect()
		if not rect.has_point(pos_pantalla):
			return Vector3.INF
		var vp: SubViewport = mundo
		uv = (pos_pantalla - rect.position) / rect.size * Vector2(vp.size)
	var origin := camara.project_ray_origin(uv)
	var dir := camara.project_ray_normal(uv)
	if absf(dir.y) < 1e-5:
		return Vector3.INF
	var t := (y_plano - origin.y) / dir.y
	if t < 0.0:
		return Vector3.INF
	return origin + dir * t


## Obtiene polígonos globales de parcelas/obras existentes para detectar invasiones (solo lectura).
func obtener_poligonos_ocupados(ignorar_parcela_id := -1) -> Array:
	var out: Array = []
	if proveedor_parcelas == null or not ("objetos" in proveedor_parcelas):
		return out
	var objs: Variant = proveedor_parcelas.get("objetos")
	if not (objs is Dictionary):
		return out
	for o_var: Variant in (objs as Dictionary).values():
		if not (o_var is Dictionary):
			continue
		var o: Dictionary = o_var
		if int(o.get("id", -1)) == ignorar_parcela_id:
			continue
		if not o.has("p") or not o.has("tam"):
			continue
		var p: Vector2 = o["p"]
		var tam: Vector2 = o["tam"]
		var giro := float(o.get("giro", 0.0))
		var hw := tam.x * 0.5
		var hd := tam.y * 0.5
		var poli := PackedVector2Array()
		for corner: Vector2 in [Vector2(-hw, hd), Vector2(hw, hd), Vector2(hw, -hd), Vector2(-hw, -hd)]:
			poli.append(p + corner.rotated(giro))
		out.append(poli)
	return out


## Devuelve las parcelas existentes (solares vacíos o existentes) de `ciudad` en solo lectura.
func listar_parcelas_mundo() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if proveedor_parcelas == null or not ("objetos" in proveedor_parcelas):
		return out
	var objs: Variant = proveedor_parcelas.get("objetos")
	if not (objs is Dictionary):
		return out
	for o_var: Variant in (objs as Dictionary).values():
		if not (o_var is Dictionary):
			continue
		var o: Dictionary = o_var
		if str(o.get("clase", "")) == "solar":
			out.append({
				"id": int(o.get("id", -1)),
				"origen_mundo": Vector3((o["p"] as Vector2).x, float(o.get("cota", 0.0)), (o["p"] as Vector2).y),
				"giro": float(o.get("giro", 0.0)),
				"tam": o.get("tam", Vector2(14.0, 18.0)),
				"acceso": o.get("acceso", Vector2.ZERO),
			})
	return out


## Busca un solar libre cerca de una coordenada global XZ.
func buscar_parcela_cercana(pos_xz: Vector2, radio := 18.0) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_d := radio
	for par: Dictionary in listar_parcelas_mundo():
		var ori: Vector3 = par["origen_mundo"]
		var d := Vector2(ori.x, ori.z).distance_to(pos_xz)
		if d < mejor_d:
			mejor_d = d
			mejor = par
	return mejor
