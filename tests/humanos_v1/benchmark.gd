extends SceneTree
## Benchmark headless de Humanos V1 (Sprint 03B).
## Mide: generación por personaje (ms), mallas, triángulos, nodos,
## materiales y coste de frame (_process) con 1/25/50/100/250 humanos.
## Headless: mide CPU/lógica, NO render GPU. Para GPU usar capturas/lab.
## Uso: godot --path . --headless --script res://tests/humanos_v1/benchmark.gd

const ESCENA := "res://rendering/humanos_v1/humano_v1.tscn"
const CONTEOS := [1, 25, 50, 100, 250]

var _fallos := 0


func _check(cond: bool, nombre: String) -> void:
	if cond:
		print("OK   ", nombre)
	else:
		_fallos += 1
		print("FALLO ", nombre)


func _contar_nodos(n: Node) -> int:
	var c := 1
	for h in n.get_children():
		c += _contar_nodos(h)
	return c


func _contar_materiales(n: Node) -> int:
	var mats := {}
	_contar_mats(n, mats)
	return mats.size()


func _contar_mats(n: Node, mats: Dictionary) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var m: Material = n.get_active_material(0)
		if m != null:
			mats[m.get_instance_id()] = true
	for h in n.get_children():
		_contar_mats(h, mats)


func _nuevo(datos: Dictionary) -> Node3D:
	var escena: PackedScene = load(ESCENA)
	var h: Node3D = escena.instantiate()
	root.add_child(h)
	h.configurar(datos)
	return h


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var arqs := ["H01", "H02", "H03", "H04", "H05"]

	# --- Generación individual por LOD ---
	for lod in [0, 1, 2]:
		var ms_total := 0.0
		var tris := 0
		var nodos := 0
		var mats := 0
		var muestras := 8
		for i in muestras:
			var h := _nuevo({"id": i, "semilla": 7000 + i * 17, "arquetipo": arqs[i % 5], "lod": lod})
			var st: Dictionary = h.estadisticas()
			ms_total += float(st.generado_ms)
			tris += int(st.triangulos)
			nodos += _contar_nodos(h)
			mats = maxi(mats, _contar_materiales(h))
			h.queue_free()
		await process_frame
		print("BENCH gen lod%d: %.1f ms/persona · %d tris · %d nodos · %d materiales (promedio %d instancias)" % [
			lod, ms_total / muestras, tris / muestras, nodos / muestras, mats, muestras])

	# --- Escalas de población ---
	var resultados := []
	for n in CONTEOS:
		var grupo: Array = []
		var t0 := Time.get_ticks_usec()
		for i in n:
			var datos := {"id": i, "semilla": rng.randi(), "arquetipo": arqs[i % 5],
				"lod": 0 if n <= 50 else (1 if n <= 150 else 2), "altura_m": 1.6 + rng.randf() * 0.25}
			grupo.append(_nuevo(datos))
		var gen_ms := (Time.get_ticks_usec() - t0) / 1000.0
		# Dejar asentar un frame para _ready/attachments.
		await process_frame
		# Medir 60 frames de _process (animación quieta + caminantes).
		for gi in grupo.size():
			grupo[gi].establecer_accion(&"caminar" if gi % 3 == 0 else &"esperar")
			grupo[gi].establecer_movimiento(Vector3(1.2, 0, 0), Vector3(1, 0, 0))
		var t1 := Time.get_ticks_usec()
		for f in 60:
			await process_frame
		var frame_ms := (Time.get_ticks_usec() - t1) / 1000.0 / 60.0
		var tris := 0
		var nodos := 0
		for g in grupo:
			tris += int(g.estadisticas().triangulos)
			nodos += _contar_nodos(g)
		resultados.append({"n": n, "gen_ms": gen_ms, "frame_ms": frame_ms, "tris": tris, "nodos": nodos})
		print("BENCH n=%d gen=%.0f ms frame=%.2f ms tris=%d nodos=%d" % [n, gen_ms, frame_ms, tris, nodos])
		for g in grupo:
			g.queue_free()
		grupo.clear()
		await process_frame
		await process_frame

	# Criterio básico: frame de lógica < 8 ms con 250 (headless, sin GPU).
	var r250: Dictionary = resultados[resultados.size() - 1]
	_check(float(r250.frame_ms) < 8.0, "frame lógica 250 personajes < 8 ms (headless)")
	_check(float(r250.gen_ms) < 20000.0, "generación 250 personajes < 20 s")
	print("BENCH_03B_FALLOS=", _fallos)
	quit(1 if _fallos > 0 else 0)
