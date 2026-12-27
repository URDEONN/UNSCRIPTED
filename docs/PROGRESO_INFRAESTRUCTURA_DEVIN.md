# Progreso — Biblioteca de Infraestructura Procedural (Devin)

> Archivo de continuidad. Piloto D1 + catálogo D2.

## Estado actual

- **Etapa:** **D3 completa** — auditoría visual, reparación geométrica de los 40 modelos, optimización LOD (-46.9% / -62.4%), validación estricta (0 fallos, 0 advertencias, `ISLAS = 1`), demo urbana día/noche, galería offline comparativa D2/D3, benchmark real Vulkan Forward+ sin VSync y paquete `UNSCRIPTED_Infraestructura_D3.zip`.
- **Rama D3:** `fix/infraestructura-d3-antigravity` (sin merge ni push).
- **Worktree:** `C:\Users\eduar\Documents\UNSCRIPTED_Devin_Infraestructura`
- **Base D2:** `feat/infraestructura-procedural-devin` (`576a0ef`).
- **Informe completo D3:** `docs/INFORME_INFRAESTRUCTURA_D3.md` y `docs/REFERENCIAS_INFRAESTRUCTURA_D3.md`.
- **Galería D3:** `captures/infraestructura/d3/galeria.html` (conservando `captures/infraestructura/d2/` intacto).

## Catálogo D2 — 40 modelos

| Categoría | Cantidad | IDs |
|---|---:|---|
| Postes eléctricos | 6 | poste_hormigon_cl_01, poste_transformador_cl_01, poste_madera_cl_01, poste_hormigon_cruceta_cl_01, poste_madera_rural_cl_01, poste_hormigon_compacto_cl_01 |
| Alumbrado público | 6 | luminaria_residencial_cl_01, luminaria_doble_brazo_cl_01, luminaria_peatonal_cl_01, luminaria_vial_alta_cl_01, luminaria_parque_cl_01, luminaria_columna_cl_01 |
| Paraderos | 4 | paradero_urbano_cl_01, paradero_rural_cl_01, paradero_urbano_simple_cl_01, paradero_bidireccional_cl_01 |
| Semáforos | 5 | semaforo_vehicular_vertical_cl_01, semaforo_vehicular_horizontal_cl_01, semaforo_peatonal_cl_01, semaforo_carretel_cl_01, semaforo_combinado_cl_01 |
| Mobiliario urbano | 8 | banca_urbana_cl_01, basurero_urbano_cl_01, basurero_reciclaje_cl_01, bolardo_acero_cl_01, jardinera_urbana_cl_01, fuente_plaza_cl_01, totem_informativo_cl_01, escano_plazoleta_cl_01 |
| Infraestructura eléctrica | 5 | gabinete_electrico_cl_01, transformador_caja_cl_01, fusible_cutout_cl_01, seccionador_cl_01, pararrayos_cl_01 |
| Barreras y protección vial | 6 | defensa_metalica_cl_01, barrera_hormigon_jerson_cl_01, delineador_vial_cl_01, poste_guia_vial_cl_01, barrera_peatonal_cl_01, separador_carril_cl_01 |

## Mejoras a los pilotos D1

- **paradero_urbano_cl_01**: rediseño — postes cilíndricos, techo de dos paños con alero curvo (tubo), canaleta de desagüe, panel trasero de vidrio con marco de aluminio, panel lateral opcional por semilla, respaldo de listones, letrero colgante con cables. Anclajes de espera/acceso en meta.
- **poste_transformador_cl_01**: aletas de refrigeración como bancos de láminas verticales + colectores, bushings con arandelas y posiciones exportadas, jumpers en catenaria desde bushings a aisladores, placa de datos, acometida y retenida conservadas.
- **poste_hormigon_cl_01**: juntas de hormigonado cada ~2.4 m, anclajes de contrato.
- **luminaria_residencial_cl_01**: brazo en S (catmull), cabeza reorientada, punto de luz y anclajes en meta.

## Arquitectura D2

