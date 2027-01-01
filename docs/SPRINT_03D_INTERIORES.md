# UNSCRIPTED — Sprint 03D · Control Directo de Ciudadanos e Interiores Funcionales

## 1. Resumen Ejecutivo y Alcance

El Sprint 03D incorpora sobre el barrio real de UNSCRIPTED (`res://scenes/main/rural.tscn` con tráfico activo y Humanos V1.1 de Codex) los dos sistemas que permiten descender desde la cámara isométrica del Sandbox hasta la experiencia física a escala humana:

1. **Control directo de ciudadanos (`simulation/control_ciudadano/`)**:
   - Selección mediante raycast sobre el `SubViewport` 3D real del mundo (`rural.mundo`) con anillo de selección a ras de suelo y ficha informativa (`HudControlCiudadano`).
   - Máquina de 8 estados (`OBSERVADOR`, `SELECCIONADO`, `TRANSICION_PERSONAJE`, `CONTROL_TERCERA_PERSONA`, `CONTROL_PRIMERA_PERSONA`, `INTERACCION`, `CONDUCCION`, `RETORNO_OBSERVADOR`).
   - Controlador físico `CharacterBody3D` métrico (`1 unidad = 1 metro`) con caminata (`1.62 m/s`), carrera (`4.75 m/s`), postura agachada (`0.86 m/s`), salto moderado, subida suave de soleras/peldaños (`<= 0.35 m`), límite de pendiente (`46°`) y colisión física real contra muros, puertas cerradas, cercos, mobiliario y vehículos.
   - Cámaras de tercera persona (con barrido anti-oclusión contra paredes/techos y mirada libre `Alt`) y primera persona (a la altura de los ojos, ocultando localmente solo la malla `cabeza` del ciudadano controlado).
   - Transferencia directa hacia y desde la conducción vehicular existente (`[F]`) conservando el identificador, semilla visual, arquetipo y apariencia del mismo ciudadano sin duplicar nodos ni crear vehículos ficticios.
   - Recuperación limpia de autonomía al regresar a observador (`[V]`) desde la posición alcanzada sin teletransporte.

2. **Interiores tridimensionales funcionales bajo demanda (`world/interiores_v1/`, `rendering/interiores/`, `simulation/interacciones/`)**:
   - Generación determinista por semilla de edificio ocupando exactamente la huella, emplazamiento, orientación y perfil cromático de `CatalogoEdificios` y `Perfil`.
   - Tipologías soportadas: vivienda pequeña de 1 piso (`pequena_1p`, ej. `R06`, `R01`), vivienda familiar de 1 piso (`familiar_1p`, ej. `R02`, `R03`, `R05`, `R10`, `R12`), vivienda de 2 pisos con escalera transitable y hueco de entrepiso (`dos_pisos`, ej. `R04`, `R07`, `R08`, `R09`, `R11`), viviendas con garaje lateral/integrado y viviendas personalizadas del constructor arquitectónico 02E (`AdaptadorViviendaPersonalizada`).
   - Puertas y portones con marco, hoja, bisagra real y colisión solidaria (`PuertaFuncional`), ventanas con cristal translúcido bidireccional y hoja corredera (`VentanaFuncional`), escaleras 3D con pasamanos y rampa física continua (`EscaleraFuncional`) e iluminación interior local conmutable (`OmniLight3D`).
   - Visibilidad isométrica por edificio (`VisibilidadInterior`): ocultación de techo, selector de piso y atenuación de paredes exteriores frontales que obstruyen la cámara sin afectar colisiones ni volver transparentes los demás edificios del barrio.
   - Streaming bajo demanda (`GestorInteriores`) con presupuesto por cuadro y persistencia aislada versionada (`PersistenciaInteriores`, `user://interiores_03d/`).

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
| `simulation/interacciones/sistema_interaccion.gd` | Detección contextual `[E]` con prioridades 1–7, reservas de asientos/camas y alineación de postura. |
| `world/interiores_v1/proveedor_mobiliario_provisional.gd` | Implementación provisional de los 14 muebles prioritarios con dimensiones métricas y anclajes locales. |
| `world/interiores_v1/adaptador_mobiliario.gd` | Carga dinámica opcional (`ResourceLoader.exists`) de `res://world/mobiliario_v1/catalogo_mobiliario.gd` (Devin). |
| `world/interiores_v1/generador_distribucion_interior.gd` | Partición determinista de habitaciones, muros, vanos, escaleras, luces y mobiliario por tipología. |
| `world/interiores_v1/puerta_funcional.gd` | Puertas interiores/exteriores y portones con rotación en bisagra y colisión sincronizada. |
| `world/interiores_v1/ventana_funcional.gd` | Ventanas con marco, vidrio translúcido bidireccional, apertura corredera y estado de integridad. |
| `world/interiores_v1/escalera_funcional.gd` | Escalera 3D con peldaños, barandas y rampa física continua conectada al hueco de entrepiso. |
| `world/interiores_v1/vivienda_interior_3d.gd` | Constructor de jerarquía 3D separando capas visuales y cuerpos `StaticBody3D` por planta. |
| `world/interiores_v1/adaptador_vivienda_personalizada.gd` | Integración no destructiva con viviendas 02E (`topologia_arq.gd` + `geometria_arq.gd`). |
| `world/interiores_v1/persistencia_interiores.gd` | Serialización JSON versionada e independiente en `user://interiores_03d/`. |
| `world/interiores_v1/gestor_interiores.gd` | Activación/descarga progresiva por distancia, caché de distribuciones y métricas de rendimiento. |
| `rendering/interiores/visibilidad_interior.gd` | Corte isométrico selectivo de techo, plantas superiores y muros frontales. |
| `ui/control_ciudadano/hud_control_ciudadano.gd` | Ficha del ciudadano, píldora de estado, prompt `[E]`/`[F]` y barra de pisos/techo. |
| `scenes/laboratories/interiores/BarrioInteriores03D.tscn` | Escena envolvente jugable sobre `rural.tscn` con los 9 modos interactivos. |
| `tests/interiores/suite_03d.gd` | Suite física automatizada de las 34 pruebas obligatorias (`C01..C14`, `I01..I20`). |
| `tests/interiores/benchmark_03d.gd` | Benchmark gráfico real Vulkan Forward+ con 1, 10, 25 y 50 viviendas. |
| `tests/interiores/capturas_03d.gd` | Generador de las 13 capturas reales GPU + galería HTML offline. |
| `tools/Probar-03D.ps1` | Punto de entrada PowerShell 5.1 con los 13 modos solicitados. |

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
| `E` | Control a pie / Interacción | Ejecutar acción contextual prioritaria (puerta, portón, silla, sofá, levantarse, cama, luz, refrigerador, TV, ventana). |
| `F` | Control a pie / Conducción | Entrar a vehículo compatible cercano o salir a una posición lateral despejada conservando al ciudadano. |
| `C` | Control a pie / Conducción | Alternar entre 3ª y 1ª persona a pie (conserva cambio de cámara en conducción). |
| `Alt` + Ratón | Control en 3ª persona | Mirada libre alrededor del personaje sin desviar el rumbo de marcha. |
| `Rueda del ratón` | Control en 3ª persona / Observador | Ajustar distancia de cámara (1.45–6.2 m) en 3ª persona; zoom habitual en observador. |
| `Escape` | Interacción / Control a pie | Cancelar postura activa o liberar captura del cursor del ratón. |
| `I` | Observador isométrico | Alternar inspección interior (ocultar techo y atenuar muros frontales) en la vivienda seleccionada/cercana. |
| `RePág` / `AvPág` | Observador isométrico | Cambiar piso visible (`Piso 2` / `Piso 1`) en viviendas de dos plantas. |
| `B`, `G`, `F8`, `F10` | Observador isométrico | Controles originales intactos (Constructor bloqueado accidentalmente mientras se camina dentro de viviendas). |

