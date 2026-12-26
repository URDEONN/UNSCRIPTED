extends Node3D

const Comarca = preload("res://world/generation/comarca.gd")
const PASO := 64
const PAV_RES := 1024 # 0.5 m/texel sobre 512x512 m ([-256, 256])
const PAV_IDS := {"asfalto": 1, "hormigon": 2, "adoquin": 3, "maicillo": 4, "tierra": 5, "cesped": 6}
var material := ShaderMaterial.new()
var _pav_id_bytes := PackedByteArray()
var _pav_peso_bytes := PackedByteArray()
var _pav_id_img: Image
var _pav_peso_img: Image
var _pav_id_tex: ImageTexture
var _pav_peso_tex: ImageTexture
var _trazos_activos: Array[Dictionary] = []
var _pav_usar := false
var _pav_sig_cache := ""
var _pav_rev_cache := -1
var _pav_tex_sucia := false
var _pav_grid := PackedByteArray()
const MAX_TRAZOS_ACTIVOS := 256

func _init() -> void:
	_pav_id_bytes.resize(PAV_RES * PAV_RES)
	_pav_id_bytes.fill(0)
	_pav_peso_bytes.resize(PAV_RES * PAV_RES * 2)
	_pav_peso_bytes.fill(0)
	_pav_grid.resize(512 * 512)
	_pav_grid.fill(0)
	_pav_id_img = Image.create_from_data(PAV_RES, PAV_RES, false, Image.FORMAT_R8, _pav_id_bytes)
	_pav_peso_img = Image.create_from_data(PAV_RES, PAV_RES, false, Image.FORMAT_RG8, _pav_peso_bytes)
	_pav_id_tex = ImageTexture.create_from_image(_pav_id_img)
	_pav_peso_tex = ImageTexture.create_from_image(_pav_peso_img)

func _subir_pav_texturas() -> void:
	_pav_tex_sucia = false
	_pav_id_img.set_data(PAV_RES, PAV_RES, false, Image.FORMAT_R8, _pav_id_bytes)
	_pav_peso_img.set_data(PAV_RES, PAV_RES, false, Image.FORMAT_RG8, _pav_peso_bytes)
	_pav_id_tex.update(_pav_id_img)
	_pav_peso_tex.update(_pav_peso_img)
	material.set_shader_parameter("pavimento_mapa", _pav_id_tex)
	material.set_shader_parameter("pavimento_peso", _pav_peso_tex)
	material.set_shader_parameter("usar_pavimento", _pav_usar)

func subir_pav_si_sucio() -> void:
	if _pav_tex_sucia:
		_subir_pav_texturas()

func _es_organico(pid: int) -> bool:
	return pid == 5 or pid == 6

func _firma_pavimentos(pavs: Dictionary) -> String:
	var n := pavs.size()
	if n == 0:
		return "0"
	var h := n * 1000003
	var muestras := 0
	for kv: Variant in pavs:
		var k: Vector2i = kv
		h = ((h * 131) ^ (k.x * 73856093) ^ (k.y * 19349663) ^ str(pavs[k]).hash()) & 0x7fffffff
		muestras += 1
		if muestras >= 64:
			break
	return "%d:%d:%d" % [n, h, _trazos_activos.size()]

