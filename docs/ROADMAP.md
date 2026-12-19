# Hoja de ruta provisional

Solo la Fase 0 tiene implementación. Revisar cada criterio con capturas o pruebas reproducibles antes de cerrar un sprint. Los hitos pueden variar según mediciones.

|Etapa|Depende de|Objetivo y evidencia de salida|
|---|---|---|
|Fase 0|Entorno local|Proyecto, MCP, automatización, escena, captura, mediciones, Git y documentación. Estado detallado en PROGRESS.|
|01 · Entorno rural|0|512 × 512 m, carretera curva, bosques densos, vegetación procedural, pastizales, flores, rocas, viento, sombras, iluminación y tres vehículos autónomos básicos. Validar cámara ortográfica, pixel art estable y coste con semilla fija.|
|02 · VFX Laboratory|0 y escalas de 01|Escena aislada de humo, fuego, explosiones visuales, polvo, partículas, iluminación dinámica, calor y marcas persistentes. Repetir ráfagas con límites de coste.|
|03 · Generación del mundo|01|Regiones y chunks reproducibles. Bordes idénticos y carga en distinto orden.|
|04 · Transporte|03|Carreteras, vehículos, navegación y tráfico. Completar rutas y resolver cruces sin bloqueos permanentes.|
|05 · Asentamiento|03–04|Primer núcleo urbano con parcelas y destinos alcanzables.|
|06 · Ciudadanos|05|Habitantes con identidad y decisiones autónomas que completan rutinas sin intervención.|
|07 · Necesidades|06|Relaciones, estado individual y memoria que modifican decisiones de forma trazable.|
|08 · Economía|04–07|Producción, salarios, consumo y suministro. Verificar balances y respuesta a escasez.|
|09 · Infraestructura|05 y 08|Redes y servicios de emergencia. Probar corte, respuesta y restitución.|
|10 · Naturaleza|03 y 09|Meteorología, vegetación y ecosistemas. Comprobar ciclos y respuesta diferenciada por región.|
|11 · Acontecimientos|02 y 07–10|Destrucción, crisis y recuperación. Demostrar cadena de causas y efectos persistentes.|
|12 · Intervención|06–11|Observación, cambios del jugador y control individual. Recuperar autonomía al soltar el personaje.|
|13 · Escala y persistencia|03–12|Guardado versionado, migración y niveles de detalle lógico. Reanudar sin duplicados ni pérdida de inventarios.|
|14 · Estabilidad|13|Optimizar y pulir. Medir calidad media, memoria y estabilidad sostenida en hardware objetivo.|

Primera decisión de 01 cuando se autorice esa etapa, comparar proyección nativa con 640×360 a escala entera sobre una muestra original y medir estabilidad antes de poblar 512 m. Sin contenido rural construido en Fase 0.
