# Sprint 02A · Construcción urbana

Entrega funcional para revisión del 21 de diciembre de 2026. [PR #2 en borrador](https://github.com/URDEONN/UNSCRIPTED/pull/2) desde [sprint/02a-urban-foundations](https://github.com/URDEONN/UNSCRIPTED/tree/sprint/02a-urban-foundations) hacia sprint/01-rural-environment. Se verificó la base rural c7d582de410badbfbdb7ebf18b8c8fc5cbd1d039 y se continuó el avance remoto existente 3866f6700236873f7f64e9dab6842c5ddb0d3ed5. Master permanece en 4f56f85. El PR #1 sigue independiente.

## Qué se entrega

La entrada rural conserva la carretera, 56 vehículos y el bosque. B abre construcción. Barrio emplea la misma API de propuestas, validación y confirmación para crear cuatro vías, 21 solares, 16 viviendas, almacén, municipalidad y comisaría. Hay dos viviendas a medio construir y dos solares libres. No hay habitantes. UrbanLab añade calibración y una capa de red y huellas.

La [guía de urbanismo](URBANISMO.md) explica Ciudad, Obras, Desvío, el editor, acceso, etapas, historial, mallas, integración y extensión del catálogo. La [guía de controles](../README.md) detalla las teclas. Las decisiones de ambos formularios están en [diseño](GAME_DESIGN.md). Se usaron GDScript tipado, Curve2D, ArrayMesh, MultiMesh, SubViewport y shaders propios. Las recetas, ventanas, cubiertas, jardines, cierres, rótulos e iconos se generan localmente.

Las [consultas técnicas](DEPENDENCIES.md) abarcaron Godot Road Generator, Building Generator, CityCrafter3D, Terrain3D, Material Maker, godot-3d-pixel-art, FastNoise2, meshoptimizer, ejemplos de Godot y Sky3D. Sin dependencias nuevas de juego ni contenido de terceros. Patch no pudo validar el certificado. Se usó la CLI de Godot al estar desconectado el puente MCP. El entorno real ofreció Windows 11, PowerShell 5.1 y Godot 4.8 oficial, con Vulkan en una RTX 3050 Laptop.

## Pruebas y rendimiento

|Prueba|Resultado|
|---|---|
|Importación, análisis y regresión|Ejecutada correctamente. 63 scripts, diagnóstico, controles, cámara, capturas, EnvironmentLab, viento, freno y circulación rural.|
|Editor|Ejecutada correctamente con gráficos y también sin ventana durante el desarrollo. Transformaciones de ventana, bandas de F9, cámara girada a 12 y 94 m, tres resoluciones, selección, pausa, cancelación, rotación y bloqueo de semilla.|
|Datos y geometría|Ejecutada correctamente. Determinismo, siete modelos, dos solares, accesos, cruces, restitución de alturas y recuentos, verificación de vértices, 30 operaciones en ambos sentidos.|
|Resistencia|Corregida y repetida. Un coche se detenía dentro del área de reserva. Se permitió salir a quienes ya no podían frenar. La segunda sesión gráfica de 600 s completó siete regresos y 2.463,3 m urbanos. Entre los segundos 30 y 600 se mantuvieron 5.144 nodos, 199,47 MiB estáticos y 56 coches. Fue anterior a P02 y a la caché de terreno. La regresión de 600 s simulados volvió a pasar en la revisión final.|
|Galería y vídeos|Ejecutadas correctamente. Se revisaron fotogramas y se validaron 47 PNG y 3.990 cuadros de vídeo.|
|Windows adicional|Pendientes pantalla completa exclusiva, escalado DPI distinto, remapeo de teclas del editor y otra sesión prolongada con la última caché. Se probó ventana sin bordes.|
|Linux|Sin nueva ejecución en esta sesión. Se documentan comandos de reproducción.|

[Resultados A–H y metodología](PERFORMANCE.md). Referencia intacta de 01, 168,81 FPS. Barrio con 19 edificios, 117,28 FPS medios, 97,72 FPS en el 1 % bajo y 9,79 ms de P95. La caché redujo el P95 al construir y demoler de 49,73 a 9,91 ms a cambio de 20,5 MiB adicionales. Los mínimos con 50 y 100 edificios bajaron de 60 FPS. La cámara mira el mismo núcleo central y los edificios extra quedan en la periferia.

## Revisión artística provisional

Se observaron las fotografías A1, A3, B1, B3 y C2, el vídeo local de referencia, ambas grabaciones rurales y una captura nueva de 01. D2 devolvió HTTP 403. Su influencia quedó limitada a la descripción. No se redistribuyen imágenes de referencia.

1. Escala y geometría. El primer encuadre tapaba el patrón humano con follaje. Se ajustaron la posición de calibración y el ángulo. Las tomas 30 muestran el patrón de 1,75 m junto al chalet y dos vehículos.
2. Materiales. Se corrigieron las cubiertas lisas, los equipos de azotea sin detalle, los rótulos invertidos y las miniaturas oscuras. Se añadieron lucernarios, chapa, variedad de pintura, hiladas y vegetación doméstica.
3. Composición. Se revisaron intersecciones, vistas oblicuas, traseras y movimiento. Se giró la cámara inicial del barrio y se conservaron tomas con oclusión de la fachada. El trazado central es más regular que los barrios de referencia.

|Categoría|Puntos|Evidencia y reservas|
|---|---:|---|
|Dirección artística|17/20|Paleta rural, iluminación y pixelado coherentes. Los jardines pueden variar más.|
|Arquitectura|16/20|Siete siluetas funcionales y porches legibles. Persisten vanos repetitivos y encuentros simples de faldones.|
|Carreteras y urbanismo|11/15|T, cruce, curvas y retorno verificados. Tránsito urbano limitado y bordes angulosos en algunas uniones.|
|Terreno y vegetación|12/15|El bosque sigue dominando. Las bases se apoyan sobre terreno regularizado. Algunas copas ocultan el acceso.|
|Interfaz|8/10|Barra, catálogo, ajuste e inspector. Ayuda contextual limitada para nuevos usuarios.|
|Funcionamiento|9/10|Pruebas de reversión y resistencia. Quedan casos extremos de geometría.|
|Rendimiento|8/10|Buen P95, con picos puntuales de estrés y generación de barrios síncrona.|
|Total|81/100|Por debajo del objetivo orientativo de 85. La aprobación definitiva corresponde al propietario.|

## Material local y ejecución

La carpeta excluida `.local/sprint_02a/` contiene baseline/rural.png, captures/27_barrio.png, captures/33_urbanlab.png, comparisons/galeria.jpg, benchmarks/urbano.json y diagnostics/resistencia_600.csv. Las grabaciones en videos son general.mp4 (45 s), arquitectura.mp4 (32 s), obra.mp4 (32 s) y movimiento.mp4 (24 s), todas 1920 × 1080 a 30 FPS sin audio. Se grabaron antes de la retícula y del segundo solar libre. Las capturas finales incluyen estos cambios. Las evidencias se regeneran con [las herramientas del repositorio](TESTING.md).

```powershell
.\tools\Iniciar-Unscripted.ps1
.\tools\Urbano.ps1 Editor
.\tools\Urbano.ps1 Barrio
.\tools\Urbano.ps1 Laboratorio
.\tools\Urbano.ps1 Escala
.\tools\Urbano.ps1 Validar
.\tools\Urbano.ps1 Pruebas
.\tools\Urbano.ps1 Perfil
.\tools\Urbano.ps1 Galeria
.\tools\Urbano.ps1 Videos
.\tools\Urbano.ps1 Resistencia -Segundos 600
```

## Límites y continuidad

La circulación urbana reserva una excursión simultánea para un coche ligero. Al eliminar una ruta ocupada puede producirse una recolocación visible. La demolición retira el trazado confirmado completo. La vía rural original se puede seleccionar y conectar, pero permanece protegida. La topología redondea los cruces al metro. Los ángulos extremos y tramos muy próximos merecen más pruebas. Los accesos y jardines tienen geometría simplificada. La nivelación local y el zócalo resuelven pendientes moderadas. Quedan pendientes muros de contención adaptativos en terreno más abrupto. Se rechazan emplazamientos incompatibles. No hay guardado de partidas.

Antes de iniciar 02B se recomienda revisar el barrio en pantalla, probar demolición durante el desvío y repetir resistencia en la compilación destinada a jugar. Los datos de capacidad, acceso e identidad quedan preparados para definir ocupación futura. No se implementaron ciudadanos, conducción directa ni respuesta policial.

## Criterios de aceptación

|N.º|Criterio|Estado|Evidencia|
|---:|---|---|---|
|1|Base con Sprint 01|COMPLETADO Y VERIFICADO|Ascendencia c7d582d → 3866f67 y fetch|
|2|Escenas anteriores|COMPLETADO Y VERIFICADO|Diagnóstico, rural y EnvironmentLab en la regresión|
|3|Compatibilidad Godot 4.8|COMPLETADO Y VERIFICADO|4.8.stable.official.6b1d9928d|
|4|Bosque conservado|COMPLETADO Y VERIFICADO|113.815 instancias sin urbanizar y 108.939 en Barrio|
|5|Carretera rural|COMPLETADO Y VERIFICADO|Circuito original de 1.062,25 m y captura 12|
|6|Tráfico rural|COMPLETADO Y VERIFICADO|56 vehículos durante la prueba larga|
|7|Editor en partida|COMPLETADO Y VERIFICADO|Pruebas de entrada y vídeo de obra|
|8|Barra inferior|COMPLETADO Y VERIFICADO|Capturas 02–05 y prueba en tres tamaños|
|9|Catálogo|COMPLETADO Y VERIFICADO|Miniaturas de modelos reales|
|10|Carreteras rectas|COMPLETADO Y VERIFICADO|Alta y rechazo de superposición en RED_URBANA_OK|
|11|Carreteras curvas|COMPLETADO Y VERIFICADO|Bézier en captura 09 y prueba de longitud|
|12|Intersecciones|COMPLETADO Y VERIFICADO|T y cuatro brazos, capturas 10–12|
|13|Conectividad|COMPLETADO Y VERIFICADO|Eliminación y restitución de intervalos|
|14|Uso de nuevas rutas por vehículos|PARCIAL|Siete retornos. Reserva para un único coche urbano a la vez|
|15|Parcelas|COMPLETADO Y VERIFICADO|Vínculo por ID y dos solares baldíos en Barrio|
|16|Ajuste opcional|COMPLETADO Y VERIFICADO|G y entrada por pantalla|
|17|Colocación libre|COMPLETADO Y VERIFICADO|Rotación arbitraria y acceso validado|
|18|Rotación|COMPLETADO Y VERIFICADO|R y verificación de contexto|
|19|Previsualización|COMPLETADO Y VERIFICADO|Capturas 06 y 07|
|20|Rechazo de ubicaciones inválidas|COMPLETADO Y VERIFICADO|Fuera de mapa, solapamiento, acceso invertido, pendiente|
|21|Escala arquitectónica|COMPLETADO Y VERIFICADO|Regla de 2 m, patrón de 1,75 m, puerta y vehículos|
|22|Cimentaciones adaptadas|PARCIAL|Prueba de esquinas y malla, terreno regularizado dentro de límites|
|23|Viviendas verticales|COMPLETADO Y VERIFICADO|Rotación sólo en Y y comprobación de vistas|
|24|Desniveles|COMPLETADO Y VERIFICADO|Conservación fuera del margen, toma 20|
|25|Vegetación localizada|COMPLETADO Y VERIFICADO|Conteos, raíces, regiones y restitución|
|26|Vivienda R01|COMPLETADO Y VERIFICADO|Captura 13 y vista trasera|
|27|Vivienda R02|COMPLETADO Y VERIFICADO|Captura 14 y calibración|
|28|Vivienda R03|COMPLETADO Y VERIFICADO|Captura 15 y porche 29|
|29|Vivienda R04|COMPLETADO Y VERIFICADO|Captura 16 y terraza|
|30|Comercio C01|COMPLETADO Y VERIFICADO|Captura 17, toldo y vitrinas|
|31|Municipalidad P01|COMPLETADO Y VERIFICADO|Captura 18 y estacionamiento|
|32|Construcción progresiva|COMPLETADO Y VERIFICADO|Cinco etapas reales, vídeo de obra|
|33|Demolición|COMPLETADO Y VERIFICADO|Edificio y vía, pruebas de restauración|
|34|Deshacer|COMPLETADO Y VERIFICADO|30 operaciones sucesivas|
|35|Rehacer|COMPLETADO Y VERIFICADO|30 operaciones y descarte tras editar|
|36|Inspector|COMPLETADO Y VERIFICADO|Selección por volumen y campos de obra, solar y vía|
|37|Estadísticas reales|COMPLETADO Y VERIFICADO|Capacidad de viviendas terminadas y población cero|
|38|Barrio de demostración|COMPLETADO Y VERIFICADO|19 edificios en ejecución, dos solares|
|39|UrbanLab|COMPLETADO Y VERIFICADO|Captura 33 y vista de escala|
|40|EnvironmentLab conservado|COMPLETADO Y VERIFICADO|Prueba de ajustes, guardado y carga|
|41|Interfaz ocultable|COMPLETADO Y VERIFICADO|F2 en las pruebas rural y urbana|
|42|Pruebas automáticas|COMPLETADO Y VERIFICADO|Controles, rural, red, editor y resistencia|
|43|Diagnóstico local|COMPLETADO Y VERIFICADO|Diagnostico.ps1 y validación central|
|44|Herramientas de rendimiento|COMPLETADO Y VERIFICADO|Ocho escenarios y salida JSON|
|45|Herramientas de captura|COMPLETADO Y VERIFICADO|46 PNG y hoja de contacto|
|46|Herramientas de vídeo|COMPLETADO Y VERIFICADO|Cuatro MP4 comprobados por decodificación|
|47|Validación visual disponible|COMPLETADO Y VERIFICADO|Tres revisiones y secuencias de cámara|
|48|Limitaciones documentadas|COMPLETADO Y VERIFICADO|Apartado de alcance de este informe|
|49|Dependencias revisadas|COMPLETADO Y VERIFICADO|Consulta dirigida de la biblioteca local|
|50|Exclusión de Kenney|COMPLETADO Y VERIFICADO|Geometría e iconos propios|
|51|Protección de referencias|COMPLETADO Y VERIFICADO|check-ignore y ls-files|
|52|Protección de master|COMPLETADO Y VERIFICADO|4f56f85 sin modificar|
|53|Preparación para revisión Git|COMPLETADO Y VERIFICADO|Commits en la rama 02A, diff revisado|
|54|Sprint 02B sin iniciar|COMPLETADO Y VERIFICADO|Sin habitantes, economía, policía ni control directo|

## Historial

3866f67 base urbana previa. ae0226f auditoría. bc7465b tramos y terreno. 875bfcd interfaz y galería. e3d3309 prioridad de cruce. 5ed96e5 arquitectura y equipamientos. 1a0c002 selección y accesos. d63dbc7 grabaciones. 93d8594 optimización y perfil. aa5f9c5 retícula y solares. eec372c guías. El cierre documental y su hash se consultan en el PR o con `git log --oneline c7d582d..HEAD`.
