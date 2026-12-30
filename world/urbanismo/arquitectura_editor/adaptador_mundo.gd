extends RefCounted
## Adaptador desacoplado entre el constructor arquitectónico 02E.1-C y el mundo real.
##
## Acepta referencias opcionales (todas con degradación controlada si faltan):
## - `mundo` (SubViewport o Node3D donde colgar las mallas)
## - `camara` (Camera3D ortográfica o perspectiva)
## - `terreno` (Comarca u objeto con método `altura(x, z) -> float`)
## - `interfaz` (CanvasLayer o Control raíz)
## - `gestor_herramientas` (referencia opcional al gestor central)
## - `proyectar_cursor` (Callable(Vector2) -> Dictionary {valido, posicion, normal})
## - `altura_terreno` (Callable(Vector2) -> float)
## - `proveedor_parcelas` (Ciudad u objeto con `objetos`)
## - `proveedor_accesos` (Ciudad u objeto con `vias`)
## - `entrada_gestionada` (bool: true si un gestor externo distribuye eventos)
## - `lienzo` (TextureRect opcional cuando `mundo` es un SubViewport escalado)
## - `material_referencia` (ShaderMaterial opcional para sincronizar ambiente/nubes)
## - `bosque` (opcional: nodo con `aplicar_despeje(celdas, quitar)` para exclusión reversible)

const Datos = preload("res://world/urbanismo/arquitectura_editor/datos_arq.gd")
const Materiales = preload("res://world/urbanismo/arquitectura_editor/materiales_arq.gd")

var mundo: Node = null
var camara: Camera3D = null
var terreno: Object = null
var interfaz: Node = null
var gestor_herramientas: Object = null
var proyectar_cursor_cb: Callable = Callable()
var altura_terreno_cb: Callable = Callable()
var proveedor_parcelas: Object = null
var proveedor_accesos: Object = null
var entrada_gestionada := false
var lienzo: TextureRect = null
var material_referencia: ShaderMaterial = null
var bosque: Object = null
var pendiente_sintetica := 0.0
var cota_sintetica := 0.0

var _celdas_despejadas_por_doc: Dictionary = {} # doc_id -> Array[int]


func configurar(contexto: Dictionary) -> void:
	mundo = contexto.get("mundo", mundo)
	camara = contexto.get("camara", camara)
	terreno = contexto.get("terreno", terreno)
	interfaz = contexto.get("interfaz", interfaz)
	gestor_herramientas = contexto.get("gestor_herramientas", gestor_herramientas)
	if contexto.has("proyectar_cursor"):
		var pc: Variant = contexto["proyectar_cursor"]
		proyectar_cursor_cb = pc if pc is Callable else Callable()
	if contexto.has("altura_terreno"):
		var at: Variant = contexto["altura_terreno"]
		altura_terreno_cb = at if at is Callable else Callable()
	proveedor_parcelas = contexto.get("proveedor_parcelas", proveedor_parcelas)
	proveedor_accesos = contexto.get("proveedor_accesos", proveedor_accesos)
	if contexto.has("entrada_gestionada"):
		entrada_gestionada = bool(contexto["entrada_gestionada"])
	lienzo = contexto.get("lienzo", lienzo)
	material_referencia = contexto.get("material_referencia", material_referencia)
	bosque = contexto.get("bosque", bosque)
	if contexto.has("pendiente_sintetica"):
		pendiente_sintetica = float(contexto["pendiente_sintetica"])
	if contexto.has("cota_sintetica"):
		cota_sintetica = float(contexto["cota_sintetica"])
	sincronizar_entorno()


func sincronizar_entorno() -> void:
	if material_referencia != null:
		Materiales.sincronizar_entorno(material_referencia)


func altura_en(x: float, z: float) -> float:
	if altura_terreno_cb.is_valid():
		return float(altura_terreno_cb.call(Vector2(x, z)))
	if terreno != null and terreno.has_method("altura"):
		return float(terreno.call("altura", x, z))
	if absf(pendiente_sintetica) > 0.0001:
		return cota_sintetica + z * pendiente_sintetica
	return cota_sintetica


func callable_altura() -> Callable:
	return Callable(self, "altura_en")


## Convierte coordenadas de pantalla del ratón a coordenadas del SubViewport de mundo (si aplica).
func a_coords_viewport(pos_pantalla: Vector2) -> Vector2:
	if lienzo != null and is_instance_valid(lienzo) and mundo is SubViewport:
		var rect := lienzo.get_global_rect()
		if not rect.has_point(pos_pantalla):
			return Vector2(-1, -1)
		var vp: SubViewport = mundo
		return (pos_pantalla - rect.position) / rect.size * Vector2(vp.size)
	return pos_pantalla


