# Rendimiento

## Sprint 02D-C

`barrio-02c`, semilla 37127, 56 vehículos, 108 176 instancias de vegetación, calidad Media, 960 × 540, Vulkan, RTX 3050 Laptop y VSync desactivado. 240 cuadros por vista tras 100 de calentamiento. Última pasada, FPS y p95 en milisegundos.

| Vista fija | 02C FPS | 02D-C FPS | 02C p95 | 02D-C p95 |
| --- | ---: | ---: | ---: | ---: |
| Aérea | 173,1 | 160,1 | 5,92 | 6,50 |
| Cruce | 140,0 | 163,8 | 7,26 | 6,74 |
| Residencial | 138,1 | 193,2 | 7,55 | 6,05 |
| Rural | 105,9 | 166,0 | 10,08 | 6,62 |
| Noche | 105,0 | 179,8 | 10,24 | 6,85 |

En la pasada anterior, el sprint registró de 60,1 a 144,8 FPS y el orden de ejecución se invirtió entre pasadas. La variación limita la atribución de mejoras y deja sin confirmar el presupuesto de regresión del 15 %. Godot informó unos 133 MiB en la base y hasta 139,2 MiB en las tomas fijas del sprint. La captura adicional de conducción activa registró 184,3 FPS, p95 de 6,13 ms y 143,7 MiB. Las trayectorias de conducción activa pueden diferir entre versiones.

## Sprint 02B.2

Con Godot 4.8 estable, Vulkan Forward+, RTX 3050 Laptop, 1920 × 1080, imagen interna 960 × 540, calidad 1, 56 vehículos y VSync desactivado, la mediana de tres ejecuciones de integración fue 265,8 FPS en 02B.1 y 270,6 FPS en 02B.2. El P95 pasó de 5,12 a 5,35 ms y la memoria estática de 258 a 259 MiB. En el barrio simple se observaron 277,0 y 275,2 FPS. Son muestras cortas de 180 cuadros tras 60 de calentamiento con ensayos headless concurrentes. La variación entre ejecuciones impide atribuir diferencias pequeñas a una optimización concreta.

El ensayo de estrés comparte un circuito ampliado de 6,97 km con cuatro accesos, 11 cruces, 28 carriles, 49 conectores y doce vehículos urbanos iniciales. Se cronometra el paso del tráfico sin el auditor ni el renderizado. La población rural es mayoritaria incluso en la prueba de 1.000 vehículos. En tres repeticiones alternadas de 900 pasos, las medianas de tiempo medio por paso para 56, 100 y 250 vehículos fueron 1,05 / 1,72 / 4,55 ms en 02B.1 y 1,06 / 1,82 / 4,45 ms en 02B.2. El arbitraje con las comprobaciones adicionales pasó de 19 / 19 / 38 a 23 / 25 / 43 µs por paso.

## Sprint 02B.1

Comparación consecutiva con el perfil 02B en Godot 4.8, Windows, Vulkan Forward+, RTX 3050 Laptop, 1920 × 1080, interna 960 × 540, semilla 37127, calidad media, 56 vehículos y VSync desactivado. Se descartan 60 cuadros y se miden 180 por vista.

|Vista|02B FPS|02B.1 FPS|02B.1 P95 ms|
|---|---:|---:|---:|
|Rural|128,49|125,97|8,78|
|Barrio|117,76|119,07|8,89|
|Integración 02B|116,10|120,71|9,07|
|Integración con F7|120,46|118,55|8,91|

En integración, el tiempo de simulación por cuadro pasó de 1,21 a 1,39 ms. La memoria estática de Godot pasó de 235,97 a 257,27 MiB y la gráfica de 110,63 a 114,95 MiB. Las muestras terminaron con 7 y 5 coches urbanos respectivamente. La variación entre sesiones fue grande. Una pasada aislada de la base alcanzó 349,37 FPS en integración.

Con 1000 vehículos en el circuito ampliado y un ramal, 60 s sin renderizar dieron 11,61 ms por paso de 30 Hz, P95 de 13,73 ms y un solo recorrido urbano completo. Esta carga caracteriza principalmente el seguimiento rural.

## Sprint 02B

Godot 4.8 estable, Windows, RTX 3050 Laptop, Vulkan Forward+, 1920 × 1080, interna 960 × 540, calidad media, 37127 y 56 vehículos. `Perfil` descarta 60 cuadros y mide 180 por vista, paso visual fijo de 1/60 s y simulación de 30 Hz. Sin VSync la base ee0a190 registró 382,2 FPS rurales y 356,8 con el barrio de comparación. Tres pasadas de 02B dieron 210,1–396,0 y 173,6–343,8 respectivamente. El Barrio 02B con 7 vehículos urbanos al final de la muestra dio 176,0–330,1 FPS. La dispersión impide atribuir un cambio de FPS al código. En una pasada con VSync el barrio de comparación dio 60,0 FPS. Engine.max_fps fue cero. El banco rural independiente de 600 muestras dio 392,3 FPS, 2,55 ms medios y P95 de 2,65 ms.

