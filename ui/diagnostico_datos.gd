extends RefCounted
## Adaptador del panel de diagnóstico de tráfico. Reúne flota, demanda urbana,
## red y coste del tick leyendo las API existentes sin modificarlas. Las métricas
## que la integración aún no expone valen null y la vista muestra «Sin datos».
## Actualiza como máximo cuatro veces por segundo; entre muestras sólo acumula.
const Demanda = preload("res://simulation/urbanismo/demanda.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")

const PERIODO := .25
const MAX_FILAS := 5

var juego: Node
var demanda: Demanda
var compartida: Demanda
var actualizado := 0
var _espera := 0.
var _sim_pendiente := 0.
var _ciudad_usada: RefCounted
var _ciudad_demanda: RefCounted
var _tick_previo := {}
var _datos := {}

func montar(j: Node) -> void:
	juego = j

## Conecta una instancia de demanda propiedad de la simulación. Mientras no
## se comparta, el adaptador mantiene una propia y la vista la marca estimada.
func compartir(d: Demanda) -> void:
	compartida = d

func datos() -> Dictionary:
	return _datos

func _ciudad() -> RefCounted:
	var t = juego.trafico if is_instance_valid(juego) else null
	var d = t.desvio if t else null
	if d and is_instance_valid(d.ciudad):
		return d.ciudad
	var e = juego.editor if is_instance_valid(juego) else null
	return e.ciudad if e else null

func paso(dt_real: float) -> void:
	if not is_instance_valid(juego):
		return
	# La demanda avanza con el tiempo simulado; en pausa queda congelada.
	if not juego.pausado:
		_sim_pendiente += dt_real*juego.reloj.factor
	_espera += dt_real
	if _espera<PERIODO:
		return
	_espera = 0.
	var c := _ciudad()
	_ciudad_usada = c
	if compartida:
		# La simulación avanza y es dueña del estado; sólo se lee.
		demanda = compartida
	else:
		if c!=_ciudad_demanda:
			_ciudad_demanda = c
			demanda = Demanda.new(c) if c else null
		if demanda and _sim_pendiente>0.:
			demanda.paso(_sim_pendiente,juego.reloj.hora())
	_sim_pendiente = 0.
	_datos = _recolectar()
	actualizado += 1

func _recolectar() -> Dictionary:
	var t = juego.trafico
	var r := {flota={},demanda={},red={},tick={}}
	if not t:
		return r
	var mapa = t.mapa
	var lineal: bool = mapa!=null and mapa.lineal
	var circulando := 0
	var detenidos := 0
	var reserva := 0
	var categorias := {}
	for u in t.flota:
		circulando += int(u.velocidad>=.01)
		detenidos += int(u.velocidad<.01)
		if lineal and (u.s<mapa.entrada or u.s>mapa.salida):
			reserva += 1
		var cat := Cat.categoria(Cat.obtener(u.tipo))
		categorias[cat] = categorias.get(cat,0)+1
	var d = t.desvio
	var urbanos: int = d.urbanos.size() if d else -1
	r.flota = {total=t.flota.size(),circulando=circulando,detenidos=detenidos,
		reserva=(reserva if lineal else null),urbanos=urbanos,
		interurbanos=(t.flota.size()-urbanos) if d else -1,
		categorias=categorias}
	if d:
		var pasos: int = d.pasos
		var previo: Dictionary = _tick_previo
		if pasos>int(previo.get("pasos",0)):
			var dp: int = pasos-int(previo.get("pasos",0))
			r.tick = {plan=(d.plan_us-float(previo.get("plan",0)))/dp,
				arbitraje=(d.arbitraje_us-float(previo.get("arbitraje",0)))/dp,
				diagnostico=(d.diagnostico_us-float(previo.get("diagnostico",0)))/dp}
		_tick_previo = {pasos=pasos,plan=d.plan_us,arbitraje=d.arbitraje_us,
			diagnostico=d.diagnostico_us}
	if demanda:
		r.demanda = _demanda()
	if _ciudad_usada and _ciudad_usada.red:
		var red = _ciudad_usada.red
		var motivos := {}
		for razon: String in red.inaccesibles.values():
			motivos[razon] = motivos.get(razon,0)+1
		r.red = {carriles=red.carriles.size(),rechazos=red.inaccesibles.size(),
			motivos=motivos,errores=red.errores.size()}
	return r

func _demanda() -> Dictionary:
	var m: Dictionary = demanda.metricas_actuales()
	var espera := 0.
	var espera_max := 0.
	for s: Dictionary in demanda.cola:
		var e: float = demanda.reloj-s.reloj
		espera += e
		espera_max = maxf(espera_max,e)
	var n := demanda.cola.size()
	return {accesibles=demanda.conteo(),pendientes=n,atendidas=null,
		estimada=demanda!=compartida,
		canceladas=m.cancelados,rechazadas=m.get("rechazadas",0),
		descartadas=m.descartados,generadas=m.generados,
		portales=m.get("exteriores",demanda.conteo().get("exterior",0)),
		motivos=m.por_motivo,franjas=m.por_franja,ambitos=m.get("por_ambito",{}),
		franja=demanda.franja(demanda.hora),
		espera_media=(espera/n if n else 0.),espera_max=espera_max}

## Recuento ordenado de {clave:cuenta} para las líneas de motivos.
static func conteo(mapa: Dictionary,claves := []) -> Array:
	var lista := []
	for clave: String in mapa:
		lista.append({clave=clave,cuenta=int(mapa[clave])})
	lista.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.cuenta>b.cuenta or (a.cuenta==b.cuenta and a.clave<b.clave))
	var salida := []
	for i in mini(lista.size(),MAX_FILAS):
		salida.append(lista[i])
	return salida
