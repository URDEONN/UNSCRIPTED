extends RefCounted
## Contribuciones dispersas por vértice. Se recalculan desde la altura original.
const Ciudad = preload("res://simulation/urbanismo/ciudad.gd")
const Trazado = preload("res://world/urbanismo/vial_02e/trazado.gd")
const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")
var ciudad: Ciudad
var terreno: Node3D
var bosque: Node3D
var original: PackedFloat32Array
var capas := {}
var capa_terraformacion := {} # k -> Vector4(h_obj, peso, excluir_veg, es_fijo)
var regiones := {}
var tiempos := {"nivelacion_us":0,"via_us":0,"regiones_us":0}
const RADIO_BASE := 3.4 # Coordenada común del borde de calzada en el material.

func _init(c: Ciudad,t: Node3D,b: Node3D) -> void:
	ciudad = c
	terreno = t
	bosque = b
	original = c.mapa.altitudes.duplicate()
	c.cambio.connect(aplicar)
	c.acceso_modificado.connect(reconectar)
	c.acera_modificada.connect(actualizar_acera)

func reconectar(o: Dictionary) -> void:
	aplicar(o,false)
	aplicar(o,true)

func aplicar(o: Dictionary,alta: bool) -> void:
	if o.clase=="solar":
		return
	var inicio := Time.get_ticks_usec()
	var via: bool = o.clase=="via"
	var caja: Rect2 = o.caja if via else Rect2(o.p,Vector2.ZERO).grow(o.tam.length()*.5+19)
	for z in range(maxi(-256,floori(caja.position.y)),mini(256,ceili(caja.end.y))+1):
		for x in range(maxi(-256,floori(caja.position.x)),mini(256,ceili(caja.end.x))+1):
			var p := Vector2(x,z)
			var k := (z+256)*513+x+256
			if alta:
				var capa := Vector4.ZERO # altura, peso, distancia al eje, estación o clase de obra
				if via:
					capa = _capa_via(o, p, k)
					if capa.w < 0.0:
						continue
				else:
					var d := ciudad.distancia(o,p)
					var var_o: int = int(o.get("variante", int(o.id) % 6))
					var acceso: bool = false
					var t_rampa := 0.0
					var h_rampa_fin := float(o.cota)
					if o.via>=0 and ciudad.vias.has(int(o.via)):
						var curva_o: Curve2D = ciudad.vias[int(o.via)].curva
						var puertas_o: Array[Dictionary] = CatEdif.puertas_locales(str(o.tipo), var_o)
						if not puertas_o.is_empty():
							for pt_o: Dictionary in puertas_o:
								var ap_w: Vector2 = CatEdif.local_a_mundo_2d(o, pt_o.pos)
								var fp_w: Vector2 = curva_o.get_closest_point(ap_w)
								var q_p := Geometry2D.get_closest_point_to_segment(p, ap_w, fp_w)
								if p.distance_to(q_p) < 1.35:
									acceso = true
									var l_p := maxf(0.25, ap_w.distance_to(fp_w))
									t_rampa = clampf(ap_w.distance_to(q_p) / l_p, 0.0, 1.0)
									h_rampa_fin = ciudad.mapa._muestra(original, fp_w.x, fp_w.y)
									break
						else:
							var q_p0 := Geometry2D.get_closest_point_to_segment(p, o.acceso, o.frente)
							if p.distance_to(q_p0) < 1.65:
								acceso = true
								var l_p0 := maxf(0.25, (o.acceso as Vector2).distance_to(o.frente as Vector2))
								t_rampa = clampf((o.acceso as Vector2).distance_to(q_p0) / l_p0, 0.0, 1.0)
								h_rampa_fin = ciudad.mapa._muestra(original, o.frente.x, o.frente.y)
					var tiene_g: bool = CatEdif.tiene_garaje(str(o.tipo))
					if o.via>=0 and tiene_g and p.distance_to(Geometry2D.get_closest_point_to_segment(p,o.entrada,o.salida))<2.45:
						var q_e := Geometry2D.get_closest_point_to_segment(p, o.entrada, o.salida)
						acceso = true
						var l_e := maxf(0.25, (o.entrada as Vector2).distance_to(o.salida as Vector2))
						t_rampa = clampf((o.entrada as Vector2).distance_to(q_e) / l_e, 0.0, 1.0)
						h_rampa_fin = ciudad.mapa._muestra(original, o.salida.x, o.salida.y)
					if o.via>=0 and tiene_g and o.clase=="obra" and ciudad.vias.has(int(o.via)):
						if str(o.tipo) == "P10":
							var c_p10: Curve2D = ciudad.vias[int(o.via)].curva
							for lx_p10: float in [-5.6, 5.6]:
								var ap_p10: Vector2 = CatEdif.local_a_mundo_2d(o, Vector2(lx_p10, 6.9))
								var fp_p10: Vector2 = c_p10.get_closest_point(ap_p10)
								var q_p10 := Geometry2D.get_closest_point_to_segment(p, ap_p10, fp_p10)
								if p.distance_to(q_p10) < 2.2:
									acceso = true
									var l_p10 := maxf(0.25, ap_p10.distance_to(fp_p10))
									t_rampa = clampf(ap_p10.distance_to(q_p10) / l_p10, 0.0, 1.0)
									h_rampa_fin = ciudad.mapa._muestra(original, fp_p10.x, fp_p10.y)
									break
						else:
							for pl: Dictionary in Ciudad.plazas_edificio(o,ciudad.vias):
								var q_pl := Geometry2D.get_closest_point_to_segment(p, pl.punto, pl.entrada_calzada)
								if p.distance_to(q_pl) < 2.6:
									acceso = true
									var l_pl := maxf(0.25, (pl.punto as Vector2).distance_to(pl.entrada_calzada as Vector2))
									t_rampa = clampf((pl.punto as Vector2).distance_to(q_pl) / l_pl, 0.0, 1.0)
									h_rampa_fin = ciudad.mapa._muestra(original, pl.entrada_calzada.x, pl.entrada_calzada.y)
									break
					if d>5.5 and not acceso:
						continue
					var local: Vector2 = (p-o.p).rotated(-o.giro)
					# Descanso horizontal bajo el porche y transición hacia el jardín.
					var borde := maxf(absf(local.x)-4.,absf(local.y-o.tam.y*.5)-2.4)
					d = minf(d,borde)
					if d>3 and not acceso:
						continue
					var peso := (1.-smoothstep(1.42,3.,d))*smoothstep(3.5,5.,ciudad.mapa.distancias[k])
					var h_obj: float = o.cota
					var taper_vias := 1.0
					for v_loc: Dictionary in ciudad.vias.values():
						if int(v_loc.id) <= 0:
							continue
						if not (v_loc.caja as Rect2).grow(6.0).has_point(p):
							continue
						var d_via_loc: float = p.distance_to(v_loc.curva.get_closest_point(p))
						var r_prot: float = float(v_loc.calzada) * 0.5 + 0.45
						taper_vias = minf(taper_vias, smoothstep(r_prot, r_prot + 2.2, d_via_loc))
					peso *= taper_vias
					if acceso and d > 0.2:
						h_obj = lerpf(float(o.cota), h_rampa_fin, smoothstep(0.0, 1.0, t_rampa))
						var w_acc := 0.85 * smoothstep(3.5, 5.0, ciudad.mapa.distancias[k]) * taper_vias
						peso = maxf(peso, w_acc)
					capa = Vector4(h_obj,peso,8,-1 if d<2.8 or acceso else -2)
				if not capas.has(k):
					capas[k] = {}
				capas[k][o.id] = capa
			elif capas.has(k) and capas[k].has(o.id):
				capas[k].erase(o.id)
			else:
				continue
			_combinar(k)
			_marcar(x, z)

	tiempos["via_us" if via else "nivelacion_us"] += Time.get_ticks_usec()-inicio

