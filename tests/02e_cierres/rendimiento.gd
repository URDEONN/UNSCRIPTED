extends SceneTree
## Rendimiento del generador de cierres 02E (headless).
## Mide tiempo de generación y tamaño de malla para tramos de
## 10, 100, 500 y 1000 m con estilos representativos.
## Uso: godot --headless --path . --script res://tests/02e_cierres/rendimiento.gd

const Cierres = preload("res://world/urbanismo/cierres/cierres_modulares.gd")
const Terreno = preload("res://world/urbanismo/cierres/terreno_cierres.gd")

func _initialize() -> void:
	var fallos := 0
	var estilos := [Cierres.REJA, Cierres.PANDERETA_PREFAB, Cierres.MURO_LADRILLO, Cierres.LISTONES]
	for largo in [10.0, 100.0, 500.0, 1000.0]:
		# Línea con leve pendiente y leve curva.
		var pts := [Vector2(0, 0), Vector2(largo * .5, largo * .04), Vector2(largo, 0)]
		var t0 := Time.get_ticks_msec()
		var verts := 0
		var mallas := 0
		for e in estilos:
			var prep := Terreno.preparar(pts, e, {},
				func(x: float, z: float) -> float: return x * 0.02 + sin(z * 0.01) * 0.5)
			var g := preload("res://rendering/geometria.gd").new()
			Cierres.trazar(g, prep.get("puntos", []), e, prep.get("opciones", {}))
			var mesh := g.malla() if not g.puntos.is_empty() else null
			if mesh and mesh.get_surface_count() > 0:
				verts += mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
				mallas += 1
		var ms := Time.get_ticks_msec() - t0
		print("RENDIMIENTO largo=%.0f ms=%d mallas=%d verts=%d" % [largo, ms, mallas, verts])
		if mallas != estilos.size():
			fallos += 1
			push_error("mallas incompletas en largo %.0f" % largo)
	print("RENDIMIENTO_02E_FALLOS=", fallos)
	quit(1 if fallos > 0 else 0)
