extends RefCounted
## Animación procedural de humanos V1.
##
## Modelo Godot 4.8: la pose de cada hueso es un transform LOCAL ABSOLUTO
## en el espacio del hueso padre; `rest` es la pose inicial. Por tanto cada
## cuadro se calcula  pose = rest * offset, donde `offset` es la rotación/
## traslación de la animación en ejes LOCALES del hueso:
##   - Extremidades: +Y apunta hacia la articulación hija (hacia abajo en
##     reposo); rotación local X positiva balancea la extremidad hacia
##     adelante (-Z mundo).
##   - Columna/pecho/cabeza: +Y apunta arriba; rotación local X positiva
##     echa el torso hacia atrás.
##   - Cadera (raíz): su offset también puede trasladar la pose (sentarse,
##     caer) porque su padre es el espacio del esqueleto.

const LADOS := ["izq", "der"]


static func tiene_apoyo(accion: StringName) -> bool:
	return accion in [&"quieto", &"caminar", &"correr", &"esperar", &"observar"]


## Distancia entre dos apoyos consecutivos, escalada por la estatura.
static func longitud_paso(vel: float, correr: float, altura: float) -> float:
	var marcha := 0.62 * pow(clampf(vel / 2.05, 0.0, 1.0), 0.55)
	var carrera := lerpf(0.68, 1.08, smoothstep(2.05, 4.2, vel))
	return lerpf(marcha, carrera, correr) * altura / 1.75


## El mismo ciclo, en vueltas, alimenta ambos lados con media vuelta de desfase.
## La fase procede de la distancia realmente recorrida en la simulaci?n.
static func aplicar(skel: Skeleton3D, esq: Dictionary, perfil: Dictionary,
		accion: StringName, fase: float, t: float, vel: float, correr: float,
		pendiente: float, origen_transicion: Array[Transform3D], mezcla: float) -> void:
	var offs := {}
	var pos := {}
	var poses_piernas := {}
	if tiene_apoyo(accion):
		_reposo(offs, t)
		_gesto_de_reposo(offs, perfil)
		if accion == &"esperar" or accion == &"observar":
			_esperar(offs, t)
		var altura: float = esq.H
		var paso := longitud_paso(vel, correr, altura)
		var marcha := smoothstep(0.04, 0.85, vel)
		_tren_superior(offs, fase, marcha, correr, t)
		_piernas(poses_piernas, offs, esq, fase, paso, marcha, correr, pendiente)
	else:
		match accion:
			&"panico":
				_panico(offs, pos, t)
			&"sentado":
				_sentado(offs, pos, perfil, false)
			&"conducir":
				_sentado(offs, pos, perfil, true)
			&"caido":
				_caido(offs, pos)
	var huesos: Dictionary = esq.huesos
	for nombre: String in huesos:
		var idx: int = huesos[nombre]
		var pose: Transform3D
		if poses_piernas.has(nombre):
			pose = poses_piernas[nombre]
		else:
			var e: Vector3 = offs.get(nombre, Vector3.ZERO)
			var off := Transform3D(Basis.from_euler(e), pos.get(nombre, Vector3.ZERO))
			pose = skel.get_bone_rest(idx) * off
		if mezcla < 1.0 and idx < origen_transicion.size():
			pose = origen_transicion[idx].interpolate_with(pose, mezcla)
		skel.set_bone_pose(idx, pose)


static func _q(offs: Dictionary, nombre: String, rx: float, ry: float, rz: float) -> void:
	offs[nombre] = Vector3(rx, ry, rz)


static func _reposo(offs: Dictionary, t: float) -> void:
	# Respiración sutil: pecho y cabeza, balanceo lento de peso en cadera.
	var resp := sin(t * 1.7)
	var peso := sin(t * 0.45)
	_q(offs, "pecho", 0.0, 0.0, resp * 0.015)
	_q(offs, "cabeza", sin(t * 0.6) * 0.04, sin(t * 0.23) * 0.12, 0.0)
	_q(offs, "cadera", 0.0, 0.0, peso * 0.025)


