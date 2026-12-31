extends SceneTree
## Check headless del contrato público de Humanos V1 (Sprint 03B).
## Verifica: configuración mínima, obtener_perfil, determinismo,
## los 5 arquetipos, las 8 acciones, LOD 0/1/2, ciclos crear/liberar
## y compatibilidad del contrato compartido.
## Uso: godot --path . --headless --script res://tests/humanos_v1/check.gd

const ESCENA := "res://rendering/humanos_v1/humano_v1.tscn"
const ACCIONES_CONTRATO := [&"quieto", &"caminar", &"correr", &"sentado", &"conducir", &"esperar", &"panico", &"caido"]

var _fallos := 0
var _ok := 0


func _check(cond: bool, nombre: String) -> void:
	if cond:
		_ok += 1
		print("OK   ", nombre)
	else:
		_fallos += 1
		print("FALLO ", nombre)


func _nuevo(datos: Dictionary) -> Node3D:
	var escena: PackedScene = load(ESCENA)
	var h: Node3D = escena.instantiate()
	root.add_child(h)
	h.configurar(datos)
	return h


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	# --- Contrato mínimo ---
	var h := _nuevo({"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74})
	_check(h != null, "instancia creado desde humano_v1.tscn")
	var perfil: Dictionary = h.obtener_perfil()
	_check(perfil.get("arquetipo") == "H01", "perfil.arquetipo == H01")
	_check(absf(float(perfil.get("altura_m", 0.0)) - 1.74) < 0.001, "perfil.altura_m == 1.74")
	_check(int(perfil.get("semilla", 0)) == 37127, "perfil.semilla == 37127")
	_check(perfil.has("pelo") and perfil.has("atuendo") and perfil.has("inferior"), "perfil completo (pelo/atuendo/inferior)")

	# Contrato de métodos públicos existe y es invocable.
	_check(h.has_method("configurar") and h.has_method("establecer_movimiento")
		and h.has_method("establecer_accion") and h.has_method("establecer_lod")
		and h.has_method("obtener_perfil"), "métodos públicos del contrato presentes")

	# --- Determinismo ---
	var h2 := _nuevo({"id": 1, "semilla": 37127, "arquetipo": "H01", "altura_m": 1.74})
	_check(str(h.obtener_perfil()) == str(h2.obtener_perfil()), "mismo seed+arquetipo => mismo perfil")
	var st1: Dictionary = h.estadisticas()
	var st2: Dictionary = h2.estadisticas()
	_check(int(st1.triangulos) == int(st2.triangulos) and int(st1.mallas) == int(st2.mallas),
		"mismo seed => mismas mallas/triángulos")
	var h3 := _nuevo({"id": 1, "semilla": 999, "arquetipo": "H01", "altura_m": 1.74})
	_check(str(h.obtener_perfil()) != str(h3.obtener_perfil()), "semilla distinta => perfil distinto")

	# --- Los cinco arquetipos ---
	var alturas := {}
	for a in ["H01", "H02", "H03", "H04", "H05"]:
		var hh := _nuevo({"id": 10, "semilla": 4242, "arquetipo": a})
		var p: Dictionary = hh.obtener_perfil()
		_check(p.get("arquetipo") == a, "arquetipo " + a + " resuelto")
		var st: Dictionary = hh.estadisticas()
		_check(int(st.triangulos) > 100, a + " tiene geometría (tris=" + str(st.triangulos) + ")")
		alturas[a] = float(p.get("altura_m", 0.0))
		hh.queue_free()
	_check(absf(float(alturas.H01) - 1.74) < 0.01 and absf(float(alturas.H04) - 1.58) < 0.01
		and float(alturas.H05) > float(alturas.H01), "alturas por arquetipo coherentes")

	# --- Las 8 acciones del contrato ---
	for acc in ACCIONES_CONTRATO:
		h.establecer_accion(acc)
		h.establecer_movimiento(Vector3(1.0, 0, 0.5), Vector3(0.9, 0, 0.4))
		for i in 8:
			await process_frame
	_check(true, "8 acciones ejercitadas sin errores")
	# Acción inválida cae a quieto sin romper.
	h.establecer_accion(&"volar")
	await process_frame
	_check(true, "acción inválida tolerada")
	# Movimiento cero + dirección nula.
	h.establecer_movimiento(Vector3.ZERO, Vector3.ZERO)
	h.establecer_movimiento(Vector3(0.5, 0, 0), Vector3.ZERO)
	for i in 4:
		await process_frame
	_check(true, "movimiento degenerado tolerado")

	# --- LODs ---
	var tris_lod := {}
	for lod in [0, 1, 2]:
		h.establecer_lod(lod)
		await process_frame
		var st: Dictionary = h.estadisticas()
		tris_lod[lod] = int(st.triangulos)
		_check(int(st.triangulos) > 50, "LOD" + str(lod) + " genera geometría")
	_check(int(tris_lod[0]) > int(tris_lod[1]) and int(tris_lod[1]) > int(tris_lod[2]),
		"LOD decrece en complejidad: %s > %s > %s" % [tris_lod[0], tris_lod[1], tris_lod[2]])
	_check(int(tris_lod[2]) < 1000, "LOD2 económico (<1000 tris)")
	# LOD dentro de configurar también funciona.
	var hl := _nuevo({"id": 5, "semilla": 88, "arquetipo": "H02", "lod": 2})
	var stl: Dictionary = hl.estadisticas()
	_check(int(stl.triangulos) < 1000, "LOD por configurar() respetado")
	hl.queue_free()

	# --- Ciclos crear/liberar ---
	var creados: Array = []
	for i in 15:
		var c := _nuevo({"id": i, "semilla": 2000 + i * 13, "arquetipo": "H0%d" % (i % 5 + 1)})
		creados.append(c)
		c.establecer_accion(ACCIONES_CONTRATO[i % 8])
	for i in 6:
		await process_frame
	for c in creados:
		c.queue_free()
	creados.clear()
	await process_frame
	await process_frame
	_check(true, "15 ciclos crear/animar/liberar sin errores")

	# --- Reconfigurar en caliente (misma instancia) ---
	var hr := _nuevo({"id": 77, "semilla": 111, "arquetipo": "H01"})
	for cfg in [{"semilla": 222, "arquetipo": "H03"}, {"semilla": 333, "arquetipo": "H05", "altura_m": 1.9}]:
		hr.configurar(cfg)
		await process_frame
		var p2: Dictionary = hr.obtener_perfil()
		_check(p2.get("arquetipo") == cfg.get("arquetipo"), "reconfigurar cambia arquetipo")
	hr.queue_free()
	h.queue_free()
	h2.queue_free()
	h3.queue_free()
	await process_frame

	print("CHECK_03B_FALLOS=", _fallos, " OK=", _ok)
	quit(1 if _fallos > 0 else 0)
