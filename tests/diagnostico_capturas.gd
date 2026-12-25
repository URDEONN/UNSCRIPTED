extends "res://tests/toma_urbana.gd"
## Capturas reales de la vista de diagnóstico con el panel técnico (Fase 4B.1).
const SALIDA := "res://.local/fase4b1/"

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA))
	probar.call_deferred()

func foto(id: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.save_png(SALIDA+id+".png")!=OK:
		push_error("captura "+id)
	else:
		print("CAPTURA "+id)

func boton_seccion(p: Control,texto: String) -> Button:
	for h: Node in p.cuerpo.get_children():
		if h is Button and h.text.begins_with(texto):
			return h
	return null

func probar() -> void:
	await cargar()
	j.capa(4)
	# Muestras del adaptador: ~0,75 s reales para dos actualizaciones.
	for i in 50:
		await process_frame
	var p = j.diagnostico
	var limites := Rect2(Vector2.ZERO,root.get_visible_rect().size)
	print("PANEL ",p.get_global_rect()," visible=",p.is_visible_in_tree(),
		" dentro=",limites.encloses(p.get_global_rect()))
	if not limites.encloses(p.get_global_rect()):
		push_error("panel fuera del visor")
	await foto("diagnostico_abierto")
	var b := boton_seccion(p,"Demanda urbana")
	if b:
		b.pressed.emit()
		await foto("diagnostico_pliegue")
		b.pressed.emit()
	p._alternar()
	await foto("diagnostico_cerrado")
	p._alternar()
	print("DIAGNOSTICO_CAPTURAS_OK")
	quit(0)
