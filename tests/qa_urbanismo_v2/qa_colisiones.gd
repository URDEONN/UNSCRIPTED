extends RefCounted
## QA03 — Colisiones: cruces y maniobras con vehiculos de distintas dimensiones.
## Monitor de huellas orientadas (OBB) sobre flota rural + urbana.

const Base = preload("res://tests/qa_urbanismo_v2/base.gd")


func correr(ctx: Base.Contexto) -> void:
	var r1 := _qa03_barrio()
	var r2 := _qa03_travesia()
	var fallos: Array[String] = []
	if not r1.ok:
		fallos.append("barrio: " + r1.obs)
	if not r2.ok:
		fallos.append("travesia: " + r2.obs)
	var estado := "PASS" if fallos.is_empty() else "FAIL"
	ctx.anotar("QA03", estado,
		"barrio 3 manzanas+semaforo (%d veh) y travesia rural (%d veh)" % [r1.n, r2.n],
		"Cero solapes de huella orientada entre vehiculos (urbanos y rurales)",
		("; ".join(fallos) if not fallos.is_empty() else "sin conflictos en ambos escenarios"),
		"barrio_ev=%s | travesia_ev=%s" % [r1.ev, r2.ev])


func _qa03_barrio() -> Dictionary:
	var mapa := Base.Mapa.new(Base.SEMILLA + 11, Base.Mapa.HISTORICO)
	var c := Base.Ciudad.new(mapa)
	Base.barrio_3_manzanas(c, Base.SEMILLA)
	# Semaforo en una interseccion para forzar detenciones y giros.
	var nodo := Vector2i(70, 60)
	if c.nodos.has(nodo):
		c.configurar_cruce(nodo, {tipo = "semaforo", ciclo = 37.0})
	var t = Base.transito_con_desvio(mapa, c, 16)
	var mon := Base.MonitorChoques.new()
	var ticks := 12000
	for i in ticks:
		t.avanzar(Base.PASO, fposmod(8.0 + float(i) * Base.PASO / 3600.0, 24.0))
		mon.registrar(t, mapa, i)
	var d = t.desvio
	var met: Dictionary = d.metricas_recuperacion()
	return {ok = mon.total == 0, n = t.flota.size(),
		obs = "conflictos=%d viajes=%d completos=%d bloqueos=%d" % [
			mon.total, int(d.viajes), int(d.completos), int(d.bloqueos)],
		ev = mon.resumen() + " met=%s" % str(met)}


func _qa03_travesia() -> Dictionary:
	var mapa := Base.Mapa.new(Base.SEMILLA + 23, Base.Mapa.TRAVESIA)
	var t := Base.Transito.new(mapa, 28, 70.0, Base.Transito.CANTIDAD_TIPOS, -1.0)
	var mon := Base.MonitorChoques.new()
	var ticks := 9000
	for i in ticks:
		t.avanzar(Base.PASO)
		if i % 2 == 0:
			mon.registrar(t, mapa, i)
	return {ok = mon.total == 0, n = t.flota.size(),
		obs = "conflictos=%d flota=%d longitud=%.0f" % [
			mon.total, t.flota.size(), mapa.longitud],
		ev = mon.resumen()}
