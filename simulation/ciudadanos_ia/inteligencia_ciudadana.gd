extends RefCounted
## Identidad, memoria y necesidades individuales. Utility AI selecciona; LimboAI despacha.
## Las necesidades representan intensidad entre 0 y 1, incluida la falta de energía.

const TareaLimbo := "res://simulation/ciudadanos_ia/despachar_objetivo.gd"
const NOMBRES := [
	["Martín", "Benjamín", "Nicolás", "Tomás"],
	["Antonia", "Josefa", "Fernanda", "Catalina"],
	["Cristián", "Rodrigo", "Gabriel", "Daniel"],
	["Elena", "Teresa", "Isabel", "Marta"],
	["Matías", "Vicente", "Felipe", "Joaquín"],
]
const APELLIDOS := ["Rojas", "González", "Muñoz", "Soto", "Silva", "Araya", "Vargas", "Pérez"]
const EDADES := [Vector2i(18, 25), Vector2i(21, 34), Vector2i(29, 59), Vector2i(61, 79), Vector2i(19, 29)]
const TASAS := {
	"hambre": 0.0019, "energia": 0.0011, "sueno": 0.0008, "higiene": 0.00065,
	"entretenimiento": 0.0011, "socializacion": 0.0009, "seguridad": 0.00025,
}
const RASGOS := ["paciencia", "prudencia", "sociabilidad", "curiosidad", "tolerancia_riesgo", "puntualidad"]
const MARGEN_CAMBIO := 0.14
const PERMANENCIA_MINIMA := 8.0

var capacidad_memoria := 24
var _tablero: Object
var _instancia: Object


func inicializar(agente: Node) -> bool:
	if agente == null or not ClassDB.class_exists(&"BehaviorTree"):
		return false
	var arbol: Object = ClassDB.instantiate(&"BehaviorTree")
	var selector: Object = ClassDB.instantiate(&"BTSelector")
	var tarea: Script = load(TareaLimbo)
	if tarea == null or not tarea.can_instantiate():
		return false
	for tipo: String in ["vivienda", "paradero", ""]:
		var hoja: Object = tarea.new()
		hoja.set("tipo", tipo)
		selector.call("add_child", hoja)
	arbol.call("set_root_task", selector)
	_tablero = ClassDB.instantiate(&"Blackboard")
	_instancia = arbol.call("instantiate", agente, _tablero, agente, agente)
	return is_instance_valid(_instancia)


func crear_perfil(c: Dictionary) -> void:
	if c.has("perfil_ia"):
		return
	var rng := RandomNumberGenerator.new()
	var id := int(c.get("id", 0))
	rng.seed = int(c.get("semilla", id)) + id * 196613
	var arquetipo := str(c.get("arquetipo", "H01"))
	var grupo := clampi(int(arquetipo.right(2)) - 1, 0, NOMBRES.size() - 1)
	var nombres: Array = NOMBRES[grupo]
	var nombre := "%s %s" % [nombres[rng.randi_range(0, nombres.size() - 1)], APELLIDOS[rng.randi_range(0, APELLIDOS.size() - 1)]]
	var rango: Vector2i = EDADES[grupo]
	var personalidad := {}
	for rasgo: String in RASGOS:
		personalidad[rasgo] = rng.randf_range(0.12, 0.88)
	c.perfil_ia = {
		"id": id,
		"nombre": str(c.get("nombre", nombre)),
		"edad": int(c.get("edad", rng.randi_range(rango.x, rango.y))),
		"ocupacion": str(c.get("ocupacion", "")),
		"residencia": int(c.get("vivienda_id", -1)),
		"velocidad": float(c.get("velocidad_base", 1.35)),
		"personalidad": personalidad,
	}
	c.paciencia = personalidad.paciencia
	var necesidades := {}
	for clave: String in TASAS:
		necesidades[clave] = rng.randf_range(0.14, 0.62)
	c.necesidades = necesidades
	c.cansancio = float(necesidades.energia)
	c.recuerdos = c.get("recuerdos", {})
	c.utilidades = {}
	c.accion_limbo = ""
	c.motivo_decision = ""
	c.objetivo_ia = {}
	c.sostener_objetivo_hasta = 0.0
	var vivienda: Variant = c.get("vivienda_pos")
	if vivienda is Vector3:
		recordar(c, "vivienda_propia", "vivienda", vivienda)
	var trabajo: Variant = c.get("trabajo_pos")
	if trabajo is Vector3:
		recordar(c, "trabajo_propio", "trabajo", trabajo)


