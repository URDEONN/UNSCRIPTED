# UNSCRIPTED · Sprint 02E.1-A

La rama local `feat/02e-a-ingenieria-vial` continúa desde `e5767da` en `C:\Users\eduar\AppData\Local\Temp\UNSCRIPTED_02E_Vial`. La base común histórica `948da87c` sigue en el historial. El sprint usa Godot 4.8 y el ejecutable local para Windows. Patch se consultó para el flujo de juego y su biblioteca. La geometría y las miniaturas usan recursos procedurales del proyecto.

## Jugar y repetir las pruebas

Desde el worktree y con PowerShell 5.1.

```powershell
.\tools\Probar-02E-Vial.ps1 -Modo Juego
.\tools\Probar-02E-Vial.ps1 -Modo Barrio
.\tools\Probar-02E-Vial.ps1 -Modo Laboratorio
.\tools\Probar-02E-Vial.ps1 -Modo Validar -Grafica
.\tools\Probar-02E-Vial.ps1 -Modo Capturas
.\tools\Probar-02E-Vial.ps1 -Modo Interaccion -Grafica
.\tools\Probar-02E-Vial.ps1 -Modo Benchmark -Pasada 4 -PasoFijo
```

Pulsa **B** para abrir construcción, elige **Vías** y configura lado, ancho, material y franja verde. **Esc** cancela la operación actual. **Ctrl+Z** deshace y **Ctrl+Y** o **Ctrl+Mayús+Z** rehacen. En el laboratorio, **Cruces próximos** enfoca la reproducción y **Noche** alterna la iluminación. El lanzador aísla las preferencias y partidas en `.local/perfil-02e-vial`.

## Reproducción y causas

La probeta usa dos ejes curvos y dos rectos, uno diagonal, con cuatro contactos registrados y dos perfiles de Calle. Se montó en la comarca real y se reprodujeron invasiones de calzada, una isla triangular y marcas entre encuentros. Las imágenes de referencia se tomaron con `e5767da` y la misma semilla, ejes y cámaras. Las capturas de la prueba manual original no estaban adjuntas; la probeta reproduce los síntomas descritos.

- Las bocas de cada nodo se recortaban por separado, incluso cuando dos nodos compartían el mismo espacio. Sus esquinas emitían triángulos de vereda y asfalto sin comprobar corredores vecinos. En A1 el recorte consulta conjuntamente las bandas de circulación, reserva su superficie antes de las veredas y conserva las coordenadas UV y la altura al partir un triángulo. Los recintos estrechos se ocupan con asfalto cuando los ejes forman un ciclo pequeño y el perímetro está libre de parcelas.
- El error del muestreo anterior se calculaba en el punto medio. Una inflexión puede ocultarse allí. En A2 se comprueban los cuartos y el giro, se usa interpolación cúbica para los marcos y se construyen uniones con asas tangentes acotadas. Las prolongaciones compatibles alinean su asa con la vía previa y el guardado conserva el ajuste.
- El terreno interpolaba algunas marcas por vértice y la señalización de los cruces podía pintar una boca aunque compartiera la calzada con otra. En A3 los ejes y flechas de Calle se generan por estación. Los pasos y líneas se comprueban como bandas completas, y se excluyen las estaciones internas de los recintos. Las soleras conservan relieve y rebajes. La exclusión de vegetación usa el ancho efectivo de cada lado.
- La vista previa aplicaba las veredas del tramo candidato encima de las existentes. A4 compone la misma partición que la obra, sustituye temporalmente las superficies afectadas y consulta la cota proyectada con las aportaciones del terreno. Al mover el puntero se dibuja el contorno y, con 75 ms de estabilidad, se resuelve la malla local del encuentro. Las miniaturas conservan el tamaño y la caché de 32 texturas y representan el asfalto, las demarcaciones y el perfil seleccionado.
- La entrada original se repartía entre selección de vehículos, editor y cámara. A5 delega la entrada libre de GUI a un módulo activo. La proyección pasa al SubViewport y recorre las caras del terreno con la cámara activa. La barra original mantiene el historial existente mediante un adaptador. Los módulos externos se registran por contrato.

| Fase | Archivos principales |
| --- | --- |
| A1–A2 | `world/urbanismo/vial_02e/`, `world/urbanismo/veredas.gd`, `simulation/urbanismo/ciudad.gd`, `core/persistence/mundo.gd` |
| A3 | `world/urbanismo/demarcaciones.gd`, `world/urbanismo/obras.gd`, `world/urbanismo/veredas.gd` |
| A4 | `ui/02e_vial/miniaturas.gd`, `ui/urbanismo.gd`, `world/urbanismo/obras.gd` |
| A5 | `world/urbanismo/herramientas/`, `scenes/main/rural.gd`, `ui/herramientas.gd`, `ui/urbanismo.gd` |
| Entrega | `scenes/02e_vial/`, `tests/02e_vial/`, `tests/02e_herramientas/`, `tools/Probar-02E-Vial.ps1` |

[Contrato de integración](CONTRATO_HERRAMIENTAS_02E_1.md).

| Fase | Commits |
| --- | --- |
| A1 | `8c33856` |
| A2 | `671f235`, `6210b10` |
| A3 | `d521fd9`, `7571b78` |
| A4 | `9117dc8`, `5f3c2eb`, `b44bf3d` |
| A5 | `b258a74`, `3461d5f`, `6fd4d38` |

## Evidencia

Las comparativas se guardan localmente en `captures/02e_1_vial/antes` y `captures/02e_1_vial/despues`.