func aplicar_terraformacion_vertices(vertices: Dictionary) -> void:
	var inicio := Time.get_ticks_usec()
	for k: int in vertices:
		var v: Vector4 = vertices[k]
		if v.y > 0.001 or v.z > 0.5 or v.w > 0.5:
			capa_terraformacion[k] = v
		else:
			capa_terraformacion.erase(k)
		var z := floori(float(k) / 513.0) - 256
		var x := (k % 513) - 256
		_combinar(k)
		_marcar(x, z)
	refrescar()
	tiempos["nivelacion_us"] += Time.get_ticks_usec() - inicio


func _capa_via(via: Dictionary, p: Vector2, k: int) -> Vector4:
	var c: Curve2D = via.curva
	var s := c.get_closest_offset(p)
	var d := p.distance_to(c.sample_baked(s))
	var limite := maxf(7.0, float(via.calzada) * 0.5 + 4.1)
	if d > limite:
		return Vector4(0.0, 0.0, 0.0, -3.0)
	var h := 0.0
	for i: int in [-4, -2, 0, 2, 4]:
		var q := c.sample_baked(s + i * float(Ciudad.PERFILES[via.tipo][2]) * 0.5)
		h += ciudad.mapa._muestra(original, q.x, q.y) * 0.2
	var peso := (1.0 - smoothstep(float(via.calzada) * 0.5 + 0.2, limite, d)) * smoothstep(3.0, 8.0, ciudad.mapa.distancias[k])
	return Vector4(h, peso, d, s)


