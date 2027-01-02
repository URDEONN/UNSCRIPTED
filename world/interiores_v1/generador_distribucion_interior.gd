extends RefCounted
class_name GeneradorDistribucionInterior
## Generador determinista de distribuciones interiores 3D para viviendas procedurales (Sprint 03D + 03E).
## - Ocupa exactamente la huella física real definida en `CatalogoEdificios` y `Perfil`.
## - Deriva la semilla de la identidad estable del edificio (`obra.id`, `obra.tipo`, `obra.variante`).
## - Integra las 10 familias del catálogo de 91 muebles procedurales 03E validando geométricamente
##   cada `huella_xz` contra los muros netos de su habitación, los vanos de puertas y huecos de escalera
##   para garantizar encaje exacto sin solapamientos ni bloqueos de paso.

const CatalogoEdificios := preload("res://simulation/urbanismo/catalogo_edificios.gd")
const PerfilVivienda := preload("res://world/urbanismo/viviendas/perfil.gd")
const AdaptadorMobScript := preload("res://world/interiores_v1/adaptador_mobiliario.gd")

const ALTURA_LOSA_PB := 0.08
const ALTURA_MURO_PB := 2.64
const ESPESOR_ENTREPISO := 0.20
const ALTURA_PISO_1 := ALTURA_LOSA_PB + ALTURA_MURO_PB + ESPESOR_ENTREPISO # 2.92 m
const ALTURA_MURO_PA := 2.60
const GROSOR_MURO_EXT := 0.18
const GROSOR_MURO_INT := 0.13

var _adapt_huellas: RefCounted = null


func _obtener_adaptador_huellas() -> RefCounted:
	if _adapt_huellas == null:
		_adapt_huellas = AdaptadorMobScript.new()
	return _adapt_huellas


static func calcular_semilla_interior(edificio_id: int, tipo: String, variante: int) -> int:
	var h := edificio_id * 73856093 ^ (variante * 19349663) ^ tipo.hash()
	return absi(h) + 1013


static func es_compatible(tipo: String) -> bool:
	var def := CatalogoEdificios.obtener(tipo)
	if def.is_empty():
		return false
	var cat := str(def.get("categoria", ""))
	if cat == "vivienda":
		return true
	return tipo in ["C01", "C02", "C05", "P08"]


static func clasificar_tipologia(tipo: String) -> String:
	var def := CatalogoEdificios.obtener(tipo)
	var pisos := int(def.get("pisos", 1))
	var tam: Vector2 = def.get("tam", Vector2(8.0, 7.0))
	if pisos >= 2:
		return "dos_pisos"
	if tam.x <= 8.5 and tam.y <= 7.5:
		return "pequena_1p"
	return "familiar_1p"


func generar(obra: Dictionary) -> Dictionary:
	var edificio_id := int(obra.get("id", 1))
	var tipo := str(obra.get("tipo", "R01"))
	var variante := int(obra.get("variante", edificio_id % 6))
	var def := CatalogoEdificios.obtener(tipo)
	if def.is_empty():
		def = CatalogoEdificios.obtener("R01")
		tipo = "R01"

	var semilla := calcular_semilla_interior(edificio_id, tipo, variante)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla

	var tam: Vector2 = def.get("tam", Vector2(8.0, 7.0))
	var pisos := maxi(1, int(def.get("pisos", 1)))
	var tiene_garaje := CatalogoEdificios.tiene_garaje(tipo)
	var sl := float(CatalogoEdificios.lado_garaje(tipo, variante)) # +1 derecha, -1 izquierda
	var ala_gar := float(def.get("ala_garaje", 0.0))
	var perfil := PerfilVivienda.resolver(tipo, variante, edificio_id)

	var puertas_cat := CatalogoEdificios.puertas_locales(tipo, variante)
	var pt_princ: Dictionary = puertas_cat[0] if not puertas_cat.is_empty() else {
		"id": "principal",
		"pos": Vector2(0.0, tam.y * 0.5),
		"ancho": 1.06,
		"alto": 2.15,
	}
	var pos_puerta_mundo_loc: Vector2 = pt_princ.get("pos", Vector2(0.0, tam.y * 0.5))
	var hw := tam.x * 0.5
	var hd := tam.y * 0.5
	var z_frente := clampf(pos_puerta_mundo_loc.y, hd - 1.35, hd)
	var x_puerta_can := pos_puerta_mundo_loc.x * sl

	var tipologia := clasificar_tipologia(tipo)
	var resultado := {
		"edificio_id": edificio_id,
		"tipo": tipo,
		"variante": variante,
		"semilla": semilla,
		"tipologia": tipologia,
		"tiene_garaje": tiene_garaje,
		"lado_garaje": int(sl),
		"tam": tam,
		"pisos": pisos,
		"z_frente": z_frente,
		"cerco_z": CatalogoEdificios.cerco_z_local(tipo),
		"cerco_tramos": CatalogoEdificios.cerco_solido_local(tipo, variante),
		"puerta_principal_pos": pos_puerta_mundo_loc,
		"perfil": perfil,
		"plantas": [],
		"escaleras": [],
		"hueco_entrepiso": Rect2(),
	}

	if tipologia == "dos_pisos":
		_construir_dos_pisos(resultado, hw, hd, z_frente, x_puerta_can, sl, tiene_garaje, ala_gar, tipo, rng)
	elif tipologia == "pequena_1p":
		_construir_pequena_1p(resultado, hw, hd, z_frente, x_puerta_can, sl, tiene_garaje, tipo, rng)
	else:
		_construir_familiar_1p(resultado, hw, hd, z_frente, x_puerta_can, sl, tiene_garaje, ala_gar, tipo, rng)

	var hueco_e: Rect2 = resultado.get("hueco_entrepiso", Rect2())
	for pl_v: Variant in resultado["plantas"]:
		if pl_v is Dictionary:
			_encajar_mobiliario_planta(pl_v as Dictionary, hueco_e, tipologia == "pequena_1p")

	return resultado


static func _elegir(rng: RandomNumberGenerator, opciones: Array[StringName]) -> StringName:
	if opciones.is_empty():
		return &"silla_01"
	return opciones[rng.randi_range(0, opciones.size() - 1)]


