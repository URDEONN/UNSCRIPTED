extends SceneTree
## Sprint 02D-B · capturas REALES (Vulkan Forward+) de arquitectura residencial V3.
## Acepta argumento de usuario: -- --fase=antes | --fase=despues
## Guarda las imágenes bajo res://captures/viviendas_02d/<fase>/ (excluidas de Git).

const CatEdif = preload("res://simulation/urbanismo/catalogo_edificios.gd")

var _fase := "antes"
var _out_dir := ""
var _capturas := 0

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capturas_viviendas_02d.gd requiere modo grafico real (no --headless).")
		quit(2)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fase="):
			_fase = arg.trim_prefix("--fase=").strip_edges()
	if _fase.is_empty():
		_fase = "antes"
	_out_dir = "res://captures/viviendas_02d/" + _fase
	_ejecutar.call_deferred()

func _esperar(n := 10) -> void:
	for i in n:
		await process_frame

func _via(c: RefCounted, a: Vector2, b: Vector2, tipo := "Calle", perfil := "doble", ctrl := Vector2.INF) -> int:
	var v: Dictionary = c.trazar(a, b, tipo, ctrl, false, perfil)
	if v.get("error", "") == "" and c.confirmar(v):
		return int(v.id)
	push_warning("Via omitida %s->%s: %s" % [str(a), str(b), str(v.get("error", ""))])
	return -1

func _edif(c: RefCounted, tipo: String, p: Vector2, giro := 0.0, var_id := 0, etapa := 5) -> int:
	var o: Dictionary = c.proponer(tipo, p, giro, false)
	o.variante = var_id
	o.error = ""
	o.etapa = etapa
	o.cota = c.altura(p)
	var lx_g := CatEdif.x_garaje_local(tipo, var_id)
	o.entrada = o.acceso + Vector2(lx_g, 0.0).rotated(giro)
	o.garaje = CatEdif.tiene_garaje(tipo)
	var ref: Dictionary = c.cerca(p)
	o.via = ref.id
	o.frente = c.vias[ref.id].curva.get_closest_point(o.acceso) if ref.id >= 0 else o.acceso
	o.salida = c.vias[ref.id].curva.get_closest_point(o.entrada) if ref.id >= 0 else o.entrada
	if c.confirmar(o):
		# Edificios forzados a etapa final deben verse completos: se adelanta su
		# reloj de obra para que las terminaciones no queden aun bajo tierra.
		if etapa >= 5 and c.objetos.has(int(o.id)):
			c.objetos[int(o.id)].tiempo = 100.0
		return int(o.id)
	push_warning("Edificio omitido %s en %s" % [tipo, str(p)])
	return -1

func _foto(juego: Node, nombre: String, foco: Vector3, size_cam: float, angulo := 36.0, giro := -18.0) -> void:
	juego.camara.foco = foco
	juego.camara.size = size_cam
	juego.camara.objetivo = size_cam
	juego.camara.angulo = angulo
	juego.camara.giro = giro
	juego.camara.actualizar()
	await _esperar(10)
	var img := root.get_texture().get_image()
	var ruta := ProjectSettings.globalize_path(_out_dir + "/" + nombre)
	var err := img.save_png(ruta)
	if err == OK:
		_capturas += 1
		print("CAPTURA ", nombre, " ", img.get_width(), "x", img.get_height())
	else:
		push_error("No se pudo guardar " + ruta)

