# UNSCRIPTED — Sprint 02E.2-C · Builder V3, Terraformación y Construcción Residencial

Implementación y validación integral del Sprint 02E.2-C sobre la rama `feat/02e-c-constructor-arquitectonico`, continuando directamente desde el cierre de 02E.1-C (`62adbe7`).

## 1. Continuidad Git y aislamiento

- **Worktree:** `C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura`
- **Rama:** `feat/02e-c-constructor-arquitectonico`
- **Base remota de referencia (`origin/integration/02d-general`):** `948da87c5f7ba1b803e2e8f376acbb35a3435336`
- **Base del sprint anterior (02E.1-C):** `62adbe7`
- **Planos personales preservados:** `%APPDATA%\Godot\app_userdata\UNSCRIPTED\02e_arquitectura` (15 archivos en total, incluyendo `mi_vivienda.plano.json`, `mi_vivienda.png` y las 5 casas demo) y respaldo intacto en `02e_arquitectura_backup_pre_02e1` (14 archivos). Todas las pruebas, capturas y benchmarks usan `Persistencia.dir_base_override = "user://02e_arquitectura_tests"`.
- **Ramas hermanas:** sin modificaciones a worktrees externos, sin `merge`, sin `push`, sin `reset --hard`, sin `clean -fd`, sin cambios a `main` ni a `integration/02d-general`.

### Commits por fase

| Fase | Commit | Alcance |
|---|---|---|
| C1a | `85077fe` | Motor `TerrenoModArq` (capa dispersa 513×513, 6 herramientas, 7 modos de selección, undo/redo, preview corte/relleno) y `LaboratorioArquitectura` con mapa editable y cámara superior ortográfica |
| C1b (compartido) | `3151f1f` | `capa_terraformacion` en `world/urbanismo/obras.gd` (+31/-2 líneas) respetando calzadas |
| C2 | `f8d49e9` | Campos de radier/nivelación en `datos_arq.gd`, `construir_radier()` con faldón de contención en `geometria_arq.gd`, `previsualizar_nivelacion()` y `preparar_terreno_vivienda()` en `controlador_arq.gd` |
| C3a | `45805e4` | `registro_urbano_arq.gd` con `extraer_cajas_colision()` (muros divididos por puertas/garajes, pilares individuales de porches/cobertizos, cotas por piso) |
| C3b (compartido) | `c4c91ec` | `viviendas_personalizadas` / `terreno_mods` en `simulation/urbanismo/ciudad.gd` (+19) e indexado en grilla espacial de 24 m en `simulation/vehicles/conduccion.gd` (+9) |
| C4–C5 | `2916618` | Techumbres V3 (`construir_preview_techo_v3`, guías amarillas con `no_depth_test = true`, vista superior, 3 estados de visibilidad, edición/duplicación directa), proyección por herramienta, cascada de Escape y previsualización universal |
| C6 | `f1b6a33` | `catalogo_miniaturas_arq.gd` (`SubViewport` perezoso único `192×136` `UPDATE_ONCE`, caché, encuadre AABB, iconos sólidos) y grilla de 2 columnas con buscador y borde amarillo en `panel_arquitectura.gd` |
| C7a | `35db6ed` | `integrador_mundo_arq.gd` (selector de terreno -> modal de desnivel -> Builder V3, `Mis planos`, acciones post-construcción, barra `Terraformar` independiente) y simplificación de `constructor_en_mundo.gd` sin botón flotante |
| C7b (compartido) | `9b48bd9` | Integración de `Casa propia` y `Mis planos` en `CONSTRUIR → CASAS` y `Terraformar` en `CONSTRUIR → SUELO` dentro de `ui/urbanismo.gd` (+33) y reaplicación de `capa_terraformacion` en `scenes/main/rural.gd` (+2) |
| C8 (compartido) | `6708fd2` | Persistencia retrocompatible de `viviendas_personalizadas` y `terreno_mods` en `core/persistence/mundo.gd` (+11/-1) |
| C9 | *(este commit)* | Suite de aceptación (`test_aceptacion_02e2.gd`), benchmark 1080p Vulkan Forward+, capturas/galería HTML, fix de fuga de 1 RID (`_nodo_preview_terreno`), limpieza de guías overlay al cambiar de categoría y documentación |

## 2. Causas raíz resueltas y arquitectura implementada

