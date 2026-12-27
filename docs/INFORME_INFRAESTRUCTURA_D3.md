# Informe Final — Sprint D3: Auditoría Visual, Reparación Geométrica y Refinamiento de Infraestructura Chilena

## 1. Rama y commits realizados

- **Directorio de trabajo:** `C:\Users\eduar\Documents\UNSCRIPTED_Devin_Infraestructura`
- **Base D2:** `feat/infraestructura-procedural-devin` (`576a0ef`)
- **Rama D3:** `fix/infraestructura-d3-antigravity` (sin merge ni push, conforme a la restricción D3)
- **Commits de Sprint D3:**
  1. `cc5d895` — `refactor(infra-d3): generador geometrico, materiales translucidos/agua y componentes base`
  2. `7d70298` — `fix(infra-d3): postes electricos, transformador elevado y equipos modulares`
  3. `109a8ff` — `fix(infra-d3): paraderos, semaforos UOCT y alumbrado publico conectados`
  4. `5192c6c` — `fix(infra-d3): mobiliario urbano, barreras New Jersey/W-beam y optimizacion LOD`
  5. `904644a` — `test(infra-d3): validacion geometrica estricta, conectividad y regresiones`
  6. `94b67f9` — `feat(infra-d3): escena independiente de demostracion urbana chilena`
  7. `c1daafb` — `feat(infra-d3): capturas 5 vistas, comparativas D2/D3 y galeria offline`
  8. Commit A8 (benchmark) — `perf(infra-d3): benchmark real sin VSync 50..2000 instancias en 960x540 y 1280x720`
  9. Commit A9 (documentación) — `docs(infra-d3): informe final, referencias verificadas y progreso D3`

## 2. Causa raíz de los errores geométricos encontrados en D2

La auditoría del código compartido y las 87 capturas D2 reveló **8 causas sistémicas**:

1. **Perfil X ignorado en `barreras_viales.gd`:** `barrera_hormigon_jerson_cl_01` y `separador_carril_cl_01` fijaban `z = ±0.15` / `±0.10` ignorando `a.x` / `b.x`, produciendo cajas huecas abiertas arriba; `defensa_metalica_cl_01` fijaba una lámina plana `z = 0.0..0.025`. Se resolvió con `extruir_perfil_x()` (tapas trianguladas vía `Geometry2D.triangulate_polygon`) y `extruir_tira_x()`.
2. **Orientación intercambiada X/Z de listones:** en `banca_urbana_cl_01`, `paradero_urbano_cl_01` y `paradero_bidireccional_cl_01`, los listones se distribuían a lo largo de X con `0.10 m` de ancho en vez de listones longitudinales en X escalonados en Z/Y.
3. **Eje de rotación incorrecto en `_caja_inclinada()`:** se rotaba `PI/2` alrededor de `Vector3.RIGHT` (eje X) para paneles laterales de vidrio en paraderos, tumbando el vidrio horizontalmente como trampolín.
4. **Normales invertidas y familias de `arquitectura.gdshader`:** `caja()` invertía normales en `-X`/`-Z`; los postes de madera no usaban `FAMILIA_MADERA` (`alpha=0.1`); el vidrio usaba `FAMILIA_VIDRIO` (`tipo==6`) que **emite ventanas amarillas de edificio de noche**. En D3 se añadieron `cara_orientada()`, `material_vidrio_translucido()` (sin emisión) y `material_agua()` (reutilizando `agua.gdshader`).
5. **Diagonales de cruceta hacia afuera y z-fighting en base de postes:** `cruceta()` proyectaba diagonales al aire y duplicaba caras invertidas; `fuste_poste()` superponía dos lofts en el zócalo.
6. **Piezas desconectadas / flotantes:** transformador de `poste_transformador_cl_01` en `y = 0`, brecha de 32 cm en `semaforo_vehicular_horizontal_cl_01`, 42 cm en `semaforo_carretel_cl_01`, 14 cm en `luminaria_peatonal_cl_01`, 4 globos flotantes en `luminaria_parque_cl_01`, corona flotante en `luminaria_columna_cl_01` y varillas sobrantes en `luminaria_doble_brazo_cl_01`.
7. **Cámara frontal invertida en `capturar_todos.gd`:** `yaw = 0°` fotografiaba la parte trasera (`+Z`) de los modelos orientados hacia `-Z`. En D3 `frente` usa `yaw = 180°`.
8. **LODs planos y triángulos degenerados en `lathe()`:** 25/40 modelos compartían LOD1=LOD2 y los polos `r = 0` de `lathe()` generaban triángulos de área cero. Ambos se corrigieron.

