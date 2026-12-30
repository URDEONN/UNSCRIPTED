# UNSCRIPTED — Sprint 02E.1-C · Builder V2

Reconstrucción funcional, geométrica y de experiencia de usuario del constructor arquitectónico de viviendas personalizadas sobre la rama `feat/02e-c-constructor-arquitectonico`.

## 1. Continuidad Git y aislamiento

- **Worktree:** `C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura`
- **Rama:** `feat/02e-c-constructor-arquitectonico`
- **Base remota confirmada (`origin/integration/02d-general`):** `948da87c5f7ba1b803e2e8f376acbb35a3435336`
- **Historial previo (Sprint 02E-C):**
  - `96a6ebf` — Fase C1: parcelas, cimientos, paredes, suelos y base del constructor 02E-C
  - `cfab2e6` — Fase C2: detección de habitaciones, puertas funcionales y ventanas reales
  - `d5c702b` — Fase C3: multi-planta, escaleras con hueco real y techumbres
  - `febf2bb` — Fase C4: patios, elementos exteriores y acabados residenciales chilenos
  - `0ceb992` — Fase C5: planos, miniaturas 3D, 5 demos, lanzador, evidencia y docs 02E-C
- **Respaldo previo de datos del usuario:** los 14 archivos reales de `%APPDATA%\Godot\app_userdata\UNSCRIPTED\02e_arquitectura` (incluyendo `mi_vivienda.plano.json` y `mi_vivienda.png`) se respaldaron en `%APPDATA%\Godot\app_userdata\UNSCRIPTED\02e_arquitectura_backup_pre_02e1` (14 archivos intactos).
- **Aislamiento de pruebas:** todas las pruebas, capturas y benchmarks configuran `Persistencia.dir_base_override = "user://02e_arquitectura_tests"` para no tocar los planos personales del usuario.
- **Límites respetados:** sin modificaciones a `project.godot`, `rural.gd`, `bosque.gd`, barra/interfaz principal, `arquitectura.gd`, `world/urbanismo/cierres/` ni `world/urbanismo/herramientas/`. Sin `push`, `merge`, `reset --hard` ni `clean -fd`.

## 2. Causas raíz identificadas y correcciones aplicadas

| Reporte manual del usuario | Causa raíz verificada | Solución implementada |
|---|---|---|
| 1. Construcción tosca | Interacción basada únicamente en clics rígidos sin arrastre fluido ni manejadores 3D | Umbral de arrastre (6 px) para muros rectos, manejadores 3D (`pared_a`, `pared_b`, `pared_m`, `hab_n/s/e/o`, `abertura`, `vertice_parcela`), `mover_pared()`, `ajustar_propiedades_pared()` y snapping configurable (`0.25`, `0.50`, `1.00`, Libre) |
| 2. Suelos/triángulos fuera de la vivienda | `geometria_arq.gd` invocaba `Topo.envolvente_planta()` (`convex_hull`) para cimientos y losas, rellenando huecos cóncavos y espacios entre alas | Reemplazado por `Topo.huella_real_planta(p0, false)` (unión exacta de polígonos de habitaciones interiores vía `Geometry2D.merge_polygons`, sin `convex_hull`), filtrado de ciclos con vértices repetidos en forma de «8» y zócalo de hormigón/piedra ajustado a la huella real |
| 3. Superposición/acumulación de suelos | `pl["suelos"]` apilaba polígonos manuales (`y+0.01`) sobre suelos automáticos de habitación (`y+0.005`) | Separación explícita: losa estructural (`y-0.008`) y partición única no solapada `pl["acabados_suelo"]` (`y+0.004`). 5 modos (`Habitación completa`, `Pincel por área`, `Rectángulo recortado`, `Polígono recortado`, `Restaurar defecto`). Tras 50 pintados alternados: `acabados=1`, `dups_coplanares=0` |
| 4. Habitaciones sin función diferenciada | Solo detectaba recintos pasivamente | Modos `Crear` (`crear_rect`, `crear_cuadrado`, `poligono`) con reutilización automática de paredes compartidas y `Editar` (mover, ampliar por borde, duplicar, rotar 90°, dividir, fusionar, marcar `patio_interior`, eliminar y asignar categoría NPC) |
| 5. Errores en puertas | Proyección con snap impedía colocarlas con precisión sobre muros; faltaba previsualización de arco e inspección | Proyección cruda del cursor sobre el muro, arco de apertura en preview, umbral/relieve/manillas bilaterales, apertura/cierre, inversión de sentido, desplazamiento y eliminación que restaura el muro sólido (`8 -> 6` colisiones) |
| 6. Parcelas fuera de lugar | `PARCELA` figuraba como categoría principal permanente dentro del editor de vivienda | Retirada de la barra principal. En modo aislado usa área virtual (edición movida a `CIMIENTOS`); en `Modo Mundo` la selección de solares reales vive en un selector previo separado |
| 7. Edición de parcelas defectuosa | Faltaban manejadores de vértices arrastrables | Añadido manejo `vertice_parcela` y validación de autointersecciones |
| 8. En `-Modo Mundo` solo funcionaba preview | `controlador` residía dentro de `barrio_escena.mundo` (`SubViewport`), que no recibe `_unhandled_input` del viewport raíz | Añadido `EnrutadorEntrada02E` como último hijo de `ConstructorEnMundo` con `entrada_gestionada = true`, `confirmar_vivienda()` materializando nodos definitivos, persistencia en `mundo_viviendas.json`, despeje reversible de vegetación usando la API pública `bosque.aplicar_despeje()` y reapertura para edición |
| 9. Construcción plana en editor | Falta de perfiles de iluminación/SSAO y detalle arquitectónico | Selector `Modo Edición` vs `Vista Realista` (Día / Atardecer / Noche) con ACES, SSAO en Forward+, canaletas y bajadas de agua, bases de hormigón/vigas en porches y cobertizos, jardineras con follaje por capas |