| Problema reportado | Causa raíz | Solución en 02E.2-C |
|---|---|---|
| Casas enterradas / terreno atraviesa el suelo | No existía capa mutable sobre el heightmap procedural; solo se ajustaba un zócalo local | `TerrenoModArq` modifica realmente la malla/alturas/colisiones/vegetación (capa dispersa `capa_terraformacion` en `obras.gd` con `smoothstep(3.5, 5.5, distancias[k])` para proteger calzadas). 6 herramientas (`aplanar`, `radier`, `elevar`, `rebajar`, `suavizar`, `igualar`) y 7 modos de selección |
| Vehículos atravesaban casas personalizadas | `conduccion.gd` no consulta `StaticBody3D`, sino cajas 2D orientadas indexadas en `_indexar()` | `RegistroUrbanoArq.extraer_cajas_colision()` genera cajas por tramo de muro (divididas por vanos abiertos/garajes), pilares individuales en porches/cobertizos y altura base por piso, registradas en `ciudad.viviendas_personalizadas` |
| Líneas amarillas de techos tapadas por paredes | Proyección a cota de piso y material con depth test estándar | Proyección a coronación de muros de la planta activa; `_nodo_guias_overlay` con `no_depth_test = true`, `render_priority = 6`; vista superior ortográfica y modos `visible` / `semitransparente` / `oculto` para techos y muros |
| Previsualizaciones ocultas o persistentes al cambiar categoría | Falta de limpieza de `_nodo_guias_overlay` y falta de previsualización por herramienta | Proyección específica por herramienta, cascada de Escape, arco de puerta y líneas H/V, limpieza de `_nodo_guias_overlay` en `_cancelar_trazo()` y `controlador.cancelar_operacion()` al cambiar de categoría en `panel_arquitectura.gd` |
| Sin miniaturas en el catálogo | Tarjetas basadas solo en texto | Biblioteca `CatalogoMiniaturasArq` con `SubViewport` único bajo demanda (`UPDATE_ONCE`), caché por modelo/configuración, fallback headless, grilla de 2 columnas con buscador y selección por borde amarillo (sin cubrir la miniatura) |
| Botón flotante `Builder V2` fuera de lugar | Acceso no integrado en la barra principal | Eliminado el botón flotante; integrado en `CONSTRUIR → CASAS → Casa propia` y `Mis planos` con iconos sólidos propios, más `Terraformar` en `CONSTRUIR → SUELO` |
| Fuga de 1 `MeshInstance3D` RID al salir sin activar | `_nodo_preview_terreno` se creaba en `ControladorArq` pero solo se añadía al árbol en `activar()` | Adjunto directamente a `_raiz_vivienda` en `_init()` |

## 3. Resultados de validación y pruebas

### Suite de aceptación (`test_aceptacion_02e2.gd`, 2 procesos)

- **PRUEBA 01** — Flujo nativo `Casas -> Casa propia -> selector de parcela -> Builder -> Confirmar`: tarjetas presentes, selector previo, registro en `ciudad.viviendas_personalizadas` y regreso limpio.
- **PRUEBA 02** — Pendientes reales `0%`, `5%`, `10%`, `20%`, `30%` con modos de preparación (`cimientos`, `aplanar`, `radier`, `parcela`): `0` penetraciones en suelo interior en todos los casos.
- **PRUEBA 03** — Techos V3: descomposición en `L` (2 alas), edición directa de pendiente/alero/orientación, guías amarillas con `no_depth_test = true`, modo semitransparente sin alterar material final opaco y vista superior ortográfica.
- **PRUEBA 04** — Previsualizaciones universales en categorías incluyendo `PUERTAS`, `VENTANAS`, `TECHOS` y `PAREDES`.
- **PRUEBA 05** — Miniaturas generadas para todas las categorías del catálogo (`width > 32`).
- **PRUEBA 06** — Colisiones vehiculares reales con `Conduccion`: pared exterior bloquea (`z > 43.2`), cobertizo/carport abierto permite paso (`z < 39.0`) y casa rotada `45°` bloquea (`z > 41.0`).
- **PRUEBA 07** — Persistencia entre procesos con `Mundo.capturar()` / `Mundo.preparar()`: 1 vivienda sin duplicados, `terreno_mods` restaurados, cajas de colisión restauradas y vehículo bloqueado tras recargar.
- **PRUEBA 08** — Demolición limpia: eliminación de `ciudad.viviendas_personalizadas` y de `_nodos_finalizados`.

### Ejecución consolidada

- `.\tools\Probar-02E-Arquitectura.ps1 -Modo Validar`: `VALIDACION_02E_2_C_OK` (`TEST_C1_FIN fallos=0`, `TEST_C2_FIN fallos=0`, `TEST_C3_FIN fallos=0`, `TEST_C4_FIN fallos=0`, `TEST_C5_FIN fallos=0`, `TEST_INTERACCION_V2_FIN fallos=0`, `TEST_ACEPTACION_02E2_FIN fallos=0` + 3 verificaciones de persistencia entre procesos).
- `.\tools\Validar-Proyecto.ps1`: `Importacion OK`, `SCRIPTS 248 FALLOS 0`, `RURAL_TEST_OK`, `VALIDACION_OK`.

## 4. Benchmark real (1920×1080 · Vulkan Forward+)