func actualizar_necesidades(c: Dictionary, dt: float, asiento_confirmado: bool = false) -> void:
	if dt <= 0.0:
		return
	crear_perfil(c)
	var velocidades: Vector3 = c.get("velocidad", Vector3.ZERO)
	var esfuerzo := clampf(velocidades.length() / 2.5, 0.0, 2.0)
	var necesidades: Dictionary = c.necesidades
	var descansando := asiento_confirmado and str(c.get("estado", "")) == "SENTADO"
	for clave: String in TASAS:
		var tasa := float(TASAS[clave])
		if clave == "energia":
			tasa = -0.017 if descansando else tasa + esfuerzo * 0.002
		necesidades[clave] = clampf(float(necesidades.get(clave, 0.0)) + tasa * dt, 0.0, 1.0)
	c.cansancio = float(necesidades.energia)


func recordar(c: Dictionary, clave: String, tipo: String, pos: Vector3, vence: float = INF) -> void:
	if clave.is_empty() or not pos.is_finite():
		return
	var memoria: Dictionary = c.get("recuerdos", {})
	var anterior: Dictionary = memoria.get(clave, {})
	memoria.erase(clave)
	var maximo := maxi(1, capacidad_memoria)
	while memoria.size() >= maximo:
		var antigua: Variant = _entrada_evitable(memoria)
		if antigua == null:
			return
		memoria.erase(antigua)
	memoria[clave] = {"tipo": tipo, "pos": pos, "vence": vence, "veces": int(anterior.get("veces", 0)) + 1}
	c.recuerdos = memoria


func evocar(c: Dictionary, tiempo: float) -> Dictionary:
	var memoria: Dictionary = c.get("recuerdos", {})
	for clave: Variant in memoria.keys():
		var recuerdo: Dictionary = memoria[clave]
		if float(recuerdo.get("vence", INF)) <= tiempo:
			memoria.erase(clave)
	return memoria


func elegir(c: Dictionary, candidatos: Array, tiempo: float, hora: float) -> Dictionary:
	crear_perfil(c)
	var memoria := evocar(c, tiempo)
	var elecciones := {}
	var utilidades := {}
	var mejor_clave := ""
	var mejor_puntuacion := -INF
	var actual: Dictionary = c.objetivo_ia
	var clave_actual := _identificar(actual) if not actual.is_empty() else ""

	for dato: Variant in candidatos:
		if not dato is Dictionary:
			continue
		var candidato: Dictionary = dato
		var pos: Variant = candidato.get("pos")
		if not (pos is Vector3 and pos.is_finite()):
			continue
		var clave := _identificar(candidato)
		if elecciones.has(clave):
			continue
		if not bool(candidato.get("disponible", true)) or not bool(candidato.get("accesible", true)):
			utilidades[clave] = {"motivo": "acceso no disponible"}
			continue
		var resultado := _puntuar(c, candidato, memoria, hora)
		var puntuacion := float(resultado.puntaje)
		utilidades[clave] = resultado
		if bool(resultado.inaccesible):
			continue
		elecciones[clave] = candidato
		if puntuacion > mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor_clave = clave

	c.utilidades = utilidades
	if elecciones.is_empty():
		c.objetivo_ia = {}
		c.accion_limbo = ""
		c.motivo_decision = "Sin destinos disponibles"
		return {}

	if elecciones.has(clave_actual) and clave_actual != mejor_clave:
		var evaluacion_actual: Dictionary = utilidades[clave_actual]
		var estable := tiempo < float(c.sostener_objetivo_hasta)
		var diferencia := mejor_puntuacion - float(evaluacion_actual.puntaje)
		if not bool(evaluacion_actual.bloqueado) and (estable or diferencia < MARGEN_CAMBIO):
			mejor_clave = clave_actual

	var elegido: Dictionary = elecciones[mejor_clave]
	if not _despachar(c, elegido):
		c.objetivo_ia = {}
		return {}
	if mejor_clave != clave_actual:
		c.sostener_objetivo_hasta = tiempo + PERMANENCIA_MINIMA
	c.objetivo_ia = elegido.duplicate()
	c.motivo_decision = str((utilidades[mejor_clave] as Dictionary).motivo)
	return elegido


