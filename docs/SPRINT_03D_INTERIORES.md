# UNSCRIPTED — Sprint 03D + Integración 03E · Control Directo de Ciudadanos, Interiores Funcionales y 91 Muebles Procedurales

## 1. Resumen Ejecutivo y Alcance

Esta entrega implementa sobre el barrio jugable real de UNSCRIPTED (`res://scenes/main/rural.tscn` con tráfico activo, constructor `02E` y Humanos V1.1 de Codex) el sistema de **control directo de ciudadanos**, el sistema de **interiores tridimensionales funcionales bajo demanda** y la **integración completa de los 91 objetos de mobiliario procedural del Sprint 03E** (`feat/03e-mobiliario-procedural` @ `0b679b30768a75cfd6751b49ff737c236b8b6a33`):

1. **Control directo de ciudadanos (`simulation/control_ciudadano/`)**:
   - Selección mediante raycast sobre el `SubViewport` 3D real del mundo (`rural.mundo`) con marcador anular discreto a ras de suelo y ficha informativa (`HudControlCiudadano`).
   - Máquina de 8 estados (`OBSERVADOR`, `SELECCIONADO`, `TRANSICION_PERSONAJE`, `CONTROL_TERCERA_PERSONA`, `CONTROL_PRIMERA_PERSONA`, `INTERACCION`, `CONDUCCION`, `RETORNO_OBSERVADOR`).
   - Controlador físico `CharacterBody3D` métrico (`1 unidad = 1 metro`) con caminata (`1.62 m/s`), carrera (`4.75 m/s`), postura agachada (`0.86 m/s`), salto moderado (`0.52 m`), subida suave de soleras/peldaños (`<= 0.35 m`), límite de pendiente (`46°`) y colisión real contra muros, puertas cerradas, cercos, mobiliario sólido y vehículos.
   - Cámaras de tercera persona (con barrido anti-oclusión contra paredes/techos y mirada libre `Alt`) y primera persona (a la altura de los ojos `~1.59 m`, ocultando localmente solo la malla `cabeza` del ciudadano controlado).
   - Transferencia directa hacia y desde la conducción vehicular existente (`[F]`) conservando identificador, semilla visual, arquetipo y apariencia del mismo ciudadano sin duplicaciones ni vehículos ficticios.
   - Retorno suave a observador isométrico (`[V]`) devolviendo la autonomía peatonal desde la posición alcanzada sin teletransporte.

2. **Interiores 3D funcionales y apertura de puertas en casas prehechas y del builder 02E (`world/interiores_v1/`, `rendering/interiores/`, `simulation/interacciones/`)**:
   - Generación determinista por semilla de edificio ocupando exactamente la huella física, orientación y perfil cromático de `CatalogoEdificios` y `Perfil`.
   - Tipologías soportadas: vivienda pequeña de 1 piso (`pequena_1p`, ej. `R01`, `R06`), vivienda familiar de 1 piso (`familiar_1p`, ej. `R02`, `R03`, `R05`, `R10`, `R12`), vivienda de 2 pisos con escalera transitable y hueco de entrepiso (`dos_pisos`, ej. `R04`, `R07`, `R08`, `R09`, `R11`), viviendas con garaje lateral/integrado y viviendas personalizadas del constructor arquitectónico `02E` (`AdaptadorViviendaPersonalizada`).
   - **Puertas y portones operativos con `[E]` en todos los sistemas constructivos**:
     - Casas prehechas: `PuertaFuncional` (puertas exteriores, puertas interiores de habitaciones, portones de garaje y rejas peatonales con rotación real sobre bisagra y colisión sincronizada).
     - Constructor arquitectónico `02E`: detección automática de viviendas nuevas y reeditadas en `rural.editor.integrador_arq.controlador._nodos_finalizados`, permitiendo abrir y cerrar tanto puertas de muros (`pl.aberturas`) como portones de cercos de parcela (`exterior.cercos`) actualizando malla y colisiones reales mediante `GeoArq`.
     - Constructor modular de cierres `02E`: sincronización de colisión y apertura `[E]` sobre `rural.constructor_cierres._puertas`.
   - **Integración con encaje geométrico de los 91 objetos de mobiliario procedural (`03E`)**:
     - Validación automática de `huella_xz` rotada contra los límites interiores netos de cada habitación (`0` desbordes hacia muros), zonas de despeje de vanos de puertas/escaleras y no solapamiento entre muebles sólidos tanto en viviendas prehechas como en recintos cerrados de viviendas del builder `02E`.
     - Soporte de todos los anclajes (`asiento`, `asiento_1..4`, `acostarse`, `acostarse_izq/der/inf/sup`), piezas móviles articuladas (`pieza`/`eje` en refrigeradores, tapas de inodoro, muebles), pantallas emisivas en televisores y encendido cálido en lámparas.
   - Visibilidad isométrica selectiva por edificio (`VisibilidadInterior`): ocultación de techo (`[I]`), selector de piso (`RePág`/`AvPág`) y atenuación de muros frontales sin alterar colisiones ni transparentar edificios vecinos.
   - Streaming bajo demanda (`GestorInteriores`) con presupuesto temporal por cuadro y persistencia aislada versionada (`PersistenciaInteriores`, `user://interiores_03d/`).