- **Motor:** Godot `4.8-stable (official)`
- **GPU:** `NVIDIA GeForce RTX 3050 Laptop GPU`
- **Renderer:** `forward_plus`
- **Resolución:** `1920x1080`
- **Fuente:** `captures/02e_2_arquitectura/benchmark_02e_2_c.json`

### Escenarios

| Escenario | FPS | 1% low | Avg ms | Draw calls | Primitivas | RAM estática |
|---|---:|---:|---:|---:|---:|---:|
| `lab_radier_pendiente_20pct` | 164.3 | 145.8 | 6.09 | 6 | 22,296 | 153.6 MB |
| `barrio02b_v3_base` | 122.0 | 103.8 | 8.19 | 898 | 1,417,736 | 315.7 MB |
| `barrio02b_v3_casa_radier_colisiones` | 121.2 | 103.5 | 8.25 | 899 | 1,357,784 | 318.2 MB |

### Tiempos de operación (ms)

| Operación | Duración (ms) |
|---|---:|
| `nivelacion_radier_ms` | 21.34 |
| `reconstruccion_techo_ms` | 1.58 |
| `confirmacion_vivienda_ms` | 11.38 |
| `generacion_8_miniaturas_ms` *(primera vez, luego en caché)* | 1,005.68 |

> Nota honesta: en la misma corrida, añadir una vivienda personalizada con radier y cajas de colisión en `Barrio02B` varió el rendimiento en `-0.8 FPS` (`+1` draw call, `+2.5 MB`). La diferencia frente a mediciones de sesiones anteriores responde a condiciones de ejecución distintas (temperatura/frecuencia de GPU) y no debe compararse como regresión directa entre corridas separadas.

## 5. Capturas reales y galería offline

Se generaron 12 capturas Vulkan Forward+ en `captures/02e_2_arquitectura/` (excluidas de Git junto con la galería HTML):

1. `01_pendiente_25_preview_corte_relleno.png`
2. `02_pendiente_25_radier_contencion.png`
3. `03_pendiente_25_tierra_nivelada.png`
4. `04_vista_superior_guias_techo_amarillas.png`
5. `05_techo_semitransparente_edicion.png`
6. `06_catalogo_miniaturas_puertas.png`
7. `07_catalogo_miniaturas_exterior.png`
8. `08_catalogo_miniaturas_terreno.png`
9. `09_construir_casas_casa_propia_planos.png`
10. `10_mundo_preparar_terreno_modal.png`
11. `11_mundo_cabana_radier_confirmada.png`
12. `12_construir_suelo_terraformar.png`

- **Galería HTML autónoma (Base64):** `captures/02e_2_arquitectura/galeria_02e_2_c.html` (`9,023,835` bytes, 12 imágenes incrustadas).

## 6. Limitaciones reales conocidas

1. **Rama de Codex ausente localmente:** `feat/02e-a-ingenieria-vial` (`1936447`) no está presente en los refs ni worktrees locales de este repositorio; los detalles de integración se documentan en `docs/INTEGRACION_BUILDER_V3.md` para facilitar el merge posterior.
2. **Costo de primera generación de miniaturas:** la generación bajo demanda de un lote de 8 miniaturas nuevas en `SubViewport` toma `1,005.68 ms` la primera vez antes de quedar en caché de memoria.
3. **Transición de césped en bordes de vías curvas:** la protección `smoothstep(3.5, 5.5, distancias[k])` evita deformar calzadas, pero en pendientes fuertes pegadas a curvas muy cerradas puede dejar un ligero borde de transición de césped.
4. **Sombra en laboratorio:** en vistas rasantes del laboratorio aislado puede apreciarse un leve dentado propio del shadow bias direccional estándar.

## 7. Comandos PowerShell 5.1 exactos

```powershell
# 1. Abrir juego en Barrio02B real (CONSTRUIR -> CASAS -> Casa propia)
.\tools\Probar-02E-Arquitectura.ps1 -Modo Mundo

# 2. Abrir laboratorio aislado con mapa editable 513x513 y vista superior
.\tools\Probar-02E-Arquitectura.ps1 -Modo Parcela

# 3. Abrir las 5 viviendas de demostración editables
.\tools\Probar-02E-Arquitectura.ps1 -Modo Demos

# 4. Abrir un plano personalizado específico
.\tools\Probar-02E-Arquitectura.ps1 -Modo Plano -Plano "user://02e_arquitectura/planos/mi_vivienda.plano.json"

# 5. Ejecutar solo las pruebas de interacción Builder V2
.\tools\Probar-02E-Arquitectura.ps1 -Modo Interaccion

# 6. Ejecutar solo la suite de aceptación Sprint 02E.2-C
.\tools\Probar-02E-Arquitectura.ps1 -Modo Aceptacion

# 7. Ejecutar la validación completa (C1-C5 + V2 + 02E.2-C + procesos 2)
.\tools\Probar-02E-Arquitectura.ps1 -Modo Validar

# 8. Validar el proyecto completo (importación, tipos GDScript, escena rural)
.\tools\Validar-Proyecto.ps1
```

