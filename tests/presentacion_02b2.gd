extends SceneTree
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Trafico = preload("res://simulation/vehicles/transito.gd")
const Flota = preload("res://rendering/circulacion.gd")
const Informe = preload("res://ui/informe_trafico.gd")
var fallos := 0

func exigir(valor: bool,caso: String) -> void:
	if not valor:
		fallos += 1
		if fallos<5:
			push_error(caso)

func _initialize() -> void:
	var m := Ciudad.Mapa.new(37127)
	var c := Ciudad.new(m)
	exigir(c.confirmar(c.trazar(Vector2(0,3),Vector2(0,80))),"callejón")
	var t := Trafico.new(m)
	t.desvio = Trafico.Desvio.new(c)
	var d := t.desvio
	var f := Flota.new()
	f.montar(t)
	var urbanos := 0
	var rurales := 0
	for tick in 600:
		t.avanzar(Trafico.PASO)
		f.actualizar(t)
		var coche := d.coche if d.activo else 0
		var anterior := f.coches[coche].position
		var fisica := t.pose(t.flota[coche],false).origin
		t.avanzar(Trafico.PASO*.5)
		f.actualizar(t)
		exigir(f.coches[coche].position.distance_to((anterior+fisica)*.5)<.001,"interpolación")
		if anterior.distance_to(fisica)>.01:
			if d.activo:
				urbanos += 1
			else:
				rurales += 1
		t.avanzar(Trafico.PASO*.5)
		f.actualizar(t)
		exigir(f.coches[coche].position.distance_to(fisica)<.001,"continuidad")
	exigir(urbanos>0 and rurales>0,"ambos entornos")
	var resumen := Informe.resumen(t,d.coche)
	exigir(resumen.contains("Red v") and resumen.contains("Ctrl + F7"),"resumen")
	var ruta := d.exportar("res://.local/")
	var datos = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	exigir(datos is Dictionary and datos.vehiculos.size()==56 and datos.revision==c.red.revision,"diagnóstico")
	if not ruta.is_empty():
		DirAccess.remove_absolute(ruta)
	f.free()
	if not fallos:
		print("PRESENTACION_02B2_OK urbanos ",urbanos," rurales ",rurales)
	quit(int(fallos>0))