### Defectos detectados y corregidos durante la inspección visual Forward+

1. **Techo compuesto en L (`08_techo_compuesto_alas_L.png`):** `_construir_techo()` en `geometria_arq.gd` sobrescribía el polígono de cada ala con `Topo.envolvente_planta(pl)` cuando `automatico == true`. Se corrigió para respetar el polígono de cada ala (solo recurre a la envolvente si el polígono está vacío).
2. **LOD prematuro en cámara ortográfica (`17_mundo_cabana_confirmada.png`):** en `Barrio02B`, la cámara ortográfica se sitúa a más de 90 m del foco incluso en zoom cercano, activando `LOD1` y ocultando porche, cobertizo, sendero y aberturas. Se ajustó `LOD0` hasta `260 m` y `LOD1` desde `240 m` en `controlador_arq.gd`.
3. **Solapamientos de UI en `Barrio02B` (`16` y `18`):** se bajó `_panel_selector` bajo la barra superior del juego (`offset_top = 64`) y se conectó `panel.visibility_changed` para ocultar `_btn_abrir` (`Builder V2`) mientras el editor está abierto.
4. **Niebla de día sobre noche/atardecer (`14` y `15`):** se configuraron `fog_light_color`, `fog_density` y `fog_aerial_perspective = 0.0` por horario en `laboratorio_arquitectura.gd`.

## 3. Contrato público compartido (`arquitectura_editor_02e`)

Implementado en `world/urbanismo/arquitectura_editor/controlador_arq.gd`:

- **Métodos públicos:** `activar(contexto)`, `desactivar()`, `esta_activo()`, `procesar_evento(evento) -> bool`, `cancelar_operacion()`, `exportar_estado() -> Dictionary`, `importar_estado(datos)`, `deshacer()`, `rehacer()`.
- **Señales:** `estado_cambiado()`, `construccion_confirmada(datos)`, `seleccion_cambiada(datos)`, `cancelacion_solicitada()`, `mensaje_estado(texto, nivel)`.
- **Claves aceptadas en `contexto`:** `"mundo"`, `"camara"`, `"terreno"`, `"interfaz"`, `"gestor_herramientas"`, `"proyectar_cursor"`, `"altura_terreno"`, `"proveedor_parcelas"`, `"proveedor_accesos"`, `"entrada_gestionada"`, `"bosque"`.
- **Consultas públicas:** límites globales de parcela, polígono global de vivienda, entradas peatonales y vehiculares, puertas exteriores, habitaciones, plantas, escaleras, conexiones entre plantas, superficie construida, puntos de conexión de cierres y manifiesto NPC.
- **Formato:** metros, `Vector3`, eje Y vertical, coordenadas globales para intercambio y locales para planos, serialización JSON versionada en `user://02e_arquitectura/`.