## 3. Archivos modificados y creados

- **Núcleo compartido:**
  - `world/infraestructura_procedural/utilidades/geometria_infraestructura.gd`
  - `world/infraestructura_procedural/utilidades/componentes_infraestructura.gd`
  - `world/infraestructura_procedural/materiales/materiales_infraestructura.gd`
  - `world/infraestructura_procedural/catalogo.gd`
- **Modelos (11 scripts, 40 IDs conservados):**
  - `poste_hormigon.gd`, `poste_transformador.gd`, `postes_adicionales.gd`, `infra_electrica.gd`
  - `paradero_urbano.gd`, `paraderos_adicionales.gd`, `semaforos.gd`
  - `luminaria_residencial.gd`, `alumbrado_adicional.gd`
  - `mobiliario_urbano.gd`, `barreras_viales.gd`
- **Laboratorio, demostración, pruebas y herramientas:**
  - `scenes/laboratories/infraestructura_lab.gd` (renderiza `vidrio` y `agua`)
  - `scenes/laboratories/DemoInfraestructuraD3.tscn` y `demo_infraestructura_d3.gd`
  - `tests/infraestructura_procedural/validar_modelos.gd`
  - `tests/infraestructura_procedural/capturar_d3.gd`
  - `tests/infraestructura_procedural/benchmark_d3.gd`
  - `tools/Componer-ComparativasD3.ps1` y `tools/galeria_infraestructura_d3.py`
- **Documentación:**
  - `docs/REFERENCIAS_INFRAESTRUCTURA_D3.md`
  - `docs/INFORME_INFRAESTRUCTURA_D3.md`
  - `docs/PROGRESO_INFRAESTRUCTURA_DEVIN.md`

## 4. Evaluación individual de los 40 modelos (D3)

Todos los **40 modelos** aprobaron validación geométrica estricta (`ISLAS = 1`, cero triángulos degenerados, cero normales inválidas) y revisión visual en Vulkan Forward+.

| Categoría | Modelos (IDs) | Estado D3 |
|---|---|---|
| Postes eléctricos (6) | `poste_hormigon_cl_01`, `poste_transformador_cl_01`, `poste_madera_cl_01`, `poste_hormigon_cruceta_cl_01`, `poste_madera_rural_cl_01`, `poste_hormigon_compacto_cl_01` | Aprobado D3 |
| Alumbrado público (6) | `luminaria_residencial_cl_01`, `luminaria_doble_brazo_cl_01`, `luminaria_peatonal_cl_01`, `luminaria_vial_alta_cl_01`, `luminaria_parque_cl_01`, `luminaria_columna_cl_01` | Aprobado D3 |
| Paraderos (4) | `paradero_urbano_cl_01`, `paradero_rural_cl_01`, `paradero_urbano_simple_cl_01`, `paradero_bidireccional_cl_01` | Aprobado D3 |
| Semáforos (5) | `semaforo_vehicular_vertical_cl_01`, `semaforo_vehicular_horizontal_cl_01`, `semaforo_peatonal_cl_01`, `semaforo_carretel_cl_01`, `semaforo_combinado_cl_01` | Aprobado D3 |
| Mobiliario urbano (8) | `banca_urbana_cl_01`, `basurero_urbano_cl_01`, `basurero_reciclaje_cl_01`, `bolardo_acero_cl_01`, `jardinera_urbana_cl_01`, `fuente_plaza_cl_01`, `totem_informativo_cl_01`, `escano_plazoleta_cl_01` | Aprobado D3 |
| Infraestructura eléctrica (5) | `gabinete_electrico_cl_01`, `transformador_caja_cl_01`, `fusible_cutout_cl_01`, `seccionador_cl_01`, `pararrayos_cl_01` | Aprobado D3 |
| Barreras y protección vial (6) | `defensa_metalica_cl_01`, `barrera_hormigon_jerson_cl_01`, `delineador_vial_cl_01`, `poste_guia_vial_cl_01`, `barrera_peatonal_cl_01`, `separador_carril_cl_01` | Aprobado D3 |