---

## 2. Arquitectura y Directorios

| Ruta | Responsabilidad |
|---|---|
| `simulation/control_ciudadano/adaptador_poblacion_codex.gd` | Adaptador del contrato manual de Codex + separación explícita de datos temporales `(demo)`. |
| `simulation/control_ciudadano/selector_ciudadano.gd` | Selección por raycast compatible con cámara ortográfica/perspectiva y anillo inferior discreto. |
| `simulation/control_ciudadano/controlador_personaje.gd` | Física `CharacterBody3D`, locomoción, salto, agachado, subida de escalones y proxies de colisión cercanos. |
| `simulation/control_ciudadano/camara_personaje.gd` | Transiciones suaves con `Aerea`, cámara 3ª persona anti-oclusión y cámara 1ª persona con ocultación local de cabeza. |
| `simulation/control_ciudadano/puente_conduccion_npc.gd` | Entrada/salida de vehículos reales de `rural.flota` con búsqueda de salida lateral despejada. |
| `simulation/control_ciudadano/gestor_control_ciudadano.gd` | Máquina de 8 estados, coordinación de entradas y continuidad de simulación urbana durante el control a pie. |
| `simulation/interacciones/sistema_interaccion.gd` | Detección contextual `[E]` con prioridades 1–7, puertas prehechas/builder/cierres, reservas de anclajes y piezas móviles 03E. |
| `world/interiores_v1/proveedor_mobiliario_provisional.gd` | Respaldo provisional de 14 muebles prioritarios cuando el catálogo externo no está presente. |
| `world/interiores_v1/adaptador_mobiliario.gd` | Conexión dinámica a `world/mobiliario_v1/catalogo_mobiliario.gd` (91 objetos 03E), reparentado a `StaticBody3D`, normalización de respaldos y piezas móviles. |
| `world/interiores_v1/generador_distribucion_interior.gd` | Partición determinista de habitaciones, muros, vanos, escaleras, luces y amueblado 03E con encaje geométrico de `huella_xz`. |
| `world/interiores_v1/puerta_funcional.gd` | Puertas interiores/exteriores y portones con rotación en bisagra y colisión sincronizada. |
| `world/interiores_v1/ventana_funcional.gd` | Ventanas con marco, vidrio translúcido bidireccional, apertura corredera y estado de integridad. |
| `world/interiores_v1/escalera_funcional.gd` | Escalera 3D con peldaños, barandas y rampa física continua conectada al hueco de entrepiso. |
| `world/interiores_v1/vivienda_interior_3d.gd` | Constructor de jerarquía 3D separando capas visuales y cuerpos `StaticBody3D` por planta. |
| `world/interiores_v1/adaptador_vivienda_personalizada.gd` | Integración en vivo con el builder `02E` (`rural.editor.integrador_arq`), puertas de muros/cercos y amueblado 03E encajado en polígonos. |
| `world/interiores_v1/persistencia_interiores.gd` | Serialización JSON versionada e independiente en `user://interiores_03d/`. |
| `world/interiores_v1/gestor_interiores.gd` | Activación/descarga progresiva por distancia, sincronización con builder/cierres 02E y limpieza sin fugas de RIDs. |
| `rendering/interiores/visibilidad_interior.gd` | Corte isométrico selectivo de techo, plantas superiores y muros frontales. |
| `ui/control_ciudadano/hud_control_ciudadano.gd` | Ficha del ciudadano, píldora de estado bajo el reloj superior, prompt `[E]`/`[F]` y barra de pisos/techo. |
| `scenes/laboratories/interiores/BarrioInteriores03D.tscn` | Escena envolvente jugable sobre `rural.tscn` con los modos interactivos. |
| `tests/interiores/suite_03d.gd` | Suite física automatizada de las 34 pruebas obligatorias (`C01..C14`, `I01..I20`) con verificación de los 91 muebles 03E. |
| `tests/interiores/benchmark_03d.gd` | Benchmark gráfico real Vulkan Forward+ con 0, 1, 10, 25 y 50 viviendas + entrada en 3ª persona. |
| `tests/interiores/capturas_03d.gd` | Generador de las 13 capturas reales GPU + galería HTML offline. |
| `tools/Probar-03D.ps1` | Punto de entrada PowerShell 5.1 con todos los modos jugables, validación, benchmark, capturas y laboratorio 3D. |