| Vista | Referencia 02E-A | 02E.1-A |
| --- | --- | --- |
| Cruces cercanos | [Antes](../captures/02e_1_vial/antes/01_cruces_cercanos.png) | [Después](../captures/02e_1_vial/despues/01_cruces_cercanos.png) |
| Encuentro oblicuo | [Antes](../captures/02e_1_vial/antes/02_encuentro_oblicuo.png) | [Después](../captures/02e_1_vial/despues/02_encuentro_oblicuo.png) |
| Barrio integrado | [Antes](../captures/02e_1_vial/antes/03_barrio.png) | [Después](../captures/02e_1_vial/despues/03_barrio.png) |
| Miniaturas | [Antes](../captures/02e_1_vial/antes/04_miniaturas.png) | [Después](../captures/02e_1_vial/despues/04_miniaturas.png) |

También se guardaron la [curva en la barra](../captures/02e_1_vial/despues/05_miniatura_curva.png), el [mundo normal](../captures/02e_1_vial/despues/06_mundo_normal.png), el [laboratorio](../captures/02e_1_vial/despues/07_laboratorio.png) y el [gestor en construcción](../captures/02e_1_vial/despues/gestor_construccion.png).

## Validación y rendimiento

- `Validar-Proyecto.ps1 -Grafica` pasó con 234 scripts y cero fallos. También pasaron 112 casos viales, las ocho vistas del laboratorio, la red urbana, las pruebas de miniaturas y el guardado y la carga en procesos distintos.
- La reproducción verificó 1.640 puntos de circulación sin invasión de pisos de vereda. La prueba de nivelación midió 145 puntos y una diferencia máxima de 0,00000012 m entre predicción y obra. Comprobó también el guardado de las asas de la prolongación.
- Pasaron 41 comprobaciones de interacción en la escena real y 43 con las dos capturas gráficas. La batería de conducción pasó con cero fallos. La compatibilidad 02D abrió el barrio con 13 viviendas y 56 vehículos. Cierres y arquitectura participaron como dobles de prueba.
- Los fallos de catálogo y cota de `urbano.gd` y el de separación y avance de `seguridad_02b.gd` ya figuraban en 02E-A. Se comprobó el hit de GUI de `urbano.gd` sobre un botón real y se repitieron sus pruebas de proyección.
- En seis propuestas consecutivas del barrio, la mediana de la vista previa aislada pasó de 576 ms a 30 ms. En el diagnóstico sintético de un cruce denso, el cálculo bajó de 1.013 ms a 294 ms. El contorno responde durante el movimiento y la malla exacta se recalcula al estabilizarse el cursor. El pico de cálculo en cruces densos sigue siendo perceptible.

### Vulkan Forward+ · 1920 × 1080

Ryzen 5 7535HS, RTX 3050 Laptop de 4 GiB, Godot 4.8, calidad alta, sombras activas, sin VSync ni límite. Se calentaron 120 cuadros y se midieron 360 por caso. La referencia actual se ejecutó desde una exportación local de `e5767da` y la entrega con el barrio integrado.

| Escenario | FPS históricos 02E-A | e5767da en esta sesión | 02E.1-A | 1 % bajo (base → entrega) |
| --- | ---: | ---: | ---: | ---: |
| Barrio aéreo | 112,4 | 63,8 | 64,1 | 45,7 → 40,9 |
| Cruce | 197,5 | 108,3 | 117,8 | 72,7 → 77,1 |
| Noche | 177,1 | 106,6 | 98,7 | 70,5 → 68,1 |
| Conducción | 113,1 | 71,4 | 54,1 | 46,3 → 42,0 |

La prueba histórica simula en tiempo real. En esta sesión la conducción de la base avanzó 5,03 s y la de la entrega 6,66 s durante los cuadros medidos. La variación de cámara y escena afecta el coste por cuadro. Se hizo una segunda comparación con paso fijo para igualar el recorrido.

[Referencia con tiempo real](../captures/02e_1_vial/antes/benchmark_e5767da_2.json) · [Entrega con tiempo real](../captures/02e_1_vial/despues/benchmark_despues_3.json).

### Misma simulación por cuadro

El modo `-PasoFijo` avanzó 1/60 s por cuadro y midió 6 s simulados por caso.

| Escenario | e5767da FPS | 02E.1-A FPS | 1 % bajo (base → entrega) |
| --- | ---: | ---: | ---: |
| Barrio aéreo | 123,4 | 120,1 | 81,4 → 76,0 |
| Cruce | 199,2 | 205,2 | 105,5 → 122,4 |
| Noche | 178,1 | 185,6 | 95,5 → 99,6 |
| Conducción | 132,8 | 132,4 | 74,3 → 75,9 |

La conducción usó el mismo vehículo y coincidieron las posiciones inicial y final de la medición.

[Referencia con paso fijo](../captures/02e_1_vial/antes/benchmark_e5767da_fijo_4.json) · [Entrega con paso fijo](../captures/02e_1_vial/despues/benchmark_despues_4.json).

## Límites

Las rutas y la continuidad transitable siguen usando la red original y el terreno como superficie física. El recorte se aplica a la vista de calzada, vereda, solera y marcas. La limpieza de recintos se limita a ciclos cortos de dos o tres lados. La comprobación de 1.640 puntos cubre la reproducción y no demuestra una cota global para cualquier red. Los módulos de cierres y arquitectura se verificaron mediante dobles de prueba. El sobre JSON del gestor está disponible para la futura integración; la partida conserva el guardado nativo de la ciudad.

La miniatura exagera levemente la cresta de la solera para que se distinga a escala de ficha. La adaptación del terreno se comprueba por altura en una vía en pendiente; la previsualización conserva sus normales de la geometría provisional. Las mediciones corresponden a escenas del juego en este equipo y no constituyen una garantía de FPS.

Para una futura exportación web jugable, Patch es el destino de publicación del proyecto.