## Compatibilidad total con el diccionario legacy de celdas discretas de 1 m.
## Rasteriza en O(|pavs|) sobre 1024x1024 (sin escanear jamás el millón de texeles).
func actualizar_pavimentos(pavs: Dictionary, forzar := false) -> void:
	var sig := _firma_pavimentos(pavs)
	if not forzar and sig == _pav_sig_cache:
		return
	_pav_sig_cache = sig
	_pav_id_bytes.fill(0)
	_pav_peso_bytes.fill(0)
	_pav_grid.fill(0)
	var celdas: Array[Vector2i] = []
	for kv: Variant in pavs:
		var k: Vector2i = kv
		if k.x < -256 or k.x > 255 or k.y < -256 or k.y > 255:
			continue
		var pid: int = int(PAV_IDS.get(str(pavs[k]), 0))
		if pid <= 0:
			continue
		_pav_grid[(k.y + 256) * 512 + (k.x + 256)] = pid
		celdas.append(k)
	var alguno := not celdas.is_empty()
	if alguno:
		for k: Vector2i in celdas:
			var gx := k.x + 256
			var gz := k.y + 256
			var pid_c := _pav_grid[gz * 512 + gx]
			var pid_byte := pid_c * 32
			var dur_byte := int(round((0.30 if _es_organico(pid_c) else 0.68) * 255.0))
			var tx0 := gx << 1
			var tz0 := gz << 1
			# 2x2 texeles interiores de la celda (0.5 m/texel).
			for dz in 2:
				var tz := tz0 + dz
				var row_off := tz * PAV_RES
				var nz := clampi(gz + (1 if dz == 1 else -1), 0, 511)
				for dx in 2:
					var tx := tx0 + dx
					var idx := row_off + tx
					var nx := clampi(gx + (1 if dx == 1 else -1), 0, 511)
					var vec := 0
					if _pav_grid[gz * 512 + nx] > 0: vec += 1
					if _pav_grid[nz * 512 + gx] > 0: vec += 1
					if _pav_grid[nz * 512 + nx] > 0: vec += 1
					var w_byte := 255 if vec >= 2 else (218 if vec == 1 else 172)
					_pav_id_bytes[idx] = pid_byte
					_pav_peso_bytes[idx * 2] = w_byte
					_pav_peso_bytes[idx * 2 + 1] = dur_byte
			# Borde exterior suave de 1 texel (0.5 m) alrededor de la celda si está vacío.
			for oz in range(-1, 3):
				var tz_e := tz0 + oz
				if tz_e < 0 or tz_e >= PAV_RES:
					continue
				var row_e := tz_e * PAV_RES
				for ox in range(-1, 3):
					if ox >= 0 and ox < 2 and oz >= 0 and oz < 2:
						continue
					var tx_e := tx0 + ox
					if tx_e < 0 or tx_e >= PAV_RES:
						continue
					var idx_e := row_e + tx_e
					if _pav_id_bytes[idx_e] != 0:
						continue
					var es_esquina := (ox < 0 or ox > 1) and (oz < 0 or oz > 1)
					_pav_id_bytes[idx_e] = pid_byte
					_pav_peso_bytes[idx_e * 2] = 64 if es_esquina else 112
					_pav_peso_bytes[idx_e * 2 + 1] = dur_byte
	_pav_usar = alguno
	# Reaplicar trazos vectoriales V2 activos encima del respaldo discreto.
	for tr: Dictionary in _trazos_activos:
		if _rasterizar_trazo(tr):
			_pav_usar = true
	_subir_pav_texturas()

func limpiar_trazos_pavimento() -> void:
	_trazos_activos.clear()
	_pav_sig_cache = ""

func reconstruir_trazos(pavs_legacy: Dictionary, trazos: Array) -> void:
	_trazos_activos.clear()
	for tr: Variant in trazos:
		if tr is Dictionary:
			_trazos_activos.append((tr as Dictionary).duplicate(true))
	actualizar_pavimentos(pavs_legacy, true)

## Aplica un único trazo vectorial SDF sobre la máscara regional sin reconstruir mallas.
## Con subir_ahora=false, se difiere la subida GPU hasta subir_pav_si_sucio() (1 vez por fotograma).
func aplicar_trazo_pavimento(trazo: Dictionary, subir_ahora := true) -> void:
	_trazos_activos.append(trazo.duplicate(true))
	if _trazos_activos.size() > MAX_TRAZOS_ACTIVOS:
		_trazos_activos.pop_front()
	if _rasterizar_trazo(trazo):
		_pav_usar = true
	_pav_tex_sucia = true
	if subir_ahora:
		_subir_pav_texturas()

func _dist_punto_poligono(pt: Vector2, poli: PackedVector2Array) -> float:
	var n := poli.size()
	if n < 3:
		return INF
	var min_d := INF
	for i in n:
		var a := poli[i]
		var b := poli[(i + 1) % n]
		var q := Geometry2D.get_closest_point_to_segment(pt, a, b)
		min_d = minf(min_d, pt.distance_to(q))
	return -min_d if Geometry2D.is_point_in_polygon(pt, poli) else min_d

func _dentro_recorte(pt: Vector2, recortes: Array) -> bool:
	for rc: Variant in recortes:
		if rc is Dictionary:
			var rcd: Dictionary = rc
			var loc: Vector2 = (pt - (rcd.p as Vector2)).rotated(-float(rcd.giro)).abs()
			var half: Vector2 = (rcd.tam as Vector2) * 0.5 + Vector2.ONE * 0.15
			if loc.x <= half.x and loc.y <= half.y:
				return true
	return false