---

## 3. Tabla de Controles

| Control | Contexto | Función |
|---|---|---|
| `Clic izquierdo` | Modo observador isométrico | Seleccionar ciudadano visible y abrir su ficha básica. |
| `V` | Observador / Control a pie | Descender al ciudadano seleccionado o regresar suavemente a cámara isométrica devolviendo autonomía. |
| `W A S D` | Control a pie | Movimiento relativo a la orientación de la cámara. |
| `Shift` | Control a pie | Correr (`~4.75 m/s`). |
| `Ctrl` | Control a pie | Agacharse (`~0.86 m/s`, verifica altura libre antes de incorporarse). |
| `Espacio` | Control a pie / Interacción | Saltar (a pie) o levantarse de asiento/cama. |
| `E` | Control a pie / Interacción | Ejecutar acción contextual prioritaria (puerta prehecha/builder/cierre, silla, sofá, levantarse, cama, luz, refrigerador, TV, lámpara, ventana). |
| `F` | Control a pie / Conducción | Entrar a vehículo compatible cercano o salir a una posición lateral despejada conservando al ciudadano. |
| `C` | Control a pie / Conducción | Alternar entre 3ª y 1ª persona a pie (conserva cambio de cámara en conducción). |
| `Alt` + Ratón | Control en 3ª persona | Mirada libre alrededor del personaje sin desviar el rumbo de marcha. |
| `Rueda del ratón` | Control en 3ª persona / Observador | Ajustar distancia de cámara (`1.45–6.2 m`) en 3ª persona; zoom habitual en observador. |
| `Escape` | Interacción / Control a pie | Cancelar postura activa o liberar captura del cursor del ratón. |
| `I` | Observador isométrico | Alternar inspección interior (ocultar techo y atenuar muros frontales) en la vivienda prehecha o personalizada 02E cercana. |
| `RePág` / `AvPág` | Observador isométrico | Cambiar piso visible (`Piso 2` / `Piso 1`) en viviendas de dos plantas. |
| `B`, `G`, `F8`, `F10` | Observador isométrico | Controles originales intactos (Constructor bloqueado accidentalmente mientras se camina dentro de viviendas). |

---

## 4. Contratos de Integración Paralela y Archivos Compartidos

### 4.1 Archivo compartido con Codex (`simulation/peatones/gestor_multitudes.gd`, commit aislado `13b2a30`)
- Se aisló en un commit mínimo el contrato público de control manual para reconciliación directa con `fix/03a3-locomocion-colisiones-codex`:
  - `obtener_ciudadano(id: int) -> Dictionary`
  - `solicitar_control_manual(id: int) -> bool`
  - `actualizar_control_manual(id: int, posicion: Vector3, velocidad: Vector3, direccion: Vector3, accion: StringName) -> void`
  - `liberar_control_manual(id: int, puntos_salida_previos: PackedVector3Array = PackedVector3Array()) -> bool`
  - `obtener_visual_ciudadano(id: int) -> Node3D`
- `AdaptadorPoblacionCodex` detecta la aridad del método y llama `liberar_control_manual(id)` con 1 argumento si la rama de Codex expone la firma estricta.

