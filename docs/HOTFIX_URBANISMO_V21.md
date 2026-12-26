# UNSCRIPTED — Informe Final · Hotfix Urbanismo V2.1

Fecha: 2026-12-26
Entorno verificado: Godot `4.8.stable.official.6b1d9928d`, Vulkan `1.4.341` Forward+, `NVIDIA GeForce RTX 3050 Laptop GPU`, Windows PowerShell `5.1.26100.10248`, semilla de referencia `37127`, ventana `1280×720` (SubViewport interno `960×540`, calidad `1`).

---

## 1. Rama y commits generados

- **Rama base:** `feat/urbanismo-v2-antigravity` (`0296ef4`)
- **Rama propia:** `fix/urbanismo-v2-1-antigravity` (worktree aislado `UNSCRIPTED_Anti_V2`)
- **Commits de código y pruebas:**
  1. `9045b51` — `chore(urbanismo-v2.1): rama base, auditoria inicial y script de capturas v2.1`
  2. `55f69f2` — `fix(urbanismo-v2.1): P0-01 y P0-02 preview unica de senales, historial cronologico y aislamiento entre mundos`
  3. `957dc80` — `perf(urbanismo-v2.1): P0-04 y P0-05 cache seleccion via 0 con muestreo adaptativo y repintado incremental`
  4. `5c67d97` — `fix(urbanismo-v2.1): P1-03 accesos P10 sin lamina interior y P1-06 despeje permanente de vegetacion`
  5. `1749aa9` — `feat(urbanismo-v2.1): P1-07 y P1-08 desconexion de cables, variantes logicas y preview catenaria real`
  6. `11f3f98` — `fix(urbanismo-v2.1): P1-09 veredas y UI, P1-10 circulos suaves y P2-11 rotacion bidireccional`
  7. `5a8e45a` — `fix(urbanismo-v2.1): corregir vertice duplicado en veredas sin franja verde`
- **Commit de cierre documental:** registrado inmediatamente después de este informe.

---

## 2. Causa raíz confirmada de cada error

|ID|Prioridad|Causa raíz confirmada|
|---|---|---|
|P0-01|P0|`_prever_extra()` en `ui/urbanismo.gd` creaba una nueva instancia `senaletica.crear_preview(raw)` y la agregaba a `grupo` en cada movimiento del cursor sin liberar la referencia previa (`delta=59` nodos huérfanos en 60 movimientos).|
|P0-02|P0|En `ui/urbanismo.gd`, `confirmar()` omitía `_registrar_hist_extra()` al colocar `sig_`/`ctrl_`; además `senaletica.gd`, `veredas.gd`, `mobiliario.gd` y `demarcaciones.gd` invalidaban caché solo por `ciudad.revision` (dos ciudades nuevas comparten el mismo entero de revisión), y `reiniciar()` no limpiaba capas ni trazos de terreno.|
|P1-03|P1|`_actualizar_camino_obra()` en `ui/urbanismo.gd` y `obras.gd` iteraban `Ciudad.plazas_edificio()` para `P10`, que devuelve las 6 plazas **interiores** (`ly=-4.2`), generando una lámina gris superpuesta que tapaba líneas, caseta e isletas.|
|P0-04|P0|`_process()` reconstruía `marcas.mesh` en cada fotograma mientras una vía seguía seleccionada, invocando `dibujar_via()` con muestreo fijo de ~1 m a lo largo de la vía 0 (1062 m).|
|P0-05|P0|`_pintar_suelo_trazo()` ejecutaba `aplicar_trazo_pavimento()` (subida GPU inmediata) y además `ciudad.pintar_pavimento()` emitía `detalle_modificado`, lo que disparaba `refrescar_capas_urbanas()` y `actualizar_pavimentos()` re-rasterizando **todos** los trazos desde cero con segunda subida GPU.|
|P1-06|P1|Pintar pavimento únicamente ocultaba la vegetación mediante `exclusion_pav` ligada al trazado visual; al borrar la pintura reaparecían los árboles y pastos naturales.|
|P1-07|P1|`desconectar(cable_id)` existía en `red_electrica.gd` pero no estaba expuesta en la UI ni bloqueaba la reconexión automática de tramos eliminados manualmente; además faltaban metadatos lógicos de variantes para compatibilidad con futuros modelos.|
|P1-08|P1|Al activar `Conectar cable` permanecía visible `fantasma_extra` (el poste) y no existía una previsualización catenaria única reutilizable entre anclajes reales.|
|P1-09|P1|`veredas.gd` compartía `arquitectura.gdshader` (con oscurecimiento por `local.y` y sin coordenadas XZ consistentes), tenía winding inconsistente entre costados, un vértice duplicado en la rama sin franja verde (`puntos_out[i + 1]` repetido en lugar de `puntos_in[i + 1]`, provocando diente de sierra), solapamiento con la franja 2D legacy de `obras.gd` y opciones poco accesibles en UI.|
|P1-10|P1|Anillos de previsualización construidos con loops fijos de 12/16/24/32/48 segmentos `linea()` desconectados, `suelo.gdshader` con transición dura y discos circulares de `P06`/`P09` de baja subdivisión.|
|P2-11|P2|`KEY_R` rotaba únicamente en sentido positivo (`+15°` o `+5°` con Mayús), sin opción de giro inverso.|

