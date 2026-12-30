# Contrato de herramientas de construcción · 02E.1

La escena jugable crea un `GestorHerramientasConstruccion` por mundo y lo expone en `juego.gestor_herramientas`. El gestor activa un único módulo a la vez y conserva la última elección durante una suspensión. Cada módulo conserva la responsabilidad sobre sus operaciones, su interfaz y su historial.

## Registro y ciclo de vida

| ID | Módulo |
| --- | --- |
| `vial_02e` | Adaptador de la barra original, incluido el trazado vial |
| `cierres_02e` | Constructor de cierres |
| `arquitectura_editor_02e` | Constructor arquitectónico |

El anfitrión de cada módulo llama a `registrar(id, herramienta)` y a `activar(id)` cuando el jugador elige su herramienta. El registro devuelve `false` si el ID ya existe o falta un método o una señal. `desregistrar(id)` retira el registro y desconecta las señales. Los módulos de tipo `Node` mantienen su propio ciclo de vida en el árbol y se desregistran antes de liberarse.

```gdscript
func activar(contexto: Dictionary) -> void
func desactivar() -> void
func esta_activo() -> bool
func procesar_evento(evento: InputEvent) -> bool
func cancelar_operacion() -> void
func exportar_estado() -> Dictionary
func importar_estado(datos: Dictionary) -> void
func deshacer() -> void
func rehacer() -> void
```

- `activar` recibe un contexto actualizado. `desactivar` termina gestos en curso, oculta previsualizaciones, libera capturas del puntero y conserva la construcción confirmada y el historial del módulo.
- El anfitrión suspende la herramienta al abrir el menú o el laboratorio, ocultar la interfaz, iniciar la conducción o reemplazar el terreno. Cuando cesan todos los motivos de suspensión, reactiva el módulo elegido con el contexto vigente.
- La pausa del reloj permite seguir construyendo. Un menú modal tiene prioridad sobre la construcción.
- `deshacer` y `rehacer` actúan sobre el módulo activo, desde los botones compartidos o mediante **Ctrl+Z**, **Ctrl+Y** y **Ctrl+Mayús+Z**.

## Señales del módulo

```gdscript
signal estado_cambiado()
signal construccion_confirmada(datos: Dictionary)
signal seleccion_cambiada(datos: Dictionary)
signal cancelacion_solicitada()
signal mensaje_estado(texto: String, nivel: String)
```

`construccion_confirmada` se emite una vez por transacción confirmada e identifica las entidades persistentes afectadas. Una selección vacía se representa mediante `{}`. `cancelacion_solicitada` pide al gestor que invoque `cancelar_operacion` del módulo emisor mientras esté activo. Los mensajes usan los niveles `info`, `aviso` y `error`. El gestor reemite las señales de estado, construcción, selección y mensaje anteponiendo el ID del módulo.

## Contexto

| Clave | Valor del anfitrión |
| --- | --- |
| `mundo` | `SubViewport` donde se dibuja el mundo jugable |
| `camara` | `Camera3D` activa al activar o reanudar |
| `terreno` | `Node3D` que representa el terreno actual |
| `interfaz` | `CanvasLayer` disponible para montar controles |
| `gestor_herramientas` | Gestor local de la escena |
| `proyectar_cursor` | `Callable(Vector2) -> Dictionary` |
| `altura_terreno` | `Callable(Vector2) -> float` |
| `proveedor_parcelas` | `Callable() -> Array[Dictionary]` con `id` y `perimetro`, un `PackedVector3Array` ordenado |
| `proveedor_accesos` | `Callable() -> Array[Dictionary]` con `id`, `via`, `posicion` y `frente` |
| `entrada_gestionada` | `bool` que deshabilita el procesamiento global de entrada del módulo cuando vale `true` |

Cada módulo admite claves ausentes en escenas aisladas. Debe comprobar las referencias antes de usarlas y omitir la operación o comunicar su causa cuando falte un requisito.

`proyectar_cursor` recibe coordenadas del viewport que recibe la entrada, como `evento.position` en el gestor. Para eventos locales de un `Control`, el módulo puede convertirlas con `get_global_transform_with_canvas()`. La respuesta contiene `valido: bool`, `posicion: Vector3` y `normal: Vector3`. Cuando `valido` es falso, se descarta el resultado. `altura_terreno` recibe `Vector2(x,z)` en coordenadas del mundo.

La proyección usa la cámara activa del `SubViewport` incluso al cambiar la escala de salida. Recorre las caras del mapa de alturas de Comarca y devuelve la primera intersección en los límites del terreno. Los vehículos y las construcciones quedan fuera de la consulta. La inspección original conserva su consulta adicional de volúmenes de edificios.

Se usan metros, `Vector3`, eje **Y** vertical, coordenadas globales, perímetros ordenados e identificadores persistentes.

## Entrada y prioridad

1. Los controles interactivos usan `MOUSE_FILTER_STOP` o `accept_event()`. Los contenedores decorativos y transparentes usan `MOUSE_FILTER_IGNORE`.
2. La escena entrega al gestor los eventos que sobreviven a la GUI mediante `_unhandled_input`. El gestor llama una vez a la herramienta activa; `procesar_evento` devuelve `true` solo si la herramienta consumió el evento.
3. Un módulo consume la presión inicial cuando comienza un gesto. El gestor filtra los dobles clics izquierdos y entrega la liberación al mismo módulo que consumió la presión. Los gestos que necesitan una liberación mantienen coherencia cuando la GUI la recibe, por ejemplo comprobando el estado del botón para descartar una previsualización pendiente.
4. Una operación activa consume Escape y llama a `cancelar_operacion` o emite `cancelacion_solicitada`. Si no tiene una operación que cancelar, el módulo puede dejar pasar Escape al mundo.
5. Los eventos sin consumir quedan disponibles para la cámara y los controles normales. Las acciones de arrastre central y rueda siguen disponibles mientras la herramienta no las utilice.

Cuando `entrada_gestionada` vale `true`, el módulo procesa la entrada del mundo únicamente en `procesar_evento`. La UI propia del módulo sigue atendiendo sus controles.

## Estado y persistencia

Cada estado exportado incluye `version` como entero positivo y usa valores compatibles con JSON. Los vectores persistentes se representan por componentes numéricos en arreglos o diccionarios. Las referencias persistentes usan los IDs del modelo. El módulo valida y migra su versión al importar.

El gestor ofrece `exportar_estado()` e `importar_estado()` con el sobre `{"version":1,"herramientas":{…}}`. Conserva datos de módulos sin registrar para entregarlos cuando aparezcan. En esta rama el adaptador exporta preferencias de vereda. La ciudad mantiene las obras viales confirmadas en el guardado existente. El sobre está disponible para el futuro ensamblado de módulos.

## Prueba sobre la escena real

Desde la raíz del proyecto con PowerShell 5.1.

```powershell
. .\tools\Comun.ps1
Ejecutar-Godot -Opciones @('--headless','--script','res://tests/02e_herramientas/entrada_mundo.gd') -Limite 120 -SinPuente
```

`entrada_mundo.gd` envía eventos mediante `Input.parse_input_event`. Los módulos de cierres y arquitectura probados son dobles exclusivos de tests.
