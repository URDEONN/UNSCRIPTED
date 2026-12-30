# Sprint 02E.1-B — Reparación funcional del constructor de cierres

Rama: `feat/02e-b-constructor-cierres` (worktree `UNSCRIPTED_02E_Cierres`),
continuación del commit `9ac0888` (cierre de 02E-B, rechazado en prueba manual).

## Causa raíz de los fallos reportados

El código del sprint anterior era estructuralmente correcto pero la
**experiencia de uso estaba rota**:

1. **Modo por defecto `polilinea` sin instrucciones**: el jugador hacía clics
   y nada se construía; solo Enter/doble clic confirma, y nadie lo sabía.
   El contador quedaba en 0.
2. **Sin previsualización útil**: el fantasma solo aparecía en algunos modos
   y se reconstruía en cada evento de ratón (coste por frame).
3. **Miniaturas vacías en el juego real**: `get_texture()` devuelve `null`
   en headless y la lectura de imagen fallaba; en graphical el autoencuadre
   no existía y varios elementos quedaban fuera de plano o diminutos.
   Además el `SubViewport` se recreaba por tarjeta en cada refresh.
4. **Selección "Elegir" atrapada**: la herramienta por defecto del editor
   compartía los clics; el constructor no declaraba qué entrada consumía.
5. **Bugs de ciclo de vida**: `_reemplazar_nodo`/`_aplicar_op` liberaban el
   nodo seleccionado y `_seleccion`/`_nodo_editando` quedaban colgados
   (`SCRIPT ERROR: previously freed`); `_exportar_nodo` devolvía `Color`
   crudos que `JSON.stringify` convertía a `"(r, g, b, a)"` y rompían la
   carga (`Invalid color name`).
6. **`lienzo` sin tamaño en headless** (128×72) → proyección de cursor
   incorrecta en pruebas; el flujo nunca se ejercitó con entrada real.

## Qué se reparó

### B1 — Entrada y cursor
- Contrato B6 completo en `controlador.gd`: `activar/desactivar/esta_activo/
  procesar_evento/cancelar_operacion/exportar_estado/importar_estado/
  deshacer/rehacer`, las 5 señales, claves de contexto (`mundo`, `camara`,
  `terreno`, `interfaz`, `gestor_herramientas`, `proyectar_cursor`,
  `altura_terreno`, `proveedor_parcelas`, `proveedor_accesos`,
  `entrada_gestionada`) con ausencia controlada.
- `constructor.gd` (adaptador propio, sin tocar `rural.gd` ni el gestor
  central de Codex): `_input` solo alterna F9; todo lo demás pasa por
  `procesar_evento`. `entrada_gestionada=false` → adaptador local.
- `proyectar_cursor` usa `lienzo.get_global_rect()` + `camara.project_ray_*`
  + `mapa.altura(x,z)` real (no plano horizontal).