## 8. Actualización V3.1 — Colisiones en juego normal, Decoraciones de jardín, 2° Piso y Techos V4

### 8.1 Colisiones vehiculares en el juego normal (`rural.tscn` / `Barrio02B.tscn`)
- **Causa raíz corregida:** en `conduccion.gd._resolver()`, cuando una vivienda se construía en pendiente o con cimiento elevado (`cota_base > base_vehiculo + altura_vehiculo + 0.08`), el filtro vertical trataba los muros de planta baja como un paso elevado y permitía que el auto atravesara el zócalo y la vivienda.
- **Solución:** `RegistroUrbanoArq.extraer_cajas_colision()` prolonga las cajas de planta baja hacia abajo (`PROFUNDIDAD_ZOCALO = 12.0 m`), engrosa los muros a `>= 0.38 m` con cierre de esquinas, añade núcleos anti-túnel en habitaciones cerradas sin vanos abiertos y registra cajas para todos los elementos sólidos de jardín/exterior (`piscina`, `quincho`, `jardinera`, `arbol_nativo`, `arbol_frutal`, `arbusto`, `maceta`, `banca`, `farol_jardin`, `buzon`, `tendedero`, terrazas altas). Además, `IntegradorMundoArq` sincroniza siempre `_ciudad_ref`, permite confirmar planos con clic izquierdo calculando la cota máxima bajo la huella y restaura las mallas finalizadas si se cancela una edición (`asegurar_nodos_finalizados()`).

### 8.2 Diez nuevas decoraciones exteriores y de jardín (`EXTERIOR`)
- Se amplió `Datos.TIPOS_ELEMENTO_EXT` de 7 a **17 ítems** con mallas procedurales 3D, miniaturas isométricas reales, selección/demolición directa e inspector con rotación (`45°`/`90°`) y duplicación:
  - `quincho` (parrilla de ladrillo con campana/chimenea, mesón lateral, 4 pilares y techo de zinc)
  - `piscina` (borde atérmico, vaso celeste, lámina de agua `TIPO_VIDRIO` y escalerilla cromada)
  - `arbol_nativo`, `arbol_frutal`, `arbusto`, `maceta` (greda chilena)
  - `banca`, `farol_jardin` (con emisión nocturna automática), `buzon`, `tendedero`

### 8.3 Segundo piso y entrepiso sin huecos ni paredes flotantes
- `Topo.huella_exterior_con_grosor()` expande la losa de entrepiso hasta la cara exterior real de los muros (`+grosor * 0.5`), une el cielo de la planta inferior con los voladizos y muros sueltos del piso superior (`y = [y_base - espesor - 0.008 .. y_base]`), eliminando ranuras entre pisos y evitando paredes flotantes mientras se dibuja.
- Friso exterior del tono de fachada con cortagotas y cielo raso claro interior.
- Snap magnético automático a esquinas (`esquina_inferior`) y ejes (`muro_inferior`) de la planta inferior + botones rápidos `Perím.` (`agregar_planta_perimetro()`), `Calcar P1`, `Alinear P1` y selector de grosor de losa (`0.22 m` / `0.32 m`).

### 8.4 Techumbres V4 (8 tipos + relieve 3D + garajes en 1° piso)
- Nuevos tipos en `Datos.TIPOS_TECHO`: `mansarda` (doble pendiente con cornisa intermedia), `mariposa` (V invertida con canalón colector central y cierre lateral completo), `fronton` (hastial clásico con cornisas molduradas y celosía) y `aleron_independiente` (cubierta de garaje/porche con vigas vistas y babeta metálica).
- Relieve 3D real: hiladas escalonadas en `teja` / `teja_asfaltica`, nervaduras de emballetado longitudinales en `zinc`, tapacanes moldurados horizontales e inclinados, canes bajo alero, cumbreras/limatesas 3D y canaletas con bajadas hasta `y = 0`.
- `generar_techo_automatico()` y el botón `"Cubrir garaje / alas 1° piso"` detectan sectores del 1° piso no cubiertos por el 2° piso (`Topo.alas_descubiertas_planta_inferior`) y les generan automáticamente su cubierta independiente.
- Evidencia adicional Vulkan Forward+ en `captures/02e_2_arquitectura/` (`13_casa_2pisos_entrepiso_jardin_completo.png` a `16_juego_normal_colision_vehiculo_casa_2pisos.png`) y suite `tests/02e_arquitectura/test_colision_juego_normal.gd` integrada en `-Modo Validar`.