## 4. Validación ejecutada

- `.\tools\Validar-Proyecto.ps1`:
  - `Importacion OK`
  - `SCRIPTS 241 FALLOS 0`
  - `RURAL_TEST_OK`
  - `VALIDACION_OK`
- `.\tools\Probar-02E-Arquitectura.ps1 -Modo Interaccion`:
  - **PRUEBA 01** (casa básica con eventos reales de cursor): `4 muros, 1 hab`, suelo automático en `acabados_suelo`, 1 puerta + 2 ventanas, techo y guardado -> OK.
  - **PRUEBA 02** (habitaciones contiguas, pared compartida, ampliar por borde, fusionar): `7 paredes sin duplicar`, `30.0 -> 39.0 m²` -> OK.
  - **PRUEBA 03** (regresión planta irregular U + extensión + 50 pintados): `0` triángulos de suelo fuera, `0` de cimiento fuera, área exacta `122.0 m²`, tras 50 pintados `acabados=1`, `dups_coplanares=0` -> OK.
  - **PRUEBA 04** (puertas colocar/mover/invertir/abrir-cerrar/eliminar): pared restaurada (`8 -> 6` colisiones) -> OK.
  - **PRUEBA 05** (dos pisos + escalera + techo compuesto en L): `2` alas -> OK.
  - **PRUEBA 06** (mundo real `Barrio02B`, confirmar, cerrar, reabrir y persistencia en proceso 2): `TEST_INTERACCION_PROC2_FIN fallos=0` -> OK.
  - **PRUEBA 07** (dos copias independientes de plano, una rotada 90°): editar copia 1 no altera copia 2 -> OK.
  - **PRUEBA 08** (guarda de UI, `Ctrl+Z` vía `procesar_evento`, liberación al desactivar) -> OK.
- `.\tools\Probar-02E-Arquitectura.ps1 -Modo Validar`: `C1`, `C2`, `C3`, `C4`, `C5`, `test_interaccion_v2` y persistencia entre procesos (`C5 + V2`) -> `VALIDACION_02E_1_C_OK`.

## 5. Rendimiento real (Vulkan Forward+ · 1920×1080)

Equipo medido: `NVIDIA GeForce RTX 3050 Laptop GPU` · Godot `4.8-stable (official)` · `forward_plus` · `1920x1080` · VSync desactivado · 30 cuadros calentamiento / 90 muestras. Fuente: `captures/02e_1_arquitectura/benchmark_02e_1_c.json`.

### Tiempos de operación

| Operación | Tiempo (ms) |
|---|---:|
| Apertura del constructor (laboratorio) | 318.91 |
| Recálculo de habitaciones | 1.65 |
| Actualización de previsualización (promedio) | 0.10 |
| Mover pared conectada | 7.97 |
| Pintar suelo de habitación | 8.42 |
| Generar techo compuesto | 2.80 |
| Instanciar copia de plano | 2.53 |

### Escenarios de renderizado (1920×1080)

| Escenario | FPS | 1% low | Frame avg (ms) | Draw calls | Primitivas | Mem. estática (MB) | Gen (ms) |
|---|---:|---:|---:|---:|---:|---:|---:|
| 1 vivienda en edición (aislado) | 323.9 | 150.1 | 3.09 | 8 | 8 518 | 148.6 | 16.62 |
| 10 viviendas finalizadas (aislado) | 401.3 | 154.6 | 2.49 | 25 | 38 440 | 150.4 | 79.69 |
| 50 viviendas finalizadas (aislado) | 344.0 | 159.1 | 2.91 | 81 | 124 404 | 156.8 | 402.29 |
| 100 viviendas finalizadas (aislado) | 266.6 | 146.1 | 3.75 | 138 | 201 492 | 165.8 | 858.50 |
| `Barrio02B` real (base) | 223.0 | 109.8 | 4.48 | 896 | 1 408 444 | 313.2 | — |
| `Barrio02B` real + cabaña confirmada | 223.3 | 161.3 | 4.48 | 903 | 1 367 960 | 315.3 | — |

