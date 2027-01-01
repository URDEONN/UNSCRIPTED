extends RefCounted
class_name AdaptadorPoblacionCodex
## Adaptador de integración para el contrato de control manual de ciudadanos con Codex (Sprint 03D).
## Consume prioritariamente los métodos públicos acordados en el gestor de multitudes:
##   - obtener_ciudadano(id: int) -> Dictionary
##   - solicitar_control_manual(id: int) -> bool
##   - actualizar_control_manual(id, posicion, velocidad, direccion, accion) -> void
##   - liberar_control_manual(id: int) -> bool
##   - obtener_visual_ciudadano(id: int) -> Node3D
## Mantiene además compatibilidad por composición si se conecta un gestor anterior y separa
## explícitamente los metadatos temporales de demostración cuando aún no está conectado 02F.

const NOMBRES_DEMO := [
	"Camila", "Matías", "Valentina", "Sebastián", "Francisca",
	"Diego", "Catalina", " Nicolás", "Javiera", "Tomás",
	"Constanza", "Felipe", "Fernanda", "Ignacio", " Daniela",
	"Rodrigo", "Macarena", "Cristóbal", "Antonia", "Vicente"
]

const APELLIDOS_DEMO := [
	"Rojas", "Muñoz", "Díaz", "González", "Soto",
	"Contreras", "Silva", "Martínez", "Sepúlveda", "Morales",
	"Fuentes", "Valenzuela", "Araya", "Figueroa", "Espinoza"
]

var gestor: Node = null
var _controlados_fallback: Dictionary = {}


func vincular(p_gestor: Node) -> void:
	gestor = p_gestor
	_controlados_fallback.clear()


func esta_disponible() -> bool:
	return gestor != null and is_instance_valid(gestor)


func listar_ciudadanos() -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	if not esta_disponible():
		return resultado
	var lista_raw: Variant = gestor.get("ciudadanos")
	if lista_raw is Array:
		for item: Variant in (lista_raw as Array):
			if item is Dictionary:
				resultado.append(item as Dictionary)
	return resultado


func obtener_ciudadano(id: int) -> Dictionary:
	if not esta_disponible() or id <= 0:
		return {}
	if gestor.has_method("obtener_ciudadano"):
		var d: Variant = gestor.call("obtener_ciudadano", id)
		if d is Dictionary and not (d as Dictionary).is_empty() and int((d as Dictionary).get("id", -1)) == id:
			return d as Dictionary
	for c: Dictionary in listar_ciudadanos():
		if int(c.get("id", -1)) == id:
			return c
	return {}


func solicitar_control_manual(id: int) -> bool:
	if not esta_disponible() or id <= 0:
		return false
	if gestor.has_method("solicitar_control_manual"):
		return bool(gestor.call("solicitar_control_manual", id))
	var c := obtener_ciudadano(id)
	if c.is_empty():
		return false
	_controlados_fallback[id] = true
	var cola: Variant = gestor.get("cola_rutas")
	if cola is RefCounted and (cola as RefCounted).has_method("cancelar_agente"):
		(cola as RefCounted).call("cancelar_agente", id)
	c["estado"] = "CONTROL_MANUAL"
	c["velocidad"] = Vector3.ZERO
	c["vel_deseada"] = Vector3.ZERO
	var vis := obtener_visual_ciudadano(id)
	if vis != null:
		vis.visible = true
		if vis.has_method("establecer_lod"):
			vis.call("establecer_lod", 0)
	return true


func actualizar_control_manual(
	id: int,
	posicion: Vector3,
	velocidad: Vector3,
	direccion: Vector3,
	accion: StringName
) -> void:
	if not esta_disponible() or id <= 0:
		return
	if gestor.has_method("actualizar_control_manual"):
		gestor.call("actualizar_control_manual", id, posicion, velocidad, direccion, accion)
		return
	if not _controlados_fallback.has(id):
		return
	var c := obtener_ciudadano(id)
	if c.is_empty():
		return
	c["posicion"] = posicion
	c["velocidad"] = velocidad
	c["vel_deseada"] = velocidad
	var dir_xz := Vector3(direccion.x, 0.0, direccion.z)
	if dir_xz.length_squared() > 0.0001:
		c["direccion"] = dir_xz.normalized()
	var vis := obtener_visual_ciudadano(id)
	if vis != null:
		vis.position = posicion
		if vis.has_method("establecer_accion"):
			vis.call("establecer_accion", accion)
		if vis.has_method("establecer_movimiento"):
			vis.call("establecer_movimiento", velocidad, c.get("direccion", Vector3.FORWARD))


