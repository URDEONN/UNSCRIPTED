# UNSCRIPTED · Sprint 02E-C · Constructor Arquitectónico de Viviendas Personalizadas

## 1. Identificación Git y Aislamiento

- **Worktree aislado:** `C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura`
- **Rama:** `feat/02e-c-constructor-arquitectonico`
- **Commit base confirmado (`origin/integration/02d-general`):** `948da87c5f7ba1b803e2e8f376acbb35a3435336`
- **Estado de push / merge:** sin `push`, sin `merge`, sin modificar `main` ni `integration/02d-general` ni otros worktrees.

| Fase | Commit | Alcance principal |
| --- | --- | --- |
| C1 | `96a6ebf` | Parcelas, cimientos en pendiente, paredes con subdivisión/deduplicación, suelos, historial, persistencia base, adaptador, controlador, interfaz, laboratorio y escena inyectada en `Barrio02B`. |
| C2 | `cfab2e6` | Detección topológica half-edge de habitaciones (rectangular, L cóncava, diagonal, contiguas), 6 puertas funcionales, 6 ventanas reales con emisión nocturna, colisiones subdivididas, conectividad y manifiesto NPC. |
| C3 | `d5c702b` | Multi-planta, copia de piso inferior, altura configurable, apoyos, doble altura, escaleras (`recta`, `en_l`, `en_u`) con recorte real en losa superior, 4 tipos de techumbre y sección manual. |
| C4 | `febf2bb` | 7 superficies exteriores poligonales, 7 elementos de patio, puntos de conexión compatibles con cierres (Devin), 6 paletas chilenas y acabados por cara de pared. |
| C5 | *(commit final de esta rama)* | Planos reutilizables (`planos_arq.gd`), miniaturas 3D on-demand (`miniaturas_arq.gd`), 5 viviendas de demostración por API pública (`demos_arq.gd`), lanzador PowerShell (`tools/Probar-02E-Arquitectura.ps1`), capturas Vulkan Forward+, galería HTML Base64, benchmark y corrección de devanado de normales/barra superior. |

### Aislamiento de archivos

Todo el trabajo reside exclusivamente en:

- `world/urbanismo/arquitectura_editor/`
- `ui/02e_arquitectura/`
- `scenes/02e_arquitectura/`
- `tests/02e_arquitectura/`
- `captures/02e_arquitectura/` *(archivos `.png`/`.json`/`.html` locales no versionados por `.gitignore` y políticas de exclusión)*
- `tools/Probar-02E-Arquitectura.ps1`
- `docs/SPRINT_02E_C_ARQUITECTURA.md`

No se modificó `project.godot`, `scenes/main/*`, `ui/urbanismo.gd`, `ui/herramientas.gd`, `world/urbanismo/arquitectura.gd`, `world/urbanismo/cierres/*`, `simulation/*`, `core/*` ni `rendering/*`.

---

## 2. Arquitectura Modular

