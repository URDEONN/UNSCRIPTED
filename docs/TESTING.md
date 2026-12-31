# Validación y regresión

## Sprint 03B · Revisión visual de Humanos V1

Godot 4.8 ejecutó 32 comprobaciones de contrato y 7 del barrio con captura, sin fallos. El benchmark también finalizó sin fallos. Para H01, los LOD generaron 866, 382 y 322 triángulos. Se inspeccionaron las vistas frontal y oblicua de los cinco arquetipos a 1600 × 900 y la escena del paradero. El montaje del barrio aún coloca al trabajador por encima del asiento. Windows registró avisos de certificados y de guardado de la caché de shaders.

## Sprint 02E.4 · Integración

La prueba `tests/02e_herramientas/integracion_02e4.gd` ejecuta el barrio real y comprueba entrada a VIAL, acceso a CIERRES, tramo y portón, colisión de conducción con el portón cerrado y libre paso al abrirlo. También cubre el traspaso y suspensión de ARQUITECTURA por el menú, guardado preparado, mundo nuevo y restauración de diez viviendas, cierre y estado abierto persistido. Resultado local: `INTEGRACION_02E4 fallos=0`.

La prueba se agregó a `tools/Probar-02E-Vial.ps1 -Modo Validar`, junto con la batería vial y la regresión del gestor. Las capturas se generan ejecutando el test con `--script res://tests/02e_herramientas/integracion_02e4.gd -- captura`; `01_cierres.png` y `02_arquitectura.png` se inspeccionaron en Vulkan Forward+ 1.4.341 con la RTX 3050 Laptop GPU. La comprobación gráfica del motor requiere acceso al almacén de certificados de Windows.

## Sprint 02E.4 · Base de integración

En Windows PowerShell 5.1, sobre `4643c43`, `Diagnostico.ps1` detectó Godot `4.8.stable.official.6b1d9928d`. Pasaron `Validar-Proyecto.ps1 -Grafica` (`SCRIPTS 262 FALLOS 0`, `RURAL_TEST_OK`, `VALIDACION_OK`) y `Probar-02E3.ps1 -Opcion 8` (incluidas diez recargas del barrio, 87 casos de impacto y la aceptación del editor). La validación gráfica necesitó acceso al almacén de certificados de Windows desde el proceso de Godot.

`tests/02e_arquitectura/vistas_02e3.gd` generó nueve vistas en Vulkan `1.4.341` Forward+ con la RTX 3050 Laptop. Se inspeccionaron `20_Editor_1280.png`, `23_Barrio.png` y `24_Conduccion.png`, todas de 1280 × 720, bajo `captures/02e3_arquitectura/despues/`. En el barrio se mantuvo la semilla 37127 y la flota rural de 56 vehículos.

`tools/galeria_02e3.py --godot <ejecutable>` regeneró `captures/02e3_arquitectura/galeria.html` con 114 fichas, 79 pares y las diez viviendas con su vista de `5dab916`. La comparación de `Casas_9.png` muestra el nuevo cerco perimetral y el acceso alineado con el sendero.

Con la misma GPU, resolución y VSync desactivado, `render_02e3.gd` midió 1,21 ms por cuadro con 10 viviendas y 2,02 ms con 250. La incorporación de las últimas 150 tomó 1,15 s. Cada tamaño se midió en una toma de 12 cuadros tras cinco de calentamiento en el escenario aislado de viviendas.

## Sprint 02E.3 · Constructor arquitectónico

Con Godot 4.8 disponible, ejecutar `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\Probar-02E3.ps1 -Opcion 2` para el barrio. Omitir `-Opcion 2` abre el menú. Las pruebas de conducción registraron 87 comprobaciones sin fallos y se probaron diez restauraciones del barrio en Linux. Las capturas se generan localmente con la opción 10, Git y Python 3.11.

## Sprint 02E.1-A · Estabilización vial

`tools/Probar-02E-Vial.ps1 -Modo Validar -Grafica` ejecuta la validación del proyecto, las probetas geométricas, la previsualización sobre terreno nivelado, las miniaturas, el laboratorio y la entrada con eventos de la escena jugable. Los modos `Capturas`, `Interaccion -Grafica` y `Benchmark` escriben la evidencia en `captures/02e_1_vial`. [Detalles y comandos](SPRINT_02E_1_A.md).

## Sprint 02E-A · Vialidad

[Informe de implementación y pruebas](SPRINT_02E_A_VIAL.md).

## Sprint 02D · integración general

El lanzador con el argumento Validar corre las suites integradas. El informe incluye pruebas de guardado, evidencias gráficas y la comparación con 02C. [Informe de integración](INTEGRACION_02D.md).

## Sprint 02D-C