La prueba de estrés agrega comarcas de hasta 56 vehículos con terreno lógico compartido, 10 s de calentamiento y 300 pasos medidos. Medias de 0,86 / 1,63 / 4,10 / 7,63 / 15,53 ms por paso para 56 / 100 / 250 / 500 / 1000. Las 18 redes del último caso tuvieron P95 de 17,84 ms y pico de 112,98 ms. No mide la capacidad de un cruce único ni del renderizado. Los intervalos intactos reutilizan curvas. El grafo se reconstruye por edición vial. La carga visual y la escritura son síncronas.

## Sprint 02A · 21 de diciembre de 2026

Sesión gráfica en Windows 11, compilación 26300, Ryzen 5 7535HS y NVIDIA RTX 3050 Laptop, controlador 32.0.16.1091. Godot 4.8, Forward+ Vulkan, VSync desactivada, salida 1920 × 1080, mundo 960 × 540 medio, semilla 37127, mediodía y 56 vehículos. Cada caso descarta 120 cuadros y mide 600 con reloj lógico a 60 Hz. Una pasada por versión, sin grabación durante las medidas. Medias sobre el tiempo total. El 1 % bajo usa la inversa de la duración media de los seis cuadros más lentos. P95 y P99 en ms, rango más próximo. RAM estática del motor y memoria gráfica indicada por Godot, en MiB. Los contadores de escena son del último cuadro.

|Caso|FPS|Mín.|1 % bajo|ms|P95|P99|Llamadas|Objetos|Nodos|RAM|Vídeo|Instancias vegetales|
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
|A · Rural 02A|184,64|109,31|117,15|5,42|8,37|8,39|534|536|5050|207,36|100,04|113815|
|B · Editor abierto|119,94|110,60|115,41|8,34|8,39|8,49|569|783|5052|209,71|104,31|113815|
|C · Barrio|117,28|87,21|97,72|8,53|9,79|9,98|1016|1022|5149|223,64|111,35|108939|
|D · 50 edificios|119,15|33,59|70,28|8,39|8,40|8,67|1016|1022|5304|234,98|111,66|102581|
|E · 100 edificios|119,25|28,48|74,58|8,39|8,44|8,72|1016|1022|5554|251,12|112,33|93534|
|F · Obra y retirada|117,47|66,36|68,54|8,51|9,91|13,86|569|783|5052|214,32|109,32|113815|
|G · Cámara móvil|119,85|101,28|112,13|8,34|8,41|8,55|1333|1342|5149|224,10|111,35|108939|
|H · Previsualizar curva|117,62|95,36|99,38|8,50|9,36|9,70|578|794|5056|213,52|109,34|113815|

La referencia nueva de 01 se midió sobre c7d582d antes de cambiar de rama. Dio 168,81 FPS de media, 58,15 de mínimo, 93,49 en 1 % bajo, 5,92 ms de media, 7,12 ms de P95 y 7,31 de P99. La frecuencia varió entre pasadas. No se puede atribuir la diferencia a un cambio aislado. El caso A usa el código 02A sin ediciones. Los casos C, D y E mantienen la cámara sobre el mismo núcleo para separar el coste de ampliar la ciudad del número de fachadas visibles. Los edificios extra se generan en calles periféricas fuera de plano. El recuento total de 100 no significa que se dibujaran 100 a la vez. Los mínimos de D y E registran picos por encima de 16,67 ms.

En la primera pasada C registró 130,18 FPS y F sólo 88,93 FPS, P95 de 49,73 ms y P99 de 54,92 ms. La caché de superficies evitó recalcular ruido y estaciones de una región entera. F alterna 40 altas y retiradas cada 15 cuadros. El total de actualización de regiones pasó de 1.727,28 ms a 125,78 ms. En la segunda pasada la edición completa tardó 7,79 ms de media, entre 5,12 y 11,38 ms. La nivelación acumuló 174,91 ms. La caché elevó la memoria estática en el escenario A de 186,85 a 207,36 MiB.

En C, las vías acumularon 175,78 ms de actualización, los apoyos 167,37 ms y las regiones 57,75 ms durante el montaje. Ampliar el barrio hasta 50 y 100 edificios llevó respectivamente 0,79 y 1,71 s, fuera del muestreo. La generación masiva es síncrona. La retícula opcional se incorporó después de este perfil.

Reproducir con `.\tools\Urbano.ps1 Perfil`. El informe sin resumir se genera en `.local/sprint_02a/benchmarks/urbano.json`. La resistencia de diez minutos se midió aparte a 60 FPS limitados y antes del último pase de optimización. Sus contadores no son un benchmark de capacidad máxima.

## Sprint 01 · entorno rural

La [matriz y metodología](benchmarks/sprint_01/README.md) documenta tres pasadas de seis casos. Calidad media, 960 × 540 internos, salida 1920 × 1080 sin VSync y Forward+ alcanzaron 389,13 FPS medios, 263,34 en el 1 % bajo y 3,05 ms de p95 como medianas. A resolución interna nativa el p95 subió a 4,19 ms. Las mediciones incluyen tráfico y viento. El sondeo independiente Mobile produjo 437,60 FPS y p95 de 2,438 ms. Se conserva Forward+ a falta de comprobar paridad visual con las sombras y la oclusión de alta.

