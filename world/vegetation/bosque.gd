extends Node3D

signal lote_generado(lista: Array)

const Vivero = preload("res://world/vegetation/vivero.gd")
const Comarca = preload("res://world/generation/comarca.gd")
var arboles: Array[ArrayMesh] = []
var hojas := ShaderMaterial.new()
var total := 0
var lotes: Array[MultiMeshInstance3D] = []


func _init() -> void:
	var fabrica := Vivero.new()
	hojas.shader = preload("res://rendering/shaders/vegetacion.gdshader")
	hojas.set_shader_parameter("follaje",fabrica.textura())
	for i in 15:
		arboles.append(fabrica.arbol(i%5,i/5))


var regiones := {}
var region: Vector2i
var exclusion := {}
var exclusion_pav := {}
var exclusion_despeje := {} # Celdas despejadas permanentemente por pintura (no se restauran al borrar pavimento).
# Las claves son las posiciones XZ originales, independientes de los
# índices de MultiMesh que cambian cuando una obra recorta una región.
var talados := {}
var por_region := {}

func limpiar_despeje() -> void:
	if exclusion_despeje.is_empty():
		return
	var afectadas := {}
	for idx: int in exclusion_despeje:
		var px := (idx % 513) - 256
		var pz := floori(float(idx) / 513.0) - 256
		afectadas[_celda(Vector2(px, pz))] = true
	exclusion_despeje.clear()
	for rk: Vector2i in afectadas:
		restaurar_region(rk)

func aplicar_despeje(celdas: Array, quitar := false) -> void:
	if celdas.is_empty():
		return
	var afectadas := {}
	for idx_v: Variant in celdas:
		var idx := int(idx_v)
		var cambio := false
		if quitar:
			cambio = exclusion_despeje.erase(idx)
		elif not exclusion_despeje.has(idx):
			exclusion_despeje[idx] = true
			cambio = true
		if cambio:
			var px := (idx % 513) - 256
			var pz := floori(float(idx) / 513.0) - 256
			afectadas[_celda(Vector2(px, pz))] = true
	for rk: Vector2i in afectadas:
		restaurar_region(rk)

func _punto_en_trazo(pt: Vector2, trazo: Dictionary) -> bool:
	var recortes: Array = trazo.get("recortes", [])
	for rc: Variant in recortes:
		if rc is Dictionary:
			var rcd: Dictionary = rc
			var loc_r: Vector2 = (pt - (rcd.p as Vector2)).rotated(-float(rcd.giro)).abs()
			var half_r: Vector2 = (rcd.tam as Vector2) * 0.5 + Vector2.ONE * 0.15
			if loc_r.x <= half_r.x and loc_r.y <= half_r.y:
				return false
	var forma := str(trazo.get("forma", "circulo"))
	if forma in ["poligono", "relleno"] and trazo.has("puntos"):
		var poli: PackedVector2Array = trazo.get("puntos", PackedVector2Array())
		return poli.size() >= 3 and Geometry2D.is_point_in_polygon(pt, poli)
	var centro: Vector2 = trazo.get("centro", Vector2.ZERO)
	var radio := float(trazo.get("radio", 3.0))
	var radio_z := float(trazo.get("radio_z", radio))
	if forma == "cuadrado":
		var q := (pt - centro).rotated(-float(trazo.get("giro", 0.0))).abs()
		return q.x <= radio and q.y <= radio_z
	return pt.distance_to(centro) <= radio

## Consulta estrictamente local a las regiones 32x32 m intersectadas por el pincel.
## Devuelve árboles naturales afectados y celdas de vegetación baja a despejar permanentemente.
func seleccionar_en_trazo(trazo: Dictionary) -> Dictionary:
	var res_arb: Array[Vector2] = []
	var res_cel: Array[int] = []
	var box_min := Vector2.ZERO
	var box_max := Vector2.ZERO
	var forma := str(trazo.get("forma", "circulo"))
	if forma in ["poligono", "relleno"] and trazo.has("puntos"):
		var poli: PackedVector2Array = trazo.get("puntos", PackedVector2Array())
		if poli.size() < 3:
			return {"arboles": res_arb, "celdas": res_cel}
		box_min = poli[0]
		box_max = poli[0]
		for pv: Vector2 in poli:
			box_min.x = minf(box_min.x, pv.x)
			box_min.y = minf(box_min.y, pv.y)
			box_max.x = maxf(box_max.x, pv.x)
			box_max.y = maxf(box_max.y, pv.y)
	else:
		var cen: Vector2 = trazo.get("centro", Vector2.ZERO)
		var r_ext := maxf(float(trazo.get("radio", 3.0)), float(trazo.get("radio_z", 3.0))) * (1.45 if forma == "cuadrado" else 1.0)
		box_min = cen - Vector2.ONE * r_ext
		box_max = cen + Vector2.ONE * r_ext
	# Celdas enteras cubiertas por el trazo (para arbustos/pasto).
	var x0 := clampi(floori(box_min.x), -256, 255)
	var x1 := clampi(ceili(box_max.x), -256, 255)
	var z0 := clampi(floori(box_min.y), -256, 255)
	var z1 := clampi(ceili(box_max.y), -256, 255)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var pt_c := Vector2(float(cx), float(cz))
			if _punto_en_trazo(pt_c, trazo):
				var idx_c := cx + 256 + (cz + 256) * 513
				if not exclusion_despeje.has(idx_c):
					res_cel.append(idx_c)
	# Árboles naturales solo en regiones 32x32 m intersectadas por el bbox.
	var r0 := _celda(box_min)
	var r1 := _celda(box_max)
	for rz in range(r0.y, r1.y + 1, 32):
		for rx in range(r0.x, r1.x + 1, 32):
			for q: Vector2 in por_region.get(Vector2i(rx, rz), []):
				if talados.has(q):
					continue
				if _punto_en_trazo(q, trazo):
					res_arb.append(q)
	return {"arboles": res_arb, "celdas": res_cel}

