# UNSCRIPTED · Sprint 01 · Entorno rural e identidad visual

19 de diciembre de 2026 · Windows · Godot 4.8 estable

## Resumen ejecutivo y estado

La entrada del juego abre una comarca rural de 512 × 512 m con bosque, claro y una carretera de dos sentidos. Se puede explorar, seguir vehículos, pausar, cambiar la iluminación y guardar comparaciones. La semilla de presentación es **37127**. El diagnóstico técnico de Fase 0 sigue ejecutándose por separado.

El alcance de ingeniería de 01 está entregado en [sprint/01-rural-environment](https://github.com/URDEONN/UNSCRIPTED/tree/sprint/01-rural-environment). La [PR #1](https://github.com/URDEONN/UNSCRIPTED/pull/1) está en borrador contra master. Se conserva master en 4f56f85. Sin merge ni publicación del videojuego. La aprobación artística corresponde al usuario. Sprint 02 sigue sin iniciar.

Para la primera revisión, abrir **captures/sprint_01/video/UNSCRIPTED.mp4**, comparar con **captures/sprint_01/final/03_cuadrada.png** y recorrer la curva con Tab. Los archivos visuales son locales. La rama contiene los generadores, pruebas, metodología y resultados resumidos.

## Implementación

|Etapa|Resultado|
|---|---|
|01-A|Rama desde origin/master actualizado. Diagnóstico desacoplado y prueba MCP aislada con espera de arranque.|
|01-B|Análisis reproducible de la referencia privada sin audio. [Medidas y paleta](REFERENCE_ANALYSIS.md).|
|01-C|[Cámara ortográfica](CAMERA_SYSTEM.md), SubViewport, cinco resoluciones, composición nearest y HUD independiente.|
|01-D y E|[Generación](ENVIRONMENT_GENERATION.md) con FastNoiseLite, ArrayMesh y [una vía](ROAD_SYSTEM.md) de 1.062,254 m con cunetas, pintura y reparaciones.|
|01-F y G|[Vivero y vegetación](VEGETATION_SYSTEM.md) en MultiMesh de 32 m. Cuatro familias, arbustos y seis clases de detalle bajo.|
|01-H|Sol, ambiente, sombras y cuatro ajustes fijos. Oclusión ambiental en alta Forward+.|
|01-I y J|[Tráfico](TRAFFIC_SYSTEM.md) por pasos de 30 Hz. Seis carrocerías, luces, viento y estelas condicionales.|
|01-K y L|[EnvironmentLab](GRAPHICS_SETTINGS.md), siete vistas incluidas las guías, ajustes persistentes de comparación y revisión por capturas.|
|01-M y N|Pruebas, perfil de seis casos, demostraciones, documentación y PR en borrador.|

El juego utiliza GDScript y shaders de Godot. PowerShell 5.1 automatiza ejecución y pruebas. Python 3.11.9, NumPy, OpenCV e imageio-ffmpeg se usan solo en análisis y producción local. No se incorporaron clones, modelos de terceros ni fragmentos del video. No se usó Blender ni se gastaron créditos.

## Comparación artística

Se verificaron los 330 fotogramas del archivo local de 720 × 720, 30 fps y 11 s. La hoja de contacto incluye cada segundo y el último fotograma. La mediana temporal aísla el entorno. Las diferencias contra ella muestran tráfico en ambas direcciones, con segmentos móviles de 137–266 px/s. El ancho aparente de calzada cambia mucho con la dirección. El movimiento y la proyección impiden deducir una escala física única.

El encuadre propio deja un claro asimétrico al oeste de una curva que sale arriba a la derecha. El follaje ocupa los márgenes y parte del primer plano. Se eligieron 50° porque aún se leen troncos y laterales. A 45° el primer plano cubre más asfalto. A 65–70° se pierde volumen lateral. La vista de 960×540 interna mantiene ventanas y hojas legibles con escala 2× en 1080p. La tarde da sombras más largas y el nublado reduce la saturación. Se mantuvo el mediodía con el sol atenuado.

|Medida a 720²|Referencia, mediana sin tráfico|UNSCRIPTED, estado inicial|
|---|---:|---:|
|Luma media de 255|74,54|76,59|
|Desviación de luma|25,04|29,57|
|Saturación HSV|38,65 %|37,85 %|
|Zona bajo 55 de luma|21,13 %|24,79 %|
|Bordes Canny|19,79 %|21,49 %|

La toma del juego incluye vehículos y detalle de hojas que la mediana del video suaviza. Las cifras orientan el contraste. No miden parecido espacial. En la escena propia el claro es más ancho, los grupos vegetales se distinguen más entre sí, la luz de las copas es menos continua y la pintura de los vehículos se ve más limpia.

### Iteraciones y defectos corregidos

- En iterations/base.png el prado parecía difuso y las grietas cerraban círculos. Se discretizó el muestreo del suelo, se atenuó el asfalto y se cortaron las grietas por otra máscara.
- Las vistas vivero y copa mostraron follaje amarillo compacto y troncos planos. En vivero2 y ramas se abrieron huecos, se corrigió el sentido de las caras y se variaron el verde y la corteza.
- En bosque y panorama el pasto se ennegrecía y las hojas generaban puntos muy finos. En hojas y prado se inspeccionó la corrección de normales, el tamaño de las agrupaciones y las flores.
- En circulacion y trafico una copa ocultaba el compacto rojo. Se adelantó el compacto dentro del carril. Se revisaron las seis siluetas en comparisons/vehiculo_0.png a vehiculo_5.png. Persisten oclusiones naturales ocasionales.
- La primera prueba prolongada registró una detención temporal. Se aisló la entrada y se exigió avance durante toda la repetición. Los detalles están en el [informe de medición](benchmarks/sprint_01/README.md).

### Evaluación propia provisional

|Categoría|Puntos|Evidencia y reservas|
|---|---:|---|
|Dirección artística|25/30|01, 03, 17 y 25 muestran continuidad y escala, con buen contraste entre claro y bosque. El paso de píxel sigue cambiando durante zoom y giro.|
|Vegetación y riqueza|21/25|06–09 y vivero2 muestran estratos, flores en grupos y copas fragmentadas. Algunos arbustos repiten masas redondeadas y hay zonas de hierba rala.|
|Iluminación y profundidad|13/15|10–14 diferencian sombras y calidez. Las sombras internas siguen dependiendo en parte de tonos precalculados.|
|Vehículos y carretera|12/15|04, 05, 24 y comparaciones de las seis variantes. Carrocerías diferenciadas y giros coherentes. El techo de los furgones y algunos paños de asfalto admiten más variación.|
|Rendimiento y estabilidad|14/15|18 mediciones y cinco minutos sin bloqueo. Falta cronometrar regeneración y giro continuo en el mismo perfil.|
|**Total**|**85/100**|Autoevaluación sujeta a la revisión del usuario.|

## Evidencias locales

Desde la raíz del proyecto, las carpetas de trabajo están bajo captures/sprint_01/. Las hojas **final.jpg** y **comparisons.jpg** resumen las tomas. Las imágenes de iteración se conservan en iterations/. La referencia y sus derivados permanecen exclusivamente bajo references/.

|Carpeta|Archivos y uso|
|---|---|
|final/|01_principal.png, 02_panorama.png, 03_cuadrada.png, 04_asfalto.png y 05_vehiculos.png|
|final/|06_bosque.png, 07_claro.png, 08_flores.png, 09_ramas.png y 10_sombras.png|
|final/|11_manana.png, 12_mediodia.png, 13_tarde.png y 14_nublado.png|
|final/|15_480.png, 16_640.png, 17_960.png y 18_nativa.png. Se conserva la salida 1080p para comparar escalado.|
|final/|19_baja.png, 20_media.png, 21_alta.png, 22_rendimiento.png y 23_EnvironmentLab.png|
|final/|24_doble_sentido.png y 25_valle.png|
|comparisons/|Ángulos, luces, resoluciones, seis vehículos, secuencia corta, repetición y metricas.json|
|benchmarks/|matriz.txt, series JSON y continua.csv. resistencia.csv corresponde al intento descartado.|
|video/UNSCRIPTED.mp4|30 s, 900 cuadros, 1920×1080, 30 fps, H.264 sin audio. Vista fija, desplazamiento por el bosque, acercamiento, seguimiento y regreso.|
|video/comparacion.mp4|11 s, 330 cuadros, 720×720, 30 fps, H.264 sin audio, cámara fija. Solo escena propia.|

Se verificó cada cuadro decodificado. Se inspeccionaron las hojas temporales de ambos videos. La ampliación del principal usa nearest a partir del render real de 960×540. El video cuadrado se dibuja a 720².

## Pruebas y rendimiento

La [validación](TESTING.md) cubrió 49 scripts, importación, ventanas de juego y laboratorio, diagnóstico y F5 de ambos modos, generación, controles, circulación, semilla y ajustes guardados. Se comprobó la integración de godot-mcp 0.19.0 por stdio y en un editor aislado. La sesión de Codex detectó las herramientas. Roblox_Studio y patch permanecieron habilitados.

En la RTX 3050 Laptop con Forward+ Vulkan, calidad media y salida 1920×1080, la mediana de FPS medios fue 389,13. El 1 % bajo fue 263,34 FPS, la media 2,57 ms, p95 3,05 ms y p99 3,50 ms. La resolución nativa dio 246,51 FPS. La prueba de estrés con 112 vehículos dio 229,67 FPS. Todos son resultados de cámara fija sin VSync. [Tabla completa, dispersión, memoria y límites](benchmarks/sprint_01/README.md).

En 300,01 s con el límite de 60 FPS se mantuvieron 5.029 nodos. La memoria estática subió 36.228 bytes y la de vídeo informada quedó constante. El menor recorrido acumulado alcanzó 3.573,66 m y la distancia neta mínima fue 15,19 m. La repetición estática de 720² dio diferencia cero. El cambio de cuadros vecinos fue de 0,480–0,549 niveles BGR de media en la serie corta. La rotación y el zoom aún pueden producir centelleo en hojas finas.

## Controles y ejecución

|Control|Función|
|---|---|
|WASD, Mayús, botón central|Mover, acelerar, arrastrar|
|Rueda, Q/E, R|Cuatro zooms, rotar y restaurar|
|Espacio, Tab|Pausar o continuar, recorrer vehículos en seguimiento|
|F1, F2|Alternar diagnóstico y visibilidad de toda la interfaz|
|F3, F4|Generar siguiente semilla y cambiar entre pixel art y nativa|
|F5, F6|Capturar y cambiar luz|
|F7, F8, F9|Ver rutas, abrir o cerrar EnvironmentLab y activar vista cuadrada|
|Esc|Cerrar herramientas o abrir y cerrar menú básico|

Usar una ventana independiente para evitar atajos del editor. Ejecutar cada orden de inicio por separado. Para repetir videos y hojas instalar primero el entorno de [análisis](REFERENCE_ANALYSIS.md).

```powershell
Set-Location "$HOME\Documents\UNSCRIPTED"
.\tools\Iniciar-Unscripted.ps1
.\tools\Iniciar-Unscripted.ps1 -Escena scenes/laboratories/EnvironmentLab.tscn
.\tools\Iniciar-Unscripted.ps1 -Escena scenes/diagnostics/diagnostico.tscn
.\tools\Diagnostico.ps1 -ProbarMCP
.\tools\Validar-Proyecto.ps1
.\tools\Validar-Proyecto.ps1 -Grafica
.\tools\Benchmark.ps1 -Calidad 1 -Preset 2 -Cantidad 28 -Calentamiento 120 -Muestras 600
.\tools\Perfil-Rural.ps1 matriz -Repeticiones 3
python tools/reference_analysis/rendimiento.py
.\tools\Resistencia.ps1
.\tools\Galeria.ps1 comparisons
.\tools\Galeria.ps1 final
.\tools\Demostracion.ps1
```

## Criterios de aceptación

Cada estado se aplica a todos los criterios enumerados en su fila. La evaluación de una característica se distingue de la aprobación artística y de la garantía de ausencia de defectos a cualquier escala.

|Criterios|Estado|Evidencia|
|---|---|---|
|Rama de desarrollo, master conservada|Completado y verificado|Origen URDEONN/UNSCRIPTED, base 4f56f85|
|Pruebas Fase 0, MCP comprobado desde la sesión|Completado y verificado|Validación gráfica, conexión en copia y captura MCP|
|Video analizado, paleta documentada|Completado y verificado|330 imágenes, REFERENCE_ANALYSIS|
|Entorno 512×512, generación determinista|Completado y verificado|64 parcelas, repetición y cambio de semilla|
|Cámara ortográfica, pixel art configurable, estabilidad temporal evaluada|Completado y verificado|Seis ángulos, cinco resoluciones, secuencia y repetición|
|Carretera curva de doble sentido, asfalto detallado, marcas desgastadas, integración del terreno|Completado y verificado|Vistas 04 y 24, prueba de carriles|
|Bosque orgánico, cuatro familias, variaciones de follaje|Completado y verificado|Vivero y vistas 06, 09|
|Pastizales, flores, arbustos, rocas y microdetalles|Completado y verificado|Prado, 07 y 08, validación de transformaciones|
|Iluminación natural, sombras, cuatro configuraciones, viento|Completado y verificado|Vistas 10–14, reloj y video|
|Seis variantes vehiculares, tráfico bidireccional|Completado y verificado|Seis vistas individuales y recorrido de flota|
|Luces de frenado|Completado y verificado|Prueba A/B con el compacto tras frenar ante un líder detenido. Se iluminaron 512 píxeles de los pilotos. Inspección de iterations/freno_activo.png y freno_reposo.png.|
|Seguimiento vehicular, interfaz ocultable y EnvironmentLab|Completado y verificado|Tab, F2, F8, configuración guardada y recuperada|
|Vista cuadrada y tres niveles de calidad|Completado y verificado|03, 19–21 y F5 de 720²|
|Capturas reales y ambos videos|Completado y verificado|25 vistas y 1.230 cuadros decodificados|
|Evaluación visual, pruebas funcionales y benchmark|Completado y verificado|Comparaciones, validaciones y matriz|
|Documentación, commits y push de rama autorizada|Completado y verificado|Historial de la rama y guías del sprint|
|Pull Request en borrador|Completado y verificado|PR #1 a master|

## Historial y continuidad

La Fase 0 comprende 98d829d, 9613ab7, c3c9000, 7a1e102 y 4f56f85.

|Commit de 01|Hito|
|---|---|
|73ef359|Diagnóstico independiente, exclusiones y prueba MCP|
|9191c8d|Análisis privado de referencia|
|a0eb224|Cámara, terreno y circuito|
|f91eed5|Bosque, flores y viento|
|9a83c62|Flota, presentación y laboratorio|
|2a3cdca|Controles, pruebas funcionales y resistencia|
|b0b98d1|Galerías, videos y matriz de rendimiento|
|60428c1|Prueba visual aislada de pilotos y viento|

El historial completo, incluido el propio cierre de documentación, se obtiene con `git log --oneline --reverse master..sprint/01-rural-environment`.

Antes de plantear el Sprint 02, revisar el aspecto de vehículos y claros con el usuario, medir la carga inicial y el giro, y probar continuidad de la competencia vegetal en bordes de regiones. La regeneración es síncrona. Polvo y escape son condicionales. El polvo no aparece en la ruta asfaltada normal. No se han probado exportación, partidas persistentes ni redes de carreteras con intersecciones.
