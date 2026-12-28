extends RefCounted
## Arquitectura paramétrica de proporciones y puntos de anclaje para vehículos V2.
## Respeta estrictamente largo, batalla, semiancho (w), cintura (h), techo, radio y suspensión
## del catálogo para no contradecir colisiones ni tráfico de la simulación 02C.

const _TIPOS_LLANTA := [
	"acero", "tapacubos", "cinco_radios", "seis_radios", "multirradio",
	"deportiva", "comercial", "todoterreno", "pesado"
]

static func _clamp_vol(v: float, min_v: float, max_v: float) -> float:
	return clampf(v, min_v, max_v)

## Resuelve un perfil paramétrico coherente y un diccionario de anclajes exactos.
static func resolver(def: Dictionary, v: Dictionary) -> Dictionary:
	var id: int = int(def.id)
	var forma: String = str(def.forma)
	var familia: String = str(def.familia)
	var largo: float = float(def.largo)
	var l: float = largo * 0.5
	var batalla: float = float(def.batalla)
	var eje: float = batalla * 0.5
	var w: float = float(def.w)
	var h: float = float(def.h)
	var techo: float = float(def.techo)
	var radio: float = float(def.radio)
	var susp: float = float(def.suspension)
	var anio: int = int(v.get("anio", 2012))
	var gen: int = 0 if anio < 2001 else (1 if anio < 2013 else 2)

	# Variación paramétrica discreta y físicamente plausible dentro del perfil base.
	var var_carr: int = int(v.get("variante_carroceria", 0))
	var d_cintura := 0.0
	var d_techo := 0.0
	var d_nariz := 0.0
	match var_carr % 3:
		1:
			d_cintura = 0.015
			d_nariz = -0.02
		2:
			d_cintura = -0.012
			d_techo = 0.012
			d_nariz = 0.02

	if bool(def.pesado) or forma in ["bus", "articulado", "dos_pisos", "ambulancia", "escolar", "escarabajo", "kombi"]:
		d_cintura = 0.0
		d_techo = 0.0
		d_nariz = 0.0

	var y_suelo := 0.16 + susp * 0.55
	var y_cintura := h + d_cintura
	var y_techo := techo + d_techo

	# Zonas longitudinales de ejes dentro del largo físico real.
	var z_del := -eje
	var z_tras := eje
	if bool(def.pesado) and not forma in ["bus", "articulado", "dos_pisos"]:
		z_del = -l + maxf(1.25, radio * 2.55)
		z_tras = l - maxf(1.30, radio * 2.65)
	elif forma in ["bus", "articulado", "dos_pisos"]:
		z_del = -l + maxf(1.65, radio * 3.55)
		z_tras = l - maxf(1.80, radio * 3.75)

	# Cabina: base del parabrisas (z_cab_f), inicio del techo (z_rf_f), fin del techo (z_rf_r), base luneta (z_cab_r).
	var z_cab_f := float(def.get("frente_z", -l * 0.55)) + d_nariz
	var z_cab_r := float(def.get("atras_z", l * 0.72))
	var x_rf := w * 0.79
	var x_cab_b := w * 0.91
	var inc_parabrisas := 0.52
	var inc_luneta := 0.44
	var curva_techo := 0.045
	var flare := false
	var perfil_neumatico := "convencional"
	var estilo_optica: String = str(def.optica)
	var estilo_parrilla: String = str(def.frente)
	var estilo_parachoques: String = str(def.parachoques)
	var es_deportivo := familia == "deportivos" or id in [8, 56, 58]

	match forma:
		"sedan", "taxi", "colectivo", "patrulla":
			inc_parabrisas = 0.58 if gen >= 1 else 0.48
			inc_luneta = 0.56 if gen >= 1 else 0.44
			curva_techo = 0.045 if gen >= 1 else 0.025
			x_rf = w * (0.76 if gen >= 1 else 0.79)
			perfil_neumatico = "convencional"
			if gen == 0 and id in [21, 23, 24, 55]:
				estilo_optica = "clasica" if forma != "patrulla" else estilo_optica
			elif gen == 2 and id in [21, 23]:
				estilo_optica = "moderna"
		"hatch":
			inc_parabrisas = 0.52 if gen >= 1 else 0.44
			inc_luneta = 0.24 if gen == 0 else 0.30
			curva_techo = 0.050
			x_rf = w * 0.80
			z_cab_r = minf(l - 0.14, maxf(z_cab_r, l * 0.78))
			perfil_neumatico = "convencional"
			if id == 22 or id == 25:
				inc_luneta = 0.19
				z_cab_r = l - 0.10
		"suv":
			inc_parabrisas = 0.46 if id not in [28, 30, 57] else 0.20
			inc_luneta = 0.24 if id not in [28, 30, 57] else 0.08
			curva_techo = 0.038 if id not in [28, 30, 57] else 0.015
			x_rf = w * (0.82 if id not in [28, 30, 57] else 0.88)
			flare = true
			perfil_neumatico = "todoterreno" if id in [28, 30, 57] else "alto"
			z_cab_r = minf(l - 0.12, maxf(z_cab_r, l * 0.82))
		"wagon":
			inc_parabrisas = 0.50
			inc_luneta = 0.26
			curva_techo = 0.038
			x_rf = w * 0.80
			z_cab_r = minf(l - 0.12, maxf(z_cab_r, l * 0.84))
			flare = (id == 31)
			perfil_neumatico = "alto" if id == 31 else "convencional"
		"minivan":
			inc_parabrisas = 0.58
			inc_luneta = 0.18
			curva_techo = 0.042
			x_rf = w * 0.84
			z_cab_r = minf(l - 0.10, l * 0.88)
			perfil_neumatico = "convencional"
		"coupe":
			inc_parabrisas = 0.62
			inc_luneta = 0.72 if id in [17, 18, 56] else 0.64
			curva_techo = 0.048
			x_rf = w * 0.73
			perfil_neumatico = "bajo"
			flare = id in [14, 17, 56, 58]
		"pickup", "doble_cab", "seguridad":
			inc_parabrisas = 0.42
			inc_luneta = 0.06
			curva_techo = 0.032
			x_rf = w * 0.82
			flare = true
			perfil_neumatico = "todoterreno" if id in [26, 27, 29] else "alto"
		"van":
			inc_parabrisas = 0.36
			inc_luneta = 0.04
			curva_techo = 0.035
			x_rf = w * 0.88
			perfil_neumatico = "comercial"
		_:
			perfil_neumatico = "comercial" if bool(def.pesado) else "convencional"

	if es_deportivo and id in [14, 15, 16, 17, 18, 19, 58]:
		perfil_neumatico = "bajo"
	if id == 14:
		# Exactitud de silueta Skyline GT-R R34 V3
		z_cab_f = -0.78
		z_cab_r = 1.34
		x_rf = 0.68
		x_cab_b = 0.85
		y_cintura = 0.86
		y_techo = 1.32
		inc_parabrisas = 0.56
		inc_luneta = 0.78
		z_del = -1.32
		z_tras = 1.35
		flare = false

	# Limitar techos para evitar que la luneta o el parabrisas se crucen en autos cortos.
	var z_rf_f := _clamp_vol(z_cab_f + inc_parabrisas, -l + 0.55, z_cab_r - 0.55)
	var z_rf_r := _clamp_vol(z_cab_r - inc_luneta, z_rf_f + 0.35, l - 0.14)
	if forma in ["pickup", "doble_cab", "seguridad"]:
		z_rf_r = _clamp_vol(z_cab_r - 0.08, z_rf_f + 0.38, z_cab_r - 0.04)

	var y_morro := y_cintura - (0.14 if es_deportivo else (0.09 if forma in ["sedan", "hatch", "wagon", "coupe", "taxi", "colectivo", "patrulla"] else 0.05))
	if forma in ["bus", "articulado", "dos_pisos", "kombi", "van", "escolar"]:
		y_morro = y_cintura - 0.02
	if id == 14:
		y_morro = 0.65

	# Anclajes de componentes clave.
	var px_rueda := w - (0.11 if not bool(def.pesado) else 0.14)
	var y_faro_del := lerpf(y_suelo + 0.18, y_morro, 0.76)
	var y_faro_tras := lerpf(y_suelo + 0.22, y_cintura, 0.72)
	var y_par_del := maxf(y_suelo + 0.16, 0.36 + susp * 0.45)
	var y_par_tras := maxf(y_suelo + 0.18, 0.39 + susp * 0.45)
	if bool(def.pesado):
		y_faro_del = lerpf(0.45, y_cintura, 0.48)
		y_faro_tras = 0.78
		y_par_del = 0.42
		y_par_tras = 0.46

	var anclajes := {
		"z_del": z_del,
		"z_tras": z_tras,
		"x_rueda": px_rueda,
		"y_rueda": radio,
		"z_frente": -l,
		"z_cola": l,
		"y_parrilla": lerpf(y_par_del + 0.12, y_morro, 0.56),
		"y_faro_del": y_faro_del,
		"y_faro_tras": y_faro_tras,
		"y_par_del": y_par_del,
		"y_par_tras": y_par_tras,
		"matricula_del": Vector3(0.0, maxf(0.28, y_par_del - 0.02), -l - 0.095),
		"matricula_tras": Vector3(0.0, maxf(0.40, y_par_tras + 0.12), l + 0.075),
		"retrovisor_z": z_cab_f + 0.18,
		"retrovisor_y": y_cintura + 0.05,
		"escape": Vector3(w * 0.54, maxf(0.18, y_suelo + 0.05), l + 0.02),
		"antena": Vector3(0.0, y_techo + curva_techo * 0.5, z_rf_r - 0.18),
		"techo_centro_z": (z_rf_f + z_rf_r) * 0.5,
		"techo_largo": maxf(0.5, z_rf_r - z_rf_f),
		"aleron": Vector3(0.0, y_cintura + 0.02 if forma in ["coupe", "sedan", "patrulla"] else y_techo, l - 0.18 if forma in ["coupe", "sedan", "patrulla"] else z_rf_r + 0.04),
	}

	return {
		"id": id,
		"forma": forma,
		"largo": largo,
		"l": l,
		"batalla": batalla,
		"eje": eje,
		"w": w,
		"y_suelo": y_suelo,
		"y_cintura": y_cintura,
		"y_morro": y_morro,
		"y_techo": y_techo,
		"radio": radio,
		"susp": susp,
		"gen": gen,
		"anio": anio,
		"z_del": z_del,
		"z_tras": z_tras,
		"z_cab_f": z_cab_f,
		"z_rf_f": z_rf_f,
		"z_rf_r": z_rf_r,
		"z_cab_r": z_cab_r,
		"x_rf": x_rf,
		"x_cab_b": x_cab_b,
		"curva_techo": curva_techo,
		"flare": flare,
		"perfil_neumatico": perfil_neumatico,
		"estilo_optica": estilo_optica,
		"estilo_parrilla": estilo_parrilla,
		"estilo_parachoques": estilo_parachoques,
		"es_deportivo": es_deportivo,
		"r_arco": radio + (0.048 if not bool(def.pesado) else 0.075),
		"anclajes": anclajes,
	}