### 4.2 Integración de los 91 Objetos de Mobiliario Procedural de Devin (`feat/03e-mobiliario-procedural` @ `0b679b3`)
- Tras completar y registrar los 5 commits base del Sprint 03D (`13b2a30..5f4ab72`), se fusionó `0b679b30768a75cfd6751b49ff737c236b8b6a33` (`40785ee`).
- Ajustes de integración aplicados para encaje físico y visual exacto:
  1. `AdaptadorMobiliario` empaqueta los `CollisionShape3D` hijos directos devueltos por `CatalogoMobiliario.construir()` dentro de un `StaticBody3D` (`collision_layer = 1`) en muebles sólidos y omite colisión bloqueante en alfombras, luminarias de techo, cuadros, muebles aéreos y sillas de comedor/escritorio.
  2. Normalización automática de orientación `180°` en `silla_01..04` dentro del adaptador para alinear su respaldo en `+Z` y frente de asiento en `-Z`, coherente con los otros 87 objetos del catálogo.
  3. Cierre geométrico de los 4 faldones laterales de `tina_01` en `world/mobiliario_v1/modelos/bano.gd` y método `limpiar_cache()` en `catalogo_datos.gd` / `materiales_mobiliario.gd` para cerrar Godot 4.8 con `0` fugas de RIDs.

---

## 5. Resultados Verificados de las 34 Pruebas Obligatorias y Benchmark GPU

### 5.1 Suite de Aceptación Física (`.\tools\Probar-03D.ps1 -Modo Validar` — `34/34 PASS`, `0 FAIL`)
Además se ejecutó `.\tools\Validar-Proyecto.ps1` (`SCRIPTS 379 FALLOS 0`, `VALIDACION_OK`) y `.\tools\Probar-MobiliarioV1.ps1 Validar` (`CHECK_OK=1396 CHECK_FALLOS=0`, `BENCH_FALLOS=0`).

| ID | Prueba | Estado | Evidencia Verificada |
|---|---|---|---|
| `C01` | Seleccionar NPC | **PASS** | `pick_id=1 estado=SELECCIONADO arq=H01 demo=true` |
| `C02` | Controlar y abandonar | **PASS** | `trans_in=true 3p=true trans_out=true retorno=SELECCIONADO` |
| `C03` | Transferir control entre personajes | **PASS** | `anterior_libre=true nuevo_id=2 estado_nuevo=CONTROL_MANUAL` |
| `C04` | Primera persona | **PASS** | `altura_ojos=1.59 m cabeza_propia_oculta=true otros_intactos=true` |
| `C05` | Tercera persona | **PASS** | `distancia_cam=3.82 m cabeza_restaurada=true` |
| `C06` | Caminar y correr | **PASS** | `vel_caminar=1.62 m/s (1.20 m) vel_correr=4.75 m/s (4.53 m) accion=correr` |
| `C07` | Agacharse y saltar | **PASS** | `agachado=true vel_agach=0.86 m/s salto_max=0.52 m aterrizo=true` |
| `C08` | Colisión contra paredes | **PASS** | `x_local_tras_empuje=-4.35 m (muro en -4.00 m, bloqueado afuera)` |
| `C09` | Colisión contra cercos | **PASS** | `z_local_tras_empuje=6.38 m (cerco en 6.05 m, bloqueado afuera)` |
| `C10` | Recuperación de autonomía | **PASS** | `deriva_liberacion=0.007 m avance_autonomo=2.69 m estado=CAMINANDO` |
| `C11` | Entrada a vehículo | **PASS** | `vehiculo_idx=0 estado=CONDUCCION vis_oculto=true flota=56` |
| `C12` | Salida de vehículo | **PASS** | `estado=CONTROL_TERCERA_PERSONA fuera_carroceria=true` |
| `C13` | Conservación de identidad | **PASS** | `id=1 semilla=37224 arq=H01 altura=1.75` |
| `C14` | Ausencia de duplicaciones | **PASS** | `nodos_visuales_cid0=1 poblacion_antes=25 poblacion_ahora=25` |
| `I01` | Vivienda pequeña | **PASS** | `id=18 tipo=R01 habitaciones=5 puertas=6` |
| `I02` | Vivienda familiar + encaje 03E | **PASS** | `id=20 tipo=R02 habs=7 muebles=36 catalogo_03e=91 encaje_sin_desborde=true` |
| `I03` | Vivienda de dos pisos | **PASS** | `id=24 tipo=R04 plantas=2 hueco=1.24x3.38 m` |
| `I04` | Vivienda con garaje | **PASS** | `garaje_transitable_detectado=true` |
| `I05` | Vivienda personalizada 02E | **PASS** | `habs_cerradas=2 puertas_builder_ok=true muebles_03e=14 incompleta_detectada=true` |
| `I06` | Apertura de puerta | **PASS** | `bloqueaba_cerrada=true abierta=true z_local_interior=2.57 m` |
| `I07` | Cierre de puerta | **PASS** | `cerrada=true bloquea_desde_interior=true (z_local=3.20 m)` |
| `I08` | Ventana | **PASS** | `ventanas=4 translucida=true corredera_operativa=true` |
| `I09` | Subir escalera | **PASS** | `y_inicial=-0.85 m -> y_superior=2.07 m (objetivo=1.99 m)` |
| `I10` | Bajar escalera | **PASS** | `y_descenso=-0.85 m (planta_baja=-0.85 m)` |
| `I11` | Ocultar techo | **PASS** | `techo_inspeccionada_visible=false techo_vecina_visible=true` |
| `I12` | Cambiar piso | **PASS** | `piso0_oculta_p1=true colision_intacta=true piso1_muestra_p1=true restaurado=true` |
| `I13` | Sentarse | **PASS** | `estado=INTERACCION reservado=true segundo_rechazado=asiento_ocupado` |
| `I14` | Levantarse | **PASS** | `reserva_liberada=true estado=CONTROL_TERCERA_PERSONA activo=true` |
| `I15` | Acostarse | **PASS** | `acostado_ok=true recupero_pie=true` |
| `I16` | Encender luz | **PASS** | `luz_id=20_luz_garaje alternancia_on_off=true` |
| `I17` | Restaurar estado | **PASS** | `guardado=true descargado=true puerta_restaurada=true luz_apagada_restaurada=true` |
| `I18` | Generación determinista | **PASS** | `semilla=57273040217 distribuciones_identicas=true` |
| `I19` | Recorrer todas las habitaciones | **PASS** | `habitaciones_visitadas=5/5 (p0_living,p0_cocina,p0_dorm1,p0_bano,p0_garaje)` |
| `I20` | Entrar y salir repetidamente | **PASS** | `ciclos_completados=5/5 sin_duplicados=true` |