func _rasterizar_trazo(trazo: Dictionary) -> bool:
	var op := str(trazo.get("op", "pintar"))
	var borrar := op == "borrar"
	var tipo_p := str(trazo.get("tipo", ""))
	var pid := int(PAV_IDS.get(tipo_p, 0))
	if not borrar and pid <= 0:
		return false
	var forma := str(trazo.get("forma", "circulo"))
	var centro: Vector2 = trazo.get("centro", Vector2.ZERO)
	var radio: float = clampf(float(trazo.get("radio", 3.0)), 0.5, 48.0)
	var radio_z: float = clampf(float(trazo.get("radio_z", radio)), 0.5, 48.0)
	var giro: float = float(trazo.get("giro", 0.0))
	var dureza: float = clampf(float(trazo.get("dureza", 0.85)), 0.0, 1.0)
	var poli: PackedVector2Array = trazo.get("puntos", PackedVector2Array())
	var recortes: Array = trazo.get("recortes", [])
	var feather: float = lerpf(2.0, 0.62, dureza)
	var pad := feather + 0.6
	var box_min := Vector2.ZERO
	var box_max := Vector2.ZERO
	if forma in ["poligono", "relleno"] and poli.size() >= 3:
		box_min = poli[0]
		box_max = poli[0]
		for pv: Vector2 in poli:
			box_min.x = minf(box_min.x, pv.x)
			box_min.y = minf(box_min.y, pv.y)
			box_max.x = maxf(box_max.x, pv.x)
			box_max.y = maxf(box_max.y, pv.y)
		box_min -= Vector2.ONE * pad
		box_max += Vector2.ONE * pad
	else:
		var r_ext := maxf(radio, radio_z) * (1.45 if forma == "cuadrado" else 1.0) + pad
		box_min = centro - Vector2.ONE * r_ext
		box_max = centro + Vector2.ONE * r_ext
	var tx0 := clampi(floori((box_min.x + 256.0) * 2.0), 0, PAV_RES - 1)
	var tx1 := clampi(ceili((box_max.x + 256.0) * 2.0), 0, PAV_RES - 1)
	var tz0 := clampi(floori((box_min.y + 256.0) * 2.0), 0, PAV_RES - 1)
	var tz1 := clampi(ceili((box_max.y + 256.0) * 2.0), 0, PAV_RES - 1)
	var escrito := false
	var dur_byte := int(round(dureza * 255.0))
	for tz in range(tz0, tz1 + 1):
		var wz := -256.0 + (float(tz) + 0.5) * 0.5
		var row_off := tz * PAV_RES
		for tx in range(tx0, tx1 + 1):
			var wx := -256.0 + (float(tx) + 0.5) * 0.5
			var pt := Vector2(wx, wz)
			if not recortes.is_empty() and _dentro_recorte(pt, recortes):
				continue
			var sd := 999.0
			if forma == "circulo":
				sd = pt.distance_to(centro) - radio
			elif forma == "cuadrado":
				var q := (pt - centro).rotated(-giro).abs() - Vector2(radio, radio_z)
				sd = Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)
			elif forma in ["poligono", "relleno"] and poli.size() >= 3:
				sd = _dist_punto_poligono(pt, poli)
			else:
				sd = pt.distance_to(centro) - radio
			if sd > feather:
				continue
			var w := clampf(0.5 - sd / feather, 0.0, 1.0)
			if w <= 0.004:
				continue
			var idx := row_off + tx
			var p_idx := idx * 2
			if borrar:
				var prev_w := float(_pav_peso_bytes[p_idx]) / 255.0
				var nw := prev_w * (1.0 - w)
				_pav_peso_bytes[p_idx] = int(round(nw * 255.0))
				if nw < 0.02:
					_pav_id_bytes[idx] = 0
					_pav_peso_bytes[p_idx] = 0
			else:
				var w_byte := int(round(w * 255.0))
				var prev_byte := int(_pav_peso_bytes[p_idx])
				var prev_id := int(_pav_id_bytes[idx])
				var nuevo_id := pid * 32
				# Sobrescribir limpiamente al pintar otro material con cobertura suficiente.
				if prev_id == 0 or prev_id == nuevo_id:
					_pav_id_bytes[idx] = nuevo_id
					_pav_peso_bytes[p_idx + 1] = dur_byte
					_pav_peso_bytes[p_idx] = maxi(prev_byte, w_byte)
				elif w_byte >= 96 or w_byte >= prev_byte:
					_pav_id_bytes[idx] = nuevo_id
					_pav_peso_bytes[p_idx + 1] = dur_byte
					_pav_peso_bytes[p_idx] = w_byte
				escrito = true
	return escrito


var urbana := {}
var pintura := {}
var rutas := {}
const FORMATO := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const NATURAL := Vector4(8.,0.,0.,0.)
var piezas := {}
var superficies := {}
var rural := PackedVector2Array()
var pendientes := {}
var indices := PackedInt32Array()
var periodo: float

func marcar(x: int,z: int) -> void:
	# Ambos lados comparten los vértices del límite y necesitan su normal vecina.
	for a in range(maxi(-4,floori((x-2)/64.)),mini(3,floori((x+1)/64.))+1):
		for b in range(maxi(-4,floori((z-2)/64.)),mini(3,floori((z+1)/64.))+1):
			var key := Vector2i(a,b)*PASO
			var zona := Rect2i(x-1,z-1,3,3)
			pendientes[key] = pendientes[key].merge(zona) if pendientes.has(key) else zona

