# Construir en la comarca

## Operaciones y datos

El proyecto conserva una unidad por metro. La entrada `scenes/main/rural.gd` monta el editor y el mundo en capas distintas. Las escenas Barrio y UrbanLab utilizan los indicadores de esa misma entrada. La semilla de presentación sigue siendo 37127. Los ID son enteros persistentes por mundo, independientes de los nodos visuales. El ID 0 corresponde al circuito rural protegido.

`ui/urbanismo.gd` convierte la posición de ventana al rectángulo real de la textura y de allí al tamaño del SubViewport. Proyecta el rayo ortográfico y refina la intersección con las alturas de Comarca. Al inspeccionar, comprueba también los volúmenes orientados de las obras. La interfaz consume sus propios clics. El modo, inicio, control y propuesta distinguen los pasos del trazado. Las mallas de previsualización y el contorno pueden descartarse sin tocar el terreno.

`simulation/urbanismo/ciudad.gd` ofrece trazar, proponer, confirmar, demoler y revertir. Una propuesta lleva el siguiente ID y la revisión de la ciudad. Se invalida después de una operación. Las señales locales de cambio, etapa y acceso notifican a los consumidores. Cada alta o baja cuenta como una de las últimas 30 operaciones. Una vivienda automática con solar usa dos. Un cambio nuevo invalida el futuro. El tiempo de construcción y la circulación siguen su propio reloj.

## Red, cortes y retornos

Una Curve2D en XZ representa el eje. Las dos tangentes de una curva cuadrática se convierten en asas cúbicas. Se comprueban longitud mínima de 9 m para tramos independientes y 6 m para rectas conectadas por ambos extremos, contorno del mapa, curvatura, pendiente y ocupación. Las calles tienen dos carriles sobre 6,8 m de calzada y 1,5 m por acera. Las rutas y los caminos de tierra ocupan 6,8 m. Los límites nominales son 30, 64 y 22 km/h respectivamente. La velocidad efectiva depende del radio, del tráfico y de la prioridad. La pendiente indicada corresponde al máximo en ventanas de 5 m. La media compara las cotas extremas con la longitud horizontal del recorrido.

Cada intersección conserva las estaciones de las vías coincidentes. Los intervalos se identifican mediante vía, inicio y fin. Los cruces se refinan por proyección y las claves de nodo se redondean al metro. Cada tramo referencia su vía para obtener perfil, sentidos, ancho y curva. La eliminación opera sobre el trazado que confirmó el jugador. Los intervalos restantes vuelven a unirse. Las parcelas pierden o recuperan frente según proximidad y orientación.

La red derivada de `simulation/urbanismo/red.gd` conecta ambos sentidos del circuito y de cada intervalo urbano con curvas cúbicas. Dijkstra pondera tiempo y giro. Cada viaje conserva su propia distancia. Los cambios invalidan secuencias que perdieron conectores, incluido el retorno de un extremo que se prolongó. Un coche aislado queda detenido hasta que otra edición permita recalcular. La ocupación se comprueba antes de retirar un trazado o mover el historial.

Para añadir un perfil, ampliar `dict_via`, los tipos admitidos por `trazar`, los botones de `elegir`, el canal de superficie en Obras y `suelo.gdshader`. Verificar el coste del perfil, el ancho de exclusión, el giro y la continuidad de las marcas. La superficie del terreno comparte vértices con las vías. La pintura se interrumpe cuando dos calzadas se solapan.

## Parcelas y alturas

La propuesta asistida proyecta el frente sobre la tangente. El ajuste libre admite incrementos angulares de 5°. El contorno se comprueba por ejes separadores, con margen configurable. Las celdas de un metro incluyen esquinas e interior. El desnivel permitido es de 2,4 m. Se comprueban la orientación de entrada, el acceso y los cruces con otras huellas. Los solares pueden estar disponibles, ocupados por una obra o sin acceso. El estado detallado se consulta a través del ID de esa obra. El reparto automático recorre el arco a ambos lados y descarta candidatos conflictivos.

`world/urbanismo/obras.gd` retiene una copia de la altura natural por ciudad y contribuciones dispersas por índice de vértice. Un apoyo plano domina en la huella. El terreno vuelve a su perfil exterior por una transición suave. La preparación limpia sólo huella y accesos. El viario combina cinco muestras longitudinales. Se vuelven a construir teselas de 64 m y se compactan los MultiMesh de 32 m afectados. La regeneración por calidad parte de las alturas originales para conservar las secuencias de vegetación. La cantidad de instancias visibles se vuelve a calcular con cada cambio.

## Catálogo y extensión

|Clave|Modelo|Huella en metros|Plantas|Área de referencia|Capacidad futura|
|---|---|---|---|---|---|
|R01|Cabaña del sur|8 × 7|1|56 m²|3 residentes|
|R02|Chalet de ladrillo|11 × 9|1|99 m²|4 residentes|
|R03|Casa del alero|14 × 10|1|140 m²|5 residentes|
|R04|Casa en terrazas|17 × 11|2|330 m²|6 residentes|
|C01|Almacén Junco|10 × 8|1|80 m²|4 empleos|
|P01|Municipalidad|16 × 11|2|326 m²|16 empleos|
|P02|Comisaría|15 × 10|1|150 m²|10 empleos|

Las áreas son parámetros de diseño, con descuentos estimados por retranqueos. Para añadir un modelo, registrar sus metadatos en MODELOS, AREAS y CLASES. Definir su frente en +Z y la cota del terreno en Y=0. Añadir la receta a `world/urbanismo/arquitectura.gd`, el tipo de acceso y su entrada en el catálogo. Compartir el material y la caché por código, etapa y variante. El alfa del color selecciona el material. Las colisiones son cajas orientadas de ocupación. Revisar con Escala, actualizar el reparto y las pruebas de catálogo.

Cada 1/30 s se actualiza el progreso. La duración por defecto es de 20 s. Los umbrales del 0, 25, 50, 75 y 100 % muestran tierra y estacas, base, estructura, fachada y cubierta, y finalmente jardín y entrada. Las obras terminadas ofrecen plazas posibles. Antes de añadir habitantes se deberá decidir cómo reservar plazas por ID, persistirlas y volver a validar los destinos tras una demolición. Ningún cambio urbano asigna población.
