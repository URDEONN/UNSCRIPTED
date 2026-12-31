# UNSCRIPTED — Sprint 03A.2: Corrección Crítica de Multitudes, Tráfico, Rendimiento e Integración de Humanos V1.1 (Codex)

## 1. Bases e Integración

- **Repositorio:** `https://github.com/URDEONN/UNSCRIPTED.git`
- **Rama base 03A.1:** `feat/03a1-multitudes-barrio-real` (`d4c526e64ac49627b9dca2d08b004aef59f36ca4`)
- **Integración obligatoria Humanos V1.1 (Codex):** `feat/03b1-humanos-reconstruccion-visual` (`3951ced2ec4212b1d0c93a1b9336c61eba9355ef`, commit de fusión `db2dd5f`)
- **Rama de trabajo exclusiva:** `fix/03a2-multitudes-trafico-rendimiento`
- **Worktree independiente:** `C:\Users\eduar\Documents\UNSCRIPTED_03A2_Multitudes`
- **Entorno verificado:** Godot `4.8.stable.official.6b1d9928d`, Vulkan 1.4.341 Forward+, NVIDIA GeForce RTX 3050 Laptop GPU, Windows PowerShell 5.1.

### Integración de Humanos V1.1 de Codex (`3951ced`)
- Se priorizó la nueva anatomía, proporciones, mallas y perfiles de Codex en `rendering/humanos_v1/esqueleto_humano.gd` y `rendering/humanos_v1/malla_humano.gd` (LOD0 = 866 tris, LOD1 = 382 tris, LOD2 = 322 tris).
- Se conservó nuestra corrección funcional de orientación corporal en `rendering/humanos_v1/humano_v1.gd` (`_actualizar_orientacion`, 0/13 fallos en 8 direcciones, giros de 90°/180°, trayectorias circulares y padres rotados).
- La representación animada activa en el Barrio Real continúa siendo `res://rendering/humanos_v1/humano_v1.tscn` (no se sustituyó por los GLB estáticos de pose de reposo).

---

## 2. Diagnóstico y Resolución de Fallos Manuales (`F01–F10`)

