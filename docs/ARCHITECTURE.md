# Arquitectura

## Implementado

El [sistema urbano](URBANISMO.md) añade Ciudad, Obras, Desvío y el editor a la entrada rural. Barrio, Barrio02B y UrbanLab son configuraciones de ese mismo montaje.

La ciudad conserva los trazados y sus ID. Red recompone carriles dirigidos y conectores. Desvío administra los viajes y las reservas, y Transito conserva los vehículos. Una vía se retira como una operación aun cuando corte varios ejes. El terreno recompone la contribución de cada trazado y edificio desde las alturas originales.

`core/persistence/mundo.gd` define el formato 1 para generador 1, con datos de mundo, reloj, cámara, trazados, solares, obras, flota e itinerarios. La variante de edificio deriva del ID y la pintura del vehículo, de su modelo. `partidas.gd` usa una cabecera UNS1, suma SHA-256 y variantes binarias sin objetos. Es una comprobación de integridad, sin autenticación. Escribe y relee un temporal, lo renombra a un nombre único, lo comprueba y rota por ID y categoría. No se garantiza atomicidad ante fallo del equipo. Se valida la versión y se construye una ciudad lógica separada antes de reemplazar la vista. Se descartan el historial y las selecciones del editor. El reloj y la pausa pertenecen a la partida. El intervalo de autoguardado y la calidad gráfica son independientes. No hay migración de esquemas desconocidos.

La entrada scenes/main/rural.tscn compone el SubViewport, la cámara, el terreno, la flota visual y las herramientas. scenes/laboratories/EnvironmentLab.tscn hereda esa escena con abrir_lab activo. scenes/diagnostics/diagnostico.tscn se ejecuta aparte con su propia cámara, interfaz, movimiento y retícula. No hay autoload del juego. El puente MCP es opcional.

El generador en world/generation/comarca.gd conserva alturas y vía. world/terrain y world/vegetation producen mallas regionales. simulation/vehicles/transito.gd consume Comarca y un desvío opcional basado en los tramos de Ciudad. rendering/circulacion.gd, rendering/indicadores.gd y vfx/estelas.gd leen el estado. La cámara sigue por índice de la flota actual y se desacopla al reiniciar. ui/environment_lab.gd emite señales locales al aplicar parámetros y cambiar capas. El panel de diagnóstico y las distancias visibles se actualizan a 4 Hz como máximo.

La simulación avanza por pasos de 1/30 s. Fuera de pruebas se acumula el delta del motor. Los videos avanzan un paso por cuadro y el banco de pruebas avanza medio paso. El modo de foto determina el tiempo explícitamente. La lectura se realiza al terminar el dibujo. La interfaz queda en la ventana principal. El escalado y la cuantización afectan al mundo.

Las carpetas con .gitkeep reservan destinos para las fases siguientes. tools, references, captures y docs tienen .gdignore. Los scripts de tests sí se analizan en el editor. Excluir tests al definir el futuro preset de exportación.

## Flujo previsto

1. El mundo carga una semilla, versión de generación, reloj y datos regionales. Un Resource de configuración contiene parámetros inmutables. Separar datos mutables y definiciones.
2. Un reloj lógico por pasos fijos acumula tiempo. Conservar el exceso si se limita el trabajo por cuadro. Ordenar comandos por tick y secuencia. Dividir el azar por sistema, región y semilla para evitar que el orden de carga cambie la generación.
3. Sistemas de navegación, transporte, ciudadanos, economía, servicios, naturaleza y clima leen estado confirmado. Validan órdenes y aplican cambios en un orden documentado. Conservar referencias por ID duradero. No persistir NodePath, RID o identificadores de instancia del motor.
4. Emitir hechos con tick, origen, afectados y causa al confirmar un cambio. Señales para observadores locales y lotes de eventos para trabajo masivo. Evitar que UI o VFX escriban el estado lógico. Los modos del jugador envían comandos por la misma vía de validación.
5. Renderizado, efectos y paneles consumen instantáneas o diferencias. Se puede liberar un nodo visual sin perder la entidad. La persistencia futura guardará datos versionados, reloj, generadores, eventos relevantes y cambios por región mediante escritura temporal y sustitución tras validar.