---

## 3. Archivos modificados

**Código y shaders (22 archivos incluyendo pruebas y `SHADER_LIBRARY.md`):**
- `ui/urbanismo.gd`
- `ui/herramientas.gd`
- `ui/opciones.gd`
- `world/urbanismo/veredas.gd`
- `world/urbanismo/obras.gd`
- `world/urbanismo/arquitectura.gd`
- `world/urbanismo/senaletica.gd`
- `world/urbanismo/mobiliario.gd`
- `world/urbanismo/demarcaciones.gd`
- `world/urbanismo/red_electrica_visual.gd`
- `world/terrain/superficie.gd`
- `world/vegetation/bosque.gd`
- `simulation/infrastructure/red_electrica.gd`
- `rendering/shaders/vereda.gdshader` (nuevo)
- `rendering/shaders/suelo.gdshader`
- `docs/SHADER_LIBRARY.md`

**Pruebas específicas V2.1:**
- `tests/urbanismo_v21/capturas_v21.gd`
- `tests/urbanismo_v21/test_p0_senales_historial_mundos.gd`
- `tests/urbanismo_v21/test_p0_rendimiento_via0_y_pintura.gd`
- `tests/urbanismo_v21/test_p1_p10_y_vegetacion.gd`
- `tests/urbanismo_v21/test_p1_cables_y_preview.gd`
- `tests/urbanismo_v21/test_p1_p2_veredas_circulos_rotacion.gd`

**Archivos reservados a Codex modificados:** **0** (comprobado con `git diff --name-only 0296ef4..HEAD`).
**Laboratorio de Claude:** sin tocar.
**Preexistentes `.uid` no rastreados ni `captures/`:** excluidos del control de versiones.

---

## 4. Solución aplicada por defecto