| Código | Fallo observado | Causa raíz | Archivos afectados | Solución aplicada | Prueba | Resultado |
|---|---|---|---|---|---|---|
| **F01** | Peatones se acumulan en veredas y quedan bloqueados entre sí. | Falta de detector de progreso individual y prioridad de paso en encuentros opuestos densos. | `simulation/peatones/evitacion_local.gd`, `simulation/peatones/gestor_multitudes.gd` | Rejilla espacial O(n) con prioridad alternante por grupos en veredas estrechas + detector de progreso individual y recuperación escalonada (cambio lateral -> cesión -> ruta alternativa -> reevaluación, sin teletransporte). | `R03`, `R04`, `R05`, `R09` | **PASS** |
| **F02** | Peatones caminan como en una única línea sin rodearse naturalmente. | Navegación rígida al centro del segmento sin aprovechamiento lateral del corredor. | `simulation/peatones/evitacion_local.gd`, `simulation/peatones/gestor_multitudes.gd` | Locomoción sobre corredor con anchura útil + margen lateral configurable de terreno seguro (`permitir_terreno_lateral`), adelantamientos, preferencia consistente por la derecha y restricción estricta contra calzada/muros. | `R01`, `R02`, `R06`, `R08`, `R10` | **PASS** |
| **F03** | Congelaciones perceptibles al acercar o alejar la cámara (zoom). | Reproducción baseline RTX 3050: **6309.87 ms** en 1 cuadro con 50 humanos (y timeout >120 s con 100) porque `establecer_lod()` destruía y reconstruía `Skeleton3D` + mallas procedurales para toda la población en un solo cuadro. | `rendering/humanos_v1/constructor_humano.gd`, `rendering/humanos_v1/humano_v1.gd`, `simulation/peatones/gestor_multitudes.gd` | Caché compartida de mallas (`_cache_partes`, `_cache_lod2`), cambio de LOD sin reconstruir esqueletos (`actualizar_lod`), cola presupuestada de LOD (`PRESUPUESTO_LOD_MS = 1.5 ms`, máx. 6 cambios/cuadro, visibles primero, cancelación de obsoletos). | `R23`, `R24`, `R25`, `-Modo Benchmark` | **PASS** (peor cuadro zoom 50 hab: **6309.87 ms -> 54.26 ms**, 116x más rápido) |
| **F04** | La velocidad `x5` no afecta correctamente a los peatones. | `integrador_multitudes.gd` usaba `dt` sin multiplicar por `rural.reloj.factor` y `humano_v1.gd` animaba en tiempo real sin escala temporal. | `simulation/peatones/integrador_multitudes.gd`, `simulation/peatones/gestor_multitudes.gd`, `rendering/humanos_v1/humano_v1.gd` | Lectura autoritativa de `rural.reloj.factor` e `intervalo()`, subpasos estables `<= 1/30 s` para evitar túneles a `x5`, y `establecer_escala_tiempo()` en `HumanoV1`. | `R19`, `R20`, `R21`, `R22` | **PASS** (`ratio x5/x1 = 5.01x`, 0 penetraciones) |
| **F05** | Al construir calles nuevas los peatones llegan hasta los antiguos extremos. | Tres causas combinadas: (1) `grafo_peatonal.gd` no cosía extremos coincidentes (`dist == 0`) de veredas prolongadas ni huecos en uniones en T/cruces con `via 0`; (2) `cola_rutas.gd` no descartaba solicitudes de revisiones obsoletas; (3) `notificar_cambio_red()` no renovaba destinos autónomos hacia nodos nuevos. | `simulation/peatones/grafo_peatonal.gd`, `simulation/peatones/cola_rutas.gd`, `simulation/peatones/gestor_multitudes.gd` | Costura geométrica `_conectar_continuaciones_vereda()`, puentes/cruces seguros en intersecciones transversales (`via 0`), `invalidar_revision()` en `ColaRutas`, detección de `_puntos_nuevos` conservando destinos explícitos/viviendas legítimas. | `R11–R18` | **PASS** (peatón cruza antiguo extremo `z=118` y llega físicamente a `z=205.1 m`) |
| **F06** | Vehículos frenan demasiado cerca de pasos peatonales y quedan encima. | Cálculo de detención basado en centro del vehículo sin considerar línea de detención segura ni parachoques delantero. | `simulation/peatones/coordinador_cruces.gd`, `simulation/peatones/adaptador_trafico_peatonal.gd` | Geometría real OBB de vehículo + `MARGEN_LINEA_DETENCION_M = 2.6 m` antes del paso + Regla G contra congestión aguas abajo. | `R26`, `R29`, `R33` | **PASS** |
| **F07** | Peatones atraviesan vehículos que ocupan el paso de cebra. | Evaluación basada únicamente en distancia puntual al centro del vehículo sin barrera física sobre su huella real. | `simulation/peatones/coordinador_cruces.gd`, `simulation/peatones/gestor_multitudes.gd`, `simulation/peatones/evitacion_local.gd` | Comprobación OBB real (`punto_en_vehiculo`, `segmento_cruza_vehiculo`) tanto en decisión de cruce como en integración de movimiento y evitación local. | `R22`, `R28`, `R29` | **PASS** |
| **F08** | Peatones no rodean un vehículo detenido aunque haya espacio transitable. | Ausencia de evaluador de corredor de rodeo seguro alrededor de carrocerías inmóviles. | `simulation/peatones/coordinador_cruces.gd`, `simulation/peatones/gestor_multitudes.gd` | `evaluar_rodeo_vehiculo()` busca punto seguro tras el parachoques trasero o delantero verificando otros carriles y vehículos en aproximación; inserta waypoint de rodeo en la ruta. | `R30` | **PASS** |
| **F09** | Vehículos detenidos sobre pasos intentan ceder el paso a peatones bloqueados por ellos mismos. | `_aplicar_cesion_ia` aplicaba freno a vehículos que ya estaban encima del paso. | `simulation/peatones/coordinador_cruces.gd`, `simulation/peatones/adaptador_trafico_peatonal.gd` | Reglas B y E: vehículos ya encima del paso sin peatón frente a su parachoques pasan a estado `DESPEJAR` (se libera `limite_manual`) mientras se retiene el inicio de nuevos peatones. | `R27`, `R31`, `R34` | **PASS** |
| **F10** | El bloqueo mutuo provoca atascos gigantes permanentes. | Ausencia de detector de ciclos de espera y de control de ingreso aguas arriba. | `simulation/peatones/coordinador_cruces.gd` | Máquina de estados por cruce (`LIBRE`, `VEHICULO_APROXIMANDO`, `VEHICULO_DESPEJANDO`, `PEATONES_ESPERANDO`, `PASO_PEATONAL_ACTIVO`, `PEATONES_DESPEJANDO`, `CRUCE_BLOQUEADO`), registro auditable de ciclos y retención de vehículos traseros ante cruce ocupado. | `R31`, `R32`, `R33`, `R34` | **PASS** |

