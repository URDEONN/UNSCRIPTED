# UNSCRIPTED — Sprint 03A: Navegación Peatonal y Accesibilidad Urbana

## 1. Resumen ejecutivo

Este informe documenta la infraestructura de navegación peatonal y accesibilidad urbana implementada para **UNSCRIPTED** sobre la base `integration/02e4-general` (`09be4c7147f1db0e7d5a79efd8228b030e05192d`) en la rama `feat/03a-navegacion-peatonal-antigravity`.

El sistema provee una red peatonal híbrida construida directamente sobre la geometría real de la ciudad editable de 02E.4 (sin duplicar la geometría urbana ni modificar archivos compartidos), un contrato público sin autoload global (`res://simulation/peatones/navegacion_peatonal.gd`), un adaptador de extracción desacoplado (`res://world/accesibilidad/adaptador_peatonal.gd`), evaluación de seguridad vial en cruces, bloqueos dinámicos AABB, laboratorio visual interactivo (`PeatonesLab.tscn`), suite funcional completa (`P01..P20`) y banco de rendimiento para 25–500 agentes lógicos.

---

## 2. Auditoría inicial de 02E.4 y limitaciones encontradas

### 2.1 Fuentes de datos reales reutilizadas (solo lectura)
- **`simulation/urbanismo/ciudad.gd`**: `vias` (`Curve2D`, `calzada`, `ancho`, `acera_cfg`, `cortes`, `tramos`, `radios_borde`, `caja`), `nodos`, `Ciudad.brazos_cruce()`, `objetos` (`solar` y `obra`), `mobiliario` (incluidos `paradero`, `arbol_urbano`, `poste_electrico`, `farol`, `banca`, etc.), `controles_cruce` (`semaforo`, `pare`, `ceda`), `senales` (`paso_peatonal`, `zona_escolar`), `cajas_cierres` y `viviendas_personalizadas`.
- **`world/urbanismo/vial_02e/trazado.gd` y `cruces.gd`**: `Trazado.estaciones()`, `Trazado.marco()`, `Trazado.ancho_efectivo()`, `Trazado.cerrada()` y `Cruces.planificar()` para muestrear veredas curvas y esquinas en intersecciones con la misma métrica que la malla 3D de `veredas.gd`.
- **`simulation/urbanismo/catalogo_edificios.gd`**: `descriptor()`, `puertas_locales()`, `accesos_peatonales_locales()`, `accesos_vehiculares_locales()`, `cerco_solido_local()` y `local_a_mundo_2d()`.
- **`world/urbanismo/arquitectura_editor/registro_urbano_arq.gd`**: estructura de viviendas personalizadas 02E (`puertas`, `acceso_peatonal`, `cajas_colision`, `parcela_mundo_id`, `cota`, `giro`).
- **`world/urbanismo/cierres/controlador.gd` y `puerta.gd`**: `exportar_estado()` y `colisiones_solidas()` para cercos y portones con apertura variable.
- **`world/urbanismo/demarcaciones.gd`**: `cebras_info()` para reconocer pasos de cebra reales.
- **`simulation/urbanismo/control_trafico.gd`**: `estado_luz()` para consultar fases semafóricas vehiculares por vía.
- **`simulation/vehicles/transito.gd` y `simulation/urbanismo/desvio.gd`**: lectura de `flota`, `libres` y `desvio.urbanos` para detectar vehículos activos e inmovilizados.
- **`world/generation/comarca.gd`**: `mapa.altura(x, z)` para cotas reales del terreno.