Godot 4.8 Forward+ en RTX 3050 Laptop. La batería gráfica del repositorio validó importación, 200 scripts, controles y editor rural. En este entorno se filtró únicamente el aviso del almacén de certificados de Windows. La prueba gráfica de conducción también cubre el poste automático, la reversa tras el impacto, el resalto, el reingreso y las tres distancias. Las capturas comparables están en `.local/comparativa-02d`. La toma del cable se preparó con dos postes en la misma posición en ambas versiones, después del perfil.

## Sprint 02C

Godot 4.8 estable. Diagnóstico, validación gráfica del repositorio, conducción en Vulkan, integración D3 y comprobaciones headless de P10, R07, partidas v3/v4, catálogo y energía. Las pruebas de partidas usaron datos sintéticos. Las capturas quedan en .local/02c-capturas.

Comparativa aérea en rural.tscn, RTX 3050 Laptop, Vulkan Forward+, semilla 37127, 56 vehículos, 113.815 instancias vegetales, resolución interna 960 × 540 y salida 1280 × 720, zoom 54, 300 muestras tras 110 cuadros de calentamiento y VSync desactivado. En la base D3 se observaron 138,0 FPS, p95 de 8,97 ms y 126,1 MiB de memoria de vídeo informada por Godot. Con dos cascadas se observaron 210,5 FPS, p95 de 6,24 ms y 127,2 MiB. El ensayo intermedio del sprint con cuatro cascadas registró 88,1 FPS. Son muestras cortas del mismo encuadre, sin garantía sobre cargas urbanas o conducción nocturna prolongada.

## Urbanismo V2.1 (rama `fix/urbanismo-v2-1-antigravity`)

- **Entorno:** Windows PowerShell `5.1.26100.10248`, Godot `4.8.stable.official.6b1d9928d`, Vulkan `1.4.341` Forward+, `NVIDIA GeForce RTX 3050 Laptop GPU`, semilla `37127`, `1280×720`.
- **Suite nueva `tests/urbanismo_v21/`:**
  - `test_p0_senales_historial_mundos.gd` (headless): `TEST_P0_SENALES_HISTORIAL_OK` (300 movimientos → 0 señales creadas, <=1 preview; 100 señales + resalto + Ctrl+Z/Y; orden cronológico; 10 mundos aislados).
  - `test_p0_rendimiento_via0_y_pintura.gd` (Vulkan Forward+): `TEST_P0_PERF_OK graf=true` (`sin_sel` 124,6 FPS · 8,03 ms · 623 draws; `calle_corta` 136,3 FPS; `calle_larga` 145,3 FPS; `via_0` 143,9 FPS · 6,95 ms · 622 draws; `repintados_100` avg `5,33 ms` max `71,58 ms`; `arrastre_300` total `211,26 ms` avg `0,70 ms`).
  - `test_p1_p10_y_vegetacion.gd` (headless): `TEST_P1_P10_VEG_OK` (P10 limpio en 4 orientaciones/pendientes, 6 plazas intactas, despeje permanente, árbol manual protegido, borrador no restaura, Ctrl+Z restaura).
  - `test_p1_cables_y_preview.gd` (headless): `TEST_P1_CABLES_OK` (variantes lógicas, desconexión manual sin autoreconexión, sin poste fantasma, catenaria real, Ctrl+Z/Y).
  - `test_p1_p2_veredas_circulos_rotacion.gd` (headless): `TEST_P1_P2_VEREDAS_CIRCULOS_ROT_OK nodos_vereda=4` (normales superiores válidas en ambos costados, 4 materiales, UI/preview `Veredas`, `_circulo_suave`, rotación `R`/`Mayús+R`).
  - `capturas_v21.gd -- --fase=antes|despues` (Vulkan Forward+, `1280×720`): `CAPTURAS_V21_OK fase=despues` (`METRICA_P01 delta=1 sen_fin=0`, 8 PNG en `captures/urbanismo_v21/despues/` inspeccionados).
- **Regresión y diagnóstico:** `red_electrica_v2.gd` (`RED_ELECTRICA_V2_OK`), `regresion_hotfix_v2.gd` (`REGRESION_HOTFIX_V2_OK postes_arrastre=2`), `urbanismo_integral_escenarios.gd` (`URBANISMO_INTEGRAL_OK`), `Diagnostico.ps1` y `Validar-Proyecto.ps1 -Grafica` (`Importacion OK`, `SCRIPTS 171 FALLOS 0`, `RURAL_TEST_OK`, `VALIDACION_OK`).
- **Aislamiento:** `git diff --name-only 0296ef4..HEAD` confirmó 0 archivos reservados a Codex modificados. Informe completo en [HOTFIX_URBANISMO_V21.md](HOTFIX_URBANISMO_V21.md).

## Urbanismo V2 · Hotfix de pruebas reales

