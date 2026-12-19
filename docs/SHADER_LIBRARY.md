# Catálogo de shaders

|Estado|Recurso|Parámetros y dependencia|Coste previsto|
|---|---|---|---|
|Implementado|rendering/shaders/reticula.gdshader|Spatial sobre BoxMesh del suelo. suelo y tinta son colores sRGB. paso_m vale 1 y admite 0,1 a 5. Usa coordenadas locales XZ y la normal superior.|Una evaluación por fragmento, derivadas fwidth, sin lecturas de textura. Reemplaza 26 cajas delgadas. Coste individual sin aislar.|
|Propuesto S01|Vegetación|Dirección, intensidad, fase por instancia y máscara de raíz. MultiMesh.|Desplazamiento de vértices, revisar límites de culling y sombras.|
|Propuesto S01|Composición pixel art|Resolución interna, nearest y compensación del desplazamiento residual.|Lectura de color y una pasada de composición si se requiere.|
|Propuesto S02|Humo y llama|Atlas, edad, fase, color, profundidad y brillo.|Coste según área de transparencias y solapamiento.|
|Propuesto S02|Distorsión térmica|Ruido, pantalla, intensidad, máscara y tiempo.|Copia de pantalla y lecturas extra. Desactivable en calidad baja.|

La retícula se vio en Forward+ y se ejecutó con Mobile y Compatibility. Para calificar cambios comparar capturas de cámara fija y desplazamiento en cada backend. Medir con el shader activado y desactivado con la misma carga. El presupuesto de la escena completa no mide un shader aislado.