### 2.2 Limitaciones reales detectadas en 02E.4
1. **Sin primitiva dedicada de rotonda**: `ciudad.gd` no tiene un tipo específico `"Rotonda"`; las rotondas se modelan como vías cerradas (`Trazado.cerrada(curva) == true`) o anillos de calles curvas. El grafo peatonal soporta ambos casos conectando el anillo exterior de vereda de forma continua.
2. **Tráfico vehicular sin cesión a peatones**: `transito.gd` y `desvio.gd` no ceden automáticamente ante peatones en pasos de cebra ni exponen un canal de reserva peatonal. La seguridad vial en Sprint 03A se implementa por lectura de poses vehiculares y fases semafóricas, validada en laboratorio con vehículos controlados (no se afirma coordinación bidireccional con vehículos reales de `Transito`).
3. **`simulation/urbanismo/red_peatonal.gd` existente**: es un prototipo de 80 líneas que solo almacena extremos por tramo sin curvatura, esquinas, cruces, obstáculos, portones ni pathfinding. Se conserva intacto por aislamiento de carpetas.
4. **Cierres independientes del `Ciudad.revision`**: `ConstructorCierres` emite `colisiones_cambiadas` pero no siempre incrementa `ciudad.revision` al abrir/cerrar un portón; el servicio expone `establecer_estado_porton(porton_id, abierta)` y `establecer_bloqueo(id, limites, activo)` para invalidar rutas sin reconstruir toda la ciudad.

---

## 3. Arquitectura híbrida implementada

Se adoptó una arquitectura híbrida en 4 capas, sin autoloads globales y con separación estricta entre simulación y presentación:

1. **Extracción desacoplada (`world/accesibilidad/adaptador_peatonal.gd`)**: `AdaptadorPeatonal` (`RefCounted`) traduce el árbol de escena o una instancia de `Ciudad` a un `Dictionary` autocontenido (`datos_mundo`), evitando acoplar `simulation/peatones/` a escenas ni nodos visuales.
2. **Grafo urbano + navegación local + rejilla espacial (`simulation/peatones/grafo_peatonal.gd`)**:
   - **Grafo de larga distancia**: nodos tipados (`vereda`, `esquina`, `cruce_espera`, `acceso_edificio`, `acceso_terreno`, `porton`, `paradero_espera`, `rotonda`) con aristas ponderadas por distancia y pendiente.
   - **Rodeo local de obstáculos**: ante mobiliario puntual en vereda (postes, árboles, bancas, bolardos) se inserta un desvío lateral suave dentro del corredor peatonal sin invadir la calzada; ante obstáculos sólidos (edificios, cercos, muros, portones cerrados) se deshabilita la conexión sin teletransportes.
   - **Invariante de calzada**: nunca se conectan dos veredas opuestas salvo a través de una arista `cruce` (paso peatonal / cebra / cruce de intersección válido). `proyectar_punto` verifica también que la proyección no salte sobre muros, cercos, portones cerrados ni calzadas.
   - **Búsqueda rápida**: A* con montículo binario (`PackedInt32Array` + `PackedFloat32Array`) y rejilla espacial de 12 m para proyección y bloqueos AABB en tiempo submilisegundo.
3. **Seguridad vial y agentes de diagnóstico (`seguridad_vial_peatonal.gd`, `agente_peatonal.gd`)**:
   - Espera antes de ingresar a la calzada si el semáforo peatonal está en rojo o si hay vehículos en la banda del cruce o aproximándose dentro de la ventana `tiempo_cruce + 1.6 s`.
   - Permite cancelar un cruce todavía no iniciado (`ESPERANDO_CRUCE`) y obliga a completar un cruce ya iniciado (`CRUZANDO`).
   - Replanificación automática por revisión de red (`revision_ruta != nav.obtener_revision()`).
4. **Servicio público y diagnóstico visual (`navegacion_peatonal.gd`, `visualizador_peatonal.gd`, `PeatonesLab.tscn`)**:
   - `NavegacionPeatonal` (`Node`) implementa el contrato público exacto, emite señales locales (`red_reconstruida`, `region_actualizada`, `bloqueo_modificado`) y registra métricas completas.
   - `VisualizadorPeatonal` utiliza `ImmediateMesh` + `MultiMeshInstance3D` (cápsulas de diagnóstico económicas por estado, sin mallas humanas).

---

## 4. Contrato público y esquema interno `datos_mundo`

