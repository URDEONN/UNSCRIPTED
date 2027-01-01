# Sprint 03F · Inteligencia ciudadana V1

## Base de trabajo

La auditoría posterior a `git fetch origin` seleccionó `59778eb8008c674bf29ce4f3374d5315f7ea1dbb`, punta de `origin/fix/03a2-multitudes-trafico-rendimiento`. Incluye el merge `db2dd5f` con los cinco GLB de Humanos V1.1, el grafo peatonal, las correcciones vehiculares y los subpasos a x5. La rama de mobiliario incorpora esa base y una línea de desarrollo independiente. 03D tiene la misma base y cambios locales de Antigravity. Se consultó en lectura.

Windows denegó la creación del worktree en Documents y la escritura de referencias en el repositorio principal. La rama `feat/03f-inteligencia-ciudadana` quedó en un repositorio Git independiente en `%TEMP%\UNSCRIPTED_03F_Inteligencia`, con objetos base leídos mediante alternates del repositorio original y el mismo remoto `origin`. El proyecto principal y el checkout de 03D no se editaron.

## Locomoción y geometría

Los cinco GLB son mallas estáticas sin `skins`, pesos, huesos ni clips. El juego construye un `Skeleton3D` de piezas rígidas con `BoneAttachment3D`. En el ciclo anterior la pantorrilla rotaba en X con un signo que llevaba el tobillo hacia delante al flexionar.

El ciclo nuevo usa dos segmentos con longitudes propias de cada variante. El punto de flexión se resuelve hacia delante y el pie se desplaza al ritmo de la velocidad física. La fase, la amplitud y el giro se suavizan durante los cambios de marcha, la detención y el cambio de dirección. LOD0 y LOD1 conservan la animación con distinta frecuencia. La pendiente longitudinal se estima con el movimiento de la raíz y el sombreado de contacto conserva la ligereza. El solver no muestrea cada pie sobre terreno transversal, escalones ni bordes. No se necesitó Blender y el gasto en Patch fue de 0 créditos.

## Movimiento y navegación

`GestorMultitudes` integra la posición autónoma. `GrafoPeatonal` y `ColaRutas` conservan A* para el trayecto largo. La velocidad propuesta pasa por evasión social, seguida del barrido del paso real contra sólidos registrados, desnivel y huellas vehiculares. Las cajas se consultan por sectores, los vehículos se indexan por instantánea y la salida de un solape permite únicamente avanzar hacia una cara cercana. Al cruzar, el desvío vehicular mantiene los índices de cruce y necesita permiso semafórico y de arbitraje.

La recuperación usa umbrales configurables de 2,25, 5, 10 y 20 segundos, escalados por paciencia. Empieza con una preferencia lateral estable, prueba una búsqueda local acotada por población/cuadro y evita temporalmente el segmento o cruce que falló. El desvío usa una ventana pequeña, comprueba gálibo, calzada, terreno, parcelas registradas y vehículos. Puede retroceder. La integración revalida la salida de cada movimiento del desvío. Si el destino sigue inaccesible espera o elige uno alternativo cuando es autónomo. Los cambios localizados afectan rutas próximas de inmediato y se incorporan a las lejanas cuando se acercan a la zona. Las ediciones estructurales aún reconstruyen el grafo y los sectores antes de invalidar rutas.

El modelo usa geometría registrada y huellas de tráfico, con predicción lineal de un subpaso. Quedan pendientes las colisiones completas entre CharacterBody3D o vehículos manuales y peatones autónomos en todas las situaciones, el registro de toda la vegetación sólida y el soporte vertical de varias plantas en el itinerario autónomo. La evitación social ya usa rejilla y avanza con autoridad única, aunque los pares dentro de una celda densa siguen siendo un coste.

## Inteligencia, persistencia y diagnóstico

Cada ciudadano conserva un perfil determinista, necesidades, objetivo y memoria con caducidad. La percepción consulta sectores locales y se escalona según LOD. Las decisiones puntúan disponibilidad, proximidad, necesidades, prudencia y experiencias recientes. LimboAI despacha la opción elegida con un árbol compartido de actualización manual. A* y el gestor ejecutan el recorrido, y las necesidades se actualizan en intervalos. Una pausa en un asiento requiere una reserva real del paradero. La llegada a una vivienda no resuelve hambre, higiene o sueño. Los sistemas de interacción pueden confirmar sus propios efectos cuando se integren.

La partida guarda el ID, el perfil, las necesidades, la orientación, la posición y recuerdos con tiempo restante. El campo `ciudadanos_03f` es opcional para partidas antiguas. Las rutas se recalculan al cargar. El barrio conserva el panel anterior y puede abrir el inspector mediante `Ctrl+Mayús+Insert`, con selección por ID y dibujado opcional. El arranque directo de `rural.tscn` monta una sola instancia del servicio. Los laboratorios mantienen el control de su propio montaje.

## Contrato para Antigravity

