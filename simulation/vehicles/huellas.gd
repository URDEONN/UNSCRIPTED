extends RefCounted
## Índice de cajas orientadas XZ. Cada paso conserva la pose inicial y
## el volumen barrido por cada avance ya aceptado, incluso en reversa.
const Cat = preload("res://simulation/vehicles/catalogo_vehiculos.gd")
const CELDA := 10.0
const FIJO := -2

class Caja:
	var id: int
	var p: Vector2
	var eje: Vector2
	var l: float
	var w: float
	var radio: float
	var inicio: Vector2i
	var fin: Vector2i

	func _init(i: int, centro: Vector2, dir: Vector2, largo: float, ancho: float) -> void:
		id = i
		p = centro
		eje = dir.normalized()
		l = largo
		w = ancho
		radio = sqrt(l*l+w*w)
		var ext := eje.abs()*l + eje.orthogonal().abs()*w
		inicio = Vector2i(((p-ext)/CELDA).floor())
		fin = Vector2i(((p+ext)/CELDA).floor())

	func toca(b: Caja) -> bool:
		var d := b.p-p
		if d.length_squared() > (radio+b.radio)*(radio+b.radio):
			return false
		var c := absf(eje.dot(b.eje))
		var s := absf(eje.cross(b.eje))
		return (absf(d.dot(eje)) < l+c*b.l+s*b.w
			and absf(d.cross(eje)) < w+s*b.l+c*b.w
			and absf(d.dot(b.eje)) < b.l+c*l+s*w
			and absf(d.cross(b.eje)) < b.w+s*l+c*w)

	func barrido(q: Vector2, dir: Vector2) -> Caja:
		# Envolvente de la traslación y de la rotación alrededor del centro.
		var medio := eje.slerp(dir.normalized(),.5)
		var delta := (q-p)*.5
		var giro := radio*medio.distance_to(eje)
		return Caja.new(id,p+delta,medio,l+absf(delta.dot(medio))+giro,w+absf(delta.cross(medio))+giro)

var celdas := {}
var moviles := {}
var fijas := {}
var corredores := {}
var revision := -1
var bloqueador := -1

static func auto(id: int, tipo: int, p: Vector2, dir: Vector2) -> Caja:
	var ficha := Cat.obtener(tipo)
	return Caja.new(id,p,dir,ficha.largo*.5+.12,ficha.w)

static func objeto(o: Dictionary) -> Caja:
	var tam: Vector2 = o.tam
	return Caja.new(FIJO,o.p,Vector2.RIGHT.rotated(o.giro),tam.x*.5,tam.y*.5)

static func agregar(indice: Dictionary, a: Caja) -> void:
	for x in range(a.inicio.x,a.fin.x+1):
		for y in range(a.inicio.y,a.fin.y+1):
			var k := Vector2i(x,y)
			if not indice.has(k):
				indice[k] = []
			indice[k].append(a)

func iniciar(ciudad: RefCounted) -> void:
	celdas.clear()
	moviles.clear()
	if revision != ciudad.revision:
		revision = ciudad.revision
		fijas.clear()
		for o: Dictionary in ciudad.volumenes():
			agregar(fijas,objeto(o))

func insertar(a: Caja) -> void:
	moviles[a.id] = a
	agregar(celdas,a)

func vecinos(p: Vector2, radio: float) -> Dictionary:
	var res := {}
	var a := Vector2i(((p-Vector2.ONE*radio)/CELDA).floor())
	var b := Vector2i(((p+Vector2.ONE*radio)/CELDA).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			for caja: Caja in celdas.get(Vector2i(x,y),[]):
				res[caja.id] = true
	return res

func libre(a: Caja) -> bool:
	bloqueador = -1
	for x in range(a.inicio.x,a.fin.x+1):
		for y in range(a.inicio.y,a.fin.y+1):
			var k := Vector2i(x,y)
			for b: Caja in celdas.get(k,[]):
				if b.id!=a.id and a.toca(b):
					bloqueador = b.id
					return false
			for b: Caja in fijas.get(k,[]):
				if a.toca(b):
					bloqueador = FIJO
					return false
	return true

func avanzar(id: int, p: Vector2, dir: Vector2) -> bool:
	var a: Caja = moviles[id]
	var volumen := a.barrido(p,dir)
	if not libre(volumen):
		return false
	agregar(celdas,volumen)
	moviles[id] = Caja.new(id,p,dir,a.l,a.w)
	return true

func reservar(id: int, curva: Curve2D, reversa: bool, restaurando := false, desde := 0., cambio := -1.) -> bool:
	var a: Caja = moviles[id]
	var cajas: Array[Caja] = []
	var largo := curva.get_baked_length()
	var n := maxi(1,ceili((largo-desde)/.22))
	for i in range(1,n+1):
		var s := desde+(largo-desde)*i/n
		var p := curva.sample_baked(s)
		var tras_cambio := cambio>=0. and s>=cambio
		var inicio := cambio if tras_cambio else 0.
		var fin := cambio if cambio>=0. and not tras_cambio else largo
		var dir := (curva.sample_baked(minf(fin,s+.35))-curva.sample_baked(maxf(inicio,s-.35))).normalized()
		if reversa!=tras_cambio:
			dir = -dir
		var b := a.barrido(p,dir)
		if not restaurando and not libre(b):
			return false
		cajas.append(b)
		a = Caja.new(id,p,dir,a.l,a.w)
	corredores[id] = cajas
	for b in cajas:
		agregar(celdas,b)
	return true
