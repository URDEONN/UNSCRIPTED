# UNSCRIPTED · Sprint 02D integrado

## Revisión y arranque

La rama local es `integration/02d-general`. Windows denegó la creación en `Documents` y la escritura de referencias en el repositorio principal. El worktree se creó en `C:\Users\eduar\AppData\Local\Temp\UNSCRIPTED_02D_Integracion` con metadatos Git independientes y los tres historiales completos importados mediante bundles locales.

Desde cualquier carpeta en Windows PowerShell 5.1:

```powershell
& 'C:\Users\eduar\AppData\Local\Temp\UNSCRIPTED_02D_Integracion\tools\Probar-Integracion-02D.ps1'
```

El modo predeterminado abre `barrio-02c`. Los argumentos `Juego`, `Taller` y `Validar` abren el mundo normal, el taller de vehículos y la validación aislada respectivamente.

## Historial integrado

El ancestro común de las tres ramas es `deb06e2`, cierre del Sprint 02C.

| Fuente | Rama | Commits después de la base | Merge local |
| --- | --- | --- | --- |
| Devin | `feat/02d-arquitectura-residencial-v3` | `050c321`, `e4f7265`, `6d74985`, `1677979` | `42d1d8d` |
| Antigravity | `feat/02d-vehiculos-procedurales-v2` | `24a31f3`, `8284e92`, `c99f7eb` | `c9dcc42` |
| Codex | `feat/02d-ambiente-conduccion` | `2ce502d`, `36e98f1`, `c7326d6`, `8077789`, `3357b39`, `18c78bf` | `c37e767` |

Los merges no generaron conflictos textuales. Los cambios compartidos estaban en `DECISIONS.md`, `PROGRESS.md`, `TESTING.md` y `SHADER_LIBRARY.md`. Se revisó que la fusión automática conservara los registros de cada fuente. Los worktrees originales no tenían cambios versionados. La vivienda tenía 25 UID generados y los vehículos una galería HTML sin versionar. La galería es una salida de inspección y quedó en su carpeta original. Se conservó el UID del demo de cierres en la integración.

## Compatibilidad

- El ambiente aplica el mismo campo de nubes, cobertura y fase a chapa, cristales, arquitectura y mundo. El material de cristales participa directamente en la actualización ambiental.
- Los cercos frontales adquieren colisión al terminar la obra, en etapa 5. El mismo criterio gobierna conducción, colocación y cámara. El tendido los trata como obstáculos bajos y conserva el paso por encima. Los accesos laterales de garaje y los vanos peatonales conservan su propósito.
- La selección ponderada del tráfico automático toma modelos habilitados para tráfico y compatibles con la ruta. Los modelos de servicio siguen disponibles en el taller y se mantienen los modelos guardados en las partidas.
- Las ópticas de la Kombi ID 54 separan el intermitente de la carcasa del faro. Los demás modelos conservan sus anclajes.
- Se mantuvieron la entrada rural, el barrio, el taller, los controles y el diseño de la interfaz heredada. No hubo cambios de formato de partida.

## Capturas

Diez PNG de 1280 × 720 en `captures/integracion_02d/`. Se inspeccionaron visualmente el panorama rural, el barrio aéreo, la calle, los cercos, el tráfico, la cámara de persecución, las nubes, el atardecer, la noche y el cruce del barrio con tráfico y viviendas. `diagnostico_kombi_frontal.png` permite revisar las ópticas de cerca. El juego usa Vulkan Forward+ en estas capturas.

Las capturas se reproducen con `tests/capturar_integracion_02d.gd` y el argumento `capturas`. La galería residencial anterior conserva sus enlaces rotos. El editor manual de cercos queda pendiente.

## Rendimiento en el mundo completo

Base `deb06e2`, pasada 2. Integrada `06a9007`, pasada 2.

ASUS TUF Gaming A15 FA506NC, Ryzen 5 7535HS, RTX 3050 Laptop con 4 GiB de VRAM y 15,32 GiB de RAM reportados por Windows. Godot 4.8 estable, Vulkan Forward+ y semilla 37127.
Salida 1280 × 720 e interna 960 × 540, calidad media, sombras activas, VSync desactivado y FPS sin límite.
Escenas reales `rural.tscn` y `Barrio02B.tscn`, 120 fotogramas de calentamiento y 360 medidos por caso.