- **P0-01:** Helpers `_limpiar_fantasma_extra()` y `_asegurar_fantasma_extra()` que reutilizan un único nodo etiquetado con `_preview_extra`; guarda `not e.is_echo()` en clic; limpieza garantizada al cancelar, cambiar herramienta, abrir menús o reiniciar mundo.
- **P0-02:** Hitbox orientado para `resalto`, registro cronológico estricto (`ciudad_len`, `texto` en señales, `datos_antes`/`datos_despues` en controles), limpieza de `_hist_extra_redo` en mutaciones de ciudad, invalidación de caché mediante `ciudad.get_instance_id()` + `limpiar()` en `senaletica.gd`, `veredas.gd`, `mobiliario.gd` y `demarcaciones.gd`, y purga completa en `reiniciar()`.
- **P1-03:** Rama explícita para `P10` en `_actualizar_camino_obra()` y `obras.gd` que proyecta únicamente las dos rampas exteriores frontales (`lx=±5.6, z_local=6.92`) y la franja peatonal (`lx=8.1`), con guarda de producto punto (`dir_10.dot(dir_frente_10) > 0.15`) y faldón de cimentación bajo `_gen_p10()`.
- **P0-04:** Caché `_sel_mesh_clave` / `_dem_hover_clave`, muestreo adaptativo por curvatura y pendiente en `dibujar_via()`, espaciado proporcional de flechas por carril (`maxf(17.0, largo_v / 42.0)`) y opción `Inspeccionar` para `via 0`.
- **P0-05:** Subida GPU diferida (`_pav_tex_sucia`, `subir_pav_si_sucio()`), escritura limpia de material (`w_byte >= 96 or w_byte >= prev_byte`), tope `MAX_TRAZOS_ACTIVOS := 256` y `sincronizar_revision(rev)` para no reconstruir capas urbanas ajenas al pintar terreno.
- **P1-06:** `exclusion_despeje`, `limpiar_despeje()`, `aplicar_despeje()` y consulta espacial local `seleccionar_en_trazo()` (regiones 32×32 m) en `bosque.gd`. Pintar registra árboles naturales en `ciudad.talados` y maleza en `exclusion_despeje`, agrupado en la operación de deshacer `"pintura"`; el borrador de pavimento no restaura vegetación; árboles urbanos manuales quedan protegidos.
- **P1-07:** `pares_bloqueados` (serializado v2 en `exportar()`/`importar()`), `desconectar(cable_id, manual := true)` que bloquea autoreconexión, `conectar()` manual que desbloquea, metadatos lógicos de variantes (`VARIANTES_BASE`, `configuracion_variante()`, `puntos_anclaje_mundo()`), `buscar_cable_cerca()` y botón `Desconectar cable` con resaltado, cancelación y `Ctrl+Z`/`Ctrl+Y`.
- **P1-08:** Al entrar en `Conectar cable` se oculta inmediatamente cualquier poste fantasma; una única malla `_preview_cable_mesh` reutilizable comparte `RedElectricaVisual.construir_malla_catenaria()` con anclajes reales, curvatura catenaria y validación verde/roja con motivo de rechazo.
- **P1-09:** Nuevo shader `rendering/shaders/vereda.gdshader` con coordenadas mundiales XZ y 7 familias en `COLOR.a` (hormigón, adoquín, baldosa chilena, tierra compactada, solera, rampa, franja verde). Winding coherente `_cara_orientada()` en ambos lados, muestreo adaptativo, esquinas redondeadas (6 segmentos), eliminación de franja 2D duplicada en `obras.gd`, corrección del vértice duplicado `puntos_out[i + 1]` → `puntos_in[i + 1]`, y UI accesible tanto en `VÍAS` (para calles nuevas) como desde `Veredas` al seleccionar una calle existente con previsualización 3D en vivo.
- **P1-10:** Nuevo helper `_circulo_suave()` (anillo continuo cerrado con muestreo adaptativo `24..96` segmentos según radio) reemplazando todos los loops fijos de círculos en `ui/urbanismo.gd`; transición `smoothstep(0.36, 0.64, peso_pav)` en `suelo.gdshader` con `feather = lerpf(2.0, 0.62, dureza)`; fuente `P06` elevada de 12 → 20 lados y rosetón `P09` de 10 → 16 lados.
- **P2-11:** `KEY_R` gira `+15°` y `Shift + KEY_R` gira `-15°` en todos los modos compatibles (edificios, parcelas, tráfico, mobiliario y pincel de suelo), sin conflictos de entrada; tooltips y ayudas actualizados en `ui/urbanismo.gd`, `ui/herramientas.gd` y `ui/opciones.gd`.

---

## 5. Tabla de pruebas

