extends RefCounted
## Catalogo del laboratorio de infraestructura procedural — Piloto D2.
## 40 modelos en 7 categorias. Cada entrada: script, metodo, nombre,
## descripcion, categoria y huella de suelo (ancho x fondo, metros).
## Los generadores devuelven {malla, emisiva, material_emisivo, meta};
## meta puede incluir anclajes, puntos_luz, puntos_espera, accesos, luces.

const C_POSTES := "postes"
const C_ALUMBRADO := "alumbrado"
const C_PARADEROS := "paraderos"
const C_SEMAFOROS := "semaforos"
const C_MOBILIARIO := "mobiliario"
const C_ELECTRICA := "electrica"
const C_BARRERAS := "barreras"

const CATEGORIAS := [C_POSTES, C_ALUMBRADO, C_PARADEROS, C_SEMAFOROS, C_MOBILIARIO, C_ELECTRICA, C_BARRERAS]

const NOMBRES_CATEGORIA := {
	C_POSTES: "Postes electricos",
	C_ALUMBRADO: "Alumbrado publico",
	C_PARADEROS: "Paraderos",
	C_SEMAFOROS: "Semaforos",
	C_MOBILIARIO: "Mobiliario urbano",
	C_ELECTRICA: "Infraestructura electrica",
	C_BARRERAS: "Barreras y proteccion vial"}

