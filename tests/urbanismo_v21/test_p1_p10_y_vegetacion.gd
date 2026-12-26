extends SceneTree
## Pruebas automatizadas P1-03 (P10 sin lámina interior en plano y pendientes, 4 orientaciones)
## y P1-06 (eliminación permanente de vegetación natural al pintar, persistencia, borrado y Ctrl+Z).

const Mundo = preload("res://core/persistence/mundo.gd")

func _esperar(n := 4) -> void:
	for i in n:
		await process_frame

func _fallo(msg: String) -> void:
	printerr("FALLO P1_P10_VEG: ", msg)
	quit(1)

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(8)

	var ed = juego.editor
	var c = ed.ciudad
	var pm: Vector3 = juego.mapa.eje(juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0)))
	var yb: float = pm.z + 40.0
	var v1: Dictionary = c.trazar(Vector2(-80.0, yb), Vector2(80.0, yb), "Calle", Vector2.INF, false, "doble")
	c.confirmar(v1)
	var vid := int(v1.id)

	# --- P1-03: P10 en 4 orientaciones verificando que CaminoObra NO invade el interior ---
	var casos := [
		{"p": Vector2(-42.0, yb - 16.5), "g": 0.0, "nom": "plano_0"},
		{"p": Vector2(36.0, yb - 16.5), "g": 0.0, "nom": "pendiente_0"},
		{"p": Vector2(-12.0, yb + 18.0), "g": PI, "nom": "girado_180"},
		{"p": Vector2(12.0, yb + 18.0), "g": PI * 0.5, "nom": "lateral_90"},
	]
	for ca: Dictionary in casos:
		var o: Dictionary = c.proponer("P10", ca.p, ca.g, false)
		o.error = ""
		o.etapa = 5
		o.cota = c.altura(ca.p)
		o.via = vid
		o.frente = c.vias[vid].curva.get_closest_point(o.acceso)
		o.salida = o.frente
		o.entrada = o.acceso
		c.confirmar(o)
		c.avanzar(21.0)
		ed.reconstruir()
		ed.obras.refrescar()
		ed._refrescar_caminos_obras()
		if not ed.modelos.has(o.id):
			_fallo("P10 %s no se instanció" % ca.nom)
			return
		var cam: MeshInstance3D = ed.modelos[o.id].get_node_or_null("CaminoObra")
		if cam and cam.mesh and cam.mesh.get_surface_count() > 0:
			var arr := cam.mesh.surface_get_arrays(0)
			var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for pv: Vector3 in pts:
				var loc: Vector2 = (Vector2(pv.x, pv.z) - (o.p as Vector2)).rotated(-float(o.giro))
				if absf(loc.x) < 8.5 and loc.y < 6.5 and pv.y > float(o.cota) + 0.02:
					_fallo("P10 %s: CaminoObra invade el interior en local=%s y=%.2f cota=%.2f" % [ca.nom, str(loc), pv.y, float(o.cota)])
					return
		# Confirmar 6 plazas lógicas intactas.
		var plazas: Array = c.plazas_edificio(o, c.vias)
		if plazas.size() != 6:
			_fallo("P10 %s perdió plazas lógicas (%d vs 6)" % [ca.nom, plazas.size()])
			return
		c.demoler(int(o.id))
	print("OK P1-03: P10 sin lámina interior en 4 orientaciones/pendientes y 6 plazas intactas")

	# --- P1-06: Eliminación permanente de vegetación natural al pintar ---
	# Buscar un árbol natural fuera de carreteras.
	var arbol_obj := Vector2.INF
	for q_v: Variant in juego.bosque.por_region.values():
		var arr_q: Array = q_v
		for q: Vector2 in arr_q:
			if q.distance_to(Vector2(0.0, yb)) > 35.0 and juego.bosque.talados.has(q) == false:
				arbol_obj = q
				break
		if arbol_obj.is_finite():
			break
	if not arbol_obj.is_finite():
		_fallo("No se encontró árbol natural para la prueba")
		return
	# Colocar un árbol urbano manual justo al lado para confirmar que NO se elimina.
	var mob_arb: Dictionary = c.colocar_mobiliario("arbol_urbano", arbol_obj + Vector2(0.5, 0.5), 0.0, -1, false)
	var id_mob := int(mob_arb.id)
	var arb_antes: int = c.talados.size()
	ed.elegir(10) # SUELO
	ed.forma_suelo = "redondo"
	ed.tipo_suelo = "hormigon"
	ed.radio_suelo = 4.0
	ed._pintar_suelo_trazo(arbol_obj, false)
	if not c.talados.has(arbol_obj):
		_fallo("Pintar sobre árbol natural no lo registró en ciudad.talados")
		return
	if not c.mobiliario.has(id_mob):
		_fallo("Pintar pavimento eliminó erróneamente un árbol urbano manual")
		return
	# Borrar la pintura NO debe restaurar el árbol natural.
	ed.tipo_suelo = "quitar"
	ed._pintar_suelo_trazo(arbol_obj, false)
	if not c.talados.has(arbol_obj):
		_fallo("Borrar pintura restauró erróneamente el árbol natural")
		return
	# Guardar y recargar -> árbol sigue talado.
	var mundo := Mundo.new()
	var sav := mundo.capturar(juego, "1234567890abcdef1234567890abcdef", "Test Veg V2.1", 1)
	var prep := mundo.preparar(sav)
	if prep.is_empty():
		_fallo("Error al serializar tala permanente: %s" % mundo.error)
		return
	if not prep.ciudad.talados.has(arbol_obj):
		_fallo("La tala permanente por pintura no persistió en guardado/carga")
		return
	# Deshacer la acción de borrador y luego la acción original de pintura -> debe restaurar el árbol.
	ed.historia(false) # deshace borrar
	ed.historia(false) # deshace pintar
	if c.talados.has(arbol_obj) and c.talados.size() != arb_antes:
		_fallo("Ctrl+Z de la pintura original no restauró el árbol natural")
		return
	print("OK P1-06: despeje permanente, árbol manual protegido, borrador no restaura, persiste y Ctrl+Z restaura")
	print("TEST_P1_P10_VEG_OK")
	quit(0)