### 4.1 Servicio `res://simulation/peatones/navegacion_peatonal.gd`
- `func reconstruir(datos_mundo: Dictionary) -> void`
- `func actualizar_region(limites: AABB, datos_mundo: Dictionary) -> void`
- `func calcular_ruta(origen: Vector3, destino: Vector3, opciones: Dictionary = {}) -> Dictionary`
  - Retorna: `{"ok": bool, "puntos": PackedVector3Array, "distancia_m": float, "motivo": String, "revision": int, "tiempo_ms": float, "cruces_en_ruta": Array}`
- `func proyectar_punto(posicion: Vector3) -> Dictionary`
  - Retorna: `{"ok": bool, "posicion": Vector3, "motivo": String}`
- `func obtener_accesos(edificio_id: int) -> Array[Dictionary]`
  - Cada elemento expone: `{"id": String, "edificio_id": int, "posicion": Vector3, "tipo": String, "clasificacion": String, "habilitado": bool, "motivo": String}`
- `func establecer_bloqueo(id: StringName, limites: AABB, activo: bool) -> void`
- `func obtener_metricas() -> Dictionary`

### 4.2 Adaptador `res://world/accesibilidad/adaptador_peatonal.gd`
- `func extraer(raiz_mundo: Node) -> Dictionary`
- `func extraer_desde_ciudad(ciudad, constructor_cierres = null, trafico = null, demarcaciones = null, tiempo_sim = 0.0) -> Dictionary`

#### Esquema interno de `datos_mundo`
| Clave | Tipo | Descripción |
|---|---|---|
| `esquema_version` | `int` | Versión del esquema (`1`). |
| `revision_mundo` | `int` | Revisión de `Ciudad` al momento de extraer. |
| `tiempo_sim` | `float` | Reloj lógico de simulación para fases semafóricas. |
| `altura_fn` | `Callable` | `func(x: float, z: float) -> float` del terreno. |
| `limites` | `AABB` | Extensión mundial cubierta (`[-256..256]` en XZ). |
| `vias` | `Array[Dictionary]` | Vías con `id`, `tipo`, `perfil`, `curva` (`Curve2D`), `cerrada`, `largo`, `calzada`, `ancho`, `acera_cfg`, `cortes`, `tramos`, `radios_borde`, `caja`, `estado`. |
| `nodos_viales` | `Dictionary` | `Vector2i -> {via_id: s_corte}`. |
| `brazos_por_nodo` | `Dictionary` | `Vector2i -> Array[Dictionary]` (`Ciudad.brazos_cruce`). |
| `esquinas_por_nodo` | `Dictionary` | `Vector2i -> Array[Dictionary]` (`Cruces.planificar`). |
| `pasos_peatonales` | `Array[Dictionary]` | Cruces con `id`, `nodo`, `via_id`, `signo_hacia`, `s`, `punto_a`, `punto_b`, `centro`, `dir_calzada`, `normal_cruce`, `calzada`, `ancho_paso`, `tiene_semaforo`, `tiene_cebra`, `luz_vehicular`, `fase_verde_peatonal`. |
| `semaforos` | `Dictionary` | `Vector2i -> {nodo, tipo, fase_offset, estado_por_via, tiempo_sim}`. |
| `edificios` | `Array[Dictionary]` | Edificios procedurales y personalizados con `id`, `doc_id`, `origen_tipo`, `tipo`, `categoria`, `posicion`, `giro`, `tam`, `via_id`, `etapa`, `huella_solida` (OBBs) y `accesos`. |
| `parcelas` | `Array[Dictionary]` | Solares con `id`, `posicion`, `giro`, `tam`, `via_id`, `edificio_id`, `acceso`, `frente`. |
| `portones` | `Array[Dictionary]` | Portones y puertas con `id` (`StringName`), `edificio_id`, `a`, `b`, `centro`, `eje`, `normal`, `ancho`, `alto`, `tipo`, `abierta`, `limites` (`AABB`). |
| `paraderos` | `Array[Dictionary]` | Paraderos con `id`, `mobiliario_id`, `posicion`, `giro`, `via_id`, `frente`, `posiciones_espera` (`Array[Vector3]`). |
| `obstaculos` | `Array[Dictionary]` | OBBs sólidos (`id`, `tipo`, `centro`, `eje`, `mitad`, `base`, `alto`, opcional `edificio_id` / `bloqueo_id`). |
| `vehiculos_activos` | `Array[Dictionary]` | Vehículos con `id`, `posicion`, `velocidad`, `rapidez`, `largo`, `ancho`. |
| `limitaciones` | `Array[String]` | Notas explícitas de datos ausentes o parciales. |