static func _gesto_de_reposo(offs: Dictionary, perfil: Dictionary) -> void:
	var acc: Array = perfil.get("accesorios", [])
	if acc.has("mochila_negra") or acc.has("mochila_color"):
		for lado in ["izq", "der"]:
			var signo := 1.0 if lado == "izq" else -1.0
			_q(offs, "brazo_" + lado, -0.22, 0.0, -signo * 0.08)
			_q(offs, "antebrazo_" + lado, 2.15, 0.0, signo * 0.46)
	elif acc.has("bolso_beige"):
		_q(offs, "brazo_izq", -0.20, 0.0, -0.08)
		_q(offs, "antebrazo_izq", 2.08, 0.0, 0.32)
		_q(offs, "brazo_der", 0.02, 0.0, -0.17)
	elif perfil.get("postura") == "mayor":
		_q(offs, "pecho", -0.055, 0.0, 0.018)
	elif perfil.get("arquetipo") == "H05":
		for lado in ["izq", "der"]:
			var signo := 1.0 if lado == "izq" else -1.0
			_q(offs, "brazo_" + lado, -0.20, 0.0, -signo * 0.10)
			_q(offs, "antebrazo_" + lado, 0.45, 0.0, signo * 0.41)


static func _tren_superior(offs: Dictionary, fase: float, marcha: float, correr: float, t: float) -> void:
	if marcha <= 0.0:
		return
	var angulo := TAU * fase
	var paso := cos(angulo)
	var incline := lerpf(0.045, 0.14, correr)
	for lado in LADOS:
		var signo := 1.0 if lado == "izq" else -1.0
		# Al principio del apoyo la pierna va delante y el brazo contrario compensa.
		var brazo := Vector3(-paso * signo * lerpf(0.28, 0.43, correr), 0.0, -signo * 0.08)
		var antebrazo := Vector3(0.18 + correr * 0.58 - paso * signo * 0.10, 0.0, 0.0)
		_mezclar_rotacion(offs, "brazo_" + lado, brazo, marcha)
		_mezclar_rotacion(offs, "antebrazo_" + lado, antebrazo, marcha)
	_mezclar_rotacion(offs, "cadera", Vector3(0.0, paso * 0.045, sin(angulo) * 0.024), marcha)
	_mezclar_rotacion(offs, "columna", Vector3(-incline * 0.45, paso * 0.033, 0.0), marcha)
	_mezclar_rotacion(offs, "pecho", Vector3(-incline, -paso * 0.08, -sin(angulo) * 0.023), marcha)
	_mezclar_rotacion(offs, "cabeza", Vector3(incline * 0.8, sin(t * 0.48) * 0.055, 0.0), marcha)


static func _mezclar_rotacion(offs: Dictionary, nombre: String, objetivo: Vector3, mezcla: float) -> void:
	var inicial: Vector3 = offs.get(nombre, Vector3.ZERO)
	offs[nombre] = inicial.lerp(objetivo, mezcla)


## Fase de apoyo lineal en coordenadas del modelo. Su derivada cancela la
## traslaci?n del cuerpo durante marcha recta uniforme. Vuelo c?bico con
## tangentes de enlace para que el pie desacelere antes de cambiar de direcci?n.
static func _trayectoria_pie(fase: float, paso: float, apoyo: float, despeje: float) -> Vector2:
	var alcance := paso * apoyo
	if fase <= apoyo:
		return Vector2(lerpf(-alcance, alcance, fase / apoyo), 0.0)
	var u := (fase - apoyo) / (1.0 - apoyo)
	var tangente := 2.0 * paso * (1.0 - apoyo)
	var z := lerpf(alcance, -alcance, smoothstep(0.0, 1.0, u)) + tangente * u * (1.0 - u) * (1.0 - 2.0 * u)
	var y := despeje * pow(sin(PI * u), 2.0)
	return Vector2(z, y)