### 5.2 Benchmark Gráfico Real (`.\tools\Probar-03D.ps1 -Modo Benchmark`)
- **Entorno medido**: Godot `4.8.stable.official.6b1d9928d`, Vulkan `1.4.341` Forward+, `NVIDIA GeForce RTX 3050 Laptop GPU`, ventana `1280x720` (`--disable-vsync`), escena `BarrioInteriores03D.tscn` (`barrio-02c`, semilla `37127`, `56` vehículos activos, `50` ciudadanos Humanos V1.1 y catálogo completo de `91` muebles `03E`).

| Escenario | FPS medio | Frame medio (ms) | p95 (ms) | p99 / Peor (ms) | Gen. por casa (ms) | Act. por casa (ms) | Nodos árbol (interiores) | Draw calls | Primitivas | Memoria (MB) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **0 interiores** (vista aérea amplia + 50 NPC) | `34.1` | `29.32` | `44.98` | `47.08` | — | — | `7 826` (`0`) | `1 986` | `3 472 783` | `313.0` |
| **1 vivienda activa** | `61.6` | `16.24` | `18.94` | `25.68` | `32.94` (frío) | `39.18` | `8 211` (`386`) | `2 435` | `3 509 907` | `317.6` |
| **10 viviendas activas** | `43.9` | `22.78` | `25.38` | `32.40` | `7.29` | `66.75` | `13 005` (`5 180`) | `6 708` | `3 917 097` | `358.3` |
| **25 viviendas activas** | `34.3` | `29.18` | `33.62` | `36.58` | `1.23` | `46.92` | `20 942` (`13 115`) | `7 915` | `3 723 655` | `421.1` |
| **50 viviendas activas** (estrés sin descarga) | `26.6` | `37.54` | `45.08` | `49.38` | `0.90` | `44.25` | `34 557` (`26 730`) | `8 716` | `2 998 529` | `525.2` |
| **Entrada real 3ª persona** (streaming activo `max=8`) | `34.6` | `28.90` | `48.60` | `128.26` | cacheado (`~1 ms`) | bajo demanda | `9 163` (`~1 337`) | `3 835` | `6 112 087` | `369.3` |

- **Observación de perfilado**: una vez calentada la caché de mallas compartidas `ArrayMesh` de `03E`, la generación lógica cae a `0.90–1.23 ms/casa`. Mantener el límite de streaming en `max_activos_simultaneos = 8` (`radio_activacion_m = 28 m`, `radio_descarga_m = 42 m`) evita acumular los `8 716` draw calls y `26 730` nodos que supondrían `50` interiores detallados permanentes.