---

## 3. Resultados de Regresión `R01–R35`

Ejecutado mediante `.\tools\Probar-03A2.ps1 -Modo Validar` (Godot 4.8, 0 errores, 0 fugas de RID):

- **Multitudes (`R01–R10`):** **10/10 PASS** (`R01` 2/2 sep_min 0.96 m, `R02` adelantamiento, `R03` rodeo de 5 detenidos, `R04` 19/20 en curva, `R05` 16/20 en 10v10, `R06` vereda estrecha 1.4 m, `R07` acceso bloqueado, `R08` obstáculo lateral, `R09` recuperación escalonada sin teletransporte, `R10` 2 cambios de signo lateral <= 6).
- **Edición Dinámica (`R11–R18`):** **8/8 PASS** (`R11` nodos 591->681, `R12` perpendicular 681->736, `R13` vivienda nueva 16->17 accesos, `R14` llegada física a `z=205.1 m` cruzando antiguo extremo `z=118` y `via 0`, `R15` destinos autónomos en ampliación, `R16` demolición rev 4->5, `R17` undo/redo, `R18` rechazo de rutas obsoletas).
- **Tiempo y Rendimiento (`R19–R25`):** **7/7 PASS** (`R19` pausa delta=0.00000 m, `R20` x1=62.68 m, `R21` x5=314.13 m **ratio 5.01x**, `R22` cruces a x5 0 penetraciones, `R23` zoom 50 hab paso=4.79 ms, `R24` zoom 100 hab paso=14.09 ms, `R25` zoom 250 hab paso=24.97 ms).
- **Cruces Vehiculares (`R26–R35`):** **10/10 PASS** (`R26` frenado + cruce + reanudación, `R27` `DESPEJAR`, `R28` barrera física, `R29` bus 11.5 m, `R30` rodeo trasero seguro, `R31` interbloqueo detectado y resuelto, `R32` bloqueo múltiple `DESPEJAR`+`CEDER`, `R33` congestión aguas abajo, `R34` recuperación de flujo, `R35` jugador nunca frenado automáticamente).
- **Total `R01–R35`:** **35 PASS / 0 FAIL / 0 BLOCKED**.

---

## 4. Rendimiento Real en GPU (Antes vs Después)

Hardware medido: **NVIDIA GeForce RTX 3050 Laptop GPU**, Vulkan 1.4.341 Forward+, 1280×720, VSync desactivado, Barrio Real con 56 vehículos reales activos y **Humanos V1.1 de Codex**.

### 4.1 Ciclos de Zoom (20 ciclos cruzando todos los umbrales LOD)

| Escenario | Antes (03A.1 Baseline) | Después (03A.2 + Humanos V1.1) | Mejora peor cuadro |
|---|---:|---:|---:|
| 0 humanos | — | avg `12.32 ms` / p95 `21.04 ms` / peor `91.50 ms` | Referencia escena base |
| **50 humanos** | p95 `1513.76 ms` / **peor `6309.87 ms`** | avg `34.79 ms` / p95 `46.73 ms` / **peor `54.26 ms`** (`77` cambios LOD) | **116x más rápido** (sin congelación) |
| **100 humanos** | Timeout `> 120 000 ms` | avg `46.95 ms` / p95 `61.63 ms` / **peor `66.78 ms`** (`89` cambios LOD) | **> 1800x** (ya no congela) |
| **250 humanos** | No viable | avg `84.44 ms` / p95 `101.41 ms` / **peor `104.08 ms`** (`80` cambios LOD) | Estable con cola acotada |