## 5. Correcciones destacadas por prioridad

- **P0 (7):**
  - `banca_urbana_cl_01`: reconstruida con costados de fierro fundido, apoyabrazos continuos, barra tirante inferior y 4+3 listones longitudinales en X (`FAMILIA_MADERA`).
  - `paradero_urbano_cl_01`: losa base con franja podotáctil amarilla, vidrio vertical translúcido (`vidrio`), banca longitudinal en X con 3 ménsulas, cubierta policarbonato con espesor y fascia roja/blanca RED, canaleta + bajada a losa y bandera lateral.
  - `paradero_bidireccional_cl_01`: refugio doble corredor de 4.20 × 2.20 m con 3 columnas centrales, vidrio vertical central, dos bancas espalda con espalda y cubierta simétrica.
  - `poste_transformador_cl_01`: transformador elevado a 7.85–8.81 m con 2 collares/ménsulas, cruceta con fusibles cut-out, *jumpers* en catenaria hacia bushings AT, ducto BT con medidor y retenida anclada a muerto de hormigón.
  - `semaforo_vehicular_horizontal_cl_01`: ménsula horizontal continua + 2 abrazaderas rígidas sin brecha + secuencia R-A-V (+X rojo, 0 amarillo, -X verde vistos desde -Z).
  - `semaforo_carretel_cl_01`: horquilla rígida en C + caja de motor inferior + tambor octogonal con `meta.carretel_pivote`.
  - `barrera_hormigon_jerson_cl_01`: perfil real New Jersey Tipo F MOP (3.0 × 0.81 m, base 0.61 m, corona 0.17 m) extruido con tapas cerradas, drenaje central y reflectantes.
- **P1 (14):** `luminaria_peatonal_cl_01` (cuello acampanado continuo al globo), `luminaria_parque_cl_01` (4 brazos en voluta soldados + 4+1 globos opalinos), `semaforo_vehicular_vertical_cl_01` (abrazaderas y placa contraste), `semaforo_combinado_cl_01` (peatonal a 90°), `semaforo_peatonal_cl_01` (pictogramas rojo/verde y botonera amarilla), `paradero_urbano_simple_cl_01` (fascia azul/roja), `poste_madera_rural_cl_01` y `poste_hormigon_compacto_cl_01` (retenidas ancladas, madera real, aisladores BT), `fuente_plaza_cl_01` (pila y taza huecas con `agua.gdshader`), `totem_informativo_cl_01` (gráfica procedural municipal con mapa y leyenda), `fusible_cutout_cl_01`, `seccionador_cl_01`, `pararrayos_cl_01` (módulos compactos con abrazadera L), `defensa_metalica_cl_01` (perfil W-beam real 310×84 mm + 3 postes C/H + bloques separadores).
- **P2 (19):** auditados y refinados (eliminación de varillas sobrantes en `luminaria_doble_brazo`, puntales unidos en `luminaria_columna`, zinc/madera reales en `paradero_rural`, cajón hueco con tierra en `jardinera_urbana`, perfil cerrado en `separador_carril`, LOD0/1/2 reales en toda la flota).

## 6. Comparativas visuales D2 vs D3