|Prueba|Modo|Resultado|Notas clave|
|---|---|---|---|
|`tests/urbanismo_v21/test_p0_senales_historial_mundos.gd`|Headless|**APROBADA**|`TEST_P0_SENALES_HISTORIAL_OK` (300 movs → 0 señales, <=1 preview; 100 señales + resalto + Ctrl+Z/Y; orden cronológico; 10 mundos aislados).|
|`tests/urbanismo_v21/test_p0_rendimiento_via0_y_pintura.gd`|Vulkan Forward+|**APROBADA**|`TEST_P0_PERF_OK graf=true` (`sin_sel` 124,6 FPS vs `via_0` 143,9 FPS; 100 repintados avg 5,33 ms; arrastre 300 muestras avg 0,70 ms).|
|`tests/urbanismo_v21/test_p1_p10_y_vegetacion.gd`|Headless|**APROBADA**|`TEST_P1_P10_VEG_OK` (4 orientaciones/pendientes, 6 plazas intactas, despeje permanente, borrador no restaura, Ctrl+Z restaura).|
|`tests/urbanismo_v21/test_p1_cables_y_preview.gd`|Headless|**APROBADA**|`TEST_P1_CABLES_OK` (variantes lógicas, desconexión manual sin autoreconexión, sin poste fantasma, catenaria real, Ctrl+Z/Y).|
|`tests/urbanismo_v21/test_p1_p2_veredas_circulos_rotacion.gd`|Headless|**APROBADA**|`TEST_P1_P2_VEREDAS_CIRCULOS_ROT_OK nodos_vereda=4` (normales superiores válidas en ambos costados, 4 materiales, UI/preview, `_circulo_suave`, `R`/`Shift+R`).|
|`tests/red_electrica_v2.gd`|Headless|**APROBADA**|`RED_ELECTRICA_V2_OK`.|
|`tests/regresion_hotfix_v2.gd`|Headless|**APROBADA**|`REGRESION_HOTFIX_V2_OK postes_arrastre=2` (`superficie_400=4,36 ms`, `cache=0,034 ms`, `trazo=1,15 ms`, `colocar_mob=0,51 ms`, `quitar_mob=0,05 ms`).|
|`tests/urbanismo_integral_escenarios.gd`|Headless|**APROBADA**|`URBANISMO_INTEGRAL_OK` (110 viviendas, cebras 4, angostas 0, persistencia ok).|
|`tests/urbanismo_v21/capturas_v21.gd -- --fase=despues`|Vulkan Forward+|**APROBADA**|`CAPTURAS_V21_OK fase=despues` (8 PNG 1280×720 inspeccionados).|
|`.\tools\Diagnostico.ps1`|Sistema|**APROBADA**|Godot 4.8.stable, Python 3.11.9, Node 20.20.0, PowerShell 5.1.|
|`.\tools\Validar-Proyecto.ps1 -Grafica`|Vulkan Forward+|**APROBADA**|`Importacion OK`, `SCRIPTS 171 FALLOS 0`, `RURAL_TEST_OK`, `VALIDACION_OK`.|
|Pruebas manuales interactivas del usuario (arrastre 60 s, 10 mundos en UI real, hardware destino)|Manual|**PENDIENTE**|Ver lista de comprobación en la sección 11.|

---

## 6. Rendimiento antes y después

Medición en **Vulkan 1.4.341 Forward+**, `NVIDIA GeForce RTX 3050 Laptop GPU`, semilla `37127`, `1280×720`:

