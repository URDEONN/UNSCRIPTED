extends "res://tests/toma_urbana.gd"
var fallos := 0

func _initialize() -> void:
	probar.call_deferred()

func exigir(valor: bool,caso: String) -> void:
	if not valor:
		push_error(caso)
		fallos += 1

func captura(nombre: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	exigir(root.get_texture().get_image().save_png("res://.local/"+nombre+".png")==OK,nombre)

func probar() -> void:
	await cargar("main/rural",Vector2i(1280,720))
	var b := j.bosque
	var total := b.total
	var cantidad := b.efectivas().size()
	var p := Vector2.INF
	var via := {}
	for sitio in b.posiciones:
		if absf(sitio.x)<120 and absf(sitio.z)<100 and j.mapa.distancia(sitio.x,sitio.z)>16.:
			var q := Vector2(sitio.x,sitio.z)
			var v := c.trazar(q-Vector2(22,0),q+Vector2(22,0))
			if v.error.is_empty() and b.seleccionar(q,14.).size()>4:
				p = q
				via = v
				break
	if not p.is_finite():
		push_error("Sin zona para tala")
		quit(1)
		return
	enfocar(p,43.,-15.)
	e.abrir()
	e.elegir(e.TALA)
	e.confirmar(Vector2(0,3))
	exigir(e.elegidos.is_empty() and e.confirmar_tala.disabled,"selección sobre ruta")
	e.confirmar(p)
	exigir(e.elegidos.size()==1,"selección individual")
	e.cancelar()
	exigir(b.total==total and c.talados.is_empty(),"cancelar")
	e.confirmar(p)
	e.confirmar_tala.pressed.emit()
	exigir(b.total==total-1 and b.efectivas().size()==cantidad-1,"individual")
	e.historia(false)
	exigir(b.total==total,"deshacer")
	e.historia(true)
	exigir(b.total==total-1,"rehacer")
	via = c.trazar(p-Vector2(22,0),p+Vector2(22,0))
	exigir(c.confirmar(via),"obra sobre tala")
	e.obras.refrescar()
	exigir(b.total<total-1,"exclusión por obra")
	c.demoler(via.id)
	e.obras.refrescar()
	exigir(b.total==total-1 and b.seleccionar(p,0.).is_empty(),"coexistencia")
	e._radio_tala(14)
	e.confirmar(p)
	var n := e.elegidos.size()
	exigir(n>3 and e.marcas.visible,"previsualización por área")
	await captura("tala_previa")
	exigir(e.size.x<=1280 and e.position.x>=0,"barra a 720")
	e.confirmar_tala.pressed.emit()
	exigir(b.total==total-1-n,"sólo talar la selección")
	await captura("tala_resultado")
	var almacen := j.menu.almacen
	var datos := almacen.mundo.capturar(j,j.menu.id,"Tala",1)
	var preparado := almacen.mundo.preparar(datos)
	exigir(not preparado.is_empty(),"preparar "+almacen.mundo.error)
	if not preparado.is_empty():
		j.restaurar(preparado)
		exigir(b.total==total-1-n and j.editor.ciudad.talados.size()==n+1,"restaurar")
	datos.talados.append(Vector2.INF)
	exigir(almacen.mundo.preparar(datos).is_empty(),"rechazar tala corrupta")
	if not fallos:
		print("TALA_02B2_OK árboles ",cantidad," talados ",n+1)
	quit(int(fallos>0))