La generación es síncrona y queda fuera de los tiempos de cuadro. Los lotes de vegetación se descartan por región, las mallas se comparten y las transformaciones lógicas permanecen activas. Antes de ampliar el área, medir carga a frío, giro y desplazamiento bajo el mismo perfil eléctrico. Revisar también la necesidad de niveles de detalle o carga incremental.

## Equipo y objetivo

ASUS TUF Gaming A15 FA506NC, Ryzen 5 7535HS, 16 GB nominales (15,32 GiB visibles), RTX 3050 Laptop de 4 GB y Radeon integrada. El monitor conectado a la integrada informó 144 Hz. Los tres procesos de prueba eligieron la NVIDIA. Unidad C de unos 480 GB con 122 GB libres al inspeccionar. No se midieron consumo eléctrico, temperatura ni velocidad del SSD.

Objetivo futuro en calidad media a 1920×1080, 60 FPS sostenidos con presupuesto de 16,67 ms. Como criterio de investigación registrar p95, p99 y frecuencia de excesos además de la media. Separar CPU, GPU, memoria y tiempos de carga. Mantener margen en 4 GB para el escritorio, el editor y otros procesos.

## Línea base real · 19-12-2026

Godot 4.8 estable independiente, compilación de desarrollo del motor, sin editor embebido. Escena de diagnóstico con interfaz, sombras, retícula y esfera animada. Ventana de cliente exacta de 1920×1080, VSync 0. Una pasada por modo con 120 fotogramas previos y 600 intervalos entre frame_post_draw medidos con Time.get_ticks_usec. Los FPS expresan ritmo de producción de cuadros. La pantalla no presenta más imágenes que su refresco.

|Modo y API|FPS medios|FPS mínimo instantáneo|Media ms|p50|p95|p99|Máx. ms|Cuadros >16,67 ms|
|---|---:|---:|---:|---:|---:|---:|---:|---:|
|Forward+ Vulkan|469,31|335,35|2,131|2,573|2,703|2,763|2,982|0|
|Mobile Vulkan|1124,46|481,93|0,889|0,871|1,080|1,478|2,075|0|
|Compatibility OpenGL 3|1066,99|37,42|0,937|0,753|1,322|1,690|26,722|2|

|Modo|Nodos|Objetos dibujados|Draw calls|Memoria estática MiB|Vídeo informado MiB|
|---|---:|---:|---:|---:|---:|
|Forward+|27|236|36|74,94|126,63|
|Mobile|27|216|21|63,84|85,22|
|Compatibility|27|240|36|57,54|27,75|

FPS medios = 1000 dividido por media de ms. Mínimo = 1000 dividido por el mayor intervalo. Percentiles por rango superior. Se recalcularon media y p95 a partir de las series. Nodos y [monitores de Godot](https://docs.godotengine.org/en/stable/classes/class_performance.html) son una muestra al final. Objetos renderizados incluye trabajo de dibujo y pasadas, no equivale al número de entidades visibles únicas. Memoria estática del motor y vídeo reportado no representan RSS ni VRAM total del equipo. Las mediciones tampoco aíslan el tiempo de GPU.

Series locales excluidas de Git en `captures/benchmarks/` con sufijo .json

- 20261219_175928_704_diagnostico_forward_plus
- 20261219_175932_910_diagnostico_mobile
- 20261219_175937_856_diagnostico_gl_compatibility

Los primeros intentos con instancia sin montar y ventana de 1920×1055 se apartaron en .local. Las pruebas headless y de editor solo se usan para corrección funcional. El contador del HUD usa otra ventana de muestreo y las capturas no desactivan VSync.

## Interpretación

El coste base de Forward+ es mayor. Se conserva inicialmente por iluminación y margen para VFX. Mobile es el primer candidato de ahorro. Compatibility presentó dos intervalos largos de causa sin determinar. Repetir en orden alternado, con tiempos más largos, perfil eléctrico conocido, sin procesos de carga y con perfilador antes de atribuirlos a GPU, compilación o sistema. Las pasadas son cortas y la escena pequeña. Queda pendiente comprobar el objetivo con vegetación, tráfico, partículas y simulación.

El Sprint 01 añadió la matriz fija y una demostración en movimiento. Aún falta un perfil cronometrado de la cámara en desplazamiento y aislar el coste de cada shader.

## Medición de la interfaz

El perfil 02B.3 usa 60 cuadros de calentamiento y 150 medidos por escenario, con semilla 37127, 56 vehículos, 1920 × 1080 y mundo de 960 × 540. Registra tiempos entre fotogramas y tiempo de CPU del bloque de simulación. La prueba de vidrio recorre los tres niveles en Barrio. Para interpretar una comparación se debe contrastar primero el escenario sin interfaz. La primera apertura de la pausa incluye la preparación de recursos y se registra aparte en microsegundos.