const MODELOS := {
	"poste_hormigon_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/poste_hormigon.gd"), "metodo": "construir", "categoria": C_POSTES, "nombre": "Poste de hormigon", "descripcion": "Poste de hormigon armado chileno de distribucion.", "huella": Vector2(0.55, 0.55)},
	"poste_transformador_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/poste_transformador.gd"), "metodo": "construir", "categoria": C_POSTES, "nombre": "Poste con transformador", "descripcion": "Poste con cruceta, aisladores y transformador monofasico.", "huella": Vector2(1.6, 1.8)},
	"poste_madera_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/postes_adicionales.gd"), "metodo": "poste_madera_cl_01", "categoria": C_POSTES, "nombre": "Poste de madera", "descripcion": "Poste de madera impregnada con cruceta y aisladores.", "huella": Vector2(0.5, 0.5)},
	"poste_hormigon_cruceta_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/postes_adicionales.gd"), "metodo": "poste_hormigon_cruceta_cl_01", "categoria": C_POSTES, "nombre": "Poste cruceta doble", "descripcion": "Poste de hormigon 10.5 m con cruceta doble para 6 conductores.", "huella": Vector2(0.5, 0.6)},
	"poste_madera_rural_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/postes_adicionales.gd"), "metodo": "poste_madera_rural_cl_01", "categoria": C_POSTES, "nombre": "Poste rural alto", "descripcion": "Poste de madera 12 m con cruceta doble y estais.", "huella": Vector2(2.6, 1.6)},
	"poste_hormigon_compacto_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/postes_adicionales.gd"), "metodo": "poste_hormigon_compacto_cl_01", "categoria": C_POSTES, "nombre": "Poste compacto urbano", "descripcion": "Poste corto 8 m con brazo de acometida monofasica.", "huella": Vector2(0.5, 1.4)},

	"luminaria_residencial_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/luminaria_residencial.gd"), "metodo": "construir", "categoria": C_ALUMBRADO, "nombre": "Luminaria LED residencial", "descripcion": "Brazo curvo sobre pedestal con modulo LED.", "huella": Vector2(0.45, 2.7)},
	"luminaria_doble_brazo_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/alumbrado_adicional.gd"), "metodo": "luminaria_doble_brazo_cl_01", "categoria": C_ALUMBRADO, "nombre": "Luminaria doble brazo", "descripcion": "Poste 9 m con dos brazos y cabezas cobra. Avenida.", "huella": Vector2(3.2, 0.5)},
	"luminaria_peatonal_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/alumbrado_adicional.gd"), "metodo": "luminaria_peatonal_cl_01", "categoria": C_ALUMBRADO, "nombre": "Farol peatonal", "descripcion": "Poste bajo 3.6 m con globo opalino.", "huella": Vector2(0.4, 0.4)},
	"luminaria_vial_alta_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/alumbrado_adicional.gd"), "metodo": "luminaria_vial_alta_cl_01", "categoria": C_ALUMBRADO, "nombre": "Luminaria vial alta", "descripcion": "Columna 12 m con brazo cobra.", "huella": Vector2(0.5, 1.9)},
	"luminaria_parque_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/alumbrado_adicional.gd"), "metodo": "luminaria_parque_cl_01", "categoria": C_ALUMBRADO, "nombre": "Farol de parque", "descripcion": "Farol ornamental verde con cuatro globos.", "huella": Vector2(1.0, 1.0)},
	"luminaria_columna_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/alumbrado_adicional.gd"), "metodo": "luminaria_columna_cl_01", "categoria": C_ALUMBRADO, "nombre": "Columna LED moderna", "descripcion": "Columna cuadrada 4 m con panel LED.", "huella": Vector2(0.4, 0.4)},

	"paradero_urbano_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/paradero_urbano.gd"), "metodo": "construir", "categoria": C_PARADEROS, "nombre": "Paradero urbano", "descripcion": "Refugio con techo alabeado, vidrio y letrero.", "huella": Vector2(2.9, 2.0)},
	"paradero_rural_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/paraderos_adicionales.gd"), "metodo": "paradero_rural_cl_01", "categoria": C_PARADEROS, "nombre": "Paradero rural", "descripcion": "Postes de madera, techo de zinc y banco.", "huella": Vector2(2.6, 1.5)},
	"paradero_urbano_simple_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/paraderos_adicionales.gd"), "metodo": "paradero_urbano_simple_cl_01", "categoria": C_PARADEROS, "nombre": "Paradero simple", "descripcion": "Poste unico con techo en voladizo y banco.", "huella": Vector2(2.0, 1.9)},
	"paradero_bidireccional_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/paraderos_adicionales.gd"), "metodo": "paradero_bidireccional_cl_01", "categoria": C_PARADEROS, "nombre": "Paradero bidireccional", "descripcion": "Refugio amplio 4 m con vidrio en ambos lados.", "huella": Vector2(4.4, 1.9)},

	"semaforo_vehicular_vertical_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/semaforos.gd"), "metodo": "semaforo_vehicular_vertical_cl_01", "categoria": C_SEMAFOROS, "nombre": "Semaforo vertical", "descripcion": "Columna 5.5 m, brazo y cabeza de 3 luces.", "huella": Vector2(2.0, 0.5)},
	"semaforo_vehicular_horizontal_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/semaforos.gd"), "metodo": "semaforo_vehicular_horizontal_cl_01", "categoria": C_SEMAFOROS, "nombre": "Semaforo horizontal", "descripcion": "Cabeza de 3 luces en horizontal sobre columna.", "huella": Vector2(0.5, 0.5)},
	"semaforo_peatonal_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/semaforos.gd"), "metodo": "semaforo_peatonal_cl_01", "categoria": C_SEMAFOROS, "nombre": "Semaforo peatonal", "descripcion": "Columna baja con luz peatonal y pulsador.", "huella": Vector2(0.4, 0.4)},
	"semaforo_carretel_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/semaforos.gd"), "metodo": "semaforo_carretel_cl_01", "categoria": C_SEMAFOROS, "nombre": "Semaforo de carretel", "descripcion": "Semaforo antiguo de tambor giratorio.", "huella": Vector2(1.6, 0.6)},
	"semaforo_combinado_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/semaforos.gd"), "metodo": "semaforo_combinado_cl_01", "categoria": C_SEMAFOROS, "nombre": "Semaforo combinado", "descripcion": "Vehicular y peatonal en la misma columna.", "huella": Vector2(2.2, 0.5)},

	"banca_urbana_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "banca_urbana_cl_01", "categoria": C_MOBILIARIO, "nombre": "Banca urbana", "descripcion": "Banca de plaza con listones de madera.", "huella": Vector2(1.9, 0.7)},
	"basurero_urbano_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "basurero_urbano_cl_01", "categoria": C_MOBILIARIO, "nombre": "Basurero urbano", "descripcion": "Cilindro metalico con pedal y boca abatible.", "huella": Vector2(0.7, 0.7)},
	"basurero_reciclaje_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "basurero_reciclaje_cl_01", "categoria": C_MOBILIARIO, "nombre": "Basurero reciclaje", "descripcion": "Tres depositos con rotulos de color.", "huella": Vector2(1.6, 0.8)},
	"bolardo_acero_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "bolardo_acero_cl_01", "categoria": C_MOBILIARIO, "nombre": "Bolardo de acero", "descripcion": "Bolardo rellenable con franja reflectante.", "huella": Vector2(0.25, 0.25)},
	"jardinera_urbana_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "jardinera_urbana_cl_01", "categoria": C_MOBILIARIO, "nombre": "Jardinera urbana", "descripcion": "Caja de hormigon con arbusto.", "huella": Vector2(1.3, 0.7)},
	"fuente_plaza_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "fuente_plaza_cl_01", "categoria": C_MOBILIARIO, "nombre": "Fuente de plaza", "descripcion": "Fuente pequena octogonal con taza de agua.", "huella": Vector2(1.5, 1.5)},
	"totem_informativo_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "totem_informativo_cl_01", "categoria": C_MOBILIARIO, "nombre": "Totem informativo", "descripcion": "Panel de informacion municipal con techo.", "huella": Vector2(1.1, 0.6)},
	"escano_plazoleta_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/mobiliario_urbano.gd"), "metodo": "escaño_plazoleta_cl_01", "categoria": C_MOBILIARIO, "nombre": "Escano de plazoleta", "descripcion": "Banca larga de hormigon con respaldo.", "huella": Vector2(2.7, 0.8)},

	"gabinete_electrico_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/infra_electrica.gd"), "metodo": "gabinete_electrico_cl_01", "categoria": C_ELECTRICA, "nombre": "Gabinete electrico", "descripcion": "Gabinete de calle con puerta y rejillas.", "huella": Vector2(1.1, 0.6)},
	"transformador_caja_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/infra_electrica.gd"), "metodo": "transformador_caja_cl_01", "categoria": C_ELECTRICA, "nombre": "Transformador de pedestal", "descripcion": "Padmount con aletas y bushings.", "huella": Vector2(2.0, 1.6)},
	"fusible_cutout_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/infra_electrica.gd"), "metodo": "fusible_cutout_cl_01", "categoria": C_ELECTRICA, "nombre": "Fusible de corte", "descripcion": "Cut-out de porcelana en poste de referencia.", "huella": Vector2(0.6, 0.9)},
	"seccionador_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/infra_electrica.gd"), "metodo": "seccionador_cl_01", "categoria": C_ELECTRICA, "nombre": "Seccionador", "descripcion": "Seccionador monopolar con cuchilla.", "huella": Vector2(0.6, 0.9)},
	"pararrayos_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/infra_electrica.gd"), "metodo": "pararrayos_cl_01", "categoria": C_ELECTRICA, "nombre": "Pararrayos", "descripcion": "Pararrayos de distribucion en poste de referencia.", "huella": Vector2(0.6, 0.9)},

	"defensa_metalica_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/barreras_viales.gd"), "metodo": "defensa_metalica_cl_01", "categoria": C_BARRERAS, "nombre": "Defensa metalica", "descripcion": "Guardarrail W-beam con postes U.", "huella": Vector2(4.2, 0.3)},
	"barrera_hormigon_jerson_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/barreras_viales.gd"), "metodo": "barrera_hormigon_jerson_cl_01", "categoria": C_BARRERAS, "nombre": "Barrera Jersey", "descripcion": "Barrera de hormigon perfil Jersey, tramo 3 m.", "huella": Vector2(3.0, 0.5)},
	"delineador_vial_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/barreras_viales.gd"), "metodo": "delineador_vial_cl_01", "categoria": C_BARRERAS, "nombre": "Delineador vial", "descripcion": "Tacha flexible con bandas reflectantes.", "huella": Vector2(0.3, 0.3)},
	"poste_guia_vial_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/barreras_viales.gd"), "metodo": "poste_guia_vial_cl_01", "categoria": C_BARRERAS, "nombre": "Poste guia", "descripcion": "Mojon de hormigon con franja reflectante.", "huella": Vector2(0.25, 0.25)},
	"barrera_peatonal_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/barreras_viales.gd"), "metodo": "barrera_peatonal_cl_01", "categoria": C_BARRERAS, "nombre": "Barrera peatonal", "descripcion": "Baranda tubular de control peatonal.", "huella": Vector2(2.1, 0.3)},
	"separador_carril_cl_01": {"script": preload("res://world/infraestructura_procedural/modelos/barreras_viales.gd"), "metodo": "separador_carril_cl_01", "categoria": C_BARRERAS, "nombre": "Separador de carril", "descripcion": "Separador plastico bajo para ciclovias.", "huella": Vector2(2.1, 0.3)},
}