| Archivo | Responsabilidad |
| --- | --- |
| `world/urbanismo/arquitectura_editor/materiales_arq.gd` | `ShaderMaterial` compartido reutilizando `res://rendering/shaders/arquitectura.gdshader` (sombras de nubes, rugosidad PBR y ventanas iluminadas de noche), codificación `COLOR.a`, 6 paletas chilenas, materiales de muro/suelo/exterior/techo y materiales de previsualización/selección/grid. |
| `world/urbanismo/arquitectura_editor/datos_arq.gd` | Documento versionado (`VERSION = 1`) desacoplado de las mallas, IDs persistentes, transformaciones `local_a_mundo_2d/3d` compatibles con `docs/CONTRATOS_URBANISMO_V2.md` y serialización JSON estricta (`Vector2`, `Vector3`, `Color`, `PackedVector2Array`). |
| `world/urbanismo/arquitectura_editor/topologia_arq.gd` | Validación de parcelas (área, autointersección, invasiones), cuadrícula/ajuste (`0.25`, `0.50`, `1.0`, libre, snap a extremos/segmentos y ángulo), inserción de paredes con subdivisión y deduplicación, grafo planar half-edge para habitaciones, validación de aberturas, conectividad, escaleras y apoyos entre plantas. |
| `world/urbanismo/arquitectura_editor/geometria_arq.gd` | Generador paramétrico `ArrayMesh` (sin CSG), cimientos adaptados a pendientes y escalones, recorte de huecos de escalera/doble altura mediante división vertical + `Geometry2D.clip_polygons`, paredes subdivididas con vanos y colisiones reales, puertas/ventanas 3D, escaleras, techumbres, exteriores, modo edición por planta y modo finalizado con `LOD0`/`LOD1`. Incluye normalización automática de devanado en `BufferMalla.tri/quad` para evitar inversión de normales con `cull_disabled`. |
| `world/urbanismo/arquitectura_editor/historial_arq.gd` | Pila reversible de deshacer/rehacer (hasta 100 snapshots ligeros). |
| `world/urbanismo/arquitectura_editor/persistencia_arq.gd` | Guardado/carga JSON validada en `user://02e_arquitectura/`. |
| `world/urbanismo/arquitectura_editor/planos_arq.gd` | Catálogo de planos en coordenadas locales neutras, validación de compatibilidad, duplicación, rotación, copias independientes, variantes, eliminación y `exportar_descriptor_catalogo()`. |
| `world/urbanismo/arquitectura_editor/adaptador_mundo.gd` | Adaptador opcional de solo lectura hacia `mundo`, `camara`, `terreno`, `interfaz`, `proveedor_parcelas`, `proveedor_accesos`, `lienzo` y `material_referencia`. |
| `world/urbanismo/arquitectura_editor/controlador_arq.gd` | Controlador público `arquitectura_editor_02e` con gestión de herramientas, atajos (`Ctrl+Z`, `Ctrl+Y`, `Escape`, `Suprimir`, `R`, `Shift`), previsualización 3D, selección y APIs de consulta global. |
| `world/urbanismo/arquitectura_editor/demos_arq.gd` | Construye las 5 viviendas de demostración usando exclusivamente APIs públicas del controlador (100 % editables). |
| `ui/02e_arquitectura/panel_arquitectura.gd` | Interfaz glassmorphism oscura (`estilo_comarca.gd`, acento amarillo `SOL`), 13 categorías, controles de planta/techo/recorte/grid/snap/cenital/deshacer/rehacer, calibrada para 1280×720 sin recortes. |
| `ui/02e_arquitectura/miniaturas_arq.gd` | Captura de miniaturas 3D reales on-demand en `SubViewport` temporal (liberado inmediatamente tras la captura) con caché. |
| `scenes/02e_arquitectura/LaboratorioArquitectura.tscn` | Laboratorio aislado con terreno plano o en pendiente, parcela vacía y 5 viviendas demo. |
| `scenes/02e_arquitectura/ConstructorEnMundo.tscn` | Inyector en tiempo de ejecución sobre `res://scenes/main/Barrio02B.tscn` sin editar `rural.gd`. |

---

## 3. Contrato de Integración Pública (`arquitectura_editor_02e`)

### Métodos del contrato

- `activar(contexto: Dictionary) -> void`
- `desactivar() -> void`
- `esta_activo() -> bool`
- `exportar_estado() -> Dictionary`
- `importar_estado(datos: Dictionary) -> void`
- `deshacer() -> void`
- `rehacer() -> void`

### Señales

- `estado_cambiado()`
- `construccion_confirmada(datos: Dictionary)`
- `seleccion_cambiada(datos: Dictionary)`
- `cancelacion_solicitada()`

### Claves aceptadas en `contexto`

`mundo`, `camara`, `terreno`, `interfaz`, `proveedor_parcelas`, `proveedor_accesos`, `lienzo`, `material_referencia`, `pendiente_sintetica`, `cota_sintetica`.

### Consultas globales expuestas (para cierres, vías y futuros NPC)

- `consultar_limites_parcela_globales() -> PackedVector2Array`
- `consultar_poligono_vivienda_global() -> PackedVector2Array`
- `consultar_entradas_peatonales() -> Array[Vector3]`
- `consultar_entradas_vehiculares() -> Array[Vector3]`
- `consultar_puertas_exteriores() -> Array[Dictionary]`
- `consultar_habitaciones() -> Array[Dictionary]`
- `consultar_plantas() -> Array[Dictionary]`
- `consultar_escaleras() -> Array[Dictionary]`
- `consultar_conexiones_entre_plantas() -> Array[Dictionary]`
- `consultar_superficie_construida() -> float`
- `consultar_puntos_conexion_cierres() -> Array`
- `consultar_manifiesto_npc() -> Dictionary`

### Persistencia independiente

- Ruta temporal: `user://02e_arquitectura/escenas/` y `user://02e_arquitectura/planos/`.
- Formatos: `unscripted_arq_02e`, `unscripted_arq_02e_estado`, `unscripted_plano_02e` (versión `1`).
- No almacena mallas completas; regenera toda la geometría desde el documento estructurado.

