extends SceneTree

const Inteligencia := preload("res://simulation/ciudadanos_ia/inteligencia_ciudadana.gd")

var _fallos := 0
var _casos := 0


func _initialize() -> void:
	call_deferred("_probar")


func _probar() -> void:
	var agente := Node.new()
	root.add_child(agente)
	var ia := Inteligencia.new()
	_comprobar("LIMBO", ia.inicializar(agente), "instancia nativa y arbol activo")
	var prudente := _ciudadano(1)
	var audaz := _ciudadano(2)
	var duplicado := _ciudadano(1)
	for c: Dictionary in [prudente, audaz, duplicado]:
		ia.crear_perfil(c)
	_comprobar("P27", prudente.perfil_ia == duplicado.perfil_ia, "identidad determinista")
	_comprobar("P27", prudente.perfil_ia != audaz.perfil_ia, "identidades diferentes")

	_preferencias(prudente, 0.93, 0.06)
	_preferencias(audaz, 0.1, 0.94)
	var corto := {"id": "corto", "tipo": "vereda", "pos": Vector3(8.0, 0.0, 0.0), "riesgo": 0.22}
	var seguro := {"id": "seguro", "tipo": "vereda", "pos": Vector3(26.0, 0.0, 0.0), "riesgo": 0.0}
	var candidatos := [corto, seguro]
	var eleg_prudente := ia.elegir(prudente, candidatos, 0.0, 14.0)
	var eleg_audaz := ia.elegir(audaz, candidatos, 0.0, 14.0)
	_comprobar("P27", eleg_prudente.get("id") == "seguro", "perfil prudente prefiere menor exposicion")
	_comprobar("P27", eleg_audaz.get("id") == "corto", "perfil audaz prefiere menor demora")
	_comprobar("LIMBO", audaz.accion_limbo == "Caminar al destino", "despacho vereda mediante BTAction")

	ia.recordar(audaz, "destino:corto", "ruta_fallida", corto.pos, 20.0)
	var cambia := ia.elegir(audaz, candidatos, 3.0, 14.0)
	var vecino := ia.elegir(prudente, [corto], 3.0, 14.0)
	_comprobar("P28", cambia.get("id") == "seguro", "memoria de bloqueo interrumpe objetivo comprometido")
	_comprobar("P29", vecino.get("id") == "corto", "un ciudadano desconoce lo no observado por el")
	_comprobar("P29", not prudente.recuerdos.has("destino:corto"), "memorias independientes")
	_comprobar("P28", ia.elegir(audaz, [corto], 4.0, 14.0).is_empty(), "espera si no queda alternativa viable")
	_comprobar("P14", ia.elegir(audaz, [corto], 21.0, 14.0).get("id") == "corto", "la ruta vuelve a ser elegible al vencer el bloqueo")

	var asiento := {"id": "asiento", "tipo": "paradero", "pos": Vector3(3.0, 0.0, 3.0), "slot": 1}
	_comprobar("LIMBO", ia.elegir(audaz, [asiento], 22.0, 14.0) == asiento, "paradero disponible")
	_comprobar("LIMBO", audaz.accion_limbo == "Ir a un asiento", "otra hoja recibe el nuevo objetivo")
	var cansancio_antes := float(audaz.necesidades.energia)
	audaz.estado = "SENTADO"
	ia.actualizar_necesidades(audaz, 2.0, false)
	_comprobar("P25", float(audaz.necesidades.energia) > cansancio_antes, "sentarse sin reserva no satisface la necesidad")
	var hambre_antes := float(audaz.necesidades.hambre)
	var energia_antes := float(audaz.necesidades.energia)
	ia.actualizar_necesidades(audaz, 2.0, true)
	_comprobar("P25", float(audaz.necesidades.energia) < energia_antes and float(audaz.necesidades.hambre) > hambre_antes, "solo se recupera energia durante el descanso")

	ia.finalizar_objetivo(audaz, 24.0)
	ia.recordar(audaz, "incidente", "peligro", Vector3(20.0, 0.5, 50.0), 40.0)
	ia.recordar(audaz, "casa", "vivienda", Vector3(6.0, 0.0, 5.0))
	var contenido: Variant = JSON.parse_string(JSON.stringify(ia.serializar(audaz, 25.0)))
	var restaurado := _ciudadano(2)
	_comprobar("P25", contenido is Dictionary and ia.restaurar(restaurado, contenido, 300.0), "restaurar JSON sobre el mismo ID")
	_comprobar("P25", ia.evocar(restaurado, 309.0).has("incidente") and not ia.evocar(restaurado, 316.0).has("incidente"), "el evento conserva su vida restante")
	_comprobar("P25", ia.evocar(restaurado, 2000.0).has("casa"), "el conocimiento personal persistente se conserva")
	_comprobar("P25", not ia.restaurar(prudente, contenido, 40.0), "bloquea restauracion sobre un ID distinto")

	ia.capacidad_memoria = 3
	for i in 12:
		ia.recordar(restaurado, str(i), "ruta_fallida", Vector3(float(i), 0.0, 5.0), 2100.0)
	_comprobar("P25", (restaurado.recuerdos as Dictionary).size() == 3 and restaurado.recuerdos.has("casa"), "memoria acotada conservando conocimiento permanente")

	prudente.objetivo_ia = {}
	var base := {"id": "base", "tipo": "vereda", "pos": Vector3(6, 0, 0)}
	var novedad := {"id": "nueva", "tipo": "vereda", "pos": Vector3(1, 0, 0)}
	ia.elegir(prudente, [base], 30.0, 14.0)
	_comprobar("P27", ia.elegir(prudente, [base, novedad], 31.0, 14.0) == base, "compromiso estable frente a una novedad menor")
	print("INTELIGENCIA_03F_RESUMEN casos=%d fallos=%d" % [_casos, _fallos])
	quit(0 if _fallos == 0 else 1)


func _ciudadano(id: int) -> Dictionary:
	return {"id": id, "semilla": id * 13, "posicion": Vector3.ZERO, "velocidad_base": 1.3, "arquetipo": "H02"}


func _preferencias(c: Dictionary, prudencia: float, tolerancia: float) -> void:
	var personalidad: Dictionary = c.perfil_ia.personalidad
	personalidad.prudencia = prudencia
	personalidad.tolerancia_riesgo = tolerancia
	personalidad.puntualidad = 0.55


func _comprobar(id: String, ok: bool, detalle: String) -> void:
	_casos += 1
	print("INTELIGENCIA_03F %s %s %s" % [id, "PASS" if ok else "FAIL", detalle])
	if not ok:
		_fallos += 1