- `catalogo.gd`: 40 entradas con `script`+`metodo` (despacho vía `Callable`), categoría, nombre, descripción, huella. `construir(id, semilla, lod, encendida, temp)` aplica el método y enriquece `meta` con id/categoría/nombre/huella. `triangulos(id, lod)` con caché.
- Contratos en `meta`: `anclajes` (dict nombre→Vector3), `puntos_luz` (luminarias), `puntos_espera`/`accesos` (paraderos), `luces` con posición/estado (semáforos), `bushings` (transformadores).
- LOD real por generador: subdivisiones de lathe/tubo y detalles solo en LOD0/1. `G.malla()` tolera builders vacíos.
- Nuevos archivos de modelos: `postes_adicionales.gd` (4), `alumbrado_adicional.gd` (5), `paraderos_adicionales.gd` (3), `semaforos.gd` (5), `mobiliario_urbano.gd` (8), `infra_electrica.gd` (5), `barreras_viales.gd` (6).

## Laboratorio

`scenes/laboratories/InfraestructuraLab.tscn`: TAB cicla categoría, 1-8 modelo, V variante/semilla, L LOD, E LED, Espacio día/noche, A anclajes, G galería general (grilla de los 40), C cámara, F12 captura. Etiqueta con id/categoría/LOD/semilla/tris. `configurar_medicion` acepta modelo (id o índice), categoria, semilla, lod, noche, encendida, galeria, anclajes, preset, dist/yaw/pitch/objetivo.

## Pruebas y métricas

- `validar_modelos.gd` (headless): 40 ids, distribución por categoría, 3 LOD por modelo, mallas válidas, anclajes, contratos por categoría → **0 fallos**.
- `Validar-Proyecto.ps1`: **SCRIPTS FALLOS 0** (verificar corrida final).
- Capturas reales Vulkan Forward+ 960×540 en `captures/infraestructura/d2/`: 80 individuales + 7 por categoría + `galeria.html` + `datos_modelos.json` + `manifest.json`.
- **Benchmark** (`benchmark.gd`, 1280×720, LOD1, RTX 3050 Laptop, Vulkan Forward+, 300 frames tras calentamiento):
  - n=50: 143.7 fps / 7.0 ms, 56 draw calls, 36k prims
  - n=100: 143.7 fps / 7.0 ms, 91 draw calls, 52k prims
  - n=200: 143.7 fps / 7.0 ms, 141 draw calls, 80k prims
  - tris únicos catálogo LOD1: 23 952 (40 meshes compartidas); ~120 tris/instancia promedio. Memoria estática ~100 MB.
  - Corridas previas con compilación de shaders en ventana medida dieron 60–98 fps; los valores finales son con caché caliente. FPS idéntico entre tamaños indica cuello en presentación, no en la escena.

## Archivos

- Nuevos: 7 archivos de modelos, `catalogo.gd` reescrito, `infraestructura_lab.gd` reescrito, `capturar_todos.gd`, `benchmark.gd`, `datos_modelos.gd`, `tools/galeria_infraestructura.py`, `docs/REFERENCIAS_INFRAESTRUCTURA_DEVIN.md`.
- Modificados: pilotos (4 archivos), `geometria_infraestructura.gd` (malla vacía segura), `validar_modelos.gd`.

## Problemas pendientes

- Revisión visual humana de las 80 capturas (el agente no puede ver PNG).
- Referencias fotográficas reales: documentadas por tipología; fotos de campo pendientes del usuario.
- `semaforo_carretel`: el tambor es estático (estado visual en `meta.luces` para futura animación).
- Sin integración al mundo (fuera de alcance).

## Comando para abrir el laboratorio

```powershell
.\tools\Abrir-Editor.ps1   # o directamente:
& "C:\Users\eduar\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe" --path . scenes/laboratories/InfraestructuraLab.tscn
```

## Galería offline

`captures/infraestructura/d2/galeria.html` — abrir con doble clic (sin internet): filtros por categoría, buscador, ampliación con vista frontal/contraria, ids, dimensiones, tris por LOD.