func liberar_control_manual(
	id: int,
	puntos_salida_previos: PackedVector3Array = PackedVector3Array()
) -> bool:
	if not esta_disponible() or id <= 0:
		return false
	if gestor.has_method("liberar_control_manual"):
		# Si el gestor admite el segundo parámetro opcional (extensión 03D), entregar salida limpia;
		# si es la implementación estricta de 1 argumento de Codex, invocar con 1 argumento.
		if gestor.has_method("esta_en_control_manual") and not puntos_salida_previos.is_empty():
			return bool(gestor.call("liberar_control_manual", id, puntos_salida_previos))
		return bool(gestor.call("liberar_control_manual", id))
	if not _controlados_fallback.has(id):
		return false
	_controlados_fallback.erase(id)
	var c := obtener_ciudadano(id)
	if c.is_empty():
		return false
	c["velocidad"] = Vector3.ZERO
	c["vel_deseada"] = Vector3.ZERO
	c["estado"] = "CAMINANDO"
	c["ruta"] = PackedVector3Array()
	c["indice_tramo"] = 0
	return true


func obtener_visual_ciudadano(id: int) -> Node3D:
	if not esta_disponible() or id <= 0:
		return null
	if gestor.has_method("obtener_visual_ciudadano"):
		var v: Variant = gestor.call("obtener_visual_ciudadano", id)
		if v is Node3D and is_instance_valid(v):
			return v as Node3D
	var mapa_nodos: Variant = gestor.get("_nodos_humano")
	if mapa_nodos is Dictionary and (mapa_nodos as Dictionary).has(id):
		var n: Variant = (mapa_nodos as Dictionary)[id]
		if n is Node3D and is_instance_valid(n):
			return n as Node3D
	return null


func contar_nodos_visuales_de(id: int) -> int:
	if not esta_disponible():
		return 0
	var cont: Variant = gestor.get("_contenedor_humanos")
	if not (cont is Node):
		return 1 if obtener_visual_ciudadano(id) != null else 0
	var Prefijo := "Humano_%d" % id
	var total := 0
	for h: Node in (cont as Node).get_children():
		if h.name == Prefijo and not h.is_queued_for_deletion():
			total += 1
	return total


func obtener_ficha_ciudadano(id: int) -> Dictionary:
	var c := obtener_ciudadano(id)
	if c.is_empty():
		return {}
	var semilla := int(c.get("semilla", id * 97 + 37127))
	var arq := str(c.get("arquetipo", "H01"))
	var tiene_nombre_real := c.has("nombre") and not str(c.get("nombre", "")).strip_edges().is_empty()
	var tiene_edad_real := c.has("edad") and int(c.get("edad", -1)) > 0

	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 17 + id
	var nombre_demo := "%s %s" % [
		str(NOMBRES_DEMO[posmod(semilla, NOMBRES_DEMO.size())]).strip_edges(),
		str(APELLIDOS_DEMO[posmod(semilla / 7, APELLIDOS_DEMO.size())]).strip_edges()
	]
	var edad_demo := rng.randi_range(19, 54)
	if arq == "H01":
		edad_demo = rng.randi_range(18, 25)
	elif arq == "H04":
		edad_demo = rng.randi_range(64, 79)

	var viv_id := int(c.get("vivienda_id", -1))
	var dest: Vector3 = c.get("destino", Vector3.ZERO)
	var dest_tipo := str(c.get("destino_tipo", "vereda"))
	var dest_texto := "%s (%.0f, %.0f)" % [dest_tipo.capitalize(), dest.x, dest.z]

	return {
		"id": id,
		"semilla": semilla,
		"arquetipo": arq,
		"altura_m": float(c.get("altura_m", 1.72)),
		"nombre": str(c.get("nombre", "")) if tiene_nombre_real else "",
		"edad": int(c.get("edad", 0)) if tiene_edad_real else -1,
		"datos_demo": {
			"activo": not (tiene_nombre_real and tiene_edad_real),
			"nombre_demo": nombre_demo,
			"edad_demo": edad_demo,
		},
		"vivienda_id": viv_id,
		"vivienda_texto": ("Vivienda #%d" % viv_id) if viv_id > 0 else "Sin asignar (demo)",
		"estado": str(c.get("estado", "CAMINANDO")),
		"motivo_estado": str(c.get("motivo_estado", "")),
		"posicion": c.get("posicion", Vector3.ZERO),
		"destino": dest,
		"destino_tipo": dest_tipo,
		"destino_texto": dest_texto,
	}
