# Regeneración del entorno

La entrada rural crea una Comarca con semilla 37127. F3 incrementa el valor y reconstruye mapa, parcelas, vegetación y tráfico. F8 permite introducir otra semilla y restaurar la de presentación. El trabajo se ejecuta en el hilo principal. Durante una regeneración se puede notar una pausa.

1. En world/generation/comarca.gd, 513 × 513 vértices cubren de −256 a 256 m en X y Z. La carretera es un diseño fijo. Cambiar la semilla conserva la vía y modifica altura, humedad, manchas, copas y conductores.
2. FastNoiseLite usa frecuencias 0,007, 0,024 y 0,108 en coordenadas globales. La altura combina relieve común y ondulación progresiva a 4–12 m de la vía. Una depresión gaussiana de hasta 27 cm forma una cuneta a 5,2 m del eje. La fertilidad local pondera altitud y pendiente. La función bosque reduce la masa alrededor de (−9, −10) y la refuerza en los bordes del encuadre.
3. world/terrain/superficie.gd comparte índices para 64 parcelas de 64 m. Las normales se calculan con vecinos globales. La consulta altura interpola en los mismos dos triángulos que la malla. El origen de cada instancia toca esa superficie. Las raíces tienen un pequeño margen de penetración para las pendientes.
4. Terreno a 64 m y vegetación a 32 m permiten descartar lotes con la cámara. Agrupar a 128 m abarcaría buena parte de la escena incluso en zoom cercano. Esa alternativa se evaluó por cobertura, sin afirmar tiempos comparados.

Para cambiar el suelo, ajustar las mezclas de prado, tierra y barro en rendering/shaders/suelo.gdshader. El canal rojo de COLOR contiene bosque, el verde humedad, el azul variación local y alfa distancia recortada a 10 m. Activar la vista de máscaras para revisar correlaciones. La frontera de cada parcela comparte datos con la vecina. La vista de regiones muestra pasos de vegetación de 32 m.

El determinismo se comprobó con esta versión del motor y en el mismo equipo. Registrar semilla y revisión del generador junto al resultado. La reproducción binaria entre versiones queda sin garantizar.
