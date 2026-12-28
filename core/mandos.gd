extends RefCounted

const TECLAS := {
	"norte":KEY_W,"sur":KEY_S,"oeste":KEY_A,"este":KEY_D,"rapido":KEY_SHIFT,
	"izquierda":KEY_Q,"derecha":KEY_E,"restaurar":KEY_R,"pausa":KEY_SPACE,
	"conducir":KEY_F,"camara_conduccion":KEY_C,"seguir":KEY_TAB,"datos":KEY_F1,"ocultar":KEY_F2,"regenerar":KEY_F3,
	"pixel":KEY_F4,"foto":KEY_F5,"hora":KEY_F6,"rutas":KEY_F7,
	"laboratorio":KEY_F8,"cuadrado":KEY_F9,"salir":KEY_ESCAPE,"invertir_via":KEY_I
}


static func instalar() -> void:
	for accion: String in TECLAS:
		if not InputMap.has_action(accion):
			var tecla := InputEventKey.new()
			tecla.keycode = TECLAS[accion]
			InputMap.add_action(accion)
			InputMap.action_add_event(accion,tecla)
	for i in 3:
		var accion: String = ["arrastre","acercar","alejar"][i]
		if not InputMap.has_action(accion):
			var boton := InputEventMouseButton.new()
			boton.button_index = [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN][i]
			InputMap.add_action(accion)
			InputMap.action_add_event(accion,boton)