func refrescar(mapa: Comarca) -> void:
	for pos: Vector2i in pendientes:
		var rect: Rect2i = pendientes[pos].intersection(Rect2i(pos,Vector2i.ONE*(PASO+1)))
		var datos: Array = superficies[pos]
		var puntos: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
		var normales: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
		var ruta: PackedFloat32Array = datos[Mesh.ARRAY_CUSTOM0]
		var marcas: PackedFloat32Array = datos[Mesh.ARRAY_CUSTOM1]
		var perfil: PackedVector2Array = datos[Mesh.ARRAY_TEX_UV2]
		var h := mapa.altitudes
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var k := (z+256)*513+x+256
				var i := (z-pos.y)*(PASO+1)+x-pos.x
				puntos[i].y = h[k]
				var dx := h[k-int(x>-256)]-h[k+int(x<256)]
				var dz := h[k-513*int(z>-256)]-h[k+513*int(z<256)]
				normales[i] = Vector3(dx,2,dz).normalized()
				perfil[i] = urbana.get(k,Vector2(8,8))
				var seccion: Vector4 = rutas.get(k,NATURAL)
				var pintura_vial: Vector4 = pintura.get(k,Vector4.ZERO)
				for j in 4:
					ruta[4*i+j] = seccion[j]
					marcas[4*i+j] = pintura_vial[j]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,datos,[],{},FORMATO)
		piezas[pos].mesh = m
	pendientes.clear()

func construir(mapa: Comarca) -> void:
	material.shader = preload("res://rendering/shaders/suelo.gdshader")
	material.set_shader_parameter("pavimento_mapa", _pav_id_tex)
	material.set_shader_parameter("pavimento_peso", _pav_peso_tex)
	material.set_shader_parameter("usar_pavimento", false)
	indices.clear()
	rural.resize(mapa.altitudes.size())
	for j in PASO:
		for i in PASO:
			var a := j*(PASO+1)+i
			var b := a+PASO+1
			indices.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1]))
	periodo = mapa.longitud/roundf(mapa.longitud/6.2)
	for z in range(-256,256,PASO):
		for x in range(-256,256,PASO):
			_parcela(mapa,x,z)


func _parcela(mapa: Comarca, ox: int, oz: int) -> void:
	var puntos := PackedVector3Array()
	var normales := PackedVector3Array()
	var datos := PackedColorArray()
	var perfil := PackedVector2Array()
	var via := PackedVector2Array()
	var ruta := PackedFloat32Array()
	var marcas := PackedFloat32Array()
	marcas.resize((PASO+1)*(PASO+1)*4)
	var h := mapa.altitudes
	for z in range(oz,oz+PASO+1):
		for x in range(ox,ox+PASO+1):
			var k := (z+256)*513+x+256
			perfil.append(urbana.get(k,Vector2(8,8)))
			puntos.append(Vector3(x,h[k],z))
			var dx := h[k-int(x>-256)]-h[k+int(x<256)]
			var dz := h[k-513*int(z>-256)]-h[k+513*int(z<256)]
			normales.append(Vector3(dx,2,dz).normalized())
			var dir := mapa.eje(mapa.estaciones[k]+0.8)-mapa.eje(mapa.estaciones[k]-0.8)
			var lado := (Vector3(x,0,z)-mapa.eje(mapa.estaciones[k])).dot(dir.cross(Vector3.UP))
			var fase := TAU*mapa.estaciones[k]/periodo
			rural[k] = Vector2(mapa.distancias[k]*signf(lado),cos(fase))
			via.append(rural[k])
			ruta.append(NATURAL.x)
			ruta.append(NATURAL.y)
			ruta.append(NATURAL.z)
			ruta.append(NATURAL.w)
			datos.append(Color(mapa.bosque(x,z),0.5+0.5*mapa.humedad.get_noise_2d(x,z),
				0.5+0.5*mapa.mancha.get_noise_2d(x,z), minf(1.0,mapa.distancias[k]/10.0)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = puntos
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_COLOR] = datos
	arrays[Mesh.ARRAY_TEX_UV] = via
	arrays[Mesh.ARRAY_TEX_UV2] = perfil
	arrays[Mesh.ARRAY_CUSTOM0] = ruta
	arrays[Mesh.ARRAY_CUSTOM1] = marcas
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FORMATO)
	var pos := Vector2i(ox,oz)
	superficies[pos] = arrays
	var trozo := MeshInstance3D.new()
	trozo.mesh = m
	trozo.material_override = material
	trozo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trozo)
	piezas[pos] = trozo
