# Referencias Reales Consultadas — Infraestructura Chilena Procedural (Sprint D3)

Este documento registra únicamente las fuentes reales consultadas durante el Sprint D3 para fundamentar proporciones, tipologías, materiales, colores y normativas de los 40 modelos procedurales. Las fotografías y manuales se utilizaron exclusivamente como referencia de modelado; ningún recurso externo ni fotografía se incorporó directamente como malla o textura en UNSCRIPTED.

> **Nota de exclusión:** No se utilizó Kenney ni paquetes externos/pagos de modelos.

## 1. Postes eléctricos y equipos de distribución (CGE / Enel Chile)

- **Enel Distribución Chile** (`enel.cl`) — estándares de empalmes, red aérea de distribución y subestaciones tipo poste en zonas urbanas y rurales.
- **CGE** (`cge.cl`) — tipologías de postería de hormigón armado (PHA 11.5–12 m, esfuerzo H30, 500–1000 kg) y estructuras de media/baja tensión.
- **Elecsolution / Facoro / Volkron Energy** (`elecsolution.cl`, `facoro.cl`, `volkronenergy.cl`) — dimensiones y disposición de transformadores de distribución montados en poste (bushing de alta tensión, consola/abrazaderas metálicas, bajada en ducto BT), fusibles *cut-out*, seccionadores monopolares y pararrayos de distribución.

Aplicación D3:
- `poste_transformador_cl_01`: transformador elevado a 7.85–8.81 m sobre dos collares metálicos con diagonales, cruceta con fusibles cut-out, *jumpers* en catenaria hacia bushings AT, ducto BT con caja medidor y retenida anclada a muerto de hormigón.
- `fusible_cutout_cl_01`, `seccionador_cl_01`, `pararrayos_cl_01`: convertidos a módulos compactos con abrazadera L de montaje a poste sobre placa base discreta (`meta.modular = true`).
- `poste_madera_cl_01` y `poste_madera_rural_cl_01`: material madera real (`FAMILIA_MADERA`) y retenidas ancladas físicamente al suelo.

## 2. Paraderos urbanos y rurales (DTPM / RED Movilidad)

- **Directorio de Transporte Público Metropolitano (DTPM)** (`dtpm.cl`) — arquitectura de refugios simples y de corredor, cubierta plana/inclinada de ~2.5–2.8 m de altura, franja roja identificativa y vidrio templado con carpintería galvanizada.
- **Subsecretaría de Transportes (Subtrans)** (`subtrans.gob.cl`) — señalética de parada en bandera lateral metálica de alta visibilidad.
- **Ciudad Accesible** (`ciudadaccesible.cl`) — accesibilidad universal y franja podotáctil amarilla de alerta en borde de andén.

Aplicación D3:
- `paradero_urbano_cl_01` y `paradero_bidireccional_cl_01`: vidrios **verticales** translúcidos sin emisión nocturna (`material_vidrio_translucido()`), losas con banda podotáctil amarilla, bancas con listones longitudinales en X sobre ménsulas continuas y fascia roja/blanca estilo RED.
- `paradero_urbano_simple_cl_01`: versión compacta urbana (2.60 × 1.35 m) con fascia azul/roja.
- `paradero_rural_cl_01`: estructura en madera (`FAMILIA_MADERA`) con techo a un agua de zinc acanalado (`FAMILIA_ZINC`).

## 3. Semáforos y señalización (MTT / CONASET / UOCT)

- **CONASET — Manual de Señalización de Tránsito, Capítulo 4** (`conaset.cl`) — ópticas LED de 300 mm en secuencia R-A-V, placas de contraste con borde blanco y pictogramas peatonales (detenido rojo / caminando verde, sin texto).
- **UOCT / Ministerio de Transportes y Telecomunicaciones** (`uoct.cl`, `mtt.gob.cl`, `subtrans.gob.cl`, `transporteinforma.cl`) — disposición de cabezales verticales/horizontales en ménsula, viseras y botoneras peatonales amarillas.
- **Municipalidad de Providencia / archivo histórico urbano** (`providencia.cl`) — referencia tipológica del semáforo electromecánico histórico de tambor giratorio (*carretel*).

Aplicación D3:
- `semaforo_vehicular_horizontal_cl_01`: brazo ménsula continuo + dos abrazaderas rígidas sin brecha + secuencia horizontal R-A-V (`+X` rojo, `0` amarillo, `-X` verde vistos desde `-Z`).
- `semaforo_carretel_cl_01`: horquilla rígida en C + caja de motor inferior + tambor octogonal con pivote `meta.carretel_pivote`.
- `semaforo_peatonal_cl_01` y `semaforo_combinado_cl_01`: pictogramas procedurales rojo detenido / verde caminando y botonera amarilla en `-Z`.

## 4. Barreras y contención vial (MOP Manual de Carreteras)

- **Tecnovial / Budnik / MPH / Worldservice** (`tecnovial.cl`, `budnik.cl`, `mph.cl`, `worldservice.cl`) — parámetros públicos basados en el Manual de Carreteras MOP (Vol. 4, 5 y 6):
  - Barrera de hormigón New Jersey / Tipo F: módulo de 3.0 m, altura 0.81 m, base de ~0.60–0.61 m con pie vertical, doble talud y corona estrecha (~0.17 m).
  - Defensa metálica doble onda tipo W (*W-beam*): lámina de 310 mm de alto × 84 mm de profundidad, postes perfil C/H y bloques separadores (*offset*).

Aplicación D3:
- `barrera_hormigon_jerson_cl_01` (ID conservado por contrato): perfil New Jersey Tipo F real extruido con `extruir_perfil_x()`, tapas cerradas, ranura de drenaje central y reflectantes discretos.
- `defensa_metalica_cl_01`: perfil ondulado doble onda real extruido con `extruir_tira_x()`, 3 postes C/H, bloques separadores y reflectantes viales.
- `separador_carril_cl_01`: perfil trapezoidal sólido cerrado mediante `extruir_perfil_x()`.

## 5. Mobiliario y alumbrado de plazas municipales chilenas

- **Open House Santiago / referencias de mobiliario municipal** (`ohstgo.cl`, `mobiliarios.cl`, `playplaza.cl`, `andez.cl`) — bancas de plaza con costados de fierro fundido y listones longitudinales de madera, fuentes ornamentales de hormigón/piedra, faroles coloniales verde oscuro con múltiples globos opalinos y tótems informativos municipales.

Aplicación D3:
- `banca_urbana_cl_01`: costados fundidos con apoyabrazos, barra tirante inferior y 4+3 listones longitudinales en X (`FAMILIA_MADERA`).
- `fuente_plaza_cl_01`: basamento octogonal, pila hueca y taza superior con agua dedicada (`rendering/shaders/agua.gdshader`, sin brillo nocturno).
- `luminaria_parque_cl_01` y `luminaria_peatonal_cl_01`: brazos en voluta y cuello acampanado unidos físicamente a globos opalinos translúcidos con núcleo LED interior.
- `totem_informativo_cl_01`: gráfica procedural legible en `-Z` con cabecera municipal, mapa esquemático, marcador de ubicación y leyenda.