- Las capturas D2 permanecen intactas en `captures/infraestructura/d2/`.
- Las capturas D3 (5 vistas + LOD1 + LOD2 por modelo, 7 alineaciones por categoría, 40 comparativas lado a lado `comparativa_<id>.png`, 40 tiras `lod_<id>.png`, 2 hojas de contacto `contacto_d3_*.png` y 4 vistas día/noche de `DemoInfraestructuraD3.tscn`) están en `captures/infraestructura/d3/`.
- Se inspeccionaron visualmente mediante `read_file` las 4 tomas de la demo, las 7 hojas de categoría, las 2 hojas de contacto de los 40 modelos y las comparativas D2 vs D3 de los modelos P0/P1 clave.

## 7. Referencias consultadas

Ver detalle completo en `docs/REFERENCIAS_INFRAESTRUCTURA_D3.md` (CGE, Enel, DTPM/RED Movilidad, Subtrans, Ciudad Accesible, CONASET, UOCT, MTT, Providencia, Tecnovial/Budnik/MPH/Worldservice sobre Manual de Carreteras MOP, Open House Santiago y mobiliario municipal chileno).

## 8. Triángulos antes y después por LOD

| Catálogo | LOD0 | LOD1 | Reducción LOD1 | LOD2 | Reducción LOD2 |
|---|---:|---:|---:|---:|---:|
| **D2 (línea base)** | 26 300 | 23 952 | −8.9% | 21 282 | −19.1% |
| **D3 (final)** | **25 042** | **13 295** | **−46.9%** | **9 414** | **−62.4%** |

El desglose exacto de los 40 modelos se imprime en cada ejecución de `tests/infraestructura_procedural/validar_modelos.gd` y se almacena en `captures/infraestructura/d3/datos_modelos.json`.

## 9. Resultados reales de rendimiento (Vulkan Forward+, sin VSync)

Equipo: **NVIDIA GeForce RTX 3050 Laptop GPU** · Vulkan 1.4.341 · Godot `4.8.stable.official` · `WARMUP = 30`, `MUESTRAS = 100` frames medidos con `VSYNC_DISABLED` y `Engine.max_fps = 0`, mallas compartidas con `MultiMeshInstance3D` (LOD0).

| Escenario | FPS prom. | 1% low | Frame ms (prom.) | p95 ms | p99 ms | Draw calls | Triángulos | Mem. estática |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `960×540 · n=50 · día · sombras ON` | 264.8 | 213.9 | 3.78 | 4.51 | 4.67 | 109 | 76 692 | 102.0 MB |
| `960×540 · n=100 · día · sombras ON` | 257.5 | 205.6 | 3.88 | 4.69 | 4.86 | 128 | 175 996 | 102.0 MB |
| `960×540 · n=200 · día · sombras ON` | 256.7 | 211.8 | 3.90 | 4.67 | 4.72 | 143 | 360 460 | 102.1 MB |
| `960×540 · n=500 · día · sombras ON` | 181.8 | 149.6 | 5.50 | 6.53 | 6.68 | 195 | 1 374 992 | 102.2 MB |
| `960×540 · n=1000 · día · sombras ON` | 160.1 | 137.3 | 6.24 | 7.12 | 7.28 | 218 | 2 918 160 | 102.3 MB |
| `960×540 · n=2000 · día · sombras ON` | 117.3 | 104.4 | 8.53 | 9.54 | 9.57 | 223 | 5 956 910 | 102.6 MB |
| `1280×720 · n=50 · día · sombras ON` | 244.4 | 206.0 | 4.09 | 4.78 | 4.86 | 109 | 76 692 | 102.0 MB |
| `1280×720 · n=100 · día · sombras ON` | 244.0 | 204.8 | 4.10 | 4.82 | 4.88 | 128 | 175 996 | 102.1 MB |
| `1280×720 · n=200 · día · sombras ON` | 237.4 | 197.4 | 4.21 | 4.97 | 5.07 | 143 | 360 460 | 102.1 MB |
| `1280×720 · n=500 · día · sombras ON` | 173.7 | 139.8 | 5.76 | 6.96 | 7.15 | 195 | 1 374 992 | 102.2 MB |
| `1280×720 · n=1000 · día · sombras ON` | 157.8 | 134.7 | 6.34 | 7.36 | 7.42 | 218 | 2 918 160 | 102.3 MB |
| `1280×720 · n=2000 · día · sombras ON` | 118.8 | 100.6 | 8.42 | 9.88 | 9.94 | 223 | 5 956 910 | 102.6 MB |
| `1280×720 · n=500 · día · sombras OFF` | 243.9 | 200.2 | 4.10 | 4.93 | 4.99 | 59 | 318 594 | 102.2 MB |
| `1280×720 · n=500 · noche · 16 OmniLight3D` | 160.1 | 131.0 | 6.25 | 7.59 | 7.63 | 195 | 1 374 992 | 102.8 MB |

