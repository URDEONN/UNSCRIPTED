# VFX Laboratory · diseño para Sprint 02

**Planificado.** Se reserva scenes/laboratories para una escena independiente con cámara, iluminación y escala reproducibles. Las familias de recursos se organizarán en vfx/environment, fire, smoke, explosions, vehicles y destruction. Ningún efecto está implementado.

La simulación futura emitirá un suceso con ID, posición, normal, intensidad, semilla, instante y duración. Un consumidor visual elegirá la representación por distancia, calidad y presupuesto. La vida de un emisor no decide daño, estado de un edificio ni eventos futuros.

## Capas y pruebas

1. Comparar en el mismo mundo GPUParticles3D, flipbooks originales y materiales animados para polvo, fuego, humo persistente y fragmentos. Probar primero con la profundidad común del mundo. Hotspots breves con OmniLight3D de radio y duración acotados. Decals para marcas con límite de instancias y caducidad.
2. Probar en un segundo SubViewport destellos, ondas o distorsión térmica de mayor resolución. Compartir encuadre, tiempo y transformaciones. Un compuesto transparente aislado no comparte profundidad automáticamente. Evaluar máscara de oclusores o prepasada de profundidad contra coste de una segunda vista. Descartar la capa si atraviesa objetos o si la precisión no justifica el coste.
3. Simular viento en copas y hierbas, hojas, polen, insectos, nubes, rayos, niebla, lluvia, nieve y superficies húmedas según clima. Para vehículos prever escape, polvo, frenadas, agua, faros, frenos, daños y chispas. Para destrucción separar destello, fuego, humo, material incandescente, escombros, huellas y respuesta vegetal. La sacudida de cámara será regulable hasta cero.
4. Medir ráfagas de 1, 10 y 50 sucesos en cámara fija. Registrar tiempo p95, VRAM, solapamiento transparente, sombras y emisores vivos. Comparar con y sin reutilización de emisores, reiniciando estado y semilla. Reducir partículas, luces, colisiones, distancia y duración antes de degradar la simulación. Probar Effekseer solo en una copia con control nativo equivalente.

Aceptar cuando se pueda repetir la secuencia, apagar capas individualmente, capturar vistas sin HUD y recuperar la memoria tras los eventos. No se inicia este laboratorio durante la Fase 0.