---

## 4. Contratos de Integración Paralela y Archivos Compartidos

### 4.1 Archivo compartido modificado (commit aislado)
- `simulation/peatones/gestor_multitudes.gd`:
  - Se aisló en un único commit mínimo el soporte del contrato público de control manual especificado para reconciliación directa con `fix/03a3-locomocion-colisiones-codex`:
    - `obtener_ciudadano(id: int) -> Dictionary`
    - `solicitar_control_manual(id: int) -> bool`
    - `actualizar_control_manual(id: int, posicion: Vector3, velocidad: Vector3, direccion: Vector3, accion: StringName) -> void`
    - `liberar_control_manual(id: int, puntos_salida_previos: PackedVector3Array = PackedVector3Array()) -> bool`
    - `obtener_visual_ciudadano(id: int) -> Node3D`
  - Cuando un ciudadano está registrado en `_controlados_manual`, `paso()` omite su planificación, degradación de LOD e integración autónoma, evitando que dos simulaciones muevan simultáneamente al mismo humano mientras el resto de peatones continúa evitándolo naturalmente.
  - **Reconciliación con Codex (`03A.3`)**: `AdaptadorPoblacionCodex` invoca `liberar_control_manual(id)` con 1 argumento cuando detecta la firma estricta de Codex, por lo que al integrar `fix/03a3-locomocion-colisiones-codex` basta conservar la implementación definitiva de Codex para esos 5 métodos.

### 4.2 Contrato de Mobiliario con Devin (`feat/03e-mobiliario-procedural`)
- No se creó ningún archivo dentro de `world/mobiliario_v1/` ni se introdujo `preload` rígido.
- `AdaptadorMobiliario` comprueba dinámicamente `ResourceLoader.exists("res://world/mobiliario_v1/catalogo_mobiliario.gd")` e invoca `listar()`, `descriptor(id)` y `construir(id, variante, lod)` cuando el catálogo definitivo de Devin está presente, cayendo automáticamente en `ProveedorMobiliarioProvisional` para los 14 identificadores prioritarios mientras ambas ramas permanezcan separadas.

---

## 5. Resultados de Pruebas, Mediciones y Limitaciones

*(Sección actualizada automáticamente tras la ejecución verificada de `Probar-03D.ps1 -Modo Validar`, `-Modo Benchmark` y `-Modo Capturas`.)*