|Escenario|Antes|Después|Resultado|
|---|---|---|---|
|P0-01 · 60 movs con señal/resalto|`delta=59` nodos huérfanos|`delta=1` nodo reutilizable, `sen_fin=0`|-98,3 % nodos|
|P0-04 · Selección vía 0 (reporte usuario)|23 FPS · 43,18 ms · 6734 draws|Ver fila siguiente (comparativa en escena equivalente)|Resuelto|
|P0-04 · `sin_sel` (`test_p0_rendimiento_via0_y_pintura.gd`)|—|124,6 FPS · 8,03 ms · 623 draws|Referencia|
|P0-04 · `calle_corta` (`test_p0_rendimiento_via0_y_pintura.gd`)|—|136,3 FPS · 7,34 ms · 624 draws|Sin caída|
|P0-04 · `calle_larga` (`test_p0_rendimiento_via0_y_pintura.gd`)|—|145,3 FPS · 6,88 ms · 623 draws|Sin caída|
|P0-04 · `via_0` (`test_p0_rendimiento_via0_y_pintura.gd`)|—|143,9 FPS · 6,95 ms · 622 draws · 258,0 MB|**0 % caída** (objetivo <10 %)|
|P0-04 · `capturas_v21.gd` (`sin_sel` vs `via_0`)|Editor cerrado en `antes`|100,0 FPS (10,00 ms) vs 111,3 FPS (8,99 ms)|Sin caída|
|P0-05 · 100 repintados sobre misma zona|Congelamiento|avg `5,33 ms` · max `71,58 ms` · `trazos_cap=100`|Fluido|
|P0-05 · Arrastre continuo 300 muestras|Congelamiento|total `211,26 ms` · avg `0,70 ms` · 261,3 MB|Fluido|

---

## 7. Capturas comparativas

Guardadas localmente (excluidas de Git) en `captures/urbanismo_v21/antes/` y `captures/urbanismo_v21/despues/` (`1280×720`, semilla `37127`, Vulkan Forward+):

1. `01_p01_senales_cursor.png` — Sin acumulación de fantasmas (`delta=1`, `sen_fin=0`) y veredas continuas sin diente de sierra.
2. `02_p03_p10_plano.png` — `P10` completamente visible en el interior (6 plazas, topes, plaza inclusiva, flechas, caseta, barrera) con únicamente 2 rampas exteriores y franja peatonal.
3. `03_p03_p10_pendiente.png` — `P10` en pendiente con rampas frontales limpias y sin lámina interior.
4. `04_p04_via0_sel.png` — Selección de vía 0 estable y sin caída de rendimiento.
5. `05_p09_veredas_curva_y_cruce.png` — Curva y cruce con veredas uniformes en ambos lados, soleras y sin triángulos alternos ni z-fighting.
6. `06_p10_circulos_pintura.png` — Pintura circular `hormigón` (8 m) y `adoquín` (3 m) con bordes suaves redondeados acordes al pixel art.
7. `07_p08_cable_preview.png` — Modo `Conectar cable` sin poste fantasma, catenaria real entre postes y botón `Desconectar cable` visible.
8. `08_p09_ui_veredas.png` — Subbarra de `Veredas` visible en calle seleccionada (`Ambos`, `Izq.`, `Der.`, `Sin vereda`, `1.5/2.0/2.5 m`, `Hormigón`, `Adoquín`, `Baldosa`, `Tierra`, `Aplicar vereda`, `Cancelar`) y previsualización 3D en vivo en baldosa.

*(Nota: la captura `antes/` dejó el editor cerrado en `04/07/08` por doble llamada a `ed.cancelar()`; corregido en `capturas_v21.gd` para `despues/`. Además, en el segundo disparo de `despues/`, el toast superior `Esc · Continuar última partida` corresponde a una partida previa local del entorno.)*

---

## 8. Compatibilidad con partidas anteriores

- **`red_electrica.gd` (`exportar`/`importar` v2):** mantiene lectura de serializaciones previas sin `pares_bloqueados` ni `variante`/`anclajes_locales`, asignando valores por defecto seguros (`"variante": "base"`, `"pares_bloqueados": []`).
- **Pintura de suelo (`superficie.gd`):** conserva soporte para el diccionario legacy de celdas además del buffer vectorial incremental de hasta 256 trazos activos.
- **Veredas (`acera_cfg`):** si una vía guardada no incluye `"material"`, `veredas.gd` asume `"hormigon"` de forma segura.
- **Señales y vegetación:** no se eliminan señales legítimas de partidas guardadas; `exclusion_despeje` se limpia al cambiar de mundo y es compatible con `ciudad.talados`.

