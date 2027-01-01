# Verificación del Sprint 03F

## Escenarios P01–P30

«Parcial» significa que se verificó la parte indicada, con las condiciones de la columna Evidencia.

| Caso | Resultado | Evidencia y alcance |
| --- | --- | --- |
| P01 · Peatón detenido | Parcial | R03 y R07, corredores sintéticos con peatón o grupo inmóvil. |
| P02 · Dos grupos opuestos | Parcial | R05, 16 llegadas de 20 en el corredor sintético. |
| P03 · Pasillo estrecho | Parcial | R06, dos llegadas en 1,4 m de anchura con el evitador real. Falta una prueba de cesión y retroceso entre cuerpos en un interior de 03D. |
| P04 · Vehículo sobre vereda | Parcial | R08 y DESVIO_03F con huella vehicular estacionada. ESCENARIOS_03F comprueba el desvío y la separación en un sector sintético. |
| P05 · Vehículo ocupa cruce | Parcial | R26–R35 prueban detener, ceder, bloquear y despejar. Son pruebas de geometría y arbitraje con tráfico controlado. |
| P06 · Callejón con salida trasera | Parcial | DESVIO_03F encuentra salida con retroceso en un grafo y muros sintéticos. |
| P07 · Vivienda construida sobre ruta | Parcial | R13 añade una vivienda en el barrio. ESCENARIOS_03F inserta su huella sobre una ruta, en fixture geométrica. Falta observar ambas condiciones juntas en el barrio. |
| P08 · Calle nueva durante desplazamiento | Verificado en barrio | R11–R15 usan el barrio y las API de construcción y ruta. |
| P09 · Eliminación de calle usada | Parcial | R16–R18 comprueban revisión, undo/redo y descarte de solicitudes. Falta observar un ciudadano que ya camina por la calle eliminada. |
| P10 · Reja colocada frente al peatón | Parcial | Fixture con portón cerrado y pandereta, prueba del grafo y barrido. |
| P11 · Desvío en terreno abierto | Parcial | DESVIO_03F recorre ambos lados y retorna al destino en terreno sintético. |
| P12 · Terreno separado por pandereta | Parcial | DESVIO_03F comprueba ausencia de ruta al exceder la ventana transitable. |
| P13 · Destino inaccesible | Parcial | DESVIO_03F devuelve ausencia de ruta. Falta la campaña de objetivos y entradas en el barrio. |
| P14 · Reapertura de ruta | Parcial | DESVIO_03F verifica bloqueo, apertura y nuevo cierre sin sustituir el grafo. |
| P15 · Cruce con tráfico intenso | Parcial | R22 comprueba penetraciones a x5 con tráfico real y R26–R35 ejercitan arbitraje. Falta la campaña específica con tráfico intenso. |
| P16 · 50 ciudadanos intentando cruzar | Falló en barrio real | 50 rutas por el mismo paso, 26 peatones entraron y 18 lo completaron en 60 s simulados. Se registraron 2.414 muestras de solape peatonal y cero con vehículos. |
| P17 · 250 ciudadanos simultáneos | Verificado en Vulkan | Población efectiva de 250, resolución y cámara controladas. |
| P18 · x5 | Verificado en barrio y locomoción | R19–R22 y arnés anatómico. Las medidas de rendimiento x5 corresponden al snapshot e184829. |
| P19 · Zoom repetido | Verificado en Vulkan | 250 personas, 240 cuadros y cuatro ciclos 16–48–96–48. |
| P20 · Marcha en pendiente | Verificado en superficie uniforme | Cinco variantes, cuatro velocidades, pendientes longitudinales de ±23 %. Quedan desniveles y pendientes transversales. |
| P21 · Carrera y detención | Verificado en rig | Cinco variantes a x1, x2 y x5. |
| P22 · Giro de 180° | Verificado en rig | Límites angulares y continuidad de la pose a x1, x2 y x5. |
| P23 · Rodillas | Verificado en rig y Vulkan | Flexión anatómica en 60 combinaciones. Secuencias antes/después en seis ángulos. |
| P24 · Contacto de pies | Verificado en superficie uniforme | Métricas de altura y deriva de apoyo. El suelo irregular queda pendiente. |
| P25 · Persistencia | Verificado en barrio | Guardado, preparación y restauración con Mundo. Se comprobaron el ID, las necesidades y los recuerdos. |
| P26 · Tomar y devolver control | Verificado en copia de integración | Gestor y visual reales, guarda de cota y suite de 03D con CharacterBody3D, cámaras, selección y conducción en un checkout aislado. |
| P27 · Personalidades | Verificado en decisión | Dos perfiles reciben los mismos destinos y eligen distinto en la suite con LimboAI real y candidatos de prueba. |
| P28 · Cambio de objetivo por bloqueo | Parcial | Inteligencia y grafo descartan o penalizan destinos/segmentos recordados. Falta campaña gráfica de bloqueo prolongado. |
| P29 · Conocimiento individual | Verificado para memoria | La memoria local de un ciudadano no se copia a otro, comprobado también con el gestor real. |
| P30 · Estabilidad prolongada | Verificado en barrio headless | 184 s simulados, 50 ciudadanos a x1/x2/x5, 513 llegadas, cero registros inválidos y cero solapes muestreados. Falta una sesión gráfica larga con edición durante el recorrido. |