func finalizar_objetivo(c: Dictionary, tiempo: float) -> void:
	var candidato: Dictionary = c.get("objetivo_ia", {})
	if not candidato.is_empty():
		var pos: Vector3 = candidato.pos
		recordar(c, "visita:" + _identificar(candidato), "visita", pos, tiempo + 120.0)
	c.objetivo_ia = {}
	c.accion_limbo = ""
	c.sostener_objetivo_hasta = 0.0


func serializar(c: Dictionary, tiempo: float) -> Dictionary:
	var recuerdos := {}
	for clave: Variant in evocar(c, tiempo):
		var r: Dictionary = c.recuerdos[clave]
		var p: Vector3 = r.pos
		var vence := float(r.vence)
		recuerdos[str(clave)] = {
			"tipo": r.tipo, "pos": [p.x, p.y, p.z], "veces": r.veces,
			"restante": -1.0 if is_inf(vence) else maxf(0.0, vence - tiempo),
		}
	return {
		"version": 1, "id": int(c.get("id", 0)),
		"perfil_ia": (c.get("perfil_ia", {}) as Dictionary).duplicate(true),
		"necesidades": (c.get("necesidades", {}) as Dictionary).duplicate(true),
		"recuerdos": recuerdos,
	}


func restaurar(c: Dictionary, datos: Dictionary, tiempo: float) -> bool:
	if int(datos.get("version", 0)) != 1 or int(datos.get("id", -1)) != int(c.get("id", 0)):
		return false
	crear_perfil(c)
	var perfil: Variant = datos.get("perfil_ia")
	if perfil is Dictionary and not perfil.is_empty():
		c.perfil_ia.merge(perfil.duplicate(true), true)
		var personalidad: Dictionary = c.perfil_ia.get("personalidad", {})
		c.paciencia = float(personalidad.get("paciencia", 0.5))
	var necesidades: Variant = datos.get("necesidades")
	if necesidades is Dictionary:
		for clave: String in TASAS:
			if necesidades.has(clave):
				c.necesidades[clave] = clampf(float(necesidades[clave]), 0.0, 1.0)
	c.cansancio = float(c.necesidades.energia)
	c.objetivo_ia = {}
	c.utilidades = {}
	c.accion_limbo = ""
	c.sostener_objetivo_hasta = 0.0
	c.recuerdos = {}
	var recuerdos: Variant = datos.get("recuerdos")
	if recuerdos is Dictionary:
		for clave: Variant in recuerdos:
			var r: Variant = recuerdos[clave]
			if not (r is Dictionary and r.get("pos") is Array and r.pos.size() == 3):
				continue
			var p := Vector3(float(r.pos[0]), float(r.pos[1]), float(r.pos[2]))
			var restante := float(r.get("restante", 0.0))
			if is_zero_approx(restante):
				continue
			recordar(c, str(clave), str(r.get("tipo", "")), p, INF if restante < 0.0 else tiempo + restante)
			if c.recuerdos.has(clave):
				c.recuerdos[clave].veces = maxi(1, int(r.get("veces", 1)))
	return true


func _despachar(c: Dictionary, candidato: Dictionary) -> bool:
	if not is_instance_valid(_instancia):
		c.accion_limbo = ""
		c.motivo_decision = "LimboAI no disponible"
		return false
	_tablero.call("set_var", &"candidato", candidato)
	_tablero.call("set_var", &"accion_limbo", "")
	var estado: int = _instancia.call("update", 0.0)
	var accion: String = _tablero.call("get_var", &"accion_limbo", "")
	_tablero.call("erase_var", &"candidato")
	if estado != ClassDB.class_get_integer_constant(&"BTTask", &"SUCCESS") or accion.is_empty():
		c.accion_limbo = ""
		c.motivo_decision = "LimboAI rechazó el destino"
		return false
	c.accion_limbo = accion
	return true


