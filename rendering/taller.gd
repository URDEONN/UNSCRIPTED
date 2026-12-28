extends RefCounted
## Taller modular V2 de generación vehicular para los 59 modelos de UNSCRIPTED.
## Contrato preservado:
##   - modelo(tipo, semilla, overrides, lod) -> ArrayMesh opaco de EXACTAMENTE 1 superficie.
##   - malla_cristal(tipo, semilla, overrides) -> ArrayMesh translúcido opcional (LOD0).
## Morro en -Z, apoyo de ruedas en Y = 0. Caché compartida LRU con límite controlado.

const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const Var = preload("res://rendering/vehiculos/variantes.gd")
const M = preload("res://rendering/vehiculos/malla_vehiculo.gd")
const Carrocerias = preload("res://rendering/vehiculos/carrocerias.gd")

const CACHE_LIMIT := 512
static var _cache: Dictionary = {}
static var _cache_cristal: Dictionary = {}
static var _orden_lru: Array[String] = []


static func limpiar_cache() -> void:
	_cache.clear()
	_cache_cristal.clear()
	_orden_lru.clear()


static func tamano_cache() -> int:
	return _cache.size()


static func _tocar_lru(clave: String) -> void:
	var idx := _orden_lru.find(clave)
	if idx >= 0:
		_orden_lru.remove_at(idx)
	_orden_lru.append(clave)
	while _orden_lru.size() > CACHE_LIMIT:
		var vieja: String = _orden_lru.pop_front()
		_cache.erase(vieja)
		_cache_cristal.erase(vieja)


func modelo(tipo: int, semilla := 0, overrides := {}, lod := 0) -> ArrayMesh:
	var def := Cat.obtener(tipo)
	var v := Var.resolver(def, semilla, overrides)
	var l_clamped := clampi(lod, 0, 2)
	var clave := Var.clave_cache(def, v, l_clamped)
	if _cache.has(clave):
		_tocar_lru(clave)
		return _cache[clave]
	var m := M.new()
	Carrocerias.construir(m, def, v, l_clamped)
	var mesh := m.malla()
	_cache[clave] = mesh
	if l_clamped == 0:
		_cache_cristal[clave] = m.malla_cristal()
	_tocar_lru(clave)
	return mesh


## Devuelve la malla separada de cristales translúcidos (solo LOD0).
## Si aún no fue generada, la construye junto con el LOD0 opaco correspondiente.
func malla_cristal(tipo: int, semilla := 0, overrides := {}) -> ArrayMesh:
	var def := Cat.obtener(tipo)
	var v := Var.resolver(def, semilla, overrides)
	var clave := Var.clave_cache(def, v, 0)
	if not _cache_cristal.has(clave):
		modelo(tipo, semilla, overrides, 0)
	return _cache_cristal.get(clave, null)