---

## 5. Preparación para eventos dinámicos futuros

Sin implementar todavía accidentes, incendios ni evacuaciones, la arquitectura ya admite su integración directa mediante:
- `establecer_bloqueo(id, limites, activo)` para barricadas, escombros, vehículos inmovilizados, zonas peligrosas o cortes de pasos peatonales (actualización local por rejilla en `< 0.6 ms`).
- `actualizar_region(limites, datos_mundo)` con bandera opcional `solo_estado_dinamico = true` para actualizar semáforos y portones sin reconstruir la topología (`~0.07 ms`).
- Invalidación automática de rutas mediante contador `revision` y señal `bloqueo_modificado`.

---

## 6. Resultados de las 20 pruebas obligatorias (P01..P20)

Ejecución verificada en Godot `4.8.stable.official.6b1d9928d` mediante `.\tools\Probar-Peatones.ps1 -Modo Validar`:

| Prueba | Escenario | Estado | Resultado observado |
|---|---|---|---|
| P01 | Vereda recta | **PASS** | Ruta 68.3 m en 24 puntos sobre vereda; cruce ilegal sin paso rechazado. |
| P02 | Vereda curva | **PASS** | Curva seguida en 31 puntos (82.8 m) sin invadir calzada. |
| P03 | Esquina cerrada | **PASS** | Continuidad en ángulo agudo (38.0 m, 15 puntos). |
| P04 | Intersección | **PASS** | Intersección en cruz navegada (60.8 m, 1 cruce). |
| P05 | Paso de cebra | **PASS** | Cebra `cruce_0_55_1_1` usado; espera ante vehículo, cancelación previa permitida, rechazo de cancelación mid-road y cruce completo OK. |
| P06 | Semáforo peatonal | **PASS** | Detención en rojo peatonal (`semaforo_rojo_peatonal`) y cruce seguro al pasar a verde. |
| P07 | Rotonda | **PASS** | Anillo exterior de rotonda recorrido en 35 puntos (60.0 m) sin pisar calzada central. |
| P08 | Vivienda procedural | **PASS** | Puerta `R02` conectada a vereda (39.0 m), acceso vehicular separado. |
| P09 | Vivienda personalizada | **PASS** | Personalizada conectada por puerta abierta (31.9 m); vivienda sin puerta marcada inaccesible con motivo. |
| P10 | Cerco y portón cerrado | **PASS** | Portón cerrado bloqueó salida correctamente sin atravesar cerco. |
| P11 | Portón abierto | **PASS** | Al abrir portón se incrementó revisión (`1 -> 2`) y se recuperó ruta (34.1 m). |
| P12 | Paradero | **PASS** | 3 slots de espera extraídos; agente llegó y entró en `ESPERANDO_PARADERO`. |
| P13 | Calle eliminada | **PASS** | Ruta invalidada tras `ciudad.demoler()` y `actualizar_region()` (`rev 1 -> 2`). |
| P14 | Obstáculo temporal | **PASS** | Bloqueo AABB cortó tramo y se recuperó inmediatamente al retirarlo. |
| P15 | Destino inaccesible | **PASS** | Rechazado limpiamente sin teletransporte (`destino_inaccesible:fuera_de_red_peatonal`). |
| P16 | Pendiente del terreno | **PASS** | Pendiente suave 12% transitable (`ΔY = 5.8 m`); pendiente 70% bloqueada. |
| P17 | Reconstrucción de red | **PASS** | Idempotente (`nodos=404`, `aristas=818`, `rev 1 -> 3`). |
| P18 | Mundo recargado | **PASS** | Consistente tras recarga limpia de `Barrio.integrar` (`nodos=586`, `edificios=16`). |
| P19 | Agentes simultáneos | **PASS** | 50/50 agentes simultáneos con ruta, replanificación ante bloqueo y 264.2 m totales recorridos. |
| P20 | Vivienda a paradero y regreso | **PASS** | Vivienda `#14 -> paradero (espera) -> regreso` sobre Barrio 02E.4 completado (104.1 m totales). |