- **Entorno:** Windows PowerShell `5.1.26100.10248`, Godot `4.8.stable.official.6b1d9928d`, Vulkan `1.4.341` Forward+, `NVIDIA GeForce RTX 3050 Laptop GPU`.
- **`tests/regresion_hotfix_v2.gd` (headless):** verifica latencia de pintado/borrado/colocación, `P11` en `Servicios` con `P11_0.png`, selección persistente de `mob_arbol_urbano`, selección/opciones/`Pasos peatonales`/borrado de vías, nivelación de `P11` y arrastre corto de postes (`< 18 m`). Resultado: `REGRESION_HOTFIX_V2_OK postes_arrastre=2` (`PERF superficie_400=3.20ms cache=0.014ms trazo=0.82ms`, `PERF colocar_mob=0.27ms quitar_mob=0.03ms`, `P11 cota=-0.90 h_antes=-0.90 h_desp=-0.90`).
- **`tests/red_electrica_v2.gd` (headless):** ampliado con bloqueo por casa de 1 piso (`alto=4,7`), límite de 2 enlaces automáticos por poste en grupo de 4 postes y 3.er enlace manual permitido. Resultado: `RED_ELECTRICA_V2_OK`.
- **`tests/capturas_hotfix_v2.gd` (Vulkan Forward+, `1920×1080`, interna `640×360`):** 5 capturas en `captures/urbanismo_v2/hotfix/` (`01_c03_supermercado_entrada.png`, `02_c07_ferreteria_entrada.png`, `03_c04_servicentro_entrada.png`, `04_p11_nivelada_y_cables.png`, `05_ui_servicios_p11.png`) inspeccionadas visualmente: accesos adaptables desde la fachada hasta la vereda sin losas flotantes ni abultamiento, rótulos `FERRETERÍA` y `SUBESTACIÓN` legibles, cables libres de edificios, `P11` nivelada y miniatura visible en `Servicios → Plazas / Transp.`.
- **Miniaturas y regresión:** `PreviewLab.tscn` (`PREVIEWLAB_02B3_OK total 155 regeneradas 119`; `C03_0`, `C07_0`, `C04_0` y `P11_0` inspeccionadas), `tests/urbanismo_integral_escenarios.gd` (`URBANISMO_INTEGRAL_OK`: 110 viviendas, cebras `4`, angostas `0`) y `.\tools\Validar-Proyecto.ps1 -Grafica` (`Importacion OK`, `SCRIPTS 165 FALLOS 0`, `RURAL_TEST_OK`, `VALIDACION_OK`).

## Urbanismo V2 (rama `feat/urbanismo-v2-antigravity`)

- **Entorno verificado:** Windows PowerShell `5.1.26100.10248`, Godot `4.8.stable.official.6b1d9928d`, Vulkan `1.4.341` Forward+, `NVIDIA GeForce RTX 3050 Laptop GPU`, ventana `1280 × 720` (SubViewport interno `960 × 540`, calidad `1`, semilla `37127`).
- **Pruebas nuevas añadidas:**
  - `tests/capturas_urbanismo_v2.gd -- --fase=antes|despues`: 22 capturas reales Vulkan Forward+ cubriendo las 17 evidencias solicitadas (R07, puertas/cercos, P10, intersecciones/cebras, césped natural vs pintado, pintura circular, ventanas al anochecer, alumbrado residencial, plaza iluminada, fuente, banca, escuela P05, multicancha P07, red eléctrica + P11, catálogo de 12 árboles, postes en curva y selección/borrado dentro de P06). Resultado final: `CAPTURAS_URBANISMO_V2_OK`, `capturas=22`, `0` advertencias.
  - `tests/red_electrica_v2.gd` (headless puro): transición `legacy_activo` → `estricto`, BFS de suministro desde subestación, conexión manual, rechazo de duplicados, colisión segmento-vs-OBB contra edificios, autoconexión, borrado en cascada de cables y serialización `exportar()`/`importar()`. Resultado: `RED_ELECTRICA_V2_OK`.
- **Regresión integral:** `revisar_scripts.gd` (`SCRIPTS 163 FALLOS 0`), `tests/urbanismo_integral_escenarios.gd` (`URBANISMO_INTEGRAL_OK`: cebras Escenario B reducidas de 8 a 4 sin angostas, 110 viviendas, persistencia Formato 4), `PreviewLab.tscn -- forzar` (`PREVIEWLAB_02B3_OK total 155 regeneradas 155`), `.\tools\Diagnostico.ps1` y `.\tools\Validar-Proyecto.ps1 -Grafica` (`RURAL_TEST_OK`, `FRENO 514 pixeles mas rojos, otros cambios 0 VIENTO true`, `VALIDACION_OK`).
- **Aislamiento:** comprobado con `git diff --name-only bdf361bd344d415e46b1b4f98d7bb232a9fa5545..HEAD` que cero archivos reservados a Codex fueron modificados.

