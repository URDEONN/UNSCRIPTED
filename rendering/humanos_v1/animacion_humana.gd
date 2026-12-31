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

const ZANCADA := {&"caminar": 0.72, &"correr": 1.05, &"panico": 0.55}


## Aplica la pose para el estado dado sobre el Skeleton3D.
## skel: Skeleton3D, huesos: {nombre: idx}, perfil: Dictionary,
## accion: StringName, fase: ciclo de marcha en radianes,
## t: tiempo global en s, vel: velocidad horizontal en m/s.
static func aplicar(skel: Skeleton3D, huesos: Dictionary, perfil: Dictionary,
		accion: StringName, fase: float, t: float, vel: float) -> void:
	# offsets[nombre] = Vector4(rx, ry, rz, flag_suavizado) + posicional aparte
	var offs := {}
	var pos := {}
	match accion:
		&"caminar":
			_ciclo(offs, pos, fase, 0.5, 0.85, 0.28, 0.06, 0.5, t, 0.0)
		&"correr":
			_ciclo(offs, pos, fase, 0.75, 1.15, 0.4, 0.12, 0.85, t, 0.32)
		&"panico":
			_panico(offs, pos, t)
		&"esperar":
			_esperar(offs, pos, t)
		&"sentado":
			_sentado(offs, pos, perfil, false)
		&"conducir":
			_sentado(offs, pos, perfil, true)
		&"caido":
			_caido(offs, pos)
		_:
			_reposo(offs, pos, t)
			_gesto_de_reposo(offs, perfil)
	# Escribe pose = rest * offset en todos los huesos.
	for nombre in huesos:
		var idx: int = huesos[nombre]
		var e: Vector3 = offs.get(nombre, Vector3.ZERO)
		var off := Transform3D(Basis.from_euler(e), pos.get(nombre, Vector3.ZERO))
		var rest: Transform3D = skel.get_bone_rest(idx)
		skel.set_bone_pose(idx, rest * off)


static func _q(offs: Dictionary, nombre: String, rx: float, ry: float, rz: float) -> void:
	offs[nombre] = Vector3(rx, ry, rz)


static func _reposo(offs: Dictionary, pos: Dictionary, t: float) -> void:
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


static func _ciclo(offs: Dictionary, pos: Dictionary, fase: float,
		amplitud_muslo: float, amplitud_pant: float, amplitud_brazo: float,
		inclina: float, rodilla: float, t: float, extra_ante: float) -> void:
	var c := cos(fase)
	for lado in [&"izq", &"der"]:
		var suf := String(lado)
		var desf: float = 0.0 if lado == &"izq" else PI
		var f := fase + desf
		_q(offs, "muslo_" + suf, sin(f) * amplitud_muslo, 0.0, 0.0)
		var flex := maxf(0.0, -sin(f - 0.5)) * amplitud_pant * rodilla * 2.2
		_q(offs, "pantorrilla_" + suf, flex, 0.0, 0.0)
		_q(offs, "pie_" + suf, -sin(f) * amplitud_muslo * 0.4, 0.0, 0.0)
		var signo: float = 1.0 if lado == &"izq" else -1.0
		_q(offs, "brazo_" + suf, -sin(f) * amplitud_brazo + inclina * signo * 0.2, 0.0, -signo * 0.08)
		_q(offs, "antebrazo_" + suf, 0.25 + sin(f) * 0.12 + extra_ante, 0.0, 0.0)
	# Torso: balanceo lateral, inclinación al correr, contra-giro.
	_q(offs, "cadera", 0.0, sin(fase) * 0.05, sin(fase) * 0.04)
	# Bob vertical: dos alzados por ciclo (offset en espacio de la cadera, +Y arriba).
	pos["cadera"] = Vector3(0, absf(cos(fase)) * 0.025 - 0.012, 0)
	_q(offs, "columna", -inclina * 0.4, sin(fase) * 0.04, -sin(fase) * 0.03)
	_q(offs, "pecho", -inclina, -sin(fase) * 0.05, sin(fase) * 0.03)
	_q(offs, "cuello", inclina * 0.5, 0.0, 0.0)
	_q(offs, "cabeza", inclina * 0.6, sin(t * 0.7) * 0.05, 0.0)


static func _esperar(offs: Dictionary, pos: Dictionary, t: float) -> void:
	# Postura de espera: peso sobre una pierna, mirada ocasional.
	var peso := sin(t * 0.5)
	_q(offs, "cadera", 0.0, 0.0, 0.05 + peso * 0.02)
	_q(offs, "muslo_izq", 0.04, 0.0, 0.03)
	_q(offs, "muslo_der", -0.03, 0.0, -0.03)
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
		_q(offs, "pantorrilla_" + suf, maxf(0.0, -base) * 0.3, 0.0, 0.0)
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
		_q(offs, "pantorrilla_" + suf, 0.25, 0.0, 0.0)
	# Apoya la cadera cerca del suelo (~0.15 m).
	pos["cadera"] = Vector3(0, -0.72, 0)