---

## 4. Validación Ejecutada

| Suite | Resultado |
| --- | --- |
| `tests/02e_arquitectura/test_c1_parcelas_paredes_suelos.gd` | `TEST_C1_FIN fallos=0` |
| `tests/02e_arquitectura/test_c2_habitaciones_aberturas.gd` | `TEST_C2_FIN fallos=0` |
| `tests/02e_arquitectura/test_c3_plantas_escaleras_techos.gd` | `TEST_C3_FIN fallos=0` |
| `tests/02e_arquitectura/test_c4_exteriores_acabados.gd` | `TEST_C4_FIN fallos=0` |
| `tests/02e_arquitectura/test_c5_planos_persistencia_integracion.gd` | `TEST_C5_FIN fallos=0` |
| Persistencia entre procesos (`verificar-proceso-2`) | `TEST_C5_PROC2_FIN fallos=0` |
| `tools/Probar-02E-Arquitectura.ps1 -Modo Validar` | `VALIDACION_02E_C_OK` |
| `tools/Validar-Proyecto.ps1` | `Importacion OK`, `SCRIPTS 238 FALLOS 0`, `RURAL_TEST_OK`, `VALIDACION_OK` |

---

## 5. Rendimiento (Vulkan Forward+ · Escenario Aislado)

- **Hardware / entorno:** `NVIDIA GeForce RTX 3050 Laptop GPU`, Godot `4.8-stable (official)`, Vulkan Forward+, `1280×720`, VSync desactivado.
- **Fuente:** `captures/02e_arquitectura/benchmark_02e_c.json` (`tests/02e_arquitectura/benchmark_02e_arquitectura.gd`).