## Rendimiento con cámara fija

Godot 4.8 estable, Forward+ Vulkan, RTX 3050 Laptop, Ryzen 5 7535HS. Ventana de 1280×720, viewport interno de 960×540, semilla 37127, 56 vehículos, VSync desactivado. Se midieron 120 cuadros por combinación, con un reloj fijo de 60 pasos por segundo para igualar el avance simulado y tiempo de pared para calcular FPS. `benchmark-comparativa.csv` contiene percentiles, consumo, rutas y métricas de congestión.

FPS promedio, base → snapshot de locomoción y navegación `e184829`.

| Población | x1 | x2 | x5 |
| ---: | ---: | ---: | ---: |
| 10 | 102,73 → 104,0 | 99,73 → 100,29 | 57,4 → 75,34 |
| 50 | 62,49 → 80,6 | 56,23 → 71,15 | 30,2 → 46,37 |
| 100 | 37,83 → 52,7 | 33,15 → 43,96 | 16,1 → 30,77 |
| 250 | 16,91 → 26,56 | 16,49 → 21,45 | 7,62 → 15,21 |
| 500 | 11,72 → 15,66 | 10,82 → 12,57 | 3,91 → 8,65 |
| 1000 | 9,15 | 7,36 | 4,90 |

La base limita la población a 500, por lo que las filas de 1000 son solo del candidato. En los últimos cinco segundos de la fila base x5 de 500 hubo una comprobación de parser concurrente. La comparación CSV marca ese solape. En x1 con 250, el 1% low pasó de 9,68 a 23,98 FPS y p99 de 98,75 a 41,58 ms. En x1 con 500, el 1% low pasó de 9,43 a 13,36 FPS y p99 de 105,86 a 72,65 ms.

Fase con IA activa e instrumentación de escritura de poses, a x1.

| Población | FPS | CPU de animación por cuadro | CPU de IA por cuadro |
| ---: | ---: | ---: | ---: |
| 10 | 105,71 | 0,158 ms | 0,011 ms |
| 100 | 43,03 | 1,591 ms | 0,152 ms |
| 250 | 25,31 | 4,560 ms | 0,410 ms |
| 500 | 14,53 | 9,546 ms | 1,136 ms |

Con 250 ciudadanos y ciclos de zoom se midieron 22,89 FPS promedio, 10,10 FPS 1% low, p95 de 53,71 ms y p99 de 91,69 ms. Las poses y la IA usaron 5,051 y 0,500 ms por cuadro, respectivamente. A 1000 ciudadanos x5, p99 fue 244,20 ms en el snapshot de navegación. El rendimiento de estrés permanece por debajo de una experiencia fluida.

## Integración de 03D y controles del proyecto

La auditoría creó una copia local separada con los archivos de integración de Antigravity en `40785ee` y el código de 03F. Con `--fixed-fps 60` se verificaron 34/34 casos físicos reales de 03D. C10 avanzó 1,96 m después de devolver el control e I17 descargó y restauró el interior. Con reloj libre, la última integración obtuvo 33/34. C10 avanzó 0,35 m en 90 cuadros y quedó cruzando. I17 pasó con la última revisión, tras fallar en el primer intento y en la referencia 03D sin delta fijo. Al subir una escalera real de 03D y devolver el control, el ciudadano conservó exactamente su cota en planta alta y esperó un enlace. Falta construir ese itinerario de salida autónomo. La conducción se probó al entrar y salir del coche. La protección del peatón autónomo contra un vehículo gobernado por el jugador sigue pendiente.

R24 registró un único pico de 34,37 ms durante una ejecución concurrente. La repetición aislada pasó con 19,45 ms y la suite quedó en 35/35.

El validador general del proyecto se detuvo en la importación al recibir el error del almacén de certificados. La comprobación directa de sus pasos posteriores registró 348 scripts sin errores, diagnóstico, arranque rural, laboratorio, controles y prueba rural. La validación de 03F conserva el error de certificados en cada registro. El equipo no tenía una plantilla de exportación Windows de Godot 4.8 con la que ejecutar una build exportada.

## Evidencias

- Capturas Vulkan de Godot, 80 PNG de velocidades y 240 fotogramas de marcha de base y 03F, más dos PNG de barrio e inspector.
- Secuencias offline en `.local/03f/galeria.html`. El reproductor compara las seis cámaras a 15 cuadros por segundo.
- Mediciones anatómicas headless separadas de FPS y observación gráfica.
- Los registros conservan el error ambiental del almacén de certificados de Windows. Las pruebas offline con resultado válido muestran explícitamente ese error. No se instalaron motores ni plantillas alternativas.
