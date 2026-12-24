extends "res://tests/toma_urbana.gd"
## Geometría sobre la malla real y controles de construcción en tres resoluciones.
const CARPETA := "res://.local/sprint_02b1/arte/"
var fallos := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	probar.call_deferred()

func exigir(ok: bool,etiqueta: String) -> void:
	if not ok:
		push_error(etiqueta)
		fallos += 1

func foto(nombre: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	exigir(not imagen.is_empty() and imagen.save_png(CARPETA+nombre+".png")==OK,nombre)
	for panel: Control in [j.leyenda,e]:
		if panel.is_visible_in_tree():
			exigir(Rect2(Vector2.ZERO,root.size).encloses(panel.get_global_rect()),nombre+str(panel.get_global_rect()))

func pulsar(texto: String) -> void:
	for b: Button in e.panel.get_children():
		if b.text==texto or (b is Editor.Ficha and b.accessibility_name==texto and b.titulo.text==texto.to_upper()):
			exigir(not b.disabled,"acción activa "+texto)
			b.pressed.emit()
			return
	exigir(false,"falta el control "+texto)

func vertice(x: int,z: int) -> int:
	return (z+256)*513+x+256

func probar() -> void:
	await cargar("main/Barrio02B1",Vector2i(1280,720))
	j.menu.almacen.raiz = CARPETA+"saves/"
	j.menu.aviso.hide()
	var t := j.terreno
	exigir(is_equal_approx(t.rutas[vertice(-30,-82)].y,2.),"berma de 2 m")
	exigir(is_equal_approx(t.rutas[vertice(-63,-55)].z,.75),"vereda de calle estrecha")
	exigir(t.rutas[vertice(-38,51)].z>1.45,"vereda opuesta continua")
	exigir(t.rutas[vertice(-38,59)].z==0.,"recorte en boca de tierra")
	exigir(not t.pintura.has(vertice(-83,-82)),"sin pintura en tierra")
	exigir(not t.pintura.has(vertice(-30,-55)),"sin flechas en cruce")
	var paralelas := {}
	for x: float in [-89.8,-83.,-76.2]:
		var id := c.seleccionar(Vector2(x,-82))
		exigir(id>0 and c.vias[id].tipo=="Tierra","identidad de camino")
		paralelas[id] = true
	exigir(paralelas.size()==3,"tres ejes independientes")
	for vista: Array in [
		["barrio",-75,-80,96],["tierra",-38,56,29],["tres",-83,-108,33],
		["estrecha",-59,-55,24],["dos_carriles",-57,-110,31],["bermas",-30,-81,35],
		["ruta",-6,-55,31],["oblicua",-120,-82,32],["enlace",42,76,30],["y",111,55,44]]:
		enfocar(Vector2(vista[1],vista[2]),vista[3],25,55)
		await foto(vista[0])
	e.abrir()
	e.elegir(1)
	pulsar("Doble sentido")
	pulsar("2 carriles")
	exigir(e.estrecha and e.unica,"selección de calle única")
	pulsar("Ruta")
	exigir(not e.estrecha and e.unica,"normalizar perfil de carretera")
	pulsar("Tierra")
	pulsar("Calle")
	pulsar("Curva")
	e.confirmar(Vector2(-82,-190))
	e.confirmar(Vector2(-14,-222))
	var origen := e.inicio
	var destino := Vector2(75,-190)
	e.prever(destino)
	var evento := InputEventKey.new()
	evento.keycode = KEY_I
	evento.pressed = true
	e.entrada(evento)
	exigir(e.inversa and e.inicio==origen and e.control.is_finite(),"invertir conservando trazado")
	e.prever(destino)
	exigir(e.propuesta.inversa and e.propuesta.perfil=="par" and e.marcas.visible,"previsualización de carriles")
	enfocar(Vector2(-22,-198),65,0,58)
	for tam: Vector2i in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size = tam
		await foto("selector_%d"%tam.x)
		exigir(e.estado.text.contains("9.8 m"),"dimensiones")
	root.size = Vector2i(1280,720)
	e.confirmar(destino)
	var id := e.seleccion
	exigir(id>0 and c.vias[id].inversa,"confirmación de curva dirigida "+e.propuesta.get("error",""))
	if id<=0:
		quit(1)
		return
	e.elegir(0)
	await foto("acciones")
	pulsar("Invertir sentido")
	var antes := c.revision
	e.confirmar(destino)
	exigir(c.revision==antes and e.conversion,"sin conversión accidental")
	await foto("invertir")
	pulsar("Aplicar")
	exigir(c.revision==antes+1 and not c.vias[id].inversa,"invertir en una operación")
	e.historia(false)
	exigir(c.vias[id].inversa,"deshacer sentido")
	e.historia(true)
	exigir(not c.vias[id].inversa,"rehacer sentido")
	pulsar("Convertir")
	pulsar("2 carriles")
	await foto("reducir")
	pulsar("Aplicar")
	exigir(c.vias[id].carriles==1 and is_equal_approx(c.vias[id].ancho,4.9),"convertir a estrecha")
	e.abrir()
	enfocar(Vector2(-14,-206),29,5,52)
	await foto("curva")
	j.capa(4)
	enfocar(Vector2(-76,-81),80,7,60)
	await foto("f7")
	exigir(j.guias.revision==c.red.revision and j.guias.firma==j.guias.estado(j.trafico),"actualización del diagnóstico")
	if not fallos:
		print("ARTE_02B1_OK ",CARPETA)
	quit(int(fallos>0))