static func ids() -> Array:
	return MODELOS.keys()


static func info(id: String) -> Dictionary:
	return MODELOS.get(id, {})


static func por_categoria(categoria: String) -> Array:
	var salida := []
	for id in MODELOS:
		if MODELOS[id].categoria == categoria:
			salida.append(id)
	return salida


## Construye el modelo completo aplicando el metodo registrado.
static func construir(id: String, semilla := 1, lod := 0, encendida := true, temperatura := 4000) -> Dictionary:
	var e := info(id)
	if e.is_empty():
		return {}
	var res: Dictionary = Callable(e.script, e.metodo).call(semilla, lod, encendida, temperatura)
	res["meta"]["id"] = id
	res["meta"]["categoria"] = e.categoria
	res["meta"]["nombre"] = e.nombre
	res["meta"]["huella"] = e.huella
	return res


## Triangulos de una malla (cache simple por id+lod para el laboratorio).
static var _cache_tris := {}
static func triangulos(id: String, lod: int) -> int:
	var clave := "%s:%d" % [id, lod]
	if _cache_tris.has(clave):
		return _cache_tris[clave]
	var res := construir(id, 1, lod, true, 4000)
	var n := 0
	for clave_m in ["malla", "emisiva", "vidrio", "agua"]:
		var m: ArrayMesh = res.get(clave_m)
		if m != null:
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				n += (idx.size() if idx.size() > 0 else arr[Mesh.ARRAY_VERTEX].size()) / 3
	_cache_tris[clave] = n
	return n