func altura_previa(via: Dictionary) -> Callable:
	var caja: Rect2 = via.caja
	var inferior := caja.position.floor()
	var superior := caja.end.ceil()
	var memoria := {}
	return func(p: Vector2) -> float:
		if not Rect2(inferior - Vector2.ONE, superior - inferior + Vector2.ONE * 2.0).has_point(p):
			return ciudad.altura(p)
		var q := p.clamp(Vector2(-256, -256), Vector2(255.999, 255.999))
		var celda := Vector2i(q.floor())
		var f := q - Vector2(celda)
		var a := _altura_vertice_previa(celda, via, memoria)
		var b := _altura_vertice_previa(celda + Vector2i.RIGHT, via, memoria)
		var c := _altura_vertice_previa(celda + Vector2i.DOWN, via, memoria)
		if f.x + f.y <= 1.0:
			return a + (b - a) * f.x + (c - a) * f.y
		var d := _altura_vertice_previa(celda + Vector2i.ONE, via, memoria)
		return d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y)


func _altura_vertice_previa(p: Vector2i, via: Dictionary, memoria: Dictionary) -> float:
	var k := (p.y + 256) * 513 + p.x + 256
	if memoria.has(k):
		return memoria[k]
	var peso := 0.0
	var suma := 0.0
	var apoyo := INF
	var aportes: Dictionary = capas.get(k, {})
	for id: int in aportes:
		if id == int(via.id):
			continue
		var parte: Vector4 = aportes[id]
		if parte.w == -1.0 and parte.y > 0.999:
			apoyo = parte.x
		peso += parte.y
		suma += parte.x * parte.y
	if is_finite(apoyo):
		memoria[k] = apoyo
		return apoyo
	var candidato := _capa_via(via, Vector2(p), k)
	peso += candidato.y
	suma += candidato.x * candidato.y
	var h := lerpf(original[k], suma / peso, minf(peso, 1.0)) if peso > 0.0 else original[k]
	memoria[k] = h
	return h


func actualizar_acera(via: Dictionary) -> void:
	var caja: Rect2 = via.caja
	for z in range(maxi(-256, floori(caja.position.y)), mini(256, ceili(caja.end.y)) + 1):
		for x in range(maxi(-256, floori(caja.position.x)), mini(256, ceili(caja.end.x)) + 1):
			var k := (z + 256) * 513 + x + 256
			if capas.has(k) and capas[k].has(via.id):
				_combinar(k)
				_marcar(x, z)


func _marcar(x: int, z: int) -> void:
	terreno.marcar(x, z)
	for dz: int in [-1, 1]:
		for dx: int in [-1, 1]:
			var r := Vector2i(clampi(x + dx, -256, 255), clampi(z + dz, -256, 255))
			regiones[Vector2i(floori(r.x / 32.0) * 32, floori(r.y / 32.0) * 32)] = true