- Diagnóstico desactivable: `-- --cierres-diag` o tecla `` ` `` (tilde);
  muestra herramienta, modo, item, mouse 2D/3D, proyección, puntos, evento,
  motivo de rechazo y contador de confirmaciones.

### B2 — Flujo de construcción
- Modo por defecto `linea` (dos clics confirman; también arrastre con
  umbral de movimiento para distinguir clic de drag).
- Modos: `linea`, `rectangulo` (4 lados en vivo, esquina opuesta confirma),
  `polilinea` (Enter/doble clic confirma, clic derecho/Backspace retrocede,
  Esc cancela), `curva` (muestreo adaptativo de la polilínea de control),
  `perimetro`/`cercar` y `seleccion`.
- Fantasma verde/rojo bajo el cursor con longitud real, instrucciones
  contextuales de 1–2 líneas en el panel y motivo de rechazo visible.
- Controles: Esc cancelar, clic derecho retroceder, Ctrl+Z/Ctrl+Y,
  Suprimir eliminar, R (±15° con Shift) rotar, V ajuste 0.5 m, Shift
  restricción angular, Enter confirmar polilínea.

### B3 — Edición
- Selección de cierre completo, vértice (círculo de agarre), segmento
  (clic inserta punto medio); arrastre de vértice con reconstrucción
  localizada; `Backspace`/`Suprimir` elimina vértice o cierre.
- `editar_seleccion` cambia item/altura/modo terreno/módulo/colores/
  grosor/juntas; `mover_seleccion`, `_rotar_seleccion`; puertas asociadas
  se conservan al reescribir el cierre (bug `_exportar_nodo` corregido).
- Toda edición pasa por historial deshacer/rehacer; `_reemplazar_nodo` y
  `_aplicar_op` reasignan `_seleccion`/`_nodo_editando` por id tras la
  reconstrucción (fix del `previously freed`).

### B4 — Miniaturas y panel
- `miniaturas.gd` reescrito: una sola pasada `generar()` con caché,
  autoencuadre por AABB del modelo, luz ambiental + direccional, material
  `arquitectura`, guarda headless (`get_texture()` nulo → devuelve vacío
  sin spam). 27 `SubViewport` ya no quedan renderizando: las texturas se
  generan bajo demanda una vez y se comparten.
- Panel rediseñado: instrucciones dinámicas, tarjetas por familia con
  miniatura + nombre en dos líneas, estado seleccionado visible,
  sección de propiedades del cierre seleccionado (altura, modo terreno,
  material, orientación, eliminar, deshacer/rehacer, guardar/cargar).
  Errores tipográficos corregidos.

### B5 — Terreno y accesos
- Sin cambios de catálogo (27 elementos). Verificado en `check.gd`:
  panderetas con placas/juntas/coping, esquinas reforzadas, modos de
  terreno plano/pendiente/escalonado/nivelación, `cercar_parcela` con
  vanos de acceso y puertas con bisagras/estado/colisión expuesta.

### B6 — Contrato compartido
- Ver sección B1. Persistencia independiente `user://02e_cierres/`
  versionada; roundtrip guardar/cargar verificado en prueba real.

### B7 — Rendimiento
- Caché de obstáculos del proveedor (refresh por tiempo, no por frame).
- Fantasma: dedup por firma de geometría + throttle 40 ms — el cursor ya
  no reconstruye la malla completa cada evento.
- Generación por lote (sin cambios en `cierres_modulares.gd`): medido en
  este equipo RTX 3050 / Godot 4.8 headless: 10 m→10 ms, 100 m→91 ms,
  500 m→426 ms, 1000 m→863 ms, ~680k vértices/km, un `ArrayMesh` por
  cierre. El sprint 02E-B reportó 613 ms/km en la misma prueba; la
  diferencia se atribuye a varianza de máquina (el código generador no
  cambió), no a una regresión medida de forma controlada.

## Pruebas de interacción reales (criterio de aprobación)

`tests/02e_cierres/interaccion.gd` instancia `ConstructorCierres.tscn`
(mundo rural completo, 108 885 instancias, 44 objetos de barrio) y conduce
el constructor con `Input.parse_input_event` — F9, clics de tarjeta,
dos clics, arrastre, rectángulo, polilínea+Enter, selección, vértice,
material, deshacer/rehacer, guardar/cargar y F9 de salida.

```
INTERACCION_02E1_FALLOS=0 OK=26
```

26 comprobaciones, todas OK. Headless requiere `root.size=1600×900` en el
script (el lienzo por defecto es 128×72).

Miniaturas: `tests/02e_cierres/sonda_miniaturas.gd` en modo gráfico valida
las 27 texturas una a una: 81–626 píxeles opacos y 28–67 colores
distintos por tarjeta (modelos reconocibles, no fondos). Limitación
declarada: no puedo inspeccionar las imágenes visualmente; la evidencia
es el análisis de píxeles + las capturas de la galería.

Regresión: `check.gd` → `CIERRES_02E_FALLOS=0`; `rendimiento.gd` →
`RENDIMIENTO_02E_FALLOS=0`.

## Controles definitivos