static func _piernas(poses: Dictionary, offs: Dictionary, esq: Dictionary, fase: float,
		paso: float, marcha: float, correr: float, pendiente: float) -> void:
	var global_rest: Dictionary = esq.global
	var altura: float = esq.H
	var cadera: Transform3D = global_rest.cadera
	var origen_cadera := cadera.origin
	var giro: Vector3 = offs.cadera
	cadera.basis *= Basis.from_euler(giro)
	var apoyo := lerpf(0.64, 0.42, correr)
	var despeje := lerpf(0.065, 0.16, correr) * altura / 1.75 * marcha
	var inclinacion := -atan(pendiente)
	var correccion_suela := sqrt(1.0 + pendiente * pendiente)
	var tobillos: Array[Vector3] = []
	var cota_cadera := cadera.origin.y + 0.008 * marcha * sin(TAU * fase * 2.0)
	for i in LADOS.size():
		var lado: String = LADOS[i]
		var muslo: Transform3D = global_rest["muslo_" + lado]
		var tibia: Transform3D = global_rest["pantorrilla_" + lado]
		var pie: Transform3D = global_rest["pie_" + lado]
		var centro := cadera * (muslo.origin - origen_cadera)
		var trayecto := _trayectoria_pie(fposmod(fase + 0.5 * i, 1.0), paso, apoyo, despeje)
		var tobillo := pie.origin + Vector3(0.0, 0.0, trayecto.x)
		tobillo.y = pie.origin.y * correccion_suela + tobillo.z * pendiente + trayecto.y
		tobillos.append(tobillo)
		var alcance := muslo.origin.distance_to(tibia.origin) + tibia.origin.distance_to(pie.origin) - 0.00035
		var horizontal := Vector2(tobillo.x - centro.x, tobillo.z - centro.z).length_squared()
		var alcance_vertical := sqrt(maxf(0.0, alcance * alcance - horizontal))
		cota_cadera = minf(cota_cadera, cadera.origin.y + tobillo.y + alcance_vertical - centro.y)
	cadera.origin.y = cota_cadera
	poses["cadera"] = cadera
	var inversa := cadera.affine_inverse()
	for i in LADOS.size():
		var lado: String = LADOS[i]
		var nombre_muslo := "muslo_" + lado
		var nombre_tibia := "pantorrilla_" + lado
		var nombre_pie := "pie_" + lado
		var muslo: Transform3D = global_rest[nombre_muslo]
		var tibia: Transform3D = global_rest[nombre_tibia]
		var pie: Transform3D = global_rest[nombre_pie]
		var pelvis := cadera * (muslo.origin - origen_cadera)
		var tobillo := tobillos[i]
		var rodilla := _resolver_rodilla(pelvis, tobillo, muslo.origin.distance_to(tibia.origin),
			tibia.origin.distance_to(pie.origin))
		var pose_muslo := Transform3D(_base_pierna(rodilla - pelvis), pelvis)
		var pose_tibia := Transform3D(_base_pierna(tobillo - rodilla), rodilla)
		var pose_pie := Transform3D(Basis(Vector3.RIGHT, inclinacion) * pie.basis, tobillo)
		poses[nombre_muslo] = inversa * pose_muslo
		poses[nombre_tibia] = pose_muslo.affine_inverse() * pose_tibia
		poses[nombre_pie] = pose_tibia.affine_inverse() * pose_pie


## Intersecci?n de los dos segmentos. El polo anterior -Z elige siempre la
## misma soluci?n anat?mica, sin depender del roll ni del signo de un Euler.
static func _resolver_rodilla(pelvis: Vector3, tobillo: Vector3, muslo: float, tibia: float) -> Vector3:
	var eje := (tobillo - pelvis).normalized()
	var distancia := clampf(pelvis.distance_to(tobillo), absf(muslo - tibia) + 0.0001, muslo + tibia)
	var proyeccion := (muslo * muslo - tibia * tibia + distancia * distancia) / (2.0 * distancia)
	var flexion := sqrt(maxf(0.0, muslo * muslo - proyeccion * proyeccion))
	var polo := (Vector3.FORWARD - eje * Vector3.FORWARD.dot(eje)).normalized()
	return pelvis + eje * proyeccion + polo * flexion


static func _base_pierna(direccion: Vector3) -> Basis:
	var y := direccion.normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized()
	return Basis(x, y, x.cross(y))