## Sprint 02B.2

En la variante con reloj desplegable, `.\tools\Sprint-02B2.ps1 Faros` comprueba la iluminación del terreno y los faros visibles con la simulación en pausa a escalas 12, 54, 94 y 125, con 56 y 128 vehículos. Mide también una vista panorámica con y sin proyección.

La variante de interfaz incluye `.\tools\Sprint-02B2.ps1 Interfaz`. Comprueba el foco de pausa, navegación por teclado, cancelación, viviendas, tala, selección vial y la separación entre reloj y F7. Guarda vistas de 960 × 540, 1280 × 720 y 1920 × 1080 en `.local/interfaz_02b2/`.

En Windows PowerShell 5.1, desde la raíz, usa `.\tools\Sprint-02B2.ps1 Validar` para la batería con gráficos. `Recuperacion -Segundos 120 -Fotos` busca las tres reproducciones locales y verifica copias y recarga en procesos distintos. `-Partida` admite otra ruta .uns. Los informes y copias son privados y quedan en `.local`. Se comprueban las huellas antes y después. `Resistencia -Segundos 86400` usa el barrio o un archivo si se especifica. La duración corresponde a segundos de simulación con 30 pasos por segundo.

- `Geometria`, `Mutaciones`, `Callejones`, `Unidireccionales` y `Colisiones` comprueban vistas previas, divisiones bajo tráfico, protecciones, retornos y continuidad. El monitor compara cajas orientadas en XZ, añade 12 cm longitudinales por extremo y distingue proximidad (±2 cm) de penetración mayor. El barrido interpola la posición y el arco de giro entre poses por subdivisión hasta descartar el intervalo o acotar el movimiento restante por debajo de 1 mm. Esta comprobación mide las huellas proyectadas en el plano horizontal.
- `Semillas`, `Tala`, `Tiempo`, `Faros` y `Persistencia` comprueban determinismo, exclusiones, pausa con permiso activo, multiplicadores, luz proyectada y recarga. Ejecutar `Semillas -Segundos 120` añade un acceso real y tráfico a 95 km/h en cada una de las diez semillas. `Perfil` requiere escritorio y `Estres` mide una red compartida sin renderizado.
- El caudal cuenta recorridos urbanos completos. Las filas se agrupan por líder detenido y las paradas por episodios muestreados cada segundo por debajo de 0,01 m/s. Los tiempos de permiso incluyen solicitudes. Se informan por separado los segundos de permiso comprometido y de ocupación de conectores.

## Sprint 02B.1

Ejecutar en Windows PowerShell 5.1 desde la raíz. Los ensayos escriben en `.local/sprint_02b1` y en los directorios de ensayo de 02B. Conservar en privado las carpetas que contienen copias. Cada ejecución de recuperación calcula SHA-256, copia la entrada, comprueba la copia y vuelve a comprobar el original. Se necesitan archivos de esquema 1 con los estados correspondientes para el descubrimiento de A y B.

~~~powershell
.\tools\Sprint-02B1.ps1 Pruebas
.\tools\Sprint-02B1.ps1 Validar
.\tools\Sprint-02B1.ps1 Recuperacion -Segundos 3600 -Fotos
.\tools\Sprint-02B1.ps1 Trafico -Vehiculos 100 -Kmh 95 -Segundos 1800
.\tools\Sprint-02B1.ps1 Estres -Segundos 20
.\tools\Sprint-02B1.ps1 Resistencia -Segundos 5400
~~~

`Pruebas` reúne tráfico, perfiles y persistencia. `Validar` añade ventanas reales, galerías, importación y controles de regresión. `Geometria`, `Unidireccionales`, `Persistencia` y `Galeria` ejecutan grupos específicos. `Perfil` conserva la comparación con el escenario 02B. `PartidaA` y `PartidaB` ejecutan una sola prueba. `ReproducirTaco` observa las dos entradas con el código instalado. `Recuperacion` comprueba también la escritura de una copia tras 120 s y su lectura en otro proceso durante 120 s. Admite `-Partida` con una ruta a un .uns de tráfico activo con recorridos urbanos. La ejecución prolongada parte de la misma entrada aislada.

La simulación avanza a 30 Hz. El monitor agrupa tres pasos por medida, comprueba posiciones cada 0,1 s y agrega por segundo. El umbral de parada es 0,01 m/s para descartar residuos numéricos. Se comprueban identidad y cantidad de vehículos, progreso, hueco rural, contactos y saltos muestreados. El P95 de espera corresponde a máximos por segundo. La prueba de estrés emplea un circuito conectado de unos 6,97 km y un ramal. Se mide la simulación sin representación gráfica.