- **Coste de sombras direccionales (`n=500, 1280×720`):** `+1.66 ms` (`+40.5%` frame time), `+136` draw calls y `+1.06M` triángulos por pase de sombra.
- **Coste de iluminación nocturna (`n=500, 1280×720`, 16 OmniLight3D sin sombras):** `+0.49 ms` (`+8.5%` frame time).
- **Escalabilidad de memoria:** `102.0 MB` (`n=50`) → `102.6 MB` (`n=2000`), demostrando instanciado eficiente sin duplicación de mallas.

## 10. Resultados de las pruebas automáticas

- `tests/infraestructura_procedural/validar_modelos.gd` (headless): **`OK (0 fallos, 0 advertencias)`** — 40/40 modelos con `ISLAS = 1`, cero triángulos degenerados, cero normales no unitarias, determinismo verificado con semillas 1..4, contratos `meta` y regresiones P0/P1 aprobadas.
- `tools/Validar-Proyecto.ps1` y `tools/Diagnostico.ps1`: ejecutados antes del cierre documental (ver salida final de la sesión).

## 11. Ruta de la galería y del paquete ZIP

- **Galería HTML offline:** `C:\Users\eduar\Documents\UNSCRIPTED_Devin_Infraestructura\captures\infraestructura\d3\galeria.html`
- **Paquete ZIP:** `C:\Users\eduar\Documents\UNSCRIPTED_Devin_Infraestructura\UNSCRIPTED_Infraestructura_D3.zip` (incluye `captures/infraestructura/d3/`, `captures/infraestructura/d2/`, `docs/INFORME_INFRAESTRUCTURA_D3.md` y `docs/REFERENCIAS_INFRAESTRUCTURA_D3.md`).

## 12. Comandos PowerShell para abrir laboratorio y demostración

```powershell
# Laboratorio interactivo de los 40 modelos
Set-Location C:\Users\eduar\Documents\UNSCRIPTED_Devin_Infraestructura
. .\tools\Comun.ps1
& (Buscar-Godot) --path . scenes/laboratories/InfraestructuraLab.tscn

# Escena independiente de demostracion urbana chilena (dia/noche, orto 50°, libre)
& (Buscar-Godot) --path . scenes/laboratories/DemoInfraestructuraD3.tscn

# Abrir galeria HTML offline
Start-Process .\captures\infraestructura\d3\galeria.html
```

## 13. Problemas pendientes y limitaciones reales

- `semaforo_carretel_cl_01` expone `meta.carretel_pivote` para animación futura, pero su tambor permanece estático en D3.
- Las 40 piezas en el benchmark `n=500..2000` se midieron en **LOD0** (peor caso); con LOD1/LOD2 dinámicos por distancia en partida real, el coste triangular se reduce en 47%–62%.
- La integración dentro de `scenes/main/rural.tscn` se realiza en una **rama independiente nueva** (`feat/integracion-infraestructura-d3`), manteniendo intacta `fix/infraestructura-d3-antigravity`.