---

## 9. Posibles conflictos de integración con Codex

No se modificó ningún archivo reservado a Codex. Para completar la persistencia total entre sesiones en la futura integración, se recomiendan estos contratos puntuales en los archivos de Codex:

1. **`simulation/urbanismo/ciudad.gd` (`configurar_acera()`):** actualmente reconstruye `v.acera_cfg` conservando solo `lado`, `ancho` y `franja_verde`. Añadir preservación de `material` (por defecto `"hormigon"`):
   `material=str(cfg.get("material", v.get("acera_cfg", {}).get("material", "hormigon")))`
2. **`core/persistence/mundo.gd`:** persistir los nuevos campos opcionales de `red_electrica` (`pares_bloqueados`, `variante`, `anclajes_locales`, `meta`) y `bosque.exclusion_despeje` cuando se integre el grafo eléctrico definitivo y el despeje de maleza entre sesiones.
3. **Curvas vehiculares (fuera de alcance):** cualquier defecto de suavidad en trayectorias de conducción queda fuera de esta rama y corresponde a Codex.

---

## 10. Comando PowerShell exacto para abrir y probar esta versión

```powershell
Set-Location C:\Users\eduar\Documents\UNSCRIPTED_Anti_V2
git status --short
.\tools\Iniciar-Unscripted.ps1
```

*(Si se desea verificar primero en otra carpeta o clonar la rama: `git fetch origin; git checkout fix/urbanismo-v2-1-antigravity`.)*

---

## 11. Lista de comprobaciones manuales para el usuario

1. **TRÁFICO (P0-01 y P0-02):** selecciona `Máx 30` y `Resalto`, mueve el cursor 60 s sobre calles sin hacer clic (debe verse máximo 1 fantasma y crearse 0 objetos). Coloca varias señales, bórralas desde `ELEGIR` y `DEMOLER`, alterna `Ctrl+Z` y `Ctrl+Y`, guarda y crea un mundo nuevo confirmando que no se filtran objetos.
2. **Estacionamiento P10 (P1-03):** coloca `P10` en plano y en pendiente (distintas orientaciones). Verifica que no aparece ninguna lámina gris interior y que las 6 plazas, flechas, caseta y 2 rampas frontales quedan limpias.
3. **Rendimiento vía 0 (P0-04):** selecciona la carretera principal (`vía 0`) durante 1 minuto con tráfico activo y comprueba que los FPS se mantienen estables.
4. **Pintura y vegetación (P0-05 y P1-06):** repinta la misma zona alternando césped, tierra, hormigón, adoquín, asfalto y borrador; confirma fluidez. Pinta sobre arbustos/árboles naturales, borra la pintura y verifica que no reaparecen; luego usa `Ctrl+Z` sobre la pincelada original y comprueba que se restauran.
5. **Cables y desconexión (P1-07 y P1-08):** en `URBANO`, pulsa `Conectar cable` y verifica que no aparece poste fantasma sino una catenaria real desde el origen. Usa `Desconectar cable` sobre un tramo y confirma que no se reconecta solo al refrescar y que `Ctrl+Z`/`Ctrl+Y` funcionan.
6. **Veredas y UI (P1-09):** revisa la barra de `Veredas` dentro de `VÍAS` y selecciona una calle existente pulsando `Veredas` para probar `Ambos/Izq./Der./Sin vereda`, ancho `1.5/2.0/2.5 m` y los 4 materiales con previsualización 3D en vivo.
7. **Círculos y rotación (P1-10 y P2-11):** prueba pinceles circulares de varios tamaños y comprueba bordes redondeados; prueba `R` (`+15°`) y `Mayús + R` (`-15°`) en edificios, mobiliario, señales y pincel cuadrado.