## Sprint 02B

Desde PowerShell en la raíz, `.\tools\Sprint-02B.ps1 Validar` ejecuta Red, Seguridad, Partidas, Galeria y la validación de 02A con ventana. `Pruebas` omite la parte gráfica. `Barrio` abre la integración. `Perfil` y `VSync` miden el mismo recorrido y `Estres` ejecuta la lógica de varias comarcas sin GPU. Los registros, PNG y comparaciones están en `.local/sprint_02b`. El modo `Ruta` imprime el directorio de partidas. Las pruebas usan otra raíz bajo `user://pruebas_02b/<id>/`.

- Red y Seguridad comprueban trazados, cruce, enlaces de 7,2 m, recorrido de diez intervalos por sentido, prolongación de 40 a 80 m, bloqueo e historial. Comparan rectángulos orientados cada 0,1 s durante 600 s en Barrio 02B con 1,8 m de ancho de referencia y largos por modelo.
- Partidas ejecuta dos procesos, compara firmas de datos, alturas, vegetación, conectividad y nodos del mundo. También comprueba obras a medio terminar, corrupción, referencias, rotación y recuperación.
- Galeria captura Barrio 02B con cinco o más coches urbanos, F7, capas, selección de vía, guardado, aviso de cierre y recuperación. Verificar visualmente la transición de tierra en (−38, 55), el enlace en (42, 76), la bifurcación en (111, 55) y el acceso rural en (0, 3).
- Prueba manual complementaria. Pulsar B, 1 y una calle, cerrar al tráfico, intentar Supr con un coche encima y repetir al despejarse. Deshacer, guardar como, cerrar la ventana y continuar en otra ejecución. Revisar la barra de tareas con el escalado de escritorio habitual y comparar los controles con y sin bordes.

## Validación de 02A

Desde la raíz en Windows PowerShell 5.1, con el ejecutable de Godot 4.8 detectable mediante Comun.ps1, ejecutar los modos por separado. Reservar la GPU para Perfil y cerrar grabaciones antes de medir.

```powershell
.\tools\Urbano.ps1 Diagnostico
.\tools\Urbano.ps1 Validar
.\tools\Urbano.ps1 Pruebas
.\tools\Urbano.ps1 Validar -Headless
.\tools\Urbano.ps1 Resistencia -Segundos 600
.\tools\Urbano.ps1 Perfil
.\tools\Urbano.ps1 Galeria
.\tools\Urbano.ps1 Videos
```

Validar importa sin puente, analiza GDScript, comprueba PowerShell y ejecuta las pruebas previas con capturas, la red lógica y el editor. -Headless omite las pruebas gráficas. Los registros de la batería urbana se guardan en `.local/sprint_02a/diagnostics`. El JSON de Perfil se escribe en benchmarks. El primer caso reproduce el escenario sin construir de la rama actual. Para la referencia histórica usar Benchmark.ps1 desde una copia limpia de c7d582d.

Galeria y Videos utilizan el entorno Python local de 01. Si falta, se prepara una sola vez con los comandos siguientes.

```powershell
python -m venv .local\analisis
.\.local\analisis\Scripts\python.exe -m pip install -r tools\reference_analysis\requirements.txt
```

Los PNG se escriben en captures y la hoja en comparisons. Videos -Video 1, 2, 3 o 4 graba una sola toma. Reservar unos 12 GB libres para la secuencia temporal de mayor tamaño. La herramienta comprueba la longitud RGBA, codifica H.264 sin audio, decodifica cada fotograma, comprueba tamaño, cadencia y luminancia y busca repeticiones exactas de al menos un segundo. Los MP4 y sus hojas de contacto quedan en videos. La prueba de resistencia verifica conteos, movimiento y crecimiento de memoria cada 30 segundos. El recuento de nodos puede subir al terminar las obras iniciales.

### Ejecución directa en Linux o en otro entorno con Godot

```sh
godot --version
godot --headless --path . --import
godot --headless --path . --script res://tests/revisar_scripts.gd
godot --headless --path . --script res://tests/controles.gd
godot --headless --path . --script res://tests/rural.gd
godot --headless --path . --script res://tests/red_urbana.gd
godot --headless --path . --script res://tests/urbano.gd
godot --path . --max-fps 60 --script res://tests/resistencia_urbana.gd -- 600
godot --path . --disable-vsync --script res://tests/perfil_urbano.gd
godot --path . --script res://tests/galeria_urbana.gd
```

Las tres últimas órdenes requieren una sesión gráfica para aportar evidencia de renderizado. Revisar el código de salida y los mensajes ERROR, SCRIPT ERROR y SHADER ERROR. Se espera RED_URBANA_OK, URBANO_OK, RESISTENCIA_OK, PERFIL_OK y GALERIA_OK según el caso. Los resultados actuales proceden de Windows. La ejecución Linux queda como procedimiento reproducible.