func _ejecutar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1280, 720)
	var juego: Node = load("res://scenes/main/rural.tscn").instantiate()
	root.add_child(juego)
	await _esperar(15)

	var c = juego.editor.ciudad
	var s_m: float = juego.mapa.via.get_closest_offset(Vector3(0.0, 0.0, 120.0))
	var pm: Vector3 = juego.mapa.eje(s_m)
	var yb: float = pm.z + 18.0

	# --- BARRIO RESIDENCIAL 02D: dos calles paralelas con filas de viviendas ---
	var z_calle := yb - 95.0
	var v_calle := _via(c, Vector2(-135.0, z_calle), Vector2(135.0, z_calle), "Calle", "doble")
	if v_calle > 0:
		c.configurar_acera(v_calle, {lado = "ambos", ancho = 1.6, franja_verde = true})
		c.equipar_via(v_calle)
	var v_fondo := _via(c, Vector2(-135.0, z_calle - 46.0), Vector2(135.0, z_calle - 46.0), "Calle", "doble")
	if v_fondo > 0:
		c.configurar_acera(v_fondo, {lado = "ambos", ancho = 1.6, franja_verde = true})
		c.equipar_via(v_fondo)
	# Conector este para dar contexto de manzana.
	var v_con := _via(c, Vector2(120.0, z_calle), Vector2(120.0, z_calle - 46.0), "Calle", "simple", Vector2(128.0, z_calle - 24.0))
	if v_con > 0:
		c.equipar_via(v_con)

	# Fila norte (frente +Z hacia la calle): mezcla de familias chilenas.
	# Variantes 0..5 y/o ids distintos ejercitan la identidad por vivienda.
	var fila_norte: Array = [
		["R06", -104.0], ["R07", -88.0], ["R07", -74.0], ["R02", -56.0],
		["R08", -38.0], ["R05", -18.0], ["R01", 2.0], ["R03", 22.0],
		["R10", 44.0], ["R09", 66.0], ["R04", 90.0],
	]
	var zx_n := z_calle - 14.0
	for i in fila_norte.size():
		var f: Array = fila_norte[i]
		_edif(c, str(f[0]), Vector2(float(f[1]), zx_n), 0.0, i % 6, 5)

	# Fila sur (giro PI, frente -Z hacia la calle): segunda hilera de contexto.
	var fila_sur: Array = [
		["R11", -96.0], ["R12", -76.0], ["R06", -56.0], ["R07", -38.0],
		["R02", -16.0], ["R08", 8.0], ["R05", 32.0], ["R01", 54.0],
	]
	var zx_s := z_calle + 14.0
	for i in fila_sur.size():
		var f: Array = fila_sur[i]
		_edif(c, str(f[0]), Vector2(float(f[1]), zx_s), PI, (i + 2) % 6, 5)

	# Fila interior frente a la calle del fondo (giro 0, frente +Z).
	var zx_f := z_calle - 60.0
	var fila_fondo: Array = [
		["R08", -70.0], ["R10", -44.0], ["R02", -18.0], ["R07", 8.0],
		["R03", 34.0], ["R09", 60.0], ["R04", 86.0],
	]
	for i in fila_fondo.size():
		var f: Array = fila_fondo[i]
		_edif(c, str(f[0]), Vector2(float(f[1]), zx_f), 0.0, (i + 4) % 6, 5)

	# Obras en curso al este: una en estructura (etapa 3) y una en terminaciones (etapa 4).
	_edif(c, "R08", Vector2(116.0, zx_n), 0.0, 1, 3)
	_edif(c, "R06", Vector2(98.0, zx_s), PI, 2, 2)

	c.avanzar(0.5)
	juego.editor.reconstruir()
	juego.editor.obras.refrescar()
	juego.editor.mobiliario.forzar_reconstruccion()
	juego.editor.refrescar_capas_urbanas()

	# --- CAPTURAS DIURNAS ---
	juego.ensayo_luz = true
	juego.hora = 1
	juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 0.0)
	juego.editor.mobiliario.actualizar_iluminacion(false, Vector3.ZERO)
	juego.editor.senaletica.actualizar_luces(c, juego.trafico.desvio.control_trafico, 4.0)

	# 01: Barrio completo en vista aérea (repetición entre adyacentes).
	await _foto(juego, "01_barrio_aereo.png", Vector3(-5.0, 0.0, z_calle - 24.0), 150.0, 52.0, -14.0)
	# 02: Calle residencial a nivel de fachada.
	await _foto(juego, "02_calle_fachadas.png", Vector3(-20.0, 0.0, z_calle - 6.0), 60.0, 30.0, -12.0)
	# 03: Segundo tramo de la misma calle (variedad R05..R04).
	await _foto(juego, "03_calle_fachadas_este.png", Vector3(48.0, 0.0, z_calle - 6.0), 58.0, 30.0, -12.0)
	# 04: Detalle de vivienda social pareada R07.
	await _foto(juego, "04_r07_pareada.png", Vector3(-81.0, 0.0, zx_n), 20.0, 24.0, -14.0)
	# 05: Detalle de casa familiar R02 con patio.
	await _foto(juego, "05_r02_patio.png", Vector3(-56.0, 0.0, zx_n + 6.0), 18.0, 26.0, -20.0)
	# 06: Cabaña sureña R01.
	await _foto(juego, "06_r01_cabana.png", Vector3(2.0, 0.0, zx_n), 18.0, 26.0, -16.0)
	# 07: Vivienda rural R05 con corredor.
	await _foto(juego, "07_r05_corredor.png", Vector3(-18.0, 0.0, zx_n), 20.0, 26.0, -14.0)
	# 08: Construcción en curso (etapa 3 y etapa 2).
	await _foto(juego, "08_obras.png", Vector3(107.0, 0.0, z_calle - 10.0), 34.0, 30.0, -16.0)
	# 09: Fila sur de contexto (R11/R12 + chilenas).
	await _foto(juego, "09_fila_sur.png", Vector3(-30.0, 0.0, z_calle + 8.0), 62.0, 30.0, 12.0)
	# 10: Calle del fondo.
	await _foto(juego, "10_calle_fondo.png", Vector3(10.0, 0.0, z_calle - 52.0), 66.0, 32.0, -12.0)

	# --- CAPTURAS NOCTURNAS ---
	juego.reloj.fijar_hora(22)
	juego.ensayo_luz = false
	juego.modo_faros = 1
	juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 1.0)
	juego.editor.fabrica.material.set_shader_parameter("hora_solar", 22.0)
	juego.editor.mobiliario.sincronizar_luminarias_edificios(c)
	juego.editor.senaletica.actualizar_luces(c, juego.trafico.desvio.control_trafico, 16.0)

	var foco_n := Vector3(-30.0, 1.5, z_calle - 12.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, foco_n, 2)
	await _foto(juego, "11_noche_calle.png", Vector3(-20.0, 0.0, z_calle - 8.0), 62.0, 30.0, -12.0)
	var foco_v := Vector3(-56.0, 2.0, zx_n)
	juego.editor.mobiliario.actualizar_iluminacion(true, foco_v, 2)
	await _foto(juego, "12_noche_ventanas.png", foco_v, 30.0, 26.0, -16.0)

	# --- ATARDECER ---
	juego.reloj.fijar_hora(19.4)
	juego.modo_faros = 0
	juego.iluminar()
	juego.editor.fabrica.material.set_shader_parameter("noche", 0.55)
	juego.editor.fabrica.material.set_shader_parameter("hora_solar", 19.4)
	juego.editor.mobiliario.sincronizar_luminarias_edificios(c)
	juego.editor.senaletica.actualizar_luces(c, juego.trafico.desvio.control_trafico, 8.0)
	juego.editor.mobiliario.actualizar_iluminacion(true, foco_n, 2)
	await _foto(juego, "13_atardecer.png", Vector3(-15.0, 0.0, z_calle - 8.0), 66.0, 30.0, -12.0)

	print("ENTORNO engine=%s renderer=%s gpu=%s fase=%s capturas=%d" % [
		Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
		_fase,
		_capturas
	])
	print("CAPTURAS_VIVIENDAS_02D_OK")
	quit(0 if _capturas >= 10 else 1)