static func _esperar(offs: Dictionary, t: float) -> void:
	# Peso sobre una pierna y mirada ocasional. El apoyo se resuelve por separado.
	var peso := sin(t * 0.5)
	_q(offs, "cadera", 0.0, 0.0, 0.05 + peso * 0.02)
	_q(offs, "cabeza", sin(t * 0.8) * 0.05, sin(t * 0.21) * 0.5 + sin(t * 0.07) * 0.3, 0.0)
	_q(offs, "pecho", 0.03, sin(t * 0.4) * 0.04, 0.0)
	for lado in [&"izq", &"der"]:
		var suf := String(lado)
		var signo: float = 1.0 if lado == &"izq" else -1.0
		_q(offs, "brazo_" + suf, 0.05, 0.0, 0.06 * signo)
		_q(offs, "antebrazo_" + suf, 0.15, 0.0, 0.0)


static func _sentado(offs: Dictionary, pos: Dictionary, perfil: Dictionary, conducir: bool) -> void:
	# Muslos horizontales hacia adelante, pantorrillas verticales, cadera baja.
	for lado in [&"izq", &"der"]:
		var suf := String(lado)
		var signo: float = 1.0 if lado == &"izq" else -1.0
		_q(offs, "muslo_" + suf, 1.45, 0.0, 0.06 * signo)
		_q(offs, "pantorrilla_" + suf, -1.35, 0.0, 0.0)
		_q(offs, "pie_" + suf, 0.15, 0.0, 0.0)
		if conducir:
			_q(offs, "brazo_" + suf, 0.95, 0.0, 0.1 * signo)
			_q(offs, "antebrazo_" + suf, -1.25, 0.0, 0.25 * signo)
		else:
			_q(offs, "brazo_" + suf, 0.55, 0.0, 0.15 * signo)
			_q(offs, "antebrazo_" + suf, 0.45, 0.0, 0.15 * signo)
	_q(offs, "pecho", 0.06 if not conducir else 0.1, 0.0, 0.0)
	_q(offs, "cabeza", -0.08, 0.0, 0.0)
	# La cadera desciende ~0.22*H para leer como sentada (asiento implícito).
	var H: float = float(perfil.get("altura_m", 1.75))
	pos["cadera"] = Vector3(0, -0.22 * H, 0)


static func _panico(offs: Dictionary, pos: Dictionary, t: float) -> void:
	# Temblores rápidos, brazos agitados, pasos cortos en el sitio.
	var a := sin(t * 11.0)
	var b := sin(t * 11.0 + PI)
	for lado in [&"izq", &"der"]:
		var suf := String(lado)
		var base: float = a if lado == &"izq" else b
		var signo: float = 1.0 if lado == &"izq" else -1.0
		_q(offs, "brazo_" + suf, 0.5 + base * 0.45, base * 0.3, 0.4 * signo)
		_q(offs, "antebrazo_" + suf, 0.6 + base * 0.4, 0.0, 0.0)
		_q(offs, "muslo_" + suf, base * 0.18, 0.0, 0.0)
		_q(offs, "pantorrilla_" + suf, -maxf(0.0, -base) * 0.3, 0.0, 0.0)
	_q(offs, "pecho", 0.12 + a * 0.05, a * 0.08, b * 0.05)
	_q(offs, "cabeza", a * 0.12, b * 0.15, a * 0.1)
	pos["cadera"] = Vector3(0, absf(sin(t * 11.0)) * 0.02, 0)


static func _caido(offs: Dictionary, pos: Dictionary) -> void:
	# Caída simplificada: la cadera (raíz) bascula todo el cuerpo ~72° hacia
	# adelante (-X local = dirección de caída) y las extremidades quedan laxas.
	_q(offs, "cadera", -1.25, 0.0, 0.0)
	_q(offs, "columna", 0.15, 0.0, 0.1)
	_q(offs, "pecho", 0.1, 0.0, 0.1)
	for lado in [&"izq", &"der"]:
		var suf := String(lado)
		var signo: float = 1.0 if lado == &"izq" else -1.0
		_q(offs, "brazo_" + suf, 0.3, 0.0, 1.3 * signo)
		_q(offs, "antebrazo_" + suf, 0.2, 0.0, 0.0)
		_q(offs, "muslo_" + suf, 0.15, 0.0, 0.12 * signo)
		_q(offs, "pantorrilla_" + suf, -0.25, 0.0, 0.0)
	# Apoya la cadera cerca del suelo (~0.15 m).
	pos["cadera"] = Vector3(0, -0.72, 0)
