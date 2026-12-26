extends RefCounted
## Gestión de plazas de estacionamiento en garajes residenciales (R01..R04)
## y estacionamiento policial de la Comisaría (P02).
## Sin dependencias de UI, render ni VFX. Totalmente determinista.

const Borde = preload("res://simulation/vehicles/borde.gd")
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Dist = preload("res://simulation/vehicles/distribucion_vehiculos.gd")

const VEL_MANIOBRA := 2.4
const VEL_REVERSA := 1.85
const ESTANCIA_CASA_MIN := 15.0
const ESTANCIA_CASA_MAX := 30.0
const ESTANCIA_POLICIA_MIN := 20.0
const ESTANCIA_POLICIA_MAX := 40.0

## Mapa "edificio_id:plaza_idx" -> vehiculo_id (int)
var ocupadas: Dictionary = {}
var por_vehiculo := {}
var fases := {}

func estado_plaza(plaza: Dictionary) -> Dictionary:
	var k := str(plaza.id_plaza)
	var r := plaza.duplicate()
	r.vehiculo = ocupadas.get(k,-1)
	r.estado = fases.get(r.vehiculo,"reservada" if r.vehiculo>=0 else "libre")
	return r

func tomar(k: String, id: int, fase := "reservada") -> bool:
	if ocupadas.get(k,id)!=id or por_vehiculo.get(id,k)!=k:
		return false
	ocupadas[k] = id
	por_vehiculo[id] = k
	fases[id] = fase
	return true

## Cache de plazas por revision de ciudad
var _cache_revision := -1
var _plazas_por_edificio: Dictionary = {}
## Métricas observables
var total_ingresos := 0
var total_salidas := 0
var total_estacionamientos_casa := 0
var total_estacionamientos_policia := 0
var rechazos_capacidad := 0
var rechazos_categoria := 0

static func clave_plaza(edificio_id: int, plaza_idx: int) -> String:
	return "%d:%d" % [edificio_id, plaza_idx]

func plazas_de(ciudad: Ciudad, edificio_id: int) -> Array[Dictionary]:
	if _cache_revision != ciudad.revision:
		_cache_revision = ciudad.revision
		_plazas_por_edificio.clear()
	if _plazas_por_edificio.has(edificio_id):
		return _plazas_por_edificio[edificio_id]
	var r: Array[Dictionary] = []
	if ciudad.objetos.has(edificio_id):
		var o: Dictionary = ciudad.objetos[edificio_id]
		if int(o.get("etapa", 0)) >= 5 and o.get("error", "") == "":
			r = Borde.plazas(ciudad,o) if o.tipo=="R07" else Ciudad.plazas_edificio(o, ciudad.vias)
	if not r.is_empty():
		_plazas_por_edificio[edificio_id] = r
	return r

func es_compatible_con_plaza(tipo_vehiculo: int, plaza: Dictionary) -> bool:
	if Cat.es_pesado(tipo_vehiculo):
		return false
	var def: Dictionary = Cat.obtener(tipo_vehiculo)
	var largo: float = float(def.get("largo", 4.5))
	if 2.*float(def.w)>float(plaza.get("ancho_max",2.5)) or largo > float(plaza.get("largo_max", 5.9)):
		return false
	var cat: String = Dist.categoria_de(def)
	if bool(plaza.get("solo_policia", false)):
		return cat == "patrullas" or tipo_vehiculo == 47
	return cat != "buses" and cat != "camiones"

## Intenta reservar una plaza libre y compatible en `edificio_id` para `vehiculo_id`.
## Devuelve Dictionary vacío si no hay plaza libre o el vehículo no es compatible.
func reservar_plaza(ciudad: Ciudad, edificio_id: int, vehiculo_id: int, tipo_vehiculo: int) -> Dictionary:
	var plazas := plazas_de(ciudad, edificio_id)
	if plazas.is_empty():
		return {}
	var habia_libre := false
	for i in plazas.size():
		var k := str(plazas[i].get("id_plaza",clave_plaza(edificio_id,i)))
		if ocupadas.has(k) and int(ocupadas[k]) != vehiculo_id:
			continue
		habia_libre = true
		var plaza: Dictionary = plazas[i]
		if not es_compatible_con_plaza(tipo_vehiculo, plaza):
			rechazos_categoria += 1
			continue
		if not tomar(k,vehiculo_id):
			continue
		var res: Dictionary = plaza.duplicate()
		res["plaza_idx"] = i
		res.id_plaza = k
		return res
	if not habia_libre:
		rechazos_capacidad += 1
	return {}

func liberar_plaza(edificio_id: int, plaza_idx: int, vehiculo_id := -1) -> void:
	if plaza_idx < 0:
		return
	var k := clave_plaza(edificio_id,plaza_idx)
	var plazas: Array = _plazas_por_edificio.get(edificio_id,[])
	if plaza_idx<plazas.size():
		k = str(plazas[plaza_idx].get("id_plaza",k))
	if ocupadas.has(k) and (vehiculo_id<0 or ocupadas[k]==vehiculo_id):
		liberar_vehiculo(ocupadas[k])

func liberar_vehiculo(vehiculo_id: int) -> void:
	if por_vehiculo.has(vehiculo_id):
		ocupadas.erase(por_vehiculo[vehiculo_id])
		por_vehiculo.erase(vehiculo_id)
	fases.erase(vehiculo_id)

func limpiar_inexistentes(ciudad: Ciudad, urbanos: Dictionary) -> void:
	for id: int in por_vehiculo.keys():
		if not urbanos.has(id) or not ciudad.objetos.has(urbanos[id].plaza_edificio) or urbanos[id].fase_est=="":
			liberar_vehiculo(id)