func _puntuar(c: Dictionary, candidato: Dictionary, memoria: Dictionary, hora: float) -> Dictionary:
	var personalidad: Dictionary = c.perfil_ia.personalidad
	var necesidades: Dictionary = c.necesidades
	var pos: Vector3 = candidato.pos
	var posicion: Vector3 = c.get("posicion", Vector3.ZERO)
	var distancia := posicion.distance_to(pos)
	var velocidad := clampf(float(c.get("velocidad_base", 1.35)), 0.3, 4.0)
	var eta := maxf(0.0, float(candidato.get("tiempo_estimado", distancia / velocidad)))
	var prudencia := float(personalidad.get("prudencia", 0.5))
	var tolerancia := float(personalidad.get("tolerancia_riesgo", 0.5))
	var puntualidad := float(personalidad.get("puntualidad", 0.5))
	var riesgo := clampf(float(candidato.get("riesgo", 0.0)), 0.0, 1.0)
	var puntuacion := 0.45 - clampf(eta / 130.0, 0.0, 0.55) * (0.7 + puntualidad)
	puntuacion -= riesgo * (0.55 + prudencia * 0.65 - tolerancia * 0.35 + float(necesidades.seguridad) * 0.2)
	var razon := "Recorrido disponible"
	match str(candidato.get("tipo", "")):
		"vivienda":
			var residencia_propia := int(candidato.get("edificio_id", -1)) == int(c.perfil_ia.residencia)
			if residencia_propia and int(c.perfil_ia.residencia) > 0:
				puntuacion += float(necesidades.sueno) * 0.28 + float(necesidades.seguridad) * 0.21
				puntuacion += 0.21 if hora >= 19.0 or hora < 6.0 else 0.0
				razon = "Acceso conocido de la vivienda propia"
			else:
				puntuacion -= 0.38
		"paradero":
			var asiento := int(candidato.get("slot", -1)) == 1
			if asiento:
				puntuacion += float(necesidades.energia) * 0.65
				razon = "Asiento disponible para descansar"
			else:
				puntuacion += float(personalidad.sociabilidad) * float(necesidades.socializacion) * 0.28
				razon = "Punto de espera disponible"
		_:
			puntuacion += float(personalidad.curiosidad) * float(necesidades.entretenimiento) * 0.3

	var bloqueado := false
	var inaccesible := false
	var clave_visita := "visita:" + _identificar(candidato)
	if memoria.has(clave_visita):
		puntuacion -= 0.12
	for recuerdo: Dictionary in memoria.values():
		var tipo := str(recuerdo.tipo)
		if tipo in ["bloqueo", "peligro", "acceso_bloqueado", "ruta_fallida"] and (recuerdo.pos as Vector3).distance_to(pos) < 3.0:
			puntuacion -= 0.9 + minf(float(recuerdo.veces) * 0.12, 0.6)
			razon = "Bloqueo o peligro observado recientemente"
			bloqueado = true
			inaccesible = inaccesible or tipo in ["acceso_bloqueado", "ruta_fallida"]

	return {
		"puntaje": snappedf(puntuacion, 0.001), "motivo": razon,
		"bloqueado": bloqueado, "inaccesible": inaccesible,
	}


static func _identificar(d: Dictionary) -> String:
	var pos: Vector3 = d.get("pos", Vector3.ZERO)
	var categoria := str(d.get("tipo", "destino"))
	if not str(d.get("paradero_id", "")).is_empty() and int(d.get("slot", -1)) >= 0:
		return "%s %s, asiento %d" % [categoria, str(d.paradero_id), int(d.slot)]
	if d.has("id"):
		return "%s %s" % [categoria, str(d.id)]
	return "%s %.1f, %.1f, %.1f" % [categoria, pos.x, pos.y, pos.z]


static func _entrada_evitable(memoria: Dictionary) -> Variant:
	for clave: Variant in memoria:
		var entrada: Dictionary = memoria[clave]
		if not is_inf(float(entrada.get("vence", INF))):
			return clave
	return null