## Sprint 01

La prueba gráfica adicional tests/efectos.gd provocó un frenado ante un líder detenido. Con la pose y luz congeladas comparó el shader con y sin la orden de freno. Se inspeccionaron ambas capturas. En 960×540, 512 píxeles aumentaron en rojo y ninguno cambió de otra forma por encima del umbral. En el mismo experimento se verificó que solo al cambiar el reloj del viento también cambia el dibujo de la vegetación.

Ejecutadas las dos variantes de Validar-Proyecto.ps1. Importación y 49 scripts sin fallos, tres entradas comprobadas, diagnóstico independiente, dos formatos de F5 verificados por reapertura. El diagnóstico se midió de nuevo con 120 muestras. Los lanzadores de la escena principal y EnvironmentLab se comprobaron con 60 cuadros.

- **Generación.** Se repitieron mapas y lotes con 37127 y se contrastó altura con 37128. F3 generó otra comarca. Se comprobaron continuidad, exclusión, transformaciones finitas y altura de apoyo. El servidor sin pantalla falló al releer MultiMesh. Se añadió la inspección de todas las transformaciones antes de subirlas y se conservó la relectura completa en la prueba gráfica.
- **Tráfico.** A 30 y 144 Hz la primera abscisa coincide tras seis segundos. En los siguientes 4.200 pasos se registraron 9.020 estados de frenado por vehículo y paso, 15,191 m de margen mínimo y 1.725,56 m acumulados para el más lento. El muestreo de cada carril cada quince pasos incluye el camión. Se probó con un líder detenido y 60 coches por sentido.
- **Controles.** Inyección de acciones y eventos reales de Godot. Movimiento, zoom, giro, límites, restauración, pausa, Tab, cambio de hora y resolución, panel, interfaz, navegación, capas, laboratorio y menú. Guardado y lectura de ajustes en .local. Inspección de galerías y vistas cercanas. No se automatizó el teclado físico del editor.
- **Resistencia.** Se descartó una serie que aceptaba entradas. Repetición aislada de cinco minutos satisfactoria. Ver [metodología y cifras](benchmarks/sprint_01/README.md).
- **Imágenes.** Ejecutar los comandos de [presentación](GRAPHICS_SETTINGS.md). Se compararon 28 tomas controladas y se inspeccionó la hoja de 25 vistas finales. El cambio medio absoluto BGR de cinco intervalos de 1/30 s en la vista cuadrada fue de 0,480 a 0,549 niveles. La repetición de la misma toma dio diferencia 0. La prueba de avance visual confirma movimiento, pero no mide todas las oclusiones posibles ni descarta aliasing al girar.
- **Demostración.** Se decodificaron 900 y 330 imágenes a 30 fps, con comprobación de tamaño, cuadros consecutivos distintos y fin de archivo. Se revisaron hojas temporales en video. Para repetir se necesitan unos 2 GB libres para el intermedio más espacio para las salidas.

El nuevo Benchmark.ps1 usa por defecto la escena rural. Para la línea base utilizar `.\tools\Benchmark.ps1 -Escena scenes/diagnostics/diagnostico.tscn`. Capturar-Escena conserva por defecto el diagnóstico. Los parámetros Fase y el pivote Orbita solo corresponden a la escena técnica.

Ejecutar desde la raíz con PowerShell 5.1. Para integración continua usar `powershell.exe -NoProfile -File .\tools\Validar-Proyecto.ps1` y comprobar el código de salida. Cero indica éxito y una excepción no controlada devuelve un código distinto de cero. Las herramientas de ventana requieren sesión de escritorio.

## Secuencia