func duracion_estancia(plaza: Dictionary, vehiculo_id: int, pasos: int) -> float:
	var h: float = float((vehiculo_id * 37 + pasos * 13 + int(plaza.get("edificio", 0)) * 7) % 100) / 100.0
	if bool(plaza.get("solo_policia", false)):
		return lerpf(ESTANCIA_POLICIA_MIN, ESTANCIA_POLICIA_MAX, h)
	return lerpf(ESTANCIA_CASA_MIN, ESTANCIA_CASA_MAX, h)

## Construye una curva suave desde el punto actual del carril hasta la plaza del edificio.
func construir_maniobra_entrada(p_carril: Vector2, dir_carril: Vector2, plaza: Dictionary) -> Curve2D:
	var curva := Curve2D.new()
	curva.bake_interval = 0.2
	var destino: Vector2 = plaza.punto
	var dir_dest: Vector2 = plaza.dir
	var d := p_carril.distance_to(destino)
	var asa := clampf(d * 0.42, 1.2, 3.2)
	if plaza.has("maniobra"):
		# P10 con dos portones. Avanzar por el pasillo y retroceder al cajón.
		var eje: Vector2 = plaza.eje
		var giro: float = clampf(plaza.lx+2.8,-5.5,5.5)
		var fin: Vector2 = plaza.maniobra+eje*(giro-plaza.lx)
		curva.add_point(p_carril,Vector2.ZERO,dir_carril.normalized()*3.)
		curva.add_point(plaza.entrada,dir_dest*3.,-dir_dest*4.8)
		if giro>0.:
			curva.add_point(plaza.maniobra-eje*(plaza.lx+3.5),-eje*1.5,eje*1.2)
		curva.add_point(fin,-eje*minf(2.6,(giro+5.6)*.45),-eje*1.2)
		plaza.cambio = curva.get_baked_length()
		curva.add_point(destino,dir_dest*3.5)
		return curva
	curva.add_point(p_carril, Vector2.ZERO, dir_carril.normalized() * asa)
	curva.add_point(destino, -dir_dest.normalized() * asa, Vector2.ZERO)
	return curva

## Construye una curva C1-continua en reversa desde la plaza hacia el carril sin salto de 180°.
func construir_maniobra_salida(plaza: Dictionary, p_salida: Vector2, dir_salida: Vector2) -> Curve2D:
	var curva := Curve2D.new()
	curva.bake_interval = 0.2
	var origen: Vector2 = plaza.punto
	var dir_inicio: Vector2 = -plaza.dir
	var d := origen.distance_to(p_salida)
	var asa := clampf(d * 0.42, 1.2, 3.2)
	if plaza.has("maniobra"):
		var dir: Vector2 = plaza.dir
		var tramo: Vector2 = plaza.salida-plaza.maniobra
		curva.add_point(origen,Vector2.ZERO,dir*3.5)
		if absf(tramo.dot(plaza.eje))>3.:
			var centro: Vector2 = plaza.maniobra+plaza.eje*tramo.dot(plaza.eje)*.5
			curva.add_point(centro,-plaza.eje*1.8,plaza.eje*1.8)
		curva.add_point(plaza.salida,-dir*3.2,dir*3.)
		curva.add_point(p_salida,-dir_salida.normalized()*3.)
		return curva
	if plaza.get("uso","")=="borde":
		curva.add_point(origen, Vector2.ZERO, plaza.dir*asa)
		curva.add_point(p_salida,-dir_salida.normalized()*asa)
		return curva
	curva.add_point(origen, Vector2.ZERO, dir_inicio.normalized() * asa)
	curva.add_point(p_salida, dir_salida.normalized() * asa, Vector2.ZERO)
	return curva

func registrar_ingreso(plaza: Dictionary) -> void:
	total_ingresos += 1
	if bool(plaza.get("solo_policia", false)):
		total_estacionamientos_policia += 1
	else:
		total_estacionamientos_casa += 1

func registrar_salida() -> void:
	total_salidas += 1

func metricas() -> Dictionary:
	return {
		"plazas_ocupadas": ocupadas.size(),
		"total_ingresos": total_ingresos,
		"total_salidas": total_salidas,
		"estacionamientos_casa": total_estacionamientos_casa,
		"estacionamientos_policia": total_estacionamientos_policia,
		"rechazos_capacidad": rechazos_capacidad,
		"rechazos_categoria": rechazos_categoria,
	}

func guardar() -> Dictionary:
	var oc := {}
	var claves: Array = ocupadas.keys()
	claves.sort()
	for k: String in claves:
		oc[k] = int(ocupadas[k])
	return {
		"ocupadas": oc,
		"total_ingresos": total_ingresos,
		"total_salidas": total_salidas,
		"total_estacionamientos_casa": total_estacionamientos_casa,
		"total_estacionamientos_policia": total_estacionamientos_policia,
		"rechazos_capacidad": rechazos_capacidad,
		"rechazos_categoria": rechazos_categoria,
	}

func cargar(data: Dictionary) -> bool:
	ocupadas.clear()
	por_vehiculo.clear()
	fases.clear()
	if data.has("ocupadas") and data.ocupadas is Dictionary:
		for k: Variant in data.ocupadas.keys():
			if k is String:
				tomar(k,int(data.ocupadas[k]))
	total_ingresos = int(data.get("total_ingresos", 0))
	total_salidas = int(data.get("total_salidas", 0))
	total_estacionamientos_casa = int(data.get("total_estacionamientos_casa", 0))
	total_estacionamientos_policia = int(data.get("total_estacionamientos_policia", 0))
	rechazos_capacidad = int(data.get("rechazos_capacidad", 0))
	rechazos_categoria = int(data.get("rechazos_categoria", 0))
	return true