### 4.2 Rendimiento Sostenido en Barrio Real (`size = 45`, LOD1 articulado)

| Humanos V1.1 | FPS medio | Cuadro medio | p95 | p99 | Draw calls | Primitivas | Nodos | `nav_ms` |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 98.4 | 10.16 ms | 12.90 ms | 14.35 ms | 851 | 1,041,908 | 5,777 | 0.02 ms |
| 25 | 53.0 | 18.87 ms | 28.47 ms | 31.40 ms | 1,438 | 1,049,895 | 6,677 | 3.16 ms |
| 50 | 42.9 | 23.30 ms | 29.67 ms | 31.29 ms | 1,705 | 1,074,178 | 7,577 | 8.03 ms |
| 100 | 24.1 | 41.45 ms | 54.02 ms | 63.90 ms | 2,183 | 1,093,786 | 9,377 | 11.81 ms |
| 250 | 11.5 | 86.75 ms | 98.62 ms | 107.90 ms | 3,444 | 1,154,174 | 14,777 | 57.38 ms |

---

## 5. Prueba Jugable Prolongada (10 minutos reales)

- **Estado:** `PENDING` (no ejecutada durante 10 minutos de reloj real dentro de esta sesión automatizada; se distingue explícitamente del benchmark simulado).
- **Procedimiento reproducible:**
  1. Ejecutar `.\tools\Probar-03A2.ps1 -Modo Barrio -Poblacion 100`.
  2. Abrir el panel con `P` para monitorear `Bloq. reales`, `Interbloqueos`, `FPS` y `peor cuadro`.
  3. Durante 10 minutos reales alternar velocidades `x1`/`x5`, acercar y alejar la cámara repetidamente, construir una calle nueva con `B`, y conducir un vehículo con `F` atravesando pasos de cebra ocupados.

---

## 6. Limitaciones Reales Pendientes

1. **Draw calls en LOD1 articulado:** Cada Humano V1.1 en LOD0/LOD1 utiliza 15 `BoneAttachment3D + MeshInstance3D` separados (~+17 draw calls por personaje articulado). A `size = 45` (LOD1) con 50 humanos se obtienen **42.9 FPS** en RTX 3050 Laptop (en lugar de 60 FPS); consolidar LOD1 en una malla `ArrayMesh` con skinning único en `constructor_humano.gd` (colaboración con Codex) reduciría los draw calls de 15 a 1 por personaje.
2. **Integración externa de cesión vehicular:** Se mantuvo sin modificar `transito.gd` ni `desvio.gd` para evitar conflictos con Codex `02F`. Cuando Codex exponga una API formal de prioridad/frenado en `Transito`, `AdaptadorTraficoPeatonal` podrá reemplazar la escritura de `limite_manual` por dicha interfaz.
3. **Sesión continua de 10 minutos reales:** Queda registrada como `PENDING` para validación manual del propietario con el procedimiento anterior.

---

## 7. Comandos PowerShell 5.1

```powershell
.\tools\Probar-03A2.ps1 -Modo Barrio
.\tools\Probar-03A2.ps1 -Modo Barrio -Poblacion 50
.\tools\Probar-03A2.ps1 -Modo Barrio -Poblacion 100
.\tools\Probar-03A2.ps1 -Modo Barrio -Poblacion 250
.\tools\Probar-03A2.ps1 -Modo Multitudes
.\tools\Probar-03A2.ps1 -Modo Cruces
.\tools\Probar-03A2.ps1 -Modo Expansion
.\tools\Probar-03A2.ps1 -Modo Zoom
.\tools\Probar-03A2.ps1 -Modo Validar
.\tools\Probar-03A2.ps1 -Modo Benchmark
.\tools\Probar-03A2.ps1 -Modo Capturas
.\tools\Probar-03A2.ps1 -Modo Galeria
```