1. Revisar estado Git y `.\tools\Diagnostico.ps1 -ProbarMCP`. Identificar Godot, complemento y servidor. El resultado CLI por sí solo no acredita un puente activo.
2. Ejecutar `.\tools\Validar-Proyecto.ps1`. Revisa archivos, sintaxis PowerShell, importación, carga de GDScript y escena principal y controles mediante eventos de entrada. Se escanean también las líneas de error porque Godot puede terminar con código 0 tras fallar un script.
3. Ejecutar `.\tools\Validar-Proyecto.ps1 -Grafica` para repetir con ventana y F5. `.\tools\Iniciar-Unscripted.ps1 -Fotogramas 100` y `.\tools\Abrir-Editor.ps1 -Fotogramas 80` permiten pruebas acotadas. Sin -Fotogramas se entrega la ventana al usuario. Se controla el PID de cada prueba y se limita su espera, sin cerrar otras aplicaciones.
4. Para comparar vistas usar los comandos de README. Capturar-Escena acepta -Escena relativa a la raíz, absoluta dentro del proyecto o res://, -Grupo, -Nombre, -Ancho, -Alto, -Espera en cuadros, -Render y -SinUI. -Posicion X,Y,Z desplaza Orbita o la cámara si no hay pivote. -Giro y -Angulo son grados. -Zoom es tamaño ortográfico o FOV. -Luz usa el nodo Sol. -Fase fija el punto de la trayectoria de diagnóstico en radianes. Esperar al menos la inicialización de la escena y aumentar -Espera para cargas asíncronas.
5. El lector espera frame_post_draw de una ventana con renderizado, guarda el PNG del viewport y lo vuelve a abrir con System.Drawing. Exige dimensiones exactas y dos colores distintos visibles no negros en el muestreo. Puede rechazar una escena deliberadamente uniforme. Revisar además a escala 1:1 el texto, las sombras, la cámara y la escala. Contrastar con referencias y repetir desde el mismo encuadre tras cada corrección. Nunca sustituir evidencia visual con archivos headless.
6. Ejecutar `.\tools\Benchmark.ps1` para comparar con PERFORMANCE.md. Usar -Render mobile y -Render gl_compatibility para alternativas. Verificar resolución, muestras y backend. Conservar el JSON completo local y registrar resultados comparables en la documentación. Revisar .local/godot-*.log si hay discrepancias.
7. Para el flujo MCP completo seguir MCP_SETUP.md. La prueba se ejecuta en copia propia de directorio temporal, comprueba la ruta del proyecto, crea un recurso y un objeto, guarda, ejecuta, consulta el árbol vivo y los errores, captura y detiene esa prueba. La copia se elimina al finalizar.

## Resultado del 19-12-2026

|Prueba|Resultado|
|---|---|
|Detección y rutas|Aprobada. GODOT_PATH de usuario válida, no heredada al inicio. Los seis scripts se invocaron desde otra carpeta. El servidor funcionó en una copia con espacios.|
|Importación y scripts|Aprobada en ejecución con acceso al perfil normal. 30 GDScript con 0 fallos incluidos los del plugin. El primer intento restringido no tenía acceso a certificados y caché.|
|Editor y juego|Aprobada. El editor activó y desactivó el complemento. El juego independiente emitió UNSCRIPTED_DIAGNOSTICO_OK.|
|Controles|Aprobada por inyección en Godot de WASD, Q/E, rueda en ambos sentidos, pausa, reanudación, F1, F2 y Escape. F5 produjo PNG en prueba gráfica. No se probó un teclado físico ni los atajos del editor embebido.|
|Capturas y HUD|Aprobada. Se inspeccionaron el primer F5, el cubo, las vistas base, lateral, nativa y órbita. La primera retícula presentaba cortes, y F5 se disparaba antes de la primera actualización del HUD. Se corrigieron con shader y espera de 450 ms en la prueba. La vista lateral recorta los bordes por el zoom. La órbita final usa 25.|
|Benchmark|La primera ejecución no montaba la escena. La segunda midió 1920×1055. Ambos intentos se invalidaron. Se cambió el orden de alta en SceneTree y el tamaño del área cliente sin bordes. Los tres renderizadores completaron la prueba a 1080p.|
|MCP|Dos pruebas completas en copias diferentes. Las dos imágenes coinciden byte a byte. El editor y el proceso de prueba se cerraron.|
|Comparación con referencias|Pendiente por ausencia de imágenes. Estabilidad del futuro pixel art en movimiento pendiente de Sprint 01.|

## Imágenes locales