**Total: 20 PASS · 0 FAIL · 0 BLOCKED.**

---

## 7. Mediciones de rendimiento

Entorno: Windows · Godot `4.8.stable.official.6b1d9928d` · Escena lógica `Barrio.integrar` (02E.4) · Grafo: `589` nodos, `1224` aristas, `29` cruces, `16` edificios, `1` paradero.

- **Extracción `AdaptadorPeatonal`**: `5.88 ms`
- **Construcción inicial del grafo**: `200.60 ms`
- **Bloqueo dinámico AABB (`establecer_bloqueo`)**: `0.569 ms`
- **Actualización regional de estado dinámico (semáforos/portones)**: `0.070 ms`
- **Actualización regional estructural completa**: `225.76 ms`
- **Memoria estática**: base `50.32 MiB` -> tras grafo `57.69 MiB` (`Δ = 7.38 MiB`)

| Agentes lógicos | Planif. inicial total (ms) | Consulta prom (ms) | Consulta máx (ms) | 60 ticks paso (ms) | Coste por tick (ms) | Rutas OK |
|---:|---:|---:|---:|---:|---:|---:|
| 25 | 52.85 | 2.071 | 4.514 | 2.71 | 0.045 | 25/25 |
| 50 | 126.76 | 2.483 | 6.896 | 4.83 | 0.081 | 50/50 |
| 100 | 290.10 | 2.846 | 6.962 | 12.13 | 0.202 | 100/100 |
| 250 | 679.35 | 2.668 | 6.827 | 32.73 | 0.546 | 250/250 |
| 500 | 1404.92 | 2.751 | 8.081 | 69.20 | 1.153 | 500/500 |

---

## 8. Comandos PowerShell 5.1

```powershell
.\tools\Probar-Peatones.ps1 -Modo Laboratorio
.\tools\Probar-Peatones.ps1 -Modo Barrio
.\tools\Probar-Peatones.ps1 -Modo Validar
.\tools\Probar-Peatones.ps1 -Modo Benchmark
.\tools\Probar-Peatones.ps1 -Modo Capturas
```

---

## 9. Integración futura y dependencias pendientes para Codex / escenas compartidas

Al mantenerse el aislamiento estricto de carpetas en Sprint 03A, quedan documentados los puntos sugeridos para la fase de integración:
1. **`scenes/main/rural.gd`**: instanciar `NavegacionPeatonal` como hijo de `mundo`, conectar `editor.ciudad.cambio`, `editor.ciudad.acera_modificada` y `constructor_cierres.colisiones_cambiadas` a `AdaptadorPeatonal.extraer(self)` + `actualizar_region(...)`.
2. **`simulation/vehicles/transito.gd` y `simulation/urbanismo/desvio.gd`**: cuando se integren habitantes reales, añadir consulta de ocupación peatonal en pasos de cebra para que el tráfico ceda el paso en cruces no semaforizados.
3. **Habitantes (Codex / Devin)**: consumir únicamente `NavegacionPeatonal` (métodos del contrato público y `obtener_accesos`, `obtener_posiciones_paradero`, `evaluar_cruce`) sin replicar la extracción de geometría de 02E.4.