### 5.3 Capturas Reales Generadas e Inspeccionadas (`captures/03d_interiores/`, excluidas de Git)
Generadas mediante `.\tools\Probar-03D.ps1 -Modo Capturas` en Vulkan Forward+ (`1280x720`):
1. `01_tercera_persona.png` — Ciudadano controlado en 3ª persona frente a vivienda con reja, prompt `[E] Abrir portón` y peatones Humanos V1.1 en vereda.
2. `02_primera_persona.png` — Perspectiva en 1ª persona a `1.59 m` sin obstrucción de cabeza propia y muebles 03E visibles a través de las ventanas.
3. `03_entrando_vivienda.png` — Cruce físico del umbral con hoja de puerta rotada sobre su bisagra.
4. `04_living.png` — Living amueblado con sofá 3 plazas, mesa de centro, alfombra con patrón, sillón, estantería, cuadro enmarcado y lámpara de pie.
5. `05_cocina.png` — Cocina y comedor con refrigerador de 2 puertas, cocina a gas, lavaplatos doble, muebles aéreos, lámpara colgante y comedor con sillas orientadas.
6. `06_dormitorio.png` — Dormitorio principal con cama matrimonial, velador, lámpara de mesa, alfombra circular, armario y cómoda.
7. `07_bano.png` — Baño equipado con inodoro con estanque, tina cerámica completa con agua/grifería y ventana translúcida.
8. `08_segundo_piso.png` — Dormitorio en planta alta con armario de 3 puertas, cama, velador, alfombra y vista exterior.
9. `09_escalera.png` — Ciudadano subiendo físicamente la escalera 3D con pasamanos hacia el hueco de entrepiso.
10. `10_vista_isometrica_interior.png` — Corte isométrico selectivo de techo y muros frontales sobre el barrio real conservando intactos los demás edificios.
11. `11_persona_sentada.png` — Ciudadano sentado con reserva de anclaje sobre sillón 03E.
12. `12_persona_conduciendo.png` — Conducción en vehículo real de `rural.flota` transferida desde el ciudadano controlado.
13. `13_interiores_noche.png` — Escena nocturna (`22:00`) con iluminación interior cálida `OmniLight3D` por habitación.

### 5.4 Comandos PowerShell 5.1 Disponibles
```powershell
.\tools\Probar-03D.ps1 -Modo Barrio
.\tools\Probar-03D.ps1 -Modo Control
.\tools\Probar-03D.ps1 -Modo Interiores
.\tools\Probar-03D.ps1 -Modo CasaPequena
.\tools\Probar-03D.ps1 -Modo CasaFamiliar
.\tools\Probar-03D.ps1 -Modo DosPisos
.\tools\Probar-03D.ps1 -Modo CasaPersonalizada
.\tools\Probar-03D.ps1 -Modo Interacciones
.\tools\Probar-03D.ps1 -Modo Conduccion
.\tools\Probar-03D.ps1 -Modo Laboratorio3D
.\tools\Probar-03D.ps1 -Modo Validar
.\tools\Probar-03D.ps1 -Modo Benchmark
.\tools\Probar-03D.ps1 -Modo Capturas
.\tools\Probar-03D.ps1 -Modo Galeria
```

### 5.5 Limitaciones Conocidas y Próximos Pasos Verificables
- **Navegación autónoma interior de NPCs no controlados**: conforme al alcance del Sprint 03D, los ciudadanos autónomos navegan por la red exterior (`03A.2`); cuando el jugador libera un ciudadano dentro de una vivienda, `GestorInteriores.calcular_ruta_salida_edificio()` abre los accesos exteriores y genera los puntos de transición hasta la vereda para reincorporarlo sin teletransporte.
- **Edición manual pieza a pieza de muebles dentro del panel UI del Builder 02E**: `AdaptadorViviendaPersonalizada.colocar_mueble_personalizado(...)` deja listo el punto de extensión sobre el documento `02E` mientras el amueblado automático por categoría encaja los 91 muebles respetando polígonos y puertas.
- **Persistencia aislada**: `PersistenciaInteriores` guarda en `user://interiores_03d/` sin alterar el esquema principal de partidas mientras concluye la estabilización `02F` de Codex.