## 6. Evidencia visual (`captures/02e_1_arquitectura/`)

Galería HTML offline autónoma en Base64: `captures/02e_1_arquitectura/galeria_02e_1_c.html` (18 capturas PNG verificadas, `12 520 180` bytes).

- `01_suelo_irregular_u_ext.png` — Planta irregular en U + extensión frontal sin triángulos exteriores.
- `02_debug_triangulacion.png` — Capa técnica de depuración geométrica (contornos y triangulación).
- `03_suelos_50_pintados.png` — Resultado tras 50 pintados y rectángulo cerámico recortado.
- `04_habitaciones_edicion.png` — Habitaciones contiguas compartiendo muro con manejadores de borde.
- `05_paredes_handles.png` — Pared seleccionada con manejadores e inspector contextual.
- `06_puertas_abierta_diagonal.png` — Puerta abierta en vano real y puerta en muro diagonal.
- `07_dos_pisos_escalera.png` — Segundo piso con hueco real de escalera.
- `08_techo_compuesto_alas_L.png` — Cubierta a dos aguas dividida en 2 alas sobre planta en L.
- `09_ui_v2_1280x720.png`, `10_ui_v2_1600x900.png`, `11_ui_v2_1920x1080.png` — Interfaz Builder V2 verificada en 3 resoluciones.
- `12_cabana_modo_edicion.png`, `13_cabana_realista_dia.png`, `14_cabana_realista_atardecer.png`, `15_cabana_realista_noche.png` — Comparativa de la cabaña de madera/zinc bajo Edición y Vista Realista.
- `16_mundo_selector_parcelas.png`, `17_mundo_cabana_confirmada.png`, `18_mundo_reapertura_edicion.png` — Flujo completo dentro de `Barrio02B` real.

## 7. Limitaciones reales conocidas

- Al colocar una cabaña con jardín rectangular amplio sobre un solar junto a una vía curva en `Barrio02B` (como `(70, 11)`), la esquina del césped del exterior puede sobrepasar ligeramente el borde de la calzada curva si no se recorta al polígono real del solar.
- Las sombras direccionales en el laboratorio muestran un leve diente de sierra en muros muy delgados cuando el sol está inclinado y se observa en zoom cercano; el sombreado en `Barrio02B` no presenta este artefacto.
- El `LOD1` exterior simplificado sigue omitiendo porches/cobertizos para reducir primitivas a gran distancia (`>= 240 m`); en vista cercana y media siempre se renderiza `LOD0` completo.
- El plano personal antiguo `mi_vivienda.plano.json` creado antes de 02E.1-C está vacío (`0` paredes) y se conserva sin alterar en `user://02e_arquitectura/planos/`.
- La integración al gestor central de herramientas de Codex (`gestor_herramientas`) queda preparada por contrato (`entrada_gestionada` + `procesar_evento`), pendiente de la fusión de las ramas 02E.

## 8. Comandos PowerShell 5.1 exactos

```powershell
Set-Location "C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura"

# 1. Constructor en Barrio02B real (selector de parcelas y confirmacion)
.\tools\Probar-02E-Arquitectura.ps1 -Modo Mundo

# 2. Laboratorio aislado con area virtual lista para construir
.\tools\Probar-02E-Arquitectura.ps1 -Modo Parcela

# 3. Las 5 viviendas de demostracion editables
.\tools\Probar-02E-Arquitectura.ps1 -Modo Demos

# 4. Abrir un plano personalizado
.\tools\Probar-02E-Arquitectura.ps1 -Modo Plano -Plano "user://02e_arquitectura/planos/casa_04_-_cabana_rural.plano.json"

# 5. Ejecutar las 8 pruebas reales de interaccion Builder V2
.\tools\Probar-02E-Arquitectura.ps1 -Modo Interaccion

# 6. Ejecutar validacion completa (C1-C5 + V2 + persistencia entre procesos)
.\tools\Probar-02E-Arquitectura.ps1 -Modo Validar
```