func actualizar_pavimentos(pavs: Dictionary) -> void:
	var nueva := {}
	for k: Vector2i in pavs:
		var gx := k.x
		var gz := k.y
		if gx >= -256 and gx <= 255 and gz >= -256 and gz <= 255:
			nueva[gx + 256 + (gz + 256) * 513] = true
	if nueva == exclusion_pav:
		return
	var afectadas := {}
	for idx: int in exclusion_pav:
		if not nueva.has(idx):
			var px := (idx % 513) - 256
			var pz := floori(float(idx) / 513.0) - 256
			afectadas[_celda(Vector2(px, pz))] = true
	for idx: int in nueva:
		if not exclusion_pav.has(idx):
			var px := (idx % 513) - 256
			var pz := floori(float(idx) / 513.0) - 256
			afectadas[_celda(Vector2(px, pz))] = true
	exclusion_pav = nueva
	for rk: Vector2i in afectadas:
		restaurar_region(rk)

func _celda(p: Vector2) -> Vector2i:
	return Vector2i((p/32.).floor())*32

func actualizar_tala(puntos: Array) -> void:
	var afectadas := {}
	for p: Vector2 in puntos:
		afectadas[_celda(p)] = true
	for k: Vector2i in afectadas:
		restaurar_region(k)

func seleccionar(p: Vector2,radio: float) -> Array:
	var elegidos := []
	var distancia := maxf(2.5,radio)
	var origen := _celda(p)
	for x in range(-32,33,32):
		for z in range(-32,33,32):
			for q: Vector2 in por_region.get(origen+Vector2i(x,z),[]):
				var d := p.distance_to(q)
				var idx_q := roundi(q.x)+256+(roundi(q.y)+256)*513
				if d>distancia or talados.has(q) or exclusion.has(idx_q) or exclusion_pav.has(idx_q) or exclusion_despeje.has(idx_q):
					continue
				if radio==0.:
					distancia = d
					elegidos.clear()
				elegidos.append(q)
	return elegidos
var superficie: Comarca

func restaurar_region(pos: Vector2i) -> void:
	for lote: MultiMeshInstance3D in regiones.get(pos,[]):
		var mm := lote.multimesh
		var lista: Array = lote.get_meta("original")
		total -= mm.visible_instance_count if mm.visible_instance_count>=0 else mm.instance_count
		var n := 0
		for item: Array in lista:
			var p: Vector3 = item[0].origin
			var idx_p := roundi(p.x)+256+(roundi(p.z)+256)*513
			if exclusion.has(idx_p) or exclusion_pav.has(idx_p) or exclusion_despeje.has(idx_p) or (lote.get_meta("arbol") and talados.has(Vector2(p.x,p.z))):
				continue
			var t: Transform3D = item[0]
			t.origin.y = superficie.altura(p.x,p.z)
			mm.set_instance_transform(n,t)
			mm.set_instance_custom_data(n,item[1])
			n += 1
		mm.visible_instance_count = n
		total += n

func grupo(mesh: ArrayMesh, material: ShaderMaterial, lista: Array, sombra := true) -> void:
	if lista.is_empty():
		return
	lote_generado.emit(lista)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = lista.size()
	for i in lista.size():
		mm.set_instance_transform(i,lista[i][0])
		mm.set_instance_custom_data(i,lista[i][1])
	var lote := MultiMeshInstance3D.new()
	lote.multimesh = mm
	lote.material_override = material
	if not sombra:
		lote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lote)
	lotes.append(lote)
	lote.set_meta("original",lista)
	var indice := arboles.find(mesh)
	lote.set_meta("arbol",indice>=0 and indice%5!=4)
	if not regiones.has(region):
		regiones[region] = []
	regiones[region].append(lote)
	total += lista.size()


func muestra(mapa: Comarca) -> void:
	for i in 4:
		var pos := mapa.lugar(-14+i*9,-6)
		grupo(arboles[i],hojas,[[Transform3D(Basis.IDENTITY,pos),Color.WHITE]])


var bajos: Array[ArrayMesh] = []
var hierbas: Array[ShaderMaterial] = []
var densidad := Vector3.ONE
var calidad := 1
var posiciones := PackedVector3Array()


func limpiar() -> void:
	for lote in lotes:
		lote.free()
	regiones.clear()
	por_region.clear()
	lotes.clear()
	total = 0
	posiciones.clear()