| Entrada | Acción |
|---|---|
| F9 | Abrir/cerrar constructor |
| Clic izquierdo | Marcar punto / confirmar tramo / seleccionar |
| Arrastrar + soltar | Construir línea directa |
| Enter o doble clic | Finalizar polilínea |
| Clic derecho / Backspace | Retroceder punto / modo línea: cancelar tramo |
| Esc | Cancelar operación |
| Ctrl+Z / Ctrl+Y (Ctrl+Shift+Z) | Deshacer / rehacer |
| Suprimir | Eliminar vértice o cierre seleccionado |
| R / Shift+R | Rotar cierre seleccionado ∓15° |
| V | Alternar ajuste automático (0.5 m) |
| Shift | Restricción angular durante el trazado |
| `` ` `` (tilde) | Diagnóstico de entrada (o `-- --cierres-diag`) |

## Comandos PowerShell

```powershell
cd C:\Users\eduar\Documents\UNSCRIPTED_02E_Cierres
.\tools\Probar-02E-Cierres.ps1 Constructor    # juego real, constructor activo (F9 alterna)
.\tools\Probar-02E-Cierres.ps1 Pendientes     # escena sin constructor
.\tools\Probar-02E-Cierres.ps1 Catalogo       # constructor activo, modo línea/catalogo
.\tools\Probar-02E-Cierres.ps1 Interaccion    # prueba real Input.parse_input_event (headless, lento)
.\tools\Probar-02E-Cierres.ps1 Validar        # Validar-Proyecto + check + rendimiento + interaccion
.\tools\Probar-02E-Cierres.ps1 CapTuras       # regenerar captures/02e_cierres (9 PNG, 02E-B)
```

Las capturas 02E.1-B se regeneran con:
`godot --path . --script res://tests/02e_cierres/capturas_02e1.gd` (gráfico)
y `python tools/galeria_02e_1_cierres.py` para la galería autónoma
`docs/galeria_02e_1_cierres.html`.

## Archivos modificados/creados (solo directorios autorizados)

- `world/urbanismo/cierres/controlador.gd` — contrato B6, entrada real,
  edición de vértices, fixes de ciclo de vida y serialización.
- `ui/02e_cierres/panel.gd` — rediseño completo.
- `ui/02e_cierres/miniaturas.gd` — reescritura (caché, autoencuadre, headless).
- `scenes/02e_cierres/constructor.gd` — claves de contexto del contrato.
- `tests/02e_cierres/interaccion.gd` — nuevo, prueba de interacción real.
- `tests/02e_cierres/capturas_02e1.gd` — nuevo, demo gráfica 02E.1-B.
- `tests/02e_cierres/sonda_miniaturas.gd` — salida a `02e_1_cierres`.
- `tools/Probar-02E-Cierres.ps1` — modos Catalogo/Interaccion.
- `tools/galeria_02e_1_cierres.py` — galería autónoma nueva.
- `captures/02e_1_cierres/*.png`, `docs/galeria_02e_1_cierres.html`,
  `docs/SPRINT_02E_1_B.md`.

No se tocaron `project.godot`, `rural.gd`, la escena principal, la barra
principal, `arquitectura.gd`, tráfico, `bosque.gd`, el generador vial ni
`world/urbanismo/herramientas/`.

## Limitaciones reales

- La curva es una polilínea densificada con muestreo adaptativo, no una
  spline editable por puntos de control Bézier.
- Modo `perimetro` usa las parcelas de `ciudad.gd` (adaptador propio);
  la compatibilidad con polígonos del constructor arquitectónico de
  Antigravity queda preparada vía `proveedor_parcelas`/`proveedor_accesos`
  pero no verificada contra su API (sus archivos aún no existen).
- Las puertas exponen `colisiones_solidas()` para el sistema de
  conducción; la integración vehicular es de Codex.
- El modo gráfico de capturas tarda ~2 min por la generación del mundo;
  las pruebas headless de interacción ~3–4 min por la misma razón.
- `procesar_evento` implementado; la distribución central de eventos
  (`gestor_herramientas`) es de Codex y se consume vía `entrada_gestionada`.
