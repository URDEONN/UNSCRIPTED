extends SceneTree
## Auditoría ligera de distribución y caché del generador base (sin modificar código).

const Comarca = preload("res://world/generation/comarca.gd")
const Transito = preload("res://simulation/vehicles/transito.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")
const Perfiles = preload("res://simulation/vehicles/perfiles_vehiculos.gd")
const Taller = preload("res://rendering/taller.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")

const SEMILLAS := [37127, 1001, 2025, 4242, 9999]

func _initialize() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	var comp := Perfiles.ids_compatibles_con_via("rural", 3.5, 22.0, 99.0)
	print("COMPATIBLES_RURAL total=", comp.size(), " / ", Cat.CANTIDAD_TIPOS)

	var traf_false := []
	for d: Dictionary in Cat.todos():
		if not bool(d.trafico):
			traf_false.append(int(d.id))
	print("TRAFICO_FALSE total=", traf_false.size(), " ids=", traf_false)

	var modelos_globales := {}
	var cats_globales := {}
	var excluidos_en_flota := {}
	var colores_globales := {}
	var formas_globales := {}
	var colisiones_cache := 0
	var muestras_tot := 0

	for sem: int in SEMILLAS:
		var mapa := Comarca.new(sem, Comarca.HISTORICO)
		var t := Transito.new(mapa, 28, 64.0, Transito.CANTIDAD_TIPOS)
		var modelos_sem := {}
		var cats_sem := {}
		var traf_false_sem := 0
		var pares_cache := {}
		for v in t.flota:
			muestras_tot += 1
			var d := Cat.obtener(v.tipo)
			var cat := Dist.categoria_de(d)
			var info := Var.resolver(d, v.variante)
			var ck := Var.clave_cache(d, info)
			if pares_cache.has(ck) and pares_cache[ck] != info.cristal_oscuro:
				colisiones_cache += 1
			pares_cache[ck] = info.cristal_oscuro

			modelos_sem[v.tipo] = int(modelos_sem.get(v.tipo, 0)) + 1
			modelos_globales[v.tipo] = int(modelos_globales.get(v.tipo, 0)) + 1
			cats_sem[cat] = int(cats_sem.get(cat, 0)) + 1
			cats_globales[cat] = int(cats_globales.get(cat, 0)) + 1
			formas_globales[d.forma] = int(formas_globales.get(d.forma, 0)) + 1
			colores_globales[info.pintura.to_html(false)] = int(colores_globales.get(info.pintura.to_html(false), 0)) + 1
			if not bool(d.trafico):
				traf_false_sem += 1
				excluidos_en_flota[v.tipo] = int(excluidos_en_flota.get(v.tipo, 0)) + 1

		print("SEMILLA %d: flota=%d modelos_unicos=%d cats=%d trafico_false_presentes=%d" % [
			sem, t.flota.size(), modelos_sem.size(), cats_sem.size(), traf_false_sem
		])

	print("RESUMEN_5_SEMILLAS total=%d modelos_unicos=%d/59 formas_unicas=%d colores_unicos=%d colisiones_cache_cristal=%d" % [
		muestras_tot, modelos_globales.size(), formas_globales.size(), colores_globales.size(), colisiones_cache
	])

	var orden_cat := []
	for k: String in Dist.CATEGORIAS:
		var n := int(cats_globales.get(k, 0))
		orden_cat.append("%s=%d(%.1f%%)" % [k, n, 100.0 * n / maxf(1.0, muestras_tot)])
	print("CATEGORIAS: ", ", ".join(orden_cat))

	var nunca := []
	for i in Cat.CANTIDAD_TIPOS:
		if not modelos_globales.has(i):
			nunca.append(i)
	print("MODELOS_AUSENTES_5_SEMILLAS (%d): %s" % [nunca.size(), str(nunca)])
	print("TRAFICO_FALSE_EN_FLOTA (%d modelos): %s" % [excluidos_en_flota.size(), str(excluidos_en_flota)])

	# Triángulos base de los 5 pilotos (+ camión ID 5).
	var taller := Taller.new()
	var pilotos := [0, 5, 14, 21, 23, 24, 26, 41]
	for pid: int in pilotos:
		var m := taller.modelo(pid, 101)
		var arr := m.surface_get_arrays(0)
		var tris: int = arr[Mesh.ARRAY_INDEX].size() / 3 if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size() / 3
		print("BASE_TRIS id=%02d (%s): %d tris, surfs=%d" % [pid, Cat.obtener(pid).nombre, tris, m.get_surface_count()])
	if not excluidos_en_flota.is_empty():
		push_error("La flota automatica contiene modelos con trafico=false.")
		quit(1)
		return
	print("AUDITORIA_BASE_OK")
	quit(0)
