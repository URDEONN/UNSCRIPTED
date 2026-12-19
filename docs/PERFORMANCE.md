# Rendimiento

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
