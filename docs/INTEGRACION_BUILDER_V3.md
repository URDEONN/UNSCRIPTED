# Guía de Integración — Builder V3 (Sprint 02E.2-C)

Documento de referencia para la integración futura de `feat/02e-c-constructor-arquitectonico` con las ramas paralelas de Codex (`feat/02e-a-ingenieria-vial`) y Devin (`feat/02e-b-constructor-cierres`).

## 1. Estado de ramas paralelas en el entorno local

- **Antigravity (`feat/02e-c-constructor-arquitectonico`):** worktree `C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura`, commits `85077fe`–`6708fd2` + C9 sobre `62adbe7` (base remota `origin/integration/02d-general`: `948da87c5f7ba1b803e2e8f376acbb35a3435336`).
- **Devin (`feat/02e-b-constructor-cierres`):** worktree `C:\Users\eduar\Documents\UNSCRIPTED_02E_Cierres`, commit `74230e0`. Verificado mediante `git diff --name-only`: **0 archivos en común** con los 6 archivos compartidos modificados por Builder V3.
- **Codex (`feat/02e-a-ingenieria-vial`, commit reportado `1936447`):** **no disponible localmente** en refs ni worktrees de este repositorio al momento de cerrar 02E.2-C. Todos los cambios compartidos se aislaron en commits pequeños y dedicados para facilitar la resolución de posibles conflictos al integrar.

## 2. Resumen exacto de archivos compartidos modificados

Total: **6 archivos compartidos, +105 / -3 líneas** (commits `3151f1f`, `c4c91ec`, `9b48bd9`, `6708fd2`).

| Archivo | Commit | Diff | Propósito | Riesgo con Codex (`02e-a`) |
|---|---|---|---|---|
| `world/urbanismo/obras.gd` | `3151f1f` | `+31 / -2` | Añade `capa_terraformacion` (`Dictionary`), `aplicar_terraformacion_vertices()` y aplica `h`/`apoyo`/`bosque.exclusion` en `_combinar(k)` solo cuando `calzadas == 0` y ponderado por `smoothstep(3.5, 5.5, ciudad.mapa.distancias[k])`; usa `capas.get(k, {})` y `capas.has(k)` | **Medio** si Codex refactoriza `_combinar(k)` o distancias de calzada. Conservar el bloque `if calzadas==0 and capa_terraformacion.has(k)` |
| `simulation/urbanismo/ciudad.gd` | `c4c91ec` | `+19 / -0` | Añade `viviendas_personalizadas := {}`, `terreno_mods: Array = []`, `registrar_vivienda_personalizada()`, `quitar_vivienda_personalizada()`, `consultar_viviendas_personalizadas()` | **Bajo** (bloque aditivo junto a las propiedades y métodos de red) |
| `simulation/vehicles/conduccion.gd` | `c4c91ec` | `+9 / -0` | En `_indexar()`, indexa `ciudad.viviendas_personalizadas[*]["cajas_colision"]` en la grilla espacial existente de 24 m mediante `_agregar(...)` | **Bajo** (bloque aditivo independiente de vías/mallas) |
| `ui/urbanismo.gd` | `9b48bd9` | `+33 / -0` | Precarga `IntegradorArq` y `CatMiniArq`; monta `integrador_arq` en `montar()`; añade hooks en `reiniciar()`, `reconstruir()`, `entrada()` (delegación si activo + clic en modo `Elegir`), tarjetas `Casa propia` y `Mis planos` en `elegir(3)` (`CASAS`) y botón `Terraformar` en `elegir(SUELO)` | **Alto** — probable punto de conflicto si Codex modificó la barra principal, `elegir()`, miniaturas viales o `entrada()`. Integrar manteniendo ambos bloques aditivos y un único gestor de entrada |
| `scenes/main/rural.gd` | `9b48bd9` | `+2 / -0` | En `plantar()`, reaplica `editor.obras.refrescar()` si `editor.obras.capa_terraformacion` no está vacía | **Bajo** (2 líneas al final de `plantar()`) |
| `core/persistence/mundo.gd` | `6708fd2` | `+11 / -1` | Guarda y restaura `viviendas_personalizadas` y `terreno_mods` como campos opcionales retrocompatibles (`{}` / `[]` por defecto en partidas anteriores) | **Bajo** (aditivo en `capturar()` y `_cargar_extras()`) |

## 3. Contrato `arquitectura_editor_02e` preservado

El controlador `world/urbanismo/arquitectura_editor/controlador_arq.gd` mantiene intacto el contrato público introducido en 02E.1-C:

- **Métodos:** `activar(contexto)`, `desactivar()`, `esta_activo()`, `procesar_evento(evento) -> bool`, `cancelar_operacion()`, `exportar_estado() -> Dictionary`, `importar_estado(datos)`, `deshacer()`, `rehacer()`.
- **Señales:** `estado_cambiado()`, `construccion_confirmada(datos)`, `seleccion_cambiada(datos)`, `cancelacion_solicitada()`, `mensaje_estado(texto, nivel)`.
- **Módulos desacoplados adicionales (02E.2-C):**
  - `world/urbanismo/arquitectura_editor/terreno_mod_arq.gd` — capa reversible de terraformación reutilizable desde otros sistemas (parques, comercios, industrias).
  - `world/urbanismo/arquitectura_editor/registro_urbano_arq.gd` — generador de registros urbanos y cajas de colisión orientadas (`centro`, `eje`, `mitad`, `base`, `alto`).
  - `world/urbanismo/arquitectura_editor/integrador_mundo_arq.gd` — flujo `Casa propia`, `Mis planos`, selección en mundo y barra `Terraformar`.
  - `ui/02e_arquitectura/catalogo_miniaturas_arq.gd` — generador bajo demanda de miniaturas 3D isométricas e iconos sólidos reutilizables.

## 4. Recomendaciones de merge

1. **Integrar primero `feat/02e-a-ingenieria-vial`** si reestructura `ui/urbanismo.gd` u `obras.gd`.
2. **Al integrar `feat/02e-c-constructor-arquitectonico`:**
   - En `ui/urbanismo.gd`, conservar los dos bloques de `entrada()` (delegación cuando `integrador_arq.esta_activo_en_mundo()` y selección con clic en `modo == 0`), las dos tarjetas `Casa propia` / `Mis planos` dentro de `CASAS`, y el botón `Terraformar` en `SUELO`.
   - En `world/urbanismo/obras.gd`, ajustar si fuera necesario el radio de protección de calzada `smoothstep(3.5, 5.5, ciudad.mapa.distancias[k])` para alinearlo con los nuevos anchos de vereda V3 de Codex.
   - En `simulation/urbanismo/ciudad.gd`, `simulation/vehicles/conduccion.gd`, `scenes/main/rural.gd` y `core/persistence/mundo.gd`, los bloques son aditivos y pueden aplicarse sin efectos laterales sobre tráfico ni vías.
3. **Con Devin (`feat/02e-b-constructor-cierres`):** sin conflictos en archivos compartidos; los cierres perimetrales pueden consultar los puntos de conexión expuestos por `controlador_arq.gd` y la lista `ciudad.viviendas_personalizadas`.
4. **Tras el merge:** ejecutar `.\tools\Probar-02E-Arquitectura.ps1 -Modo Validar` y `.\tools\Validar-Proyecto.ps1` para comprobar la convivencia de los tres módulos.
