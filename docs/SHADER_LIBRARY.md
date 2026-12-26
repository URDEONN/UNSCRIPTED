# Catálogo de shaders

|Estado|Recurso|Parámetros y dependencia|Coste previsto|
|---|---|---|---|
|S01|rendering/shaders/estela.gdshader|Plano orientado a cámara, polvo y fase por instancia.|Hasta ocho transparencias pequeñas sin sombra.|
|S01|rendering/shaders/chapa.gdshader|COLOR.a selecciona freno (<0,15), faro (<0,35), vidrio (<0,66), pintura variable (0,70–0,89) o pieza fija (≥0,90). freno, usar_tinte, tinte_chapa y desgaste por instancia; faros compartido.|Emisión sin luces puntuales ni texturas adicionales.|
|Implementado|rendering/shaders/reticula.gdshader|Spatial sobre BoxMesh del suelo. suelo y tinta son colores sRGB. paso_m vale 1 y admite 0,1 a 5. Usa coordenadas locales XZ y la normal superior.|Una evaluación por fragmento, derivadas fwidth, sin lecturas de textura. Reemplaza 26 cajas delgadas. Coste individual sin aislar.|
|S01|rendering/shaders/vegetacion.gdshader|Dirección, intensidad, reloj, velocidad, respuesta, textura de follaje y tono por instancia. Bases ancladas.|Recorte binario y sombras en las copas. Pasto sin sombra salvo en Alta.|
|S01|rendering/shaders/componer.gdshader|Textura nearest, saturación, contraste, mezcla del 39 % con 36 niveles por canal.|Pasada de lienzo independiente de la UI.|
|S01|rendering/shaders/suelo.gdshader|UV lateral y fase de línea, COLOR bosque, agua, mancha y distancia. depurar 1–3.|Ruido por fragmento, rama más cara en carretera.|
|02B.1 / V2|rendering/shaders/suelo.gdshader|UV conserva el circuito rural. UV2 contiene las distancias de calle y tierra normalizadas al borde. CUSTOM0 contiene distancia de carretera, berma, vereda y pista de tierra estrecha. CUSTOM1 contiene lateral firmado, estación orientada, desplazamiento de flecha y máscara de pintura. Modos 8 y 9 para inclinación y humedad. Uniforms `pavimento_mapa` (R8 1024×1024, `filter_nearest`, IDs discretos 1..6: asfalto, hormigón, adoquín, maicillo, tierra, césped natural cuidado), `pavimento_peso` (RG8 1024×1024, `filter_linear`: R cobertura SDF continua, G dureza) y `usar_pavimento` para pintado suave/firme sin mezclar IDs discretos ni reconstruir mallas. Césped (`pid=6`) comparte ruido `barro`/`matas`/`grano` y escala pixel-art del terreno natural.|Dos atributos RGBA de 32 bits por canal y dos texturas de 1024×1024 (R8 1 MB + RG8 2 MB). Sin draw calls extra ni solapes con vías o nivelación de viviendas.|
|Implementado|rendering/shaders/demarcacion.gdshader|Spatial transparente con `diffuse_lambert`, `specular_disabled` y `cull_disabled`. Reutiliza la grilla pixel-art `floor(metros * 4.6) / 4.6`, `barro` y `grano` de `suelo.gdshader` para desgastar pasos de cebra, líneas de detención y ejes sobre el asfalto.|Una evaluación por fragmento sin texturas; recibe luz solar, sombras y oscuridad nocturna.|
|02A|rendering/shaders/arquitectura.gdshader|Color de vértice sRGB y familia en alfa. Madera, ladrillo, piedra, zinc, teja, vidrio, hormigón, metal y estuco. Uniform `noche` (0..1) activa emisión cálida aleatoria en ventanas (`alfa=0.6`). El detalle se atenúa según derivadas.|Material compartido entre mallas, miniaturas y avance de obra.|
|Propuesto S02|Humo y llama|Atlas, edad, fase, color, profundidad y brillo.|Coste según área de transparencias y solapamiento.|
|Propuesto S02|Distorsión térmica|Ruido, pantalla, intensidad, máscara y tiempo.|Copia de pantalla y lecturas extra. Desactivable en calidad baja.|

La retícula se vio en Forward+ y se ejecutó con Mobile y Compatibility. Para calificar cambios comparar capturas de cámara fija y desplazamiento en cada backend. Medir con el shader activado y desactivado con la misma carga. El presupuesto de la escena completa no mide un shader aislado.

## Interfaz 02B.3

En rendering/shaders, vidrio.gdshader muestrea la textura del mundo en cada panel con tres niveles de calidad. portada.gdshader compone el panorama monocromo y su fundido. miniatura.gdshader resalta la silueta alfa de la muestra seleccionada. Se usan sobre controles 2D sin modificar los materiales del mundo.
