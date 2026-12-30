extends SceneTree

const C = preload("res://world/urbanismo/arquitectura_editor/controlador_arq.gd")
const PanelArq = preload("res://ui/02e_arquitectura/panel_arquitectura.gd")
var fallos := 0


func _initialize() -> void:
	_ejecutar.call_deferred()


func _check(ok: bool, mensaje: String) -> void:
	if not ok:
		push_error(mensaje)
		fallos += 1


func _ejecutar() -> void:
	var c := C.new()
	root.add_child(c)
	c.activar({})
	c.nueva_parcela_rect(Vector3.ZERO, 20, 22)
	var legado := C.Datos.a_json_dict(c.doc)
	legado.version = 1
	legado.exterior.erase("cercos")
	var migrado := C.Datos.desde_json_dict(legado)
	_check(migrado.version == 2 and migrado.exterior.cercos.is_empty(), "Migración V1")
	_check(not c.agregar_rectangulo_paredes(Vector2.ZERO, Vector2(12, 5)).ok and c.doc.plantas[0].paredes.is_empty(), "Rectángulo exterior parcial")
	c.agregar_rectangulo_paredes(Vector2(-5, -4), Vector2(5, 4))
	c.agregar_planta()
	c.agregar_rectangulo_paredes(Vector2(-5, -4), Vector2(1, 4))
	c.generar_techo_automatico()
	var previo := c.doc.duplicate(true)
	c.categoria = "TECHOS"
	c.subherramienta = "auto"
	c._hover_local = Vector2(2,3)
	c._actualizar_preview()
	var primera := c._nodo_preview.mesh
	c._hover_local = Vector2(-2,-3)
	c._actualizar_preview()
	_check(primera == c._nodo_preview.mesh and c.doc == previo, "Caché sin modificar el documento")
	_check(primera.get_faces() == c._nodo_techos.mesh.get_faces(), "Previsualización multinivel coincide con cubierta")
	var n: int = c.doc.techumbres.size()
	c.agregar_pared(Vector2(-5, 0), Vector2(1, 0))
	_check(n >= 2 and c.doc.techumbres.size() == n, "Se perdió una cubierta inferior")
	var cara := C.Topo.rect_poligono(Vector2(-2, 0), 6, 8)
	_check(c.agregar_techo_manual(cara).ok and not c.agregar_techo_manual(cara).ok, "Duplicación de cubiertas")
	c.agregar_escalera("recta", Vector2(-2, 0), 0, 0)
	c.eliminar_planta(1)
	_check(c.doc.plantas[0].escaleras.is_empty(), "Escalera sin destino")
	c.deshacer()
	_check(c.doc.plantas[0].escaleras.size() == 1, "Deshacer planta")
	c.rehacer()
	for i in 10:
		var a := Vector2(-9, -10 + i * 2)
		var b := a + Vector2(5, 0)
		_check(c.agregar_cerco(a, b, i).ok and not c.agregar_cerco(b, a, i).ok, "Cerco duplicado %d" % i)
	_check(c.agregar_cerco(Vector2(-4, -10), Vector2(-1, -10), 0, "vehicular").ok, "Portón")
	var acceso: String = c.doc.exterior.cercos.back().id
	c.alternar_porton(acceso)
	_check(c.doc.exterior.cercos.back().abierta, "Portón abierto")
	var hojas := C.Cercos.planificar(c.doc.exterior.cercos.back())
	_check(hojas.size()==2 and hojas[0].a.x==hojas[0].b.x and hojas[1].a.x==hojas[1].b.x,"Hojas liberan el vano")
	c.deshacer()
	_check(not c.doc.exterior.cercos.back().get("abierta",false),"Deshacer apertura")
	c.rehacer()
	var copia := C.Datos.desde_json_dict(JSON.parse_string(JSON.stringify(C.Datos.a_json_dict(c.doc))))
	var buf := C.Geo.BufferMalla.new()
	var cajas := []
	C.Cercos.agregar(buf, cajas, copia, func(x: float, _z: float) -> float: return x * 0.2)
	_check(cajas.size() > 20 and cajas[0].y0 < -1.7, "Cotas de cerco")
	_check(C.Geo.verificar_malla_valida(buf.a_malla()).ok, "Geometría de cerco")
	var cerco: String = c.doc.exterior.cercos[0].id
	_check(c.eliminar_elemento("cerco", cerco) and c.doc.exterior.cercos.size() == 10, "Eliminar por tramo")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(14, 16, 18), Vector3(2, 0, 0))
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-55, 35, 0)
	root.add_child(sol)
	var panel := PanelArq.new()
	root.add_child(panel)
	panel.montar(c)
	for categoria: String in ["PUERTAS", "VENTANAS", "ESCALERAS", "CERCOS", "TECHOS", "EXTERIOR"]:
		panel._botones_cat[categoria].pressed.emit()
		for item: Dictionary in panel._tarjetas_ref:
			var malla := panel.catalogo_mini._construir_malla_muestra(categoria, item.sub, item.col)
			_check(malla.get_surface_count() > 0 and C.Geo.verificar_malla_valida(malla).ok, "Miniatura " + item.clave)
	panel._botones_cat["PUERTAS"].pressed.emit()
	for dims: Vector2i in [Vector2i(960,540), Vector2i(1280,720), Vector2i(1366,768), Vector2i(1920,1080)]:
		root.size = dims
		for i in 24 if dims.x == 960 else 8:
			await process_frame
		var barra := panel._panel_sup.get_rect()
		print("UI ", root.size, " barra ", barra, " opciones ", panel._panel_der.get_rect())
		_check(barra.end.x <= dims.x and not barra.intersects(panel._panel_der.get_rect()), "Solape de barra %s" % dims)
		if DisplayServer.get_name() != "headless" and "--capturar" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://editor_%d.png" % dims.x)
	print("TEST_02E3_EDITOR_FIN fallos=", fallos)
	quit(1 if fallos else 0)
