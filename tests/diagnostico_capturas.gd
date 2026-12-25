extends "res://tests/toma_urbana.gd"
## Capturas reales de la vista de diagnóstico con el panel técnico (Fase 4B.1).
## Verifica límites del visor, solapes con el resto de controles y datos reales.
const SALIDA := "res://.local/fase4b1/"
var fallos := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA))
	probar.call_deferred()

func exigir(ok: bool,id: String) -> void:
	if not ok:
		fallos += 1
		push_error("DIAG "+id)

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

## Controles visibles de la interfaz que tocan el panel de diagnóstico.
func solapes(p: Control) -> Array:
	var r := p.get_global_rect()
	var choques := []
	for n: Node in j.interfaz.get_children():
		if n==p or not (n is Control) or not n.is_visible_in_tree():
			continue
		var cr: Rect2 = (n as Control).get_global_rect()
		if cr.has_area() and r.intersects(cr):
			choques.append(str(n))
	return choques

func datos_reales(p: Control,etiqueta: String) -> void:
	var f: String = p.secciones["Flota"].text
	var r: String = p.secciones["Red vial"].text
	var d: String = p.secciones["Demanda urbana"].text
	var t: String = p.secciones["Tick de simulación"].text
	exigir(not f.contains("Sin datos") and f.contains("circulando"),etiqueta+" flota sin datos")
	exigir(not r.contains("Sin datos") and r.contains("carriles"),etiqueta+" red sin datos")
	exigir(d.contains("Estimación"),etiqueta+" demanda sin marca de estimación")
	exigir(not t.contains("Sin datos") or t.contains("µs/paso"),etiqueta+" tick")

func escena(tam: Vector2i,escala: int) -> void:
	root.size = tam
	j.preferencias.escala = escala
	j.preferencias.aplicar(j)
	j.capa(4)
	# En pruebas el reloj sólo avanza al llamar a simular (controlado=true).
	for i in 240:
		j.simular(1./60.)
		await process_frame
	var p = j.diagnostico
	var limites := Rect2(Vector2.ZERO,root.get_visible_rect().size)
	exigir(p.is_visible_in_tree() and limites.encloses(p.get_global_rect()),
		"fuera del visor %s escala %d %s"%[tam,escala,str(p.get_global_rect())])
	var choques := solapes(p)
	exigir(choques.is_empty(),"solapes %s escala %d: %s"%[tam,escala,str(choques)])
	# Plegado: sigue dentro del visor y sin solapes.
	p._alternar()
	for i in 6:
		j.simular(1./60.)
		await process_frame
	exigir(limites.encloses(p.get_global_rect()),"plegado fuera %s"%tam)
	exigir(solapes(p).is_empty(),"plegado solapa %s: %s"%[tam,str(solapes(p))])
	datos_reales(p,"abierto")
	await foto("diagnostico_%dx%d_e%d"%[tam.x,tam.y,escala])
	p._alternar()
	# Una sección plegada conserva datos y no descuadra la posición.
	var b := boton_seccion(p,"Demanda urbana")
	if b:
		b.pressed.emit()
		for i in 6:
			j.simular(1./60.)
			await process_frame
		exigir(limites.encloses(p.get_global_rect()),"sección fuera %s"%tam)
		exigir(solapes(p).is_empty(),"sección solapa %s"%tam)
		await foto("diagnostico_%dx%d_e%d_pliegue"%[tam.x,tam.y,escala])
		b.pressed.emit()

func probar() -> void:
	await cargar()
	await escena(Vector2i(1920,1080),1)
	await escena(Vector2i(1600,900),0)
	await escena(Vector2i(2560,1440),3)
	await escena(Vector2i(1280,720),1)
	print("DIAGNOSTICO_CAPTURAS_%s"%("OK" if fallos==0 else "FALLOS %d"%fallos))
	quit(1 if fallos>0 else 0)