Raíz `C:\Users\eduar\Documents\UNSCRIPTED\captures\diagnostics\`. Los nombres incluyen fecha, escena y prueba. Se excluyen de Git para no incrementar el historial.

|Archivo|Tamaño y uso|
|---|---|
|20261219_175922_905_diagnostico_nativa.png|1920×1080, vista principal validada|
|20261219_175925_811_diagnostico_orbita.png|960×540, ángulo alternativo, luz reducida, interfaz oculta|
|20261219_175313_364_diagnostico_base.png|1280×720, vista con panel|
|20261219_175315_910_diagnostico_lateral.png|960×540, acercamiento|
|2026-12-19T17-50-13_diagnostico_F5_1555.png|1280×720, control previo a la corrección|
|2026-12-19T17-53-12_diagnostico_F5_3460.png|1280×720, F5 tras corrección|
|2026-12-19T17-59-22_diagnostico_F5_2056.png|1280×720, regresión F5|
|20261219_174345_611178_MCP_TEST.png|768×432, cubo creado por MCP|
|20261219_180103_546756_MCP_TEST.png|768×432, segunda prueba MCP|

SHA-256 de ambos cubos `f06ca68d2c8f5dd57f156ac17e333acbafd39fc7dbc313f2c6e50b09bb2343b9`.

## Interfaz 02B.3

En Windows PowerShell, `.\tools\Sprint-02B3.ps1` sin argumentos abre el juego. Jugar, Barrio, Laboratorio y Galeria son interactivos. Miniaturas actualiza la caché de PreviewLab y -Forzar regenera las 47 vistas.

Pruebas recorre la escena con eventos de ratón y teclado, mide cien ciclos de pausa y F8 tras el calentamiento, prueba pantalla completa con reversión y compara dos renders del catálogo. Capturas añade los PNG privados de las escenas. Comparar acepta -Referencias con una carpeta externa y usa las capturas before y after de `.local/captures/sprint_02b3/`. La referencia conceptual se revisa a ojo. Rendimiento registra dos series con VSync desactivado. Regresion invoca la batería 02B.2 y Validar combina la comprobación visual con esa batería.

Partidas es opcional. Recibe -CarpetaPartidas con A.uns, B.uns y C.uns o localiza los casos por contenido. Crea copias privadas, las abre mediante el catálogo y comprueba la recarga en otro proceso. Solo se admite evidencia local.

## Sprint 02D-B · Arquitectura residencial V3

- `tests/viviendas_02d_check.gd` (headless, `--script`): verifica receta determinista por id, familia asignada, al menos 4 recetas únicas entre 8 ids por tipo, etapas 1–5 con geometría no vacía, etapa 5 con más vértices que etapa 4 y reutilización de malla por caché. Resultado: `VIVIENDAS_02D_CHECK_FALLOS=0`.
- `tests/capturas_viviendas_02d.gd` (gráfico, `--script ... -- --fase=antes|despues`): monta una calle residencial con forzado de tipos/variantes y captura 13 vistas (aérea, fachadas día/noche/atardecer, pareadas R07, R01, R02, R05, obras). Requiere modo gráfico real; las imágenes quedan en `captures/viviendas_02d/<fase>/` (excluidas de Git).
- `tools/galeria_viviendas_02d.py`: genera `docs/galeria_viviendas_02d.html` con pares antes/después; abrir directamente en el navegador.
- Regresión: `Validar-Proyecto.ps1` → SCRIPTS 203 FALLOS 0, RURAL_TEST_OK, VALIDACION_OK. `Diagnostico.ps1` → Godot 4.8 stable, Vulkan Forward+, RTX 3050 Laptop.
- Limitación conocida: la previsualización fantasma de `ui/urbanismo.gd` llama a `modelo()` sin id y usa la semilla de respaldo; puede diferir levemente de la vivienda final. Archivo UI fuera del alcance del sprint.

### Cierres modulares (adición 02D-B)

- `tests/viviendas_02d_check.gd` (headless): 15 comprobaciones nuevas — 10 m de REJA planifica 5 módulos (4 nominales + paramétrico), una abertura peatonal reduce módulos y aparece como `abertura`, un perímetro cerrado de 4 lados genera exactamente 3 esquinas internas, los 10 estilos producen geometría sobre una polilínea con pendiente, la malla es determinista con misma semilla. Resultado global: `VIVIENDAS_02D_CHECK_FALLOS=0`.
- `tests/cierres_modulares_demo.gd` (gráfico real, `--script res://tests/cierres_modulares_demo.gd`): escena mínima con suelo/luz/cámara; captura 4 vistas en `captures/cierres_02d/`: `01_tramo_recto` (reja, pandereta, malla, madera), `02_esquina_perimetro` (rural en L cerrada + muro ladrillo en perímetro), `03_pendiente` (reja ascendente y murete descendente sobre polilínea 3D), `04_porton_peatonal` (aberturas vehicular y peatonal sobre murete+reja). Imágenes excluidas de Git; revisión visual pendiente del usuario.
- Nota: los estilos del módulo (0–9) son compatibles con los cierres residenciales de `perfil.gd` (0–7); los residenciales solo usan los primeros.
### Correcciones post-entrega 02D-B

- Regresión en `tests/viviendas_02d_check.gd`: el tope del muro cortafuegos de R07 debe quedar bajo el alero (5.45 < 5.56). Verificado numéricamente sobre la malla etapa 5: cumbrera 6.81 sobre la medianera, muro 5.45, 0 NaN.
- Capturas `despues` regeneradas (13 PNG) tras el cambio de techos R07 y portones.

### Colisión del cerco (adición 02D-B)

- `tests/viviendas_02d_check.gd`: para los 12 tipos verifica que `descriptor().huella_solida` incluye `cerco_frente` con centro Z igual a `cerco_z_local(tipo)` y que R07 queda centrado. Los rangos X replican `_cerco_frente` (verificado por inspección contra los generadores).
- Pendiente verificación manual: conducir un auto contra el cerco en el juego.
