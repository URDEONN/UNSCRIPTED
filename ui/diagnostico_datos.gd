extends RefCounted
## Adaptador del panel de diagnóstico de tráfico.
## Lee siempre la instancia de demanda compartida por la simulación real
## (desvio.demanda), las reservas externas FIFO, recuperación y estacionamientos.
const Demanda = preload("res://simulation/urbanismo/demanda.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")

const PERIODO := .25
const MAX_FILAS := 5

var juego: Node
var demanda: Demanda
var compartida: Demanda
var actualizado := 0
var _espera := 0.
var _ciudad_usada: RefCounted
var _tick_previo := {}
var _ultimo_tick := {}
var _datos := {}

func montar(j: Node) -> void:
	juego = j

func compartir(d: Demanda) -> void:
	compartida = d
	demanda = d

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
	_espera += dt_real
	if _espera<PERIODO:
		return
	_espera = 0.
	var c := _ciudad()
	_ciudad_usada = c
	var t = juego.trafico
	var d = t.desvio if t else null
	if compartida:
		demanda = compartida
	elif d and d.get("demanda")!=null:
		compartida = d.demanda
		demanda = d.demanda
	else:
		demanda = null
	_datos = _recolectar()
	actualizado += 1

func _recolectar() -> Dictionary:
	var t = juego.trafico
	var r := {flota={},demanda={},red={},tick={},estacionamiento={},recuperacion={}}
	if not t:
		return r
	var res: Dictionary = t.metricas_reserva() if t.has_method("metricas_reserva") else {}
	var circulando := 0
	var detenidos := 0
	var estacionados := 0
	var categorias := {}
	for u in t.flota:
		if u.en_reserva:
			continue
		if u.estado=="estacionado" or u.estado=="estacionando" or u.estado=="saliendo":
			estacionados += 1
		elif u.velocidad>=.01:
			circulando += 1
		else:
			detenidos += 1
		var cat := Cat.categoria(Cat.obtener(u.tipo))
		categorias[cat] = int(categorias.get(cat,0)) + 1
	var d = t.desvio
	var urbanos: int = d.urbanos.size() if d else -1
	var activos: int = int(res.get("activos",t.flota.size()))
	r.flota = {
		total=t.flota.size(),
		activos=activos,
		circulando=circulando,
		detenidos=detenidos,
		estacionados=estacionados,
		reserva=int(res.get("en_reserva",0)),
		espera_reserva_max=float(res.get("espera_max",0.)),
		espera_reserva_p95=float(res.get("espera_p95",0.)),
		urbanos=urbanos,
		interurbanos=maxi(0,activos-urbanos) if d else -1,
		categorias=categorias,
	}
	if d:
		var pasos: int = d.pasos
		var previo: Dictionary = _tick_previo
		if pasos>int(previo.get("pasos",0)):
			var dp: int = pasos-int(previo.get("pasos",0))
			_ultimo_tick = {
				plan=(d.plan_us-float(previo.get("plan",0)))/dp,
				arbitraje=(d.arbitraje_us-float(previo.get("arbitraje",0)))/dp,
				diagnostico=(d.diagnostico_us-float(previo.get("diagnostico",0)))/dp,
			}
			_tick_previo = {pasos=pasos,plan=d.plan_us,arbitraje=d.arbitraje_us,
				diagnostico=d.diagnostico_us}
		r.tick = _ultimo_tick
		if d.has_method("metricas_recuperacion"):
			r.recuperacion = d.metricas_recuperacion()
		if d.get("estacionamiento")!=null:
			r.estacionamiento = d.estacionamiento.metricas()
	if demanda:
		r.demanda = _demanda()
	if _ciudad_usada and _ciudad_usada.red:
		var red = _ciudad_usada.red
		var motivos := {}
		for razon: String in red.inaccesibles.values():
			motivos[razon] = int(motivos.get(razon,0)) + 1
		r.red = {
			carriles=red.carriles.size(),
			rechazos=red.inaccesibles.size(),
			motivos=motivos,
			errores=red.errores.size(),
		}
		if d:
			r.red.rutas_unicas = int(d.rutas_unicas)
			r.red.rutas_repetidas = int(d.rutas_repetidas)
			r.red.vias_activas = d.trafico_por_via.size()
	return r

func _demanda() -> Dictionary:
	var m: Dictionary = demanda.metricas_actuales()
	var cob: Dictionary = demanda.resumen_cobertura()
	var espera := 0.
	var espera_max := 0.
	for s: Dictionary in demanda.cola:
		var e: float = demanda.reloj-s.reloj
		espera += e
		espera_max = maxf(espera_max,e)
	var n := demanda.cola.size()
	return {
		accesibles=demanda.conteo(),
		pendientes=n,
		en_curso=int(m.get("en_curso",0)),
		atendidas=int(m.get("atendidas",0)),
		estimada=false,
		canceladas=int(m.get("cancelados",0)),
		rechazadas=int(m.get("rechazadas",0)),
		descartadas=int(m.get("descartados",0)),
		generadas=int(m.get("generados",0)),
		visitados=int(cob.get("visitados",0)),
		total_edificios=int(cob.get("total_edificios",0)),
		pct_cobertura=float(cob.get("pct_cobertura",0.)),
		portales=int(m.get("exteriores",demanda.conteo().get("exterior",0))),
		motivos=m.por_motivo,
		franjas=m.por_franja,
		ambitos=m.get("por_ambito",{}),
		franja=demanda.franja(demanda.hora),
		espera_media=(espera/n if n else 0.),
		espera_max=espera_max,
	}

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
