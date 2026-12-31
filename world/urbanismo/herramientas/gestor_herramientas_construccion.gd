extends Node
## Controlador local del mundo. El anfitrión suministra sólo eventos de _unhandled_input.

signal herramienta_cambiada(id: StringName)
signal estado_cambiado(id: StringName)
signal construccion_confirmada(id: StringName, datos: Dictionary)
signal seleccion_cambiada(id: StringName, datos: Dictionary)
signal mensaje_estado(id: StringName, texto: String, nivel: String)

const VIAL := &"vial_02e"
const CIERRES := &"cierres_02e"
const ARQUITECTURA := &"arquitectura_editor_02e"
const _METODOS := [
	&"activar", &"desactivar", &"esta_activo", &"procesar_evento",
	&"cancelar_operacion", &"exportar_estado", &"importar_estado", &"deshacer", &"rehacer"
]

var _herramientas: Dictionary = {}
var _conexiones: Dictionary = {}
var _pendientes: Dictionary = {}
var _suspensiones: Dictionary = {}
var _contexto: Callable
var _elegida: StringName
var _activa: StringName
var _transicion := false
var _cancelando := false
var _pulso_izquierdo: StringName
var _doble_izquierdo := false


func configurar(contexto: Callable) -> void:
	_contexto = contexto


func registrar(id: StringName, herramienta: Object) -> bool:
	if id.is_empty() or _herramientas.has(id) or not is_instance_valid(herramienta):
		return false
	for metodo: StringName in _METODOS:
		if not herramienta.has_method(metodo):
			return false
	var conexiones := {
		&"estado_cambiado": _estado.bind(id),
		&"construccion_confirmada": _confirmacion.bind(id),
		&"seleccion_cambiada": _seleccion.bind(id),
		&"cancelacion_solicitada": _cancelacion.bind(id),
		&"mensaje_estado": _mensaje.bind(id)
	}
	for evento: StringName in conexiones:
		if not herramienta.has_signal(evento):
			return false
	_herramientas[id] = herramienta
	_conexiones[id] = conexiones
	for evento: StringName in conexiones:
		herramienta.connect(evento, conexiones[evento])
	if _pendientes.has(String(id)):
		herramienta.importar_estado(_pendientes[String(id)])
		_pendientes.erase(String(id))
	return true


func desregistrar(id: StringName) -> void:
	if not _herramientas.has(id):
		return
	if _elegida == id:
		desactivar()
	var herramienta: Object = _herramientas[id]
	if is_instance_valid(herramienta):
		for evento: StringName in _conexiones[id]:
			herramienta.disconnect(evento, _conexiones[id][evento])
	_herramientas.erase(id)
	_conexiones.erase(id)


func activar(id: StringName) -> bool:
	if _transicion or not is_instance_valid(_herramientas.get(id)):
		return false
	_elegida = id
	_sincronizar()
	return true


func desactivar() -> void:
	if _transicion:
		return
	_elegida = &""
	_sincronizar()


func suspender(motivo: StringName, suspendida: bool) -> void:
	if _transicion:
		return
	if suspendida:
		_suspensiones[motivo] = true
	else:
		_suspensiones.erase(motivo)
	_sincronizar()


func herramienta_activa() -> StringName:
	return _activa if _modulo_activo() != null else &""


func _modulo_activo() -> Object:
	var herramienta: Object = _herramientas.get(_activa)
	return herramienta if is_instance_valid(herramienta) and herramienta.esta_activo() else null


func _sincronizar() -> void:
	var siguiente := _elegida if _suspensiones.is_empty() else &""
	if siguiente == _activa:
		return
	_transicion = true
	var anterior: Object = _herramientas.get(_activa)
	_activa = &""
	_pulso_izquierdo = &""
	_doble_izquierdo = false
	if is_instance_valid(anterior):
		anterior.desactivar()
	var herramienta: Object = _herramientas.get(siguiente)
	if is_instance_valid(herramienta):
		var contexto: Dictionary = _contexto.call() if _contexto.is_valid() else {}
		contexto = contexto.duplicate()
		contexto.gestor_herramientas = self
		contexto.entrada_gestionada = true
		_activa = siguiente
		herramienta.activar(contexto)
	_transicion = false
	herramienta_cambiada.emit(herramienta_activa())