## Proyecta la posición de pantalla del ratón a un plano horizontal XZ en Y = y_plano.
func proyectar_raton_a_plano(pos_pantalla: Vector2, y_plano: float) -> Vector3:
	if proyectar_cursor_cb.is_valid():
		var res_v: Variant = proyectar_cursor_cb.call(pos_pantalla)
		if res_v is Dictionary and bool(res_v.get("valido", false)):
			var pos_cb: Vector3 = res_v.get("posicion", Vector3.INF)
			if pos_cb != Vector3.INF:
				# Si el callback entrega un punto sobre el terreno y la cámara existe,
				# refinar sobre el plano exacto de la planta activa cuando está por encima.
				if camara != null and absf(y_plano - pos_cb.y) > 0.05:
					var uv_r := a_coords_viewport(pos_pantalla)
					if uv_r.x >= 0.0:
						var o_r := camara.project_ray_origin(uv_r)
						var d_r := camara.project_ray_normal(uv_r)
						if absf(d_r.y) >= 1e-5:
							var t_r := (y_plano - o_r.y) / d_r.y
							if t_r >= 0.0:
								return o_r + d_r * t_r
				return pos_cb
	if camara == null:
		return Vector3.INF
	var uv := a_coords_viewport(pos_pantalla)
	if uv.x < 0.0:
		return Vector3.INF
	var origin := camara.project_ray_origin(uv)
	var dir := camara.project_ray_normal(uv)
	if absf(dir.y) < 1e-5:
		return Vector3.INF
	var t := (y_plano - origin.y) / dir.y
	if t < 0.0:
		return Vector3.INF
	return origin + dir * t


## Despeja vegetación de forma reversible bajo el polígono de la parcela/vivienda
## sin modificar `bosque.gd`.
func despejar_vegetacion(doc: Dictionary, margen := 1.0) -> int:
	if bosque == null or not bosque.has_method("aplicar_despeje"):
		return 0
	var doc_id := str(doc.get("id", ""))
	restaurar_vegetacion(doc_id)
	var par: Dictionary = doc.get("parcela", {})
	var poli_local: PackedVector2Array = par.get("poligono", PackedVector2Array())
	if poli_local.size() < 3:
		return 0
	var poli_m := PackedVector2Array()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v: Vector2 in poli_local:
		var wm := Datos.local_a_mundo_2d(doc, v)
		poli_m.append(wm)
		lo.x = minf(lo.x, wm.x)
		lo.y = minf(lo.y, wm.y)
		hi.x = maxf(hi.x, wm.x)
		hi.y = maxf(hi.y, wm.y)
	var celdas: Array[int] = []
	for gz in range(maxi(-256, floori(lo.y - margen)), mini(256, ceili(hi.y + margen)) + 1):
		for gx in range(maxi(-256, floori(lo.x - margen)), mini(256, ceili(hi.x + margen)) + 1):
			var p := Vector2(float(gx), float(gz))
			var dentro := Geometry2D.is_point_in_polygon(p, poli_m)
			if not dentro and margen > 0.05:
				for i in poli_m.size():
					var cp := Geometry2D.get_closest_point_to_segment(p, poli_m[i], poli_m[(i + 1) % poli_m.size()])
					if cp.distance_to(p) <= margen:
						dentro = true
						break
			if dentro:
				celdas.append((gz + 256) * 513 + (gx + 256))
	if not celdas.is_empty():
		bosque.call("aplicar_despeje", celdas, false)
		_celdas_despejadas_por_doc[doc_id] = celdas
	return celdas.size()


func restaurar_vegetacion(doc_id: String) -> void:
	if bosque == null or not bosque.has_method("aplicar_despeje"):
		return
	if not _celdas_despejadas_por_doc.has(doc_id):
		return
	var prev: Array = _celdas_despejadas_por_doc[doc_id]
	if not prev.is_empty():
		bosque.call("aplicar_despeje", prev, true)
	_celdas_despejadas_por_doc.erase(doc_id)


func restaurar_toda_vegetacion() -> void:
	for k: String in _celdas_despejadas_por_doc.keys():
		restaurar_vegetacion(k)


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


## Devuelve las parcelas existentes (solares de `ciudad`) indicando disponibilidad.
func listar_parcelas_mundo() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if proveedor_parcelas == null or not ("objetos" in proveedor_parcelas):
		return out
	var objs: Variant = proveedor_parcelas.get("objetos")
	if not (objs is Dictionary):
		return out
	var ocupados := {}
	for o_var: Variant in (objs as Dictionary).values():
		if o_var is Dictionary and str(o_var.get("clase", "")) == "obra":
			var sid := int(o_var.get("solar", -1))
			if sid >= 0:
				ocupados[sid] = true
	for o_var: Variant in (objs as Dictionary).values():
		if not (o_var is Dictionary):
			continue
		var o: Dictionary = o_var
		if str(o.get("clase", "")) == "solar":
			var oid := int(o.get("id", -1))
			var edif_flag := bool(o.get("edificio", false)) or ocupados.has(oid)
			var p2: Vector2 = o["p"]
			out.append({
				"id": oid,
				"origen_mundo": Vector3(p2.x, altura_en(p2.x, p2.y), p2.y),
				"giro": float(o.get("giro", 0.0)),
				"tam": o.get("tam", Vector2(14.0, 18.0)),
				"acceso": o.get("acceso", Vector2.ZERO),
				"disponible": not edif_flag,
			})
	return out


## Busca un solar libre cerca de una coordenada global XZ.
func buscar_parcela_cercana(pos_xz: Vector2, radio := 24.0, solo_disponibles := true) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_d := radio
	for par: Dictionary in listar_parcelas_mundo():
		if solo_disponibles and not bool(par.get("disponible", true)):
			continue
		var ori: Vector3 = par["origen_mundo"]
		var d := Vector2(ori.x, ori.z).distance_to(pos_xz)
		if d < mejor_d:
			mejor_d = d
			mejor = par
	return mejor