func _combinar(k: int) -> void:
	var h := original[k]
	var peso := 0.
	var suma := 0.
	var perfil := Vector2(8,8)
	var ruta := 8.
	var berma := 0.
	var vereda := 0.
	var tierra_unica := 0.
	var limite_acera := 8.
	var calzadas := 0
	var apoyo := INF
	var p := Vector2((k%513)-256,floori(k/513.)-256)
	var marca := Vector4.ZERO
	bosque.exclusion.erase(k)
	for id: int in capas.get(k, {}):
		var capa: Vector4 = capas[k][id]
		peso += capa.y
		suma += capa.x*capa.y
		if capa.w<0:
			if capa.w==-1:
				bosque.exclusion[k] = true
				if capa.y>.999:
					apoyo = capa.x
			continue
		if not ciudad.vias.has(id):
			continue
		var v: Dictionary = ciudad.vias[id]
		var d: float = capa.z+RADIO_BASE-v.calzada*.5
		if capa.z<v.ancho*.5+.8:
			calzadas += 1
		var acera: Dictionary = v.acera_cfg
		var margen := float(v.calzada) * 0.5 + float(v.berma) + 0.55
		if acera.lado != "ninguno" and capa.z <= margen + float(acera.ancho) + Trazado.FRANJA:
			var eje: Curve2D = v.curva
			var estacion := capa.w
			var centro := eje.sample_baked(estacion)
			var tangente := eje.sample_baked(estacion - 0.35).direction_to(eje.sample_baked(estacion + 0.35))
			var lado := 1.0 if tangente.cross(p - centro) >= 0.0 else -1.0
			margen = maxf(margen, float(v.calzada) * 0.5 + Trazado.ancho_efectivo(v, acera, lado) + 0.40)
		if capa.z < margen:
			bosque.exclusion[k] = true
		if v.tipo=="Calle":
			# Una solera elevada oculta la transici?n subm?trica del asfalto
			# interpolado sobre la cuadr?cula del terreno.
			if str(acera.get("lado", "ninguno")) != "ninguno":
				d -= 0.14
			# Unión suave de calzadas de distinto ancho.
			const RADIO := 1.65
			var mezcla := maxf(0,RADIO-absf(perfil.x-d))
			perfil.x = minf(perfil.x,d)-mezcla*mezcla/(4*RADIO)
		else:
			# La distancia radial al extremo no debe abrir la vereda opuesta.
			# Al salir del intervalo se suma la proyección más allá de la boca.
			var extra := 0.
			if capa.w<.01 or capa.w>v.largo-.01:
				var q: Vector2 = v.curva.sample_baked(capa.w)
				var eje := q.direction_to(v.curva.sample_baked(.5 if capa.w<.01 else v.largo-.5))
				extra = maxf(0.,(q-p).dot(eje))
			limite_acera = minf(limite_acera,d+extra)
			if v.tipo=="Tierra" and d<perfil.y:
				perfil.y = d
				tierra_unica = float(v.carriles==1)
			elif v.tipo=="Ruta" and d<ruta:
				ruta = d
				berma = v.berma
		if calzadas==1 and capa.z<v.ancho*.5+.8 and v.tipo=="Ruta":
			marca = _pintura(v,p,capa.w)
	if peso>0:
		h = lerpf(h,suma/peso,minf(1,peso))
	if calzadas==0 and capa_terraformacion.has(k):
		var tf: Vector4 = capa_terraformacion[k]
		var w_tf := tf.y * smoothstep(3.5, 5.5, ciudad.mapa.distancias[k])
		if w_tf > 0.0:
			h = lerpf(h, tf.x, minf(1.0, w_tf))
			if tf.w > 0.5 and w_tf > 0.999:
				apoyo = tf.x
		if tf.z > 0.5:
			bosque.exclusion[k] = true
	if calzadas==1 and marca.w>0. and ciudad.mapa.distancias[k]>5.:
		terreno.pintura[k] = marca
	else:
		terreno.pintura.erase(k)
	ciudad.mapa.altitudes[k] = apoyo if is_finite(apoyo) else h
	if perfil.x<8 or perfil.y<8 or ruta<8:
		terreno.urbana[k] = perfil
		terreno.rutas[k] = Vector4(ruta,berma,vereda*smoothstep(3.5,5.55,limite_acera),tierra_unica)
	else:
		terreno.rutas.erase(k)
		terreno.urbana.erase(k)
	if capas.has(k) and capas[k].is_empty():
		capas.erase(k)

func _pintura(v: Dictionary,p: Vector2,s: float) -> Vector4:
	if s<2.5 or s>v.largo-2.5:
		return Vector4.ZERO
	var c: Curve2D = v.curva
	var avance := c.sample_baked(s-.4).direction_to(c.sample_baked(s+.4))
	var lateral := avance.cross(p-c.sample_baked(s))
	# Coordenada continua a lo largo de la curva. El shader repite cada 32 m.
	var fase: float = (s-v.largo*.5)*(-1 if v.inversa else 1)
	if floori(maxf(0.,v.largo-16.)/32.)%2:
		fase += 16.
	var pista: float = v.laterales[0] if v.perfil in ["par","unica"] else -1.
	return Vector4(lateral,fase,pista,1.)

func refrescar() -> void:
	var inicio := Time.get_ticks_usec()
	terreno.refrescar(ciudad.mapa)
	for pos: Vector2i in regiones:
		bosque.restaurar_region(pos)
	regiones.clear()
	tiempos.regiones_us += Time.get_ticks_usec()-inicio