| Escenario aislado | FPS | 1 % bajo | ms media | Draw calls | Primitivas | Gen (ms) | RAM estática (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 vivienda en edición | 606.8 | 72.6 | 1.65 | 12 | 12 958 | 7.91 | 142.5 |
| 10 viviendas finalizadas | 1012.7 | 594.2 | 0.99 | 27 | 9 616 | 45.88 | 144.4 |
| 50 viviendas finalizadas | 739.9 | 89.1 | 1.35 | 79 | 10 210 | 233.99 | 150.8 |
| 100 viviendas finalizadas | 794.4 | 94.1 | 1.26 | 132 | 21 254 | 440.09 | 159.7 |

*Nota metodológica:* Estas cifras corresponden al laboratorio arquitectónico aislado (`LaboratorioArquitectura.tscn`), no al mundo completo con tráfico y vegetación. Con 100 viviendas el uso de `LOD0`/`LOD1` mantiene 132 draw calls y ~159.7 MiB de memoria estática.

---

## 6. Evidencia Visual y Galería Offline

Se generaron **16 capturas reales en Vulkan Forward+ (1280×720)** en `captures/02e_arquitectura/`:

1. `01_parcela_inicial.png` — Parcela vacía con cuadrícula e interfaz glassmorphism.
2. `02_trazado_paredes.png` — Trazado de paredes y divisiones interiores.
3. `03_habitaciones_materiales.png` — Habitaciones detectadas y materiales de suelo (muros recortados).
4. `04_puertas_ventanas.png` — Puertas funcionales y ventanas reales con marco y vidrio.
5. `05_segundo_piso_escalera.png` — Segundo piso con hueco real de escalera recortado en la losa.
6. `06_techumbre_cuatro_aguas.png` — Techumbre a cuatro aguas completa.
7. `07_patio_exteriores.png` — Patio, cobertizo, sendero y acondicionamiento exterior.
8. `08_casa_01_economica.png` — Casa 01 (económica, 1 piso).
9. `09_casa_02_familiar.png` — Casa 02 (familiar, 2 pisos con garaje).
10. `10_casa_03_moderna.png` — Casa 03 (moderna en L, techo plano).
11. `11_casa_04_cabana.png` — Casa 04 (cabaña rural chilena con porche).
12. `12_casa_05_pendiente.png` — Casa 05 (vivienda en pendiente con cimientos adaptados).
13. `13_cinco_viviendas_aerea.png` — Vista aérea de las 5 viviendas de demostración.
14. `14_interfaz_planos.png` — Pestaña `Planos` con miniaturas 3D reales renderizadas on-demand.
15. `15_noche_ventanas.png` — Escenario nocturno con iluminación interior en ventanas (`arquitectura.gdshader`).
16. `16_barrio_real_integrado.png` — Constructor inyectado en un solar vacante real (`id=45`) dentro de `Barrio02B.tscn`.

Galería HTML offline autónoma con imágenes incrustadas en Base64:
- `captures/02e_arquitectura/galeria_02e_arquitectura.html` (`7 877 316` bytes, 16 PNG verificados).
- Script generador: `python tests/02e_arquitectura/generar_galeria.py`.

### Defectos detectados en la inspección visual y corregidos

1. **Botón `Cerrar` recortado en barra superior a 1280×720:** se compactaron rótulos y separaciones en `panel_arquitectura.gd`.
2. **Caras oscuras en losas, césped, gravilla, techo plano y una pendiente del techo a cuatro aguas:** `arquitectura.gdshader` usa `render_mode cull_disabled`; cuando el devanado de un triángulo apuntaba contra la normal asignada, Godot invertía `NORMAL`. Se corrigió `BufferMalla.tri/quad`, `agregar_losa_poligonal` y las normales de `cuatro_aguas` en `geometria_arq.gd`.
3. **Aviso residual `"Se superpone con otra abertura"` en Casa 01:** se separaron los parámetros de puerta principal y ventana frontal en `demos_arq.gd` y se limpia `_mensaje_estado` al cargar documentos o completar trazos válidos.
4. **Visibilidad de Casa 02 en `Barrio02B`:** se actualizó la captura 16 para seleccionar un solar vacante real (`listar_parcelas_mundo()`) alineado con la calle y ocultar el aviso residual de pausa.

---

## 7. Limitaciones Reales y Pasos para la Integración 02E

1. **Vegetación en solares vacantes de `Barrio02B`:** como se aprecia en `16_barrio_real_integrado.png`, al inyectar el constructor sin modificar `rural.gd` ni `bosque.gd`, los árboles ya sembrados sobre el solar no se talan automáticamente. Durante la integración 02E se debe conectar la huella de `consultar_limites_parcela_globales()` con `bosque.exclusion` y la nivelación reversible del terreno.
2. **Integración en la barra y persistencia central:** la conexión con `ui/herramientas.gd`, `ui/urbanismo.gd`, `core/persistence/` y `simulation/urbanismo/catalogo_edificios.gd` queda preparada mediante el contrato `arquitectura_editor_02e` y `Planos.exportar_descriptor_catalogo()`, sin haberse alterado esos archivos compartidos.
3. **Edición de vértices de parcela desde UI:** la API `editar_vertice_parcela()` está implementada y validada; en la UI se soporta redibujar parcela poligonal y cambiar presets de tamaño. El arrastre interactivo de manejadores de vértice queda para refinamiento posterior.
4. **Encuentros complejos de cubierta en planta no convexa:** `dos_aguas`, `cuatro_aguas` y `una_pendiente` automáticos usan la caja orientada de la envolvente; para plantas en L o irregulares se soporta techumbre manual por alas (como en Casa 03).
5. **Reconstrucción de mallas en `Barrio02B`:** la escena `ConstructorEnMundo.tscn` carga el solar de solo lectura sin registrar todavía una nueva entidad `obra` en `ciudad.gd` (lo que evita mutar tráfico/persistencia central fuera de scope).

---

## 8. Comandos PowerShell 5.1 Exactos

```powershell
# 1. Abrir constructor inyectado dentro de Barrio02B real
& 'C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura\tools\Probar-02E-Arquitectura.ps1' -Modo Mundo

# 2. Abrir laboratorio aislado con parcela vacía editable
& 'C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura\tools\Probar-02E-Arquitectura.ps1' -Modo Parcela

# 3. Abrir laboratorio con las 5 viviendas de demostración editables
& 'C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura\tools\Probar-02E-Arquitectura.ps1' -Modo Demos

# 4. Abrir un plano personalizado guardado
& 'C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura\tools\Probar-02E-Arquitectura.ps1' -Modo Plano -Plano 'user://02e_arquitectura/planos/casa_02_-_familiar.plano.json'

# 5. Ejecutar suite de validación C1..C5 + persistencia entre procesos
& 'C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura\tools\Probar-02E-Arquitectura.ps1' -Modo Validar

# 6. Regenerar capturas Forward+ y galería HTML offline
& 'C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura\tools\Validar-Proyecto.ps1'
python 'C:\Users\eduar\Documents\UNSCRIPTED_02E_Arquitectura\tests\02e_arquitectura\generar_galeria.py'
```