func procesar_evento(evento: InputEvent) -> bool:
	var herramienta := _modulo_activo()
	if herramienta == null:
		return false
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		if evento.pressed:
			_pulso_izquierdo = &""
			_doble_izquierdo = evento.double_click
			if _doble_izquierdo:
				if herramienta.has_method(&"acepta_doble_clic") and herramienta.acepta_doble_clic():
					herramienta.procesar_evento(evento)
				return true
			var id := _activa
			var consumido: bool = herramienta.procesar_evento(evento)
			if consumido and _activa == id:
				_pulso_izquierdo = id
			return consumido
		var mismo_modulo := _pulso_izquierdo == _activa
		var duplicado := _doble_izquierdo
		_pulso_izquierdo = &""
		_doble_izquierdo = false
		return duplicado or (mismo_modulo and herramienta.procesar_evento(evento))
	if evento is InputEventKey and evento.pressed:
		var tecla := evento as InputEventKey
		if not tecla.echo and tecla.ctrl_pressed and tecla.keycode in [KEY_Z, KEY_Y]:
			if tecla.keycode == KEY_Y or tecla.shift_pressed:
				rehacer()
			else:
				deshacer()
			return true
	return herramienta.procesar_evento(evento)


func cancelar_operacion() -> void:
	var herramienta := _modulo_activo()
	if herramienta != null and not _cancelando:
		_cancelando = true
		herramienta.cancelar_operacion()
		_cancelando = false


func deshacer() -> void:
	var herramienta := _modulo_activo()
	if herramienta != null:
		herramienta.deshacer()


func rehacer() -> void:
	var herramienta := _modulo_activo()
	if herramienta != null:
		herramienta.rehacer()


func exportar_estado() -> Dictionary:
	var estados := _pendientes.duplicate(true)
	for id: StringName in _herramientas:
		var herramienta: Object = _herramientas[id]
		if is_instance_valid(herramienta):
			var datos: Dictionary = herramienta.exportar_estado()
			if _estado_valido(datos):
				estados[String(id)] = datos.duplicate(true)
			else:
				mensaje_estado.emit(id, "Los datos de la herramienta no tienen una versión JSON válida.", "error")
	return {version = 1, herramientas = estados}


func importar_estado(estado: Dictionary) -> void:
	if not _estado_valido(estado) or estado.version != 1 or not estado.get("herramientas") is Dictionary:
		return
	_pendientes.clear()
	for id: String in estado.herramientas:
		var datos: Variant = estado.herramientas[id]
		if not datos is Dictionary or not _estado_valido(datos):
			continue
		var herramienta: Object = _herramientas.get(StringName(id))
		if is_instance_valid(herramienta):
			herramienta.importar_estado(datos.duplicate(true))
		else:
			_pendientes[id] = datos.duplicate(true)


func _estado_valido(datos: Dictionary) -> bool:
	var version: Variant = datos.get("version")
	return (version is int or version is float) and version >= 1 and floorf(float(version)) == float(version) and _es_json(datos)


func _es_json(valor: Variant, profundidad := 0) -> bool:
	if profundidad > 64:
		return false
	if valor is Dictionary:
		for clave: Variant in valor:
			if not (clave is String or clave is StringName) or not _es_json(valor[clave], profundidad + 1):
				return false
		return true
	if valor is Array:
		for elemento: Variant in valor:
			if not _es_json(elemento, profundidad + 1):
				return false
		return true
	return valor == null or valor is bool or valor is int or (valor is float and is_finite(valor)) or valor is String


func _estado(id: StringName) -> void:
	estado_cambiado.emit(id)


func _confirmacion(datos: Dictionary, id: StringName) -> void:
	if _activa == id:
		construccion_confirmada.emit(id, datos)


func _seleccion(datos: Dictionary, id: StringName) -> void:
	if _activa == id:
		seleccion_cambiada.emit(id, datos)


func _cancelacion(id: StringName) -> void:
	if _activa == id:
		cancelar_operacion()


func _mensaje(texto: String, nivel: String, id: StringName) -> void:
	if _activa == id:
		mensaje_estado.emit(id, texto, nivel)
