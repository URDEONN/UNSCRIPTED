# UNSCRIPTED · Sprint 02E-A · Vialidad

Base y referencia remota verificadas en `948da87c5f7ba1b803e2e8f376acbb35a3435336`. Rama local `feat/02e-a-ingenieria-vial`. El worktree independiente está en `C:\Users\eduar\AppData\Local\Temp\UNSCRIPTED_02E_Vial`. Windows rechazó el worktree en Documents y en la alternativa de LocalAppData. El fetch directo falló por permisos en el principal y por red en el repositorio aislado. Se importó la referencia local mediante un bundle tras confirmar en GitHub que ambas puntas coincidían. Los otros worktrees conservaron sus estados. No hubo push ni merge.

## Juego y laboratorio

```powershell
& 'C:\Users\eduar\AppData\Local\Temp\UNSCRIPTED_02E_Vial\tools\Probar-02E-Vial.ps1'
```

El modo predeterminado abre `barrio-02c`. Los argumentos `Juego`, `Laboratorio` y `Validar` seleccionan el juego normal, las probetas viales o la suite. El laboratorio incluye siete botones de foco y alternancia día/noche. En el juego, **B** abre construcción. Vías permite escoger lados, ancho, material y franja verde. La inspección de una vía permite editar la vereda sin demoler.

## Causas y cambios

| Fase | Cambio | Archivos principales |
| --- | --- | --- |
| A1 `7dacc6e` | Calzada prediseñada y manual ya compartían el terreno. Veredas y cursor muestreaban por separado. El muestreo común incorpora curvatura, relieve y puntos de unión; la consulta devuelve bordes y cota. | `trazado.gd`, `ciudad.gd`, `veredas.gd` |
| A2 `e44da9a` | Solera elevada, losas con UV de recorrido, cuatro materiales y rebajes por estación y costado. La franja verde suma ancho como opción separada. | `veredas.gd`, `vereda.gdshader` |
| A3 `40126d3` | Los recortes radiales y la comprobación por muestra descartaban tramos completos. Ahora se calculan bocas por costado, juntas redondeadas y relleno de pavimento. Se actualizan las mallas afectadas y se comprueba el radio interior y el cruce de bordes. | `cruces.gd`, `trazado.gd`, `obras.gd`, `veredas.gd` |
| A4 `5ca31ba` | Miniaturas proceduralmente rasterizadas y transparentes. Las fichas reflejan la configuración vial y usan una caché de 32 texturas sin SubViewport. | `ui/02e_vial/miniaturas.gd`, `ficha.gd`, `urbanismo.gd` |
| A5 `c77a991` | La UI ya no fuerza franja verde al construir en ambos lados. La previsualización usa la malla de veredas y los mismos contactos de la red. La edición de acera es reversible y conserva el formato de partida. El radio se verifica con la derivada Bézier. | `urbanismo.gd`, `ciudad.gd`, `obras.gd`, `trazado.gd` |

## Validación

- Importación y `Validar-Proyecto.ps1` correctos. 225 scripts verificados, 0 fallos.
- 109 casos geométricos sin fallos. Incluyen arcos hasta 180°, circuito cerrado, S, pendientes, T, X y oblicuo, materiales, anchos, laterales, radios inviables y equivalencia de malla previa y final a cota fija. Conversión, prolongación, demolición y deshacer/rehacer probados.
- Red urbana, regresión de normales de vereda, conducción y escritura/lectura de partidas en procesos distintos pasaron.
- `urbano.gd` conserva los fallos históricos de catálogo y cota. El fallo de separación y avance de `seguridad_02b.gd` también se reprodujo en la base.
- Veinte PNG gráficos en `captures/02e_vial/antes` y `despues`. Se inspeccionaron uniones, curvas, contraste de losas, conducción y miniaturas. Se utilizó el barrio integrado como referencia visual disponible.

## Límites

La vista previa usa la cota actual antes de que las obras nivelen el terreno. El laboratorio cubre las curvas compuestas mediante Curve2D; el puntero conserva el flujo existente de un control por tramo. Para partidas antiguas con un ancho incompatible se limita la banda interior y el inspector avisa del ajuste. El motor publica primitivas de todas las pasadas y memoria asignada, que no equivalen a triángulos exclusivos ni al uso total de RAM del equipo.

## Rendimiento

ASUS TUF A15, Ryzen 5 7535HS, RTX 3050 Laptop 4 GiB. Godot 4.8, Vulkan Forward+, 1920 × 1080 internos y de salida, calidad alta, VSync y límite de FPS desactivados. Una pasada por revisión, con 120 cuadros de calentamiento y 360 medidos por caso en el mundo completo. Cada par se lee 02D → 02E.

| Caso | FPS medios | 1 % bajo | ms medios | Draw calls | Primitivas | VRAM MiB | RAM del motor MiB |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Barrio aéreo | 115,2 → 112,4 | 73,3 → 74,1 | 8,68 → 8,89 | 3.253 → 3.261 | 4.207.689 → 4.207.153 | 219,4 → 219,5 | 260,5 → 261,3 |
| Cruce | 195,2 → 197,5 | 136,6 → 137,8 | 5,12 → 5,06 | 629 → 630 | 768.663 → 770.130 | 233,3 → 233,4 | 261,4 → 262,2 |
| Noche | 174,8 → 177,1 | 125,8 → 117,4 | 5,72 → 5,65 | 758 → 758 | 970.394 → 970.419 | 233,3 → 233,4 | 262,1 → 263,1 |
| Conducción | 118,4 → 113,1 | 77,0 → 69,8 | 8,45 → 8,84 | 2.382 → 2.452 | 4.206.893 → 4.339.390 | 240,8 → 241,3 | 262,9 → 263,9 |

El 1 % bajo integrado superó 60 FPS en los cuatro escenarios medidos. La conducción pasó de 118,4 a 113,1 FPS medios (−4,5 %) y recorrió más tiempo simulado en la muestra integrada. Una pasada por revisión limita la atribución de la diferencia.

La galería autónoma está en `captures/02e_vial/galeria.html`, con 20 JPEG incrustados y la comparativa. Se validaron imágenes, anclas y JavaScript. Chromium quedó bloqueado por el sandbox, así que la ampliación interactiva quedó sin comprobar en navegador. Los datos crudos están en los dos JSON de benchmark de la misma carpeta.