| Caso | FPS | 1 % bajo | ms media | Δ FPS | Draw calls | Primitivas | VRAM MiB | RAM estática MiB | Flota | Activos | En frustum | LOD 0/1/2 integrado |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| rural_dia_x1 | 95.1 → 79.5 | 80.7 → 67.8 | 10.52 → 12.57 | -16.3 % | 1225 → 1735 | 2383244 → 3150195 | 125.1 → 138.0 | 239.5 → 246.9 | 56 → 56 | 56 → 56 | 9 → 10 | 0/46/10 |
| conduccion_dia_x1 | 85.5 → 77.3 | 66.5 → 64.6 | 11.70 → 12.94 | -9.6 % | 1363 → 1435 | 2765604 → 2862785 | 129.3 → 151.8 | 240.1 → 247.5 | 56 → 56 | 56 → 56 | 7 → 1 | 2/13/41 |
| barrio_dia_x1 | 161.5 → 131.3 | 125.2 → 112.2 | 6.19 → 7.61 | -18.7 % | 595 → 870 | 671696 → 1071578 | 138.6 → 157.7 | 265.9 → 267.5 | 56 → 56 | 56 → 56 | 0 → 0 | 8/48/0 |
| barrio_noche_x1 | 119.9 → 124.9 | 101.5 → 83.9 | 8.34 → 8.00 | +4.2 % | 1290 → 959 | 1644623 → 1196245 | 138.6 → 157.7 | 266.8 → 268.4 | 56 → 56 | 56 → 56 | 1 → 1 | 8/48/0 |
| barrio_aerea_dia_x1 | 92.8 → 83.1 | 71.7 → 60.8 | 10.78 → 12.03 | -10.4 % | 1927 → 2534 | 2480170 → 3393560 | 138.6 → 157.7 | 267.0 → 268.6 | 56 → 56 | 56 → 56 | 11 → 8 | 0/44/12 |
| barrio_densidad_baja_x1 | 119.0 → 95.4 | 98.5 → 80.5 | 8.40 → 10.49 | -19.9 % | 1048 → 1528 | 1466202 → 2198961 | 138.8 → 159.0 | 266.5 → 268.0 | 24 → 24 | 24 → 24 | 2 → 4 | 0/24/0 |
| barrio_densidad_alta_x1 | 105.1 → 91.1 | 95.8 → 80.4 | 9.52 → 10.98 | -13.3 % | 1103 → 1602 | 1534469 → 2308264 | 145.6 → 185.4 | 267.7 → 272.0 | 160 → 160 | 160 → 160 | 20 → 20 | 0/152/8 |
| barrio_densidad_alta_x5 | 111.9 → 76.2 | 71.0 → 50.8 | 8.94 → 13.11 | -31.8 % | 1102 → 1602 | 1532458 → 2308985 | 145.6 → 185.4 | 267.8 → 272.2 | 160 → 160 | 160 → 160 | 19 → 20 | 0/152/8 |

Cada par se lee base → integrada. El 1 % bajo se calcula a partir de la media de los cuatro intervalos más lentos (1 % de 360, redondeado hacia arriba).
Cada intervalo va de un `frame_post_draw` al siguiente. Se mide el tiempo total, incluida la simulación real, sin aislar CPU y GPU.
El contador de primitivas incluye todas las pasadas de dibujo. Godot no ofrece aquí un contador de solo triángulos.
RAM y VRAM son cifras del motor tomadas al final. No hubo medición de memoria residente del proceso ni VRAM total del sistema.
Los vehículos en frustum se cuentan por el centro de su malla, sin comprobar oclusión.
El reparto LOD se toma al final y cubre toda la flota visible para el motor. La revisión base carece del contador LOD.
Se mantiene el mismo encuadre en cada pareja salvo durante conducción, donde ambas versiones recorren el mapa con su propia cámara y flota. La selección espacial del vehículo eligió el tipo 57 en la base y 20 en la integrada.
Estas cifras comparan el conjunto de cambios y no atribuyen diferencias a componentes individuales.

La media supera 60 FPS en los ocho escenarios. La densidad alta a ×5 cae a 50,8 FPS en el 1 % bajo. Es la mayor regresión, con −31,8 % en FPS medios. La vista aérea del barrio registra 60,8 FPS en el 1 % bajo. Las llamadas de dibujo y primitivas se midieron en todas las pasadas del mundo. Las capturas se tomaron con un preset visual superior. Los dos JSON con los datos originales están en `captures/integracion_02d/`.

## Validación ejecutada

| Comprobación | Resultado |
| --- | --- |
| Importación, revisión completa de scripts y validación del proyecto | `Importacion OK`, `SCRIPTS 217 FALLOS 0`, `VALIDACION_OK` |
| Viviendas V3, cierres en pendiente, esquinas, aberturas y recetas deterministas | `VIVIENDAS_02D_CHECK_FALLOS=0` y demo gráfica de cuatro PNG en `captures/cierres_02d/` |
| Catálogo V2, disponibilidad de mallas en LOD0/1/2 y perfiles viales | `DISTRIBUCION_PERFILES_59_OK`. Cinco semillas y 280 vehículos generados, ninguno con `trafico=false`. |
| Barrio, atmósfera y cambios de LOD | `INTEGRACION_02D_FALLOS=0`, 13 viviendas y 56 vehículos. Igualdad de uniformes de nubes en vidrio, chapa y viviendas. Cercos activos desde etapa 5. Selección de Kombi y cambio de LOD en el taller. |
| Conducción | `CONDUCCION_FALLOS 0`. Selección, cámara de persecución, órbita, tráfico simultáneo, frenado, viaje urbano y retorno al tráfico. |
| Red urbana e infraestructura | `RED_URBANA_OK` e integración D3 con 0 fallos. |
| Guardado, recarga y recuperación entre procesos | `MUNDO_OK escribir` y `MUNDO_OK leer`. La firma compara datos persistentes y vehículos base sin contar mallas y proyectores transitorios creados según el historial de la cámara. |
| Inicio gráfico de mundo normal, barrio y taller | Tres arranques confirmados en Vulkan Forward+ con RTX 3050 Laptop. |

Comprobación final de las fuentes: `1677979`, `c99f7eb` y `18c78bf` permanecen en sus worktrees con el mismo estado local. Los tres son ancestros de la rama integrada. No hubo push ni cambios en `main`.

## Límites de la validación

- `tests/catalogo_vehiculos.gd` pasa en 02C. En V2 las carrocerías cercanas superan sus techos históricos de LOD0 (4 404 triángulos máximos en civiles y 6 660 en pesados, frente a 2 800 y 4 800). Se conserva ese diagnóstico. La suite V2 verifica los 59 modelos en los tres LOD y el benchmark mide el coste del LOD dinámico en el mundo.
- `tests/urbano.gd` tiene dos fallos que también se reproducen en `deb06e2`, sobre el conteo del catálogo de la barra y la cota en una esquina.
- El sandbox de Windows carecía de acceso al almacén de certificados. Para los ensayos se configuró el paquete CA instalado con Git en el perfil aislado de Godot y en un `override.cfg` local, ignorado por Git. Los ensayos de guardado usan partidas sintéticas.