## Escala progresiva

|Nivel propuesto|Lógica|Presentación|
|---|---|---|
|Cercano|Decisiones detalladas y física donde aporta valor.|Nodos, animación, sombras y colisiones activas.|
|Intermedio|Pasos menos frecuentes, rutas simplificadas y lotes por región.|Mallas reducidas e interpolación.|
|Distante|Agenda de sucesos y agregados conservando IDs, relaciones, inventarios y compromisos.|Sin nodos visuales.|

Usar histéresis al cambiar de nivel. Al reactivar una región, reconciliar el tiempo transcurrido una sola vez. Probar conservación de población, dinero y existencias, y ausencia de entregas duplicadas al cruzar fronteras.

Para decenas de habitantes priorizar clases RefCounted tipadas y Dictionary de ID a registro. Medir a 50, 500 y 5000 agentes el coste por tick, asignaciones, memoria y consultas de vecinos. Si dominan los recorridos, probar índices densos con tabla ID a índice, PackedInt64Array para IDs y PackedFloat32Array para variables numéricas frecuentes. Separar memoria narrativa y relaciones dispersas en listas de adyacencia. Usar cuadrícula por región para búsquedas espaciales y cola por próxima actualización para agentes dormidos. Mantener un orden estable al intercambiar posiciones de arrays. Consultar [localidad de caché](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html) y [arrays de GDScript](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_advanced.html). No introducir ECS o GDExtension antes de comparar perfiles.

## Hipótesis originales de Fase 0

Las decisiones vigentes se detallan en [generación](ENVIRONMENT_GENERATION.md), [vegetación](VEGETATION_SYSTEM.md) y [presentación](GRAPHICS_SETTINGS.md).

- Probar chunks de 32 y 64 m dentro de regiones persistentes. Muestrear FastNoiseLite en coordenadas globales incluyendo un borde compartido para alturas y normales. Separar campo de humedad, máscaras de vía y densidad. Validar el mismo borde al generar en orden inverso. FastNoise2 queda condicionado a coste medido.
- Repartir generación en lotes con presupuesto por cuadro. Entregar datos puros desde tareas y crear objetos del árbol en el hilo principal. Cancelar trabajos caducados cuando cambia la región. Reutilizar objetos costosos si se observa presión de asignaciones.
- Agrupar vegetación por especie, material compartido, LOD y celda con [MultiMeshInstance3D](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html). El frustum recorta el conjunto como unidad. Evitar un único lote para toda la región. Usar rangos de visibilidad y LOD de importación. [Occlusion culling](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html) merece prueba en ciudad con oclusores amplios. El bosque abierto puede no compensar su coste. Comparar Terrain3D solo si la edición, colisión o escala desbordan la alternativa nativa.
- Proyectar el mundo en SubViewport y componer con filtro nearest y [escala entera](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html). En 1080p probar 480×270 a 4×, 640×360 a 3× y 960×540 a 2× junto a 1920×1080 nativo. Centrar con bandas si la relación no coincide. Mantener HUD nativo.
- Para cámara ortográfica de ancho constante, dividir ancho mundial por ancho interno. Proyectar el foco sobre derecha y arriba de la cámara, redondear esas componentes a múltiplos del paso y reconstruir solo la posición visual. Mantener la cámara lógica continua. Ajustar tamaño en escalones de zoom. Comparar desplazamiento compensado en el compuesto final. Para objetos móviles interpolar su pose visual y evaluar ajuste del punto de apoyo proyectado. No redondear vértices ni física. El giro y los bordes en profundidad requieren pruebas específicas. Nada de esto se considera validado aún.