func _construir_pequena_1p(
	out: Dictionary,
	hw: float,
	hd: float,
	z_frente: float,
	x_puerta_can: float,
	sl: float,
	tiene_garaje: bool,
	tipo: String,
	rng: RandomNumberGenerator
) -> void:
	var var_mob := rng.randi_range(0, 3)
	var id_sofa := _elegir(rng, [&"sofa_02", &"sofa_01", &"futon_01"])
	var id_tv := _elegir(rng, [&"televisor_02", &"televisor_01"])
	var id_mesa_c := _elegir(rng, [&"mesa_comedor_02", &"mesa_comedor_03"])
	var id_silla_c := _elegir(rng, [&"silla_01", &"silla_02", &"silla_04"])
	var id_refri := _elegir(rng, [&"refrigerador_01", &"refrigerador_02"])
	var id_cocina := _elegir(rng, [&"cocina_01", &"cocina_02"])
	var id_lava := _elegir(rng, [&"lavaplatos_01", &"lavaplatos_02"])
	var id_cama := _elegir(rng, [&"cama_doble_01", &"cama_doble_02", &"cama_madera_01"])
	var id_armario := _elegir(rng, [&"armario_01", &"armario_03"])
	var id_escritorio := _elegir(rng, [&"escritorio_01", &"escritorio_estudiante_01", &"escritorio_pc_02"])
	var id_silla_esc := _elegir(rng, [&"silla_oficina_01", &"silla_03"])
	var id_inodoro := _elegir(rng, [&"inodoro_01", &"inodoro_02"])
	var id_lavamanos := _elegir(rng, [&"lavamanos_01", &"lavamanos_02"])
	var id_ducha := _elegir(rng, [&"ducha_01", &"ducha_02"])

	var z_mid := -0.15
	var x_coc := clampf(hw - 2.55, maxf(0.85, x_puerta_can + 0.90), hw - 2.15)
	var x_bano := clampf(x_coc - 1.15, -0.20, x_coc - 0.95)

	var habitaciones: Array[Dictionary] = []
	var paredes: Array[Dictionary] = []
	var puertas: Array[Dictionary] = []
	var ventanas: Array[Dictionary] = []
	var muebles: Array[Dictionary] = []
	var luces: Array[Dictionary] = []

	habitaciones.append(_hab("p0_living", "Living-Comedor", "living", 0, _rect_m(-hw, z_mid, x_coc, z_frente, sl), "madera"))
	habitaciones.append(_hab("p0_cocina", "Cocina", "cocina", 0, _rect_m(x_coc, z_mid, hw, z_frente, sl), "ceramica"))
	habitaciones.append(_hab("p0_dorm1", "Dormitorio principal", "dormitorio", 0, _rect_m(-hw, -hd, x_bano, z_mid, sl), "madera"))
	habitaciones.append(_hab("p0_bano", "Baño", "bano", 0, _rect_m(x_bano, -hd, hw, z_mid, sl), "ceramica_bano"))

	_agregar_perimetro(paredes, -hw, -hd, hw, z_frente, sl, ALTURA_MURO_PB)
	paredes.append(_pared("m_coc", Vector2(x_coc, z_mid), Vector2(x_coc, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
	paredes.append(_pared("m_div_z", Vector2(-hw, z_mid), Vector2(hw, z_mid), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
	paredes.append(_pared("m_bano_x", Vector2(x_bano, -hd), Vector2(x_bano, z_mid), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))

	puertas.append(_puerta("puerta_principal", "ext_frente", Vector2(x_puerta_can, z_frente), 0.0, sl, 1.04, 2.14, true, false, 1.0))
	puertas.append(_puerta("puerta_cocina", "m_coc", Vector2(x_coc, z_mid + 0.85), PI * 0.5, sl, 0.88, 2.06, false, false, 1.0))
	puertas.append(_puerta("puerta_dorm1", "m_div_z", Vector2((-hw + x_bano) * 0.5 + 0.35, z_mid), 0.0, sl, 0.88, 2.06, false, false, 1.0))
	puertas.append(_puerta("puerta_bano", "m_div_z", Vector2((x_bano + x_coc) * 0.5, z_mid), 0.0, sl, 0.82, 2.06, false, false, 1.0))

	var x_vent_frente := (-hw + 1.05) if absf((-hw + 1.05) - x_puerta_can) > 1.35 else (x_coc - 0.95)
	if absf(x_vent_frente - x_puerta_can) > 1.15:
		ventanas.append(_ventana("vent_living", "ext_frente", Vector2(x_vent_frente, z_frente), 0.0, sl, 1.25, 1.15, 0.90))
	ventanas.append(_ventana("vent_cocina", "ext_frente", Vector2((x_coc + hw) * 0.5, z_frente), 0.0, sl, 1.05, 1.05, 0.98))
	ventanas.append(_ventana("vent_dorm1", "ext_fondo", Vector2((-hw + x_bano) * 0.5, -hd), PI, sl, 1.30, 1.15, 0.90))
	ventanas.append(_ventana("vent_bano", "ext_fondo", Vector2((x_bano + hw) * 0.5, -hd), PI, sl, 0.70, 0.58, 1.48))

	if tiene_garaje and CatalogoEdificios.es_vivienda(tipo):
		var x_gar_ext := hw + 3.00
		habitaciones.append(_hab("p0_garaje", "Garaje lateral", "garaje", 0, _rect_m(hw, -hd + 0.6, x_gar_ext, z_frente, sl), "hormigon"))
		paredes.append(_pared("gar_ext_der", Vector2(x_gar_ext, -hd + 0.6), Vector2(x_gar_ext, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_EXT, true, Vector2(1.0, 0.0)))
		paredes.append(_pared("gar_ext_fondo", Vector2(hw, -hd + 0.6), Vector2(x_gar_ext, -hd + 0.6), sl, ALTURA_MURO_PB, GROSOR_MURO_EXT, true, Vector2(0.0, -1.0)))
		paredes.append(_pared("gar_ext_frente", Vector2(hw, z_frente), Vector2(x_gar_ext, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_EXT, true, Vector2(0.0, 1.0)))
		puertas.append(_puerta("porton_garaje", "gar_ext_frente", Vector2((hw + x_gar_ext) * 0.5, z_frente), 0.0, sl, 2.25, 2.18, true, true, -1.0))
		luces.append(_luz("luz_garaje", 0, Vector2((hw + x_gar_ext) * 0.5, 0.4), Vector2(hw + 0.25, z_frente - 0.35), sl, false))
		muebles.append(_mueble_ext("estante_gar", &"estanteria_01", Vector2((hw + x_gar_ext) * 0.5, -hd + 1.00), PI, sl, var_mob, "p0_garaje", true))

	# Living-Comedor (pasillo central despejado para circulación fluida entre todas las puertas)
	muebles.append(_mueble_ext("sofa_living", id_sofa, Vector2(-hw + 0.56, (z_mid + z_frente) * 0.5 - 0.12), -PI * 0.5, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("alfombra_liv", &"alfombra_02", Vector2(-hw + 1.35, (z_mid + z_frente) * 0.5 - 0.10), 0.0, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("tv_living", id_tv, Vector2(-hw + 1.55, z_frente - 0.32), 0.0, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("lampara_pie_liv", &"lampara_pie_01", Vector2(-hw + 0.42, z_frente - 0.44), -PI * 0.25, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("cuadro_liv", &"cuadro_01", Vector2(-hw + 0.14, (z_mid + z_frente) * 0.5 - 0.12), -PI * 0.5, sl, var_mob, "p0_living", true, 1.52))
	muebles.append(_mueble_ext("mesa_living", id_mesa_c, Vector2(x_coc - 1.05, z_frente - 0.68), PI * 0.5, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("silla_com_1", id_silla_c, Vector2(x_coc - 1.66, z_frente - 0.68), -PI * 0.5, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("silla_com_2", id_silla_c, Vector2(x_coc - 0.44, z_frente - 0.68), PI * 0.5, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("lamp_techo_liv", &"lampara_techo_01", Vector2(x_coc - 1.05, z_frente - 0.68), 0.0, sl, var_mob, "p0_living", true, ALTURA_MURO_PB - 0.04))

	# Cocina equipada (línea contra muro derecho hw)
	muebles.append(_mueble_ext("refri_coc", id_refri, Vector2(hw - 0.46, z_mid + 0.50), PI * 0.5, sl, var_mob, "p0_cocina"))
	muebles.append(_mueble_ext("cocina_coc", id_cocina, Vector2(hw - 0.44, z_mid + 1.38), PI * 0.5, sl, var_mob, "p0_cocina"))
	muebles.append(_mueble_ext("lava_coc", id_lava, Vector2(hw - 0.44, z_mid + 2.28), PI * 0.5, sl, var_mob, "p0_cocina"))
	muebles.append(_mueble_ext("mueble_bajo_coc", &"mueble_cocina_01", Vector2(hw - 0.44, z_frente - 0.46), PI * 0.5, sl, var_mob, "p0_cocina", true))
	muebles.append(_mueble_ext("micro_coc", &"microondas_01", Vector2(hw - 0.42, z_frente - 0.46), PI * 0.5, sl, var_mob, "p0_cocina", true, 0.88))
	muebles.append(_mueble_ext("aereo_coc", &"mueble_aereo_01", Vector2(hw - 0.28, z_mid + 1.85), PI * 0.5, sl, var_mob, "p0_cocina", true))

	# Dormitorio principal
	muebles.append(_mueble_ext("cama_dorm1", id_cama, Vector2(-hw + 1.15, -hd + 1.14), PI, sl, var_mob, "p0_dorm1"))
	muebles.append(_mueble_ext("velador_dorm1", &"velador_01", Vector2(-hw + 2.18, -hd + 0.38), PI, sl, var_mob, "p0_dorm1", true))
	muebles.append(_mueble_ext("lamp_mesa_dorm1", &"lampara_mesa_01", Vector2(-hw + 2.18, -hd + 0.38), PI, sl, var_mob, "p0_dorm1", true, 0.56))
	muebles.append(_mueble_ext("armario_dorm1", id_armario, Vector2(-hw + 0.44, z_mid - 0.74), -PI * 0.5, sl, var_mob, "p0_dorm1"))
	muebles.append(_mueble_ext("escritorio_dorm1", id_escritorio, Vector2(x_bano - 0.78, -hd + 0.44), PI, sl, var_mob, "p0_dorm1"))
	muebles.append(_mueble_ext("silla_dorm1", id_silla_esc, Vector2(x_bano - 0.78, -hd + 1.12), 0.0, sl, var_mob, "p0_dorm1"))
	muebles.append(_mueble_ext("alfombra_dorm1", &"alfombra_01", Vector2(-hw + 1.45, -hd + 1.65), 0.0, sl, var_mob, "p0_dorm1", true))

	# Baño
	muebles.append(_mueble_ext("inodoro_bano", id_inodoro, Vector2(x_bano + 0.56, -hd + 0.46), PI, sl, var_mob, "p0_bano"))
	muebles.append(_mueble_ext("lavamanos_bano", id_lavamanos, Vector2(hw - 0.42, z_mid - 0.68), PI * 0.5, sl, var_mob, "p0_bano"))
	muebles.append(_mueble_ext("ducha_bano", id_ducha, Vector2(hw - 0.58, -hd + 0.58), PI, sl, var_mob, "p0_bano"))

	luces.append(_luz("luz_living", 0, Vector2((-hw + x_coc) * 0.5, (z_mid + z_frente) * 0.5), Vector2(x_puerta_can + 0.72, z_frente - 0.16), sl, true))
	luces.append(_luz("luz_cocina", 0, Vector2((x_coc + hw) * 0.5, (z_mid + z_frente) * 0.5), Vector2(x_coc + 0.16, (z_mid + z_frente) * 0.5 + 0.75), sl, true))
	luces.append(_luz("luz_dorm1", 0, Vector2((-hw + x_bano) * 0.5, (-hd + z_mid) * 0.5), Vector2((-hw + x_bano) * 0.5 - 0.25, z_mid - 0.16), sl, false))
	luces.append(_luz("luz_bano", 0, Vector2((x_bano + hw) * 0.5, (-hd + z_mid) * 0.5), Vector2((x_bano + x_coc) * 0.5 + 0.52, z_mid - 0.16), sl, false))

	out["plantas"].append({
		"nivel": 0,
		"y_piso": ALTURA_LOSA_PB,
		"altura_muro": ALTURA_MURO_PB,
		"habitaciones": habitaciones,
		"paredes": paredes,
		"puertas": puertas,
		"ventanas": ventanas,
		"muebles": muebles,
		"luces": luces,
	})


func _construir_familiar_1p(
	out: Dictionary,
	hw: float,
	hd: float,
	z_frente: float,
	x_puerta_can: float,
	sl: float,
	tiene_garaje: bool,
	ala_gar: float,
	tipo: String,
	rng: RandomNumberGenerator
) -> void:
	var var_mob := rng.randi_range(0, 3)
	var id_sofa := _elegir(rng, [&"sofa_01", &"sofa_03", &"sofa_04", &"sofa_05"])
	var id_sillon := _elegir(rng, [&"sillon_01", &"sillon_02", &"butaca_01"])
	var id_mesa_centro := _elegir(rng, [&"mesa_centro_01", &"mesa_centro_02"])
	var id_tv := _elegir(rng, [&"televisor_01", &"televisor_02"])
	var id_mesa_com := _elegir(rng, [&"mesa_comedor_01", &"mesa_comedor_02"])
	var id_silla_com := _elegir(rng, [&"silla_01", &"silla_03", &"silla_04"])
	var id_cama1 := _elegir(rng, [&"cama_doble_01", &"cama_doble_03", &"cama_madera_01"])
	var id_cama2 := _elegir(rng, [&"cama_simple_01", &"cama_simple_02", &"cama_camarote_01", &"cama_nido_01"])
	var id_escritorio := _elegir(rng, [&"escritorio_pc_01", &"escritorio_01", &"escritorio_02"])
	var id_armario := _elegir(rng, [&"armario_01", &"armario_02"])

	var gar_integrado := tiene_garaje and (tipo in ["R03", "R12"]) and ala_gar >= 3.2
	var x_der_res := (hw - ala_gar) if gar_integrado else hw
	var x_izq_res := -hw
	var w_res := x_der_res - x_izq_res

	var z_pas_sur := -0.65
	var z_pas_nor := 0.60
	var x_div_frente := clampf(x_izq_res + w_res * 0.55, x_puerta_can + 1.05, x_der_res - 3.10)
	var x_r1 := x_izq_res + w_res * 0.37
	var x_r2 := x_izq_res + w_res * 0.72

	var habitaciones: Array[Dictionary] = []
	var paredes: Array[Dictionary] = []
	var puertas: Array[Dictionary] = []
	var ventanas: Array[Dictionary] = []
	var muebles: Array[Dictionary] = []
	var luces: Array[Dictionary] = []

	habitaciones.append(_hab("p0_living", "Living y Acceso", "living", 0, _rect_m(x_izq_res, z_pas_sur, x_div_frente, z_frente, sl), "madera"))
	habitaciones.append(_hab("p0_cocina_com", "Cocina y Comedor", "cocina", 0, _rect_m(x_div_frente, z_pas_nor, x_der_res, z_frente, sl), "ceramica"))
	habitaciones.append(_hab("p0_pasillo", "Pasillo central", "pasillo", 0, _rect_m(x_div_frente, z_pas_sur, x_der_res, z_pas_nor, sl), "madera"))
	habitaciones.append(_hab("p0_dorm1", "Dormitorio principal", "dormitorio", 0, _rect_m(x_izq_res, -hd, x_r1, z_pas_sur, sl), "madera"))
	habitaciones.append(_hab("p0_dorm2", "Dormitorio secundario", "dormitorio", 0, _rect_m(x_r1, -hd, x_r2, z_pas_sur, sl), "madera"))
	habitaciones.append(_hab("p0_bano", "Baño familiar", "bano", 0, _rect_m(x_r2, -hd, x_der_res, z_pas_sur, sl), "ceramica_bano"))

	_agregar_perimetro(paredes, -hw, -hd, hw, z_frente, sl, ALTURA_MURO_PB)

	if gar_integrado:
		habitaciones.append(_hab("p0_garaje", "Garaje integrado", "garaje", 0, _rect_m(x_der_res, -hd, hw, z_frente, sl), "hormigon"))
		paredes.append(_pared("m_gar_div", Vector2(x_der_res, -hd), Vector2(x_der_res, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
		puertas.append(_puerta("porton_garaje", "ext_frente", Vector2((x_der_res + hw) * 0.5, z_frente), 0.0, sl, 2.50, 2.20, true, true, -1.0))
		puertas.append(_puerta("puerta_int_garaje", "m_gar_div", Vector2(x_der_res, 0.0), PI * 0.5, sl, 0.86, 2.06, false, false, -1.0))
		luces.append(_luz("luz_garaje", 0, Vector2((x_der_res + hw) * 0.5, 0.0), Vector2(x_der_res + 0.22, 0.72), sl, false))
		muebles.append(_mueble_ext("lavadora_gar", &"lavadora_01", Vector2(hw - 0.45, -hd + 0.55), PI * 0.5, sl, var_mob, "p0_garaje", true))
		muebles.append(_mueble_ext("estante_gar", &"estanteria_02", Vector2(hw - 0.36, -hd + 1.65), PI * 0.5, sl, var_mob, "p0_garaje", true))
	elif tiene_garaje and CatalogoEdificios.es_vivienda(tipo):
		var x_gar_ext := hw + 3.15
		habitaciones.append(_hab("p0_garaje", "Garaje lateral", "garaje", 0, _rect_m(hw, -hd + 0.8, x_gar_ext, z_frente, sl), "hormigon"))
		paredes.append(_pared("gar_ext_der", Vector2(x_gar_ext, -hd + 0.8), Vector2(x_gar_ext, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_EXT, true, Vector2(1.0, 0.0)))
		paredes.append(_pared("gar_ext_fondo", Vector2(hw, -hd + 0.8), Vector2(x_gar_ext, -hd + 0.8), sl, ALTURA_MURO_PB, GROSOR_MURO_EXT, true, Vector2(0.0, -1.0)))
		paredes.append(_pared("gar_ext_frente", Vector2(hw, z_frente), Vector2(x_gar_ext, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_EXT, true, Vector2(0.0, 1.0)))
		puertas.append(_puerta("porton_garaje", "gar_ext_frente", Vector2((hw + x_gar_ext) * 0.5, z_frente), 0.0, sl, 2.35, 2.18, true, true, -1.0))
		puertas.append(_puerta("puerta_int_garaje", "ext_der", Vector2(hw, 0.0), PI * 0.5, sl, 0.86, 2.06, false, false, 1.0))
		luces.append(_luz("luz_garaje", 0, Vector2((hw + x_gar_ext) * 0.5, 0.4), Vector2(hw + 0.22, 0.72), sl, false))
		muebles.append(_mueble_ext("estante_gar", &"estanteria_01", Vector2(x_gar_ext - 0.36, -hd + 1.50), PI * 0.5, sl, var_mob, "p0_garaje", true))

	paredes.append(_pared("m_frente_div", Vector2(x_div_frente, z_pas_sur), Vector2(x_div_frente, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
	paredes.append(_pared("m_pas_norte", Vector2(x_div_frente, z_pas_nor), Vector2(x_der_res, z_pas_nor), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
	paredes.append(_pared("m_pas_sur", Vector2(x_izq_res, z_pas_sur), Vector2(x_der_res, z_pas_sur), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
	paredes.append(_pared("m_r1", Vector2(x_r1, -hd), Vector2(x_r1, z_pas_sur), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
	paredes.append(_pared("m_r2", Vector2(x_r2, -hd), Vector2(x_r2, z_pas_sur), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))

	puertas.append(_puerta("puerta_principal", "ext_frente", Vector2(x_puerta_can, z_frente), 0.0, sl, 1.06, 2.15, true, false, 1.0))
	puertas.append(_puerta("puerta_pasillo", "m_frente_div", Vector2(x_div_frente, (z_pas_sur + z_pas_nor) * 0.5), PI * 0.5, sl, 0.94, 2.08, false, false, 1.0))
	puertas.append(_puerta("puerta_cocina_liv", "m_frente_div", Vector2(x_div_frente, (z_pas_nor + z_frente) * 0.5), PI * 0.5, sl, 0.92, 2.08, false, false, 1.0))
	puertas.append(_puerta("puerta_cocina_pas", "m_pas_norte", Vector2((x_div_frente + x_der_res) * 0.5, z_pas_nor), 0.0, sl, 0.88, 2.08, false, false, 1.0))
	puertas.append(_puerta("puerta_dorm1", "m_pas_sur", Vector2((x_izq_res + x_r1) * 0.5 + 0.30, z_pas_sur), 0.0, sl, 0.88, 2.08, false, false, 1.0))
	var x_p_dorm2 := (maxf(x_r1, x_div_frente) + x_r2) * 0.5
	puertas.append(_puerta("puerta_dorm2", "m_pas_sur", Vector2(x_p_dorm2, z_pas_sur), 0.0, sl, 0.86, 2.08, false, false, 1.0))
	puertas.append(_puerta("puerta_bano", "m_pas_sur", Vector2((x_r2 + x_der_res) * 0.5, z_pas_sur), 0.0, sl, 0.82, 2.08, false, false, 1.0))

	var xv_liv := (x_izq_res + 1.35) if absf((x_izq_res + 1.35) - x_puerta_can) > 1.45 else (x_div_frente - 1.35)
	if absf(xv_liv - x_puerta_can) > 1.20:
		ventanas.append(_ventana("vent_living", "ext_frente", Vector2(xv_liv, z_frente), 0.0, sl, 1.55, 1.20, 0.88))
	ventanas.append(_ventana("vent_cocina", "ext_frente", Vector2((x_div_frente + x_der_res) * 0.5, z_frente), 0.0, sl, 1.45, 1.15, 0.92))
	ventanas.append(_ventana("vent_dorm1", "ext_fondo", Vector2((x_izq_res + x_r1) * 0.5, -hd), PI, sl, 1.45, 1.15, 0.90))
	ventanas.append(_ventana("vent_dorm2", "ext_fondo", Vector2((x_r1 + x_r2) * 0.5, -hd), PI, sl, 1.35, 1.15, 0.90))
	ventanas.append(_ventana("vent_bano", "ext_fondo", Vector2((x_r2 + x_der_res) * 0.5, -hd), PI, sl, 0.72, 0.58, 1.48))

	# Living completo (sillón en esquina frontal lejos de puerta_dorm1)
	var z_liv_c := (z_pas_sur + z_frente) * 0.5
	muebles.append(_mueble_ext("sofa_living", id_sofa, Vector2(x_izq_res + 0.60, z_liv_c), -PI * 0.5, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("mesa_centro_liv", id_mesa_centro, Vector2(x_izq_res + 1.58, z_liv_c), PI * 0.5, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("alfombra_liv", &"alfombra_01", Vector2(x_izq_res + 1.58, z_liv_c), PI * 0.5, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("silla_living", id_sillon, Vector2(x_izq_res + 1.65, z_frente - 0.65), 0.0, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("tv_living", id_tv, Vector2(x_div_frente - 0.36, z_liv_c + 0.35), PI * 0.5, sl, var_mob, "p0_living"))
	muebles.append(_mueble_ext("estanteria_liv", &"estanteria_02", Vector2(x_izq_res + 0.36, z_frente - 0.58), -PI * 0.5, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("lampara_liv", &"lampara_pie_01", Vector2(x_izq_res + 0.42, z_pas_sur + 0.45), -PI * 0.25, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("planta_liv", &"planta_interior_01", Vector2(x_div_frente - 0.38, z_frente - 0.38), 0.0, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("zapatero_ent", &"zapatero_01", Vector2(x_puerta_can - 0.95, z_frente - 0.30), 0.0, sl, var_mob, "p0_living", true))
	muebles.append(_mueble_ext("cuadro_liv", &"cuadro_01", Vector2(x_izq_res + 0.14, z_liv_c), -PI * 0.5, sl, var_mob, "p0_living", true, 1.55))

	# Cocina y Comedor
	muebles.append(_mueble_ext("mesa_comedor", id_mesa_com, Vector2(x_div_frente + 1.38, z_frente - 1.35), 0.0, sl, var_mob, "p0_cocina_com"))
	muebles.append(_mueble_ext("silla_com_1", id_silla_com, Vector2(x_div_frente + 1.38, z_frente - 0.62), 0.0, sl, var_mob, "p0_cocina_com"))
	muebles.append(_mueble_ext("silla_com_2", id_silla_com, Vector2(x_div_frente + 1.38, z_frente - 2.08), PI, sl, var_mob, "p0_cocina_com"))
	muebles.append(_mueble_ext("silla_com_3", id_silla_com, Vector2(x_div_frente + 0.58, z_frente - 1.35), -PI * 0.5, sl, var_mob, "p0_cocina_com", true))
	muebles.append(_mueble_ext("silla_com_4", id_silla_com, Vector2(x_div_frente + 2.18, z_frente - 1.35), PI * 0.5, sl, var_mob, "p0_cocina_com", true))
	muebles.append(_mueble_ext("lamp_techo_com", &"lampara_techo_01", Vector2(x_div_frente + 1.38, z_frente - 1.35), 0.0, sl, var_mob, "p0_cocina_com", true, ALTURA_MURO_PB - 0.04))
	muebles.append(_mueble_ext("refri_coc", &"refrigerador_01", Vector2(x_der_res - 0.48, z_pas_nor + 0.56), PI * 0.5, sl, var_mob, "p0_cocina_com"))
	muebles.append(_mueble_ext("cocina_coc", &"cocina_01", Vector2(x_der_res - 0.46, z_pas_nor + 1.44), PI * 0.5, sl, var_mob, "p0_cocina_com"))
	muebles.append(_mueble_ext("lava_coc", &"lavaplatos_02", Vector2(x_der_res - 0.46, z_pas_nor + 2.42), PI * 0.5, sl, var_mob, "p0_cocina_com"))
	muebles.append(_mueble_ext("meson_coc", &"mueble_cocina_02", Vector2(x_der_res - 0.46, z_frente - 0.48), PI * 0.5, sl, var_mob, "p0_cocina_com", true))
	muebles.append(_mueble_ext("micro_coc", &"microondas_01", Vector2(x_der_res - 0.44, z_frente - 0.48), PI * 0.5, sl, var_mob, "p0_cocina_com", true, 0.88))
	muebles.append(_mueble_ext("aereo_coc_1", &"mueble_aereo_01", Vector2(x_der_res - 0.28, z_pas_nor + 1.44), PI * 0.5, sl, var_mob, "p0_cocina_com", true))
	muebles.append(_mueble_ext("aereo_coc_2", &"mueble_aereo_02", Vector2(x_der_res - 0.28, z_pas_nor + 2.42), PI * 0.5, sl, var_mob, "p0_cocina_com", true))

	# Dormitorio 1
	muebles.append(_mueble_ext("cama_dorm1", id_cama1, Vector2(x_izq_res + 1.18, -hd + 1.15), PI, sl, var_mob, "p0_dorm1"))
	muebles.append(_mueble_ext("velador_d1", &"velador_02", Vector2(x_izq_res + 2.22, -hd + 0.38), PI, sl, var_mob, "p0_dorm1", true))
	muebles.append(_mueble_ext("lamp_d1", &"lampara_mesa_01", Vector2(x_izq_res + 2.22, -hd + 0.38), PI, sl, var_mob, "p0_dorm1", true, 0.56))
	muebles.append(_mueble_ext("armario_dorm1", id_armario, Vector2(x_izq_res + 0.44, z_pas_sur - 0.82), -PI * 0.5, sl, var_mob, "p0_dorm1"))
	muebles.append(_mueble_ext("comoda_dorm1", &"comoda_01", Vector2(x_r1 - 0.44, -hd + 0.95), PI * 0.5, sl, var_mob, "p0_dorm1", true))
	muebles.append(_mueble_ext("espejo_dorm1", &"espejo_01", Vector2(x_r1 - 0.28, z_pas_sur - 0.65), PI * 0.5, sl, var_mob, "p0_dorm1", true))
	muebles.append(_mueble_ext("alfombra_d1", &"alfombra_02", Vector2((x_izq_res + x_r1) * 0.5, (-hd + z_pas_sur) * 0.5), 0.0, sl, var_mob, "p0_dorm1", true))

	# Dormitorio 2
	muebles.append(_mueble_ext("cama_dorm2", id_cama2, Vector2(x_r1 + 0.72, -hd + 1.14), PI, sl, var_mob, "p0_dorm2"))
	muebles.append(_mueble_ext("escritorio_dorm2", id_escritorio, Vector2(x_r2 - 0.78, -hd + 0.46), PI, sl, var_mob, "p0_dorm2"))
	muebles.append(_mueble_ext("silla_dorm2", &"silla_oficina_01", Vector2(x_r2 - 0.78, -hd + 1.16), 0.0, sl, var_mob, "p0_dorm2"))
	muebles.append(_mueble_ext("estante_dorm2", &"estanteria_01", Vector2(x_r1 + 0.36, z_pas_sur - 0.62), -PI * 0.5, sl, var_mob, "p0_dorm2", true))

	# Baño familiar
	var ancho_bano := absf(x_der_res - x_r2)
	var id_ducha_fam := &"tina_01" if ancho_bano >= 2.35 else &"ducha_01"
	muebles.append(_mueble_ext("inodoro_bano", &"inodoro_01", Vector2(x_r2 + 0.58, -hd + 0.48), PI, sl, var_mob, "p0_bano"))
	muebles.append(_mueble_ext("lavamanos_bano", &"lavamanos_02", Vector2(x_der_res - 0.44, z_pas_sur - 0.75), PI * 0.5, sl, var_mob, "p0_bano"))
	muebles.append(_mueble_ext("ducha_bano", id_ducha_fam, Vector2(x_der_res - 0.62, -hd + 0.62), PI, sl, var_mob, "p0_bano"))
	muebles.append(_mueble_ext("mueble_bano_f", &"mueble_bano_01", Vector2(x_r2 + 0.38, z_pas_sur - 0.75), -PI * 0.5, sl, var_mob, "p0_bano", true))

	luces.append(_luz("luz_living", 0, Vector2((x_izq_res + x_div_frente) * 0.5, (z_pas_sur + z_frente) * 0.5), Vector2(x_puerta_can + 0.75, z_frente - 0.16), sl, true))
	luces.append(_luz("luz_cocina", 0, Vector2((x_div_frente + x_der_res) * 0.5, (z_pas_nor + z_frente) * 0.5), Vector2(x_div_frente + 0.18, (z_pas_nor + z_frente) * 0.5 + 0.65), sl, true))
	luces.append(_luz("luz_pasillo", 0, Vector2((x_div_frente + x_der_res) * 0.5, 0.0), Vector2(x_div_frente + 0.18, 0.0), sl, true))
	luces.append(_luz("luz_dorm1", 0, Vector2((x_izq_res + x_r1) * 0.5, (-hd + z_pas_sur) * 0.5), Vector2((x_izq_res + x_r1) * 0.5 - 0.35, z_pas_sur - 0.16), sl, false))
	luces.append(_luz("luz_dorm2", 0, Vector2((x_r1 + x_r2) * 0.5, (-hd + z_pas_sur) * 0.5), Vector2(x_p_dorm2 - 0.55, z_pas_sur - 0.16), sl, false))
	luces.append(_luz("luz_bano", 0, Vector2((x_r2 + x_der_res) * 0.5, (-hd + z_pas_sur) * 0.5), Vector2((x_r2 + x_der_res) * 0.5 - 0.52, z_pas_sur - 0.16), sl, false))

	out["plantas"].append({
		"nivel": 0,
		"y_piso": ALTURA_LOSA_PB,
		"altura_muro": ALTURA_MURO_PB,
		"habitaciones": habitaciones,
		"paredes": paredes,
		"puertas": puertas,
		"ventanas": ventanas,
		"muebles": muebles,
		"luces": luces,
	})


func _construir_dos_pisos(
	out: Dictionary,
	hw: float,
	hd: float,
	z_frente: float,
	x_puerta_can: float,
	sl: float,
	tiene_garaje: bool,
	ala_gar: float,
	_tipo: String,
	rng: RandomNumberGenerator
) -> void:
	var var_mob := rng.randi_range(0, 3)
	var gar_integrado := tiene_garaje and ala_gar >= 3.0
	var x_der_res := (hw - ala_gar) if gar_integrado else hw
	var x_izq_res := -hw
	var w_res := x_der_res - x_izq_res

	var ancho_esc := 1.12
	var largo_esc := 3.30
	var x_der_pas_sup := x_der_res - clampf(w_res * 0.28, 2.25, 3.35)
	var x_esc := x_der_pas_sup - ancho_esc * 0.5 - 0.08
	var x_izq_pas_sup := x_esc - ancho_esc * 0.5 - 1.35

	var hueco_can := Rect2(x_esc - ancho_esc * 0.5 - 0.06, -largo_esc * 0.5 - 0.04, ancho_esc + 0.12, largo_esc + 0.08)
	out["hueco_entrepiso"] = _rect_m(hueco_can.position.x, hueco_can.position.y, hueco_can.end.x, hueco_can.end.y, sl)
	out["escaleras"].append({
		"id": "escalera_principal",
		"nivel_origen": 0,
		"nivel_destino": 1,
		"pos": Vector2(x_esc * sl, 0.0),
		"rot_y": 0.0,
		"ancho": ancho_esc,
		"largo": largo_esc,
		"altura": ALTURA_PISO_1 - ALTURA_LOSA_PB,
	})

	# ==================== PLANTA BAJA (NIVEL 0) ====================
	var habs0: Array[Dictionary] = []
	var muros0: Array[Dictionary] = []
	var puertas0: Array[Dictionary] = []
	var vents0: Array[Dictionary] = []
	var muebles0: Array[Dictionary] = []
	var luces0: Array[Dictionary] = []

	var x_div_pb := x_der_pas_sup
	var z_div_pb := -0.25

	habs0.append(_hab("p0_living_hall", "Living-Comedor y Hall", "living", 0, _rect_m(x_izq_res, -hd, x_div_pb, z_frente, sl), "madera"))
	habs0.append(_hab("p0_cocina", "Cocina", "cocina", 0, _rect_m(x_div_pb, z_div_pb, x_der_res, z_frente, sl), "ceramica"))
	habs0.append(_hab("p0_bano_pb", "Baño planta baja", "bano", 0, _rect_m(x_div_pb, -hd, x_der_res, z_div_pb, sl), "ceramica_bano"))

	_agregar_perimetro(muros0, -hw, -hd, hw, z_frente, sl, ALTURA_MURO_PB)
	muros0.append(_pared("pb_div_x", Vector2(x_div_pb, -hd), Vector2(x_div_pb, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
	muros0.append(_pared("pb_div_z", Vector2(x_div_pb, z_div_pb), Vector2(x_der_res, z_div_pb), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))

	if gar_integrado:
		habs0.append(_hab("p0_garaje", "Garaje integrado", "garaje", 0, _rect_m(x_der_res, -hd, hw, z_frente, sl), "hormigon"))
		muros0.append(_pared("pb_gar_div", Vector2(x_der_res, -hd), Vector2(x_der_res, z_frente), sl, ALTURA_MURO_PB, GROSOR_MURO_INT, false, Vector2.ZERO))
		puertas0.append(_puerta("porton_garaje", "ext_frente", Vector2((x_der_res + hw) * 0.5, z_frente), 0.0, sl, 2.50, 2.20, true, true, -1.0))
		puertas0.append(_puerta("puerta_gar_coc", "pb_gar_div", Vector2(x_der_res, (z_div_pb + z_frente) * 0.5), PI * 0.5, sl, 0.86, 2.06, false, false, -1.0))
		luces0.append(_luz("luz_garaje", 0, Vector2((x_der_res + hw) * 0.5, 0.0), Vector2(x_der_res + 0.22, (z_div_pb + z_frente) * 0.5 + 0.65), sl, false))
		muebles0.append(_mueble_ext("lavadora_pb_gar", &"lavadora_01", Vector2(hw - 0.44, -hd + 0.58), PI * 0.5, sl, var_mob, "p0_garaje", true))
		muebles0.append(_mueble_ext("estante_pb_gar", &"estanteria_01", Vector2(hw - 0.36, -hd + 1.65), PI * 0.5, sl, var_mob, "p0_garaje", true))

	puertas0.append(_puerta("puerta_principal", "ext_frente", Vector2(x_puerta_can, z_frente), 0.0, sl, 1.06, 2.15, true, false, 1.0))
	if _tipo == "R07":
		puertas0.append(_puerta("puerta_secundaria_frente", "ext_frente", Vector2(-x_puerta_can, z_frente), 0.0, sl, 1.02, 2.15, true, false, 1.0))
	puertas0.append(_puerta("puerta_cocina", "pb_div_x", Vector2(x_div_pb, (z_div_pb + z_frente) * 0.5 + 0.20), PI * 0.5, sl, 0.88, 2.08, false, false, 1.0))
	puertas0.append(_puerta("puerta_bano_pb", "pb_div_x", Vector2(x_div_pb, (-hd + -1.85) * 0.5), PI * 0.5, sl, 0.82, 2.06, false, false, 1.0))

	var xv_pb := (x_izq_res + 1.25) if absf((x_izq_res + 1.25) - x_puerta_can) > 1.35 else (x_izq_pas_sup - 0.85)
	if absf(xv_pb - x_puerta_can) > 1.15:
		vents0.append(_ventana("vent_pb_living", "ext_frente", Vector2(xv_pb, z_frente), 0.0, sl, 1.45, 1.18, 0.88))
	if _tipo != "R07":
		vents0.append(_ventana("vent_pb_cocina", "ext_frente", Vector2((x_div_pb + x_der_res) * 0.5, z_frente), 0.0, sl, 1.20, 1.10, 0.94))
	vents0.append(_ventana("vent_pb_comedor", "ext_fondo", Vector2((x_izq_res + x_izq_pas_sup) * 0.5, -hd), PI, sl, 1.50, 1.20, 0.88))
	vents0.append(_ventana("vent_pb_bano", "ext_fondo", Vector2((x_div_pb + x_der_res) * 0.5, -hd), PI, sl, 0.72, 0.58, 1.48))

	# Mobiliario PB manteniendo completamente despejado el corredor de escalera [x_izq_pas_sup .. x_div_pb]
	var id_sofa_pb := _elegir(rng, [&"sofa_01", &"sofa_05", &"sofa_04"])
	var id_mesa_pb := _elegir(rng, [&"mesa_comedor_01", &"mesa_comedor_02"])
	var id_silla_pb := _elegir(rng, [&"silla_01", &"silla_03", &"silla_04"])
	muebles0.append(_mueble_ext("sofa_pb", id_sofa_pb, Vector2(x_izq_res + 0.60, 1.35), -PI * 0.5, sl, var_mob, "p0_living_hall"))
	muebles0.append(_mueble_ext("mesa_centro_pb", &"mesa_centro_01", Vector2(x_izq_res + 1.55, 1.35), PI * 0.5, sl, var_mob, "p0_living_hall", true))
	muebles0.append(_mueble_ext("alfombra_pb", &"alfombra_01", Vector2(x_izq_res + 1.55, 1.35), PI * 0.5, sl, var_mob, "p0_living_hall", true))
	muebles0.append(_mueble_ext("tv_pb", &"televisor_01", Vector2(x_izq_res + 2.52, 1.35), PI * 0.5, sl, var_mob, "p0_living_hall"))
	muebles0.append(_mueble_ext("lampara_pb", &"lampara_pie_01", Vector2(x_izq_res + 0.42, z_frente - 0.46), -PI * 0.25, sl, var_mob, "p0_living_hall", true))
	muebles0.append(_mueble_ext("cuadro_pb", &"cuadro_01", Vector2(x_izq_res + 0.14, 1.35), -PI * 0.5, sl, var_mob, "p0_living_hall", true, 1.55))

	var xm_com := (x_izq_res + x_izq_pas_sup) * 0.5
	muebles0.append(_mueble_ext("mesa_pb", id_mesa_pb, Vector2(xm_com, -hd + 1.55), 0.0, sl, var_mob, "p0_living_hall"))
	muebles0.append(_mueble_ext("silla_pb_1", id_silla_pb, Vector2(xm_com, -hd + 2.28), 0.0, sl, var_mob, "p0_living_hall"))
	muebles0.append(_mueble_ext("silla_pb_2", id_silla_pb, Vector2(xm_com, -hd + 0.82), PI, sl, var_mob, "p0_living_hall"))
	muebles0.append(_mueble_ext("silla_pb_3", id_silla_pb, Vector2(xm_com - 0.78, -hd + 1.55), -PI * 0.5, sl, var_mob, "p0_living_hall", true))
	muebles0.append(_mueble_ext("lamp_techo_pb_com", &"lampara_techo_01", Vector2(xm_com, -hd + 1.55), 0.0, sl, var_mob, "p0_living_hall", true, ALTURA_MURO_PB - 0.04))

	muebles0.append(_mueble_ext("refri_pb", &"refrigerador_02", Vector2(x_der_res - 0.48, z_div_pb + 0.58), PI * 0.5, sl, var_mob, "p0_cocina"))
	muebles0.append(_mueble_ext("cocina_pb", &"cocina_02", Vector2(x_der_res - 0.45, z_div_pb + 1.44), PI * 0.5, sl, var_mob, "p0_cocina"))
	muebles0.append(_mueble_ext("lava_pb", &"lavaplatos_01", Vector2(x_der_res - 0.45, z_div_pb + 2.38), PI * 0.5, sl, var_mob, "p0_cocina"))
	muebles0.append(_mueble_ext("despensa_pb", &"despensa_01", Vector2(x_der_res - 0.42, z_frente - 0.48), PI * 0.5, sl, var_mob, "p0_cocina", true))
	muebles0.append(_mueble_ext("aereo_pb", &"mueble_aereo_01", Vector2(x_der_res - 0.28, z_div_pb + 1.90), PI * 0.5, sl, var_mob, "p0_cocina", true))

	muebles0.append(_mueble_ext("inodoro_pb", &"inodoro_02", Vector2(x_der_res - 0.52, -hd + 0.48), PI, sl, var_mob, "p0_bano_pb"))
	muebles0.append(_mueble_ext("lavamanos_pb", &"lavamanos_01", Vector2(x_der_res - 0.42, z_div_pb - 0.72), PI * 0.5, sl, var_mob, "p0_bano_pb"))
	muebles0.append(_mueble_ext("ducha_pb", &"ducha_01", Vector2(x_div_pb + 0.62, -hd + 0.58), PI, sl, var_mob, "p0_bano_pb"))

	luces0.append(_luz("luz_pb_living", 0, Vector2((x_izq_res + x_div_pb) * 0.5, 0.0), Vector2(x_puerta_can + 0.72, z_frente - 0.16), sl, true))
	luces0.append(_luz("luz_pb_cocina", 0, Vector2((x_div_pb + x_der_res) * 0.5, (z_div_pb + z_frente) * 0.5), Vector2(x_div_pb + 0.18, (z_div_pb + z_frente) * 0.5 + 0.75), sl, true))
	luces0.append(_luz("luz_pb_bano", 0, Vector2((x_div_pb + x_der_res) * 0.5, (-hd + z_div_pb) * 0.5), Vector2(x_div_pb + 0.18, (-hd + -1.85) * 0.5 + 0.55), sl, false))

	out["plantas"].append({
		"nivel": 0,
		"y_piso": ALTURA_LOSA_PB,
		"altura_muro": ALTURA_MURO_PB,
		"habitaciones": habs0,
		"paredes": muros0,
		"puertas": puertas0,
		"ventanas": vents0,
		"muebles": muebles0,
		"luces": luces0,
	})

	# ==================== PLANTA ALTA (NIVEL 1) ====================
	var habs1: Array[Dictionary] = []
	var muros1: Array[Dictionary] = []
	var puertas1: Array[Dictionary] = []
	var vents1: Array[Dictionary] = []
	var muebles1: Array[Dictionary] = []
	var luces1: Array[Dictionary] = []

	var z_div_pa := 0.10
	habs1.append(_hab("p1_pasillo", "Pasillo superior", "pasillo", 1, _rect_m(x_izq_pas_sup, -hd, x_der_pas_sup, z_frente, sl), "madera"))
	habs1.append(_hab("p1_dorm_princ", "Dormitorio principal", "dormitorio", 1, _rect_m(x_izq_res, -hd, x_izq_pas_sup, z_div_pa, sl), "madera"))
	habs1.append(_hab("p1_dorm_sec", "Dormitorio secundario", "dormitorio", 1, _rect_m(x_izq_res, z_div_pa, x_izq_pas_sup, z_frente, sl), "madera"))
	habs1.append(_hab("p1_bano_sup", "Baño superior", "bano", 1, _rect_m(x_der_pas_sup, -hd, x_der_res, z_frente, sl), "ceramica_bano"))

	_agregar_perimetro(muros1, x_izq_res, -hd, x_der_res, z_frente, sl, ALTURA_MURO_PA)
	muros1.append(_pared("pa_pas_izq", Vector2(x_izq_pas_sup, -hd), Vector2(x_izq_pas_sup, z_frente), sl, ALTURA_MURO_PA, GROSOR_MURO_INT, false, Vector2.ZERO))
	muros1.append(_pared("pa_pas_der", Vector2(x_der_pas_sup, -hd), Vector2(x_der_pas_sup, z_frente), sl, ALTURA_MURO_PA, GROSOR_MURO_INT, false, Vector2.ZERO))
	muros1.append(_pared("pa_div_dorms", Vector2(x_izq_res, z_div_pa), Vector2(x_izq_pas_sup, z_div_pa), sl, ALTURA_MURO_PA, GROSOR_MURO_INT, false, Vector2.ZERO))

	var z_descanso_puerta := (-hd + (-largo_esc * 0.5 - 0.10)) * 0.5
	puertas1.append(_puerta("puerta_pa_dorm1", "pa_pas_izq", Vector2(x_izq_pas_sup, z_descanso_puerta), PI * 0.5, sl, 0.88, 2.08, false, false, -1.0))
	puertas1.append(_puerta("puerta_pa_dorm2", "pa_pas_izq", Vector2(x_izq_pas_sup, (z_div_pa + z_frente) * 0.5), PI * 0.5, sl, 0.88, 2.08, false, false, -1.0))
	puertas1.append(_puerta("puerta_pa_bano", "pa_pas_der", Vector2(x_der_pas_sup, z_descanso_puerta), PI * 0.5, sl, 0.82, 2.06, false, false, 1.0))

	vents1.append(_ventana("vent_pa_dorm2_frente", "ext_frente", Vector2((x_izq_res + x_izq_pas_sup) * 0.5, z_frente), 0.0, sl, 1.50, 1.20, 0.88))
	vents1.append(_ventana("vent_pa_pasillo_frente", "ext_frente", Vector2((x_izq_pas_sup + x_der_pas_sup) * 0.5, z_frente), 0.0, sl, 1.15, 1.15, 0.92))
	vents1.append(_ventana("vent_pa_dorm1_fondo", "ext_fondo", Vector2((x_izq_res + x_izq_pas_sup) * 0.5, -hd), PI, sl, 1.50, 1.20, 0.88))
	vents1.append(_ventana("vent_pa_bano_fondo", "ext_fondo", Vector2((x_der_pas_sup + x_der_res) * 0.5, -hd), PI, sl, 0.85, 0.75, 1.30))

	# Mobiliario 2° piso
	var id_cama_pa1 := _elegir(rng, [&"cama_doble_01", &"cama_doble_02", &"cama_doble_03"])
	var id_cama_pa2 := _elegir(rng, [&"cama_simple_01", &"cama_simple_03", &"cama_camarote_01"])
	muebles1.append(_mueble_ext("cama_pa_dorm1", id_cama_pa1, Vector2(x_izq_res + 1.18, -hd + 1.18), PI, sl, var_mob, "p1_dorm_princ"))
	muebles1.append(_mueble_ext("velador_pa_d1", &"velador_01", Vector2(x_izq_res + 2.22, -hd + 0.38), PI, sl, var_mob, "p1_dorm_princ", true))
	muebles1.append(_mueble_ext("armario_pa_dorm1", &"armario_02", Vector2(x_izq_res + 0.44, z_div_pa - 0.86), -PI * 0.5, sl, var_mob, "p1_dorm_princ"))
	muebles1.append(_mueble_ext("tv_pa_dorm1", &"televisor_02", Vector2(x_izq_res + 2.40, z_div_pa - 0.34), 0.0, sl, var_mob, "p1_dorm_princ"))
	muebles1.append(_mueble_ext("alfombra_pa_d1", &"alfombra_02", Vector2((x_izq_res + x_izq_pas_sup) * 0.5, (-hd + z_div_pa) * 0.5), 0.0, sl, var_mob, "p1_dorm_princ", true))

	muebles1.append(_mueble_ext("cama_pa_dorm2", id_cama_pa2, Vector2(x_izq_res + 0.72, z_frente - 1.15), 0.0, sl, var_mob, "p1_dorm_sec"))
	muebles1.append(_mueble_ext("escritorio_pa_dorm2", &"escritorio_pc_01", Vector2(x_izq_res + 2.35, z_frente - 0.46), 0.0, sl, var_mob, "p1_dorm_sec"))
	muebles1.append(_mueble_ext("silla_pa_dorm2", &"silla_oficina_02", Vector2(x_izq_res + 2.35, z_frente - 1.18), PI, sl, var_mob, "p1_dorm_sec"))
	muebles1.append(_mueble_ext("comoda_pa_dorm2", &"comoda_02", Vector2(x_izq_res + 0.44, z_div_pa + 0.72), -PI * 0.5, sl, var_mob, "p1_dorm_sec", true))

	muebles1.append(_mueble_ext("inodoro_pa", &"inodoro_01", Vector2(x_der_res - 0.52, -hd + 0.52), PI, sl, var_mob, "p1_bano_sup"))
	muebles1.append(_mueble_ext("lavamanos_pa", &"lavamanos_02", Vector2(x_der_res - 0.44, 0.0), PI * 0.5, sl, var_mob, "p1_bano_sup"))
	muebles1.append(_mueble_ext("ducha_pa", &"tina_01", Vector2(x_der_res - 0.58, z_frente - 0.85), PI * 0.5, sl, var_mob, "p1_bano_sup"))
	muebles1.append(_mueble_ext("espejo_pa", &"espejo_01", Vector2(x_der_res - 0.24, 0.95), PI * 0.5, sl, var_mob, "p1_bano_sup", true))

	luces1.append(_luz("luz_pa_pasillo", 1, Vector2((x_izq_pas_sup + x_der_pas_sup) * 0.5, -hd + 1.05), Vector2(x_izq_pas_sup + 0.22, -largo_esc * 0.5 - 0.25), sl, true))
	luces1.append(_luz("luz_pa_dorm1", 1, Vector2((x_izq_res + x_izq_pas_sup) * 0.5, (-hd + z_div_pa) * 0.5), Vector2(x_izq_pas_sup - 0.18, z_descanso_puerta + 0.62), sl, false))
	luces1.append(_luz("luz_pa_dorm2", 1, Vector2((x_izq_res + x_izq_pas_sup) * 0.5, (z_div_pa + z_frente) * 0.5), Vector2(x_izq_pas_sup - 0.18, (z_div_pa + z_frente) * 0.5 - 0.62), sl, false))
	luces1.append(_luz("luz_pa_bano", 1, Vector2((x_der_pas_sup + x_der_res) * 0.5, 0.0), Vector2(x_der_pas_sup + 0.18, z_descanso_puerta + 0.58), sl, false))

	out["plantas"].append({
		"nivel": 1,
		"y_piso": ALTURA_PISO_1,
		"altura_muro": ALTURA_MURO_PA,
		"rect_losa": _rect_m(x_izq_res, -hd, x_der_res, z_frente, sl),
		"habitaciones": habs1,
		"paredes": muros1,
		"puertas": puertas1,
		"ventanas": vents1,
		"muebles": muebles1,
		"luces": luces1,
	})


func _encajar_mobiliario_planta(planta: Dictionary, hueco_esc: Rect2, proteger_hall_peq: bool = false) -> void:
	var adapt := _obtener_adaptador_huellas()
	var habs_por_id: Dictionary = {}
	for h: Dictionary in planta.get("habitaciones", []):
		habs_por_id[str(h["id"])] = h

	var zonas_despeje: Array[Rect2] = []
	for pt: Dictionary in planta.get("puertas", []):
		var pp: Vector2 = pt["pos"]
		var r_v := maxf(0.56, float(pt.get("ancho", 0.90)) * 0.50)
		zonas_despeje.append(Rect2(pp - Vector2(r_v, r_v), Vector2(r_v * 2.0, r_v * 2.0)))
	if hueco_esc.size.x > 0.1 and hueco_esc.size.y > 0.1:
		zonas_despeje.append(hueco_esc.grow(0.32))
	if proteger_hall_peq and int(planta.get("nivel", 0)) == 0:
		zonas_despeje.append(Rect2(Vector2(-1.45, 0.25), Vector2(2.90, 1.45)))

	var ocupados_solidos: Array[Rect2] = []
	var filtrados: Array[Dictionary] = []

	for mb: Dictionary in planta.get("muebles", []):
		var cat_id: StringName = mb["id"]
		var id_s := String(cat_id)
		var pos: Vector2 = mb["pos"]
		var rot_y := float(mb.get("rot_y", 0.0))
		var opcional := bool(mb.get("opcional", false))
		var y_off := float(mb.get("y_offset", 0.0))

		var hab_id := str(mb.get("hab_id", ""))
		var hab: Dictionary = habs_por_id.get(hab_id, {})
		if hab.is_empty():
			for h_cand: Dictionary in planta.get("habitaciones", []):
				if (h_cand["rect"] as Rect2).grow(0.05).has_point(pos):
					hab = h_cand
					break
		if hab.is_empty():
			if not opcional:
				filtrados.append(mb)
			continue

		var r_hab: Rect2 = hab["rect"]
		var margen_muro := 0.03 if id_s.begins_with("cuadro_") else 0.095
		var r_neto := r_hab.grow(-margen_muro)
		if r_neto.size.x <= 0.35 or r_neto.size.y <= 0.35:
			continue

		var huella: Vector2 = adapt.call("huella_de", cat_id)
		var ext := _semiextension_rotada(huella, rot_y)

		# Si un mueble principal excede la dimensión neta de una habitación compacta, sustituirlo por su variante compacta.
		if (ext.x * 2.0 > r_neto.size.x or ext.y * 2.0 > r_neto.size.y):
			if opcional:
				continue
			cat_id = _sustituto_compacto(cat_id)
			mb["id"] = cat_id
			id_s = String(cat_id)
			huella = adapt.call("huella_de", cat_id)
			ext = _semiextension_rotada(huella, rot_y)
			if ext.x * 2.0 > r_neto.size.x or ext.y * 2.0 > r_neto.size.y:
				continue

		pos.x = clampf(pos.x, r_neto.position.x + ext.x, r_neto.end.x - ext.x)
		pos.y = clampf(pos.y, r_neto.position.y + ext.y, r_neto.end.y - ext.y)
		var caja := Rect2(pos - ext, ext * 2.0)

		var es_alfombra_o_alto := (
			id_s.begins_with("alfombra_")
			or id_s.begins_with("lampara_techo_")
			or id_s.begins_with("planta_interior_02")
			or id_s.begins_with("cuadro_")
			or id_s.begins_with("mueble_aereo_")
			or y_off >= 0.42
		)
		var es_silla := id_s.begins_with("silla") or id_s.begins_with("taburete") or id_s.begins_with("piso_bar")

		if not es_alfombra_o_alto:
			var choca_vano := false
			for zd: Rect2 in zonas_despeje:
				if caja.intersects(zd):
					choca_vano = true
					break
			if choca_vano and opcional:
				continue

		if not es_alfombra_o_alto and not es_silla:
			var solapa := false
			var caja_chk := caja.grow(-0.03)
			for r_oc: Rect2 in ocupados_solidos:
				if caja_chk.intersects(r_oc):
					solapa = true
					break
			if solapa and opcional:
				continue
			ocupados_solidos.append(caja)

		mb["pos"] = pos
		filtrados.append(mb)

	planta["muebles"] = filtrados


static func _semiextension_rotada(huella: Vector2, rot_y: float) -> Vector2:
	var c := absf(cos(rot_y))
	var s := absf(sin(rot_y))
	return Vector2(c * huella.x + s * huella.y, s * huella.x + c * huella.y) * 0.5


static func _sustituto_compacto(id: StringName) -> StringName:
	var s := String(id)
	if s.begins_with("sofa_"):
		return &"sillon_01"
	if s.begins_with("cama_doble_") or s == "cama_madera_01":
		return &"cama_simple_01"
	if s.begins_with("mesa_comedor_"):
		return &"mesa_comedor_02"
	if s.begins_with("armario_"):
		return &"armario_01"
	if s == "tina_01":
		return &"ducha_02"
	return id


static func _agregar_perimetro(paredes: Array[Dictionary], x0: float, z0: float, x1: float, z1: float, sl: float, h: float) -> void:
	paredes.append(_pared("ext_frente", Vector2(x0, z1), Vector2(x1, z1), sl, h, GROSOR_MURO_EXT, true, Vector2(0.0, 1.0)))
	paredes.append(_pared("ext_fondo", Vector2(x0, z0), Vector2(x1, z0), sl, h, GROSOR_MURO_EXT, true, Vector2(0.0, -1.0)))
	paredes.append(_pared("ext_izq", Vector2(x0, z0), Vector2(x0, z1), sl, h, GROSOR_MURO_EXT, true, Vector2(-1.0, 0.0)))
	paredes.append(_pared("ext_der", Vector2(x1, z0), Vector2(x1, z1), sl, h, GROSOR_MURO_EXT, true, Vector2(1.0, 0.0)))


static func _rect_m(x0: float, z0: float, x1: float, z1: float, sl: float) -> Rect2:
	var ax := minf(x0 * sl, x1 * sl)
	var bx := maxf(x0 * sl, x1 * sl)
	var az := minf(z0, z1)
	var bz := maxf(z0, z1)
	return Rect2(Vector2(ax, az), Vector2(bx - ax, bz - az))


static func _hab(id: String, nombre: String, cat: String, nivel: int, rect: Rect2, mat_suelo: String) -> Dictionary:
	return {
		"id": id,
		"nombre": nombre,
		"categoria": cat,
		"nivel": nivel,
		"rect": rect,
		"centro": rect.get_center(),
		"material_suelo": mat_suelo,
	}


static func _pared(id: String, a_can: Vector2, b_can: Vector2, sl: float, altura: float, grosor: float, es_ext: bool, normal_can: Vector2) -> Dictionary:
	var pa := Vector2(a_can.x * sl, a_can.y)
	var pb := Vector2(b_can.x * sl, b_can.y)
	var n_out := Vector2(normal_can.x * sl, normal_can.y)
	return {
		"id": id,
		"a": pa,
		"b": pb,
		"altura": altura,
		"grosor": grosor,
		"es_exterior": es_ext,
		"normal_exterior": n_out,
	}


static func _puerta(id: String, pared_id: String, pos_can: Vector2, rot_can: float, sl: float, ancho: float, alto: float, es_ext: bool, es_porton: bool, sentido: float) -> Dictionary:
	var rot_m := rot_can if sl > 0.0 else (-rot_can)
	return {
		"id": id,
		"pared_id": pared_id,
		"pos": Vector2(pos_can.x * sl, pos_can.y),
		"rot_y": rot_m,
		"ancho": ancho,
		"alto": alto,
		"es_exterior": es_ext,
		"es_porton": es_porton,
		"sentido": sentido * sl,
	}


static func _ventana(id: String, pared_id: String, pos_can: Vector2, rot_can: float, sl: float, ancho: float, alto: float, antepecho: float) -> Dictionary:
	var rot_m := rot_can if sl > 0.0 else (-rot_can)
	return {
		"id": id,
		"pared_id": pared_id,
		"pos": Vector2(pos_can.x * sl, pos_can.y),
		"rot_y": rot_m,
		"ancho": ancho,
		"alto": alto,
		"antepecho": antepecho,
	}


static func _mueble(id_inst: String, catalogo_id: StringName, pos_can: Vector2, rot_can: float, sl: float, variante: int) -> Dictionary:
	return _mueble_ext(id_inst, catalogo_id, pos_can, rot_can, sl, variante, "", false, 0.0)


static func _mueble_ext(
	id_inst: String,
	catalogo_id: StringName,
	pos_can: Vector2,
	rot_can: float,
	sl: float,
	variante: int,
	hab_id: String = "",
	opcional: bool = false,
	y_offset: float = 0.0
) -> Dictionary:
	var rot_m := rot_can if sl > 0.0 else (-rot_can)
	return {
		"instancia_id": id_inst,
		"id": catalogo_id,
		"pos": Vector2(pos_can.x * sl, pos_can.y),
		"rot_y": rot_m,
		"variante": variante,
		"hab_id": hab_id,
		"opcional": opcional,
		"y_offset": y_offset,
	}


static func _luz(id: String, nivel: int, pos_luz_can: Vector2, pos_sw_can: Vector2, sl: float, encendida_ini: bool) -> Dictionary:
	return {
		"id": id,
		"nivel": nivel,
		"pos_luz": Vector2(pos_luz_can.x * sl, pos_luz_can.y),
		"pos_interruptor": Vector2(pos_sw_can.x * sl, pos_sw_can.y),
		"encendida": encendida_ini,
	}