| API del gestor | Comportamiento |
| --- | --- |
| `obtener_ciudadano(id)` y `obtener_ciudadano_por_indice(indice)` | Separa identidad persistente y acceso posicional. |
| `solicitar_control_manual(id)` | Llamar antes de activar CharacterBody3D. Cancela cola autónoma, pausa decisiones de movimiento, libera asiento del paradero y conserva el visual principal. |
| `actualizar_control_manual(id, posicion, velocidad, direccion, accion)` | Publica el transform del cuerpo autorizado. La multitudes usa el registro como vecino sin escribir su posición. |
| `liberar_control_manual(id, puntos_salida_previos = PackedVector3Array())` | Llamar tras desactivar el cuerpo manual. Reanuda desde la última posición recibida. Acepta una salida contigua que comienza junto al ciudadano y valida los pasos con la geometría disponible. |
| `obtener_visual_ciudadano(id)`, `esta_en_control_manual(id)` | Consulta del mismo visual y de la autoridad activa. |
| `proveedor_objetivos_ia` y señal `objetivo_ia_alcanzado(id, objetivo)` | El adaptador puede ofrecer destinos reales con disponibilidad. La señal exige proximidad física. Las transacciones, efectos y reservas de muebles pertenecen al sistema que las confirma. |

La prueba de escritorio del contrato no sustituye una validación con las cámaras, muebles o interiores de 03D. Revisar especialmente devolución en escaleras, salida de automóvil y liberación de una reserva que 03D mantenga en su propio sistema.

## Dependencias

- LimboAI 1.9.0, MIT, paquete oficial GDExtension de Godot 4.8. Se incluyeron manifiesto reducido a Windows x64, dos DLL, iconos y avisos de autoría. El logotipo de Aleksandra Snitsaruk tiene CC BY 4.0. Se comprobaron carga en editor headless, ejecución de un BT real con blackboard en headless y ejecución Vulkan de la prueba aislada. La distribución para Windows requiere sus plantillas de exportación.
- Utility AI 0.2.0 de John Pennycook, MIT. Se revisaron su combinación de consideraciones y la API de puntuación. UNSCRIPTED implementa puntuaciones propias sobre datos del ciudadano con un único decisor.

[LimboAI 1.9.0](https://github.com/limbonaut/limboai/releases/tag/v1.9.0) · [Utility AI](https://github.com/Pennycook/godot-utility-ai)

## Errores encontrados y correcciones

| Hallazgo | Corrección |
| --- | --- |
| Flexión de rodilla invertida y zancada desacoplada de la velocidad | Solución sagital de dos segmentos y ciclo de apoyo basado en velocidad real. |
| Giro incorrecto cerca de 180° y cambios rígidos de estado | Límite angular e interpolación del movimiento y las poses. |
| El paso comprobaba únicamente el extremo de la nueva posición contra coches | Barrido del desplazamiento real, con radio corporal y geometría registrada. |
| Un desvío alrededor de un coche podía avanzar con el semáforo en rojo y desplazar los índices de cruces siguientes | Arbitraje previo y mapas de cruces reubicados al insertar waypoints. |
| Ajustes laterales repetidos y A* que volvía al paso bloqueado | Preferencia lateral consistente, búsqueda local acotada y exclusión temporal del tramo en la caché de rutas. |
| Difusión inmediata de cambios locales a toda la multitud | Invalidación selectiva de rutas y replanificación al entrar en radio de observación. |
| El gestor recibía índices posicionales donde 03D esperaba ID | Consulta por ID y delegación explícita de autoridad manual con cancelación de ruta y reservas. |
| Una salida interior podía forzar la cota del terreno exterior | Seguimiento del perfil vertical del prefijo, consulta de cápsula y espera segura si falta un enlace de altura válido. |
| La velocidad manual de 03D puede ser un vector | Lectura del vector XZ o del escalar de respaldo. |

## Reproducción

Desde la raíz del checkout:

```powershell
.\tools\Probar-03F.ps1 -Modo Barrio -Poblacion 50 -Velocidad 1
.\tools\Probar-03F.ps1 -Modo Obstaculos
.\tools\Probar-03F.ps1 -Modo Cruces -Poblacion 50 -Velocidad 2
.\tools\Probar-03F.ps1 -Modo Cruces -Prolongada
.\tools\Probar-03F.ps1 -Modo Inspector -Poblacion 50 -Velocidad 1
.\tools\Probar-03F.ps1 -Modo Validar
.\tools\Probar-03F.ps1 -Modo Validar -Prolongada
.\tools\Probar-03F.ps1 -Modo Benchmark -Velocidad 1
.\tools\Probar-03F.ps1 -Modo Benchmark -Velocidad 5 -Poblacion 1000
.\tools\Probar-03F.ps1 -Modo Capturas
.\tools\Probar-03F.ps1 -Modo Galeria
```

Los archivos de evidencia se escriben en `.local/03f`. La galería se abre offline en un navegador y permite pausar o recorrer las secuencias cuadro a cuadro. Para reconstruir el antes, copiar `tests/humanos_v1/secuencia_03f.gd` a un checkout aislado de la base, importar con Godot 4.8 y ejecutar:

```powershell
. .\tools\Comun.ps1
$motor03f = Buscar-Godot
& $motor03f --path . --rendering-driver vulkan --rendering-method forward_plus --windowed --resolution 960x540 --fixed-fps 60 --script res://tests/humanos_v1/secuencia_03f.gd -- --salida "$env:TEMP\UNSCRIPTED_03F_Inteligencia\.local\03f\antes" --secuencias
```
