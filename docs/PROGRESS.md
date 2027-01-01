# Continuidad

## Sprint 03B · Revisión visual de Humanos V1

Se remodelaron los cinco arquetipos del laboratorio con la lámina 01 como objetivo. Se revisaron directamente las vistas frontal, oblicua y del barrio. Las cuatro referencias se mantienen fuera del repositorio. En el montaje del barrio sigue pendiente ajustar la colocación sobre el asiento.

## Sprint 02E.4 · Preparación en Windows

El worktree `integration/02e4-general` parte de `4643c43`, la entrega de arquitectura 02E.3. Se verificó esa base en Windows con la validación gráfica y la batería del constructor. La galería local pendiente de 02E.3 se regeneró con 114 fichas y 79 comparaciones. [Evidencia de pruebas](TESTING.md#sprint-02e4--base-de-integración).

La integración local incorporó vialidad (`1936447`) y cierres (`74230e0`) en commits `58cc4b0` y `6d6cec9`; se resolvieron los puntos de entrada compartidos y se mantuvo un único módulo activo por mundo. La prueba `integracion_02e4.gd` cubre construcción, colisión de portón, menú, arquitectura y persistencia. Estado de validación y comandos en [TESTING.md](TESTING.md#sprint-02e4--integración).

## Sprint 02E.3 · Constructor arquitectónico

Versión de prueba sobre `5dab916`. Incluye barrio aislado de diez viviendas, cercos editables, entrepisos, techos V5 y ajustes del constructor. La verificación en Windows y la galería ampliada quedaron registradas al retomar 02E.4.

## Sprint 02E.1-A · Estabilización vial y construcción

Cruces próximos con recorte conjunto, curvas y miniaturas revisadas, y gestor local de construcción. [Pruebas y mediciones](SPRINT_02E_1_A.md) y [contrato para otros módulos](CONTRATO_HERRAMIENTAS_02E_1.md).

## Sprint 02E-A · Vialidad

[Informe de implementación y pruebas](SPRINT_02E_A_VIAL.md).

## Sprint 02D · integración general

Viviendas V3, vehículos V2, ambiente y conducción reunidos en la rama local de integración. [Informe de integración](INTEGRACION_02D.md).

## Sprint 02D-C · ambiente y conducción

El recorrido `barrio-02c` incorpora cielo dinámico, nubes vinculadas a sus sombras, bruma diferenciada por cámara y ajustes desde F8. La escena conserva la grilla visual pixel-art. El pavimento usa rodadura longitudinal y reparaciones contenidas. El hormigón separa juntas y solera. El cableado mantiene la catenaria y suaviza su cobertura al proyectarla. Los ramilletes facetados conservan el presupuesto de triángulos.

La conducción conserva sus puntos de entrada y recuperación. La cámara predeterminada es Normal y C alterna las tres distancias desde un control reasignable. El motor expone `superficie` como Asfalto, Tierra o Hierba y conserva `cabeceo` y `balanceo` para la representación. Los postes automáticos usan el listado de señalética y los lomos de toro se consideran apoyo de rueda.

## Sprint 02C · conducción e infraestructura

La escena rural integra los 40 modelos D3, el catálogo de 59 vehículos y la conducción en tercera persona. El argumento de usuario barrio-02c añade un barrio de recorrido con viviendas en obra y mobiliario D3. El siguiente paso es una sesión de juego manual centrada en cámara, derrapes, progresión de obra y tráfico urbano prolongado.

## Rama `fix/urbanismo-v2-1-antigravity` · Hotfix Urbanismo V2.1

Cierre de los 11 defectos P0/P1/P2 sobre `0296ef4` sin modificar archivos reservados a Codex ni el laboratorio de Claude. Detalle completo en [HOTFIX_URBANISMO_V21.md](HOTFIX_URBANISMO_V21.md): (P0-01) preview única reutilizable para señales/mobiliario (`delta=1` vs `59` huérfanos); (P0-02) historial cronológico `Ctrl+Z`/`Ctrl+Y` e invalidación de caché por `ciudad.get_instance_id()` en las 4 capas urbanas + aislamiento entre mundos; (P1-03) accesos frontales exclusivos de `P10` sin lámina gris interior en 4 orientaciones y pendientes; (P0-04) caché de malla de selección y muestreo adaptativo (`sin_sel` 124,6 FPS vs `via_0` 143,9 FPS, 0 % de caída en Vulkan Forward+); (P0-05) subida GPU diferida, sobrescritura limpia, tope de 256 trazos y sincronización selectiva (100 repintados avg `5,33 ms`, arrastre 300 muestras avg `0,70 ms`); (P1-06) despeje permanente de vegetación natural separado de la pintura (`exclusion_despeje` + `ciudad.talados`); (P1-07/08) desconexión manual de cables con bloqueo de autoreconexión, variantes lógicas para compatibilidad futura y preview catenaria real sin poste fantasma; (P1-09) shader dedicado `rendering/shaders/vereda.gdshader`, winding coherente en ambos lados, corrección de vértice duplicado sin franja verde y UI accesible de `Veredas` en `VÍAS` y calle seleccionada con preview 3D en vivo; (P1-10) `_circulo_suave()` adaptativo y transición `smoothstep` en `suelo.gdshader`; (P2-11) rotación bidireccional `R` (`+15°`) / `Mayús + R` (`-15°`). Validado con `TEST_P0_SENALES_HISTORIAL_OK`, `TEST_P0_PERF_OK graf=true`, `TEST_P1_P10_VEG_OK`, `TEST_P1_CABLES_OK`, `TEST_P1_P2_VEREDAS_CIRCULOS_ROT_OK`, `RED_ELECTRICA_V2_OK`, `REGRESION_HOTFIX_V2_OK`, `URBANISMO_INTEGRAL_OK`, `CAPTURAS_V21_OK fase=despues` (8 PNG inspeccionados) y `Validar-Proyecto.ps1 -Grafica` (`SCRIPTS 171 FALLOS 0`, `VALIDACION_OK`). Pendiente únicamente integración de persistencia de `acera_cfg.material`, `pares_bloqueados` y `exclusion_despeje` por Codex y verificación manual del usuario.

## Rama `feat/urbanismo-v2-antigravity` · Hotfix de pruebas reales

Corregidos los 11 errores detectados en las pruebas jugables del usuario: (1 y 7) eliminados los congelamientos al colocar/borrar objetos urbanos y pintar terreno sustituyendo el barrido completo `1024×1024×9` en `world/terrain/superficie.gd` por rasterización local `O(|pavs|)` con firma de caché, diferido de `ciudad.pintar_pavimento()` hasta soltar el ratón y filtrado por firma en `ui/urbanismo.gd` (`superficie_400=3,20 ms`, `cache=0,014 ms`, `trazo=0,82 ms`, `colocar_mob=0,27 ms`, `quitar_mob=0,03 ms`); (2) colocación automática de postes al soltar el arrastre (umbral `>= 3,0 m`, par de postes incluso en arrastres `< 18 m` y caché de fantasmas); (3) cables bloqueados contra edificios sólidos incluso de 1 piso (`red_electrica.gd`, 3 conductores con margen `0,85 m`); (4 y 9) subestación `P11` movida de `Urbano` a `Servicios → Plazas / Transp.` mostrando su miniatura real `P11_0.png` y rótulo `SUBESTACIÓN` nítido en el pórtico (`y=6,48, z=2,06`); (5) `P11` nivelada sobre el terreno mediante `obras.aplicar`/`obras.refrescar` y faldón de cimentación extendido (`y=-0,475, h=1,15`); (6) límite de máximo 2 conexiones troncales automáticas por poste eléctrico (y 1 en subestación), manteniendo conexiones manuales sin restricción; (8) corregida la regresión al seleccionar y borrar vías (las vías no tenían clave `"p"`) restableciendo sus opciones incluyendo `Pasos peatonales`; (10) corregida la deselección inmediata de `Árbol urbano` al abrir `Urbano`; (11) retiradas las losas exteriores flotantes en `R03/R04/R08/R09/R11/R12/C01/C03/C04/C06/C07/P03/P04`, corregido el rótulo `FERRETERÍA` de `C07` (`Vector3(-2.4, 3.90, 5.58)`), añadidas franjas adaptables `_franja_terreno` (`+0,11 m`, faldón `-0,38 m`, desde la fachada hasta el borde exterior de la vereda) con refresco automático tras `obras.refrescar()` y suavizado `taper_vias` en `world/urbanismo/obras.gd` para evitar abultamientos de vereda. Regeneradas las miniaturas afectadas (`PREVIEWLAB_02B3_OK total 155 regeneradas 119`) y verificadas 5 capturas Vulkan Forward+ en `captures/urbanismo_v2/hotfix/` (`01`..`05`). Validado con `RED_ELECTRICA_V2_OK`, `REGRESION_HOTFIX_V2_OK`, `URBANISMO_INTEGRAL_OK` y `Validar-Proyecto.ps1 -Grafica` (`SCRIPTS 165 FALLOS 0`, `VALIDACION_OK`).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A7 (cierre Urbanismo V2)

Barrido final completo de 22 capturas reales en Vulkan Forward+ (`captures/urbanismo_v2/despues/`, `1280×720`, semilla `37127`, cero advertencias) contrastado contra `antes/`. Regeneradas las 155 miniaturas 3D desde `scenes/laboratories/PreviewLab.tscn` (incluidas `P11_0..2`, `R07`, `P05`, `P06`, `P07`, `P10`, `mob_banca`, `mob_fuente_agua` y `pav_cesped`; 9 muestras inspeccionadas). Verificado con `git diff --name-only bdf361b..HEAD` que **ningún archivo reservado a Codex** fue modificado. Actualizados `docs/AUDITORIA_URBANISMO_V2.md`, `docs/TESTING.md` y `docs/CONTRATOS_URBANISMO_V2.md`. Pendiente únicamente la integración por parte de Codex de los contratos documentados (`ciudad.gd`, `mundo.gd`, `rural.gd`: descriptor en colisiones/accesos, `pavimentos_trazos`, `seleccionar_entidad`/`eliminar_entidad`, `colocar_lote_mobiliario`, `red_electrica` y registro de `P11` en `MODELOS`/`AREAS`/`CLASES`).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A6

Creado el módulo lógico puro de red eléctrica (`U18`) en `simulation/infrastructure/red_electrica.gd` sin dependencias de nodos, render, UI ni VFX (Contrato 5): IDs estables, transición segura `legacy_activo` → `estricto` al aparecer una subestación, suministro por BFS, autoconexión secuencial y conexión manual, validación de duplicados, rango, altura libre mínima y colisión 2D segmento-vs-OBB contra edificios sólidos, eliminación en cascada de cables al retirar postes y serialización `exportar()`/`importar()`. Añadido el nuevo servicio `P11` (Subestación Eléctrica) en `simulation/urbanismo/catalogo_edificios.gd` y `world/urbanismo/arquitectura.gd` (losa industrial, cierre con portón y placa de alta tensión, 2 transformadores con aletas y aisladores, pórtico de salida en `y=6,2 m`, caseta y rótulo `SUBESTACIÓN`). Creado `world/urbanismo/red_electrica_visual.gd` para renderizar todos los cables aéreos (3 fases y acometidas) con curvatura catenaria en una sola malla agrupada `ArrayMesh` sin sombras. Integrados en `ui/urbanismo.gd` el adaptador local de `P11` (mientras Codex lo añade a `ciudad.gd`), el modo de conexión manual de cables y la colocación múltiple de postes por arrastre (`U19`) con intervalo ajustable (`14/18/24 m`), seguimiento de rectas y curvas, vista previa verde/roja y transacción agrupada de deshacer (`Ctrl+Z`). Corregida `v_curva` en `tests/capturas_urbanismo_v2.gd` (cero advertencias de solape). Creada prueba unitaria `tests/red_electrica_v2.gd` (`RED_ELECTRICA_V2_OK`). Validado con `SCRIPTS 163 FALLOS 0`, `URBANISMO_INTEGRAL_OK` y capturas reales Vulkan Forward+ en `captures/urbanismo_v2/despues_a6/` (`14_red_electrica.png` y `16_postes_arrastre_calle.png` inspeccionadas).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A5

Ampliado el vivero procedural (`U13`) en `world/vegetation/vivero.gd` conservando intactas las funciones base del bosque rural Sprint 01 (`113.815` instancias idénticas) y añadiendo 12 especies seleccionables con siluetas reconocibles (`quillay`, `peumo`, `boldo`, `maiten`, `espino`, `alamo`, `sauce`, `pino`, `cipres`, `arrayan`, `canelo`, `araucaria`), modos de copa (`estandar`, `abierta`, `columnar`, `llorona`, `compacta`), edad visual (`joven`, `maduro`, `viejo`) y determinismo por semilla. Integrado en `world/urbanismo/mobiliario.gd` mediante agrupación `MultiMesh` por variante sin superponer árboles genéricos, más vista previa configurable en `crear_preview()`. Implementados los controles de árbol y la herramienta de selección/borrado (`U11`) en `ui/urbanismo.gd` con prioridad para mobiliario dentro de plazas abiertas, resaltado visual, confirmación para obras/vías, aviso de restricciones y adaptador local deshacer/rehacer compatible con `Ctrl+Z` / `Ctrl+Y` mediante APIs públicas de `ciudad.gd`. Validado con `SCRIPTS 160 FALLOS 0`, `URBANISMO_INTEGRAL_OK` y capturas reales Vulkan Forward+ en `captures/urbanismo_v2/despues_a5/` (`15_catalogo_arboles.png` con las 12 especies sobre claro despejado y `17_plaza_seleccion_borrado.png` mostrando la banca seleccionada dentro de `P06`).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A4

Corregida la iluminación nocturna residencial (`U16`) en `world/urbanismo/arquitectura.gd` y `rendering/shaders/arquitectura.gdshader`: cada vano codifica `(win_id, room_id)` y coordenadas locales `(0..1, 0..1)` en `UV` (`_cara_vidrio`/`_caja_vidrio` en los 13 puntos de vidrio, cortina de `P08` dividida en 5 paños y caseta de `P10` compartiendo `win_id`), eliminando por completo las ventanas partidas negro/amarillo; añadidos uniform `hora_solar` (con transición nocturna 01:00–05:30), tonos cálidos y fríos, 3 estilos intencionales de cortina/persiana y fallback para vidrios legacy (`uv.x < 0`). Rediseñado el alumbrado público (`U17`) en `world/urbanismo/mobiliario.gd` reemplazando las 24 `OmniLight3D` por un pool dirigido de hasta 36 `SpotLight3D` (presupuesto `12/24/36` según calidad) + 12 `OmniLight3D` suaves de rebote residencial (`0/6/12`), cabezas emisivas cálidas/frías rotadas con su poste y sincronización de luminarias integradas de `P05`, `P06`, `P07` y `P10` desde `CatEdif.descriptor().luminarias`. Integrado refresco periódico en `ui/urbanismo.gd` (corrigiendo llamada `juego.reloj.hora()` y guarda `null` de `noche`). Actualizado `docs/SHADER_LIBRARY.md`. Validado con `SCRIPTS 160 FALLOS 0`, `URBANISMO_INTEGRAL_OK` y capturas reales Vulkan Forward+ en `captures/urbanismo_v2/despues_a4/` (`01`, `07`, `07b`, `08`, `09` inspeccionadas: ventanas coherentes, faroles de plaza encendidos, agua oscura realista y vista diurna limpia).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A3

Rediseñados los cuatro equipamientos urbanos principales manteniendo sus IDs y huellas compatibles: `P05` (Escuela Básica chilena de dos volúmenes diferenciados, corredor techado sólo al este del ala oeste, patio escolar visible sin losa alta genérica, minicancha azul con arcos tubulares abiertos, mástil con bandera, frontón institucional adelantado al alero con rótulo `ESCUELA` legible, dos accesos y cerco perimetral), `P06` (Plaza de Armas con senderos radiales y en cruz, cuatro bancas realistas con patas/apoyabrazos/listones, cuatro alcorques, faroles ornamentales y fuente esculpida con agua separada usando el nuevo shader `rendering/shaders/agua.gdshader` sin emisión artificial nocturna), `P07` (Multicancha con losa plana demarcada, arcos tubulares abiertos, tableros/aros de básquetbol independientes con malla, cerco de protección con portón frontal, graderías exteriores y cuatro torres), y `P10` (Estacionamiento público con 6 plazas reales alineadas al descriptor, incluida plaza inclusiva azul, sendero peatonal lateral, islote central con caseta y barrera, flechas entrada/salida, señal azul `P` y rótulo `ESTACIONAM.` corregido fuera de la cornisa). Actualizados `world/urbanismo/mobiliario.gd` (bancas y fuente realistas con `agua.gdshader`), `simulation/urbanismo/catalogo_edificios.gd` (descriptor de `huella_solida`, `zonas_transitables`, `zonas_mobiliario`, `zonas_reservadas`, `anclajes_decoracion` y `luminarias`), `ui/urbanismo.gd` (vista previa/adaptador de zonas editables dentro de `P06`) y `docs/SHADER_LIBRARY.md`. Validado en capturas reales Vulkan Forward+ en `captures/urbanismo_v2/despues_a3/` (`03`, `03b`, `09`, `10`, `11`, `12`, `12b`, `13`, `13b` inspeccionadas).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A2

Mejorado el pintado del terreno (`world/terrain/superficie.gd`, `rendering/shaders/suelo.gdshader`) con doble textura `1024×1024` (0,5 m/texel): `pavimento_mapa` (`R8`, `filter_nearest`, IDs discretos 1..6) y `pavimento_peso` (`RG8`, `filter_linear`, cobertura SDF continua + dureza), preservando compatibilidad total con `ciudad.pavimentos` (corregido flag `_pav_usar` al reaplicar trazos vectoriales sin respaldo legacy). Corregido `pid==6` (césped pintado) compartiendo escala pixel-art, ruido `barro`/`matas`/`grano` y paleta natural del prado. Ampliado modo `SUELO` en `ui/urbanismo.gd` con formas `Redondo`, `Cuadrado`, `Polígono` y `Relleno`, dureza (`Suave`/`Media`/`Firme`), tamaños `2..16 m`, rotación (`R`/`Mayús+R`) y ajuste/recorte contra edificios (`G`). Implementados criterios contextuales CONASET en `world/urbanismo/demarcaciones.gd` (continuidad de veredas, intersección real, jerarquía/control, proximidad a polos peatonales, espacio y sin duplicados), preservando siempre líneas de detención y añadiendo botón `Pasos peatonales` en `ui/urbanismo.gd` (override manual `auto`/`forzar`/`desactivar`). Actualizado `docs/SHADER_LIBRARY.md`. Validado con `URBANISMO_INTEGRAL_OK` (cebras reducidas de 8 a 4, 0 angostas) y capturas reales Vulkan Forward+ en `captures/urbanismo_v2/despues_a2/` (`04`, `05`, `05b`, `06` inspeccionadas).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A1

`R07` corregida como vivienda pareada sin garaje (`garaje=false`, sin losa ficticia ni rebaje vehicular en vereda). Implementado `CatEdif.descriptor()`, `puertas_locales()`, `accesos_peatonales_locales()`, `accesos_vehiculares_locales()` y `cerco_z_local()` como fuente única de verdad en `simulation/urbanismo/catalogo_edificios.gd`, corrigiendo además el desfase de 0,60–0,75 m de `x_garaje_local` en `R01`, `R02`, `R05`, `R06` y `R10`. Rediseñado `_cerco_frente()` en `world/urbanismo/arquitectura.gd` con 4 estilos chilenos, portones peatonales entreabiertos alineados a las puertas en `R01..R12` y corrección del error de signo de `R04` (`lado == -1`). En `R07`, dos puertas independientes con alero, escalón, sendero propio hasta su portón y murete divisorio central. Actualizados `obras.gd`, `veredas.gd`, `mobiliario.gd` (`reja` con zócalo y pilares) y `ui/urbanismo.gd` (senderos reales por puerta y modo magnético de `mob_reja` detrás de la vereda validando accesos peatonales y vehiculares). Validado con `URBANISMO_INTEGRAL_OK` y capturas reales Vulkan Forward+ en `captures/urbanismo_v2/despues_a1/` (`01_r07_cinco_pareadas.png`, `02_r07_puertas_senderos_cercos.png` inspeccionadas).

## Rama `feat/urbanismo-v2-antigravity` · Etapa A0

Auditoría visual y técnica completada sobre el commit común `bdf361b` en `UNSCRIPTED_Anti_V2` (Godot 4.8.stable, Vulkan Forward+, RTX 3050 Laptop, 1280 × 720, semilla `37127`). Se creó el script reproducible `tests/capturas_urbanismo_v2.gd` (`--fase=antes` / `--fase=despues`) y se generaron e inspeccionaron 22 capturas reales baseline en `captures/urbanismo_v2/antes/` (excluidas de Git). Confirmados los defectos de `R07` (sin garaje real, sendero contra cortafuego, rejas bloqueando puertas), `P10`, exceso de pasos peatonales, césped pintado plano, bordes escalonados 1 m, ventanas partidas negro/amarillo, faroles de `P06` apagados, agua emisiva amarilla (`alpha=0.6` -> rama vidrio `tipo==6`), bancas sin patas/respaldo en `P06`, minicancha enterrada y rótulo flotante en `P05`, arcos sólidos y sin aros/cercos en `P07`, y falta de red eléctrica y variedad de árboles. Entregados [AUDITORIA_URBANISMO_V2.md](AUDITORIA_URBANISMO_V2.md) y [CONTRATOS_URBANISMO_V2.md](CONTRATOS_URBANISMO_V2.md) con los 8 contratos y diffs propuestos para Codex. Próximo paso verificable: Etapa **A1** (R07 sin garaje, descriptor arquitectónico común, anclajes de `R01..R12` y cercos con portones peatonales).

## Sprint 02B.3

La pausa, el reloj, el monitor, las herramientas de construcción y F8 comparten la identidad grafito y ámbar. PreviewLab produce 47 miniaturas a partir del juego. El lanzador Sprint-02B3 inicia el mundo de forma predeterminada. Queda pendiente la aprobación artística.

## Generador 3 · travesía (carretera abierta esquina a esquina)

Fase A aprobada por el usuario con dieciséis condiciones. `world/generation/comarca.gd` añade `TRAVESIA=3`: una Curve3D abierta de ~1440 m que une dos esquinas opuestas del mapa con ondas deterministas por semilla; extensiones de 320 m por los tangentes de los extremos la llevan a ~±500 m, fuera del terreno de ±256 m. El aplanado del eje se limita a la malla y `distancias`/`estaciones` guardan la curva completa. `simulation/vehicles/transito.gd` admite modo lineal: abscisa sin envolver, cadena de líderes abierta (el último de cada sentido tiene `lider=-1`) y reciclaje en los extremos fuera de la vista. Al cruzar la salida, el vehículo espera un hueco libre mínimo de `HUECO_MINIMO=6.5 m` por delante y por detrás en la plaza `entrada`/`salida` (`DESTINO=45 m`) antes de reaparecer espaciado; si no hay hueco permanece detenido en su línea de retención (`RETIRO=10 m`) y reintenta cada paso. El orden de la flota se recalcula al reciclar y cada 30 pasos. `rendering/circulacion.gd` corrige la interpolación tras el teletransporte y oculta vehículos fuera del mapa. `simulation/urbanismo/ciudad.gd` deja de cerrar la vía 0 cuando el mapa es lineal y `desvio.gd` desactiva el tráfico urbano solo en el generador 3 (funcionalidad intacta en 1 y 2). `core/persistence/mundo.gd` acepta el generador 3 y conserva `generador`, `entrada` y `salida` en la cabecera; las partidas anteriores cargan sin cambios. `ui/environment_lab.gd` y `ui/partidas.gd` ofrecen «Escenario» (Rural/Travesía) y «Densidad» al crear o regenerar mundos.

Validado con `tests/travesia.gd` (`TRAVESIA_OK`): geometría en tres semillas (extremos fuera del mapa, esquinas opuestas, trazado distinto por semilla, circuitos 1 y 2 intactos), 150 s simulados a 56/128/256 vehículos, persistencia y determinismo, escena generador 3 y `rural.gd` (`RURAL_TEST_OK`). Resultados: 56 vehículos → flota exacta, 25+49 reciclajes, separación mínima 1,62 m, 0 muestras inválidas; 128 → flota exacta, 25+54 reciclajes, separación mínima 1,68 m, 0 inválidas; 256 → los 256 entran pero la demanda satura la vía (~1440 m): atascada completa, 0 vueltas en la ventana y solapes transitorios de hasta ~0,5 m por el modelo de seguimiento sin corrección posicional. Capacidad práctica estimada ~200 vehículos. Capturas de tres semillas en `captures/travesia/`. Pendiente Fase B: reconexión del tráfico urbano por las conexiones exteriores (`entrada`/`salida` ya quedan registradas como puntos de enganche).

## Rama `feat/vehiculos-carrocerias` · catálogo de 59 modelos

El catálogo sube de 14 a 59 modelos base en ocho familias (existentes, deportivos, cotidianos, todoterrenos, industriales, transporte, emergencias, clásicos) con nombres ficticios y referencia de desarrollo por entrada en `simulation/vehicles/catalogo_vehiculos.gd`. Los índices 0–13 se conservan y las partidas de 6 y 14 tipos siguen cargando. `rendering/taller.gd` genera cada modelo con una sola superficie y un solo `ShaderMaterial`; `rendering/vehiculos/` aporta componentes reutilizables (llantas, ópticas, parrillas, parachoques, alerones, balizas), estructuras de carga y variantes deterministas por semilla (pintura, condición con desgaste, llantas y accesorios compatibles). El tráfico civil usa selección ponderada configurable (`PESOS_CATEGORIA`) que excluye transporte público y emergencias; cada modelo ajusta velocidad, frenado y aceleración. `desvio.gd` indexa ahora la caché de itinerarios urbanos por clase pesada real (`Cat.es_pesado`) en lugar de `tipo==5`, corrigiendo itinerarios inválidos para los nuevos pesados. Nuevo taller interactivo `scenes/laboratories/TallerVehicular.tscn` con vistas, semilla, condición, accesorios, estadísticas y modo galería.

Validado: `tests/catalogo_vehiculos.gd` headless y gráfica en RTX 3050 (`CATALOGO_59_OK`, triángulos máx. civil 1434 / pesado 1948, distribución medida sobre 4000 muestras), `revisar_scripts.gd` (110 scripts, 0 fallos), `efectos.gd`, `rural.gd` (`RURAL_TEST_OK`) y `Sprint-02B.ps1 Pruebas` (`RED_02B_OK`, `PRUEBA_SEGURIDAD_OK`, `MUNDO_OK` escribir+leer). Galerías por familia y comparativas «antes» en `.local/vehiculos/` (local, no versionado). Pendiente: aprobación artística del usuario, medición comparativa de rendimiento, escena de tráfico variado y revisión visual nocturna.

## Rama `feat/vehiculos-carrocerias` (aparte de 02B.3)

Se amplió el catálogo procedural de vehículos de 6 a 14 carrocerías (Hatchback, Familiar, Coupé, Minivan, Pickup doble cabina, Taxi, Camión plataforma y Microbús urbano) manteniendo un único `ShaderMaterial` con variación determinista de pintura por instancia (`chapa.gdshader`). Se corrigió además el voladizo trasero del chasis de la Furgoneta. Se conserva compatibilidad total con partidas anteriores (`catalogo` opcional; legacy = 6). Validado en `tests/catalogo_vehiculos.gd` (headless y gráfica RTX 3050), `efectos.gd`, `rural.gd`, `presentacion_02b2.gd`, `red_02b.gd`, `seguridad_02b.gd`, `partidas.gd` (dos procesos), carga aislada de la partida real más reciente y `Validar-Proyecto.ps1`. Pendiente: revisión manual en tráfico urbano/nocturno e integración futura con `sprint/02b3-ui-ux-visual-identity`.

## Sprint 02B.2

Se integraron la protección de curvas y de maniobras ocupadas, la migración al dividir una calle, la prioridad con esperas simultáneas y el diagnóstico exportable de F7. El reloj solar, la tala, los faros y el generador rural versionado se usan desde la escena principal. Se conserva la geometría histórica al abrir una partida anterior.

Se reprodujeron una dependencia entre una entrada rural y una salida interior, y un empate sensible al orden de actualización. El segundo sólo apareció tras más de dos horas simuladas mientras otros vehículos seguían moviéndose. Revisar la espera individual además del caudal global. Las pruebas de resistencia y el barrido de huellas se describen en [TESTING](TESTING.md). Queda la ronda manual del jugador en sus condiciones habituales.

## Sprint 02B.1 · Circulación y ampliación vial

Base `baf63c7`. Ejecutar `.\tools\Sprint-02B1.ps1 Barrio` para explorar el circuito dirigido y `.\tools\Sprint-02B1.ps1 Validar` para la regresión. Se mantuvieron la escena rural de inicio y los modelos propios. Las partidas 02B se leen con sus anchos originales. El menú permite explorar versiones y crear mundos independientes.

Se reprodujeron dos atascos persistentes y se comprobaron la recuperación durante 60 minutos simulados por caso y la continuidad en otro proceso. Pendientes de exploración manual quedan redes saturadas con múltiples accesos muy cercanos, todas las variantes de empalmes oblicuos, escalado de Windows y sesiones largas de renderizado. La elección de pista ocurre en los conectores. No se simulan adelantamientos.

## Sprint 02B · Red vial dinámica y partidas

Rama `sprint/02b-dynamic-road-network` sobre `fix/bloquear-demolicion-via-ocupada` (ee0a190). Entrada rural conservada. Probar con `.\tools\Sprint-02B.ps1 Barrio` y validar con `.\tools\Sprint-02B.ps1 Validar`. El escenario tiene dos accesos, un circuito, un enlace de 7,2 m y obras simultáneas.

La prueba de Barrio 02B cubrió 600 s simulados, 44 retornos y las doce vías. No se observaron solapes en las muestras de rectángulos orientados. La mayor espera fue 20,83 s. Dos procesos compararon un guardado de 45 objetos con cinco coches urbanos, el terreno, la cobertura vegetal y la cámara. La galería local incluye la selección, el aviso de demolición y la recuperación. Ver [pruebas](TESTING.md) y [mediciones](PERFORMANCE.md).

Pendientes de validación adicional los giros muy cerrados con camiones, el cierre real de Windows con distintos escalados, la pérdida de energía durante escritura y barrios más densos en una sola red. Siguiente comprobación reproducible, repetir el recorrido con otra semilla y colas en accesos oblicuos. El cierre vial filtra nuevos viajes y conserva los ya iniciados. El historial de 30 operaciones es local al mundo cargado. El reparto conserva las altas individuales de solares y edificios. Las partidas de sesiones previas sin guardado son irrecuperables.

Se aplazan el flujo de ensayos F8, la variación de patios, exteriores públicos, inspección sin vegetación, tala, faros nocturnos, rediseño general y velocidad de simulación.

## Sprint 01 · seguimiento

Entrega en [PR #1 en borrador](https://github.com/URDEONN/UNSCRIPTED/pull/1), base master 4f56f85. Sin merge. Los resultados de la Fase 0 se conservan al final como registro histórico.

01-A. Rama creada desde origin/master 4f56f85. Diagnóstico independiente, controles y F5 aprobados. MCP 0.19.0 descubierto y verificado en copia aislada tras corregir el inicio durante el escaneo. Exclusiones del MP4 y derivados confirmadas.

01-B a E. Video analizado en REFERENCE_ANALYSIS.md. Cámara aérea con ajuste de proyección, SubViewport, terreno de 512 m y ruta cerrada de 1062 m en scenes/main/rural.tscn. Primera vista en captures/sprint_01/iterations/base.png.

01-F a H. Vivero revisado a dos escalas, copas refinadas y pradera poblada por lotes de 32 m. Inspeccionadas las vistas bosque, panorama, hojas y prado. Se corrigió el sombreado del pasto.

01-I a L. Escena rural de entrada, circulación en dos sentidos, seis carrocerías, seguimiento, viento, estelas condicionales, panel y EnvironmentLab. Elegidos 50°, 960×540 y mediodía tras comparar inclinación, resolución y luz. Se adelantó el compacto para despejar su silueta.

01-M a N. 49 scripts, ambas validaciones, matriz de 18 pasadas y resistencia de 300,01 s completadas. 25 vistas, dos videos y análisis local excluidos de Git. [Informe de entrega](SPRINT_01_REPORT.md). Próximo paso verificable, revisar la presentación en el equipo del usuario y decidir si se ajustan las oclusiones y la regeneración. No comenzar el Sprint 02 sin autorización.

## Archivo de Fase 0 al 19-12-2026

**Infraestructura funcional.** El último estado comprobado es el diagnóstico 3D independiente de Windows con Godot 4.8 estable. El proyecto arranca sin red, MCP ni biblioteca externa. La Fase 0 termina aquí. No se ha iniciado el Sprint 01.

## Criterios de cierre

|Bloque|Estado y evidencia|
|---|---|
|Proyecto, entorno, estructura y Git|Comprobados. Windows PowerShell 5.1.26100.10248, motor 4.8.stable.official.6b1d9928d, Python 3.11.9, Node 20.20.0, npm 10.8.2, Codex CLI 0.179.0, Git 2.45.1.windows.1, Git LFS 3.5.1. Git ya existía sin commits ni remoto. Se conservaron master e identidad.|
|Documentación y continuidad|AGENTS.md, README.md y guías en docs. El diseño a largo plazo se mantiene diferenciado del diagnóstico.|
|Biblioteca y licencias|13 de 13 repositorios presentes, limpios y evaluados por inspección. Sin incorporar clones. [Dependencias](DEPENDENCIES.md) y [licencias](LICENSES.md). Compatibilidad binaria externa sin probar.|
|MCP|Investigado, seleccionado, instalado, registrado, iniciado y conectado. Dos ejecuciones completas verificadas por stdio. [Instalación y respaldo](MCP_SETUP.md). Descubrimiento interactivo en la sesión Codex original sin comprobar.|
|Escena y automatización|Cámara, grid métrico, objetos, materiales, sol, sombras, esfera móvil e interfaz. Seis scripts principales y auxiliares comprobados. [Pruebas e imágenes](TESTING.md).|
|Rendimiento|Comparativa nativa 1080p con 600 fotogramas por modo tras 120 de calentamiento. Forward+ p95 2,703 ms. [Datos y limitaciones](PERFORMANCE.md).|
|Correcciones|Resueltos errores por entorno restringido, alta de escena de medición, dimensiones de ventana, retícula y lectura inicial del panel. Sin errores críticos pendientes en las pruebas finales.|

## Historial local de implementación

- 98d829d estructura y exclusiones.
- 9613ab7 complemento, registro reproducible y prueba MCP.
- c3c9000 diagnóstico interactivo.
- 7a1e102 automatización y regresión.
- 4f56f85 cierre documental de Fase 0.

## 02A.0
Base c7d582d recuperada por el conector GitHub. Godot 4.8 y Vulkan llvmpipe reprodujeron 113815 instancias, 56 vehículos y 1062,254 m. Siguiente paso, estado y red.

02A.1, 3 y 4 · Ciudad conserva propuestas, cortes, historial y etapas. Obras combina alturas y exclusiones por vértice en regiones de 64 y 32 m. Análisis sintáctico correcto. Pendientes integración y pruebas.

02A.2 a 9 · Editor, seis modelos con materiales compartidos, desvío de tráfico, Barrio, Escala y UrbanLab. RURAL_TEST_OK y URBANO_OK en Linux tras separar las pruebas de demolición y 30 operaciones. Dos revisiones gráficas de cubiertas, accesos y límites. Siguiente, galería y mediciones.

### Reanudación de 02A en Windows

Se verificó la cadena c7d582d → 3866f67. Se conserva el trabajo urbano remoto. Nueva base rural medida con 4.8, Vulkan y RTX 3050 a 1080p, 168,81 FPS. Importación y primera captura de Barrio correctas. Se observaron cubiertas lisas y accesos rígidos. Cinco fotos locales y ambos vídeos de Sprint 01 decodificados. D2 devolvió HTTP 403. Pendiente verificar y corregir los cortes de la red, accesos y restauración.

02A.1 y 3–5 · Ciudad identifica tramos entre cruces, limita pendientes y comprueba accesos girados. Desvío recorre tramos, reserva el reingreso y conserva los 56 vehículos. Obras recompone accesos y alturas desde la base. RED_URBANA_OK en 180 s simulados, 546,21 m urbanos, un retorno y 30 deshacer/rehacer. En curso resistencia gráfica. Siguiente, validar interacción, cimentaciones y regeneración de lotes.

02A.2 y 8 · Barra con iconos originales, miniaturas de geometría real, atajos contextuales y capa V en UrbanLab. URBANO_OK con y sin ventana. Se verificaron proyección a 12 y 94 m, 1280, 1600 y 1920, F9, edición en pausa, colisión y restitución exacta de alturas y recuentos. Primera galería de 42 vistas para revisar cubiertas, jardinería, acceso y escala.

02A.3 · Resistencia detectó bloqueo durante la tercera reincorporación. La reserva ahora deja pasar los coches cuya distancia de frenado ya invade el cruce. Regresión de 600 s simulados con siete retornos. Se corrigió el polvo en calles asfaltadas. Nueva sesión gráfica en curso.

02A.6, 7 y 9 · Segunda y tercera revisión con vistas frontales y traseras. Azoteas ventiladas, lucernarios, piñón del chalet, materiales con detalle dependiente de escala y jardines agrupados. Rótulos orientados. P02 como equipamiento estático. Se comprobó la relación entre patrón humano, dos vehículos, casa y poste. Barrio con 16 viviendas, tres equipamientos y dos solares. Pendiente revisión del vídeo y perfil.

02A.9 · Prueba de selección por volumen desde cámara ortográfica y recuperación de los accesos anteriores al deshacer la retirada de una vía. URBANO_OK. El vídeo general se codificó y se inspeccionó su secuencia de construcción. Falta verificar las otras grabaciones y la batería completa de rendimiento.

02A.10 · Validar-Sprint mediante Urbano.ps1 Validar pasó con 63 scripts y regresión gráfica. Validada galería de 46 PNG y cuatro vídeos, 3990 cuadros a 1080p30. Segunda resistencia completa en ventana, 600 s, siete regresos y 2463,3 m urbanos. Esa sesión precede a añadir P02. Siguiente, cerrar perfil, revisión Git y PR.

02A.10 · PERFIL_OK, casos A–H hasta 100 edificios. La caché regional redujo P95 de edición repetida de 49,73 ms a 9,91 ms. URBANO_OK comprueba la altura de la malla real. Se confirmó la retícula en una nueva toma. Tras medir el reparto se preservan dos solares libres junto a los 19 edificios y Poblar vía puede reutilizarlos. RED_URBANA_OK con la comprobación nueva.

Cierre 02A · [Informe y 54 criterios](SPRINT_02A_REPORT.md). [PR #2 en borrador](https://github.com/URDEONN/UNSCRIPTED/pull/2) contra la rama rural. Última pasada SPRINT_02A_OK y GALERIA_VALIDADA 47. Pendientes aprobación visual, ampliación de tráfico concurrente y contención adaptativa. No comenzar 02B sin autorización.

## 02D-B · Arquitectura residencial procedural V3 (en curso)

Rama `feat/02d-arquitectura-residencial-v3` sobre `deb06e2` (base 02C). Objetivo: identidad chilena por vivienda y fin de las filas clonadas.

- Nuevo módulo `world/urbanismo/viviendas/perfil.gd`: receta determinista por (tipo, variante, id) con sub-generadores independientes (volumen, materiales, techumbre, vanos, cierres, sendero, jardín, accesorios, conservación). Ocho familias visuales A–H asignadas a R01–R12. La clave de la receta indexa la caché de mallas.
- `arquitectura.gd`: `modelo()` acepta `semilla` (id del edificio desde `instancia()`); etapa 4 residencial = estructura (muros, zócalos, cobertizos) y etapa 5 = terminaciones (techumbre, vanos, puertas, cercos, jardín, accesorios) con marcado por vértice independiente. Nuevos componentes: cubierta a cuatro aguas, anexo posterior de ampliación, 4 estilos de cerco adicionales (reja horizontal, malla, cerco rural, pandereta), 3 variantes de portón, ventanas con marcos/divisiones/protecciones/alféizares, puertas metálicas/vidrio/reforzadas, dotación de patio (maceteros, plantas, mesa, tendedero, bicicleta, basurero, medidor, buzón, leñera, bodega, materiales, árboles, farol de acceso, antena).
- Verificación: `tests/viviendas_02d_check.gd` (determinismo, 8 recetas únicas por tipo, etapas 1–5 no vacías, etapa 5 > etapa 4, caché) → 0 fallos. `tests/capturas_viviendas_02d.gd` → 13 PNG antes/después en `captures/viviendas_02d/` y galería `docs/galeria_viviendas_02d.html` (`python tools/galeria_viviendas_02d.py`).
- Validación: `Validar-Proyecto.ps1` → SCRIPTS 203 FALLOS 0, RURAL_TEST_OK, VALIDACION_OK. `Diagnostico.ps1` → entorno correcto.
- Pendiente: revisión visual humana de la galería, medición de rendimiento comparativa, commit final.

### Cierres modulares continuos (requisito adicional 02D-B)

- Nuevo módulo desacoplado `world/urbanismo/cierres/cierres_modulares.gd`: API `planificar()` (sin geometría, para ghost/editor) y `trazar()`/`malla()` sobre polilínea de puntos 3D. 10 estilos: reja, madera, murete+reja, seto, reja horizontal, malla, rural, pandereta, muro ladrillo, muro bajo+reja.
- Geometría: módulos de longitud útil nominal por estilo con último módulo paramétrico por arista (reparte barroteo sin deformar pilares), pilares compartidos deduplicados por posición en juntas/esquinas/aberturas, orientación automática por dirección del tramo, pendiente real por interpolación lineal de los puntos, esquinas con pilar reforzado, perímetros cerrados, aberturas peatonales/vehiculares con dintel y hoja, semilla por opciones para determinismo.
- `_cerco_frente` de `arquitectura.gd` ahora delega en `Cierres.trazar` con los estilos 0–7 de la receta y aberturas en los vanos de puerta; el marcado de obra usa los rangos de vértices devueltos. Los tramos antiguos `_tramo_cerco`/`_porton_peatonal` se conservan solo para el cerco escolar.
- Verificación: `tests/viviendas_02d_check.gd` añade 15 comprobaciones de cierres (5 módulos en 10 m, abertura reduce módulos, 3 esquinas en perímetro cerrado, geometría en los 10 estilos, malla determinista) → FALLOS=0. Demo gráfica `tests/cierres_modulares_demo.gd` → 4 PNG en `captures/cierres_02d/` (tramo recto, esquina+perímetro, pendiente, portón+peatonal) en Vulkan Forward+.
### Correcciones post-entrega 02D-B

- Techos R07: la cubierta a cuatro aguas de la receta dejaba la cumbrera a lo largo de Z y el muro cortafuegos (y=6.65) atravesaba ambas techumbres. `techo()` acepta `forzar_dos_aguas` y R07 la usa siempre; además el muro se bajó a coronación 5.45 (bajo el alero 5.56) por ser interior. Regresión añadida al check headless.
- Portones peatonales: la abertura del sistema modular recupera las 3 variantes de la receta (`porton`: hoja ajar, metálica con barrotes, doble madera) y `_cerco_frente` las propaga desde `_rec`.

### Colisión del cerco residencial

- Los autos atravesaban el cerco frontal porque `huella_solida` solo cubría la parcela (`tam`) y el cerco queda 2.3–3.2 m más adelante. Nueva `CatEdif.cerco_solido_local(tipo, variante)` replica los rangos X de `_cerco_frente` por tipo (incluye el desplazamiento por `lado_garaje` y el hueco lateral de R04) y `descriptor()` añade la caja `cerco_frente` (alto 1.7) a `huella_solida` de las 12 viviendas. El índice de obstáculos de `conduccion.gd` la recoge sin cambios: los vehículos ya no cruzan la línea del cerco. Los vanos peatonales quedan cerrados para autos (no existe paso vehicular por el frente).

## Sprint 03F

Se prepara la locomoción procedural de Humanos V1.1, el desvío local con validación de sólidos, la transferencia de autoridad manual y la inteligencia individual con LimboAI. Consulta [arquitectura y contrato 03D](SPRINT_03F_INTELIGENCIA.md) y [resultados de pruebas y rendimiento](SPRINT_03F_PRUEBAS.md).