func poblar(mapa: Comarca) -> void:
	superficie = mapa
	limpiar()
	if bajos.is_empty():
		var fabrica := Vivero.new()
		for i in 6:
			bajos.append(fabrica.sotobosque(i))
			var mat := ShaderMaterial.new()
			mat.shader = hojas.shader
			mat.set_shader_parameter("respuesta",[2.1,2.6,1.75,1.4,0.,0.][i])
			hierbas.append(mat)
	for z in range(-256,256,32):
		for x in range(-256,256,32):
			_region(mapa,x,z)
	actualizar_tala(talados.keys())


func _region(mapa: Comarca, x: int,z: int) -> void:
	region = Vector2i(x,z)
	por_region[region] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(x,z,mapa.semilla))
	var listas: Array = []
	for i in 21:
		listas.append([])
	# Separación mínima por competencia, conservando huecos y agrupaciones.
	var raices := PackedVector3Array()
	for i in 145:
		var p := mapa.lugar(x+rng.randf()*32,z+rng.randf()*32)
		var d := mapa.distancia(p.x,p.z)
		if d < 5.25:
			continue
		var masa := mapa.bosque(p.x,p.z)
		var pendiente := absf(mapa.altura(p.x+.8,p.z)-p.y)
		var fertil := clampf(1.1-pendiente-absf(p.y)*.035,.4,1.)
		var arbusto := i>=74
		var prob := (.16+.38*masa if arbusto else masa*.92)*densidad.x*fertil
		if rng.randf()>prob or (not arbusto and d<8.2):
			continue
		var libre := true
		if not arbusto:
			for otro in raices:
				if p.distance_squared_to(otro)<8.0:
					libre = false
					break
		if not libre:
			continue
		var especie := 4
		if not arbusto:
			raices.append(p)
			posiciones.append(p)
			por_region[region].append(Vector2(p.x,p.z))
			var t := rng.randf()
			especie = 0 if t<.46 else (1 if t<.69 else (2 if t<.91 else 3))
		var tono := rng.randf_range(.76,1.06)
		var color := Color(tono*rng.randf_range(.87,1.12),tono,tono*rng.randf_range(.87,1.22))
		var tam := rng.randf_range(.52,1.11) if arbusto else rng.randf_range(.74,1.18)
		var base := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(tam,tam*rng.randf_range(.86,1.23),tam))
		listas[especie+5*rng.randi_range(0,2)].append([Transform3D(base,p),color])
	for i in arboles.size():
		grupo(arboles[i],hojas,listas[i],i%5!=4 or calidad>0)
	rng.seed = hash(Vector3i(z,mapa.semilla,x))
	var escala: float = [.57,1.,1.48][calidad]
	for i in int(520*escala*maxf(densidad.y,densidad.z)):
		var px := x+rng.randf()*32
		var pz := z+rng.randf()*32
		var d := mapa.distancia(px,pz)
		if d<4.19:
			continue
		var verde := mapa.mancha.get_noise_2d(px,pz)
		var agua := mapa.humedad.get_noise_2d(px,pz)
		var flor := mapa.mancha.get_noise_2d(px+75,pz)>.23
		var t := rng.randf()
		var tipo := 0
		if t<.043 and (verde<-.16 or d<6):
			tipo = 4
		elif t<.14 and mapa.bosque(px,pz)>.64:
			tipo = 5 if t<.078 else 3
		elif t<.45 and flor and d>4.6:
			tipo = 2
		elif t<.48 and agua<-.15:
			tipo = 1
		elif verde<-.16 and d>6:
			continue
		if i>=(densidad.z if tipo==2 else densidad.y)*520*escala:
			continue
		var tam := rng.randf_range(.53,1.33)*clampf(.93+verde*.48,.62,1.28)
		var base := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*tam)
		var tono := rng.randf_range(.65,1.04) if tipo!=2 else .97
		listas[tipo+15].append([Transform3D(base,mapa.lugar(px,pz)),Color(tono,tono,tono)])
	for i in 6:
		grupo(bajos[i],hierbas[i],listas[15+i],i==4)


func iluminar(nube: Vector3, dia: float) -> void:
	for mat: ShaderMaterial in [hojas] + hierbas:
		mat.set_shader_parameter("nube_solar", nube)
		mat.set_shader_parameter("claridad_vegetacion", dia)


func soplar(t: float, fuerza: float, direccion: Vector2, rapidez: float) -> void:
	for mat: ShaderMaterial in [hojas]+hierbas:
		mat.set_shader_parameter("reloj",t)
		mat.set_shader_parameter("intensidad",fuerza)
		mat.set_shader_parameter("viento",direccion)
		mat.set_shader_parameter("velocidad",rapidez)

func efectivas() -> PackedVector3Array:
	var visibles := PackedVector3Array()
	for p in posiciones:
		var k := roundi(p.x)+256+(roundi(p.z)+256)*513
		if not exclusion.has(k) and not talados.has(Vector2(p.x,p.z)):
			visibles.append(superficie.lugar(p.x,p.z))
	return visibles
